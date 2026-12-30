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

	t.test("rang : x1, x10, x20, x50, x100, puis tous les 50 jusqu'à x500", function()
		local from = { 1, 10, 20, 50, 100, 150, 200, 250, 300, 350, 400, 450, 500 }
		for rank, combo in from do
			expect.equal(ComboSteps.rank(combo), rank)
			expect.equal(ComboSteps.rank(combo - 1), math.max(rank - 1, 1))
		end
		expect.equal(ComboSteps.rank(5000), 13)
	end)

	t.test("chaque rang a son esquive et son jingle, chaque note reste jouable", function()
		local sounds = require(Shared.Config).Sounds.Combo
		for rank = 1, 13 do
			expect.equal(typeof(sounds[`ComboHit{rank}`]), "table")
			expect.equal(typeof(sounds[`ComboStep{rank}`]), "table")
			expect.equal(ComboSteps.pitch(1, rank), 1)
			for hits = 0, 60 do
				local pitch = ComboSteps.pitch(hits, rank)
				expect.equal(pitch >= 0.8 and pitch <= 2, true)
			end
		end
	end)

	t.test("rang 1 : un demi-ton de plus à chaque fois, et il redescend après quinze", function()
		expect.equal(ComboSteps.pitch(2, 1), 2 ^ (1 / 12))
		expect.equal(ComboSteps.pitch(6, 1), 2 ^ (2 / 12)) -- deuxième série : elle part plus haut que la première
		expect.equal(ComboSteps.pitch(16, 1), 1)
	end)

	t.test("chemin vers le palier suivant", function()
		local function at(combo: number): string
			local level, missing = ComboSteps.progress(steps, combo)
			return `{level} {missing}`
		end
		expect.equal(at(1), "0.2 4")
		expect.equal(at(5), "0 5")
		expect.equal(at(30), "0.5 20")
		expect.equal(at(100), "0 50") -- au-delà du dernier : tous les 50
		expect.equal(at(175), "0.5 25")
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
