--!strict
-- Hub : niveau et barre d'XP, en bas au centre de l'écran (sous le personnage), style cartoon.
-- Attribut XP du joueur (Systems/PlayerData), courbe dans Util/Level. Le cadre change de rang tous les 10 niveaux
-- jusqu'à 100, puis tous les 50 jusqu'à 500 (Level.rank) : couleurs, ailes, flammes et particules de RANKS.
-- Les ornements sont des dessins gris d'une seule image (SHEET), teintés par un dégradé ; le feu est une animation de
-- 16 images grises (FIRE), jouée en boucle.
-- Particules de plus en plus travaillées avec le niveau, pour donner envie de monter : une forme simple au début, puis
-- deux sortes mêlées, de plus en plus grandes, puis des dessins qui tournent autour du médaillon (350 et plus).
-- picture, colors, spaced et les dessins servent aussi à la carte du joueur (ProfileCard, Sparkles, Profile).
-- XPBar.build(parent, level) fabrique la barre d'un niveau ; ses animations s'arrêtent quand elle est détruite.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Cartoon = require(script.Parent.Cartoon)
local Sounds = require(script.Parent.Sounds)
local Level = require(ReplicatedStorage.Shared.Util.Level)
local Texts = require(ReplicatedStorage.Shared.Texts)

local XPBar = { Place = "Hub" } -- hub seulement (Shared/Bootstrap)

local SHEET = "rbxassetid://135422422446130"
local FIRE = "rbxassetid://133322354873725" -- 2 colonnes de 8 images
local PARTICLES = "rbxassetid://111986964942566"
local FIRE_CELL = Vector2.new(512, 128)
local FIRE_EDGE = Vector2.new(0, 2) -- marge : pas de liseré de l'image voisine
local FIRE_COUNT, FIRE_RATE = 16, 18 -- images, images par seconde

-- Dessins de la planche : x, y et côté en px. Les ornements de côté sont dessinés pour la droite, attache en bas à
-- gauche (ROOT) ; le côté gauche est leur miroir.
type Sprite = { number }
local FEATHERS: Sprite = { 0, 0, 256 }
local DRAGON: Sprite = { 256, 0, 256 }
local HORN: Sprite = { 512, 0, 256 }
local CRYSTAL: Sprite = { 768, 0, 256 }
local LAUREL: Sprite = { 0, 256, 256 }
local SWIRL: Sprite = { 256, 256, 256 }
local BLADES: Sprite = { 512, 256, 256 }
local BOLT: Sprite = { 768, 256, 256 }
local CROWN: Sprite = { 512, 512, 256 }
local GEM: Sprite = { 768, 512, 256 }
local RAYS: Sprite = { 0, 768, 256 }
local GLOW: Sprite = { 256, 768, 256 }
local STAR: Sprite = { 512, 768, 256 }
local SNOW: Sprite = { 768, 768, 128 }
local LEAF: Sprite = { 896, 768, 128 }
local HEART: Sprite = { 768, 896, 128 }
local BUBBLE: Sprite = { 896, 896, 128 }
local EMBER: Sprite = { 0, 512, 256 } -- petite flamme
-- Planche PARTICLES (art/barre-xp/particules.py).
local FEATHER: Sprite = { 0, 0, 256 }
local DIAMOND: Sprite = { 256, 0, 256 }
local SKULL: Sprite = { 512, 0, 256 }
local FLAME: Sprite = { 768, 0, 256 }
local NOTE: Sprite = { 0, 256, 256 }
local COIN: Sprite = { 256, 256, 256 }
local PLANET: Sprite = { 512, 256, 256 }
local COMET: Sprite = { 768, 256, 256 }
local DRAWN = {
	[FEATHER] = true,
	[DIAMOND] = true,
	[SKULL] = true,
	[FLAME] = true,
	[NOTE] = true,
	[COIN] = true,
	[PLANET] = true,
	[COMET] = true,
}
XPBar.IMAGES = { SHEET, FIRE, PARTICLES } -- à charger d'avance par les autres écrans
XPBar.STAR, XPBar.RAYS, XPBar.GLOW, XPBar.CROWN = STAR, RAYS, GLOW, CROWN
XPBar.LEAF, XPBar.BOLT, XPBar.EMBER, XPBar.DIAMOND = LEAF, BOLT, EMBER, DIAMOND
XPBar.LAUREL, XPBar.CRYSTAL, XPBar.SWIRL, XPBar.FEATHERS = LAUREL, CRYSTAL, SWIRL, FEATHERS
XPBar.BUBBLE, XPBar.GEM, XPBar.FEATHER, XPBar.COIN = BUBBLE, GEM, FEATHER, COIN
XPBar.HEART, XPBar.COMET, XPBar.NOTE = HEART, COMET, NOTE
local ROOT = Vector2.new(0.1, 0.72)
local FALLING = { [SNOW] = true, [LEAF] = true, [HEART] = true, [FEATHER] = true } -- les autres particules montent

local function pair(light: string, dark: string): Cartoon.Pair
	return { Color3.fromHex(light), Color3.fromHex(dark) }
end

type Wing = { sprite: Sprite, size: number, turn: number, accent: boolean? }
type Rank = {
	rim: Cartoon.Pair, -- bordure et ailes
	accent: Cartoon.Pair, -- remplissage, flammes, particules, halo
	wings: { Wing }, -- du fond vers l'avant ; turn = degrés vers le haut
	tip: Sprite?, -- bouts de la barre
	spark: Sprite?, -- particules
	dust: Sprite?, -- deuxième sorte, plus petite
	orbit: Sprite?, -- dessins qui tournent autour du médaillon
	fire: number?, -- hauteur des flammes, px
}

local GOLD = pair("ffe14d", "ffa51f")
local RANKS: { Rank } = {
	-- 1 à 9 : pierre
	{ rim = pair("c9c4e6", "6b6490"), accent = GOLD, wings = {} },
	-- 10 : bronze
	{
		rim = pair("ffbf85", "a8572a"),
		accent = pair("ffc93d", "f07a1a"),
		wings = { { sprite = HORN, size = 62, turn = 0 } },
		spark = GLOW,
	},
	-- 20 : argent
	{
		rim = pair("ffffff", "8f9ab5"),
		accent = pair("bfe6ff", "4d9be8"),
		wings = { { sprite = BLADES, size = 78, turn = 0 } },
		tip = BLADES,
		spark = STAR,
	},
	-- 30 : or
	{
		rim = GOLD,
		accent = pair("fff07a", "ff9d1f"),
		wings = { { sprite = LAUREL, size = 86, turn = 8 } },
		tip = BLADES,
		spark = LEAF,
	},
	-- 40 : émeraude
	{
		rim = pair("8dffb0", "14a35a"),
		accent = pair("c8ff5e", "3fc23a"),
		wings = { { sprite = LAUREL, size = 80, turn = 34, accent = true }, { sprite = SWIRL, size = 84, turn = 0 } },
		tip = SWIRL,
		spark = LEAF,
	},
	-- 50 : saphir, premières flammes
	{
		rim = pair("8fd0ff", "2156e0"),
		accent = pair("7df2ff", "2a8dff"),
		wings = { { sprite = CRYSTAL, size = 96, turn = 0 } },
		tip = CRYSTAL,
		spark = BUBBLE,
		fire = 20,
	},
	-- 60 : améthyste
	{
		rim = pair("dcaaff", "7a2fe0"),
		accent = pair("ff9df5", "a53dff"),
		wings = { { sprite = CRYSTAL, size = 88, turn = 26, accent = true }, { sprite = SWIRL, size = 92, turn = -4 } },
		tip = CRYSTAL,
		spark = GEM,
		fire = 22,
	},
	-- 70 : rubis
	{
		rim = pair("ff8a8a", "c4102c"),
		accent = pair("ffb52e", "ff3324"),
		wings = { { sprite = BLADES, size = 98, turn = -6, accent = true }, { sprite = HORN, size = 92, turn = 10 } },
		tip = HORN,
		spark = GEM,
		dust = EMBER,
		fire = 28,
	},
	-- 80 : diamant
	{
		rim = pair("e6fffb", "17b6c4"),
		accent = pair("b8fff6", "2fd0ff"),
		wings = {
			{ sprite = CRYSTAL, size = 100, turn = 24, accent = true },
			{ sprite = FEATHERS, size = 98, turn = 0 },
		},
		tip = CRYSTAL,
		spark = DIAMOND,
		fire = 26,
	},
	-- 90 : quartz rose
	{
		rim = pair("ffd0ee", "f03c9c"),
		accent = pair("ff9ddb", "ff3f8e"),
		wings = { { sprite = SWIRL, size = 96, turn = 30, accent = true }, { sprite = FEATHERS, size = 104, turn = 0 } },
		tip = SWIRL,
		spark = HEART,
		dust = DIAMOND,
		fire = 28,
	},
	-- 100 : or royal
	{
		rim = pair("fff27a", "ff9a0a"),
		accent = pair("ffe14d", "ff7a1a"),
		wings = {
			{ sprite = LAUREL, size = 100, turn = 30, accent = true },
			{ sprite = FEATHERS, size = 116, turn = 2 },
		},
		tip = LAUREL,
		spark = FEATHER,
		dust = GEM,
		fire = 34,
	},
	-- 150 : glace
	{
		rim = pair("f2fdff", "5aa9ff"),
		accent = pair("c9f6ff", "4fb8ff"),
		wings = {
			{ sprite = CRYSTAL, size = 122, turn = 26, accent = true },
			{ sprite = CRYSTAL, size = 112, turn = -8 },
		},
		tip = CRYSTAL,
		spark = SNOW,
		dust = DIAMOND,
		fire = 32,
	},
	-- 200 : toxique
	{
		rim = pair("e4ff5c", "4fb800"),
		accent = pair("d4ff3d", "2fc22b"),
		wings = {
			{ sprite = SWIRL, size = 108, turn = 34, accent = true },
			{ sprite = DRAGON, size = 114, turn = -4 },
		},
		tip = SWIRL,
		spark = SKULL,
		dust = BUBBLE,
		fire = 36,
	},
	-- 250 : flamme
	{
		rim = pair("ffd23d", "ff3b14"),
		accent = pair("ffd83d", "ff4a12"),
		wings = {
			{ sprite = HORN, size = 116, turn = 14, accent = true },
			{ sprite = FEATHERS, size = 122, turn = 4 },
		},
		tip = HORN,
		spark = FLAME,
		dust = FEATHER,
		fire = 46,
	},
	-- 300 : foudre
	{
		rim = pair("b5fbff", "7a3cff"),
		accent = pair("fff56b", "38c6ff"),
		wings = {
			{ sprite = BLADES, size = 120, turn = 18 },
			{ sprite = BOLT, size = 116, turn = -2, accent = true },
		},
		tip = BOLT,
		spark = BOLT,
		dust = DIAMOND,
		fire = 40,
	},
	-- 350 : néon
	{
		rim = pair("ff8fe0", "3a5bff"),
		accent = pair("5ef7ff", "ff3fd0"),
		wings = {
			{ sprite = FEATHERS, size = 124, turn = 16, accent = true },
			{ sprite = BLADES, size = 118, turn = -6 },
		},
		tip = BLADES,
		spark = NOTE,
		dust = BUBBLE,
		orbit = NOTE,
		fire = 42,
	},
	-- 400 : or noir
	{
		rim = pair("ffe08a", "5a3a10"),
		accent = pair("ffd23d", "d95a00"),
		wings = {
			{ sprite = DRAGON, size = 132, turn = 12 },
			{ sprite = HORN, size = 104, turn = 0, accent = true },
		},
		tip = HORN,
		spark = CROWN,
		dust = COIN,
		orbit = COIN,
		fire = 46,
	},
	-- 450 : cosmos
	{
		rim = pair("dba0ff", "3a1080"),
		accent = pair("ff8dfb", "5f2bff"),
		wings = {
			{ sprite = CRYSTAL, size = 126, turn = 30, accent = true },
			{ sprite = DRAGON, size = 132, turn = 4 },
		},
		tip = DRAGON,
		spark = PLANET,
		dust = STAR,
		orbit = PLANET,
		fire = 48,
	},
	-- 500 : arc-en-ciel (RAINBOW)
	{
		rim = pair("ffffff", "ffffff"),
		accent = GOLD,
		wings = {
			{ sprite = DRAGON, size = 150, turn = 8 },
			{ sprite = FEATHERS, size = 138, turn = 0 },
		},
		tip = FEATHERS,
		spark = COMET,
		dust = DIAMOND,
		orbit = CROWN,
		fire = 52,
	},
}

-- Couleurs du rang d'un niveau (bordure, accent) ; rainbow : dernier rang (Controllers/ProfileCard).
function XPBar.colors(level: number): (Cartoon.Pair, Cartoon.Pair, boolean)
	local rank = Level.rank(level)
	return RANKS[rank + 1].rim, RANKS[rank + 1].accent, rank == #RANKS - 1
end

-- Dessins et couleurs du rang d'un niveau (Controllers/AvatarFrame).
function XPBar.look(level: number): Rank
	return RANKS[Level.rank(level) + 1]
end

local RAINBOW = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromHex("ff5a5a")),
	ColorSequenceKeypoint.new(0.2, Color3.fromHex("ffe14d")),
	ColorSequenceKeypoint.new(0.4, Color3.fromHex("5ee35a")),
	ColorSequenceKeypoint.new(0.6, Color3.fromHex("4fc3ff")),
	ColorSequenceKeypoint.new(0.8, Color3.fromHex("b77bff")),
	ColorSequenceKeypoint.new(1, Color3.fromHex("ff5a5a")),
})

XPBar.RAINBOW = RAINBOW

-- Mesures en px avant mise à l'échelle (UIScale) : le médaillon est posé au milieu du bord haut de la barre.
local WIDTH, HEIGHT = 460, 150
local BAR = Vector2.new(230, 128) -- centre de la barre
local BAR_SIZE = Vector2.new(420, 34)
local MEDAL = Vector2.new(230, 80) -- centre du médaillon
local MEDAL_SIZE = 66
local SPARKS = 16 -- particules au premier rang, puis une de plus par rang
local DUST = 12 -- particules de la deuxième sorte
local EMBERS = 14 -- braises des rangs qui brûlent
local ORBIT = 60 -- rayon de la ronde autour du médaillon

local function frame(parent: Instance, name: string, position: UDim2, size: UDim2, zindex: number): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Position = position
	f.Size = size
	f.ZIndex = zindex
	f.BorderSizePixel = 0
	f.BackgroundColor3 = Color3.new(1, 1, 1)
	f.Parent = parent
	return f
end

-- Dessin de la planche, teinté du clair (haut) au foncé (bas) ; flip = miroir.
function XPBar.picture(
	parent: Instance,
	sprite: Sprite,
	at: Vector2,
	size: number,
	zindex: number,
	colors: Cartoon.Pair,
	flip: boolean?
): (ImageLabel, UIGradient)
	local side = sprite[3]
	local image = Instance.new("ImageLabel")
	image.AnchorPoint = Vector2.new(0.5, 0.5)
	image.BackgroundTransparency = 1
	image.Image = if DRAWN[sprite] then PARTICLES else SHEET
	image.ImageRectOffset = Vector2.new(if flip then sprite[1] + side else sprite[1], sprite[2])
	image.ImageRectSize = Vector2.new(if flip then -side else side, side)
	image.Position = UDim2.fromOffset(at.X, at.Y)
	image.Size = UDim2.fromOffset(size, size)
	image.ZIndex = zindex
	image.Parent = parent
	local tint = Instance.new("UIGradient")
	tint.Rotation = 90
	tint.Color = ColorSequence.new(colors[1], colors[2])
	tint.Parent = image
	return image, tint
end

-- Flammes animées pour un autre écran (Controllers/LeaderboardScreen) : à lui de les placer et d'appeler fireStep.
XPBar.FIRE_RATE = FIRE_RATE
function XPBar.fire(parent: Instance, colors: Cartoon.Pair): ImageLabel
	local flames = Instance.new("ImageLabel")
	flames.Name = "Fire"
	flames.BackgroundTransparency = 1
	flames.Image = FIRE
	flames.Parent = parent
	local tint = Instance.new("UIGradient")
	tint.Rotation = 90
	tint.Color = ColorSequence.new(colors[1], colors[2])
	tint.Parent = flames
	XPBar.fireStep(flames, 0)
	return flames
end

function XPBar.fireStep(flames: ImageLabel, step: number, flip: boolean?)
	local n = step % FIRE_COUNT
	local size = FIRE_CELL - 2 * FIRE_EDGE
	flames.ImageRectOffset = Vector2.new(n % 2 + (if flip then 1 else 0), n // 2) * FIRE_CELL + FIRE_EDGE
	flames.ImageRectSize = if flip then Vector2.new(-size.X, size.Y) else size
end

-- 12500 → « 12,500 » (« 12 500 » en français).
function XPBar.spaced(value: number): string
	local separator = Texts.ThousandsSeparator
	local text = tostring(math.floor(value)):reverse():gsub("(%d%d%d)", "%1" .. separator):reverse()
	return if text:sub(1, 1) == separator then text:sub(2) else text
end

-- lite (téléphone) : moitié moins de particules ; la ronde (5 dessins au plus) reste entière.
-- still (choix de la bordure dans « Ma carte », 20 barres à la fois) : ni animation ni particules.
function XPBar.build(parent: Instance, level: number, lite: boolean?, still: boolean?): Frame
	local amount = if still then 0 elseif lite then 0.5 else 1
	local rank = Level.rank(level)
	local look = RANKS[rank + 1]
	local rim, accent = look.rim, look.accent
	local rainbow = rank == #RANKS - 1
	local tweens: { Tween } = {}
	local function loop(target: Instance, seconds: number, goal: { [string]: any }, reverses: boolean, delay: number?)
		if still then
			return
		end
		local style = if reverses then Enum.EasingStyle.Sine else Enum.EasingStyle.Linear
		local info = TweenInfo.new(seconds, style, Enum.EasingDirection.InOut, -1, reverses, delay or 0)
		local tween = TweenService:Create(target, info, goal)
		tween:Play()
		table.insert(tweens, tween)
	end
	local function spin(paint: UIGradient)
		if rainbow then
			paint.Color = RAINBOW
			loop(paint, 3, { Rotation = paint.Rotation + 360 }, false)
		end
	end
	-- Arc-en-ciel couché qui glisse, pour ce qui est très large (en tournant, il serait presque tout rouge).
	local function slide(paint: UIGradient)
		if rainbow then
			paint.Color = RAINBOW
			paint.Rotation = 0
			paint.Offset = Vector2.new(-0.25, 0)
			loop(paint, 2, { Offset = Vector2.new(0.25, 0) }, true)
		end
	end
	-- Couleur d'une flamme ou d'une particule : celle du rang, ou un bout d'arc-en-ciel.
	local function hot(share: number): Cartoon.Pair
		if rainbow then
			return { Color3.fromHSV(share % 1, 0.45, 1), Color3.fromHSV((share + 0.06) % 1, 0.8, 1) }
		end
		return accent
	end

	local holder = Instance.new("Frame")
	holder.Name = "Bar"
	holder.AnchorPoint = Vector2.new(0.5, 1)
	holder.Position = UDim2.new(0.5, 0, 1, -8)
	holder.Size = UDim2.fromOffset(WIDTH, HEIGHT)
	holder.BackgroundTransparency = 1
	holder.Parent = parent

	-- Derrière tout : halo qui respire (30 et plus), rayons qui tournent (100 et plus).
	if rank >= 3 then
		local glow = XPBar.picture(holder, GLOW, MEDAL, 150 + rank * 7, 1, accent)
		glow.ImageTransparency = 0.45
		loop(glow, 1.2, { ImageTransparency = 0.1 }, true)
	end
	if rank >= 10 then
		local rays, tint = XPBar.picture(holder, RAYS, MEDAL, 180 + (rank - 10) * 8, 1, { rim[1], accent[1] })
		rays.ImageTransparency = 0.3
		loop(rays, 14, { Rotation = 360 }, false)
		spin(tint)
	end

	-- Feu derrière le bord haut de la barre : grandes flammes au fond, petites et claires devant (en miroir et décalées).
	local flicker: RBXScriptConnection? = nil
	if look.fire then
		local white = Color3.new(1, 1, 1)
		local layers: { ImageLabel } = {}
		for i, colors in { { accent[2], accent[1] }, { accent[1], accent[1]:Lerp(white, 0.2) } } do
			local flames = XPBar.fire(holder, { colors[1], colors[2] })
			flames.AnchorPoint = Vector2.new(0.5, 1)
			flames.Position = UDim2.fromOffset(BAR.X, BAR.Y - BAR_SIZE.Y / 2 + 6)
			flames.Size = UDim2.fromOffset(BAR_SIZE.X - 10, look.fire * (if i == 1 then 2.3 else 0.65) + 18)
			flames.ZIndex = 2
			slide(flames:FindFirstChildOfClass("UIGradient") :: UIGradient)
			layers[i] = flames
		end
		layers[2].ImageTransparency = 0.1
		local clock, last = 0, -1
		local function step(dt: number)
			clock += dt
			local now = math.floor(clock * FIRE_RATE)
			if now == last then
				return
			end
			last = now
			XPBar.fireStep(layers[1], now)
			XPBar.fireStep(layers[2], now + 7, true)
		end
		step(0)
		if not still then
			flicker = RunService.Heartbeat:Connect(step)
		end
	end

	-- Ailes et bouts de barre, en miroir. Chaque ornement est accroché à un pivot sans taille : c'est lui qui tourne.
	local function ornament(
		sprite: Sprite,
		at: Vector2,
		size: number,
		turn: number,
		colors: Cartoon.Pair,
		side: number,
		zindex: number,
		flap: number
	)
		local pivot = frame(holder, "Pivot", UDim2.fromOffset(at.X, at.Y), UDim2.new(), zindex)
		pivot.BackgroundTransparency = 1
		pivot.Rotation = -side * turn
		local middle = Vector2.new(side * (0.5 - ROOT.X), 0.5 - ROOT.Y) * size
		local _, tint = XPBar.picture(pivot, sprite, middle, size, zindex, colors, side < 0)
		spin(tint)
		if flap > 0 then
			loop(pivot, 1.1 + 0.02 * size, { Rotation = -side * (turn + flap) }, true)
		end
	end
	for _, side in { -1, 1 } do
		for i, wing in look.wings do
			local colors = if wing.accent then accent else rim
			local at = MEDAL + Vector2.new(side * MEDAL_SIZE * 0.3, 8)
			ornament(wing.sprite, at, wing.size, wing.turn, colors, side, 3 + i, 2 + rank * 0.4)
		end
		if look.tip then
			local at = BAR + Vector2.new(side * (BAR_SIZE.X / 2 - 12), 6)
			ornament(look.tip, at, 38 + rank, 0, rim, side, 4, 0)
		end
	end

	-- Barre : bordure du rang, fond sombre, remplissage de la couleur du rang.
	local border = frame(holder, "Border", UDim2.fromOffset(BAR.X, BAR.Y), UDim2.fromOffset(BAR_SIZE.X, BAR_SIZE.Y), 6)
	Cartoon.corner(border, UDim.new(0.4, 0))
	Cartoon.outline(border, 3)
	slide(Cartoon.paint(border, rim, true))
	local track = frame(border, "Track", UDim2.fromScale(0.5, 0.5), UDim2.new(1, -12, 1, -12), 7)
	track.ClipsDescendants = true
	Cartoon.corner(track, UDim.new(0.4, 0))
	Cartoon.outline(track, 2)
	Cartoon.paint(track, Cartoon.WINDOW)
	local fill = frame(track, "Fill", UDim2.fromScale(0, 0.5), UDim2.fromScale(0, 1), 7)
	fill.AnchorPoint = Vector2.new(0, 0.5)
	Cartoon.corner(fill, UDim.new(0.4, 0))
	slide(Cartoon.paint(fill, accent, true))
	local text = Cartoon.label(track, "XP", "", 19, nil, 2.5)
	text.ZIndex = 9

	-- Reflet qui traverse la barre (dès l'argent), plus rapide avec le rang.
	if rank >= 2 then
		local shine = frame(track, "Shine", UDim2.fromScale(0.5, 0.5), UDim2.fromScale(1, 1), 8)
		Cartoon.corner(shine, UDim.new(0.4, 0))
		local band = Instance.new("UIGradient")
		band.Rotation = 20
		band.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.42, 1),
			NumberSequenceKeypoint.new(0.5, 0.3),
			NumberSequenceKeypoint.new(0.58, 1),
			NumberSequenceKeypoint.new(1, 1),
		})
		band.Offset = Vector2.new(-1, 0)
		band.Parent = shine
		loop(band, 3 - rank * 0.08, { Offset = Vector2.new(1, 0) }, false)
	end

	-- Médaillon du niveau.
	local ring =
		frame(holder, "Medal", UDim2.fromOffset(MEDAL.X, MEDAL.Y), UDim2.fromOffset(MEDAL_SIZE, MEDAL_SIZE), 10)
	Cartoon.corner(ring, UDim.new(0.5, 0))
	Cartoon.outline(ring, 3.5)
	spin(Cartoon.paint(ring, rim, true))
	local core = frame(ring, "Core", UDim2.fromScale(0.5, 0.5), UDim2.fromScale(0.76, 0.76), 11)
	Cartoon.corner(core, UDim.new(0.5, 0))
	Cartoon.outline(core, 2.5)
	Cartoon.paint(core, Cartoon.ROW)
	local number = Cartoon.label(core, "Level", tostring(level), 32, nil, 3)
	number.AnchorPoint = Vector2.new(0.5, 0.5)
	number.Position = UDim2.fromScale(0.5, 0.5)
	number.Size = UDim2.fromScale(0.92, 0.74)
	number.ZIndex = 12

	-- Au sommet du médaillon : gemme (50 et plus), puis couronne (100 et plus).
	if rank >= 5 then
		local crowned = rank >= 10
		local size = if crowned then 40 + (rank - 10) else 24
		local top = MEDAL - Vector2.new(0, MEDAL_SIZE / 2 + (if crowned then size * 0.3 else 2))
		local colors = if crowned then GOLD else accent
		local crest = XPBar.picture(holder, if crowned then CROWN else GEM, top, size, 13, colors)
		loop(crest, 0.9, { Position = UDim2.fromOffset(top.X, top.Y - 3) }, true)
	end

	-- Particules : chacune refait son trajet en boucle, avec sa durée et son départ. Les formes simples rapetissent
	-- jusqu'à disparaître ; les dessins travaillés, moins nombreux et plus lents, restent grands et s'effacent.
	local function scatter(sprite: Sprite, count: number, smallest: number, seed: number)
		local falls, drawn = FALLING[sprite], DRAWN[sprite] or sprite == CROWN
		for i = 1, count do
			local x = BAR.X + ((i * 0.618 + seed) % 1 - 0.5) * BAR_SIZE.X
			local from = Vector2.new(x, if falls then 4 + i * 11 % 40 else BAR.Y - 18)
			local reach = 55 + i * 13 % 50
			local to = from + Vector2.new((i * 7 % 5 - 2) * 10, if falls then reach else -reach)
			local size = smallest + i * 5 % 11
			local grain, tint = XPBar.picture(holder, sprite, from, size, if i % 3 == 0 then 9 else 3, hot(i * 0.618))
			if sprite == COMET then
				tint.Color = RAINBOW -- toute la traînée
			end
			local goal: { [string]: any } = {
				Position = UDim2.fromOffset(to.X, to.Y),
				Size = UDim2.new(),
				Rotation = if falls or sprite == STAR then 160 else 0,
			}
			if drawn then
				goal.Size = UDim2.fromOffset(size * 0.7, size * 0.7)
				goal.ImageTransparency = 1
				goal.Rotation = if falls then 110 elseif sprite == COMET then 0 else (i % 3 - 1) * 18
			end
			loop(grain, (1 + 0.17 * (i * 3 % 8)) * (if drawn then 1.5 else 1), goal, false)
		end
	end
	if look.spark then
		local drawn = DRAWN[look.spark] or look.spark == CROWN
		scatter(look.spark, (if drawn then 8 + rank / 2 else SPARKS + rank) * amount, 14 + rank, 0)
	end
	if look.dust then
		scatter(look.dust, DUST * amount, 14, 0.5)
	end
	if look.fire then
		scatter(GLOW, EMBERS * amount, 14, 0.3)
	end

	-- Ronde autour du médaillon, derrière la barre : de 2 dessins (350) à 5 (500), qui restent droits en tournant.
	if look.orbit then
		local count = rank - 13
		for i = 1, count do
			local turn = i / count * 360
			local pivot = frame(holder, "Orbit", UDim2.fromOffset(MEDAL.X, MEDAL.Y), UDim2.new(), 5)
			pivot.BackgroundTransparency = 1
			pivot.Rotation = turn
			local moon = XPBar.picture(pivot, look.orbit, Vector2.new(0, -ORBIT), 30, 5, hot(i / count))
			moon.Rotation = -turn
			loop(pivot, 8, { Rotation = turn + 360 }, false)
			loop(moon, 8, { Rotation = -turn - 360 }, false)
		end
	end

	holder.Destroying:Connect(function()
		if flicker then
			flicker:Disconnect()
		end
		for _, tween in tweens do
			tween:Cancel()
		end
	end)
	return holder
end

-- Montée de niveau : éclair et gerbe de particules qui partent du médaillon, une seule fois.
local function burst(bar: Frame, level: number)
	local look = RANKS[Level.rank(level) + 1]
	local function fling(sprite: Sprite, size: number, seconds: number, goal: { [string]: any })
		local grain = XPBar.picture(bar, sprite, MEDAL, size, 14, look.accent)
		local tween =
			TweenService:Create(grain, TweenInfo.new(seconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), goal)
		tween.Completed:Once(function()
			grain:Destroy()
		end)
		tween:Play()
	end
	fling(GLOW, 80, 0.6, { Size = UDim2.fromOffset(420, 420), ImageTransparency = 1 })
	for i = 1, 28 do
		local angle = i / 28 * 2 * math.pi
		local far = 110 + i * 37 % 90
		fling((if i % 2 == 0 then look.dust else nil) or look.spark or STAR, 24 + i * 5 % 14, 0.8 + i * 3 % 5 * 0.12, {
			Position = UDim2.fromOffset(MEDAL.X + math.cos(angle) * far, MEDAL.Y + math.sin(angle) * far * 0.8),
			Size = UDim2.new(),
			Rotation = 200,
		})
	end
end

-- Niveau dont la barre du joueur porte la bordure (son choix, sinon son niveau).
local function borderOf(level: number): number
	return Level.border(Players.LocalPlayer:GetAttribute("BarBorder"), level)
end

-- Écrit le niveau et l'XP sur la barre ; rend le remplissage, dont la taille reste à régler.
local function write(bar: Frame, xp: number): Frame
	local level = Level.of(xp)
	local from = Level.xpAt(level)
	local track = bar:FindFirstChild("Track", true) :: Instance
	local number = bar:FindFirstChild("Level", true) :: TextLabel
	local text = track:FindFirstChild("XP") :: TextLabel
	number.Text = tostring(level)
	text.Text = if Level.progress(xp) >= 1
		then Texts.LevelMax
		else string.format(Texts.LevelXP, XPBar.spaced(xp - from), XPBar.spaced(Level.xpAt(level + 1) - from))
	return track:FindFirstChild("Fill") :: Frame
end

-- Barre réduite qui se remplit de `before` à `after` après `wait` secondes (récap de fin de Coupe, Controllers/Recap).
-- `box` : cadre qui la contient, elle en prend la hauteur (`zoom` : UIScale déjà appliquée au cadre).
function XPBar.gain(box: Frame, before: number, after: number, wait: number, zoom: UIScale)
	local bar: Frame
	local fit = Instance.new("UIScale")
	fit.Scale = math.min(box.AbsoluteSize.Y / HEIGHT, box.AbsoluteSize.X / (WIDTH + 40)) / zoom.Scale
	local rank = -1
	local function show(xp: number)
		local border = borderOf(Level.of(xp))
		if Level.rank(border) ~= rank then -- nouvelle bordure
			rank = Level.rank(border)
			fit.Parent = nil
			if bar then
				bar:Destroy()
			end
			bar = XPBar.build(box, border, true)
			bar.Position = UDim2.fromScale(0.5, 1)
			fit.Parent = bar
		end
		write(bar, xp).Size = UDim2.fromScale(Level.progress(xp), 1)
	end
	show(before)
	local value = Instance.new("NumberValue")
	value.Value = before
	value.Parent = box
	value.Changed:Connect(function(xp: number)
		show(math.round(xp)) -- l'animation finit à une poussière près : 19 999 au lieu de 20 000
	end)
	local tween = TweenService:Create(
		value,
		TweenInfo.new(1.6, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, 0, false, wait),
		{ Value = after }
	)
	tween.Completed:Connect(function(state)
		if state == Enum.PlaybackState.Completed and box.Parent and Level.of(after) > Level.of(before) then
			burst(bar, borderOf(Level.of(after)))
			Sounds.play("LevelUp")
		end
	end)
	box.Destroying:Connect(function()
		tween:Cancel()
	end)
	tween:Play()
end

-- Fête la montée de niveau (rebond et gerbe). Remplie par start() ; HubRecap l'appelle quand on ferme le récap d'une
-- Coupe qui a fait monter de niveau.
function XPBar.celebrate() end

function XPBar.start()
	local player = Players.LocalPlayer
	local gui = Instance.new("ScreenGui")
	gui.Name = "XPBar"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 5 -- sous les menus et les récaps
	gui.Parent = player:WaitForChild("PlayerGui")

	-- Taille selon l'écran : plus petite sur téléphone.
	local function fit(): number
		local screen = gui.AbsoluteSize
		return math.clamp(math.min(screen.X / 1200, screen.Y / 680), 0.62, 1.2)
	end

	local bar: Frame? = nil
	local shown = 0 -- niveau affiché
	local worn = 0 -- niveau de la bordure affichée
	local pop: Tween? = nil -- rebond de montée de niveau
	function XPBar.celebrate()
		local scale = bar and bar:FindFirstChildOfClass("UIScale")
		if not bar or not scale then
			return
		end
		burst(bar, worn)
		scale.Scale = fit() * 1.3
		local bounce = TweenService:Create(
			scale,
			TweenInfo.new(0.5, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
			{ Scale = fit() }
		)
		bounce:Play()
		pop = bounce
	end
	local function refresh()
		local xp = player:GetAttribute("XP")
		if typeof(xp) ~= "number" then
			return -- sauvegarde pas encore chargée
		end
		local level = Level.of(xp)
		local border = borderOf(level)
		if not bar or level ~= shown or border ~= worn then
			local climbed = shown > 0 and level > shown
			if bar then
				bar:Destroy()
			end
			local built = XPBar.build(gui, border, math.min(gui.AbsoluteSize.X, gui.AbsoluteSize.Y) < 500)
			local scale = Instance.new("UIScale")
			scale.Scale = fit()
			scale.Parent = built
			bar, shown, worn = built, level, border
			if climbed then
				XPBar.celebrate()
				Sounds.play("LevelUp") -- pas dans celebrate : après un récap, il vient de jouer
			end
		end
		TweenService:Create(
			write(bar :: Frame, xp),
			TweenInfo.new(0.8, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{ Size = UDim2.fromScale(Level.progress(xp), 1) }
		):Play()
	end
	player:GetAttributeChangedSignal("XP"):Connect(refresh)
	player:GetAttributeChangedSignal("BarBorder"):Connect(refresh)
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		local scale = bar and bar:FindFirstChildOfClass("UIScale")
		if scale then
			if pop then
				pop:Cancel()
			end
			scale.Scale = fit()
		end
	end)
	refresh()
end

return XPBar
