-- Tests de Server.Systems.LiveEvent : lecture de l'évènement réglé sur le Creator Hub.
return function(t)
	local LiveEvent = require(game:GetService("ServerScriptService").Server.Systems.LiveEvent)
	local expect = t.expect
	local START, STOP = "2027-01-09T18:00:00Z", "2027-01-09T19:30:00Z"

	t.test("évènement complet : nom et dates en heure Unix", function()
		local event, problem = LiveEvent.parse("ADMIN ABUSE", START, STOP)
		expect.deepEqual(event, { name = "ADMIN ABUSE", start = 1799517600, stop = 1799523000 })
		expect.equal(problem, nil)
	end)

	t.test("heure de Paris (+01:00) : la même que l'heure UTC", function()
		local event = LiveEvent.parse("A", "2027-01-09T19:00:00+01:00", STOP)
		expect.equal(event.start, 1799517600)
	end)

	t.test("pas de nom : pas d'évènement, et rien à signaler", function()
		for _, name in { "", "  ", false } do
			local event, problem = LiveEvent.parse(name or nil, START, STOP)
			expect.equal(event, nil)
			expect.equal(problem, nil)
		end
	end)

	t.test("réglage faux : pas d'évènement, et le problème est dit", function()
		local cases: { { any } } = {
			{ 12, START, STOP },
			{ string.rep("A", 41), START, STOP },
			{ "\255", START, STOP },
			{ "A", nil, STOP },
			{ "A", "demain", STOP },
			{ "A", 1799517600, STOP },
			{ "A", STOP, START },
			{ "A", START, START },
		}
		for _, case in cases do
			local event, problem = LiveEvent.parse(case[1], case[2], case[3])
			expect.equal(event, nil)
			expect.truthy(problem)
		end
	end)
end
