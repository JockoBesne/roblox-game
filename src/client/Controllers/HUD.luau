--!strict
-- Interface pendant la manche (GAME.md, sections 2, 4 et 5) : cœurs, vague, minuteur, pièces, jauge du dash.
-- Affichage seulement : le chef technique branche ces fonctions sur l'état publié par le serveur.
-- Tout en haut sauf la jauge du dash (centre bas) : les coins du bas sont au joystick et aux boutons mobiles.
-- La bande juste sous le haut (y ≈ 0,10 à 0,18) est aux messages d'état de l'Announcer : on n'y met rien.
-- Style « retransmission sportive », commun aux 5 arènes : maquette Figma « Interface du jeu (HUD) » (issue #14).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.Config)
local Texts = require(ReplicatedStorage.Shared.Texts)

local MAX_HEARTS = Config.Lives.Max
local HEART = "♥"
local LOW_TIME = 5 -- secondes : le minuteur passe en rouge
local DASH_KEY = "SHIFT" -- rappel affiché sous la jauge sur PC (touche du Controller Dash)
-- « Vague %d » → « VAGUE » : l'étiquette du badge, le numéro est écrit en dessous.
local WAVE_TAG = string.upper((string.gsub(Texts.Wave, "%s*%%d%s*", "")))

local MONTSERRAT = "rbxasset://fonts/families/Montserrat.json"
local NUMBER_FONT = Font.new(MONTSERRAT, Enum.FontWeight.Heavy, Enum.FontStyle.Italic) -- chiffres
local TAG_FONT = Font.new(MONTSERRAT, Enum.FontWeight.ExtraBold) -- étiquettes en capitales

local WHITE = Color3.new(1, 1, 1)
local INK = Color3.fromRGB(10, 12, 20) -- contour des textes
local PANEL = Color3.fromRGB(11, 16, 32) -- « verre sombre »
local PANEL_TRANSPARENCY = 0.22
local RIM_TRANSPARENCY = 0.88 -- liseré blanc des panneaux
local DANGER = Color3.fromRGB(255, 59, 78)
local ACCENT = ColorSequence.new(Color3.fromRGB(255, 201, 60), Color3.fromRGB(255, 122, 26)) -- badge de vague
local BADGE_INK = Color3.fromRGB(42, 16, 0)
local HEART_FILL = ColorSequence.new(Color3.fromRGB(255, 122, 136), Color3.fromRGB(217, 28, 58))
local HEART_RIM = Color3.fromRGB(74, 12, 24)
local HEART_EMPTY = Color3.fromRGB(5, 7, 15)
local GOLD = Color3.fromRGB(255, 216, 77)
local COIN_FILL = ColorSequence.new(Color3.fromRGB(255, 233, 143), Color3.fromRGB(242, 161, 0))
local COIN_RIM = Color3.fromRGB(138, 86, 0)
local DASH_TRACK = Color3.fromRGB(60, 64, 88)
local DASH_CHARGING = Color3.fromRGB(47, 123, 255)
local DASH_READY = Color3.fromRGB(77, 227, 255)

local POP_OUT = TweenInfo.new(0.1, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local POP_BACK = TweenInfo.new(0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
local GAIN_FLOAT = TweenInfo.new(0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

type Gui = {
	screen: ScreenGui,
	livesPanel: Frame,
	livesRatio: UIAspectRatioConstraint,
	hearts: { TextLabel },
	heartScales: { UIScale },
	heartFills: { UIGradient },
	heartRims: { UIStroke },
	wave: TextLabel,
	waveRim: UIStroke,
	timerColumn: Frame,
	timer: TextLabel,
	timerFill: Frame,
	coins: TextLabel,
	coinScale: UIScale,
	coinsPanel: Frame,
	dashRight: UIGradient,
	dashLeft: UIGradient,
	dashFills: { Frame },
	dashScale: UIScale,
	dashIcon: TextLabel,
	dashHalo: UIStroke,
}

local HUD = { Place = "Match" } -- partie seulement (Shared/Bootstrap)

local gui: Gui? = nil
local shownLives = -1
local shownCoins = -1
local dashWasReady = false
local shownDash = -1
local timerMax: number? = nil -- durée de l'étape en cours, pour la barre du temps restant
local shownLeft = -1 -- secondes affichées par le minuteur
local visible = false

-- Petit grossissement puis retour : un changement se remarque sans gêner.
local function pop(scale: UIScale)
	local out = TweenService:Create(scale, POP_OUT, { Scale = 1.2 })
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

local HEART_SLOT = 1.15 -- largeur d'une case de cœur, en hauteurs de contenu

-- Rapport largeur / hauteur du panneau des vies pour n cœurs (cases + marges).
local function livesRatio(count: number): number
	return count * 0.95 + 0.5
end

-- Panneau « verre sombre » arrondi avec un liseré clair, ancré en haut de l'écran.
-- Hauteur en Scale ; largeur ajustée au contenu (cœurs cachés, minuteur masqué : le panneau rétrécit).
local function makePanel(parent: Instance, name: string, anchorX: number, x: number, height: number): (Frame, UIStroke)
	local panel = Instance.new("Frame")
	panel.Name = name
	panel.AnchorPoint = Vector2.new(anchorX, 0)
	panel.Position = UDim2.fromScale(x, 0.015)
	panel.Size = UDim2.fromScale(0, height)
	panel.AutomaticSize = Enum.AutomaticSize.X
	panel.BackgroundColor3 = PANEL
	panel.BackgroundTransparency = PANEL_TRANSPARENCY
	panel.Parent = parent
	addCorner(panel, 0.3)
	local rim = addStroke(panel, WHITE, 1.5, RIM_TRANSPARENCY)
	rim.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, 6) -- marges fines en pixels : la largeur dépend du contenu
	padding.PaddingRight = UDim.new(0, 12)
	padding.PaddingTop = UDim.new(0.1, 0)
	padding.PaddingBottom = UDim.new(0.1, 0)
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

-- Pièce dorée : disque en dégradé, liseré, anneau intérieur et étoile.
local function makeCoin(parent: Instance): Frame
	local coin = makeCircle(parent, "CoinIcon", WHITE)
	coin.LayoutOrder = 1
	coin.Size = UDim2.fromScale(0.85, 0.85)
	local ratio = Instance.new("UIAspectRatioConstraint")
	ratio.DominantAxis = Enum.DominantAxis.Height
	ratio.Parent = coin
	addVerticalGradient(coin, COIN_FILL)
	addStroke(coin, COIN_RIM, 2, 0).ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	local ring = makeCircle(coin, "Ring", WHITE)
	ring.BackgroundTransparency = 1
	centered(ring, 0.66)
	addStroke(ring, COIN_RIM, 1.5, 0.3).ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	local star = makeLabel(coin, "Star", 40, TAG_FONT, false)
	star.Text = "★"
	star.TextColor3 = Color3.fromRGB(255, 246, 201)
	centered(star, 0.55)
	return coin
end

local function build(screen: ScreenGui): Gui
	-- Petit écran (téléphone) : panneaux et jauge plus grands pour rester lisibles.
	-- Taille lue une fois, à la création : suffit pour un jeu en paysage sur téléphone.
	local smallScreen = workspace.CurrentCamera.ViewportSize.Y < 500
	local panelHeight = if smallScreen then 0.095 else 0.075

	-- Cœurs, en haut à gauche : dégradé rouge et liseré sombre ; vide = sombre à liseré clair.
	-- Largeur fixée par setLives (rapport largeur / hauteur selon le nombre de cœurs) : la largeur automatique
	-- compte mal les cœurs, plus hauts que leur case.
	local livesPanel = makePanel(screen, "Lives", 0, 0.02, panelHeight)
	livesPanel.AutomaticSize = Enum.AutomaticSize.None
	keepRatio(livesPanel, livesRatio(MAX_HEARTS))
	local livesPadding = livesPanel:FindFirstChildOfClass("UIPadding") :: UIPadding
	livesPadding.PaddingLeft = UDim.new(0, 10)
	local livesLayout = livesPanel:FindFirstChildOfClass("UIListLayout") :: UIListLayout
	livesLayout.Padding = UDim.new(0, 2)
	local hearts: { TextLabel } = {}
	local heartScales: { UIScale } = {}
	local heartFills: { UIGradient } = {}
	local heartRims: { UIStroke } = {}
	for i = 1, MAX_HEARTS do
		local slot = Instance.new("Frame")
		slot.Name = "Slot" .. i
		slot.LayoutOrder = i
		slot.BackgroundTransparency = 1
		slot.Size = UDim2.fromScale(1, 1)
		keepRatio(slot, HEART_SLOT)
		slot.Parent = livesPanel
		local heart = makeLabel(slot, "Heart", 80, TAG_FONT, false)
		heart.Text = HEART
		-- Plus haut que sa case : le symbole ♥ n'occupe qu'une partie de sa ligne de texte.
		heart.AnchorPoint = Vector2.new(0.5, 0.5)
		heart.Position = UDim2.fromScale(0.5, 0.5)
		heart.Size = UDim2.fromScale(1, 1.6)
		hearts[i] = heart
		heartScales[i] = addScale(heart)
		heartFills[i] = addVerticalGradient(heart, HEART_FILL)
		heartRims[i] = addStroke(heart, HEART_RIM, 1.5, 0)
	end

	-- Tableau de vague, en haut au centre : badge orange avec le numéro, puis minuteur et barre du temps.
	local wavePanel, waveRim = makePanel(screen, "Wave", 0.5, 0.5, panelHeight)
	local badge = Instance.new("Frame")
	badge.Name = "Badge"
	badge.LayoutOrder = 1
	badge.Size = UDim2.fromScale(1, 1)
	badge.BackgroundColor3 = WHITE
	badge.Parent = wavePanel
	keepRatio(badge, 1)
	addCorner(badge, 0.2)
	addVerticalGradient(badge, ACCENT)
	makeList(badge, Enum.FillDirection.Vertical, UDim.new(0, 0))
	local tag = makeLabel(badge, "Tag", 14, TAG_FONT, false)
	tag.LayoutOrder = 1
	tag.Size = UDim2.fromScale(0.8, 0.26)
	tag.Text = WAVE_TAG
	tag.TextColor3 = BADGE_INK
	tag.TextTransparency = 0.25
	local wave = makeLabel(badge, "WaveNumber", 48, NUMBER_FONT, false)
	wave.LayoutOrder = 2
	wave.Size = UDim2.fromScale(1, 0.66)
	wave.TextColor3 = BADGE_INK

	local timerColumn = Instance.new("Frame")
	timerColumn.Name = "TimerColumn"
	timerColumn.LayoutOrder = 2
	timerColumn.BackgroundTransparency = 1
	timerColumn.Size = UDim2.fromScale(1, 1)
	keepRatio(timerColumn, 2.4)
	timerColumn.Visible = false
	timerColumn.Parent = wavePanel
	makeList(timerColumn, Enum.FillDirection.Vertical, UDim.new(0.08, 0))
	local timer = makeLabel(timerColumn, "Timer", 44, NUMBER_FONT, true)
	timer.LayoutOrder = 1
	timer.Size = UDim2.fromScale(1, 0.66)
	timer.TextXAlignment = Enum.TextXAlignment.Left
	local track = Instance.new("Frame")
	track.Name = "TimeBar"
	track.LayoutOrder = 2
	track.Size = UDim2.fromScale(1, 0.12)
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

	-- Pièces, en haut à droite.
	local coinsPanel = makePanel(screen, "Coins", 1, 0.98, panelHeight)
	makeCoin(coinsPanel)
	local coins = makeLabel(coinsPanel, "CoinsLabel", 40, NUMBER_FONT, true)
	coins.LayoutOrder = 2
	coins.Size = UDim2.fromScale(1, 0.9)
	keepRatio(coins, 2.2) -- place pour 4 ou 5 chiffres
	coins.TextXAlignment = Enum.TextXAlignment.Left
	local coinScale = addScale(coins)

	-- Jauge ronde du dash, centre bas (au-dessus de la barre d'accueil des téléphones).
	-- Sur PC sans écran tactile, la touche est rappelée en dessous.
	local showKey = UserInputService.KeyboardEnabled and not UserInputService.TouchEnabled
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

	if showKey then
		local key = Instance.new("Frame")
		key.Name = "DashKey"
		key.AnchorPoint = Vector2.new(0.5, 0)
		key.Position = UDim2.fromScale(0.5, 0.93)
		key.Size = UDim2.fromScale(0.045, 0.03)
		key.BackgroundColor3 = WHITE
		key.BackgroundTransparency = 0.08
		key.Parent = screen
		addCorner(key, 0.3)
		local keyLabel = makeLabel(key, "Label", 16, TAG_FONT, false)
		keyLabel.Text = DASH_KEY
		keyLabel.TextColor3 = PANEL
		centered(keyLabel, 0.8)
		keyLabel.Size = UDim2.fromScale(0.85, 0.8)
	end

	return {
		screen = screen,
		livesPanel = livesPanel,
		livesRatio = livesPanel:FindFirstChildOfClass("UIAspectRatioConstraint") :: UIAspectRatioConstraint,
		hearts = hearts,
		heartScales = heartScales,
		heartFills = heartFills,
		heartRims = heartRims,
		wave = wave,
		waveRim = waveRim,
		timerColumn = timerColumn,
		timer = timer,
		timerFill = timerFill,
		coins = coins,
		coinScale = coinScale,
		coinsPanel = coinsPanel,
		dashRight = dashRight,
		dashLeft = dashLeft,
		dashFills = { rightFill, leftFill },
		dashScale = dashScale,
		dashIcon = dashIcon,
		dashHalo = dashHalo,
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
	local label = makeLabel(ui.screen, "Gain", 28, NUMBER_FONT, true)
	label.Text = "+" .. gain
	label.TextColor3 = GOLD
	label.Rotation = 8
	label.AnchorPoint = Vector2.new(1, 0)
	local top = panel.Position.Y.Scale + panel.Size.Y.Scale
	local right = panel.Position.X.Scale
	label.Position = UDim2.fromScale(right, top + 0.01)
	label.Size = UDim2.fromScale(0.06, 0.05)
	local stroke = label:FindFirstChildOfClass("UIStroke")
	local float = TweenService:Create(label, GAIN_FLOAT, {
		Position = UDim2.fromScale(right, top - 0.01),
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

function HUD.setLives(current: number, max: number)
	local ui = ensureGui()
	local maxHearts = math.clamp(math.floor(clean(max)), 0, MAX_HEARTS)
	local lives = math.clamp(math.floor(clean(current)), 0, maxHearts)
	for i, heart in ui.hearts do
		local full = i <= lives
		local slot = heart.Parent :: Frame
		slot.Visible = i <= maxHearts
		heart.TextColor3 = if full then WHITE else HEART_EMPTY
		heart.TextTransparency = if full then 0 else 0.4
		ui.heartFills[i].Enabled = full
		ui.heartRims[i].Color = if full then HEART_RIM else WHITE
		ui.heartRims[i].Transparency = if full then 0 else 0.55
	end
	ui.livesPanel.Visible = maxHearts > 0 -- spectateur arrivé en cours de manche : pas de pastille vide
	ui.livesRatio.AspectRatio = livesRatio(math.max(maxHearts, 1))
	-- Un cœur perdu : celui qui vient de se vider fait un petit saut.
	if shownLives > lives and ui.heartScales[lives + 1] then
		pop(ui.heartScales[lives + 1])
	end
	shownLives = lives
end

function HUD.setWave(wave: number)
	local ui = ensureGui()
	ui.wave.Text = tostring(math.max(0, math.floor(clean(wave))))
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
	ui.timerFill.Size = UDim2.fromScale(if total > 0 then left / total else 0, 1)
	ui.timerFill.BackgroundColor3 = if urgent then DANGER else WHITE
	ui.waveRim.Color = if urgent then DANGER else WHITE
	ui.waveRim.Transparency = if urgent then 0.2 else RIM_TRANSPARENCY
	ui.timerColumn.Visible = true
end

function HUD.setCoins(coins: number)
	local ui = ensureGui()
	local amount = math.max(0, math.floor(clean(coins)))
	ui.coins.Text = tostring(amount)
	if shownCoins >= 0 and amount > shownCoins then
		pop(ui.coinScale)
		showGain(ui, amount - shownCoins)
	end
	shownCoins = amount
end

function HUD.setDashCharge(fraction: number)
	local ui = ensureGui()
	local filled = math.clamp(clean(fraction), 0, 1)
	-- Appelée à chaque image : rien à faire si la jauge n'a pas bougé (cas le plus courant : déjà pleine).
	if filled == shownDash then
		return
	end
	shownDash = filled
	local angle = filled * 360
	ui.dashRight.Rotation = math.min(angle, 180)
	ui.dashLeft.Rotation = 180 + math.clamp(angle - 180, 0, 180)

	local ready = filled >= 1
	if ready ~= dashWasReady then
		for _, fill in ui.dashFills do
			fill.BackgroundColor3 = if ready then DASH_READY else DASH_CHARGING
		end
		ui.dashHalo.Enabled = ready
		ui.dashIcon.TextTransparency = if ready then 0 else 0.5
		if ready then
			pop(ui.dashScale) -- le dash vient d'être rechargé
		end
	end
	dashWasReady = ready
end

function HUD.setVisible(isVisible: boolean)
	visible = isVisible
	ensureGui().screen.Enabled = isVisible
end

return HUD
