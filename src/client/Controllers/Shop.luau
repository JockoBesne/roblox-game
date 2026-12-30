--!strict
-- Hub : fenêtre de la boutique en pièces (#159, GAME.md section 9), style cartoon de la maquette Figma (Controllers/Cartoon) :
-- bandeau (titre, pièces, fermer), onglets de catégorie à gauche, filtres par rareté, grille de cartes et, à droite, l'aperçu
-- de l'objet choisi (le vrai personnage qui porte l'objet, rareté, description, prix, bouton). Ouverte en parlant au vendeur
-- (Workspace.Hub.Shop.Seller) ou par le bouton SHOP à gauche de l'écran. Fenêtre ouverte : le joueur ne bouge plus.
-- Le client demande (Buy, Equip, Unequip), le serveur décide (Systems/Shop) : l'écran se redessine seulement quand
-- les attributs Wallet, Owned et Equipped du joueur changent, jamais en supposant que la demande a marché.
-- Vente en Robux (Shared/Robux) : onglet des offres (lots, pièces, game pass), et objets vendus seuls dans leur catégorie. Le
-- bouton ouvre la fenêtre d'achat de Roblox ; le serveur donne l'achat (Systems/Purchases). Prix lus sur Roblox.
-- Onglet CHESTS (#172) : les coffres (Catalog.chests). Un coffre choisi : son affiche et ses chances (Util/ChestOdds) à la place
-- du sosie. OpenChest demande l'achat ; le serveur tire et lance l'ouverture (Controllers/ChestOpening). Coffre en Robux :
-- comme une offre. Onglet caché là où le hasard payant est interdit (attribut ChestsAllowed).
-- Image de la carte : mini-film de l'objet (Controllers/ItemFilms) ou affiche du coffre (IMAGES), par-dessus un dessin
-- (DRAWINGS) sur des rayons de la couleur de sa rareté.
-- Aperçu : un sosie du personnage, vu à travers un trou de la fenêtre ou en plein écran (Controllers/CharacterStage),
-- rejoue l'objet choisi en boucle.

local ContentProvider = game:GetService("ContentProvider")
local HttpService = game:GetService("HttpService")
local MarketplaceService = game:GetService("MarketplaceService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Badge = require(script.Parent.Badge)
local Cartoon = require(script.Parent.Cartoon)
local Catalog = require(ReplicatedStorage.Shared.Catalog)
local CharacterStage = require(script.Parent.CharacterStage)
local Freeze = require(script.Parent.Freeze)
local HubButtons = require(script.Parent.HubButtons)
local ItemFilms = require(script.Parent.ItemFilms)
local Juice = require(script.Parent.Juice)
local Reward = require(script.Parent.Reward)
local Settings = require(script.Parent.Settings)
local ChestOdds = require(ReplicatedStorage.Shared.Util.ChestOdds)
local Daily = require(ReplicatedStorage.Shared.Daily)
local Equipped = require(ReplicatedStorage.Shared.Util.Equipped)
local Net = require(ReplicatedStorage.Shared.Net)
local Robux = require(ReplicatedStorage.Shared.Robux)
local Texts = require(ReplicatedStorage.Shared.Texts)
local XPBar = require(script.Parent.XPBar)

-- Affiches des coffres (art/coffres), par id.
local IMAGES: { [string]: string } = {
	CommonChest = "rbxassetid://112276591785459",
	RareChest = "rbxassetid://101679545326369",
	EpicChest = "rbxassetid://93468397337904",
	LegendaryChest = "rbxassetid://116719638976373",
}
-- Couleur de chaque rareté (cartes, filtres, étiquettes) : dégradé clair → foncé.
local RARITY: { [Catalog.Rarity]: Cartoon.Pair } = {
	Common = Cartoon.GREEN,
	Rare = Cartoon.BLUE,
	Epic = Cartoon.VIOLET,
	Legendary = { Color3.fromHex("ffc23d"), Color3.fromHex("ff7a1f") },
	Mythic = { Color3.fromHex("ff4a45"), Color3.fromHex("7d0a1c") }, -- comme le coffre mythique (ChestOpening)
}
-- Couleur de l'onglet de chaque catégorie (maquette Figma).
local TAB: { [string]: Cartoon.Pair } = {
	Trails = Cartoon.BLUE,
	Auras = Cartoon.VIOLET,
	Figures = Cartoon.GREEN,
	Emotes = Cartoon.RED,
	Chests = { Color3.fromHex("ffc23d"), Color3.fromHex("ff7a1f") },
	Offers = Cartoon.YELLOW,
}
-- Dessin d'un objet sans photo, selon sa catégorie (lots et pièces : PACKS, plus bas).
local DRAWINGS: { [string]: { number } } = {
	Trails = XPBar.COMET,
	Auras = XPBar.EMBER,
	Figures = XPBar.SWIRL,
	Emotes = XPBar.NOTE,
}
-- Lots et pièces : leur case dans la planche (art/monnaie/paquets.png, 3 x 2) et leur couleur, plus riche à chaque palier.
local PACKS_SHEET, PACKS_CELL = "rbxassetid://109030524828101", 320 -- px
local PACKS: { [string]: { cell: Vector2, rarity: Catalog.Rarity } } = {
	Coins1000 = { cell = Vector2.new(0, 0), rarity = "Common" },
	Coins5000 = { cell = Vector2.new(1, 0), rarity = "Rare" },
	Coins15000 = { cell = Vector2.new(2, 0), rarity = "Epic" },
	CoinPass = { cell = Vector2.new(0, 1), rarity = "Legendary" },
	Welcome = { cell = Vector2.new(1, 1), rarity = "Rare" },
	EpicPack = { cell = Vector2.new(2, 1), rarity = "Epic" },
}
local OFFERS = "Offers" -- onglet des offres en Robux
local CHESTS = "Chests" -- onglet des coffres
local COIN_PASS = "CoinPass"
local ROBUX = utf8.char(0xE002) -- symbole Robux des polices de Roblox

-- Carte d'une offre qui n'est pas un objet du catalogue seul (lot, pièces, game pass) : même forme qu'un objet.
local function offerItem(id: string, rarity: Catalog.Rarity): Catalog.Item
	return {
		id = id,
		name = (Texts.ShopOffers :: any)[id].Name,
		category = OFFERS :: any,
		rarity = rarity,
		price = math.huge,
	}
end
-- Carte d'un coffre : même forme qu'un objet.
local function chestItem(chest: Catalog.Chest): Catalog.Item
	return {
		id = chest.id,
		name = (Texts.ShopChests :: any)[chest.id],
		category = CHESTS :: any,
		rarity = chest.rarity,
		price = chest.price or math.huge,
	}
end
local DIM = 0.4 -- transparence d'un onglet ou d'un filtre inactif

local CONFIRM_TIME = 3 -- secondes pendant lesquelles CONFIRM? attend le 2e appui
local BUYING_WAIT = 60 -- secondes : au plus, entre un paiement en Robux et l'arrivée de l'objet

-- RARITY, rarityTag, wallet et open servent aussi au vestiaire (Controllers/Profile).
local Shop = { Place = "Hub", RARITY = RARITY } -- hub seulement (Shared/Bootstrap)

-- Ouvre la boutique. Remplie par start().
function Shop.open(_category: Catalog.Category?) end

local function box(parent: Instance, name: string, color: Color3, transparency: number): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.BackgroundColor3 = color
	f.BackgroundTransparency = transparency
	f.BorderSizePixel = 0
	f.Parent = parent
	return f
end

local function place(gui: GuiObject, x: number, y: number, w: number, h: number)
	gui.Position = UDim2.fromScale(x, y)
	gui.Size = UDim2.fromScale(w, h)
end

local function keepRatio(gui: GuiObject, ratio: number)
	local c = Instance.new("UIAspectRatioConstraint")
	c.AspectRatio = ratio
	c.Parent = gui
end

-- Onglet ou filtre inactif : plus pâle et droit ; actif : plein et un peu penché.
local function setActive(gui: GuiObject, active: boolean)
	local paint = gui:FindFirstChild("Paint") :: UIGradient?
	if paint then
		paint.Transparency = NumberSequence.new(if active then 0 else DIM)
		local glass = gui:FindFirstChild("Glass")
		if glass then
			glass:SetAttribute("Dull", not active)
		end
	end
	gui.Rotation = if active then -3 else 0
end

-- Pastille de rareté : mot blanc contouré sur la couleur de la rareté.
function Shop.rarityTag(parent: Instance, rarity: Catalog.Rarity): Frame
	local tag = box(parent, "Rarity", Color3.new(1, 1, 1), 0)
	Cartoon.paint(tag, RARITY[rarity], true)
	Cartoon.corner(tag, UDim.new(0.3, 0))
	Cartoon.outline(tag, 2)
	local word = Cartoon.label(tag, "Word", Texts.ShopRarities[rarity], 14, nil, 1.5)
	place(word, 0.08, 0.12, 0.84, 0.7)
	return tag
end

-- Ids possédés (attribut Owned, JSON : liste d'ids). Une valeur abîmée compte comme « rien ».
local function owned(player: Player): { [string]: boolean }
	local result: { [string]: boolean } = {}
	local raw = player:GetAttribute("Owned")
	local ok, list = pcall(HttpService.JSONDecode, HttpService, if typeof(raw) == "string" then raw else "[]")
	if ok and typeof(list) == "table" then
		for _, id in list do
			if typeof(id) == "string" then
				result[id] = true
			end
		end
	end
	return result
end

-- 13.9, ou 13,9 selon la langue.
local function decimal(value: number): string
	return (string.format("%.4g", value):gsub("%.", Texts.DecimalSeparator))
end

-- Chance de chaque objet d'un coffre, à lire avant l'achat (règles Roblox). Dans une rareté, tous ont la même chance.
local function oddsDetails(chest: Catalog.Chest, rows: { ChestOdds.Row }, pityRows: { ChestOdds.Row }?): string
	local lines = {}
	for _, row in rows do
		local names = {}
		for _, item in row.items do
			table.insert(names, item.name)
		end
		local color = RARITY[row.rarity][1]:ToHex()
		table.insert(lines, `<font color="#{color}">{Texts.ShopRarities[row.rarity]}  {decimal(row.chance)}%</font>`)
		if #names > 0 then
			table.insert(lines, Texts.ShopOddsEach:format(decimal(row.chance / #names)))
			table.insert(lines, table.concat(names, ", "))
		else
			table.insert(lines, Texts.ShopOddsRefund:format(chest.refund))
		end
		table.insert(lines, "")
	end
	if chest.pity and pityRows then
		table.insert(lines, Texts.ShopOddsPity:format(chest.pity.after))
		for _, row in pityRows do
			local color = RARITY[row.rarity][1]:ToHex()
			table.insert(
				lines,
				`<font color="#{color}">{Texts.ShopRarities[row.rarity]}  {decimal(row.chance)}%</font>  {Texts.ShopOddsEach:format(
					decimal(row.chance / #row.items)
				)}`
			)
		end
		table.insert(lines, "")
	end
	table.insert(lines, Texts.ShopOddsRounded)
	return table.concat(lines, "\n")
end

-- Coffres du joueur (attribut Chests) : violets d'affilée sans gros lot, coffres en pièces ouverts aujourd'hui.
local function chestState(player: Player): (number, number)
	local raw = player:GetAttribute("Chests")
	local ok, state = pcall(HttpService.JSONDecode, HttpService, if typeof(raw) == "string" then raw else "")
	if not ok or typeof(state) ~= "table" then
		return 0, 0
	end
	return state.Streak, if state.Day == Daily.day(workspace:GetServerTimeNow()) then state.Count else 0
end

-- Première visite (attribut FirstSeen) : durée de l'offre de bienvenue.
local function firstSeen(player: Player): number
	local value = player:GetAttribute("FirstSeen")
	return if typeof(value) == "number" then value else 0
end

function Shop.wallet(player: Player): number
	local value = player:GetAttribute("Wallet")
	return if typeof(value) == "number" and value == value then value else 0
end

function Shop.start()
	local player = Players.LocalPlayer
	while workspace.CurrentCamera.ViewportSize.Y <= 1 do -- les premières images, la taille vaut 1 × 1
		task.wait()
	end
	-- ponytail: mise en page choisie une fois (téléphone en paysage ou non) ; la recalculer si on gère la rotation.
	local compact = workspace.CurrentCamera.ViewportSize.Y < 500
	local columns = if compact then 2 else 3

	local gui = Instance.new("ScreenGui")
	gui.Name = "Shop"
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Global -- le voile (-1) et le fond (0) passent sous tout le reste
	gui.DisplayOrder = 12 -- au-dessus du porte-monnaie et du HUD du hub, sous les récaps
	gui.Parent = player:WaitForChild("PlayerGui")

	-- Affiches des coffres téléchargées d'avance : la boutique s'ouvre dessus, même avec une connexion lente.
	local photos: { Instance } = {}
	for _, id in IMAGES do
		local photo = Instance.new("ImageLabel")
		photo.Image = id
		table.insert(photos, photo)
	end
	task.spawn(ContentProvider.PreloadAsync, ContentProvider, photos)
	task.spawn(ItemFilms.preload)

	local openButton = HubButtons.new(gui, "Shop", Texts.ShopTitle, Cartoon.YELLOW, compact)

	-- Voile plein écran derrière la fenêtre : un clic à côté ne lance pas de figure et ferme la boutique.
	local backdrop = Instance.new("TextButton")
	backdrop.Name = "Backdrop"
	backdrop.Text = ""
	backdrop.AutoButtonColor = false
	backdrop.BackgroundTransparency = 1 -- il capte les clics ; le sombre vient des morceaux « Dim », plus bas
	backdrop.Size = UDim2.new(1, 0, 1, 60)
	backdrop.Position = UDim2.fromOffset(0, -60) -- remonte sous la barre de Roblox
	backdrop.Visible = false
	backdrop.ZIndex = -1 -- sous le fond de la fenêtre : un clic dans la fenêtre ne la ferme pas
	backdrop.Parent = gui

	local radius = if compact then 14 else 24
	local window = box(gui, "Window", Color3.new(1, 1, 1), 1) -- fond en morceaux autour du cadre de l'aperçu, plus bas
	window.AnchorPoint = Vector2.new(0.5, 0.5)
	window.Position = UDim2.fromScale(0.5, 0.5)
	window.Size = if compact then UDim2.fromScale(0.94, 0.92) else UDim2.fromScale(0.9, 0.86)
	window.Visible = false
	window.Active = true -- les touchers sur la fenêtre ne passent pas aux boutons dessous (dash, figure)
	Cartoon.corner(window, UDim.new(0, radius))
	Cartoon.outline(window, if compact then 3 else 5)
	if not compact then
		keepRatio(window, 1180 / 650) -- proportions de la maquette Figma
		local limit = Instance.new("UISizeConstraint")
		limit.MaxSize = Vector2.new(1300, 716)
		limit.Parent = window
	end
	local windowScale = Instance.new("UIScale") -- animé par Juice ; sizeCells en a besoin
	windowScale.Parent = window
	local animate = Juice.window(window, backdrop)
	local opened = false -- pendant la fermeture, window.Visible reste vrai

	-- Bandeau jaune : titre, pièces ; le bouton fermer rouge dépasse du coin.
	local headerH = if compact then 0.15 else 0.13
	local header = Cartoon.header(window, headerH, radius)

	HubButtons.title(header, "Shop", Texts.ShopTitle .. Texts.TitleMark, 0.49)

	local purse = box(header, "Coins", Color3.new(1, 1, 1), 0)
	purse.AnchorPoint = Vector2.new(1, 0.5)
	place(purse, 0.93, 0.5, if compact then 0.17 else 0.12, 0.56)
	Cartoon.paint(purse, Cartoon.ROW, true)
	Cartoon.corner(purse, UDim.new(0.3, 0))
	Cartoon.outline(purse, 3)
	local purseCoin = Cartoon.coin(purse, purse.ZIndex + 1)
	purseCoin.AnchorPoint = Vector2.new(0, 0.5)
	place(purseCoin, 0.05, 0.45, 0.95, 0.95)
	local purseText = Cartoon.label(purse, "Amount", "0", 26, Cartoon.YELLOW[1])
	place(purseText, 0.36, 0.16, 0.58, 0.6)
	local counter = Reward.purse(purse, purseText, function()
		return Shop.wallet(player)
	end)

	local close = Cartoon.button(window, "Close", "X", Cartoon.RED, 30)
	close.AnchorPoint = Vector2.new(0.5, 0.5)
	close.SizeConstraint = Enum.SizeConstraint.RelativeYY
	close.Position = UDim2.new(1, -6, 0, 6)
	close.Size = UDim2.fromScale(headerH * 0.62, headerH * 0.62)
	close.Modal = true -- libère la souris tant que la boutique est ouverte (caméra libre, première personne)

	-- Corps : onglets à gauche, catalogue au milieu, aperçu à droite.
	local bodyY = headerH + (if compact then 0.03 else 0.035)
	local bodyH = 0.965 - bodyY
	local sideX, sideW = 0.02, if compact then 0.17 else 0.14
	local tabs = box(window, "Tabs", Color3.new(), 1)
	place(tabs, sideX, bodyY, sideW, bodyH)
	local tabLayout = Instance.new("UIListLayout")
	tabLayout.Padding = UDim.new(0.025, 0)
	tabLayout.SortOrder = Enum.SortOrder.LayoutOrder
	tabLayout.Parent = tabs

	local catX = sideX + sideW + 0.02
	local catW = if compact then 0.44 else 0.47
	local catalog = box(window, "Catalog", Color3.new(), 1)
	place(catalog, catX, bodyY, catW, bodyH)

	local filtersH = if compact then 0.12 else 0.09
	local filters = box(catalog, "Filters", Color3.new(), 1)
	place(filters, 0, 0, 1, filtersH)
	local filterLayout = Instance.new("UIListLayout")
	filterLayout.FillDirection = Enum.FillDirection.Horizontal
	filterLayout.Padding = UDim.new(0.012, 0)
	filterLayout.SortOrder = Enum.SortOrder.LayoutOrder
	filterLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	filterLayout.Parent = filters

	local grid = Instance.new("ScrollingFrame")
	grid.Name = "Items"
	grid.BackgroundTransparency = 1
	grid.BorderSizePixel = 0
	local gridY = filtersH + 0.03
	place(grid, 0, gridY, 1, 1 - gridY)
	grid.AutomaticCanvasSize = Enum.AutomaticSize.Y
	grid.CanvasSize = UDim2.new()
	grid.ScrollBarThickness = 6
	grid.ScrollBarImageColor3 = Cartoon.YELLOW[1]
	grid.ScrollingDirection = Enum.ScrollingDirection.Y
	grid.Parent = catalog
	local gridPad = Instance.new("UIPadding")
	gridPad.PaddingTop = UDim.new(0, 18) -- place pour les étiquettes de rareté qui dépassent des cartes
	gridPad.PaddingLeft = UDim.new(0, 12)
	gridPad.PaddingRight = UDim.new(0, 12)
	gridPad.PaddingBottom = UDim.new(0, 8)
	gridPad.Parent = grid
	local gridLayout = Instance.new("UIGridLayout")
	gridLayout.SortOrder = Enum.SortOrder.LayoutOrder
	gridLayout.Parent = grid
	-- Cartes aux proportions de la maquette (190 × 220), calculées en pixels sur la largeur de la grille.
	local function sizeCells()
		-- Marges et barre de défilement, avec du jeu. Mesuré en taille normale : pendant l'ouverture, la fenêtre est réduite.
		local width = grid.AbsoluteSize.X / windowScale.Scale - 26
		local cell = math.floor((width - 14 * (columns - 1)) / columns)
		gridLayout.CellPadding = UDim2.fromOffset(14, 16)
		gridLayout.CellSize = UDim2.fromOffset(cell, math.floor(cell * (if compact then 1.1 else 220 / 190)))
	end
	sizeCells()
	grid:GetPropertyChangedSignal("AbsoluteSize"):Connect(sizeCells)

	-- Aperçu de l'objet choisi.
	local previewX = catX + catW + 0.02
	local preview = box(window, "Preview", Color3.new(), 1) -- le fond vient des morceaux de la fenêtre
	place(preview, previewX, bodyY, 0.975 - previewX, bodyH)
	Cartoon.corner(preview, UDim.new(0, if compact then 10 else 18))
	Cartoon.outline(preview, 3)
	local stageY = 0.03
	local stageH = if compact then 0.46 else 0.52
	-- Trou : on y voit le jeu. Un bouton invisible, pas un Frame : Active n'empêche pas le clic d'atteindre le voile
	-- derrière, qui fermait la boutique.
	local stage = Instance.new("TextButton")
	stage.Name = "Stage"
	stage.Text = ""
	stage.AutoButtonColor = false
	stage.Selectable = false -- la manette ne doit pas s’arrêter dessus
	stage.BackgroundTransparency = 1
	stage.BorderSizePixel = 0
	stage.Parent = preview
	place(stage, 0.04, stageY, 0.92, stageH)
	Cartoon.outline(stage, 3)
	local dragHint = box(stage, "DragHint", Color3.new(1, 1, 1), 0)
	dragHint.AnchorPoint = Vector2.new(0.5, 1)
	place(dragHint, 0.5, 0.95, 0.7, if compact then 0.14 else 0.1)
	Cartoon.paint(dragHint, Cartoon.WHITE)
	Cartoon.corner(dragHint, UDim.new(0.3, 0))
	Cartoon.outline(dragHint, 2)
	local dragText = Cartoon.label(dragHint, "Text", Texts.ShopDrag, 14, Cartoon.WINDOW[1], 0)
	place(dragText, 0.05, 0.15, 0.9, 0.7)

	-- Fond de la fenêtre et jeu assombri, troués à la place de l'aperçu.
	local pw = 0.975 - previewX
	CharacterStage.surround(
		window,
		Rect.new(previewX + 0.04 * pw, bodyY + stageY * bodyH, previewX + 0.96 * pw, bodyY + (stageY + stageH) * bodyH),
		radius
	)
	local character = CharacterStage.new(stage)

	local infoY = stageY + stageH + 0.03
	local itemName = Cartoon.label(preview, "Name", "", 34, nil, 3)
	place(itemName, 0.05, infoY, 0.9, if compact then 0.1 else 0.08)
	local tagHolder = box(preview, "TagHolder", Color3.new(), 1)
	tagHolder.AnchorPoint = Vector2.new(0.5, 0)
	place(tagHolder, 0.5, infoY + (if compact then 0.11 else 0.09), 0.36, if compact then 0.07 else 0.055)
	local description = Cartoon.label(preview, "Description", "", 16, Cartoon.MUTED, 0)
	description.TextWrapped = true
	place(description, 0.06, infoY + (if compact then 0.19 else 0.16), 0.88, if compact then 0.09 else 0.08)
	local action = Cartoon.button(preview, "Action", "", Cartoon.GREEN, 38)
	place(action, 0.08, if compact then 0.85 else 0.86, 0.84, if compact then 0.12 else 0.1)
	local actionCoin = Cartoon.coin(action, action.ZIndex + 1)
	actionCoin.AnchorPoint = Vector2.new(0, 0.5)
	place(actionCoin, 0.05, 0.43, 0.8, 0.8)

	-- Coffre choisi : posé sur le trou du personnage et ses textes, au-dessus du bouton.
	local chestPanel = box(preview, "Chest", Cartoon.WINDOW[1]:Lerp(Cartoon.WINDOW[2], 0.5), 0)
	chestPanel.Position = UDim2.new(0.04, -2, stageY, -2)
	chestPanel.Size = UDim2.new(0.92, 4, 0.81, 4)
	local photoH, oddsH = if compact then 0.2 else 0.36, if compact then 0.13 else 0.09
	local chestPhoto = Instance.new("ImageLabel")
	chestPhoto.Name = "Photo"
	chestPhoto.BackgroundTransparency = 1
	chestPhoto.ScaleType = Enum.ScaleType.Crop
	chestPhoto.Parent = chestPanel
	place(chestPhoto, 0.01, 0.01, 0.98, photoH)
	Cartoon.corner(chestPhoto, UDim.new(0, if compact then 8 else 14))
	Cartoon.outline(chestPhoto, 3)
	local chestStreak = Cartoon.label(chestPanel, "Streak", "", 18, Cartoon.YELLOW[1], 3) -- garantie du violet, sur la photo
	place(chestStreak, 0.04, photoH - 0.07, 0.92, 0.07)
	local chestName = Cartoon.label(chestPanel, "Name", "", 32, nil, 3)
	place(chestName, 0.03, photoH + 0.025, 0.94, 0.09)
	local oddsY = photoH + 0.13
	local oddsTitle = Cartoon.label(chestPanel, "OddsTitle", Texts.ShopOdds, 20, Cartoon.YELLOW[1])
	oddsTitle.TextXAlignment = Enum.TextXAlignment.Left
	place(oddsTitle, 0.03, oddsY + 0.01, 0.54, oddsH - 0.02)
	local oddsButton = Cartoon.button(chestPanel, "Details", "", Cartoon.BLUE, 16)
	place(oddsButton, 0.62, oddsY, 0.36, oddsH)
	local oddsRows = box(chestPanel, "Rows", Color3.new(), 1)
	place(oddsRows, 0.02, oddsY + oddsH + 0.02, 0.96, 0.97 - oddsY - oddsH)
	local oddsList = Instance.new("ScrollingFrame")
	oddsList.Name = "List"
	oddsList.BackgroundTransparency = 1
	oddsList.BorderSizePixel = 0
	oddsList.Position, oddsList.Size = oddsRows.Position, oddsRows.Size
	oddsList.AutomaticCanvasSize = Enum.AutomaticSize.Y
	oddsList.CanvasSize = UDim2.new()
	oddsList.ScrollBarThickness = 6
	oddsList.ScrollBarImageColor3 = Cartoon.YELLOW[1]
	oddsList.ScrollingDirection = Enum.ScrollingDirection.Y
	oddsList.Parent = chestPanel
	local oddsText = Instance.new("TextLabel")
	oddsText.Name = "Text"
	oddsText.BackgroundTransparency = 1
	oddsText.AutomaticSize = Enum.AutomaticSize.Y
	oddsText.Size = UDim2.new(1, -10, 0, 0) -- place de la barre de défilement
	oddsText.FontFace = Cartoon.FONT
	oddsText.TextSize = if compact then 12 else 15
	oddsText.TextColor3 = Cartoon.MUTED
	oddsText.TextWrapped = true
	oddsText.TextXAlignment = Enum.TextXAlignment.Left
	oddsText.RichText = true
	oddsText.Parent = oddsList
	local details = false -- la chance de chaque objet, à la place des raretés

	local function drawChest(chest: Catalog.Chest)
		local mine = owned(player)
		local streak = chestState(player)
		local rows = ChestOdds.rows(chest, mine, ChestOdds.guaranteed(chest, streak)) -- celles du prochain coffre
		local pityRows = if chest.pity then ChestOdds.rows(chest, mine, true) else nil
		if pityRows and pityRows[1] and pityRows[1].rarity == "Epic" then
			pityRows = nil -- il a déjà tout ce que la garantie donne
		end
		chestStreak.Visible = pityRows ~= nil and #rows > 0
		if chest.pity then
			chestStreak.Text = Texts.ShopOddsStreak:format(math.min(streak, chest.pity.after - 1), chest.pity.after)
		end
		chestPhoto.Image = IMAGES[chest.id] or ""
		chestName.Text = Cartoon.upper((Texts.ShopChests :: any)[chest.id])
		Cartoon.setText(oddsButton, if details then Texts.ShopOddsBack else Texts.ShopOddsDetails)
		oddsRows.Visible, oddsList.Visible = not details, details
		oddsText.Text = oddsDetails(chest, rows, pityRows)
		oddsRows:ClearAllChildren()
		oddsButton.Visible = #rows > 0
		if #rows == 0 then -- il a tout ce que le coffre contient
			oddsRows.Visible, oddsList.Visible = true, false
			place(Cartoon.label(oddsRows, "AllOwned", Texts.ShopStateOwned, 24), 0, 0.3, 1, 0.3)
		end
		local count = math.max(#rows, 3) -- une ligne seule garde une hauteur normale
		for n, entry in rows do
			local row = box(oddsRows, entry.rarity, Color3.new(1, 1, 1), 0)
			place(row, 0, (n - 1) / count, 1, 0.88 / count)
			Cartoon.paint(row, Cartoon.ROW)
			Cartoon.corner(row, UDim.new(0.3, 0))
			place(Shop.rarityTag(row, entry.rarity), 0.03, 0.08, 0.5, 0.84)
			local value = Cartoon.label(row, "Chance", `{decimal(entry.chance)}%`, 22)
			value.TextXAlignment = Enum.TextXAlignment.Right
			place(value, 0.54, 0.1, 0.42, 0.8)
		end
	end

	local soon = box(catalog, "Soon", Color3.new(), 1)
	place(soon, 0.1, 0.26, 0.8, 0.46)
	Badge.empty(soon, "EmptyBox", Texts.ShopEmpty)

	-- Offres créées sur Roblox, dans l'ordre d'affichage ; prix en Robux par id d'offre, lus une fois.
	local offers: { Catalog.Item } = {}
	local prices: { [string]: number } = {}
	for _, offer in Robux.offers do
		if offer.product ~= 0 and not offer.chest and not Catalog.byId[offer.id] then
			table.insert(offers, offerItem(offer.id, if PACKS[offer.id] then PACKS[offer.id].rarity else "Epic"))
		end
	end
	if Robux.coinPass ~= 0 then
		table.insert(offers, offerItem(COIN_PASS, PACKS[COIN_PASS].rarity))
	end

	local onSale = table.clone(Catalog.items) -- objets montrés : en pièces, puis ceux vendus seuls en Robux
	for _, item in Catalog.reserved do
		if Robux.forItem(item.id) then
			table.insert(onSale, item)
		end
	end

	local chests: { Catalog.Item } = {}
	local chestById: { [string]: Catalog.Chest } = {}
	for _, chest in Catalog.chests do
		table.insert(chests, chestItem(chest))
		chestById[chest.id] = chest
	end

	-- L'objet se vend en Robux (offre du serveur, ou game pass).
	local function inRobux(item: Catalog.Item): boolean
		return item.id == COIN_PASS or Robux.forItem(item.id) ~= nil
	end

	local function robuxLabel(item: Catalog.Item): string
		local price = prices[item.id]
		return if price then `{ROBUX} {price}` else Texts.ShopBuy
	end

	local currentCategory: Catalog.Category = Catalog.categories[1]
	local currentRarity: Catalog.Rarity? = nil -- nil : toutes
	local selected: Catalog.Item? = nil
	local confirmUntil = 0
	local buying: { [number]: number } = {} -- produit payé dont l'objet n'est pas arrivé → heure où on n'attend plus
	local tabButtons: { [string]: TextButton } = {}
	local outlines: { [string]: (boolean) -> () } = {} -- contour de chaque carte affichée, par id
	local redrawQueued = false

	local redraw: () -> ()

	-- Plus petit paquet de pièces en vente qui couvre `missing` (sinon le plus gros). nil : aucun en vente.
	local function coinPack(missing: number): Catalog.Item?
		local best: Catalog.Item?, bestCoins = nil, 0
		for _, item in offers do
			local offer = Robux.forItem(item.id)
			if offer and #offer.items == 0 and (bestCoins == 0 or bestCoins < missing) then
				best, bestCoins = item, offer.coins
			end
		end
		return best
	end

	local function openTab(category: Catalog.Category, item: Catalog.Item?)
		currentCategory = category
		currentRarity = nil
		selected = item
		details = false
		confirmUntil = 0
		grid.CanvasPosition = Vector2.zero -- chaque onglet s'ouvre en haut de sa liste
		redraw()
		Juice.cells(grid)
	end

	local function showPreview()
		local item = selected
		local chest = item and chestById[item.id]
		for _, part in { itemName, tagHolder, description } :: { GuiObject } do
			part.Visible = item ~= nil and not chest -- le personnage reste : son cadre bouche le trou de la fenêtre
		end
		action.Visible = item ~= nil
		stage.Visible, chestPanel.Visible = not chest, chest ~= nil
		local function setAction(fill: Cartoon.Pair, label: string, withCoin: boolean)
			Cartoon.paint(action, fill, true)
			Cartoon.setText(action, label)
			actionCoin.Visible = withCoin
			local actionLabel = action:FindFirstChild("Label") :: TextLabel?
			if actionLabel then -- décalé à droite quand la pièce est là
				actionLabel.Position = UDim2.fromScale(if withCoin then 0.56 else 0.5, 0.44)
				actionLabel.Size = UDim2.fromScale(if withCoin then 0.72 else 0.86, 0.66)
			end
			Juice.enable(action, fill ~= Cartoon.GREY)
			Juice.shine(action, fill == Cartoon.GREEN and withCoin) -- il a assez de pièces
		end
		if not item then -- onglet vide : plus rien à l'essai
			character.show(nil, nil)
			return
		end
		if chest then
			character.show(nil, nil)
			drawChest(chest)
			local missing = item.price - Shop.wallet(player)
			local _, today = chestState(player)
			if #ChestOdds.rows(chest, owned(player)) == 0 then
				setAction(Cartoon.GREY, Cartoon.upper(Texts.ShopStateOwned), false)
			elseif inRobux(item) then
				setAction(Cartoon.GREEN, robuxLabel(item), false)
			elseif not chest.price then
				setAction(Cartoon.GREY, Texts.ShopEmpty, false)
			elseif today >= Catalog.chestsPerDay then
				setAction(Cartoon.GREY, Texts.ShopChestLimit, false)
			elseif missing > 0 then
				-- Jamais de pièces en Robux proposées ici : ce serait juste après l'ouverture d'un coffre (GAME.md).
				setAction(Cartoon.GREY, Texts.ShopNotEnough, false)
			elseif os.clock() < confirmUntil then
				setAction(Cartoon.YELLOW, `{Texts.ShopConfirm}  {item.price}`, true)
			else
				setAction(Cartoon.GREEN, `{Texts.ShopBuy}  {item.price}`, true)
			end
			return
		end
		local coins = Shop.wallet(player)
		local mine = owned(player)
		local equipped = Equipped.decode(player:GetAttribute("Equipped"))
		if opened then
			-- Lot : on montre son premier objet ; pièces et game pass : le personnage seul.
			local offer = Robux.forItem(item.id)
			local shown = Catalog.byId[item.id] or (offer and Catalog.byId[offer.items[1]])
			character.show(shown and shown.category, shown and shown.id)
		end
		itemName.Text = item.name
		tagHolder:ClearAllChildren()
		local texts = (Texts.ShopOffers :: any)[item.id]
		if not texts then
			local tag = Shop.rarityTag(tagHolder, item.rarity)
			tag.Size = UDim2.fromScale(1, 1)
		end
		description.Text = if texts then texts.Text else Texts.ShopDescriptions[item.category] or ""

		local loaded = player:GetAttribute("Owned") ~= nil -- avant : on ne sait pas encore ce qu'il possède
		local fill, label, withCoin = Cartoon.GREEN, Texts.ShopBuy .. "  " .. item.price, true
		if Equipped.keyOf(equipped, item.id) then
			fill, label, withCoin = Cartoon.WHITE, Texts.ShopUnequip, false
		elseif mine[item.id] then
			fill, label, withCoin = Cartoon.BLUE, Texts.ShopEquip, false
		elseif item.id == COIN_PASS and player:GetAttribute("CoinPass") == true then
			fill, label, withCoin = Cartoon.GREY, Cartoon.upper(Texts.ShopStateOwned), false
		elseif inRobux(item) then
			fill, label, withCoin = if loaded then Cartoon.GREEN else Cartoon.GREY, robuxLabel(item), false
		elseif coins < item.price then
			local pack = coinPack(item.price - coins)
			fill = if pack then Cartoon.YELLOW else Cartoon.GREY
			label, withCoin = if pack then Texts.ShopGetCoins else Texts.ShopNotEnough, false
		elseif os.clock() < confirmUntil then
			fill, label = Cartoon.YELLOW, `{Texts.ShopConfirm}  {item.price}`
		end
		setAction(fill, label, withCoin)
	end

	oddsButton.Activated:Connect(function()
		details = not details
		oddsList.CanvasPosition = Vector2.zero
		showPreview()
	end)

	local buyingItem: string? = nil -- acheté, pas encore reçu
	action.Activated:Connect(function()
		local item = selected
		if not item or player:GetAttribute("Owned") == nil then
			return -- sauvegarde pas encore chargée : il paierait peut-être un objet qu'il a déjà
		end
		local chest = chestById[item.id]
		if chest then
			local _, today = chestState(player)
			if
				#ChestOdds.rows(chest, owned(player)) == 0
				or (not chest.price and not inRobux(item))
				or (chest.price and today >= Catalog.chestsPerDay)
			then
				return
			end
		end
		local key = Equipped.keyOf(Equipped.decode(player:GetAttribute("Equipped")), item.id)
		if key then
			Net.fireServer("Unequip", key)
			Juice.say("UiEquip", 0.85)
		elseif owned(player)[item.id] then
			Net.fireServer("Equip", item.id)
			Juice.say("UiEquip")
		elseif item.id == COIN_PASS then
			if player:GetAttribute("CoinPass") ~= true then
				MarketplaceService:PromptGamePassPurchase(player, Robux.coinPass)
			end
		elseif inRobux(item) then
			local offer = Robux.forItem(item.id) :: Robux.Offer
			-- Payé, mais pas encore reçu : ne pas le laisser payer deux fois (les pièces, elles, se rachètent).
			local once = offer.chest ~= nil or #offer.items > 0
			if not (once and os.clock() < (buying[offer.product] or 0)) then
				MarketplaceService:PromptProductPurchase(player, offer.product)
			end
		elseif Shop.wallet(player) >= item.price then
			if os.clock() < confirmUntil then
				confirmUntil = 0
				Net.fireServer(if chest then "OpenChest" else "Buy", item.id)
				buyingItem = if chest then nil else item.id -- l'ouverture d'un coffre a ses propres sons
			else
				-- 1er appui : demande confirmation, qui retombe seule après quelques secondes.
				confirmUntil = os.clock() + CONFIRM_TIME
				task.delay(CONFIRM_TIME + 0.05, function()
					if opened then
						showPreview()
					end
				end)
			end
		elseif not chest then
			local pack = coinPack(item.price - Shop.wallet(player))
			if pack then
				openTab(OFFERS :: any, pack)
				return
			end
		end
		showPreview()
	end)

	MarketplaceService.PromptProductPurchaseFinished:Connect(function(userId, product, bought)
		if userId == player.UserId and bought then
			buying[product] = os.clock() + BUYING_WAIT
		end
	end)
	player:GetAttributeChangedSignal("Owned"):Connect(function()
		table.clear(buying) -- reçu
	end)

	local function card(item: Catalog.Item, order: number, mine: { [string]: boolean }, equipped: { [string]: string })
		local pair = RARITY[item.rarity]
		local c = Instance.new("TextButton")
		c.Name = item.id
		c.Text = ""
		c.LayoutOrder = order
		c.BorderSizePixel = 0
		c.Parent = grid
		Cartoon.paint(c, pair, true)
		Cartoon.corner(c, UDim.new(0, if compact then 10 else 16))
		local border = Cartoon.outline(c, 3)
		local function outline(on: boolean) -- carte choisie : contour blanc plus épais
			border.Color = if on then Color3.new(1, 1, 1) else Cartoon.INK
			border.Thickness = if on then 5 else 3
		end
		outline(selected == item)
		outlines[item.id] = outline

		-- Cadre de la photo ; sans photo, le dessin de sa catégorie sur des rayons de la couleur de la rareté.
		local art = box(c, "Art", Color3.new(1, 1, 1), 0)
		place(art, 0.06, 0.05, 0.88, 0.54)
		Cartoon.paint(art, Cartoon.WINDOW)
		Cartoon.corner(art, UDim.new(0, if compact then 6 else 12))
		Cartoon.outline(art, 2.5)
		art.ClipsDescendants = true
		local function drawing(sprite: { number }, size: number, faded: number, colors: Cartoon.Pair)
			local image = XPBar.picture(art, sprite, Vector2.zero, 0, art.ZIndex, colors)
			image.SizeConstraint = Enum.SizeConstraint.RelativeYY
			image.ImageTransparency = faded
			place(image, 0.5, 0.5, size, size)
			return image
		end
		local rays = drawing(XPBar.RAYS, 2, 0.35, pair)
		drawing(XPBar.GLOW, 1.5, 0.35, pair)
		local pack = PACKS[item.id]
		if pack then
			local image = Instance.new("ImageLabel")
			image.Name = "Pack"
			image.AnchorPoint = Vector2.new(0.5, 0.5)
			image.BackgroundTransparency = 1
			image.Image = PACKS_SHEET
			image.ImageRectOffset = pack.cell * PACKS_CELL
			image.ImageRectSize = Vector2.one * PACKS_CELL
			image.SizeConstraint = Enum.SizeConstraint.RelativeYY
			image.ZIndex = art.ZIndex + 1
			image.Parent = art
			place(image, 0.5, 0.5, 0.98, 0.98)
			Juice.spin(rays, 20)
			Juice.alive(image, "Hop")
		else
			local light = pair[1]:Lerp(Color3.new(1, 1, 1), 0.6) -- plus clair que les rayons, sinon il s'y perd
			drawing(DRAWINGS[item.category] or XPBar.CROWN, 0.78, 0, { light, pair[1] })
		end
		-- Film (objets) et photo (coffres) créés après le dessin, donc par-dessus : il se voit le temps qu'ils se chargent.
		ItemFilms.show(art, item.id, UDim.new(0, if compact then 6 else 12))
		local photo = IMAGES[item.id]
		if photo then
			local image = Instance.new("ImageLabel")
			image.Name = "Photo"
			image.Image = photo
			image.ScaleType = Enum.ScaleType.Crop
			image.BackgroundTransparency = 1
			image.Size = UDim2.fromScale(1, 1)
			image.Parent = art
			Cartoon.corner(image, UDim.new(0, if compact then 6 else 12))
		end
		-- Étiquette de rareté penchée qui dépasse du coin (pas sur les offres).
		local tag = Shop.rarityTag(c, item.rarity)
		place(tag, -0.04, -0.05, if compact then 0.6 else 0.5, 0.1)
		tag.Rotation = 6
		tag.Visible = item.category ~= OFFERS :: any
		Cartoon.paint(tag, Cartoon.WHITE)
		local word = tag:FindFirstChild("Word") :: TextLabel?
		if word then
			word.TextColor3 = Cartoon.WINDOW[1]
			local wordStroke = word:FindFirstChildOfClass("UIStroke")
			if wordStroke then
				wordStroke:Destroy()
			end
		end

		local name = Cartoon.label(c, "Name", Cartoon.upper(item.name), 20, nil, 2)
		place(name, 0.05, 0.615, 0.9, 0.125)

		-- État : équipé (blanc), possédé (bouton bleu EQUIP) ou prix (vert, avec une pièce).
		local state = box(c, "State", Color3.new(1, 1, 1), 0)
		state.AnchorPoint = Vector2.new(0.5, 0.5)
		place(state, 0.5, 0.86, 0.86, 0.2)
		Cartoon.corner(state, UDim.new(0.3, 0))
		Cartoon.outline(state, 2.5)
		Cartoon.glass(state)
		local stateText = Cartoon.label(state, "Text", "", 30, nil, 2.5)
		place(stateText, 0.06, 0.07, 0.88, 0.72)
		if Equipped.keyOf(equipped, item.id) then
			Cartoon.paint(state, Cartoon.WHITE, true)
			stateText.Text = "✓ " .. Cartoon.upper(Texts.ShopStateEquipped)
			stateText.TextColor3 = Cartoon.GREEN[2]
			local stateStroke = stateText:FindFirstChildOfClass("UIStroke")
			if stateStroke then
				stateStroke:Destroy()
			end
		elseif mine[item.id] then
			Cartoon.paint(state, Cartoon.BLUE, true)
			stateText.Text = Texts.ShopEquip
		elseif item.id == COIN_PASS and player:GetAttribute("CoinPass") == true then
			Cartoon.paint(state, Cartoon.BLUE, true)
			stateText.Text = Cartoon.upper(Texts.ShopStateOwned)
		elseif inRobux(item) then
			Cartoon.paint(state, Cartoon.GREEN, true)
			stateText.Text = robuxLabel(item)
		elseif item.price == math.huge then -- coffre en Robux, pas encore en vente
			Cartoon.paint(state, Cartoon.ROW, true)
			stateText.Text = Texts.ShopEmpty
		else
			Cartoon.paint(state, Cartoon.GREEN, true)
			stateText.Text = tostring(item.price)
			place(stateText, 0.3, 0.05, 0.64, 0.78)
			local priceCoin = Cartoon.coin(state, state.ZIndex + 1)
			priceCoin.AnchorPoint = Vector2.new(0, 0.5)
			place(priceCoin, 0.03, 0.44, 1.05, 1.05)
		end

		Juice.button(c)
		Juice.sound(c, "UiTab")
		c.Activated:Connect(function()
			local previous = selected
			if previous ~= item then
				local off = previous and outlines[previous.id]
				if off then
					off(false)
				end
				outline(true)
				selected = item
				details = false
				confirmUntil = 0
				showPreview()
			end
		end)
	end

	local function visibleItems(): { Catalog.Item }
		local list = {}
		if currentCategory == CHESTS :: any then
			return chests
		end
		if currentCategory == OFFERS :: any then
			local mine, now = owned(player), workspace:GetServerTimeNow()
			for _, item in offers do
				local offer = Robux.forItem(item.id)
				if not offer or Robux.available(offer, mine, firstSeen(player), now) then
					table.insert(list, item)
				end
			end
			return list
		end
		for _, item in onSale do
			if item.category == currentCategory and (currentRarity == nil or item.rarity == currentRarity) then
				table.insert(list, item)
			end
		end
		table.sort(list, function(a, b)
			local ra = table.find(Catalog.rarities, a.rarity) :: number
			local rb = table.find(Catalog.rarities, b.rarity) :: number
			return if ra ~= rb then ra < rb else a.price < b.price
		end)
		return list
	end

	local function drawFilters()
		Juice.clear(filters)
		local counts: { [string]: number } = {}
		local total = 0
		for _, item in onSale do
			if item.category == currentCategory then
				counts[item.rarity] = (counts[item.rarity] or 0) + 1
				total += 1
			end
		end
		local entries: { { rarity: Catalog.Rarity?, label: string, n: number } } = if total > 0
			then { { rarity = nil, label = Texts.ShopAll, n = total } }
			else {}
		for _, rarity in Catalog.rarities do
			if counts[rarity] then
				table.insert(
					entries,
					{ rarity = rarity :: Catalog.Rarity, label = Texts.ShopRarities[rarity], n = counts[rarity] }
				)
			end
		end
		for order, entry in entries do
			local rarity = entry.rarity
			local chip = Cartoon.button(
				filters,
				entry.label,
				if compact then entry.label else `{entry.label} {entry.n}`, -- téléphone : sans le nombre, sinon illisible
				if rarity then RARITY[rarity :: Catalog.Rarity] else Cartoon.WHITE,
				19
			)
			Juice.sound(chip, "UiTab")
			chip.LayoutOrder = order
			chip.Size = UDim2.fromScale(math.min(if compact then 0.185 else 0.19, 1 / #entries - 0.012), 0.94)
			setActive(chip, rarity == currentRarity)
			if not rarity then -- ALL : texte foncé sur blanc
				local word = chip:FindFirstChild("Label") :: TextLabel?
				if word then
					word.TextColor3 = Cartoon.WINDOW[1]
					local wordStroke = word:FindFirstChildOfClass("UIStroke")
					if wordStroke then
						wordStroke:Destroy()
					end
				end
			end
			chip.Activated:Connect(function()
				currentRarity = entry.rarity
				grid.CanvasPosition = Vector2.zero
				redraw()
				Juice.cells(grid)
			end)
		end
	end

	local function clearCards()
		Juice.clear(grid)
		table.clear(outlines)
	end
	window:GetPropertyChangedSignal("Visible"):Connect(function()
		if not window.Visible then -- fin de l'animation de fermeture
			clearCards() -- arrête et décharge leurs films
		end
	end)

	function redraw()
		counter.sync()
		local allowed = player:GetAttribute("ChestsAllowed") == true
		tabButtons[CHESTS].Visible = allowed
		if currentCategory == CHESTS :: any and not allowed then
			currentCategory = Catalog.categories[1]
		end
		for name, tab in tabButtons do
			setActive(tab, name == currentCategory)
		end
		local list = visibleItems()
		soon.Visible = #list == 0
		drawFilters()
		clearCards()
		local mine = owned(player)
		local equipped = Equipped.decode(player:GetAttribute("Equipped"))
		if selected == nil or selected.category ~= currentCategory or not table.find(list, selected) then
			selected = list[1]
		end
		for order, item in list do
			card(item, order, mine, equipped)
		end
		showPreview()
	end

	local categories: { Catalog.Category } = table.clone(Catalog.categories)
	table.insert(categories, 1, CHESTS :: any) -- en premier : c'est ce qu'on veut montrer (Paul, 28/12)
	if #offers > 0 then
		table.insert(categories, OFFERS :: any)
	end
	for order, category in categories do
		local tab = Cartoon.button(
			tabs,
			category,
			(Texts.ShopCategories :: any)[category] or category,
			TAB[category] or Cartoon.BLUE,
			22
		)
		Juice.sound(tab, "UiTab")
		Cartoon.withIcon(tab, Badge.icon(tab, Badge.CATEGORIES[category]))
		tab.LayoutOrder = order
		tab.Size = UDim2.fromScale(1, math.min(if compact then 0.15 else 0.12, 1 / #categories - 0.025))
		tab.Activated:Connect(function()
			openTab(category :: Catalog.Category, nil)
		end)
		tabButtons[category] = tab
	end

	-- Fenêtre ouverte : le joueur ne bouge plus, ne saute plus, ne fait ni dash ni figure.
	local release: (() -> ())? = nil
	local prompt: ProximityPrompt? = nil
	local removing: RBXScriptConnection? = nil

	local function setOpen(visible: boolean, category: Catalog.Category?)
		if opened == visible then
			return
		end
		opened = visible
		if visible then
			window.Visible = true -- avant de dessiner : la taille des cases se mesure
		else
			animate(false)
		end
		gui.DisplayOrder = if visible then 14 else 12 -- ouverte, elle couvre les boutons des autres menus
		openButton.Visible = not visible
		if prompt then
			prompt.Enabled = not visible
		end
		if visible then
			-- Joueur bloqué ; manette : B ferme la boutique (pas de souris pour viser X).
			release = Freeze.hold("ShopOpen", function()
				setOpen(false)
			end)
			removing = player.CharacterRemoving:Connect(function()
				setOpen(false) -- sinon la caméra resterait sur l'ancien personnage
			end)
			character.start()
			counter.sync(true)
			openTab(category or CHESTS :: any, nil) -- sur les coffres, sauf demande du vestiaire ; interdits dans son pays : le premier autre onglet
			animate(true)
		else
			character.stop()
			local chosen = GuiService.SelectedObject -- manette : ne pas rester sur un bouton invisible
			if chosen and chosen:IsDescendantOf(window) then
				GuiService.SelectedObject = nil
			end
			if removing then
				removing:Disconnect()
				removing = nil
			end
			if release then
				release()
				release = nil
			end
		end
	end
	function Shop.open(category: Catalog.Category?)
		setOpen(true, category)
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
	for _, name in { "Wallet", "Owned", "Equipped", "CoinPass", "Chests", "ChestsAllowed" } do
		player:GetAttributeChangedSignal(name):Connect(function()
			-- Un achat change Wallet puis Owned : un seul redessin pour les deux.
			if opened and not redrawQueued then
				redrawQueued = true
				task.defer(function()
					redrawQueued = false
					if buyingItem and owned(player)[buyingItem] then -- le serveur l'a donné
						buyingItem = nil
						Juice.say("UiBuy")
					end
					if opened then
						redraw()
					end
				end)
			end
		end)
	end

	-- Prix en Robux : demandés à Roblox (3 essais), qui les adapte à chaque joueur. Raté : le bouton dit seulement BUY.
	local function price(id: string, number: number, kind: Enum.InfoType)
		task.spawn(function()
			for try = 1, 3 do
				local ok, info = pcall(function()
					return MarketplaceService:GetProductInfoAsync(number, kind)
				end)
				if ok then
					if typeof(info.PriceInRobux) == "number" then
						prices[id] = info.PriceInRobux
						if opened then
							redraw()
						end
					end
					return
				end
				task.wait(3 * try)
			end
		end)
	end
	for _, offer in Robux.offers do
		if offer.product ~= 0 then
			price(offer.id, offer.product, Enum.InfoType.Product)
		end
	end
	if Robux.coinPass ~= 0 then
		price(COIN_PASS, Robux.coinPass, Enum.InfoType.GamePass)
	end

	-- Le vendeur du stand ouvre aussi la boutique.
	local hub = workspace:WaitForChild("Hub", 10)
	local stand = hub and hub:WaitForChild("Shop", 10)
	local seller = stand and stand:WaitForChild("Seller", 10)
	local root = seller and seller:WaitForChild("HumanoidRootPart", 10)
	if not root then
		warn("[Shop] vendeur introuvable (Workspace.Hub.Shop.Seller.HumanoidRootPart) : bouton SHOP seulement")
		return
	end
	local talk = Instance.new("ProximityPrompt")
	talk.ActionText = Texts.ShopTitle
	talk.ObjectText = ""
	talk.MaxActivationDistance = 12
	talk.RequiresLineOfSight = false
	-- Touches « parler » du menu Réglages (F et X par défaut : E lance une figure, Y aussi, B un dash).
	local function keys()
		local interact = Settings.inputs("Interact")
		talk.KeyboardKeyCode = interact[1]
		talk.GamepadKeyCode = interact[#interact]
	end
	keys()
	Settings.changed.connect(keys)
	talk.Triggered:Connect(function()
		setOpen(true)
	end)
	talk.Parent = root
	prompt = talk
end

return Shop
