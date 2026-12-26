-- Tests de Server.TrainingTicket.parse : ce qu'un serveur de partie lit de son mode.
return function(t)
	local TrainingTicket = require(game:GetService("ServerScriptService").Server.TrainingTicket)
	local expect = t.expect

	local function parsed(value: any, arena: number?, free: boolean)
		local a, f = TrainingTicket.parse(value)
		expect.equal(a, arena)
		expect.equal(f, free)
	end

	t.test("ticket : arène et mode", function()
		parsed({ arena = 1, free = true }, 1, true)
		parsed({ arena = 5, free = false }, 5, false)
		parsed({ arena = 2 }, 2, false)
	end)

	t.test("ancien ticket (un nombre) : vagues infinies", function()
		parsed(3, 3, false)
	end)

	t.test("rien ou abîmé : une Coupe normale", function()
		parsed(nil, nil, false)
		parsed("1", nil, false)
		parsed({ free = true }, nil, false)
		parsed({ arena = 9, free = true }, nil, false)
		parsed({ arena = 1.5, free = true }, nil, false)
	end)
end
