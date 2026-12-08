--!strict
-- Les bonus du prototype (GAME.md, section 5). Le serveur s'en sert pour le tirage et les effets, le client pour
-- afficher les cartes. Les `id` ne changent pas (ils passent par le réseau) ; noms et textes : côté marketing.

export type Rarity = "Common" | "Rare" | "Epic" | "Legendary"
export type Bonus = {
	id: string,
	rarity: Rarity,
	max: number?, -- cumul maximum ; nil = sans limite
	name: string,
	description: string,
}

local list: { Bonus } = {
	{ id = "LightFeet", rarity = "Common", max = 3, name = "Pieds légers", description = "+10 % de vitesse" },
	{ id = "FastDash", rarity = "Common", max = 3, name = "Dash rapide", description = "Recharge du dash −0,5 s" },
	{ id = "PiggyBank", rarity = "Common", max = 3, name = "Tirelire", description = "+20 % de pièces" },
	{ id = "ExtraLife", rarity = "Rare", name = "Vie en plus", description = "+1 cœur (5 au maximum)" },
	{
		id = "BubbleShield",
		rarity = "Rare",
		name = "Bouclier bulle",
		description = "Bloque 1 balle ; le reprendre le recharge",
	},
}

local byId: { [string]: Bonus } = {}
for _, bonus in list do
	byId[bonus.id] = bonus
end

return {
	list = list,
	byId = byId,
	-- Chances d'une carte selon sa rareté, en %.
	rarityWeights = { Common = 60, Rare = 28, Epic = 10, Legendary = 2 } :: { [Rarity]: number },
}
