--!strict
-- File d'attente du hub (#130) : on entre dans le portail PLAY NOW (Workspace.Hub.PlayNow.Zone, contrat #129),
-- on attend Config.Queue.Duration secondes ou que la file soit pleine, puis tout le groupe part ensemble dans une
-- partie neuve (serveur réservé de la place de partie, Config.Places.Match).
-- - La file est COMMUNE à tous les serveurs du hub : un ticket partagé (Queue/Ticket) rangé dans une MemoryStore.
--   Chaque serveur y inscrit ses joueurs, et à la fin du compte à rebours chacun envoie les siens vers le même
--   serveur réservé (l'id du ticket). Si la MemoryStore ne répond pas, la file reste locale à ce serveur.
-- - Première Coupe d'un nouveau joueur : il rejoint la file déjà ouverte, sinon il part seul au bout de
--   Config.Queue.FirstDuration, avec un ticket à lui (hors MemoryStore). Un ami sur ce serveur (FriendBoost) :
--   la file qu'il ouvre dure Config.Queue.FriendDuration, pour ne pas les séparer, première Coupe ou non.
-- - Un joueur revenu d'une partie par « Rejouer » (données de téléportation { queue = true }) entre directement
--   dans la file. Ces données viennent du client et peuvent être truquées : elles ne donnent rien de plus que
--   d'entrer dans le portail.
-- - Attributs (voir Types.luau) : InQueue, QueueCount et QueueEndsAt sur chaque Player.
-- - PlayAgain (bouton du récap au retour d'une Coupe) : entre dans la file, comme le portail.
-- - LeaveQueue (bouton « Quitter ») : sort de la file et ramène le joueur au point d'arrivée, hors du portail.
-- Tant que la carte du hub n'a pas de portail, une zone provisoire est posée au centre (à retirer avec #129).

local HttpService = game:GetService("HttpService")
local MemoryStoreService = game:GetService("MemoryStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Check = require(ReplicatedStorage.Shared.Util.Check)
local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)
local Ticket = require(script.Ticket)
local Analytics = require(script.Parent.Parent.Analytics)
local Travel = require(script.Parent.Parent.Travel)
local PlayerData = require(script.Parent.PlayerData)

type Ticket = Ticket.Ticket

local TICK = 0.25 -- secondes entre deux vérifications du départ
local POLL = 1 -- secondes entre deux lectures du ticket commun, tant qu'il y a des joueurs dans la file ici
local KEY = "open" -- le ticket ouvert, dans la MemoryStore
local EXPIRATION = Config.Queue.Duration + 60 -- secondes : un ticket oublié disparaît tout seul

local Queue = { Place = "Hub" } -- hub seulement (Shared/Bootstrap)

-- Obtenue à la première utilisation, jamais au chargement : Bootstrap charge tous les modules, même ceux d'une autre
-- place, et une copie locale (.rbxl non publié) refuse la MemoryStore (#167).
local store: MemoryStoreSortedMap? = nil
local function getStore(): MemoryStoreSortedMap
	if not store then
		store = MemoryStoreService:GetSortedMap("HubQueue")
	end
	return store :: MemoryStoreSortedMap
end
local tickets: { [Player]: Ticket } = {} -- joueurs de CE serveur dans la file, et leur ticket
local joining: { [Player]: true } = {} -- inscription en cours (la MemoryStore répond en différé)
-- En route vers une partie : encore sur ce serveur quelques secondes, souvent toujours dans le portail. Pas de
-- nouvelle file pour eux (sinon deux départs) ; libérés si le départ rate (Travel.onFailed).
local departing: { [Player]: true } = {}
local queued: { [Player]: true } = {} -- partis par la file (pas par TrainingGate) : à prévenir si ça rate

-- Le bandeau du hub (Controllers/QueueView) affiche « le départ a raté ».
local function warnFailed(player: Player)
	player:SetAttribute("TravelFailedAt", workspace:GetServerTimeNow())
end

local function now(): number
	return workspace:GetServerTimeNow()
end

local function asTicket(value: any): Ticket?
	if
		typeof(value) == "table"
		and typeof(value.id) == "string"
		and typeof(value.endsAt) == "number"
		and math.abs(value.endsAt - now()) < 600 -- refuse NaN, inf et les valeurs absurdes
		and typeof(value.count) == "number"
	then
		return { id = value.id, endsAt = value.endsAt, count = value.count, prev = asTicket(value.prev) }
	end
	return nil
end

-- Modifie le ticket commun ; nil si la MemoryStore ne répond pas ou si rien n'a changé.
local function update(transform: (Ticket?) -> Ticket?): Ticket?
	local ok, result = pcall(function()
		return getStore():UpdateAsync(KEY, function(old)
			return transform(asTicket(old))
		end, EXPIRATION)
	end)
	if not ok then
		warn("[Queue] MemoryStore indisponible :", result)
		return nil
	end
	return asTicket(result)
end

-- Chaque joueur connaît SON ticket : pendant les dernières secondes d'un groupe, le suivant se remplit déjà.
local function publish()
	for player, ticket in tickets do
		player:SetAttribute("QueueCount", ticket.count)
		player:SetAttribute("QueueEndsAt", ticket.endsAt)
	end
end

local function leave(player: Player)
	local ticket = tickets[player]
	if not ticket then
		return
	end
	tickets[player] = nil
	player:SetAttribute("InQueue", false)
	update(function(old)
		return Ticket.leave(old, now(), ticket.id)
	end)
	publish()
end

local function join(player: Player)
	if departing[player] or tickets[player] or joining[player] then
		return
	end
	if player:GetAttribute("Tutorial") == 0 then
		return -- nouveau joueur : le portail lance d'abord le tuto (Controllers/Tutorial)
	end
	joining[player] = true
	local newId = HttpService:GenerateGUID(false) -- un id neuf = un serveur de partie neuf, s'il faut un ticket neuf
	local friend = player:GetAttribute("FriendBoost") == true
	local alone = not friend and player:GetAttribute("Tutorial") == 1 -- première Coupe
	local q = Config.Queue
	local duration = if friend then q.FriendDuration elseif alone then q.FirstDuration else q.Duration
	local ticket = update(function(old)
		if alone and not Ticket.open(old, now()) then
			return nil -- rien à rejoindre : le ticket commun ne change pas
		end
		return Ticket.join(old, now(), newId, duration)
	end) or Ticket.join(nil, now(), newId, duration) -- ticket local
	joining[player] = nil
	tickets[player] = ticket
	publish() -- avant InQueue : l'écran a déjà la bonne heure
	player:SetAttribute("InQueue", true)
	Analytics.onboarding(player, "FileAttente")
	if player.Parent ~= Players or departing[player] then -- parti, ou réservé par un portail d'arène (Queue.hold)
		leave(player)
	end
end

-- Réserve le joueur pour un autre départ (Systems/TrainingGate) : il sort de la file s'il y était (son dernier choix
-- l'emporte), et elle ne le prend plus. Faux s'il est déjà en partance. Libéré par Queue.release, ou si le départ rate
-- (Travel.onFailed).
function Queue.hold(player: Player): boolean
	if departing[player] then
		return false
	end
	departing[player] = true
	task.spawn(leave, player) -- la MemoryStore répond en différé : le départ ne l'attend pas
	return true
end

function Queue.release(player: Player)
	departing[player] = nil
end

-- Relit le ticket commun : les autres serveurs du hub ont pu ajouter des joueurs ou le remplir (départ immédiat).
local function poll()
	local ok, value = pcall(function()
		return getStore():GetAsync(KEY)
	end)
	local fresh = if ok then asTicket(value) else nil
	if not fresh then
		return
	end
	local prev = fresh.prev
	for player, ticket in tickets do
		if ticket.id == fresh.id then
			tickets[player] = fresh
		elseif prev and ticket.id == prev.id then
			tickets[player] = prev
		end
	end
	publish()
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

-- Un contact avec le portail peut encore arriver juste après le déplacement : on attend avant de le libérer.
local function releaseSoon(player: Player)
	task.delay(1, function()
		departing[player] = nil
	end)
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

	-- Bouton « PLAY AGAIN » du récap (Controllers/HubRecap) : comme entrer dans le portail.
	Net.on("PlayAgain", Check.none, function(player)
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if humanoid and humanoid.Health > 0 then
			join(player) -- déjà dans la file ou en partance : join ne fait rien
		end
	end, { rate = 1, burst = 2 })

	Net.on("LeaveQueue", Check.none, function(player)
		if player:GetAttribute("InQueue") == true then
			backOut(player, zone) -- d'abord : sinon le portail le réinscrit pendant que la MemoryStore répond
			departing[player] = true
			releaseSoon(player) -- avant leave, qui attend la MemoryStore
			leave(player)
		end
	end, { rate = 1, burst = 2 })

	local function onJoined(player: Player)
		local data: any = player:GetJoinData().TeleportData
		if typeof(data) ~= "table" then
			return
		end
		if data.queue == true then
			-- Une fois le hub affiché : PlayerAdded arrive bien avant sur téléphone, le compte à rebours défilait pendant
			-- le chargement et le joueur repartait sans avoir vu le hub (ni pu quitter la file).
			while player.Parent == Players and player.Presence ~= Enum.PlayerPresence.Connected do
				task.wait(TICK)
			end
			if player.Parent == Players then
				join(player)
			end
		elseif data.failed == true then -- renvoyé par une partie (Systems/HubReturn)
			warnFailed(player)
		end
	end
	Players.PlayerAdded:Connect(onJoined)
	for _, player in Players:GetPlayers() do
		task.spawn(onJoined, player) -- peut attendre la fin du chargement
	end
	Players.PlayerRemoving:Connect(function(player)
		leave(player)
		departing[player] = nil
		queued[player] = nil
	end)
	Travel.onFailed(function(player)
		if not queued[player] then
			departing[player] = nil
			return
		end
		queued[player] = nil
		backOut(player, zone) -- sinon le portail le réinscrit aussitôt et cache le message
		warnFailed(player)
		releaseSoon(player)
	end)
end

function Queue.start()
	local lastPoll = 0
	while true do
		task.wait(TICK)
		if next(tickets) ~= nil and os.clock() - lastPoll >= POLL then
			lastPoll = os.clock()
			poll()
		end
		-- Joueurs dont le compte à rebours est fini, par ticket : chacun part vers le serveur réservé de son ticket.
		local groups: { [string]: { Player } } = {}
		local t = now()
		for player, ticket in tickets do
			if t >= ticket.endsAt then
				groups[ticket.id] = groups[ticket.id] or {}
				table.insert(groups[ticket.id], player)
			end
		end
		for id, group in groups do
			local total = #group
			for _, player in group do
				total = math.max(total, tickets[player].count) -- joueurs de tous les serveurs du hub
				tickets[player] = nil
				player:SetAttribute("InQueue", false)
				departing[player] = true
				queued[player] = true
				PlayerData.apply(player, function(data) -- première partie : plus de flèches au hub
					local first = data.Tutorial < 2
					data.Tutorial = math.max(data.Tutorial, 2)
					return first
				end)
			end
			local options = Instance.new("TeleportOptions")
			options.ReservedServerId = id
			options:SetTeleportData({ group = total }) -- la partie démarre dès que tout le groupe est là
			Travel.send(Config.Places.Match, group, options, "départ de la file")
		end
	end
end

return Queue
