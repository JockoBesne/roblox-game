-- Tests de Shared.Util.Reps : paliers du matériel et compte en direct de l'arène libre.
return function(t)
	local Reps = require(game:GetService("ReplicatedStorage").Shared.Util.Reps)
	local expect = t.expect

	t.test("palier : franchi pile, le dernier à 15 000", function()
		for _, case in
			{ { 0, 0 }, { 99, 0 }, { 100, 1 }, { 499, 1 }, { 500, 2 }, { 14999, 4 }, { 15000, 5 }, { 99999, 5 } }
		do
			expect.equal(Reps.tier(case[1]), case[2])
		end
	end)

	t.test("prochain palier, puis plus rien", function()
		expect.equal(Reps.nextAt(0), 100)
		expect.equal(Reps.nextAt(100), 500)
		expect.equal(Reps.nextAt(15000), nil)
	end)

	t.test("en direct : une répétition toutes les 2 s, jamais moins que le total", function()
		expect.equal(Reps.live(100, 10, 15), 102)
		expect.equal(Reps.live(100, 10, 10), 100)
		expect.equal(Reps.live(100, 10, 9), 100) -- heure du client un peu en retard
	end)
end
