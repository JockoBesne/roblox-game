--!strict
-- Lancers depuis la tribune et pronostic du gagnant (issue #248 ; règles : Shared/Util/TribuneRules).
-- - Un joueur qui ne joue plus (éliminé ou arrivé en cours de Coupe) tire au sort, une fois par arène, une balle
--   et sa rareté (le nombre de lancers). Il vise un point : le serveur le ramène dans l'arène et décide de tout.
-- - Zones au sol (Slow, Ice, Fire) et éclats (Frag, Systems/Cannons.scatter). Fin de vague : tout disparaît.
--   La glissade de la glace est faite par le client (il contrôle sa physique) ; le serveur compte seulement.
-- - Pronostic : un par Coupe, juste si le joueur choisi est parmi les gagnants.
-- - Signaux pour les succès : hit (lanceur : un joueur gêné, une fois par lancer), predicted (pronostic juste).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Ballistics = require(ReplicatedStorage.Shared.Util.Ballistics)
local Check = require(ReplicatedStorage.Shared.Util.Check)
local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)
local Signal = require(ReplicatedStorage.Shared.Util.Signal)
local TribuneRules = require(ReplicatedStorage.Shared.Util.TribuneRules)
local Types = require(ReplicatedStorage.Shared.Types)
local Bonuses = require(script.Parent.Bonuses)
local Cannons = require(script.Parent.Cannons)
local Combo = require(script.Parent.Combo)
local Lives = require(script.Parent.Lives)
local Round = require(script.Parent.Round)
local RoundRules = require(script.Parent.Round.RoundRules)

local TICK = 0.1

type Zone = {
	kind: string,
	at: Vector3,
	landsAt: number,
	endsAt: number,
	owner: Player,
	hit: { [Player]: true },
}

local Tribune = {
	Place = "Match", -- partie seulement (Shared/Bootstrap)
	hit = Signal.new() :: Signal.Signal<Player>,
	predicted = Signal.new() :: Signal.Signal<Player>,
}

local zones: { Zone } = {}
local readyAt: { [Player]: number } = {} -- prochain lancer permis
local lastOut: Player? = nil -- dernier éliminé : le gagnant si personne ne survit

local function watching(player: Player): boolean
	return Round.getState().phase == "Wave" and player:GetAttribute("Alive") == false
end

local function rootOf(player: Player): BasePart?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

local function playing(): { Player }
	local list = {}
	for _, player in Players:GetPlayers() do
		if Round.isPlaying(player) then
			table.insert(list, player)
		end
	end
	return list
end

-- Un joueur gêné par un lancer : compté une fois par lancer, si le lanceur est encore là.
local function annoy(zone: Zone, player: Player)
	if not zone.hit[player] then
		zone.hit[player] = true
		if zone.owner.Parent then
			Tribune.hit.fire(zone.owner)
		end
	end
end

local function setSlowed(player: Player, slowed: boolean)
	if (player:GetAttribute("Slowed") == true) ~= slowed then
		player:SetAttribute("Slowed", slowed)
		Bonuses.refresh(player)
	end
end

local function tick()
	local now = workspace:GetServerTimeNow()
	local t = Config.Tribune
	local slowed: { [Player]: true } = {}
	local targets = playing()
	for i = #zones, 1, -1 do
		local zone = zones[i]
		if now >= zone.endsAt then
			table.remove(zones, i)
			if zone.kind == "Frag" then
				Cannons.scatter(zone.at, t.FragCount, t.FragSpeed, zone.owner)
			end
			continue
		end
		-- Frag : un simple avertissement jusqu'à l'éclatement. Feu : il s'allume d'abord.
		if zone.kind == "Frag" or now < zone.landsAt + (if zone.kind == "Fire" then t.FireIgnite else 0) then
			continue
		end
		for _, player in targets do
			local root = rootOf(player)
			if not (root and TribuneRules.inside(root.Position, zone.at)) then
				continue
			end
			if zone.kind == "Fire" then
				if not zone.hit[player] and Lives.hit(player) then
					Combo.hit(player)
					annoy(zone, player)
				end
			else
				annoy(zone, player)
				if zone.kind == "Slow" then
					slowed[player] = true
				end
			end
		end
	end
	for _, player in Players:GetPlayers() do
		setSlowed(player, slowed[player] == true)
	end
end

local function onDraw(player: Player)
	if not watching(player) or player:GetAttribute("Drawn") == true then
		return
	end
	local kind = TribuneRules.draw(math.random())
	local rarity = TribuneRules.drawRarity(math.random())
	player:SetAttribute("Drawn", true)
	player:SetAttribute("ThrowsLeft", (Config.Tribune.Rarities :: any)[rarity].Throws)
	player:SetAttribute("BallRarity", rarity)
	player:SetAttribute("HeldBall", kind) -- en dernier : c'est lui qui lance le tirage à l'écran
	readyAt[player] = workspace:GetServerTimeNow() + TribuneRules.drawTime(rarity)
end

local function onThrow(player: Player, point: Vector3)
	local kind = player:GetAttribute("HeldBall")
	local left = player:GetAttribute("ThrowsLeft")
	local root = rootOf(player)
	local now = workspace:GetServerTimeNow()
	if not (watching(player) and root and typeof(kind) == "string" and kind ~= "" and typeof(left) == "number") then
		return
	end
	if left < 1 or now < (readyAt[player] or 0) then
		return
	end
	local center, radius = Ballistics.arena()
	local at = TribuneRules.clamp(point, center, radius)
	local taken = {}
	for _, zone in zones do
		table.insert(taken, zone.at)
	end
	if not TribuneRules.canPlace(taken, at) then
		return -- le lancer est gardé
	end
	local t = Config.Tribune
	local landsAt = now + t.FlightTime
	table.insert(zones, {
		kind = kind,
		at = at,
		landsAt = landsAt,
		endsAt = landsAt + (if kind == "Frag" then t.FragWarn else t.ZoneTime),
		owner = player,
		hit = {},
	})
	readyAt[player] = now + t.Cooldown
	player:SetAttribute("ThrowsLeft", left - 1)
	if left <= 1 then
		player:SetAttribute("HeldBall", "")
	end
	local message: Types.TribuneThrown = { kind = kind, from = root.Position, at = at, landsAt = landsAt }
	Net.fireAllClients("TribuneThrown", message)
end

local function onPredict(player: Player, userId: number)
	if not RoundRules.isRunning(Round.getState().phase) or player:GetAttribute("Alive") ~= false then
		return
	end
	if player:GetAttribute("Prediction") ~= 0 then
		return
	end
	local alive = playing()
	local chosen = Players:GetPlayerByUserId(userId)
	if #alive >= 2 and chosen and table.find(alive, chosen) then
		player:SetAttribute("Prediction", userId)
	end
end

-- Nouvelle arène ou nouvelle Coupe : la balle en main est perdue, on peut tirer à nouveau.
local function resetDraw(player: Player)
	player:SetAttribute("Drawn", false)
	player:SetAttribute("HeldBall", "")
	player:SetAttribute("ThrowsLeft", 0)
end

local function payPredictions(won: boolean)
	local winners: { [number]: true } = {}
	if won then
		for _, player in playing() do
			winners[player.UserId] = true
		end
	elseif lastOut then
		winners[lastOut.UserId] = true
	end
	for _, player in Players:GetPlayers() do
		local prediction = player:GetAttribute("Prediction")
		if typeof(prediction) == "number" and winners[prediction] then
			Tribune.predicted.fire(player)
		end
	end
end

local function onPhaseChanged(previous: RoundRules.State, state: RoundRules.State)
	if previous.phase == "Wave" then
		table.clear(zones)
		for _, player in Players:GetPlayers() do
			setSlowed(player, false)
		end
	end
	if state.phase == "Starting" or state.arena ~= previous.arena then
		for _, player in Players:GetPlayers() do
			resetDraw(player)
			if state.phase == "Starting" then
				player:SetAttribute("Prediction", 0)
			end
		end
		if state.phase == "Starting" then
			lastOut = nil
		end
	elseif state.phase == "End" then
		payPredictions(state.won)
	end
end

function Tribune.init()
	local function onPlayerAdded(player: Player)
		resetDraw(player)
		player:SetAttribute("Prediction", 0)
		player:SetAttribute("Slowed", false)
	end
	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, player in Players:GetPlayers() do
		onPlayerAdded(player)
	end
	Players.PlayerRemoving:Connect(function(player)
		readyAt[player] = nil
		if player:GetAttribute("Alive") == true then
			lastOut = nil
		end
	end)
	Round.onPhaseChanged(onPhaseChanged)
	Lives.hitTaken.connect(function(player)
		if player:GetAttribute("Alive") == false then
			lastOut = player
		end
	end)
	Cannons.thrownHit.connect(function(thrower)
		if thrower.Parent then
			Tribune.hit.fire(thrower)
		end
	end)
	Net.on("DrawBall", Check.none, onDraw)
	Net.on("ThrowBall", function(point: unknown)
		return Check.vector3(point, 1e5)
	end, onThrow)
	Net.on("Predict", function(userId: unknown)
		return type(userId) == "number" and userId % 1 == 0
	end, onPredict)
end

function Tribune.start()
	while true do
		task.wait(TICK)
		local ok, err = pcall(function()
			tick()
		end)
		if not ok then
			warn(`[Tribune] {err}`)
		end
	end
end

return Tribune
