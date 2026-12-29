--!strict
-- Règles pures des achats en Robux (Shared/Robux), sur la sauvegarde. Testé dans tests/Cases/PurchaseRules_Test.luau.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Catalog = require(ReplicatedStorage.Shared.Catalog)
local ChestRules = require(ServerScriptService.Server.Systems.Chests.ChestRules)
local PlayerDataRules = require(ServerScriptService.Server.Systems.PlayerData.PlayerDataRules)
local Robux = require(ReplicatedStorage.Shared.Robux)

local PurchaseRules = {}

-- Donne l'offre payée par le reçu `receipt`, une seule fois. Renvoie (pièces données ; objet tiré si c'est un coffre).
-- `spent` : Robux payés. S'il a déjà tout ce que l'offre contient (payée deux fois avant l'arrivée du premier reçu), il
-- reçoit leur valeur en pièces : Roblox ne rembourse jamais un reçu refusé.
function PurchaseRules.grant(
	data: PlayerDataRules.Data,
	offer: Robux.Offer,
	receipt: string,
	spent: number,
	rng: Random?
): (number, ChestRules.Drawn?)
	if table.find(data.Receipts, receipt) then
		return 0
	end
	PlayerDataRules.receive(data, receipt)
	local new = #offer.items == 0
	if offer.chest then
		local drawn = ChestRules.draw(data, Catalog.chestById[offer.chest], rng or Random.new())
		if drawn then
			return 0, drawn
		end
		new = false
	end
	for _, id in offer.items do
		new = new or not data.Owned[id]
	end
	if not new then
		local coins = math.floor(spent * Robux.coinsPerRobux)
		PlayerDataRules.addCoins(data, coins)
		return coins
	end
	for _, id in offer.items do
		data.Owned[id] = true
	end
	data.Coins += offer.coins
	return offer.coins
end

-- Seconde chance payée trop tard pour se relever : la même offre, qui donne sa valeur en pièces.
function PurchaseRules.inCoins(offer: Robux.Offer, spent: number): Robux.Offer
	return { id = offer.id, product = offer.product, items = {}, coins = math.floor(spent * Robux.coinsPerRobux) }
end

return PurchaseRules
