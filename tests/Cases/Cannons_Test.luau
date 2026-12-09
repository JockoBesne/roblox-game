-- Tests de Server.Systems.Cannons.spread : canons gardés, répartis régulièrement autour de l'arène.
return function(t)
	local Cannons = require(game:GetService("ServerScriptService").Server.Systems.Cannons)
	local expect = t.expect

	t.test("8 canons sur la carte, 4 gardés : un sur deux", function()
		expect.equal(table.concat(Cannons.spread(8, 4), ","), "1,3,5,7")
	end)

	t.test("8 canons, 5 ou 6 gardés : chaque canon au plus une fois", function()
		for _, keep in { 5, 6, 7 } do
			local seen = {}
			for _, index in Cannons.spread(8, keep) do
				expect.equal(seen[index], nil)
				seen[index] = true
			end
			expect.equal(#Cannons.spread(8, keep), keep)
		end
	end)

	t.test("moins de canons que demandé : on les garde tous", function()
		expect.equal(table.concat(Cannons.spread(3, 4), ","), "1,2,3")
		expect.equal(#Cannons.spread(0, 4), 0)
	end)
end
