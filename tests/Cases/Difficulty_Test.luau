-- Tests de Shared.Util.Difficulty : courbe de base, plafond, nombre de joueurs, types de tirs, entrées hors bornes.
-- Chiffres attendus : GAME.md, section 6.
return function(t)
	local Difficulty = require(game:GetService("ReplicatedStorage").Shared.Util.Difficulty)
	local expect = t.expect

	t.test("vague 1, 1 joueur : 1,8 s et 40 studs/s", function()
		local d = Difficulty.forWave(1, 1)
		expect.near(d.interval, 1.8)
		expect.near(d.speed, 40)
	end)

	t.test("vague 10, 1 joueur : 0,9 s et 53,5 studs/s", function()
		local d = Difficulty.forWave(10, 1)
		expect.near(d.interval, 0.9)
		expect.near(d.speed, 53.5)
	end)

	t.test("vague 20 : cadence et vitesse plafonnées comme en vague 10", function()
		local d = Difficulty.forWave(20, 1)
		expect.near(d.interval, 0.9)
		expect.near(d.speed, 53.5)
	end)

	t.test("vague 1, 4 joueurs : 1,75 fois plus de tirs, même vitesse", function()
		local d = Difficulty.forWave(1, 4)
		expect.near(d.interval, 1.8 / 1.75)
		expect.near(d.speed, 40)
	end)

	t.test("balle roulante : 0 en vague 2, 30 % dès la vague 3", function()
		expect.near(Difficulty.forWave(2, 1).rollingChance, 0)
		expect.near(Difficulty.forWave(3, 1).rollingChance, 0.3)
		expect.near(Difficulty.forWave(20, 1).rollingChance, 0.3)
	end)

	t.test("tir double : 0 en v4, 20 % en v5, 40 % en v20, plafond 50 % en v25", function()
		expect.near(Difficulty.forWave(4, 1).doubleShotChance, 0)
		expect.near(Difficulty.forWave(5, 1).doubleShotChance, 0.2)
		expect.near(Difficulty.forWave(10, 1).doubleShotChance, 0.2)
		expect.near(Difficulty.forWave(20, 1).doubleShotChance, 0.4)
		expect.near(Difficulty.forWave(25, 1).doubleShotChance, 0.5)
		expect.near(Difficulty.forWave(40, 1).doubleShotChance, 0.5)
	end)

	t.test("vague 0 et 0 joueur : traités comme 1, sans planter", function()
		local d = Difficulty.forWave(0, 0)
		expect.near(d.interval, 1.8)
		expect.near(d.speed, 40)
		expect.near(d.rollingChance, 0)
		expect.near(d.doubleShotChance, 0)
	end)

	t.test("valeurs négatives ou NaN : traitées comme 1", function()
		local d = Difficulty.forWave(-3, 0 / 0)
		expect.near(d.interval, 1.8)
		expect.near(d.speed, 40)
	end)
end
