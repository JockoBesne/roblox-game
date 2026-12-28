-- Tests de Server.Systems.Pass.PassRules : étoiles, achat de la voie Or, récompenses du passe de saison.
return function(t)
	local ServerScriptService = game:GetService("ServerScriptService")
	local ReplicatedStorage = game:GetService("ReplicatedStorage")
	local Catalog = require(ReplicatedStorage.Shared.Catalog)
	local Daily = require(ReplicatedStorage.Shared.Daily)
	local Pass = require(ReplicatedStorage.Shared.Pass)
	local Systems = ServerScriptService.Server.Systems
	local PassRules = require(Systems.Pass.PassRules)
	local DailyRules = require(Systems.Daily.DailyRules)
	local PlayerDataRules = require(Systems.PlayerData.PlayerDataRules)
	local expect = t.expect

	local DAY = Pass.endDay - 5 -- pendant la saison

	local function at(tier: number)
		local data = PlayerDataRules.template()
		PassRules.addStars(data, tier * Pass.starsPerTier, DAY)
		return data
	end

	t.test("étoiles : un palier toutes les starsPerTier, plafonnées, plus rien après la fin", function()
		local data = PlayerDataRules.template()
		PassRules.addStars(data, Pass.starsPerTier - 1, DAY)
		expect.equal(Pass.tierOf(data.Pass.Stars), 0)
		PassRules.addStars(data, 1, DAY)
		expect.equal(Pass.tierOf(data.Pass.Stars), 1)
		PassRules.addStars(data, 500, Pass.endDay)
		expect.equal(data.Pass.Stars, Pass.starsPerTier)
		PassRules.addStars(data, 1e9, DAY)
		expect.equal(Pass.tierOf(data.Pass.Stars), Pass.tiers)
	end)

	t.test("montants : 18 cases gratuites ; toute la voie Or rend moins que son prix", function()
		local count, gold = 0, 0
		for tier = 1, Pass.tiers do
			count += if Pass.reward(tier, false) then 1 else 0
			gold += (Pass.reward(tier, true) :: any).coins
		end
		expect.equal(count, 18)
		expect.truthy(gold < Pass.price)
	end)

	t.test("case gratuite : une seule fois, palier atteint seulement", function()
		local data = at(1)
		expect.equal(PassRules.claim(data, 3, false), 0)
		local coins = (Pass.reward(1, false) :: any).coins
		expect.equal(PassRules.claim(data, 1, false), coins)
		expect.equal(PassRules.claim(data, 1, false), 0)
		expect.equal(data.Coins, coins)
	end)

	t.test("case Or : seulement avec le passe, y compris les paliers déjà atteints", function()
		local data = at(2)
		expect.equal(PassRules.claim(data, 1, true), 0)
		expect.falsy(PassRules.buy(data, DAY)) -- pas de pièces
		data.Coins = Pass.price + 3
		expect.truthy(PassRules.buy(data, DAY))
		expect.equal(data.Coins, 3)
		expect.falsy(PassRules.buy(data, DAY)) -- déjà acheté
		expect.equal(data.Coins, 3)
		expect.truthy(PassRules.claim(data, 1, true) > 0)
		expect.truthy(PassRules.claim(data, 2, true) > 0)
	end)

	t.test("achat refusé après la fin, mais on récupère encore ses gains", function()
		local data = at(1)
		data.Coins = Pass.price
		expect.falsy(PassRules.buy(data, Pass.endDay))
		expect.truthy(PassRules.claimAll(data) > 0)
	end)

	t.test("tout récupérer : chaque case prête une fois", function()
		local data = at(Pass.tiers)
		data.Pass.Gold = true
		local total = 0
		for tier = 1, Pass.tiers do
			for _, gold in { false, true } do
				local reward = Pass.reward(tier, gold)
				total += if reward and not reward.item then reward.coins else 0
			end
		end
		expect.equal(PassRules.claimAll(data), total)
		expect.equal(PassRules.claimAll(data), 0)
		expect.equal(data.Coins, total)
		for _, id in Pass.items do
			expect.truthy(Catalog.byId[id] and data.Owned[id])
		end
	end)

	t.test("aura déjà possédée : les pièces de la case à la place, une seule fois", function()
		local data = at(Pass.tiers)
		data.Pass.Gold = true
		data.Owned.SpiritGlow = true
		data.Owned.Overcharged = true
		expect.equal(PassRules.claim(data, 15, false), 250)
		expect.equal(PassRules.claim(data, 15, false), 0)
		expect.equal(PassRules.claim(data, 20, true), 400)
		expect.equal(PassRules.claim(data, 10, true), 0)
		expect.truthy(data.Owned.LuckySpark)
		expect.equal(data.Coins, 650)
	end)

	t.test("dernière case Or : King's Aura, seulement avec le passe", function()
		local data = at(Pass.tiers)
		local _, refused = PassRules.claim(data, Pass.tiers, true)
		expect.falsy(refused or data.Owned.KingsAura)
		data.Pass.Gold = true
		local coins, taken = PassRules.claim(data, Pass.tiers, true)
		expect.equal(coins, 0)
		expect.truthy(taken and data.Owned.KingsAura)
	end)

	t.test("nouvelle saison : étoiles, passe Or et cases repartent de zéro", function()
		local data = at(4)
		data.Pass.Gold = true
		PassRules.claimAll(data)
		data.Pass.Season = Pass.season - 1
		expect.truthy(PassRules.refresh(data))
		expect.deepEqual(data.Pass, { Season = Pass.season, Stars = 0, Gold = false, Claimed = {} })
		expect.falsy(PassRules.refresh(data))
	end)

	t.test("serveur resté sur l'ancienne saison : le passe de la nouvelle n'est pas effacé", function()
		local data = at(4)
		data.Pass.Gold = true
		data.Pass.Season = Pass.season + 1
		expect.falsy(PassRules.refresh(data))
		expect.truthy(data.Pass.Gold)
		expect.equal(Pass.tierOf(data.Pass.Stars), 4)
	end)

	t.test("défi réussi le dernier jour, payé le lendemain : les étoiles comptent", function()
		local data = PlayerDataRules.template()
		DailyRules.refresh(data, Pass.endDay - 1, Random.new(1))
		data.Challenges.Ids[3] = "Win1"
		data.Challenges.Progress[3] = 1
		DailyRules.refresh(data, Pass.endDay, Random.new(1))
		expect.equal(data.Pass.Stars, Pass.challengeStars.Hard)
	end)

	t.test("défi récupéré et fin de Coupe donnent des étoiles", function()
		local data = PlayerDataRules.template()
		DailyRules.refresh(data, DAY, Random.new(1))
		data.Challenges.Ids = { "Cups2", "Combo15", "Win1" }
		data.Challenges.Progress = { 0, 0, 1 }
		expect.truthy(DailyRules.claimChallenge(data, 3, DAY))
		expect.equal(data.Pass.Stars, Pass.challengeStars.Hard)
		local cup = { wave = 8, won = false, score = 0, coins = 0, newArena = false }
		PlayerDataRules.finishCup(data, cup, DAY * 86400, Random.new(1))
		expect.equal(data.Pass.Stars, Pass.challengeStars.Hard + 7 * Pass.starsPerWave)
		for _, difficulty in Daily.difficulties do
			expect.truthy(Pass.challengeStars[difficulty])
		end
	end)

	t.test("sauvegarde abîmée : le lisible est gardé", function()
		local data: any = PlayerDataRules.template()
		data.Pass = { Season = Pass.season, Stars = 0 / 0, Gold = true, Claimed = { F1 = true, G2 = "x" } }
		PlayerDataRules.sanitize(data)
		expect.deepEqual(data.Pass, { Season = Pass.season, Stars = 0, Gold = true, Claimed = { F1 = true } })
		data.Pass = 5
		PlayerDataRules.sanitize(data)
		expect.deepEqual(data.Pass, PassRules.empty())
	end)
end
