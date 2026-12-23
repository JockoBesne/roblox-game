--!strict
-- Raisons de revenir (GAME.md, section 7) : cadeau de connexion sur 7 jours et 3 défis du jour. Données lues par le
-- serveur (Systems/Daily) et par l'interface. Les montants et la liste des défis se règlent ici.
-- Un jour = de minuit à minuit UTC (même horloge que les classements de la semaine).

export type Difficulty = "Easy" | "Medium" | "Hard"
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

-- Récompense d'un défi réussi, selon sa difficulté (plus ses étoiles du passe : Shared/Pass.challengeStars).
-- 10 pièces partout, provisoire (Paul, 22/12/2026) : Gwendal fixera les montants (GAME.md prévoit 100, 200 et 400).
Daily.rewards = {
	Easy = { coins = 10, xp = 5000 },
	Medium = { coins = 10, xp = 10000 },
	Hard = { coins = 10, xp = 20000 },
} :: { [Difficulty]: { coins: number, xp: number } }

Daily.difficulties = { "Easy", "Medium", "Hard" } :: { Difficulty }

-- Liste de départ, à régler par le côté marketing : chaque jour, un défi tiré au sort par difficulté.
-- Ne jamais retirer un id ni changer sa difficulté : les défis du jour des joueurs repartiraient de zéro (sauvegarde).
-- Changer le but ou le texte, ou ajouter des défis, est sans risque.
Daily.challenges = {
	{ id = "Grazes30", difficulty = "Easy", stat = "Grazes", goal = 30, description = "Esquiver 30 balles" },
	{ id = "Wave5", difficulty = "Easy", stat = "Wave", goal = 5, description = "Atteindre la vague 5" },
	{ id = "Figures5", difficulty = "Easy", stat = "Figures", goal = 5, description = "Réussir 5 figures" },
	{ id = "Cups2", difficulty = "Easy", stat = "Cups", goal = 2, description = "Jouer 2 Coupes" },
	{ id = "Grazes100", difficulty = "Medium", stat = "Grazes", goal = 100, description = "Esquiver 100 balles" },
	{ id = "Wave10", difficulty = "Medium", stat = "Wave", goal = 10, description = "Atteindre la vague 10" },
	{ id = "Combo15", difficulty = "Medium", stat = "BestCombo", goal = 15, description = "Faire un combo de 15" },
	{ id = "Cards8", difficulty = "Medium", stat = "Cards", goal = 8, description = "Prendre 8 cartes bonus" },
	{ id = "Wave20", difficulty = "Hard", stat = "Wave", goal = 20, description = "Atteindre la vague 20" },
	{ id = "Combo30", difficulty = "Hard", stat = "BestCombo", goal = 30, description = "Faire un combo de 30" },
	{ id = "Figures40", difficulty = "Hard", stat = "Figures", goal = 40, description = "Réussir 40 figures" },
	{ id = "Win1", difficulty = "Hard", stat = "Wins", goal = 1, description = "Gagner une Coupe" },
} :: { Challenge }

Daily.byId = {} :: { [string]: Challenge }
for _, challenge in Daily.challenges do
	Daily.byId[challenge.id] = challenge
end

return Daily
