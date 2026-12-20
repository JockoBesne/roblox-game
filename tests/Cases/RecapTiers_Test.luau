-- Tests de ReplicatedStorage.Shared.Util.RecapTiers : palier d'une ligne du récap.
return function(t)
	local RecapTiers = require(game:GetService("ReplicatedStorage").Shared.Util.RecapTiers)
	local expect = t.expect
	local tiers = { 5, 10, 15, 20, 25 }

	t.test("sous le premier palier : aucun", function()
		expect.equal(RecapTiers.of(tiers, 4), 0)
	end)

	t.test("palier atteint pile et entre deux paliers", function()
		expect.equal(RecapTiers.of(tiers, 5), 1)
		expect.equal(RecapTiers.of(tiers, 14), 2)
		expect.equal(RecapTiers.of(tiers, 25), 5)
		expect.equal(RecapTiers.of(tiers, 999), 5)
	end)

	t.test("moins c'est mieux : au plus le palier", function()
		local hits = { 6, 4, 2, 1, 0 }
		expect.equal(RecapTiers.of(hits, 7, true), 0)
		expect.equal(RecapTiers.of(hits, 6, true), 1)
		expect.equal(RecapTiers.of(hits, 3, true), 2)
		expect.equal(RecapTiers.of(hits, 0, true), 5)
	end)

	t.test("pas de paliers : aucun", function()
		expect.equal(RecapTiers.of(nil, 100), 0)
	end)
end
