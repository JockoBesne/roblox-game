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

	t.test("tirage : une commune 2 fois au plus, une rare 1 fois", function()
		local rng = Random.new(2)
		local seenOnce = false
		for _ = 1, 100 do
			local cards = BonusRules.draw({ LightFeet = 2, BubbleShield = 1, ExtraLife = 1 }, 3, 3, rng)
			expect.equal(table.find(cards, "LightFeet"), nil)
			expect.equal(table.find(cards, "BubbleShield"), nil)
			expect.equal(table.find(cards, "ExtraLife"), nil)
			seenOnce = seenOnce or table.find(BonusRules.draw({ FastDash = 1 }, 3, 3, rng), "FastDash") ~= nil
		end
		expect.truthy(seenOnce) -- une commune prise une fois peut revenir
	end)

	t.test("nouvelles cartes (#65) : elles sortent, et leur maximum est respecté", function()
		local function eligible(id, owned, wave)
			return BonusRules.eligible(BonusData.byId[id], owned, 3, wave or 1)
		end
		for _, id in { "LongDash", "Spring", "DoubleDash", "Recovery" } do
			expect.truthy(eligible(id, {}))
		end
		expect.truthy(eligible("LongDash", { LongDash = 2 })) -- 3 fois au plus
		expect.falsy(eligible("LongDash", { LongDash = 3 }))
		expect.falsy(eligible("Spring", { Spring = 3 }))
		expect.falsy(eligible("DoubleDash", { DoubleDash = 1 }))
		expect.falsy(eligible("EternalShield", {}, 7)) -- légendaire : pas avant la vague 8
		expect.truthy(eligible("EternalShield", {}, 8))
	end)

	t.test("tirage : pas de Vie en plus à 5 cœurs", function()
		local rng = Random.new(3)
		for _ = 1, 50 do
			expect.equal(table.find(BonusRules.draw({}, 5, 3, rng), "ExtraLife"), nil)
		end
	end)

	t.test("tirage : moins de cartes quand il reste moins de bonus possibles", function()
		local all = {
			LightFeet = 2,
			FastDash = 2,
			PiggyBank = 2,
			Reflexes = 2,
			LongBreath = 2,
			Grazer = 2,
			Lynx = 1,
			Ghost = 1,
			LongDash = 3,
			Spring = 3,
			DoubleDash = 1,
			Recovery = 1,
		}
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
		-- 60 contre 28 + 10 (pas de légendaire sans vague) : environ 61 % de communes
		expect.truthy(common > 250 and common < 370)
		expect.truthy(rare > 110)
	end)

	t.test("légendaires : jamais avant la vague 8", function()
		local rng = Random.new(6)
		for _ = 1, 200 do
			for _, id in BonusRules.draw({}, 3, 3, rng, 7) do
				expect.truthy(BonusData.byId[id].rarity ~= "Legendary")
			end
		end
	end)

	t.test("légendaires : possibles dès la vague 8", function()
		local rng = Random.new(7)
		local seen = false
		for _ = 1, 300 do
			for _, id in BonusRules.draw({}, 3, 3, rng, 8) do
				seen = seen or BonusData.byId[id].rarity == "Legendary"
			end
		end
		expect.truthy(seen)
	end)

	t.test("joker : avec un joker en main, une autre carte joker reste proposée, pas la même", function()
		local rng = Random.new(8)
		local other = false
		for _ = 1, 400 do
			for _, id in BonusRules.draw({ Phoenix = 1 }, 3, 3, rng, 12) do
				expect.truthy(id ~= "Phoenix")
				other = other or id == "ArenaKing" or id == "Ghost"
			end
		end
		expect.truthy(other)
	end)

	t.test("joker : seules les épiques et légendaires sont des jokers, une fois par manche", function()
		for _, bonus in BonusData.list do
			expect.equal(BonusData.isJoker(bonus), bonus.rarity == "Epic" or bonus.rarity == "Legendary")
			if BonusData.isJoker(bonus) then
				expect.equal(bonus.max, 1) -- remplacée, elle ne doit pas revenir
			end
		end
	end)

	t.test("joker : une nouvelle carte joker remplace l'ancienne", function()
		expect.equal(BonusRules.replacedJoker("Phoenix", "Ghost"), "Phoenix")
		expect.equal(BonusRules.replacedJoker("Ghost", "ArenaKing"), "Ghost")
		expect.equal(BonusRules.replacedJoker("", "Ghost"), nil) -- emplacement vide : rien à remplacer
		expect.equal(BonusRules.replacedJoker("Phoenix", "Phoenix"), nil)
		expect.equal(BonusRules.replacedJoker("Phoenix", "LightFeet"), nil) -- une commune ne touche pas au joker
		expect.equal(BonusRules.replacedJoker("Phoenix", "ExtraLife"), nil)
	end)

	t.test("choix : seulement une carte de l'offre", function()
		local offer = { "LightFeet", "ExtraLife", "PiggyBank" }
		expect.truthy(BonusRules.isValidChoice(offer, "ExtraLife"))
		expect.falsy(BonusRules.isValidChoice(offer, "BubbleShield"))
		expect.falsy(BonusRules.isValidChoice(nil, "ExtraLife"))
	end)
end
