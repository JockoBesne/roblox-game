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

	t.test("Boneyard : dans le coffre violet seulement", function()
		for _, chest in Catalog.chests do
			for _, row in ChestOdds.rows(chest, {}) do
				for _, item in row.items do
					expect.truthy(item.id ~= "Boneyard" or chest.id == "EpicChest")
				end
			end
		end
		expect.equal(#ChestOdds.rows(byId.EpicChest, {})[2].items, 3)
	end)

	t.test("objet possédé : il ne peut plus sortir, les chances de sa rareté restent", function()
		local before = ChestOdds.rows(byId.CommonChest, {})
		local after = ChestOdds.rows(byId.CommonChest, own("InkStroke"))
		expect.equal(#after[1].items, #before[1].items - 1)
		expect.equal(after[1].chance, before[1].chance)
	end)

	t.test("vert et bleu : toutes les légendaires possédées, leur part passe aux épiques", function()
		for _, id in { "CommonChest", "RareChest" } do
			local rows = ChestOdds.rows(byId[id], own("Puppeteer", "CleanCut"))
			local last = rows[#rows]
			expect.equal(last.rarity, "Epic")
			expect.truthy(math.abs(last.chance - byId[id].odds.Epic - byId[id].odds.Legendary) < 1e-9)
			expect.truthy(math.abs(total(rows) - 100) < 1e-9)
		end
	end)

	t.test("violet : légendaires ou mythiques toutes possédées, leur part passe à l'autre", function()
		local rows = ChestOdds.rows(byId.EpicChest, own("Puppeteer", "CleanCut", "Boneyard"))
		expect.equal(#rows, 2)
		expect.equal(rows[2].rarity, "Mythic")
		expect.truthy(math.abs(rows[2].chance - 3) < 1e-9)
		rows = ChestOdds.rows(byId.EpicChest, own("EclipseAura", "Eclipse"))
		expect.equal(#rows, 2)
		expect.equal(rows[2].rarity, "Legendary")
		expect.truthy(math.abs(rows[2].chance - 3) < 1e-9)
	end)

	t.test("violet : légendaires et mythiques toutes possédées, leur part devient des pièces rendues", function()
		local rows = ChestOdds.rows(byId.EpicChest, own("Puppeteer", "CleanCut", "Boneyard", "EclipseAura", "Eclipse"))
		expect.equal(#rows, 3)
		expect.truthy(math.abs(total(rows) - 100) < 1e-9)
	end)

	t.test(
		"violet garanti : 90 / 10, 100 % si l'une des deux est finie, chances normales si les deux le sont",
		function()
			local rows = ChestOdds.rows(byId.EpicChest, {}, true)
			expect.equal(#rows, 2)
			expect.equal(rows[1].chance, 90)
			expect.equal(rows[2].chance, 10)
			rows = ChestOdds.rows(byId.EpicChest, own("Puppeteer", "CleanCut", "Boneyard"), true)
			expect.equal(#rows, 1)
			expect.equal(rows[1].rarity, "Mythic")
			expect.equal(rows[1].chance, 100)
			rows =
				ChestOdds.rows(byId.EpicChest, own("Puppeteer", "CleanCut", "Boneyard", "EclipseAura", "Eclipse"), true)
			expect.equal(rows[1].rarity, "Epic")
		end
	)

	t.test("garantie demandée sur un coffre qui n'en a pas : chances normales", function()
		expect.equal(ChestOdds.rows(byId.CommonChest, {}, true)[1].chance, 85)
	end)

	t.test("plus rien à gagner : aucune ligne", function()
		expect.equal(#ChestOdds.rows(byId.LegendaryChest, own("JadeDragon", "Puppeteer"))[1].items, 1)
		expect.equal(#ChestOdds.rows(byId.LegendaryChest, own("JadeDragon", "Puppeteer", "CleanCut")), 0)
	end)
end
