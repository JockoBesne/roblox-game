--!strict
-- Hub : l'intérieur d'un portail (Controllers/ArenaPortals), fait en interface sur une pièce invisible, au milieu de l'arche.
-- Fermé : pierre sombre, « ? » et cadenas. Ouvert : l'arène en profondeur (elle se décale quand on bouge, comme par une
-- vraie fenêtre) au fond d'un tourbillon à sa couleur. PLAY NOW : un vortex violet, sans dessin.
-- Tout ce qui bouge est dans un masque en forme d'arche : rien ne déborde. Le masque est rond en bas aussi ; ce bas rond
-- est caché sous le sol (un cadre coupé au ras du sol garderait des coins carrés, voir Arenas.arch).
-- Une boîte à outils : ni init ni start.

local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Badge = require(script.Parent.Badge)
local Cartoon = require(script.Parent.Cartoon)
local XPBar = require(script.Parent.XPBar)

-- art/portails/portails.py : tourbillon de bord, spirale pleine, anneau, éclat (cases de 512, blanc à teinter).
local SHEET = "rbxassetid://75490574423385"
local CELL = 512
local EDGE, FULL, RING, FLASH = Vector2.new(0, 0), Vector2.new(1, 0), Vector2.new(0, 1), Vector2.new(1, 1)

local WHITE = Color3.new(1, 1, 1)
local STONE: Cartoon.Pair = { Color3.fromHex("463a72"), Color3.fromHex("1f1740") }
local FAR = 60 -- studs : au-delà, une image sur trois suffit
local SIGN_PIXELS = 24 -- par stud, pour « ? » et le cadenas
local DEPTH = 5 -- studs : l'arène est dessinée à cette distance derrière l'arche

local OUT = TweenInfo.new(0.75, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
local FADE = TweenInfo.new(0.55, Enum.EasingStyle.Quad, Enum.EasingDirection.In)

type Bit = { image: ImageLabel, x: number, phase: number, speed: number, spin: number, falls: boolean }
type Layer = { image: ImageLabel, speed: number, depth: number }
type Face = {
	mask: CanvasGroup,
	content: Frame?,
	art: ImageLabel?,
	layers: { Layer },
	bits: { Bit },
	core: ImageLabel?,
	waves: { ImageLabel },
	rim: UIGradient,
	side: number, -- 1 devant, -1 derrière : gauche et droite s'inversent
}
export type Window = {
	part: Part,
	color: Color3,
	width: number,
	height: number,
	pixels: number, -- par stud
	faces: { Face },
	light: PointLight,
	sparks: ParticleEmitter,
	opened: number?, -- os.clock() de l'ouverture
	angle: number,
	last: number,
	tick: number,
}
export type Look = {
	art: ((parent: Instance) -> ImageLabel?)?, -- dessin vu au fond ; absent : vortex
	sprites: { { number } },
	falls: boolean?, -- particules qui tombent (feuilles) au lieu de monter
	count: number,
	sparks: number, -- étincelles par seconde devant l'arche
}

local PortalWindow = { SHEET = SHEET, EDGE = EDGE, FULL = FULL, RING = RING }

local function cell(parent: Instance, name: string, which: Vector2, size: number, color: Color3, z: number): ImageLabel
	local image = Instance.new("ImageLabel")
	image.Name = name
	image.AnchorPoint = Vector2.new(0.5, 0.5)
	image.BackgroundTransparency = 1
	image.Image = SHEET
	image.ImageRectOffset = which * CELL
	image.ImageRectSize = Vector2.new(CELL, CELL)
	image.ImageColor3 = color
	image.Size = UDim2.fromOffset(size, size)
	image.ZIndex = z
	image.Parent = parent
	return image
end
PortalWindow.cell = cell -- un dessin de la planche, pour un autre écran (Controllers/QueuePortal)

local function tween(object: Instance, info: TweenInfo, goal: { [string]: any })
	TweenService:Create(object, info, goal):Play()
end

-- Centre de l'ouverture visible, en pixels (la pièce descend sous le sol).
local function middle(w: Window): Vector2
	return Vector2.new(w.width, w.height) * w.pixels / 2
end

local function surface(w: Window, name: string, face: Enum.NormalId, pixels: number): SurfaceGui
	local gui = Instance.new("SurfaceGui")
	gui.Name = name
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = pixels
	gui.LightInfluence = 0
	gui.Brightness = 1.25
	gui.ClipsDescendants = true
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling -- sinon les dessins sortent du masque
	gui.Parent = w.part
	return gui
end

local function buildFace(w: Window, face: Enum.NormalId): Face
	local k = w.pixels
	local gui = surface(w, face.Name, face, k)
	local mask = Instance.new("CanvasGroup")
	mask.Name = "Mask"
	mask.BorderSizePixel = 0
	mask.Size = UDim2.fromScale(1, 1)
	mask.BackgroundColor3 = Cartoon.INK -- pas de dégradé ici : il teinterait tout le contenu
	Cartoon.corner(mask, UDim.new(0.5, 0))
	mask.Parent = gui

	-- Liseré : contour foncé, puis filet de couleur dont le reflet tourne.
	local function border(name: string, inset: number, thickness: number, color: Color3): UIStroke
		local f = Instance.new("Frame")
		f.Name = name
		f.BackgroundTransparency = 1
		f.Position = UDim2.fromOffset(inset, inset)
		f.Size = UDim2.new(1, -2 * inset, 1, -2 * inset)
		f.ZIndex = 5
		Cartoon.corner(f, UDim.new(0.5, 0))
		f.Parent = gui
		return Cartoon.outline(f, thickness, color)
	end
	local thick = w.width / 6.4 * k
	border("Ink", 0.3 * thick, 0.3 * thick, Cartoon.INK)
	local rim = Instance.new("UIGradient")
	rim.Color = ColorSequence.new(Color3.fromHex("6d6496"))
	rim.Parent = border("Rim", 0.34 * thick, 0.15 * thick, WHITE)

	return {
		mask = mask,
		layers = {},
		bits = {},
		waves = {},
		rim = rim,
		side = if face == Enum.NormalId.Front then 1 else -1,
	}
end

local function ghost(name: string, size: Vector3, at: CFrame): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = false, false, false, false
	p.Transparency = 1
	p.Size = size
	p.CFrame = at
	return p
end

-- foot : milieu du bas de l'ouverture, au ras du sol, tourné vers le joueur ; width et height en studs.
function PortalWindow.new(
	parent: Instance,
	foot: CFrame,
	width: number,
	height: number,
	color: Color3,
	both: boolean?
): Window
	local size = Vector3.new(width, height + width / 2, 0.1)
	local part = ghost("PortalWindow", size, foot * CFrame.new(0, height - size.Y / 2, 0))

	-- Étincelles devant l'arche : une boîte plus petite que l'ouverture, des vies courtes et peu de vitesse.
	local box = ghost("Sparks", Vector3.new(width * 0.7, height * 0.7, 0.6), foot * CFrame.new(0, height * 0.45, -0.5))
	box.Parent = part
	local sparks = Instance.new("ParticleEmitter")
	sparks.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	sparks.Color = ColorSequence.new(WHITE, color)
	sparks.LightEmission = 0.8
	sparks.Lifetime = NumberRange.new(0.7, 1.3)
	sparks.Speed = NumberRange.new(0.3, 0.8)
	sparks.Rotation = NumberRange.new(0, 360)
	sparks.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.3, 0.35, 0.1),
		NumberSequenceKeypoint.new(1, 0),
	})
	sparks.Rate = 0
	sparks.Parent = box
	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = width * 2
	light.Brightness = 0
	light.Parent = box

	local w: Window = {
		part = part,
		color = color,
		width = width,
		height = height,
		pixels = (if width > 9 then 40 else 60) * (if UserInputService.TouchEnabled then 0.7 else 1), -- téléphone : plus léger
		faces = {},
		light = light,
		sparks = sparks,
		angle = 0,
		last = os.clock(),
		tick = math.random(0, 2), -- les fenêtres lointaines ne travaillent pas toutes sur la même image
	}
	table.insert(w.faces, buildFace(w, Enum.NormalId.Front))
	if both then
		table.insert(w.faces, buildFace(w, Enum.NormalId.Back))
	end
	part.Parent = parent
	return w
end

-- Portail fermé : un tourbillon éteint, « ? » et un cadenas.
function PortalWindow.lock(w: Window)
	local c = middle(w)
	for _, face in w.faces do
		local door = Instance.new("Frame")
		door.Name = "Door"
		door.BorderSizePixel = 0
		Cartoon.paint(door, STONE)
		door.Size = UDim2.fromScale(1, 1)
		door.Parent = face.mask
		local swirl = cell(door, "Swirl", EDGE, c.Y * 2.5, Color3.fromHex("6a5aa6"), 1)
		swirl.ImageTransparency = 0.72
		swirl.Position = UDim2.fromOffset(c.X, c.Y)
		table.insert(face.layers, { image = swirl, speed = 0.12, depth = 0 })
	end
	-- Un texte s'arrête à 100 px de haut : panneau à part, aux pixels plus gros.
	local signs = surface(w, "Signs", Enum.NormalId.Front, SIGN_PIXELS)
	signs.ZOffset = 1
	local function sign(name: string, value: string, y: number, height: number, stroke: number)
		local text = Cartoon.label(signs, name, value, 100, Cartoon.MUTED, stroke)
		text.AnchorPoint = Vector2.new(0.5, 0.5)
		text.Position = UDim2.fromOffset(w.width / 2 * SIGN_PIXELS, y * w.height * SIGN_PIXELS)
		text.Size = UDim2.fromOffset(height * SIGN_PIXELS, height * SIGN_PIXELS)
	end
	sign("Unknown", "?", 0.4, 4.4, 3)
	local lock = Badge.icon(signs, "Lock", "Still") -- la partie qui ouvre le portail le fait trembler
	lock.Name = "Lock"
	lock.AnchorPoint = Vector2.new(0.5, 0.5)
	lock.SizeConstraint = Enum.SizeConstraint.RelativeXY
	lock.Position = UDim2.fromOffset(w.width / 2 * SIGN_PIXELS, 0.74 * w.height * SIGN_PIXELS)
	lock.Size = UDim2.fromOffset(2.2 * SIGN_PIXELS, 2.2 * SIGN_PIXELS)
end

-- Ce qu'on voit par le portail ouvert, dans `content` (même taille que le masque).
local function fill(w: Window, face: Face, content: Frame, look: Look)
	local c = middle(w)
	local centre = UDim2.fromOffset(c.X, c.Y)
	local light, dark = w.color:Lerp(WHITE, 0.45), w.color:Lerp(Cartoon.INK, 0.72)
	local round = 2 * c.Y
	local function layer(
		which: Vector2,
		size: number,
		color: Color3,
		clear: number,
		z: number,
		speed: number,
		depth: number
	)
		local image = cell(content, "Swirl", which, size, color, z)
		image.ImageTransparency = clear
		image.Position = centre
		table.insert(face.layers, { image = image, speed = speed, depth = depth })
	end

	Cartoon.paint(content, { w.color:Lerp(Cartoon.INK, 0.35), dark })
	if look.art then
		local art = look.art(content)
		if art then
			art.AnchorPoint = Vector2.new(0.5, 0.5)
			art.ZIndex = 1
			face.art = art
		end
		-- Deux tourbillons de bord : l'ombre foncée tourne derrière le clair, plus lentement.
		layer(EDGE, round * 1.42, dark, 0.4, 3, -0.35, 1.2)
		layer(EDGE, round * 1.3, w.color:Lerp(WHITE, 0.15), 0.12, 4, -0.7, 0.4)
	else
		-- Vortex : trois spirales à des profondeurs différentes, un cœur lumineux et des ondes qui en sortent.
		layer(FULL, round * 1.7, w.color:Lerp(Cartoon.INK, 0.6), 0, 1, -0.3, 7)
		layer(FULL, round * 1.35, w.color, 0.15, 2, -0.6, 4)
		layer(EDGE, round * 1.3, light, 0.2, 4, -0.95, 0.5)
		face.core = XPBar.picture(content, XPBar.GLOW, c, round * 0.55, 3, { WHITE, light })
		for _ = 1, 2 do
			local wave = cell(content, "Wave", RING, 0, light, 3)
			wave.Position = centre
			table.insert(face.waves, wave)
		end
	end
	for i = 1, look.count do
		local size = w.pixels * (0.35 + 0.3 * math.random())
		local image = XPBar.picture(content, look.sprites[(i - 1) % #look.sprites + 1], c, size, 5, { WHITE, w.color })
		table.insert(face.bits, {
			image = image,
			x = math.random(),
			phase = i / look.count,
			speed = 0.16 + 0.1 * math.random(),
			spin = math.random(-60, 60),
			falls = look.falls == true,
		})
	end
end

-- Avant l'ouverture : la serrure tremble et gonfle, l'énergie se concentre.
local function charge(w: Window)
	local c = middle(w)
	for _, face in w.faces do
		local glow = cell(face.mask, "Charge", FLASH, 0, w.color:Lerp(WHITE, 0.5), 3)
		glow.Position = UDim2.fromOffset(c.X, c.Y)
		tween(glow, TweenInfo.new(0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
			Size = UDim2.fromOffset(c.X * 2.4, c.X * 2.4),
			Rotation = 90,
		})
	end
	local signs = w.part:FindFirstChild("Signs")
	local lock = signs and signs:FindFirstChild("Lock") :: GuiObject?
	local mark = signs and signs:FindFirstChild("Unknown") :: GuiObject?
	if lock and mark then
		lock.Rotation = -14
		tween(lock, TweenInfo.new(0.06, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, 8, true), { Rotation = 14 })
		tween(lock, TweenInfo.new(0.5), { Size = UDim2.fromOffset(3.6 * SIGN_PIXELS, 3.6 * SIGN_PIXELS) })
		tween(mark, TweenInfo.new(0.5, Enum.EasingStyle.Back, Enum.EasingDirection.In), { Size = UDim2.new() })
	end
	task.wait(0.5)
end

-- Gerbe vers le joueur : la seule chose qui sort de l'arche.
local function burst(w: Window)
	local e = w.sparks:Clone()
	e.Rate = 0
	e.EmissionDirection = Enum.NormalId.Front
	e.SpreadAngle = Vector2.new(55, 55)
	e.Speed = NumberRange.new(7, 17)
	e.Drag = 4
	e.Lifetime = NumberRange.new(0.6, 1.2)
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.9, 0.3), NumberSequenceKeypoint.new(1, 0) })
	e.Parent = w.sparks.Parent
	e:Emit(34)
	task.delay(1.4, function()
		e:Destroy()
	end)
end

-- Remplit la fenêtre et l'allume. animated : la serrure tremble, puis un anneau d'énergie ouvre le passage (attend 0,5 s).
function PortalWindow.open(w: Window, look: Look, animated: boolean)
	local c = middle(w)
	local centre = UDim2.fromOffset(c.X, c.Y)
	local light = w.color:Lerp(WHITE, 0.5)
	local full = 2.5 * c.Y -- diamètre qui couvre toute l'ouverture
	if animated then
		charge(w)
		w.opened = os.clock()
		local signs = w.part:FindFirstChild("Signs")
		if signs then
			signs:Destroy()
		end
	end

	for _, face in w.faces do
		local content = Instance.new("Frame")
		content.Name = "Content"
		content.BorderSizePixel = 0
		content.Size = UDim2.fromOffset(2 * c.X, (w.height + w.width / 2) * w.pixels)
		content.ZIndex = 4
		local doorLayers = #face.layers
		fill(w, face, content, look)
		face.content = content
		face.rim.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, w.color),
			ColorSequenceKeypoint.new(0.4, light),
			ColorSequenceKeypoint.new(0.5, WHITE),
			ColorSequenceKeypoint.new(0.6, light),
			ColorSequenceKeypoint.new(1, w.color),
		})
		if not animated then
			content.Parent = face.mask
			continue
		end

		-- Rond qui grandit ; son contenu, centré et de taille fixe, ne bouge pas : il se découvre.
		local reveal = Instance.new("CanvasGroup")
		reveal.Name = "Reveal"
		reveal.BackgroundTransparency = 1
		reveal.AnchorPoint = Vector2.new(0.5, 0.5)
		reveal.Position = centre
		reveal.ZIndex = 4
		Cartoon.corner(reveal, UDim.new(0.5, 0))
		content.Position = UDim2.new(0.5, -c.X, 0.5, -c.Y)
		content.Parent = reveal
		reveal.Parent = face.mask
		tween(reveal, OUT, { Size = UDim2.fromOffset(full, full) })
		-- 1,25 : le trait de l'anneau est à 80 % de sa case
		local ring = cell(face.mask, "Ring", RING, 0, light, 5)
		ring.Position = centre
		tween(ring, OUT, { Size = UDim2.fromOffset(full * 1.25, full * 1.25), Rotation = 80 })
		local glow = face.mask:FindFirstChild("Charge") :: ImageLabel?
		if glow then
			glow.ZIndex = 6
			tween(glow, FADE, {
				Size = UDim2.fromOffset(full * 1.6, full * 1.6),
				ImageTransparency = 1,
				Rotation = 160,
			})
		end
		task.delay(OUT.Time + 0.1, function()
			content.Position = UDim2.new()
			content.Parent = face.mask
			for _ = 1, doorLayers do
				table.remove(face.layers, 1) -- le tourbillon de la porte
			end
			for _, name in { "Reveal", "Ring", "Charge", "Door" } do
				local old = face.mask:FindFirstChild(name)
				if old then
					old:Destroy()
				end
			end
		end)
	end

	w.sparks.Rate = look.sparks
	w.light.Brightness = 0.9
	if animated then
		w.light.Brightness = 5
		tween(w.light, TweenInfo.new(1.4), { Brightness = 0.9 })
		burst(w)
	end
end

-- Quelqu'un vient d'entrer : le tourbillon s'emballe et une gerbe en sort.
function PortalWindow.surge(w: Window)
	w.opened = os.clock()
	w.light.Brightness = 6
	tween(w.light, TweenInfo.new(1.4), { Brightness = 0.9 })
	burst(w)
end

-- À chaque image : rotation, profondeur, particules. Une fenêtre hors de vue ne coûte rien.
function PortalWindow.update(w: Window, camera: Camera)
	local eye = camera.CFrame
	local foot = w.part.CFrame * CFrame.new(0, (w.part.Size.Y - w.height) / 2, 0) -- centre de l'ouverture
	local toward = foot.Position - eye.Position
	local distance = toward.Magnitude
	w.tick += 1
	if (distance > 30 and eye.LookVector:Dot(toward) < distance * 0.3) or (distance > FAR and w.tick % 3 ~= 0) then
		return
	end
	local now = os.clock()
	local dt = math.min(now - w.last, 0.1)
	w.last = now
	-- Juste après l'ouverture le tourbillon part très vite, puis se calme.
	local age = now - (w.opened or 0)
	w.angle += dt * (1 + 9 * math.exp(-age * 2.2))
	local c = middle(w)
	local here = foot:PointToObjectSpace(eye.Position)

	for _, face in w.faces do
		local ahead = -here.Z * face.side -- distance de l'œil devant la vitre
		if ahead <= 0 then
			continue -- caméra de l'autre côté
		end
		-- Point de la vitre où l'œil voit un objet placé `depth` studs derrière elle, en pixels depuis le centre.
		local function shift(depth: number): Vector2
			local k = depth / (ahead + depth) * w.pixels
			return Vector2.new(
				math.clamp(-here.X * face.side * k, -c.X * 0.6, c.X * 0.6),
				math.clamp(-here.Y * k, -c.Y * 0.35, c.Y * 0.35)
			)
		end
		for _, layer in face.layers do
			local s = shift(layer.depth)
			layer.image.Rotation = math.deg(w.angle * layer.speed) % 360
			layer.image.Position = UDim2.fromOffset(c.X + s.X, c.Y + s.Y)
		end
		face.rim.Rotation = (w.angle * 70) % 360

		local art = face.art
		if art then
			local s = shift(DEPTH)
			-- Taille vue à travers la vitre, jamais plus petite que l'ouverture décalée ; zoom pendant l'ouverture.
			local size = math.max(
				15 * w.pixels * ahead / (ahead + DEPTH),
				2 * (c.Y + math.abs(s.Y)),
				2 * (c.X + math.abs(s.X))
			) * (1 + 0.6 * math.exp(-age * 3))
			art.Position = UDim2.fromOffset(c.X + s.X, c.Y + s.Y)
			art.Size = UDim2.fromOffset(size, size)
		end
		local core = face.core
		if core then
			local s = shift(6)
			local size = c.Y * (1.1 + 0.12 * math.sin(now * 2.4))
			core.Position = UDim2.fromOffset(c.X + s.X, c.Y + s.Y)
			core.Size = UDim2.fromOffset(size, size)
		end
		for i, wave in face.waves do
			local t = (now * 0.32 + i / #face.waves) % 1
			local size = 2.9 * c.Y * t * t
			wave.Size = UDim2.fromOffset(size, size)
			wave.ImageTransparency = 0.35 + 0.65 * t
		end
		for _, bit in face.bits do
			local t = (now * bit.speed + bit.phase) % 1
			local image = bit.image
			if core then
				-- Aspirée en spirale vers le cœur
				local a = bit.x * 2 * math.pi + t * 5
				local r = (1 - t) ^ 0.8
				local s = shift(5 * t)
				image.Position =
					UDim2.fromOffset(c.X * (1 + 0.95 * r * math.cos(a)) + s.X, c.Y * (1 + 0.9 * r * math.sin(a)) + s.Y)
			else
				local sway = 0.07 * math.sin(now * 1.3 + bit.phase * 20)
				local y = if bit.falls then t else 1 - t
				image.Position = UDim2.fromOffset(c.X * 2 * (0.12 + 0.76 * bit.x + sway), c.Y * 2 * y)
			end
			image.Rotation = now * bit.spin % 360
			image.ImageTransparency = 1 - math.min(1, 4 * t, 4 * (1 - t))
		end
	end
end

return PortalWindow
