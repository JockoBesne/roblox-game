-- Tests de Server.Systems.Round.RoundRules : enchaînement des phases et fins de manche.
return function(t)
	local RoundRules = require(game:GetService("ServerScriptService").Server.Systems.Round.RoundRules)
	local Config = require(game:GetService("ReplicatedStorage").Shared.Config)
	local expect = t.expect
	local c = Config.Round

	local function counts(players, alive)
		return { players = players, alive = alive }
	end

	-- Avance jusqu'à la fin de la phase en cours, avec tout le monde vivant.
	local function finish(state, players)
		return RoundRules.step(state, state.endsAt, counts(players, players))
	end

	t.test("tout le monde a choisi sa carte : la pause finit plus tôt, jamais plus tard", function()
		local pause = table.freeze({ phase = "Pause", wave = 3, endsAt = 50, won = false, round = 1, arena = 1 })
		local s = RoundRules.shortenPause(pause, 40, 1.5)
		expect.equal(s.endsAt, 41.5)
		expect.equal(s.phase, "Pause")
		expect.equal(RoundRules.shortenPause(pause, 49, 1.5), pause) -- déjà presque finie : inchangée
		local wave = table.freeze({ phase = "Wave", wave = 3, endsAt = 50, won = false, round = 1, arena = 1 })
		expect.equal(RoundRules.shortenPause(wave, 40, 1.5), wave) -- hors pause : rien
	end)

	t.test("salle vide : pas de compte à rebours", function()
		local s = RoundRules.initial()
		expect.equal(RoundRules.step(s, 1000, counts(0, 0)), s)
	end)

	t.test("un joueur arrive : le compte à rebours démarre puis la manche commence", function()
		local s = RoundRules.step(RoundRules.initial(), 100, counts(1, 0))
		expect.equal(s.phase, "Lobby")
		expect.equal(s.endsAt, 100 + c.LobbyDuration)
		expect.equal(RoundRules.step(s, 101, counts(1, 0)), s)
		s = RoundRules.step(s, s.endsAt, counts(1, 0))
		expect.equal(s.phase, "Starting")
	end)

	t.test("tout le monde part de la salle : retour en attente", function()
		local s = RoundRules.step(RoundRules.initial(), 100, counts(2, 0))
		s = RoundRules.step(s, 105, counts(0, 0))
		expect.equal(s.phase, "Lobby")
		expect.equal(s.endsAt, math.huge)
	end)

	t.test("enchaînement Starting → Intro 1 → Wave 1 → Pause → Intro 2", function()
		local s = { phase = "Starting", wave = 0, endsAt = 10, won = false, round = 1, arena = 1 }
		s = finish(s, 2)
		expect.equal(s.phase, "Intro")
		expect.equal(s.wave, 1)
		expect.equal(s.endsAt, 10 + c.IntroDuration)
		s = finish(s, 2)
		expect.equal(s.phase, "Wave")
		expect.equal(s.wave, 1)
		s = finish(s, 2)
		expect.equal(s.phase, "Pause")
		s = finish(s, 2)
		expect.equal(s.phase, "Intro")
		expect.equal(s.wave, 2)
	end)

	t.test("plus personne de vivant : fin de manche en gardant la vague atteinte", function()
		local s = { phase = "Wave", wave = 7, endsAt = 50, won = false, round = 1, arena = 1 }
		s = RoundRules.step(s, 40, counts(3, 0))
		expect.equal(s.phase, "End")
		expect.equal(s.wave, 7)
		expect.equal(s.endsAt, 40 + c.EndDuration)
	end)

	t.test("vague finale survécue : fin de manche gagnée", function()
		local s = { phase = "Wave", wave = c.FinalWave, endsAt = 50, won = false, round = 1, arena = 1 }
		s = finish(s, 1)
		expect.equal(s.phase, "End")
		expect.equal(s.wave, c.FinalWave)
		expect.truthy(s.won)
	end)

	t.test("tous éliminés à la vague finale : fin de manche perdue", function()
		local s = RoundRules.step(
			{ phase = "Wave", wave = c.FinalWave, endsAt = 50, won = false, round = 1, arena = 1 },
			49,
			counts(2, 0)
		)
		expect.equal(s.phase, "End")
		expect.falsy(s.won)
	end)

	t.test("plus personne de vivant pendant la pause ou l'annonce : fin de manche", function()
		expect.equal(
			RoundRules.step(
				{ phase = "Pause", wave = 3, endsAt = 50, won = false, round = 1, arena = 1 },
				45,
				counts(1, 0)
			).phase,
			"End"
		)
		expect.equal(
			RoundRules.step(
				{ phase = "Intro", wave = 3, endsAt = 50, won = false, round = 1, arena = 1 },
				49,
				counts(1, 0)
			).phase,
			"End"
		)
	end)

	t.test("un joueur quitte la salle mais d'autres restent : le compte à rebours continue", function()
		local s = RoundRules.step(RoundRules.initial(), 100, counts(3, 0))
		expect.equal(RoundRules.step(s, 105, counts(2, 0)), s)
	end)

	t.test("les états renvoyés sont en lecture seule", function()
		local s = RoundRules.step(RoundRules.initial(), 100, counts(1, 0))
		expect.truthy(table.isfrozen(s))
		expect.truthy(table.isfrozen(RoundRules.initial()))
	end)

	t.test("après le récap : manche suivante dans la même arène, sans salle d'attente", function()
		local s = { phase = "End", wave = 4, endsAt = 20, won = false, round = 1, arena = 1 }
		expect.equal(RoundRules.step(s, 19, counts(1, 0)), s)
		s = RoundRules.step(s, 20, counts(1, 0))
		expect.equal(s.phase, "Starting")
		expect.equal(s.round, 2)
		expect.equal(s.arena, 1)
	end)

	t.test("après la dernière manche de l'arène : trou noir, puis découverte de l'arène suivante", function()
		local s = { phase = "End", wave = 4, endsAt = 20, won = false, round = c.RoundsPerArena, arena = 1 }
		s = RoundRules.step(s, 20, counts(2, 0))
		expect.equal(s.phase, "Transition")
		expect.equal(s.endsAt, 20 + c.TransitionDuration)
		s = finish(s, 2)
		expect.equal(s.phase, "Reveal")
		expect.equal(s.arena, 2)
		s = finish(s, 2)
		expect.equal(s.phase, "Starting")
		expect.equal(s.round, 1)
		expect.equal(s.arena, 2)
	end)

	t.test("après la dernière arène : retour à la première", function()
		local last = #Config.Arena.Order
		local s = { phase = "Transition", wave = 0, endsAt = 20, won = false, round = c.RoundsPerArena, arena = last }
		expect.equal(finish(s, 1).arena, 1)
	end)

	t.test("tout le monde part entre deux manches : salle d'attente et 1re arène", function()
		for _, name in { "End", "Transition", "Reveal" } do
			local s = { phase = name, wave = 0, endsAt = 20, won = false, round = 3, arena = 4 }
			s = RoundRules.step(s, 10, counts(0, 0))
			expect.equal(s.phase, "Lobby")
			expect.equal(s.arena, 1)
		end
	end)

	t.test("isRunning : vrai seulement pendant une manche", function()
		expect.falsy(RoundRules.isRunning("Lobby"))
		expect.falsy(RoundRules.isRunning("End"))
		expect.truthy(RoundRules.isRunning("Starting"))
		expect.truthy(RoundRules.isRunning("Wave"))
		expect.truthy(RoundRules.isRunning("Pause"))
		expect.falsy(RoundRules.isRunning("Transition"))
		expect.falsy(RoundRules.isRunning("Reveal"))
	end)
end
