--!strict
-- Partie : le tirage au sort des Tribunes (issue #248), une machine à roulette cartoon.
--   1. Les ombres des balles défilent sur des cartes à la couleur de leur rareté, la carte du milieu grossit, un
--      « tic » à chaque passage (le curseur sursaute), les ampoules courent autour du cadre.
--   2. Arrêt : la gagnante tremble, puis la machine disparaît et la balle surgit en 3D, avec les effets de son
--      élément (gouttes, cristaux, morceaux, flammes) et d'autant plus de lumière qu'elle est rare.
--   3. Ses lancers apparaissent un par un, puis elle descend vers le bouton « Lancer ».
-- Affichage seulement : le résultat vient du serveur. Formes d'interface et balles 3D (TribuneBalls), sans texture.
-- TribuneDraw.play(écran, balle) dure exactement Config.Tribune.DrawTime, ou s'arrête avec la vague.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Cartoon = require(script.Parent.Cartoon)
local Config = require(ReplicatedStorage.Shared.Config)
local Sounds = require(script.Parent.Sounds)
local Texts = require(ReplicatedStorage.Shared.Texts)
local TribuneBalls = require(script.Parent.TribuneBalls)

local TribuneDraw = {}

local WIDTH, HEIGHT = 760, 190 -- la machine
local CELL = 138
local TARGET = 30 -- case où s'arrête la roulette
local ENTER, SPIN, SETTLE, SUSPENSE, LEAVE = 0.3, 2.7, 0.35, 0.35, 0.25 -- secondes ; la révélation prend le reste
local SHADOW = Color3.fromRGB(22, 12, 44)
local WHITE = Color3.new(1, 1, 1)
local GOLD = Color3.fromHex("ffe14d")
local CENTER = UDim2.fromScale(0.5, 0.5)

type Power = { pair: Cartoon.Pair, rays: number, bits: number, shake: number, veil: number }
-- Plus c'est rare, plus il y a de rayons, d'éclats, de secousse et d'ombre autour. Couleurs : celles de la boutique.
local POWER: { [string]: Power } = {
	Common = { pair = Cartoon.GREEN, rays = 0, bits = 1, shake = 0, veil = 0.55 },
	Rare = { pair = Cartoon.BLUE, rays = 8, bits = 1.3, shake = 5, veil = 0.5 },
	Epic = { pair = Cartoon.VIOLET, rays = 12, bits = 1.7, shake = 10, veil = 0.4 },
	Legendary = {
		pair = { Color3.fromHex("ffc23d"), Color3.fromHex("ff7a1f") },
		rays = 16,
		bits = 2.2,
		shake = 18,
		veil = 0.25,
	},
}
-- Couleur de la machine : une que n'utilise aucune rareté.
local MACHINE: Cartoon.Pair = { Color3.fromHex("ff7ab0"), Color3.fromHex("d92f74") }

local function tween(object: Instance, time: number, props: { [string]: any }, style: Enum.EasingStyle?, late: number?)
	local info = TweenInfo.new(time, style or Enum.EasingStyle.Quad, Enum.EasingDirection.Out, 0, false, late or 0)
	TweenService:Create(object, info, props):Play()
end

local function frame(parent: Instance, size: UDim2, position: UDim2, color: Color3?, z: number): Frame
	local f = Instance.new("Frame")
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Size = size
	f.Position = position
	f.BackgroundColor3 = color or WHITE
	f.BackgroundTransparency = if color then 0 else 1
	f.BorderSizePixel = 0
	f.ZIndex = z
	f.Parent = parent
	return f
end

local function px(x: number, y: number): UDim2
	return UDim2.fromOffset(x, y)
end

local function middle(x: number, y: number): UDim2
	return UDim2.new(0.5, x, 0.5, y)
end

local function round(parent: Instance, size: number, position: UDim2, color: Color3?, z: number): Frame
	local f = frame(parent, px(size, size), position, color, z)
	Cartoon.corner(f, UDim.new(0.5, 0))
	return f
end

local function fade(parent: Instance, rotation: number, keys: { number })
	local points = {}
	for i, value in keys do
		table.insert(points, NumberSequenceKeypoint.new((i - 1) / (#keys - 1), value))
	end
	local g = Instance.new("UIGradient")
	g.Rotation = rotation
	g.Transparency = NumberSequence.new(points)
	g.Parent = parent
end

local function scaler(parent: Instance, value: number): UIScale
	local s = Instance.new("UIScale")
	s.Scale = value
	s.Parent = parent
	return s
end

-- Particules d'interface -------------------------------------------------------------------------------------------

type Bit = {
	gui: Frame,
	at: Vector2,
	speed: Vector2,
	fall: number, -- accélération vers le bas (négative : monte)
	drag: number,
	spin: number,
	size: Vector2,
	age: number,
	life: number,
	colors: { Color3 },
}

local function stepBits(bits: { Bit }, dt: number)
	for i = #bits, 1, -1 do
		local b = bits[i]
		b.age += dt
		local a = b.age / b.life
		if a >= 1 then
			b.gui:Destroy()
			bits[i] = bits[#bits]
			bits[#bits] = nil
			continue
		end
		b.speed = b.speed * math.exp(-b.drag * dt) + Vector2.new(0, b.fall * dt)
		b.at += b.speed * dt
		b.gui.Position = middle(b.at.X, b.at.Y)
		b.gui.Rotation += b.spin * dt
		-- Surgit, tient, puis se referme.
		local open = math.min(1, a * 12) * (1 - math.max(0, a - 0.5) * 2) ^ 0.8
		b.gui.Size = px(b.size.X * open, b.size.Y * open)
		if #b.colors > 1 then
			local place = a * (#b.colors - 1)
			local k = math.min(math.floor(place), #b.colors - 2)
			b.gui.BackgroundColor3 = b.colors[k + 1]:Lerp(b.colors[k + 2], place - k)
		end
	end
end

type Style = {
	count: number,
	size: { number }, -- du plus petit au plus grand, en pixels
	stretch: number, -- hauteur / largeur
	corner: number, -- 0.5 : rond
	speed: { number },
	fall: number,
	drag: number,
	life: number,
	colors: { Color3 }, -- au fil de la vie ; mix : une au hasard, fixe
	mix: boolean?,
	tilt: number?, -- rotation de départ fixe (sinon au hasard)
	ink: number, -- contour
	z: number,
}

local function between(range: { number }): number
	return range[1] + (range[2] - range[1]) * math.random()
end

local function spray(root: Frame, bits: { Bit }, s: Style, power: number)
	for _ = 1, math.floor(s.count * power + 0.5) do
		local angle = math.random() * math.pi * 2
		local way = Vector2.new(math.cos(angle), math.sin(angle))
		local size = between(s.size)
		local colors = if s.mix then { s.colors[math.random(#s.colors)] } else s.colors
		local gui = frame(root, px(0, 0), CENTER, colors[1], s.z)
		gui.Rotation = s.tilt or math.random(0, 360)
		Cartoon.corner(gui, UDim.new(s.corner, 0))
		if s.ink > 0 then
			Cartoon.outline(gui, s.ink)
		end
		table.insert(bits, {
			gui = gui,
			at = way * 50,
			speed = way * between(s.speed),
			fall = s.fall,
			drag = s.drag,
			spin = if s.tilt then 0 else math.random(-300, 300),
			size = Vector2.new(size, size * s.stretch),
			age = 0,
			life = s.life * (0.6 + math.random() * 0.4),
			colors = colors,
		})
	end
end

local FLAME = { Color3.fromHex("fff0a0"), GOLD, Color3.fromHex("ff8a1f"), Color3.fromHex("e02a2a") }

local function style(
	count: number,
	size: { number },
	stretch: number,
	corner: number,
	speed: { number },
	motion: { number }, -- chute, frein, durée
	colors: { Color3 },
	ink: number,
	z: number,
	mix: boolean?
): Style
	return {
		count = count,
		size = size,
		stretch = stretch,
		corner = corner,
		speed = speed,
		fall = motion[1],
		drag = motion[2],
		life = motion[3],
		colors = colors,
		ink = ink,
		z = z,
		mix = mix,
	}
end

-- L'éclatement de chaque élément, puis ce qui continue autour de la balle (`rate` par seconde).
local BURST: { [string]: { Style } } = {
	Slow = {
		style(26, { 16, 44 }, 1, 0.5, { 260, 760 }, { 1300, 0.8, 1.2 }, {
			Color3.fromHex("50beff"),
			Color3.fromHex("a8e4ff"),
			Color3.fromHex("2a7de0"),
		}, 3, 40, true),
	},
	Ice = {
		style(26, { 10, 22 }, 3, 0.1, { 500, 1300 }, { 160, 3.6, 1.3 }, {
			WHITE,
			Color3.fromHex("96f5ff"),
			Color3.fromHex("4fc3ff"),
		}, 3, 40, true),
		style(16, { 6, 14 }, 1, 0.5, { 300, 900 }, { 60, 3, 1.6 }, { WHITE }, 0, 41),
	},
	Frag = {
		style(16, { 22, 46 }, 1, 0.25, { 800, 1700 }, { 500, 3.2, 1.1 }, {
			Color3.fromHex("be6eff"),
			Color3.fromHex("7a3fe0"),
			Color3.fromHex("ffaaff"),
		}, 4, 40, true),
		style(14, { 5, 9 }, 9, 0.5, { 900, 1900 }, { 0, 3, 0.6 }, { Color3.fromHex("ffd0ff") }, 0, 39),
	},
	Fire = {
		style(22, { 40, 100 }, 1, 0.5, { 300, 1100 }, { -500, 3, 0.9 }, FLAME, 0, 12),
		style(22, { 9, 20 }, 1, 0.2, { 500, 1500 }, { 700, 1.6, 1.4 }, { GOLD, Color3.fromHex("ff8a1f") }, 2, 40, true),
	},
}
local LINGER: { [string]: { rate: number, style: Style } } = {
	Slow = {
		rate = 9,
		style = style(1, { 12, 26 }, 1, 0.5, { 60, 160 }, { -160, 0.5, 1 }, { Color3.fromHex("a8e4ff") }, 2, 12),
	},
	Ice = {
		rate = 16,
		style = style(1, { 6, 16 }, 1, 0.1, { 120, 320 }, { 90, 1, 1.1 }, { WHITE }, 0, 12),
	},
	Frag = {
		rate = 16,
		style = style(1, { 10, 22 }, 1, 0.2, { 260, 480 }, { 0, 2, 0.7 }, { Color3.fromHex("d89aff") }, 2, 12),
	},
	Fire = {
		rate = 55,
		style = style(1, { 34, 84 }, 1.25, 0.5, { 40, 190 }, { -900, 1.4, 0.75 }, FLAME, 0, 12),
	},
}
LINGER.Fire.style.tilt = 0

-- La machine --------------------------------------------------------------------------------------------------------

type Cell = { gui: Frame, scale: UIScale, kind: string }

local function makeCell(strip: Instance, kind: string): Cell
	local pair = POWER[(Config.Tribune.Balls :: any)[kind].Rarity].pair
	local gui = frame(strip, px(CELL - 14, CELL - 6), CENTER, WHITE, 4)
	Cartoon.paint(gui, pair, true)
	Cartoon.corner(gui, UDim.new(0, 20))
	Cartoon.outline(gui, 4)
	-- Halo clair derrière l'ombre, pour qu'elle se détache.
	round(gui, 96, UDim2.fromScale(0.5, 0.44), pair[1]:Lerp(WHITE, 0.45), 5)
	local slot = frame(gui, px(112, 112), UDim2.fromScale(0.5, 0.44), nil, 6)
	TribuneBalls.view(slot, kind, 6, SHADOW)
	return { gui = gui, scale = scaler(gui, 1), kind = kind }
end

local function machine(root: Frame): (Frame, Frame, { Frame }, { Frame })
	local body = frame(root, px(WIDTH, HEIGHT), middle(0, 10), WHITE, 2)
	body.Name = "Machine"
	Cartoon.paint(body, MACHINE, true)
	Cartoon.corner(body, UDim.new(0, 38))
	Cartoon.outline(body, 6)

	local window = frame(body, UDim2.new(1, -56, 0, CELL + 10), UDim2.new(0.5, 0, 0.5, -4), WHITE, 3)
	Cartoon.paint(window, Cartoon.WINDOW)
	Cartoon.corner(window, UDim.new(0, 22))
	Cartoon.outline(window, 5)
	local strip = frame(window, UDim2.fromScale(1, 1), CENTER, nil, 4)
	strip.ClipsDescendants = true
	-- Bords assombris (la bande tourne « vers le fond ») et reflet de vitre.
	for side = -1, 1, 2 do
		local shade = frame(window, UDim2.fromScale(0.2, 1), UDim2.fromScale(0.5 + side * 0.4, 0.5), SHADOW, 12)
		Cartoon.corner(shade, UDim.new(0, 22))
		fade(shade, if side < 0 then 0 else 180, { 0.05, 1 })
	end
	local glass = frame(window, UDim2.new(1, -16, 0.3, 0), UDim2.fromScale(0.5, 0.19), WHITE, 13)
	Cartoon.corner(glass, UDim.new(0, 16))
	fade(glass, 90, { 0.6, 0.95 })

	-- Ampoules sur le cadre.
	local bulbs = {}
	local function bulb(x: number, y: number)
		local b = round(body, 13, middle(x, y), GOLD, 5)
		Cartoon.outline(b, 2.5)
		table.insert(bulbs, b)
	end
	for i = 0, 15 do
		bulb(-WIDTH / 2 + 50 + i * (WIDTH - 100) / 15, -HEIGHT / 2 + 9)
	end
	for i = 0, 2 do
		bulb(WIDTH / 2 - 14, -46 + i * 40)
	end
	for i = 15, 0, -1 do
		bulb(-WIDTH / 2 + 50 + i * (WIDTH - 100) / 15, HEIGHT / 2 - 16)
	end
	for i = 2, 0, -1 do
		bulb(-WIDTH / 2 + 14, -46 + i * 40)
	end

	-- Curseurs : deux losanges dorés qui mordent sur la vitre.
	local cursors = {}
	for side = -1, 1, 2 do
		local cursor = frame(body, px(40, 40), middle(0, side * (CELL / 2 + 12) - 4), WHITE, 20)
		Cartoon.paint(cursor, Cartoon.YELLOW)
		Cartoon.corner(cursor, UDim.new(0, 8))
		Cartoon.outline(cursor, 5)
		cursor.Rotation = 45
		table.insert(cursors, cursor)
	end

	-- Titre sur un ruban.
	local title = frame(body, px(330, 58), UDim2.new(0.5, 0, 0, -32), WHITE, 24)
	for side = -1, 1, 2 do
		local tail = frame(title, px(60, 44), UDim2.new(0.5 + side * 0.5, side * 14, 0.5, 10), WHITE, 22)
		Cartoon.paint(tail, { Color3.fromHex("ff9a1f"), Color3.fromHex("c9620c") })
		Cartoon.corner(tail, UDim.new(0, 8))
		Cartoon.outline(tail, 4)
		tail.Rotation = side * 8
	end
	Cartoon.paint(title, Cartoon.YELLOW, true)
	Cartoon.corner(title, UDim.new(0, 16))
	Cartoon.outline(title, 5)
	local text = Cartoon.label(title, "Text", Cartoon.upper(Texts.TribuneDrawTitle), 34, WHITE, 3)
	text.AnchorPoint = Vector2.new(0.5, 0.5)
	text.Position = UDim2.fromScale(0.5, 0.44)
	text.Size = UDim2.fromScale(0.9, 0.7)
	text.ZIndex = 25
	return body, strip, bulbs, cursors
end

-- La révélation -----------------------------------------------------------------------------------------------------

local function reveal(root: Frame, veil: Frame, kind: string, power: Power): (Frame, Frame, TribuneBalls.View)
	local data = (Config.Tribune.Balls :: any)[kind]
	local color: Color3 = data.Color
	local light = color:Lerp(WHITE, 0.6)

	local flash = frame(veil, UDim2.fromScale(1, 1), CENTER, light, 2)
	flash.BackgroundTransparency = if power.shake > 0 then 0.1 else 0.5
	tween(flash, 0.45, { BackgroundTransparency = 1 })

	-- Rayons qui tournent derrière la balle, une fois sur deux plus courts.
	local rays = frame(root, px(10, 10), CENTER, nil, 3)
	for i = 1, power.rays do
		local long = if i % 2 == 0 then 1150 else 800
		local ray = frame(rays, px(if i % 2 == 0 then 44 else 26, long), CENTER, if i % 2 == 0 then color else light, 3)
		ray.Rotation = i * 180 / power.rays
		fade(ray, 90, { 1, 0.75, 0.2, 0.75, 1 })
	end
	scaler(rays, 0.2)
	tween(rays:FindFirstChildOfClass("UIScale") :: UIScale, 0.45, { Scale = 1 }, Enum.EasingStyle.Back)

	-- Halo en paliers, comme un dessin animé, et ondes de choc encrées.
	for i, size in { 420, 340, 262 } do
		local halo = round(root, 0, CENTER, color:Lerp(WHITE, (i - 1) * 0.3), 4 + i)
		halo.BackgroundTransparency = 0.72 - i * 0.12
		tween(halo, 0.4, { Size = px(size, size) }, Enum.EasingStyle.Back, i * 0.04)
	end
	for i, tint in { WHITE, color, light } do
		local ring = round(root, 160, CENTER, nil, 9)
		local stroke = Cartoon.outline(ring, 26, tint)
		tween(ring, 0.6, { Size = px(980, 980) }, Enum.EasingStyle.Quart, i * 0.07)
		tween(stroke, 0.6, { Thickness = 0 }, Enum.EasingStyle.Quad, i * 0.07)
	end

	-- La balle, énorme.
	local prize = frame(root, px(300, 300), CENTER, nil, 20)
	local view = TribuneBalls.view(prize, kind, 20)
	local pop = scaler(prize, 0.15)
	tween(pop, 0.5, { Scale = 1 }, Enum.EasingStyle.Back)

	-- Rareté sur un ruban au-dessus ; nom, effet et lancers en dessous.
	local ribbon = frame(root, px(280, 54), middle(0, -196), WHITE, 45)
	Cartoon.paint(ribbon, power.pair, true)
	Cartoon.corner(ribbon, UDim.new(0, 16))
	Cartoon.outline(ribbon, 5)
	ribbon.Rotation = -3
	local rarity = Cartoon.label(ribbon, "Rarity", (Texts.TribuneRarities :: any)[data.Rarity], 34, WHITE, 3)
	rarity.AnchorPoint = Vector2.new(0.5, 0.5)
	rarity.Position = UDim2.fromScale(0.5, 0.44)
	rarity.Size = UDim2.fromScale(0.88, 0.72)
	rarity.ZIndex = 46
	tween(scaler(ribbon, 0), 0.35, { Scale = 1 }, Enum.EasingStyle.Back, 0.12)

	local name = Cartoon.label(root, "Name", Cartoon.upper((Texts.TribuneBalls :: any)[kind]), 62, light, 5)
	name.AnchorPoint = Vector2.new(0.5, 0.5)
	name.Position = middle(0, 166)
	name.Size = px(WIDTH, 66)
	name.ZIndex = 46
	tween(scaler(name, 0), 0.35, { Scale = 1 }, Enum.EasingStyle.Back, 0.18)
	local effect = Cartoon.label(root, "Effect", (Texts.TribuneEffects :: any)[kind], 26, WHITE, 3)
	effect.AnchorPoint = Vector2.new(0.5, 0.5)
	effect.Position = middle(0, 211)
	effect.Size = px(WIDTH, 30)
	effect.ZIndex = 46
	tween(scaler(effect, 0), 0.3, { Scale = 1 }, Enum.EasingStyle.Back, 0.26)

	for i = 1, data.Throws do
		local slot = round(root, 58, middle((i - (data.Throws + 1) / 2) * 68, 262), WHITE, 45)
		Cartoon.paint(slot, power.pair, true)
		Cartoon.outline(slot, 4)
		local inner = frame(slot, UDim2.fromScale(0.92, 0.92), UDim2.fromScale(0.5, 0.47), nil, 46)
		TribuneBalls.view(inner, kind, 46, nil, true)
		local late = 0.35 + i * 0.1
		tween(scaler(slot, 0), 0.3, { Scale = 1 }, Enum.EasingStyle.Back, late)
		task.delay(late, function()
			if slot.Parent then
				Sounds.play("Graze", 0.9 + i * 0.12)
			end
		end)
	end
	return prize, rays, view
end

function TribuneDraw.play(screen: ScreenGui, kind: string)
	local t = Config.Tribune
	local power = POWER[(t.Balls :: any)[kind].Rarity]
	local began = os.clock()

	-- Tout est dans ce cadre : si la vague finit pendant le tirage, il disparaît et tout s'arrête avec lui.
	local stage = frame(screen, UDim2.fromScale(1, 1), CENTER, nil, 1)
	stage.Name = "Stage"
	local ended = ReplicatedStorage:GetAttributeChangedSignal("Phase"):Once(function()
		stage:Destroy()
	end)

	local veil = frame(stage, UDim2.new(1, 0, 1, 200), CENTER, Color3.fromRGB(14, 6, 34), 1) -- + barre du haut
	veil.Name = "Veil"
	veil.BackgroundTransparency = 1
	tween(veil, ENTER, { BackgroundTransparency = 0.6 })
	local root = frame(stage, px(WIDTH, 600), UDim2.fromScale(0.5, 0.46), nil, 2)
	root.Name = "Draw"
	local camera = workspace.CurrentCamera
	local view = if camera then camera.ViewportSize else Vector2.new(1280, 720)
	local fit = math.min(1.15, view.X / (WIDTH + 60), view.Y / 680)
	scaler(root, fit)

	local body, strip, bulbs, cursors = machine(root)
	local bodyScale = scaler(body, 0.2)
	tween(bodyScale, ENTER, { Scale = 1 }, Enum.EasingStyle.Back)

	-- La bande : la gagnante en TARGET, le reste au hasard à chances égales. Les cartes sorties resservent.
	local kinds: { string } = {}
	for i = 1, TARGET + 4 do
		kinds[i] = if i == TARGET then kind else t.Order[math.random(#t.Order)]
	end
	local shown: { [number]: Cell } = {}
	local spare: { Cell } = {}
	local reach = (WIDTH - 56) / CELL / 2 + 0.7
	local function cell(i: number): Cell
		for k, old in spare do
			if old.kind == kinds[i] then
				table.remove(spare, k)
				old.gui.Visible = true
				return old
			end
		end
		return makeCell(strip, kinds[i])
	end
	local function roll(offset: number)
		for i, old in shown do
			if math.abs(i - offset) > reach then
				old.gui.Visible = false
				table.insert(spare, old)
				shown[i] = nil
			end
		end
		for i = math.max(1, math.ceil(offset - reach)), math.min(#kinds, math.floor(offset + reach)) do
			local c = shown[i] or cell(i)
			shown[i] = c
			local away = i - offset
			c.gui.Position = middle(away * CELL, 0)
			c.gui.ZIndex = if math.abs(away) < 0.5 then 5 else 4
			c.scale.Scale = 1.04 - 0.24 * math.min(1, math.abs(away) / 1.6)
		end
	end

	local past = TARGET + math.random(24, 38) / 100 -- dépasse un peu, puis revient
	local start = 2.5
	local kick = 0 -- sursaut des curseurs
	local last = 0
	local bits: { Bit } = {}
	local prizeView: TribuneBalls.View? = nil
	local rays: Frame? = nil
	local revealed = 0
	local owed = 0 -- particules à émettre
	local shake = 0

	local function machineStep(clock: number, dt: number)
		local offset = past
		if clock < ENTER + SPIN then
			local a = math.clamp((clock - ENTER) / SPIN, 0, 1)
			offset = start + (past - start) * TweenService:GetValue(a, Enum.EasingStyle.Quart, Enum.EasingDirection.Out)
		else
			local a = math.min(1, (clock - ENTER - SPIN) / SETTLE)
			offset = past
				+ (TARGET - past) * TweenService:GetValue(a, Enum.EasingStyle.Back, Enum.EasingDirection.InOut)
		end
		roll(offset)
		local index = math.floor(offset + 0.5)
		if index ~= last then
			last = index
			kick = 1
			Sounds.play("Graze", 0.8 + index / TARGET * 0.8)
		end
		kick *= math.exp(-14 * dt)
		for i, cursor in cursors do
			local side = if i == 1 then -1 else 1
			cursor.Position = middle(0, side * (CELL / 2 + 12 + kick * 12) - 4)
		end
		-- Suspense : la gagnante tremble de plus en plus fort et toutes les ampoules clignotent.
		local tense = (clock - ENTER - SPIN - SETTLE) / SUSPENSE
		local winner = shown[TARGET]
		if tense > 0 and winner then
			winner.scale.Scale = 1.04 + 0.12 * tense
			winner.gui.Rotation = math.sin(clock * 70) * 7 * tense
		end
		for i, bulb in bulbs do
			local lit = if tense > 0 then math.floor(clock * 14) % 2 == 0 else (i + math.floor(clock * 12)) % 4 < 2
			bulb.BackgroundColor3 = if lit then Color3.fromHex("fff6b8") else Color3.fromHex("d1661a")
		end
	end

	local connection: RBXScriptConnection
	connection = RunService.RenderStepped:Connect(function(dt)
		local clock = os.clock() - began
		if not prizeView then
			machineStep(clock, dt)
			return
		end
		local since = clock - revealed
		TribuneBalls.turn(prizeView, since * 1.3 + 7 * (1 - math.exp(-4 * since)))
		if rays then
			rays.Rotation = since * 28
		end
		local linger = LINGER[kind]
		owed += dt * linger.rate
		while owed >= 1 do
			owed -= 1
			spray(root, bits, linger.style, 1)
		end
		stepBits(bits, dt)
		shake = power.shake * math.max(0, 1 - since / 0.45)
		root.Position = UDim2.new(0.5, (math.random() - 0.5) * 2 * shake, 0.46, (math.random() - 0.5) * 2 * shake)
	end)

	stage.Destroying:Once(function()
		connection:Disconnect()
		ended:Disconnect()
	end)

	task.wait(ENTER + SPIN + SETTLE)
	if not stage.Parent then
		return
	end
	tween(veil, SUSPENSE, { BackgroundTransparency = power.veil })
	task.wait(SUSPENSE)
	if not stage.Parent then
		return
	end

	Sounds.play("Milestone", 1)
	body:Destroy()
	local prize, spinning, ballView = reveal(root, veil, kind, power)
	rays = spinning
	revealed = os.clock() - began
	prizeView = ballView
	for _, s in BURST[kind] do
		spray(root, bits, s, power.bits)
	end

	-- Sortie : tout se range, la balle file vers le bouton « Lancer ».
	task.wait(math.max(0, t.DrawTime - LEAVE - (os.clock() - began)))
	if not stage.Parent then
		return
	end
	connection:Disconnect()
	prize.Parent = stage
	prize.Position = UDim2.fromScale(0.5, 0.46)
	local prizeScale = prize:FindFirstChildOfClass("UIScale") :: UIScale
	prizeScale.Scale = fit
	tween(root:FindFirstChildOfClass("UIScale") :: UIScale, LEAVE * 0.8, { Scale = 0 })
	tween(veil, LEAVE, { BackgroundTransparency = 1 })
	tween(prize, LEAVE, { Position = UDim2.new(0.5, 0, 1, -140) }, Enum.EasingStyle.Quad)
	tween(prizeScale, LEAVE, { Scale = 0.2 })
	task.wait(LEAVE)
	stage:Destroy()
end

return TribuneDraw
