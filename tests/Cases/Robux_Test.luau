-- Tests de ReplicatedStorage.Shared.Robux : le paquet de pièces mis en avant quand il en manque (Controllers/CoinOffer).
return function(t)
	local Robux = require(game:GetService("ReplicatedStorage").Shared.Robux)
	local expect = t.expect

	local PACKS = {
		{ id = "Small", product = 1, items = {}, coins = 1000 },
		{ id = "Medium", product = 2, items = {}, coins = 5000 },
		{ id = "Big", product = 3, items = {}, coins = 15000 },
	}
	local function pick(packs, missing)
		local offer, left = Robux.pickCoins(packs, missing)
		return `{if offer then offer.id else "rien"} {left}`
	end

	t.test("pickCoins : le plus petit paquet qui suffit, même au compte exact", function()
		expect.equal(pick(PACKS, 1), "Small 0")
		expect.equal(pick(PACKS, 1000), "Small 0")
		expect.equal(pick(PACKS, 1001), "Medium 0")
		expect.equal(pick(PACKS, 15000), "Big 0")
	end)

	t.test("pickCoins : aucun ne suffit, le plus gros et ce qui manquera encore", function()
		expect.equal(pick(PACKS, 15001), "Big 1")
		expect.equal(pick(PACKS, 40000), "Big 25000")
	end)

	t.test("pickCoins : rien ne manque, ou aucun paquet en vente", function()
		expect.equal(pick(PACKS, 0), "rien 0")
		expect.equal(pick(PACKS, -200), "rien 0")
		expect.equal(pick({}, 600), "rien 600")
	end)

	t.test("coinPacks : seulement des pièces, créés sur Roblox, du plus petit au plus gros", function()
		expect.truthy(#Robux.coinPacks > 0)
		local before = 0
		for _, offer in Robux.coinPacks do
			expect.truthy(offer.product ~= 0 and #offer.items == 0 and not offer.chest and offer.coins > before)
			before = offer.coins
		end
	end)
end
