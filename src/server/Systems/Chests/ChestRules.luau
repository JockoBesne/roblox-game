--!strict
-- Règles pures des coffres (GAME.md, section 9, #172), sur la sauvegarde. Les chances viennent de Util/ChestOdds, les
-- mêmes que celles affichées avant l'achat. Testé dans tests/Cases/ChestRules_Test.luau.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Catalog = require(ReplicatedStorage.Shared.Catalog)
local ChestOdds = require(ReplicatedStorage.Shared.Util.ChestOdds)

export type State = {
	Streak: number, -- coffres violets d'affilée sans légendaire ni mythique
	Day: number, -- jour du dernier coffre en pièces (Shared/Daily.day)
	Count: number, -- coffres en pièces ouverts ce jour-là
}
type Data = { Coins: number, Owned: { [string]: boolean }, Chests: State }
-- item : l'objet gagné, nil = il avait tout de cette rareté et reçoit `coins` pièces.
export type Drawn = { rarity: Catalog.Rarity, item: string?, coins: number }

local ChestRules = {}

function ChestRules.empty(): State
	return { Streak = 0, Day = 0, Count = 0 }
end

function ChestRules.sanitize(raw: any)
	local clean = ChestRules.empty() :: any
	for key in clean do
		local value = raw.Chests[key]
		if typeof(value) == "number" and value >= 0 and value < math.huge then
			clean[key] = math.floor(value)
		end
	end
	raw.Chests = clean
end

-- Tire dans le coffre et donne tout de suite l'objet, ou les pièces rendues. nil : plus rien à gagner, rien n'a changé.
-- Ne fait pas payer : voir `buy` (pièces) et Systems/Purchases (Robux).
function ChestRules.draw(data: Data, chest: Catalog.Chest, rng: Random): Drawn?
	local rows = ChestOdds.rows(chest, data.Owned, ChestOdds.guaranteed(chest, data.Chests.Streak))
	if #rows == 0 then
		return nil
	end
	local total = 0
	for _, row in rows do
		total += row.chance
	end
	local roll = rng:NextNumber() * total
	local won = rows[#rows]
	for _, row in rows do
		roll -= row.chance
		if roll < 0 then
			won = row
			break
		end
	end
	if chest.pity then
		local big = won.rarity == "Legendary" or won.rarity == "Mythic"
		data.Chests.Streak = if big then 0 else data.Chests.Streak + 1
	end
	if #won.items == 0 then
		data.Coins += chest.refund
		return { rarity = won.rarity, item = nil, coins = chest.refund }
	end
	local item = won.items[rng:NextInteger(1, #won.items)]
	data.Owned[item.id] = true
	return { rarity = won.rarity, item = item.id, coins = 0 }
end

-- Achète et ouvre un coffre en pièces. nil si refusé : coffre inconnu ou en Robux, pas assez de pièces, limite du jour
-- atteinte, plus rien à gagner.
function ChestRules.buy(data: Data, id: string, today: number, rng: Random): Drawn?
	local chest = Catalog.chestById[id]
	if not chest or not chest.price or data.Coins < chest.price then
		return nil
	end
	local count = if data.Chests.Day == today then data.Chests.Count else 0
	if count >= Catalog.chestsPerDay then
		return nil
	end
	local drawn = ChestRules.draw(data, chest, rng)
	if drawn then
		data.Coins -= chest.price
		data.Chests.Day, data.Chests.Count = today, count + 1
	end
	return drawn
end

return ChestRules
