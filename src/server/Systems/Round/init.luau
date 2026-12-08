--!strict
-- Déroulé d'une manche (GAME.md, section 4) : applique RoundRules au jeu.
-- - Publie l'état dans les attributs de ReplicatedStorage (Phase, Wave, EndsAt) : voir Types.luau.
-- - Au départ, les joueurs présents jouent la manche (attribut Alive = true) et vont sur Arena.SpawnPoints.
-- - Un joueur éliminé (Alive passe à false, écrit par le système des vies) ou arrivé en cours de manche va
--   en tribune (Arena.Tribune.TribuneSpawn). Retour à Lobby.LobbySpawn après le récap.
-- Sans arène dans la place (issue #16), la manche se déroule sans téléportation.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local RoundRules = require(script.RoundRules)

local TICK = 0.1 -- secondes entre deux vérifications
local LIFT = Vector3.new(0, 3, 0) -- pose le personnage au-dessus du point, pas dedans

local Round = {}

local state: RoundRules.State = RoundRules.initial()
local spawnIndex: { [Player]: number } = {} -- joueurs de la manche en cours → leur point de départ

-- Part trouvée par un chemin de noms depuis Workspace, ou nil si la carte ne l'a pas (encore).
local function findPart(...: string): BasePart?
	local node: Instance? = workspace
	for _, name in { ... } do
		node = node and node:FindFirstChild(name)
	end
	return if node and node:IsA("BasePart") then node else nil
end

local function arenaSpawns(): { BasePart }
	local folder = workspace:FindFirstChild("Arena")
	folder = folder and folder:FindFirstChild("SpawnPoints")
	local parts = {}
	if folder then
		for _, child in folder:GetChildren() do
			if child:IsA("BasePart") then
				table.insert(parts, child)
			end
		end
		table.sort(parts, function(a, b)
			return a.Name < b.Name
		end)
	end
	return parts
end

local function moveTo(player: Player, target: BasePart?)
	local character = player.Character
	if target and character then
		character:PivotTo(target.CFrame + LIFT)
	end
end

-- Où le joueur doit être maintenant (nil = là où Roblox le fait apparaître : la salle d'attente).
local function placeFor(player: Player): BasePart?
	if not RoundRules.isRunning(state.phase) then
		return nil
	end
	local index = spawnIndex[player]
	if index and player:GetAttribute("Alive") == true then
		local spawns = arenaSpawns()
		return if #spawns > 0 then spawns[(index - 1) % #spawns + 1] else nil
	end
	return findPart("Arena", "Tribune", "TribuneSpawn")
end

local function aliveCount(): number
	local count = 0
	for player in spawnIndex do
		if player:GetAttribute("Alive") == true then
			count += 1
		end
	end
	return count
end

local function onPhaseChanged(previous: RoundRules.State)
	if state.phase == "Starting" then
		spawnIndex = {}
		for index, player in Players:GetPlayers() do
			spawnIndex[player] = index
			player:SetAttribute("Alive", true)
			moveTo(player, placeFor(player))
		end
	elseif state.phase == "Lobby" and previous.phase == "End" then
		spawnIndex = {}
		local lobby = findPart("Lobby", "LobbySpawn")
		for _, player in Players:GetPlayers() do
			player:SetAttribute("Alive", false)
			moveTo(player, lobby)
		end
	end
end

local function apply(nextState: RoundRules.State)
	if nextState == state then
		return
	end
	local previous = state
	state = nextState
	ReplicatedStorage:SetAttribute("Wave", state.wave)
	ReplicatedStorage:SetAttribute("EndsAt", state.endsAt)
	ReplicatedStorage:SetAttribute("Phase", state.phase) -- en dernier : Wave et EndsAt sont déjà à jour
	if state.phase ~= previous.phase then
		onPhaseChanged(previous)
	end
end

local function onPlayerAdded(player: Player)
	player:SetAttribute("Alive", false) -- arrivé en cours de manche : spectateur jusqu'à la suivante
	player.CharacterAdded:Connect(function(character)
		-- Réapparition (chute, reset) pendant une manche : on le remet à sa place.
		character:WaitForChild("HumanoidRootPart", 5)
		task.defer(moveTo, player, placeFor(player))
	end)
	player:GetAttributeChangedSignal("Alive"):Connect(function()
		if player:GetAttribute("Alive") == false and RoundRules.isRunning(state.phase) then
			moveTo(player, placeFor(player)) -- éliminé : en tribune
		end
	end)
end

function Round.init()
	ReplicatedStorage:SetAttribute("Wave", state.wave)
	ReplicatedStorage:SetAttribute("EndsAt", state.endsAt)
	ReplicatedStorage:SetAttribute("Phase", state.phase)
	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, player in Players:GetPlayers() do
		onPlayerAdded(player)
	end
	Players.PlayerRemoving:Connect(function(player)
		spawnIndex[player] = nil
	end)
end

function Round.start()
	while true do
		local counts = { players = #Players:GetPlayers(), alive = aliveCount() }
		apply(RoundRules.step(state, workspace:GetServerTimeNow(), counts))
		task.wait(TICK)
	end
end

-- Phase en cours, pour les autres systèmes (canons, bonus…).
function Round.getState(): RoundRules.State
	return state
end

return Round
