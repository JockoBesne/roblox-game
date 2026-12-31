--!strict
-- Téléportation entre les places du jeu (hub ↔ partie, #130), côté serveur. Réessaie quelques fois : le service
-- de téléportation peut refuser un moment (serveurs pleins, réseau). Un refus passager signalé plus tard
-- (TeleportInitFailed : Failure) est réessayé vite, avec les mêmes options (même serveur réservé), au plus
-- LATE_RETRIES fois par fenêtre de RETRY_WINDOW s. Flooded n'est pas réessayé : il faudrait attendre ~15 s et le
-- joueur arriverait dans une partie commencée ; il reprend la main (file, « Rejouer »).
-- Dans Studio, un seul essai : d'après la doc Roblox récente, la téléportation marche en Test et Team Test d'une place
-- publiée (à confirmer) ; une copie locale (.rbxl) échoue tout de suite, comme un départ raté.
-- Un départ raté pour de bon prévient les systèmes abonnés par Travel.onFailed : le joueur est resté ici, il doit
-- pouvoir repartir. Pareil si le départ est accepté mais que rien ne se passe pendant STUCK s (server/TravelWatch).

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TeleportService = game:GetService("TeleportService")

local TravelWatch = require(script.Parent.TravelWatch)

local STUCK = 35 -- s : un peu moins que l'écran de départ (STUCK de Controllers/QueueView), qui peut ainsi dire « raté »
local ATTEMPTS = if RunService:IsStudio() then 1 else 3 -- appels à TeleportAsync
local LATE_RETRIES = 2 -- nouveaux essais après un TeleportInitFailed passager, par joueur et par fenêtre…
local RETRY_WINDOW = 120 -- …de cette durée (s) : un « Rejouer » plus tard retrouve ses essais
local RETRY_DELAY = 2 -- s

local Travel = {}

local failedListeners: { (player: Player) -> () } = {}
type Retry = { n: number, at: number }
local lateRetries: { [Player]: Retry } = {}

local watch: TravelWatch.Watch<Player>

local function failed(player: Player)
	if not watch.finish(player) then
		return -- déjà annoncé
	end
	for _, listener in failedListeners do
		task.spawn(listener, player)
	end
end

watch = TravelWatch.new(STUCK, function(player: Player)
	warn(`[Travel] {player.Name} n'est pas parti en {STUCK} s : départ raté`)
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
	local departures: { [Player]: TravelWatch.Departure } = {}
	for _, player in players do
		if player.Parent == Players then
			departures[player] = watch.start(player)
		end
	end
	task.spawn(function()
		local present = {}
		for attempt = 1, ATTEMPTS do
			present = {}
			for player, departure in departures do
				if watch.current(player) == departure then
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
			if watch.current(player) == departures[player] then
				failed(player)
			end
		end
	end)
end

TeleportService.TeleportInitFailed:Connect(
	function(player: Player, result: Enum.TeleportResult, message: string, placeId: number, options: TeleportOptions?)
		warn(`[Travel] départ raté pour {player.Name} : {result.Name} {message}`)
		-- ponytail: cet évènement ne dit pas de quel départ il parle ; s'il arrivait après STUCK s, pendant un nouveau
		-- départ, il compterait pour lui. Comparer options.ReservedServerId si cela se voit un jour.
		local departure = watch.current(player)
		if not departure then
			return -- déjà annoncé : le joueur a repris la main
		end
		local previous = lateRetries[player]
		local entry: Retry = if previous and os.clock() - previous.at <= RETRY_WINDOW
			then previous
			else { n = 0, at = os.clock() }
		lateRetries[player] = entry
		if result ~= Enum.TeleportResult.Failure or entry.n >= LATE_RETRIES then
			failed(player)
			return
		end
		entry.n += 1
		entry.at = os.clock()
		task.delay(RETRY_DELAY, function()
			if watch.current(player) == departure then
				Travel.send(placeId, { player }, options, "nouvel essai")
			end
		end)
	end
)

Players.PlayerRemoving:Connect(function(player)
	lateRetries[player] = nil
	watch.finish(player)
end)

return Travel
