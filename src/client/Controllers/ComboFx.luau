--!strict
-- Effets des grands paliers de combo, au-delà de MACHIAVELLIAN (Controllers/Combo) : un geste par palier.
-- - Void (x300, LIMITLESS) : trou noir derrière le chiffre, anneaux de lumière qui tournent, étoiles aspirées.
-- - Glitch (x400, GOD MODE) : copies cyan et magenta du texte qui se décalent, sursauts de parasites.
-- - Cosmic (x500, TRANSCENDENT) : texte arc-en-ciel qui défile, étoiles en orbite devant et derrière.
-- ComboFx.set(frame, style) pose ces calques sur un cadre qui contient des TextLabel (le compteur au-dessus de la tête,
-- le grand titre à l'écran) ; nil les retire. ComboFx.step(clock), une fois par image, les anime. Ils suivent la
-- transparence du premier texte du cadre : ils s'effacent avec lui.
-- ComboFx.entrance(style, head) : anneaux au sol, au moment où le palier est atteint. Au ras du sol, ils ne cachent
-- pas les balles.
-- Pas de init/start : une boîte à outils, comme Badge. Aucune image à publier : formes d'interface et étoile de Roblox.

local Debris = game:GetService("Debris")
local TweenService = game:GetService("TweenService")

local ComboFx = {}

export type Style = "Void" | "Glitch" | "Cosmic"
type Animate = (clock: number, fade: number) -> () -- fade : 0 = visible, 1 = effacé
type Layers = { style: Style, box: Frame, text: TextLabel, animate: Animate, restore: () -> () }

-- Réglages visuels (le graphiste peut les ajuster ici). Tailles en hauteurs du cadre.
local STAR = "rbxasset://textures/particles/sparkles_main.dds"
local CYAN = Color3.fromRGB(40, 255, 245)
local MAGENTA = Color3.fromRGB(255, 30, 180)
local WHITE = Color3.new(1, 1, 1)
local RINGS = { -- anneaux du trou noir, du plus serré au plus large ; `spin` : degrés par seconde
	{ size = 1.06, spin = 260, color = Color3.fromRGB(255, 130, 220) },
	{ size = 1.2, spin = -170, color = Color3.fromRGB(160, 100, 255) },
	{ size = 1.36, spin = 110, color = Color3.fromRGB(90, 180, 255) },
}
local SWALLOWED = 8 -- étoiles aspirées par le trou noir
local ORBITING = 8 -- étoiles en orbite
local GLITCH_RATE = 15 -- changements par seconde des parasites
local GLITCH_LASTS = 0.2 -- durée d'un sursaut de parasites
local FEET = Vector3.new(0, 4.3, 0) -- de la tête au sol, joueur debout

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

local function void(_frame: Frame, box: Frame, text: TextLabel): Animate
	local area = square(box)
	local disc = circle(area, 1)
	disc.BackgroundColor3 = Color3.fromRGB(6, 0, 16)
	local rings = {}
	for _, look in RINGS do
		local ring = circle(area, 1)
		ring.BackgroundTransparency = 1
		local stroke = Instance.new("UIStroke")
		stroke.Thickness = 3
		stroke.Color = look.color
		stroke.Parent = ring
		local gradient = Instance.new("UIGradient")
		gradient.Transparency = COMET
		gradient.Parent = stroke
		table.insert(rings, { frame = ring, stroke = stroke, gradient = gradient, look = look })
	end
	local stars = {}
	for i = 1, SWALLOWED do
		local image = star(area)
		image.ImageColor3 = RINGS[i % #RINGS + 1].color
		table.insert(stars, image)
	end
	return function(clock, fade)
		local size = math.min(1.35 * reach(text, area), 1.9) * (1 + 0.04 * math.sin(clock * 5)) -- il respire
		disc.Size = UDim2.fromScale(size, size)
		disc.BackgroundTransparency = 0.25 + 0.75 * fade
		for _, ring in rings do
			ring.frame.Size = UDim2.fromScale(size * ring.look.size, size * ring.look.size)
			ring.stroke.Transparency = fade
			ring.gradient.Rotation = clock * ring.look.spin % 360
		end
		for i, image in stars do
			local fall = (clock * 0.7 + i / SWALLOWED) % 1 -- 0 : au loin, 1 : avalée
			local angle = i * 2.4 + 5 * fall * fall -- de plus en plus vite en tombant
			local radius = size * (1 - fall)
			image.Position = UDim2.fromScale(0.5 + math.cos(angle) * radius, 0.5 + math.sin(angle) * radius)
			image.Size = UDim2.fromScale(0.3 * (1 - fall), 0.3 * (1 - fall))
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
	end
end

-- Arc-en-ciel pastel (lisible sur le jeu) ; `shift` le fait défiler.
local function rainbow(shift: number): ColorSequence
	local points = {}
	for i = 0, 6 do
		table.insert(points, ColorSequenceKeypoint.new(i / 6, Color3.fromHSV((i / 7 + shift) % 1, 0.55, 1)))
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
			glow.ImageColor3 = Color3.fromHSV(clock * 0.2 % 1, 0.5, 1)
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
			image.ImageColor3 = Color3.fromHSV((i / ORBITING + clock * 0.1) % 1, 0.45, 1)
			image.ImageTransparency = math.max(fade, 0.25 - 0.25 * depth)
		end
	end
	return animate, function()
		for gradient, rotation in gradients do
			gradient.Rotation = rotation
		end
	end
end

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
		animate = void(frame, box, text)
	elseif style == "Glitch" then
		animate = glitch(frame, box, text)
	else
		animate, restore = cosmic(frame, box, text)
	end
	active[frame] = { style = style, box = box, text = text, animate = animate, restore = restore }
	box.Destroying:Once(function() -- cadre détruit avec la tête du joueur
		local mine = active[frame]
		if mine and mine.box == box then
			active[frame] = nil
		end
	end)
end

function ComboFx.step(clock: number)
	for frame, layers in active do
		if frame.Visible then
			layers.animate(clock, layers.text.TextTransparency)
		end
	end
end

-- Anneau de lumière au sol, `size` studs de large, qui s'ouvre (ou se referme) en `seconds`.
local function ring(at: Vector3, colors: ColorSequence, size: number, seconds: number, closing: boolean?)
	local plate = Instance.new("Part")
	plate.Anchored = true
	plate.CanCollide = false
	plate.CanTouch = false
	plate.CanQuery = false
	plate.CastShadow = false
	plate.Transparency = 1
	plate.Size = Vector3.new(size, 0.05, size)
	plate.Position = at
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Top
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 20
	gui.LightInfluence = 0
	gui.Parent = plate
	local shape = circle(gui, if closing then 0.9 else 0.05)
	shape.BackgroundTransparency = 1
	local stroke = Instance.new("UIStroke")
	stroke.Color = WHITE
	stroke.Thickness = if closing then 4 else 24
	stroke.Transparency = if closing then 0.6 else 0
	stroke.Parent = shape
	local gradient = Instance.new("UIGradient")
	gradient.Color = colors
	gradient.Parent = stroke
	plate.Parent = workspace
	Debris:AddItem(plate, seconds + 0.1)
	local info = TweenInfo.new(
		seconds,
		Enum.EasingStyle.Quart,
		if closing then Enum.EasingDirection.In else Enum.EasingDirection.Out
	)
	local final = if closing then 0.05 else 0.9
	TweenService:Create(shape, info, { Size = UDim2.fromScale(final, final) }):Play()
	TweenService
		:Create(
			stroke,
			info,
			if closing then { Thickness = 24, Transparency = 0 } else { Thickness = 2, Transparency = 1 }
		)
		:Play()
end

-- Entrée en scène d'un palier : `head`, position de la tête du joueur.
function ComboFx.entrance(style: Style, head: Vector3)
	local at = head - FEET
	if style == "Void" then
		-- Tout est aspiré, puis relâché.
		local colors = ColorSequence.new(RINGS[1].color, RINGS[3].color)
		ring(at, colors, 26, 0.35, true)
		task.delay(0.35, ring, at, colors, 30, 0.7)
	elseif style == "Glitch" then
		for i, color in { CYAN, MAGENTA, WHITE } do
			local jump = Vector3.new(math.random() - 0.5, 0.02 * i, math.random() - 0.5) * 3
			task.delay(0.09 * (i - 1), ring, at + jump, ColorSequence.new(color), 24, 0.45)
		end
	else
		for i = 0, 2 do
			task.delay(0.18 * i, ring, at + Vector3.new(0, 0.05 * i, 0), rainbow(i / 3), 26 + 6 * i, 0.9)
		end
	end
end

return ComboFx
