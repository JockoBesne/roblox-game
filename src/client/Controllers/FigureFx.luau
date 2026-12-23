--!strict
-- Effets visuels des 3 figures de style (#91), vus par tous. Affichage seulement, aucun remote.
-- Chaque client regarde les animations jouées par tous les personnages (Roblox les montre déjà à tout le monde) et
-- pose les effets sur les repères des animations : Saut, Impact, Releve, Poussee, FinDash.
-- Effets faits par script et validés par Gwendal dans sa copie d'essai (animations.rbxl) :
-- - JumpOverCourt (avant) : images rémanentes serrées et lignes de vitesse en l'air, poussière et graviers.
-- - RoueSautee (côté) : ruban aux pieds qui dessine l'arc, images rémanentes en l'air, « pouf » sous chaque pied.
-- - PasDAir (dash en l'air) : onde de choc (anneau Air1 + liseré foncé) au point de départ, traînées de vitesse pendant le dash.
-- Téléphone : les images rémanentes (copies du corps, l'effet le plus lourd) pour son propre personnage, et pour au plus
-- MAX_OTHER_GHOSTS autres joueurs proches. Tout le reste est éphémère (Debris), sans collision ni requête.

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Animations = require(script.Parent.Animations)
local Config = require(ReplicatedStorage.Shared.Config)

-- Réglages visuels.
local COLOR = Color3.fromRGB(220, 235, 255) -- blanc bleuté : rubans, anneaux, lignes
local GHOST_COLOR = Color3.fromRGB(215, 225, 240)
local PEBBLE_COLOR = Color3.fromRGB(150, 135, 115)
local GHOST_RANGE = 60 -- studs : au-delà, pas d'images rémanentes sur les autres joueurs
local MAX_OTHER_GHOSTS = 2 -- autres joueurs avec images rémanentes en même temps
local OTHER_GHOST_STEP = 1 / 8 -- secondes entre deux images rémanentes d'un autre joueur
local GHOST_HOLD = 0.06 -- secondes où la silhouette reste figée avant de s'effacer
local GHOST_FADE = TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.In)

type Figure = Animations.Figure

local FigureFx = {}

local player = Players.LocalPlayer
local folder: Folder? = nil
local figureById: { [string]: Figure } = {}
local active: { [Model]: () -> () } = {} -- figure en cours par personnage : la fonction qui l'arrête
local lastStart: { [Model]: { [string]: number } } = {}
local otherGhosts = 0 -- autres joueurs qui ont des images rémanentes en ce moment

-- Numéro seul : « rbxassetid://123 » et « http://www.roblox.com/asset/?id=123 » désignent la même animation.
local function assetNumber(id: string): string
	return string.match(id, "%d+$") or id
end

local function fxFolder(): Folder
	local current = folder
	if current and current.Parent then
		return current
	end
	local created = Instance.new("Folder")
	created.Name = "FigureFx"
	created.Parent = workspace
	folder = created
	return created
end

local function lerp(a: number, b: number, k: number): number
	return a + (b - a) * k
end

local function bodyPart(character: Model, name: string): BasePart?
	local part = character:FindFirstChild(name)
	return if part and part:IsA("BasePart") then part else nil
end

local function fxPart(color: Color3, transparency: number, material: Enum.Material?): Part
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.CastShadow = false
	part.Material = material or Enum.Material.Neon
	part.Color = color
	part.Transparency = transparency
	part.Parent = fxFolder()
	return part
end

-- Nuage de poussière couleur sable, qui s'étale au ras du sol.
local function dustEmitter(): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxasset://textures/particles/smoke_main.dds"
	e.Color = ColorSequence.new(Color3.fromRGB(200, 188, 168), Color3.fromRGB(225, 218, 205))
	e.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1.2),
		NumberSequenceKeypoint.new(0.3, 2.8),
		NumberSequenceKeypoint.new(1, 4.2),
	})
	e.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.55),
		NumberSequenceKeypoint.new(0.4, 0.7),
		NumberSequenceKeypoint.new(1, 1),
	})
	e.Lifetime = NumberRange.new(0.6, 1)
	e.Speed = NumberRange.new(7, 13)
	e.SpreadAngle = Vector2.new(80, 80)
	e.Rate = 0
	e.Rotation = NumberRange.new(0, 360)
	e.RotSpeed = NumberRange.new(-40, 40)
	e.Drag = 6
	e.Acceleration = Vector3.new(0, 1.5, 0)
	e.EmissionDirection = Enum.NormalId.Top
	e.Enabled = false
	return e
end

-- Lignes de vitesse : traits fins qui partent à l'opposé du mouvement.
local function speedLinesEmitter(): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxasset://textures/whiteCircle.png"
	e.Color = ColorSequence.new(Color3.new(1, 1, 1))
	e.Size = NumberSequence.new(0.15, 0.05)
	e.Transparency = NumberSequence.new(0.4, 1)
	e.Lifetime = NumberRange.new(0.12, 0.2)
	e.Speed = NumberRange.new(45, 65)
	e.SpreadAngle = Vector2.new(1, 1)
	e.Rate = 25
	e.LightEmission = 0.3
	e.LightInfluence = 0
	e.EmissionDirection = Enum.NormalId.Back
	e.Orientation = Enum.ParticleOrientation.VelocityParallel
	e.Squash = NumberSequence.new(-3)
	e.Enabled = false
	return e
end

-- Poussière + quelques petits graviers projetés qui retombent.
local function dustAt(groundY: number, position: Vector3, count: number)
	local base = fxPart(COLOR, 1)
	base.Size = Vector3.new(1, 0.2, 1)
	base.Position = Vector3.new(position.X, groundY + 0.1, position.Z)
	Debris:AddItem(base, 2)
	local emitter = dustEmitter()
	emitter.Parent = base
	emitter:Emit(count)
	for _ = 1, math.max(2, math.floor(count / 5)) do
		local pebble = fxPart(PEBBLE_COLOR, 0, Enum.Material.SmoothPlastic)
		pebble.Anchored = false
		pebble.Size = Vector3.one * (0.15 + math.random() * 0.2)
		pebble.Position = Vector3.new(position.X, groundY + 0.3, position.Z)
		local a = math.random() * math.pi * 2
		pebble.AssemblyLinearVelocity = Vector3.new(math.cos(a) * 8, 10 + math.random() * 6, math.sin(a) * 8)
		pebble.AssemblyAngularVelocity = Vector3.new(math.random(-10, 10), math.random(-10, 10), math.random(-10, 10))
		Debris:AddItem(pebble, 0.7)
	end
end

-- Image rémanente : une silhouette blanc bleuté du corps, figée un instant puis effacée.
local function ghostSnapshot(character: Model, root: BasePart, transparency: number)
	local copies: { BasePart } = {}
	for _, child in character:GetChildren() do
		if child:IsA("BasePart") and child ~= root then
			local copy = child:Clone()
			if copy then
				copy:ClearAllChildren()
				copy.Anchored = true
				copy.CanCollide = false
				copy.CanTouch = false
				copy.CanQuery = false
				copy.CastShadow = false
				copy.Material = Enum.Material.SmoothPlastic
				copy.Color = GHOST_COLOR
				copy.Transparency = transparency
				copy.CFrame = child.CFrame
				copy.Parent = fxFolder()
				table.insert(copies, copy)
			end
		end
	end
	task.delay(GHOST_HOLD, function()
		for _, copy in copies do
			TweenService:Create(copy, GHOST_FADE, { Transparency = 1 }):Play()
			Debris:AddItem(copy, 0.25)
		end
	end)
end

-- Dash en l'air (pas d'air) : effets dans les couleurs de l'air du double saut (Controllers/AirStepFx), en 3 temps.
-- 1. Onde de choc au point de départ : anneau blanc (texture Air1) sur un anneau foncé, perpendiculaire au dash.
--    L'anneau part petit et éclatant (le claquement), puis tout s'élargit et s'efface. L'onde reste sur place pendant
--    que le joueur file : on voit qu'il l'a traversée.
-- 2. Traînées de vitesse autour du corps pendant le dash : traits blancs lumineux + un sur trois bleu ciel.
-- 3. Rien ne reste : tout est détruit au bout de SHOCK_LIFE / Config.Dash.Duration.
local AIR_DARK = Color3.fromRGB(45, 95, 190)
local AIR_MID = Color3.fromRGB(140, 200, 255)
local AIR_LIGHT = Color3.fromRGB(230, 246, 255)
local SHOCK_POP = 0.04 -- secondes du claquement (anneau blanc petit et éclatant)
local SHOCK_LIFE = 0.22 -- durée de l'onde de choc
local STREAK_RATE = 110 -- traînées par seconde pendant son propre dash (moitié pour les autres joueurs)
local STREAK_RADIUS = { 1.6, 2.6 } -- studs : cercle autour du corps d'où partent les traînées
-- Anneau : texture « Air1 » du catalogue VFX Studio (auteur Ambidect), choisie par Gwendal le 2026-12-14.
local RING_TEXTURE = "rbxassetid://14186586240"
local RING_DARK_SCALE = 1.08 -- l'anneau foncé dépasse un peu du blanc : liseré lisible sur les arènes claires

type Ring = { face: Part, dark: ImageLabel, light: ImageLabel }

local function outQuad(t: number): number
	t = math.clamp(t, 0, 1)
	return 1 - (1 - t) * (1 - t)
end

local function ringImage(gui: SurfaceGui, color: Color3, scale: number, z: number, texture: string?): ImageLabel
	local image = Instance.new("ImageLabel")
	image.BackgroundTransparency = 1
	image.Image = texture or RING_TEXTURE
	image.ImageColor3 = color
	image.AnchorPoint = Vector2.new(0.5, 0.5)
	image.Position = UDim2.fromScale(0.5, 0.5)
	image.Size = UDim2.fromScale(scale, scale)
	image.ZIndex = z
	image.Parent = gui
	return image
end

-- Plaque fine perpendiculaire au dash, l'anneau dessiné sur ses deux faces (le foncé sous le blanc).
-- La plaque reste à 0.999 : à Transparency 1, Roblox n'affiche plus la SurfaceGui.
local function newRing(center: Vector3, dir: Vector3): Ring
	local face = fxPart(COLOR, 0.999)
	face.Name = "PasDAirOnde"
	face.CFrame = CFrame.lookAt(center, center + dir)
	local dark: ImageLabel, light: ImageLabel
	for _, side in { Enum.NormalId.Front, Enum.NormalId.Back } do
		local gui = Instance.new("SurfaceGui")
		gui.Face = side
		gui.LightInfluence = 0
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = 40
		gui.Parent = face
		dark = ringImage(gui, AIR_DARK, RING_DARK_SCALE, 1)
		light = ringImage(gui, AIR_LIGHT, 1, 2)
	end
	return { face = face, dark = dark, light = light }
end

local function setRing(r: Ring, radius: number, brightness: number, lightAlpha: number, darkAlpha: number)
	r.face.Size = Vector3.new(radius * 2, radius * 2, 0.05)
	for _, gui in r.face:GetChildren() do
		if gui:IsA("SurfaceGui") then
			gui.Brightness = brightness
			for _, image in gui:GetChildren() do
				if image:IsA("ImageLabel") then
					image.ImageTransparency = if image.ZIndex == 1 then darkAlpha else lightAlpha
				end
			end
		end
	end
end

-- Éclair de départ : trait lumineux étiré dans l'axe du dash, surtout en arrière du point de départ, qui ne vit que
-- 2-3 images (« le dash coupe l'air »). Trait blanc sur un trait foncé un peu plus large (liseré).
local FLASH_LIFE = 0.05
local function departFlash(center: Vector3, dir: Vector3, scale: number)
	local anchor = fxPart(COLOR, 1)
	anchor.Name = "PasDAirEclair"
	anchor.Size = Vector3.one * 0.2
	anchor.CFrame = CFrame.lookAt(center, center + dir)
	local back = Instance.new("Attachment")
	back.Position = Vector3.new(0, 0, 7 * scale) -- +Z = derrière le sens du dash
	back.Parent = anchor
	local front = Instance.new("Attachment")
	front.Position = Vector3.new(0, 0, -1.5 * scale)
	front.Parent = anchor
	type Layer = { color: Color3, widthScale: number, emission: number, z: number }
	local layers: { Layer } = {
		{ color = AIR_DARK, widthScale = 1.5, emission = 0, z = 0 },
		{ color = AIR_LIGHT, widthScale = 1, emission = 1, z = 1 },
	}
	for _, layer in layers do
		local color, widthScale, emission, z = layer.color, layer.widthScale, layer.emission, layer.z
		local beam = Instance.new("Beam")
		beam.Attachment0 = back
		beam.Attachment1 = front
		beam.Color = ColorSequence.new(color)
		beam.LightEmission = emission
		beam.LightInfluence = 0
		beam.Brightness = if emission > 0 then 3 else 1
		beam.FaceCamera = true
		beam.Width0 = 0.1 * scale * widthScale -- fin à l'arrière, épais au point de départ
		beam.Width1 = 1 * scale * widthScale
		beam.Transparency = NumberSequence.new(0.6, 0)
		beam.ZOffset = z
		beam.Parent = anchor
	end
	Debris:AddItem(anchor, FLASH_LIFE)
end

-- Onde de choc au point de départ du dash, perpendiculaire à `dir`. `scale` : 1 en l'air, plus petit au sol.
local function airShock(center: Vector3, dir: Vector3, scale: number)
	departFlash(center, dir, scale)
	local ring = newRing(center, dir)
	local anchor = ring.face
	local function render(t: number)
		local s = scale
		if t < SHOCK_POP then
			-- Claquement : anneau serré, plein et éclatant.
			setRing(ring, lerp(1.2, 1.9, t / SHOCK_POP) * s, 2.5, 0, 0.2)
		else
			local k = outQuad((t - SHOCK_POP) / (SHOCK_LIFE - SHOCK_POP))
			-- Le liseré foncé s'efface en dernier : c'est lui qui rend l'onde lisible sur le décor clair.
			setRing(ring, lerp(1.9, 5.5, k) * s, lerp(1.6, 1, k), k ^ 1.5, lerp(0.2, 1, k ^ 1.8))
		end
	end
	render(0)
	local start = os.clock()
	local connection: RBXScriptConnection
	connection = RunService.Heartbeat:Connect(function()
		local t = os.clock() - start
		if t >= SHOCK_LIFE then
			connection:Disconnect()
			anchor:Destroy()
			return
		end
		render(t)
	end)
end

-- Onde de choc du dash au sol (planches de Gwendal, 2026-12-15) : anneau cassé posé à plat au sol, blanc sur un
-- anneau bleu foncé un peu plus large (liseré). Texture « Ring_2 » de VFX Studio, tournée au hasard à chaque dash
-- pour que les coupures ne tombent jamais au même endroit. Rayon 0,35 -> 3,5 studs en 0,18 s, transparence 0,1 -> 1.
-- L'épaisseur du trait suit la texture (elle grandit avec l'anneau), on ne peut pas l'affiner à part.
local GROUND_RING_TEXTURE = "rbxassetid://18231592394"
local GROUND_SHOCK_LIFE = 0.18
local GROUND_SHOCK_RADIUS = { 0.35, 3.5 }

local function groundShock(floor: Vector3)
	local plate = fxPart(COLOR, 0.999)
	plate.Name = "DashOndeSol"
	plate.CFrame = CFrame.new(floor + Vector3.new(0, 0.06, 0)) * CFrame.Angles(0, math.random() * 2 * math.pi, 0)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Top
	gui.LightInfluence = 0
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.Parent = plate
	local dark = ringImage(gui, AIR_DARK, RING_DARK_SCALE, 1, GROUND_RING_TEXTURE)
	local light = ringImage(gui, Color3.new(1, 1, 1), 1, 2, GROUND_RING_TEXTURE)
	local function render(t: number)
		local k = outQuad(t / GROUND_SHOCK_LIFE)
		local r = lerp(GROUND_SHOCK_RADIUS[1], GROUND_SHOCK_RADIUS[2], k)
		plate.Size = Vector3.new(r * 2, 0.05, r * 2)
		light.ImageTransparency = lerp(0.1, 1, k)
		dark.ImageTransparency = lerp(0.1, 1, k ^ 1.5) -- le liseré s'efface en dernier
	end
	render(0)
	local start = os.clock()
	local connection: RBXScriptConnection
	connection = RunService.Heartbeat:Connect(function()
		local t = os.clock() - start
		if t >= GROUND_SHOCK_LIFE then
			connection:Disconnect()
			plate:Destroy()
			return
		end
		render(t)
	end)
end

-- Émetteur de traînées de vitesse : trait effilé net (texture « SkinnySpark - sideways » de VFX Studio, choisie par
-- Gwendal le 2026-12-15) qui part vers l'arrière (face Back de l'attache), lancé à la main. La texture est un trait
-- très fin : Size règle sa longueur (~2,4 studs), son épaisseur visible reste de 0,12 à 0,2 stud.
local STREAK_TEXTURE = "rbxassetid://7845168136"
local function streakEmitter(color: Color3, emission: number, brightness: number): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Texture = STREAK_TEXTURE
	e.Color = ColorSequence.new(color)
	e.LightEmission = emission
	e.LightInfluence = 0
	e.Brightness = brightness
	e.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 2.4, 0.4),
		NumberSequenceKeypoint.new(1, 0),
	})
	e.Transparency = NumberSequence.new(0.1, 1)
	e.Lifetime = NumberRange.new(0.09, 0.12) -- courtes : un coup sec, pas une aura
	e.Speed = NumberRange.new(20, 30)
	e.SpreadAngle = Vector2.new(4, 4) -- toutes alignées sur l'arrière du dash
	e.Drag = 4
	e.Orientation = Enum.ParticleOrientation.VelocityParallel
	e.Rotation = NumberRange.new(0) -- la texture est déjà couchée dans l'axe du mouvement
	e.EmissionDirection = Enum.NormalId.Back
	e.Rate = 0
	e.Enabled = false
	return e
end

-- Traînées de vitesse pendant le dash : elles partent d'un cercle AUTOUR du corps, pas du corps. Vues de derrière
-- (caméra du joueur), des traits qui filent vers la caméra se réduisent à des points ; écartés du corps, la
-- perspective les ouvre en rayons, comme un tunnel de vitesse. `own` : son propre dash (deux fois plus de traits).
-- `scale` : taille du cercle (1 en l'air) ; `life` : durée d'émission ; `floorY` : au sol, un trait qui partirait sous
-- le sol part à la place du côté haut du cercle.
-- `body` : au sol, les traînées partent tout près du corps, du torse aux hanches (planches du 2026-12-15).
type StreakOptions = { scale: number, life: number, floorY: number?, body: boolean? }
local BODY_RADIUS = { 0.5, 1 } -- studs : écart au centre du torse, sur les côtés
local BODY_HEIGHT = { -1.4, 0.5 } -- studs : des hanches au haut du torse

local function airStreaks(
	torso: BasePart,
	root: BasePart,
	humanoid: Humanoid,
	dir: Vector3,
	own: boolean,
	options: StreakOptions
)
	local anchor = fxPart(COLOR, 1)
	anchor.Name = "PasDAirTraits"
	anchor.Size = Vector3.one * 0.2
	local at = Instance.new("Attachment")
	at.Parent = anchor
	local bright = streakEmitter(AIR_LIGHT, 0.7, 2)
	bright.Parent = at
	local blue = streakEmitter(AIR_MID, 0.3, 1.5)
	blue.Parent = at
	local rate = if own then STREAK_RATE else STREAK_RATE / 2
	local direction = dir
	local pending, count = 0, 0
	local start = os.clock()
	local connection: RBXScriptConnection
	connection = RunService.Heartbeat:Connect(function(dt: number)
		if os.clock() - start >= options.life or not torso.Parent or humanoid.Health <= 0 then
			connection:Disconnect()
			Debris:AddItem(anchor, 0.3) -- les traits déjà lancés finissent leur vie
			return
		end
		local v = root.AssemblyLinearVelocity
		local flat = Vector3.new(v.X, 0, v.Z)
		if flat.Magnitude > 10 then
			direction = flat.Unit
		end
		local center = torso.Position
		local frame = CFrame.lookAt(center, center + direction)
		anchor.CFrame = frame
		pending += dt * rate
		while pending >= 1 do
			pending -= 1
			count += 1
			-- Angle d'or (~137,5°) d'une traînée à la suivante : réparties tout autour, jamais en paquet d'un côté.
			local angle = count * 2.39996 + (math.random() - 0.5) * 0.6
			local radius = lerp(STREAK_RADIUS[1], STREAK_RADIUS[2], math.random()) * options.scale
			local up = math.sin(angle) * radius -- le repère suit le dash à l'horizontale : son axe Y est la verticale
			local floorY = options.floorY
			if floorY and center.Y + up < floorY + 0.3 then
				up = -up
			end
			if options.body then
				local side = if math.cos(angle) < 0 then -1 else 1
				at.CFrame = CFrame.new(
					side * lerp(BODY_RADIUS[1], BODY_RADIUS[2], math.random()),
					lerp(BODY_HEIGHT[1], BODY_HEIGHT[2], math.random()),
					-math.random()
				)
			else
				at.CFrame = CFrame.new(math.cos(angle) * radius, up, -math.random())
			end
			if count % 10 < 3 then -- 30 % bleu ciel, 70 % blanc
				blue:Emit(1)
			else
				bright:Emit(1)
			end
		end
	end)
end

-- Sens du dash, toujours à l'horizontale même si le corps penche : sinon les anneaux penchent aussi.
local function dashDirection(root: BasePart): Vector3
	local v = root.AssemblyLinearVelocity
	local flat = Vector3.new(v.X, 0, v.Z)
	local look = root.CFrame.LookVector
	local flatLook = Vector3.new(look.X, 0, look.Z)
	return if flat.Magnitude > 10 then flat.Unit elseif flatLook.Magnitude > 0.1 then flatLook.Unit else Vector3.zAxis
end

-- Pas d'air : on attend une image que le dash ait donné sa vitesse, pour viser dans le vrai sens du dash.
local function airDash(torso: BasePart, root: BasePart, humanoid: Humanoid, own: boolean)
	task.defer(function()
		RunService.Heartbeat:Wait()
		if not torso.Parent then
			return
		end
		local dir = dashDirection(root)
		airShock(torso.Position, dir, 1)
		airStreaks(torso, root, humanoid, dir, own, { scale = 1, life = Config.Dash.Duration })
	end)
end

-- Ruban blanc bleuté le long du bas de chaque jambe : il dessine l'arc de la roue.
local function legRibbons(character: Model, lifetime: number): { Trail }
	local ribbons: { Trail } = {}
	for _, name in { "LeftLowerLeg", "RightLowerLeg" } do
		local leg = bodyPart(character, name)
		if leg then
			local h = leg.Size.Y / 2
			local top = Instance.new("Attachment")
			top.Name = "FigureFxTop"
			top.Position = Vector3.new(0, -h * 0.1, 0)
			top.Parent = leg
			local bottom = Instance.new("Attachment")
			bottom.Name = "FigureFxBottom"
			bottom.Position = Vector3.new(0, -h - 0.3, 0)
			bottom.Parent = leg
			local trail = Instance.new("Trail")
			trail.Name = "FigureFxRibbon"
			trail.Attachment0 = top
			trail.Attachment1 = bottom
			trail.Color = ColorSequence.new(COLOR)
			trail.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.15),
				NumberSequenceKeypoint.new(0.5, 0.55),
				NumberSequenceKeypoint.new(1, 1),
			})
			trail.WidthScale = NumberSequence.new(1, 0.3) -- s'affine en s'effaçant
			trail.Lifetime = lifetime
			trail.LightEmission = 0.7
			trail.LightInfluence = 0
			trail.MinLength = 0.05
			trail.FaceCamera = false
			trail.Enabled = false
			trail.Parent = leg
			table.insert(ribbons, trail)
		end
	end
	return ribbons
end

-- Hauteur du sol sous le personnage (rayon vers le bas), sinon estimée depuis la HumanoidRootPart.
local function groundHeight(character: Model, root: BasePart, humanoid: Humanoid): number
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character, fxFolder() }
	local hit = workspace:Raycast(root.Position, Vector3.new(0, -60, 0), params)
	if hit then
		return hit.Position.Y
	end
	return root.Position.Y - (humanoid.HipHeight + root.Size.Y / 2)
end

-- « Mur du son » du dash au sol (R2, d'après les planches de la DA, profil V5, 2026-12-16). Temps depuis le début du dash :
-- - 0-85 ms : front d'air léger devant le torse (onde de 4 studs à 25 %), qui avance avec lui ;
-- - vers 85 ms il se détache et reste sur place : le torse le traverse (claquement à 90 %), il se dilate (5,5 / 7,5 / 10 studs) ;
-- - trois petites ondes derrière lui, plus petites vers le départ, une longue ligne centrale du départ jusqu'au dos ;
-- - des traits nerveux qui partent des flancs vers l'arrière ;
-- - le dash dure 0,25 s : trop court pour l'œil (Gweny, 2026-12-16). Ce qui est derrière le joueur traîne donc jusqu'à
--   SONIC_END, figé dans l'air (onde qui se défait sur place, ligne et traits qui s'effacent lentement).
-- Les ondes sont coupées au ras du sol (SurfaceGui qui rogne l'image). Les autres joueurs : grande onde et ligne seules.
local SONIC_END = 0.6
local SONIC_BREAK = 0.085 -- le front se détache ici
local SONIC_LEAD = 0.8 -- studs : avance du front sur le torse (le torse le traverse vers 100 ms)
local SONIC_PPS = 40
local SONIC_CYAN = Color3.fromRGB(140, 200, 255)
local SONIC_STREAK = Color3.fromRGB(220, 235, 255)
-- Textures dessinées dans Blender d'après les planches (job dans le dossier de notes, 2026-12-16).
-- Onde : planche 2x2 de 512 px par case. 0 anneau de vent formé, 1 qui se disperse, 2 qui se casse, 3 petite onde.
-- À REMPLACER par les rbxassetid du groupe avant le commit (aperçu local, visible sur ce PC seulement).
local WAVE_SHEET = "rbxasset://textures/vfx-preview/v1-aura_onde_air.png"
local WIND_STREAK = "rbxasset://textures/vfx-preview/v1-aura_trait_vent.png" -- aiguille effilée aux deux bouts
local WAVE_CELL = 512
local WAVE_IMAGE_SCALE = 1.1 -- l'anneau dessiné occupe ~74 % de sa case : image un peu plus grande que l'onde voulue
local WAVE_SPIN = 110 -- degrés par seconde : l'anneau tourne un peu, comme un tourbillon d'air
-- Grande onde : temps -> diamètre, opacité, éclat.
local MAIN_KEYS = {
	{ 0, 3.2, 0, 1.5 },
	{ 0.05, 4, 0.25, 1.5 },
	{ SONIC_BREAK, 4.4, 0.3, 1.5 },
	{ 0.1, 5.5, 0.9, 2.5 },
	{ 0.17, 7.5, 0.5, 1.6 },
	{ 0.25, 10, 0.42, 1.4 },
	{ 0.4, 11.4, 0.25, 1.25 },
	{ SONIC_END, 12.4, 0, 1.1 },
}
-- Petites ondes : part de la distance départ -> grande onde, diamètre, naissance, mort.
local SMALL_WAVES = {
	{ 0.72, 3.4, 0.1, 0.5 },
	{ 0.46, 2.5, 0.125, 0.47 },
	{ 0.22, 1.6, 0.15, 0.44 },
}
-- Traits des flancs : décalage côté, hauteur (depuis le torse), longueur, naissance, mort. Ils suivent le torse pendant
-- STREAK_GROW puis restent figés dans l'air et s'effacent.
local STREAK_GROW = 0.06
local STREAKS = {
	{ -1.1, 0.9, 7, 0.09, 0.48 },
	{ 1.2, 1.2, 5, 0.1, 0.45 },
	{ -1.3, -0.4, 4, 0.11, 0.42 },
	{ 1.0, -0.8, 6.5, 0.095, 0.5 },
	{ -0.9, -1.3, 3, 0.13, 0.4 },
	{ 1.4, 0.3, 8, 0.12, 0.47 },
	{ -1.5, 1.6, 4.5, 0.14, 0.44 },
	{ 0.9, 1.8, 3.5, 0.105, 0.38 },
}

type SonicWave = {
	face: Part,
	guis: { SurfaceGui },
	dark: { ImageLabel },
	light: { ImageLabel }, -- image courante de la planche
	next: { ImageLabel }, -- image suivante, en fondu enchaîné
}

local function waveImage(gui: SurfaceGui, color: Color3, z: number): ImageLabel
	local image = ringImage(gui, color, 1, z, WAVE_SHEET)
	image.ImageRectSize = Vector2.new(WAVE_CELL, WAVE_CELL)
	return image
end

local function setFrame(image: ImageLabel, frame: number)
	image.ImageRectOffset = Vector2.new(frame % 2, frame // 2) * WAVE_CELL
end

local function newSonicWave(withDark: boolean, lightColor: Color3): SonicWave
	local face = fxPart(COLOR, 0.999)
	face.Name = "DashOndeAir"
	local w: SonicWave = { face = face, guis = {}, dark = {}, light = {}, next = {} }
	for _, side in { Enum.NormalId.Front, Enum.NormalId.Back } do
		local gui = Instance.new("SurfaceGui")
		gui.Face = side
		gui.LightInfluence = 0
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = SONIC_PPS
		gui.ClipsDescendants = true
		gui.Parent = face
		table.insert(w.guis, gui)
		if withDark then
			table.insert(w.dark, waveImage(gui, AIR_DARK, 1))
		end
		table.insert(w.light, waveImage(gui, lightColor, 2))
		table.insert(w.next, waveImage(gui, lightColor, 3))
	end
	return w
end

-- Onde de `diameter` studs centrée sur `center`, face au dash ; la plaque s'arrête au sol, l'image est rognée.
-- `phase` : position dans la planche (0 formée -> 1 dispersée -> 2 cassée, fondu entre deux images ; 3 petite onde).
-- `spin` : rotation de l'image en degrés.
local function setSonicWave(
	w: SonicWave,
	center: Vector3,
	dir: Vector3,
	diameter: number,
	floorY: number,
	opacity: number,
	brightness: number,
	phase: number,
	spin: number
)
	local size = diameter * WAVE_IMAGE_SCALE
	local outer = size * RING_DARK_SCALE
	local top = center.Y + outer / 2
	local bottom = math.max(center.Y - outer / 2, floorY + 0.05)
	local mid = Vector3.new(center.X, (top + bottom) / 2, center.Z)
	w.face.Size = Vector3.new(outer, math.max(top - bottom, 0.1), 0.05)
	w.face.CFrame = CFrame.lookAt(mid, mid + dir)
	local fromTop = (top - center.Y) * SONIC_PPS
	opacity = math.clamp(opacity, 0, 1)
	local frame = math.min(math.floor(phase), 3)
	local blend = if phase >= 2 then 0 else phase - frame
	-- Fondu sans creux : chaque image reste pleine sur la moitié du fondu.
	local nowAlpha = 1 - opacity * math.min(1, 2 * (1 - blend))
	local nextAlpha = if blend > 0 then 1 - opacity * math.min(1, 2 * blend) else 1
	for _, gui in w.guis do
		gui.Brightness = brightness
	end
	for i, image in w.light do
		local follow = w.next[i]
		for _, img in { image, follow } do
			img.Size = UDim2.fromOffset(size * SONIC_PPS, size * SONIC_PPS)
			img.Position = UDim2.new(0.5, 0, 0, fromTop)
			img.Rotation = spin
		end
		setFrame(image, frame)
		setFrame(follow, math.min(frame + 1, 2))
		image.ImageTransparency = nowAlpha
		follow.ImageTransparency = nextAlpha
	end
	for _, image in w.dark do
		image.Size = UDim2.fromOffset(outer * SONIC_PPS, outer * SONIC_PPS)
		image.Position = UDim2.new(0.5, 0, 0, fromTop)
		image.Rotation = spin
		setFrame(image, frame)
		image.ImageTransparency = 1 - opacity * 0.35 -- liseré léger : lisible sur sol clair sans faire arche
	end
end

local function keyed(keys: { { number } }, t: number): (number, number, number)
	for i = 2, #keys do
		local a, b = keys[i - 1], keys[i]
		if t <= b[1] then
			local k = (t - a[1]) / (b[1] - a[1])
			return lerp(a[2], b[2], k), lerp(a[3], b[3], k), lerp(a[4], b[4], k)
		end
	end
	local last = keys[#keys]
	return last[2], last[3], last[4]
end

local function sonicBeam(parent: Part, color: Color3, width0: number, width1: number, emission: number, z: number): Beam
	local beam = Instance.new("Beam")
	beam.Color = ColorSequence.new(color)
	beam.LightEmission = emission
	beam.LightInfluence = 0
	beam.Brightness = if emission > 0 then 3 else 1 -- la texture ne remplit pas toute la largeur : un peu plus d'éclat
	beam.Texture = WIND_STREAK
	beam.TextureMode = Enum.TextureMode.Stretch
	beam.TextureLength = 1
	beam.FaceCamera = true
	beam.Segments = 1
	beam.Width0 = width0
	beam.Width1 = width1
	beam.ZOffset = z
	beam.Parent = parent
	return beam
end

-- Beam entre deux points du monde (attachments d'une pièce ancrée à l'origine).
type SonicLine = { a0: Attachment, a1: Attachment, beams: { Beam } }

local function newSonicLine(anchor: Part): SonicLine
	local a0 = Instance.new("Attachment")
	a0.Parent = anchor
	local a1 = Instance.new("Attachment")
	a1.Parent = anchor
	return { a0 = a0, a1 = a1, beams = {} }
end

local function addLineBeam(line: SonicLine, beam: Beam)
	beam.Attachment0 = line.a0
	beam.Attachment1 = line.a1
	table.insert(line.beams, beam)
end

local function sonicTrail(t0: number, torso: BasePart, root: BasePart, floorY: number, own: boolean)
	local anchor = fxPart(COLOR, 1)
	anchor.Name = "DashMurDuSon"
	anchor.Size = Vector3.one * 0.2
	anchor.CFrame = CFrame.new()
	local start = torso.Position
	local dir = dashDirection(root)
	local main = newSonicWave(own, AIR_LIGHT)
	local mainCenter = start + dir * SONIC_LEAD
	local axisY = start.Y
	local smalls: { [number]: SonicWave } = {}
	-- Ligne centrale : du départ jusqu'au dos, dans l'axe du dash.
	local line = newSonicLine(anchor)
	-- Largeurs x2,5 : l'aiguille dessinée n'occupe que le milieu du Beam.
	if own then
		addLineBeam(line, sonicBeam(anchor, AIR_DARK, 0.15, 0.6, 0, 0))
	end
	addLineBeam(line, sonicBeam(anchor, AIR_LIGHT, 0.08, 0.3, 1, 1))
	local streaks: { SonicLine } = {}
	local frozen: { [number]: { Vector3 } } = {} -- traits figés : arrière, avant
	local lastTip: Vector3? = nil
	if own then
		for _ = 1, #STREAKS do
			local streak = newSonicLine(anchor)
			addLineBeam(streak, sonicBeam(anchor, SONIC_STREAK, 0.05, 0.32, 1, 1))
			table.insert(streaks, streak)
		end
	end

	local connection: RBXScriptConnection
	local function finish()
		connection:Disconnect()
		anchor:Destroy()
		main.face:Destroy()
		for _, w in smalls do
			w.face:Destroy()
		end
	end
	local function step()
		local t = os.clock() - t0
		if t >= SONIC_END or not torso.Parent then
			finish()
			return
		end
		local body = torso.Position
		if t < SONIC_BREAK then
			-- Le front avance avec le torse ; on suit le vrai sens du dash dès que la poussée est là.
			dir = dashDirection(root)
			mainCenter = body + dir * SONIC_LEAD
			axisY = body.Y
		end
		local right = dir:Cross(Vector3.yAxis)
		local d, opacity, brightness = keyed(MAIN_KEYS, t)
		if not own then
			opacity *= 0.8
		end
		-- Planche : anneau formé jusqu'au passage du torse (100 ms), puis il se disperse et se casse.
		local phase = math.clamp((t - 0.1) / 0.15, 0, 2)
		-- Éclat x1,4 : les brins dessinés sont plus fins que l'ancien anneau plein (même présence à l'écran).
		setSonicWave(main, mainCenter, dir, d, floorY, opacity, brightness * 1.4, phase, t * WAVE_SPIN)

		local origin = Vector3.new(start.X, axisY, start.Z)
		local toMain = (mainCenter - origin):Dot(dir)
		if own then
			for i, spec in SMALL_WAVES do
				local born, dies = spec[3], spec[4]
				if t >= born and t < dies and not smalls[i] then
					smalls[i] = newSonicWave(false, SONIC_CYAN)
				end
				local w = smalls[i]
				if w then
					if t >= dies then
						w.face:Destroy()
						smalls[i] = nil
					else
						local k = (t - born) / (dies - born)
						local o = if k < 0.15
							then lerp(0.45, 0.9, k / 0.15)
							else lerp(0.9, 0, ((k - 0.15) / 0.85) ^ 1.3)
						-- Posées presque au ras du sol : de dos, de petits arcs en file plutôt que des cercles emboîtés (cible).
						local along = origin + dir * (toMain * spec[1])
						local center = Vector3.new(along.X, floorY + spec[2] * 0.15, along.Z)
						setSonicWave(
							w,
							center,
							dir,
							spec[2] * lerp(1, 1.25, k),
							floorY,
							o,
							2.2,
							3,
							i * 40 - t * WAVE_SPIN * 1.5
						)
					end
				end
			end
		end

		-- Ligne centrale : visible dès le détachement ; figée à la fin du dash (elle ne suit pas le joueur), puis s'efface.
		local lineOn = t >= SONIC_BREAK
		local tip = Vector3.new(body.X, axisY, body.Z) - dir * 0.6
		if t >= Config.Dash.Duration then
			local held = lastTip or tip
			lastTip = held
			tip = held
		end
		line.a0.WorldPosition = origin
		line.a1.WorldPosition = if lineOn then tip else origin
		local lineFade = math.clamp((t - 0.28) / (SONIC_END - 0.28), 0, 1) ^ 0.8
		for _, beam in line.beams do
			beam.Transparency = if lineOn
				then NumberSequence.new(lerp(0.55, 1, lineFade), lerp(0, 1, lineFade))
				else NumberSequence.new(1)
		end

		for i, streak in streaks do
			local spec = STREAKS[i]
			local born, dies = spec[4], spec[5]
			local alpha = 1
			local len = 0
			if t >= born and t < dies then
				local k = (t - born) / (dies - born)
				len = spec[3] * math.min((t - born) / STREAK_GROW, 1)
				alpha = if k < 0.3 then 0 else ((k - 0.3) / 0.7) ^ 0.7
			end
			local ends = frozen[i]
			if not ends then
				local front = body + right * spec[1] + Vector3.yAxis * spec[2] - dir * 0.4
				local back = front
					- dir * len
					+ right * (math.sign(spec[1]) * len * 0.3)
					+ Vector3.yAxis * (spec[2] * len * 0.05)
				ends = { back, front }
				if t >= born + STREAK_GROW then
					frozen[i] = ends
				end
			end
			streak.a0.WorldPosition = ends[1]
			streak.a1.WorldPosition = ends[2]
			streak.beams[1].Transparency = NumberSequence.new(1, alpha)
		end
	end
	connection = RunService.Heartbeat:Connect(step)
	step()
	-- Filet de sécurité si le personnage disparaît pendant le dash.
	Debris:AddItem(anchor, SONIC_END + 0.2)
	Debris:AddItem(main.face, SONIC_END + 0.2)
end

-- Dash au sol (#185) : l'effet du pas d'air, plus petit, lancé quand le corps est au plus bas (repère « Depart » de
-- l'animation Dash). Appelé par CharacterFx.dash pour tous les joueurs : son propre dash à l'appui, celui des autres
-- à l'attribut DashingUntil (écrit par le serveur, donc pas de rafale possible).
local GROUND_DEPART = 0.07 -- secondes : repère « Depart » de l'animation Dash

function FigureFx.groundDash(character: Model, own: boolean)
	local torso = bodyPart(character, "UpperTorso")
	local root = bodyPart(character, "HumanoidRootPart")
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not (torso and root and humanoid) then
		return
	end
	sonicTrail(os.clock(), torso, root, groundHeight(character, root, humanoid), own)
	task.delay(GROUND_DEPART, function()
		if not torso.Parent or humanoid.Health <= 0 then
			return
		end
		local dir = dashDirection(root)
		local floorY = groundHeight(character, root, humanoid)
		groundShock(Vector3.new(root.Position.X, floorY, root.Position.Z))
		airStreaks(torso, root, humanoid, dir, own, {
			scale = 1,
			life = Config.Dash.Duration - GROUND_DEPART,
			floorY = floorY,
			body = true,
		})
	end)
end

local function play(character: Model, figure: Figure, track: AnimationTrack)
	local root = bodyPart(character, "HumanoidRootPart")
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local leftFoot = bodyPart(character, "LeftFoot")
	local rightFoot = bodyPart(character, "RightFoot")
	local lowerTorso = bodyPart(character, "LowerTorso")
	local upperTorso = bodyPart(character, "UpperTorso")
	local head = bodyPart(character, "Head")
	if not (root and humanoid and leftFoot and rightFoot and lowerTorso and upperTorso and head) then
		return -- personnage incomplet (ou pas R15) : pas d'effet
	end
	-- Une seule figure à la fois par personnage, et pas plus souvent que le délai entre deux figures : un tricheur qui
	-- lancerait les animations en boucle ne peut pas faire ramer les autres joueurs.
	local now = os.clock()
	-- Par figure : le dash en l'air (PasDAir) s'enchaîne naturellement juste après un bond. Le pas d'air suit le délai
	-- entre deux dashs (Double dash : un 2e dash Dash.Duration × 2 après le 1er), pas celui des figures.
	local starts = lastStart[character] or {}
	lastStart[character] = starts
	local cooldown = if figure == "PasDAir" then Config.Dash.Duration * 2 else Config.Figures.Cooldown
	if now - (starts[figure] or -math.huge) < cooldown * 0.8 then
		return
	end
	starts[figure] = now
	local previous = active[character]
	if previous then
		previous()
	end
	local own = character == player.Character
	local camera = workspace.CurrentCamera
	-- Images rémanentes (l'effet le plus lourd) : toujours pour soi, et pour au plus MAX_OTHER_GHOSTS autres
	-- joueurs proches à la fois, avec un pas plus large.
	local ghostsAllowed = own
		or (
			otherGhosts < MAX_OTHER_GHOSTS
			and camera ~= nil
			and (camera.CFrame.Position - root.Position).Magnitude < GHOST_RANGE
		)
	if ghostsAllowed and not own then
		otherGhosts += 1
	end
	local groundY = groundHeight(character, root, humanoid)
	local feet = { leftFoot, rightFoot }
	local function lowestFoot(): BasePart
		return if leftFoot.Position.Y < rightFoot.Position.Y then leftFoot else rightFoot
	end

	-- Réglages par figure (valeurs des essais validés).
	local ghostStep = if not own then OTHER_GHOST_STEP elseif figure == "JumpOverCourt" then 1 / 16 else 1 / 10
	local ghostTransparency = if figure == "JumpOverCourt" then 0.35 else 0.45
	local footHigh, footLow = 2.5, 0.45 -- « pouf » : pied passé au-dessus de footHigh puis revenu sous footLow
	if figure == "PasDAir" then
		footHigh, footLow = 2, 0.5
	end
	local footPoufs = figure ~= "JumpOverCourt"

	local inAir = false
	local ribbons: { Trail } = if figure == "RoueSautee" then legRibbons(character, 0.3) else {}
	local function setRibbons(on: boolean)
		for _, trail in ribbons do
			trail.Enabled = on
		end
	end

	-- Lignes de vitesse de la figure avant : une boîte invisible suit le centre du corps, tournée dans le sens
	-- réel du déplacement (direction lissée : la courbe du saut, sans les secousses des membres).
	local zone: Part? = nil
	local lines: ParticleEmitter? = nil
	local lastCenter = Vector3.zero
	local direction = root.CFrame.LookVector
	local function bodyCenter(): Vector3
		return (upperTorso.Position + lowerTorso.Position + head.Position) / 3
	end
	if figure == "JumpOverCourt" then
		local box = fxPart(COLOR, 1)
		box.Name = "FigureFxLines"
		box.Size = Vector3.new(3, 3.5, 0.5)
		box.CFrame = root.CFrame
		local emitter = speedLinesEmitter()
		emitter.Parent = box
		zone, lines = box, emitter
		lastCenter = bodyCenter()
	end

	local connections: { RBXScriptConnection } = {}
	local function on(marker: string, callback: () -> ())
		table.insert(connections, track:GetMarkerReachedSignal(marker):Connect(callback))
	end

	if figure == "JumpOverCourt" then
		on("Saut", function()
			dustAt(groundY, leftFoot.Position, 14)
			inAir = true
			if lines then
				lines.Enabled = true
			end
		end)
		on("Impact", function()
			inAir = false
			if lines then
				lines.Enabled = false
			end
			dustAt(groundY, lowerTorso.Position + root.CFrame.LookVector * 1.5, 30)
		end)
		on("Releve", function()
			dustAt(groundY, lowerTorso.Position, 8)
		end)
	elseif figure == "RoueSautee" then
		on("Saut", function()
			dustAt(groundY, lowestFoot().Position, 14)
			inAir = true
			setRibbons(true)
		end)
		on("Impact", function()
			inAir = false
			setRibbons(false)
		end)
	else -- PasDAir : lancé à l'appui du dash (Controllers/Dash), en cours d'animation, d'où un départ sans repère.
		airDash(upperTorso, root, humanoid, own)
	end

	local ghostClock = 0
	local wasHigh, landed = { false, false }, { false, false }
	local finished = false

	local function finish()
		if finished then
			return
		end
		finished = true
		if active[character] == finish then
			active[character] = nil
		end
		if ghostsAllowed and not own then
			otherGhosts -= 1
		end
		for _, connection in connections do
			connection:Disconnect()
		end
		setRibbons(false)
		for _, trail in ribbons do
			-- On laisse le ruban s'effacer avant de le retirer.
			local top, bottom = trail.Attachment0, trail.Attachment1
			Debris:AddItem(trail, 0.5)
			if top then
				Debris:AddItem(top, 0.5)
			end
			if bottom then
				Debris:AddItem(bottom, 0.5)
			end
		end
		if lines then
			lines.Enabled = false
		end
		if zone then
			Debris:AddItem(zone, 0.3)
		end
	end

	table.insert(
		connections,
		RunService.Heartbeat:Connect(function(dt)
			-- Fin de l'animation, personnage retiré (tribune, réapparition) ou éliminé : on arrête tout.
			if not track.IsPlaying or not character:IsDescendantOf(workspace) or humanoid.Health <= 0 then
				finish()
				return
			end
			if zone then
				local center = bodyCenter()
				local velocity = (center - lastCenter) / math.max(dt, 1 / 240)
				lastCenter = center
				if velocity.Magnitude > 4 then
					direction = direction:Lerp(velocity.Unit, math.clamp(dt * 5, 0, 1)).Unit
				end
				zone.CFrame = CFrame.lookAt(center, center + direction, Vector3.yAxis)
			end
			-- Images rémanentes : seulement en l'air.
			if ghostsAllowed and inAir then
				ghostClock += dt
				if ghostClock >= ghostStep then
					ghostClock -= ghostStep
					ghostSnapshot(character, root, ghostTransparency)
				end
			else
				ghostClock = 0
			end
			if footPoufs then
				for i, foot in feet do
					local y = foot.Position.Y - groundY
					if y > footHigh then
						wasHigh[i] = true
					end
					if wasHigh[i] and not landed[i] and y < footLow then
						landed[i] = true
						dustAt(groundY, foot.Position, 12)
					end
				end
			end
		end)
	)
	table.insert(connections, track.Stopped:Connect(finish))
	active[character] = finish
end

local function watchCharacter(character: Model)
	local humanoid = character:WaitForChild("Humanoid", 10)
	local animator = humanoid and humanoid:WaitForChild("Animator", 10)
	if not (animator and animator:IsA("Animator")) then
		return
	end
	local played: RBXScriptConnection
	-- Coupée quand le personnage quitte le jeu (réapparition, départ du joueur).
	local removed = character.AncestryChanged:Connect(function()
		if not character.Parent then
			played:Disconnect()
			lastStart[character] = nil
		end
	end)
	played = animator.AnimationPlayed:Connect(function(track: AnimationTrack)
		if not character.Parent then
			removed:Disconnect()
			return
		end
		local animation = track.Animation
		if not animation then
			return
		end
		local figure: Figure? = figureById[assetNumber(animation.AnimationId)]
		if figure then
			play(character, figure, track)
		end
	end)
end

local characterAdded: { [Player]: RBXScriptConnection } = {}

local function watchPlayer(target: Player)
	if target.Character then
		task.spawn(watchCharacter, target.Character)
	end
	characterAdded[target] = target.CharacterAdded:Connect(watchCharacter)
end

function FigureFx.start()
	local figures: { Figure } = { "JumpOverCourt" :: Figure, "RoueSautee" :: Figure, "PasDAir" :: Figure }
	for _, figure: Figure in figures do
		local entry = Config.Animations[figure]
		if entry and entry.Id ~= "" then
			figureById[assetNumber(entry.Id)] = figure
		end
	end
	for _, target in Players:GetPlayers() do
		watchPlayer(target)
	end
	Players.PlayerAdded:Connect(watchPlayer)
	Players.PlayerRemoving:Connect(function(target)
		local connection = characterAdded[target]
		if connection then
			connection:Disconnect()
			characterAdded[target] = nil
		end
	end)
end

return FigureFx
