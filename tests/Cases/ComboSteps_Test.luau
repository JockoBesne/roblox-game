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

	t.test("un titre tous les 50, de x50 à x500", function()
		for combo = 50, 500, 50 do
			expect.equal(typeof(Texts.ComboStreaks[combo]), "string")
		end
	end)
end
