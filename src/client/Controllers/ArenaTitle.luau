--!strict
-- Nom de l'arène en grand, par-dessus le survol d'arrivée (Controllers/Transition, Controllers/Cinematic). Une composition commune (capitales espacées,
-- ombre douce derrière, le nom s'écarte lentement), puis une écriture, une matière et des mouvements par arène :
-- - Sport : lettres blanches en relief qui rebondissent comme des ballons, puis la ola sous les confettis ;
-- - Forest : lettres fines qui poussent au-dessus d'un rinceau, entre les lucioles, puis le vent les emporte ;
-- - Neon : une enseigne qui s'allume tube par tube, grésille, puis s'éteint ;
-- - Gladiator : lettres d'or qui s'abattent dans la poussière entre deux lauriers, puis s'effondrent ;
-- - Inferno : lettres de charbon qui sortent de la lave, la chaleur y monte, puis elles finissent en cendres.
--   ArenaTitle.show(theme, text, seconds) ; seconds : durée totale, sortie comprise.
-- Tout est calculé à partir du temps, sans Tween. Ornements : une planche, art/transition/noms.py ; flammes : Flipbook.
-- Pas de init/start : une boîte à outils, comme Controllers/BlackHole.

local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TextService = game:GetService("TextService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Cartoon = require(script.Parent.Cartoon)
local Flipbook = require(script.Parent.Flipbook)

local ArenaTitle = {}

-- Réglages visuels (le graphiste peut les ajuster ici). Distances en hauteurs de lettre, temps en secondes.
local SHEET = "rbxasset://textures/vfx-preview/trou1-NomsArenes1.png" -- à publier (art/transition)
local LETTER = 48 -- hauteur d'une capitale avant mise à l'échelle (px ; Roblox ne dépasse pas 100 pour le texte)
local CELL = LETTER * 3.2 -- cadre d'une lettre : elle ne doit jamais être coupée
local WIDTH = 0.82 -- largeur prise à l'écran, au plus, ornements compris
local OUT = 0.7 -- durée de la sortie
local SPREAD = 0.035 -- le nom s'écarte lentement pendant qu'il est là, comme un titre de film
local INITIAL = 1.28 -- première lettre d'un mot, pour les arènes en petites capitales
local FEW = if UserInputService.TouchEnabled then 0.5 else 1 -- part des particules gardée sur téléphone

local WHITE, BLACK = Color3.new(1, 1, 1), Color3.new()

-- Cases de la planche : x, y, largeur, hauteur.
type Sprite = { number }
local LEAF: Sprite = { 0, 0, 256, 256 }
local GLOW: Sprite = { 256, 0, 256, 256 }
local DUST: Sprite = { 512, 0, 256, 256 }
local FLARE: Sprite = { 768, 0, 256, 256 }
local LAUREL: Sprite = { 0, 256, 256, 256 }
local EMBER: Sprite = { 256, 256, 256, 256 }
local SCROLL: Sprite = { 0, 512, 1024, 256 }
local SHADE: Sprite = { 512, 256, 256, 256 }
local RULE: Sprite = { 0, 768, 1024, 64 }
local PITCH: Sprite = { 0, 832, 1024, 64 }

type Letter = {
	cell: Frame,
	scale: UIScale,
	main: TextLabel,
	paint: UIGradient,
	back: { TextLabel }, -- contour et épaisseur, derrière la lettre
	strokes: { UIStroke },
	size: number, -- 1, ou INITIAL
	x: number, -- centre, en px depuis la gauche du nom
	word: number,
	random: number, -- 0 à 1, propre à la lettre
}
type Scene = { frame: Frame, letters: { Letter }, width: number, style: Style, spread: number }
type Draw = (t: number, out: number) -> () -- t : depuis le début ; out : avancée de la sortie (0 à 1)
type Style = {
	font: Font,
	cap: number, -- hauteur d'une capitale et place de la ligne de base sous le milieu, en part de TextSize
	base: number,
	tracking: number, -- espace ajouté entre les lettres
	initials: boolean,
	colors: { Color3 }, -- de haut en bas
	side: Color3, -- épaisseur de la lettre
	depth: number, -- px ; 0 : lettre plate
	edge: Color3, -- contour
	thickness: number,
	at: number, -- place à l'écran, de haut en bas (0 à 1)
	height: number, -- hauteur d'une capitale, en part de l'écran
	margin: number, -- place gardée de chaque côté pour les ornements
	shade: number, -- force de l'ombre derrière le nom
	build: (Scene) -> Draw,
}

local function smooth(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

-- Départ vif, arrivée douce.
local function ease(x: number): number
	return 1 - (1 - math.clamp(x, 0, 1)) ^ 3
end

local function many(count: number): number
	return math.ceil(count * FEW)
end

local function hex(...: string): { Color3 }
	local colors = {}
	for _, code in { ... } do
		table.insert(colors, Color3.fromHex(code))
	end
	return colors
end

-- Couleurs réparties sur la hauteur de la capitale : elle n'occupe qu'une partie du cadre de la lettre.
local function shades(style: Style, colors: { Color3 }): ColorSequence
	local bottom = 0.5 + style.base * LETTER / style.cap / CELL
	local top = bottom - LETTER / CELL
	local points = { ColorSequenceKeypoint.new(0, colors[1]) }
	for i, color in colors do
		table.insert(points, ColorSequenceKeypoint.new(math.lerp(top, bottom, (i - 1) / (#colors - 1)), color))
	end
	table.insert(points, ColorSequenceKeypoint.new(1, colors[#colors]))
	return ColorSequence.new(points)
end

local function lit(style: Style, light: number): ColorSequence
	local colors = {}
	for i, color in style.colors do
		colors[i] = color:Lerp(WHITE, light)
	end
	return shades(style, colors)
end

local function glyph(cell: Frame, text: string, style: Style, y: number, z: number, color: Color3): TextLabel
	local size = LETTER / style.cap
	local label = Instance.new("TextLabel")
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.AutoLocalize = false -- sinon Roblox traduirait chaque lettre comme un mot
	label.BackgroundTransparency = 1
	label.FontFace = style.font
	-- Le milieu du cadre est le milieu de la capitale, pas celui de la ligne de texte.
	label.Position = UDim2.new(0.5, 0, 0.5, LETTER / 2 - style.base * size + y)
	label.Size = UDim2.fromScale(1, 1)
	label.Text = text
	label.TextColor3 = color
	label.TextSize = size
	label.ZIndex = z
	label.Parent = cell
	return label
end

local function outline(label: TextLabel, color: Color3, thickness: number): UIStroke
	local stroke = Instance.new("UIStroke")
	stroke.Color = color
	stroke.LineJoinMode = Enum.LineJoinMode.Round
	stroke.Thickness = thickness
	stroke.Parent = label
	return stroke
end

local function measure(style: Style, text: string): number
	local params = Instance.new("GetTextBoundsParams")
	params.Font = style.font
	params.Size = LETTER / style.cap
	params.Text = text
	params.Width = 1e5
	return TextService:GetTextBoundsAsync(params).X
end

local function spell(frame: Frame, text: string, style: Style): ({ Letter }, number)
	local letters: { Letter } = {}
	local word, x = 1, 0
	local first = true -- première lettre du mot
	local function add(piece: string)
		if piece == " " then
			word += 1
			first = true
			x += measure(style, "n n") - measure(style, "nn")
			return
		end
		local apostrophe = piece == "'" or piece == "’" -- L'Inferno : serrée contre ses voisines, et deux initiales
		if apostrophe then
			x -= style.tracking * LETTER
		end
		local size = if style.initials and first then INITIAL else 1
		first = apostrophe
		local wide = measure(style, piece) * size
		local cell = Instance.new("Frame")
		cell.Name = "Letter"
		cell.AnchorPoint = Vector2.new(0.5, 0.5)
		cell.BackgroundTransparency = 1
		cell.Size = UDim2.fromOffset(math.max(CELL, wide / size + LETTER), CELL)
		cell.Visible = false
		cell.ZIndex = 10
		local scale = Instance.new("UIScale")
		scale.Parent = cell
		local back, strokes = {}, {}
		local contours: { number } = if style.depth > 0 then { style.depth, 0 } else { 0 }
		for _, y in contours do
			local label = glyph(cell, piece, style, y, 1, style.edge)
			table.insert(back, label)
			table.insert(strokes, outline(label, style.edge, style.thickness))
		end
		for y = style.depth, 1.5, -1.5 do -- l'épaisseur : la même lettre, empilée vers le bas
			table.insert(back, glyph(cell, piece, style, y, 2, style.side))
		end
		if style.depth > 0 then -- arête claire en haut : la lettre est posée un rien plus bas
			table.insert(back, glyph(cell, piece, style, 0, 3, style.colors[1]:Lerp(WHITE, 0.7)))
		end
		local main = glyph(cell, piece, style, if style.depth > 0 then 1.2 else 0, 4, WHITE)
		local paint = Instance.new("UIGradient")
		paint.Rotation = 90
		paint.Color = lit(style, 0)
		paint.Parent = main
		cell.Parent = frame
		table.insert(letters, {
			cell = cell,
			scale = scale,
			main = main,
			paint = paint,
			back = back,
			strokes = strokes,
			size = size,
			x = x + wide / 2,
			word = word,
			random = math.random(),
		})
		x += wide + (if first then 0 else style.tracking * LETTER)
	end
	if string.find(text, "[\214-\225]") then -- arabe, hébreu, hindi, thaï… : les lettres se lient, on ne les sépare pas
		add(text)
	else
		for from, to in utf8.graphemes(text) do
			add(text:sub(from, to))
		end
	end
	return letters, math.max(x - style.tracking * LETTER, 1)
end

-- x, y : écart avec sa place, en hauteurs de lettre. Les lettres sont posées sur la même ligne, initiales comprises.
local function place(scene: Scene, letter: Letter, x: number, y: number, scale: number, rotation: number, alpha: number)
	letter.cell.Visible = alpha > 0.01 and scale > 0.01
	letter.cell.Position = UDim2.fromOffset(
		letter.x + (letter.x - scene.width / 2) * scene.spread + x * LETTER,
		(0.5 + y - (letter.size - 1) / 2) * LETTER
	)
	letter.cell.Rotation = rotation
	letter.scale.Scale = math.max(scale * letter.size, 0.01)
	letter.main.TextTransparency = 1 - alpha
	for _, label in letter.back do
		label.TextTransparency = 1 - alpha ^ 3 -- s'efface avant la lettre : on ne la voit pas à travers
	end
	for _, stroke in letter.strokes do
		stroke.Transparency = 1 - alpha ^ 3
	end
end

local function picture(scene: Scene, sprite: Sprite, z: number, color: Color3, flip: boolean?): ImageLabel
	local image = Instance.new("ImageLabel")
	image.AnchorPoint = Vector2.new(0.5, 0.5)
	image.BackgroundTransparency = 1
	image.Image = SHEET
	image.ImageColor3 = color
	image.ImageRectOffset = Vector2.new(if flip then sprite[1] + sprite[3] else sprite[1], sprite[2])
	image.ImageRectSize = Vector2.new(if flip then -sprite[3] else sprite[3], sprite[4])
	image.Visible = false
	image.ZIndex = z
	image.Parent = scene.frame
	return image
end

-- Place un dessin ou un cadre, en px du nom.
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

-- Dessin qui se dévoile du centre vers les bords (open : 0 à 1).
local function reveal(image: ImageLabel): (open: number) -> ()
	local mask = Instance.new("UIGradient")
	mask.Parent = image
	return function(open)
		local half = math.clamp(open, 0, 1) * 0.5
		if half >= 0.499 then
			mask.Transparency = NumberSequence.new(0)
			return
		end
		mask.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(math.max(0.5 - half - 0.05, 0.001), 1),
			NumberSequenceKeypoint.new(0.5 - half * 0.95, 0),
			NumberSequenceKeypoint.new(0.5 + half * 0.95, 0),
			NumberSequenceKeypoint.new(math.min(0.5 + half + 0.05, 0.999), 1),
			NumberSequenceKeypoint.new(1, 1),
		})
	end
end

local function block(scene: Scene, color: Color3, z: number): Frame
	local frame = Instance.new("Frame")
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.BackgroundColor3 = color
	frame.BorderSizePixel = 0
	frame.Visible = false
	frame.ZIndex = z
	frame.Parent = scene.frame
	return frame
end

-- --- Le Stade --------------------------------------------------------------------------------------------------------

local MINT, GOLDEN = Color3.fromHex("5ff09a"), Color3.fromHex("ffd84a")
local CONFETTI = { WHITE, MINT, GOLDEN }

local function sport(scene: Scene): Draw
	local count, width = #scene.letters, scene.width
	local landed = count * 0.05 + 0.4
	local line = picture(scene, PITCH, 5, WHITE)
	local open = reveal(line)
	local lamps = {}
	for i = 1, 2 do -- flash des projecteurs quand le nom touche le sol
		lamps[i] = picture(scene, FLARE, 6, Color3.fromHex("f4fff8"))
	end
	local confetti = {}
	for i = 1, many(30) do
		local side = if i % 2 == 0 then 1 else -1
		table.insert(confetti, {
			frame = block(scene, CONFETTI[i % #CONFETTI + 1], 20),
			side = side,
			speed = Vector2.new(-side * (0.3 + 5 * math.random()), -(4.5 + 4 * math.random())),
			tilt = math.random() * 180,
			flip = 5 + 6 * math.random(),
		})
	end
	return function(t, out)
		local wave = ((t - landed - 0.1) % 1.7) / 1.1 * (count + 6) - 3
		for i, letter in scene.letters do
			local since = (t - i * 0.05) / 0.7
			local fall =
				TweenService:GetValue(math.clamp(since, 0, 1), Enum.EasingStyle.Bounce, Enum.EasingDirection.Out)
			local near = if t > landed + 0.1 then math.exp(-((i - wave) / 1.5) ^ 2) else 0
			local away = math.clamp(out * 1.5 - 0.5 * i / count, 0, 1) -- tirées vers le ciel, une par une
			place(
				scene,
				letter,
				0,
				-1.9 * (1 - fall) - 0.24 * near - 2.2 * away ^ 2.5,
				1,
				0,
				smooth(since / 0.2) * (1 - smooth(away * 1.15))
			)
			letter.main.TextColor3 = WHITE:Lerp(GOLDEN, 0.75 * near)
		end
		open(ease((t - landed + 0.2) / 0.5) * (1 - smooth(out * 1.6)))
		put(line, width / 2, 1.62 * LETTER, width + 2 * LETTER, (width + 2 * LETTER) / 16, 0, 0.95)
		for i, lamp in lamps do
			local side = if i == 1 then -1 else 1
			local since = t - landed + 0.05
			local size = LETTER * 7 * ease(since / 0.12)
			local x = width / 2 + side * (width / 2 + 0.2 * LETTER)
			put(lamp, x, -0.35 * LETTER, size, size, 0, if since > 0 then math.exp(-since / 0.3) else 0)
		end
		local age = t - landed + 0.1
		for _, bit in confetti do
			local drag = (1 - math.exp(-1.5 * age)) / 1.5 -- lancés fort, ils retombent doucement
			local x = width / 2 + bit.side * (width / 2 + 0.6 * LETTER) + bit.speed.X * drag * LETTER
			local y = 1.4 * LETTER + (bit.speed.Y * drag + 1.35 * math.max(age, 0) ^ 1.5) * LETTER
			local turn = math.abs(math.cos(age * bit.flip))
			local alpha = if age > 0 then 1 - smooth((age - 1.6) / 0.8) else 0
			put(bit.frame, x, y, 8, 1.2 + 3.6 * turn, bit.tilt + age * 70, alpha)
		end
	end
end

-- --- La Forêt enchantée ----------------------------------------------------------------------------------------------

local function forest(scene: Scene): Draw
	local width = scene.width
	local long = width + 2.6 * LETTER
	local vine = picture(scene, SCROLL, 5, Color3.fromHex("a9d468"))
	local grow = reveal(vine)
	local flies, falling, gusts = {}, {}, {}
	for i = 1, many(14) do
		flies[i] = picture(scene, GLOW, 20, Color3.fromHex("f3ffa8"))
	end
	for i = 1, many(5) do
		falling[i] = picture(scene, LEAF, 4, Color3.fromHex(if i % 2 == 0 then "d9e98c" else "8cc455"))
	end
	for i = 1, many(12) do
		gusts[i] = picture(scene, LEAF, 21, Color3.fromHex(if i % 3 == 0 then "e6e08a" else "9ccf5e"))
	end
	return function(t, out)
		for i, letter in scene.letters do
			local far = math.abs(letter.x / width - 0.5) * 2 -- elles poussent avec le rinceau, du centre vers les bords
			local s = ease((t - 0.15 - far * 0.55) / 0.75)
			local gone = math.clamp(out * 1.6 - 0.6 * i / #scene.letters, 0, 1) ^ 1.8
			place(scene, letter, 1.8 * gone, 0.45 * (1 - s) - 0.5 * gone, 0.8 + 0.2 * s, 16 * gone, s * (1 - gone))
		end
		grow(ease(t / 1.15) * 1.02)
		put(vine, width / 2 + 0.5 * LETTER * out ^ 2, 1.75 * LETTER, long, long / 4, 0, 1 - smooth(out * 1.3))
		for i, fly in flies do
			local x = width * (0.5 + 0.56 * math.sin(t * (0.22 + 0.03 * (i % 5)) + i * 2.4))
			local y = LETTER * (0.5 + 1.2 * math.sin(t * (0.4 + 0.05 * (i % 4)) + i * 1.7))
			local blink = (0.5 + 0.5 * math.sin(t * 2 + i * 2)) ^ 2
			local size = LETTER * (0.42 + 0.26 * blink)
			put(fly, x, y, size, size, 0, blink * smooth(t - 0.2) * (1 - smooth(out * 1.4)))
		end
		for i, leaf in falling do
			local u = (t * (0.17 + 0.02 * (i % 3)) + i * 0.37) % 1
			local x = width * ((i * 0.618) % 1) + LETTER * 0.35 * math.sin(t * 1.6 + i)
			local alpha = math.min(u * 5, (1 - u) * 4, 1) * smooth(t / 0.5) * (1 - smooth(out * 3))
			local size = LETTER * 0.34
			put(leaf, x, LETTER * (-1.2 + 3.6 * u), size, size, 115 + 40 * math.sin(t * 1.7 + i * 1.9), alpha)
		end
		for i, leaf in gusts do -- le coup de vent traverse le nom et l'emporte
			local u = math.clamp(out * 1.5 - 0.5 * ((i * 0.618) % 1), 0, 1)
			local x = math.lerp(-1.5 * LETTER, width + 3 * LETTER, u)
			local y = LETTER * ((i * 0.37) % 1 * 2 - 0.4 - 0.5 * math.sin(u * 3 + i))
			local size = LETTER * (0.3 + 0.16 * ((i * 0.53) % 1))
			put(leaf, x, y, size, size, 70 + 150 * u + 30 * i, math.sin(math.pi * u))
		end
	end
end

-- --- Néon City -------------------------------------------------------------------------------------------------------

local TUBES = { Color3.fromHex("22e6ff"), Color3.fromHex("ff4fe4") } -- une couleur par mot
local PANEL = Color3.fromHex("0a0a1c") -- fond sombre : la lumière se perdrait sur un ciel clair
local UNLIT = Color3.fromHex("343a55") -- tube éteint

local function neon(scene: Scene): Draw
	local count, width = #scene.letters, scene.width
	local words: { { glow: ImageLabel, left: number, right: number, count: number } } = {}
	local halos: { { UIStroke } } = {}
	for i, letter in scene.letters do
		local color = TUBES[(letter.word - 1) % #TUBES + 1]
		-- La lumière autour du tube : le contour de la lettre, en deux épaisseurs de plus en plus pâles.
		halos[i] = { outline(letter.main, color, 1.6) }
		for _, thickness in { 3.4, 5.6, 8.4 } do
			local label = glyph(letter.cell, letter.main.Text, scene.style, 0, 1, color)
			label.TextTransparency = 1
			table.insert(halos[i], outline(label, color, thickness))
		end
		local word = words[letter.word]
		if not word then
			word = { glow = picture(scene, SHADE, 5, color), left = letter.x, right = letter.x, count = 0 }
			words[letter.word] = word
		end
		word.right = letter.x
		word.count += 1
	end
	local panel = block(scene, PANEL, 2)
	Cartoon.corner(panel, UDim.new(0, 0.42 * LETTER))
	local inner = block(scene, PANEL, 3)
	Cartoon.corner(inner, UDim.new(0, 0.3 * LETTER))
	local frames = {
		{ stroke = Cartoon.outline(panel, 2.5, TUBES[2]), alpha = 1 },
		{ stroke = Cartoon.outline(inner, 1, TUBES[1]), alpha = 0.7 },
	}
	local aura = block(scene, PANEL, 1) -- lueur du cadre
	Cartoon.corner(aura, UDim.new(0, 0.42 * LETTER))
	local shine = { Cartoon.outline(aura, 6, TUBES[2]) }
	local spark = picture(scene, FLARE, 22, WHITE)
	local faulty = math.random(count) -- un tube fatigué
	-- Un tube grésille un peu avant de rester allumé.
	local function steady(age: number): boolean
		return age > 0 and (age > 0.26 or age % 0.11 < 0.05)
	end
	return function(t, out)
		local fade = 1 - smooth((out - 0.6) / 0.4)
		local shown = smooth(t / 0.25) * fade
		local slip = if (t > 1.5 and t < 1.56) or (t > 2.6 and t < 2.66) then 0.05 else 0 -- parasite d'une image
		local burning = {}
		for i, letter in scene.letters do
			local on = steady(t - 0.35 - 0.5 * letter.random)
				and (out == 0 or not steady(out * OUT - 0.2 * letter.random))
			if i == faulty and t > 2 and t < 2.35 then
				on = steady((t - 2) % 0.19)
			end
			if on then
				burning[letter.word] = (burning[letter.word] or 0) + 1
			end
			local color = TUBES[(letter.word - 1) % #TUBES + 1]
			place(scene, letter, if i % 2 == 0 then slip else -slip, 0, 1, 0, shown)
			letter.main.TextColor3 = if on then color:Lerp(WHITE, 0.86) else UNLIT
			for n, stroke in halos[i] do
				local alpha = if n == 1 then 1 else 0.4 / n
				stroke.Transparency = if on then 1 - alpha * shown else 1
			end
		end
		for i, word in words do
			local part = (burning[i] or 0) / word.count
			local w = word.right - word.left + 2.2 * LETTER
			local hum = 0.36 + 0.03 * math.sin(t * 40)
			put(word.glow, (word.left + word.right) / 2, 0.5 * LETTER, w, 2.2 * LETTER, 0, hum * part * shown)
		end
		local on = steady(t - 0.15) and not (out > 0 and steady(out * OUT - 0.25))
		local w, h = width + 1.7 * LETTER, 2.25 * LETTER
		put(panel, width / 2, 0.5 * LETTER, w, h, 0, 0.72 * shown)
		put(inner, width / 2, 0.5 * LETTER, w - 0.24 * LETTER, h - 0.24 * LETTER, 0, 0.02)
		put(aura, width / 2, 0.5 * LETTER, w, h, 0, 0.02)
		for i, one in frames do
			one.stroke.Color = if on then TUBES[3 - i] else UNLIT
			one.stroke.Transparency = 1 - one.alpha * shown
		end
		for _, stroke in shine do
			stroke.Transparency = if on then 1 - 0.22 * shown else 1
		end
		local age = t - 2
		local size = LETTER * 2.4 * math.exp(-age / 0.2)
		put(spark, scene.letters[faulty].x, 0.1 * LETTER, size, size, 25, if age > 0 and age < 0.35 then 1 else 0)
	end
end

-- --- Le Colisée ------------------------------------------------------------------------------------------------------

local function gladiator(scene: Scene): Draw
	local count, width = #scene.letters, scene.width
	local function lands(i: number): number
		return 0.12 + i * 0.075
	end
	local landed = lands(count)
	local gold = Color3.fromHex("f3cd72")
	local puffs, rules, laurels = {}, {}, {}
	for i = 1, count do
		puffs[i] = picture(scene, DUST, 20, Color3.fromHex("e9d3ab"))
	end
	for i = 1, 2 do
		local image = picture(scene, RULE, 5, gold)
		rules[i] = { image = image, open = reveal(image) }
		laurels[i] = picture(scene, LAUREL, 5, gold, i == 1)
	end
	return function(t, out)
		local shake = 0
		local shine = ((t - landed - 0.4) % 2) / 0.9 * 1.5 - 0.25 -- reflet qui traverse le nom
		for i, letter in scene.letters do
			local since = t - lands(i)
			local drop = math.clamp(since / 0.14 + 1, 0, 1) ^ 3 -- elle tombe de haut et frappe à lands(i)
			if since > 0 then
				shake += math.exp(-since / 0.045) * math.sin(since * 80) * 0.035
			end
			local crumble = math.max(out - 0.35 * letter.random, 0) / 0.65
			local side = letter.random * 2 - 1
			place(
				scene,
				letter,
				0.12 * side * crumble,
				-0.35 * (1 - drop) + 2.6 * crumble ^ 2.2,
				2.1 - 1.1 * drop,
				16 * side * crumble,
				drop * (1 - smooth((crumble - 0.35) / 0.5))
			)
			local near = if t > landed + 0.4
				then 0.8 * math.exp(-(((letter.x / width - shine) / 0.07) ^ 2))
				else 0.9 * math.exp(-math.max(since, 0) / 0.1) * drop -- éclat du choc
			letter.paint.Color = lit(scene.style, near)
		end
		for i, puff in puffs do
			-- Une bouffée quand la lettre frappe, une autre quand le nom s'effondre.
			local age = if out > 0 then out * OUT - 0.12 else t - lands(i)
			local open = ease(age / 0.9)
			local w = LETTER * (0.7 + 1.3 * open)
			local x = scene.letters[i].x + (if i % 2 == 0 then 1 else -1) * 0.35 * LETTER * open
			local y = LETTER * (1.05 - 0.22 * open)
			put(puff, x, y, w, 0.62 * w, 0, if age > 0 then 0.55 * (1 - smooth(age / 0.85)) else 0)
		end
		local open = ease((t - landed + 0.1) / 0.6) * (1 - smooth(out * 1.7))
		for i, rule in rules do
			local side = if i == 1 then -1 else 1
			rule.open(open)
			local w = width + 1.2 * LETTER
			put(rule.image, width / 2, (0.5 + 1.12 * side) * LETTER, w, w / 16, 0, 1)
			local size = 2.1 * LETTER
			local x = width / 2 + side * (width / 2 + 1.25 * LETTER)
			put(laurels[i], x, 0.42 * LETTER, size, size, side * 14 * (1 - open), smooth(open * 1.2))
		end
		scene.frame.Position = UDim2.fromScale(0.5, scene.style.at + 0.1 * shake)
	end
end

-- --- L'Inferno -------------------------------------------------------------------------------------------------------

local COAL, ASH = Color3.fromHex("1d1110"), Color3.fromHex("5b514d")

local function inferno(scene: Scene): Draw
	local count, width = #scene.letters, scene.width
	local glow = picture(scene, GLOW, 2, Color3.fromHex("ff5a14"))
	local lava = picture(scene, GLOW, 21, Color3.fromHex("ffb54a"))
	local flames, embers = {}, {}
	local fires = math.ceil(width / (1.5 * LETTER))
	for i = 1, fires do -- un seul brasier derrière le nom, pas une flamme par lettre
		local colors = { Color3.fromHex("e02c0a"), Color3.fromHex("ff9a26") }
		local x = (i - 0.5) / fires
		flames[i] = Flipbook.play(scene.frame, "Flame", x, -0.3, 3.3 * LETTER / width, 4, colors, 12 + i % 3 * 2, true)
		flames[i].ImageTransparency = 1
	end
	for i = 1, many(22) do
		embers[i] = picture(scene, EMBER, if i % 4 == 0 then 22 else 4, Color3.fromHex("ffb347"))
	end
	return function(t, out)
		local blaze = 0
		for i, letter in scene.letters do
			local since = t - 0.1 - i * 0.045
			local rise = ease(since / 0.7)
			local ash = math.clamp(out * 1.5 - 0.5 * i / count, 0, 1)
			local heat = smooth((since - 0.25) / 0.7) * (1 - smooth(ash / 0.45))
			blaze += heat / count
			place(
				scene,
				letter,
				0.08 * (letter.random - 0.5) * ash,
				0.95 * (1 - rise) - 0.5 * ash ^ 2,
				1,
				14 * ash ^ 2 * (letter.random - 0.5),
				smooth(since / 0.3) * (1 - smooth((ash - 0.35) / 0.65))
			)
			-- La chaleur monte du pied de la lettre et y coule sans arrêt.
			local cold = COAL:Lerp(ASH, smooth(ash / 0.5))
			local colors = {}
			for n, color in scene.style.colors do
				local height = 1 - (n - 1) / (#scene.style.colors - 1)
				local flow = 0.1 * math.sin(t * 3 + i * 0.9 + height * 4)
				colors[n] = cold:Lerp(color:Lerp(WHITE, math.max(flow, 0)), smooth((heat * 1.7 - height) / 0.7))
			end
			letter.paint.Color = shades(scene.style, colors)
		end
		for i, flame in flames do -- elles prennent de gauche à droite, avec les lettres
			flame.ImageTransparency = 1 - 0.62 * smooth((blaze - 0.3 * i / #flames) / 0.7)
		end
		put(glow, width / 2, 0.4 * LETTER, width + 5 * LETTER, 4.6 * LETTER, 0, 0.5 * blaze)
		-- Ligne de lave d'où sort le nom.
		local surface = smooth(t / 0.2) * (1 - 0.75 * smooth((t - 0.7) / 0.6)) * (1 - smooth(out * 2))
		put(lava, width / 2, 1.16 * LETTER, width + 3 * LETTER, 0.5 * LETTER, 0, surface)
		for i, ember in embers do
			local u = (t * (0.38 + 0.07 * (i % 5)) + i * 0.29) % 1
			local drift = math.sin(t * 2 + i * 2)
			local size = LETTER * (0.3 + 0.24 * ((i * 0.53) % 1)) * (1 - 0.5 * u)
			local alpha = math.min(u * 8, (1 - u) * 1.8, 1)
				* math.max(blaze, smooth(out * 3))
				* (1 - smooth((out - 0.6) / 0.4))
			local x = width * ((i * 0.618) % 1) + 0.3 * LETTER * drift
			put(ember, x, LETTER * (1.2 - 2.9 * u), size, size, 9 * math.cos(t * 2 + i * 2), alpha)
		end
	end
end

local function font(name: string, weight: Enum.FontWeight?): Font
	return Font.new(`rbxasset://fonts/families/{name}.json`, weight or Enum.FontWeight.Regular)
end

-- Nom sous le personnage que montre la caméra (Controllers/Cinematic) : au tiers haut, il lui cacherait le visage.
local LOW = 0.72

local STYLES: { [string]: Style } = {
	Sport = {
		font = font("Oswald", Enum.FontWeight.Bold),
		cap = 0.547,
		base = 0.305,
		tracking = 0.1,
		initials = false,
		colors = hex("ffffff", "ffffff", "cfe9dc"),
		side = Color3.fromHex("17804a"),
		depth = 4.5,
		edge = Color3.fromHex("062417"),
		thickness = 2.4,
		at = 0.3,
		height = 0.12,
		margin = 1.6,
		shade = 0.5,
		build = sport,
	},
	Forest = {
		font = font("AccanthisADFStd"),
		cap = 0.599,
		base = 0.286,
		tracking = 0.13,
		initials = true,
		colors = hex("fffef2", "f1fbc6", "b7e07c"),
		side = Color3.fromHex("5f8f3a"),
		depth = 0,
		edge = Color3.fromHex("0d2a17"),
		thickness = 2.2,
		at = LOW,
		height = 0.1,
		margin = 1.6,
		shade = 0.62,
		build = forest,
	},
	Neon = {
		font = font("Michroma"),
		cap = 0.527,
		base = 0.313,
		tracking = 0.24,
		initials = false,
		colors = hex("ffffff", "ffffff"),
		side = PANEL,
		depth = 0,
		edge = PANEL,
		thickness = 1,
		at = LOW,
		height = 0.088,
		margin = 1.4,
		shade = 0.3,
		build = neon,
	},
	Gladiator = {
		font = font("Balthazar"),
		cap = 0.594,
		base = 0.282,
		tracking = 0.14,
		initials = true,
		colors = hex("fff4cc", "f6cf70", "b9781f", "ffe08a", "d39a3a"), -- or poli : clair, sombre au milieu, reflet
		side = Color3.fromHex("6e3f10"),
		depth = 4.5,
		edge = Color3.fromHex("261203"),
		thickness = 2.2,
		at = LOW,
		height = 0.108,
		margin = 2.6,
		shade = 0.6,
		build = gladiator,
	},
	Inferno = {
		font = font("Merriweather"),
		cap = 0.591,
		base = 0.283,
		tracking = 0.14,
		initials = true,
		colors = hex("d0280c", "f55d14", "ffb03c", "fff4c4"),
		side = Color3.fromHex("4a0d05"),
		depth = 4.5,
		edge = Color3.fromHex("120302"),
		thickness = 2.2,
		at = LOW,
		height = 0.112,
		margin = 1.6,
		shade = 0.6,
		build = inferno,
	},
}

local clear: (() -> ())? = nil
local latest = 0

function ArenaTitle.hide()
	latest += 1 -- un nom encore en préparation n'apparaîtra pas
	if clear then
		clear()
	end
end

function ArenaTitle.show(theme: string, text: string, seconds: number)
	ArenaTitle.hide()
	local mine = latest
	local ends = os.clock() + seconds
	local style = STYLES[theme]
	if not style then
		return -- arène sans écriture à elle
	end
	local frame = Instance.new("Frame")
	frame.Name = "Word"
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.BackgroundTransparency = 1
	frame.Position = UDim2.fromScale(0.5, style.at)
	local scale = Instance.new("UIScale")
	scale.Parent = frame
	local letters, width = spell(frame, Cartoon.upper(text), style) -- peut attendre que la police soit chargée
	if mine ~= latest then
		frame:Destroy()
		return
	end
	frame.Size = UDim2.fromOffset(width, LETTER)
	local scene: Scene = { frame = frame, letters = letters, width = width, style = style, spread = 0 }
	-- Ombre douce : le nom reste lisible sur un ciel clair comme sur des gradins colorés.
	local shade = picture(scene, SHADE, 1, BLACK)
	local draw = style.build(scene)
	local gui = Instance.new("ScreenGui")
	gui.Name = "ArenaTitle"
	gui.DisplayOrder = 30 -- au-dessus du rideau noir (Controllers/Transition), comme les annonces
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	frame.Parent = gui
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

	local began = os.clock()
	seconds = ends - began -- l'attente de la police est prise sur la durée : la sortie se joue toujours en entier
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
		local out = math.clamp((t - seconds + OUT) / OUT, 0, 1)
		local screen = gui.AbsoluteSize
		scale.Scale = math.max(
			math.min(screen.Y * style.height / LETTER, screen.X * WIDTH / (width + 2 * style.margin * LETTER)),
			0.01
		)
		scene.spread = SPREAD * t / seconds
		local dark = style.shade * smooth(t / 0.6) * (1 - smooth(out))
		put(shade, width / 2, 0.5 * LETTER, width + 6 * LETTER, 5 * LETTER, 0, dark)
		draw(t, out)
	end)
	clear = remove
end

-- À appeler d'avance : une image ou une police qui arrive en retard manquerait l'entrée du nom.
function ArenaTitle.preload()
	for _, style in STYLES do
		task.spawn(measure, style, "A")
	end
	ContentProvider:PreloadAsync({ SHEET })
end

return ArenaTitle
