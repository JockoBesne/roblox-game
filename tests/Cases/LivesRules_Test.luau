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
		expect.equal(LivesRules.coinsForWave(15), 110)
		expect.equal(LivesRules.coinsForWave(20), 185)
		expect.equal(LivesRules.coinsForWave(25), 410)
		expect.equal(LivesRules.coinsForWave(1, 1.2), 12) -- Tirelire
		expect.equal(LivesRules.coinsForWave(5, 1.6), 56) -- 35 × 1,6, arrondi en dessous
		expect.equal(LivesRules.coinsForWave(15, 1 + 0.2 * 2), 154) -- pas 153 à cause des arrondis machine
	end)

	t.test("bonus de pièces : additionnés, ×2,5 au plus", function()
		expect.equal(LivesRules.coinMultiplier(0, false), 1)
		expect.equal(LivesRules.coinMultiplier(0, true), 2)
		expect.truthy(math.abs(LivesRules.coinMultiplier(2, true) - 2.4) < 1e-9) -- multipliés, ils donneraient 2,8
		expect.equal(LivesRules.coinMultiplier(5, true), 2.5)
		expect.equal(LivesRules.withPerks(1, false, false), 1)
		expect.equal(LivesRules.withPerks(1, true, false), 2)
		expect.equal(LivesRules.withPerks(2, true, false), 2.5)
	end)

	t.test("groupe Roblox : +10 %, additionné au reste, ×2,5 au plus", function()
		expect.equal(LivesRules.coinsForWave(1, LivesRules.withPerks(1, false, true)), 11)
		expect.equal(LivesRules.coinsForWave(1, LivesRules.withPerks(1, true, true)), 21) -- pas 22 (multipliés)
		expect.equal(LivesRules.withPerks(2, true, true), 2.5)
	end)

	t.test("un cœur ne se perd que pendant la vague, plus une fois son temps écoulé", function()
		expect.truthy(LivesRules.exposed("Wave", 99, 100))
		expect.falsy(LivesRules.exposed("Wave", 100, 100)) -- dernière vague finie, on attend un joueur à terre
		expect.falsy(LivesRules.exposed("Pause", 99, 100))
	end)

	t.test("un personnage mort qui attend de réapparaître ne peut plus être touché", function()
		local character = Instance.new("Model")
		expect.falsy(LivesRules.dead(nil))
		expect.falsy(LivesRules.dead(character)) -- sans Humanoid (supprimé par un tricheur) : il reste touchable
		local humanoid = Instance.new("Humanoid")
		humanoid.Parent = character
		expect.falsy(LivesRules.dead(character))
		humanoid.Health = 0
		expect.truthy(LivesRules.dead(character))
		character:Destroy()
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

	local recoveryTime = Config.Lives.RecoveryTime

	t.test("Récupération : rien avant l'heure", function()
		local lives, at = LivesRules.recover(2, 3, 30, 29.9)
		expect.equal(lives, 2)
		expect.equal(at, 30)
	end)

	t.test("Récupération : carte prise avec des cœurs déjà perdus, le compte démarre", function()
		local lives, at = LivesRules.recover(1, 3, 0, 100)
		expect.equal(lives, 1)
		expect.equal(at, 100 + recoveryTime)
		lives, at = LivesRules.recover(3, 3, 0, 100) -- tous ses cœurs : rien à faire
		expect.equal(lives, 3)
		expect.equal(at, 0)
	end)

	t.test("Récupération : le cœur revient, et le compte s'arrête au maximum", function()
		local lives, at = LivesRules.recover(2, 3, 30, 30)
		expect.equal(lives, 3)
		expect.equal(at, 0)
	end)

	t.test("Récupération : s'il manque encore des cœurs, le compte repart", function()
		local lives, at = LivesRules.recover(1, 3, 30, 30.4)
		expect.equal(lives, 2)
		expect.equal(at, 30.4 + recoveryTime)
	end)

	t.test("Récupération : jamais au-dessus du maximum, rien pour un éliminé", function()
		local lives, at = LivesRules.recover(3, 3, 30, 31)
		expect.equal(lives, 3)
		expect.equal(at, 0)
		lives, at = LivesRules.recover(0, 3, 30, 31)
		expect.equal(lives, 0)
		expect.equal(at, 0)
	end)

	t.test("Récupération et Bouclier éternel : le compte ne tourne que pendant les vagues", function()
		expect.equal(LivesRules.hold(30, 0.5, true), 30) -- en vague : l'échéance ne bouge pas
		expect.equal(LivesRules.hold(30, 0.5, false), 30.5) -- pause : elle recule
		expect.equal(LivesRules.hold(0, 0.5, false), 0) -- rien en cours
		expect.equal(LivesRules.hold(30, 0 / 0, false), 30)
		-- 20 s de pause en 40 pas de 0,5 s : l'échéance recule d'autant
		local at = 30
		for _ = 1, 40 do
			at = LivesRules.hold(at, 0.5, false)
		end
		expect.equal(at, 50)
	end)
end
