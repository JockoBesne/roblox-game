--!strict
-- Interface pendant la manche (GAME.md, sections 2, 4 et 5) : cœurs, vague, minuteur, pièces, jauge du dash.
-- Affichage seulement : le chef technique branche ces fonctions sur l'état publié par le serveur.
-- Tout en haut sauf la jauge du dash (centre bas) : les coins du bas sont au joystick et aux boutons mobiles.
-- La bande juste sous le haut (y ≈ 0,10 à 0,18) est aux messages d'état de l'Announcer : on n'y met rien.
-- Cœur (symbole) et pièce (disque doré) en attendant les icônes du graphiste (issue #26).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local Texts = require(ReplicatedStorage.Shared.Texts)

local MAX_HEARTS = Config.Lives.Max
local HEART = "♥"
local LOW_TIME = 5 -- secondes : le minuteur passe en rouge

local WHITE = Color3.new(1, 1, 1)
local RED = Color3.fromRGB(255, 70, 90)
local EMPTY = Color3.fromRGB(70, 74, 90)
local GOLD = Color3.fromRGB(255, 205, 60)
local PANEL = Color3.fromRGB(20, 24, 40)
local DASH_CHARGING = Color3.fromRGB(90, 160, 255)
local DASH_READY = Color3.fromRGB(90, 255, 160)

local POP_OUT = TweenInfo.new(0.1, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local POP_BACK = TweenInfo.new(0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.In)

type Gui = {
	screen: ScreenGui,
	hearts: { TextLabel },
	heartScales: { UIScale },
	wave: TextLabel,
	timer: TextLabel,
	coins: TextLabel,
	coinScale: UIScale,
	dashRight: UIGradient,
	dashLeft: UIGradient,
	dashFills: { Frame },
	dashScale: UIScale,
}

local HUD = {}

local gui: Gui? = nil
local shownLives = -1
local shownCoins = -1
local dashWasReady = false
local shownDash = -1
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

local function makeLabel(parent: Instance, name: string, maxSize: number): TextLabel
	local label = Instance.new("TextLabel")
	label.Name = name
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextColor3 = WHITE
	label.TextScaled = true
	label.TextStrokeTransparency = 0.3 -- lisible sur n'importe quel décor
	label.Parent = parent
	local limit = Instance.new("UITextSizeConstraint")
	limit.MaxTextSize = maxSize
	limit.Parent = label
	return label
end

-- Panneau sombre arrondi, ancré en haut de l'écran.
local function makePanel(
	parent: Instance,
	name: string,
	anchorX: number,
	x: number,
	width: number,
	height: number
): Frame
	local panel = Instance.new("Frame")
	panel.Name = name
	panel.AnchorPoint = Vector2.new(anchorX, 0)
	panel.Position = UDim2.fromScale(x, 0.015)
	panel.Size = UDim2.fromScale(width, height)
	panel.BackgroundColor3 = PANEL
	panel.BackgroundTransparency = 0.35
	panel.Parent = parent
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.3, 0)
	corner.Parent = panel
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0.04, 0)
	padding.PaddingRight = UDim.new(0.04, 0)
	padding.PaddingTop = UDim.new(0.1, 0)
	padding.PaddingBottom = UDim.new(0.1, 0)
	padding.Parent = panel
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0.02, 0)
	layout.Parent = panel
	return panel
end

local function makeCircle(parent: Instance, name: string, color: Color3): Frame
	local circle = Instance.new("Frame")
	circle.Name = name
	circle.BackgroundColor3 = color
	circle.BorderSizePixel = 0
	circle.Parent = parent
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = circle
	return circle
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

local function build(screen: ScreenGui): Gui
	-- Petit écran (téléphone) : panneaux et jauge plus grands pour rester lisibles.
	-- Taille lue une fois, à la création : suffit pour un jeu en paysage sur téléphone.
	local smallScreen = workspace.CurrentCamera.ViewportSize.Y < 500
	local panelHeight = if smallScreen then 0.095 else 0.075
	-- Cœurs, en haut à gauche.
	local livesPanel = makePanel(screen, "Lives", 0, 0.02, 0.17, panelHeight)
	local hearts: { TextLabel } = {}
	local heartScales: { UIScale } = {}
	for i = 1, MAX_HEARTS do
		local heart = makeLabel(livesPanel, "Heart" .. i, 80)
		heart.LayoutOrder = i
		heart.Text = HEART
		-- Plus haut que le panneau : le symbole ♥ n'occupe qu'une partie de sa ligne de texte.
		heart.Size = UDim2.fromScale(0.9 / MAX_HEARTS, 1.6)
		heart.TextColor3 = RED
		hearts[i] = heart
		heartScales[i] = addScale(heart)
	end

	-- Vague et minuteur, en haut au centre, sur une seule ligne.
	local wavePanel = makePanel(screen, "Wave", 0.5, 0.5, 0.26, panelHeight)
	local wave = makeLabel(wavePanel, "WaveLabel", 40)
	wave.LayoutOrder = 1
	wave.Size = UDim2.fromScale(0.6, 1)
	local timer = makeLabel(wavePanel, "Timer", 40)
	timer.LayoutOrder = 2
	timer.Size = UDim2.fromScale(0.36, 1)
	timer.Visible = false

	-- Pièces, en haut à droite.
	local coinsPanel = makePanel(screen, "Coins", 1, 0.98, 0.16, panelHeight)
	local coinIcon = makeCircle(coinsPanel, "CoinIcon", GOLD)
	coinIcon.LayoutOrder = 1
	coinIcon.Size = UDim2.fromScale(0.7, 0.7)
	local iconRatio = Instance.new("UIAspectRatioConstraint")
	iconRatio.DominantAxis = Enum.DominantAxis.Height
	iconRatio.Parent = coinIcon
	local rim = Instance.new("UIStroke")
	rim.Color = Color3.fromRGB(190, 130, 20)
	rim.Thickness = 2
	rim.Parent = coinIcon
	local coins = makeLabel(coinsPanel, "CoinsLabel", 40)
	coins.LayoutOrder = 2
	coins.Size = UDim2.fromScale(0.6, 1)
	coins.TextColor3 = GOLD
	local coinScale = addScale(coins)

	-- Jauge ronde du dash, centre bas (au-dessus de la barre d'accueil des téléphones).
	local dash = makeCircle(screen, "Dash", EMPTY) -- fond de l'anneau : la partie encore vide
	dash.BackgroundTransparency = 0.2
	dash.AnchorPoint = Vector2.new(0.5, 1)
	dash.Position = UDim2.fromScale(0.5, 0.95)
	dash.Size = if smallScreen then UDim2.fromScale(0.15, 0.15) else UDim2.fromScale(0.1, 0.1)
	local ratio = Instance.new("UIAspectRatioConstraint")
	ratio.AspectRatio = 1
	ratio.DominantAxis = Enum.DominantAxis.Height
	ratio.Parent = dash
	local dashScale = addScale(dash)

	local dashRight, rightFill = makeHalf(dash, "Right", true)
	local dashLeft, leftFill = makeHalf(dash, "Left", false)

	-- Trou au centre : la jauge devient un anneau.
	local hole = makeCircle(dash, "Hole", PANEL)
	hole.AnchorPoint = Vector2.new(0.5, 0.5)
	hole.Position = UDim2.fromScale(0.5, 0.5)
	hole.Size = UDim2.fromScale(0.7, 0.7)
	hole.ZIndex = 2

	return {
		screen = screen,
		hearts = hearts,
		heartScales = heartScales,
		wave = wave,
		timer = timer,
		coins = coins,
		coinScale = coinScale,
		dashRight = dashRight,
		dashLeft = dashLeft,
		dashFills = { rightFill, leftFill },
		dashScale = dashScale,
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

function HUD.setLives(current: number, max: number)
	local ui = ensureGui()
	local maxHearts = math.clamp(math.floor(clean(max)), 0, MAX_HEARTS)
	local lives = math.clamp(math.floor(clean(current)), 0, maxHearts)
	for i, heart in ui.hearts do
		heart.Visible = i <= maxHearts
		heart.TextColor3 = if i <= lives then RED else EMPTY
	end
	-- Un cœur perdu : celui qui vient de se vider fait un petit saut.
	if shownLives > lives and ui.heartScales[lives + 1] then
		pop(ui.heartScales[lives + 1])
	end
	shownLives = lives
end

function HUD.setWave(wave: number)
	local ui = ensureGui()
	ui.wave.Text = string.format(Texts.Wave, math.max(0, math.floor(clean(wave))))
end

function HUD.setTimer(seconds: number?)
	local ui = ensureGui()
	if seconds == nil then
		ui.timer.Visible = false
		return
	end
	local left = math.max(0, math.ceil(clean(seconds)))
	ui.timer.Text = string.format("%d:%02d", left // 60, left % 60)
	ui.timer.TextColor3 = if left <= LOW_TIME then RED else WHITE
	ui.timer.Visible = true
end

function HUD.setCoins(coins: number)
	local ui = ensureGui()
	local amount = math.max(0, math.floor(clean(coins)))
	ui.coins.Text = tostring(amount)
	if shownCoins >= 0 and amount > shownCoins then
		pop(ui.coinScale)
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
