--!strict
-- Menu admin du jeu publié, réservé aux comptes de Testers (Paul, Gwendal, BBCypher).
-- - Le menu (AdminMenu) est copié par le serveur dans le PlayerGui de ces comptes seulement : les autres joueurs ne le
--   reçoivent pas. À chaque demande, le serveur revérifie l'UserId : imiter le remote ne donne rien.
-- - Un pouvoir utilisé prive l'admin des gains de ce serveur (AdminState.used). « normal » coupe tous ses pouvoirs.
-- - Effets pour tous (gravité, géants, canons) : ce serveur seulement. Leur état est dans des attributs de
--   ReplicatedStorage (AdminGravity, AdminGiants, AdminCannons) : les menus des trois admins restent d'accord.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local TextService = game:GetService("TextService")

local AdminRules = require(script.Parent.Parent.AdminRules)
local AdminState = require(script.Parent.Parent.AdminState)
local Ballistics = require(ReplicatedStorage.Shared.Util.Ballistics)
local Bonuses = require(script.Parent.Bonuses)
local Cannons = require(script.Parent.Cannons)
local Config = require(ReplicatedStorage.Shared.Config)
local Lives = require(script.Parent.Lives)
local Net = require(ReplicatedStorage.Shared.Net)
local Place = require(ReplicatedStorage.Shared.Place)
local Round = require(script.Parent.Round)
local Testers = require(script.Parent.Parent.Testers)
local Types = require(ReplicatedStorage.Shared.Types)

local SPEED = 2.5 -- × la vitesse de marche
local LOW_GRAVITY = 60
local GIANT = 2
local BALL_SPEED = 45
local RAIN_COUNT, RAIN_HEIGHT = 16, 40
local MESSAGE_DELAY = 60 -- secondes : règle de Roblox pour un texte montré à tous

local Admin = {}

local normalGravity = workspace.Gravity
local sizes: { [Player]: number? } = {}
local lastMessage: { [number]: number } = {} -- par UserId : quitter et revenir n'efface pas le délai

local function rootOf(player: Player): BasePart?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

local function applySpeed(player: Player)
	if Place == "Match" then
		Bonuses.refresh(player) -- lit AdminState.speed
		return
	end
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.WalkSpeed = StarterPlayer.CharacterWalkSpeed * (AdminState.speed[player] or 1)
	end
end

local function applySize(player: Player)
	local character = player.Character
	local wanted = sizes[player] or (if ReplicatedStorage:GetAttribute("AdminGiants") == true then GIANT else 1)
	if character and character.Parent and math.abs(character:GetScale() - wanted) > 0.01 then
		character:ScaleTo(wanted)
		applySpeed(player) -- ScaleTo change aussi la vitesse de marche
	end
end

local function rain()
	local center, radius = Ballistics.arena()
	for _ = 1, RAIN_COUNT do
		local angle, away = math.random() * 2 * math.pi, math.sqrt(math.random()) * radius * 0.8
		local target = center + Vector3.new(math.cos(angle) * away, Config.Balls.Radius, math.sin(angle) * away)
		local turn = math.random() * 2 * math.pi
		local from = target + Vector3.new(math.cos(turn) * 12, RAIN_HEIGHT, math.sin(turn) * 12)
		Cannons.spawn("Rolling", from, (target - from).Unit, BALL_SPEED, target.Y) -- tombe, puis roule
		task.wait(0.08)
	end
end

-- Texte filtré par Roblox (obligatoire pour ce que les autres lisent), un par minute et par admin.
local function message(player: Player, text: string)
	local now = os.clock()
	if now - (lastMessage[player.UserId] or -MESSAGE_DELAY) < MESSAGE_DELAY then
		return
	end
	lastMessage[player.UserId] = now
	local ok, filtered = pcall(function()
		return TextService:FilterStringAsync(text, player.UserId):GetNonChatStringForBroadcastAsync()
	end)
	if ok then
		Net.fireAllClients("AdminShow", "message", filtered)
	else
		warn(`[Admin] message non filtré, pas affiché : {filtered}`)
	end
end

-- Pouvoirs sur soi coupés : corps, vitesse, taille, et l'anti-triche reprend.
local function backToNormal(player: Player)
	AdminState.god[player] = nil
	AdminState.free[player] = nil
	AdminState.speed[player] = nil
	sizes[player] = nil
	player:SetAttribute("AdminHidden", nil)
	applySize(player)
	applySpeed(player)
end

local handlers: { [string]: (player: Player, value: any) -> () } = {
	normal = backToNormal,
	god = function(player, on)
		AdminState.god[player] = if on then true else nil
	end,
	fly = function() end, -- le vol est fait par le menu, sur l'appareil de l'admin
	speed = function(player, on)
		AdminState.speed[player] = if on then SPEED else nil
		applySpeed(player)
	end,
	size = function(player, index)
		local size = AdminRules.sizes[index]
		sizes[player] = if size ~= 1 then size else nil
		applySize(player)
	end,
	hide = function(player, on)
		player:SetAttribute("AdminHidden", if on then true else nil)
	end,
	rain = function()
		rain()
	end,
	ball = function(player, kind: Types.BallKind)
		local root = rootOf(player)
		if root then
			local angle = math.atan2(root.CFrame.LookVector.X, root.CFrame.LookVector.Z)
			local look = Vector3.new(math.sin(angle), 0, math.cos(angle))
			local center = Ballistics.arena()
			local height = if kind == "Rolling" then Config.Balls.Radius else Config.Balls.ChestHeight
			local from = root.Position + look * 6
			Cannons.spawn(kind, Vector3.new(from.X, center.Y + height, from.Z), look, BALL_SPEED)
		end
	end,
	storm = function(player)
		player:SetAttribute("AuraStormAt", workspace:GetServerTimeNow())
		task.defer(Cannons.burst)
	end,
	phoenix = function(player)
		Net.fireAllClients("AdminShow", "phoenix", player)
	end,
	party = function(player)
		local root = rootOf(player)
		if root then
			Net.fireAllClients("AdminShow", "party", root.Position)
		end
	end,
	gravity = function(_, on)
		workspace.Gravity = if on then LOW_GRAVITY else normalGravity
		ReplicatedStorage:SetAttribute("AdminGravity", on)
	end,
	giants = function(_, on)
		ReplicatedStorage:SetAttribute("AdminGiants", on)
		for _, player in Players:GetPlayers() do
			applySize(player)
		end
	end,
	message = message,
	skip = function()
		AdminState.cupTouched = true
		Round.skip()
	end,
	cannons = function(_, stopped)
		AdminState.cannonsStopped = stopped
		AdminState.cupTouched = AdminState.cupTouched or stopped
		ReplicatedStorage:SetAttribute("AdminCannons", stopped)
	end,
	clear = function()
		task.defer(Cannons.burst)
	end,
	life = function(_, userId)
		local target = Players:GetPlayerByUserId(userId)
		if target and Round.isPlaying(target) then
			Lives.addLife(target)
		end
	end,
	join = function(player, userId)
		local target = Players:GetPlayerByUserId(userId)
		local root = target and rootOf(target)
		local character = player.Character
		if root and character and target ~= player then
			character:PivotTo(root.CFrame * CFrame.new(0, 0, 5))
		end
	end,
	kick = function(player, userId)
		local target = Players:GetPlayerByUserId(userId)
		if target and not Testers[target.UserId] then
			warn(`[Admin] {player.Name} exclut {target.Name}`)
			target:Kick("You were removed from this server by an admin.")
		end
	end,
}

-- Pouvoirs qui déplacent l'admin autrement qu'un joueur : l'anti-triche le laisse tranquille jusqu'à « normal ».
local FREE = { fly = true, speed = true, size = true, join = true }

local function onRequest(player: Player, name: string, value: any)
	if not Testers[player.UserId] then
		return
	end
	local action = AdminRules.actions[name]
	if action.match and Place ~= "Match" then
		return
	end
	if action.use then
		AdminState.used[player] = true
	end
	if FREE[name] then
		AdminState.free[player] = true
	end
	handlers[name](player, value)
end

local function onPlayerAdded(player: Player)
	local function onCharacter()
		applySize(player)
		if AdminState.speed[player] then
			applySpeed(player)
		end
	end
	player.CharacterAppearanceLoaded:Connect(onCharacter)
	if player.Character then
		onCharacter()
	end
	if Testers[player.UserId] then
		local menu = script.Parent.Parent.AdminMenu:Clone()
		menu.Parent = player:WaitForChild("PlayerGui")
	end
end

-- Plus aucun admin sur le serveur : personne ne pourrait couper les effets pour tous.
local function calmDown()
	for _, player in Players:GetPlayers() do
		if Testers[player.UserId] then
			return
		end
	end
	for _, name in { "gravity", "giants", "cannons" } do
		handlers[name](nil :: any, false)
	end
end

function Admin.init()
	Round.onPhaseChanged(function(_, state)
		if state.phase == "Starting" then
			AdminState.cupTouched = AdminState.cannonsStopped
		end
	end)
	Net.on("Admin", AdminRules.valid, onRequest)
end

function Admin.start()
	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerAdded, player)
	end
	Players.PlayerRemoving:Connect(function(player)
		if Testers[player.UserId] then
			task.defer(calmDown)
		end
		sizes[player] = nil
		AdminState.god[player] = nil
		AdminState.free[player] = nil
		AdminState.speed[player] = nil
		task.delay(5, function() -- après les systèmes qui comptent sa Coupe à son départ
			AdminState.used[player] = nil
		end)
	end)
end

return Admin
