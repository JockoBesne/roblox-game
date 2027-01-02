--!strict
-- Hub : fenêtre du passe de saison (Shared/Pass, Systems/Pass), style cartoon, et son onglet DÉFIS (DailyTab).
-- - En haut : palier atteint, étoiles jusqu'au suivant, « tout prendre » et achat du passe Or (2 appuis ; pièces : CoinOffer).
-- - Bandeau doré des avantages du passe Or (Pass.perks) : cadenas, puis coche une fois acheté.
-- - Dessous, la piste des 30 paliers, qui défile de gauche à droite : grandes cartes vertes de la voie gratuite, la ligne
--   d'avancée, puis les cartes de la voie Or, plus petites et sombres tant que le passe Or n'est pas acheté.
-- Le client demande (ClaimPass, ClaimPassAll, BuyPass), le serveur décide : l'écran ne change qu'avec les attributs Pass,
-- Wallet et Challenges du joueur.
-- Ouverture : bouton PASS à gauche de l'écran, avec le nombre de récompenses à prendre.

local GuiService = game:GetService("GuiService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Arenas = require(script.Parent.Arenas)
local Badge = require(script.Parent.Badge)
local Cartoon = require(script.Parent.Cartoon)
local Catalog = require(ReplicatedStorage.Shared.Catalog)
local CoinOffer = require(script.Parent.CoinOffer)
local Daily = require(ReplicatedStorage.Shared.Daily)
local DailyTab = require(script.Parent.DailyTab)
local Freeze = require(script.Parent.Freeze)
local HubButtons = require(script.Parent.HubButtons)
local Juice = require(script.Parent.Juice)
local Net = require(ReplicatedStorage.Shared.Net)
local Pass = require(ReplicatedStorage.Shared.Pass)
local PassArt = require(script.Parent.PassArt)
local Reward = require(script.Parent.Reward)
local RobuxOffers = require(script.Parent.RobuxOffers)
local Texts = require(ReplicatedStorage.Shared.Texts)
local XPBar = require(script.Parent.XPBar)

local T = Texts.Pass
local box, place = PassArt.box, PassArt.place

local FREE: Cartoon.Pair = { Color3.fromHex("7df06a"), Color3.fromHex("1fae4a") }
local FREE_BIG: Cartoon.Pair = { Color3.fromHex("6fe0ff"), Color3.fromHex("2a7de0") }
local GOLD_OFF: Cartoon.Pair = { Color3.fromHex("54408f"), Color3.fromHex("33265f") } -- passe Or pas acheté
local WHITE = Color3.new(1, 1, 1)

-- Piste, en parts de sa hauteur : la voie gratuite est la plus grande.
local FREE_Y, FREE_H = 0.03, 0.48
local LINE_Y = 0.595
local GOLD_Y, GOLD_H = 0.68, 0.29
local COLUMN, COLUMN_BIG = 0.4, 0.5 -- largeur d'un palier
local NEAR = 4 -- paliers visibles de chaque côté de celui atteint
local CONFIRM_TIME = 3 -- secondes pendant lesquelles CONFIRMER ? attend le 2e appui

type Card = {
	tier: number,
	gold: boolean,
	button: TextButton,
	border: UIStroke,
	glow: ImageLabel,
	claimable: boolean,
	aura: boolean, -- montre une aura, pas des pièces
	update: (Pass.State, owned: string) -> (), -- owned : attribut Owned (JSON)
}

local PassMenu = { Place = "Hub" } -- hub seulement (Shared/Bootstrap)

local function read(player: Player): Pass.State
	local raw = player:GetAttribute("Pass")
	local ok, data = pcall(HttpService.JSONDecode, HttpService, if typeof(raw) == "string" then raw else "")
	if ok and typeof(data) == "table" and typeof(data.Claimed) == "table" then
		return data :: any
	end
	return { Season = 0, Stars = 0, Gold = false, Claimed = {} } -- sauvegarde pas encore chargée
end

local function ownedList(player: Player): string
	local raw = player:GetAttribute("Owned")
	return if typeof(raw) == "string" then raw else ""
end

local function wallet(player: Player): number
	local value = player:GetAttribute("Wallet")
	return if typeof(value) == "number" then value else 0
end

local function ready(state: Pass.State): number
	local count = 0
	for tier = 1, Pass.tiers do
		for _, gold in { false, true } do
			if Pass.claimable(state, tier, gold) then
				count += 1
			end
		end
	end
	return count
end

-- Case de la piste. `column` : cadre du palier ; la carte remplit sa rangée.
local function newCard(column: Frame, tier: number, gold: boolean, compact: boolean): Card
	local big = Pass.isBig(tier)
	local button = Instance.new("TextButton")
	button.Name = if gold then "Gold" else "Free"
	button.Text = ""
	button.BorderSizePixel = 0
	button.AnchorPoint = Vector2.new(0.5, 0.5)
	local height = if gold then GOLD_H else FREE_H
	place(button, 0.5, (if gold then GOLD_Y else FREE_Y) + height / 2, if gold then 0.8 else 0.9, height)
	button.Parent = column
	Cartoon.corner(button, UDim.new(0, if compact then 9 else 16))
	local border = Cartoon.outline(button, if compact then 2 else 3)

	-- Récompense devant une lueur (rayons pour les grands paliers et ce qui est à prendre).
	local art = box(button, "Art")
	art.ClipsDescendants = true
	place(art, 0, 0, 1, if gold then 1 else 0.6)
	local glow = PassArt.sprite(art, "Rays", Cartoon.WHITE, if gold then 0.34 else 0.5, 0.5, 1.7)
	local coins = box(art, "Coins")
	coins.AnchorPoint = Vector2.new(0.5, 0.5)
	coins.SizeConstraint = Enum.SizeConstraint.RelativeYY
	place(coins, if gold then 0.34 else 0.5, if gold then 0.48 else 0.54, if gold then 0.62 else 0.8, 0.8)
	local reward = Pass.reward(tier, gold) :: Pass.Reward
	local item = reward.item and Catalog.byId[reward.item]
	PassArt.coins(coins, big and not gold)
	local emblem: ImageLabel? = nil
	if item then -- une aura : étoile de la couleur de la voie (couronne pour King's Aura) et son nom
		local king = item.rarity == "Legendary"
		emblem = PassArt.sprite(
			art,
			if king then "Crown" else "Star",
			if gold then PassArt.GOLD else FREE_BIG,
			if gold then 0.34 else 0.5,
			if gold then 0.48 else 0.54,
			if gold then 0.68 else 0.88
		)
	end
	local amount = Cartoon.label(button, "Amount", "", if gold then 30 else 40, nil, 2.5)
	-- L'aura, ou les pièces si le joueur l'a déjà.
	local function showPrize(aura: boolean)
		coins.Visible = not aura
		if emblem then
			emblem.Visible = aura
		end
		amount.Text = if aura and item then Cartoon.upper(item.name) else tostring(reward.coins)
		if not gold then
			place(amount, 0.1, 0.57, 0.8, 0.18)
		elseif aura then
			place(amount, 0.56, 0.36, 0.42, 0.54)
		else
			place(amount, 0.62, 0.4, 0.33, 0.42)
		end
	end

	-- Bandeau d'état de la voie gratuite (la voie Or, plus petite, n'a que ses pastilles).
	local strip = box(button, "State", Cartoon.WHITE, true)
	place(strip, 0.08, if compact then 0.755 else 0.77, 0.84, if compact then 0.215 else 0.17) -- téléphone : texte lisible
	Cartoon.corner(strip, UDim.new(0.35, 0))
	Cartoon.outline(strip, 2)
	Cartoon.glass(strip)
	strip.Visible = not gold
	local stripText = Cartoon.label(strip, "Text", "", 20, nil, 1.5)
	place(stripText, 0.05, 0.12, 0.9, 0.64)

	local markSize = if gold then 0.36 else 0.2
	local lock = Badge.icon(button, "Lock", "Touch")
	lock.Name = "Lock"
	place(lock, 0.87, if gold then 0.2 else 0.12, markSize, markSize)
	local veil = box(button, "Veil", Cartoon.WINDOW)
	veil.BackgroundTransparency = 0.45
	veil.Size = UDim2.fromScale(1, 1)
	veil.ZIndex = 3
	Cartoon.corner(veil, UDim.new(0, if compact then 9 else 16))
	local check = PassArt.mark(button, "Check", "✓", Cartoon.GREEN)
	check.ZIndex = 4
	place(check, 0.5, if gold then 0.5 else 0.36, if gold then 0.62 else 0.36, if gold then 0.62 else 0.36)

	Juice.button(button)

	local card: Card
	card = {
		tier = tier,
		gold = gold,
		button = button,
		border = border,
		glow = glow,
		claimable = false,
		aura = false,
		update = function(state: Pass.State, owned: string)
			local claimed = state.Claimed[Pass.key(tier, gold)] == true
			-- À prendre : l'aura si le joueur ne l'a pas. Prise : l'aura s'il l'a (prise en pièces avant les auras sinon).
			local owns = item ~= nil and string.find(owned, `"{item.id}"`, 1, true) ~= nil
			card.aura = item ~= nil and claimed == owns
			showPrize(card.aura)
			local claimable = Pass.claimable(state, tier, gold)
			card.claimable = claimable
			local hop: Juice.Move? = if claimable then "Hop" else nil
			Juice.alive(coins, hop, "Often")
			if emblem then
				Juice.alive(emblem, hop, "Often")
			end
			local pair = if gold
				then (if state.Gold then PassArt.GOLD else GOLD_OFF)
				else (if big then FREE_BIG else FREE)
			Cartoon.paint(button, pair, not gold)
			glow.ImageTransparency = if claimable then 0.35 elseif big then 0.65 else 1
			glow.Rotation = 0
			veil.Visible = claimed
			check.Visible = claimed
			lock.Visible = not claimed and not claimable
			if not claimable then
				border.Color = if gold and not claimed then PassArt.GOLD[2] else Cartoon.INK
			end
			Cartoon.paint(strip, if claimable then Cartoon.YELLOW else Cartoon.ROW, true)
			strip.Visible = not gold and not claimed
			stripText.Text = if claimable then T.Claim else string.format(T.Tier, tier)
		end,
	}
	return card
end

function PassMenu.start()
	local player = Players.LocalPlayer
	while workspace.CurrentCamera.ViewportSize.Y <= 1 do
		task.wait()
	end
	-- ponytail: mise en page choisie une fois (téléphone en paysage ou non), comme la boutique.
	local compact = workspace.CurrentCamera.ViewportSize.Y < 500

	local gui = Instance.new("ScreenGui")
	gui.Name = "PassMenu"
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = 13 -- au-dessus du HUD du hub et des boutons des autres menus (12), sous les récaps
	gui.Parent = player:WaitForChild("PlayerGui")

	local openButton = HubButtons.new(gui, "Pass", T.Open, Cartoon.GREEN, compact)
	local setOpenBadge = PassArt.badge(openButton)

	local backdrop = Instance.new("TextButton")
	backdrop.Name = "Backdrop"
	backdrop.Text = ""
	backdrop.AutoButtonColor = false
	backdrop.Selectable = false
	backdrop.BackgroundColor3 = Color3.fromHex("0b0820")
	backdrop.BackgroundTransparency = 0.45
	backdrop.Size = UDim2.new(1, 0, 1, 60)
	backdrop.Position = UDim2.fromOffset(0, -60)
	backdrop.Visible = false
	backdrop.Parent = gui

	local radius = if compact then 14 else 24
	local line = if compact then 2.5 else 3
	local window = box(gui, "Window", Cartoon.WINDOW)
	window.Active = true
	window.AnchorPoint = Vector2.new(0.5, 0.5)
	place(window, 0.5, 0.5, if compact then 0.94 else 0.9, if compact then 0.92 else 0.86)
	window.Visible = false
	Cartoon.corner(window, UDim.new(0, radius))
	Cartoon.outline(window, if compact then 3 else 5)
	if not compact then
		local ratio = Instance.new("UIAspectRatioConstraint")
		ratio.AspectRatio = 1180 / 650
		ratio.Parent = window
		local limit = Instance.new("UISizeConstraint")
		limit.MaxSize = Vector2.new(1300, 716)
		limit.Parent = window
	end
	local windowScale = Instance.new("UIScale")
	windowScale.Parent = window
	local animateWindow = Juice.window(window, backdrop)
	local opened = false -- pendant la fermeture, window.Visible reste vrai

	-- Bandeau : titre, onglets, pièces, fermer.
	local headerH = if compact then 0.15 else 0.13
	local yellow = Cartoon.YELLOW
	local header = Cartoon.header(window, headerH, radius)
	local title = HubButtons.title(header, "Pass", T.Title .. Texts.TitleMark, 0.4)
	local tabs: { [string]: TextButton } = {}
	local tabBadges: { [string]: (number) -> () } = {}
	for i, tab in { { id = "Track", text = T.Tabs.Track }, { id = "Daily", text = T.Tabs.Daily } } do
		local b = Cartoon.button(header, tab.id, tab.text, Cartoon.ROW, 24)
		b.AnchorPoint = Vector2.new(0, 0.5)
		place(b, 0.42 + (i - 1) * 0.165, 0.5, 0.145, 0.56)
		Juice.sound(b, "UiTab")
		Cartoon.withIcon(
			b,
			if tab.id == "Track" then HubButtons.icon(b, "Pass") else Badge.icon(b, "ChallengeAccepted")
		)
		tabs[tab.id] = b
		tabBadges[tab.id] = PassArt.badge(b)
	end
	local purse = box(header, "Coins", Cartoon.ROW, true)
	purse.AnchorPoint = Vector2.new(1, 0.5)
	place(purse, 0.93, 0.5, if compact then 0.17 else 0.14, 0.56)
	Cartoon.corner(purse, UDim.new(0.3, 0))
	Cartoon.outline(purse, 3)
	PassArt.coin(purse, 0.2, 0.46, 0.72)
	local purseText = Cartoon.label(purse, "Amount", "0", 26, yellow[1])
	place(purseText, 0.38, 0.16, 0.56, 0.6)
	local close = Cartoon.button(window, "Close", "X", Cartoon.RED, 30)
	close.AnchorPoint = Vector2.new(0.5, 0.5)
	close.SizeConstraint = Enum.SizeConstraint.RelativeYY
	close.Position = UDim2.new(1, -6, 0, 6)
	close.Size = UDim2.fromScale(headerH * 0.62, headerH * 0.62)
	close.Modal = true -- libère la souris tant que la fenêtre est ouverte

	local bodyY = headerH + 0.035
	local bodyH = 0.965 - bodyY
	local trackPage = box(window, "TrackPage")
	place(trackPage, 0.02, bodyY, 0.96, bodyH)
	local dailyPage = box(window, "DailyPage")
	place(dailyPage, 0.02, bodyY, 0.96, bodyH)
	dailyPage.Visible = false

	-- Récompense prise : les pièces volent vers le porte-monnaie, les étoiles vers l'onglet du passe.
	local fx = box(window, "Fx")
	fx.Size = UDim2.fromScale(1, 1)
	fx.ZIndex = 20
	local counter = Reward.purse(purse, purseText, function()
		return wallet(player)
	end)
	local daily = DailyTab.build(dailyPage, compact, function(from, coins, stars)
		if dailyPage.Visible then -- fenêtre refermée avant la réponse du serveur : trop tard pour fêter
			Reward.show(fx, from, counter, { coins = coins, stars = stars, starGoal = tabs.Track })
		end
	end)

	-- Avancée : médaillon du palier, étoiles, saison, puis les deux boutons.
	local heroH = 0.21
	local hero = box(trackPage, "Hero", Cartoon.ROW)
	place(hero, 0, 0, 1, heroH)
	Cartoon.corner(hero, UDim.new(0, if compact then 10 else 18))
	Cartoon.outline(hero, line)
	local halo = PassArt.sprite(hero, "Rays", PassArt.GOLD, 0.065, 0.5, 1.5)
	halo.ImageTransparency = 0.35
	local medal = box(hero, "Medal", PassArt.GOLD, true)
	medal.AnchorPoint = Vector2.new(0.5, 0.5)
	medal.SizeConstraint = Enum.SizeConstraint.RelativeYY
	place(medal, 0.065, 0.5, 0.92, 0.92)
	Cartoon.corner(medal, UDim.new(0.5, 0))
	Cartoon.outline(medal, line + 0.5)
	local core = box(medal, "Core", Cartoon.WINDOW)
	core.AnchorPoint = Vector2.new(0.5, 0.5)
	place(core, 0.5, 0.48, 0.72, 0.72)
	Cartoon.corner(core, UDim.new(0.5, 0))
	Cartoon.outline(core, 2.5)
	local medalText = Cartoon.label(core, "Tier", "0", 46, nil, 3)
	place(medalText, 0.12, 0.16, 0.76, 0.68)

	local tierText = Cartoon.label(hero, "TierName", "", 30, nil, 2.5)
	tierText.TextXAlignment = Enum.TextXAlignment.Left
	place(tierText, 0.14, 0.12, 0.2, 0.34)
	local seasonPill = box(hero, "Season", Cartoon.WINDOW)
	place(seasonPill, 0.345, 0.14, 0.205, 0.3)
	Cartoon.corner(seasonPill, UDim.new(0.4, 0))
	Cartoon.outline(seasonPill, 2)
	local seasonText = Cartoon.label(seasonPill, "Text", "", 18, Cartoon.MUTED, 0)
	place(seasonText, 0.06, 0.16, 0.88, 0.68)
	local bar = box(hero, "Stars", Cartoon.WINDOW)
	place(bar, 0.14, 0.54, 0.41, 0.3)
	Cartoon.corner(bar, UDim.new(0.5, 0))
	Cartoon.outline(bar, line)
	local barFill = box(bar, "Fill", yellow, true)
	barFill.Size = UDim2.fromScale(0, 1)
	Cartoon.corner(barFill, UDim.new(0.5, 0))
	local barText = Cartoon.label(bar, "Text", "", 22, nil, 2)
	place(barText, 0.1, 0.12, 0.8, 0.76)
	Juice.alive(PassArt.sprite(bar, "Star", yellow, 0.005, 0.5, 1.9), "Turn")

	local claimAll = Cartoon.button(hero, "ClaimAll", "", Cartoon.GREEN, 24)
	place(claimAll, 0.575, 0.2, 0.19, 0.6)
	Juice.shine(claimAll, true) -- visible seulement s'il y a quelque chose à prendre
	local buy = Cartoon.button(hero, "Buy", "", PassArt.GOLD, 24)
	place(buy, 0.78, 0.12, 0.205, 0.76)
	local buyScale = Instance.new("UIScale")
	buyScale.Parent = buy
	local buyLabel = buy:FindFirstChild("Label") :: TextLabel
	place(buyLabel, 0.62, 0.28, 0.66, 0.38)
	local crown = PassArt.sprite(buy, "Crown", { Color3.fromHex("fff6b0"), Color3.fromHex("ffc21f") }, 0.15, 0.42, 0.8)
	crown.Rotation = -10
	Juice.alive(crown, "Swing")
	local price = box(buy, "Price")
	place(price, 0.29, 0.48, 0.66, 0.34)
	PassArt.coin(price, 0.36, 0.5, 0.95)
	local priceText = Cartoon.label(price, "Text", tostring(Pass.price), 24, nil, 2)
	priceText.TextXAlignment = Enum.TextXAlignment.Left
	place(priceText, 0.52, 0.04, 0.4, 0.92)

	-- Avantages du passe Or : pastilles de l'écran des arènes (coureur : en jeu, lune : AFK).
	local perksY, perksH = heroH + 0.022, 0.1
	local perks = Cartoon.button(trackPage, "Perks", "", PassArt.GOLD, 24)
	place(perks, 0, perksY, 1, perksH)
	Juice.shine(perks, true)
	local perksCrown =
		PassArt.sprite(perks, "Crown", { Color3.fromHex("fff6b0"), Color3.fromHex("ffc21f") }, 0.032, 0.46, 0.85)
	Juice.alive(perksCrown, "Swing")
	local perksLabel = perks:FindFirstChild("Label") :: TextLabel
	perksLabel.AnchorPoint = Vector2.zero
	perksLabel.TextXAlignment = Enum.TextXAlignment.Left
	place(perksLabel, 0.062, 0.18, 0.2, 0.58)
	local chips: { GuiObject } = {}
	local perkTexts = {
		string.format(Texts.Invite.Bonus, math.round(Pass.perks.XP * 100)),
		string.format(T.PerkAfk, Pass.perks.Afk),
	}
	for i, text in perkTexts do
		local afk = i == 2
		local chip = box(perks, if afk then "Afk" else "XP", Cartoon.WINDOW)
		place(chip, if afk then 0.55 else 0.28, 0.12, if afk then 0.38 else 0.25, 0.7)
		Cartoon.corner(chip, UDim.new(0.4, 0))
		Cartoon.outline(chip, 2)
		local slot = box(chip, "Slot")
		slot.Size = UDim2.fromScale(1, 1)
		slot.SizeConstraint = Enum.SizeConstraint.RelativeYY
		place(Arenas.icon(slot, afk), 0.62, 0.5, 0.78, 0.78)
		local value = Cartoon.label(chip, "Text", text, 24, yellow[1])
		place(value, if afk then 0.13 else 0.2, 0.12, if afk then 0.84 else 0.76, 0.76)
		chips[i] = chip
	end
	local perksLock = Badge.icon(perks, "Lock", "Touch")
	place(perksLock, 0.967, 0.46, 0.72, 0.72)
	local perksCheck = PassArt.mark(perks, "Check", "✓", Cartoon.GREEN)
	place(perksCheck, 0.967, 0.46, 0.72, 0.72)

	-- Piste : noms des deux voies à gauche, paliers qui défilent à droite.
	local trackY = perksY + perksH + 0.022
	local track = box(trackPage, "Track", { Color3.fromHex("241a47"), Color3.fromHex("170f30") })
	place(track, 0, trackY, 1, 1 - trackY)
	Cartoon.corner(track, UDim.new(0, if compact then 10 else 18))
	Cartoon.outline(track, line)
	local labelW = 0.105
	local function lane(name: string, text: string, pair: Cartoon.Pair, y: number, h: number): Frame
		local plate = box(track, name, pair, true)
		place(plate, 0.008, y, labelW - 0.016, h)
		Cartoon.corner(plate, UDim.new(0, if compact then 9 else 14))
		Cartoon.outline(plate, line)
		plate.ZIndex = 3
		local l = Cartoon.label(plate, "Text", text, 24, nil, 2.5)
		place(l, 0.06, 0.52, 0.88, 0.26)
		return plate
	end
	-- Rangées un peu plus courtes que la piste : la barre de défilement est dessous.
	local rows = 0.96
	local freePlate = lane("FreeLane", T.Free, FREE, FREE_Y * rows, FREE_H * rows)
	Juice.alive(PassArt.sprite(freePlate, "Star", Cartoon.WHITE, 0.5, 0.32, 0.46), "Turn")
	local goldPlate = lane("GoldLane", T.Gold, PassArt.GOLD, GOLD_Y * rows, GOLD_H * rows)
	PassArt.sprite(goldPlate, "Crown", { Color3.fromHex("fffbd6"), Color3.fromHex("ffe14d") }, 0.5, 0.3, 0.6)

	local scroller = Instance.new("ScrollingFrame")
	scroller.Name = "Tiers"
	scroller.BackgroundTransparency = 1
	scroller.BorderSizePixel = 0
	scroller.ScrollingDirection = Enum.ScrollingDirection.X
	scroller.CanvasSize = UDim2.new()
	scroller.ScrollBarThickness = if compact then 4 else 8
	scroller.ScrollBarImageColor3 = yellow[1]
	place(scroller, labelW, 0, 0.99 - labelW, 1)
	scroller.Parent = track

	local rail = box(scroller, "Rail", Cartoon.WINDOW)
	rail.AnchorPoint = Vector2.new(0, 0.5)
	Cartoon.corner(rail, UDim.new(0.5, 0))
	Cartoon.outline(rail, 2.5)
	local railFill = box(rail, "Fill", yellow, true)
	Cartoon.corner(railFill, UDim.new(0.5, 0))

	local columns: { Frame } = {}
	local nodes: { Frame } = {}
	local cards: { Card } = {}
	for tier = 1, Pass.tiers do
		local column = box(scroller, "Tier" .. tier)
		columns[tier] = column
		local big = Pass.isBig(tier)
		local node = box(column, "Node", Cartoon.ROW, true)
		node.AnchorPoint = Vector2.new(0.5, 0.5)
		node.SizeConstraint = Enum.SizeConstraint.RelativeYY
		place(node, 0.5, LINE_Y, if big then 0.135 else 0.105, if big then 0.135 else 0.105)
		Cartoon.corner(node, UDim.new(if big then 0.3 else 0.5, 0))
		Cartoon.outline(node, 2.5)
		place(Cartoon.label(node, "Number", tostring(tier), 24, nil, 2), 0.12, 0.14, 0.76, 0.62)
		nodes[tier] = node
		for _, gold in { false, true } do
			if Pass.reward(tier, gold) then
				table.insert(cards, newCard(column, tier, gold, compact))
			else
				-- Palier sans récompense gratuite : emplacement en creux, pour garder une piste régulière.
				local slot = box(column, "Empty", Cartoon.ROW)
				slot.BackgroundTransparency = 0.65
				slot.AnchorPoint = Vector2.new(0.5, 0)
				place(slot, 0.5, FREE_Y + FREE_H * 0.12, 0.7, FREE_H * 0.76)
				Cartoon.corner(slot, UDim.new(0, if compact then 9 else 16))
				PassArt.sprite(slot, "Star", Cartoon.ROW, 0.5, 0.5, 0.4).ImageTransparency = 0.3
			end
		end
	end

	local state = read(player)
	local centers: { number } = {} -- milieu de chaque palier dans la piste, en px
	-- Longueur remplie de la ligne : d'un palier au suivant, selon les étoiles.
	local function fillWidth(): number
		local exact = state.Stars / Pass.starsPerTier
		local tier = Pass.tierOf(state.Stars)
		local from = if tier == 0 then 0 else centers[tier]
		local to = centers[math.min(tier + 1, Pass.tiers)]
		return from + (to - from) * math.clamp(exact - tier, 0, 1)
	end
	local function layout()
		-- Taille sans le petit « pop » d'ouverture (UIScale).
		local h = math.floor(scroller.AbsoluteSize.Y / math.max(windowScale.Scale, 0.1) * rows)
		if h < 10 then
			return
		end
		local x = 0
		for tier, column in columns do
			local width = math.floor(h * (if Pass.isBig(tier) then COLUMN_BIG else COLUMN))
			column.Position = UDim2.fromOffset(x, 0)
			column.Size = UDim2.fromOffset(width, h)
			centers[tier] = x + width / 2
			x += width
		end
		scroller.CanvasSize = UDim2.fromOffset(x + 8, 0)
		rail.Position = UDim2.fromOffset(0, h * LINE_Y)
		rail.Size = UDim2.fromOffset(centers[Pass.tiers], math.floor(h * 0.05))
		railFill.Size = UDim2.new(0, fillWidth(), 1, 0)
	end
	layout()
	scroller:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout)

	-- Flèches pour parcourir la piste sans molette.
	for _, side in { -1, 1 } do
		local arrow =
			Cartoon.button(track, if side < 0 then "Back" else "Next", if side < 0 then "<" else ">", yellow, 30)
		arrow.AnchorPoint = Vector2.new(0.5, 0.5)
		arrow.SizeConstraint = Enum.SizeConstraint.RelativeYY
		place(arrow, if side < 0 then labelW + 0.012 else 0.985, LINE_Y * rows, 0.13, 0.13)
		arrow.ZIndex = 4
		arrow.Activated:Connect(function()
			local reach = scroller.AbsoluteCanvasSize.X - scroller.AbsoluteSize.X
			local x =
				math.clamp(scroller.CanvasPosition.X + side * scroller.AbsoluteSize.X * 0.7, 0, math.max(reach, 0))
			TweenService:Create(
				scroller,
				TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
				{ CanvasPosition = Vector2.new(x, 0) }
			):Play()
		end)
	end

	local function onScreen(card: Card): boolean
		local left = card.button.AbsolutePosition.X
		local from = scroller.AbsolutePosition.X
		return left + card.button.AbsoluteSize.X > from and left < from + scroller.AbsoluteSize.X
	end

	local confirmUntil = 0
	local function ended(): boolean
		return workspace:GetServerTimeNow() >= Pass.endDay * 86400
	end
	local function drawBuy()
		local coins = wallet(player)
		local owned = state.Gold
		local confirming = os.clock() < confirmUntil
		perksLabel.Text = if owned then T.GoldOwned else T.GoldPass
		perksLock.Visible = not owned
		perksCheck.Visible = owned
		buy.Visible = owned or not ended()
		price.Visible = not owned
		local text = T.GoldPass
		local pair = PassArt.GOLD
		if owned then
			text, pair = T.GoldOwned, Cartoon.VIOLET
		elseif coins < Pass.price then
			text, pair = T.NotEnough, Cartoon.GREY
			if CoinOffer.ready() then
				text, pair = Texts.ShopGetCoins, Cartoon.YELLOW
			end
		elseif confirming then
			text, pair = T.Confirm, Cartoon.GREEN
		end
		Cartoon.paint(buy, pair, true)
		buyLabel.Text = text
		buyLabel.TextWrapped = true
		place(buyLabel, 0.62, if price.Visible then 0.28 else 0.44, 0.66, if price.Visible then 0.38 else 0.6)
		Juice.enable(buy, not owned and (coins >= Pass.price or CoinOffer.ready()))
	end

	local function tick()
		daily.tick()
		local left = Pass.endDay * 86400 - workspace:GetServerTimeNow()
		local season = string.format(T.Season, Pass.season) .. "  ·  "
		if left <= 0 then
			seasonText.Text = T.Ended
		elseif left < 86400 then
			seasonText.Text = season .. string.format(T.HoursLeft, math.ceil(left / 3600))
		else
			seasonText.Text = season .. string.format(T.DaysLeft, math.ceil(left / 86400))
		end
	end

	local function badges()
		local passReady, dailyReady = ready(state), DailyTab.ready()
		tabBadges.Track(passReady)
		tabBadges.Daily(dailyReady)
		setOpenBadge(passReady + dailyReady)
		return passReady
	end

	local function redraw()
		local before = state
		state = read(player)
		local count = badges()
		if not opened then
			return
		end
		local tier = Pass.tierOf(state.Stars)
		local maxed = tier >= Pass.tiers
		medalText.Text = tostring(tier)
		tierText.Text = string.format(T.Tier, tier)
		local inTier = state.Stars - tier * Pass.starsPerTier
		barText.Text = if maxed then T.Max else string.format(T.Stars, inTier, Pass.starsPerTier)
		local share = if maxed then 1 else inTier / Pass.starsPerTier
		barFill.Visible = share > 0
		local slow = TweenInfo.new(0.6, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		TweenService:Create(barFill, slow, { Size = UDim2.fromScale(math.max(share, 0.08), 1) }):Play()
		if #centers > 0 then
			TweenService:Create(railFill, slow, { Size = UDim2.new(0, fillWidth(), 1, 0) }):Play()
		end
		counter.sync()
		claimAll.Visible = count > 0
		Cartoon.setText(claimAll, string.format(T.ClaimAll, count))
		drawBuy()
		for i, node in nodes do
			Cartoon.paint(node, if i <= tier then yellow else Cartoon.ROW, true)
			local ring = node:FindFirstChildOfClass("UIStroke")
			if ring then
				ring.Color = if i == tier then WHITE else Cartoon.INK
			end
		end

		-- Ce qui vient de changer se fête : cases prises, puis voie Or qui s'allume de gauche à droite.
		local bought = state.Gold and not before.Gold and before.Season == state.Season
		if bought then
			Juice.say("UiBuy")
			Juice.cascade(chips) -- les avantages viennent de s'allumer
		end
		local wave = 0
		local coins, prize, source = 0, nil :: Card?, nil :: GuiObject? -- tout ce qui vient d'être pris, en une seule fête
		for _, card in cards do
			local key = Pass.key(card.tier, card.gold)
			local taken = state.Claimed[key] and not before.Claimed[key] and before.Season == state.Season
			card.update(state, ownedList(player))
			if taken then
				if card.aura then
					prize = card
				else
					coins += (Pass.reward(card.tier, card.gold) :: Pass.Reward).coins
				end
			end
			if onScreen(card) then
				if taken then
					source = card.button
				elseif bought and card.gold then
					wave += 1
					local flash = box(card.button, "Flash")
					flash.BackgroundTransparency = 0
					flash.BackgroundColor3 = WHITE
					flash.Size = UDim2.fromScale(1, 1)
					flash.ZIndex = 6
					Cartoon.corner(flash, UDim.new(0, if compact then 9 else 16))
					local tween = TweenService:Create(
						flash,
						TweenInfo.new(0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, 0, false, wave * 0.07),
						{ BackgroundTransparency = 1 }
					)
					tween.Completed:Once(function()
						flash:Destroy()
					end)
					tween:Play()
				end
			end
		end
		if coins > 0 or prize then
			local item = prize and Catalog.byId[(Pass.reward(prize.tier, prize.gold) :: Pass.Reward).item or ""]
			Reward.show(fx, source or claimAll, counter, {
				coins = coins,
				item = if item
					then {
						name = item.name,
						sprite = if item.rarity == "Legendary" then XPBar.CROWN else XPBar.STAR,
						colors = if (prize :: Card).gold then PassArt.GOLD else FREE_BIG,
					}
					else nil,
			})
		end
		daily.update()
	end

	-- Avantage ou case Or touchés sans le passe Or : le bouton d'achat rebondit pour montrer où l'obtenir.
	local function showBuy()
		Juice.say("UiNope")
		buyScale.Scale = 1.15
		TweenService
			:Create(buyScale, TweenInfo.new(0.5, Enum.EasingStyle.Bounce, Enum.EasingDirection.Out), { Scale = 1 })
			:Play()
	end
	perks.Activated:Connect(function()
		if not state.Gold then
			showBuy()
		end
	end)
	for _, card in cards do
		card.button.Activated:Connect(function()
			if card.claimable then
				Net.fireServer("ClaimPass", card.tier, card.gold)
			elseif card.gold and not state.Gold then
				showBuy()
			else
				Juice.say("UiNope") -- pas encore atteinte, ou déjà prise
			end
		end)
	end
	claimAll.Activated:Connect(function()
		Net.fireServer("ClaimPassAll")
	end)
	buy.Activated:Connect(function()
		if state.Gold or ended() then
			return
		end
		if wallet(player) < Pass.price then
			CoinOffer.open(T.GoldPass, Pass.price, function()
				return buy
			end)
			return
		end
		if os.clock() < confirmUntil then
			confirmUntil = 0
			Net.fireServer("BuyPass")
		else
			-- 1er appui : demande confirmation, qui retombe seule après quelques secondes.
			confirmUntil = os.clock() + CONFIRM_TIME
			task.delay(CONFIRM_TIME + 0.05, drawBuy)
		end
		drawBuy()
	end)

	local function showTab(id: string)
		trackPage.Visible = id == "Track"
		dailyPage.Visible = id == "Daily"
		title.Text = (if id == "Track" then T.Title else Texts.Daily.Title) .. Texts.TitleMark
		for name, b in tabs do
			local on = name == id
			local label = b:FindFirstChild("Label") :: TextLabel
			label.TextColor3 = if on then WHITE else Cartoon.MUTED
			Cartoon.paint(b, if on then Cartoon.VIOLET else Cartoon.ROW, true)
		end
		local cells: { GuiObject } = {} -- cases autour du palier atteint, ou défis
		if trackPage.Visible then
			local tier = Pass.tierOf(state.Stars)
			for _, card in cards do
				if math.abs(card.tier - tier) <= NEAR then
					table.insert(cells, card.button)
				end
			end
		else
			for _, difficulty in Daily.difficulties do
				table.insert(cells, dailyPage:FindFirstChild(difficulty) :: GuiObject)
			end
		end
		Juice.cascade(cells)
	end
	for id, b in tabs do
		b.Activated:Connect(function()
			showTab(id)
		end)
	end

	-- Fenêtre ouverte : ce qui est à prendre respire, les rayons tournent. Une seule boucle, coupée à la fermeture.
	local animation: RBXScriptConnection? = nil
	local function animate()
		local clock, second = 0, 0
		animation = RunService.RenderStepped:Connect(function(dt)
			clock += dt
			if math.floor(clock) ~= second then
				second = math.floor(clock)
				tick()
			end
			if not trackPage.Visible then
				return
			end
			halo.Rotation = clock * 20 % 360
			local pulse = 0.5 + 0.5 * math.sin(clock * 5)
			for _, card in cards do
				if card.claimable then
					card.border.Color = yellow[1]:Lerp(WHITE, pulse)
					card.glow.Rotation = clock * 30 % 360
				end
			end
		end)
	end

	-- La piste suit l'agrandissement de la fenêtre : calée une seule fois, elle serait coupée à la taille du début.
	local aim: number? = nil
	windowScale:GetPropertyChangedSignal("Scale"):Connect(function()
		if aim then
			scroller.CanvasPosition = Vector2.new(aim * windowScale.Scale, 0)
			if windowScale.Scale == 1 then
				aim = nil
			end
		end
	end)

	local release: (() -> ())? = nil
	local function setOpen(visible: boolean)
		if opened == visible then
			return
		end
		opened = visible
		if visible then
			window.Visible = true -- avant de dessiner : la taille des cases se mesure
		else
			CoinOffer.close()
			animateWindow(false)
		end
		openButton.Visible = not visible
		if visible then
			release = Freeze.hold("PassOpen", function()
				setOpen(false)
			end, window)
			confirmUntil = 0
			counter.sync(true)
			showTab("Track")
			redraw()
			tick()
			animate()
			-- Le palier atteint au milieu de la piste.
			local x = (centers[math.max(Pass.tierOf(state.Stars), 1)] or 0) - scroller.AbsoluteSize.X / 2
			aim = math.max(x, 0)
			animateWindow(true)
		else
			local chosen = GuiService.SelectedObject
			if chosen and chosen:IsDescendantOf(window) then
				GuiService.SelectedObject = nil -- manette : ne pas rester sur un bouton invisible
			end
			if animation then
				animation:Disconnect()
				animation = nil
			end
			fx:ClearAllChildren()
			if release then
				release()
				release = nil
			end
		end
	end
	openButton.Activated:Connect(function()
		setOpen(true)
	end)
	close.Activated:Connect(function()
		setOpen(false)
	end)
	backdrop.Activated:Connect(function()
		setOpen(false)
	end)

	RobuxOffers.changed.connect(drawBuy) -- les paquets de pièces en vente sont connus
	-- Une récompense change plusieurs attributs à la fois : un seul redessin pour tous.
	local queued = false
	for _, name in { "Pass", "Wallet", "Challenges", "Weekly", "Owned" } do
		player:GetAttributeChangedSignal(name):Connect(function()
			if not queued then
				queued = true
				task.defer(function()
					queued = false
					redraw()
				end)
			end
		end)
	end
	redraw()
end

return PassMenu
