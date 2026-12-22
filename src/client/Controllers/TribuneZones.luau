--!strict
-- Partie : les effets au sol des Tribunes (issue #248), dessinés comme un dessin animé : aplats, contours encrés,
-- petits volumes. Boîte à outils de Controllers/TribuneThrow, qui donne le dossier où tout ranger.
--   TribuneZones.target(dossier, at) : le cercle pointillé de la visée et de l'arrivée d'une balle.
--   TribuneZones.impact(dossier, at, balle) : l'éclatement à l'arrivée.
--   TribuneZones.zone(dossier, at, balle, durée) : flaque de gelée, plaque de glace, brasier ou bombe à morceaux.
-- Le bord pointillé est exactement à Config.Tribune.ZoneRadius ; ses traits s'éteignent un à un avec le temps restant.

local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Cartoon = require(script.Parent.Cartoon)
local Config = require(ReplicatedStorage.Shared.Config)
local TribuneBalls = require(script.Parent.TribuneBalls)

local TribuneZones = {}

local RADIUS = Config.Tribune.ZoneRadius
local PIXELS = 32 -- pixels par stud des dessins au sol
local DASHES = 24
local WHITE = Color3.new(1, 1, 1)
local GOLD = Color3.fromHex("ffe14d")
local CENTER = UDim2.fromScale(0.5, 0.5)
local CIRCLE = "rbxasset://textures/whiteCircle.png"
local SPARKLE = "rbxasset://textures/particles/sparkles_main.dds"

export type Target = { part: Part, paint: (Color3) -> () }

local function info(kind: string): any
	return (Config.Tribune.Balls :: any)[kind]
end

local function tween(object: Instance, time: number, props: { [string]: any }, style: Enum.EasingStyle?, late: number?)
	local how = TweenInfo.new(time, style or Enum.EasingStyle.Quad, Enum.EasingDirection.Out, 0, false, late or 0)
	TweenService:Create(object, how, props):Play()
end

-- Va-et-vient sans fin (arrêté quand l'objet est détruit).
local function sway(object: Instance, time: number, props: { [string]: any })
	local move = TweenService:Create(
		object,
		TweenInfo.new(time, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
		props
	)
	object.Destroying:Once(function()
		move:Cancel()
	end)
	move:Play()
end

local function anchor(size: Vector3, at: Vector3): Part
	local p = Instance.new("Part")
	p.Size = size
	p.Position = at
	p.Transparency = 1
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = false
	return p
end

-- Feuille de dessin posée au sol, de `width` studs de côté. `lift` : au-dessus du sol (ordre des feuilles).
local function sheet(folder: Instance, at: Vector3, width: number, lift: number): (Part, Frame)
	local p = anchor(Vector3.new(width, 0.05, width), at + Vector3.new(0, lift, 0))
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Top
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = PIXELS
	gui.LightInfluence = 0
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = p
	local root = Instance.new("Frame")
	root.BackgroundTransparency = 1
	root.AnchorPoint = Vector2.new(0.5, 0.5)
	root.Position = CENTER
	root.Size = UDim2.fromScale(1, 1)
	root.Parent = gui
	p.Parent = folder
	return p, root
end

-- Position et tailles en studs depuis le centre de la feuille.
local function shape(parent: Instance, x: number, y: number, w: number, h: number, color: Color3?, z: number): Frame
	local f = Instance.new("Frame")
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Position = UDim2.new(0.5, x * PIXELS, 0.5, y * PIXELS)
	f.Size = UDim2.fromOffset(w * PIXELS, h * PIXELS)
	f.BackgroundColor3 = color or WHITE
	f.BackgroundTransparency = if color then 0 else 1
	f.BorderSizePixel = 0
	f.ZIndex = z
	f.Parent = parent
	return f
end

local function disc(parent: Instance, x: number, y: number, radius: number, color: Color3?, z: number): Frame
	local f = shape(parent, x, y, radius * 2, radius * 2, color, z)
	Cartoon.corner(f, UDim.new(0.5, 0))
	return f
end

local function grow(object: Instance, time: number, from: number?, late: number?): UIScale
	local s = Instance.new("UIScale")
	s.Scale = from or 0
	s.Parent = object
	tween(s, time, { Scale = 1 }, Enum.EasingStyle.Back, late)
	return s
end

-- Cercle de traits encrés au bord exact de la zone ; il tourne lentement.
local function dashes(parent: Frame, color: Color3, z: number): (Frame, { Frame })
	local holder = shape(parent, 0, 0, 1, 1, nil, z)
	local list = {}
	for i = 1, DASHES do
		local angle = i / DASHES * math.pi * 2
		local r = RADIUS - 0.2
		local dash = shape(holder, math.cos(angle) * r, math.sin(angle) * r, 0.42, 1.2, color, z)
		dash.Rotation = math.deg(angle)
		Cartoon.corner(dash, UDim.new(0.5, 0))
		Cartoon.outline(dash, 5)
		list[i] = dash
	end
	local turn = TweenService:Create(holder, TweenInfo.new(12, Enum.EasingStyle.Linear, Enum.EasingDirection.Out, -1), {
		Rotation = 360,
	})
	holder.Destroying:Once(function()
		turn:Cancel()
	end)
	turn:Play()
	return holder, list
end

function TribuneZones.target(folder: Instance, at: Vector3): Target
	local p, root = sheet(folder, at, RADIUS * 2 + 2, 0.3)
	local fill = disc(root, 0, 0, RADIUS - 0.6, WHITE, 1)
	fill.BackgroundTransparency = 0.7
	local _, list = dashes(root, WHITE, 2)
	local cross = {}
	for i = 0, 1 do
		local bar = shape(root, 0, 0, 0.45, 2.4, WHITE, 3)
		bar.Rotation = i * 90
		Cartoon.corner(bar, UDim.new(0.5, 0))
		cross[i + 1] = bar
	end
	local painted: Color3? = nil
	return {
		part = p,
		paint = function(color: Color3)
			if color == painted then
				return
			end
			painted = color
			fill.BackgroundColor3 = color
			for _, dash in list do
				dash.BackgroundColor3 = color
			end
			for _, bar in cross do
				bar.BackgroundColor3 = color
			end
		end,
	}
end

-- Particules --------------------------------------------------------------------------------------------------------

type Puff = {
	texture: string?,
	colors: { Color3 }, -- au fil de la vie
	size: { number }, -- au fil de la vie, en studs
	life: number,
	speed: number,
	spread: number?, -- degrés
	rate: number?,
	fall: number?,
	drag: number?,
	glow: number?,
}

local function emitter(parent: Instance, puff: Puff): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Texture = puff.texture or CIRCLE
	local colors, sizes = {}, {}
	for i, color in puff.colors do
		table.insert(colors, ColorSequenceKeypoint.new((i - 1) / (#puff.colors - 1), color))
	end
	for i, size in puff.size do
		table.insert(sizes, NumberSequenceKeypoint.new((i - 1) / (#puff.size - 1), size, size * 0.25))
	end
	e.Color = ColorSequence.new(colors)
	e.Size = NumberSequence.new(sizes)
	e.Transparency = NumberSequence.new(0) -- aplats pleins : ils rétrécissent au lieu de s'effacer
	e.LightEmission = puff.glow or 0
	e.LightInfluence = 0
	e.Lifetime = NumberRange.new(puff.life * 0.6, puff.life)
	e.Speed = NumberRange.new(puff.speed * 0.5, puff.speed)
	e.SpreadAngle = Vector2.new(puff.spread or 180, puff.spread or 180)
	e.Rotation = NumberRange.new(0, 360)
	e.Drag = puff.drag or 0
	e.Acceleration = Vector3.new(0, puff.fall or 0, 0)
	e.Rate = puff.rate or 0
	e.Parent = parent
	return e
end

local FLAME = { GOLD, Color3.fromHex("ffa01f"), Color3.fromHex("ff5a1a"), Color3.fromHex("c91f2c") }

-- Traînée de particules de chaque balle en vol.
function TribuneZones.flight(parent: Instance, kind: string)
	local color: Color3 = info(kind).Color
	if kind == "Slow" then
		emitter(parent, {
			colors = { color:Lerp(WHITE, 0.4), color },
			size = { 0.7, 0.55, 0 },
			life = 0.7,
			speed = 4,
			rate = 34,
			fall = -45,
		})
	elseif kind == "Ice" then
		emitter(parent, { colors = { WHITE, color }, size = { 0.5, 1.7, 0 }, life = 0.45, speed = 2, rate = 26 })
		emitter(parent, {
			texture = SPARKLE,
			colors = { WHITE, color },
			size = { 1.5, 0 },
			life = 0.7,
			speed = 5,
			rate = 30,
			glow = 1,
		})
	elseif kind == "Frag" then
		emitter(parent, {
			colors = { Color3.fromHex("ffd0ff"), color, Color3.fromHex("7a3fe0") },
			size = { 1.2, 0.8, 0 },
			life = 0.45,
			speed = 3,
			rate = 45,
		})
	else
		emitter(parent, { colors = FLAME, size = { 2, 2.3, 1.2, 0 }, life = 0.5, speed = 3, rate = 70, fall = 14 })
		emitter(parent, {
			colors = { Color3.fromHex("4a3040"), Color3.fromHex("2a1a28") },
			size = { 0.4, 1.3, 0 },
			life = 0.9,
			speed = 3,
			rate = 16,
			fall = 8,
		})
	end
end

-- Débris : morceaux de la balle projetés, qui retombent à travers le sol.
local function chunks(folder: Instance, at: Vector3, kind: string)
	local color: Color3 = info(kind).Color
	for i = 1, 10 do
		local size = 0.5 + math.random() * 0.7
		local p: BasePart
		if kind == "Ice" then
			local tint = if i % 2 == 0 then color else WHITE
			p = TribuneBalls.spike(
				Vector3.new(size, size * 2, size),
				tint,
				Enum.Material.SmoothPlastic,
				CFrame.identity
			)
		else
			local block = anchor(Vector3.one * size, at)
			block.Shape = if kind == "Slow" then Enum.PartType.Ball else Enum.PartType.Block
			block.Transparency = 0
			block.Material = if kind == "Fire" and i % 2 == 0 then Enum.Material.Neon else Enum.Material.SmoothPlastic
			block.Color = if kind == "Fire" and i % 2 == 1
				then Color3.fromRGB(62, 26, 34)
				else color:Lerp(WHITE, (i % 3) * 0.25)
			p = block
		end
		local angle = i / 10 * math.pi * 2 + math.random() * 0.4
		p.Anchored = false
		p.Position = at + Vector3.new(0, 1, 0)
		p.AssemblyLinearVelocity = Vector3.new(math.cos(angle) * 22, 38 + math.random() * 26, math.sin(angle) * 22)
		p.AssemblyAngularVelocity = Vector3.new(math.random(-20, 20), math.random(-20, 20), math.random(-20, 20))
		p.Parent = folder
		Debris:AddItem(p, 0.9)
	end
end

function TribuneZones.impact(folder: Instance, at: Vector3, kind: string)
	local color: Color3 = info(kind).Color
	local light = color:Lerp(WHITE, 0.6)
	local p, root = sheet(folder, at, RADIUS * 3.4, 0.35)
	Debris:AddItem(p, 0.8)
	-- Éclair en étoile, puis trois ondes : encre, couleur, blanc.
	for i = 0, 5 do
		local spike = shape(root, 0, 0, 1.6, RADIUS * (if i % 2 == 0 then 3 else 2), WHITE, 5)
		spike.Rotation = i * 30
		Cartoon.corner(spike, UDim.new(0.5, 0))
		tween(spike, 0.22, { Size = UDim2.fromOffset(0, RADIUS * 3.2 * PIXELS) })
	end
	for i, tint in { Cartoon.INK, color, WHITE } do
		local ring = disc(root, 0, 0, 1.5, nil, 5 - i)
		local stroke = Cartoon.outline(ring, 70 - i * 14, tint)
		local wide = RADIUS * 3 * PIXELS
		tween(ring, 0.5, { Size = UDim2.fromOffset(wide, wide) }, Enum.EasingStyle.Quart, (i - 1) * 0.04)
		tween(stroke, 0.5, { Thickness = 0 }, Enum.EasingStyle.Quad, (i - 1) * 0.04)
	end

	local holder = anchor(Vector3.one, at + Vector3.new(0, 1, 0))
	holder.Parent = folder
	Debris:AddItem(holder, 1.6)
	emitter(
		holder,
		{ texture = SPARKLE, colors = { WHITE, light }, size = { 17, 8, 0 }, life = 0.2, speed = 0, glow = 1 }
	):Emit(2)
	local clouds = if kind == "Fire" then FLAME else { light, color, color:Lerp(Cartoon.INK, 0.35) }
	emitter(holder, { colors = clouds, size = { 1.2, 3, 2, 0 }, life = 0.75, speed = 30, drag = 5, fall = 6 }):Emit(20)
	emitter(holder, {
		texture = SPARKLE,
		colors = { WHITE, color },
		size = { 2.2, 1.4, 0 },
		life = 0.9,
		speed = 48,
		drag = 3,
		fall = -30,
		glow = 1,
	}):Emit(18)
	chunks(folder, at, kind)
end

-- Les zones ---------------------------------------------------------------------------------------------------------

type Build = (folder: Instance, at: Vector3, root: Frame, holder: Part, life: number) -> ()
local draw: { [string]: Build } = {}

-- Contour d'encre fait maison autour d'une forme de plusieurs disques : la même, un peu plus grande, dessous.
local function blob(root: Frame, discs: { Vector3 }, color: Color3, border: number, z: number): { Frame }
	local list = {}
	for _, d in discs do
		if border > 0 then
			disc(root, d.X, d.Y, d.Z + border, Cartoon.INK, z)
		end
	end
	for _, d in discs do
		table.insert(list, disc(root, d.X, d.Y, d.Z, color, z + 1))
	end
	return list
end

function draw.Slow(folder, at, root, holder)
	local color: Color3 = info("Slow").Color
	local deep = color:Lerp(Color3.fromRGB(10, 50, 200), 0.5)
	local edge, inside = { Vector3.new(0, 0, 6.2) }, { Vector3.new(-0.2, -0.35, 5.3) }
	for i = 1, 11 do
		local angle = i / 11 * math.pi * 2
		local r = 1.35 + (i * 5 % 4) * 0.2
		local far = 7.5 - r
		table.insert(edge, Vector3.new(math.cos(angle) * far, math.sin(angle) * far, r))
		table.insert(
			inside,
			Vector3.new(math.cos(angle) * (far - 0.75), math.sin(angle) * (far - 0.75) - 0.35, r * 0.85)
		)
	end
	blob(root, edge, deep, 0.3, 1)
	for i, bump in blob(root, inside, color, 0, 3) do
		if i > 1 then
			local wide = bump.Size.X.Offset * 1.16
			sway(bump, 0.7 + i % 3 * 0.2, { Size = UDim2.fromOffset(wide, wide) })
		end
	end
	-- Remous et reflets.
	for i, r in { 4.4, 2.6 } do
		local swirl = disc(root, 0.2 * i, 0.1, r, nil, 6)
		Cartoon.outline(swirl, 9, color:Lerp(WHITE, 0.45))
		local tight = (r - 0.7) * 2 * PIXELS
		sway(swirl, 1.1, { Size = UDim2.fromOffset(tight, tight) })
	end
	for _, s in { Vector3.new(-3.6, -3.9, 1), Vector3.new(-1.7, -4.9, 0.5), Vector3.new(4, 3, 0.4) } do
		local shine = shape(root, s.X, s.Y, s.Z * 2.6, s.Z * 1.1, WHITE, 7)
		shine.Rotation = -38
		Cartoon.corner(shine, UDim.new(0.5, 0))
	end
	-- Bulles en volume qui gonflent puis éclatent.
	for i = 1, 7 do
		local angle = i * 2.4
		local r = 1.5 + (i * 3 % 5)
		local wide = 0.9 + (i % 3) * 0.45
		local bubble = anchor(Vector3.one * 0.1, at + Vector3.new(math.cos(angle) * r, 0.2, math.sin(angle) * r))
		bubble.Shape = Enum.PartType.Ball
		bubble.Material = Enum.Material.SmoothPlastic
		bubble.Color = color:Lerp(WHITE, 0.35)
		bubble.Transparency = 0
		bubble.Parent = folder
		local swell = TweenService:Create(
			bubble,
			TweenInfo.new(0.8 + i * 0.11, Enum.EasingStyle.Back, Enum.EasingDirection.Out, -1, false, i * 0.13),
			{ Size = Vector3.one * wide }
		)
		bubble.Destroying:Once(function()
			swell:Cancel()
		end)
		swell:Play()
	end
	emitter(
		holder,
		{ colors = { WHITE, color }, size = { 0.2, 0.6, 0 }, life = 1.4, speed = 4, spread = 15, rate = 12 }
	)
end

function draw.Ice(folder, at, root, holder)
	local color: Color3 = info("Ice").Color
	-- Plaque taillée : trois carrés tournés font une étoile à 12 pointes ; encre, bleu, clair, blanc.
	for layer, look in
		{
			{ side = 10.9, color = Cartoon.INK },
			{ side = 10.3, color = Color3.fromHex("3fa9f5") },
			{ side = 9.2, color = color },
			{ side = 6.4, color = color:Lerp(WHITE, 0.6) },
		}
	do
		for i = 0, 2 do
			shape(root, 0, 0, look.side, look.side, look.color, layer).Rotation = i * 30
		end
	end
	-- Flocon au centre, reflets et fêlures.
	local flake = shape(root, 0, 0, 1, 1, nil, 6)
	for i = 0, 5 do
		local arm = shape(flake, 0, 0, 1, 7.6, nil, 6)
		arm.Rotation = i * 60
		for _, bar in { { 0, -1.9, 3.8, 0 }, { -0.55, -2.9, 1.6, 45 }, { 0.55, -2.9, 1.6, -45 } } do
			local line = shape(arm, bar[1], bar[2], 0.42, bar[3], Color3.fromHex("3fa9f5"), 6)
			line.Rotation = -bar[4]
			Cartoon.corner(line, UDim.new(0.5, 0))
		end
	end
	sway(flake, 2.5, { Rotation = 30 })
	for i, s in { -4.6, -3.7, 4.4 } do
		local shine = shape(root, s, if s < 0 then -2 else 2.6, 0.45, 3.4 - i * 0.7, WHITE, 7)
		shine.Rotation = 38
		Cartoon.corner(shine, UDim.new(0.5, 0))
	end
	-- Cristaux qui jaillissent sur le bord, par bouquets.
	local crystals = Instance.new("Model")
	for i = 1, 12 do
		local angle = i / 12 * math.pi * 2 + (i % 2) * 0.12
		local tall = if i % 3 == 0 then 3 elseif i % 3 == 1 then 1.9 else 1.3
		local wide = 0.7 + tall * 0.2
		local base = CFrame.new(at + Vector3.new(math.cos(angle) * 6.9, 0, math.sin(angle) * 6.9))
			* CFrame.Angles(0, -angle, 0)
			* CFrame.Angles(0, 0, -0.3 - (i % 2) * 0.15)
		local tint = if i % 2 == 0 then color else color:Lerp(Color3.fromHex("3fa9f5"), 0.5)
		local crystal = TribuneBalls.spike(Vector3.new(wide, tall, wide), tint, Enum.Material.SmoothPlastic, base)
		local goal = { Size = crystal.Size, CFrame = crystal.CFrame }
		crystal.Size = Vector3.new(wide * 0.4, 0.05, wide * 0.4)
		crystal.CFrame = base
		crystal.Parent = crystals
		tween(crystal, 0.35, goal, Enum.EasingStyle.Back, 0.05 + i * 0.025)
	end
	local ink = Instance.new("Highlight")
	ink.FillTransparency = 1
	ink.OutlineColor = Cartoon.INK
	ink.DepthMode = Enum.HighlightDepthMode.Occluded
	ink.Parent = crystals
	crystals.Parent = folder
	emitter(holder, {
		texture = SPARKLE,
		colors = { WHITE, color },
		size = { 0, 1.8, 0 },
		life = 1.1,
		speed = 3,
		spread = 25,
		rate = 16,
		glow = 1,
	})
	emitter(holder, { colors = { WHITE, WHITE }, size = { 0.1, 0.32, 0 }, life = 2, speed = 3, spread = 40, rate = 14 })
end

function draw.Fire(folder, at, root, holder, life)
	local color: Color3 = info("Fire").Color
	local ignite = Config.Tribune.FireIgnite
	-- D'abord la braise : sol noirci, et un disque rouge qui remplit la zone au moment où elle s'allume.
	disc(root, 0, 0, RADIUS - 0.3, Cartoon.INK, 1).BackgroundTransparency = 0.25
	local fuse = disc(root, 0, 0, 0.2, Color3.fromHex("d9262e"), 2)
	fuse.BackgroundTransparency = 0.15
	local full = (RADIUS - 0.6) * 2 * PIXELS
	TweenService:Create(fuse, TweenInfo.new(ignite, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
		Size = UDim2.fromOffset(full, full),
	}):Play()
	local smoke = emitter(holder, {
		colors = { Color3.fromHex("4a3040"), Color3.fromHex("2a1a28") },
		size = { 0.3, 1.4, 0 },
		life = 1,
		speed = 7,
		spread = 12,
		rate = 16,
	})
	task.delay(ignite, function()
		if not holder.Parent then
			return
		end
		smoke.Enabled = false
		TribuneZones.impact(folder, at, "Fire")
		-- Lave en paliers, qui bouillonne.
		for i, tint in { Color3.fromHex("ff5a1f"), color:Lerp(GOLD, 0.35), Color3.fromHex("fff0a0") } do
			local discs = { Vector3.new(0, 0, 6.3 - i * 1.35) }
			for k = 1, 9 do
				local angle = k / 9 * math.pi * 2 + i
				local far = 7 - i * 1.45
				table.insert(discs, Vector3.new(math.cos(angle) * far, math.sin(angle) * far, 0.75 + (k * 5 % 3) * 0.2))
			end
			for k, bump in blob(root, discs, tint, 0, 2 + i * 2) do
				if k > 1 and i == 2 then -- un seul palier bouge : plus léger, et ça bouillonne autant
					local wide = bump.Size.X.Offset * 1.35
					sway(bump, 0.3 + k % 4 * 0.09, { Size = UDim2.fromOffset(wide, wide) })
				end
			end
		end
		-- Langues de feu en volume : orange dehors, jaune dedans, encrées.
		local tongues = Instance.new("Model")
		for i = 1, 14 do
			local outer = i <= 9
			local angle = if outer then i / 9 * math.pi * 2 else i / 5 * math.pi * 2 + 0.5
			local far = if outer then 6.4 else 3.2
			local tall = if outer then 2.6 + (i % 3) * 0.8 else 4 + (i % 2) * 0.9
			local base = CFrame.new(at + Vector3.new(math.cos(angle) * far, 0, math.sin(angle) * far))
				* CFrame.Angles(0, -angle, 0)
			local tint = if outer then Color3.fromHex("ff6a1a") else GOLD
			local tongue = TribuneBalls.spike(Vector3.new(1.5, tall, 1.5), tint, Enum.Material.SmoothPlastic, base)
			local low = tall * 0.45
			tongue.Size = Vector3.new(1.7, low, 1.7)
			tongue.CFrame = base * CFrame.new(0, low / 2, 0)
			tongue.Parent = tongues
			sway(tongue, 0.16 + (i % 4) * 0.05, {
				Size = Vector3.new(1.2, tall, 1.2),
				CFrame = base * CFrame.Angles(0.14, 0, 0.16) * CFrame.new(0, tall / 2, 0),
			})
		end
		local ink = Instance.new("Highlight")
		ink.FillTransparency = 1
		ink.OutlineColor = Color3.fromHex("7a1020")
		ink.DepthMode = Enum.HighlightDepthMode.Occluded
		ink.Parent = tongues
		tongues.Parent = folder
		emitter(
			holder,
			{ colors = FLAME, size = { 0.8, 1.5, 0.9, 0 }, life = 0.8, speed = 9, spread = 12, rate = 34, fall = 6 }
		)
		emitter(holder, {
			colors = { GOLD, color },
			size = { 0.35, 0.3, 0 },
			life = 1.6,
			speed = 13,
			spread = 30,
			rate = 22,
			glow = 0.6,
		})
		local glow = Instance.new("PointLight")
		glow.Color = color
		glow.Range = 14
		glow.Brightness = 0.8
		glow.Parent = holder
		Debris:AddItem(tongues, life - ignite)
	end)
end

function draw.Frag(folder, at, root, holder, life)
	local color: Color3 = info("Frag").Color
	local count = Config.Tribune.FragCount
	disc(root, 0, 0, RADIUS - 0.5, Cartoon.INK, 1)
	disc(root, 0, 0, RADIUS - 0.85, Color3.fromHex("5a24b8"), 2)
	disc(root, 0, 0, RADIUS - 2.4, Color3.fromHex("7a3fe0"), 2)
	-- Une flèche par morceau : c'est par là qu'il partira.
	for i = 1, count do
		local arm = shape(root, 0, 0, 1, 1, nil, 3)
		arm.Rotation = i / count * 360
		for k = 1, 3 do
			local chevron = shape(arm, 0, -(2.2 + k * 1.35), 1.05, 1.05, Color3.fromHex("ffd0ff"), 3)
			chevron.Rotation = 45
			Cartoon.corner(chevron, UDim.new(0, 8))
			Cartoon.outline(chevron, 5)
			grow(chevron, 0.18, 0, k * 0.1)
		end
	end
	-- La balle posée au sol gonfle, tremble et s'ouvre.
	local bomb = TribuneBalls.build("Frag")
	local center = at + Vector3.new(0, 1.7, 0)
	bomb:PivotTo(CFrame.new(center))
	bomb:ScaleTo(1.15)
	for _, piece in bomb:GetChildren() do
		if piece:IsA("BasePart") and piece.Name == "Piece" then
			local out = (piece.Position - center).Unit
			local move = TweenInfo.new(life, Enum.EasingStyle.Back, Enum.EasingDirection.In)
			TweenService:Create(piece, move, { Position = piece.Position + out * 1.5 }):Play()
		elseif piece:IsA("BasePart") then
			sway(piece, 0.08, { Size = piece.Size * 1.25 })
		end
	end
	local ink = Instance.new("Highlight")
	ink.FillColor = WHITE
	ink.FillTransparency = 1
	ink.OutlineColor = Cartoon.INK
	ink.DepthMode = Enum.HighlightDepthMode.Occluded
	ink.Parent = bomb
	TweenService:Create(ink, TweenInfo.new(life, Enum.EasingStyle.Quart, Enum.EasingDirection.In), {
		FillTransparency = 0.1,
	}):Play()
	bomb.Parent = folder
	Debris:AddItem(bomb, life)
	emitter(
		holder,
		{ texture = SPARKLE, colors = { WHITE, color }, size = { 1.6, 0 }, life = 0.4, speed = 14, rate = 50, glow = 1 }
	)
end

function TribuneZones.zone(parent: Instance, at: Vector3, kind: string, life: number)
	local folder = Instance.new("Folder")
	folder.Name = kind
	folder.Parent = parent
	local _, root = sheet(folder, at, RADIUS * 2 + 2, 0.2)
	local scale = grow(root, 0.35, 0.25)
	local holder = anchor(Vector3.new(RADIUS * 1.3, 0.2, RADIUS * 1.3), at + Vector3.new(0, 0.4, 0))
	holder.Parent = folder
	draw[kind](folder, at, root, holder, life)

	local _, edge = sheet(folder, at, RADIUS * 2 + 2, 0.3)
	local _, list = dashes(edge, info(kind).Color:Lerp(WHITE, 0.5), 1)
	for i, dash in list do
		task.delay(life * i / DASHES, function()
			dash.Visible = false
		end)
	end
	-- Fin : le dessin se referme juste avant la limite, puis tout part (deux animations d'une même taille s'annulent :
	-- la seconde n'est créée qu'à son heure).
	task.delay(math.max(0.35, life - 0.2), function()
		tween(scale, 0.2, { Scale = 0 })
	end)
	Debris:AddItem(folder, life)
end

return TribuneZones
