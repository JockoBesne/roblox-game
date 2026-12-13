--!strict
-- File d'attente du hub (#130) : on entre dans le portail PLAY NOW (Workspace.Hub.PlayNow.Zone, contrat #129),
-- on attend Config.Queue.Duration secondes ou que la file soit pleine, puis tout le groupe part ensemble dans une
-- partie neuve (serveur réservé de la place de partie, Config.Places.Match).
-- - Un joueur revenu d'une partie par « Rejouer » (données de téléportation { queue = true }) entre directement
--   dans la file. Ces données viennent du client et peuvent être truquées : elles ne donnent rien de plus que
--   d'entrer dans le portail.
-- - Attributs (voir Types.luau) : QueueCount et QueueEndsAt sur ReplicatedStorage, InQueue sur chaque Player.
-- - LeaveQueue (bouton « Quitter ») : sort de la file et ramène le joueur au point d'arrivée, hors du portail.
-- Tant que la carte du hub n'a pas de portail, une zone provisoire est posée au centre (à retirer avec #129).

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Check = require(ReplicatedStorage.Shared.Util.Check)
local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)
local QueueRules = require(script.QueueRules)
local Travel = require(script.Parent.Parent.Travel)

local TICK = 0.25 -- secondes entre deux vérifications du départ

local Queue = { Place = "Hub" } -- hub seulement (Shared/Bootstrap)

local state = QueueRules.new()
-- En route vers une partie : encore sur ce serveur quelques secondes, souvent toujours dans le portail. Pas de
-- nouvelle file pour eux (sinon deux départs) ; libérés si le départ rate (Travel.onFailed).
local departing: { [Player]: true } = {}

local function now(): number
	return workspace:GetServerTimeNow()
end

local function publish()
	ReplicatedStorage:SetAttribute("QueueCount", #state.members)
	ReplicatedStorage:SetAttribute("QueueEndsAt", state.endsAt or 0)
end

local function join(player: Player)
	if not departing[player] and QueueRules.join(state, player, now()) then
		player:SetAttribute("InQueue", true)
		publish()
	end
end

local function leave(player: Player)
	if QueueRules.leave(state, player) then
		player:SetAttribute("InQueue", false)
		publish()
	end
end

-- Le portail de la carte, ou une zone provisoire tant que la carte du hub ne l'a pas.
local function findZone(): BasePart
	local hub = workspace:FindFirstChild("Hub")
	local portal = hub and hub:FindFirstChild("PlayNow")
	local zone = portal and portal:FindFirstChild("Zone")
	if zone and zone:IsA("BasePart") then
		return zone
	end
	warn("[Queue] pas de Workspace.Hub.PlayNow.Zone (#129) : zone provisoire")
	local part = Instance.new("Part")
	part.Name = "QueueZoneProvisoire"
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = true
	part.Material = Enum.Material.Neon
	part.Color = Color3.fromRGB(90, 255, 140)
	part.Transparency = 0.5
	part.Size = Vector3.new(8, 1, 8)
	part.Position = Vector3.new(0, 0.5, 20)
	part.Parent = workspace
	return part
end

-- Point d'arrivée du hub, hors du portail ; à défaut, 12 studs devant le portail.
local function backOut(player: Player, zone: BasePart)
	local character = player.Character
	if not character then
		return
	end
	local hub = workspace:FindFirstChild("Hub")
	local spawn = hub and hub:FindFirstChild("Spawn")
	local target = if spawn and spawn:IsA("BasePart")
		then spawn.CFrame + Vector3.new(0, 3, 0)
		else zone.CFrame * CFrame.new(0, 3, -12)
	character:PivotTo(target)
end

function Queue.init()
	local zone = findZone()
	zone.Touched:Connect(function(hit)
		local player = Players:GetPlayerFromCharacter(hit.Parent)
		local humanoid = hit.Parent and hit.Parent:FindFirstChildOfClass("Humanoid")
		if player and humanoid and humanoid.Health > 0 then
			join(player)
		end
	end)

	Net.on("LeaveQueue", Check.none, function(player)
		if player:GetAttribute("InQueue") == true then
			leave(player)
			backOut(player, zone)
		end
	end, { rate = 1, burst = 2 })

	local function onJoined(player: Player)
		local data: any = player:GetJoinData().TeleportData
		if typeof(data) == "table" and data.queue == true then
			join(player)
		end
	end
	Players.PlayerAdded:Connect(onJoined)
	for _, player in Players:GetPlayers() do
		onJoined(player)
	end
	Players.PlayerRemoving:Connect(function(player)
		leave(player)
		departing[player] = nil
	end)
	Travel.onFailed(function(player)
		departing[player] = nil
	end)
	publish()
end

function Queue.start()
	while true do
		task.wait(TICK)
		if QueueRules.due(state, now()) then
			local group: { Player } = QueueRules.take(state)
			for _, player in group do
				player:SetAttribute("InQueue", false)
				departing[player] = true
			end
			publish()
			-- Un identifiant neuf = un serveur de partie neuf, réservé à ce groupe.
			local options = Instance.new("TeleportOptions")
			options.ReservedServerId = HttpService:GenerateGUID(false)
			options:SetTeleportData({ group = #group }) -- la partie démarre dès que tout le groupe est là
			Travel.send(Config.Places.Match, group, options, "départ de la file")
		end
	end
end

return Queue
