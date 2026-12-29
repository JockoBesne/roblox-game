-- Tests de Server.Systems.Round.RoundRules : enchaînement des phases et fins de manche.
return function(t)
	local RoundRules = require(game:GetService("ServerScriptService").Server.Systems.Round.RoundRules)
	local Config = require(game:GetService("ReplicatedStorage").Shared.Config)
	local expect = t.expect
	local c = Config.Round

	local function counts(players, alive)
		return { players = players, loaded = players, alive = alive }
	end

	-- Avance jusqu'à la fin de la phase en cours, avec tout le monde vivant.
	local function finish(state, players)
		return RoundRules.step(state, state.endsAt, counts(players, players))
	end

	t.test("tout le monde a choisi sa carte : la pause finit plus tôt, jamais plus tard", function()
		local pause = table.freeze({ phase = "Pause", wave = 3, endsAt = 50, won = false, arena = 1 })
		local s = RoundRules.shortenPause(pause, 40, 1.5)
		expect.equal(s.endsAt, 41.5)
		expect.equal(s.phase, "Pause")
		expect.equal(RoundRules.shortenPause(pause, 49, 1.5), pause) -- déjà presque finie : inchangée
		local wave = table.freeze({ phase = "Wave", wave = 3, endsAt = 50, won = false, arena = 1 })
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
		local s = { phase = "Starting", wave = 0, endsAt = 10, won = false, arena = 1 }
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
		local s = { phase = "Wave", wave = 7, endsAt = 50, won = false, arena = 1 }
		s = RoundRules.step(s, 40, counts(3, 0))
		expect.equal(s.phase, "End")
		expect.equal(s.wave, 7)
		expect.equal(s.endsAt, 40 + c.EndDuration)
	end)

	t.test("vague finale survécue : fin de manche gagnée", function()
		local s = { phase = "Wave", wave = c.FinalWave, endsAt = 50, won = false, arena = 1 }
		s = finish(s, 1)
		expect.equal(s.phase, "End")
		expect.equal(s.wave, c.FinalWave)
		expect.truthy(s.won)
		expect.equal(s.endsAt, 50 + c.VictoryEndDuration) -- plus long : la scène contre le vampire, puis le récap
	end)

	t.test("tous éliminés à la vague finale : fin de manche perdue", function()
		local s = RoundRules.step(
			{ phase = "Wave", wave = c.FinalWave, endsAt = 50, won = false, arena = 1 },
			49,
			counts(2, 0)
		)
		expect.equal(s.phase, "End")
		expect.falsy(s.won)
	end)

	t.test("plus personne de vivant pendant la pause ou l'annonce : fin de manche", function()
		expect.equal(
			RoundRules.step({ phase = "Pause", wave = 3, endsAt = 50, won = false, arena = 1 }, 45, counts(1, 0)).phase,
			"End"
		)
		expect.equal(
			RoundRules.step({ phase = "Intro", wave = 3, endsAt = 50, won = false, arena = 1 }, 49, counts(1, 0)).phase,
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

	t.test("fin de la pause de la vague 5 : trou noir puis arène suivante, la Coupe continue en vague 6", function()
		local s = { phase = "Pause", wave = c.WavesPerArena, endsAt = 20, won = false, arena = 1 }
		s = RoundRules.step(s, 20, counts(2, 1))
		expect.equal(s.phase, "Transition")
		expect.equal(s.wave, c.WavesPerArena)
		s = finish(s, 2)
		expect.equal(s.phase, "Reveal")
		expect.equal(s.arena, 2)
		s = finish(s, 2)
		expect.equal(s.phase, "Intro")
		expect.equal(s.wave, c.WavesPerArena + 1)
		expect.equal(s.arena, 2)
	end)

	t.test("fin de la pause d'une autre vague : vague suivante dans la même arène", function()
		local s = { phase = "Pause", wave = 4, endsAt = 20, won = false, arena = 1 }
		s = RoundRules.step(s, 20, counts(1, 1))
		expect.equal(s.phase, "Intro")
		expect.equal(s.wave, 5)
		expect.equal(s.arena, 1)
	end)

	t.test("la Coupe parcourt les arènes dans l'ordre, la dernière jusqu'à la vague finale", function()
		local s = { phase = "Starting", wave = 0, endsAt = 0, won = false, arena = 1 }
		local arenaAt = {}
		local now = 0
		while s.phase ~= "End" do
			now = s.endsAt
			s = RoundRules.step(s, now, counts(1, 1))
			if s.phase == "Wave" then
				arenaAt[s.wave] = s.arena
			end
		end
		expect.truthy(s.won)
		expect.equal(s.wave, c.FinalWave)
		for wave = 1, c.FinalWave do
			expect.equal(arenaAt[wave], math.ceil(wave / c.WavesPerArena))
		end
		expect.equal(Config.Arena.Order[arenaAt[c.FinalWave]], "Inferno")
	end)

	t.test("fin de Coupe : dernière étape, plus de nouvelle Coupe (retour au hub par HubReturn)", function()
		local s = table.freeze({ phase = "End", wave = 12, endsAt = 20, won = false, arena = 3 })
		expect.equal(RoundRules.step(s, 20, counts(2, 0)), s)
		expect.equal(RoundRules.step(s, 9999, counts(2, 0)), s)
	end)

	-- Salle d'attente : `players` connectés sur un groupe de 3, dont `loaded` ont fini de charger.
	local function group(players, loaded)
		return { players = players, loaded = loaded, alive = 0, expected = 3 }
	end

	t.test("salle d'attente : tout le groupe prêt à l'heure, départ à la fin du survol", function()
		local s = RoundRules.step(RoundRules.initial(), 100, group(3, 0))
		s = RoundRules.step(s, 101, group(3, 0))
		expect.equal(s.flyoverEndsAt, nil) -- personne n'a encore chargé : le survol n'est pas compté
		s = RoundRules.step(s, 102, group(3, 1))
		expect.equal(s.flyoverEndsAt, 102 + c.ArrivalDuration)
		expect.equal(s.endsAt, 100 + c.LobbyDuration)
		s = RoundRules.step(s, 104, group(3, 3))
		expect.equal(s.phase, "Lobby")
		expect.equal(s.endsAt, 102 + c.ArrivalDuration)
		expect.equal(RoundRules.step(s, 105, group(3, 3)), s) -- le survol ne repart pas à zéro
		expect.equal(RoundRules.step(s, s.endsAt, group(3, 3)).phase, "Starting")
	end)

	t.test("salle d'attente : retardataire prêt après le survol, départ tout de suite", function()
		local s = RoundRules.step(RoundRules.initial(), 100, group(2, 2))
		s = RoundRules.step(s, 100, group(2, 2))
		local late = 100 + c.ArrivalDuration + 2
		s = RoundRules.step(s, late, group(3, 3))
		expect.equal(s.endsAt, late)
		expect.equal(RoundRules.step(s, late + 0.1, group(3, 3)).phase, "Starting")
	end)

	t.test("salle d'attente : un joueur connecté mais qui charge encore est attendu", function()
		local s = RoundRules.step(RoundRules.initial(), 100, group(3, 2))
		s = RoundRules.step(s, 101, group(3, 2))
		expect.equal(RoundRules.step(s, 100 + c.LobbyDuration - 1, group(3, 2)), s)
	end)

	t.test("salle d'attente : tout le monde charge très tard, le délai maximum ne bouge pas", function()
		local s = RoundRules.step(RoundRules.initial(), 100, group(3, 0))
		s = RoundRules.step(s, 100 + c.LobbyDuration - 1, group(3, 3))
		expect.equal(s.endsAt, 100 + c.LobbyDuration)
	end)

	t.test("salle d'attente : un joueur du groupe manque, départ au bout du délai quand même", function()
		local s = RoundRules.step(RoundRules.initial(), 100, group(1, 1))
		expect.equal(RoundRules.step(s, 100 + c.LobbyDuration, group(2, 2)).phase, "Starting")
	end)

	t.test("la découverte dure plus longtemps dans les arènes qui le demandent", function()
		for arena = 2, #Config.Arena.Order do
			local s = { phase = "Transition", wave = 5, endsAt = 20, won = false, arena = arena - 1 }
			s = RoundRules.step(s, 20, counts(2, 2))
			expect.equal(s.phase, "Reveal")
			local wanted = Config.Arena.RevealDuration[Config.Arena.Order[arena]] or c.RevealDuration
			expect.equal(s.endsAt, 20 + wanted)
		end
		expect.truthy(Config.Arena.RevealDuration.Gladiator > c.RevealDuration)
	end)

	t.test("tout le monde part entre deux manches : salle d'attente et 1re arène", function()
		for _, name in { "End", "Transition", "Reveal" } do
			local s = { phase = name, wave = 0, endsAt = 20, won = false, arena = 4 }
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

	t.test("entraînement : même arène, des vagues sans fin", function()
		for _, wave in { c.WavesPerArena, c.FinalWave, 60 } do
			local s = { phase = "Wave", wave = wave, endsAt = 50, won = false, arena = 2, training = true }
			s = finish(s, 1)
			expect.equal(s.phase, "Pause")
			s = finish(s, 1)
			expect.equal(s.phase, "Intro")
			expect.equal(s.wave, wave + 1)
			expect.equal(s.arena, 2)
			expect.equal(s.training, true)
		end
	end)

	t.test("entraînement : défaite, relance sur place, ou salle vide dans la même arène", function()
		local playing = { phase = "Wave", wave = 30, endsAt = 50, won = false, arena = 5, training = true }
		expect.equal(RoundRules.restart(playing, 40), playing) -- pas pendant la partie
		local over = RoundRules.step(playing, 40, counts(1, 0))
		expect.equal(over.phase, "End")
		expect.falsy(over.won)
		local again = RoundRules.restart(over, 60)
		expect.equal(again.phase, "Starting")
		expect.equal(again.wave, 0)
		expect.equal(again.endsAt, 60 + c.StartingDuration)
		expect.equal(again.arena, 5)
		expect.equal(again.training, true)
		local empty = RoundRules.step(over, 41, counts(0, 0))
		expect.equal(empty.phase, "Lobby")
		expect.equal(empty.arena, 5)
		expect.equal(empty.training, true)
		expect.equal(RoundRules.step(empty, 42, counts(0, 0)), empty)
	end)

	t.test(
		"à terre (seconde chance) : le temps s'arrête si plus personne ne joue, et ni arène suivante ni fin sans lui",
		function()
			local wave = { phase = "Wave", wave = 3, endsAt = 50, won = false, arena = 1 }
			local solo = { players = 1, loaded = 1, alive = 1, down = 1 }
			local duo = { players = 2, loaded = 2, alive = 2, down = 1 }
			expect.equal(RoundRules.hold(wave, 2, solo).endsAt, 52)
			expect.equal(RoundRules.hold(wave, 2, duo), wave) -- l'autre joue encore : la vague avance
			expect.equal(RoundRules.hold(wave, 2, counts(1, 1)), wave)
			expect.equal(RoundRules.hold(wave, 2, counts(1, 0)), wave)
			expect.equal(RoundRules.step(wave, 40, solo), wave) -- à terre n'est pas éliminé
			expect.equal(RoundRules.step(wave, 50, duo).phase, "Pause")
			local pause = { phase = "Pause", wave = c.WavesPerArena, endsAt = 50, won = false, arena = 1 }
			expect.equal(RoundRules.step(pause, 60, duo), pause)
			expect.equal(RoundRules.step(pause, 60, counts(2, 2)).phase, "Transition")
			local final = { phase = "Wave", wave = c.FinalWave, endsAt = 50, won = false, arena = 5 }
			expect.equal(RoundRules.step(final, 60, duo), final)
			expect.equal(RoundRules.step(final, 60, counts(2, 1)).won, true)
		end
	)

	t.test("arène libre : une seule étape, sans fin", function()
		local free = RoundRules.initial(1, true)
		expect.equal(free.phase, "Free")
		expect.equal(free.arena, 1)
		expect.equal(free.training, true) -- aucune récompense de Coupe
		for _, players in { 0, 1, 12 } do
			expect.equal(RoundRules.step(free, 1e9, counts(players, 0)), free)
		end
		expect.equal(RoundRules.restart(free, 5), free)
		expect.equal(RoundRules.isRunning("Free"), false)
		expect.equal(RoundRules.initial(2, false).phase, "Lobby")
	end)

	t.test("Coupe : pas de relance sur place", function()
		local over = { phase = "End", wave = 7, endsAt = 50, won = false, arena = 2 }
		expect.equal(RoundRules.restart(over, 40), over)
	end)
end
