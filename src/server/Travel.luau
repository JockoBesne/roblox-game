--!strict
-- Téléportation entre les places du jeu (hub ↔ partie, #130), côté serveur. Réessaie quelques fois : le service
-- de téléportation peut refuser un moment (serveurs pleins, réseau). Dans Studio, on écrit seulement ce qui se serait
-- passé : la copie locale n'appartient pas au jeu publié.
-- Un départ raté (essais épuisés, ou TeleportInitFailed plus tard) prévient les systèmes abonnés par
-- Travel.onFailed : le joueur est resté ici, il doit pouvoir repartir.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TeleportService = game:GetService("TeleportService")

local ATTEMPTS = 3

local Travel = {}

local failedListeners: { (player: Player) -> () } = {}

local function failed(player: Player)
	for _, listener in failedListeners do
		task.spawn(listener, player)
	end
end

TeleportService.TeleportInitFailed:Connect(function(player, result, message)
	warn(`[Travel] départ raté pour {player.Name} : {result.Name} {message}`)
	failed(player)
end)

-- `listener(player)` : le départ de ce joueur a échoué, il est toujours sur ce serveur.
function Travel.onFailed(listener: (player: Player) -> ())
	table.insert(failedListeners, listener)
end

-- Envoie `players` ensemble sur `placeId` (en tâche de fond : ne bloque pas l'appelant).
function Travel.send(placeId: number, players: { Player }, options: TeleportOptions?, why: string)
	if #players == 0 then
		return
	end
	if RunService:IsStudio() then
		print(
			`[Travel] {why} : {#players} joueur(s) iraient sur la place {placeId} (pas de téléportation dans Studio)`
		)
		for _, player in players do
			failed(player) -- rien n'est parti : chacun peut recommencer
		end
		return
	end
	task.spawn(function()
		local present = {}
		for attempt = 1, ATTEMPTS do
			present = {}
			for _, player in players do
				if player.Parent == Players then
					table.insert(present, player)
				end
			end
			if #present == 0 then
				return
			end
			local ok, err = pcall(TeleportService.TeleportAsync, TeleportService, placeId, present, options)
			if ok then
				return
			end
			warn(`[Travel] {why}, essai {attempt}/{ATTEMPTS} : {err}`)
			if attempt < ATTEMPTS then
				task.wait(attempt * 2)
			end
		end
		for _, player in present do
			failed(player)
		end
	end)
end

return Travel
