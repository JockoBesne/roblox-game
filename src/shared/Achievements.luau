--!strict
-- Liste des succès du jeu (planche d'icônes de BBCypher, GAME.md section 7), lue par le serveur (Systems/Achievements)
-- et par l'interface du hub (Controllers/Achievements).
-- Chaque succès se débloque quand un compteur (`stat`) atteint `goal`. Les compteurs sont tenus par le serveur, dans la
-- sauvegarde (Progress), ou calculés d'après elle (victoires, niveau…) : voir Systems/Achievements/AchievementRules.
-- - `id` : ne change jamais (il est dans les sauvegardes). Noms et textes : côté marketing.
-- - `tier` : couleur du cadre (Bronze facile, Silver moyen, Gold rare, Aura légendaire, Hidden trophée caché).
-- - `badge` : texte de la pastille sur l'icône (nil = pas de pastille).
-- - `title` : le succès donne un titre (son nom), porté sous le pseudo, choisi dans le hub.
-- Trophées cachés : nom et condition montrés seulement une fois obtenus. (Ce module est lisible par les joueurs :
-- un curieux peut les lire, ce n'est pas un secret de sécurité.)
-- Compteur jamais alimenté = succès qui reste verrouillé : on peut lister un succès avant d'avoir codé sa condition.

export type Tier = "Bronze" | "Silver" | "Gold" | "Aura" | "Hidden"
export type Family =
	"Waves"
	| "Combo"
	| "Wins"
	| "Cups"
	| "Figures"
	| "Flawless"
	| "Arenas"
	| "Survival"
	| "Balls"
	| "Cards"
	| "Levels"
	| "Loyalty"
	| "Social"
	| "Hidden"

-- Compteurs. Calculés d'après la sauvegarde : Wins, Cups, Level, Owned (et Wave, Arena : le plus grand des deux).
-- Les autres sont dans Progress : des cumuls (Grazes, Figures…) ou des records (BestCombo, NoHitWave…).
export type Stat =
	"Wave" -- vague la plus loin atteinte
	| "BestCombo"
	| "Wins" -- Coupes gagnées
	| "BestStreak" -- victoires de suite (record)
	| "Cups" -- Coupes jouées jusqu'au bout, même éliminé
	| "Figures" -- figures réussies, au total
	| "Arena" -- arène la plus loin atteinte (rang dans Config.Arena.Order)
	| "Level"
	| "Owned" -- cosmétiques possédés
	| "Grazes" -- balles frôlées, au total
	| "LegendaryCards" -- cartes légendaires prises, au total
	| "ComboSport" -- meilleur combo dans chaque arène
	| "ComboForest"
	| "ComboNeon"
	| "ComboWave1" -- meilleur combo pendant la vague 1
	-- Pas encore alimentés (conditions à coder, puis ces succès se débloquent d'eux-mêmes) :
	| "Alternations" -- figures alternées dans un même combo (record)
	| "FigureKinds" -- figures différentes dans une même Coupe (record)
	| "NoHitWave" -- vague atteinte sans perdre de vie (record)
	| "NoDashWave" -- vague atteinte sans dasher (record)
	| "ClutchWins" -- victoires avec 1 seul cœur
	| "MaxHearts" -- cœurs en même temps (record)
	| "PhoenixRebirths"
	| "LastSurvivorWaves" -- vagues survécues en dernier survivant dans une même Coupe (record)
	| "RollingJumps" -- balles roulantes sautées, au total
	| "GhostPasses" -- balles traversées en dash avec Fantôme
	| "SameCommon" -- même carte commune prise dans une Coupe (record)
	| "RoyalWins" -- victoires avec Roi de l'arène
	| "DailyGift" -- jour du cadeau de connexion (record)
	| "DailyChallenges" -- défis du jour réussis le même jour (record)
	| "Weeklies" -- défis de la semaine récupérés, au total
	| "Predictions" -- pronostics justes
	| "TribuneHits" -- joueurs gênés depuis la tribune
	| "FriendCups" -- Coupes jouées avec un ami
	| "CrowdWins" -- victoires à 8 joueurs ou plus
	| "GrandSlam" -- arènes avec un combo x50 dans une même Coupe (record)
	| "Marathon" -- Coupes jouées jusqu'au bout le même jour (record)
	| "ComboInferno"
	-- Trophées cachés : un compteur par trophée, 1 = réussi.
	| "CleanSheet"
	| "HatTrick"
	| "LightAsALeaf"
	| "Glitch"
	| "ThumbsUp"
	| "LastGladiator"
	| "Bloodless"
	| "CloseCall"
	| "TripleJump"

export type Achievement = {
	id: string,
	family: Family,
	tier: Tier,
	badge: string?,
	name: string,
	description: string,
	stat: Stat,
	goal: number,
	title: boolean?,
}

local list: { Achievement } = {
	-- Vagues
	{
		id = "Wave5",
		family = "Waves",
		tier = "Bronze",
		badge = "5",
		name = "Wave 5",
		description = "Reach wave 5",
		stat = "Wave",
		goal = 5,
	},
	{
		id = "LockedIn",
		family = "Waves",
		tier = "Silver",
		badge = "10",
		name = "Locked In",
		description = "Reach wave 10",
		stat = "Wave",
		goal = 10,
		title = true,
	},
	{
		id = "Wave15",
		family = "Waves",
		tier = "Silver",
		badge = "15",
		name = "Wave 15",
		description = "Reach wave 15",
		stat = "Wave",
		goal = 15,
	},
	{
		id = "BuiltDifferent",
		family = "Waves",
		tier = "Gold",
		badge = "20",
		name = "Built Different",
		description = "Reach wave 20",
		stat = "Wave",
		goal = 20,
		title = true,
	},
	{
		id = "FinalBoss",
		family = "Waves",
		tier = "Aura",
		badge = "25",
		name = "Final Boss",
		description = "Reach wave 25",
		stat = "Wave",
		goal = 25,
		title = true,
	},
	-- Combo
	{
		id = "OnFire",
		family = "Combo",
		tier = "Bronze",
		badge = "x5",
		name = "On Fire",
		description = "Reach a x5 combo",
		stat = "BestCombo",
		goal = 5,
	},
	{
		id = "Combo10",
		family = "Combo",
		tier = "Silver",
		badge = "x10",
		name = "Combo x10",
		description = "Reach a x10 combo",
		stat = "BestCombo",
		goal = 10,
	},
	{
		id = "Unstoppable",
		family = "Combo",
		tier = "Silver",
		badge = "x15",
		name = "Unstoppable",
		description = "Reach a x15 combo",
		stat = "BestCombo",
		goal = 15,
	},
	{
		id = "AuraFarmer",
		family = "Combo",
		tier = "Gold",
		badge = "x20",
		name = "Aura Farmer",
		description = "Reach a x20 combo",
		stat = "BestCombo",
		goal = 20,
		title = true,
	},
	{
		id = "Combo35",
		family = "Combo",
		tier = "Gold",
		badge = "x35",
		name = "Super Combo",
		description = "Reach a x35 combo",
		stat = "BestCombo",
		goal = 35,
	},
	{
		id = "Combo50",
		family = "Combo",
		tier = "Gold",
		badge = "x50",
		name = "Mega Combo",
		description = "Reach a x50 combo",
		stat = "BestCombo",
		goal = 50,
	},
	{
		id = "Combo75",
		family = "Combo",
		tier = "Aura",
		badge = "x75",
		name = "Legendary",
		description = "Reach a x75 combo",
		stat = "BestCombo",
		goal = 75,
	},
	{
		id = "Combo80",
		family = "Combo",
		tier = "Aura",
		badge = "x80",
		name = "Ultra Combo",
		description = "Reach a x80 combo",
		stat = "BestCombo",
		goal = 80,
	},
	{
		id = "Combo100",
		family = "Combo",
		tier = "Aura",
		badge = "x100",
		name = "Divine",
		description = "Reach a x100 combo",
		stat = "BestCombo",
		goal = 100,
	},
	{
		id = "Combo150",
		family = "Combo",
		tier = "Aura",
		badge = "x150",
		name = "Supernova",
		description = "Reach a x150 combo",
		stat = "BestCombo",
		goal = 150,
	},
	{
		id = "Combo200",
		family = "Combo",
		tier = "Aura",
		badge = "x200",
		name = "Limitless",
		description = "Reach a x200 combo",
		stat = "BestCombo",
		goal = 200,
		title = true,
	},
	{
		id = "Combo250",
		family = "Combo",
		tier = "Aura",
		badge = "x250",
		name = "High Voltage",
		description = "Reach a x250 combo",
		stat = "BestCombo",
		goal = 250,
	},
	{
		id = "Combo300",
		family = "Combo",
		tier = "Aura",
		badge = "x300",
		name = "Machiavellian",
		description = "Reach a x300 combo",
		stat = "BestCombo",
		goal = 300,
	},
	{
		id = "Combo350",
		family = "Combo",
		tier = "Aura",
		badge = "x350",
		name = "Aura Overload",
		description = "Reach a x350 combo",
		stat = "BestCombo",
		goal = 350,
	},
	{
		id = "Combo400",
		family = "Combo",
		tier = "Aura",
		badge = "x400",
		name = "God Mode",
		description = "Reach a x400 combo",
		stat = "BestCombo",
		goal = 400,
	},
	{
		id = "Combo450",
		family = "Combo",
		tier = "Aura",
		badge = "x450",
		name = "Ascended",
		description = "Reach a x450 combo",
		stat = "BestCombo",
		goal = 450,
	},
	-- Victoires
	{
		id = "MainCharacter",
		family = "Wins",
		tier = "Silver",
		badge = "1",
		name = "Main Character",
		description = "Win a Cup",
		stat = "Wins",
		goal = 1,
		title = true,
	},
	{
		id = "Wins10",
		family = "Wins",
		tier = "Gold",
		badge = "10",
		name = "10 Wins",
		description = "Win 10 Cups",
		stat = "Wins",
		goal = 10,
	},
	{
		id = "TheGOAT",
		family = "Wins",
		tier = "Aura",
		badge = "100",
		name = "The GOAT",
		description = "Win 100 Cups",
		stat = "Wins",
		goal = 100,
		title = true,
	},
	{
		id = "Dynasty",
		family = "Wins",
		tier = "Gold",
		badge = "x3",
		name = "Dynasty",
		description = "Win 3 Cups in a row",
		stat = "BestStreak",
		goal = 3,
	},
	-- Coupes
	{
		id = "NPC",
		family = "Cups",
		tier = "Bronze",
		badge = "1",
		name = "NPC",
		description = "Play your first wave",
		stat = "Wave",
		goal = 1,
		title = true,
	},
	{
		id = "Veteran",
		family = "Cups",
		tier = "Silver",
		badge = "100",
		name = "Veteran",
		description = "Play 100 Cups",
		stat = "Cups",
		goal = 100,
	},
	-- Figures
	{
		id = "FirstFigure",
		family = "Figures",
		tier = "Bronze",
		name = "First Trick",
		description = "Land a trick",
		stat = "Figures",
		goal = 1,
	},
	{
		id = "Mixtape",
		family = "Figures",
		tier = "Silver",
		name = "Mixtape",
		description = "Alternate both tricks 5 times in one combo",
		stat = "Alternations",
		goal = 5,
	},
	{
		id = "FreestyleKing",
		family = "Figures",
		tier = "Gold",
		name = "Freestyle King",
		description = "Land every trick in one Cup",
		stat = "FigureKinds",
		goal = 2,
		title = true,
	},
	-- Sans perdre de vie
	{
		id = "Unbothered",
		family = "Flawless",
		tier = "Gold",
		badge = "10",
		name = "Unbothered",
		description = "Reach wave 10 without losing a life",
		stat = "NoHitWave",
		goal = 10,
		title = true,
	},
	{
		id = "Flawless",
		family = "Flawless",
		tier = "Aura",
		badge = "25",
		name = "Flawless",
		description = "Reach wave 25 without losing a life",
		stat = "NoHitWave",
		goal = 25,
	},
	{
		id = "OldSchool",
		family = "Flawless",
		tier = "Gold",
		badge = "10",
		name = "Old School",
		description = "Reach wave 10 without ever dashing",
		stat = "NoDashWave",
		goal = 10,
	},
	-- Arènes
	{
		id = "IntoTheWoods",
		family = "Arenas",
		tier = "Bronze",
		name = "Into the Woods",
		description = "Reach the Enchanted Forest",
		stat = "Arena",
		goal = 2,
	},
	{
		id = "CityLights",
		family = "Arenas",
		tier = "Silver",
		name = "City Lights",
		description = "Reach Neon City",
		stat = "Arena",
		goal = 3,
	},
	{
		id = "Gladiator",
		family = "Arenas",
		tier = "Gold",
		name = "Gladiator",
		description = "Reach the Colosseum",
		stat = "Arena",
		goal = 4,
	},
	{
		id = "IntoTheFire",
		family = "Arenas",
		tier = "Aura",
		name = "Into the Fire",
		description = "Reach the Inferno",
		stat = "Arena",
		goal = 5,
	},
	{
		id = "VampireSlayer",
		family = "Arenas",
		tier = "Aura",
		badge = "25",
		name = "Vampire Slayer",
		description = "Survive wave 25 in the Inferno",
		stat = "Wins",
		goal = 1,
	},
	{
		id = "GrandSlam",
		family = "Arenas",
		tier = "Aura",
		badge = "5",
		name = "Grand Slam",
		description = "Reach a x50 combo in all 5 arenas in a single Cup",
		stat = "GrandSlam",
		goal = 5,
	},
	-- Survie
	{
		id = "Clutch",
		family = "Survival",
		tier = "Gold",
		badge = "1",
		name = "Clutch",
		description = "Win with only 1 heart left",
		stat = "ClutchWins",
		goal = 1,
	},
	{
		id = "FullHouse",
		family = "Survival",
		tier = "Silver",
		badge = "4",
		name = "Full House",
		description = "Have 4 hearts at once",
		stat = "MaxHearts",
		goal = 4,
	},
	{
		id = "PlotArmor",
		family = "Survival",
		tier = "Gold",
		name = "Plot Armor",
		description = "Come back to life with Phoenix",
		stat = "PhoenixRebirths",
		goal = 1,
		title = true,
	},
	{
		id = "Overtime",
		family = "Survival",
		tier = "Gold",
		badge = "3",
		name = "Overtime",
		description = "Survive 3 waves as the last survivor in one Cup",
		stat = "LastSurvivorWaves",
		goal = 3,
	},
	-- Balles
	{
		id = "JumpRope",
		family = "Balls",
		tier = "Silver",
		badge = "100",
		name = "Jump Rope",
		description = "Jump over 100 rolling balls",
		stat = "RollingJumps",
		goal = 100,
	},
	{
		id = "GhostMode",
		family = "Balls",
		tier = "Silver",
		name = "Ghost Mode",
		description = "Dash through a ball (Ghost card)",
		stat = "GhostPasses",
		goal = 1,
	},
	{
		id = "CloseShave",
		family = "Balls",
		tier = "Gold",
		badge = "1K",
		name = "Close Shave",
		description = "Dodge 1,000 balls up close",
		stat = "Grazes",
		goal = 1000,
	},
	-- Cartes bonus
	{
		id = "MaxedOut",
		family = "Cards",
		tier = "Bronze",
		badge = "x3",
		name = "Maxed Out",
		description = "Pick the same common card 3 times",
		stat = "SameCommon",
		goal = 3,
	},
	{
		id = "Jackpot",
		family = "Cards",
		tier = "Gold",
		name = "Jackpot",
		description = "Pick a legendary card",
		stat = "LegendaryCards",
		goal = 1,
	},
	{
		id = "Royalty",
		family = "Cards",
		tier = "Gold",
		badge = "👑",
		name = "Royalty",
		description = "Win with Arena King",
		stat = "RoyalWins",
		goal = 1,
	},
	-- Niveaux
	{
		id = "Level50",
		family = "Levels",
		tier = "Gold",
		badge = "50",
		name = "Level 50",
		description = "Reach level 50",
		stat = "Level",
		goal = 50,
	},
	{
		id = "TripleDigits",
		family = "Levels",
		tier = "Gold",
		badge = "100",
		name = "Triple Digits",
		description = "Reach level 100",
		stat = "Level",
		goal = 100,
	},
	{
		id = "BigLeagues",
		family = "Levels",
		tier = "Aura",
		badge = "250",
		name = "Big Leagues",
		description = "Reach level 250",
		stat = "Level",
		goal = 250,
	},
	{
		id = "InfiniteAura",
		family = "Levels",
		tier = "Aura",
		badge = "500",
		name = "Infinite Aura",
		description = "Reach level 500",
		stat = "Level",
		goal = 500,
		title = true,
	},
	-- Fidélité et collection
	{
		id = "Day7",
		family = "Loyalty",
		tier = "Bronze",
		badge = "7",
		name = "Day 7",
		description = "Claim the day 7 gift",
		stat = "DailyGift",
		goal = 7,
	},
	{
		id = "ChallengeAccepted",
		family = "Loyalty",
		tier = "Silver",
		badge = "3",
		name = "Challenge Accepted",
		description = "Complete all 3 daily challenges",
		stat = "DailyChallenges",
		goal = 3,
	},
	{
		id = "Weekender",
		family = "Loyalty",
		tier = "Bronze",
		badge = "1",
		name = "Weekender",
		description = "Complete 1 weekly challenge",
		stat = "Weeklies",
		goal = 1,
	},
	{
		id = "WeekWarrior",
		family = "Loyalty",
		tier = "Gold",
		badge = "4",
		name = "Week Warrior",
		description = "Complete 4 weekly challenges",
		stat = "Weeklies",
		goal = 4,
		title = true,
	},
	{
		id = "FirstDrip",
		family = "Loyalty",
		tier = "Bronze",
		badge = "1",
		name = "First Drip",
		description = "Get your first cosmetic",
		stat = "Owned",
		goal = 1,
	},
	{
		id = "Collector",
		family = "Loyalty",
		tier = "Silver",
		badge = "10",
		name = "Collector",
		description = "Get 10 cosmetics",
		stat = "Owned",
		goal = 10,
	},
	-- Tribune et amis
	{
		id = "CalledIt",
		family = "Social",
		tier = "Bronze",
		badge = "1",
		name = "Called It",
		description = "Make 1 correct pick",
		stat = "Predictions",
		goal = 1,
	},
	{
		id = "Oracle",
		family = "Social",
		tier = "Silver",
		badge = "10",
		name = "Oracle",
		description = "Make 10 correct picks",
		stat = "Predictions",
		goal = 10,
	},
	{
		id = "SquadUp",
		family = "Social",
		tier = "Bronze",
		name = "Squad Up",
		description = "Play a Cup with a friend",
		stat = "FriendCups",
		goal = 1,
	},
	{
		id = "CrowdPleaser",
		family = "Social",
		tier = "Gold",
		badge = "8",
		name = "Crowd Pleaser",
		description = "Win a Cup with 8 or more players",
		stat = "CrowdWins",
		goal = 1,
	},
	{
		id = "Incoming",
		family = "Social",
		tier = "Bronze",
		badge = "1",
		name = "Incoming!",
		description = "Hit a player with a throw from the stands",
		stat = "TribuneHits",
		goal = 1,
	},
	{
		id = "Sharpshooter",
		family = "Social",
		tier = "Silver",
		badge = "10",
		name = "Sharpshooter",
		description = "Hit 10 players from the stands",
		stat = "TribuneHits",
		goal = 10,
	},
	{
		id = "ChaosAgent",
		family = "Social",
		tier = "Gold",
		badge = "50",
		name = "Chaos Agent",
		description = "Hit 50 players from the stands",
		stat = "TribuneHits",
		goal = 50,
		title = true,
	},
	-- Trophées cachés
	{
		id = "Combo500",
		family = "Hidden",
		tier = "Hidden",
		name = "Transcendent",
		description = "Reach a x500 combo",
		stat = "BestCombo",
		goal = 500,
		title = true,
	},
	{
		id = "HighlightReel",
		family = "Hidden",
		tier = "Hidden",
		name = "Highlight Reel",
		description = "Reach a x100 combo in the Stadium",
		stat = "ComboSport",
		goal = 100,
	},
	{
		id = "CleanSheet",
		family = "Hidden",
		tier = "Hidden",
		name = "Clean Sheet",
		description = "Clear all 5 Stadium waves without losing a life",
		stat = "CleanSheet",
		goal = 1,
	},
	{
		id = "HatTrick",
		family = "Hidden",
		tier = "Hidden",
		name = "Hat Trick",
		description = "Survive 3 waves in a row in the Stadium without losing a life",
		stat = "HatTrick",
		goal = 1,
	},
	{
		id = "LightAsALeaf",
		family = "Hidden",
		tier = "Hidden",
		name = "Light as a Leaf",
		description = "Clear all 5 Forest waves without losing a life",
		stat = "LightAsALeaf",
		goal = 1,
	},
	{
		id = "ForestFlow",
		family = "Hidden",
		tier = "Hidden",
		name = "Forest Flow",
		description = "Reach a x50 combo in the Forest",
		stat = "ComboForest",
		goal = 50,
	},
	{
		id = "PowerSurge",
		family = "Hidden",
		tier = "Hidden",
		name = "Power Surge",
		description = "Reach a x50 combo in Neon City",
		stat = "ComboNeon",
		goal = 50,
	},
	{
		id = "Glitch",
		family = "Hidden",
		tier = "Hidden",
		name = "Glitch",
		description = "Clear all 5 Neon City waves without losing a life",
		stat = "Glitch",
		goal = 1,
	},
	{
		id = "ThumbsUp",
		family = "Hidden",
		tier = "Hidden",
		name = "Thumbs Up",
		description = "Clear all 5 Colosseum waves without losing a life",
		stat = "ThumbsUp",
		goal = 1,
	},
	{
		id = "LastGladiator",
		family = "Hidden",
		tier = "Hidden",
		name = "Last Gladiator",
		description = "Be the last one standing in a 12-player Cup, in the Colosseum",
		stat = "LastGladiator",
		goal = 1,
	},
	{
		id = "Fireproof",
		family = "Hidden",
		tier = "Hidden",
		name = "Fireproof",
		description = "Reach a x50 combo in the Inferno",
		stat = "ComboInferno",
		goal = 50,
	},
	{
		id = "Bloodless",
		family = "Hidden",
		tier = "Hidden",
		name = "Bloodless",
		description = "Clear all 5 Inferno waves without losing a life",
		stat = "Bloodless",
		goal = 1,
	},
	{
		id = "Marathon",
		family = "Hidden",
		tier = "Hidden",
		name = "Marathon",
		description = "Finish 5 Cups in one day",
		stat = "Marathon",
		goal = 5,
	},
	{
		id = "FastStart",
		family = "Hidden",
		tier = "Hidden",
		name = "Fast Start",
		description = "Reach a x10 combo in wave 1",
		stat = "ComboWave1",
		goal = 10,
	},
	{
		id = "CloseCall",
		family = "Hidden",
		tier = "Hidden",
		name = "Close Call",
		description = "Your bubble blocks a ball that would have eliminated you on your last heart",
		stat = "CloseCall",
		goal = 1,
	},
	{
		id = "TripleJump",
		family = "Hidden",
		tier = "Hidden",
		name = "Triple Jump",
		description = "Clear 3 rolling balls in a single jump",
		stat = "TripleJump",
		goal = 1,
	},
}

-- Familles dans l'ordre de la planche, avec leur nom affiché.
local families: { { id: Family, name: string } } = {
	{ id = "Waves", name = "Waves" },
	{ id = "Combo", name = "Combo" },
	{ id = "Wins", name = "Wins" },
	{ id = "Cups", name = "Cups" },
	{ id = "Figures", name = "Tricks" },
	{ id = "Flawless", name = "No lives lost" },
	{ id = "Arenas", name = "Arenas" },
	{ id = "Survival", name = "Survival" },
	{ id = "Balls", name = "Balls" },
	{ id = "Cards", name = "Bonus cards" },
	{ id = "Levels", name = "Levels" },
	{ id = "Loyalty", name = "Loyalty & collection" },
	{ id = "Social", name = "Stands & friends" },
	{ id = "Hidden", name = "Hidden trophies" },
}

local byId: { [string]: Achievement } = {}
for _, achievement in list do
	byId[achievement.id] = achievement
end

return {
	list = list,
	byId = byId,
	families = families,
}
