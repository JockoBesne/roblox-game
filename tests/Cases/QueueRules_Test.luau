-- Tests de Server.Systems.Queue.QueueRules : compte à rebours de la file du hub et départ du groupe.
return function(t)
	local QueueRules = require(game:GetService("ServerScriptService").Server.Systems.Queue.QueueRules)
	local Config = require(game:GetService("ReplicatedStorage").Shared.Config)
	local expect = t.expect
	local q = Config.Queue

	t.test("le premier arrivé lance le compte à rebours, les suivants ne le relancent pas", function()
		local s = QueueRules.new()
		expect.truthy(QueueRules.join(s, "a", 100))
		expect.equal(s.endsAt, 100 + q.Duration)
		expect.truthy(QueueRules.join(s, "b", 105))
		expect.equal(s.endsAt, 100 + q.Duration)
		expect.falsy(QueueRules.join(s, "a", 106)) -- déjà dans la file
		expect.equal(#s.members, 2)
	end)

	t.test("départ à la fin du compte à rebours, pas avant", function()
		local s = QueueRules.new()
		QueueRules.join(s, "a", 0)
		expect.falsy(QueueRules.due(s, q.Duration - 0.1))
		expect.truthy(QueueRules.due(s, q.Duration))
		expect.deepEqual(QueueRules.take(s), { "a" })
		expect.equal(#s.members, 0)
		expect.equal(s.endsAt, nil)
	end)

	t.test("file pleine : départ tout de suite, personne de plus", function()
		local s = QueueRules.new()
		for i = 1, q.MaxPlayers do
			QueueRules.join(s, i, 0)
		end
		expect.truthy(QueueRules.due(s, 1))
		expect.falsy(QueueRules.join(s, "en trop", 1))
	end)

	t.test("tout le monde quitte : plus de compte à rebours ; le suivant en relance un neuf", function()
		local s = QueueRules.new()
		QueueRules.join(s, "a", 0)
		expect.truthy(QueueRules.leave(s, "a"))
		expect.falsy(QueueRules.leave(s, "a"))
		expect.equal(s.endsAt, nil)
		expect.falsy(QueueRules.due(s, 1000))
		QueueRules.join(s, "b", 50)
		expect.equal(s.endsAt, 50 + q.Duration)
	end)
end
