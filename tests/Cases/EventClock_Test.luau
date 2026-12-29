-- Tests de Shared.Util.EventClock : quand le panneau du hub montre l'évènement, et son compte à rebours.
return function(t)
	local EventClock = require(game:GetService("ReplicatedStorage").Shared.Util.EventClock)
	local expect = t.expect

	local START, STOP = 1000000, 1003600

	local function state(name: any, start: any, stop: any, now: number)
		return { EventClock.state(name, start, stop, now) }
	end

	t.test("avant : à venir, avec les secondes restantes", function()
		expect.deepEqual(state("ADMIN ABUSE", START, STOP, START - 90), { "Soon", 90 })
	end)

	t.test("en direct du début (compris) à la fin (non comprise)", function()
		expect.deepEqual(state("ADMIN ABUSE", START, STOP, START), { "Live", 0 })
		expect.deepEqual(state("ADMIN ABUSE", START, STOP, STOP - 1), { "Live", 0 })
		expect.deepEqual(state("ADMIN ABUSE", START, STOP, STOP), { "None", 0 })
	end)

	t.test("pas d'évènement : nom vide, heures à 0, ou attributs pas encore arrivés", function()
		expect.deepEqual(state("", START, STOP, START), { "None", 0 })
		expect.deepEqual(state("ADMIN ABUSE", 0, 0, START), { "None", 0 })
		expect.deepEqual(state(nil, nil, nil, START), { "None", 0 })
		expect.deepEqual(state("ADMIN ABUSE", nil, STOP, START), { "None", 0 })
	end)

	t.test("compte à rebours : jours, heures, minutes", function()
		expect.deepEqual({ EventClock.split(2 * 3600 + 15 * 60) }, { 0, 2, 15 })
		expect.deepEqual({ EventClock.split(2 * 86400 + 5 * 3600) }, { 2, 5, 0 })
		expect.deepEqual({ EventClock.split(86400) }, { 1, 0, 0 })
	end)

	t.test("minute entamée = minute comptée, jusqu'au bout", function()
		expect.deepEqual({ EventClock.split(1) }, { 0, 0, 1 })
		expect.deepEqual({ EventClock.split(60) }, { 0, 0, 1 })
		expect.deepEqual({ EventClock.split(3599.5) }, { 0, 1, 0 })
	end)
end
