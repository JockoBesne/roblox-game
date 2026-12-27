-- Tests de Shared.Util.Level : niveau d'après l'XP, rang de la bordure, amélioration (GAME.md, section 7).
return function(t)
	local Level = require(game:GetService("ReplicatedStorage").Shared.Util.Level)
	local expect = t.expect

	t.test("niveau 1 au départ, niveau 2 à 5 000 XP, puis 500 de plus à chaque niveau", function()
		expect.equal(Level.of(0), 1)
		expect.equal(Level.of(4999), 1)
		expect.equal(Level.of(5000), 2)
		expect.equal(Level.xpAt(3) - Level.xpAt(2), 5500)
		expect.equal(Level.xpAt(500) - Level.xpAt(499), 254000)
		expect.equal(Level.of(0 / 0), 1)
		expect.equal(Level.of(-5), 1)
	end)

	t.test("chaque seuil donne pile son niveau, 500 au plus", function()
		for level = 2, 500 do
			expect.equal(Level.of(Level.xpAt(level)), level)
			expect.equal(Level.of(Level.xpAt(level) - 1), level - 1)
		end
		expect.equal(Level.of(1e15), 500)
	end)

	t.test("avancée dans le niveau, de 0 à 1", function()
		expect.equal(Level.progress(5000), 0)
		expect.equal(Level.progress(2500), 0.5)
		expect.equal(Level.progress(1e15), 1)
	end)

	t.test("bordure : un rang tous les 10 niveaux jusqu'à 100, puis tous les 50 jusqu'à 500", function()
		for level, rank in { [1] = 0, [9] = 0, [10] = 1, [99] = 9, [100] = 10, [149] = 10, [150] = 11, [500] = 18 } do
			expect.equal(Level.rank(level), rank)
		end
	end)

	t.test("bordure choisie : une déjà débloquée, sinon celle du niveau", function()
		expect.equal(#Level.borders, 19)
		expect.equal(Level.borders[2], 10)
		expect.equal(Level.borders[19], 500)
		expect.equal(Level.border(90, 110), 90)
		expect.equal(Level.border(0, 110), 110)
		expect.equal(Level.border(nil, 110), 110)
		expect.equal(Level.border(150, 110), 110) -- pas encore atteinte
		expect.equal(Level.border(95, 110), 110) -- pas un début de bordure
		expect.falsy(Level.canWear(0 / 0, 110))
		expect.falsy(Level.canWear(-10, 110))
		expect.falsy(Level.canWear("90", 110))
	end)

	t.test("amélioration : rien au niveau 1, +15 % au niveau 500", function()
		expect.equal(Level.boost(1), 0)
		expect.truthy(math.abs(Level.boost(500) - 0.15) < 1e-9)
		expect.truthy(Level.boost(2) < 0.001)
		expect.truthy(math.abs(Level.boost(9999) - 0.15) < 1e-9)
	end)

	t.test("paquets de pièces : tous les 5 niveaux, 200 puis +100, 1 000 au plus, une seule fois", function()
		local data = { XP = Level.xpAt(4), Coins = 0 }
		expect.equal(Level.gain(data, Level.xpAt(5) - data.XP - 1), 0)
		expect.equal(Level.gain(data, 1), 200)
		expect.equal(Level.gain(data, 1), 0)
		expect.equal(Level.gain(data, Level.xpAt(15) - data.XP), 300 + 400) -- deux paquets d'un coup
		data.XP = Level.xpAt(44)
		expect.equal(Level.gain(data, Level.xpAt(45) - data.XP), 1000)
		data.XP = Level.xpAt(499)
		expect.equal(Level.gain(data, 1e9), 1000)
		expect.equal(Level.gain(data, 1e9), 0) -- niveau maximum
		expect.equal(data.Coins, 200 + 700 + 1000 + 1000)
	end)

	t.test("combo : +1 par esquive tous les 100 niveaux, +5 au plus", function()
		for level, bonus in { [1] = 0, [99] = 0, [100] = 1, [199] = 1, [403] = 4, [499] = 4, [500] = 5, [9999] = 5 } do
			expect.equal(Level.combo(level), bonus)
		end
		expect.equal(Level.maxCombo, 5)
	end)
end
