--!strict
-- Arène libre (#224) : les 60 haltères, du bois à l'aura suprême (paliers de Util/Reps, noms dans Texts.Training.Gear),
-- en attendant les modèles de Chêne (ReplicatedStorage.Assets.Training, voir Controllers/ExerciseFx).
-- Toujours de la fonte : des disques empilés sur une barre, de plus en plus larges et nombreux. Par-dessus, des effets
-- faits des textures du groupe (combos, portails, auras) : flammes, brume, éclairs, vortex, supernova, trou noir.
-- - ExerciseGear.build(palier) : Model dont le PrimaryPart est « Grip », et la fonction qui l'anime à chaque image.
-- - ExerciseGear.colors(palier) : ses couleurs (clair, foncé). ExerciseGear.sprite : une image dans un cadre.
-- Ajouter un haltère : une ligne ici, un nom dans Texts, un palier dans Config.

local Cartoon = require(script.Parent.Cartoon)

local ExerciseGear = {}

type Step = (dt: number) -> ()
type Look = { pair: Cartoon.Pair, shape: string, material: Enum.Material, fx: { [string]: boolean } }
-- columns : images par ligne d'une planche animée ; 0 : image entière ou case fixe (at).
export type Sheet = { image: string, cell: Vector2, columns: number, at: Vector2? }

local SPARK = "rbxasset://textures/particles/sparkles_main.dds"
local FLAME = "rbxassetid://93882541118871" -- 4 × 4 images, une flamme jouée une fois
local HAZE = "rbxassetid://126175883842189"
-- Planches du groupe : art/portails et art/combos.
local function portal(x: number, y: number): Sheet
	local size = Vector2.new(512, 512)
	return { image = "rbxassetid://75490574423385", cell = size, columns = 0, at = size * Vector2.new(x, y) }
end
-- À PUBLIER : aperçus de art/haltere, visibles dans Studio sur ce PC seulement.
ExerciseGear.PAINT = "rbxasset://textures/vfx-preview/f_Peinture.png" -- 4 × 4 images, une gerbe de peinture
ExerciseGear.CLOUD = "rbxasset://textures/vfx-preview/c_Nuage.png" -- 4 × 4 images, un nuage de poussière
ExerciseGear.SWEAT = "rbxasset://textures/vfx-preview/b_Goutte.png"
local function icon(x: number, y: number): Sheet
	local size = Vector2.new(512, 512)
	return {
		image = "rbxasset://textures/vfx-preview/e_Icones.png",
		cell = size,
		columns = 0,
		at = size * Vector2.new(x, y),
	}
end
ExerciseGear.BOLT = icon(0, 0)
ExerciseGear.PLATE =
	{ image = "rbxasset://textures/vfx-preview/e_Disque.png", cell = Vector2.zero, columns = 0 } :: Sheet
ExerciseGear.BIGSTAR = icon(1, 0)
ExerciseGear.WEIGHT = icon(0, 1)
ExerciseGear.BURST = icon(1, 1)
ExerciseGear.VORTEX = portal(0, 0)
ExerciseGear.SPIRAL = portal(1, 0)
ExerciseGear.RING = portal(0, 1)
ExerciseGear.RAYS = portal(1, 1)
ExerciseGear.GLOW = {
	image = "rbxasset://textures/particles/explosion01_implosion_main.dds",
	cell = Vector2.zero,
	columns = 0,
} :: Sheet
ExerciseGear.STAR = { image = SPARK, cell = Vector2.zero, columns = 0 } :: Sheet
local WIDE = Vector2.new(512, 146)
local NOVA: Sheet = { image = "rbxassetid://71156054185732", cell = WIDE, columns = 2 }
local INFINITY: Sheet = { image = "rbxassetid://70569835190872", cell = WIDE, columns = 2 }
local VOID: Sheet = { image = "rbxassetid://90786448047712", cell = WIDE, columns = 2 }
local STORM: Sheet = { image = "rbxassetid://110563949630684", cell = Vector2.new(512, 128), columns = 2 }
local FRAMES, FPS = 14, 14 -- images d'une boucle (NOVA, INFINITY, VOID), et par seconde
local STRIKES = 8 -- éclairs différents de STORM
local BEHIND = 4 -- studs : ce qui déborde du poids passe derrière la tête du joueur
local HOLE = 0.137 -- diamètre du trou noir dessiné, en part de la largeur de VOID

local M = Enum.Material
local WHITE, BLACK = Color3.new(1, 1, 1), Color3.new(0, 0, 0)
local START = 2.75 -- studs du centre au premier disque : au-delà des mains
local SMALLEST, BIGGEST = 2.2, 6 -- diamètre du plus grand disque, du premier au dernier haltère (6,8 : touche le sol)
local THICK = 0.36 -- épaisseur d'un disque
local LOOKS: { Look } = {}

-- shape : « stack » (grands disques puis petits), « drum » (tous égaux), « globe » (bombé), « cage » (un astre serré
-- entre deux disques), « barrel », « keg », « bulb » (ventru, droit, rond : le nouveau style massif, dix premiers haltères). fx, séparés par des espaces : voir EFFECTS plus bas, plus « glass » (translucide, cœur lumineux).
local function add(light: string, dark: string, shape: string, material: Enum.Material, fx: string)
	local set = {}
	for name in fx:gmatch("%a+") do
		set[name] = true
	end
	table.insert(
		LOOKS,
		{ pair = { Color3.fromHex(light), Color3.fromHex(dark) }, shape = shape, material = material, fx = set }
	)
end
-- Matières : bois, pierre, fer rouillé, fonte, acier, cuivre, bronze, chrome, argent, or
add("f0c48a", "a3522b", "barrel", M.Wood, "")
add("b9bccb", "6b6e80", "keg", M.Slate, "")
add("c97a4a", "7a3f22", "barrel", M.CorrodedMetal, "")
add("7c8296", "2e3140", "keg", M.Metal, "")
add("c3cbe0", "5d6684", "keg", M.DiamondPlate, "")
add("ff9d6b", "b0512a", "bulb", M.Metal, "")
add("ffbf85", "a8672a", "barrel", M.Metal, "")
add("eef6ff", "7f93b8", "keg", M.Foil, "")
add("ffffff", "9aa8c6", "bulb", M.Metal, "spark")
add("ffe066", "e09a10", "barrel", M.Foil, "spark")
-- Précieux : marbre, néon, bonbon, émeraude, saphir, améthyste, rubis, topaze, diamant, quartz rose
add("fff6e8", "c9b28a", "drum", M.Marble, "spark")
add("5ef7ff", "ff3fd0", "stack", M.SmoothPlastic, "spark")
add("ffb0de", "ff5fa8", "globe", M.SmoothPlastic, "spark")
add("7dffab", "0f9c55", "stack", M.Glass, "glass spark")
add("82c4ff", "1d4fe0", "drum", M.Glass, "glass spark")
add("d9a0ff", "7a2be0", "globe", M.Glass, "glass spark")
add("ff8b9b", "cc1034", "stack", M.Glass, "glass spark")
add("ffe08a", "f08a12", "drum", M.Glass, "glass spark")
add("dcfffb", "35bccb", "globe", M.Glass, "glass spark haze")
add("ffc4ea", "ee3f9d", "stack", M.Glass, "glass spark haze")
-- Éléments : givre, glacier, océan, abysses, toxique, radioactif, braise, lave, magma, volcan
add("e6fbff", "7cc4f5", "stack", M.Ice, "spark haze")
add("a8e8ff", "2f7fe0", "drum", M.Glacier, "spark haze pull")
add("6fe6ff", "1263d6", "globe", M.Glass, "glass haze swirl")
add("3fa0ff", "0a1f66", "cage", M.Glass, "haze swirl pull")
add("d9ff45", "3f9f10", "stack", M.Foil, "haze spark")
add("c8ff5c", "1d3a12", "drum", M.SmoothPlastic, "haze swirl pull")
add("ffb35c", "3b2320", "stack", M.Basalt, "flame")
add("ffb02e", "d93208", "drum", M.CrackedLava, "flame spark")
add("ff8a2b", "a01505", "globe", M.CrackedLava, "flame smoke spark")
add("ff6a1f", "2a1210", "cage", M.CrackedLava, "flame smoke spark swirl")
-- Puissances : foudre, tempête, ouragan, plasma, samouraï, fantôme, spectre, maudit, démon, enfer
add("fff27a", "3a62ff", "stack", M.Foil, "bolts spark")
add("b7c4ff", "35408f", "drum", M.Slate, "bolts haze")
add("c9f0ff", "4a78a8", "globe", M.Slate, "swirl haze pull bolts")
add("ff9df5", "7a2bff", "cage", M.Neon, "bolts swirl spark")
add("ff5a4d", "2a1018", "stack", M.Metal, "flame swirl spark")
add("dffcff", "3f6f96", "drum", M.ForceField, "haze flame")
add("a8ffe9", "119a96", "globe", M.ForceField, "flame haze pull")
add("b46bff", "1d0a33", "stack", M.Basalt, "flame smoke pull")
add("ff4438", "3a0410", "globe", M.CrackedLava, "flame smoke swirl")
add("ff7a1f", "5a0505", "cage", M.CrackedLava, "flame smoke swirl pull")
-- Légendes : dragon, dragon d'or, phénix, titan, ange, divin, lune, mars, saturne, comète
add("9dff5c", "14693a", "stack", M.Foil, "flame haze swirl")
add("ffe27a", "b3480a", "globe", M.Foil, "flame haze spark swirl")
add("ffc23d", "ff2f5e", "drum", M.CrackedLava, "flame nova spark")
add("c9d6ff", "3a4470", "drum", M.DiamondPlate, "bolts swirl pull spark")
add("fffbe0", "e8c25a", "globe", M.Marble, "haze spark rays")
add("fff3b0", "ffb01f", "cage", M.Neon, "rays spark swirl pull")
add("eef0ff", "9aa0c4", "cage", M.Limestone, "haze spark orbit")
add("ffb08a", "b0401f", "cage", M.Sandstone, "haze smoke orbit spark")
add("ffe0a3", "c98446", "cage", M.Sandstone, "orbit spark haze pull")
add("a8f0ff", "2f5bff", "cage", M.Ice, "flame orbit spark pull")
-- Cosmos : soleil, éclipse, supernova, nébuleuse, galaxie, trou noir, trou blanc, big bang, infini, aura suprême
add("ffe45c", "ff7a0a", "cage", M.CrackedLava, "nova flame spark rays")
add("ffb04a", "1a0a14", "cage", M.SmoothPlastic, "dark rays flame pull")
add("ffc46b", "d1226b", "cage", M.Neon, "nova flame spark swirl pull")
add("ff9ddb", "4a3bd6", "cage", M.Glass, "haze smoke swirl orbit spark")
add("c9a3ff", "3b3bd6", "cage", M.Foil, "orbit swirl haze spark pull")
add("ff7df0", "5a1fd6", "cage", M.SmoothPlastic, "dark void pull swirl")
add("f4fbff", "6fa8ff", "cage", M.Neon, "void rays orbit spark swirl")
add("fff0a8", "ff3b6b", "cage", M.Neon, "nova rays flame bolts pull swirl")
add("ffb45c", "ff3f9d", "cage", M.Neon, "infinity orbit pull spark swirl")
add("fff6d0", "ffb02e", "cage", M.Neon, "rainbow nova rays flame orbit pull bolts swirl")

local function look(tier: number): Look
	return LOOKS[math.clamp(tier + 1, 1, #LOOKS)]
end

function ExerciseGear.colors(tier: number): Cartoon.Pair
	return look(tier).pair
end

local function cell(image: ImageLabel, sheet: Sheet, index: number)
	image.ImageRectOffset = sheet.cell * Vector2.new(index % sheet.columns, index // sheet.columns)
end

-- Une image des planches ci-dessus, centrée dans `parent`.
function ExerciseGear.sprite(
	parent: Instance,
	sheet: Sheet,
	size: UDim2,
	color: Color3,
	clear: number,
	z: number
): ImageLabel
	local image = Instance.new("ImageLabel")
	image.AnchorPoint = Vector2.new(0.5, 0.5)
	image.Position = UDim2.fromScale(0.5, 0.5)
	image.Size = size
	image.BackgroundTransparency = 1
	image.Image = sheet.image
	image.ImageColor3 = color
	image.ImageTransparency = clear
	image.ZIndex = z
	image.ImageRectSize = sheet.cell
	image.ImageRectOffset = sheet.at or Vector2.zero
	image.Parent = parent
	return image
end
local sprite = ExerciseGear.sprite
local FULL = UDim2.fromScale(1, 1)

-- Pastille ronde de dessin animé : contour foncé, anneau doré, cœur dégradé et reflet ; renvoie le cœur.
function ExerciseGear.badge(parent: GuiObject, pair: Cartoon.Pair): Frame
	local function disc(name: string, size: number, z: number): Frame
		local f = Instance.new("Frame")
		f.Name = name
		f.AnchorPoint = Vector2.new(0.5, 0.5)
		f.Position = UDim2.fromScale(0.5, 0.5)
		f.Size = UDim2.fromScale(size, size)
		f.BorderSizePixel = 0
		f.ZIndex = z
		f.Parent = parent
		Cartoon.corner(f, UDim.new(0.5, 0))
		return f
	end
	disc("Ink", 1, 1).BackgroundColor3 = Cartoon.INK
	Cartoon.paint(disc("Gold", 0.92, 2), Cartoon.YELLOW)
	disc("Inner", 0.82, 3).BackgroundColor3 = Cartoon.INK
	local heart = disc("Heart", 0.74, 4)
	Cartoon.paint(heart, pair)
	local shine = disc("Shine", 0.3, 5)
	shine.Position = UDim2.fromScale(0.42, 0.27)
	shine.Size = UDim2.fromScale(0.36, 0.16)
	shine.Rotation = -18
	shine.BackgroundColor3 = WHITE
	shine.BackgroundTransparency = 0.55
	return heart
end

-- Efface le bas d'une image avant qu'elle touche le sol, qui la couperait net ; `stop` : hauteur où elle a disparu (0 en
-- haut, 1 en bas). ExerciseGear.turn garde le fondu en bas pendant qu'elle tourne.
function ExerciseGear.fade(image: ImageLabel, stop: number)
	local fade = Instance.new("UIGradient")
	fade.Rotation = 90
	fade.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.48, 0),
		NumberSequenceKeypoint.new(math.clamp(stop, 0.5, 0.98), 1),
		NumberSequenceKeypoint.new(1, 1),
	})
	fade.Parent = image
end

function ExerciseGear.turn(image: ImageLabel, degrees: number)
	image.Rotation += degrees
	local fade = image:FindFirstChildOfClass("UIGradient")
	if fade then
		fade.Rotation = 90 - image.Rotation
	end
end

local function part(
	parent: Instance,
	name: string,
	shape: Enum.PartType,
	size: Vector3,
	at: CFrame,
	color: Color3
): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Shape = shape
	p.Size = size
	p.CFrame = at
	p.Color = color
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Material = Enum.Material.SmoothPlastic
	p.CastShadow = false
	p.Parent = parent
	return p
end

local function keys(list: { { number } }): NumberSequence
	local points = {}
	for _, key in list do
		table.insert(points, NumberSequenceKeypoint.new(key[1], key[2]))
	end
	return NumberSequence.new(points)
end

-- Ce que reçoit chaque effet : heart est le cœur du poids (astre visible, ou boule invisible au milieu des disques).
type Weight = {
	heart: Part,
	d: number, -- diamètre des disques
	ball: number, -- diamètre du cœur
	look: Look,
	way: number, -- -1 : gauche, 1 : droite
	near: number, -- distance du centre au premier disque, et au dernier
	far: number,
	model: Model,
	steps: { Step },
}

-- Image face à la caméra, au cœur du poids ; `front` : studs vers la caméra.
local function board(w: Weight, size: Vector2, front: number): BillboardGui
	local gui = Instance.new("BillboardGui")
	gui.Adornee = w.heart
	gui.Size = UDim2.fromScale(size.X, size.Y)
	gui.StudsOffset = Vector3.new(0, 0, front)
	gui.LightInfluence = 0
	gui.Brightness = 1.3
	gui.Parent = w.heart
	return gui
end

-- Image à plat sur les deux faces d'une plaque invisible.
local function panel(w: Weight, at: CFrame, size: number, sheet: Sheet, color: Color3, clear: number, turns: number)
	local plate = part(w.model, "Dessin", Enum.PartType.Block, Vector3.new(size, 0.02, size), at, WHITE)
	plate.Transparency = 1
	for _, face in { Enum.NormalId.Top, Enum.NormalId.Bottom } do
		local gui = Instance.new("SurfaceGui")
		gui.Face = face
		gui.LightInfluence = 0
		gui.Brightness = 1.6
		gui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
		gui.CanvasSize = Vector2.new(256, 256)
		gui.Parent = plate
		local image = sprite(gui, sheet, FULL, color, clear, 1)
		if turns ~= 0 then
			local speed = if face == Enum.NormalId.Top then turns else -turns
			table.insert(w.steps, function(dt)
				image.Rotation += speed * 360 * dt
			end)
		end
	end
end

local function emitter(
	parent: BasePart,
	texture: string,
	colors: ColorSequence,
	rate: number,
	life: number
): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Texture = texture
	e.Color = colors
	e.Rate = rate
	e.Lifetime = NumberRange.new(life * 0.6, life)
	e.Shape = Enum.ParticleEmitterShape.Sphere
	e.LightInfluence = 0
	e.Rotation = NumberRange.new(0, 360)
	e.Parent = parent
	return e
end

local EFFECTS: { [string]: (Weight) -> () } = {}

function EFFECTS.spark(w)
	local e = emitter(w.heart, SPARK, ColorSequence.new(WHITE, w.look.pair[1]), 9, 1.1)
	e.LightEmission = 1
	e.Brightness = 2
	e.Speed = NumberRange.new(1, 3)
	e.Size = keys({ { 0, 0 }, { 0.25, 0.4 + w.d * 0.1 }, { 1, 0 } })
	e.RotSpeed = NumberRange.new(-90, 90)
	e.ZOffset = w.d * 0.4
end

-- Deux copies d'une même flamme : la grande, foncée, derrière ; la petite, claire, devant.
function EFFECTS.flame(w)
	for i, color in { w.look.pair[2], w.look.pair[1] } do
		local e = emitter(w.heart, FLAME, ColorSequence.new(color:Lerp(WHITE, 0.25), color), 11 - i * 2, 0.85)
		e.FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4
		e.FlipbookMode = Enum.ParticleFlipbookMode.OneShot
		e.LightEmission = 0.5
		e.Brightness = if i == 1 then 1.5 else 2.5
		e.Speed = NumberRange.new(0.4, 1)
		e.Acceleration = Vector3.new(0, 9, 0) -- vers le haut, jamais vers le joueur
		e.Rotation = NumberRange.new(-14, 14)
		e.Size = keys({ { 0, w.d * 0.5 }, { 1, w.d * (if i == 1 then 0.85 else 0.55) } })
		e.Transparency = keys({ { 0, 0.5 }, { 0.2, 0.15 }, { 0.7, 0.4 }, { 1, 1 } })
		e.ZOffset = if i == 1 then -BEHIND else 0
	end
end

local function mist(w: Weight, colors: ColorSequence, light: number, rise: number)
	local e = emitter(w.heart, HAZE, colors, 5, 1.8)
	e.LightEmission = light
	e.Speed = NumberRange.new(0.1, 0.4)
	e.Acceleration = Vector3.new(0, rise, 0)
	e.RotSpeed = NumberRange.new(-35, 35)
	e.Size = keys({ { 0, w.d * 0.5 }, { 1, w.d * 1 } })
	e.ZOffset = -BEHIND
	e.Transparency = keys({ { 0, 1 }, { 0.3, 0.6 }, { 1, 1 } })
end

function EFFECTS.haze(w)
	mist(w, ColorSequence.new(w.look.pair[1], w.look.pair[2]), 0.7, 0.4)
end

function EFFECTS.smoke(w)
	mist(w, ColorSequence.new(w.look.pair[2], Color3.fromRGB(24, 14, 20)), 0, 3)
end

-- Étincelles aspirées par le poids.
function EFFECTS.pull(w)
	local size = Vector3.one * w.d * 1.7
	local shell = part(w.model, "Aspiration", Enum.PartType.Ball, size, w.heart.CFrame, WHITE)
	shell.Transparency = 1
	local e = emitter(shell, SPARK, ColorSequence.new(w.look.pair[1], WHITE), 16, 0.9)
	e.ShapeInOut = Enum.ParticleEmitterShapeInOut.Inward
	e.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
	e.Speed = NumberRange.new(w.d * 0.8)
	e.LightEmission = 1
	e.Brightness = 2
	e.LockedToPart = true
	e.Size = keys({ { 0, 0 }, { 0.4, 0.55 }, { 1, 0.1 } })
	e.Transparency = keys({ { 0, 1 }, { 0.3, 0 }, { 1, 0 } })
end

-- Planche animée jouée en boucle.
local function film(w: Weight, sheet: Sheet, width: number, front: number)
	local size = Vector2.new(width, width * sheet.cell.Y / sheet.cell.X)
	local image = sprite(board(w, size, front), sheet, FULL, WHITE, 0, 1)
	local clock, last = w.way * 0.4, -1
	table.insert(w.steps, function(dt)
		clock += dt
		local now = math.floor(clock * FPS) % FRAMES
		if now ~= last then
			last = now
			cell(image, sheet, now)
		end
	end)
end

function EFFECTS.nova(w)
	film(w, NOVA, w.d * 1.25, w.ball * 0.55)
end

function EFFECTS.void(w)
	film(w, VOID, w.ball / HOLE, -BEHIND) -- la boule cache le trou dessiné, ses bras de lumière passent derrière le joueur
end

function EFFECTS.infinity(w)
	film(w, INFINITY, w.d * 1.25, w.ball * 0.6)
end

-- Grands rayons doux derrière le poids.
function EFFECTS.rays(w)
	local image = sprite(board(w, Vector2.one * w.d * 2.6, -BEHIND), ExerciseGear.RAYS, FULL, w.look.pair[1], 0.25, 1)
	ExerciseGear.fade(image, 0.5 + 0.9 / w.d)
	table.insert(w.steps, function(dt)
		ExerciseGear.turn(image, w.way * 25 * dt)
	end)
end

function EFFECTS.bolts(w)
	local gui = board(w, Vector2.one * w.d * 1.35, w.d * 0.5)
	for i = 1, 2 do
		local image = sprite(gui, STORM, UDim2.fromScale(1, 0.25), w.look.pair[1]:Lerp(WHITE, 0.6), 1, i)
		cell(image, STORM, 0)
		local wait = i * 0.2
		table.insert(w.steps, function(dt)
			wait -= dt
			image.ImageTransparency = math.min(1, image.ImageTransparency + dt * 5)
			if wait <= 0 then
				wait = 0.18 + math.random() * 0.45
				cell(image, STORM, math.random(0, STRIKES - 1) * 2)
				image.Rotation = math.random(0, 360)
				image.ImageTransparency = 0
			end
		end)
	end
end

-- Vortex gravé sur les faces des disques, qui tourne.
function EFFECTS.swirl(w)
	local flat = CFrame.Angles(0, 0, math.rad(90))
	for _, x in { w.near - 0.03, w.far + 0.03 } do
		panel(w, CFrame.new(w.way * x, 0, 0) * flat, w.d * 0.92, ExerciseGear.VORTEX, w.look.pair[1], 0.1, w.way * 0.35)
	end
end

-- Anneaux d'une planète, un peu penchés.
function EFFECTS.orbit(w)
	local at = w.heart.CFrame * CFrame.Angles(math.rad(18), 0, math.rad(-w.way * 12))
	panel(w, at, w.ball * 2.1, ExerciseGear.RING, w.look.pair[1], 0, 0)
	panel(w, at * CFrame.new(0, 0.05, 0), w.ball * 2.5, ExerciseGear.VORTEX, w.look.pair[2]:Lerp(WHITE, 0.35), 0.3, 0.2)
end

function EFFECTS.dark(w)
	w.heart.Color = BLACK
	w.heart.Material = Enum.Material.SmoothPlastic
end

function EFFECTS.rainbow(w)
	local clock = 0
	table.insert(w.steps, function(dt)
		clock += dt
		w.heart.Color = Color3.fromHSV(clock * 0.15 % 1, 0.45, 1)
	end)
end

function EFFECTS.glass() end -- géré par les disques

-- Halo doux et lampe, dès le premier haltère qui brille.
local function halo(w: Weight, tier: number)
	sprite(board(w, Vector2.one * w.d * 2.1, -BEHIND), ExerciseGear.GLOW, FULL, w.look.pair[1], 0.35, 0)
	local lamp = Instance.new("PointLight")
	lamp.Color = w.look.pair[1]
	lamp.Brightness = 0.35 -- deux lampes tout près : plus fort, le personnage devient blanc
	lamp.Range = 8 + tier * 0.15
	lamp.Parent = w.heart
end

-- Un côté de l'haltère ; renvoie la distance où il s'arrête.
-- Taille du personnage avec cet haltère (1 = la sienne) : il grandit à mesure qu'il devient fort.
function ExerciseGear.size(tier: number): number
	return 1 + 0.3 * tier / 59
end

-- Poids massif : tranches de diamètres voisins qui donnent un ventre rond, deux cerclages et une face claire en retrait.
-- Diamètre le long du poids, de -1 à 1.
local BELLY: { [string]: (number) -> number } = {
	barrel = function(q)
		return 1 - 0.2 * q ^ 2
	end,
	keg = function(q)
		return 1 - 0.22 * q ^ 8
	end,
	bulb = function(q)
		return math.sqrt(1 - 0.62 * q ^ 2)
	end,
}
local SLICES, LONG, NEAR = 12, 2.3, 2.2
local function barrel(model: Model, l: Look, way: number, d: number): number
	local function slice(from: number, to: number, wide: number, color: Color3, material: Enum.Material)
		local size = Vector3.new(to - from, wide, wide)
		local p = part(model, "Disc", Enum.PartType.Cylinder, size, CFrame.new(way * (from + to) / 2, 0, 0), color)
		p.Material = material
	end
	local body = if l.material == M.Wood then l.pair[2] else l.pair[2]:Lerp(l.pair[1], 0.35)
	local function belly(u: number): number -- u : 0 à 1 le long du tonneau
		return d * BELLY[l.shape](2 * u - 1)
	end
	for i = 1, SLICES do
		slice(NEAR + (i - 1) / SLICES * LONG, NEAR + i / SLICES * LONG, belly((i - 0.5) / SLICES), body, l.material)
	end
	for _, u in { 0.2, 0.8 } do
		local x = NEAR + u * LONG
		slice(
			x - 0.16,
			x + 0.16,
			belly(u) + 0.14,
			if l.material == M.Wood then Color3.fromHex("ffc62e") else l.pair[1],
			M.SmoothPlastic
		)
	end
	for _, x in { NEAR, NEAR + LONG } do
		slice(x - 0.04, x + 0.04, belly(0) * 0.8, l.pair[1], l.material)
		slice(x - 0.07, x + 0.07, belly(0) * 0.28, l.pair[2]:Lerp(BLACK, 0.4), M.SmoothPlastic)
	end
	return NEAR + LONG - 0.35
end

local function side(model: Model, tier: number, way: number, steps: { Step }): number
	local l = look(tier)
	local light, dark = l.pair[1], l.pair[2]
	local metal = Color3.fromRGB(205, 210, 222)
	local d = SMALLEST + (BIGGEST - SMALLEST) * tier / (#LOOKS - 1)
	if BELLY[l.shape] then
		return barrel(model, l, way, 2.8 + tier * 0.07)
	end
	local glass = l.fx.glass == true
	local caged = l.shape == "cage"
	local function slice(x: number, thick: number, wide: number, color: Color3, material: Enum.Material): Part
		local at = CFrame.new(way * x, 0, 0)
		local p = part(model, "Disc", Enum.PartType.Cylinder, Vector3.new(thick, wide, wide), at, color)
		p.Material = material
		return p
	end
	-- Un disque de fonte : pneu, creux, moyeu, et un joint lumineux sur le premier dès les précieux.
	local function plate(x: number, wide: number, front: boolean)
		local body = if caged then Enum.Material.Metal else l.material
		local color = if caged then dark:Lerp(BLACK, 0.45) else dark
		local rubber = slice(x, THICK, wide, color, body)
		local dish = slice(x, THICK + 0.08, wide * 0.84, if caged then color else dark:Lerp(light, 0.5), body)
		if glass then
			rubber.Transparency, dish.Transparency = 0.35, 0.35
			slice(x, THICK * 0.6, wide * 0.7, dark:Lerp(light, 0.35), Enum.Material.Neon)
		end
		slice(x, THICK + 0.14, wide * 0.4, light, if tier >= 10 then Enum.Material.Neon else body)
		slice(x, THICK + 0.18, wide * 0.32, metal, Enum.Material.Metal)
		if tier >= 10 and front then
			slice(x, 0.07, wide + 0.07, light, Enum.Material.Neon)
		end
	end

	local count = if caged then 2 else 1 + tier // 9
	local ball = if caged then d * 0.55 else d * 0.75
	local start = START * ExerciseGear.size(tier)
	local x = start
	for i = 1, count do
		local share = 1
		if caged or l.shape == "stack" then
			share = 1 - (i - 1) * 0.15
		elseif l.shape == "globe" and count > 1 then
			local u = (i - 0.5) / count * 2 - 1
			share = math.sqrt(1 - u * u * 0.75)
		end
		plate(x + THICK / 2, d * share, i == 1)
		x += THICK + 0.02
		if caged and i == 1 then
			x += ball * 0.92
		end
	end
	local heart =
		part(model, "Coeur", Enum.PartType.Ball, Vector3.one * ball, CFrame.new(way * (start + x) / 2, 0, 0), light)
	heart.Material = l.material
	if caged then
		heart.Color = light:Lerp(dark, 0.2)
	else
		heart.Transparency = 1
	end
	slice(x + 0.12, 0.3, 0.6, metal, Enum.Material.Metal) -- collier qui serre les disques

	local w: Weight = {
		heart = heart,
		d = d,
		ball = ball,
		look = l,
		way = way,
		near = start,
		far = x,
		model = model,
		steps = steps,
	}
	if tier >= 8 then
		halo(w, tier)
	end
	for name in l.fx do
		EFFECTS[name](w)
	end
	return x
end

function ExerciseGear.build(tier: number): (Model, Step)
	local model = Instance.new("Model")
	local steps: { Step } = {}
	local reach = side(model, tier, -1, steps)
	side(model, tier, 1, steps)
	local thick = if BELLY[look(tier).shape] then 0.42 else 0.24
	local size = Vector3.new(reach * 2 + 1.1, thick, thick)
	local grip = part(model, "Grip", Enum.PartType.Cylinder, size, CFrame.identity, Color3.fromRGB(205, 210, 222))
	grip.Material = Enum.Material.Metal
	if thick > 0.3 then
		grip.Color = look(tier).pair[2]:Lerp(BLACK, 0.25)
		grip.Material = look(tier).material
	end
	model.PrimaryPart = grip
	return model, function(dt)
		for _, step in steps do
			step(dt)
		end
	end
end

return ExerciseGear
