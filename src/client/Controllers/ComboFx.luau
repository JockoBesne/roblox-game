--!strict
-- Effets des grands paliers de combo, au-delà de MACHIAVELLIAN (Controllers/Combo) : un geste par palier.
-- - Void (x300, LIMITLESS) : petit trou noir derrière le chiffre. La lumière s'enroule autour de lui, à plat, et des
--   filaments s'étirent en tombant dedans (spaghettification). Rien au-dessus ni en dessous : on y voit les balles.
-- - Glitch (x400, GOD MODE) : copies cyan et magenta du texte qui se décalent, sursauts de parasites, pixels qui s'échappent.
-- - Cosmic (x500, TRANSCENDENT) : texte arc-en-ciel qui défile, étoiles en orbite devant et derrière.
-- ComboFx.set(frame, style) pose ces calques sur un cadre qui contient des TextLabel (le compteur au-dessus de la tête,
-- le grand titre à l'écran) ; nil les retire. ComboFx.step(clock), une fois par image, les anime. Ils suivent la
-- transparence du premier texte du cadre : ils s'effacent avec lui.
-- ComboFx.entrance(style, head) : anneaux au sol, au moment où le palier est atteint. Au ras du sol, ils ne cachent
-- pas les balles.
-- Pas de init/start : une boîte à outils, comme Badge. Aucune image à publier : formes d'interface et étoile de Roblox.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Ballistics = require(ReplicatedStorage.Shared.Util.Ballistics)
local CharacterFx = require(script.Parent.CharacterFx)

local ComboFx = {}

export type Style = "Void" | "Glitch" | "Cosmic"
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
local HOLE = 0.8 -- diamètre de la boule : petite, pour voir les balles
local ARMS = 4 -- bras de lumière qui s'enroulent autour de la boule
local BEADS = 12 -- traînées par bras : en dessous, on voit les trous entre elles
local RIPPLES = 6 -- ondes qui partent sur les côtés, une à droite, une à gauche…
-- Particules d'interface, de plus en plus nombreuses (en plus des étincelles de Controllers/Combo, à x400 et x500).
local NOODLES = 10 -- filaments étirés par le trou noir
local PIXELS = 12 -- pixels qui s'échappent du texte
local ORBITING = 14 -- étoiles en orbite
local SATURATION = 0.8 -- couleurs de l'arc-en-ciel (0 : blanc, 1 : pur)
local GLITCH_RATE = 15 -- changements par seconde des parasites
local GLITCH_LASTS = 0.2 -- durée d'un sursaut de parasites

local active: { [Frame]: Layers } = {}

local function circle(parent: Instance, size: number): Frame
	local frame = Instance.new("Frame")
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Position = UDim2.fromScale(0.5, 0.5)
	frame.Size = UDim2.fromScale(size, size)
	frame.BorderSizePixel = 0
	frame.ZIndex = 0 -- derrière le texte
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = frame
	frame.Parent = parent
	return frame
end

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

-- Point d'un bras de lumière, depuis le centre de la boule. fall : 0 au loin, 1 au bord de la boule.
local function spiral(arm: number, fall: number, clock: number): (number, number)
	local angle = arm / ARMS * 2 * math.pi + clock * 1.2 + 2.2 * fall + 3.2 * fall ^ 3 -- de plus en plus vite
	local x, y = math.cos(angle), math.sin(angle)
	local radius = 0.3 + 1.45 * (1 - fall ^ 1.7) -- reste au loin, puis plonge
	radius *= 1 + 0.1 * x ^ 4 * math.sin(5 * angle - clock * 9) * (1 - fall) -- ondule sur les côtés
	return x * radius, y * radius * 0.27 -- à plat
end

local function void(box: Frame): Animate
	local area = square(box)
	local function light(color: Color3): ImageLabel
		local image = star(area)
		image.Image = GLOW
		image.ImageColor3 = color
		return image
	end
	local haze = light(PULL[2])
	haze.Position = UDim2.fromScale(0.5, 0.5)
	haze.Size = UDim2.fromScale(5.2, 1)
	haze.ZIndex = -2 -- tout au fond, derrière la moitié arrière des bras
	local disc = circle(area, HOLE)
	disc.BackgroundColor3 = Color3.fromRGB(6, 0, 16)
	local edge = Instance.new("UIStroke")
	edge.Color = Color3.fromRGB(255, 190, 255)
	edge.Thickness = 3
	edge.Parent = disc
	local beads = {}
	for _ = 1, ARMS * BEADS do
		table.insert(beads, light(HOT))
	end
	local ripples = {}
	for i = 1, RIPPLES do
		table.insert(ripples, light(PULL[i % #PULL + 1]))
	end
	local noodles = {}
	for _ = 1, NOODLES do
		table.insert(noodles, light(HOT))
	end
	return function(clock, fade)
		haze.ImageTransparency = 0.45 + 0.55 * fade
		local size = HOLE * (1 + 0.05 * math.sin(clock * 5)) -- il respire
		disc.Size = UDim2.fromScale(size, size)
		disc.BackgroundTransparency = 0.1 + 0.9 * fade
		edge.Transparency = fade
		for i, bead in beads do
			local arm = i % ARMS
			local fall = (math.ceil(i / ARMS) / BEADS + clock * 0.3 + arm * 0.37) % 1
			local x1, y1 = spiral(arm, math.max(fall - 0.045, 0), clock)
			local x2, y2 = spiral(arm, math.min(fall + 0.045, 1), clock)
			local y = (y1 + y2) / 2
			local from = if arm == 0 then PULL[3] else PULL[2]
			bead.ImageColor3 = if fall < 0.7
				then from:Lerp(PULL[1], fall / 0.7)
				else PULL[1]:Lerp(HOT, (fall - 0.7) / 0.3)
			bead.Position = UDim2.fromScale(0.5 + (x1 + x2) / 2, 0.5 + y)
			bead.Size = UDim2.fromScale(0.12 + 2.3 * math.sqrt((x2 - x1) ^ 2 + (y2 - y1) ^ 2), 0.3 - 0.2 * fall)
			bead.Rotation = math.deg(math.atan2(y2 - y1, x2 - x1)) -- couchée le long du bras
			bead.ZIndex = if y > 0 then 0 else -1 -- devant la boule, puis derrière
			bead.ImageTransparency = math.max(fade, 1 - fall * 8, 1 - (1 - fall) * 10)
		end
		for i, ripple in ripples do
			local trip = (clock * 0.8 + math.ceil(i / 2) * 2 / RIPPLES) % 1 -- 0 : au bord de l'anneau, 1 : loin
			local way = if i % 2 == 0 then -1 else 1
			ripple.Position = UDim2.fromScale(0.5 + way * (1.45 + 0.85 * trip), 0.5 + 0.05 * math.sin(clock * 13 + i))
			ripple.Size = UDim2.fromScale(0.24, 0.95 - 0.35 * trip)
			ripple.ImageTransparency = math.max(fade, 1 - math.sin(math.pi * trip))
		end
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
		for _, glow in glows do
			glow.ImageColor3 = Color3.fromHSV(clock * 0.2 % 1, SATURATION, 1)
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
	if style == "Void" then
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
	if style == "Void" then
		-- Tout est aspiré, puis relâché.
		local colors = ColorSequence.new(PULL[1], PULL[3])
		CharacterFx.ring(at, colors, 28, 0.35, true)
		task.delay(0.12, CharacterFx.ring, at, colors, 20, 0.25, true)
		task.delay(0.37, CharacterFx.ring, at, colors, 30, 0.7)
		task.delay(0.5, CharacterFx.ring, at, ColorSequence.new(PULL[2]), 24, 0.7)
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

return ComboFx
