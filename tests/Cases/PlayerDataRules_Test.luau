local ServerScriptService = game:GetService("ServerScriptService")
local PlayerDataRules = require(ServerScriptService.Server.Systems.PlayerData.PlayerDataRules)

return function(t)
	t.test("une nouvelle sauvegarde part de zéro et chaque copie est indépendante", function()
		local a, b = PlayerDataRules.template(), PlayerDataRules.template()
		a.Coins = 10
		t.expect.equal(b.Coins, 0)
		t.expect.equal(b.RoundsPlayed + b.Wins + b.BestWave, 0)
	end)

	t.test("pièces : seuls les montants positifs et finis comptent", function()
		local data = PlayerDataRules.template()
		PlayerDataRules.addCoins(data, 12)
		PlayerDataRules.addCoins(data, -50)
		PlayerDataRules.addCoins(data, 0 / 0)
		PlayerDataRules.addCoins(data, math.huge)
		PlayerDataRules.addCoins(data, 2.9)
		t.expect.equal(data.Coins, 14)
	end)

	t.test("fin de manche : manches, meilleure vague gardée, victoires", function()
		local data = PlayerDataRules.template()
		PlayerDataRules.recordRound(data, 8, false)
		PlayerDataRules.recordRound(data, 3, false)
		PlayerDataRules.recordRound(data, 25, true)
		t.expect.equal(data.RoundsPlayed, 3)
		t.expect.equal(data.BestWave, 25)
		t.expect.equal(data.Wins, 1)
	end)

	t.test("sauvegarde abîmée : les champs du mauvais type repartent de zéro, les autres sont gardés", function()
		local data = PlayerDataRules.template() :: any
		data.Coins = "beaucoup"
		data.Wins = 0 / 0
		data.BestWave = 7
		PlayerDataRules.sanitize(data)
		t.expect.equal(data.Coins, 0)
		t.expect.equal(data.Wins, 0)
		t.expect.equal(data.BestWave, 7)
	end)

	t.test("arène atteinte : on garde la plus loin, valeurs absurdes ignorées", function()
		local data = PlayerDataRules.template()
		PlayerDataRules.recordArena(data, 3)
		PlayerDataRules.recordArena(data, 1)
		PlayerDataRules.recordArena(data, 0 / 0)
		PlayerDataRules.recordArena(data, -2)
		t.expect.equal(data.BestArena, 3)
	end)

	t.test("sauvegarde abîmée : objets possédés et équipés nettoyés", function()
		local data: any = PlayerDataRules.template()
		data.Owned = { InkStroke = true, Bad = 5, [3] = true }
		data.Equipped = { Trails = "InkStroke", Auras = 7 }
		data.BestArena = "x"
		PlayerDataRules.sanitize(data)
		t.expect.deepEqual(data.Owned, { InkStroke = true })
		t.expect.deepEqual(data.Equipped, { Trails = "InkStroke" })
		t.expect.equal(data.BestArena, 0)
		t.expect.falsy(PlayerDataRules.template().Owned == PlayerDataRules.template().Owned)
	end)
end
