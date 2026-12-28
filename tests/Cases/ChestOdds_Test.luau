-- Tests de Shared.Util.ChestOdds et des coffres de Shared.Catalog : ce que la boutique affiche avant l'achat.
return function(t)
	local Shared = game:GetService("ReplicatedStorage").Shared
	local Catalog = require(Shared.Catalog)
	local ChestOdds = require(Shared.Util.ChestOdds)
	local expect = t.expect

	local byId = {}
	for _, chest in Catalog.chests do
		byId[chest.id] = chest
	end
	local function total(rows)
		local sum = 0
		for _, row in rows do
			sum += row.chance
		end
		return sum
	end
	local function own(...)
		local owned = {}
		for _, id in { ... } do
			owned[id] = true
		end
		return owned
	end

	t.test("coffres : somme 100, jamais sous leur rareté, chaque rareté contient quelque chose", function()
		for _, chest in Catalog.chests do
			local rows = ChestOdds.rows(chest, {})
			local rank = table.find(Catalog.rarities, chest.rarity)
			expect.truthy(math.abs(total(rows) - 100) < 1e-9)
			for _, row in rows do
				expect.truthy(row.chance > 0 and #row.items > 0)
				expect.truthy(table.find(Catalog.rarities, row.rarity) >= rank)
				for _, item in row.items do
					expect.equal(item.rarity, row.rarity)
				end
			end
		end
	end)

	t.test("objets réservés : jamais dans un coffre en pièces", function()
		for _, chest in Catalog.chests do
			for _, row in ChestOdds.rows(chest, {}) do
				for _, item in row.items do
					for _, id in { "KingsAura", "TigerInstinct", "FrostAura", "NineTails", "RavenMoon", "Timekeeper" } do
						expect.truthy(item.id ~= id)
					end
					expect.truthy(item.id ~= "JadeDragon" or chest.price == nil)
				end
			end
		end
	end)

	t.test("objet possédé : il ne peut plus sortir, les chances de sa rareté restent", function()
		local before = ChestOdds.rows(byId.CommonChest, {})
		local after = ChestOdds.rows(byId.CommonChest, own("InkStroke"))
		expect.equal(#after[1].items, #before[1].items - 1)
		expect.equal(after[1].chance, before[1].chance)
	end)

	t.test("vert et bleu : toutes les légendaires possédées, leur part passe aux épiques", function()
		for _, id in { "CommonChest", "RareChest" } do
			local rows = ChestOdds.rows(byId[id], own("Puppeteer", "Eclipse", "CleanCut"))
			local last = rows[#rows]
			expect.equal(last.rarity, "Epic")
			expect.truthy(math.abs(last.chance - byId[id].odds.Epic - byId[id].odds.Legendary) < 1e-9)
			expect.truthy(math.abs(total(rows) - 100) < 1e-9)
		end
	end)

	t.test("violet : la part des légendaires ne passe pas ailleurs, des pièces sont rendues", function()
		local rows = ChestOdds.rows(byId.EpicChest, own("Puppeteer", "Eclipse", "CleanCut"))
		expect.equal(#rows, 3)
		expect.equal(#rows[2].items, 0)
		expect.equal(rows[3].chance, 0.3)
	end)

	t.test("plus rien à gagner : aucune ligne", function()
		expect.equal(#ChestOdds.rows(byId.LegendaryChest, own("JadeDragon", "Puppeteer", "Eclipse"))[1].items, 1)
		expect.equal(#ChestOdds.rows(byId.LegendaryChest, own("JadeDragon", "Puppeteer", "Eclipse", "CleanCut")), 0)
	end)
end
