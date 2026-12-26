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
	| "SuddenDeathWaves"
	| "RollingJumps" -- balles roulantes sautées, au total
	| "GhostPasses" -- balles traversées en dash avec Fantôme
	| "SameCommon" -- même carte commune prise dans une Coupe (record)
	| "RoyalWins" -- victoires avec Roi de l'arène
	| "DailyGift" -- jour du cadeau de connexion (record)
	| "DailyChallenges" -- défis du jour réussis le même jour (record)
	| "Predictions" -- pronostics justes
	| "TribuneHits" -- joueurs gênés depuis la tribune
	| "FriendCups" -- Coupes jouées avec un ami
	| "CrowdWins" -- victoires à 8 joueurs ou plus
	| "GrandSlam" -- arènes avec un combo x50 dans une même Coupe (record)
	| "Marathon" -- Coupes jouées jusqu'au bout le même jour (record)
	| "ComboInferno"
	-- Trophées cachés : un compteur par trophée, 1 = réussi (TreasureHunter : pas encore alimenté).
	| "CleanSheet"
	| "HatTrick"
	| "LightAsALeaf"
	| "Glitch"
	| "ThumbsUp"
	| "LastGladiator"
	| "Bloodless"
	| "CloseCall"
	| "TripleJump"
	| "TreasureHunter"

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
		name = "Vague 5",
		description = "Atteindre la vague 5",
		stat = "Wave",
		goal = 5,
	},
	{
		id = "LockedIn",
		family = "Waves",
		tier = "Silver",
		badge = "10",
		name = "Locked In",
		description = "Atteindre la vague 10",
		stat = "Wave",
		goal = 10,
		title = true,
	},
	{
		id = "Wave15",
		family = "Waves",
		tier = "Silver",
		badge = "15",
		name = "Vague 15",
		description = "Atteindre la vague 15",
		stat = "Wave",
		goal = 15,
	},
	{
		id = "BuiltDifferent",
		family = "Waves",
		tier = "Gold",
		badge = "20",
		name = "Built Different",
		description = "Atteindre la vague 20",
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
		description = "Atteindre la vague 25",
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
		description = "Atteindre un combo x5",
		stat = "BestCombo",
		goal = 5,
	},
	{
		id = "Combo10",
		family = "Combo",
		tier = "Silver",
		badge = "x10",
		name = "Combo x10",
		description = "Atteindre un combo x10",
		stat = "BestCombo",
		goal = 10,
	},
	{
		id = "Unstoppable",
		family = "Combo",
		tier = "Silver",
		badge = "x15",
		name = "Unstoppable",
		description = "Atteindre un combo x15",
		stat = "BestCombo",
		goal = 15,
	},
	{
		id = "AuraFarmer",
		family = "Combo",
		tier = "Gold",
		badge = "x20",
		name = "Aura Farmer",
		description = "Atteindre un combo x20",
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
		description = "Atteindre un combo x35",
		stat = "BestCombo",
		goal = 35,
	},
	{
		id = "Combo50",
		family = "Combo",
		tier = "Gold",
		badge = "x50",
		name = "Mega Combo",
		description = "Atteindre un combo x50",
		stat = "BestCombo",
		goal = 50,
	},
	{
		id = "Combo75",
		family = "Combo",
		tier = "Aura",
		badge = "x75",
		name = "Legendary",
		description = "Atteindre un combo x75",
		stat = "BestCombo",
		goal = 75,
	},
	{
		id = "Combo80",
		family = "Combo",
		tier = "Aura",
		badge = "x80",
		name = "Ultra Combo",
		description = "Atteindre un combo x80",
		stat = "BestCombo",
		goal = 80,
	},
	{
		id = "Combo100",
		family = "Combo",
		tier = "Aura",
		badge = "x100",
		name = "Divine",
		description = "Atteindre un combo x100",
		stat = "BestCombo",
		goal = 100,
	},
	{
		id = "Combo150",
		family = "Combo",
		tier = "Aura",
		badge = "x150",
		name = "Supernova",
		description = "Atteindre un combo x150",
		stat = "BestCombo",
		goal = 150,
	},
	{
		id = "Combo200",
		family = "Combo",
		tier = "Aura",
		badge = "x200",
		name = "Limitless",
		description = "Atteindre un combo x200",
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
		description = "Atteindre un combo x250",
		stat = "BestCombo",
		goal = 250,
	},
	{
		id = "Combo300",
		family = "Combo",
		tier = "Aura",
		badge = "x300",
		name = "Machiavellian",
		description = "Atteindre un combo x300",
		stat = "BestCombo",
		goal = 300,
	},
	{
		id = "Combo350",
		family = "Combo",
		tier = "Aura",
		badge = "x350",
		name = "Aura Overload",
		description = "Atteindre un combo x350",
		stat = "BestCombo",
		goal = 350,
	},
	{
		id = "Combo400",
		family = "Combo",
		tier = "Aura",
		badge = "x400",
		name = "God Mode",
		description = "Atteindre un combo x400",
		stat = "BestCombo",
		goal = 400,
	},
	{
		id = "Combo450",
		family = "Combo",
		tier = "Aura",
		badge = "x450",
		name = "Ascended",
		description = "Atteindre un combo x450",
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
		description = "Gagner une Coupe",
		stat = "Wins",
		goal = 1,
		title = true,
	},
	{
		id = "Wins10",
		family = "Wins",
		tier = "Gold",
		badge = "10",
		name = "10 victoires",
		description = "Gagner 10 Coupes",
		stat = "Wins",
		goal = 10,
	},
	{
		id = "TheGOAT",
		family = "Wins",
		tier = "Aura",
		badge = "100",
		name = "The GOAT",
		description = "Gagner 100 Coupes",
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
		description = "Gagner 3 Coupes de suite",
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
		description = "Jouer ta 1re vague",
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
		description = "Jouer 100 Coupes",
		stat = "Cups",
		goal = 100,
	},
	-- Figures
	{
		id = "FirstFigure",
		family = "Figures",
		tier = "Bronze",
		name = "1re figure",
		description = "Réussir une figure",
		stat = "Figures",
		goal = 1,
	},
	{
		id = "Mixtape",
		family = "Figures",
		tier = "Silver",
		name = "Mixtape",
		description = "Alterner les 2 figures 5 fois dans un combo",
		stat = "Alternations",
		goal = 5,
	},
	{
		id = "FreestyleKing",
		family = "Figures",
		tier = "Gold",
		name = "Freestyle King",
		description = "Réussir toutes les figures en une Coupe",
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
		description = "Atteindre la vague 10 sans perdre de vie",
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
		description = "Atteindre la vague 25 sans perdre de vie",
		stat = "NoHitWave",
		goal = 25,
	},
	{
		id = "OldSchool",
		family = "Flawless",
		tier = "Gold",
		badge = "10",
		name = "Old School",
		description = "Atteindre la vague 10 sans jamais dasher",
		stat = "NoDashWave",
		goal = 10,
	},
	-- Arènes
	{
		id = "IntoTheWoods",
		family = "Arenas",
		tier = "Bronze",
		name = "Into the Woods",
		description = "Arriver dans Enchanted Forest",
		stat = "Arena",
		goal = 2,
	},
	{
		id = "CityLights",
		family = "Arenas",
		tier = "Silver",
		name = "City Lights",
		description = "Arriver à Neon City",
		stat = "Arena",
		goal = 3,
	},
	{
		id = "Gladiator",
		family = "Arenas",
		tier = "Gold",
		name = "Gladiator",
		description = "Arriver au Colosseum",
		stat = "Arena",
		goal = 4,
	},
	{
		id = "IntoTheFire",
		family = "Arenas",
		tier = "Aura",
		name = "Into the Fire",
		description = "Arriver dans l'Inferno",
		stat = "Arena",
		goal = 5,
	},
	{
		id = "VampireSlayer",
		family = "Arenas",
		tier = "Aura",
		badge = "25",
		name = "Vampire Slayer",
		description = "Survivre à la vague 25 de l'Inferno",
		stat = "Wins",
		goal = 1,
	},
	{
		id = "GrandSlam",
		family = "Arenas",
		tier = "Aura",
		badge = "5",
		name = "Grand Slam",
		description = "Atteindre un combo x50 dans chacune des 5 arènes, en une seule Coupe",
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
		description = "Gagner avec 1 seul cœur",
		stat = "ClutchWins",
		goal = 1,
	},
	{
		id = "FullHouse",
		family = "Survival",
		tier = "Silver",
		badge = "5",
		name = "Full House",
		description = "Avoir 5 cœurs en même temps",
		stat = "MaxHearts",
		goal = 5,
	},
	{
		id = "PlotArmor",
		family = "Survival",
		tier = "Gold",
		name = "Plot Armor",
		description = "Renaître avec Phénix",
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
		description = "Survivre à 3 vagues en mort subite",
		stat = "SuddenDeathWaves",
		goal = 3,
	},
	-- Balles
	{
		id = "JumpRope",
		family = "Balls",
		tier = "Silver",
		badge = "100",
		name = "Jump Rope",
		description = "Sauter 100 balles roulantes",
		stat = "RollingJumps",
		goal = 100,
	},
	{
		id = "GhostMode",
		family = "Balls",
		tier = "Silver",
		name = "Ghost Mode",
		description = "Traverser une balle en dash (carte Fantôme)",
		stat = "GhostPasses",
		goal = 1,
	},
	{
		id = "CloseShave",
		family = "Balls",
		tier = "Gold",
		badge = "1K",
		name = "Close Shave",
		description = "Frôler 1 000 balles",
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
		description = "Prendre 3 fois la même carte commune",
		stat = "SameCommon",
		goal = 3,
	},
	{
		id = "Jackpot",
		family = "Cards",
		tier = "Gold",
		name = "Jackpot",
		description = "Prendre une carte légendaire",
		stat = "LegendaryCards",
		goal = 1,
	},
	{
		id = "Royalty",
		family = "Cards",
		tier = "Gold",
		badge = "Roi",
		name = "Royalty",
		description = "Gagner avec Roi de l'arène",
		stat = "RoyalWins",
		goal = 1,
	},
	-- Niveaux
	{
		id = "Level50",
		family = "Levels",
		tier = "Gold",
		badge = "50",
		name = "Niveau 50",
		description = "Atteindre le niveau 50",
		stat = "Level",
		goal = 50,
	},
	{
		id = "TripleDigits",
		family = "Levels",
		tier = "Gold",
		badge = "100",
		name = "Triple Digits",
		description = "Atteindre le niveau 100",
		stat = "Level",
		goal = 100,
	},
	{
		id = "BigLeagues",
		family = "Levels",
		tier = "Aura",
		badge = "250",
		name = "Big Leagues",
		description = "Atteindre le niveau 250",
		stat = "Level",
		goal = 250,
	},
	{
		id = "InfiniteAura",
		family = "Levels",
		tier = "Aura",
		badge = "500",
		name = "Infinite Aura",
		description = "Atteindre le niveau 500",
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
		description = "Recevoir le cadeau du 7e jour",
		stat = "DailyGift",
		goal = 7,
	},
	{
		id = "ChallengeAccepted",
		family = "Loyalty",
		tier = "Silver",
		badge = "3",
		name = "Challenge Accepted",
		description = "Réussir les 3 défis du jour",
		stat = "DailyChallenges",
		goal = 3,
	},
	{
		id = "FirstDrip",
		family = "Loyalty",
		tier = "Bronze",
		badge = "1",
		name = "First Drip",
		description = "Obtenir ton 1er cosmétique",
		stat = "Owned",
		goal = 1,
	},
	{
		id = "Collector",
		family = "Loyalty",
		tier = "Silver",
		badge = "10",
		name = "Collector",
		description = "Obtenir 10 cosmétiques",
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
		description = "Faire 1 pronostic juste",
		stat = "Predictions",
		goal = 1,
	},
	{
		id = "Oracle",
		family = "Social",
		tier = "Silver",
		badge = "10",
		name = "Oracle",
		description = "Faire 10 pronostics justes",
		stat = "Predictions",
		goal = 10,
	},
	{
		id = "SquadUp",
		family = "Social",
		tier = "Bronze",
		name = "Squad Up",
		description = "Jouer une Coupe avec un ami",
		stat = "FriendCups",
		goal = 1,
	},
	{
		id = "CrowdPleaser",
		family = "Social",
		tier = "Gold",
		badge = "8",
		name = "Crowd Pleaser",
		description = "Gagner à 8 joueurs ou plus",
		stat = "CrowdWins",
		goal = 1,
	},
	{
		id = "Incoming",
		family = "Social",
		tier = "Bronze",
		badge = "1",
		name = "Incoming!",
		description = "Gêner un joueur avec un lancer depuis la tribune",
		stat = "TribuneHits",
		goal = 1,
	},
	{
		id = "Sharpshooter",
		family = "Social",
		tier = "Silver",
		badge = "10",
		name = "Sharpshooter",
		description = "Gêner 10 joueurs depuis la tribune",
		stat = "TribuneHits",
		goal = 10,
	},
	{
		id = "ChaosAgent",
		family = "Social",
		tier = "Gold",
		badge = "50",
		name = "Chaos Agent",
		description = "Gêner 50 joueurs depuis la tribune",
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
		description = "Atteindre un combo x500",
		stat = "BestCombo",
		goal = 500,
		title = true,
	},
	{
		id = "HighlightReel",
		family = "Hidden",
		tier = "Hidden",
		name = "Highlight Reel",
		description = "Atteindre un combo x100 dans le Stadium",
		stat = "ComboSport",
		goal = 100,
	},
	{
		id = "CleanSheet",
		family = "Hidden",
		tier = "Hidden",
		name = "Clean Sheet",
		description = "Traverser les 5 vagues du Stadium sans perdre de vie",
		stat = "CleanSheet",
		goal = 1,
	},
	{
		id = "HatTrick",
		family = "Hidden",
		tier = "Hidden",
		name = "Hat Trick",
		description = "Survivre à 3 vagues de suite sans perdre de vie dans le Stadium",
		stat = "HatTrick",
		goal = 1,
	},
	{
		id = "LightAsALeaf",
		family = "Hidden",
		tier = "Hidden",
		name = "Light as a Leaf",
		description = "Traverser les 5 vagues de la forêt sans perdre de vie",
		stat = "LightAsALeaf",
		goal = 1,
	},
	{
		id = "ForestFlow",
		family = "Hidden",
		tier = "Hidden",
		name = "Forest Flow",
		description = "Atteindre un combo x50 dans la forêt",
		stat = "ComboForest",
		goal = 50,
	},
	{
		id = "PowerSurge",
		family = "Hidden",
		tier = "Hidden",
		name = "Power Surge",
		description = "Atteindre un combo x50 dans Neon City",
		stat = "ComboNeon",
		goal = 50,
	},
	{
		id = "Glitch",
		family = "Hidden",
		tier = "Hidden",
		name = "Glitch",
		description = "Traverser les 5 vagues de Neon City sans perdre de vie",
		stat = "Glitch",
		goal = 1,
	},
	{
		id = "ThumbsUp",
		family = "Hidden",
		tier = "Hidden",
		name = "Thumbs Up",
		description = "Traverser les 5 vagues du Colosseum sans perdre de vie",
		stat = "ThumbsUp",
		goal = 1,
	},
	{
		id = "LastGladiator",
		family = "Hidden",
		tier = "Hidden",
		name = "Last Gladiator",
		description = "Être le dernier survivant d'une Coupe à 12, dans le Colosseum",
		stat = "LastGladiator",
		goal = 1,
	},
	{
		id = "Fireproof",
		family = "Hidden",
		tier = "Hidden",
		name = "Fireproof",
		description = "Atteindre un combo x50 dans l'Inferno",
		stat = "ComboInferno",
		goal = 50,
	},
	{
		id = "Bloodless",
		family = "Hidden",
		tier = "Hidden",
		name = "Bloodless",
		description = "Battre le vampire (vague 25 de l'Inferno) sans perdre une seule vie",
		stat = "Bloodless",
		goal = 1,
	},
	{
		id = "Marathon",
		family = "Hidden",
		tier = "Hidden",
		name = "Marathon",
		description = "Jouer 5 Coupes jusqu'au bout le même jour",
		stat = "Marathon",
		goal = 5,
	},
	{
		id = "FastStart",
		family = "Hidden",
		tier = "Hidden",
		name = "Fast Start",
		description = "Faire un combo x10 dès la vague 1",
		stat = "ComboWave1",
		goal = 10,
	},
	{
		id = "CloseCall",
		family = "Hidden",
		tier = "Hidden",
		name = "Close Call",
		description = "La bulle bloque la balle qui t'aurait éliminé, alors qu'il ne te reste qu'un cœur",
		stat = "CloseCall",
		goal = 1,
	},
	{
		id = "TripleJump",
		family = "Hidden",
		tier = "Hidden",
		name = "Triple Jump",
		description = "Sauter 3 balles roulantes en un seul saut",
		stat = "TripleJump",
		goal = 1,
	},
	{
		id = "TreasureHunter",
		family = "Hidden",
		tier = "Hidden",
		name = "Treasure Hunter",
		description = "Trouver les 5 objets cachés dans le décor des 5 arènes",
		stat = "TreasureHunter",
		goal = 1,
	},
}

-- Familles dans l'ordre de la planche, avec leur nom affiché.
local families: { { id: Family, name: string } } = {
	{ id = "Waves", name = "Vagues" },
	{ id = "Combo", name = "Combo" },
	{ id = "Wins", name = "Victoires" },
	{ id = "Cups", name = "Coupes" },
	{ id = "Figures", name = "Figures" },
	{ id = "Flawless", name = "Sans perdre de vie" },
	{ id = "Arenas", name = "Arènes" },
	{ id = "Survival", name = "Survie" },
	{ id = "Balls", name = "Balles" },
	{ id = "Cards", name = "Cartes bonus" },
	{ id = "Levels", name = "Niveaux" },
	{ id = "Loyalty", name = "Fidélité et collection" },
	{ id = "Social", name = "Tribune et amis" },
	{ id = "Hidden", name = "Trophées cachés" },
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
