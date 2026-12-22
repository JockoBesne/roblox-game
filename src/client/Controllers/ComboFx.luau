--!strict
-- Effets des grands paliers de combo, au-delà de MACHIAVELLIAN (Controllers/Combo) : un geste par palier.
-- - Void (x300, LIMITLESS) : trou noir derrière le chiffre, couronne de feu violet, anneaux de lumière qui tournent,
--   étoiles étirées et ondes aspirées sans arrêt.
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
local CYAN = Color3.fromRGB(0, 255, 240)
local MAGENTA = Color3.fromRGB(255, 0, 165)
local WHITE = Color3.new(1, 1, 1)
local RINGS = { -- anneaux du trou noir, du plus serré au plus large ; `spin` : degrés par seconde
	{ size = 1.06, spin = 260, color = Color3.fromRGB(255, 50, 195) },
	{ size = 1.2, spin = -170, color = Color3.fromRGB(140, 40, 255) },
	{ size = 1.36, spin = 110, color = Color3.fromRGB(20, 140, 255) },
}
-- Particules d'interface, de plus en plus nombreuses (en plus des étincelles de Controllers/Combo, à x400 et x500).
local HOLE = 1.2 -- diamètre du trou noir : plus grand, il cacherait les balles
local SWALLOWED = 12 -- étoiles aspirées par le trou noir
local COLLAPSING = 2 -- ondes qui s'effondrent dans le trou noir
local CORONA = 18 -- langues de feu autour du trou noir : une moitié de grandes, une moitié de petites devant
local HOT = Color3.fromRGB(255, 70, 220) -- les petites, au bord
local COLD = Color3.fromRGB(120, 20, 255) -- les grandes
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

-- Trait qui s'éteint des deux côtés : sur un anneau qui tourne, on voit deux comètes se poursuivre.
local COMET = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 0),
	NumberSequenceKeypoint.new(0.35, 0.95),
	NumberSequenceKeypoint.new(0.65, 0.95),
	NumberSequenceKeypoint.new(1, 0),
})

local function void(box: Frame): Animate
	local area = square(box)
	local flames = {}
	for _ = 1, CORONA do -- avant le disque : il cache leur pied
		table.insert(flames, star(area)) -- l'étoile étirée garde des couleurs vives ; l'image de feu, teintée, vire au bordeaux
	end
	local disc = circle(area, 1)
	disc.BackgroundColor3 = Color3.fromRGB(6, 0, 16)
	local edge = Instance.new("UIStroke")
	edge.Color = Color3.fromRGB(255, 190, 255)
	edge.Parent = disc
	local rings = {}
	for _, look in RINGS do
		local ring = circle(area, 1)
		ring.BackgroundTransparency = 1
		local stroke = Instance.new("UIStroke")
		stroke.Thickness = 5
		stroke.Color = look.color
		stroke.Parent = ring
		local gradient = Instance.new("UIGradient")
		gradient.Transparency = COMET
		gradient.Parent = stroke
		table.insert(rings, { frame = ring, stroke = stroke, gradient = gradient, look = look })
	end
	local waves = {}
	for _ = 1, COLLAPSING do
		local wave = circle(area, 1)
		wave.BackgroundTransparency = 1
		local stroke = Instance.new("UIStroke")
		stroke.Color = RINGS[2].color
		stroke.Parent = wave
		table.insert(waves, { frame = wave, stroke = stroke })
	end
	local stars = {}
	for i = 1, SWALLOWED do
		local image = star(area)
		image.ImageColor3 = RINGS[i % #RINGS + 1].color
		table.insert(stars, image)
	end
	return function(clock, fade)
		local size = HOLE * (1 + 0.05 * math.sin(clock * 5)) -- il respire
		disc.Size = UDim2.fromScale(size, size)
		disc.BackgroundTransparency = 0.5 + 0.5 * fade -- on voit les balles à travers
		edge.Thickness = 4 + 1.5 * math.sin(clock * 11)
		edge.Transparency = fade
		for i, flame in flames do
			local tall = i <= CORONA / 2
			local angle = i * 4 * math.pi / CORONA + (if tall then clock * 0.5 else 2 * math.pi / CORONA - clock * 0.8)
			local long = (if tall then 1.5 else 0.95) * (1 + 0.28 * math.sin(clock * (5 + i % 4) + i * 2.4)) -- elle vacille
			flame.Position = UDim2.fromScale(0.5 + math.cos(angle) * 0.48 * size, 0.5 + math.sin(angle) * 0.48 * size)
			flame.Rotation = math.deg(angle) + 90 -- pointe vers l'extérieur
			flame.Size = UDim2.fromScale(if tall then 0.75 else 0.5, long)
			flame.ImageColor3 = if tall then COLD else HOT
			flame.ImageTransparency = math.max(fade, 0.15)
		end
		for i, wave in waves do
			local fall = (clock * 0.9 + i / COLLAPSING) % 1 -- 0 : au loin, 1 : avalée
			local wide = size * (1.5 - 0.5 * fall * fall)
			wave.frame.Size = UDim2.fromScale(wide, wide)
			wave.stroke.Thickness = 1 + 3 * fall
			wave.stroke.Transparency = math.max(fade, 1 - 0.6 * fall)
		end
		for _, ring in rings do
			ring.frame.Size = UDim2.fromScale(size * ring.look.size, size * ring.look.size)
			ring.stroke.Transparency = fade
			ring.gradient.Rotation = clock * ring.look.spin % 360
		end
		for i, image in stars do
			local fall = (clock * 0.7 + i / SWALLOWED) % 1 -- 0 : au loin, 1 : avalée
			local angle = i * 2.4 + 5 * fall * fall -- de plus en plus vite en tombant
			local radius = 1.15 * size * (1 - fall)
			local x, y = math.cos(angle), math.sin(angle)
			image.Position = UDim2.fromScale(0.5 + x * radius, 0.5 + y * radius)
			-- Étirée dans le sens de sa chute, de plus en plus longue et fine.
			local spin = radius * 10 * fall
			image.Rotation = math.deg(math.atan2(-1.15 * size * y + spin * x, -1.15 * size * x - spin * y))
			image.Size = UDim2.fromScale(0.4 + 0.5 * fall, 0.4 * (1 - fall))
			image.ImageTransparency = math.max(fade, 1 - fall * 4) -- apparaît en douceur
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
		local colors = ColorSequence.new(RINGS[1].color, RINGS[3].color)
		CharacterFx.ring(at, colors, 28, 0.35, true)
		task.delay(0.12, CharacterFx.ring, at, colors, 20, 0.25, true)
		task.delay(0.37, CharacterFx.ring, at, colors, 30, 0.7)
		task.delay(0.5, CharacterFx.ring, at, ColorSequence.new(RINGS[2].color), 24, 0.7)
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
