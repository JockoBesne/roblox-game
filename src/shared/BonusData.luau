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
	{ id = "LightFeet", rarity = "Common", max = 2, name = "Light Feet", description = "You run 10% faster" },
	{
		id = "FastDash",
		rarity = "Common",
		max = 2,
		name = "Fast Dash",
		description = "Your dash recharges 0.5 s faster",
	},
	{
		id = "LongDash",
		rarity = "Common",
		max = 3,
		name = "Long Dash",
		description = "Your dash goes 3 studs further",
	},
	{
		id = "Spring",
		rarity = "Common",
		max = 3,
		name = "Spring",
		description = "You jump 2 studs higher",
	},
	{
		id = "PiggyBank",
		rarity = "Common",
		max = 2,
		name = "Piggy Bank",
		description = "+20% coins until the end of the Cup",
	},
	{
		id = "DoubleDash",
		rarity = "Rare",
		max = 1,
		name = "Double Dash",
		description = "2 dashes in a row before recharging",
	},
	{ id = "ExtraLife", rarity = "Rare", max = 1, name = "Extra Life", description = "+1 heart (5 max)" },
	{
		id = "BubbleShield",
		rarity = "Rare",
		max = 1,
		name = "Bubble Shield",
		description = "A bubble blocks the next ball",
	},
	{
		id = "Reflexes",
		rarity = "Common",
		max = 2,
		name = "Reflexes",
		description = "+0.3 s of invincibility after a hit",
	},
	{
		id = "LongBreath",
		rarity = "Common",
		max = 2,
		name = "Long Breath",
		description = "Your combo lasts 2 s longer",
	},
	{
		id = "Grazer",
		rarity = "Common",
		max = 2,
		name = "Daredevil",
		description = "+1 coin when you dodge a ball up close",
	},
	{
		id = "Lynx",
		rarity = "Rare",
		max = 1,
		name = "Eagle Eye",
		description = "Cannons aiming at you light up earlier for you",
	},
	{
		id = "Ghost",
		rarity = "Epic",
		max = 1,
		name = "Ghost",
		description = "Balls pass through you while you dash",
	},
	{
		id = "Recovery",
		rarity = "Epic",
		max = 1,
		name = "Recovery",
		description = "A lost heart comes back after 20 s without getting hit",
	},
	{
		id = "Clover",
		rarity = "Common",
		max = 2,
		name = "Lucky Clover",
		description = "Epic and legendary cards show up 1.5× more often",
	},
	{
		id = "StyleMagnet",
		rarity = "Common",
		max = 2,
		name = "Thrill Magnet",
		description = "Your dodges count from 1 stud further",
	},
	{
		id = "Momentum",
		rarity = "Common",
		max = 2,
		name = "Momentum",
		description = "+15% speed for 2 s after dodging during a trick",
	},
	{
		id = "Flawless",
		rarity = "Common",
		max = 2,
		name = "Flawless",
		description = "+10 coins if you finish the wave without getting hit",
	},
	{
		id = "Shockwave",
		rarity = "Rare",
		max = 1,
		name = "Shockwave",
		description = "When you lose a heart, nearby balls burst",
	},
	{
		id = "SafetyNet",
		rarity = "Rare",
		max = 1,
		name = "Safety Net",
		description = "When hit, you only lose half your combo",
	},
	{
		id = "Adrenaline",
		rarity = "Rare",
		max = 1,
		name = "Adrenaline",
		description = "At 1 heart: +20% speed and dash recharges 1 s faster",
	},
	{
		id = "Artist",
		rarity = "Rare",
		max = 1,
		name = "Artist",
		description = "Dodging during a trick gives 1 extra combo point",
	},
	{
		id = "AuraBubble",
		rarity = "Epic",
		max = 1,
		name = "Aura Bubble",
		description = "Every 10 combo points, a bubble (once per wave)",
	},
	{
		id = "Pact",
		rarity = "Epic",
		max = 1,
		name = "Vampire Pact",
		description = "You lose 1 heart, but your dash recharges 2× faster",
	},
	-- Légendaires : à partir de la vague Config.Bonuses.LegendaryFromWave.
	{
		id = "Phoenix",
		rarity = "Legendary",
		max = 1,
		name = "Phoenix",
		description = "Come back once with 1 heart",
	},
	{
		id = "ArenaKing",
		rarity = "Legendary",
		max = 1,
		name = "Arena King",
		description = "+100% coins and a golden aura",
	},
	{
		id = "EternalShield",
		rarity = "Legendary",
		max = 1,
		name = "Eternal Shield",
		description = "Your bubble comes back 20 s after each blocked ball",
	},
	{
		id = "AuraStorm",
		rarity = "Legendary",
		max = 1,
		name = "Aura Storm",
		description = "Every 15 combo points, all balls burst (once per wave)",
	},
}

local byId: { [string]: Bonus } = {}
for _, bonus in list do
	byId[bonus.id] = bonus
end

-- Règle des cumuls (décidée par Paul et Gwendal) : commune 2 fois (3 pour Dash long et Ressort, #65), rare 1 fois. Épiques et légendaires sont des
-- cartes « joker » : deux cases. Quand les deux sont pleines, le joueur choisit laquelle remplacer (l'ancienne ne
-- revient pas de la manche) ou jette la nouvelle.
-- Une nouvelle carte joker doit avoir max = 1 et un attribut booléen à son id (écrit et retiré par Systems/Bonuses).
local function isJoker(bonus: Bonus): boolean
	return bonus.rarity == "Epic" or bonus.rarity == "Legendary"
end

-- Attributs du joueur, un par case joker : id de la carte tenue ("" = vide).
local jokerSlots = { "Joker", "Joker2" }

-- Carte active de chaque case, "" si libre. Une carte consommée (Phénix après renaissance : attribut à son id remis
-- à false) libère sa case.
local function heldJokers(player: Instance): { string }
	local held = {}
	for index, attribute in jokerSlots do
		local id = player:GetAttribute(attribute)
		held[index] = if typeof(id) == "string" and id ~= "" and player:GetAttribute(id) ~= false then id else ""
	end
	return held
end

return {
	jokerSlots = jokerSlots,
	heldJokers = heldJokers,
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
