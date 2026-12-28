-- Tests de Shared.Util.Reps : paliers du matériel et compte en direct de l'arène libre.
return function(t)
	local Reps = require(game:GetService("ReplicatedStorage").Shared.Util.Reps)
	local expect = t.expect

	t.test("paliers : du premier haltère au dernier, jamais avant le seuil", function()
		for _, theme in { "Sport", "Inferno" } do
			local tiers = Reps.tiers(theme)
			expect.equal(Reps.tier(theme, 0), 0)
			for i, at in tiers do
				expect.equal(Reps.tier(theme, at - 1), i - 1)
				expect.equal(Reps.tier(theme, at), i)
			end
			expect.equal(Reps.tier(theme, 999999), #tiers)
		end
	end)

	t.test("durée sans cliquer : 4, 6, 8, 10 et 12 h ; rien de déjà débloqué n'est reperdu", function()
		local Shared = game:GetService("ReplicatedStorage").Shared
		local Free = require(Shared.Config).Training.Free
		local hours = { Sport = 4, Forest = 6, Neon = 8, Gladiator = 10, Inferno = 12 }
		for theme in Free.Arenas do
			local tiers = Reps.tiers(theme)
			local before, total, last = 0, 0, 3
			for i, at in tiers do
				local seconds = Reps.seconds(theme, before)
				expect.truthy(at > before and at <= Free.Tiers[i]) -- Free.Tiers : anciens paliers, les mêmes partout
				expect.truthy(seconds < last)
				total += (at - before) * seconds
				before, last = at, seconds
			end
			expect.near(total / 3600, hours[theme], 0.05)
			expect.equal(#(require(Shared.Texts).Training.Gear[theme] or {}), #tiers + 1)
		end
	end)

	t.test("poids : pile sur les repères, plus lourd à chaque objet, dans chaque arène ouverte", function()
		local Free = require(game:GetService("ReplicatedStorage").Shared.Config).Training.Free
		for theme in Free.Arenas do
			local marks = Free.Weights[theme]
			expect.equal(marks[1][1], 1)
			expect.equal(marks[#marks][1], #Free.Tiers + 1)
			for _, mark in marks do
				expect.near(Reps.weight(theme, mark[1] - 1) / mark[2], 1, 1e-6)
			end
			for tier = 1, #Free.Tiers do
				expect.equal(Reps.weight(theme, tier) > Reps.weight(theme, tier - 1), true)
			end
		end
		expect.near(Reps.weight("Gladiator", 27), 6000, 1e-6) -- l'éléphant de guerre
	end)

	t.test("kilos : une levée normale montre tout le poids de l'objet", function()
		for _, reps in { 0, 100, 5450, 58700 } do
			local tier = Reps.tier("Inferno", reps)
			local lift = Reps.perSquat("Inferno", reps) * Reps.kilos("Inferno", tier)
			expect.near(lift / Reps.weight("Inferno", tier), 1, 1e-6)
		end
	end)

	t.test("squats à l'écran : même total que le serveur, une répétition chacun au dernier haltère", function()
		expect.near(Reps.perSquat("Sport", 0), 0.6, 1e-6)
		expect.near(Reps.perSquat("Sport", 58700), 1, 1e-6)
	end)

	t.test("squats sur la musique : à l'heure rien, en retard plus vite, en avance moins, sans à-coup", function()
		expect.near(Reps.catchUp(8, 2), 1, 1e-6)
		expect.near(Reps.catchUp(8.2, 2), 2 / 1.8, 1e-6)
		expect.near(Reps.catchUp(7.8, 2), 2 / 2.2, 1e-6)
		expect.equal(Reps.catchUp(8.9, 2), 1.25)
		expect.equal(Reps.catchUp(9.1, 2), 0.8)
	end)

	t.test("prochain palier, puis plus rien", function()
		local tiers = Reps.tiers("Sport")
		expect.equal(Reps.nextAt("Sport", 0), tiers[1])
		expect.equal(Reps.nextAt("Sport", tiers[1]), tiers[2])
		expect.equal(Reps.nextAt("Sport", tiers[#tiers]), nil)
	end)

	t.test("en direct : 2 s par répétition au premier haltère, 1 s au dernier, jamais moins que le total", function()
		expect.equal(Reps.seconds("Sport", 0), 2)
		expect.equal(Reps.seconds("Sport", 58700), 1)
		expect.equal(Reps.live("Sport", 0, 10, 15), 2)
		expect.equal(Reps.live("Sport", 58700, 10, 15), 58705)
		expect.equal(Reps.live("Sport", 100, 10, 10), 100)
		expect.equal(Reps.live("Sport", 100, 10, 9), 100) -- heure du client un peu en retard
	end)

	t.test(
		"furie au dernier haltère : 3, plus les 30 répétitions de 10 s à double vitesse, levées comptées double",
		function()
			expect.equal(Reps.hit("Sport", { energy = 4, furyUntil = 0, streak = 0 }, 1, false, 58700), 33)
		end
	)

	t.test("parfaits d'affilée : 3, 4, 5… jusqu'à 8 ; un clic raté remet à 3", function()
		local run = { energy = 0, furyUntil = 1000, streak = 0 } -- en furie : la jauge attend, on ne voit que la série
		for _, reps in { 3, 4, 5, 6, 7, 8, 8 } do
			expect.equal(Reps.hit("Sport", run, 1, true, 0), reps)
		end
		expect.equal(Reps.hit("Sport", run, 1, false, 0), 3)
		expect.equal(Reps.hit("Sport", run, 1, true, 0), 3)
	end)

	t.test("pub : 15 % de l'haltère en cours, rien au dernier", function()
		local tiers = Reps.tiers("Inferno")
		expect.equal(Reps.adBonus("Inferno", 0), math.ceil(tiers[1] * 0.15))
		expect.equal(Reps.adBonus("Inferno", tiers[58]), math.ceil((tiers[59] - tiers[58]) * 0.15))
		expect.equal(Reps.adBonus("Inferno", tiers[59]), 0)
	end)

	t.test("orbes : le 5e lance la furie, la jauge attend la fin, puis repart de zéro", function()
		local run = { energy = 0, furyUntil = 0, streak = 0 }
		for i = 1, 4 do
			expect.equal(Reps.hit("Sport", run, i, false, 0), 3)
		end
		expect.equal(run.energy, 4)
		expect.equal(Reps.hit("Sport", run, 10, false, 0), 18) -- 3, plus 15 : 20 répétitions en 10 s au lieu de 5
		expect.equal(run.furyUntil, 20)
		expect.equal(Reps.hit("Sport", run, 15, false, 0), 3)
		expect.equal(run.energy, 0)
		expect.equal(Reps.hit("Sport", run, 20, false, 0), 3)
		expect.equal(run.energy, 1)
	end)
end
