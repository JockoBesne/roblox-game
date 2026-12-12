-- Tests de Server.Systems.Combo.ComboRules : durée du combo, pièces des paliers et des frôlements, plafonds.
return function(t)
	local ComboRules = require(game:GetService("ServerScriptService").Server.Systems.Combo.ComboRules)
	local expect = t.expect

	t.test("durée : 7 s, +2 s par carte Souffle long", function()
		expect.equal(ComboRules.duration(0), 7)
		expect.equal(ComboRules.duration(1), 9)
		expect.equal(ComboRules.duration(3), 13)
	end)

	t.test("paliers : 5, 10 et 15 pièces, rien entre deux paliers", function()
		expect.equal(ComboRules.milestoneCoins(4, 0), 0)
		expect.equal(ComboRules.milestoneCoins(5, 0), 5)
		expect.equal(ComboRules.milestoneCoins(10, 5), 10)
		expect.equal(ComboRules.milestoneCoins(15, 15), 15)
	end)

	t.test("paliers : jamais plus de 50 pièces par manche", function()
		expect.equal(ComboRules.milestoneCoins(15, 40), 10)
		expect.equal(ComboRules.milestoneCoins(5, 50), 0)
	end)

	t.test("frôlements : 1 pièce par carte, plafond de 30 par manche", function()
		expect.equal(ComboRules.grazeCoins(1, 0), 1)
		expect.equal(ComboRules.grazeCoins(3, 0), 3)
		expect.equal(ComboRules.grazeCoins(3, 29), 1)
		expect.equal(ComboRules.grazeCoins(3, 30), 0)
		expect.equal(ComboRules.grazeCoins(0, 0), 0)
	end)
end
