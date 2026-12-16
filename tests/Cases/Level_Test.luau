-- Tests de Shared.Util.Level : niveau d'après l'XP (GAME.md, section 7).
return function(t)
	local Level = require(game:GetService("ReplicatedStorage").Shared.Util.Level)
	local expect = t.expect

	t.test("niveau 1 au départ, niveau 2 dès la 1re Coupe (20 XP)", function()
		expect.equal(Level.of(0), 1)
		expect.equal(Level.of(19), 1)
		expect.equal(Level.of(20), 2)
		expect.equal(Level.of(0 / 0), 1)
		expect.equal(Level.of(-5), 1)
	end)

	t.test("seuils : niveau 10 à 1 620 XP, 50 à 48 020 XP, 100 au plus", function()
		expect.equal(Level.xpAt(10), 1620)
		expect.equal(Level.of(1619), 9)
		expect.equal(Level.of(1620), 10)
		expect.equal(Level.of(48020), 50)
		expect.equal(Level.of(1e9), 100)
	end)

	t.test("avancée dans le niveau, de 0 à 1", function()
		expect.equal(Level.progress(20), 0) -- début du niveau 2 (20 → 80 XP)
		expect.equal(Level.progress(50), 0.5)
		expect.equal(Level.progress(1e9), 1)
	end)
end
