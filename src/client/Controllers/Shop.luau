--!strict
-- Hub : fenêtre de la boutique en pièces (#159, GAME.md section 9), style cartoon de la maquette Figma (Controllers/Cartoon) :
-- bandeau (titre, pièces, fermer), onglets de catégorie à gauche, filtres par rareté, grille de cartes et, à droite, l'aperçu
-- de l'objet choisi (le vrai personnage qui porte l'objet, rareté, description, prix, bouton). Ouverte en parlant au vendeur
-- (Workspace.Hub.Shop.Seller) ou par le bouton SHOP à gauche de l'écran. Fenêtre ouverte : le joueur ne bouge plus.
-- Le client demande (Buy, Equip, Unequip), le serveur décide (Systems/Shop) : l'écran se redessine seulement quand
-- les attributs Wallet, Owned et Equipped du joueur changent, jamais en supposant que la demande a marché.
-- Image de la carte : photo de l'effet en jeu (IMAGES) ; sans photo, un anneau de la couleur de sa rareté.
-- Aperçu : les particules ne se dessinent pas dans une ViewportFrame, alors le cadre est un trou dans la fenêtre,
-- la caméra du jeu, fixe derrière le vrai personnage, le place dans ce trou (glisser le fait tourner) ; l'objet choisi est essayé sur lui
-- (Cosmetics.tryOn, vu par le joueur seulement).

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Cartoon = require(script.Parent.Cartoon)
local Catalog = require(ReplicatedStorage.Shared.Catalog)
local Cosmetics = require(script.Parent.Cosmetics)
local Freeze = require(script.Parent.Freeze)
local Settings = require(script.Parent.Settings)
local Equipped = require(ReplicatedStorage.Shared.Util.Equipped)
local Net = require(ReplicatedStorage.Shared.Net)
local Texts = require(ReplicatedStorage.Shared.Texts)

-- Photos des vraies auras (capturées dans Studio, envoyées sur Roblox le 17/12/2026), par id d'objet.
-- TEST BOUTIQUE : les photos « vfx-preview » ne se voient que sur le PC de BBCypher ; à publier avant une vraie sortie.
local IMAGES: { [string]: string } = {
	CrimsonRage = "rbxassetid://77610070283229",
	DivineWrath = "rbxassetid://112814651571761",
	SpiritGlow = "rbxasset://textures/vfx-preview/Photo_SpiritGlow.png",
	EmberDrift = "rbxasset://textures/vfx-preview/Photo_EmberDrift.png",
	TestCommon1 = "rbxasset://textures/vfx-preview/Photo_TestCommon1.png",
	TestCommon2 = "rbxasset://textures/vfx-preview/Photo_TestCommon2.png",
	TestCommon3 = "rbxasset://textures/vfx-preview/Photo_TestCommon3.png",
	TestCommon4 = "rbxasset://textures/vfx-preview/Photo_TestCommon4.png",
	TestCommon5 = "rbxasset://textures/vfx-preview/Photo_TestCommon5.png",
	TestCommon6 = "rbxasset://textures/vfx-preview/Photo_TestCommon6.png",
	FrostAura = "rbxasset://textures/vfx-preview/Photo_FrostAura.png",
	BattleAura = "rbxasset://textures/vfx-preview/Photo_BattleAura.png",
	TestRare1 = "rbxasset://textures/vfx-preview/Photo_TestRare1.png",
	TestRare2 = "rbxasset://textures/vfx-preview/Photo_TestRare2.png",
	TestRare3 = "rbxasset://textures/vfx-preview/Photo_TestRare3.png",
	TestRare4 = "rbxasset://textures/vfx-preview/Photo_TestRare4.png",
}
-- Couleur de chaque rareté (cartes, filtres, étiquettes) : dégradé clair → foncé.
local RARITY: { [Catalog.Rarity]: Cartoon.Pair } = {
	Common = Cartoon.GREEN,
	Rare = Cartoon.BLUE,
	Epic = Cartoon.VIOLET,
	Legendary = { Color3.fromHex("ffc23d"), Color3.fromHex("ff7a1f") },
}
-- Couleur de l'onglet de chaque catégorie (maquette Figma).
local TAB: { [string]: Cartoon.Pair } = {
	Trails = Cartoon.BLUE,
	Auras = Cartoon.VIOLET,
	Figures = Cartoon.GREEN,
	Counters = Cartoon.YELLOW,
	Emotes = Cartoon.RED,
}
local DIM = 0.4 -- transparence d'un onglet ou d'un filtre inactif

local CONFIRM_TIME = 3 -- secondes pendant lesquelles CONFIRM? attend le 2e appui

local Shop = { Place = "Hub" } -- hub seulement (Shared/Bootstrap)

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
local function rarityTag(parent: Instance, rarity: Catalog.Rarity): Frame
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

	-- Bouton SHOP toujours visible dans le hub, à gauche au milieu (le joystick mobile est en bas à gauche).
	local openButton = Cartoon.button(gui, "OpenShop", Texts.ShopTitle, Cartoon.YELLOW, 24)
	openButton.AnchorPoint = Vector2.new(0, 0.5)
	openButton.Position = UDim2.new(0, 12, 0.5, 0)
	openButton.SizeConstraint = Enum.SizeConstraint.RelativeYY
	openButton.Size = UDim2.fromScale(if compact then 0.2 else 0.13, if compact then 0.12 else 0.075)
	openButton.Rotation = -4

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
	local header = box(window, "Header", Color3.new(1, 1, 1), 0)
	place(header, 0, 0, 1, headerH)
	local yellow = Cartoon.YELLOW
	Cartoon.paint(header, yellow)
	Cartoon.corner(header, UDim.new(0, radius))
	-- Moitié basse du bandeau sans coins arrondis (mêmes couleurs que la moitié basse du dégradé).
	local headerFill = box(header, "Square", Color3.new(1, 1, 1), 0)
	place(headerFill, 0, 0.5, 1, 0.5)
	Cartoon.paint(headerFill, { yellow[1]:Lerp(yellow[2], 0.5), yellow[2] })
	local headerLine = box(header, "Line", Cartoon.INK, 0)
	headerLine.AnchorPoint = Vector2.new(0, 1)
	headerLine.Position = UDim2.fromScale(0, 1)
	headerLine.Size = UDim2.new(1, 0, 0, 3)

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

	local brand = Cartoon.label(header, "Title", Texts.ShopTitle .. " !", 44, nil, 3)
	brand.TextXAlignment = Enum.TextXAlignment.Left
	place(brand, if compact then 0.1 else 0.085, 0.16, 0.4, 0.66)

	local purse = box(header, "Coins", Color3.new(1, 1, 1), 0)
	purse.AnchorPoint = Vector2.new(1, 0.5)
	place(purse, 0.93, 0.5, if compact then 0.17 else 0.12, 0.56)
	Cartoon.paint(purse, Cartoon.ROW, true)
	Cartoon.corner(purse, UDim.new(0.3, 0))
	Cartoon.outline(purse, 3)
	local purseCoin = Cartoon.coin(purse)
	purseCoin.AnchorPoint = Vector2.new(0, 0.5)
	place(purseCoin, 0.1, 0.46, 0.5, 0.5)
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

	-- Fond opaque de la fenêtre en 4 morceaux qui se chevauchent autour du trou ; leurs coins arrondis intérieurs
	-- (chevauchement de 2 rayons) sont cachés par le morceau voisin, seuls les 4 coins extérieurs restent arrondis.
	local pw = 0.975 - previewX
	local holeX0, holeX1 = previewX + 0.04 * pw, previewX + 0.96 * pw
	local holeY0 = bodyY + stageY * bodyH
	local holeY1 = holeY0 + stageH * bodyH
	local function piece(name: string, from: UDim2, to: UDim2)
		local p = box(window, name, Cartoon.WINDOW[1]:Lerp(Cartoon.WINDOW[2], 0.5), 0)
		p.Position = from
		p.Size = to - from
		p.ZIndex = 0
		Cartoon.corner(p, UDim.new(0, radius))
	end
	piece("BackTop", UDim2.fromScale(0, 0), UDim2.fromScale(1, holeY0))
	piece("BackLeft", UDim2.new(0, 0, holeY0, -2 * radius), UDim2.fromScale(holeX0, 1))
	piece("BackRight", UDim2.new(holeX1, 0, holeY0, -2 * radius), UDim2.new(1, 0, holeY1, 2 * radius))
	piece("BackBottom", UDim2.new(holeX0, -2 * radius, holeY1, 0), UDim2.fromScale(1, 1))

	-- Assombrit le jeu tout autour du trou, jamais dedans : le personnage garde ses vraies couleurs.
	local far = 4000 -- pixels : dépasse l'écran de tous les côtés
	local function dim(from: UDim2, to: UDim2)
		local d = box(window, "Dim", Color3.fromHex("0b0820"), 0.45)
		d.Position = from
		d.Size = to - from
		d.ZIndex = -1
	end
	dim(UDim2.fromOffset(-far, -far), UDim2.new(holeX0, 0, 1, far)) -- gauche
	dim(UDim2.new(holeX1, 0, 0, -far), UDim2.new(1, far, 1, far)) -- droite
	dim(UDim2.new(holeX0, 0, 0, -far), UDim2.fromScale(holeX1, holeY0)) -- dessus
	dim(UDim2.fromScale(holeX0, holeY1), UDim2.new(holeX1, 0, 1, far)) -- dessous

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
	local actionCoin = Cartoon.coin(action)
	actionCoin.AnchorPoint = Vector2.new(0, 0.5)
	place(actionCoin, 0.07, 0.44, 0.44, 0.44)

	local currentCategory: Catalog.Category = Catalog.categories[1]
	local currentRarity: Catalog.Rarity? = nil -- nil : toutes
	local selected: Catalog.Item? = nil
	local confirmUntil = 0
	local tabButtons: { [string]: TextButton } = {}
	local spinning: RBXScriptConnection? = nil
	local dragInput: InputObject? = nil -- doigt ou clic qui fait tourner le personnage dans l'aperçu
	local dragX = 0 -- dernière position du pointeur (InputObject.Delta reste à 0 tant que la souris est libre)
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
			dragX = input.Position.X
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
			local angle = (input.Position.X - dragX) * 0.015
			dragX = input.Position.X
			root.CFrame = CFrame.new(root.Position) * CFrame.Angles(0, angle, 0) * root.CFrame.Rotation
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
		local coins = wallet(player)
		local mine = owned(player)
		local equipped = Equipped.decode(player:GetAttribute("Equipped"))
		if window.Visible then
			Cosmetics.tryOn(item.category, item.id)
		end
		itemName.Text = item.name
		tagHolder:ClearAllChildren()
		local tag = rarityTag(tagHolder, item.rarity)
		tag.Size = UDim2.fromScale(1, 1)
		description.Text = Texts.ShopDescriptions[item.category] or ""

		local fill, label, withCoin = Cartoon.GREEN, Texts.ShopBuy .. "  " .. item.price, true
		if equipped[item.category] == item.id then
			fill, label, withCoin = Cartoon.WHITE, Texts.ShopUnequip, false
		elseif mine[item.id] then
			fill, label, withCoin = Cartoon.BLUE, Texts.ShopEquip, false
		elseif coins < item.price then
			fill, label, withCoin = Cartoon.GREY, Texts.ShopNotEnough, false
		elseif os.clock() < confirmUntil then
			fill, label = Cartoon.YELLOW, `{Texts.ShopConfirm}  {item.price}`
		end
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
		local pair = RARITY[item.rarity]
		local c = Instance.new("TextButton")
		c.Name = item.id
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
		outline(selected == item)
		outlines[item.id] = outline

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
		-- Étiquette de rareté penchée qui dépasse du coin.
		local tag = rarityTag(c, item.rarity)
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

		local name = Cartoon.label(c, "Name", Cartoon.upper(item.name), 20, nil, 2)
		place(name, 0.05, 0.62, 0.9, 0.13)

		-- État : équipé (blanc), possédé (bouton bleu EQUIP) ou prix (vert, avec une pièce).
		local state = box(c, "State", Color3.new(1, 1, 1), 0)
		state.AnchorPoint = Vector2.new(0.5, 0.5)
		place(state, 0.5, 0.86, 0.74, 0.15)
		Cartoon.corner(state, UDim.new(0.3, 0))
		Cartoon.outline(state, 2.5)
		local stateText = Cartoon.label(state, "Text", "", 18, nil, 2)
		place(stateText, 0.06, 0.12, 0.88, 0.66)
		if equipped[item.category] == item.id then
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
		else
			Cartoon.paint(state, Cartoon.GREEN, true)
			stateText.Text = tostring(item.price)
			place(stateText, 0.3, 0.12, 0.64, 0.66)
			local priceCoin = Cartoon.coin(state)
			priceCoin.AnchorPoint = Vector2.new(0, 0.5)
			place(priceCoin, 0.1, 0.46, 0.6, 0.6)
		end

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
			setActive(tab, name == currentCategory)
		end
		local list = visibleItems()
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
		local tab = Cartoon.button(
			tabs,
			category,
			Texts.ShopCategories[category] or category,
			TAB[category] or Cartoon.BLUE,
			22
		)
		tab.LayoutOrder = order
		tab.Size = UDim2.fromScale(1, if compact then 0.15 else 0.12)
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
	talk.Triggered:Connect(function()
		setOpen(true)
	end)
	talk.Parent = root
	prompt = talk
end

return Shop
