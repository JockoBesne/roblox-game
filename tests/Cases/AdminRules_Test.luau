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
		expect.truthy(valid("mode", true))
		expect.equal(valid("mode", nil), false)
		expect.truthy(valid("size", 4))
		expect.truthy(valid("ball", "Fast"))
		expect.truthy(valid("message", "Salut à tous"))
		expect.truthy(valid("kick", -1))
		expect.truthy(valid("coins", 10000))
		for _, amount in { 10001, 0, -5, 1.5, 0 / 0, math.huge, "100" } do
			expect.equal(valid("coins", amount), false)
		end
		expect.truthy(valid("level", 150))
		for _, level in { 0, 501, 1.5, 0 / 0, "150" } do
			expect.equal(valid("level", level), false)
		end
		expect.truthy(valid("jump", 25))
		expect.equal(valid("jump", 26), false)
		expect.truthy(valid("card", "Phoenix"))
		expect.equal(valid("card", "Nuke"), false)
		expect.truthy(valid("tutorial", 0))
		expect.equal(valid("tutorial", 3), false)
		expect.equal(valid("nuke", nil), false)
		expect.equal(valid(nil), false)
		expect.equal(valid("god", 1), false)
		expect.equal(valid("god", true, 1), false)
		expect.equal(valid("size", 0 / 0), false)
		expect.equal(valid("size", 5), false)
		expect.equal(valid("ball", "Nuke"), false)
		expect.equal(valid("message", ""), false)
		expect.equal(valid("message", string.rep("a", 121)), false)
		expect.equal(valid("message", "\255"), false)
		expect.equal(valid("kick", math.huge), false)
	end)

	t.test("mode admin : refusé aux joueurs, et aucun pouvoir en mode joueur", function()
		local allowed = AdminRules.allowed
		for name, action in AdminRules.actions do
			local inMatch = not action.hub
			for _, admin in { true, false } do
				expect.equal(allowed(name, false, admin, inMatch), false) -- pas un compte de l'équipe : jamais rien
			end
			expect.equal(allowed(name, true, false, inMatch), name == "mode") -- mode joueur : seulement en changer
			expect.equal(allowed(name, true, true, inMatch), true)
		end
		expect.truthy(allowed("mode", true, false, false)) -- au hub aussi
		expect.equal(allowed("rain", true, true, false), false) -- partie seulement
		expect.equal(allowed("daily", true, true, true), false) -- hub seulement
		expect.equal(allowed("nuke", true, true, true), false)
	end)

	t.test("partie annulée par le mode admin, comptée en mode joueur", function()
		local cancelled = AdminRules.cancelled
		expect.equal(cancelled(false, false, true), false) -- joueur du début à la fin : tout compte
		expect.equal(cancelled(false, true, true), true) -- passé admin en pleine partie
		expect.equal(cancelled(true, false, true), true) -- redevenu joueur : celle-ci reste annulée
		expect.equal(cancelled(true, false, false), false) -- la suivante compte
		expect.equal(cancelled(false, true, false), true) -- admin avant le départ : la partie à venir est annulée
	end)

	t.test("mode joueur au départ, gardé dans la sauvegarde", function()
		expect.equal(require(Server.Systems.PlayerData.PlayerDataRules).template().AdminMode, false)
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

	t.test("aller à une vague : sur place dans la même arène, sinon par le trou noir", function()
		local function state(phase, training)
			return table.freeze({ phase = phase, wave = 3, endsAt = 50, won = false, arena = 1, training = training })
		end
		local same = RoundRules.jump(state("Wave"), 30, 5)
		expect.equal(same.phase, "Intro")
		expect.equal(same.wave, 5)
		-- Le trou noir puis la découverte mènent à l'arène 5, vague 21.
		local hole = RoundRules.jump(state("Wave"), 30, 21)
		expect.equal(hole.phase, "Transition")
		local counts = { players = 1, loaded = 1, alive = 1 }
		local reveal = RoundRules.step(hole, hole.endsAt, counts)
		expect.equal(reveal.arena, 5)
		local intro = RoundRules.step(reveal, reveal.endsAt, counts)
		expect.equal(intro.wave, 21)
		for _, kept in { state("Lobby"), state("End"), state("Transition"), state("Wave", true) } do
			expect.equal(RoundRules.jump(kept, 30, 21), kept)
		end
		local far = table.freeze({ phase = "Wave", wave = 12, endsAt = 50, won = false, arena = 3 })
		expect.equal(RoundRules.jump(far, 30, 2), far)
	end)
end
