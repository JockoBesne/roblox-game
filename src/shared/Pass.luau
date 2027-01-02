--!strict
-- Passe de saison (GAME.md, section 7) : 30 paliers, une voie gratuite et une voie Or. Données lues par le serveur
-- (Systems/Pass) et par l'interface (Controllers/PassMenu). Tout se règle ici.
-- - On avance avec des étoiles, pas avec l'XP (l'XP d'une Coupe grimpe trop avec l'arène) : les défis du jour en
--   donnent le plus (100 par jour, un palier), une Coupe donne une étoile par vague survécue.
-- - Voie gratuite : un palier sur deux, plus tous les grands paliers (5, 10, 15…). Voie Or : tous les paliers.
--   La voie Or donne des pièces, des cosmétiques et plus d'XP (Pass.perks) : rien de plus pendant la manche.
-- - Montants et auras de Gwendal (#260, 27/12/2026).

-- item : objet du catalogue. Le joueur l'a déjà : il reçoit les pièces (coins) à la place. Sans item : les pièces.
export type Reward = { coins: number, item: string? }

local Pass = {}

-- Nouvelle saison : augmenter season et repousser endDay. Les étoiles et récompenses de l'ancienne repartent de zéro
-- (ce qui n'a pas été récupéré est perdu : laisser quelques jours entre endDay et la nouvelle saison).
Pass.season = 1
-- Jour (Daily.day, UTC) où la saison se termine : plus d'étoiles ni d'achat, mais on peut encore récupérer ses gains.
Pass.endDay = DateTime.fromUniversalTime(2027, 2, 2).UnixTimestamp // 86400

Pass.tiers = 30
Pass.starsPerTier = 100
Pass.bigEvery = 5 -- un grand palier tous les 5
-- Auras de la saison, par case (Pass.key). King's Aura est introuvable ailleurs ; les autres se vendent aussi en pièces.
Pass.items = {
	F15 = "SpiritGlow",
	F30 = "SoulFire",
	G10 = "LuckySpark",
	G20 = "Overcharged",
	G30 = "KingsAura",
} :: { [string]: string }
Pass.price = 10000 -- pièces (toute la voie Or en rend 3 600, plus les 3 auras)

-- Avantages du passe Or (Paul, 02/01/2027), dès l'achat et jusqu'à la saison suivante (PassRules.gold).
Pass.perks = {
	XP = 0.2, -- Coupes et vagues infinies : +20 % d'XP, ajoutés au bonus « ami » (PlayerDataRules.withBonus)
	Afk = 2, -- AFK FARM : XP multipliée par 2 ; limite du jour (Config.Training.DailySeconds) inchangée
}

Pass.challengeStars = { Easy = 20, Medium = 30, Hard = 50 } :: { [string]: number }
Pass.starsPerWave = 1

-- Pièces d'une case : petit palier, et grand palier de chaque voie.
local SMALL = 100
local BIG_FREE = 250
local BIG_GOLD = 400

function Pass.isBig(tier: number): boolean
	return tier % Pass.bigEvery == 0
end

-- Récompense d'une case, nil si le palier n'a rien sur cette voie (ou n'existe pas).
function Pass.reward(tier: number, gold: boolean): Reward?
	if tier < 1 or tier > Pass.tiers or tier ~= math.floor(tier) then
		return nil
	end
	if Pass.isBig(tier) then
		return { coins = if gold then BIG_GOLD else BIG_FREE, item = Pass.items[Pass.key(tier, gold)] }
	elseif gold or tier % 2 == 1 then
		return { coins = SMALL }
	end
	return nil
end

-- Palier atteint avec ces étoiles (0 à Pass.tiers).
function Pass.tierOf(stars: number): number
	return math.clamp(stars // Pass.starsPerTier, 0, Pass.tiers)
end

-- Clé d'une case récupérée dans la sauvegarde : « F3 » (gratuite) ou « G3 » (Or). Ne pas changer.
function Pass.key(tier: number, gold: boolean): string
	return (if gold then "G" else "F") .. tier
end

-- État du passe d'un joueur : sauvegarde (PassRules) et attribut Pass (JSON).
export type State = {
	Season: number,
	Stars: number,
	Gold: boolean, -- passe Or acheté
	Claimed: { [string]: boolean }, -- cases récupérées (Pass.key)
}

-- La case peut être récupérée maintenant. Même règle pour l'affichage et pour le serveur, qui décide.
function Pass.claimable(state: State, tier: number, gold: boolean): boolean
	return Pass.reward(tier, gold) ~= nil
		and tier <= Pass.tierOf(state.Stars)
		and (state.Gold or not gold)
		and not state.Claimed[Pass.key(tier, gold)]
end

return Pass
