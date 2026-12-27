--!strict
-- Nom de l'arène en grand, quand l'écran se rouvre après le trou noir (Controllers/Transition). Chaque arène a sa police,
-- son entrée, son mouvement et sa sortie :
-- - Sport : les lettres rebondissent comme des ballons, puis font la ola sous les confettis ;
-- - Forest : elles poussent sur une liane, entourées de lucioles, puis le vent les emporte ;
-- - Neon : une enseigne qui s'allume tube par tube, grésille, puis s'éteint ;
-- - Gladiator : des lettres d'or s'abattent dans la poussière entre deux lauriers, puis s'effondrent ;
-- - Inferno : elles sortent noires de la lave, prennent feu, puis finissent en cendres.
--   ArenaTitle.show(theme, text, seconds) ; seconds : durée totale, sortie comprise.
-- Tout est calculé à partir du temps, sans Tween. Aucun dessin nouveau : planches de Controllers/XPBar et Flipbook.
-- Pas de init/start : une boîte à outils, comme Controllers/BlackHole.

local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TextService = game:GetService("TextService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Cartoon = require(script.Parent.Cartoon)
local Flipbook = require(script.Parent.Flipbook)
local XPBar = require(script.Parent.XPBar)

local ArenaTitle = {}

-- Réglages visuels (le graphiste peut les ajuster ici). Distances en hauteurs de lettre, temps en secondes.
local LETTER = 70 -- hauteur d'une lettre avant mise à l'échelle (px ; Roblox ne dépasse pas 100)
local CELL = LETTER * 2 -- cadre d'une lettre : elle ne doit jamais être coupée
local HEIGHT, WIDTH = 0.165, 0.8 -- place prise à l'écran, au plus (part de l'écran), décorations de côté comprises
local AT = 0.3 -- au tiers haut, comme les annonces : on voit encore l'arène
local OUT = 0.65 -- durée de la sortie
local FEW = if UserInputService.TouchEnabled then 0.5 else 1 -- part des particules gardée sur téléphone

local WHITE = Color3.new(1, 1, 1)

type Letter = {
	label: TextLabel,
	paint: UIGradient,
	stroke: UIStroke,
	scale: UIScale,
	text: string,
	x: number, -- centre, en px depuis la gauche du mot
	word: number,
	random: number, -- 0 à 1, propre à la lettre
}
type Scene = { frame: Frame, letters: { Letter }, width: number, font: Enum.Font, size: number }
type Draw = (t: number, out: number) -> () -- t : depuis le début ; out : avancée de la sortie (0 à 1)
type Style = {
	font: Enum.Font,
	size: number, -- les polices n'ont pas toutes la même hauteur
	upper: boolean,
	colors: { Color3 }, -- de haut en bas
	edge: Color3, -- contour
	thickness: number,
	margin: number, -- place gardée de chaque côté pour les décorations (hauteurs de lettre)
	build: (Scene) -> Draw,
}

local function smooth(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

-- De 0 à 1 en dépassant un peu.
local function back(x: number): number
	x = math.clamp(x, 0, 1) - 1
	return 1 + 2.7 * x ^ 3 + 1.7 * x ^ 2
end

local function many(count: number): number
	return math.ceil(count * FEW)
end

local function sequence(colors: { Color3 }, light: number): ColorSequence
	local points = {}
	for i, color in colors do
		-- La lettre n'occupe que le milieu de son cadre.
		local at = 0.3 + 0.4 * (i - 1) / math.max(#colors - 1, 1)
		table.insert(points, ColorSequenceKeypoint.new(at, color:Lerp(WHITE, light)))
	end
	table.insert(points, 1, ColorSequenceKeypoint.new(0, points[1].Value))
	table.insert(points, ColorSequenceKeypoint.new(1, points[#points].Value))
	return ColorSequence.new(points)
end

local function write(
	parent: Instance,
	text: string,
	font: Enum.Font,
	size: number,
	z: number
): (TextLabel, UIStroke, UIScale)
	local label = Instance.new("TextLabel")
	label.Name = "Letter"
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.AutoLocalize = false -- sinon Roblox traduirait chaque lettre comme un mot
	label.BackgroundTransparency = 1
	label.Font = font
	label.Size = UDim2.fromOffset(CELL, CELL)
	label.Text = text
	label.TextColor3 = WHITE
	label.TextSize = size
	label.Visible = false
	label.ZIndex = z
	local stroke = Instance.new("UIStroke")
	stroke.LineJoinMode = Enum.LineJoinMode.Round
	stroke.Parent = label
	local scale = Instance.new("UIScale")
	scale.Parent = label
	label.Parent = parent
	return label, stroke, scale
end

local function spell(parent: Instance, text: string, style: Style): ({ Letter }, number)
	local size = LETTER * style.size
	local function span(piece: string): number
		return TextService:GetTextSize(piece, size, style.font, Vector2.new(1e5, 1e5)).X
	end
	local letters: { Letter } = {}
	local word = 1
	local function add(first: number, last: number)
		local piece = text:sub(first, last)
		if piece == " " then
			word += 1
			return
		end
		local label, stroke, scale = write(parent, piece, style.font, size, 10 + #letters)
		stroke.Color, stroke.Thickness = style.edge, style.thickness
		local paint = Instance.new("UIGradient")
		paint.Rotation = 90
		paint.Color = sequence(style.colors, 0)
		paint.Parent = label
		table.insert(letters, {
			label = label,
			paint = paint,
			stroke = stroke,
			scale = scale,
			text = piece,
			x = span(text:sub(1, last)) - span(piece) / 2,
			word = word,
			random = math.random(),
		})
	end
	if string.find(text, "[\214-\225]") then -- arabe, hébreu, hindi, thaï… : les lettres se lient, on ne les sépare pas
		add(1, #text)
		letters[1].label.Size = UDim2.fromOffset(span(text) + CELL, CELL)
	else
		for first, last in utf8.graphemes(text) do
			add(first, last)
		end
	end
	return letters, span(text)
end

-- x, y : écart avec sa place, en hauteurs de lettre.
local function place(letter: Letter, x: number, y: number, scale: number, rotation: number, alpha: number)
	local label = letter.label
	label.Visible = alpha > 0.01 and scale > 0.01
	label.Position = UDim2.fromOffset(letter.x + x * LETTER, (0.5 + y) * LETTER)
	label.Rotation = rotation
	label.TextTransparency = 1 - alpha
	letter.stroke.Transparency = 1 - alpha
	letter.scale.Scale = math.max(scale, 0.01)
end

local function block(parent: Instance, color: Color3, corner: number, z: number): Frame
	local frame = Instance.new("Frame")
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.BackgroundColor3 = color
	frame.BorderSizePixel = 0
	frame.Visible = false
	frame.ZIndex = z
	if corner > 0 then
		Cartoon.corner(frame, UDim.new(corner, 0))
	end
	frame.Parent = parent
	return frame
end

-- Place un dessin ou un bloc, en px du mot.
local function put(gui: GuiObject, x: number, y: number, w: number, h: number, rotation: number, alpha: number)
	gui.Visible = alpha > 0.01 and w > 0.1 and h > 0.1
	gui.Position = UDim2.fromOffset(x, y)
	gui.Size = UDim2.fromOffset(w, h)
	gui.Rotation = rotation
	if gui:IsA("ImageLabel") then
		gui.ImageTransparency = 1 - alpha
	else
		gui.BackgroundTransparency = 1 - alpha
	end
end

local function picture(
	scene: Scene,
	sprite: { number },
	z: number,
	top: string,
	bottom: string,
	flip: boolean?
): ImageLabel
	local colors = { Color3.fromHex(top), Color3.fromHex(bottom) }
	local image = XPBar.picture(scene.frame, sprite, Vector2.zero, 0, z, colors, flip)
	image.Visible = false
	return image
end

-- --- Le Stade --------------------------------------------------------------------------------------------------------

local OLA = Color3.fromHex("ffe14d")
local CONFETTI = { "ffffff", "4fcb70", "ffe14d", "4fc3ff", "ff5a5a" }

local function sport(scene: Scene): Draw
	local count = #scene.letters
	local landed = count * 0.07 + 0.55
	local confetti = {}
	for i = 1, many(34) do
		local side = if i % 2 == 0 then 1 else -1
		table.insert(confetti, {
			frame = block(scene.frame, Color3.fromHex(CONFETTI[i % #CONFETTI + 1]), 0, 40),
			side = side,
			speed = Vector2.new(-side * (0.5 + 4.2 * math.random()), -(4.5 + 3.5 * math.random())),
			spin = (math.random() - 0.5) * 900,
			flip = 6 + 9 * math.random(),
		})
	end
	return function(t, out)
		local wave = ((t - landed) % 1.25) / 0.85 * (count + 5) - 2
		for i, letter in scene.letters do
			local since = (t - i * 0.07) / 0.75
			local fall =
				TweenService:GetValue(math.clamp(since, 0, 1), Enum.EasingStyle.Bounce, Enum.EasingDirection.Out)
			local near = if t > landed then math.exp(-((i - wave) / 1.15) ^ 2) else 0
			local away = math.clamp(out * 1.7 - 0.7 * i / count, 0, 1) -- tirées vers le ciel, une par une
			place(
				letter,
				0,
				-3.2 * (1 - fall) - 0.42 * near - 5 * away ^ 2,
				(1 + 0.16 * near) * (1 - 0.5 * away),
				(1 - math.min(since, 1)) * 60 * (if i % 2 == 0 then 1 else -1) + 9 * near * (i - wave) + 200 * away,
				if since > 0 then 1 - away ^ 3 else 0
			)
			letter.label.TextColor3 = WHITE:Lerp(OLA, near)
		end
		local age = t - landed + 0.15
		for _, bit in confetti do
			local drag = (1 - math.exp(-1.6 * age)) / 1.6 -- lancés fort, ils retombent doucement
			local x = scene.width / 2 + bit.side * (scene.width / 2 + 0.4 * LETTER) + bit.speed.X * drag * LETTER
			local y = 0.9 * LETTER + (bit.speed.Y * drag + 1.5 * age ^ 1.5) * LETTER
			local turn = math.abs(math.cos(age * bit.flip))
			put(bit.frame, x, y, 11, 2 + 6 * turn, age * bit.spin, if age > 0 then 1 - smooth((age - 1.7) / 0.7) else 0)
		end
	end
end

-- --- La Forêt enchantée ----------------------------------------------------------------------------------------------

local function forest(scene: Scene): Draw
	local segments = math.ceil(scene.width / (0.36 * LETTER)) + 4
	local step = (scene.width + 1.2 * LETTER) / segments
	local function vine(i: number): (number, number) -- la liane passe sous les lettres en ondulant
		return -0.6 * LETTER + i * step, (1.02 + 0.09 * math.sin(i * 0.8)) * LETTER
	end
	local stems, leaves, flies, falling = {}, {}, {}, {}
	for i = 1, segments do
		stems[i] = block(scene.frame, Color3.fromHex("5a7a2c"), 0.5, 3)
		leaves[i] = picture(scene, XPBar.LEAF, 4, "c8f06a", "4e9e2f")
	end
	for i = 1, many(14) do
		flies[i] = picture(scene, XPBar.GLOW, 45, "fdffc4", "d6ff6b")
	end
	for i = 1, many(9) do
		falling[i] = picture(scene, XPBar.LEAF, 40, if i % 3 == 0 then "ffd76b" else "b6e85a", "5aa030")
	end
	return function(t, out)
		local gust = smooth(out)
		for i, letter in scene.letters do
			local s = back((t - 0.12 - i * 0.05) / 0.5)
			local gone = math.clamp(out * 1.7 - 0.7 * i / #scene.letters, 0, 1) ^ 1.6
			local sway = math.sin(t * 2.3 - i * 0.55)
			place(
				letter,
				3.4 * gone,
				0.42 * (1 - s) + 0.03 * sway - 1.1 * gone + 0.25 * gone * math.sin(i * 2.1 + t * 9),
				s, -- elle sort du bas, comme une pousse
				4 * sway + 130 * gone,
				1 - gone
			)
		end
		local grown = t / 0.9 * segments
		for i, stem in stems do
			local x0, y0 = vine(i - 1)
			local x1, y1 = vine(i)
			local length = math.sqrt((x1 - x0) ^ 2 + (y1 - y0) ^ 2)
			local part = math.clamp(grown - i + 1, 0, 1)
			local angle = math.deg(math.atan2(y1 - y0, x1 - x0))
			put(stem, x0 + (x1 - x0) * part / 2, (y0 + y1) / 2, (length + 4) * part, 6, angle, 1 - gust)
			local side = if i % 2 == 0 then 1 else -1
			local size = (0.42 + 0.1 * math.sin(i * 2.7)) * LETTER * back((grown - i) / 4)
			local tilt = side * 55 + 90 + 8 * math.sin(t * 3 + i)
			local flight = 2.8 * gust ^ 2 * LETTER * (0.7 + 0.5 * math.sin(i * 5.3) ^ 2)
			put(
				leaves[i],
				x1 + flight,
				y1 + side * 0.17 * LETTER - 0.6 * flight,
				size,
				size,
				tilt + 260 * gust,
				1 - gust
			)
		end
		for i, fly in flies do
			local x = scene.width * (0.5 + 0.62 * math.sin(t * (0.35 + 0.05 * (i % 5)) + i * 2.4))
			local y = LETTER * (0.45 + 1.05 * math.sin(t * (0.6 + 0.07 * (i % 4)) + i * 1.7))
			local blink = (0.5 + 0.5 * math.sin(t * 2.6 + i * 2)) ^ 2
			local size = LETTER * (0.2 + 0.22 * blink)
			put(fly, x, y, size, size, 0, blink * smooth(t / 0.8) * (1 - gust))
		end
		for i, leaf in falling do
			local u = (t * (0.24 + 0.03 * (i % 4)) + i * 0.37) % 1
			local x = scene.width * ((i * 0.618) % 1) + LETTER * (0.5 * math.sin(t * 2 + i) + 3 * gust)
			local alpha = math.min(u * 6, (1 - u) * 4, 1) * smooth(t / 0.5) * (1 - gust)
			put(leaf, x, LETTER * (-1.1 + 3.4 * u), 0.3 * LETTER, 0.3 * LETTER, 70 * math.sin(t * 2.4 + i * 1.9), alpha)
		end
	end
end

-- --- Néon City -------------------------------------------------------------------------------------------------------

local TUBES = { Color3.fromHex("00e5ff"), Color3.fromHex("ff3df2") } -- une couleur par mot
local PANEL = Color3.fromHex("0a0818") -- fond sombre : la lumière se perdrait sur un ciel clair
local UNLIT, GLASS = Color3.fromHex("3a4258"), Color3.fromHex("10131f") -- tube éteint, son contour

local function neon(scene: Scene): Draw
	local count = #scene.letters
	local halos = {}
	for i, letter in scene.letters do
		local label, stroke, scale = write(scene.frame, letter.text, scene.font, scene.size, 5)
		label.Size = letter.label.Size
		stroke.Thickness = 3
		scale.Scale = 1
		local code = TUBES[(letter.word - 1) % #TUBES + 1]:ToHex()
		halos[i] = { label = label, stroke = stroke, glow = picture(scene, XPBar.GLOW, 4, code, code) }
	end
	local frames = {}
	for i, thickness in { 4, 14 } do -- le cadre de l'enseigne, puis sa lueur
		local frame = block(scene.frame, PANEL, 0.22, 2)
		frame.BackgroundTransparency = 1
		frame.Position = UDim2.fromOffset(scene.width / 2, LETTER / 2)
		frame.Size = UDim2.fromOffset(scene.width + 1.1 * LETTER, 1.75 * LETTER)
		frames[i] = Cartoon.outline(frame, thickness, TUBES[2])
	end
	local faulty = math.random(count) -- un tube fatigué
	local sparked = false
	-- Un tube grésille un peu avant de rester allumé.
	local function lit(age: number): boolean
		return age > 0 and (age > 0.3 or age % 0.13 < 0.07)
	end
	return function(t, out)
		local glitch = (t > 1.35 and t < 1.43) or (t > 2.35 and t < 2.45)
		local fade = 1 - smooth((out - 0.7) / 0.3)
		for i, letter in scene.letters do
			local on = lit(t - 0.05 - 0.55 * letter.random) and (out == 0 or not lit(out * OUT - 0.15 * letter.random))
			if i == faulty and t > 1.8 and t < 2.3 then
				on = lit((t - 1.8) % 0.25)
			end
			local color = TUBES[(letter.word - 1) % #TUBES + 1]
			local slip = if glitch then 0.07 * math.sin(i * 0.9 + t * 60) else 0
			place(letter, -slip, 0, 1, 0, fade)
			letter.label.TextColor3 = if on then color:Lerp(WHITE, 0.8) else UNLIT
			letter.stroke.Color = if on then color else GLASS
			local halo = halos[i]
			local size = LETTER * (2.6 + 0.15 * math.sin(t * 9 + i))
			put(halo.glow, letter.x, 0.5 * LETTER, size, size, 0, if on then 0.4 else 0)
			-- Image dédoublée, le temps d'un parasite.
			halo.label.Visible = on and glitch
			halo.label.Position = UDim2.fromOffset(letter.x + 2.4 * slip * LETTER, LETTER / 2)
			halo.label.TextColor3 = TUBES[letter.word % #TUBES + 1]
			halo.stroke.Color = halo.label.TextColor3
		end
		local on = lit(t - 0.7) and not (out > 0 and lit(out * OUT - 0.15))
		for i, stroke in frames do
			local frame = stroke.Parent :: Frame
			frame.Visible = t > 0
			frame.BackgroundTransparency = if i == 1 then 1 - 0.72 * fade * smooth(t / 0.2) else 1
			stroke.Color = if on then TUBES[2] else GLASS
			stroke.Transparency = if i == 1 then 1 - fade else if on then 0.72 else 1
		end
		if t > 1.8 and not sparked then
			sparked = true
			local x = scene.letters[faulty].x / math.max(scene.width, 1)
			local size = 1.7 * LETTER / math.max(scene.width, 1)
			Flipbook.arc(scene.frame, x, 0.4, size, { WHITE, TUBES[1] }, 0.14)
		end
	end
end

-- --- Le Colisée ------------------------------------------------------------------------------------------------------

local GOLD = { Color3.fromHex("fff0b8"), Color3.fromHex("f0b63a"), Color3.fromHex("a8651a") }

local function gladiator(scene: Scene): Draw
	local count = #scene.letters
	local function lands(i: number): number
		return 0.1 + i * 0.085
	end
	local landed = lands(count)
	local puffs, bars, laurels = {}, {}, {}
	for i = 1, count do
		for side = -1, 1, 2 do
			table.insert(puffs, { frame = block(scene.frame, Color3.fromHex("e2c391"), 0.5, 30), i = i, side = side })
		end
	end
	for i = 1, 2 do -- deux filets d'or, comme une frise
		local bar = block(scene.frame, GOLD[2], 0, 3)
		local ends = Instance.new("UIGradient")
		ends.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.18, 0),
			NumberSequenceKeypoint.new(0.82, 0),
			NumberSequenceKeypoint.new(1, 1),
		})
		ends.Parent = bar
		bars[i] = bar
		laurels[i] = picture(scene, XPBar.LAUREL, 4, "ffe9a0", "c98a2a", i == 1)
	end
	return function(t, out)
		local shake = 0
		local shine = ((t - landed - 0.35) % 1.6) / 0.6 * 1.4 - 0.2 -- reflet qui traverse le nom
		for i, letter in scene.letters do
			local since = t - lands(i)
			local drop = math.clamp(since / 0.15 + 1, 0, 1) ^ 3 -- elle grossit de loin et frappe à lands(i)
			if since > 0 then
				shake += math.exp(-since / 0.05) * math.sin(since * 90) * 0.07
			end
			local crumble = math.max(out - 0.3 * letter.random, 0) / 0.7
			local side = letter.random * 2 - 1
			place(
				letter,
				0.5 * side * crumble,
				-0.5 * (1 - drop) + 5.5 * crumble ^ 2,
				3.2 - 2.2 * drop,
				70 * side * crumble,
				drop * (1 - smooth((crumble - 0.55) / 0.45))
			)
			local near = if t > landed + 0.35
				then math.exp(-(((letter.x / math.max(scene.width, 1) - shine) / 0.09) ^ 2))
				else math.exp(-math.max(since, 0) / 0.09) * drop -- éclat du choc
			letter.paint.Color = sequence(GOLD, 0.85 * near)
		end
		for _, puff in puffs do
			local age = (t - lands(puff.i)) / 0.55
			local spread = 1 - (1 - math.clamp(age, 0, 1)) ^ 3
			local size = LETTER * (0.12 + 0.34 * spread)
			local x = scene.letters[puff.i].x + puff.side * LETTER * (0.15 + 0.5 * spread)
			put(
				puff.frame,
				x,
				LETTER * (0.95 - 0.12 * spread),
				size,
				size,
				0,
				if age > 0 then 0.75 * (1 - spread) else 0
			)
		end
		local open = smooth((t - landed) / 0.45) * (1 - smooth(out / 0.5))
		for i, bar in bars do
			local side = if i == 1 then -1 else 1
			put(bar, scene.width / 2, (0.5 + 0.86 * side) * LETTER, (scene.width + 1.5 * LETTER) * open, 5, 0, 1)
			local size = 1.5 * LETTER * back((t - landed) / 0.4) * (1 - smooth(out / 0.6))
			local x = scene.width / 2 + side * (scene.width / 2 + 0.85 * LETTER)
			put(laurels[i], x, 0.5 * LETTER, size, size, side * 3 * math.sin(t * 2), 1)
		end
		scene.frame.Position = UDim2.fromScale(0.5, AT + 0.1 * shake)
	end
end

-- --- L'Inferno -------------------------------------------------------------------------------------------------------

local COAL = Color3.fromHex("24110c")

local function inferno(scene: Scene): Draw
	local count = #scene.letters
	local width = math.max(scene.width, 1)
	local glow = picture(scene, XPBar.GLOW, 1, "ff8a1e", "ff3a08")
	local flames, embers = {}, {}
	for i, letter in scene.letters do
		local size = 2.3 * LETTER / width
		local colors = { Color3.fromHex("ff3d10"), Color3.fromHex("ffc23a") }
		flames[i] =
			Flipbook.play(scene.frame, "Flame", letter.x / width, 0.02, size, 3, colors, 13 + 3 * letter.random, true)
		flames[i].ImageTransparency = 1
	end
	for i = 1, many(18) do
		embers[i] = picture(
			scene,
			XPBar.EMBER,
			if i % 3 == 0 then 40 else 4, -- la plupart derrière les lettres
			"ffe27a",
			"ff5a14"
		)
	end
	return function(t, out)
		local blaze = 0
		for i, letter in scene.letters do
			local since = t - i * 0.05
			local rise = smooth(since / 0.5)
			local ash = math.clamp(out * 1.7 - 0.7 * i / count, 0, 1)
			local heat = smooth((since - 0.2) / 0.45) * (1 - smooth(ash / 0.5))
			blaze += heat / count
			place(
				letter,
				0.03 * math.sin(t * 7 + i * 1.3),
				0.95 * (1 - rise) - 0.55 * ash ^ 2 + 0.025 * math.sin(t * 5 + i),
				1 + 0.1 * math.exp(-(((since - 0.65) / 0.12) ^ 2)), -- sursaut quand elle s'enflamme
				1.6 * math.sin(t * 23 + i * 2) + 25 * ash * (letter.random - 0.5),
				math.clamp(since / 0.18, 0, 1) * (1 - ash ^ 2)
			)
			letter.label.TextColor3 = COAL:Lerp(WHITE, heat)
			letter.paint.Offset = Vector2.new(0, 0.09 * math.sin(t * 3.2 - i * 0.8)) -- la lave coule dans la lettre
			flames[i].ImageTransparency = 1 - 0.95 * heat
		end
		put(glow, width / 2, 0.45 * LETTER, width + 3 * LETTER, 3.4 * LETTER, 0, 0.45 * blaze)
		for i, ember in embers do
			local u = (t * (0.5 + 0.09 * (i % 5)) + i * 0.29) % 1
			local x = width * ((i * 0.618) % 1) + 0.35 * LETTER * math.sin(t * 3 + i * 2)
			local size = LETTER * 0.34 * (1 - 0.6 * u)
			local alpha = math.min(u * 8, (1 - u) * 2, 1)
				* math.max(blaze, smooth(out * 3))
				* (1 - smooth((out - 0.6) / 0.4))
			put(ember, x, LETTER * (1.1 - 2.4 * u), size, size, 20 * math.sin(t * 5 + i), alpha)
		end
	end
end

local function hex(...: string): { Color3 }
	local colors = {}
	for _, code in { ... } do
		table.insert(colors, Color3.fromHex(code))
	end
	return colors
end

local STYLES: { [string]: Style } = {
	Sport = {
		font = Enum.Font.LuckiestGuy,
		size = 1.15,
		upper = true,
		colors = hex("ffffff", "9df0a8"),
		edge = Color3.fromHex("0f4a24"),
		thickness = 5,
		margin = 0.5,
		build = sport,
	},
	Forest = {
		font = Enum.Font.Fondamento,
		size = 1.3,
		upper = false,
		colors = hex("fffbd0", "a9e85c"),
		edge = Color3.fromHex("1d3a14"),
		thickness = 4,
		margin = 0.8,
		build = forest,
	},
	Neon = {
		font = Enum.Font.Michroma,
		size = 0.95,
		upper = true,
		colors = hex("ffffff"),
		edge = GLASS,
		thickness = 2.5,
		margin = 0.8,
		build = neon,
	},
	Gladiator = {
		font = Enum.Font.Antique,
		size = 1.42,
		upper = true,
		colors = GOLD,
		edge = Color3.fromHex("3a1f0a"),
		thickness = 4,
		margin = 1.7,
		build = gladiator,
	},
	Inferno = {
		font = Enum.Font.Creepster,
		size = 1.4,
		upper = true,
		colors = hex("d92a06", "ff8a1e", "fff08a"),
		edge = Color3.fromHex("2a0703"),
		thickness = 5,
		margin = 0.8,
		build = inferno,
	},
}

local clear: (() -> ())? = nil

function ArenaTitle.show(theme: string, text: string, seconds: number)
	if clear then
		clear()
	end
	local style = STYLES[theme]
	local gui = Instance.new("ScreenGui")
	gui.Name = "ArenaTitle"
	gui.DisplayOrder = 30 -- au-dessus du rideau noir (Controllers/Transition), comme les annonces
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	local frame = Instance.new("Frame")
	frame.Name = "Word"
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.BackgroundTransparency = 1
	frame.Position = UDim2.fromScale(0.5, AT)
	frame.Parent = gui
	local scale = Instance.new("UIScale")
	scale.Parent = frame
	local letters, width = spell(frame, if style.upper then Cartoon.upper(text) else text, style)
	frame.Size = UDim2.fromOffset(width, LETTER)
	local draw = style.build({
		frame = frame,
		letters = letters,
		width = width,
		font = style.font,
		size = LETTER * style.size,
	})
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

	local began = os.clock()
	local connection: RBXScriptConnection
	local function remove()
		connection:Disconnect()
		gui:Destroy()
		clear = nil
	end
	connection = RunService.RenderStepped:Connect(function()
		local t = os.clock() - began
		if t >= seconds then
			remove()
			return
		end
		local screen = gui.AbsoluteSize
		scale.Scale =
			math.max(math.min(screen.Y * HEIGHT / LETTER, screen.X * WIDTH / (width + 2 * style.margin * LETTER)), 0.01)
		draw(t, math.clamp((t - seconds + OUT) / OUT, 0, 1))
	end)
	clear = remove
end

-- À appeler d'avance : une image qui arrive en retard manquerait l'entrée du nom.
function ArenaTitle.preload()
	ContentProvider:PreloadAsync(XPBar.IMAGES :: { any })
end

return ArenaTitle
