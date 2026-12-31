--!strict
-- Contrôle des déplacements (issue #41). Le personnage est simulé par l'ordinateur du joueur : un tricheur peut
-- aller trop vite, voler, passer sous le sol ou sortir de l'arène. Toutes les SampleInterval secondes, pour chaque
-- joueur en jeu :
-- - vitesse : budget de distance (MovementRules.step), qui tolère le lag et le dash ;
-- - position : dans l'arène, ni sous le sol ni trop haut (seulement si la carte a Workspace.Arena.Floor).
-- Éliminés et spectateurs pendant la manche : s'ils reviennent sur le terrain (saut par-dessus le mur de la
-- tribune), retour à la tribune.
-- Faute : retour à la dernière position valide et une ligne dans la console. Après StrikesBeforeLock fautes
-- d'affilée, le serveur prend la main sur le personnage pendant LockTime (il ne bouge plus), puis la rend.
-- Pas de bannissement : le lag fait de faux positifs, et le retour en arrière suffit à rendre la triche inutile.
-- Après une réapparition ou un changement de phase (le serveur téléporte), GraceTime sans contrôle, puis la
-- première position doit être dans l'arène (sinon : retour au centre).

local Players = game:GetService("Players")
local StarterPlayer = game:GetService("StarterPlayer")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AdminState = require(script.Parent.Parent.AdminState)
local Ballistics = require(ReplicatedStorage.Shared.Util.Ballistics)
local Config = require(ReplicatedStorage.Shared.Config)
local MovementRules = require(script.MovementRules)
local Round = require(script.Parent.Round)
local RoundRules = require(script.Parent.Round.RoundRules)

type State = { position: Vector3, time: number, budget: number, strikes: number }

local Movement = { Place = "Match" } -- partie seulement (Shared/Bootstrap)

local states: { [Player]: State } = {}
local graceUntil: { [Player]: number } = {}
local connections: { [Player]: RBXScriptConnection } = {}

local function now(): number
	return workspace:GetServerTimeNow() -- même horloge que DashingUntil
end

local function restart(player: Player)
	states[player] = nil
	graceUntil[player] = now() + Config.Movement.GraceTime
end

local function parts(player: Player): (BasePart?, Humanoid?)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	return if root and root:IsA("BasePart") then root else nil, humanoid
end

local function hasMap(): boolean
	local arena = workspace:FindFirstChild("Arena")
	return arena ~= nil and arena:FindFirstChild("Floor") ~= nil
end

local function moveTo(player: Player, root: BasePart, to: Vector3, reason: string)
	warn(`[Movement] {player.Name} : {reason}, retour en arrière`)
	root.AssemblyLinearVelocity = Vector3.zero
	local character = player.Character :: Model
	character:PivotTo(CFrame.new(to) * root.CFrame.Rotation)
end

-- Fautes répétées : le serveur fige le personnage un moment (un client tricheur ne peut plus le replacer).
local function lock(player: Player, root: BasePart)
	warn(`[Movement] {player.Name} : fautes répétées, personnage figé {Config.Movement.LockTime} s`)
	pcall(root.SetNetworkOwner, root, nil)
	task.delay(Config.Movement.LockTime, function()
		if root.Parent and player.Parent then
			pcall(root.SetNetworkOwner, root, player)
		end
	end)
end

local function check(player: Player, t: number, center: Vector3, radius: number, map: boolean)
	local root, humanoid = parts(player)
	-- Sans Humanoid, on contrôle quand même : un client peut supprimer le sien et voler ensuite.
	if not root or (humanoid and humanoid.Health <= 0) or t < (graceUntil[player] or 0) then
		states[player] = nil
		return
	end
	local position = root.Position
	local state = states[player]
	local jumpBonus, boost = player:GetAttribute("JumpBonus"), player:GetAttribute("LevelBoost")
	-- joueurs géants du menu admin : tout grandit, sauts compris
	local extraHeight = Config.Movement.MaxHeight * math.max(0, (player.Character :: Model):GetScale() - 1)
		+ MovementRules.extraHeight(
			if typeof(jumpBonus) == "number" then jumpBonus else 0,
			if typeof(boost) == "number" then boost else 0
		)
	if not state then
		-- Point de départ : doit être dans l'arène, sinon il servirait de refuge pour toute la manche.
		if map and not MovementRules.inside(position, center, radius, extraHeight) then
			position = center + Vector3.new(0, 3, 0)
			moveTo(player, root, position, "hors de l'arène au départ")
		end
		states[player] = { position = position, time = t, budget = MovementRules.startBudget(), strikes = 0 }
		return
	end

	local dashingUntil = player:GetAttribute("DashingUntil")
	local dashed = typeof(dashingUntil) == "number" and dashingUntil > state.time
	local distance = player:GetAttribute("DashDistance") -- bonus Dash long
	local dashDistance = if not dashed then 0 elseif typeof(distance) == "number" then distance else Config.Dash.Distance
	local moved = Vector3.new(position.X - state.position.X, 0, position.Z - state.position.Z).Magnitude
	local walkSpeed = if humanoid then humanoid.WalkSpeed else StarterPlayer.CharacterWalkSpeed
	local ok, budget = MovementRules.step(state.budget, moved, t - state.time, walkSpeed, dashDistance)
	state.time = t
	state.budget = budget
	local reason = if not ok
		then "trop rapide"
		elseif map and not MovementRules.inside(position, center, radius, extraHeight) then "hors de l'arène"
		else nil
	if not reason then
		state.position = position
		state.strikes = 0
		return
	end
	moveTo(player, root, state.position, reason)
	state.strikes += 1
	if state.strikes >= Config.Movement.StrikesBeforeLock then
		state.strikes = 0
		lock(player, root)
	end
end

-- Un éliminé ou un spectateur sur le terrain pendant la manche repart en tribune.
local function keepOffField(player: Player, center: Vector3, radius: number)
	local root = parts(player)
	local tribune = Round.tribuneSpawn()
	if root and tribune and MovementRules.onField(root.Position, center, radius) then
		moveTo(player, root, tribune.Position + Vector3.new(0, 3, 0), "sur le terrain sans jouer")
	end
end

-- Le serveur vient de déplacer ce joueur (menu admin) : ce n'est pas une triche.
Movement.moved = restart

function Movement.init()
	local function onPlayerAdded(player: Player)
		connections[player] = player.CharacterAdded:Connect(function()
			restart(player)
		end)
	end
	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, player in Players:GetPlayers() do
		onPlayerAdded(player)
	end
	Players.PlayerRemoving:Connect(function(player)
		states[player] = nil
		graceUntil[player] = nil
		local connection = connections[player]
		if connection then
			connection:Disconnect()
			connections[player] = nil
		end
	end)
	Round.onPhaseChanged(function()
		for _, player in Players:GetPlayers() do
			restart(player) -- le serveur vient peut-être de téléporter tout le monde
		end
	end)
end

function Movement.start()
	while true do
		task.wait(Config.Movement.SampleInterval)
		local ok, err = pcall(function()
			local t = now()
			local center, radius = Ballistics.arena()
			local map = hasMap()
			for _, player in Players:GetPlayers() do
				-- Pas pendant le trou noir et la découverte d'une arène : c'est le serveur qui déplace les joueurs.
				local phase = Round.getState().phase
				if AdminState.free[player] then
					restart(player) -- pouvoir admin : contrôlé de nouveau quand il redevient joueur normal
				elseif Round.isPlaying(player) and phase ~= "Transition" and phase ~= "Reveal" then
					check(player, t, center, radius, map)
				else
					states[player] = nil
					if map and RoundRules.isRunning(phase) and not Round.isAlive(player) then
						keepOffField(player, center, radius)
					end
				end
			end
		end)
		if not ok then
			warn(`[Movement] {err}`)
		end
	end
end

return Movement
