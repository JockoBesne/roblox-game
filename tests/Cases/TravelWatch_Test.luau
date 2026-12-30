-- Tests de Server.TravelWatch : délai de garde des départs (server/Travel).
return function(t)
	local TravelWatch = require(game:GetService("ServerScriptService").Server.TravelWatch)
	local expect = t.expect

	local function new()
		local stuck = {}
		return TravelWatch.new(0.1, function(who)
			table.insert(stuck, who)
		end), stuck
	end

	t.test("ni départ ni échec : signalé une fois le délai passé, pas avant", function()
		local watch, stuck = new()
		watch.start("A")
		expect.deepEqual(stuck, {})
		task.wait(0.2)
		expect.deepEqual(stuck, { "A" })
	end)

	t.test("échec annoncé : compté une seule fois, le délai ne le signale plus", function()
		local watch, stuck = new()
		watch.start("A")
		expect.truthy(watch.finish("A"))
		expect.falsy(watch.finish("A"))
		expect.equal(watch.current("A"), nil)
		task.wait(0.2)
		expect.deepEqual(stuck, {})
	end)

	t.test("nouvel essai : garde le délai du départ en cours", function()
		local watch, stuck = new()
		local first = watch.start("A")
		task.wait(0.06)
		expect.truthy(watch.start("A") == first)
		task.wait(0.07)
		expect.deepEqual(stuck, { "A" })
	end)

	t.test("départ suivant : autre jeton, et l'ancien délai ne le coupe pas", function()
		local watch, stuck = new()
		local first = watch.start("A")
		task.wait(0.06)
		watch.finish("A")
		expect.falsy(watch.start("A") == first)
		task.wait(0.06)
		expect.deepEqual(stuck, {})
		task.wait(0.1)
		expect.deepEqual(stuck, { "A" })
	end)
end
