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
end
