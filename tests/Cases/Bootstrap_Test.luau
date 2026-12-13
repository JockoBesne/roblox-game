-- Tests de ReplicatedStorage.Shared.Bootstrap : ordre des deux phases et cas limites.
return function(t)
	local Bootstrap = require(game:GetService("ReplicatedStorage").Shared.Bootstrap)
	local expect = t.expect

	-- Module factice qui note ses appels dans un journal commun.
	local function makeModule(name, log)
		return {
			init = function()
				table.insert(log, name .. ".init")
			end,
			start = function()
				table.insert(log, name .. ".start")
			end,
		}
	end

	local function runNow(fn)
		fn()
	end

	-- Tous les init() passent avant le premier start().
	t.test("appelle tous les init avant tout start", function()
		local log = {}
		Bootstrap.start({ makeModule("A", log), makeModule("B", log) }, runNow)
		expect.deepEqual(log, { "A.init", "B.init", "A.start", "B.start" })
	end)

	-- Un module sans init ni start est accepté.
	t.test("accepte un module sans init ni start", function()
		local log = {}
		Bootstrap.start({ {}, makeModule("A", log) }, runNow)
		expect.deepEqual(log, { "A.init", "A.start" })
	end)

	-- Un module écrit avec « : » (function M:init()) reçoit bien self.
	t.test("passe le module en self à init et start", function()
		local M = { calls = 0 }
		function M:init()
			self.calls += 1
		end
		function M:start()
			self.calls += 1
		end
		Bootstrap.start({ M }, runNow)
		expect.equal(M.calls, 2)
	end)

	-- Un module réservé à une autre place n'est pas démarré ; sans champ Place, il démarre partout.
	t.test("place : ne démarre que les modules de cette place", function()
		local log = {}
		local match = makeModule("Match", log)
		match.Place = "Match"
		local hub = makeModule("Hub", log)
		hub.Place = "Hub"
		Bootstrap.start({ match, hub, makeModule("Partout", log) }, runNow, "Hub")
		expect.deepEqual(log, { "Hub.init", "Partout.init", "Hub.start", "Partout.start" })
	end)

	-- Un dossier absent (ex. pas encore de Systems/) ne démarre rien et ne plante pas.
	t.test("dossier absent : rien à démarrer", function()
		expect.deepEqual(Bootstrap.run(nil), {})
	end)

	-- Une erreur dans un init() remonte (le jeu ne démarre pas à moitié en silence).
	t.test("une erreur dans init remonte", function()
		expect.throws(function()
			Bootstrap.start({
				{
					init = function()
						error("boom")
					end,
				},
			}, runNow)
		end)
	end)
end
