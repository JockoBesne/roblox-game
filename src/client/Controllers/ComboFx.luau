--!strict
-- Effets des grands paliers de combo (Controllers/Combo) : un geste par palier, tous les 50 à partir de x150 (x200,
-- MACHIAVELLIAN, a le sien dans Combo).
-- - Infinity (x150, INFINITE AURA) : deux comètes, rose et or, qui tracent un « ∞ » derrière le chiffre.
-- - Storm (x250, HIGH VOLTAGE) : petits éclairs nets qui claquent au bord du texte, avec une lueur à chaque coup.
-- - Void (x300, LIMITLESS) : trou noir dessiné, à plat derrière le chiffre, dont la lumière coule et ondule ; des
--   filaments s'étirent en tombant dedans (spaghettification). Presque rien au-dessus ni en dessous : on y voit les balles.
-- - Nova (x350, SUPERNOVA) : l'étoile explose après le trou noir ; des vagues de rayons plats partent du chiffre.
-- - Glitch (x400, GOD MODE) : copies cyan et magenta du texte qui se décalent, sursauts de parasites, pixels qui s'échappent.
-- - Wings (x450, ASCENDED) : deux ailes de lumière qui battent de chaque côté du chiffre.
-- - Cosmic (x500, TRANSCENDENT) : texte arc-en-ciel qui défile, étoiles en orbite devant et derrière.
-- ComboFx.set(frame, style) pose ces calques sur un cadre qui contient des TextLabel (le compteur au-dessus de la tête,
-- le grand titre à l'écran) ; nil les retire. ComboFx.step(clock), une fois par image, les anime. Ils suivent la
-- transparence du premier texte du cadre : ils s'effacent avec lui.
-- ComboFx.entrance(style, head) : anneaux au sol, au moment où le palier est atteint. Au ras du sol, ils ne cachent
-- pas les balles.
-- Une boîte à outils, comme Badge ; start() charge seulement l'image du trou noir. Images : le trou noir (art/combos), sinon les taches et étoiles fournies par Roblox.

local ContentProvider = game:GetService("ContentProvider")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Ballistics = require(ReplicatedStorage.Shared.Util.Ballistics)
local CharacterFx = require(script.Parent.CharacterFx)

local ComboFx = {}

export type Style = "Infinity" | "Storm" | "Void" | "Nova" | "Glitch" | "Wings" | "Cosmic"
type Animate = (clock: number, fade: number) -> () -- fade : 0 = visible, 1 = effacé
type Layers = { style: Style, box: Frame, text: TextLabel, animate: Animate, restore: () -> () }

-- Réglages visuels (le graphiste peut les ajuster ici). Tailles en hauteurs du cadre.
local STAR = "rbxasset://textures/particles/sparkles_main.dds"
local GLOW = "rbxasset://textures/particles/explosion01_implosion_main.dds" -- tache de lumière douce
local CYAN = Color3.fromRGB(0, 255, 240)
local MAGENTA = Color3.fromRGB(255, 0, 165)
local WHITE = Color3.new(1, 1, 1)
local PULL = { Color3.fromRGB(255, 50, 195), Color3.fromRGB(140, 40, 255), Color3.fromRGB(20, 140, 255) } -- trou noir
local HOT = Color3.fromRGB(255, 225, 255) -- lumière juste avant d'être avalée
-- Planche du trou noir, faite par art/combos/trou_noir.py (mêmes nombres là-bas).
local VORTEX = "rbxassetid://90786448047712" -- publiée dans le groupe
local VORTEX_CELL = Vector2.new(512, 146) -- une image de la planche, en pixels
local VORTEX_COLUMNS, VORTEX_FRAMES = 2, 14
local VORTEX_FPS = 14
local VORTEX_WIDTH = 4.8 -- largeur du trou noir et de ses bras : la boule en fait 13 %
-- Particules d'interface, de plus en plus nombreuses (en plus des étincelles de Controllers/Combo).
local NOODLES = 8 -- filaments étirés par le trou noir
local PIXELS = 12 -- pixels qui s'échappent du texte
local ORBITING = 14 -- étoiles en orbite
local BEADS = 20 -- morceaux des deux comètes du « ∞ »
local TAIL = 2.5 -- longueur de leur traînée, en radians : à deux, elles dessinent presque tout le « ∞ » (2π)
local BOLTS, JOINTS = 4, 5 -- éclairs, et segments de chacun
local BOLT_LASTS = 0.22 -- durée d'un éclair
local RAYS = 16 -- rayons de la supernova, en deux vagues
local FEATHERS = 6 -- plumes par aile
local ROSE, GOLD = Color3.fromRGB(255, 70, 160), Color3.fromRGB(255, 200, 60) -- comètes
local VOLT = { Color3.fromRGB(255, 225, 40), Color3.fromRGB(40, 130, 255) } -- halo des éclairs
local BURN = { Color3.fromRGB(255, 245, 190), Color3.fromRGB(255, 110, 40), Color3.fromRGB(200, 0, 130) } -- rayon : départ, milieu, fin
local ICE = Color3.fromRGB(120, 205, 255) -- bout des plumes
local SATURATION = 0.8 -- couleurs de l'arc-en-ciel (0 : blanc, 1 : pur)
local GLITCH_RATE = 15 -- changements par seconde des parasites
local GLITCH_LASTS = 0.2 -- durée d'un sursaut de parasites

local active: { [Frame]: Layers } = {}

local function star(parent: Instance): ImageLabel
	local image = Instance.new("ImageLabel")
	image.BackgroundTransparency = 1
	image.Image = STAR
	image.AnchorPoint = Vector2.new(0.5, 0.5)
	image.ZIndex = 0
	image.Parent = parent
	return image
end

-- Carré centré, de côté = hauteur du cadre : dedans, une échelle de 1 vaut une hauteur dans les deux sens.
local function square(box: Frame): Frame
	local frame = Instance.new("Frame")
	frame.Name = "Square"
	frame.BackgroundTransparency = 1
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Position = UDim2.fromScale(0.5, 0.5)
	frame.Size = UDim2.fromScale(1, 1)
	frame.SizeConstraint = Enum.SizeConstraint.RelativeYY
	frame.Parent = box
	return frame
end

-- Demi-largeur du texte affiché, en hauteurs du cadre.
local function reach(text: TextLabel, area: Frame): number
	return math.clamp(text.TextBounds.X / 2 / math.max(area.AbsoluteSize.Y, 1), 0.6, 3.5)
end

-- Tache de lumière douce, étirée par sa taille.
local function glow(area: Frame): ImageLabel
	local image = star(area)
	image.Image = GLOW
	return image
end

local function infinity(box: Frame, text: TextLabel): Animate
	local area = square(box)
	local beads = {}
	for i = 1, BEADS do
		local bead = if i <= 2 then star(area) else glow(area) -- une étoile en tête de chaque comète
		bead.ImageColor3 = if i <= 2 then WHITE else (if i % 2 == 0 then ROSE else GOLD)
		table.insert(beads, bead)
	end
	return function(clock, fade)
		local width = reach(text, area) + 0.6 -- les deux boucles dépassent du texte
		for i, bead in beads do
			local tail = (i - 1) // 2 / (BEADS / 2) -- 0 : tête, vers 1 : bout de la traînée
			local angle = clock * 2.6 + i % 2 * math.pi - tail * TAIL
			bead.Position =
				UDim2.fromScale(0.5 + width * math.cos(angle), 0.5 + 1.1 * math.sin(angle) * math.cos(angle))
			if i <= 2 then
				bead.Size = UDim2.fromScale(0.55, 0.55)
			else
				-- Couché dans le sens de la course et assez long pour toucher le suivant : un ruban, pas des points.
				local along, up = -width * math.sin(angle), 1.1 * math.cos(2 * angle)
				bead.Rotation = math.deg(math.atan2(up, along))
				bead.Size =
					UDim2.fromScale(math.sqrt(along * along + up * up) * TAIL / BEADS * 7, 0.34 * (1 - 0.6 * tail))
			end
			bead.ImageTransparency = math.max(fade, 0.75 * tail)
		end
	end
end

type Bolt = { halos: { Frame }, cores: { Frame }, at: number, next: number }

-- Nouveau tracé : part du bord du texte et zigzague vers l'extérieur, jamais deux fois pareil.
local function strike(bolt: Bolt, half: number)
	local around = 2 * math.pi * math.random()
	local x, y = half * math.cos(around), 0.42 * math.sin(around)
	local heading = around + 1.6 * (math.random() - 0.5)
	local side = if math.random() < 0.5 then -1 else 1
	for i, core in bolt.cores do
		local angle = heading + side * (0.3 + 0.6 * math.random())
		side = -side
		local long = (0.13 + 0.17 * math.random()) * (1 - 0.1 * i)
		local nextX, nextY = x + long * math.cos(angle), y + long * math.sin(angle)
		local thick = 0.05 * (1 - 0.15 * i) -- s'amincit vers le bout
		for _, piece in { core, bolt.halos[i] } do
			piece.Position = UDim2.fromScale(0.5 + (x + nextX) / 2, 0.5 + (y + nextY) / 2)
			piece.Rotation = math.deg(angle)
		end
		core.Size = UDim2.fromScale(long + thick, thick)
		bolt.halos[i].Size = UDim2.fromScale(long + 3 * thick, 3 * thick)
		x, y = nextX, nextY
	end
end

local function storm(box: Frame, text: TextLabel): Animate
	local area = square(box)
	local flare = glow(area) -- lueur derrière le texte à chaque coup
	flare.Position = UDim2.fromScale(0.5, 0.5)
	flare.ImageColor3 = VOLT[2]
	flare.ZIndex = -1
	local function pieces(color: Color3, zIndex: number): { Frame }
		local list = {}
		for _ = 1, JOINTS do
			local piece = Instance.new("Frame")
			piece.AnchorPoint = Vector2.new(0.5, 0.5)
			piece.BorderSizePixel = 0
			piece.BackgroundColor3 = color
			piece.BackgroundTransparency = 1
			piece.ZIndex = zIndex
			local corner = Instance.new("UICorner")
			corner.CornerRadius = UDim.new(0.5, 0) -- bouts ronds : les segments se raccordent
			corner.Parent = piece
			piece.Parent = area
			table.insert(list, piece)
		end
		return list
	end
	local bolts: { Bolt } = {}
	for i = 1, BOLTS do
		table.insert(bolts, { halos = pieces(VOLT[i % 2 + 1], 2), cores = pieces(WHITE, 3), at = 0, next = 0 })
	end
	return function(clock, fade)
		local half = reach(text, area)
		local light = 0
		for index, bolt in bolts do
			if clock >= bolt.next then
				strike(bolt, half)
				bolt.at = clock
				bolt.next = clock + BOLT_LASTS + 0.2 * math.random()
			end
			local age = math.min((clock - bolt.at) / BOLT_LASTS, 1)
			local off = math.max(fade, age * age * age) -- net, puis coupé
			if index == 1 then
				light = 1 - age -- la lueur suit un seul éclair (3 fois par seconde) : avec les quatre, elle clignoterait
			end
			for i, core in bolt.cores do
				core.BackgroundTransparency = off
				bolt.halos[i].BackgroundTransparency = math.max(off, 0.45)
			end
		end
		flare.Size = UDim2.fromScale(2.6 * half, 1.5)
		flare.ImageTransparency = math.max(fade, 1 - 0.6 * light)
	end
end

local function nova(box: Frame, text: TextLabel): Animate
	local area = square(box)
	local core = glow(area)
	core.Position = UDim2.fromScale(0.5, 0.5)
	core.ImageColor3 = BURN[2]
	core.ZIndex = -1
	local rays = {}
	for _ = 1, RAYS do
		table.insert(rays, glow(area))
	end
	return function(clock, fade)
		local half = reach(text, area)
		local beat = clock * 0.8 % 0.5 * 2 -- 0 : une vague part, 1 : la suivante arrive
		local size = 1.5 - 0.4 * beat
		core.Size = UDim2.fromScale(half + size, size)
		core.ImageTransparency = math.max(fade, 0.35 + 0.35 * beat)
		for i, ray in rays do
			local wave = clock * 0.8 + i % 2 / 2
			local trip = wave % 1
			local out = 1 - (1 - trip) * (1 - trip) -- part vite, puis ralentit
			local angle = i * 2 * math.pi / RAYS + 0.7 * math.floor(wave) -- une autre direction à chaque vague
			local x, y = math.cos(angle) * (half + 0.9), math.sin(angle) * 0.85 -- plat : on voit les balles
			local far = 0.35 + 0.65 * out
			ray.Position = UDim2.fromScale(0.5 + x * far, 0.5 + y * far)
			ray.Rotation = math.deg(math.atan2(y, x))
			ray.Size = UDim2.fromScale(1.15 * (1 - 0.5 * trip), 0.3 * (1 - 0.6 * trip))
			ray.ImageColor3 = if trip < 0.4
				then BURN[1]:Lerp(BURN[2], trip / 0.4)
				else BURN[2]:Lerp(BURN[3], (trip - 0.4) / 0.6)
			ray.ImageTransparency = math.max(fade, 1 - trip * 10, trip * trip)
		end
	end
end

local function wings(box: Frame, text: TextLabel): Animate
	local area = square(box)
	local feathers = {}
	for i = 1, 2 * FEATHERS do
		local feather = glow(area)
		feather.ImageColor3 = WHITE:Lerp(ICE, (i - 1) // 2 / (FEATHERS - 1))
		table.insert(feathers, feather)
	end
	return function(clock, fade)
		local root = reach(text, area) * 0.8 -- l'aile sort de derrière le texte
		local flap = math.sin(clock * 3.2)
		for i, feather in feathers do
			local side = if i % 2 == 0 then 1 else -1
			local rank = (i - 1) // 2 / (FEATHERS - 1) -- 0 : plume du haut, la plus longue ; 1 : celle du bas
			local angle = math.rad(62 - 72 * rank + flap * (14 - 8 * rank)) -- au-dessus de l'horizontale
			local long = 1.5 - 0.75 * rank
			local x, y = side * math.cos(angle), -math.sin(angle)
			feather.Position = UDim2.fromScale(0.5 + side * root + x * long * 0.42, 0.55 + y * long * 0.42)
			feather.Rotation = math.deg(math.atan2(y, x))
			feather.Size = UDim2.fromScale(long * 1.25, 0.34)
			feather.ImageTransparency = math.max(fade, 0.1 + 0.25 * rank)
		end
	end
end

local function void(box: Frame): Animate
	local area = square(box)
	local vortex = star(area)
	vortex.Image = VORTEX
	vortex.ImageRectSize = VORTEX_CELL
	vortex.Position = UDim2.fromScale(0.5, 0.5)
	vortex.Size = UDim2.fromScale(VORTEX_WIDTH, VORTEX_WIDTH * VORTEX_CELL.Y / VORTEX_CELL.X)
	vortex.ZIndex = -1 -- derrière les filaments
	local noodles = {}
	for _ = 1, NOODLES do
		local noodle = star(area)
		noodle.Image = GLOW
		table.insert(noodles, noodle)
	end
	return function(clock, fade)
		local frame = math.floor(clock * VORTEX_FPS) % VORTEX_FRAMES
		vortex.ImageRectOffset = VORTEX_CELL * Vector2.new(frame % VORTEX_COLUMNS, frame // VORTEX_COLUMNS)
		vortex.ImageTransparency = fade
		for i, noodle in noodles do
			local fall = (clock * 0.55 + i / NOODLES) % 1 -- 0 : au loin, 1 : avalé
			local angle = i * 2.4 + 1.2 * fall
			local x, y = math.cos(angle), math.sin(angle) * 0.3
			local long = 0.12 + 1.1 * fall * fall -- il s'allonge et s'amincit en tombant
			local far = 2.1 - 1.5 * fall * fall - 0.3 * fall
			noodle.ImageColor3 = PULL[i % #PULL + 1]:Lerp(HOT, fall * fall)
			noodle.Position = UDim2.fromScale(0.5 + x * far, 0.5 + y * far)
			noodle.Size = UDim2.fromScale(long * 1.5, 0.24 - 0.13 * fall)
			noodle.Rotation = math.deg(math.atan2(y, x)) -- pointé vers la boule
			noodle.ImageTransparency = math.max(fade, 1 - fall * 5, 1 - (1 - fall) * 6)
		end
	end
end

local NOISE = { "#", "0", "/", "%", "1", "X" }

local function scramble(text: string): string
	return (
		string.gsub(text, "%w", function(letter: string)
			return if math.random() < 0.35 then NOISE[math.random(#NOISE)] else letter
		end)
	)
end

local function glitch(frame: Frame, box: Frame, text: TextLabel): Animate
	local copies = {}
	for _, from in frame:GetChildren() do
		if not from:IsA("TextLabel") then
			continue
		end
		for side = -1, 1, 2 do
			local copy = from:Clone()
			for _, child in copy:GetChildren() do
				if not child:IsA("UITextSizeConstraint") then
					child:Destroy() -- ni contour ni dégradé : une couleur franche
				end
			end
			copy.TextColor3 = if side < 0 then CYAN else MAGENTA
			copy.ZIndex = 0
			copy.Parent = box
			table.insert(copies, { from = from, label = copy, side = side })
		end
	end
	local area = square(box)
	local bars: { Frame } = {}
	for i = 1, 3 do
		local bar = Instance.new("Frame")
		bar.AnchorPoint = Vector2.new(0.5, 0.5)
		bar.BorderSizePixel = 0
		bar.BackgroundColor3 = ({ CYAN, MAGENTA, WHITE })[i]
		bar.ZIndex = 2 -- devant le texte
		bar.Visible = false
		bar.Parent = area
		table.insert(bars, bar)
	end
	local pixels: { Frame } = {}
	for i = 1, PIXELS do
		local pixel = bars[1]:Clone()
		pixel.BackgroundColor3 = if i % 2 == 0 then CYAN else MAGENTA
		pixel.ZIndex = 0
		pixel.Visible = true
		pixel.Parent = area
		table.insert(pixels, pixel)
	end
	local lastBeat, nextBurst, burstUntil = -1, 0, 0
	return function(clock, fade)
		for _, copy in copies do
			copy.label.TextTransparency = math.max(fade, 0.1)
		end
		for _, bar in bars do
			bar.BackgroundTransparency = math.max(fade, 0.15)
		end
		local beat = math.floor(clock * GLITCH_RATE)
		if beat == lastBeat then
			return
		end
		lastBeat = beat
		if clock >= nextBurst then
			burstUntil = clock + GLITCH_LASTS
			nextBurst = clock + 0.9 + 1.1 * math.random()
		end
		local wild = clock < burstUntil
		local height = area.AbsoluteSize.Y
		for _, copy in copies do
			-- 3 pixels de plus que le contour du texte, sinon il cacherait la copie.
			local shift = 3 + height * (if wild then 0.05 + 0.12 * math.random() else 0.03)
			local drop = if wild then height * 0.08 * (math.random() - 0.5) else 0
			copy.label.Position = copy.from.Position + UDim2.fromOffset(copy.side * shift, drop)
			copy.label.Text = if wild then scramble(copy.from.Text) else copy.from.Text
			copy.label.Visible = copy.from.Visible
		end
		local half = reach(text, area)
		for _, bar in bars do
			bar.Visible = wild
			bar.Position = UDim2.fromScale(0.5 + half * (math.random() - 0.5), math.random())
			bar.Size = UDim2.fromScale(half * (0.4 + math.random()), 0.03 + 0.04 * math.random())
		end
		for i, pixel in pixels do
			local trip = clock * 0.8 + i / PIXELS
			local away = trip % 1 -- 0 : sort du texte, 1 : loin et disparu
			local angle = i * 2.4 + 1.7 * math.floor(trip) -- une autre direction à chaque départ
			pixel.Position = UDim2.fromScale(
				0.5 + math.cos(angle) * half * (0.7 + 0.6 * away),
				0.5 + math.sin(angle) * (0.35 + 0.45 * away)
			)
			pixel.Size = UDim2.fromScale(0.11 * (1 - away), 0.11 * (1 - away))
			pixel.BackgroundTransparency = math.max(fade, away * away)
		end
	end
end

-- Arc-en-ciel ; `shift` le fait défiler.
local function rainbow(shift: number): ColorSequence
	local points = {}
	for i = 0, 6 do
		table.insert(points, ColorSequenceKeypoint.new(i / 6, Color3.fromHSV((i / 7 + shift) % 1, SATURATION, 1)))
	end
	return ColorSequence.new(points)
end

local function cosmic(frame: Frame, box: Frame, text: TextLabel): (Animate, () -> ())
	local gradients: { [UIGradient]: number } = {} -- dégradés du cadre → leur angle d'avant
	local glows: { ImageLabel } = {} -- rayons derrière le texte
	for _, item in frame:GetDescendants() do
		if item:IsA("UIGradient") then
			gradients[item] = item.Rotation
			item.Rotation = 0
		elseif item:IsA("ImageLabel") then
			table.insert(glows, item)
		end
	end
	local area = square(box)
	local stars = {}
	for _ = 1, ORBITING do
		table.insert(stars, star(area))
	end
	local function animate(clock: number, fade: number)
		local colors = rainbow(-clock * 0.35)
		for gradient in gradients do
			gradient.Color = colors
		end
		for _, halo in glows do
			halo.ImageColor3 = Color3.fromHSV(clock * 0.2 % 1, SATURATION, 1)
		end
		local width = reach(text, area) + 0.2
		for i, image in stars do
			local angle = clock * 2.4 + i * 2 * math.pi / ORBITING
			local side, depth = math.cos(angle), math.sin(angle) -- depth : 1 = devant, -1 = derrière
			image.Position = UDim2.fromScale(0.5 + side * width, 0.5 + 0.3 * depth + 0.18 * side) -- orbite penchée
			local size = 0.34 + 0.12 * depth
			image.Size = UDim2.fromScale(size, size)
			image.ZIndex = if depth > 0 then 2 else 0
			image.Rotation = clock * 90 % 360
			image.ImageColor3 = Color3.fromHSV((i / ORBITING + clock * 0.1) % 1, SATURATION, 1)
			image.ImageTransparency = math.max(fade, 0.25 - 0.25 * depth)
		end
	end
	return animate, function()
		for gradient, rotation in gradients do
			gradient.Rotation = rotation
		end
	end
end

ComboFx.rainbow = rainbow -- aussi pour les étincelles de Controllers/Combo

-- Pose les calques d'un style sur le cadre (rien à faire s'il les a déjà), nil les retire.
function ComboFx.set(frame: Frame, style: Style?)
	local current = active[frame]
	if (if current then current.style else nil) == style then
		return
	end
	if current then
		current.restore()
		current.box:Destroy()
		active[frame] = nil
	end
	local text = frame:FindFirstChildWhichIsA("TextLabel")
	if not (style and text) then
		return
	end
	local box = Instance.new("Frame")
	box.Name = "ComboFx"
	box.BackgroundTransparency = 1
	box.Size = UDim2.fromScale(1, 1)
	box.Parent = frame
	local animate: Animate
	local restore = function() end
	if style == "Infinity" then
		animate = infinity(box, text)
	elseif style == "Storm" then
		animate = storm(box, text)
	elseif style == "Nova" then
		animate = nova(box, text)
	elseif style == "Wings" then
		animate = wings(box, text)
	elseif style == "Void" then
		animate = void(box)
	elseif style == "Glitch" then
		animate = glitch(frame, box, text)
	else
		animate, restore = cosmic(frame, box, text)
	end
	active[frame] = { style = style, box = box, text = text, animate = animate, restore = restore }
end

function ComboFx.step(clock: number)
	for frame, layers in active do
		if not frame:IsDescendantOf(game) then
			ComboFx.set(frame, nil) -- tête retirée : départ du joueur, réapparition
		elseif frame.Visible then
			layers.animate(clock, layers.text.TextTransparency)
		end
	end
end

-- Entrée en scène d'un palier : `head`, position de la tête du joueur.
function ComboFx.entrance(style: Style, head: Vector3)
	local at = Vector3.new(head.X, Ballistics.arena().Y + 0.1, head.Z) -- au sol, même franchi en plein saut
	if style == "Infinity" then
		CharacterFx.ring(at, ColorSequence.new(ROSE, GOLD), 18, 0.6)
		task.delay(0.15, CharacterFx.ring, at + Vector3.new(0, 0.03, 0), ColorSequence.new(GOLD, ROSE), 12, 0.6)
	elseif style == "Storm" then
		-- Trois coups secs.
		for i = 0, 2 do
			local color = ColorSequence.new(WHITE, VOLT[i % 2 + 1])
			task.delay(0.1 * i, CharacterFx.ring, at + Vector3.new(0, 0.03 * i, 0), color, 14 + 5 * i, 0.3)
		end
	elseif style == "Nova" then
		-- L'étoile s'effondre, puis explose en deux ondes.
		CharacterFx.ring(at, ColorSequence.new(BURN[2]), 16, 0.25, true)
		task.delay(0.25, CharacterFx.ring, at, ColorSequence.new(BURN[1], BURN[2]), 32, 0.7)
		task.delay(0.37, CharacterFx.ring, at + Vector3.new(0, 0.03, 0), ColorSequence.new(BURN[2], BURN[3]), 24, 0.8)
	elseif style == "Wings" then
		for i = 0, 2 do
			local color = ColorSequence.new(WHITE, ICE)
			task.delay(0.15 * i, CharacterFx.ring, at + Vector3.new(0, 0.03 * i, 0), color, 32 - 6 * i, 0.9)
		end
	elseif style == "Void" then
		-- Tout est aspiré, puis relâché.
		local colors = ColorSequence.new(PULL[1], PULL[3])
		CharacterFx.ring(at, colors, 28, 0.35, true)
		local above = at + Vector3.new(0, 0.03, 0) -- deux anneaux à la même hauteur scintilleraient
		task.delay(0.12, CharacterFx.ring, above, colors, 20, 0.25, true)
		task.delay(0.37, CharacterFx.ring, at, colors, 30, 0.7)
		task.delay(0.5, CharacterFx.ring, above, ColorSequence.new(PULL[2]), 24, 0.7)
	elseif style == "Glitch" then
		for i, color in { CYAN, MAGENTA, WHITE } do
			local jump = Vector3.new(math.random() - 0.5, 0.02 * i, math.random() - 0.5) * 3
			task.delay(0.09 * (i - 1), CharacterFx.ring, at + jump, ColorSequence.new(color), 22, 0.45)
		end
	else
		for i = 0, 2 do
			task.delay(0.18 * i, CharacterFx.ring, at + Vector3.new(0, 0.05 * i, 0), rainbow(i / 3), 24 + 6 * i, 0.9)
		end
	end
end

function ComboFx.start()
	task.spawn(ContentProvider.PreloadAsync, ContentProvider, { VORTEX }) -- prête dès le premier x300
end

return ComboFx
