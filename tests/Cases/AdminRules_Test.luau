-- Tests du menu admin : qui y a droit (Server.Testers), forme des demandes (Server.AdminRules), étape passée.
return function(t)
	local Server = game:GetService("ServerScriptService").Server
	local AdminRules = require(Server.AdminRules)
	local RoundRules = require(Server.Systems.Round.RoundRules)
	local Testers = require(Server.Testers)
	local expect = t.expect

	t.test("admin : trois comptes, pas un de plus", function()
		local count = 0
		for _, allowed in Testers do
			expect.equal(allowed, true)
			count += 1
		end
		expect.equal(count, 3)
	end)

	t.test("demandes admin : seulement un pouvoir connu, avec sa valeur", function()
		local valid = AdminRules.valid
		expect.truthy(valid("god", true))
		expect.truthy(valid("normal", nil))
		expect.truthy(valid("size", 4))
		expect.truthy(valid("ball", "Fast"))
		expect.truthy(valid("message", "Salut à tous"))
		expect.truthy(valid("kick", -1))
		expect.equal(valid("coins", 1000), false)
		expect.equal(valid(nil), false)
		expect.equal(valid("god", 1), false)
		expect.equal(valid("god", true, 1), false)
		expect.equal(valid("normal", 1), false)
		expect.equal(valid("size", 0 / 0), false)
		expect.equal(valid("size", 5), false)
		expect.equal(valid("ball", "Nuke"), false)
		expect.equal(valid("message", ""), false)
		expect.equal(valid("message", string.rep("a", 121)), false)
		expect.equal(valid("message", "\255"), false)
		expect.equal(valid("kick", math.huge), false)
	end)

	t.test("en vie : un admin ne retient pas la Coupe des autres, mais peut jouer seul", function()
		local function player(alive, admin)
			return { alive = alive, admin = admin }
		end
		expect.equal(RoundRules.aliveCount({ player(true, false), player(true, true) }), 1)
		expect.equal(RoundRules.aliveCount({ player(false, false), player(true, true) }), 0)
		expect.equal(RoundRules.aliveCount({ player(true, true) }), 1)
		expect.equal(RoundRules.aliveCount({}), 0)
	end)

	t.test("passer l'étape : finit tout de suite, sauf avant le départ et après la fin", function()
		local function state(phase)
			return table.freeze({ phase = phase, wave = 3, endsAt = 50, won = false, arena = 1 })
		end
		expect.equal(RoundRules.skip(state("Wave"), 30).endsAt, 30)
		expect.equal(RoundRules.skip(state("Pause"), 30).endsAt, 30)
		for _, phase in { "Lobby", "End", "Free" } do
			local waiting = state(phase)
			expect.equal(RoundRules.skip(waiting, 30), waiting)
		end
	end)
end
