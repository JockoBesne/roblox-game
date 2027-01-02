-- Tests de Server.Systems.Shop.ShopRules et de Shared.Catalog : achat en pièces et équipement.
return function(t)
	local ServerScriptService = game:GetService("ServerScriptService")
	local ShopRules = require(ServerScriptService.Server.Systems.Shop.ShopRules)
	local PlayerDataRules = require(ServerScriptService.Server.Systems.PlayerData.PlayerDataRules)
	local Catalog = require(game:GetService("ReplicatedStorage").Shared.Catalog)
	local ChestOdds = require(game:GetService("ReplicatedStorage").Shared.Util.ChestOdds)
	local Level = require(game:GetService("ReplicatedStorage").Shared.Util.Level)
	local expect = t.expect

	t.test("catalogue : ids uniques, prix de leur rareté, catégories connues", function()
		local seen = {}
		for _, item in Catalog.items do
			expect.falsy(seen[item.id])
			seen[item.id] = true
			expect.equal(item.price, if item.id == "TigerInstinct" then 40000 else Catalog.prices[item.rarity])
			expect.truthy(table.find(Catalog.categories, item.category))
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

	local function withEmotes()
		local data = PlayerDataRules.template()
		for _, id in { "Clap", "PeaceSign", "Facepalm", "Jawline" } do
			data.Owned[id] = true
		end
		return data
	end

	t.test("objets réservés : absents de la boutique, jamais achetables, portés seulement si possédés", function()
		for _, item in Catalog.reserved do
			expect.equal(table.find(Catalog.items, item), nil)
			local data = PlayerDataRules.template()
			data.Coins = 1e15
			expect.falsy(ShopRules.buy(data, item.id))
			expect.falsy(ShopRules.equip(data, item.id))
			expect.equal(data.Coins, 1e15)
		end
	end)

	t.test("compte testeur : tout est ouvert, rien n'est perdu, la sauvegarde reste valable", function()
		local data = PlayerDataRules.template()
		data.Coins, data.Wins = 5000000, 3
		PlayerDataRules.sanitize(data) -- comme au chargement : convertit d'abord l'ancienne courbe d'XP
		data.XP = Level.xpAt(500) -- niveau offert avant le 01/01/2027
		PlayerDataRules.unlockAll(data)
		expect.equal(Level.of(data.XP), 150)
		expect.equal(data.Coins, 5000000)
		Level.gain(data, Level.xpAt(160) - data.XP)
		PlayerDataRules.unlockAll(data) -- à chaque connexion : le niveau gagné reste
		expect.equal(Level.of(data.XP), 160)
		expect.equal(data.Wins, 3)
		for _, item in Catalog.all do
			expect.equal(ShopRules.equip(data, item.id), item.id ~= Catalog.gift)
		end
		expect.truthy(ShopRules.setEmote(data, 5, "Clap"))
		expect.equal(PlayerDataRules.setBorder(data, "CardBorder", 500), false)
		expect.truthy(PlayerDataRules.setBorder(data, "CardBorder", 150))
		PlayerDataRules.sanitize(data)
		expect.equal(data.Equipped.Auras, "EclipseAura")
		expect.equal(data.CardBorder, 150)
		expect.truthy(data.Pass.Gold)
	end)

	t.test("aura cadeau : à son seul compte, dans aucun coffre", function()
		local data = PlayerDataRules.template()
		PlayerDataRules.giveGift(data, 123, nil)
		PlayerDataRules.giveGift(data, 123, "")
		PlayerDataRules.giveGift(data, 123, "1234")
		expect.falsy(data.Owned[Catalog.gift])
		PlayerDataRules.giveGift(data, 123, "123")
		PlayerDataRules.sanitize(data)
		expect.truthy(ShopRules.equip(data, Catalog.gift))
		for _, chest in Catalog.chests do
			for rarity in chest.odds do
				for _, item in ChestOdds.pool(chest, rarity) do
					expect.truthy(item.id ~= Catalog.gift)
				end
			end
		end
	end)

	t.test("emotes : équiper remplit les emplacements ouverts, puis remplace le premier", function()
		local data = withEmotes()
		for _, id in { "Clap", "PeaceSign", "Facepalm" } do
			expect.truthy(ShopRules.equip(data, id))
		end
		expect.falsy(ShopRules.equip(data, "Facepalm")) -- déjà dans la roue
		expect.deepEqual(data.Equipped, { Emotes = "Clap", Emotes2 = "PeaceSign", Emotes3 = "Facepalm" })
		expect.truthy(ShopRules.equip(data, "Jawline"))
		expect.equal(data.Equipped.Emotes, "Jawline")
		expect.truthy(ShopRules.unequip(data, "Emotes2"))
		expect.equal(data.Equipped.Emotes2, nil)
	end)

	t.test("emotes : choisir l'emplacement, échange, refus", function()
		local data = withEmotes()
		data.Owned.InkStroke = true
		expect.truthy(ShopRules.setEmote(data, 3, "Clap"))
		expect.truthy(ShopRules.setEmote(data, 1, "PeaceSign"))
		expect.truthy(ShopRules.setEmote(data, 1, "Clap"))
		expect.deepEqual(data.Equipped, { Emotes = "Clap", Emotes3 = "PeaceSign" })
		expect.truthy(ShopRules.setEmote(data, 2, "Clap")) -- déplacée vers un emplacement vide
		expect.deepEqual(data.Equipped, { Emotes2 = "Clap", Emotes3 = "PeaceSign" })
		expect.falsy(ShopRules.setEmote(data, 4, "Facepalm")) -- fermé
		expect.falsy(ShopRules.setEmote(data, 6, "Facepalm"))
		expect.falsy(ShopRules.setEmote(data, 1, "InkStroke")) -- pas une emote
		expect.falsy(ShopRules.setEmote(data, 1, "DustOff")) -- pas possédée
	end)

	t.test("emplacements d'emotes payants : dans l'ordre, une seule fois, jamais à découvert", function()
		local prices = require(game:GetService("ReplicatedStorage").Shared.Config).EmoteSlots.Prices
		local data = withEmotes()
		data.Coins = prices[1] - 1
		expect.equal(ShopRules.buyEmoteSlot(data, 4), nil)
		data.Coins = prices[1] + prices[2]
		expect.equal(ShopRules.buyEmoteSlot(data, 5), nil) -- pas avant le 4e
		expect.equal(ShopRules.buyEmoteSlot(data, 4), prices[1])
		expect.equal(ShopRules.buyEmoteSlot(data, 4), nil) -- double envoi
		expect.truthy(ShopRules.setEmote(data, 4, "Clap"))
		expect.equal(ShopRules.buyEmoteSlot(data, 5), prices[2])
		expect.equal(ShopRules.buyEmoteSlot(data, 6), nil)
		expect.equal(data.Coins, 0)
	end)

	t.test("sauvegarde : ancienne emote gardée au 1er emplacement, emplacement fermé vidé", function()
		local data = withEmotes()
		data.Equipped = { Emotes = "Clap", Emotes4 = "PeaceSign", Emotes5 = "Facepalm" }
		data.EmoteSlots = 1
		PlayerDataRules.sanitize(data)
		expect.deepEqual(data.Equipped, { Emotes = "Clap", Emotes4 = "PeaceSign" })
		data.EmoteSlots = 99
		PlayerDataRules.sanitize(data)
		expect.equal(data.EmoteSlots, 2)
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
