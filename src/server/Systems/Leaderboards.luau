--!strict
-- Classements mondiaux (GAME.md, sections 4 et 7) : « Meilleur score » et « Victoires », chacun en version semaine
-- et tous les temps, dans des classements Roblox (OrderedDataStore, clé = UserId ; noms dans Shared/Util/Leaderboard).
-- - Écriture (partie) : Systems/PlayerData appelle Leaderboards.submit à la fin de la Coupe d'un joueur, là où le
--   score et les victoires changent. En arrière-plan, sans jamais bloquer le jeu. Une valeur ne fait que monter :
--   BestScore tous les temps = record de la sauvegarde, semaine = meilleur score d'une Coupe de la semaine ;
--   Wins tous les temps = victoires de la sauvegarde, semaine = +1 par Coupe gagnée cette semaine.
-- - Lecture (hub) : toutes les Config.Leaderboards.RefreshSeconds, une lecture du top 100 par tableau et par
--   période, partagée par tout le serveur (aucune lecture par joueur). Publié en attributs (voir Types.luau) :
--   Leaderboards (ReplicatedStorage) = top 10 avec pseudos, Ranks (chaque Player) = son rang dans le top 100.
-- - Vagues infinies (#224) : un classement par arène, record de tous les temps. Écrit par Systems/Training en fin de partie
--   ou au départ du joueur ; lu au hub, une arène toutes les WaveSeconds : attribut Waves_<Theme> (top 100).
-- - Podium (ReplicatedStorage) = les 3 meilleurs scores de la semaine avec leur carte (niveau, titre, vitrine…), lue dans
--   leur sauvegarde par Systems/PlayerData (setCardReader) après la publication du top, et gardée CARD_LIFE secondes.
--   Les 3 premiers des autres classements passent par là aussi, pour la bordure de leur portrait.
-- - Studio sans accès aux API : les appels échouent, un seul avertissement, les panneaux restent vides.

local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserService = game:GetService("UserService")

local AdminState = require(script.Parent.Parent.AdminState)
local Config = require(ReplicatedStorage.Shared.Config)
local Leaderboard = require(ReplicatedStorage.Shared.Util.Leaderboard)
local Level = require(ReplicatedStorage.Shared.Util.Level)
local Place = require(ReplicatedStorage.Shared.Place)
local Testers = require(script.Parent.Parent.Testers)
local Texts = require(ReplicatedStorage.Shared.Texts)

type Board = Leaderboard.Board
type Period = Leaderboard.Period
type Entry = { key: string, value: number }
type Card = Leaderboard.Card

local ATTEMPTS = 3
local PODIUM = 3 -- places du podium
local CARD_WAIT = 10 -- secondes : passé ce délai, le podium s'affiche sans les cartes manquantes
local CARD_LIFE = 300 -- secondes : une carte change rarement (et la sauvegarde s'écrit toutes les 5 min)
local FIRST_DELAY = 2 -- secondes, doublé à chaque nouvel essai

local Leaderboards = {}

local warned = false
local writing = 0 -- envois en cours (attendus à l'arrêt du serveur)
local entries: { [string]: { Entry }? } = {} -- "Board.Period" → dernier top 100 lu (gardé si une lecture échoue)
local rankOf: { [string]: { [number]: number }? } = {} -- "Board.Period" → UserId → rang
local source: { [string]: string } = {} -- "Board.Period" → classement Roblox d'où vient le top gardé
local names: { [number]: string } = {} -- UserId → pseudo affiché
local cards: { [number]: { at: number, card: Card? } } = {} -- UserId → carte lue, et quand (os.clock)
local readCard: ((number) -> Card?)? = nil
local reading: { [number]: boolean } = {} -- cartes en cours de lecture, par UserId
local podium: { number } = {} -- UserId du top 3 de la semaine

-- Appel DataStore avec nouvel essai et attente doublée ; budget épuisé = on attend comme pour un échec.
local function call<T>(requestType: Enum.DataStoreRequestType, fn: () -> T): (boolean, T?)
	local delay = FIRST_DELAY
	local err: any = "budget DataStore épuisé"
	for attempt = 1, ATTEMPTS do
		if DataStoreService:GetRequestBudgetForRequestType(requestType) >= 1 then
			local ok, result = pcall(fn)
			if ok then
				return true, result
			end
			err = result
		end
		if attempt < ATTEMPTS then
			task.wait(delay)
			delay *= 2
		end
	end
	-- Studio sans API : un seul avertissement. En ligne : chaque échec définitif.
	if not (warned and RunService:IsStudio()) then
		warned = true
		warn(`[Leaderboards] classements indisponibles : {err}`)
	end
	return false, nil
end

-- Écrit dans un classement : `transform` reçoit l'ancienne valeur (0 si aucune), renvoie la nouvelle ou nil (rien).
local function update(name: string, userId: number, transform: (number) -> number?)
	call(Enum.DataStoreRequestType.SetIncrementSortedAsync, function()
		return DataStoreService:GetOrderedDataStore(name):UpdateAsync(tostring(userId), function(old: any)
			return transform(if typeof(old) == "number" then old else 0)
		end)
	end)
end

-- En arrière-plan et en parallèle : l'arrêt du serveur n'attend que la plus lente.
local function send(name: string, userId: number, transform: (number) -> number?)
	writing += 1
	task.spawn(function()
		update(name, userId, transform)
		writing -= 1
	end)
end

local function atLeast(value: number): (number) -> number?
	return function(old)
		return if value > old then value else nil -- nil : pas d'écriture
	end
end

-- Partie, fin de Coupe d'un joueur (Systems/PlayerData), avec la sauvegarde déjà à jour (record, victoires).
-- Au plus 4 écritures par joueur et par Coupe (budget des classements : 30 + 5 par joueur et par minute).
function Leaderboards.submit(userId: number, score: number, won: boolean, bestScore: number, wins: number)
	if AdminState.cupTouched then
		return
	end
	local function to(board: Board, period: Period, transform: (number) -> number?)
		send(Leaderboard.storeName(board, period, os.time()), userId, transform)
	end
	local record = if Testers[userId] then score else bestScore -- ancien record de l'équipe : fait avec le niveau offert
	if record >= 1 then
		to("BestScore", "All", atLeast(math.floor(record)))
	end
	if score >= 1 then
		to("BestScore", "Week", atLeast(math.floor(score)))
	end
	if wins >= 1 and not Testers[userId] then
		to("Wins", "All", atLeast(math.floor(wins)))
	end
	if won then
		if Testers[userId] then -- même raison que `record` : seulement les victoires à partir de maintenant
			to("Wins", "All", function(old)
				return old + 1
			end)
		end
		-- ponytail: un essai qui a écrit mais renvoyé une erreur compterait 2 fois ; rare, sans enjeu.
		to("Wins", "Week", function(old)
			return old + 1
		end)
	end
end

-- Partie, vagues infinies (Systems/Training) : record du joueur dans l'arène `theme`.
function Leaderboards.submitWave(userId: number, theme: string, wave: number)
	if AdminState.cupTouched then
		return
	end
	send(Leaderboard.waveStore(theme), userId, atLeast(wave))
end

local function readTop(name: string): { Entry }?
	local ok, page = call(Enum.DataStoreRequestType.GetSortedAsync, function(): { Entry }
		local pages = DataStoreService:GetOrderedDataStore(name):GetSortedAsync(false, Config.Leaderboards.Ranked)
		return pages:GetCurrentPage() :: any
	end)
	return if ok then page else nil
end

-- Pseudos des joueurs affichés pas encore connus : une seule requête groupée, gardés pour la suite.
local function resolveNames(userIds: { number })
	local missing = {}
	for _, userId in userIds do
		if not names[userId] and not table.find(missing, userId) then
			table.insert(missing, userId)
		end
	end
	if #missing == 0 then
		return
	end
	local ok, infos = pcall(function()
		return UserService:GetUserInfosByUserIdsAsync(missing)
	end)
	if ok then
		for _, info in infos do
			names[info.Id] = info.DisplayName
		end
	end
end

local function publishRanks(player: Player)
	local ranks = {}
	for _, board: Board in Leaderboard.boards do
		ranks[board] = {}
		for _, period: Period in Leaderboard.periods do
			local byUser = rankOf[`{board}.{period}`]
			if byUser then
				ranks[board][period] = byUser[player.UserId] or 0
			end
		end
	end
	player:SetAttribute("Ranks", HttpService:JSONEncode(ranks))
end

-- Donne à Leaderboards de quoi lire la carte d'un joueur (Systems/PlayerData, qui dépend déjà de ce module).
function Leaderboards.setCardReader(reader: (number) -> Card?)
	readCard = reader
end

-- Lignes à afficher : les `count` premiers, avec leur pseudo ; les 3 premiers ont la bordure de leur portrait.
local function rowsOf(top: { Entry }, count: number): { Leaderboard.Row }
	local rows: { Leaderboard.Row } = {}
	for i = 1, math.min(count, #top) do
		local userId = tonumber(top[i].key)
		local known = if i <= PODIUM and userId then cards[userId] else nil
		local card = known and known.card
		table.insert(rows, {
			n = userId and names[userId] or Texts.LeaderboardEmpty,
			u = userId,
			v = top[i].value,
			b = card and Level.border(card.a, card.l),
		})
	end
	return rows
end

local function publishTops()
	local tops = {}
	for _, board: Board in Leaderboard.boards do
		tops[board] = {}
		for _, period: Period in Leaderboard.periods do
			local top = entries[`{board}.{period}`]
			if top then
				tops[board][period] = rowsOf(top, Config.Leaderboards.Shown)
			end
		end
	end
	ReplicatedStorage:SetAttribute("Leaderboards", HttpService:JSONEncode(tops))
end

-- Joueurs du podium, dans l'ordre. `anyway` : publie même si une carte n'est pas encore lue (niveau 1, sans titre ni
-- succès, plutôt qu'une place vide).
local function publishPodium(anyway: boolean)
	local rows: { Leaderboard.PodiumRow } = {}
	for _, userId in podium do
		local known = cards[userId]
		if not known and not anyway then
			return
		end
		local card: Card = known and known.card or { l = 1, b = 0, a = 0, t = "", s = {}, k = {} }
		table.insert(rows, {
			u = userId,
			n = names[userId] or Texts.LeaderboardEmpty,
			l = card.l,
			b = card.b,
			a = card.a,
			t = card.t,
			s = card.s,
			k = card.k,
		})
	end
	ReplicatedStorage:SetAttribute("Podium", HttpService:JSONEncode(rows))
end

-- Relit à part les cartes pas encore lues ou trop vieilles, puis publie. ProfileStore réessaie sans fin quand Roblox est
-- en panne : une lecture bloquée ne retient ni les autres cartes, ni les classements. Un joueur présent est relu à
-- chaque fois (en mémoire, sans appel réseau). `done` : appelée après chaque carte lue.
local function readCards(userIds: { number }, done: () -> ())
	local reader = readCard
	if not reader then
		return
	end
	for _, userId in userIds do
		local known = cards[userId]
		local old = not known or os.clock() - known.at > CARD_LIFE or Players:GetPlayerByUserId(userId) ~= nil
		if old and not reading[userId] then
			reading[userId] = true
			task.spawn(function()
				local ok, card = pcall(reader, userId)
				if ok then -- sinon : nouvel essai au prochain passage
					cards[userId] = { at = os.clock(), card = card }
				end
				reading[userId] = nil
				done()
			end)
		end
	end
end

local function refreshPodium()
	readCards(podium, function()
		publishPodium(false)
	end)
	publishPodium(false)
	task.delay(CARD_WAIT, publishPodium, true)
end

-- UserId des 3 premiers d'un top, ajoutés à `list`.
local function addFirst(list: { number }, top: { Entry })
	for i = 1, math.min(PODIUM, #top) do
		local userId = tonumber(top[i].key)
		if userId and not table.find(list, userId) then
			table.insert(list, userId)
		end
	end
end

-- Lit les cartes manquantes et attend leur arrivée, CARD_WAIT secondes au plus.
local function loadCards(userIds: { number })
	readCards(userIds, function() end)
	local deadline = os.clock() + CARD_WAIT
	for _, userId in userIds do
		while reading[userId] and os.clock() < deadline do
			task.wait(0.2)
		end
	end
end

local function refresh()
	local shown = {}
	for _, board: Board in Leaderboard.boards do
		for _, period: Period in Leaderboard.periods do
			local key = `{board}.{period}`
			local name = Leaderboard.storeName(board, period, os.time())
			local top = readTop(name)
			if top or source[key] ~= name then -- lecture ratée : on garde l'ancien top, sauf d'une autre semaine
				entries[key] = top
				rankOf[key] = top and Leaderboard.ranks(top)
				source[key] = name
			end
			local kept = entries[key]
			if kept then
				for i = 1, math.min(Config.Leaderboards.Shown, #kept) do
					local userId = tonumber(kept[i].key)
					if userId then
						table.insert(shown, userId)
					end
				end
			end
		end
	end
	resolveNames(shown)

	publishTops()
	podium = {}
	local week = entries["BestScore.Week"]
	if week then
		addFirst(podium, week)
	end
	refreshPodium()
	local first: { number } = {}
	for _, top in entries do
		addFirst(first, top :: { Entry })
	end
	task.spawn(function() -- les classements sont déjà affichés : les bordures les rejoignent
		loadCards(first)
		publishTops()
	end)
	for _, player in Players:GetPlayers() do
		publishRanks(player)
	end
end

local function refreshWaves(theme: string)
	local top = readTop(Leaderboard.waveStore(theme))
	if not top then
		return -- lecture ratée : l'ancien top reste affiché
	end
	local shown = {}
	for _, entry in top do
		local userId = tonumber(entry.key)
		if userId then
			table.insert(shown, userId)
		end
	end
	resolveNames(shown)
	local first: { number } = {}
	addFirst(first, top)
	loadCards(first)
	ReplicatedStorage:SetAttribute(`Waves_{theme}`, HttpService:JSONEncode(rowsOf(top, #top)))
end

function Leaderboards.init()
	-- Partie : les dernières écritures partent avant l'arrêt du serveur (vidé après le retour au hub).
	game:BindToClose(function()
		local deadline = os.clock() + 25
		while writing > 0 and os.clock() < deadline and not RunService:IsStudio() do
			task.wait(0.5)
		end
	end)
end

function Leaderboards.start()
	if Place ~= "Hub" then
		return
	end
	Players.PlayerAdded:Connect(publishRanks)
	task.spawn(function()
		while true do
			for _, theme in Config.Arena.Order do
				task.wait(Config.Leaderboards.WaveSeconds) -- d'abord : les panneaux du hub lisent les leurs en premier
				refreshWaves(theme)
			end
		end
	end)
	while true do
		refresh()
		task.wait(Config.Leaderboards.RefreshSeconds)
	end
end

return Leaderboards
