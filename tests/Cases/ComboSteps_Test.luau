-- Tests de ReplicatedStorage.Shared.Util.ComboSteps : paliers de combo franchis, et un titre tous les 50.
return function(t)
	local Shared = game:GetService("ReplicatedStorage").Shared
	local ComboSteps = require(Shared.Util.ComboSteps)
	local Texts = require(Shared.Texts)
	local expect = t.expect
	local steps = { 5, 10, 50, 100 }

	t.test("aucun palier franchi", function()
		expect.equal(ComboSteps.crossed(steps, 0, 4), 0)
		expect.equal(ComboSteps.crossed(steps, 10, 49), 0)
		expect.equal(ComboSteps.crossed(steps, 50, 50), 0)
	end)

	t.test("palier atteint pile, ou sauté : le plus haut", function()
		expect.equal(ComboSteps.crossed(steps, 49, 50), 50)
		expect.equal(ComboSteps.crossed(steps, 48, 51), 50)
		expect.equal(ComboSteps.crossed(steps, 4, 10), 10)
	end)

	t.test("au-delà du dernier palier : tous les 50", function()
		expect.equal(ComboSteps.crossed(steps, 100, 149), 0)
		expect.equal(ComboSteps.crossed(steps, 149, 151), 150)
		expect.equal(ComboSteps.crossed(steps, 150, 199), 0)
		expect.equal(ComboSteps.crossed(steps, 99, 100), 100)
	end)

	t.test("paliers des textes : dans l'ordre", function()
		expect.equal(table.concat(ComboSteps.sorted({ [50] = "c", [5] = "a", [10] = "b" }), " "), "5 10 50")
	end)

	t.test("son de l'esquive : un demi-ton de plus à chaque fois, et il redescend après quinze", function()
		expect.equal(ComboSteps.pitch(1), 1)
		expect.equal(ComboSteps.pitch(2), 2 ^ (1 / 12))
		expect.equal(ComboSteps.pitch(6), 2 ^ (2 / 12)) -- deuxième série : elle part plus haut que la première
		expect.equal(ComboSteps.pitch(16), 1)
		for hits = 0, 200 do
			local pitch = ComboSteps.pitch(hits)
			expect.equal(pitch >= 1 and pitch <= 2 ^ (8 / 12), true)
		end
	end)

	t.test("coup et jingle de plus en plus forts", function()
		expect.equal(ComboSteps.force(1), 1)
		expect.equal(ComboSteps.force(10), 2)
		expect.equal(ComboSteps.force(500), 3)
		expect.equal(ComboSteps.jingle(5), 1)
		expect.equal(ComboSteps.jingle(35), 3)
		expect.equal(ComboSteps.jingle(75), 4)
		expect.equal(ComboSteps.jingle(1000), 5)
	end)

	t.test("le total défile sans jamais reculer et finit juste", function()
		for _, total in { 10, 27, 500 } do
			local last = 0
			for step = 1, 9 do
				local value = ComboSteps.count(total, step, 9)
				expect.equal(value >= last and value >= 1, true)
				last = value
			end
			expect.equal(last, total)
		end
	end)

	t.test("un titre tous les 50, de x50 à x500", function()
		for combo = 50, 500, 50 do
			expect.equal(typeof(Texts.ComboStreaks[combo]), "string")
		end
	end)
end
