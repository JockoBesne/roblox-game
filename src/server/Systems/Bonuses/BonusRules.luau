--!strict
-- Règles pures des bonus : tirage des cartes et validation du choix. Testé dans tests/Cases/BonusRules_Test.luau.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local BonusData = require(ReplicatedStorage.Shared.BonusData)
local Config = require(ReplicatedStorage.Shared.Config)

local BonusRules = {}

export type Owned = { [string]: number } -- id → nombre de fois pris pendant la manche

-- Le joueur peut-il encore recevoir ce bonus ? (cumul max, Vie en plus inutile à 5 cœurs, légendaires seulement à
-- partir de la vague LegendaryFromWave). Une carte joker reste proposée quand on en a déjà une : elle la remplacerait.
function BonusRules.eligible(bonus: BonusData.Bonus, owned: Owned, lives: number, wave: number): boolean
	if bonus.max and (owned[bonus.id] or 0) >= bonus.max then
		return false
	end
	if bonus.id == "ExtraLife" and lives >= Config.Lives.Max then
		return false
	end
	if bonus.rarity == "Legendary" and wave < Config.Bonuses.LegendaryFromWave then
		return false
	end
	return true
end

-- Joker remplacé quand on prend `id` alors qu'on tient le joker `current` ("" = aucun) ; nil si rien à remplacer.
function BonusRules.replacedJoker(current: string, id: string): string?
	local bonus = BonusData.byId[id]
	if bonus and BonusData.isJoker(bonus) and current ~= "" and current ~= id then
		return current
	end
	return nil
end

-- Tire jusqu'à `count` cartes différentes : d'abord la rareté (60/28/10/2, parmi les raretés qui ont encore un bonus
-- possible), puis un bonus de cette rareté.
-- `wave` : vague qui vient de se terminer (0 si inconnue : pas de légendaire).
function BonusRules.draw(owned: Owned, lives: number, count: number, rng: Random, wave: number?): { string }
	local pool: { [BonusData.Rarity]: { string } } = {}
	for _, bonus in BonusData.list do
		if BonusRules.eligible(bonus, owned, lives, wave or 0) then
			local ids = pool[bonus.rarity] or {}
			table.insert(ids, bonus.id)
			pool[bonus.rarity] = ids
		end
	end

	local picked: { string } = {}
	for _ = 1, count do
		local total = 0
		for rarity, ids in pool do
			if #ids > 0 then
				total += BonusData.rarityWeights[rarity :: BonusData.Rarity]
			end
		end
		if total == 0 then
			break
		end
		local roll = rng:NextNumber() * total
		for rarity, ids in pool do
			if #ids > 0 then
				roll -= BonusData.rarityWeights[rarity :: BonusData.Rarity]
				if roll < 0 then
					table.insert(picked, table.remove(ids, rng:NextInteger(1, #ids)) :: string)
					break
				end
			end
		end
	end
	return picked
end

-- Le choix reçu fait-il partie de l'offre du joueur ?
function BonusRules.isValidChoice(offer: { string }?, id: string): boolean
	return offer ~= nil and table.find(offer, id) ~= nil
end

return BonusRules
