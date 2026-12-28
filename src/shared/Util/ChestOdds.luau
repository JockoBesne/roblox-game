--!strict
-- Chances d'un coffre (#172) pour un joueur : on tire d'abord la rareté, puis un objet qu'il n'a pas encore (tous la même
-- chance). La boutique affiche ces lignes ; le tirage du serveur doit partir d'elles aussi, sinon l'écran mentirait.
-- Logique pure.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Catalog = require(ReplicatedStorage.Shared.Catalog)

-- items : ce qui peut encore sortir ; vide : le joueur a tout de cette rareté, il reçoit chest.refund pièces.
export type Row = { rarity: Catalog.Rarity, chance: number, items: { Catalog.Item } }

local ChestOdds = {}

-- Vrai si le prochain coffre est le coffre garanti : `streak` coffres d'affilée sans légendaire ni mythique.
function ChestOdds.guaranteed(chest: Catalog.Chest, streak: number): boolean
	return chest.pity ~= nil and streak + 1 >= chest.pity.after
end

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
-- pity : le coffre garanti (chest.pity). Sans effet si le joueur a déjà tout ce qu'il garantit.
function ChestOdds.rows(chest: Catalog.Chest, owned: { [string]: boolean }, pity: boolean?): { Row }
	local odds = if pity and chest.pity then chest.pity.odds else chest.odds
	local rows: { Row } = {}
	local byRarity: { [Catalog.Rarity]: Row } = {}
	local left = 0
	for _, rarity: Catalog.Rarity in Catalog.rarities do
		local chance = odds[rarity]
		if chance then
			local items = {}
			for _, item in ChestOdds.pool(chest, rarity) do
				if not owned[item.id] then
					table.insert(items, item)
				end
			end
			left += #items
			local row: Row = { rarity = rarity, chance = chance, items = items }
			table.insert(rows, row)
			byRarity[rarity] = row
		end
	end
	if left == 0 then
		return if pity then ChestOdds.rows(chest, owned) else {}
	end
	local spill: { [Catalog.Rarity]: Catalog.Rarity } = chest.spill or {}
	for from: Catalog.Rarity, to: Catalog.Rarity in spill do
		local empty, target = byRarity[from], byRarity[to]
		if empty and target and #empty.items == 0 and #target.items > 0 then
			target.chance += empty.chance
			table.remove(rows, table.find(rows, empty))
		end
	end
	return rows
end

return ChestOdds
