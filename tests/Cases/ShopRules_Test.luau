-- Tests de Server.Systems.Shop.ShopRules et de Shared.Catalog : achat en pièces et équipement.
return function(t)
	local ServerScriptService = game:GetService("ServerScriptService")
	local ShopRules = require(ServerScriptService.Server.Systems.Shop.ShopRules)
	local PlayerDataRules = require(ServerScriptService.Server.Systems.PlayerData.PlayerDataRules)
	local Catalog = require(game:GetService("ReplicatedStorage").Shared.Catalog)
	local expect = t.expect

	t.test("catalogue : ids uniques, prix de leur rareté, catégories connues", function()
		local seen = {}
		for _, item in Catalog.items do
			expect.falsy(seen[item.id])
			seen[item.id] = true
			expect.equal(item.price, Catalog.prices[item.rarity])
			expect.truthy(table.find(Catalog.categories, item.category))
		end
	end)

	t.test("légendaire et mythique : jamais vendus en pièces, même avec assez de pièces", function()
		local data = PlayerDataRules.template()
		data.Coins = 1000000
		for _, item in Catalog.items do
			if item.rarity == "Legendary" or item.rarity == "Mythic" then
				expect.falsy(ShopRules.buy(data, item.id))
			end
		end
		expect.equal(data.Coins, 1000000)
		data.Owned.Eclipse = true -- acheté avant la règle : il se porte toujours
		expect.truthy(ShopRules.equip(data, "Eclipse"))
	end)

	t.test("coffres : chances de somme 100, jamais sous leur rareté, moins chers que l'achat direct", function()
		for _, chest in Catalog.chests do
			local total = 0
			local rank = table.find(Catalog.rarities, chest.rarity)
			for rarity, chance in chest.odds do
				total += chance
				expect.truthy(chance > 0 and table.find(Catalog.rarities, rarity) >= rank)
				local some = false -- une chance affichée doit pouvoir donner quelque chose
				for _, item in Catalog.items do
					some = some or item.rarity == rarity
				end
				expect.truthy(some)
			end
			expect.truthy(math.abs(total - 100) < 1e-9)
			expect.truthy(chest.price < Catalog.prices[chest.rarity])
			local data = PlayerDataRules.template()
			data.Coins = 1000000
			expect.falsy(ShopRules.buy(data, chest.id)) -- un coffre ne s'achète pas comme un objet
		end
	end)

	t.test("styles de figures : 2 animations et un modèle d'effets, publiés ensemble ou pas du tout", function()
		local ReplicatedStorage = game:GetService("ReplicatedStorage")
		local styles = require(ReplicatedStorage.Shared.Config).FigureStyles
		for _, item in Catalog.items do
			if item.category == "Figures" then
				expect.truthy(styles[item.id] and styles[item.id].JumpOverCourt ~= "") -- en vente = animation publiée
			end
		end
		for id, ids in styles do
			local published = ids.JumpOverCourt ~= ""
			expect.equal(ids.RoueSautee ~= "", published)
			for _, effect in ReplicatedStorage.Assets.Cosmetics.Figures[id]:GetDescendants() do
				if effect:IsA("ParticleEmitter") or effect:IsA("Trail") or effect:IsA("Beam") then
					-- « vfx-preview » : aperçu d'une image pas encore publiée, visible sur le PC du graphiste seulement
					expect.falsy(published and string.find(effect.Texture, "vfx-preview", 1, true))
				end
			end
		end
	end)

	t.test(
		"achat : pièces retirées et objet ajouté ; refusé sans assez de pièces, inconnu ou déjà possédé",
		function()
			local data = PlayerDataRules.template()
			data.Coins = 900
			expect.truthy(ShopRules.buy(data, "InkStroke"))
			expect.equal(data.Coins, 400)
			expect.truthy(data.Owned.InkStroke)
			expect.falsy(ShopRules.buy(data, "InkStroke")) -- déjà possédé
			expect.falsy(ShopRules.buy(data, "Static")) -- 400 < 500
			expect.falsy(ShopRules.buy(data, "Inconnu"))
			expect.equal(data.Coins, 400)
			expect.falsy(data.Owned.Static)
		end
	)

	t.test("équiper : objet possédé seulement, un par catégorie, redemander ne change rien ; retirer", function()
		local data = PlayerDataRules.template()
		expect.falsy(ShopRules.equip(data, "Eclipse")) -- pas possédé
		data.Owned.InkStroke = true
		data.Owned.Static = true
		expect.truthy(ShopRules.equip(data, "InkStroke"))
		expect.equal(data.Equipped.Trails, "InkStroke")
		expect.truthy(ShopRules.equip(data, "Static")) -- remplace dans la même catégorie
		expect.falsy(ShopRules.equip(data, "Static")) -- double tap : reste équipé
		expect.equal(data.Equipped.Trails, "Static")
		expect.falsy(ShopRules.equip(data, "Inconnu"))
		expect.falsy(ShopRules.equip(data, "__index"))
		expect.truthy(ShopRules.unequip(data, "Trails"))
		expect.equal(data.Equipped.Trails, nil)
		expect.falsy(ShopRules.unequip(data, "Trails")) -- rien à retirer
	end)

	t.test("sauvegarde : équipé inconnu, mauvaise catégorie ou pas possédé est retiré", function()
		local data = PlayerDataRules.template()
		data.Owned.InkStroke = true
		data.Owned.Static = true
		data.Owned.DivineWrath = true
		data.Equipped = { Trails = "InkStroke", Auras = "DivineWrath", Emotes = "Static", Figures = "Shinobi" }
		PlayerDataRules.sanitize(data)
		expect.equal(data.Equipped.Trails, "InkStroke")
		expect.equal(data.Equipped.Auras, nil) -- plus dans le catalogue…
		expect.truthy(data.Owned.DivineWrath) -- … mais l'achat reste noté
		expect.equal(data.Equipped.Emotes, nil) -- mauvaise catégorie
		expect.equal(data.Equipped.Figures, nil) -- pas possédé
	end)

	t.test("emotes : gestes, effets et sons publiés ensemble ou pas du tout", function()
		local ReplicatedStorage = game:GetService("ReplicatedStorage")
		local emotes = require(ReplicatedStorage.Shared.Config).Emotes
		for _, item in Catalog.items do
			if item.category == "Emotes" then
				expect.truthy(emotes[item.id])
			end
		end
		for id, parts in emotes do
			local published = parts.Loop ~= ""
			if parts.Intro then
				expect.equal(parts.Intro ~= "", published)
			end
			local model = ReplicatedStorage.Assets.Cosmetics.Emotes:FindFirstChild(id)
			local item = Catalog.byId[id] -- nil : une grande aura pas encore en vente
			if item and item.category == "Auras" then
				expect.truthy(published) -- en vente : la touche Emote doit jouer son emote
			end
			expect.equal(model ~= nil, item == nil or item.rarity ~= "Common") -- une commune n'est qu'un geste
			if model then
				expect.equal(typeof(model:GetAttribute("Boucle")), "number") -- lu par Controllers/EmoteFx
			end
			local pieces = if model then model:GetDescendants() else {}
			local aura = ReplicatedStorage.Assets.Cosmetics.Auras:FindFirstChild(id)
			for _, piece in if aura then aura:GetDescendants() else {} do -- l'emote copie les objets de son aura
				table.insert(pieces, piece)
			end
			for _, piece in pieces do
				if piece:IsA("BasePart") then
					expect.truthy(piece.Anchored)
					expect.falsy(piece.CanCollide or piece.CanTouch or piece.CanQuery)
				end
				for _, property in { "Texture", "SoundId", "MeshId", "TextureId", "TextureID" } do
					local ok, address = pcall(function()
						return (piece :: any)[property]
					end)
					-- « vfx-preview » : aperçu pas encore publié, visible sur le PC du graphiste seulement
					expect.falsy(ok and published and string.find(address, "vfx-preview", 1, true))
				end
			end
		end
	end)
end
