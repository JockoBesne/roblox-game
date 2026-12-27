--!strict
-- Hub : fenêtre de la boutique en pièces (#159, GAME.md section 9), style cartoon de la maquette Figma (Controllers/Cartoon) :
-- bandeau (titre, pièces, fermer), onglets de catégorie à gauche, filtres par rareté, grille de cartes et, à droite, l'aperçu
-- de l'objet choisi (le vrai personnage qui porte l'objet, rareté, description, prix, bouton). Ouverte en parlant au vendeur
-- (Workspace.Hub.Shop.Seller) ou par le bouton SHOP à gauche de l'écran. Fenêtre ouverte : le joueur ne bouge plus.
-- Le client demande (Buy, Equip, Unequip), le serveur décide (Systems/Shop) : l'écran se redessine seulement quand
-- les attributs Wallet, Owned et Equipped du joueur changent, jamais en supposant que la demande a marché.
-- Image de la carte : photo de l'effet en jeu (IMAGES) ; sans photo, un anneau de la couleur de sa rareté.
-- Aperçu : le vrai personnage, vu à travers un trou de la fenêtre (Controllers/CharacterStage) ; l'objet choisi est essayé sur lui
-- (Cosmetics.tryOn, vu par le joueur seulement).
-- Onglet CHESTS (#172) : les coffres, puis les légendaires et les mythiques, absents des autres onglets car jamais vendus en
-- pièces. Un coffre choisi : son image et la rubrique DROP RATES à la place du personnage. Vente pas encore codée : COMING SOON.

local HttpService = game:GetService("HttpService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Cartoon = require(script.Parent.Cartoon)
local Catalog = require(ReplicatedStorage.Shared.Catalog)
local CharacterStage = require(script.Parent.CharacterStage)
local Cosmetics = require(script.Parent.Cosmetics)
local Emotes = require(script.Parent.Emotes)
local Freeze = require(script.Parent.Freeze)
local HubButtons = require(script.Parent.HubButtons)
local Settings = require(script.Parent.Settings)
local Equipped = require(ReplicatedStorage.Shared.Util.Equipped)
local Net = require(ReplicatedStorage.Shared.Net)
local Texts = require(ReplicatedStorage.Shared.Texts)
local XPBar = require(script.Parent.XPBar)

type Entry = Catalog.Item | Catalog.Chest

-- Photos des objets (capturées dans Studio, envoyées sur Roblox) et des coffres, par id.
-- TODO(Paul) : publier art/coffres/Affiche_Common, _Rare et _Epic (#297) et mettre leurs numéros (aperçu : PC de BBCypher seulement).
local IMAGES: { [string]: string } = {
	CommonChest = "rbxasset://textures/vfx-preview/coffres1-Affiche_Common.png",
	RareChest = "rbxasset://textures/vfx-preview/coffres1-Affiche_Rare.png",
	EpicChest = "rbxasset://textures/vfx-preview/coffres1-Affiche_Epic.png",
}
-- Couleur de chaque rareté (cartes, filtres, étiquettes) : dégradé clair → foncé.
local RARITY: { [Catalog.Rarity]: Cartoon.Pair } = {
	Common = Cartoon.GREEN,
	Rare = Cartoon.BLUE,
	Epic = Cartoon.VIOLET,
	Legendary = { Color3.fromHex("ffc23d"), Color3.fromHex("ff7a1f") },
	Mythic = { Color3.fromHex("ff4a45"), Color3.fromHex("7d0a1c") }, -- comme le coffre mythique (ChestOpening)
}
local CHESTS = "Chests" -- onglet des coffres : pas une catégorie d'objets
-- Couleur de l'onglet de chaque catégorie (maquette Figma).
local TAB: { [string]: Cartoon.Pair } = {
	Trails = Cartoon.BLUE,
	Auras = Cartoon.VIOLET,
	Figures = Cartoon.GREEN,
	Counters = Cartoon.YELLOW,
	Emotes = Cartoon.RED,
	[CHESTS] = RARITY["Legendary" :: Catalog.Rarity],
}
local DIM = 0.4 -- transparence d'un onglet ou d'un filtre inactif

local CONFIRM_TIME = 3 -- secondes pendant lesquelles CONFIRM? attend le 2e appui
local COIN_GOLD: Cartoon.Pair = { Color3.fromHex("fff3a0"), Color3.fromHex("ffa51f") }

-- IMAGES, RARITY, rarityTag et open servent aussi au vestiaire (Controllers/Profile).
local Shop = { Place = "Hub", IMAGES = IMAGES, RARITY = RARITY } -- hub seulement (Shared/Bootstrap)

-- Ouvre la boutique. Remplie par start().
function Shop.open() end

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
local function owned(player: Player): { [string]: true }
	local result: { [string]: true } = {}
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

local function wallet(player: Player): number
	local value = player:GetAttribute("Wallet")
	return if typeof(value) == "number" and value == value then value else 0
end

-- Un objet ou un coffre : l'un des deux est nil.
local function split(entry: Entry?): (Catalog.Item?, Catalog.Chest?)
	if entry and (entry :: any).odds then
		return nil, entry :: any
	end
	return entry :: any, nil
end

-- Chance de chaque objet d'un coffre, à lire avant l'achat (règles Roblox). Dans une rareté, tous ont la même chance.
local function oddsDetails(chest: Catalog.Chest): string
	local lines = {}
	for _, rarity: Catalog.Rarity in Catalog.rarities do
		local chance = chest.odds[rarity]
		if chance then
			local names = {}
			for _, item in Catalog.items do
				if item.rarity == rarity then
					table.insert(names, item.name)
				end
			end
			local color = RARITY[rarity][1]:ToHex()
			table.insert(lines, `<font color="#{color}">{Texts.ShopRarities[rarity]}  {chance}%</font>`)
			if #names > 0 then
				table.insert(lines, Texts.ShopOddsEach:format(string.format("%.6g", chance / #names)))
				table.insert(lines, table.concat(names, ", "))
			else
				table.insert(lines, Texts.ShopEmpty)
			end
			table.insert(lines, "")
		end
	end
	table.insert(lines, Texts.ShopOddsRounded)
	return table.concat(lines, "\n")
end

-- Pièce d'or en relief, la même que le compteur de pièces (planche de Controllers/XPBar) ; taille en part de la hauteur.
local function coin(parent: GuiObject): ImageLabel
	local image = XPBar.picture(parent, XPBar.COIN, Vector2.zero, 0, parent.ZIndex + 1, COIN_GOLD)
	image.Name = "Coin"
	image.SizeConstraint = Enum.SizeConstraint.RelativeYY
	return image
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
	local windowScale = Instance.new("UIScale")
	windowScale.Parent = window

	-- Bandeau jaune : titre, pièces ; le bouton fermer rouge dépasse du coin.
	local headerH = if compact then 0.15 else 0.13
	local header = Cartoon.header(window, headerH, radius)

	local icon = box(header, "Icon", Color3.new(1, 1, 1), 0)
	icon.AnchorPoint = Vector2.new(0, 0.5)
	icon.SizeConstraint = Enum.SizeConstraint.RelativeYY
	place(icon, 0.02, 0.5, 0.64, 0.64)
	icon.Rotation = 8
	Cartoon.paint(icon, Cartoon.RED, true)
	Cartoon.corner(icon, UDim.new(0.25, 0))
	Cartoon.outline(icon, 3)
	local star = Cartoon.label(icon, "Star", "★", 30, Cartoon.YELLOW[1])
	place(star, 0.15, 0.1, 0.7, 0.7)

	local brand = Cartoon.label(header, "Title", Texts.ShopTitle .. "!", 44, nil, 3)
	brand.TextXAlignment = Enum.TextXAlignment.Left
	place(brand, if compact then 0.1 else 0.085, 0.16, 0.4, 0.66)

	local purse = box(header, "Coins", Color3.new(1, 1, 1), 0)
	purse.AnchorPoint = Vector2.new(1, 0.5)
	place(purse, 0.93, 0.5, if compact then 0.17 else 0.12, 0.56)
	Cartoon.paint(purse, Cartoon.ROW, true)
	Cartoon.corner(purse, UDim.new(0.3, 0))
	Cartoon.outline(purse, 3)
	local purseCoin = coin(purse)
	purseCoin.AnchorPoint = Vector2.new(0, 0.5)
	place(purseCoin, 0.05, 0.45, 0.95, 0.95)
	local purseText = Cartoon.label(purse, "Amount", "0", 26, Cartoon.YELLOW[1])
	place(purseText, 0.36, 0.16, 0.58, 0.6)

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
		local width = grid.AbsoluteSize.X - 26 -- marges et barre de défilement, avec du jeu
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
	local action = Cartoon.button(preview, "Action", "", Cartoon.GREEN, 28)
	place(action, 0.08, if compact then 0.85 else 0.86, 0.84, if compact then 0.12 else 0.1)
	local actionCoin = coin(action)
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
		chestPhoto.Image = IMAGES[chest.id] or ""
		chestName.Text = Cartoon.upper(chest.name)
		Cartoon.setText(oddsButton, if details then Texts.ShopOddsBack else Texts.ShopOddsDetails)
		oddsRows.Visible, oddsList.Visible = not details, details
		oddsText.Text = oddsDetails(chest)
		oddsRows:ClearAllChildren()
		local count, n = 0, 0
		for _ in chest.odds do
			count += 1
		end
		for _, rarity: Catalog.Rarity in Catalog.rarities do
			local chance = chest.odds[rarity]
			if chance then
				local row = box(oddsRows, rarity, Color3.new(1, 1, 1), 0)
				place(row, 0, n / count, 1, 0.88 / count)
				Cartoon.paint(row, Cartoon.ROW)
				Cartoon.corner(row, UDim.new(0.3, 0))
				place(Shop.rarityTag(row, rarity), 0.03, 0.08, 0.5, 0.84)
				local value = Cartoon.label(row, "Chance", `{chance}%`, 22)
				value.TextXAlignment = Enum.TextXAlignment.Right
				place(value, 0.54, 0.1, 0.42, 0.8)
				n += 1
			end
		end
	end

	local soon = Cartoon.label(catalog, "Soon", Texts.ShopEmpty, 34, Cartoon.MUTED, 0)
	place(soon, 0.1, 0.4, 0.8, 0.15)

	local currentTab: string = Catalog.categories[1] -- une catégorie, ou CHESTS
	local currentRarity: Catalog.Rarity? = nil -- nil : toutes
	local selected: Entry? = nil
	local confirmUntil = 0
	local tabButtons: { [string]: TextButton } = {}
	local outlines: { [string]: (boolean) -> () } = {} -- contour de chaque carte affichée, par id
	local redrawQueued = false

	local redraw: () -> ()

	local function showPreview()
		local item, chest = split(selected)
		for _, part in { itemName, tagHolder, description } :: { GuiObject } do
			part.Visible = item ~= nil -- le personnage reste : son cadre bouche le trou de la fenêtre
		end
		action.Visible = selected ~= nil
		stage.Visible, chestPanel.Visible = chest == nil, chest ~= nil
		local function setAction(fill: Cartoon.Pair, label: string, withCoin: boolean)
			Cartoon.paint(action, fill, true)
			Cartoon.setText(action, label)
			actionCoin.Visible = withCoin
			local actionLabel = action:FindFirstChild("Label") :: TextLabel?
			if actionLabel then -- décalé à droite quand la pièce est là
				actionLabel.Position = UDim2.fromScale(if withCoin then 0.56 else 0.5, 0.44)
				actionLabel.Size = UDim2.fromScale(if withCoin then 0.72 else 0.86, 0.56)
			end
			action.AutoButtonColor = fill ~= Cartoon.GREY
		end
		if not item then -- coffre, ou onglet vide : plus rien à l'essai
			Cosmetics.tryOn(nil, nil)
			Emotes.stop()
			if chest then
				drawChest(chest)
				setAction(Cartoon.GREY, Texts.ShopEmpty, false)
			end
			return
		end
		local coins = wallet(player)
		local mine = owned(player)
		local equipped = Equipped.decode(player:GetAttribute("Equipped"))
		if window.Visible then
			Cosmetics.tryOn(item.category, item.id)
			-- Une emote se joue sur l'aperçu, en boucle tant qu'elle est choisie.
			if item.category ~= "Emotes" then
				Emotes.stop()
			elseif Emotes.playing() ~= item.id and not Emotes.play(item.id) then
				Emotes.stop()
				task.delay(0.85, function() -- refusée (clics rapides, joueur encore en marche) : un seul autre essai
					if window.Visible and selected == item and Emotes.playing() ~= item.id then
						Emotes.play(item.id)
					end
				end)
			end
		end
		itemName.Text = item.name
		tagHolder:ClearAllChildren()
		local tag = Shop.rarityTag(tagHolder, item.rarity)
		tag.Size = UDim2.fromScale(1, 1)
		description.Text = Texts.ShopDescriptions[item.category] or ""

		if equipped[item.category] == item.id then
			setAction(Cartoon.WHITE, Texts.ShopUnequip, false)
		elseif mine[item.id] then
			setAction(Cartoon.BLUE, Texts.ShopEquip, false)
		elseif not item.price then -- TODO(Paul) : achat direct en Robux
			setAction(Cartoon.GREY, Texts.ShopExclusive, false)
		elseif coins < item.price then
			setAction(Cartoon.GREY, Texts.ShopNotEnough, false)
		elseif os.clock() < confirmUntil then
			setAction(Cartoon.YELLOW, `{Texts.ShopConfirm}  {item.price}`, true)
		else
			setAction(Cartoon.GREEN, `{Texts.ShopBuy}  {item.price}`, true)
		end
	end

	oddsButton.Activated:Connect(function()
		details = not details
		oddsList.CanvasPosition = Vector2.zero
		showPreview()
	end)

	action.Activated:Connect(function()
		local item = split(selected)
		if not item then
			return
		end
		local equipped = Equipped.decode(player:GetAttribute("Equipped"))
		if equipped[item.category] == item.id then
			Net.fireServer("Unequip", item.category)
		elseif owned(player)[item.id] then
			Net.fireServer("Equip", item.id)
		elseif item.price and wallet(player) >= item.price then
			if os.clock() < confirmUntil then
				confirmUntil = 0
				Net.fireServer("Buy", item.id)
			else
				-- 1er appui : demande confirmation, qui retombe seule après quelques secondes.
				confirmUntil = os.clock() + CONFIRM_TIME
				task.delay(CONFIRM_TIME + 0.05, function()
					if window.Visible then
						showPreview()
					end
				end)
			end
		end
		showPreview()
	end)

	local function card(entry: Entry, order: number, mine: { [string]: true }, equipped: { [string]: string })
		local item = split(entry)
		local pair = RARITY[entry.rarity]
		local c = Instance.new("TextButton")
		c.Name = entry.id
		c.Text = ""
		c.AutoButtonColor = false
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
		outline(selected == entry)
		outlines[entry.id] = outline

		-- Cadre de la photo ; sans photo, un anneau de la couleur de la rareté.
		local art = box(c, "Art", Color3.new(1, 1, 1), 0)
		place(art, 0.06, 0.05, 0.88, 0.54)
		Cartoon.paint(art, Cartoon.WINDOW)
		Cartoon.corner(art, UDim.new(0, if compact then 6 else 12))
		Cartoon.outline(art, 2.5)
		local ring = box(art, "Ring", Color3.new(), 1)
		ring.AnchorPoint = Vector2.new(0.5, 0.5)
		ring.SizeConstraint = Enum.SizeConstraint.RelativeYY
		place(ring, 0.5, 0.5, 0.5, 0.5)
		Cartoon.corner(ring, UDim.new(0.5, 0))
		Cartoon.outline(ring, if compact then 2 else 3, pair[1])
		-- Photo créée après l'anneau, donc par-dessus : l'anneau ne se voit que si elle ne se charge pas.
		local photo = IMAGES[entry.id]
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
		-- Étiquette de rareté penchée qui dépasse du coin.
		local tag = Shop.rarityTag(c, entry.rarity)
		place(tag, -0.04, -0.05, if compact then 0.6 else 0.5, 0.1)
		tag.Rotation = 6
		Cartoon.paint(tag, Cartoon.WHITE)
		local word = tag:FindFirstChild("Word") :: TextLabel?
		if word then
			word.TextColor3 = Cartoon.WINDOW[1]
			local wordStroke = word:FindFirstChildOfClass("UIStroke")
			if wordStroke then
				wordStroke:Destroy()
			end
		end

		local name = Cartoon.label(c, "Name", Cartoon.upper(entry.name), 20, nil, 2)
		place(name, 0.05, 0.62, 0.9, 0.13)

		-- État : équipé (blanc), possédé (bouton bleu EQUIP), jamais en pièces (violet) ou prix (vert, avec une pièce).
		local state = box(c, "State", Color3.new(1, 1, 1), 0)
		state.AnchorPoint = Vector2.new(0.5, 0.5)
		place(state, 0.5, 0.86, 0.74, 0.15)
		Cartoon.corner(state, UDim.new(0.3, 0))
		Cartoon.outline(state, 2.5)
		local stateText = Cartoon.label(state, "Text", "", 18, nil, 2)
		place(stateText, 0.06, 0.12, 0.88, 0.66)
		if item and equipped[item.category] == item.id then
			Cartoon.paint(state, Cartoon.WHITE, true)
			stateText.Text = "✓ " .. Cartoon.upper(Texts.ShopStateEquipped)
			stateText.TextColor3 = Cartoon.GREEN[2]
			local stateStroke = stateText:FindFirstChildOfClass("UIStroke")
			if stateStroke then
				stateStroke:Destroy()
			end
		elseif mine[entry.id] then
			Cartoon.paint(state, Cartoon.BLUE, true)
			stateText.Text = Texts.ShopEquip
		elseif not entry.price then
			Cartoon.paint(state, Cartoon.ROW, true)
			stateText.Text = Texts.ShopExclusive
		else
			Cartoon.paint(state, Cartoon.GREEN, true)
			stateText.Text = tostring(entry.price)
			place(stateText, 0.3, 0.12, 0.64, 0.66)
			local priceCoin = coin(state)
			priceCoin.AnchorPoint = Vector2.new(0, 0.5)
			place(priceCoin, 0.03, 0.44, 1.05, 1.05)
		end

		c.Activated:Connect(function()
			local previous = selected
			if previous ~= entry then
				local off = previous and outlines[previous.id]
				if off then
					off(false)
				end
				outline(true)
				selected = entry
				details = false
				confirmUntil = 0
				showPreview()
			end
		end)
	end

	-- Ce que montre l'onglet, du commun au mythique ; `only` : une seule rareté (les coffres n'en font pas partie).
	local function inTab(only: Catalog.Rarity?): { Entry }
		local chests = currentTab == CHESTS
		local list: { Entry } = if chests and not only then table.clone(Catalog.chests) :: any else {}
		for _, rarity: Catalog.Rarity in Catalog.rarities do
			for _, item in Catalog.items do
				local here = if chests then not item.price else item.price ~= nil and item.category == currentTab
				if here and item.rarity == rarity and (not only or only == rarity) then
					table.insert(list, item)
				end
			end
		end
		return list
	end

	local function drawFilters()
		for _, child in filters:GetChildren() do
			if child:IsA("GuiButton") then
				child:Destroy()
			end
		end
		local entries: { { rarity: Catalog.Rarity?, label: string, n: number } } =
			{ { rarity = nil, label = Texts.ShopAll, n = #inTab() } }
		for _, rarity: Catalog.Rarity in Catalog.rarities do
			local n = #inTab(rarity)
			if n > 0 then
				table.insert(entries, { rarity = rarity, label = Texts.ShopRarities[rarity], n = n })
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
			chip.LayoutOrder = order
			chip.Size = UDim2.fromScale(if compact then 0.185 else 0.19, 0.94)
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
			end)
		end
	end

	function redraw()
		purseText.Text = tostring(wallet(player))
		for name, tab in tabButtons do
			setActive(tab, name == currentTab)
		end
		local list = inTab(currentRarity)
		soon.Visible = #list == 0
		drawFilters()
		for _, child in grid:GetChildren() do
			if child:IsA("GuiButton") then
				child:Destroy()
			end
		end
		table.clear(outlines)
		local mine = owned(player)
		local equipped = Equipped.decode(player:GetAttribute("Equipped"))
		if not selected or not table.find(list, selected) then -- rien de choisi, ou caché par le filtre
			selected = list[1]
			details = false
		end
		for order, item in list do
			card(item, order, mine, equipped)
		end
		showPreview()
	end

	local function addTab(category: string, label: string, order: number)
		local tab = Cartoon.button(tabs, category, label, TAB[category] or Cartoon.BLUE, 22)
		tab.LayoutOrder = order
		tab.Size = UDim2.fromScale(1, if compact then 0.14 else 0.12)
		tab.Activated:Connect(function()
			currentTab = category
			currentRarity = nil
			selected = nil
			details = false
			confirmUntil = 0
			grid.CanvasPosition = Vector2.zero -- chaque onglet s'ouvre en haut de sa liste
			redraw()
		end)
		tabButtons[category] = tab
	end
	for order, category in Catalog.categories do
		addTab(category, Texts.ShopCategories[category] or category, order)
	end
	addTab(CHESTS, Texts.ShopChests, #Catalog.categories + 1)

	-- Fenêtre ouverte : le joueur ne bouge plus, ne saute plus, ne fait ni dash ni figure.
	local release: (() -> ())? = nil
	local prompt: ProximityPrompt? = nil
	local removing: RBXScriptConnection? = nil
	local pop = TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out)

	local function setOpen(visible: boolean)
		if window.Visible == visible then
			return
		end
		window.Visible = visible
		backdrop.Visible = visible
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
			confirmUntil = 0
			removing = player.CharacterRemoving:Connect(function()
				setOpen(false) -- sinon la caméra resterait sur l'ancien personnage
			end)
			redraw()
			character.start()
			windowScale.Scale = 0.92
			TweenService:Create(windowScale, pop, { Scale = 1 }):Play()
		else
			character.stop()
			Cosmetics.tryOn(nil, nil)
			Emotes.stop()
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
	function Shop.open()
		setOpen(true)
	end
	openButton.Activated:Connect(Shop.open)
	close.Activated:Connect(function()
		setOpen(false)
	end)
	backdrop.Activated:Connect(function()
		setOpen(false)
	end)
	for _, name in { "Wallet", "Owned", "Equipped" } do
		player:GetAttributeChangedSignal(name):Connect(function()
			-- Un achat change Wallet puis Owned : un seul redessin pour les deux.
			if window.Visible and not redrawQueued then
				redrawQueued = true
				task.defer(function()
					redrawQueued = false
					if window.Visible then
						redraw()
					end
				end)
			end
		end)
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
	talk.Triggered:Connect(Shop.open)
	talk.Parent = root
	prompt = talk
end

return Shop
