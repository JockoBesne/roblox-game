--!strict
-- Dit à un serveur de partie réservé qu'il sert à l'entraînement, dans quelle arène, et si c'est l'arène libre (#224). Le hub l'écrit
-- (Systems/TrainingGate) sous l'id du serveur avant d'y envoyer le joueur ; Systems/Round le lit au démarrage.
-- Pas par les données de téléportation : le joueur peut les modifier, et changerait une Coupe en entraînement.
-- write et read attendent (appels réseau) : jamais dans un init().

local MemoryStoreService = game:GetService("MemoryStoreService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Check = require(ReplicatedStorage.Shared.Util.Check)
local Config = require(ReplicatedStorage.Shared.Config)

local LIFE = 600 -- secondes : largement le temps d'arriver
local ATTEMPTS = 3
local RETRY_DELAY = 1 -- secondes, doublé à chaque nouvel essai

local TrainingTicket = {}

local function call(fn: (MemoryStoreHashMap) -> any): (boolean, any)
	local delay = RETRY_DELAY
	local ok: boolean, result: any = false, nil
	for attempt = 1, ATTEMPTS do
		-- GetHashMap aussi peut échouer (copie locale non publiée).
		ok, result = pcall(function()
			return fn(MemoryStoreService:GetHashMap("TrainingServers"))
		end)
		if ok then
			return true, result
		end
		if attempt < ATTEMPTS then
			task.wait(delay)
			delay *= 2
		end
	end
	warn("[TrainingTicket] MemoryStore indisponible :", result)
	return false, nil
end

-- Contenu d'un ticket : rang de l'arène (nil : pas un entraînement), et vrai pour l'arène libre.
-- Un nombre seul : ticket d'un hub d'avant l'arène libre.
function TrainingTicket.parse(value: any): (number?, boolean)
	local arena = if typeof(value) == "table" then value.arena else value
	if not Check.integer(arena, 1, #Config.Arena.Order) then
		return nil, false
	end
	return arena, typeof(value) == "table" and value.free == true
end

-- Vrai si le serveur `serverId` trouvera bien son arène.
function TrainingTicket.write(serverId: string, arena: number, free: boolean): boolean
	local ok = call(function(map)
		map:SetAsync(serverId, { arena = arena, free = free }, LIFE)
		return nil
	end)
	return ok
end

-- Arène d'entraînement de ce serveur (nil : une Coupe), et vrai pour l'arène libre.
function TrainingTicket.read(serverId: string): (number?, boolean)
	local _, value = call(function(map)
		return map:GetAsync(serverId)
	end)
	return TrainingTicket.parse(value)
end

return TrainingTicket
