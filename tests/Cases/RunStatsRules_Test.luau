-- Tests de Server.Systems.RunStats.RunStatsRules : compteurs du récap, esquives et meilleur combo, lecture sûre.
return function(t)
	local RunStatsRules = require(game:GetService("ServerScriptService").Server.Systems.RunStats.RunStatsRules)
	local expect = t.expect

	t.test("départ : tout à zéro, chaque copie indépendante", function()
		local a, b = RunStatsRules.empty(), RunStatsRules.empty()
		a.Dashes = 4
		expect.deepEqual(b, {
			Time = 0,
			BestCombo = 0,
			Grazes = 0,
			Figures = 0,
			Dashes = 0,
			Jumps = 0,
			Hits = 0,
			Cards = 0,
		})
	end)

	t.test("esquives : chacune compte, le meilleur combo est gardé même après une touche", function()
		local counts = RunStatsRules.empty()
		RunStatsRules.graze(counts, 1)
		RunStatsRules.graze(counts, 3) -- figure : le combo saute de 2
		RunStatsRules.graze(counts, 1) -- touché entre-temps : le combo est reparti de zéro
		expect.equal(counts.Grazes, 3)
		expect.equal(counts.BestCombo, 3)
		RunStatsRules.graze(counts, 0 / 0)
		expect.equal(counts.BestCombo, 3)
	end)

	t.test("lecture : valeurs absurdes à 0, décimales arrondies, clés inconnues jetées", function()
		local counts = RunStatsRules.clean({
			Time = 125.7,
			BestCombo = -3,
			Grazes = 0 / 0,
			Figures = math.huge,
			Dashes = "12",
			Jumps = 40,
			Pirate = 5,
		})
		expect.equal(counts.Time, 125)
		expect.equal(counts.BestCombo, 0)
		expect.equal(counts.Grazes, 0)
		expect.equal(counts.Figures, 0)
		expect.equal(counts.Dashes, 0)
		expect.equal(counts.Jumps, 40)
		expect.equal(counts.Hits, 0)
		expect.equal((counts :: any).Pirate, nil)
	end)

	t.test("carrière : les Coupes s'additionnent, le meilleur combo reste un record", function()
		local totals = RunStatsRules.empty()
		local cup = RunStatsRules.empty()
		cup.Dashes, cup.Time, cup.BestCombo = 12, 90, 40
		RunStatsRules.addTo(totals, cup)
		cup.BestCombo = 15
		RunStatsRules.addTo(totals, cup)
		expect.equal(totals.Dashes, 24)
		expect.equal(totals.Time, 180)
		expect.equal(totals.BestCombo, 40)
	end)

	t.test("lecture : rien ou pas une table = tout à zéro", function()
		expect.deepEqual(RunStatsRules.clean(nil), RunStatsRules.empty())
		expect.deepEqual(RunStatsRules.clean("x"), RunStatsRules.empty())
	end)
end
