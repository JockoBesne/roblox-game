--!strict
-- Retour au hub depuis une partie (#130). Dans une copie locale de Studio, le départ échoue (Server/Travel) : le joueur reste.
-- - « Rejouer » (remote Replay, sans argument) : un joueur éliminé ou en tribune retourne au hub, directement dans
--   la file d'attente (données de téléportation { queue = true }, lues par Systems/Queue du hub).
-- - « HUB » du récap (remote LeaveMatch, #387) : pour les mêmes joueurs que « Rejouer », mais sans la file.
-- - Fin de Coupe : après le récap (EndDuration, VictoryEndDuration si la vague 25 est survécue), tout le monde retourne au hub. End est la dernière étape de Round.
-- - Entraînement (#224) : « Rejouer » relance sur place une fois la partie finie ; LeaveMatch (bouton HUB) repart au
--   hub à tout moment ; sans clic après une défaite, retour au bout de Config.Training.EndDuration.
-- - Entraînement demandé mais ticket illisible : retour au hub avec { failed = true }, au lieu d'une Coupe normale.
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

local RETRY_DELAY = 5 -- secondes

local leaving: { [Player]: true } = {} -- déjà en route : pas de deuxième téléportation

local function toHub(players: { Player }, queue: boolean, why: string, failed: boolean?)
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
	elseif failed then
		options:SetTeleportData({ failed = true })
	end
	Travel.send(Config.Places.Hub, group, options, why)
end

-- Partie publique (pas un serveur réservé ni privé) : on n'y joue pas, on part au hub.
local function isPublicServer(): boolean
	return game.PrivateServerId == "" and not RunService:IsStudio()
end

local function checkTraining(player: Player)
	local data: any = player:GetJoinData().TeleportData
	if typeof(data) ~= "table" or data.training ~= true then
		return
	end
	while not Round.modeKnown() do
		task.wait(0.1)
	end
	if not Round.isTraining() and player.Parent == Players then
		-- Seul sur ce serveur (un entraînement) : aucune Coupe ne démarre, même si le retour tarde.
		if #Players:GetPlayers() == 1 then
			Round.cancel()
		end
		toHub({ player }, false, "entraînement introuvable", true)
	end
end

-- Éliminé ou spectateur, ou n'importe qui en fin de Coupe (un retour raté doit pouvoir se refaire).
local function isOut(player: Player): boolean
	local phase = Round.getState().phase
	return phase == "End" or (phase ~= "Lobby" and not Round.isPlaying(player))
end

function HubReturn.init()
	Net.on("Replay", Check.none, function(player)
		if Round.isTraining() then
			if not leaving[player] then
				Round.restart() -- sans effet pendant la partie
			end
			return
		end
		if isOut(player) then
			toHub({ player }, true, "Rejouer")
		end
	end, { rate = 1, burst = 2 })

	Net.on("LeaveMatch", Check.none, function(player)
		if Round.isTraining() or isOut(player) then
			toHub({ player }, false, "bouton HUB")
		end
	end, { rate = 1, burst = 2 })

	Round.onPhaseChanged(function(_previous, current)
		if current.phase == "End" and current.training then
			task.delay(Config.Training.EndDuration, function()
				if Round.getState() == current then -- pas relancé entre-temps
					toHub(Players:GetPlayers(), false, "fin de l'entraînement")
				end
			end)
		elseif current.phase == "End" then
			local wait = if current.won then Config.Round.VictoryEndDuration else Config.Round.EndDuration
			task.delay(wait, function()
				toHub(Players:GetPlayers(), false, "fin de Coupe")
			end)
		end
	end)

	local function onPlayerAdded(player: Player)
		if isPublicServer() then
			toHub({ player }, false, "serveur de partie public")
		else
			checkTraining(player)
		end
	end
	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerAdded, player)
	end
	Players.PlayerRemoving:Connect(function(player)
		leaving[player] = nil
	end)
	-- Départ raté : le joueur est toujours là ; le bouton « Rejouer » revient pour réessayer.
	Travel.onFailed(function(player)
		leaving[player] = nil
		player:SetAttribute("ReplayFailedAt", workspace:GetServerTimeNow())
		local cancelled = Round.isCancelled()
		if cancelled or isPublicServer() then -- pas de bouton pour réessayer : on le fait pour lui
			task.delay(RETRY_DELAY, function()
				if player.Parent == Players then
					toHub(
						{ player },
						false,
						if cancelled then "entraînement introuvable" else "serveur de partie public",
						cancelled
					)
				end
			end)
		end
	end)
end

return HubReturn
