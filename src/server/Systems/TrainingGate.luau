--!strict
-- Hub : départ vers les vagues infinies ou l'arène libre d'une arène (#224), depuis la carte de son portail (Controllers/PortalCard).
-- EnterTraining(arène, libre) : arène débloquée (et exercice prêt, en libre), joueur pas déjà en partance. S'il était dans la file, il en sort. Il part seul sur un serveur
-- réservé de la place de partie, qui trouve son arène dans TrainingTicket : sans ticket écrit, pas de départ.
-- Départ raté : attribut TrainingFailedAt sur le Player (la carte rend le bouton).

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Check = require(ReplicatedStorage.Shared.Util.Check)
local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)
local Queue = require(script.Parent.Queue)
local TrainingTicket = require(script.Parent.Parent.TrainingTicket)
local Travel = require(script.Parent.Parent.Travel)

local TrainingGate = { Place = "Hub" } -- hub seulement (Shared/Bootstrap)

local leaving: { [Player]: true } = {} -- partis d'ici vers l'entraînement

local function valid(arena: unknown, free: unknown): boolean
	return Check.integer(arena, 1, #Config.Arena.Order) and typeof(free) == "boolean"
end

-- La 1re arène est toujours ouverte ; les autres, une fois atteintes en Coupe.
local function unlocked(player: Player, arena: number): boolean
	local best = player:GetAttribute("BestArena")
	return typeof(best) == "number" and (arena == 1 or best >= arena)
end

local function failed(player: Player)
	if leaving[player] then
		leaving[player] = nil
		player:SetAttribute("TrainingFailedAt", workspace:GetServerTimeNow())
	end
end

function TrainingGate.init()
	Net.on("EnterTraining", valid, function(player, arena: number, free: boolean)
		if leaving[player] then
			return -- départ déjà en cours
		end
		local ready = not free or Config.Training.Free.Arenas[Config.Arena.Order[arena]] ~= nil
		if not ready or not unlocked(player, arena) or not Queue.hold(player) then
			player:SetAttribute("TrainingFailedAt", workspace:GetServerTimeNow())
			return
		end
		leaving[player] = true
		local serverId = HttpService:GenerateGUID(false)
		if not TrainingTicket.write(serverId, arena, free) then
			Queue.release(player)
			failed(player)
			return
		end
		if player.Parent ~= Players then
			return -- parti pendant l'écriture
		end
		local options = Instance.new("TeleportOptions")
		options.ReservedServerId = serverId
		options:SetTeleportData({ group = 1, training = true }) -- départ dès qu'il a chargé (Systems/Round)
		Travel.send(Config.Places.Match, { player }, options, "départ vers l'entraînement")
	end, { rate = 1, burst = 2 })

	Travel.onFailed(failed) -- la file le libère de son côté
	Players.PlayerRemoving:Connect(function(player)
		leaving[player] = nil
		Queue.release(player)
	end)
end

return TrainingGate
