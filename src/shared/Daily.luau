--!strict
-- Raisons de revenir (GAME.md, section 7) : cadeau de connexion sur 7 jours et 3 défis du jour. Données lues par le
-- serveur (Systems/Daily) et par l'interface. Les montants et la liste des défis se règlent ici.
-- Un jour = de minuit à minuit UTC (même horloge que les classements de la semaine).

export type Difficulty = "Easy" | "Medium" | "Hard" | "Weekly"
-- Ce que compte un défi, d'après les Coupes finies dans la journée : les champs de la récap (RunStatsRules.Counts)
-- additionnés, BestCombo et Wave au mieux d'une seule Coupe, Cups et Wins une par Coupe (jouée / gagnée).
export type Stat = "Grazes" | "Figures" | "Dashes" | "Jumps" | "Cards" | "BestCombo" | "Wave" | "Cups" | "Wins"
export type Challenge = {
	id: string,
	difficulty: Difficulty,
	stat: Stat,
	goal: number,
	description: string,
}

local DAY = 86400

local Daily = {}

-- Jour n° N depuis le 1er janvier 1970 (UTC). Le client s'en sert avec workspace:GetServerTimeNow().
function Daily.day(unixTime: number): number
	return math.floor(unixTime / DAY)
end

-- Pièces du cadeau, jour 1 à 7 du cycle. Jour 7 : 1 000 pièces tant qu'il n'y a pas de cosmétique exclusif.
Daily.gift = { 100, 150, 200, 250, 300, 400, 1000 }

-- Où en est le cycle : jours déjà pris (0 à 7) et cadeau du jour à prendre ou non ; le prochain est `pris + 1`.
-- Une date future (sauvegarde abîmée) ne bloque pas le cadeau.
function Daily.giftState(streak: number, last: number, today: number): (number, boolean)
	local ready = last ~= today
	return if ready then streak % #Daily.gift else streak, ready
end

-- Récompense d'un défi réussi, selon sa difficulté (plus ses étoiles du passe : Shared/Pass.challengeStars).
Daily.rewards = {
	Easy = { coins = 100, xp = 5000 },
	Medium = { coins = 200, xp = 10000 },
	Hard = { coins = 400, xp = 20000 },
} :: { [Difficulty]: { coins: number, xp: number } }

Daily.difficulties = { "Easy", "Medium", "Hard" } :: { Difficulty }
Daily.weeklyReward = { coins = 1000, xp = 50000 } -- à confirmer avec le côté marketing

-- Liste de départ, à régler par le côté marketing : chaque jour, un défi tiré au sort par difficulté.
-- Ne jamais retirer un id ni changer sa difficulté : les défis du jour des joueurs repartiraient de zéro (sauvegarde).
-- Changer le but ou le texte, ou ajouter des défis, est sans risque.
Daily.challenges = {
	{ id = "Grazes30", difficulty = "Easy", stat = "Grazes", goal = 30, description = "Dodge 30 balls" },
	{ id = "Wave5", difficulty = "Easy", stat = "Wave", goal = 5, description = "Reach wave 5" },
	{ id = "Figures5", difficulty = "Easy", stat = "Figures", goal = 5, description = "Land 5 tricks" },
	{ id = "Cups2", difficulty = "Easy", stat = "Cups", goal = 2, description = "Play 2 Cups" },
	{ id = "Grazes100", difficulty = "Medium", stat = "Grazes", goal = 100, description = "Dodge 100 balls" },
	{ id = "Wave10", difficulty = "Medium", stat = "Wave", goal = 10, description = "Reach wave 10" },
	{ id = "Combo15", difficulty = "Medium", stat = "BestCombo", goal = 15, description = "Reach a x15 combo" },
	{ id = "Cards8", difficulty = "Medium", stat = "Cards", goal = 8, description = "Pick 8 bonus cards" },
	{ id = "Wave20", difficulty = "Hard", stat = "Wave", goal = 20, description = "Reach wave 20" },
	{ id = "Combo30", difficulty = "Hard", stat = "BestCombo", goal = 30, description = "Reach a x30 combo" },
	{ id = "Figures40", difficulty = "Hard", stat = "Figures", goal = 40, description = "Land 40 tricks" },
	{ id = "Win1", difficulty = "Hard", stat = "Wins", goal = 1, description = "Win a Cup" },
} :: { Challenge }

-- Défi de la semaine (lundi 0 h UTC, Leaderboard.week) : le même pour tous, chacun son tour dans l'ordre. Le finir
-- compte pour les succès Weekender et Week Warrior (le titre).
-- La sauvegarde ne garde que l'avancée : changer la liste, son ordre ou un `stat` seulement avec une publication du lundi.
Daily.weekly = {
	{ id = "Week_Grazes", difficulty = "Weekly", stat = "Grazes", goal = 400, description = "Dodge 400 balls" },
	{ id = "Week_Figures", difficulty = "Weekly", stat = "Figures", goal = 120, description = "Land 120 tricks" },
	{ id = "Week_Cups", difficulty = "Weekly", stat = "Cups", goal = 12, description = "Play 12 Cups" },
	{ id = "Week_Cards", difficulty = "Weekly", stat = "Cards", goal = 40, description = "Pick 40 bonus cards" },
	{ id = "Week_Wins", difficulty = "Weekly", stat = "Wins", goal = 3, description = "Win 3 Cups" },
} :: { Challenge }

function Daily.weekOf(week: number): Challenge
	return Daily.weekly[week % #Daily.weekly + 1]
end

Daily.byId = {} :: { [string]: Challenge }
for _, challenge in Daily.challenges do
	Daily.byId[challenge.id] = challenge
end

return Daily
