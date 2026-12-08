-- Tests de Server.Systems.Lives.LivesRules : pièces par vague et touches avec invincibilité.
return function(t)
	local LivesRules = require(game:GetService("ServerScriptService").Server.Systems.Lives.LivesRules)
	local Config = require(game:GetService("ReplicatedStorage").Shared.Config)
	local expect = t.expect

	t.test("pièces : 10 par vague, plus les paliers", function()
		expect.equal(LivesRules.coinsForWave(1), 10)
		expect.equal(LivesRules.coinsForWave(4), 10)
		expect.equal(LivesRules.coinsForWave(5), 35)
		expect.equal(LivesRules.coinsForWave(10), 60)
		expect.equal(LivesRules.coinsForWave(20), 110)
		expect.equal(LivesRules.coinsForWave(25), 510)
		expect.equal(LivesRules.coinsForWave(1, 1.2), 12) -- Tirelire
		expect.equal(LivesRules.coinsForWave(5, 1.6), 56) -- 35 × 1,6, arrondi en dessous
		expect.equal(LivesRules.coinsForWave(15, 1 + 0.2 * 2), 119) -- pas 118 à cause des arrondis machine
	end)

	t.test("une touche retire une vie et rend invincible", function()
		local counted, lives, untilTime = LivesRules.hit(3, 0, 100)
		expect.truthy(counted)
		expect.equal(lives, 2)
		expect.equal(untilTime, 100 + Config.Lives.InvincibleTime)
	end)

	t.test("pendant l'invincibilité, une touche ne compte pas", function()
		local counted, lives, untilTime = LivesRules.hit(2, 101.5, 101)
		expect.falsy(counted)
		expect.equal(lives, 2)
		expect.equal(untilTime, 101.5)
	end)

	t.test("à la fin de l'invincibilité, une touche compte de nouveau", function()
		local counted, lives = LivesRules.hit(2, 101.5, 101.5)
		expect.truthy(counted)
		expect.equal(lives, 1)
	end)

	t.test("la dernière vie tombe à 0, jamais en dessous", function()
		local counted, lives = LivesRules.hit(1, 0, 10)
		expect.truthy(counted)
		expect.equal(lives, 0)
		counted, lives = LivesRules.hit(0, 0, 20)
		expect.falsy(counted)
		expect.equal(lives, 0)
	end)
end
