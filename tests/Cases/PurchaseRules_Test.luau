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
		local ok, coins = PurchaseRules.grant(data, PACK, "a")
		expect.truthy(ok)
		expect.equal(coins, 1000)
		ok, coins = PurchaseRules.grant(data, PACK, "a")
		expect.truthy(ok) -- Roblox le renvoie : déjà honoré, il faut le valider
		expect.equal(coins, 0)
		PurchaseRules.grant(data, PACK, "b")
		expect.equal(data.Coins, 2000)
	end)

	t.test("objets : donnés ensemble ; tous déjà possédés, le reçu n'est pas validé", function()
		local data = PlayerDataRules.template()
		data.Owned.NineTails = true
		expect.truthy((PurchaseRules.grant(data, TRIO, "a")))
		expect.truthy(data.Owned.RavenMoon and data.Owned.Timekeeper)
		expect.falsy((PurchaseRules.grant(data, TRIO, "b")))
		expect.falsy(table.find(data.Receipts, "b"))
		expect.truthy((PurchaseRules.grant(data, TRIO, "a")))
	end)

	t.test("offre de bienvenue : objet et pièces, une seule fois", function()
		local data = PlayerDataRules.template()
		expect.truthy((PurchaseRules.grant(data, WELCOME, "a")))
		expect.falsy((PurchaseRules.grant(data, WELCOME, "b")))
		expect.equal(data.Coins, 5000)
		expect.truthy(data.Owned.FrostAura)
	end)

	t.test("coffre légendaire : un objet par reçu, sans doublon ; refusé quand il a les trois", function()
		local data = PlayerDataRules.template()
		local chest = { id = "LegendaryChest", product = 9, items = {}, coins = 0, chest = "LegendaryChest" }
		for n = 1, 3 do
			local ok, _, drawn = PurchaseRules.grant(data, chest, `r{n}`, Random.new(n))
			expect.truthy(ok and drawn and drawn.item)
			local again, _, second = PurchaseRules.grant(data, chest, `r{n}`, Random.new(n))
			expect.truthy(again) -- le même reçu : validé, mais rien de plus
			expect.equal(second, nil)
		end
		expect.truthy(data.Owned.JadeDragon and data.Owned.Puppeteer and data.Owned.CleanCut)
		expect.falsy((PurchaseRules.grant(data, chest, "r4")))
		expect.falsy(table.find(data.Receipts, "r4"))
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
