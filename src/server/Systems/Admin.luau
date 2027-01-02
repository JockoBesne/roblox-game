--!strict
-- Menu admin du jeu publié, réservé aux comptes de Testers (Paul, Gwendal, BBCypher).
-- - Le menu (AdminMenu) est copié par le serveur dans le PlayerGui de ces comptes seulement : les autres joueurs ne le
--   reçoivent pas. À chaque demande, le serveur revérifie l'UserId : imiter le remote ne donne rien.
-- - Deux modes. Joueur : aucun pouvoir, tout compte comme pour les autres. Admin : les pouvoirs, mais la partie en cours et
--   celles qui suivent sont annulées pour lui (AdminState.used), jusqu'à la première commencée en mode joueur. Le mode
--   suit l'admin du hub à la partie (sauvegarde, AdminMode). Attributs AdminMode et AdminCancelled sur le Player : pour
--   l'affichage du menu seulement, le serveur ne se fie qu'à AdminState. Le niveau dit le mode à tous : 500 en admin,
--   le sien en joueur (Systems/PlayerData), qu'il peut choisir ici.
-- - Effets pour tous (gravité, géants, canons) : ce serveur seulement. Leur état est dans des attributs de
--   ReplicatedStorage (AdminGravity, AdminGiants, AdminCannons) : les menus des trois admins restent d'accord.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local TextChatService = game:GetService("TextChatService")
local TextService = game:GetService("TextService")

local AdminRules = require(script.Parent.Parent.AdminRules)
local AdminState = require(script.Parent.Parent.AdminState)
local Ballistics = require(ReplicatedStorage.Shared.Util.Ballistics)
local Bonuses = require(script.Parent.Bonuses)
local Cannons = require(script.Parent.Cannons)
local Config = require(ReplicatedStorage.Shared.Config)
local Combo = require(script.Parent.Combo)
local DailyRules = require(script.Parent.Daily.DailyRules)
local Level = require(ReplicatedStorage.Shared.Util.Level)
local Lives = require(script.Parent.Lives)
local Movement = require(script.Parent.Movement)
local Net = require(ReplicatedStorage.Shared.Net)
local Place = require(ReplicatedStorage.Shared.Place)
local PlayerData = require(script.Parent.PlayerData)
local Round = require(script.Parent.Round)
local Testers = require(script.Parent.Parent.Testers)
local Types = require(ReplicatedStorage.Shared.Types)

local SPEED = 2.5 -- × la vitesse de marche
local LOW_GRAVITY = 60
local GIANT = 2
local BALL_SPEED = 45
local RAIN_COUNT, RAIN_HEIGHT = 16, 40
local BAN_TIME = 24 * 3600 -- secondes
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

-- Pièces pour tous les joueurs du serveur. AdminCoinsAt : fin de l'attente avant le prochain envoi (affichée par le menu).
local function giveCoins(player: Player, amount: number)
	local now = workspace:GetServerTimeNow()
	local free = ReplicatedStorage:GetAttribute("AdminCoinsAt")
	if typeof(free) == "number" and now < free then
		return
	end
	ReplicatedStorage:SetAttribute("AdminCoinsAt", now + AdminRules.coinsDelay)
	warn(`[Admin] {player.Name} donne {amount} pièces à {#Players:GetPlayers()} joueur(s)`)
	for _, each in Players:GetPlayers() do
		PlayerData.addCoins(each, amount, "Admin")
	end
	Net.fireAllClients("AdminShow", "coins", amount)
end

-- Muet dans tous les canaux du chat, jusqu'à ce qu'il quitte ce serveur ou qu'on lui rende la parole.
local function setMuted(target: Player, muted: boolean)
	target:SetAttribute("AdminMuted", if muted then true else nil)
	for _, source in TextChatService:GetDescendants() do
		if source:IsA("TextSource") and source.UserId == target.UserId then
			source.CanSend = not muted
		end
	end
end

-- Joueur visé par une sanction : jamais un admin.
local function offender(userId: number): Player?
	return if Testers[userId] then nil else Players:GetPlayerByUserId(userId)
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
	bring = function(player, userId)
		local target = Players:GetPlayerByUserId(userId)
		local root = rootOf(player)
		local character = target and target.Character
		if target and root and character and target ~= player then
			if Place == "Match" then
				Movement.moved(target)
			end
			character:PivotTo(root.CFrame * CFrame.new(0, 0, -5))
		end
	end,
	mute = function(player, userId)
		local target = offender(userId)
		if target then
			local muted = target:GetAttribute("AdminMuted") ~= true
			warn(`[Admin] {player.Name} : {target.Name} muet = {muted}`)
			setMuted(target, muted)
		end
	end,
	-- Exclu de tout le jeu (hub et parties) pendant BAN_TIME. Se lève avant dans le Creator Hub.
	ban = function(player, userId)
		local target = offender(userId)
		if not target then
			return
		end
		warn(`[Admin] {player.Name} bannit {target.Name}`)
		local ok, err = pcall(function()
			Players:BanAsync({
				UserIds = { userId },
				ApplyToUniverse = true,
				Duration = BAN_TIME,
				DisplayReason = "You were banned for 1 day by an admin.",
				PrivateReason = `Menu admin : {player.Name}`,
				ExcludeAltAccounts = true, -- sinon un frère ou une sœur sur le même appareil serait banni aussi
			})
		end)
		if not ok then
			warn(`[Admin] bannissement refusé, simple exclusion : {err}`)
		end
		target:Kick("You were removed from this server by an admin.")
	end,
	coins = giveCoins,
	level = function(player, level)
		PlayerData.apply(player, function(data)
			data.XP = Level.xpAt(level)
			return true
		end)
	end,
	-- 0 : tuto à refaire comme un nouveau joueur ; 2 : visite des portails. La suite se joue chez lui (Controllers/Admin).
	tutorial = function(player, stage)
		PlayerData.apply(player, function(data)
			data.Tutorial = stage
			return true
		end)
	end,
	daily = function(player)
		PlayerData.apply(player, function(data)
			data.Gift.Last = 0
			data.Challenges = DailyRules.emptyChallenges() -- tirés de nouveau par Systems/Daily
			return true
		end)
	end,
	hit = function(player)
		if Lives.hit(player) then
			Combo.hit(player) -- comme une vraie balle (Systems/Cannons)
		end
	end,
	card = function(player, id)
		Bonuses.give(player, id)
	end,
	nocards = function(player)
		Bonuses.clear(player)
	end,
	jump = function(_, wave)
		AdminState.cupTouched = true
		AdminState.jumped = true
		Round.jump(wave)
	end,
	kick = function(player, userId)
		local target = offender(userId)
		if target then
			warn(`[Admin] {player.Name} exclut {target.Name}`)
			target:Kick("You were removed from this server by an admin.")
		end
	end,
}

-- Plus personne en mode admin sur le serveur : les effets pour tous s'arrêtent, ils fausseraient les parties.
local function calmDown()
	if next(AdminState.admin) then
		return
	end
	for _, name in { "gravity", "giants", "cannons" } do
		handlers[name](nil :: any, false)
	end
end

-- `starting` : une partie commence, celle d'avant ne retient plus rien.
local function setCancelled(player: Player, starting: boolean)
	local admin = AdminState.admin[player] == true
	local phase = Round.getState().phase -- au hub : Lobby
	local running = not starting and phase ~= "Lobby" and phase ~= "Free" and phase ~= "End"
	local cancelled = AdminRules.cancelled(AdminState.used[player] == true, admin, running)
	AdminState.used[player] = if cancelled then true else nil
	player:SetAttribute("AdminMode", if admin then true else nil)
	player:SetAttribute("AdminCancelled", if cancelled then true else nil)
end

local function setMode(player: Player, admin: boolean)
	local was = AdminState.admin[player] == true
	AdminState.admin[player] = if admin then true else nil
	if was and not admin then
		backToNormal(player)
		calmDown()
	end
	setCancelled(player, false)
	PlayerData.republish(player) -- niveau affiché
end

-- Par la sauvegarde : une demande faite pendant le chargement passe après la lecture du mode gardé (onPlayerAdded).
handlers.mode = function(player, admin)
	local downUntil = player:GetAttribute("ReviveUntil")
	if admin and typeof(downUntil) == "number" and downUntil > 0 then
		return -- à terre, seconde chance proposée : la manche attend d'abord sa réponse (Systems/Revive)
	end
	PlayerData.update(player, function(data)
		data.AdminMode = admin
		setMode(player, admin)
	end)
end

-- Pouvoirs qui déplacent l'admin autrement qu'un joueur : l'anti-triche le laisse tranquille jusqu'au mode joueur.
local FREE = { fly = true, speed = true, size = true, join = true }

local function onRequest(player: Player, name: string, value: any)
	local tester, admin = Testers[player.UserId] == true, AdminState.admin[player] == true
	if not AdminRules.allowed(name, tester, admin, Place == "Match") then
		return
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
		PlayerData.update(player, function(data)
			setMode(player, data.AdminMode)
		end)
	end
end

function Admin.init()
	Round.onPhaseChanged(function(_, state)
		if state.phase == "Starting" then
			AdminState.cupTouched = AdminState.cannonsStopped
			AdminState.jumped = false
			for _, player in Players:GetPlayers() do
				setCancelled(player, true)
			end
		end
	end)
	Net.on("Admin", AdminRules.valid, onRequest)
end

function Admin.start()
	-- Canal de chat ouvert après coup (message privé) : un muet le reste.
	TextChatService.DescendantAdded:Connect(function(source)
		local player = source:IsA("TextSource") and Players:GetPlayerByUserId(source.UserId)
		if player and player:GetAttribute("AdminMuted") == true then
			setMuted(player, true)
		end
	end)
	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerAdded, player)
	end
	Players.PlayerRemoving:Connect(function(player)
		if AdminState.admin[player] then
			AdminState.admin[player] = nil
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
