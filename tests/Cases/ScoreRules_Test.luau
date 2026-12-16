-- Tests de Server.Systems.Score.ScoreRules : points du score d'une Coupe (GAME.md, section 7).
return function(t)
	local ScoreRules = require(game:GetService("ServerScriptService").Server.Systems.Score.ScoreRules)
	local expect = t.expect

	t.test("vague survécue : 1 000 points, les cœurs ne comptent qu'à la vague finale", function()
		expect.equal(ScoreRules.waveSurvived(false, 3), 1000)
		expect.equal(ScoreRules.waveSurvived(true, 3), 2500)
		expect.equal(ScoreRules.waveSurvived(true, 0), 1000)
		expect.equal(ScoreRules.waveSurvived(true, -1), 1000)
	end)

	t.test("figure validée : 10 × le combo en cours", function()
		expect.equal(ScoreRules.figure(2), 20)
		expect.equal(ScoreRules.figure(15), 150)
		expect.equal(ScoreRules.figure(0), 0)
	end)

	t.test("figure : combo plafonné à 50 (classement du meilleur score protégé)", function()
		expect.equal(ScoreRules.figure(50), 500)
		expect.equal(ScoreRules.figure(51), 500)
		expect.equal(ScoreRules.figure(1e9), 500)
		expect.equal(ScoreRules.figure(-3), 0)
	end)
end
