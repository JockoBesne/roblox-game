--!strict
-- Interface pendant la manche (GAME.md, sections 2, 4 et 5), style cartoon (Controllers/Cartoon) :
-- - en haut à gauche, mon portrait dans l'anneau de mon rang (couleurs de la barre d'XP), mes cœurs, et mes cartes
--   Joker dessous (Controllers/JokerCards) ;
-- - en haut au centre, le médaillon de la vague, le minuteur et la barre du temps, qui prend feu à la fin ;
-- - en haut à droite, les pièces (Controllers/CoinPill) ; en bas au centre, la jauge ronde du dash.
-- Affichage seulement : RoundView branche ces fonctions sur l'état publié par le serveur.
-- Les coins du bas restent libres : joystick et boutons mobiles. Dessins déjà publiés (XPBar, Flipbook).

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Cartoon = require(script.Parent.Cartoon)
local CoinPill = require(script.Parent.CoinPill)
local Config = require(ReplicatedStorage.Shared.Config)
local Flipbook = require(script.Parent.Flipbook)
local JokerCards = require(script.Parent.JokerCards)
local Level = require(ReplicatedStorage.Shared.Util.Level)
local Settings = require(script.Parent.Settings)
local Sparkles = require(script.Parent.Sparkles)
local Texts = require(ReplicatedStorage.Shared.Texts)
local XPBar = require(script.Parent.XPBar)

local MAX_HEARTS = Config.Lives.Max
local LOW_TIME = 5 -- secondes : le minuteur passe en rouge, bat, et la barre prend feu
-- « Vague %d » → « VAGUE » : le numéro est dans le médaillon.
local WAVE_TAG = Cartoon.upper((string.gsub(Texts.Wave, "%s*%%d%s*", "")))

local WHITE = Color3.new(1, 1, 1)
local function pair(light: string, dark: string): Cartoon.Pair
	return { Color3.fromHex(light), Color3.fromHex(dark) }
end
local HEART_FULL = pair("ff8a9c", "ff1f4b")
local HEART_EMPTY = pair("4b3f78", "2c2350")
local PINK = pair("ffd0dc", "ff5a86")
local TIME = pair("9df3ff", "2fa8ff")
local HOT = pair("ffe14d", "ff3b1f") -- dernières secondes
local FIRE = pair("ff4a1f", "ffe98a") -- le haut d'une flamme est foncé
local DASH_CHARGING = Color3.fromHex("3f8cff")
local DASH_READY = Color3.fromHex("4df0ff")
local DASH_SECOND = Color3.fromHex("c06bff") -- 2e charge du Double dash : violet

-- Tailles en px, pour un écran de 780 px de haut ; UIScale fait le reste (fit).
local PORTRAIT = 82
local HEART = 47
local HEART_STEP = 39
local LIVES_LEFT = 54 -- début des cœurs dans leur plaque : le portrait passe devant
local LIVES_HEIGHT = 50
local WAVE = Vector2.new(336, 52)
local MEDAL = 84
local TIME_BAR = 262
local DASH = 92

local OUT = Enum.EasingDirection.Out
local BACK = Enum.EasingStyle.Back

type Heart = { image: ImageLabel, tint: UIGradient, scale: UIScale }

type Gui = {
	screen: ScreenGui,
	portrait: Frame,
	portraitFlash: Frame,
	portraitScale: UIScale,
	lives: Frame,
	livesPlate: Frame,
	hearts: { Heart },
	recovery: Frame,
	recoveryFill: Frame,
	wave: Frame,
	medal: Frame,
	medalScale: UIScale,
	medalShine: UIGradient,
	number: TextLabel,
	timer: TextLabel,
	timerScale: UIScale,
	timeTrack: Frame,
	timeFill: Frame,
	timeFire: ImageLabel,
	coins: CoinPill.Pill,
	dash: Frame,
	dashScale: UIScale,
	dashTrack: Frame,
	dashRight: UIGradient,
	dashLeft: UIGradient,
	dashFills: { Frame },
	dashIcon: TextLabel,
	dashEnergy: ImageLabel,
	dashTint: UIGradient,
}

local HUD = { Place = "Match" } -- partie seulement (Shared/Bootstrap)

local gui: Gui? = nil
local visible = false
local shownLives = -1
local shownMax = -1
local shownWave = -1
local shownLeft = -1 -- secondes affichées par le minuteur
local timerMax: number? = nil -- durée de l'étape en cours, pour la barre du temps restant
local shownCoins = -1
local countedCoins = 0 -- valeur affichée pendant le défilement
local countToken = 0
local lastGainFx = -math.huge -- les gains de pièces peuvent arriver en rafale : effets au plus toutes les 0,3 s
local COUNT_UP = 0.45 -- secondes : le compteur défile jusqu'au nouveau total
local shownStored = -1
local shownCharges = -1
local shownDash = -1

local function tween(object: Instance, time: number, props: { [string]: any }, style: Enum.EasingStyle?): Tween
	local t = TweenService:Create(object, TweenInfo.new(time, style or Enum.EasingStyle.Quad, OUT), props)
	t:Play()
	return t
end

-- Petit grossissement puis retour : un changement se remarque sans gêner.
local function pop(scale: UIScale, size: number)
	scale.Scale = size
	tween(scale, 0.35, { Scale = 1 }, BACK)
end

local function scaleOf(parent: Instance): UIScale
	local scale = Instance.new("UIScale")
	scale.Parent = parent
	return scale
end

local function box(parent: Instance, name: string, x: number, y: number, w: number, h: number, zindex: number): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.BorderSizePixel = 0
	f.Position = UDim2.fromOffset(x, y)
	f.Size = UDim2.fromOffset(w, h)
	f.ZIndex = zindex
	f.Parent = parent
	return f
end

local function group(parent: Instance, name: string, x: number, y: number, w: number, h: number, zindex: number): Frame
	local f = box(parent, name, x, y, w, h, zindex)
	f.BackgroundTransparency = 1
	return f
end

-- Plaque arrondie en relief, contour foncé.
local function plate(f: Frame, colors: Cartoon.Pair, radius: UDim, ink: number, relief: boolean?)
	Cartoon.paint(f, colors, relief)
	Cartoon.corner(f, radius)
	Cartoon.outline(f, ink)
end

local ROUND = UDim.new(0.5, 0)

-- Souffle d'énergie qui part du centre d'un élément et se dissipe.
local function blast(parent: Frame, colors: Cartoon.Pair, size: number)
	local image = Flipbook.blast(parent, size * 0.4, colors)
	image.Rotation = math.random(0, 360)
	image.ZIndex = 0 -- derrière l'élément
	tween(image, 0.6, { Size = UDim2.fromScale(size, size) }, Enum.EasingStyle.Quint)
	tween(image, 0.6, { ImageTransparency = 1 })
	task.delay(0.65, image.Destroy, image)
end

-- Taille des éléments selon l'écran : lisible sur téléphone, sans devenir énorme sur grand écran.
local function fit(): number
	return math.clamp(workspace.CurrentCamera.ViewportSize.Y / 780, 0.68, 1.3)
end

-- Portrait et cœurs. Le numéro du niveau est au pied du portrait, l'anneau a les couleurs de la bordure choisie.
local function buildLives(screen: ScreenGui): any
	local me = Players.LocalPlayer
	local lives = group(screen, "Lives", 14, 8, 400, 180, 2)

	local livesPlate = box(lives, "Plate", 42, 18, 200, LIVES_HEIGHT, 1)
	plate(livesPlate, Cartoon.WINDOW, UDim.new(0, 18), 3.5)
	local hearts: { Heart } = {}
	for i = 1, MAX_HEARTS do
		local at = Vector2.new(LIVES_LEFT + HEART / 2 + (i - 1) * HEART_STEP, LIVES_HEIGHT / 2 - 1)
		local image, tint = XPBar.picture(livesPlate, XPBar.HEART, at, HEART, 3, HEART_FULL)
		image.Name = "Heart" .. i
		hearts[i] = { image = image, tint = tint, scale = scaleOf(image) }
	end

	-- Bonus Récupération : petite barre rose sous les cœurs, qui se remplit jusqu'au retour d'un cœur.
	local recovery = box(livesPlate, "Recovery", LIVES_LEFT, LIVES_HEIGHT - 5, 100, 12, 4)
	plate(recovery, Cartoon.WINDOW, ROUND, 2.5)
	recovery.Visible = false
	local recoveryFill = box(recovery, "Fill", 0, 0, 0, 12, 2)
	Cartoon.paint(recoveryFill, PINK, true)
	Cartoon.corner(recoveryFill, ROUND)

	local portrait = group(lives, "Portrait", PORTRAIT / 2, PORTRAIT / 2 + 2, PORTRAIT, PORTRAIT, 5)
	portrait.AnchorPoint = Vector2.new(0.5, 0.5)
	local ring = box(portrait, "Ring", 0, 0, PORTRAIT, PORTRAIT, 1)
	plate(ring, Cartoon.WHITE, ROUND, 3.5)
	local face = Instance.new("ImageLabel")
	face.Name = "Face"
	face.AnchorPoint = Vector2.new(0.5, 0.5)
	face.Position = UDim2.fromScale(0.5, 0.5)
	face.Size = UDim2.new(1, -16, 1, -16)
	face.BackgroundColor3 = Cartoon.BLUE[1]
	face.BorderSizePixel = 0
	face.Image = `rbxthumb://type=AvatarHeadShot&id={me.UserId}&w=150&h=150`
	face.ZIndex = 2
	face.Parent = portrait
	Cartoon.corner(face, ROUND)
	Cartoon.outline(face, 2.5)
	local flash = box(face, "Flash", 0, 0, 0, 0, 2)
	flash.Size = UDim2.fromScale(1, 1)
	flash.BackgroundColor3 = Cartoon.RED[1]
	flash.BackgroundTransparency = 1
	Cartoon.corner(flash, ROUND)

	local badge = box(portrait, "Level", PORTRAIT / 2, PORTRAIT - 5, 44, 24, 3)
	badge.AnchorPoint = Vector2.new(0.5, 0.5)
	plate(badge, Cartoon.YELLOW, ROUND, 2.5, true)
	local level = Cartoon.label(badge, "Label", "1", 18, WHITE, 2)
	level.AnchorPoint = Vector2.new(0.5, 0.5)
	level.Position = UDim2.fromScale(0.5, 0.44)
	level.Size = UDim2.new(1, -10, 0, 18)
	local function refreshLevel()
		local xp = me:GetAttribute("XP")
		badge.Visible = typeof(xp) == "number" -- sauvegarde pas encore chargée : pas de faux « 1 »
		local reached = Level.of(if typeof(xp) == "number" then xp else 0)
		level.Text = tostring(reached)
		local border = me:GetAttribute("CardBorder")
		local rim, accent = XPBar.colors(if typeof(border) == "number" and border > 0 then border else reached)
		Cartoon.paint(ring, rim, true)
		Cartoon.paint(badge, accent, true)
	end
	me:GetAttributeChangedSignal("XP"):Connect(refreshLevel)
	me:GetAttributeChangedSignal("CardBorder"):Connect(refreshLevel)
	refreshLevel()

	local jokers = group(lives, "Jokers", 6, 104, 210, 72, 2)
	JokerCards.build(jokers, function()
		return visible
	end)
	return {
		lives = lives,
		livesPlate = livesPlate,
		hearts = hearts,
		recovery = recovery,
		recoveryFill = recoveryFill,
		portrait = portrait,
		portraitFlash = flash,
		portraitScale = scaleOf(portrait),
	}
end

-- Vague : médaillon d'or au milieu d'une plaque, « VAGUE » à gauche, minuteur à droite, barre du temps à cheval dessous.
local function buildWave(screen: ScreenGui): any
	local wave = group(screen, "Wave", 0, 0, WAVE.X, 92, 2)
	wave.AnchorPoint = Vector2.new(0.5, 0)

	local back = box(wave, "Plate", 0, 14, WAVE.X, WAVE.Y, 1)
	plate(back, Cartoon.WINDOW, UDim.new(0, 18), 3.5)
	local side = (WAVE.X - MEDAL) / 2
	local tag = Cartoon.label(back, "Tag", WAVE_TAG, 27, Cartoon.YELLOW[1], 2.5)
	tag.Position = UDim2.fromOffset(12, 7)
	tag.Size = UDim2.fromOffset(side - 20, 30)
	tag.ZIndex = 2
	local timer = Cartoon.label(back, "Timer", "", 31, WHITE, 2.5)
	timer.AnchorPoint = Vector2.new(0.5, 0.5)
	timer.Position = UDim2.fromOffset(WAVE.X - side / 2 - 2, 22)
	timer.Size = UDim2.fromOffset(side - 16, 34)
	timer.ZIndex = 2

	local track = box(wave, "TimeBar", (WAVE.X - TIME_BAR) / 2, 59, TIME_BAR, 17, 2)
	plate(track, pair("171030", "241a47"), ROUND, 3.5)
	local fill = box(track, "Left", 0, 0, 0, 0, 1)
	fill.Size = UDim2.fromScale(1, 1)
	Cartoon.paint(fill, TIME, true)
	Cartoon.corner(fill, ROUND)
	local gloss = box(fill, "Gloss", 7, 3, 0, 4, 2)
	gloss.Size = UDim2.new(1, -14, 0, 4)
	gloss.BackgroundTransparency = 0.5
	Cartoon.corner(gloss, ROUND)
	local fire = XPBar.fire(wave, FIRE)
	fire.AnchorPoint = Vector2.new(0.5, 1)
	fire.Position = UDim2.fromOffset(WAVE.X / 2, 72)
	fire.Size = UDim2.fromOffset(TIME_BAR, 27) -- sous les chiffres du minuteur
	fire.ZIndex = 2
	fire.Visible = false

	local medal = group(wave, "Medal", WAVE.X / 2, MEDAL / 2, MEDAL, MEDAL, 4)
	medal.AnchorPoint = Vector2.new(0.5, 0.5)
	local rim = box(medal, "Rim", 0, 0, MEDAL, MEDAL, 1)
	plate(rim, Cartoon.YELLOW, ROUND, 4, true)
	local heart = box(medal, "Core", 9, 8, MEDAL - 18, MEDAL - 18, 2)
	plate(heart, pair("8a4bf0", "3d1c96"), ROUND, 2.5)
	local glow = XPBar.picture(heart, XPBar.GLOW, Vector2.new(33, 26), 74, 1, pair("ffffff", "c79bff"))
	glow.ImageTransparency = 0.45
	local number = Cartoon.label(heart, "WaveNumber", "1", 46, WHITE, 3)
	number.AnchorPoint = Vector2.new(0.5, 0.5)
	number.Position = UDim2.fromScale(0.5, 0.49)
	number.Size = UDim2.fromScale(0.86, 0.76)
	number.ZIndex = 3
	local face = Instance.new("UIGradient") -- chiffre crème en haut, or en bas
	face.Rotation = 90
	face.Color = ColorSequence.new(WHITE, Color3.fromHex("ffe27a"))
	face.Parent = number
	-- Reflet qui traverse le médaillon.
	local sheen = box(medal, "Sheen", 0, 0, MEDAL, MEDAL, 4)
	Cartoon.corner(sheen, ROUND)
	local shine = Instance.new("UIGradient")
	shine.Rotation = 25
	shine.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.42, 1),
		NumberSequenceKeypoint.new(0.5, 0.35),
		NumberSequenceKeypoint.new(0.58, 1),
		NumberSequenceKeypoint.new(1, 1),
	})
	shine.Offset = Vector2.new(-1, 0)
	shine.Parent = sheen
	return {
		wave = wave,
		medal = medal,
		medalScale = scaleOf(medal),
		medalShine = shine,
		number = number,
		timer = timer,
		timerScale = scaleOf(timer),
		timeTrack = track,
		timeFill = fill,
		timeFire = fire,
	}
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
	clip.ZIndex = 2
	clip.Parent = parent
	local disk = box(clip, "Fill", 0, 0, 0, 0, 1)
	disk.BackgroundColor3 = DASH_CHARGING
	disk.Size = UDim2.fromScale(2, 1)
	disk.Position = UDim2.fromScale(if right then -1 else 0, 0)
	Cartoon.corner(disk, ROUND)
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

-- Jauge du dash, avec sa touche dessous au clavier et à la manette. Prête : de l'énergie tourne autour.
local function buildDash(screen: ScreenGui): any
	local dash = group(screen, "Dash", 0, 0, DASH, DASH, 2)
	dash.AnchorPoint = Vector2.new(0.5, 1)
	local energy = Flipbook.play(dash, "Wind", 0.5, 0.5, 2, 0, { WHITE, DASH_READY }, 16, true)
	energy.ImageTransparency = 0.25
	energy.Visible = false

	local track = box(dash, "Track", 0, 0, DASH, DASH, 1)
	track.BackgroundColor3 = Color3.fromHex("463a78")
	Cartoon.corner(track, ROUND)
	Cartoon.outline(track, 4)
	local right, rightFill = makeHalf(track, "Right", true)
	local left, leftFill = makeHalf(track, "Left", false)
	-- Lumière sur le haut de l'anneau.
	local gloss = box(track, "Gloss", 0, 0, DASH, DASH, 3)
	Cartoon.corner(gloss, ROUND)
	local shade = Instance.new("UIGradient")
	shade.Rotation = 90
	shade.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.45),
		NumberSequenceKeypoint.new(0.35, 1),
		NumberSequenceKeypoint.new(1, 1),
	})
	shade.Parent = gloss
	local hole = box(track, "Hole", 14, 14, DASH - 28, DASH - 28, 4)
	plate(hole, Cartoon.WINDOW, ROUND, 3)
	local icon = Cartoon.label(hole, "Icon", "»", 66, WHITE, 3)
	icon.AnchorPoint = Vector2.new(0.5, 0.5)
	icon.Position = UDim2.fromScale(0.52, 0.42)
	icon.Size = UDim2.fromScale(1, 1.05)

	local key = box(dash, "DashKey", DASH / 2, DASH + 2, 0, 24, 5)
	key.AnchorPoint = Vector2.new(0.5, 0.5)
	key.AutomaticSize = Enum.AutomaticSize.X
	plate(key, Cartoon.WHITE, UDim.new(0, 8), 2.5, true)
	local keyLabel = Cartoon.label(key, "Label", "", 15, Cartoon.INK, 0)
	keyLabel.TextScaled = false
	keyLabel.TextSize = 15
	keyLabel.TextWrapped = false -- sinon l'arrondi du zoom renvoie la dernière lettre à la ligne
	keyLabel.AutomaticSize = Enum.AutomaticSize.X
	keyLabel.Size = UDim2.fromOffset(26, 20)
	local space = Instance.new("UIPadding")
	space.PaddingLeft = UDim.new(0, 9)
	space.PaddingRight = UDim.new(0, 9)
	space.Parent = keyLabel
	-- Touche du clavier ou bouton de la manette choisis dans les réglages.
	local function refreshKey()
		local input = UserInputService.PreferredInput
		local settings = Settings.get()
		local map = if input == Enum.PreferredInput.Gamepad then settings.Pad else settings.Keys
		keyLabel.Text = Cartoon.upper(Settings.label(map.Dash))
		key.Visible = input ~= Enum.PreferredInput.Touch
		dash.Position = UDim2.new(0.5, 0, 1, if key.Visible then -26 else -14)
	end
	refreshKey()
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(refreshKey)
	Settings.changed.connect(refreshKey)

	-- Éliminé : plus de dash, et la place revient aux boutons des Tribunes (Controllers/TribuneView).
	local me = Players.LocalPlayer
	local function showDash()
		dash.Visible = me:GetAttribute("Alive") ~= false
	end
	me:GetAttributeChangedSignal("Alive"):Connect(showDash)
	showDash()
	return {
		dash = dash,
		dashTrack = track,
		dashRight = right,
		dashLeft = left,
		dashFills = { rightFill, leftFill },
		dashIcon = icon,
		dashEnergy = energy,
		dashTint = energy:FindFirstChildOfClass("UIGradient") :: UIGradient,
	}
end

local function build(screen: ScreenGui): Gui
	local ui: any = { screen = screen }
	for _, part in { buildLives(screen), buildWave(screen), buildDash(screen) } do
		for key, value in part do
			ui[key] = value
		end
	end
	local coins = CoinPill.build(screen)
	ui.coins = coins

	-- Le zoom de l'écran, et celui des petits sauts de la jauge, sont sur deux objets.
	local livesFit, waveFit, dashFit = scaleOf(ui.lives), scaleOf(ui.wave), scaleOf(ui.dash)
	ui.dashScale = scaleOf(ui.dashTrack)
	local function resize()
		local size = fit()
		livesFit.Scale, waveFit.Scale, dashFit.Scale = size, size, size
	end
	resize()
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(resize)

	-- Vague et pièces montent dans la bande de la barre Roblox, dont la hauteur n'est connue qu'après son chargement ;
	-- les cœurs restent dessous.
	local function lift()
		local bar = GuiService.TopbarInset.Height
		ui.wave.Position = UDim2.new(0.5, 0, 0, 6 - bar)
		coins.panel.Position = UDim2.new(1, -8, 0, -bar / 2)
	end
	lift()
	GuiService:GetPropertyChangedSignal("TopbarInset"):Connect(lift)
	return ui :: Gui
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
	screen.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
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

local function tintHeart(heart: Heart, full: boolean)
	local colors = if full then HEART_FULL else HEART_EMPTY
	heart.tint.Color = ColorSequence.new(colors[1], colors[2])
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
		while beatToken == token do
			tween(scale, 0.12, { Scale = 1.22 })
			task.wait(0.14)
			tween(scale, 0.35, { Scale = 1 })
			task.wait(0.65)
		end
	end)
end

-- Cœur perdu : il gonfle et s'efface, éclate en petits cœurs, et le portrait encaisse le coup.
local function loseHeart(ui: Gui, heart: Heart)
	local ghost = heart.image:Clone()
	for _, child in ghost:GetChildren() do
		if child:IsA("ImageLabel") then
			child:Destroy() -- étoiles d'un gain tout juste fini
		end
	end
	local tint = ghost:FindFirstChildOfClass("UIGradient")
	if tint then
		tint.Color = ColorSequence.new(HEART_FULL[1], HEART_FULL[2])
	end
	ghost.ZIndex = 5
	ghost.Parent = heart.image.Parent
	tween(ghost, 0.45, { Size = UDim2.fromOffset(HEART * 2.4, HEART * 2.4), ImageTransparency = 1 })
	task.delay(0.5, ghost.Destroy, ghost)
	Sparkles.burst(heart.image, Vector2.new(0.5, 0.5), HEART_FULL, 6, XPBar.HEART)
	pop(heart.scale, 0.6)

	pop(ui.portraitScale, 1.18)
	ui.portraitFlash.BackgroundTransparency = 0.2
	tween(ui.portraitFlash, 0.6, { BackgroundTransparency = 1 })
	task.spawn(function()
		for step = 1, 7 do
			tween(ui.portrait, 0.045, { Rotation = (if step % 2 == 0 then 1 else -1) * (14 - step * 2) })
			task.wait(0.045)
		end
		tween(ui.portrait, 0.05, { Rotation = 0 })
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
		heart.image.Visible = i <= maxHearts
		tintHeart(heart, i <= lives)
	end
	if maxHearts ~= shownMax then
		ui.lives.Visible = maxHearts > 0 -- spectateur arrivé en cours de manche : pas de plaque vide
		local width = LIVES_LEFT + maxHearts * HEART_STEP + 12
		tween(ui.livesPlate, 0.3, { Size = UDim2.fromOffset(width, LIVES_HEIGHT) }, BACK)
		ui.recovery.Size = UDim2.fromOffset(math.max(maxHearts * HEART_STEP, 1), 12)
	end
	if shownLives >= 0 and visible then
		if shownLives > lives and ui.hearts[lives + 1] then
			loseHeart(ui, ui.hearts[lives + 1])
		elseif lives > shownLives and ui.hearts[lives] then
			-- Vie gagnée : le nouveau cœur arrive en grossissant, avec des étoiles roses.
			pop(ui.hearts[lives].scale, 0.1)
			Sparkles.burst(ui.hearts[lives].image, Vector2.new(0.5, 0.5), PINK, 6)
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
	ui.number.Text = tostring(number)
	if shownWave >= 0 and visible then
		-- Nouvelle vague : le médaillon bondit dans un souffle d'or et un reflet le traverse.
		pop(ui.medalScale, 1.5)
		ui.medal.Rotation = -20
		tween(ui.medal, 0.5, { Rotation = 0 }, BACK)
		ui.medalShine.Offset = Vector2.new(-1, 0)
		tween(ui.medalShine, 0.7, { Offset = Vector2.new(1, 0) })
		blast(ui.medal, Cartoon.YELLOW, 3)
		Sparkles.burst(ui.medal, Vector2.new(0.5, 0.5), Cartoon.YELLOW, 6)
	end
	shownWave = number
end

function HUD.setTimer(seconds: number?)
	local ui = ensureGui()
	if seconds == nil then
		-- Appelée à chaque image (RoundView) : rien à faire si le minuteur est déjà caché.
		if shownLeft == -1 and ui.timer.Text == "–" then
			return
		end
		ui.timer.Text = "–"
		ui.timer.TextColor3 = Cartoon.MUTED
		ui.timeFire.Visible = false
		Cartoon.paint(ui.timeFill, TIME, true)
		tween(ui.timeFill, 0.3, { Size = UDim2.fromScale(1, 1) })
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
		ui.timeFill.Size = UDim2.fromScale(1, 1)
	end
	shownLeft = left
	local total = timerMax :: number
	local urgent = left <= LOW_TIME
	ui.timer.Text = string.format("%d:%02d", left // 60, left % 60)
	ui.timer.TextColor3 = if urgent then Cartoon.RED[1] else WHITE
	-- La barre vise la seconde suivante : elle descend sans à-coups, et ne passe pas sous sa propre hauteur (arrondis).
	local part = if total > 0 then math.max(left - 1, 0) / total else 0
	TweenService
		:Create(
			ui.timeFill,
			TweenInfo.new(1, Enum.EasingStyle.Linear),
			{ Size = UDim2.fromScale(math.max(part, 0.06), 1) }
		)
		:Play()
	Cartoon.paint(ui.timeFill, if urgent then HOT else TIME, true)
	ui.timeFire.Visible = urgent and left > 0
	if urgent and left > 0 then
		pop(ui.timerScale, 1.35) -- les dernières secondes battent
	end
end

-- Entraînement : pas de pièces à gagner, pas de compteur.
function HUD.showCoins(shown: boolean)
	ensureGui().coins.panel.Visible = shown
end

-- « +N » doré sous le compteur, qui monte et s'efface.
local function showGain(ui: Gui, gain: number)
	local panel = ui.coins.panel
	local label = Cartoon.label(ui.screen, "Gain", "+" .. gain, 28, Cartoon.YELLOW[1], 2.5)
	label.Rotation = 6
	label.AnchorPoint = Vector2.new(1, 0)
	label.ZIndex = 5
	local start = panel.Position + UDim2.fromOffset(-6, CoinPill.HEIGHT / 2 + 14)
	label.Position = start
	label.Size = UDim2.fromOffset(90, 30)
	local stroke = label:FindFirstChildOfClass("UIStroke")
	tween(label, 0.9, { Position = start - UDim2.fromOffset(0, 14), TextTransparency = 1 })
	if stroke then
		tween(stroke, 0.9, { Transparency = 1 })
	end
	task.delay(0.95, label.Destroy, label)
end

function HUD.setCoins(coins: number)
	local ui = ensureGui()
	local amount = math.max(0, math.floor(clean(coins)))
	if amount == shownCoins then
		return
	end
	countToken += 1
	if shownCoins >= 0 and amount > shownCoins and visible then
		-- Gain : le compteur défile, la pièce saute et lâche des étincelles dorées.
		if os.clock() - lastGainFx > 0.3 then
			lastGainFx = os.clock()
			showGain(ui, amount - shownCoins)
			pop(ui.coins.scale, 1.45)
			ui.coins.coin.Rotation = -25
			tween(ui.coins.coin, 0.5, { Rotation = 0 }, BACK)
			Sparkles.burst(ui.coins.coin, Vector2.new(0.5, 0.5), Cartoon.YELLOW, 4)
		end
		local token = countToken
		local from, startAt = countedCoins, os.clock()
		task.spawn(function()
			while countToken == token do
				local t = math.min((os.clock() - startAt) / COUNT_UP, 1)
				countedCoins = math.floor(from + (amount - from) * t)
				ui.coins.amount.Text = XPBar.spaced(countedCoins)
				if t >= 1 then
					break
				end
				RunService.Heartbeat:Wait()
			end
		end)
	else
		countedCoins = amount
		ui.coins.amount.Text = XPBar.spaced(amount)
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
		local color = if level >= 2 then DASH_SECOND elseif full then DASH_READY else DASH_CHARGING
		for _, fill in ui.dashFills do
			fill.BackgroundColor3 = color
		end
		ui.dashTrack.BackgroundColor3 = if stored >= 1 and not full then DASH_READY else Color3.fromHex("463a78")
		local ready = stored >= 1
		local aura = if stored >= 2 then DASH_SECOND else DASH_READY
		ui.dashEnergy.Visible = ready
		ui.dashTint.Color = ColorSequence.new(WHITE, aura)
		ui.dashIcon.TextColor3 = if ready then WHITE else Color3.fromHex("8478b8")
		if shownStored >= 0 and visible then
			if stored > shownStored then -- une charge vient de se remplir
				pop(ui.dashScale, 1.3)
				blast(ui.dash, { WHITE, aura }, 2.6)
			elseif stored < shownStored then -- dash parti : un coup de vent emporte la charge
				pop(ui.dashScale, 0.8)
				Flipbook.play(ui.dash, "Slash", 0.5, 0.5, 2.1, 6, { WHITE, DASH_READY }, 34)
			end
		end
		shownStored = stored
		shownCharges = charges
	end
end

-- Bonus Récupération : remplissage de 0 à 1 avant le retour d'un cœur ; nil = rien en cours (barre cachée).
-- Appelée à chaque image.
function HUD.setRecovery(fraction: number?)
	local ui = ensureGui()
	ui.recovery.Visible = fraction ~= nil
	if fraction then
		ui.recoveryFill.Size = UDim2.fromScale(math.clamp(clean(fraction), 0, 1), 1)
	end
end

function HUD.setVisible(isVisible: boolean)
	if visible == isVisible and gui then
		return
	end
	visible = isVisible
	local ui = ensureGui()
	ui.screen.Enabled = isVisible
	if isVisible then -- entrée en scène
		for _, scale in { ui.portraitScale, ui.medalScale, ui.dashScale } do
			pop(scale, 0.3)
		end
	end
end

-- Feu de la barre du temps, et reflet du médaillon de temps en temps.
function HUD.start()
	local shownStep, nextShine = -1, 0
	RunService.Heartbeat:Connect(function()
		local ui = gui
		if not ui or not visible then
			return
		end
		local now = os.clock()
		if now > nextShine then
			nextShine = now + 6
			ui.medalShine.Offset = Vector2.new(-1, 0)
			tween(ui.medalShine, 0.9, { Offset = Vector2.new(1, 0) })
		end
		if ui.timeFire.Visible then
			local step = math.floor(now * XPBar.FIRE_RATE)
			if step ~= shownStep then
				shownStep = step
				XPBar.fireStep(ui.timeFire, step)
			end
		end
	end)
end

return HUD
