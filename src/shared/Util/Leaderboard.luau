--!strict
-- Règles pures des classements : mondiaux (GAME.md, sections 4 et 7), serveur (Systems/Leaderboards) et client
-- (Controllers/Leaderboards), et combos en direct (Controllers/TopCombos). Testé dans tests/Cases/Leaderboard_Test.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)
local Texts = require(ReplicatedStorage.Shared.Texts)

export type Board = "BestScore" | "Wins"
export type Period = "Week" | "All"
-- Pseudo, valeur, UserId (portrait), et pour le podium le niveau de la bordure de ce portrait (nil = pas encore lue).
export type Row = { n: string, v: number, u: number?, b: number? }
-- Carte publique d'un joueur : niveau, bordures choisies pour la carte (b) et le portrait (a) (0 = celle du niveau), id du succès dont il porte le titre
-- ("" = aucun), ids des 3 succès en vitrine ("" = vide), et ses chiffres : victoires, meilleur combo, meilleure vague.
export type Card = { l: number, b: number, a: number, t: string, s: { string }, k: { number } }
-- Attribut Podium (ReplicatedStorage, JSON) : les 3 meilleurs scores de la semaine, dans l'ordre, avec leur carte.
export type PodiumRow = Card & { u: number, n: string }
-- Attribut Leaderboards (ReplicatedStorage, JSON) : top affiché ; une période absente = classement indisponible.
export type Tops = { [Board]: { [Period]: { Row } } }
-- Attribut Ranks (chaque Player, JSON) : rang du joueur, 0 = pas dans le top Config.Leaderboards.Ranked.
export type Ranks = { [Board]: { [Period]: number } }

local Leaderboard = {}

local boards: { Board } = { "BestScore", "Wins" }
local periods: { Period } = { "Week", "All" }
Leaderboard.boards = boards
Leaderboard.periods = periods

local DAY = 86400
-- Semaine n° N depuis 1970, qui commence le lundi à 0 h UTC (le 1er janvier 1970 était un jeudi : +3 jours).
function Leaderboard.week(unixTime: number): number
	return math.floor((unixTime + 3 * DAY) / (7 * DAY))
end

-- Nom du classement Roblox (OrderedDataStore) d'un tableau : un pour tous les temps, un par semaine (la remise à
-- zéro du lundi se fait toute seule).
function Leaderboard.storeName(board: Board, period: Period, unixTime: number): string
	return if period == "All" then `Leaderboard_{board}_All` else `Leaderboard_{board}_W{Leaderboard.week(unixTime)}`
end

-- Classement des vagues infinies d'une arène (#224), tous les temps.
function Leaderboard.waveStore(theme: string): string
	return `Leaderboard_Waves_{theme}_All`
end

-- Ligne du bas du classement des vagues : place et record du joueur. `rows` : le top lu (nil = pas encore lu), `best` :
-- son record sauvegardé (0 = aucun). Le classement peut avoir un peu de retard sur la sauvegarde.
function Leaderboard.waveText(rows: { Row }?, me: number, best: number): string
	local top: { Row } = rows or {}
	for rank, row in top do
		if row.u == me then
			return string.format(Texts.Arenas.TopRank, rank, math.max(best, row.v))
		end
	end
	if best < 1 then
		return Texts.Arenas.TopNone
	elseif rows and #rows >= Config.Leaderboards.Ranked then
		return string.format(Texts.Arenas.TopOut, best, Config.Leaderboards.Ranked)
	end
	return string.format(Texts.Arenas.TopBest, best)
end

-- Rang de chaque joueur (UserId → rang à partir de 1) d'après une page triée du classement (clé = UserId).
-- Une clé qui n'est pas un UserId est ignorée.
function Leaderboard.ranks(entries: { { key: string, value: number } }): { [number]: number }
	local ranks = {}
	for i, entry in entries do
		local userId = tonumber(entry.key)
		if userId then
			ranks[userId] = i
		end
	end
	return ranks
end

-- Ligne du bas d'un panneau : rang du joueur, « pas encore dans le top 100 », ou tiret si indisponible.
function Leaderboard.rankText(rank: number?): string
	if rank == nil then
		return Texts.LeaderboardEmpty
	elseif rank >= 1 then
		return string.format(Texts.LeaderboardYou, rank)
	end
	return string.format(Texts.LeaderboardNotRanked, Config.Leaderboards.Ranked)
end

-- Classement en direct des combos d'une partie (Controllers/TopCombos) : les `top` premiers, puis `me` s'il est plus
-- loin. `combos` : UserId → combo. À égalité, l'ordre des UserId : les lignes ne s'échangent pas sans raison.
function Leaderboard.live(combos: { [number]: number }, me: number, top: number): { { userId: number, rank: number } }
	local order: { number } = {}
	for userId in combos do
		table.insert(order, userId)
	end
	table.sort(order, function(a, b)
		if combos[a] ~= combos[b] then
			return combos[a] > combos[b]
		end
		return a < b
	end)
	local rows = {}
	for rank, userId in order do
		if rank <= top or userId == me then
			table.insert(rows, { userId = userId, rank = rank })
		end
	end
	return rows
end

return Leaderboard
