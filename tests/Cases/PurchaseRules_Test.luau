-- Tests de Server.Systems.Purchases.PurchaseRules et de Shared.Robux : reçus honorés une seule fois, offres proposées.
return function(t)
	local Systems = game:GetService("ServerScriptService").Server.Systems
	local Shared = game:GetService("ReplicatedStorage").Shared
	local PurchaseRules = require(Systems.Purchases.PurchaseRules)
	local PlayerDataRules = require(Systems.PlayerData.PlayerDataRules)
	local Catalog = require(Shared.Catalog)
	local Robux = require(Shared.Robux)
	local Texts = require(Shared.Texts)
	local expect = t.expect

	local PACK = { id = "Coins1000", product = 1, items = {}, coins = 1000 }
	local TRIO = { id = "EpicPack", product = 2, items = { "NineTails", "RavenMoon", "Timekeeper" }, coins = 0 }
	local WELCOME = { id = "Welcome", product = 3, items = { "FrostAura" }, coins = 5000, days = 7 }
	local DAY = 86400

	t.test("pack de pièces : un reçu paie une fois, un autre reçu paie encore", function()
		local data = PlayerDataRules.template()
		expect.equal((PurchaseRules.grant(data, PACK, "a", 49)), 1000)
		expect.equal((PurchaseRules.grant(data, PACK, "a", 49)), 0) -- Roblox le renvoie : déjà honoré
		PurchaseRules.grant(data, PACK, "b", 49)
		expect.equal(data.Coins, 2000)
	end)

	t.test("objets : donnés ensemble ; tous déjà possédés, leur valeur en pièces, une fois", function()
		local data = PlayerDataRules.template()
		data.Owned.NineTails = true
		expect.equal((PurchaseRules.grant(data, TRIO, "a", 699)), 0)
		expect.truthy(data.Owned.RavenMoon and data.Owned.Timekeeper)
		expect.equal((PurchaseRules.grant(data, TRIO, "b", 699)), 699 * Robux.coinsPerRobux)
		expect.equal((PurchaseRules.grant(data, TRIO, "b", 699)), 0)
		expect.equal(data.Coins, 699 * Robux.coinsPerRobux)
	end)

	t.test("offre de bienvenue : objet et pièces ; payée deux fois, la valeur en pièces", function()
		local data = PlayerDataRules.template()
		PurchaseRules.grant(data, WELCOME, "a", 149)
		expect.equal(data.Coins, 5000)
		PurchaseRules.grant(data, WELCOME, "b", 149)
		expect.equal(data.Coins, 5000 + 149 * Robux.coinsPerRobux)
		expect.truthy(data.Owned.FrostAura)
	end)

	t.test("coffre légendaire : un objet par reçu, sans doublon ; valeur en pièces quand il a les trois", function()
		local data = PlayerDataRules.template()
		local chest = { id = "LegendaryChest", product = 9, items = {}, coins = 0, chest = "LegendaryChest" }
		for n = 1, 3 do
			local _, drawn = PurchaseRules.grant(data, chest, `r{n}`, 499, Random.new(n))
			expect.truthy(drawn and drawn.item)
			local _, second = PurchaseRules.grant(data, chest, `r{n}`, 499, Random.new(n)) -- le même reçu
			expect.equal(second, nil)
		end
		expect.truthy(data.Owned.JadeDragon and data.Owned.Puppeteer and data.Owned.CleanCut)
		expect.equal((PurchaseRules.grant(data, chest, "r4", 499)), 499 * Robux.coinsPerRobux)
		expect.equal(data.Coins, 499 * Robux.coinsPerRobux)
	end)

	t.test("seconde chance : jamais dans la boutique ; trop tard, sa valeur en pièces, une fois", function()
		expect.equal(Robux.byProduct(Robux.revive.product), Robux.revive)
		expect.equal(table.find(Robux.offers, Robux.revive), nil)
		local data = PlayerDataRules.template()
		expect.equal((PurchaseRules.grant(data, Robux.revive, "a", 19)), 0) -- relevé : rien d'autre
		expect.equal(data.Coins, 0)
		expect.truthy(table.find(data.Receipts, "a"))
		local late = PurchaseRules.inCoins(Robux.revive, 19)
		expect.equal((PurchaseRules.grant(data, late, "b", 19)), 19 * Robux.coinsPerRobux)
		expect.equal((PurchaseRules.grant(data, late, "b", 19)), 0)
		expect.equal(data.Coins, 19 * Robux.coinsPerRobux)
	end)

	t.test("offres proposées : créées sur Roblox, 7 jours, aucun objet déjà possédé", function()
		expect.truthy(Robux.available(WELCOME, {}, 1000, 1000 + 7 * DAY - 1))
		expect.falsy(Robux.available(WELCOME, {}, 1000, 1000 + 7 * DAY))
		expect.falsy(Robux.available(WELCOME, {}, 0, 1e9)) -- première partie pas encore connue
		expect.falsy(Robux.available(WELCOME, { FrostAura = true }, 1000, 1000))
		expect.falsy(Robux.available(TRIO, { Timekeeper = true }, 0, 1e9))
		expect.truthy(Robux.available(PACK, { Timekeeper = true }, 0, 1e9))
		expect.falsy(Robux.available({ id = "X", product = 0, items = {}, coins = 1 }, {}, 0, 0))
		expect.equal(Robux.byProduct(0), nil)
	end)

	t.test("liste : objets du catalogue, textes présents, rien en vente à la fois en Robux et en pièces", function()
		local products = {}
		for _, offer in Robux.offers do
			for _, id in offer.items do
				expect.truthy(Catalog.byId[id])
				if offer.product ~= 0 then
					expect.equal(Catalog.byId[id].price, math.huge)
				end
			end
			expect.truthy(Catalog.byId[offer.id] or Catalog.chestById[offer.id] or (Texts.ShopOffers :: any)[offer.id])
			expect.falsy(offer.product ~= 0 and products[offer.product])
			products[offer.product] = true
		end
	end)
end
