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
			Clover = 2,
			StyleMagnet = 2,
			Momentum = 2,
			Flawless = 2,
			Shockwave = 1,
			SafetyNet = 1,
			Adrenaline = 1,
			Artist = 1,
			AuraBubble = 1,
			Pact = 1,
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

	t.test("joker : case libre d'abord, sinon celle choisie, sinon rien", function()
		expect.equal(BonusRules.jokerSlot({ "", "" }, 0), 1)
		expect.equal(BonusRules.jokerSlot({ "Ghost", "" }, 1), 2) -- une case libre : rien n'est remplacé
		expect.equal(BonusRules.jokerSlot({ "", "Ghost" }, 2), 1)
		expect.equal(BonusRules.jokerSlot({ "Ghost", "Phoenix" }, 2), 2)
		expect.equal(BonusRules.jokerSlot({ "Ghost", "Phoenix" }, 0), nil)
		expect.equal(BonusRules.jokerSlot({ "Ghost", "Phoenix" }, 3), nil)
	end)

	t.test("joker : un Phénix consommé libère sa case", function()
		local player = Instance.new("Folder")
		player:SetAttribute("Joker", "Phoenix")
		player:SetAttribute("Joker2", "Ghost")
		player:SetAttribute("Ghost", true)
		player:SetAttribute("Phoenix", false)
		local held = BonusData.heldJokers(player)
		expect.equal(held[1], "")
		expect.equal(held[2], "Ghost")
		player:Destroy()
	end)

	t.test("Pacte du vampire : jamais proposé au dernier cœur", function()
		expect.falsy(BonusRules.eligible(BonusData.byId.Pact, {}, 1, 5))
		expect.truthy(BonusRules.eligible(BonusData.byId.Pact, {}, 2, 5))
	end)

	t.test("Trèfle : les cartes joker sortent plus souvent", function()
		local function jokers(owned)
			local rng, found = Random.new(9), 0
			for _ = 1, 4000 do
				if BonusData.isJoker(BonusData.byId[BonusRules.draw(owned, 3, 1, rng, 8)[1]]) then
					found += 1
				end
			end
			return found
		end
		-- 12 % sans carte, 27 / 115 = 23 % avec deux
		local without, with = jokers({}), jokers({ Clover = 2 })
		expect.truthy(without > 400 and without < 560)
		expect.truthy(with > 840 and with < 1040)
	end)

	t.test("vitesse : Pieds légers, Élan en cours, Dos au mur à 1 cœur", function()
		local owned = { LightFeet = 1, Momentum = 2, Adrenaline = 1 }
		local function near(value, wanted)
			expect.truthy(math.abs(value - wanted) < 1e-6)
		end
		near(BonusRules.speed({}, 1, true), 1)
		near(BonusRules.speed(owned, 3, false), 1.1)
		near(BonusRules.speed(owned, 3, true), 1.4)
		near(BonusRules.speed(owned, 1, false), 1.3)
	end)

	t.test("recharge du dash : cumul des cartes, jamais sous le minimum", function()
		expect.equal(BonusRules.dashCooldown({}, 3, false), 3)
		expect.equal(BonusRules.dashCooldown({}, 3, true), 1.5)
		expect.equal(BonusRules.dashCooldown({ FastDash = 1, Adrenaline = 1 }, 2, false), 2.5)
		expect.equal(BonusRules.dashCooldown({ FastDash = 1, Adrenaline = 1 }, 1, false), 1.5)
		expect.equal(BonusRules.dashCooldown({ FastDash = 2, Adrenaline = 1 }, 1, true), 0.5)
	end)

	t.test("paliers de combo : franchis même en sautant le nombre exact", function()
		expect.truthy(BonusRules.crossed(9, 12, 10))
		expect.truthy(BonusRules.crossed(19, 20, 10))
		expect.falsy(BonusRules.crossed(10, 13, 10))
		expect.falsy(BonusRules.crossed(0, 3, 10))
	end)

	t.test("choix : seulement une carte de l'offre", function()
		local offer = { "LightFeet", "ExtraLife", "PiggyBank" }
		expect.truthy(BonusRules.isValidChoice(offer, "ExtraLife"))
		expect.falsy(BonusRules.isValidChoice(offer, "BubbleShield"))
		expect.falsy(BonusRules.isValidChoice(nil, "ExtraLife"))
	end)

	t.test("niveau du joueur : un peu plus d'épiques et légendaires, sans excès", function()
		local function jokers(boost: number): number
			local rng, count = Random.new(7), 0
			for _ = 1, 20000 do
				local id = BonusRules.draw({}, 3, 1, rng, 20, boost)[1]
				if BonusData.isJoker(BonusData.byId[id]) then
					count += 1
				end
			end
			return count
		end
		local base, boosted = jokers(0), jokers(0.15)
		t.expect.truthy(boosted > base * 1.05 and boosted < base * 1.25)
	end)

	t.test("entraînement : jamais de carte à pièces", function()
		local rng = Random.new(7)
		for _ = 1, 300 do
			for _, id in BonusRules.draw({}, 3, 3, rng, 20, 0, true) do
				t.expect.truthy(not table.find({ "PiggyBank", "ArenaKing", "Grazer", "Flawless" }, id))
			end
		end
	end)
end
