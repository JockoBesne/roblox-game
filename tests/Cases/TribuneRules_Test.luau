-- Tests de ReplicatedStorage.Shared.Util.TribuneRules : tirage, visée, zones.
return function(t)
	local ReplicatedStorage = game:GetService("ReplicatedStorage")
	local Config = require(ReplicatedStorage.Shared.Config)
	local Rules = require(ReplicatedStorage.Shared.Util.TribuneRules)
	local expect = t.expect

	t.test("tirage : 40 / 30 / 20 / 10", function()
		expect.equal(Rules.draw(0), "Slow")
		expect.equal(Rules.draw(0.399), "Slow")
		expect.equal(Rules.draw(0.401), "Ice")
		expect.equal(Rules.draw(0.701), "Frag")
		expect.equal(Rules.draw(0.901), "Fire")
		expect.equal(Rules.draw(0.999999), "Fire")
	end)

	t.test("rareté : 50 / 28 / 14 / 7 / 1, tirée à part de la balle", function()
		expect.equal(Rules.drawRarity(0), "Common")
		expect.equal(Rules.drawRarity(0.499), "Common")
		expect.equal(Rules.drawRarity(0.501), "Rare")
		expect.equal(Rules.drawRarity(0.781), "Epic")
		expect.equal(Rules.drawRarity(0.921), "Legendary")
		expect.equal(Rules.drawRarity(0.989), "Legendary")
		expect.equal(Rules.drawRarity(0.991), "Mythic")
		expect.equal(Rules.drawRarity(0.999999), "Mythic")
	end)

	t.test("la rareté donne de 2 à 6 lancers, et un tirage plus long", function()
		for i, rarity in Config.Tribune.RarityOrder do
			expect.equal(Config.Tribune.Rarities[rarity].Throws, i + 1)
			expect.equal(Rules.drawTime(rarity), Config.Tribune.DrawTime + Config.Tribune.ClimbTime * (i - 1))
		end
	end)

	t.test("visée : ramenée dans l'arène, au sol", function()
		local point = Rules.clamp(Vector3.new(500, 30, 0), Vector3.new(0, 1, 0), 50)
		expect.equal(point, Vector3.new(48, 1, 0))
		expect.equal(Rules.clamp(Vector3.new(3, 9, 4), Vector3.zero, 50), Vector3.new(3, 0, 4))
	end)

	t.test("zones : 3 au plus, 10 studs libres entre deux", function()
		local apart = 2 * Config.Tribune.ZoneRadius + Config.Tribune.ZoneGap
		expect.equal(Rules.canPlace({ Vector3.zero }, Vector3.new(apart - 0.1, 0, 0)), false)
		expect.equal(Rules.canPlace({ Vector3.zero }, Vector3.new(apart, 0, 0)), true)
		local three = { Vector3.zero, Vector3.new(100, 0, 0), Vector3.new(200, 0, 0) }
		expect.equal(Rules.canPlace(three, Vector3.new(400, 0, 0)), false)
	end)

	t.test("courbe : part du lanceur et arrive au point", function()
		local from, to = Vector3.new(0, 10, 0), Vector3.new(20, 0, 0)
		expect.equal(Rules.arc(from, to, 0), from)
		expect.equal(Rules.arc(from, to, 1), to)
	end)
end
