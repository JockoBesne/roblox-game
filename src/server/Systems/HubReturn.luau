--!strict
-- Retour au hub depuis une partie (#130). Rien ne part tant que Config.Places.HubLive est faux (hub pas prêt) ;
-- dans Studio, on écrit seulement ce qui se serait passé.
-- - « Rejouer » (remote Replay, sans argument) : un joueur éliminé ou en tribune retourne au hub, directement dans
--   la file d'attente (données de téléportation { queue = true }, lues par Systems/Queue du hub).
-- - Fin de Coupe : après le récap, tout le monde retourne au hub.
-- - Serveur de partie non réservé (quelqu'un a rejoint la place de partie directement) : renvoyé au hub.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Check = require(ReplicatedStorage.Shared.Util.Check)
local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)
local Round = require(script.Parent.Round)
local Travel = require(script.Parent.Parent.Travel)

local HubReturn = { Place = "Match" } -- partie seulement (Shared/Bootstrap)

local leaving: { [Player]: true } = {} -- déjà en route : pas de deuxième téléportation

local function toHub(players: { Player }, queue: boolean, why: string)
	if not (Config.Places.HubLive or RunService:IsStudio()) then
		return
	end
	local group = {}
	for _, player in players do
		if not leaving[player] then
			leaving[player] = true
			table.insert(group, player)
		end
	end
	local options = Instance.new("TeleportOptions")
	if queue then
		options:SetTeleportData({ queue = true })
	end
	Travel.send(Config.Places.Hub, group, options, why)
end

-- Partie publique (pas un serveur réservé ni privé) : on n'y joue pas, on part au hub.
local function isPublicServer(): boolean
	return game.PrivateServerId == "" and not RunService:IsStudio()
end

function HubReturn.init()
	Net.on("Replay", Check.none, function(player)
		local phase = Round.getState().phase
		if phase ~= "Lobby" and not Round.isPlaying(player) then
			toHub({ player }, true, "Rejouer")
		end
	end, { rate = 1, burst = 2 })

	Round.onPhaseChanged(function(previous)
		if previous.phase == "End" then
			toHub(Players:GetPlayers(), false, "fin de Coupe")
		end
	end)

	Players.PlayerAdded:Connect(function(player)
		if isPublicServer() then
			toHub({ player }, false, "serveur de partie public")
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		leaving[player] = nil
	end)
	-- Départ raté : le joueur est toujours là ; « Rejouer » et la fin de Coupe suivante doivent pouvoir le renvoyer.
	-- ponytail: après une fin de Coupe ratée, il rejoue une Coupe ici ; un Round « en attente » si ça arrive souvent.
	Travel.onFailed(function(player)
		leaving[player] = nil
		player:SetAttribute("ReplayFailedAt", workspace:GetServerTimeNow())
	end)
end

return HubReturn
