-- Tests de Server.Systems.Chests.ChestRules : achat, tirage, garantie, doublons, limite du jour.
return function(t)
	local ServerScriptService = game:GetService("ServerScriptService")
	local Shared = game:GetService("ReplicatedStorage").Shared
	local Catalog = require(Shared.Catalog)
	local ChestRules = require(ServerScriptService.Server.Systems.Chests.ChestRules) :: any
	local PlayerDataRules = require(ServerScriptService.Server.Systems.PlayerData.PlayerDataRules)
	local expect = t.expect

	-- Faux hasard : NextNumber renvoie `value` (0 = première rareté, 0.9999 = dernière), et toujours le premier objet.
	local function fixed(value: number): any
		return {
			NextNumber = function()
				return value
			end,
			NextInteger = function(_, low)
				return low
			end,
		}
	end
	local function rich(coins: number)
		local data = PlayerDataRules.template()
		data.Coins = coins
		return data
	end

	t.test("achat : prix payé, objet nouveau donné", function()
		local data = rich(300)
		local drawn = ChestRules.buy(data, "CommonChest", 10, fixed(0))
		expect.equal(drawn.rarity, "Common")
		expect.truthy(data.Owned[drawn.item])
		expect.equal(data.Coins, 0)
	end)

	t.test("refusé sans rien changer : pas assez de pièces, coffre inconnu, coffre en Robux", function()
		local data = rich(299)
		expect.equal(ChestRules.buy(data, "CommonChest", 10, fixed(0)), nil)
		data.Coins = 1e6
		expect.equal(ChestRules.buy(data, "Rien", 10, fixed(0)), nil)
		expect.equal(ChestRules.buy(data, "LegendaryChest", 10, fixed(0)), nil)
		expect.equal(data.Coins, 1e6)
		expect.equal(next(data.Owned), nil)
	end)

	t.test("limite du jour, puis de nouveau le lendemain", function()
		local data = rich(1e6)
		for _ = 1, Catalog.chestsPerDay do
			expect.truthy(ChestRules.buy(data, "CommonChest", 10, fixed(0)))
		end
		local coins = data.Coins
		expect.equal(ChestRules.buy(data, "CommonChest", 10, fixed(0)), nil)
		expect.equal(data.Coins, coins)
		expect.truthy(ChestRules.buy(data, "CommonChest", 11, fixed(0)))
	end)

	t.test("doublon : toute la rareté possédée, des pièces sont rendues", function()
		local data = rich(300)
		for _, item in Catalog.items do
			if item.rarity == "Common" then
				data.Owned[item.id] = true
			end
		end
		local drawn = ChestRules.buy(data, "CommonChest", 10, fixed(0))
		expect.equal(drawn.item, nil)
		expect.equal(drawn.coins, 100)
		expect.equal(data.Coins, 100)
	end)

	t.test(
		"violet : le 15e sans gros lot est garanti, puis le compteur repart ; les autres coffres n'y touchent pas",
		function()
			local data = rich(1e6)
			for day = 1, 14 do
				expect.equal(ChestRules.buy(data, "EpicChest", day, fixed(0)).rarity, "Epic")
			end
			ChestRules.buy(data, "CommonChest", 14, fixed(0))
			expect.equal(data.Chests.Streak, 14)
			expect.equal(ChestRules.buy(data, "EpicChest", 15, fixed(0)).rarity, "Legendary")
			expect.equal(data.Chests.Streak, 0)
			expect.equal(ChestRules.buy(data, "EpicChest", 16, fixed(0.9999)).rarity, "Mythic")
		end
	)

	t.test("vrai hasard : les fréquences suivent les chances affichées", function()
		local rng, counts, n = Random.new(7), {}, 20000
		for _ = 1, n do
			local drawn = ChestRules.draw(PlayerDataRules.template(), Catalog.chestById.RareChest, rng)
			counts[drawn.rarity] = (counts[drawn.rarity] or 0) + 1
		end
		expect.truthy(math.abs(counts.Rare / n - 0.9) < 0.01)
		expect.truthy(math.abs(counts.Epic / n - 0.095) < 0.01)
		expect.truthy(math.abs(counts.Legendary / n - 0.005) < 0.003)
	end)

	t.test("plus rien à gagner : pas de vente ; sauvegarde abîmée : compteurs à zéro", function()
		local data = rich(1e6)
		for _, item in Catalog.all do
			data.Owned[item.id] = true
		end
		expect.equal(ChestRules.buy(data, "EpicChest", 10, fixed(0)), nil)
		expect.equal(data.Coins, 1e6)
		local raw = data :: any
		raw.Chests = { Streak = 0 / 0, Day = "x", Count = 3 }
		PlayerDataRules.sanitize(raw)
		t.expect.deepEqual(raw.Chests, { Streak = 0, Day = 0, Count = 3 })
	end)
end
