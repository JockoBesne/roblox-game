--!strict
-- Interface pendant la manche (GAME.md, sections 2, 4 et 5) : cœurs, vague, minuteur, pièces, jauge du dash, case Joker.
-- Affichage seulement : RoundView branche ces fonctions sur l'état publié par le serveur ; les cases Joker lisent elles-mêmes
-- les attributs Joker, Joker2 et ceux des cartes (Ghost, Phoenix…) du joueur.
-- Tout en haut sauf la jauge du dash (centre bas) : les coins du bas sont au joystick et aux boutons mobiles.
-- Style « retransmission sportive » premium : panneaux en verre sombre dégradé, chiffres Montserrat, cœurs et pièce
-- dessinés en formes (pas d'image à publier), petites particules d'interface aux gains et aux pertes.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Settings = require(script.Parent.Settings)
local BonusData = require(ReplicatedStorage.Shared.BonusData)
local Cartoon = require(script.Parent.Cartoon)
local CardArt = require(ReplicatedStorage.Shared.CardArt)
local Config = require(ReplicatedStorage.Shared.Config)
local Texts = require(ReplicatedStorage.Shared.Texts)

local MAX_HEARTS = Config.Lives.Max
local LOW_TIME = 5 -- secondes : le minuteur passe en rouge et bat
-- « Vague %d » → « VAGUE » : l'étiquette du badge, le numéro est écrit en dessous.
local WAVE_TAG = string.upper((string.gsub(Texts.Wave, "%s*%%d%s*", "")))
local JOKER_TAG = "JOKER"

local MONTSERRAT = "rbxasset://fonts/families/Montserrat.json"
local NUMBER_FONT = Font.new(MONTSERRAT, Enum.FontWeight.Heavy, Enum.FontStyle.Italic) -- chiffres
local TAG_FONT = Font.new(MONTSERRAT, Enum.FontWeight.ExtraBold) -- étiquettes en capitales

local WHITE = Color3.new(1, 1, 1)
local INK = Color3.fromRGB(10, 12, 20) -- contour des textes
local PANEL = Color3.fromRGB(11, 16, 32) -- « verre sombre »
local PANEL_GLASS = ColorSequence.new(Color3.fromRGB(38, 48, 86), Color3.fromRGB(9, 12, 26)) -- reflet en haut
local PANEL_TRANSPARENCY = 0.18
local RIM_TRANSPARENCY = 0.82 -- liseré blanc des panneaux
local DANGER = Color3.fromRGB(255, 59, 78)
local ACCENT = ColorSequence.new(Color3.fromRGB(255, 214, 90), Color3.fromRGB(255, 112, 20)) -- badge de vague
local BADGE_INK = Color3.fromRGB(48, 18, 0)
-- Cœur en relief : couches de rouge de plus en plus claires vers le haut à gauche (la lumière), plus un reflet.
-- `empty` : couleur du même calque pour un cœur perdu (opaque : pas de CanvasGroup, que certains appareils
-- affichent sans sa transparence ni sa teinte).
type HeartLayer = { color: Color3, empty: Color3, size: number, x: number, y: number }
local HEART_LAYERS: { HeartLayer } = {
	{ color = Color3.fromRGB(70, 0, 14), empty = Color3.fromRGB(20, 22, 34), size = 1, x = 0.5, y = 0.5 }, -- contour
	{ color = Color3.fromRGB(185, 8, 32), empty = Color3.fromRGB(48, 44, 60), size = 0.84, x = 0.5, y = 0.49 }, -- ombre
	{ color = Color3.fromRGB(228, 28, 52), empty = Color3.fromRGB(56, 52, 70), size = 0.7, x = 0.47, y = 0.45 },
	{ color = Color3.fromRGB(250, 70, 88), empty = Color3.fromRGB(64, 60, 80), size = 0.48, x = 0.41, y = 0.39 }, -- lumière
}
local GOLD = Color3.fromRGB(255, 216, 77)
local COIN_FILL = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 245, 180)),
	ColorSequenceKeypoint.new(0.5, Color3.fromRGB(255, 200, 40)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(215, 130, 0)),
})
local COIN_RIM = Color3.fromRGB(120, 70, 0)
local DASH_TRACK = Color3.fromRGB(60, 64, 88)
local DASH_CHARGING = Color3.fromRGB(47, 123, 255)
local DASH_READY = Color3.fromRGB(77, 227, 255)
local DASH_SECOND = Color3.fromRGB(170, 90, 255) -- 2e charge du Double dash : violet

local POP_OUT = TweenInfo.new(0.1, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local POP_BACK = TweenInfo.new(0.18, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
local GAIN_FLOAT = TweenInfo.new(0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local COUNT_UP = 0.45 -- secondes : le compteur de pièces défile jusqu'au nouveau total

type Heart = {
	slot: Frame,
	scale: UIScale,
	layers: { { parts: { Frame }, layer: HeartLayer } },
	shines: { Frame },
}

type JokerSlot = {
	frame: Frame,
	scale: UIScale,
	art: ImageLabel,
	rim: UIStroke,
	name: TextLabel,
	empty: TextLabel,
}

type Gui = {
	screen: ScreenGui,
	livesPanel: Frame,
	livesRim: UIStroke,
	livesRatio: UIAspectRatioConstraint,
	hearts: { Heart },
	recoveryBar: Frame,
	recoveryFill: Frame,
	badge: Frame,
	badgeScale: UIScale,
	badgeShine: UIGradient,
	wave: TextLabel,
	waveRim: UIStroke,
	timerColumn: Frame,
	timer: TextLabel,
	timerScale: UIScale,
	timerFill: Frame,
	coins: TextLabel,
	coinScale: UIScale,
	coinIcon: Frame,
	coinsPanel: Frame,
	dashTrack: Frame,
	dashRight: UIGradient,
	dashLeft: UIGradient,
	dashFills: { Frame },
	dashScale: UIScale,
	dashIcon: TextLabel,
	dashHalo: UIStroke,
	jokers: { JokerSlot },
}

local HUD = { Place = "Match" } -- partie seulement (Shared/Bootstrap)

local gui: Gui? = nil
local shownLives = -1
local shownMax = -1
local lastGainFx = -math.huge -- les gains de pièces peuvent arriver en rafale : effets au plus toutes les 0,3 s
local shownCoins = -1
local countedCoins = 0 -- valeur affichée pendant le défilement
local countToken = 0
local shownStored = -1
local shownCharges = -1
local shownDash = -1
local timerMax: number? = nil -- durée de l'étape en cours, pour la barre du temps restant
local shownLeft = -1 -- secondes affichées par le minuteur
local shownWave = -1
local shownJokers = { "", "" } -- id de la carte affichée dans chaque case joker ("" = case vide)
local visible = false

-- Petit grossissement puis retour : un changement se remarque sans gêner.
local function pop(scale: UIScale, size: number?)
	local out = TweenService:Create(scale, POP_OUT, { Scale = size or 1.2 })
	out.Completed:Once(function(state)
		if state == Enum.PlaybackState.Completed then
			TweenService:Create(scale, POP_BACK, { Scale = 1 }):Play()
		end
	end)
	out:Play()
end

local function addScale(parent: Instance): UIScale
	local scale = Instance.new("UIScale")
	scale.Parent = parent
	return scale
end

local function addCorner(parent: Instance, radius: number)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(radius, 0)
	corner.Parent = parent
end

local function addStroke(parent: Instance, color: Color3, thickness: number, transparency: number): UIStroke
	local stroke = Instance.new("UIStroke")
	stroke.Color = color
	stroke.Thickness = thickness
	stroke.Transparency = transparency
	stroke.Parent = parent
	return stroke
end

-- Dégradé vertical (haut → bas). Il teinte la couleur de l'objet : celle-ci doit être blanche.
local function addVerticalGradient(parent: Instance, colors: ColorSequence): UIGradient
	local gradient = Instance.new("UIGradient")
	gradient.Color = colors
	gradient.Rotation = 90
	gradient.Parent = parent
	return gradient
end

-- Texte qui remplit sa boîte, plafonné, avec un contour sombre (lisible sur n'importe quel décor).
local function makeLabel(parent: Instance, name: string, maxSize: number, font: Font, outlined: boolean): TextLabel
	local label = Instance.new("TextLabel")
	label.Name = name
	label.BackgroundTransparency = 1
	label.FontFace = font
	label.TextColor3 = WHITE
	label.TextScaled = true
	label.Parent = parent
	local limit = Instance.new("UITextSizeConstraint")
	limit.MaxTextSize = maxSize
	limit.Parent = label
	if outlined then
		addStroke(label, INK, 1.5, 0.35)
	end
	return label
end

local function makeList(parent: Instance, direction: Enum.FillDirection, padding: UDim)
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = direction
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = padding
	layout.Parent = parent
end

-- Largeur réglée par la hauteur : l'élément garde sa forme quand le panneau s'adapte à son contenu.
local function keepRatio(object: GuiObject, ratio: number)
	object.Size = UDim2.fromScale(1, object.Size.Y.Scale)
	local constraint = Instance.new("UIAspectRatioConstraint")
	constraint.AspectRatio = ratio
	constraint.DominantAxis = Enum.DominantAxis.Height
	constraint.Parent = object
end

local HEART_SLOT = 1.05 -- largeur d'une case de cœur, en hauteurs de contenu

-- Rapport largeur / hauteur du panneau des vies pour n cœurs (cases + marges).
local function livesRatio(count: number): number
	return count * 0.95 + 0.55
end

-- Panneau « verre sombre » arrondi : dégradé (reflet en haut) et liseré clair, ancré en haut de l'écran.
-- Hauteur en Scale ; largeur ajustée au contenu (cœurs cachés, minuteur masqué : le panneau rétrécit).
local function makePanel(parent: Instance, name: string, anchorX: number, x: number, height: number): (Frame, UIStroke)
	local panel = Instance.new("Frame")
	panel.Name = name
	panel.AnchorPoint = Vector2.new(anchorX, 0)
	panel.Position = UDim2.fromScale(x, 0.015)
	panel.Size = UDim2.fromScale(0, height)
	panel.AutomaticSize = Enum.AutomaticSize.X
	panel.BackgroundColor3 = WHITE
	panel.BackgroundTransparency = PANEL_TRANSPARENCY
	panel.Parent = parent
	addVerticalGradient(panel, PANEL_GLASS)
	addCorner(panel, 0.35)
	local rim = addStroke(panel, WHITE, 1.5, RIM_TRANSPARENCY)
	rim.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, 12) -- marges en pixels : la largeur dépend du contenu
	padding.PaddingRight = UDim.new(0, 14)
	padding.PaddingTop = UDim.new(0.12, 0)
	padding.PaddingBottom = UDim.new(0.12, 0)
	padding.Parent = panel
	makeList(panel, Enum.FillDirection.Horizontal, UDim.new(0, 8))
	return panel, rim
end

local function makeCircle(parent: Instance, name: string, color: Color3): Frame
	local circle = Instance.new("Frame")
	circle.Name = name
	circle.BackgroundColor3 = color
	circle.BorderSizePixel = 0
	circle.Parent = parent
	addCorner(circle, 0.5)
	return circle
end

local function centered(frame: GuiObject, size: number)
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Position = UDim2.fromScale(0.5, 0.5)
	frame.Size = UDim2.fromScale(size, size)
end

-- Forme de cœur pleine dans un carré (taille et centre en fraction du parent) : deux disques sur les côtés hauts
-- d'un carré tourné de 45°.
local function heartShape(parent: Instance, color: Color3, size: number, x0: number, y0: number): { Frame }
	local box = Instance.new("Frame")
	box.Name = "Shape"
	box.BackgroundTransparency = 1
	box.AnchorPoint = Vector2.new(0.5, 0.5)
	box.Position = UDim2.fromScale(x0, y0)
	box.Size = UDim2.fromScale(size, size)
	box.Parent = parent
	local parts: { Frame } = {}
	for _, x in { 0.316, 0.684 } do
		local lobe = makeCircle(box, "Lobe", color)
		table.insert(parts, lobe)
		lobe.AnchorPoint = Vector2.new(0.5, 0.5)
		lobe.Position = UDim2.fromScale(x, 0.35)
		lobe.Size = UDim2.fromScale(0.52, 0.52)
	end
	local tip = Instance.new("Frame")
	tip.Name = "Tip"
	tip.BackgroundColor3 = color
	tip.BorderSizePixel = 0
	tip.AnchorPoint = Vector2.new(0.5, 0.5)
	tip.Position = UDim2.fromScale(0.5, 0.534)
	tip.Size = UDim2.fromScale(0.52, 0.52)
	tip.Rotation = 45
	tip.Parent = box
	table.insert(parts, tip)
	return parts
end

-- Cœur rouge en relief : contour sombre, couches de rouge éclairées en haut à gauche, reflet blanc.
local function makeHeart(parent: Instance, order: number): Heart
	local slot = Instance.new("Frame")
	slot.Name = "Slot" .. order
	slot.LayoutOrder = order
	slot.BackgroundTransparency = 1
	slot.Size = UDim2.fromScale(1, 1)
	keepRatio(slot, HEART_SLOT)
	slot.Parent = parent

	local holder = Instance.new("Frame")
	holder.Name = "Heart"
	holder.BackgroundTransparency = 1
	holder.SizeConstraint = Enum.SizeConstraint.RelativeYY
	centered(holder, 1.08)
	holder.Parent = slot
	local scale = addScale(holder)

	local layers = {}
	for _, layer in HEART_LAYERS do
		table.insert(layers, { parts = heartShape(holder, layer.color, layer.size, layer.x, layer.y), layer = layer })
	end
	local shine = makeCircle(holder, "Shine", WHITE)
	shine.AnchorPoint = Vector2.new(0.5, 0.5)
	shine.BackgroundTransparency = 0.2
	shine.Position = UDim2.fromScale(0.3, 0.3)
	shine.Size = UDim2.fromScale(0.2, 0.11)
	shine.Rotation = -40
	local glint = makeCircle(holder, "Glint", WHITE)
	glint.AnchorPoint = Vector2.new(0.5, 0.5)
	glint.BackgroundTransparency = 0.35
	glint.Position = UDim2.fromScale(0.44, 0.24)
	glint.Size = UDim2.fromScale(0.06, 0.06)
	return { slot = slot, scale = scale, layers = layers, shines = { shine, glint } }
end

-- Particules d'interface : petits éclats qui partent du centre d'un élément et s'effacent.
local function burst(screen: ScreenGui, from: GuiObject, color: Color3, count: number, reach: number, round: boolean)
	local center = from.AbsolutePosition + from.AbsoluteSize / 2
	local size = math.max(from.AbsoluteSize.Y * 0.18, 4)
	for _ = 1, count do
		local bit = Instance.new("Frame")
		bit.Name = "Spark"
		bit.BorderSizePixel = 0
		bit.BackgroundColor3 = color
		bit.AnchorPoint = Vector2.new(0.5, 0.5)
		bit.Position = UDim2.fromOffset(center.X, center.Y)
		bit.Size = UDim2.fromOffset(size, size)
		bit.Rotation = math.random(0, 90)
		bit.ZIndex = 20
		if round then
			addCorner(bit, 0.5)
		end
		bit.Parent = screen
		local angle = math.random() * math.pi * 2
		local distance = reach * (0.6 + 0.6 * math.random()) * from.AbsoluteSize.Y
		local tween = TweenService:Create(
			bit,
			TweenInfo.new(0.45 + 0.2 * math.random(), Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{
				Position = UDim2.fromOffset(
					center.X + math.cos(angle) * distance,
					center.Y + math.sin(angle) * distance + 0.3 * distance
				),
				Size = UDim2.fromOffset(1, 1),
				BackgroundTransparency = 1,
				Rotation = bit.Rotation + math.random(-180, 180),
			}
		)
		tween.Completed:Once(function()
			bit:Destroy()
		end)
		tween:Play()
	end
end

-- Une moitié de la jauge : un disque entier, coupé par sa boîte, dont un dégradé net cache une moitié.
-- Tourner le dégradé fait avancer la partie pleine dans le sens des aiguilles d'une montre.
local function makeHalf(parent: Instance, name: string, right: boolean): (UIGradient, Frame)
	local clip = Instance.new("Frame")
	clip.Name = name
	clip.BackgroundTransparency = 1
	clip.ClipsDescendants = true
	clip.Size = UDim2.fromScale(0.5, 1)
	clip.Position = UDim2.fromScale(if right then 0.5 else 0, 0)
	clip.Parent = parent

	local disk = makeCircle(clip, "Fill", DASH_CHARGING)
	disk.Size = UDim2.fromScale(2, 1)
	disk.Position = UDim2.fromScale(if right then -1 else 0, 0)

	local gradient = Instance.new("UIGradient")
	gradient.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.5, 0),
		NumberSequenceKeypoint.new(0.501, 1),
		NumberSequenceKeypoint.new(1, 1),
	})
	gradient.Rotation = if right then 0 else 180 -- jauge vide tant que setDashCharge n'a pas été appelée
	gradient.Parent = disk
	return gradient, disk
end

-- Pièce dorée : disque en dégradé, liseré, anneau intérieur, étoile et reflet. Dans une case carrée avec de la marge :
-- le liseré déborde de la pièce sans être coupé par le bord du panneau.
local function makeCoin(parent: Instance): Frame
	local box = Instance.new("Frame")
	box.Name = "CoinBox"
	box.LayoutOrder = 1
	box.BackgroundTransparency = 1
	box.Size = UDim2.fromScale(1, 1)
	keepRatio(box, 1)
	box.Parent = parent

	local coin = makeCircle(box, "CoinIcon", WHITE)
	centered(coin, 0.86)
	addVerticalGradient(coin, COIN_FILL)
	addStroke(coin, COIN_RIM, 2, 0).ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	local ring = makeCircle(coin, "Ring", WHITE)
	ring.BackgroundTransparency = 1
	centered(ring, 0.68)
	addStroke(ring, COIN_RIM, 1.5, 0.35).ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	local star = makeLabel(coin, "Star", 40, TAG_FONT, false)
	star.Text = "★"
	star.TextColor3 = Color3.fromRGB(255, 250, 215)
	centered(star, 0.55)
	local shine = makeCircle(coin, "Shine", WHITE)
	shine.BackgroundTransparency = 0.45
	shine.Position = UDim2.fromScale(0.2, 0.14)
	shine.Size = UDim2.fromScale(0.24, 0.14)
	shine.Rotation = -35
	return coin
end

-- Case Joker : une carte épique ou légendaire tenue (son dessin, liseré de sa rareté). Vide : case en pointillé clair.
local function makeJoker(row: Frame, order: number): JokerSlot
	local slot = Instance.new("Frame")
	slot.Name = "Joker" .. order
	slot.LayoutOrder = order
	slot.Size = UDim2.fromScale(1, 1)
	slot.BackgroundColor3 = WHITE
	slot.BackgroundTransparency = PANEL_TRANSPARENCY
	slot.Parent = row
	keepRatio(slot, 1.5) -- dessins 600×400
	addVerticalGradient(slot, PANEL_GLASS)
	addCorner(slot, 0.14)
	local rim = addStroke(slot, WHITE, 2, 0.75)
	rim.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	local scale = addScale(slot)

	local art = Instance.new("ImageLabel")
	art.Name = "Art"
	art.BackgroundTransparency = 1
	art.ScaleType = Enum.ScaleType.Crop
	art.Size = UDim2.fromScale(1, 1)
	art.Visible = false
	art.Parent = slot
	addCorner(art, 0.14)

	-- Bandeau du nom en bas de la carte.
	local name = makeLabel(slot, "Name", 16, TAG_FONT, true)
	name.AnchorPoint = Vector2.new(0.5, 1)
	name.Position = UDim2.fromScale(0.5, 0.97)
	name.Size = UDim2.fromScale(0.92, 0.24)
	name.Visible = false

	local empty = makeLabel(slot, "Empty", 16, TAG_FONT, false)
	empty.Text = "?"
	empty.TextTransparency = 0.6
	centered(empty, 0.6)
	empty.Size = UDim2.fromScale(0.5, 0.55)

	-- Étiquette « JOKER » au-dessus de la case, toujours là : on sait à quoi elle sert.
	local tag = makeLabel(slot, "Tag", 12, TAG_FONT, true)
	tag.Text = JOKER_TAG
	tag.AnchorPoint = Vector2.new(0, 0.5)
	tag.Position = UDim2.fromScale(0.06, 0)
	tag.Size = UDim2.fromScale(0.5, 0.2)
	tag.TextXAlignment = Enum.TextXAlignment.Left
	tag.ZIndex = 3
	return { frame = slot, scale = scale, art = art, rim = rim, name = name, empty = empty }
end

local function build(screen: ScreenGui): Gui
	-- Petit écran (téléphone) : panneaux et jauge plus grands pour rester lisibles.
	-- Taille lue une fois, à la création : suffit pour un jeu en paysage sur téléphone.
	local smallScreen = workspace.CurrentCamera.ViewportSize.Y < 500
	local panelHeight = if smallScreen then 0.1 else 0.08

	-- Cœurs, en haut à gauche. Largeur fixée par setLives (rapport largeur / hauteur selon le nombre de cœurs).
	local livesPanel, livesRim = makePanel(screen, "Lives", 0, 0.02, panelHeight)
	livesPanel.AutomaticSize = Enum.AutomaticSize.None
	keepRatio(livesPanel, livesRatio(MAX_HEARTS))
	local livesLayout = livesPanel:FindFirstChildOfClass("UIListLayout") :: UIListLayout
	livesLayout.Padding = UDim.new(0, 2)
	local hearts: { Heart } = {}
	for i = 1, MAX_HEARTS do
		hearts[i] = makeHeart(livesPanel, i)
	end
	-- Bonus Récupération : fine barre au bas du panneau des cœurs, qui se remplit jusqu'au retour d'un cœur.
	-- Posée sur l'écran (pas dans le panneau, qui range ses enfants en ligne) et placée par setRecovery.
	local recoveryBar = Instance.new("Frame")
	recoveryBar.Name = "Recovery"
	recoveryBar.BackgroundColor3 = DASH_TRACK
	recoveryBar.BorderSizePixel = 0
	recoveryBar.ZIndex = 5
	recoveryBar.Visible = false
	recoveryBar.Parent = screen
	addCorner(recoveryBar, 0.5)
	local recoveryFill = Instance.new("Frame")
	recoveryFill.Name = "Fill"
	recoveryFill.BackgroundColor3 = HEART_LAYERS[4].color
	recoveryFill.BorderSizePixel = 0
	recoveryFill.ZIndex = 6
	recoveryFill.Size = UDim2.fromScale(0, 1)
	recoveryFill.Parent = recoveryBar
	addCorner(recoveryFill, 0.5)

	-- Tableau de vague, en haut au centre : badge orange avec le numéro, puis minuteur et barre du temps.
	local wavePanel, waveRim = makePanel(screen, "Wave", 0.5, 0.5, panelHeight * 1.15)
	-- Vague et pièces montent dans la bande de la barre Roblox ; les cœurs restent dessous.
	local badge = Instance.new("Frame")
	badge.Name = "Badge"
	badge.LayoutOrder = 1
	badge.Size = UDim2.fromScale(1, 1)
	badge.BackgroundColor3 = WHITE
	badge.Parent = wavePanel
	keepRatio(badge, 1.05)
	addCorner(badge, 0.22)
	addVerticalGradient(badge, ACCENT)
	addStroke(badge, Color3.fromRGB(255, 236, 170), 1.5, 0.3).ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	local badgeScale = addScale(badge)
	local tag = makeLabel(badge, "Tag", 14, TAG_FONT, false)
	tag.AnchorPoint = Vector2.new(0.5, 0)
	tag.Position = UDim2.fromScale(0.5, 0.07)
	tag.Size = UDim2.fromScale(0.8, 0.22)
	tag.Text = WAVE_TAG
	tag.TextColor3 = BADGE_INK
	tag.TextTransparency = 0.2
	local wave = makeLabel(badge, "WaveNumber", 52, NUMBER_FONT, false)
	wave.AnchorPoint = Vector2.new(0.5, 0.5)
	wave.Position = UDim2.fromScale(0.47, 0.62) -- un peu à gauche : l'italique penche à droite
	wave.Size = UDim2.fromScale(0.9, 0.62)
	wave.TextColor3 = BADGE_INK
	-- Reflet qui traverse le badge quand la vague change.
	local sheen = Instance.new("Frame")
	sheen.Name = "Sheen"
	sheen.BackgroundColor3 = WHITE
	sheen.BackgroundTransparency = 0
	sheen.Size = UDim2.fromScale(1, 1)
	sheen.Position = UDim2.fromScale(0, 0)
	sheen.ZIndex = 4
	sheen.Parent = badge
	addCorner(sheen, 0.22)
	local badgeShine = Instance.new("UIGradient")
	badgeShine.Rotation = 20
	badgeShine.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.42, 1),
		NumberSequenceKeypoint.new(0.5, 0.35),
		NumberSequenceKeypoint.new(0.58, 1),
		NumberSequenceKeypoint.new(1, 1),
	})
	badgeShine.Offset = Vector2.new(-1, 0)
	badgeShine.Parent = sheen

	local timerColumn = Instance.new("Frame")
	timerColumn.Name = "TimerColumn"
	timerColumn.LayoutOrder = 2
	timerColumn.BackgroundTransparency = 1
	timerColumn.Size = UDim2.fromScale(1, 1)
	keepRatio(timerColumn, 2.3)
	timerColumn.Visible = false
	timerColumn.Parent = wavePanel
	makeList(timerColumn, Enum.FillDirection.Vertical, UDim.new(0.08, 0))
	local timer = makeLabel(timerColumn, "Timer", 48, NUMBER_FONT, true)
	timer.LayoutOrder = 1
	timer.Size = UDim2.fromScale(1, 0.66)
	local timerScale = addScale(timer)
	local track = Instance.new("Frame")
	track.Name = "TimeBar"
	track.LayoutOrder = 2
	track.Size = UDim2.fromScale(1, 0.13)
	track.BackgroundColor3 = WHITE
	track.BackgroundTransparency = 0.85
	track.Parent = timerColumn
	addCorner(track, 0.5)
	local timerFill = Instance.new("Frame")
	timerFill.Name = "Left"
	timerFill.Size = UDim2.fromScale(1, 1)
	timerFill.BackgroundColor3 = WHITE
	timerFill.Parent = track
	addCorner(timerFill, 0.5)
	local fillShade = Instance.new("UIGradient")
	fillShade.Transparency = NumberSequence.new(0.35, 0)
	fillShade.Parent = timerFill

	-- Pièces, en haut à droite, au bord de l'écran, sur la ligne des boutons de Roblox.
	local coinsPanel = makePanel(screen, "Coins", 1, 1, panelHeight)
	coinsPanel.AnchorPoint = Vector2.new(1, 0.5)
	local maxHeight = Instance.new("UISizeConstraint")
	maxHeight.MaxSize = Vector2.new(math.huge, 44) -- tient dans la barre, comme au hub (Controllers/Wallet)
	maxHeight.Parent = coinsPanel
	-- La hauteur de la barre Roblox n'est connue qu'après son chargement : on suit ses changements.
	local function lift()
		local bar = GuiService.TopbarInset.Height
		wavePanel.Position = UDim2.new(0.5, 0, 0, 8 - bar)
		coinsPanel.Position = UDim2.new(1, -4, 0, -bar / 2)
	end
	lift()
	GuiService:GetPropertyChangedSignal("TopbarInset"):Connect(lift)
	local coinIcon = makeCoin(coinsPanel)
	local coins = makeLabel(coinsPanel, "CoinsLabel", 44, NUMBER_FONT, true)
	coins.LayoutOrder = 2
	coins.Size = UDim2.fromScale(1, 0.92)
	keepRatio(coins, 2.2) -- place pour 4 ou 5 chiffres
	coins.TextXAlignment = Enum.TextXAlignment.Left
	coins.TextColor3 = Color3.fromRGB(255, 244, 205)
	local coinScale = addScale(coins)

	-- Les deux cases Joker sous les cœurs, côte à côte (le joystick est en bas à gauche : le haut est libre).
	local jokerRow = Instance.new("Frame")
	jokerRow.Name = "Jokers"
	jokerRow.BackgroundTransparency = 1
	jokerRow.Position = UDim2.fromScale(0.02, 0.015 + panelHeight + 0.03)
	jokerRow.Size = UDim2.fromScale(0.5, if smallScreen then 0.13 else 0.1)
	jokerRow.Parent = screen
	local jokerLayout = Instance.new("UIListLayout")
	jokerLayout.FillDirection = Enum.FillDirection.Horizontal
	jokerLayout.SortOrder = Enum.SortOrder.LayoutOrder
	jokerLayout.Padding = UDim.new(0, 6)
	jokerLayout.Parent = jokerRow
	local jokers = { makeJoker(jokerRow, 1), makeJoker(jokerRow, 2) }

	-- Jauge ronde du dash, centre bas (au-dessus de la barre d'accueil des téléphones).
	-- Au clavier ou à la manette, la touche est rappelée en dessous.
	local showKey = UserInputService.PreferredInput ~= Enum.PreferredInput.Touch
	local dash = makeCircle(screen, "Dash", DASH_TRACK) -- fond de l'anneau : la partie encore vide
	dash.BackgroundTransparency = 0.15
	dash.AnchorPoint = Vector2.new(0.5, 1)
	dash.Position = UDim2.fromScale(0.5, if showKey then 0.92 else 0.95)
	dash.Size = if smallScreen then UDim2.fromScale(0.15, 0.15) else UDim2.fromScale(0.1, 0.1)
	local ratio = Instance.new("UIAspectRatioConstraint")
	ratio.AspectRatio = 1
	ratio.DominantAxis = Enum.DominantAxis.Height
	ratio.Parent = dash
	local dashScale = addScale(dash)
	local dashHalo = addStroke(dash, DASH_READY, 3, 0.2) -- halo quand le dash est prêt
	dashHalo.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	dashHalo.Enabled = false

	local dashRight, rightFill = makeHalf(dash, "Right", true)
	local dashLeft, leftFill = makeHalf(dash, "Left", false)

	-- Trou au centre : la jauge devient un anneau fin, avec l'icône du dash.
	local hole = makeCircle(dash, "Hole", PANEL)
	centered(hole, 0.78)
	hole.ZIndex = 2
	local dashIcon = makeLabel(hole, "Icon", 60, NUMBER_FONT, false)
	dashIcon.Text = "»"
	dashIcon.TextTransparency = 0.5
	dashIcon.ZIndex = 3
	centered(dashIcon, 0.8)

	local dashKey: Frame? = nil
	if showKey then
		local key = Instance.new("Frame")
		dashKey = key
		key.Name = "DashKey"
		key.AnchorPoint = Vector2.new(0.5, 0)
		key.Position = UDim2.fromScale(0.5, 0.93)
		key.Size = UDim2.fromScale(0.045, 0.03)
		key.BackgroundColor3 = WHITE
		key.BackgroundTransparency = 0.08
		key.Parent = screen
		addCorner(key, 0.3)
		local keyLabel = makeLabel(key, "Label", 16, TAG_FONT, false)
		-- Touche du clavier ou bouton de la manette choisis dans les réglages.
		local function refreshKey()
			local input = UserInputService.PreferredInput
			local settings = Settings.get()
			local map = if input == Enum.PreferredInput.Gamepad then settings.Pad else settings.Keys
			keyLabel.Text = Settings.label(map.Dash)
			keyLabel.Visible = input ~= Enum.PreferredInput.Touch
			key.BackgroundTransparency = if keyLabel.Visible then 0.08 else 1
		end
		refreshKey()
		UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(refreshKey)
		Settings.changed.connect(refreshKey)
		keyLabel.TextColor3 = PANEL
		centered(keyLabel, 0.8)
		keyLabel.Size = UDim2.fromScale(0.85, 0.8)
	end

	-- Éliminé : plus de dash, et la place revient aux boutons des Tribunes (Controllers/TribuneView).
	local me = Players.LocalPlayer
	local function showDash()
		local playing = me:GetAttribute("Alive") ~= false
		dash.Visible = playing
		if dashKey then
			dashKey.Visible = playing
		end
	end
	me:GetAttributeChangedSignal("Alive"):Connect(showDash)
	showDash()

	return {
		screen = screen,
		livesPanel = livesPanel,
		livesRim = livesRim,
		livesRatio = livesPanel:FindFirstChildOfClass("UIAspectRatioConstraint") :: UIAspectRatioConstraint,
		hearts = hearts,
		recoveryBar = recoveryBar,
		recoveryFill = recoveryFill,
		badge = badge,
		badgeScale = badgeScale,
		badgeShine = badgeShine,
		wave = wave,
		waveRim = waveRim,
		timerColumn = timerColumn,
		timer = timer,
		timerScale = timerScale,
		timerFill = timerFill,
		coins = coins,
		coinScale = coinScale,
		coinIcon = coinIcon,
		coinsPanel = coinsPanel,
		dashTrack = dash,
		dashRight = dashRight,
		dashLeft = dashLeft,
		dashFills = { rightFill, leftFill },
		dashScale = dashScale,
		dashIcon = dashIcon,
		dashHalo = dashHalo,
		jokers = jokers,
	}
end

-- Interface créée à la première utilisation d'une fonction.
local function ensureGui(): Gui
	local existing = gui
	if existing then
		return existing
	end
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	-- Un autre appel a pu la créer pendant l'attente ci-dessus : pas de doublon.
	existing = gui
	if existing then
		return existing
	end

	local screen = Instance.new("ScreenGui")
	screen.Name = "HUD"
	screen.ResetOnSpawn = false
	screen.DisplayOrder = 10 -- sous les cartes bonus, le récap et les annonces
	screen.Enabled = visible
	local built = build(screen)
	gui = built
	screen.Parent = playerGui
	return built
end

-- Nombre propre pour l'affichage : nil (attribut pas encore écrit), NaN ou infini deviennent 0, jamais de plantage.
local function clean(value: any): number
	if typeof(value) ~= "number" or value ~= value or value == math.huge or value == -math.huge then
		return 0
	end
	return value
end

-- « +N » doré sous le compteur, qui monte et s'efface.
local function showGain(ui: Gui, gain: number)
	local panel = ui.coinsPanel
	local label = makeLabel(ui.screen, "Gain", 30, NUMBER_FONT, true)
	label.Text = "+" .. gain
	label.TextColor3 = GOLD
	label.Rotation = 8
	label.AnchorPoint = Vector2.new(1, 0)
	local start = panel.Position + UDim2.fromOffset(0, panel.AbsoluteSize.Y / 2 + 12)
	label.Position = start
	label.Size = UDim2.fromScale(0.07, 0.055)
	local stroke = label:FindFirstChildOfClass("UIStroke")
	local float = TweenService:Create(label, GAIN_FLOAT, {
		Position = start - UDim2.fromOffset(0, 12),
		TextTransparency = 1,
	})
	if stroke then
		TweenService:Create(stroke, GAIN_FLOAT, { Transparency = 1 }):Play()
	end
	float.Completed:Once(function()
		label:Destroy()
	end)
	float:Play()
end

-- Cœur plein ou vide (sans animation).
local function paintHeart(heart: Heart, full: boolean)
	for _, entry in heart.layers do
		for _, part in entry.parts do
			part.BackgroundColor3 = if full then entry.layer.color else entry.layer.empty
		end
	end
	for _, shine in heart.shines do
		shine.Visible = full
	end
end

-- Battement du dernier cœur : il bat tant qu'il ne reste qu'une vie.
local beatToken = 0
local function heartbeat(ui: Gui, lives: number)
	beatToken += 1
	if lives ~= 1 then
		return
	end
	local token = beatToken
	local scale = ui.hearts[1].scale
	task.spawn(function()
		while beatToken == token and gui do
			TweenService:Create(scale, TweenInfo.new(0.12, Enum.EasingStyle.Quad), { Scale = 1.18 }):Play()
			task.wait(0.14)
			TweenService:Create(scale, TweenInfo.new(0.35, Enum.EasingStyle.Quad), { Scale = 1 }):Play()
			task.wait(0.65)
		end
	end)
end

function HUD.setLives(current: number, max: number)
	local ui = ensureGui()
	local maxHearts = math.clamp(math.floor(clean(max)), 0, MAX_HEARTS)
	local lives = math.clamp(math.floor(clean(current)), 0, maxHearts)
	if lives == shownLives and maxHearts == shownMax then
		return -- appelée souvent : rien n'a changé
	end
	for i, heart in ui.hearts do
		heart.slot.Visible = i <= maxHearts
		paintHeart(heart, i <= lives)
	end
	ui.livesPanel.Visible = maxHearts > 0 -- spectateur arrivé en cours de manche : pas de pastille vide
	ui.livesRatio.AspectRatio = livesRatio(math.max(maxHearts, 1))
	if shownLives >= 0 and visible then
		if shownLives > lives and ui.hearts[lives + 1] then
			-- Cœur perdu : il saute, éclate en morceaux rouges, et le panneau rougit un instant.
			local lost = ui.hearts[lives + 1]
			pop(lost.scale, 1.35)
			burst(ui.screen, lost.slot, Color3.fromRGB(255, 60, 85), 8, 1.1, false)
			ui.livesRim.Color = DANGER
			ui.livesRim.Transparency = 0
			TweenService:Create(ui.livesRim, TweenInfo.new(0.6), { Transparency = RIM_TRANSPARENCY }):Play()
		elseif lives > shownLives and ui.hearts[lives] then
			-- Vie gagnée : le nouveau cœur arrive en grossissant, avec des étincelles roses.
			local gained = ui.hearts[lives]
			gained.scale.Scale = 0.2
			TweenService
				:Create(
					gained.scale,
					TweenInfo.new(0.45, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
					{ Scale = 1 }
				)
				:Play()
			burst(ui.screen, gained.slot, Color3.fromRGB(255, 150, 190), 10, 1, true)
		end
	end
	heartbeat(ui, lives)
	shownLives = lives
	shownMax = maxHearts
end

function HUD.setWave(wave: number)
	local ui = ensureGui()
	local number = math.max(0, math.floor(clean(wave)))
	if number == shownWave then
		return
	end
	ui.wave.Text = tostring(number)
	if shownWave >= 0 and visible then
		-- Nouvelle vague : le badge saute et un reflet le traverse.
		pop(ui.badgeScale, 1.3)
		ui.badgeShine.Offset = Vector2.new(-1, 0)
		TweenService:Create(ui.badgeShine, TweenInfo.new(0.6, Enum.EasingStyle.Quad), { Offset = Vector2.new(1, 0) })
			:Play()
		burst(ui.screen, ui.badge, Color3.fromRGB(255, 200, 70), 8, 0.9, true)
	end
	shownWave = number
end

function HUD.setTimer(seconds: number?)
	local ui = ensureGui()
	if seconds == nil then
		-- Appelée à chaque image (RoundView) : rien à faire si le minuteur est déjà caché.
		if not ui.timerColumn.Visible then
			return
		end
		ui.timerColumn.Visible = false
		ui.waveRim.Color = WHITE
		ui.waveRim.Transparency = RIM_TRANSPARENCY
		timerMax = nil
		shownLeft = -1
		return
	end
	local left = math.max(0, math.ceil(clean(seconds)))
	if left == shownLeft then
		return -- l'affichage ne change qu'une fois par seconde
	end
	-- Le temps qui remonte annonce une nouvelle étape (Vague → Pause sans pause du minuteur) : la barre repart pleine.
	if timerMax == nil or left > shownLeft then
		timerMax = left
	end
	shownLeft = left
	local total = timerMax :: number
	local urgent = left <= LOW_TIME
	ui.timer.Text = string.format("%d:%02d", left // 60, left % 60)
	ui.timer.TextColor3 = if urgent then DANGER else WHITE
	TweenService:Create(
		ui.timerFill,
		TweenInfo.new(0.25, Enum.EasingStyle.Linear),
		{ Size = UDim2.fromScale(if total > 0 then left / total else 0, 1) }
	):Play()
	ui.timerFill.BackgroundColor3 = if urgent then DANGER else Color3.fromRGB(120, 225, 255)
	ui.waveRim.Color = if urgent then DANGER else WHITE
	ui.waveRim.Transparency = if urgent then 0.15 else RIM_TRANSPARENCY
	if urgent and left > 0 then
		pop(ui.timerScale, 1.15) -- les dernières secondes battent
	end
	ui.timerColumn.Visible = true
end

-- Entraînement : pas de pièces à gagner, pas de compteur.
function HUD.showCoins(shown: boolean)
	ensureGui().coinsPanel.Visible = shown
end

function HUD.setCoins(coins: number)
	local ui = ensureGui()
	local amount = math.max(0, math.floor(clean(coins)))
	if amount == shownCoins then
		return
	end
	if shownCoins >= 0 and amount > shownCoins and visible then
		-- Gain : le compteur défile, la pièce tourne sur elle-même et lâche des étincelles dorées.
		pop(ui.coinScale)
		if os.clock() - lastGainFx > 0.3 then
			lastGainFx = os.clock()
			showGain(ui, amount - shownCoins)
			burst(ui.screen, ui.coinIcon, GOLD, 6, 0.9, true)
			ui.coinIcon.Size = UDim2.fromScale(0.86, 0.86) -- le retour du flip revient à la taille de départ
			TweenService:Create(
				ui.coinIcon,
				TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 1, true),
				{ Size = UDim2.fromScale(0.08, 0.86) }
			):Play()
		end
		countToken += 1
		local token = countToken
		local from, startAt = countedCoins, os.clock()
		task.spawn(function()
			while countToken == token do
				local t = math.min((os.clock() - startAt) / COUNT_UP, 1)
				countedCoins = math.floor(from + (amount - from) * t)
				ui.coins.Text = tostring(countedCoins)
				if t >= 1 then
					break
				end
				RunService.Heartbeat:Wait()
			end
		end)
	else
		countToken += 1
		countedCoins = amount
		ui.coins.Text = tostring(amount)
	end
	shownCoins = amount
end

-- Jauge du dash : `stored` charges pleines sur `charges`, et avancement (0 à 1) de celle qui se remplit
-- (Shared/Util/DashCharge.progress). Bleu = 1 charge, violet = la 2e du Double dash : avec 1 charge sur 2, l'anneau
-- est bleu et le violet le remplit.
function HUD.setDashCharge(stored: number, fraction: number, charges: number)
	local ui = ensureGui()
	local full = stored >= charges
	local filled = if full then 1 else math.clamp(clean(fraction), 0, 1)
	-- Appelée à chaque image : rien à faire si la jauge n'a pas bougé (cas le plus courant : déjà pleine).
	if filled == shownDash and stored == shownStored and charges == shownCharges then
		return
	end
	shownDash = filled
	local angle = filled * 360
	ui.dashRight.Rotation = math.min(angle, 180)
	ui.dashLeft.Rotation = 180 + math.clamp(angle - 180, 0, 180)

	if stored ~= shownStored or charges ~= shownCharges then
		-- Couleur de la charge en train de se remplir (ou de la dernière, quand tout est plein), et fond de l'anneau.
		local level = if full then stored else stored + 1
		local fillColor = if level >= 2 then DASH_SECOND elseif full then DASH_READY else DASH_CHARGING
		for _, fill in ui.dashFills do
			fill.BackgroundColor3 = fillColor
		end
		ui.dashTrack.BackgroundColor3 = if stored >= 1 and not full then DASH_READY else DASH_TRACK
		local ready = stored >= 1
		ui.dashHalo.Enabled = ready
		ui.dashHalo.Color = if stored >= 2 then DASH_SECOND else DASH_READY
		ui.dashIcon.TextTransparency = if ready then 0 else 0.5
		if stored > shownStored and shownStored >= 0 then
			pop(ui.dashScale) -- une charge vient de se remplir
		end
		shownStored = stored
		shownCharges = charges
	end
end

-- Bonus Récupération : remplissage de 0 à 1 avant le retour d'un cœur ; nil = rien en cours (barre cachée).
-- Appelée à chaque image : la barre suit le panneau des cœurs, dont la largeur change avec le nombre de cœurs.
function HUD.setRecovery(fraction: number?)
	local ui = ensureGui()
	local bar = ui.recoveryBar
	if fraction == nil or not ui.livesPanel.Visible then
		bar.Visible = false
		return
	end
	local origin = ui.screen.AbsolutePosition
	local at, size = ui.livesPanel.AbsolutePosition, ui.livesPanel.AbsoluteSize
	bar.Position = UDim2.fromOffset(at.X - origin.X + 14, at.Y - origin.Y + size.Y - 8)
	bar.Size = UDim2.fromOffset(math.max(0, size.X - 28), 4)
	ui.recoveryFill.Size = UDim2.fromScale(math.clamp(clean(fraction), 0, 1), 1)
	bar.Visible = true
end

-- Cases Joker : les cartes tenues tant que leur effet est actif. Phénix utilisé (renaissance) : la carte s'en va et
-- sa case reste vide.
local function updateJoker(index: number, id: string)
	local ui = ensureGui()
	local box = ui.jokers[index]
	if id == shownJokers[index] then
		return
	end
	local bonus = BonusData.byId[id]
	if id ~= "" and bonus then
		local color = BonusData.rarityColors[bonus.rarity]
		box.art.Image = CardArt[id] or ""
		box.art.Visible = true
		box.name.Text = Cartoon.upper(bonus.name)
		box.name.Visible = true
		box.empty.Visible = false
		box.rim.Color = color
		box.rim.Transparency = 0
		box.rim.Thickness = 3
		if visible then
			-- Arrivée : la carte tombe en grossissant, éclats de sa rareté.
			box.scale.Scale = 1.8
			TweenService
				:Create(box.scale, TweenInfo.new(0.5, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 })
				:Play()
			task.delay(0.2, burst, ui.screen, box.frame, color, 12, 1, false)
		end
	else
		if shownJokers[index] ~= "" and visible then
			-- Utilisée : elle éclate et la case redevient vide.
			local color = box.rim.Color
			burst(ui.screen, box.frame, color, 14, 1.2, false)
			pop(box.scale, 1.25)
		end
		box.art.Visible = false
		box.name.Visible = false
		box.empty.Visible = true
		box.rim.Color = WHITE
		box.rim.Transparency = 0.75
		box.rim.Thickness = 2
	end
	shownJokers[index] = id
end

local function updateJokers()
	for index, id in BonusData.heldJokers(Players.LocalPlayer) do
		updateJoker(index, id)
	end
end

function HUD.setVisible(isVisible: boolean)
	if visible == isVisible and gui then
		return
	end
	visible = isVisible
	ensureGui().screen.Enabled = isVisible
end

function HUD.start()
	local player = Players.LocalPlayer
	for _, attribute in BonusData.jokerSlots do
		player:GetAttributeChangedSignal(attribute):Connect(updateJokers)
	end
	-- L'effet d'une carte peut s'éteindre sans que sa case change (Phénix consommé).
	for _, bonus in BonusData.list do
		if BonusData.isJoker(bonus) then
			player:GetAttributeChangedSignal(bonus.id):Connect(updateJokers)
		end
	end
	updateJokers()
end

return HUD
