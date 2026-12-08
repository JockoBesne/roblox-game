--!strict
-- Seule porte d'entrée des RemoteEvents (CLAUDE.md, « RemoteEvents »).
-- Serveur : Net.createRemotes() au démarrage (fait par init.server.luau), puis Net.on / fireClient / fireAllClients.
-- Client : Net.onClient / fireServer. Côté client, le premier appel attend les remotes : l'appeler dans start(),
-- jamais dans init().

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Remotes = require(script.Parent.Remotes)
local RateLimiter = require(script.Parent.Util.RateLimiter)

type Name = Remotes.Name
export type Validator = (...unknown) -> boolean
export type Handler = (player: Player, ...any) -> ()
export type Limit = { rate: number, burst: number }

local FOLDER_NAME = "Remotes"
local DEFAULT_LIMIT: Limit = { rate = 5, burst = 10 } -- par joueur et par remote

local Net = {}

local folder: Folder? = nil
local limiters: { RateLimiter.RateLimiter } = {}
local registered: { [Name]: boolean } = {}

local function expectDirection(name: Name, direction: Remotes.Direction)
	assert(Remotes[name] == direction, `{name} n'est pas un remote {direction}`)
end

local function remote(name: Name): RemoteEvent
	if not folder then
		assert(not RunService:IsServer(), "Net.createRemotes() doit être appelé avant")
		folder = ReplicatedStorage:WaitForChild(FOLDER_NAME) :: Folder
	end
	local found = (folder :: Folder):WaitForChild(name)
	assert(found:IsA("RemoteEvent"), `{name} n'est pas un RemoteEvent`)
	return found
end

-- Enveloppe d'un handler serveur : limite de fréquence, puis validation, puis handler.
-- Une validation qui plante ou ne renvoie pas exactement true rejette le message, sans erreur côté client.
function Net.guard(validate: Validator, limiter: RateLimiter.RateLimiter, handler: Handler): (Player, ...unknown) -> ()
	return function(player: Player, ...: unknown)
		-- Joueur parti : on ignore, sinon son seau serait recréé après le nettoyage de PlayerRemoving.
		if player.Parent == nil or not limiter.allow(player) then
			return
		end
		local ok, valid = pcall(validate, ...)
		if ok and valid == true then
			handler(player, ...)
		end
	end
end

-- Serveur, une seule fois au démarrage : crée tous les remotes dans ReplicatedStorage.Remotes.
function Net.createRemotes()
	assert(RunService:IsServer(), "Net.createRemotes() est réservé au serveur")
	assert(folder == nil and ReplicatedStorage:FindFirstChild(FOLDER_NAME) == nil, "remotes déjà créés")
	local newFolder = Instance.new("Folder")
	newFolder.Name = FOLDER_NAME
	for name in Remotes do
		local event = Instance.new("RemoteEvent")
		event.Name = name
		-- Écouteur vide sur chaque remote : sans écouteur, Roblox garde en file les messages d'un tricheur
		-- et les rejouerait d'un coup au futur handler.
		event.OnServerEvent:Connect(function() end)
		event.Parent = newFolder
	end
	newFolder.Parent = ReplicatedStorage -- en dernier : les clients voient tous les remotes d'un coup
	folder = newFolder

	Players.PlayerRemoving:Connect(function(player)
		for _, limiter in limiters do
			limiter.forget(player)
		end
	end)
end

-- Serveur : écoute un remote ToServer. `validate` reçoit les arguments bruts du client.
-- Un seul handler par remote. Les délais de jeu (recharge du dash…) restent au système : cette limite ne fait que
-- couper le spam.
function Net.on(name: Name, validate: Validator, handler: Handler, limit: Limit?)
	expectDirection(name, "ToServer")
	assert(not registered[name], `{name} a déjà un handler`)
	registered[name] = true
	local l = limit or DEFAULT_LIMIT
	local limiter = RateLimiter.new(l.rate, l.burst)
	table.insert(limiters, limiter)
	remote(name).OnServerEvent:Connect(Net.guard(validate, limiter, handler))
end

function Net.fireClient(name: Name, player: Player, ...: any)
	expectDirection(name, "ToClient")
	remote(name):FireClient(player, ...)
end

function Net.fireAllClients(name: Name, ...: any)
	expectDirection(name, "ToClient")
	remote(name):FireAllClients(...)
end

-- Client
function Net.onClient(name: Name, handler: (...any) -> ())
	expectDirection(name, "ToClient")
	remote(name).OnClientEvent:Connect(handler)
end

function Net.fireServer(name: Name, ...: any)
	expectDirection(name, "ToServer")
	remote(name):FireServer(...)
end

return Net
