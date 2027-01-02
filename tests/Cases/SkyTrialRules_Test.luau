-- Tests de Systems.SkyTrial.SkyTrialRules : le coffre du sommet ne s'ouvre qu'après la montée.
return function(t)
	local Systems = game:GetService("ServerScriptService").Server.Systems
	local Rules = require(Systems.SkyTrial.SkyTrialRules)
	local expect = t.expect

	t.test("montée normale : ouvert au sommet, pas avant 40 s", function()
		local climb = Rules.new()
		for order = 1, 37 do
			Rules.reach(climb, order, 100 + order)
		end
		expect.equal(Rules.canOpen(climb, 37, 140), false)
		expect.equal(Rules.canOpen(climb, 37, 141), true)
	end)

	t.test("téléporté au sommet : refusé, même en attendant", function()
		local climb = Rules.new()
		Rules.reach(climb, 37, 0)
		expect.equal(climb.step, 0)
		expect.equal(Rules.canOpen(climb, 37, 1000), false)
		Rules.reach(climb, 1, 0)
		Rules.reach(climb, 37, 1)
		expect.equal(climb.step, 1)
	end)

	t.test("une chute n'efface rien, un appui manqué est accepté", function()
		local climb = Rules.new()
		Rules.reach(climb, 3, 0)
		Rules.reach(climb, 6, 1)
		Rules.reach(climb, 1, 2)
		expect.equal(climb.step, 6)
		expect.equal(climb.since, 0)
		Rules.reach(climb, 10, 3)
		expect.equal(climb.step, 6)
	end)

	t.test("carte sans étapes : jamais ouvert", function()
		expect.equal(Rules.canOpen({ step = 0, since = 0 }, 0, 1000), false)
	end)

	t.test("boîte élargie de 4 studs sur les côtés et 8 en haut", function()
		local box, size = CFrame.new(0, 100, 0), Vector3.new(10, 2, 10)
		expect.equal(Rules.inside(box, size, Vector3.new(8.9, 104, 0)), true)
		expect.equal(Rules.inside(box, size, Vector3.new(9.1, 104, 0)), false)
		expect.equal(Rules.inside(box, size, Vector3.new(0, 109.1, 0)), false)
		expect.equal(Rules.inside(box, size, Vector3.new(0, 98, 0)), false)
	end)
end
