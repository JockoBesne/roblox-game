--!strict
-- Règles pures du cadeau de connexion et des défis du jour (Shared/Daily), sur la sauvegarde. `today` = Daily.day.
-- Testé dans tests/Cases/DailyRules_Test.luau.
-- - Cadeau : un par jour, à récupérer. Le cycle avance d'un jour à chaque cadeau, un jour raté ne le remet pas à zéro
--   (on reprend où on en était) ; après le 7e, il recommence au 1er.
-- - Défis : 3 par jour (un par difficulté), tirés au premier besoin du jour. Avancent avec les Coupes finies dans la
--   journée ; la récompense se récupère au hub (ClaimChallenge). Un défi réussi mais pas récupéré avant minuit est
--   payé quand les défis du lendemain le remplacent : rien n'est perdu.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Daily = require(ReplicatedStorage.Shared.Daily)
local Leaderboard = require(ReplicatedStorage.Shared.Util.Leaderboard)
local Level = require(ReplicatedStorage.Shared.Util.Level)
local Pass = require(ReplicatedStorage.Shared.Pass)
local AchievementRules = require(script.Parent.Parent.Achievements.AchievementRules)
local PassRules = require(script.Parent.Parent.Pass.PassRules)
local RunStatsRules = require(script.Parent.Parent.RunStats.RunStatsRules)

export type Gift = {
	Streak: number, -- dernier jour du cycle récupéré (0 = aucun, 1 à 7)
	Last: number, -- jour de la dernière récupération (Daily.day)
}
export type Challenges = {
	Day: number, -- jour où ils ont été tirés
	Ids: { string }, -- un par difficulté, dans l'ordre de Daily.difficulties
	Progress: { number },
	Claimed: { boolean },
}
export type Weekly = {
	Week: number, -- Leaderboard.week ; le défi s'en déduit (Daily.weekOf)
	Progress: number,
	Claimed: boolean,
}
-- Ce que ces règles lisent et écrivent de la sauvegarde (PlayerDataRules.Data).
type Data = {
	Coins: number,
	XP: number,
	Gift: Gift,
	Challenges: Challenges,
	Weekly: Weekly,
	Progress: { [string]: number },
	Achievements: { [string]: number },
	Title: string,
	Owned: { [string]: boolean },
	Pass: Pass.State,
}
-- Coupe finie, telle que la voit la sauvegarde.
export type Cup = { wave: number, won: boolean, stats: RunStatsRules.Counts? }

local SLOTS = #Daily.difficulties
local DAY = 86400

local DailyRules = {}

function DailyRules.emptyGift(): Gift
	return { Streak = 0, Last = 0 }
end

function DailyRules.emptyChallenges(): Challenges
	return { Day = 0, Ids = {}, Progress = {}, Claimed = {} }
end

function DailyRules.emptyWeekly(): Weekly
	return { Week = 0, Progress = 0, Claimed = false }
end

local function weekOfDay(day: number): number
	return Leaderboard.week(day * DAY)
end

-- Donne la récompense du défi de la semaine s'il est réussi et pas encore récupéré. Vrai si elle a été donnée.
local function payWeekly(data: Data): boolean
	local weekly = data.Weekly
	if weekly.Claimed or weekly.Progress < Daily.weekOf(weekly.Week).goal then
		return false
	end
	local reward = Daily.weeklyReward
	data.Coins += reward.coins
	Level.gain(data, reward.xp)
	AchievementRules.add(data :: any, "Weeklies", 1)
	weekly.Claimed = true
	return true
end

-- Nouvelle semaine : l'ancienne réussie est payée, puis le compteur repart. Vrai si elle vient de commencer.
function DailyRules.refreshWeek(data: Data, today: number): boolean
	local week = weekOfDay(today)
	if data.Weekly.Week == week then
		return false
	end
	payWeekly(data)
	data.Weekly = { Week = week, Progress = 0, Claimed = false }
	return true
end

function DailyRules.claimWeekly(data: Data, today: number): boolean
	return data.Weekly.Week == weekOfDay(today) and payWeekly(data)
end

-- Récupère le cadeau du jour. Renvoie les pièces données, 0 si déjà récupéré aujourd'hui.
function DailyRules.claimGift(data: Data, today: number): number
	local taken, ready = Daily.giftState(data.Gift.Streak, data.Gift.Last, today)
	if not ready then
		return 0
	end
	local day = taken + 1
	local coins = Daily.gift[day]
	data.Coins += coins
	data.Gift = { Streak = day, Last = today }
	AchievementRules.record(data :: any, "DailyGift", day) -- seul Progress est touché
	return coins
end

-- Donne la récompense (et les étoiles du passe) du défi n° `slot` s'il est réussi et pas encore récupéré. Vrai si elle
-- a été donnée.
local function pay(data: Data, slot: number, today: number): boolean
	local challenges = data.Challenges
	local challenge = Daily.byId[challenges.Ids[slot]]
	if not challenge or challenges.Claimed[slot] or challenges.Progress[slot] < challenge.goal then
		return false
	end
	local reward = Daily.rewards[challenge.difficulty]
	data.Coins += reward.coins
	Level.gain(data, reward.xp)
	PassRules.addStars(data, Pass.challengeStars[challenge.difficulty], today)
	challenges.Claimed[slot] = true
	return true
end

-- Tire les défis du jour s'ils ne le sont pas encore (ceux de la veille réussis sont payés avant). Vrai s'ils viennent
-- d'être tirés.
function DailyRules.refresh(data: Data, today: number, rng: Random): boolean
	if data.Challenges.Day == today then
		return false
	end
	for slot = 1, SLOTS do
		pay(data, slot, data.Challenges.Day) -- leur jour : les étoiles du dernier jour de saison comptent
	end
	local challenges = DailyRules.emptyChallenges()
	challenges.Day = today
	for slot, difficulty in Daily.difficulties do
		local pool = {}
		for _, challenge in Daily.challenges do
			if challenge.difficulty == difficulty then
				table.insert(pool, challenge.id)
			end
		end
		challenges.Ids[slot] = pool[rng:NextInteger(1, #pool)]
		challenges.Progress[slot] = 0
		challenges.Claimed[slot] = false
	end
	data.Challenges = challenges
	return true
end

-- Valeur d'une Coupe pour un compteur, et si elle s'ajoute (sinon : meilleure Coupe).
local function cupValue(cup: Cup, stat: Daily.Stat): (number, boolean)
	if stat == "Wave" then
		return cup.wave, false
	elseif stat == "Cups" then
		-- Comme l'XP (PlayerDataRules.cupXP) : au moins une vague survécue, sinon mourir exprès suffirait.
		return if cup.won or cup.wave > 1 then 1 else 0, true
	elseif stat == "Wins" then
		return if cup.won then 1 else 0, true
	end
	local stats = RunStatsRules.clean(cup.stats)
	return (stats :: any)[stat] or 0, stat ~= "BestCombo"
end

-- Une Coupe finie aujourd'hui fait avancer les défis.
function DailyRules.addCup(data: Data, cup: Cup, today: number, rng: Random)
	DailyRules.refresh(data, today, rng)
	DailyRules.refreshWeek(data, today)
	local weekly = data.Weekly
	local wanted = Daily.weekOf(weekly.Week)
	local amount, sums = cupValue(cup, wanted.stat)
	weekly.Progress = math.min(if sums then weekly.Progress + amount else math.max(weekly.Progress, amount), 1e9)
	local challenges = data.Challenges
	local done = 0
	for slot = 1, SLOTS do
		local challenge = Daily.byId[challenges.Ids[slot]]
		if challenge then
			local value, adds = cupValue(cup, challenge.stat)
			local progress = challenges.Progress[slot]
			challenges.Progress[slot] = math.min(if adds then progress + value else math.max(progress, value), 1e9)
			if challenges.Progress[slot] >= challenge.goal then
				done += 1
			end
		end
	end
	AchievementRules.record(data :: any, "DailyChallenges", done)
end

-- Récupère la récompense du défi n° `slot` (1 à 3), réussi aujourd'hui. Vrai si elle a été donnée.
function DailyRules.claimChallenge(data: Data, slot: number, today: number): boolean
	return data.Challenges.Day == today and pay(data, slot, today)
end

-- Sauvegarde abîmée : ce qui est illisible repart de zéro (des défis abîmés seront tirés de nouveau).
function DailyRules.sanitize(raw: any)
	local gift = raw.Gift
	local function count(value: any): boolean
		return typeof(value) == "number" and value == value and value >= 0 and value < math.huge
	end
	if typeof(gift) ~= "table" or not count(gift.Streak) or not count(gift.Last) then
		raw.Gift = DailyRules.emptyGift()
	else
		raw.Gift = { Streak = math.clamp(math.floor(gift.Streak), 0, #Daily.gift), Last = math.floor(gift.Last) }
	end
	local weekly = raw.Weekly
	if
		typeof(weekly) ~= "table"
		or not count(weekly.Week)
		or not count(weekly.Progress)
		or typeof(weekly.Claimed) ~= "boolean"
	then
		raw.Weekly = DailyRules.emptyWeekly()
	else
		weekly.Week = math.floor(weekly.Week)
	end
	local challenges = raw.Challenges
	local ok = typeof(challenges) == "table"
		and count(challenges.Day)
		and typeof(challenges.Ids) == "table"
		and typeof(challenges.Progress) == "table"
		and typeof(challenges.Claimed) == "table"
	if ok then
		for slot = 1, SLOTS do
			local challenge = Daily.byId[challenges.Ids[slot]]
			if
				not challenge
				or challenge.difficulty ~= Daily.difficulties[slot]
				or not count(challenges.Progress[slot])
				or typeof(challenges.Claimed[slot]) ~= "boolean"
			then
				ok = false
				break
			end
		end
	end
	if not ok then
		raw.Challenges = DailyRules.emptyChallenges()
	end
end

return DailyRules
