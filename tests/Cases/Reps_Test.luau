-- Tests de Shared.Util.Reps : paliers du matériel et compte en direct de l'arène libre.
return function(t)
	local Reps = require(game:GetService("ReplicatedStorage").Shared.Util.Reps)
	local expect = t.expect

	t.test("paliers : le 2e haltère à 10 répétitions, le dernier à 58 700", function()
		for _, case in
			{ { 0, 0 }, { 9, 0 }, { 10, 1 }, { 24, 1 }, { 25, 2 }, { 58699, 58 }, { 58700, 59 }, { 999999, 59 } }
		do
			expect.equal(Reps.tier(case[1]), case[2])
		end
	end)

	t.test("paliers : de plus en plus longs, et un nom pour chaque haltère de chaque arène ouverte", function()
		local Shared = game:GetService("ReplicatedStorage").Shared
		local Free = require(Shared.Config).Training.Free
		local tiers = Free.Tiers
		local before, gap = 0, 0
		for _, at in tiers do
			expect.equal(at - before >= gap, true)
			before, gap = at, at - before
		end
		for theme in Free.Arenas do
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
			local tier = Reps.tier(reps)
			local lift = Reps.perSquat(reps) * Reps.kilos("Inferno", tier)
			expect.near(lift / Reps.weight("Inferno", tier), 1, 1e-6)
		end
	end)

	t.test("squats à l'écran : même total que le serveur, une répétition chacun au dernier haltère", function()
		expect.near(Reps.perSquat(0), 0.6, 1e-6)
		expect.near(Reps.perSquat(58700), 1, 1e-6)
	end)

	t.test("squats sur la musique : à l'heure rien, en retard plus vite, en avance moins, sans à-coup", function()
		expect.near(Reps.catchUp(8, 2), 1, 1e-6)
		expect.near(Reps.catchUp(8.2, 2), 2 / 1.8, 1e-6)
		expect.near(Reps.catchUp(7.8, 2), 2 / 2.2, 1e-6)
		expect.equal(Reps.catchUp(8.9, 2), 1.25)
		expect.equal(Reps.catchUp(9.1, 2), 0.8)
	end)

	t.test("prochain palier, puis plus rien", function()
		expect.equal(Reps.nextAt(0), 10)
		expect.equal(Reps.nextAt(10), 25)
		expect.equal(Reps.nextAt(58700), nil)
	end)

	t.test("en direct : une répétition toutes les 2 s, jamais moins que le total", function()
		expect.equal(Reps.live(100, 10, 15), 102)
		expect.equal(Reps.live(100, 10, 10), 100)
		expect.equal(Reps.live(100, 10, 9), 100) -- heure du client un peu en retard
	end)

	t.test(
		"vitesse : 2 s au premier haltère, 1 s au dernier, toujours plus vite ; tout débloquer prend environ 20 h",
		function()
			local tiers = require(game:GetService("ReplicatedStorage").Shared.Config).Training.Free.Tiers
			expect.equal(Reps.seconds(0), 2)
			expect.equal(Reps.seconds(58700), 1)
			local before, last, total, longest = 0, 3, 0, 0
			for _, at in tiers do
				local seconds = Reps.seconds(before)
				expect.equal(seconds < last, true)
				expect.equal((at - before) * seconds >= longest, true) -- jamais un haltère plus court que le précédent
				longest = (at - before) * seconds
				total += longest
				before, last = at, seconds
			end
			expect.near(total / 3600, 20, 1)
			expect.equal(Reps.live(58700, 10, 15), 58705)
			-- Furie au dernier haltère : 3, plus les 10 répétitions de 10 s à double vitesse.
			expect.equal(Reps.hit({ energy = 4, furyUntil = 0, streak = 0 }, 1, false, 58700), 13)
		end
	)

	t.test("parfaits d'affilée : 3, 4, 5… jusqu'à 8 ; un clic raté remet à 3", function()
		local run = { energy = 0, furyUntil = 1000, streak = 0 } -- en furie : la jauge attend, on ne voit que la série
		for _, reps in { 3, 4, 5, 6, 7, 8, 8 } do
			expect.equal(Reps.hit(run, 1, true, 0), reps)
		end
		expect.equal(Reps.hit(run, 1, false, 0), 3)
		expect.equal(Reps.hit(run, 1, true, 0), 3)
	end)

	t.test("pub : 15 % de l'haltère en cours, rien au dernier", function()
		expect.equal(Reps.adBonus(0), 2) -- 1,5 arrondi au-dessus
		expect.equal(Reps.adBonus(100), 6) -- de 100 à 135
		expect.equal(Reps.adBonus(55500), 480) -- de 55 500 à 58 700
		expect.equal(Reps.adBonus(58700), 0)
	end)

	t.test("orbes : le 5e lance la furie, la jauge attend la fin, puis repart de zéro", function()
		local run = { energy = 0, furyUntil = 0, streak = 0 }
		for i = 1, 4 do
			expect.equal(Reps.hit(run, i, false, 0), 3)
		end
		expect.equal(run.energy, 4)
		expect.equal(Reps.hit(run, 10, false, 0), 8) -- 3, plus les 5 répétitions de 10 s à double vitesse
		expect.equal(run.furyUntil, 20)
		expect.equal(Reps.hit(run, 15, false, 0), 3)
		expect.equal(run.energy, 0)
		expect.equal(Reps.hit(run, 20, false, 0), 3)
		expect.equal(run.energy, 1)
	end)
end
