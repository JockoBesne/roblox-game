-- Tests de Server.Systems.Bonuses.BonusRules : tirage des cartes et validation du choix.
return function(t)
	local BonusRules = require(game:GetService("ServerScriptService").Server.Systems.Bonuses.BonusRules)
	local BonusData = require(game:GetService("ReplicatedStorage").Shared.BonusData)
	local expect = t.expect

	t.test("tirage : 3 cartes différentes, toutes existantes", function()
		local rng = Random.new(1)
		for _ = 1, 50 do
			local cards = BonusRules.draw({}, 3, 3, rng)
			expect.equal(#cards, 3)
			expect.truthy(cards[1] ~= cards[2] and cards[2] ~= cards[3] and cards[1] ~= cards[3])
			for _, id in cards do
				expect.truthy(BonusData.byId[id])
			end
		end
	end)

	t.test("tirage : un bonus au cumul maximum n'est plus proposé", function()
		local rng = Random.new(2)
		for _ = 1, 50 do
			local cards = BonusRules.draw({ LightFeet = 3 }, 3, 3, rng)
			expect.equal(table.find(cards, "LightFeet"), nil)
		end
	end)

	t.test("tirage : pas de Vie en plus à 5 cœurs", function()
		local rng = Random.new(3)
		for _ = 1, 50 do
			expect.equal(table.find(BonusRules.draw({}, 5, 3, rng), "ExtraLife"), nil)
		end
	end)

	t.test("tirage : moins de cartes quand il reste moins de bonus possibles", function()
		local all = { LightFeet = 3, FastDash = 3, PiggyBank = 3 }
		local cards = BonusRules.draw(all, 5, 3, Random.new(4))
		expect.equal(#cards, 1)
		expect.equal(cards[1], "BubbleShield")
	end)

	t.test("tirage : les communes sortent plus souvent que les rares", function()
		local rng = Random.new(5)
		local common, rare = 0, 0
		for _ = 1, 500 do
			local id = BonusRules.draw({}, 3, 1, rng)[1]
			if BonusData.byId[id].rarity == "Common" then
				common += 1
			else
				rare += 1
			end
		end
		-- 60 contre 28 : environ 68 % de communes (les raretés absentes du prototype ne comptent pas)
		expect.truthy(common > 290 and common < 390)
		expect.truthy(rare > 110)
	end)

	t.test("choix : seulement une carte de l'offre", function()
		local offer = { "LightFeet", "ExtraLife", "PiggyBank" }
		expect.truthy(BonusRules.isValidChoice(offer, "ExtraLife"))
		expect.falsy(BonusRules.isValidChoice(offer, "BubbleShield"))
		expect.falsy(BonusRules.isValidChoice(nil, "ExtraLife"))
	end)
end
