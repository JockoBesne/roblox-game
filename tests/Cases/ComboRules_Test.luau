-- Tests de Server.Systems.Combo.ComboRules : durée du combo, pièces des paliers et des frôlements, plafonds.
return function(t)
	local ComboRules = require(game:GetService("ServerScriptService").Server.Systems.Combo.ComboRules)
	local expect = t.expect

	t.test("points d'une esquive : 1, 2 en figure, 3 avec Artiste, plus le bonus du niveau", function()
		expect.equal(ComboRules.points(false, false, 1), 1)
		expect.equal(ComboRules.points(false, true, 99), 1) -- Artiste ne compte qu'en figure
		expect.equal(ComboRules.points(true, false, 1), 2)
		expect.equal(ComboRules.points(true, true, 1), 3)
		expect.equal(ComboRules.points(false, false, 403), 5)
		expect.equal(ComboRules.points(true, true, 500), 8)
	end)

	t.test("durée : 8 s, +2 s par carte Souffle long", function()
		expect.equal(ComboRules.duration(0), 8)
		expect.equal(ComboRules.duration(1), 10)
		expect.equal(ComboRules.duration(3), 14)
	end)

	t.test("paliers : 5, 10 et 15 pièces, rien entre deux paliers", function()
		expect.equal(ComboRules.milestoneCoins(3, 4, 0), 0)
		expect.equal(ComboRules.milestoneCoins(4, 5, 0), 5)
		expect.equal(ComboRules.milestoneCoins(9, 10, 5), 10)
		expect.equal(ComboRules.milestoneCoins(14, 15, 15), 15)
		expect.equal(ComboRules.milestoneCoins(5, 6, 5), 0) -- palier déjà passé
	end)

	t.test("paliers : une esquive double (figure) qui saute un palier le paie quand même", function()
		expect.equal(ComboRules.milestoneCoins(4, 6, 0), 5)
		expect.equal(ComboRules.milestoneCoins(9, 11, 5), 10)
	end)

	t.test("paliers : jamais plus de 50 pièces par manche", function()
		expect.equal(ComboRules.milestoneCoins(14, 15, 40), 10)
		expect.equal(ComboRules.milestoneCoins(4, 5, 50), 0)
	end)

	t.test("frôlements : 1 pièce par carte, plafond de 30 par manche", function()
		expect.equal(ComboRules.grazeCoins(1, 0), 1)
		expect.equal(ComboRules.grazeCoins(3, 0), 3)
		expect.equal(ComboRules.grazeCoins(3, 29), 1)
		expect.equal(ComboRules.grazeCoins(3, 30), 0)
		expect.equal(ComboRules.grazeCoins(0, 0), 0)
	end)

	t.test("touche : combo perdu, ou coupé en deux avec Filet de sécurité", function()
		expect.equal(ComboRules.afterHit(15, false), 0)
		expect.equal(ComboRules.afterHit(15, true), 7)
		expect.equal(ComboRules.afterHit(1, true), 0)
	end)
end
