--!strict
-- Chances d'un coffre (#172) pour un joueur : on tire d'abord la rareté, puis un objet qu'il n'a pas encore (tous la même
-- chance). La boutique affiche ces lignes ; le tirage du serveur doit partir d'elles aussi, sinon l'écran mentirait.
-- Logique pure.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Catalog = require(ReplicatedStorage.Shared.Catalog)

-- items : ce qui peut encore sortir ; vide : le joueur a tout de cette rareté, il reçoit chest.refund pièces.
export type Row = { rarity: Catalog.Rarity, chance: number, items: { Catalog.Item } }

local ChestOdds = {}

-- Contenu d'un coffre pour une rareté : sa liste (chest.only), sinon tout ce qui se vend en pièces dans cette rareté.
function ChestOdds.pool(chest: Catalog.Chest, rarity: Catalog.Rarity): { Catalog.Item }
	local list = {}
	local only = chest.only[rarity]
	if only then
		for _, id in only do
			table.insert(list, Catalog.byId[id])
		end
		return list
	end
	for _, item in Catalog.items do
		if item.rarity == rarity then
			table.insert(list, item)
		end
	end
	return list
end

-- Du commun au mythique ; somme des chances : 100. Vide : plus rien à gagner, le coffre ne se vend plus à ce joueur.
function ChestOdds.rows(chest: Catalog.Chest, owned: { [string]: boolean }): { Row }
	local rows: { Row } = {}
	local left = 0
	for _, rarity: Catalog.Rarity in Catalog.rarities do
		local chance = chest.odds[rarity]
		if chance then
			local items = {}
			for _, item in ChestOdds.pool(chest, rarity) do
				if not owned[item.id] then
					table.insert(items, item)
				end
			end
			left += #items
			local below = rows[#rows]
			if #items == 0 and rarity == "Legendary" and chest.spill and below then
				below.chance += chance -- toutes ses légendaires : leur part passe à la rareté juste en dessous
			else
				table.insert(rows, { rarity = rarity, chance = chance, items = items })
			end
		end
	end
	return if left > 0 then rows else {}
end

return ChestOdds
