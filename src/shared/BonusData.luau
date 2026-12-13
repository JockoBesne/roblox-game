--!strict
-- Les bonus (GAME.md, section 5). Le serveur s'en sert pour le tirage et les effets, le client pour
-- afficher les cartes. Les `id` ne changent pas (ils passent par le réseau) ; noms et textes : côté marketing.

export type Rarity = "Common" | "Rare" | "Epic" | "Legendary"
export type Bonus = {
	id: string,
	rarity: Rarity,
	max: number?, -- cumul maximum par manche ; nil = sans limite
	name: string,
	description: string,
}

local list: { Bonus } = {
	{ id = "LightFeet", rarity = "Common", max = 2, name = "Pieds légers", description = "Tu cours 10 % plus vite" },
	{
		id = "FastDash",
		rarity = "Common",
		max = 2,
		name = "Dash rapide",
		description = "Ton dash recharge 0,5 s plus vite",
	},
	{
		id = "LongDash",
		rarity = "Common",
		max = 3,
		name = "Dash long",
		description = "Ton dash va 3 studs plus loin",
	},
	{
		id = "Spring",
		rarity = "Common",
		max = 3,
		name = "Ressort",
		description = "Tu sautes 2 studs plus haut",
	},
	{
		id = "PiggyBank",
		rarity = "Common",
		max = 2,
		name = "Tirelire",
		description = "+20 % de pièces jusqu'à la fin de la manche",
	},
	{
		id = "DoubleDash",
		rarity = "Rare",
		max = 1,
		name = "Double dash",
		description = "2 dashs d'affilée avant la recharge",
	},
	{ id = "ExtraLife", rarity = "Rare", max = 1, name = "Vie en plus", description = "+1 cœur (5 au maximum)" },
	{
		id = "BubbleShield",
		rarity = "Rare",
		max = 1,
		name = "Bouclier bulle",
		description = "Une bulle bloque la prochaine balle",
	},
	{
		id = "Reflexes",
		rarity = "Common",
		max = 2,
		name = "Réflexes",
		description = "+0,3 s d'invincibilité après une touche",
	},
	{
		id = "LongBreath",
		rarity = "Common",
		max = 2,
		name = "Souffle long",
		description = "Ton combo tient 2 s de plus",
	},
	{
		id = "Grazer",
		rarity = "Common",
		max = 2,
		name = "Frôleur",
		description = "+1 pièce quand une balle te frôle",
	},
	{
		id = "Lynx",
		rarity = "Rare",
		max = 1,
		name = "Œil de lynx",
		description = "Les canons qui te visent s'allument plus tôt pour toi",
	},
	{
		id = "Ghost",
		rarity = "Epic",
		max = 1,
		name = "Fantôme",
		description = "Les balles te traversent pendant le dash",
	},
	{
		id = "Recovery",
		rarity = "Epic",
		max = 1,
		name = "Récupération",
		description = "Un cœur perdu revient après 20 s sans être touché",
	},
	-- Légendaires : à partir de la vague Config.Bonuses.LegendaryFromWave.
	{
		id = "Phoenix",
		rarity = "Legendary",
		max = 1,
		name = "Phénix",
		description = "Tu renais une fois avec 1 cœur",
	},
	{
		id = "ArenaKing",
		rarity = "Legendary",
		max = 1,
		name = "Roi de l'arène",
		description = "Pièces ×2 et aura dorée",
	},
	{
		id = "EternalShield",
		rarity = "Legendary",
		max = 1,
		name = "Bouclier éternel",
		description = "Ta bulle revient 20 s après chaque balle bloquée",
	},
}

local byId: { [string]: Bonus } = {}
for _, bonus in list do
	byId[bonus.id] = bonus
end

-- Règle des cumuls (décidée par Paul et Gwendal) : commune 2 fois (3 pour Dash long et Ressort, #65), rare 1 fois. Épiques et légendaires sont des
-- cartes « joker » : un seul emplacement, une nouvelle carte joker remplace l'ancienne (qui ne revient pas de la manche).
-- Une nouvelle carte joker doit avoir max = 1 et son effet retiré dans removeJoker (Systems/Bonuses).
local function isJoker(bonus: Bonus): boolean
	return bonus.rarity == "Epic" or bonus.rarity == "Legendary"
end

return {
	list = list,
	isJoker = isJoker,
	byId = byId,
	-- Chances d'une carte selon sa rareté, en %.
	rarityWeights = { Common = 60, Rare = 28, Epic = 10, Legendary = 2 } :: { [Rarity]: number },
	-- Couleur des cartes selon la rareté : gris clair, bleu, violet, doré (codes connus des joueurs).
	rarityColors = {
		Common = Color3.fromRGB(190, 196, 208),
		Rare = Color3.fromRGB(60, 140, 255),
		Epic = Color3.fromRGB(170, 80, 255),
		Legendary = Color3.fromRGB(255, 195, 40),
	} :: { [Rarity]: Color3 },
}
