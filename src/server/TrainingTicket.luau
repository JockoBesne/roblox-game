--!strict
-- Dit à un serveur de partie réservé qu'il sert à l'entraînement, et dans quelle arène (#224). Le hub l'écrit
-- (Systems/TrainingGate) sous l'id du serveur avant d'y envoyer le joueur ; Systems/Round le lit au démarrage.
-- Pas par les données de téléportation : le joueur peut les modifier, et changerait une Coupe en entraînement.
-- Ces deux fonctions attendent (appels réseau) : jamais dans un init().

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

-- Vrai si le serveur `serverId` trouvera bien son arène.
function TrainingTicket.write(serverId: string, arena: number): boolean
	local ok = call(function(map)
		map:SetAsync(serverId, arena, LIFE)
		return nil
	end)
	return ok
end

-- Rang de l'arène d'entraînement de ce serveur, nil pour une Coupe.
function TrainingTicket.read(serverId: string): number?
	local _, arena = call(function(map)
		return map:GetAsync(serverId)
	end)
	return if Check.integer(arena, 1, #Config.Arena.Order) then arena else nil
end

return TrainingTicket
