--!strict
-- Tuto : l'appareil du joueur, dessiné, avec la touche à utiliser qui s'allume et s'enfonce. Clavier et souris, manette
-- (dessins officiels des boutons : Xbox, PlayStation…) ou téléphone tenu dans les mains, pouce compris. Les touches sont
-- celles des Réglages du joueur. Affichage seulement, pour Controllers/TutorialView.
--   local animate = TutorialDevice.draw(parent, input, action, spot) ; animate(os.clock()) à chaque image.
--   action : "Move", "Jump", "Double", "Dash", "Figure", "Cursor" (clic droit, R3), "Turn" (tourner la caméra).
--   spot : téléphone, place du vrai bouton en part de l'écran.
--   TutorialDevice.press(clock, late) : enfoncement (0 à 1). Le fantôme (Controllers/TutorialGhost) suit le même rythme.

local UserInputService = game:GetService("UserInputService")

local Cartoon = require(script.Parent.Cartoon)
local Settings = require(script.Parent.Settings)

local TutorialDevice = {}

export type Animate = (clock: number) -> ()

TutorialDevice.BEAT = 2 -- s entre deux démonstrations du geste
TutorialDevice.PRESS = 0.45 -- s : moment de l'appui dans chaque démonstration
TutorialDevice.SECOND = 0.3 -- s entre les deux appuis du double saut

local DOWN = 0.28 -- s qu'une touche reste enfoncée
local THUMB = "rbxasset://textures/ui/Controls/TouchTapIcon.png"
local LIT, UNLIT = Cartoon.YELLOW, Color3.fromHex("5a4b94")

function TutorialDevice.press(clock: number, late: number): number
	local t = clock % TutorialDevice.BEAT - TutorialDevice.PRESS - late
	return if t > 0 and t < DOWN then math.sin(t / DOWN * math.pi) else 0
end
local press = TutorialDevice.press

-- Gauche (-1) ou droite (1) : où en est le pas de côté montré.
function TutorialDevice.sway(clock: number): number
	return -math.sin(clock % TutorialDevice.BEAT / TutorialDevice.BEAT * 2 * math.pi)
end

-- Forme arrondie, centrée en (x, y), en parts du parent. `round` : 0 à 0,5.
local function shape(
	parent: Instance,
	x: number,
	y: number,
	w: number,
	h: number,
	round: number,
	color: Color3,
	z: number
): Frame
	local f = Instance.new("Frame")
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.BorderSizePixel = 0
	f.BackgroundColor3 = color
	f.Position = UDim2.fromScale(x, y)
	f.Size = UDim2.fromScale(w, h)
	f.ZIndex = z
	f.Parent = parent
	Cartoon.corner(f, UDim.new(round, 0))
	return f
end

-- Cadre aux proportions de l'appareil, au milieu du parent.
local function board(parent: Instance, ratio: number): Frame
	local f = Instance.new("Frame")
	f.Name = "Device"
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.BackgroundTransparency = 1
	f.Position = UDim2.fromScale(0.5, 0.5)
	f.Size = UDim2.fromScale(1, 1)
	f.Parent = parent
	local aspect = Instance.new("UIAspectRatioConstraint")
	aspect.AspectRatio = ratio
	aspect.Parent = f
	return f
end

-- Touche allumée, avec son nom ; s'enfonce avec `down`.
local function lit(
	parent: Instance,
	x: number,
	y: number,
	w: number,
	h: number,
	round: number,
	text: string
): (number) -> ()
	local cap = shape(parent, x, y, w, h, round, Cartoon.INK, 5)
	cap.Name = "Key"
	Cartoon.paint(cap, LIT, true)
	Cartoon.outline(cap, 3)
	local label = Cartoon.label(cap, "Text", text, 40, Cartoon.INK, 0)
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.Position = UDim2.fromScale(0.5, 0.44)
	label.Size = UDim2.fromScale(0.84, 0.66)
	label.ZIndex = 6
	local scale = Instance.new("UIScale")
	scale.Parent = cap
	return function(down)
		scale.Scale = 1.04 - 0.2 * down
		cap.Position = UDim2.fromScale(x, y + 0.035 * down)
	end
end

-- Clavier et souris ------------------------------------------------------------------------------------------------

-- Touche (nom de Enum.KeyCode : sa place, pas sa lettre) → milieu et largeur, en touches ; rangée de haut en bas.
local WIDE, TALL = 13, 4
local PLACES: { [string]: { number } } = {
	CapsLock = { 0.85, 2, 1.7 },
	LeftShift = { 1.1, 3, 2.2 },
	RightShift = { 12, 3, 2 },
	LeftControl = { 0.75, 4, 1.5 },
	LeftAlt = { 2.75, 4, 1.5 },
	Space = { 6.5, 4, 6 },
	RightAlt = { 10.25, 4, 1.5 },
	RightControl = { 12.25, 4, 1.5 },
}
for row, keys in
	{
		{ "Q", "W", "E", "R", "T", "Y", "U", "I", "O", "P", "LeftBracket", "RightBracket" },
		{ "A", "S", "D", "F", "G", "H", "J", "K", "L", "Semicolon", "Quote" },
		{ "Z", "X", "C", "V", "B", "N", "M", "Comma", "Period" },
	}
do
	for i, key in keys do
		PLACES[key] = { (if row == 3 then 1.7 else row * 0.7 - 0.2) + i, row, 1 }
	end
end

-- `button` : bouton allumé ("MouseLeftButton", "MouseRightButton", "MouseMiddleButton") ; `slides` : elle glisse.
local function mouse(parent: Instance, x: number, w: number, button: string?, slides: boolean): Animate
	local body = shape(parent, x, 0.5, w, 0.9, 0.48, Cartoon.INK, 2)
	body.Name = "Mouse"
	Cartoon.paint(body, Cartoon.WHITE, true)
	Cartoon.outline(body, 3)
	local function piece(name: string, px: number, pw: number, h: number, idle: Color3): Frame
		local on = button == name
		return shape(body, px, 0.27, pw, h, 0.45, if on then LIT[1] else idle, if on then 4 else 3)
	end
	local pieces = {
		MouseLeftButton = piece("MouseLeftButton", 0.27, 0.34, 0.36, Cartoon.WHITE[2]),
		MouseRightButton = piece("MouseRightButton", 0.73, 0.34, 0.36, Cartoon.WHITE[2]),
		MouseMiddleButton = piece("MouseMiddleButton", 0.5, 0.11, 0.24, Cartoon.INK),
	}
	local hot = if button then pieces[button] else nil
	local scale = Instance.new("UIScale")
	scale.Parent = hot
	return function(clock)
		if hot then
			local down = press(clock, 0)
			hot.BackgroundColor3 = LIT[1]:Lerp(LIT[2], down)
			scale.Scale = 1.15 - 0.3 * down
		end
		if slides then
			body.Position = UDim2.fromScale(x + 0.035 * math.sin(clock * 3), 0.5)
			body.Rotation = 9 * math.cos(clock * 3)
		end
	end
end

local function keyboard(parent: Instance, action: string): Animate
	local keys = Settings.get().Keys
	local camera = action == "Turn" or action == "Cursor"
	local key = keys[if action == "Double" then "Jump" else action]
	local wanted: { string } = if action == "Move"
		then { keys.Left, keys.Right, keys.Forward, keys.Back }
		elseif camera then {}
		else { key }
	local onMouse = if action == "Cursor"
		then "MouseRightButton"
		elseif key == "MouseLeftButton" or key == "MouseMiddleButton" then key
		else nil
	local caps: { (number) -> () } = {}
	local device = board(parent, 3.9)
	local base = shape(device, 0.43, 0.5, 0.86, 1, 0.1, Cartoon.WINDOW[2], 1)
	Cartoon.outline(base, 3)
	local pad = 0.03 -- bord du clavier
	local function at(place: { number }): (number, number, number, number)
		local x, y = pad + (1 - 2 * pad) * place[1] / WIDE, 0.06 + 0.88 * (place[2] - 0.5) / TALL
		return x, y, (1 - 2 * pad) * place[3] / WIDE, 0.88 / TALL
	end
	for name, place in PLACES do
		if not table.find(wanted, name) then
			local x, y, w, h = at(place)
			shape(base, x, y, w * 0.9, h * 0.86, 0.2, UNLIT, 2).BackgroundTransparency = 0.35
		end
	end
	for _, name in wanted do
		local place = PLACES[name]
		if place then
			local x, y, w, h = at(place)
			table.insert(
				caps,
				lit(
					base,
					x,
					y,
					if action == "Move" then w * 0.96 else math.max(w, 0.085),
					h * (if action == "Move" then 0.94 else 1.16),
					0.22,
					Settings.label(name)
				)
			)
		elseif name ~= onMouse then -- chiffre, pavé numérique… : une touche posée au milieu
			table.insert(caps, lit(base, 0.5, 0.5, 0.2, 0.5, 0.2, Settings.label(name)))
		end
	end
	local moveMouse = mouse(device, 0.945, 0.15, onMouse, action == "Turn")
	return function(clock)
		moveMouse(clock)
		for i, set in caps do
			if action == "Move" then -- gauche, puis droite, comme le fantôme
				local sway = TutorialDevice.sway(clock)
				set(if i == 1 then math.max(0, -sway) elseif i == 2 then math.max(0, sway) else 0)
			else
				local second = if action == "Double" then press(clock, TutorialDevice.SECOND) else 0
				set(math.max(press(clock, 0), second))
			end
		end
	end
end

-- Manette ----------------------------------------------------------------------------------------------------------

local PAD: { [string]: { number } } = {
	Thumbstick1 = { 0.26, 0.38 },
	Thumbstick2 = { 0.63, 0.63 },
	ButtonR3 = { 0.63, 0.63 },
	ButtonL3 = { 0.26, 0.38 },
	ButtonY = { 0.76, 0.25 },
	ButtonX = { 0.69, 0.38 },
	ButtonB = { 0.83, 0.38 },
	ButtonA = { 0.76, 0.51 },
	DPadUp = { 0.38, 0.55 },
	DPadDown = { 0.38, 0.71 },
	DPadLeft = { 0.335, 0.63 },
	DPadRight = { 0.425, 0.63 },
	ButtonL1 = { 0.24, 0.12 },
	ButtonR1 = { 0.76, 0.12 },
	ButtonL2 = { 0.24, 0.02 },
	ButtonR2 = { 0.76, 0.02 },
}

local function gamepad(parent: Instance, action: string): Animate
	local name = if action == "Move"
		then "Thumbstick1"
		elseif action == "Turn" then "Thumbstick2"
		elseif action == "Cursor" then "ButtonR3"
		else Settings.get().Pad[if action == "Double" then "Jump" else action]
	local device = board(parent, 1.7)
	for layer, color in { Cartoon.INK, Cartoon.WINDOW[1] } do -- contour, puis corps
		local grow = if layer == 1 then 0.03 else 0
		for side = -1, 1, 2 do
			shape(
				device,
				0.5 + side * 0.24,
				0.12,
				0.2 + grow,
				0.14 + grow * 1.7,
				0.4,
				if layer == 1 then color else UNLIT,
				layer
			)
			local grip = shape(device, 0.5 + side * 0.33, 0.62, 0.23 + grow, 0.74 + grow * 1.7, 0.45, color, layer)
			grip.Rotation = -side * 14
		end
		shape(device, 0.5, 0.42, 0.78 + grow, 0.56 + grow * 1.7, 0.42, color, layer)
	end
	for spot, place in PAD do
		if spot:sub(1, 6) == "Button" and spot:match("[ABXY]$") then
			shape(device, place[1], place[2], 0.06, 0.1, 0.5, UNLIT, 3)
		end
	end
	shape(device, 0.38, 0.63, 0.135, 0.075, 0.3, UNLIT, 3)
	shape(device, 0.38, 0.63, 0.045, 0.23, 0.3, UNLIT, 3)
	for _, stick in { PAD.Thumbstick1, PAD.Thumbstick2 } do
		shape(device, stick[1], stick[2], 0.135, 0.23, 0.5, Cartoon.INK, 3)
		shape(device, stick[1], stick[2], 0.095, 0.16, 0.5, UNLIT, 4)
	end

	local place = PAD[name] or { 0.5, 0.4 }
	local moves = action == "Move" or action == "Turn"
	local glow = shape(device, place[1], place[2], 0.2, 0.34, 0.5, LIT[1], 5)
	glow.BackgroundTransparency = 0.35
	local image = UserInputService:GetImageForKeyCode((Enum.KeyCode :: any)[name])
	local set: (number, number) -> ()
	if image ~= "" then
		local icon = Instance.new("ImageLabel")
		icon.Name = "Key"
		icon.AnchorPoint = Vector2.new(0.5, 0.5)
		icon.BackgroundTransparency = 1
		icon.Image = image
		icon.ScaleType = Enum.ScaleType.Fit
		icon.Size = UDim2.fromScale(0.19, 0.32)
		icon.ZIndex = 6
		icon.Parent = device
		local scale = Instance.new("UIScale")
		scale.Parent = icon
		set = function(down, slide)
			scale.Scale = 1 - 0.22 * down
			icon.Position = UDim2.fromScale(place[1] + 0.035 * slide, place[2] + 0.03 * down)
		end
	else -- manette sans dessin officiel
		local text = if moves then "◀ ▶" elseif name == "ButtonR3" then "R3" else Settings.label(name)
		local cap = lit(device, place[1], place[2], 0.17, 0.29, 0.5, text)
		set = function(down)
			cap(down)
		end
	end
	return function(clock)
		local second = if action == "Double" then press(clock, TutorialDevice.SECOND) else 0
		local down = if moves then 0 else math.max(press(clock, 0), second)
		local slide = if action == "Move" then TutorialDevice.sway(clock) elseif moves then math.sin(clock * 3) else 0
		set(down, slide)
		glow.BackgroundTransparency = 0.45 + 0.25 * math.sin(clock * 5)
	end
end

-- Téléphone --------------------------------------------------------------------------------------------------------

local function phone(parent: Instance, action: string, spot: Vector2?): Animate
	local device = board(parent, 2)
	local body = shape(device, 0.5, 0.5, 1, 1, 0.14, Cartoon.INK, 1)
	local screen = shape(body, 0.5, 0.5, 0.93, 0.88, 0.09, Cartoon.INK, 2)
	Cartoon.paint(screen, { Cartoon.VIOLET[2], Cartoon.WINDOW[1] })
	screen.ClipsDescendants = true
	-- Le joueur et la balle, tout petits : on reconnaît le jeu.
	shape(screen, 0.5, 0.5, 0.045, 0.085, 0.5, Cartoon.WHITE[1], 3)
	shape(screen, 0.5, 0.65, 0.07, 0.2, 0.4, Cartoon.WHITE[1], 3)
	local stick = Vector2.new(0.16, 0.7)
	local ring = shape(screen, stick.X, stick.Y, 0.17, 0.36, 0.5, UNLIT, 3)
	ring.BackgroundTransparency = 0.3
	local at = if action == "Move"
		then stick
		elseif action == "Turn" then Vector2.new(0.68, 0.42)
		else spot or Vector2.new(0.86, 0.7)
	local target = shape(screen, at.X, at.Y, 0.14, 0.3, 0.5, LIT[1], 4)
	target.Visible = action ~= "Turn"
	local thumb = Instance.new("ImageLabel")
	thumb.Name = "Thumb"
	thumb.AnchorPoint = Vector2.new(0.42, 0.12) -- le bout du doigt
	thumb.BackgroundTransparency = 1
	thumb.Image = THUMB
	thumb.ScaleType = Enum.ScaleType.Fit
	thumb.Size = UDim2.fromScale(0.34, 0.68)
	thumb.ZIndex = 7
	thumb.Parent = screen
	return function(clock)
		local second = if action == "Double" then press(clock, TutorialDevice.SECOND) else 0
		local down = math.max(press(clock, 0), second)
		local x, y = at.X, at.Y
		if action == "Move" then
			x += 0.06 * TutorialDevice.sway(clock)
			target.Position = UDim2.fromScale(x, y)
		elseif action == "Turn" then
			x += 0.15 * math.sin(clock * 2.6)
		else
			y += 0.1 * (1 - down)
			target.BackgroundColor3 = LIT[1]:Lerp(Color3.new(1, 1, 1), down)
			target.Size = UDim2.fromScale(0.14, 0.3):Lerp(UDim2.fromScale(0.11, 0.235), down)
		end
		thumb.Position = UDim2.fromScale(x, y)
	end
end

function TutorialDevice.draw(parent: Instance, input: Enum.PreferredInput, action: string, spot: Vector2?): Animate
	if input == Enum.PreferredInput.Touch then
		return phone(parent, action, spot)
	elseif input == Enum.PreferredInput.Gamepad then
		return gamepad(parent, action)
	end
	return keyboard(parent, action)
end

return TutorialDevice
