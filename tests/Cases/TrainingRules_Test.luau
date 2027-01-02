-- Tests de Server.Systems.Training.TrainingRules : XP versée, limite du jour, records, sauvegarde abîmée.
return function(t)
	local Systems = game:GetService("ServerScriptService").Server.Systems
	local PlayerDataRules = require(Systems.PlayerData.PlayerDataRules)
	local TrainingRules = require(Systems.Training.TrainingRules)
	local Pass = require(game:GetService("ReplicatedStorage").Shared.Pass)
	local expect = t.expect

	t.test("AFK : un versement de 30 s donne la moitié de l'XP par minute de l'arène", function()
		for theme, xp in { Sport = 500, Forest = 1000, Neon = 1500, Gladiator = 2000, Inferno = 2500 } do
			local data = PlayerDataRules.template()
			expect.equal(TrainingRules.afk(data, theme, 10), xp)
			expect.equal(data.Training.Afk, 30)
			expect.equal(data.XP, xp)
		end
	end)

	t.test(
		"passe Or : XP AFK doublée, même limite du jour ; plus rien avec le passe d'une ancienne saison",
		function()
			local data = PlayerDataRules.template()
			data.Pass.Season, data.Pass.Gold = Pass.season, true
			for _ = 1, 120 do
				expect.equal(TrainingRules.afk(data, "Inferno", 10), 5000)
			end
			expect.equal(TrainingRules.afk(data, "Inferno", 10), 0)
			expect.equal(data.XP, 600000)
			data.Pass.Season = Pass.season - 1
			expect.equal(TrainingRules.afk(data, "Inferno", 11), 2500)
		end
	)

	t.test("60 min par jour et par activité, puis plus rien jusqu'au lendemain", function()
		local data = PlayerDataRules.template()
		for _ = 1, 120 do
			expect.equal(TrainingRules.afk(data, "Sport", 10), 500)
		end
		expect.equal(TrainingRules.afk(data, "Sport", 10), 0)
		expect.equal(data.XP, 60000)
		expect.equal(TrainingRules.spend(data.Training, "Play", 10), true) -- sa propre limite
		expect.equal(TrainingRules.afk(data, "Sport", 11), 500) -- minuit passé : le versement compte
		expect.equal(data.Training.Afk, 30)
		expect.equal(data.Training.Play, 0)
	end)

	t.test("vagues infinies : même XP qu'une Coupe arrivée dans cette arène, plus après la vague 25", function()
		for arena = 1, 5 do
			local wave = arena * 5
			expect.equal(TrainingRules.waveXP(arena, wave, 7300), PlayerDataRules.cupXP(wave, false, 7300))
		end
		expect.equal(TrainingRules.waveXP(5, 25, 1000), 5000)
		expect.equal(TrainingRules.waveXP(5, 26, 1000), 6000)
		expect.equal(TrainingRules.waveXP(1, 26, 1000), 2000)
		expect.equal(TrainingRules.waveXP(1, 3, -50), 0)
	end)

	t.test("arène libre : le versement d'XP ne touche pas les répétitions ; limite du jour", function()
		local data = PlayerDataRules.template()
		TrainingRules.afk(data, "Sport", 10)
		expect.equal(data.Training.Reps.Sport, nil)
		expect.equal(TrainingRules.limited(data.Training, "Afk", 10), false)
		data.Training.Afk = 3600
		expect.equal(TrainingRules.limited(data.Training, "Afk", 10), true)
		expect.equal(TrainingRules.limited(data.Training, "Afk", 11), false) -- le lendemain
		expect.equal(TrainingRules.afk(data, "Sport", 10), 0)
	end)

	t.test("répétitions : sans XP, et sans limite par jour", function()
		local data = PlayerDataRules.template()
		TrainingRules.addReps(data, "Sport", 6)
		expect.equal(data.Training.Reps.Sport, 6)
		expect.equal(data.XP, 0)
		data.Training.Day = 10
		data.Training.Afk = 3600
		TrainingRules.addReps(data, "Sport", 6)
		expect.equal(data.Training.Reps.Sport, 12)
	end)

	t.test("sauvegarde : répétitions gardées, abîmées remises à zéro sans toucher le record", function()
		local data = PlayerDataRules.template() :: any
		data.Training.Best = { Sport = 9 }
		data.Training.Reps = { Sport = 1284, Neon = "x", Lune = 5 }
		PlayerDataRules.sanitize(data)
		expect.equal(data.Training.Best.Sport, 9)
		expect.equal(data.Training.Reps.Sport, 1284)
		expect.equal(data.Training.Reps.Neon, nil)
		expect.equal(data.Training.Reps.Lune, nil)
		data.Training.Reps = nil -- sauvegarde d'avant l'arène libre
		PlayerDataRules.sanitize(data)
		expect.equal(data.Training.Best.Sport, 9)
		expect.equal(next(data.Training.Reps), nil)
	end)

	t.test("arène inconnue : rien", function()
		local data = PlayerDataRules.template()
		expect.equal(TrainingRules.afk(data, "Lune", 10), 0)
		expect.equal(data.XP, 0)
	end)

	t.test("record de vagues : seulement s'il est battu, un par arène", function()
		local training = TrainingRules.empty()
		expect.equal(TrainingRules.record(training, "Neon", 12), true)
		expect.equal(TrainingRules.record(training, "Neon", 8), false)
		expect.equal(TrainingRules.record(training, "Neon", 13), true)
		expect.equal(training.Best.Neon, 13)
		expect.equal(training.Best.Sport, nil)
	end)

	t.test("sauvegarde abîmée ou d'avant l'entraînement : valeurs de départ, le reste gardé", function()
		for _, bad in { "x", { Day = 1, Play = 0 / 0, Afk = -5, Best = { Sport = "a", Neon = 7 } } } :: { any } do
			local data = PlayerDataRules.template() :: any
			data.XP = 1234
			data.Training = bad
			PlayerDataRules.sanitize(data)
			expect.equal(data.XP > 0, true)
			expect.equal(data.Training.Play, 0)
			expect.equal(data.Training.Afk, 0)
			expect.equal(data.Training.Best.Sport, nil)
		end
		local old = PlayerDataRules.template() :: any
		old.Training = nil
		PlayerDataRules.sanitize(old)
		expect.equal(old.Training.Play, 0)
	end)
end
