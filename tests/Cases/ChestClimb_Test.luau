-- Tests de ReplicatedStorage.Shared.Util.ChestClimb : la lumière du coffre finit toujours au rang de l'objet.
return function(t)
	local ChestClimb = require(game:GetService("ReplicatedStorage").Shared.Util.ChestClimb)
	local expect = t.expect

	t.test("part du commun, monte d'un rang au plus, finit au rang de l'objet", function()
		local rng = Random.new(172)
		local rolls = {
			function()
				return 0
			end,
			function()
				return 0.999999
			end,
			function()
				return rng:NextNumber()
			end,
		}
		for rank = 1, ChestClimb.TAPS do
			for try = 1, 300 do
				local levels = ChestClimb.levels(rank, rolls[math.min(try, 3)])
				expect.equal(#levels, ChestClimb.TAPS)
				expect.equal(levels[1], 1)
				expect.equal(levels[ChestClimb.TAPS], rank)
				for tap = 2, ChestClimb.TAPS do
					local step = levels[tap] - levels[tap - 1]
					expect.equal(step == 0 or step == 1, true)
				end
			end
		end
	end)
end
