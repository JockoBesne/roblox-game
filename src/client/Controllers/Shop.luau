--!strict
-- Hub : fenêtre de la boutique en pièces (#159, GAME.md section 9), style repris de la maquette Figma « Cosmic Store » :
-- en-tête (titre, pièces, fermer), un onglet par catégorie, filtres par rareté, grille de cartes et, à droite, l'aperçu
-- de l'objet choisi (le vrai personnage qui porte l'objet, rareté, description, prix, bouton). Ouverte en parlant au vendeur
-- (Workspace.Hub.Shop.Seller) ou par le bouton SHOP à gauche de l'écran. Fenêtre ouverte : le joueur ne bouge plus.
-- Le client demande (Buy, Equip, Unequip), le serveur décide (Systems/Shop) : l'écran se redessine seulement quand
-- les attributs Wallet, Owned et Equipped du joueur changent, jamais en supposant que la demande a marché.
-- Image de la carte : photo de l'effet en jeu (IMAGES) ; sans photo, un anneau lumineux de la couleur de sa rareté.
-- Aperçu : les particules ne se dessinent pas dans une ViewportFrame, alors le cadre est un trou dans la fenêtre,
-- la caméra du jeu tourne autour du vrai personnage et le place dans ce trou ; l'objet choisi est essayé sur lui
-- (Cosmetics.tryOn, vu par le joueur seulement).

local ContextActionService = game:GetService("ContextActionService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Catalog = require(ReplicatedStorage.Shared.Catalog)
local Cosmetics = require(script.Parent.Cosmetics)
local Equipped = require(ReplicatedStorage.Shared.Util.Equipped)
local Net = require(ReplicatedStorage.Shared.Net)
local Texts = require(ReplicatedStorage.Shared.Texts)

-- Couleurs de la maquette (index.css).
local NIGHT = Color3.fromHex("0b1020")
local WINDOW_TOP = Color3.fromHex("141a31")
local PANEL = Color3.fromHex("141b2d")
local LINE = Color3.fromHex("29344c")
local TEXT = Color3.fromHex("f1f3ff")
local MUTED = Color3.fromHex("98a4bd")
local VIOLET = Color3.fromHex("b0a1ff")
local BUTTON_A = Color3.fromHex("6d4fe0") -- bouton principal et onglet actif : dégradé violet → indigo
local BUTTON_B = Color3.fromHex("4a56c9")
local GREY = Color3.fromHex("3a4358")
local EQUIPPED_GREEN = Color3.fromHex("43c978")
-- Photos des vraies auras (capturées dans Studio, envoyées sur Roblox le 17/12/2026), par id d'objet.
local IMAGES: { [string]: string } = {
	SpiritGlow = "rbxassetid://85506286794665",
	EmberDrift = "rbxassetid://72363043460441",
	FrostAura = "rbxassetid://107800092684748",
	BattleAura = "rbxassetid://127018911676742",
	CrimsonRage = "rbxassetid://77610070283229",
	DivineWrath = "rbxassetid://112814651571761",
}
local RARITY: { [Catalog.Rarity]: Color3 } = {
	Common = Color3.fromHex("43c978"),
	Rare = Color3.fromHex("4ba3ff"),
	Epic = Color3.fromHex("a66bff"),
	Legendary = Color3.fromHex("f5a24d"),
}

local DISPLAY = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.ExtraBold)
local BODY = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.SemiBold)

local BLOCK = "ShopOpen"
-- Touches du dash (Controllers/Dash) et des figures (Controllers/Figures), clavier et manette. Pas le clic gauche :
-- il avalerait aussi les clics sur la fenêtre. Le voile plein écran (Backdrop) reçoit les clics hors de la fenêtre.
local BLOCKED: { Enum.KeyCode | Enum.UserInputType } = {
	Enum.KeyCode.LeftShift,
	Enum.KeyCode.RightShift,
	Enum.KeyCode.ButtonB,
	Enum.KeyCode.E,
	Enum.KeyCode.ButtonY,
}
local CONFIRM_TIME = 3 -- secondes pendant lesquelles CONFIRM? attend le 2e appui

local Shop = { Place = "Hub" } -- hub seulement (Shared/Bootstrap)

local function mix(a: Color3, b: Color3, t: number): Color3
	return a:Lerp(b, t)
end

local function round(parent: Instance, radius: UDim)
	local c = Instance.new("UICorner")
	c.CornerRadius = radius
	c.Parent = parent
end

local function stroke(parent: Instance, color: Color3, thickness: number, transparency: number): UIStroke
	local s = Instance.new("UIStroke")
	s.Color = color
	s.Thickness = thickness
	s.Transparency = transparency
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = parent
	return s
end

local function gradient(parent: Instance, a: Color3, b: Color3, rotation: number): UIGradient
	local g = Instance.new("UIGradient")
	g.Color = ColorSequence.new(a, b)
	g.Rotation = rotation
	g.Parent = parent
	return g
end

local function box(parent: Instance, name: string, color: Color3, transparency: number): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.BackgroundColor3 = color
	f.BackgroundTransparency = transparency
	f.BorderSizePixel = 0
	f.Parent = parent
	return f
end

local function text(
	parent: Instance,
	name: string,
	value: string,
	font: Font,
	color: Color3,
	maxSize: number
): TextLabel
	local l = Instance.new("TextLabel")
	l.Name = name
	l.BackgroundTransparency = 1
	l.FontFace = font
	l.Text = value
	l.TextColor3 = color
	l.TextScaled = true
	l.TextXAlignment = Enum.TextXAlignment.Left
	l.Parent = parent
	local limit = Instance.new("UITextSizeConstraint")
	limit.MaxTextSize = maxSize
	limit.Parent = l
	return l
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

-- Fond en dégradé sous le texte d'un bouton (un UIGradient posé sur le bouton teinterait aussi son texte).
local function fillGradient(parent: GuiObject, a: Color3, b: Color3): UIGradient
	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.BackgroundColor3 = Color3.new(1, 1, 1)
	fill.BorderSizePixel = 0
	fill.Size = UDim2.fromScale(1, 1)
	fill.ZIndex = parent.ZIndex - 1
	fill.Parent = parent
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0.18, 0)
	c.Parent = fill
	local g = Instance.new("UIGradient")
	g.Color = ColorSequence.new(a, b)
	g.Parent = fill
	return g
end

-- Bouton plein : fond, coins arrondis, texte centré.
local function button(parent: Instance, name: string, value: string): TextButton
	local b = Instance.new("TextButton")
	b.Name = name
	b.BackgroundColor3 = Color3.new(1, 1, 1)
	b.BorderSizePixel = 0
	b.AutoButtonColor = true
	b.FontFace = DISPLAY
	b.Text = value
	b.TextColor3 = TEXT
	b.TextScaled = true
	b.ZIndex = 2
	b.Parent = parent
	round(b, UDim.new(0.18, 0))
	local limit = Instance.new("UITextSizeConstraint")
	limit.MaxTextSize = 18
	limit.Parent = b
	return b
end

-- Pièce dorée (petite, à côté des prix).
local function coin(parent: Instance): Frame
	local c = box(parent, "Coin", Color3.new(1, 1, 1), 0)
	keepRatio(c, 1)
	round(c, UDim.new(0.5, 0))
	gradient(c, Color3.fromHex("ffe08a"), Color3.fromHex("e09a1e"), 90)
	stroke(c, Color3.fromHex("a8670c"), 1.5, 0)
	return c
end

-- Pastille de rareté : point lumineux + mot, fond teinté.
local function rarityTag(parent: Instance, rarity: Catalog.Rarity): Frame
	local color = RARITY[rarity]
	local tag = box(parent, "Rarity", mix(Color3.fromHex("0a1422"), color, 0.13), 0.1)
	round(tag, UDim.new(0.3, 0))
	stroke(tag, color, 1, 0.55)
	local dot = box(tag, "Dot", color, 0)
	dot.AnchorPoint = Vector2.new(0, 0.5)
	place(dot, 0.08, 0.5, 0.3, 0.3)
	dot.SizeConstraint = Enum.SizeConstraint.RelativeYY
	round(dot, UDim.new(0.5, 0))
	local word = text(tag, "Word", Texts.ShopRarities[rarity], DISPLAY, mix(color, Color3.new(1, 1, 1), 0.2), 12)
	place(word, 0.24, 0.2, 0.7, 0.6)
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

-- Les 4 coins en équerre du cadre d'aperçu (maquette : « view-corners »).
local function corners(parent: Instance, color: Color3)
	for i, at in { Vector2.new(0, 0), Vector2.new(1, 0), Vector2.new(0, 1), Vector2.new(1, 1) } do
		for _, horizontal in { true, false } do
			local bar = box(parent, "Corner" .. i, color, 0.2)
			bar.AnchorPoint = at
			bar.Position = UDim2.new(at.X, if at.X == 0 then 8 else -8, at.Y, if at.Y == 0 then 8 else -8)
			bar.Size = if horizontal then UDim2.fromOffset(16, 2) else UDim2.fromOffset(2, 16)
		end
	end
end

function Shop.start()
	local player = Players.LocalPlayer
	while workspace.CurrentCamera.ViewportSize.Y <= 1 do -- les premières images, la taille vaut 1 × 1
		task.wait()
	end
	-- ponytail: mise en page choisie une fois (téléphone en paysage ou non) ; la recalculer si on gère la rotation.
	local compact = workspace.CurrentCamera.ViewportSize.Y < 500
	local columns = if compact then 3 else 4

	local gui = Instance.new("ScreenGui")
	gui.Name = "Shop"
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Global -- le fond en dégradé (Fill, ZIndex 1) passe sous le texte du bouton
	gui.DisplayOrder = 12 -- au-dessus du porte-monnaie et du HUD du hub, sous les récaps
	gui.Parent = player:WaitForChild("PlayerGui")

	-- Bouton SHOP toujours visible dans le hub, à gauche au milieu (le joystick mobile est en bas à gauche).
	local openButton = button(gui, "OpenShop", Texts.ShopTitle)
	openButton.AnchorPoint = Vector2.new(0, 0.5)
	openButton.Position = UDim2.new(0, 12, 0.5, 0)
	openButton.SizeConstraint = Enum.SizeConstraint.RelativeYY
	openButton.Size = UDim2.fromScale(if compact then 0.16 else 0.1, if compact then 0.16 else 0.1)
	openButton.BackgroundTransparency = 1
	fillGradient(openButton, BUTTON_A, BUTTON_B)
	stroke(openButton, VIOLET, 1.5, 0.3)

	-- Voile plein écran derrière la fenêtre : un clic à côté ne lance pas de figure et ferme la boutique.
	local backdrop = Instance.new("TextButton")
	backdrop.Name = "Backdrop"
	backdrop.Text = ""
	backdrop.AutoButtonColor = false
	backdrop.BackgroundColor3 = Color3.fromHex("05070f")
	backdrop.BackgroundTransparency = 0.35
	backdrop.Size = UDim2.new(1, 0, 1, 60)
	backdrop.Position = UDim2.fromOffset(0, -60) -- remonte sous la barre de Roblox
	backdrop.Visible = false
	backdrop.ZIndex = -1 -- sous le fond de la fenêtre : un clic dans la fenêtre ne la ferme pas
	backdrop.Parent = gui

	local window = box(gui, "Window", Color3.new(1, 1, 1), 1) -- fond en morceaux autour du cadre de l'aperçu, plus bas
	window.AnchorPoint = Vector2.new(0.5, 0.5)
	window.Position = UDim2.fromScale(0.5, 0.5)
	window.Size = if compact then UDim2.fromScale(0.94, 0.94) else UDim2.fromScale(0.86, 0.86)
	window.Visible = false
	window.Active = true -- les touchers sur la fenêtre ne passent pas aux boutons dessous (dash, figure)
	round(window, UDim.new(0, if compact then 14 else 26))
	stroke(window, LINE, 1.5, 0)
	if not compact then
		keepRatio(window, 1336 / 850) -- proportions de la maquette
		local limit = Instance.new("UISizeConstraint")
		limit.MaxSize = Vector2.new(1336, 850)
		limit.Parent = window
	end
	local windowScale = Instance.new("UIScale")
	windowScale.Parent = window

	-- En-tête : logo, « COSMIC STORE », sous-titre ; à droite les pièces et le bouton fermer.
	local headerH = if compact then 0.15 else 0.12
	local logo = box(window, "Logo", mix(PANEL, VIOLET, 0.12), 0)
	logo.SizeConstraint = Enum.SizeConstraint.RelativeYY
	place(logo, 0.025, headerH * 0.2, headerH * 0.62, headerH * 0.62)
	round(logo, UDim.new(0.25, 0))
	stroke(logo, VIOLET, 1.5, 0.45)
	local ring = box(logo, "Planet", VIOLET, 1)
	ring.AnchorPoint = Vector2.new(0.5, 0.5)
	place(ring, 0.5, 0.5, 0.42, 0.42)
	round(ring, UDim.new(0.5, 0))
	stroke(ring, VIOLET, 2, 0)
	local orbit = box(logo, "Orbit", VIOLET, 1)
	orbit.AnchorPoint = Vector2.new(0.5, 0.5)
	place(orbit, 0.5, 0.5, 0.78, 0.22)
	orbit.Rotation = -25
	round(orbit, UDim.new(0.5, 0))
	stroke(orbit, VIOLET, 1.5, 0.1)

	local titleX = 0.025 + headerH * 0.62 * (if compact then 0.5 else 0.7) + 0.02
	local brand = text(window, "Title", "", DISPLAY, TEXT, 40)
	brand.RichText = true
	brand.Text = `{Texts.ShopBrand} <font color="#{VIOLET:ToHex()}">{Texts.ShopBrandAccent}</font>`
	place(brand, titleX, headerH * 0.2, 0.4, headerH * 0.42)
	local subtitle = text(window, "Subtitle", Texts.ShopSubtitle, BODY, MUTED, 13)
	place(subtitle, titleX, headerH * 0.66, 0.4, headerH * 0.18)

	local close = button(window, "Close", "X")
	close.AnchorPoint = Vector2.new(1, 0)
	close.SizeConstraint = Enum.SizeConstraint.RelativeYY
	place(close, 0.975, headerH * 0.22, headerH * 0.56, headerH * 0.56)
	close.BackgroundColor3 = PANEL
	stroke(close, LINE, 1.5, 0)
	close.Modal = true -- libère la souris tant que la boutique est ouverte (caméra libre, première personne)

	local purse = box(window, "Coins", PANEL, 0)
	purse.AnchorPoint = Vector2.new(1, 0)
	place(purse, 0.935, headerH * 0.22, 0.13, headerH * 0.56)
	round(purse, UDim.new(0.3, 0))
	stroke(purse, LINE, 1.5, 0)
	local purseCoin = coin(purse)
	purseCoin.AnchorPoint = Vector2.new(0, 0.5)
	place(purseCoin, 0.1, 0.5, 0.5, 0.5)
	purseCoin.SizeConstraint = Enum.SizeConstraint.RelativeYY
	local purseText = text(purse, "Amount", "0", DISPLAY, TEXT, 22)
	place(purseText, 0.36, 0.22, 0.58, 0.56)

	local divider = box(window, "Divider", LINE, 0)
	place(divider, 0, headerH, 1, 0)
	divider.Size = UDim2.new(1, 0, 0, 1)

	-- Onglets : un par catégorie, l'actif en dégradé violet.
	local tabsY, tabsH = headerH + 0.025, if compact then 0.1 else 0.075
	local tabs = box(window, "Tabs", PANEL, 1)
	place(tabs, 0.025, tabsY, 0.95, tabsH)
	local tabLayout = Instance.new("UIListLayout")
	tabLayout.FillDirection = Enum.FillDirection.Horizontal
	tabLayout.Padding = UDim.new(0.01, 0)
	tabLayout.SortOrder = Enum.SortOrder.LayoutOrder
	tabLayout.Parent = tabs

	-- Corps : catalogue à gauche, aperçu à droite.
	local bodyY = tabsY + tabsH + (if compact then 0.03 else 0.045)
	local bodyH = 0.97 - bodyY
	local leftW = if compact then 0.6 else 0.615
	local catalog = box(window, "Catalog", PANEL, 1)
	place(catalog, 0.025, bodyY, leftW, bodyH)

	local caption = text(catalog, "Caption", Texts.ShopCollection, DISPLAY, VIOLET, 12)
	place(caption, 0, 0, 0.6, if compact then 0.06 else 0.035)
	caption.Visible = not compact
	local heading = text(catalog, "Heading", "", DISPLAY, TEXT, 30)
	place(heading, 0, if compact then 0 else 0.045, 0.7, if compact then 0.09 else 0.07)
	local count = text(catalog, "Count", "", DISPLAY, MUTED, 12)
	count.TextXAlignment = Enum.TextXAlignment.Center
	count.BackgroundTransparency = 0
	count.BackgroundColor3 = PANEL
	count.AnchorPoint = Vector2.new(1, 0)
	place(count, 1, if compact then 0.01 else 0.05, 0.16, if compact then 0.07 else 0.05)
	round(count, UDim.new(0.3, 0))
	stroke(count, LINE, 1, 0)

	local filtersY = if compact then 0.12 else 0.14
	local filtersH = if compact then 0.09 else 0.065
	local filters = box(catalog, "Filters", PANEL, 1)
	place(filters, 0, filtersY, 1, filtersH)
	local filterLayout = Instance.new("UIListLayout")
	filterLayout.FillDirection = Enum.FillDirection.Horizontal
	filterLayout.Padding = UDim.new(0.012, 0)
	filterLayout.SortOrder = Enum.SortOrder.LayoutOrder
	filterLayout.Parent = filters

	local grid = Instance.new("ScrollingFrame")
	grid.Name = "Items"
	grid.BackgroundTransparency = 1
	grid.BorderSizePixel = 0
	local gridY = filtersY + filtersH + 0.03
	place(grid, 0, gridY, 1, 1 - gridY)
	grid.AutomaticCanvasSize = Enum.AutomaticSize.Y
	grid.CanvasSize = UDim2.new()
	grid.ScrollBarThickness = 4
	grid.ScrollBarImageColor3 = VIOLET
	grid.ScrollingDirection = Enum.ScrollingDirection.Y
	grid.Parent = catalog
	local gridPad = Instance.new("UIPadding")
	gridPad.PaddingTop = UDim.new(0, 3)
	gridPad.PaddingLeft = UDim.new(0, 3)
	gridPad.PaddingRight = UDim.new(0, 8)
	gridPad.Parent = grid
	local gridLayout = Instance.new("UIGridLayout")
	gridLayout.SortOrder = Enum.SortOrder.LayoutOrder
	gridLayout.Parent = grid
	-- Cartes aux proportions de la maquette (293 × 330 ; un peu moins hautes sur téléphone), calculées en pixels sur la largeur de la grille.
	local function sizeCells()
		local width = grid.AbsoluteSize.X - 20 -- marges (11) et barre de défilement, avec du jeu
		local cell = math.floor((width - 10 * (columns - 1)) / columns)
		gridLayout.CellPadding = UDim2.fromOffset(10, 10)
		gridLayout.CellSize = UDim2.fromOffset(cell, math.floor(cell * (if compact then 0.95 else 330 / 293)))
	end
	sizeCells()
	grid:GetPropertyChangedSignal("AbsoluteSize"):Connect(sizeCells)

	-- Aperçu de l'objet choisi.
	local previewX = 0.025 + leftW + 0.025
	local preview = box(window, "Preview", PANEL, 0.15)
	place(preview, previewX, bodyY, 0.975 - previewX, bodyH)
	round(preview, UDim.new(0, if compact then 10 else 18))
	local previewEdge = stroke(preview, LINE, 1.5, 0)
	local previewTitle = text(preview, "Header", Texts.ShopPreview, DISPLAY, MUTED, 13)
	place(previewTitle, 0.06, 0.025, 0.88, if compact then 0.07 else 0.045)
	preview.BackgroundTransparency = 1 -- le fond vient des morceaux de la fenêtre
	local stageY = if compact then 0.11 else 0.085
	local stageH = if compact then 0.42 else 0.5
	local stage = box(preview, "Stage", NIGHT, 1) -- trou : on y voit le jeu
	stage.Active = true -- un clic dans le trou ne passe pas au voile (qui fermerait la boutique)
	place(stage, 0, stageY, 1, stageH)
	corners(stage, VIOLET)

	-- Fond opaque de la fenêtre en 4 morceaux qui se chevauchent autour du trou ; leurs coins arrondis intérieurs
	-- (chevauchement de 2 rayons) sont cachés par le morceau voisin, seuls les 4 coins extérieurs restent arrondis.
	local holeX0, holeX1 = previewX, 0.975
	local holeY0 = bodyY + stageY * bodyH
	local holeY1 = holeY0 + stageH * bodyH
	local radius = if compact then 14 else 26
	local function piece(name: string, from: UDim2, to: UDim2)
		local p = box(window, name, mix(WINDOW_TOP, NIGHT, 0.5), 0)
		p.Position = from
		p.Size = to - from
		p.ZIndex = 0
		round(p, UDim.new(0, radius))
	end
	piece("BackTop", UDim2.fromScale(0, 0), UDim2.fromScale(1, holeY0))
	piece("BackLeft", UDim2.new(0, 0, holeY0, -2 * radius), UDim2.fromScale(holeX0, 1))
	piece("BackRight", UDim2.new(holeX1, 0, holeY0, -2 * radius), UDim2.new(1, 0, holeY1, 2 * radius))
	piece("BackBottom", UDim2.new(holeX0, -2 * radius, holeY1, 0), UDim2.fromScale(1, 1))

	local infoY = if compact then 0.56 else 0.61
	local itemName = text(preview, "Name", "", DISPLAY, TEXT, 34)
	place(itemName, 0.06, infoY, 0.6, if compact then 0.1 else 0.075)
	local tagHolder = box(preview, "TagHolder", PANEL, 1)
	tagHolder.AnchorPoint = Vector2.new(1, 0)
	place(tagHolder, 0.94, infoY + 0.012, 0.3, if compact then 0.07 else 0.045)
	local description = text(preview, "Description", "", BODY, MUTED, 16)
	description.TextWrapped = true
	description.TextYAlignment = Enum.TextYAlignment.Top
	place(description, 0.06, infoY + (if compact then 0.11 else 0.085), 0.88, if compact then 0.1 else 0.09)
	local priceRow = box(preview, "PriceRow", NIGHT, 0.3)
	place(priceRow, 0.06, if compact then 0.78 else 0.8, 0.88, if compact then 0.08 else 0.065)
	round(priceRow, UDim.new(0.25, 0))
	stroke(priceRow, LINE, 1, 0)
	local priceWord = text(priceRow, "Word", Texts.ShopPrice, DISPLAY, MUTED, 13)
	place(priceWord, 0.05, 0.25, 0.4, 0.5)
	local priceValue = text(priceRow, "Value", "", DISPLAY, TEXT, 20)
	priceValue.TextXAlignment = Enum.TextXAlignment.Right
	place(priceValue, 0.45, 0.2, 0.5, 0.6)
	local priceCoin = coin(priceRow)
	priceCoin.AnchorPoint = Vector2.new(1, 0.5)
	priceCoin.SizeConstraint = Enum.SizeConstraint.RelativeYY
	local action = button(preview, "Action", "")
	place(action, 0.06, if compact then 0.875 else 0.885, 0.88, if compact then 0.1 else 0.08)
	action.BackgroundTransparency = 1
	local actionFill = fillGradient(action, BUTTON_A, BUTTON_B)

	local currentCategory: Catalog.Category = Catalog.categories[1]
	local currentRarity: Catalog.Rarity? = nil -- nil : toutes
	local selected: Catalog.Item? = nil
	local confirmUntil = 0
	local tabButtons: { [string]: TextButton } = {}
	local spinning: RBXScriptConnection? = nil
	local dragInput: InputObject? = nil -- doigt ou clic qui fait tourner le personnage dans l'aperçu
	local outlines: { [string]: (boolean) -> () } = {} -- contour de chaque carte affichée, par id
	local redrawQueued = false

	-- Caméra du jeu fixe, derrière le vrai personnage comme en jeu (devant, elle passait dans le décor), qui le place au centre du trou de l'aperçu (sans rotation : ça donnait le tournis).
	local function startSpin()
		local cam = workspace.CurrentCamera
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if not (cam and root and root:IsA("BasePart")) then
			return
		end
		cam.CameraType = Enum.CameraType.Scriptable
		-- Côté d'où regardait la caméra du jeu à l'ouverture.
		local back = -cam.CFrame.LookVector * Vector3.new(1, 0, 1)
		local base = if back.Magnitude > 0.01 then back.Unit else -root.CFrame.LookVector
		spinning = RunService.RenderStepped:Connect(function()
			local target = root.Position + Vector3.new(0, 0.4, 0)
			-- Distance pour qu'environ 14 studs de haut (le personnage et son aura) remplissent le trou.
			local holeHeight = math.max(stage.AbsoluteSize.Y, 1)
			local distance = 14 * cam.ViewportSize.Y / (holeHeight * 2 * math.tan(math.rad(cam.FieldOfView) / 2))
			cam.CFrame = CFrame.lookAt(target + base * distance + Vector3.new(0, distance * 0.08, 0), target)
			local center = stage.AbsolutePosition + stage.AbsoluteSize / 2
			local ray = cam:ScreenPointToRay(center.X, center.Y)
			cam.CFrame = cam.CFrame.Rotation + (target - ray.Direction.Unit * distance)
		end)
	end

	local function stopSpin()
		dragInput = nil
		if spinning then
			spinning:Disconnect()
			spinning = nil
			local cam = workspace.CurrentCamera
			if cam then
				cam.CameraType = Enum.CameraType.Custom
			end
		end
	end

	-- Glisser dans l'aperçu fait tourner le personnage sur lui-même (la caméra ne bouge pas).
	-- Un seul doigt ou le bouton gauche ; le relâcher n'importe où arrête.
	stage.InputBegan:Connect(function(input: InputObject)
		local kind = input.UserInputType
		if not dragInput and (kind == Enum.UserInputType.MouseButton1 or kind == Enum.UserInputType.Touch) then
			dragInput = input
		end
	end)
	UserInputService.InputChanged:Connect(function(input: InputObject)
		local drag = dragInput
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if not (drag and spinning and root and root:IsA("BasePart")) then
			return
		end
		local follows = if drag.UserInputType == Enum.UserInputType.Touch
			then input == drag
			else input.UserInputType == Enum.UserInputType.MouseMovement
		if follows then
			root.CFrame = CFrame.new(root.Position) * CFrame.Angles(0, input.Delta.X * 0.015, 0) * root.CFrame.Rotation
		end
	end)
	UserInputService.InputEnded:Connect(function(input: InputObject)
		if input == dragInput or input.UserInputType == Enum.UserInputType.MouseButton1 then
			dragInput = nil
		end
	end)

	local redraw: () -> ()

	local function showPreview()
		local item = selected
		preview.Visible = item ~= nil
		if not item then
			return
		end
		local color = RARITY[item.rarity]
		local coins = wallet(player)
		local mine = owned(player)
		local equipped = Equipped.decode(player:GetAttribute("Equipped"))
		previewEdge.Color = mix(LINE, color, 0.35)
		if window.Visible then
			Cosmetics.tryOn(item.category, item.id)
		end
		itemName.Text = item.name
		tagHolder:ClearAllChildren()
		local tag = rarityTag(tagHolder, item.rarity)
		tag.Size = UDim2.fromScale(1, 1)
		description.Text = Texts.ShopDescriptions[item.category] or ""
		priceValue.Text = tostring(item.price)
		local priceWidth = priceValue.TextBounds.X
		priceCoin.Position = UDim2.new(0.95, -priceWidth - 6, 0.5, 0)
		priceCoin.Size = UDim2.fromScale(0.55, 0.55)

		local fill: { Color3 }
		if equipped[item.category] == item.id then
			action.Text = Texts.ShopUnequip
			fill = { Color3.fromHex("2f9e62"), Color3.fromHex("22704a") }
		elseif mine[item.id] then
			action.Text = Texts.ShopEquip
			fill = { Color3.fromHex("3b7fe0"), Color3.fromHex("3156b8") }
		elseif coins < item.price then
			action.Text = Texts.ShopNotEnough
			fill = { GREY, GREY }
		elseif os.clock() < confirmUntil then
			action.Text = `{Texts.ShopConfirm}  {item.price}`
			fill = { Color3.fromHex("f5a24d"), Color3.fromHex("d9732e") }
		else
			action.Text = Texts.ShopBuy
			fill = { BUTTON_A, BUTTON_B }
		end
		actionFill.Color = ColorSequence.new(fill[1], fill[2])
		action.AutoButtonColor = fill[1] ~= GREY
	end

	action.Activated:Connect(function()
		local item = selected
		if not item then
			return
		end
		local equipped = Equipped.decode(player:GetAttribute("Equipped"))
		if equipped[item.category] == item.id then
			Net.fireServer("Unequip", item.category)
		elseif owned(player)[item.id] then
			Net.fireServer("Equip", item.id)
		elseif wallet(player) >= item.price then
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

	local function card(item: Catalog.Item, order: number, mine: { [string]: true }, equipped: { [string]: string })
		local color = RARITY[item.rarity]
		local isSelected = selected == item
		local c = Instance.new("TextButton")
		c.Name = item.id
		c.Text = ""
		c.AutoButtonColor = false
		c.LayoutOrder = order
		c.BackgroundColor3 = PANEL
		c.BorderSizePixel = 0
		c.ClipsDescendants = true
		c.Parent = grid
		round(c, UDim.new(0, if compact then 8 else 12))
		local border = stroke(c, color, 1, 0)
		local function outline(on: boolean)
			border.Color = if on then color else mix(Color3.fromHex("233049"), color, 0.28)
			border.Thickness = if on then 2 else 1
		end
		outline(isSelected)
		outlines[item.id] = outline

		-- Visuel : fond sombre qui s'éclaire vers le bas dans la couleur de la rareté, anneau lumineux au centre.
		local art = box(c, "Art", Color3.new(1, 1, 1), 0)
		place(art, 0, 0, 1, 0.72)
		gradient(art, Color3.fromHex("070b14"), mix(Color3.fromHex("070b14"), color, 0.35), 90)
		local halo = box(art, "Halo", color, 0.82)
		halo.AnchorPoint = Vector2.new(0.5, 0.5)
		halo.SizeConstraint = Enum.SizeConstraint.RelativeYY
		place(halo, 0.5, 0.55, 0.78, 0.78)
		round(halo, UDim.new(0.5, 0))
		local ringIn = box(art, "Ring", color, 1)
		ringIn.AnchorPoint = Vector2.new(0.5, 0.5)
		ringIn.SizeConstraint = Enum.SizeConstraint.RelativeYY
		place(ringIn, 0.5, 0.55, 0.5, 0.5)
		round(ringIn, UDim.new(0.5, 0))
		stroke(ringIn, color, if compact then 2 else 3, 0)
		local core = box(art, "Core", mix(color, Color3.new(1, 1, 1), 0.5), 0.1)
		core.AnchorPoint = Vector2.new(0.5, 0.5)
		core.SizeConstraint = Enum.SizeConstraint.RelativeYY
		place(core, 0.5, 0.55, 0.12, 0.12)
		round(core, UDim.new(0.5, 0))
		-- Photo créée après l'anneau, donc par-dessus : l'anneau ne se voit que si elle ne se charge pas.
		local photo = IMAGES[item.id]
		if photo then
			local image = Instance.new("ImageLabel")
			image.Name = "Photo"
			image.Image = photo
			image.ScaleType = Enum.ScaleType.Crop
			image.BackgroundTransparency = 1
			image.Size = UDim2.fromScale(1, 1)
			image.Parent = art
		end
		local tag = rarityTag(c, item.rarity)
		place(tag, 0.05, 0.04, if compact then 0.5 else 0.42, 0.085)

		if equipped[item.category] == item.id then
			local check = text(c, "Check", "✓", DISPLAY, Color3.new(1, 1, 1), 16)
			check.TextXAlignment = Enum.TextXAlignment.Center
			check.BackgroundColor3 = color
			check.BackgroundTransparency = 0
			check.AnchorPoint = Vector2.new(1, 0)
			check.SizeConstraint = Enum.SizeConstraint.RelativeYY
			place(check, 0.95, 0.04, 0.085, 0.085)
			round(check, UDim.new(0.2, 0))
		end

		local foot = box(c, "Foot", mix(PANEL, color, 0.06), 0)
		place(foot, 0, 0.72, 1, 0.28)
		local edge = box(foot, "Edge", mix(Color3.fromHex("1c2740"), color, 0.23), 0)
		edge.Size = UDim2.new(1, 0, 0, 1)
		local name = text(foot, "Name", item.name, DISPLAY, TEXT, 18)
		place(name, 0.06, 0.1, 0.88, 0.42)
		local priceIcon = coin(foot)
		priceIcon.SizeConstraint = Enum.SizeConstraint.RelativeYY
		place(priceIcon, 0.06, 0.6, 0.26, 0.26)
		local price = text(foot, "Price", tostring(item.price), DISPLAY, TEXT, 15)
		place(price, 0.06 + (if compact then 0.14 else 0.1), 0.56, 0.4, 0.34)
		local stateText, stateColor = Texts.ShopStateBuy, MUTED
		if equipped[item.category] == item.id then
			stateText, stateColor = "✓ " .. Texts.ShopStateEquipped, EQUIPPED_GREEN
		elseif mine[item.id] then
			stateText, stateColor = "✓ " .. Texts.ShopStateOwned, TEXT
		end
		local state = text(foot, "State", stateText, BODY, stateColor, 13)
		state.TextXAlignment = Enum.TextXAlignment.Right
		place(state, 0.46, 0.6, 0.48, 0.28)

		c.Activated:Connect(function()
			local previous = selected
			if previous ~= item then
				local off = previous and outlines[previous.id]
				if off then
					off(false)
				end
				outline(true)
				selected = item
				confirmUntil = 0
				showPreview()
			end
		end)
	end

	local function visibleItems(): { Catalog.Item }
		local list = {}
		for _, item in Catalog.items do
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
		for _, child in filters:GetChildren() do
			if child:IsA("GuiButton") then
				child:Destroy()
			end
		end
		local counts: { [string]: number } = {}
		local total = 0
		for _, item in Catalog.items do
			if item.category == currentCategory then
				counts[item.rarity] = (counts[item.rarity] or 0) + 1
				total += 1
			end
		end
		local entries: { { rarity: Catalog.Rarity?, label: string, n: number } } =
			{ { rarity = nil, label = Texts.ShopAll, n = total } }
		for _, rarity in Catalog.rarities do
			if counts[rarity] then
				table.insert(
					entries,
					{ rarity = rarity :: Catalog.Rarity, label = Texts.ShopRarities[rarity], n = counts[rarity] }
				)
			end
		end
		for order, entry in entries do
			local active = entry.rarity == currentRarity
			local chip = Instance.new("TextButton")
			chip.Name = entry.label
			chip.Text = ""
			chip.AutoButtonColor = true
			chip.LayoutOrder = order
			chip.BackgroundColor3 = if active then mix(PANEL, VIOLET, 0.25) else PANEL
			chip.BorderSizePixel = 0
			chip.Size = UDim2.fromScale(if compact then 0.185 else 0.17, 1)
			chip.Parent = filters
			round(chip, UDim.new(0.25, 0))
			stroke(chip, if active then VIOLET else LINE, 1, if active then 0.3 else 0)
			local dot = box(chip, "Dot", if entry.rarity then RARITY[entry.rarity] else VIOLET, 0)
			dot.AnchorPoint = Vector2.new(0, 0.5)
			dot.SizeConstraint = Enum.SizeConstraint.RelativeYY
			place(dot, 0.08, 0.5, 0.22, 0.22)
			round(dot, UDim.new(0.5, 0))
			local word = text(chip, "Label", `{entry.label}  {entry.n}`, DISPLAY, if active then TEXT else MUTED, 13)
			place(word, 0.2, 0.25, 0.75, 0.5)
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
			local active = name == currentCategory
			local fill = tab:FindFirstChild("Fill")
			if fill and fill:IsA("GuiObject") then
				fill.Visible = active
			end
			tab.BackgroundColor3 = PANEL
			tab.TextColor3 = if active then TEXT else MUTED
			local edge = tab:FindFirstChildOfClass("UIStroke")
			if edge then
				edge.Color = if active then VIOLET else LINE
			end
		end
		heading.Text = Texts.ShopCategories[currentCategory] or currentCategory
		local list = visibleItems()
		count.Text = string.format(Texts.ShopItems, #list)
		drawFilters()
		for _, child in grid:GetChildren() do
			if child:IsA("GuiButton") then
				child:Destroy()
			end
		end
		table.clear(outlines)
		local mine = owned(player)
		local equipped = Equipped.decode(player:GetAttribute("Equipped"))
		if selected == nil or selected.category ~= currentCategory then
			selected = list[1]
		end
		for order, item in list do
			card(item, order, mine, equipped)
		end
		showPreview()
	end

	for order, category in Catalog.categories do
		local tab = button(tabs, category, Texts.ShopCategories[category] or category)
		tab.LayoutOrder = order
		tab.Size = UDim2.fromScale((1 - 0.01 * (#Catalog.categories - 1)) / #Catalog.categories, 1)
		local fill = fillGradient(tab, BUTTON_A, BUTTON_B).Parent :: GuiObject
		fill.Visible = false
		stroke(tab, LINE, 1.5, 0)
		tab.Activated:Connect(function()
			currentCategory = category :: Catalog.Category
			currentRarity = nil
			selected = nil
			confirmUntil = 0
			grid.CanvasPosition = Vector2.zero -- chaque onglet s'ouvre en haut de sa liste
			redraw()
		end)
		tabButtons[category] = tab
	end

	-- Fenêtre ouverte : le joueur ne bouge plus, ne saute plus, ne fait ni dash ni figure.
	local controls = (require(player:WaitForChild("PlayerScripts"):WaitForChild("PlayerModule")) :: any):GetControls()
	local prompt: ProximityPrompt? = nil
	local removing: RBXScriptConnection? = nil
	local pop = TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out)

	local function setOpen(visible: boolean)
		if window.Visible == visible then
			return
		end
		window.Visible = visible
		backdrop.Visible = visible
		openButton.Visible = not visible
		if prompt then
			prompt.Enabled = not visible
		end
		if visible then
			controls:Disable()
			-- Au-dessus du dash (High) et des figures : avale leurs touches tant que la boutique est ouverte.
			ContextActionService:BindActionAtPriority(BLOCK, function(_, state, input)
				if input.KeyCode == Enum.KeyCode.ButtonB and state == Enum.UserInputState.Begin then
					task.defer(setOpen, false) -- manette : B ferme la boutique (pas de souris pour viser X)
				end
				return Enum.ContextActionResult.Sink
			end, false, Enum.ContextActionPriority.High.Value + 1, table.unpack(BLOCKED))
			confirmUntil = 0
			removing = player.CharacterRemoving:Connect(function()
				setOpen(false) -- sinon la caméra resterait sur l'ancien personnage
			end)
			redraw()
			startSpin()
			windowScale.Scale = 0.92
			TweenService:Create(windowScale, pop, { Scale = 1 }):Play()
		else
			stopSpin()
			Cosmetics.tryOn(nil, nil)
			if removing then
				removing:Disconnect()
				removing = nil
			end
			ContextActionService:UnbindAction(BLOCK)
			controls:Enable()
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
	talk.KeyboardKeyCode = Enum.KeyCode.F -- E lance une figure (Controllers/Figures)
	talk.GamepadKeyCode = Enum.KeyCode.ButtonX -- Y lance une figure, B un dash
	talk.Triggered:Connect(function()
		setOpen(true)
	end)
	talk.Parent = root
	prompt = talk
end

return Shop
