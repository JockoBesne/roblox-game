-- Tests de Shared.Util.Reps : paliers du matériel et compte en direct de l'arène libre.
return function(t)
	local Reps = require(game:GetService("ReplicatedStorage").Shared.Util.Reps)
	local expect = t.expect

	t.test("paliers : le 2e haltère à 10 répétitions, le dernier à 296 000", function()
		for _, case in
			{ { 0, 0 }, { 9, 0 }, { 10, 1 }, { 24, 1 }, { 25, 2 }, { 295999, 58 }, { 296000, 59 }, { 999999, 59 } }
		do
			expect.equal(Reps.tier(case[1]), case[2])
		end
	end)

	t.test("paliers : de plus en plus longs, et un nom pour chaque haltère", function()
		local Shared = game:GetService("ReplicatedStorage").Shared
		local tiers = require(Shared.Config).Training.Free.Tiers
		local before, gap = 0, 0
		for _, at in tiers do
			expect.equal(at - before >= gap, true)
			before, gap = at, at - before
		end
		expect.equal(#require(Shared.Texts).Training.Gear, #tiers + 1)
	end)

	t.test("prochain palier, puis plus rien", function()
		expect.equal(Reps.nextAt(0), 10)
		expect.equal(Reps.nextAt(10), 25)
		expect.equal(Reps.nextAt(296000), nil)
	end)

	t.test("en direct : une répétition toutes les 2 s, jamais moins que le total", function()
		expect.equal(Reps.live(100, 10, 15), 102)
		expect.equal(Reps.live(100, 10, 10), 100)
		expect.equal(Reps.live(100, 10, 9), 100) -- heure du client un peu en retard
	end)

	t.test("parfaits d'affilée : 3, 4, 5… jusqu'à 8 ; un clic raté remet à 3", function()
		local run = { energy = 0, furyUntil = 1000, streak = 0 } -- en furie : la jauge attend, on ne voit que la série
		for _, reps in { 3, 4, 5, 6, 7, 8, 8 } do
			expect.equal(Reps.hit(run, 1, true), reps)
		end
		expect.equal(Reps.hit(run, 1, false), 3)
		expect.equal(Reps.hit(run, 1, true), 3)
	end)

	t.test("pub : 15 % de l'haltère en cours, rien au dernier", function()
		expect.equal(Reps.adBonus(0), 2) -- 1,5 arrondi au-dessus
		expect.equal(Reps.adBonus(100), 6) -- de 100 à 140
		expect.equal(Reps.adBonus(279999), 2475) -- de 279 500 à 296 000
		expect.equal(Reps.adBonus(296000), 0)
	end)

	t.test("orbes : le 5e lance la furie, la jauge attend la fin, puis repart de zéro", function()
		local run = { energy = 0, furyUntil = 0, streak = 0 }
		for i = 1, 4 do
			expect.equal(Reps.hit(run, i, false), 3)
		end
		expect.equal(run.energy, 4)
		expect.equal(Reps.hit(run, 10, false), 8) -- 3, plus les 5 répétitions de 10 s à double vitesse
		expect.equal(run.furyUntil, 20)
		expect.equal(Reps.hit(run, 15, false), 3)
		expect.equal(run.energy, 0)
		expect.equal(Reps.hit(run, 20, false), 3)
		expect.equal(run.energy, 1)
	end)
end
