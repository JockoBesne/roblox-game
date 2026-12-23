--!strict
-- Effets visuels sur les personnages, vus par tous (issue #62). Affichage seulement.
-- - Dash (« flash step », #90) : poussière basse au départ, onde de choc et traînées du pas d'air (FigureFx), deux
--   rubans fins le long des flancs, petit impact à l'arrivée ; pour son propre dash seulement : zoom bref, impact
--   frame et lignes de vitesse à l'écran. Pas d'images fantômes : réservées au skin Phantom Step. Son propre dash part tout de suite (Controllers/Dash) ; celui des
--   autres suit l'attribut DashingUntil écrit par le serveur.
-- - Touché (InvincibleUntil relancé) : étincelles et onde de choc blanche.
-- - Élimination (Alive passe à false pendant la manche) : explosion de fumée et d'étoiles, onde rouge, puis
--   nouveau nuage quand le joueur part en tribune (Config.Round.EliminationDelay).
-- - Double saut : plateforme d'air et ruban des pieds, dans Controllers/AirStepFx.
-- - Bonus : corps translucide et bleuté au dash avec Fantôme, renaissance du Phénix, aura dorée du Roi
--   de l'arène, annonce à tout le serveur quand quelqu'un prend une légendaire.
-- Mobile d'abord : tout est éphémère (Debris), peu de particules, aucune collision ni requête.

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Announcer = require(script.Parent.Announcer)
local FigureFx = require(script.Parent.FigureFx)
local BonusData = require(ReplicatedStorage.Shared.BonusData)
local Camera = require(script.Parent.Camera)
local Config = require(ReplicatedStorage.Shared.Config)
local Cosmetics = require(script.Parent.Cosmetics)
local Settings = require(script.Parent.Settings)
local Texts = require(ReplicatedStorage.Shared.Texts)

-- Réglages visuels (le graphiste peut les ajuster ici).
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local SPARK = "rbxasset://textures/particles/sparkles_main.dds"
local GHOST_COLOR = Color3.fromRGB(120, 200, 255) -- dash avec le bonus Fantôme : on voit qu'il traverse les balles
local GHOST_TRANSPARENCY = 0.5 -- corps translucide pendant le dash Fantôme
local GOLD = Color3.fromRGB(255, 200, 60)
local SKY = Color3.fromRGB(117, 213, 255) -- bleu ciel des rubans et de l'arrivée
local RIBBON_WIDTH = 0.3 -- studs : largeur des rubans au départ (ils s'affinent jusqu'à 0)
local RIBBON_LIFE = 0.15 -- secondes de persistance d'un point du ruban
local RIBBON_COLOR = ColorSequence.new(Color3.new(1, 1, 1), SKY) -- blanc près du corps, bleu ciel au bout
-- Textures VFX Studio choisies par Gwendal le 2026-12-15 (planches de ChatGPT) :
local RING_TEXTURE = "rbxassetid://18231592394" -- « Ring_2 », anneau cassé, le même que l'onde de départ (FigureFx)
local SPARK_LONG = "rbxassetid://15785273325" -- « SparkLong », étoile fine à 4 branches
local DUST_TEXTURE = "rbxassetid://12713735498" -- « fx_cloud_white_3 », poussière effilochée
local DUST_GRAY = Color3.fromRGB(200, 200, 205) -- poussière basse gris clair

local CharacterFx = {}

local player = Players.LocalPlayer
local lastLocalDash = 0

local function lerpNumber(a: number, b: number, k: number): number
	return a + (b - a) * k
end

local function root(character: Model?): BasePart?
	local part = character and character:FindFirstChild("HumanoidRootPart")
	return if part and part:IsA("BasePart") then part else nil
end

-- Petite pièce invisible, ancrée, sans collision : support des particules et des formes d'effet.
local function holder(position: Vector3, life: number): Part
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.CastShadow = false
	part.Transparency = 1
	part.Size = Vector3.one * 0.2
	part.Position = position
	part.Parent = workspace
	Debris:AddItem(part, life)
	return part
end

type Burst = {
	texture: string,
	count: number,
	color: ColorSequence,
	size: NumberSequence,
	life: NumberRange,
	speed: NumberRange,
	lightEmission: number?,
	drag: number?,
}

local function burst(position: Vector3, b: Burst)
	local attachment = Instance.new("Attachment")
	attachment.Parent = holder(position, b.life.Max + 0.5)
	local emitter = Instance.new("ParticleEmitter")
	emitter.Enabled = false
	emitter.Texture = b.texture
	emitter.Color = b.color
	emitter.Size = b.size
	emitter.Lifetime = b.life
	emitter.Speed = b.speed
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Rotation = NumberRange.new(0, 360)
	emitter.RotSpeed = NumberRange.new(-90, 90)
	emitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.2),
		NumberSequenceKeypoint.new(1, 1),
	})
	emitter.LightEmission = b.lightEmission or 0
	emitter.Drag = b.drag or 4
	emitter.Parent = attachment
	emitter:Emit(b.count)
end

local function smoke(position: Vector3, count: number, scale: number)
	burst(position, {
		texture = SMOKE,
		count = count,
		color = ColorSequence.new(Color3.fromRGB(235, 235, 240), Color3.fromRGB(150, 150, 165)),
		size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1.5 * scale),
			NumberSequenceKeypoint.new(1, 4 * scale),
		}),
		life = NumberRange.new(0.35, 0.6),
		speed = NumberRange.new(4 * scale, 9 * scale),
	})
end

local function sparks(position: Vector3, count: number, color: Color3)
	burst(position, {
		texture = SPARK,
		count = count,
		color = ColorSequence.new(Color3.new(1, 1, 1), color),
		size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 2.2),
			NumberSequenceKeypoint.new(1, 0),
		}),
		life = NumberRange.new(0.25, 0.45),
		speed = NumberRange.new(14, 24),
		lightEmission = 1,
		drag = 6,
	})
end

-- Sphère lumineuse qui grossit et s'efface : l'« onde de choc ».
local function shockwave(position: Vector3, color: Color3, size: number, duration: number)
	local ball = holder(position, duration + 0.1)
	ball.Shape = Enum.PartType.Ball
	ball.Material = Enum.Material.Neon
	ball.Color = color
	ball.Size = Vector3.one * 1
	ball.Transparency = 0.35
	TweenService:Create(
		ball,
		TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Size = Vector3.one * size, Transparency = 1 }
	):Play()
end

-- Anneau de lumière à plat au sol, qui s'ouvre jusqu'à `size` studs de diamètre (`closing` : qui se referme). Ne cache
-- pas les balles, contrairement à l'onde de choc : à préférer pour les grandes tailles.
local function ring(position: Vector3, colors: ColorSequence, size: number, duration: number, closing: boolean?)
	local width = size / 0.9 -- marge pour l'épaisseur du trait
	local plate = holder(position, duration + 0.1)
	plate.Size = Vector3.new(width, 0.05, width)
	plate.Position = position
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Top
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = math.min(20, 800 / width) -- grand anneau : image plus grossière, même mémoire
	gui.LightInfluence = 0
	local shape = Instance.new("Frame")
	shape.BackgroundTransparency = 1
	shape.AnchorPoint = Vector2.new(0.5, 0.5)
	shape.Position = UDim2.fromScale(0.5, 0.5)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = shape
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.new(1, 1, 1)
	local gradient = Instance.new("UIGradient")
	gradient.Color = colors
	gradient.Parent = stroke
	stroke.Parent = shape
	shape.Parent = gui
	gui.Parent = plate

	local thick = 0.04 * width * gui.PixelsPerStud
	local grow = TweenInfo.new(
		duration,
		Enum.EasingStyle.Quart,
		if closing then Enum.EasingDirection.In else Enum.EasingDirection.Out
	)
	local fade = TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.In) -- encore visible à sa taille finale
	shape.Size = if closing then UDim2.fromScale(0.9, 0.9) else UDim2.fromScale(0.05, 0.05)
	stroke.Thickness = if closing then thick / 4 else thick
	stroke.Transparency = if closing then 0.6 else 0
	TweenService
		:Create(shape, grow, { Size = if closing then UDim2.fromScale(0.05, 0.05) else UDim2.fromScale(0.9, 0.9) })
		:Play()
	TweenService:Create(
		stroke,
		fade,
		if closing then { Thickness = thick, Transparency = 0 } else { Thickness = thick / 8, Transparency = 1 }
	):Play()
end

-- Traînées créées une fois par personnage, allumées pendant le dash.
local function trails(character: Model): { Trail }
	local found: { Trail } = {}
	for _, item in character:GetDescendants() do
		if item:IsA("Trail") and item.Name == "DashTrail" then
			table.insert(found, item)
		end
	end
	if #found > 0 then
		return found
	end
	-- Deux rubans fins, un par flanc (pas une plaque sur tout le torse : elle faisait un drap blanc). Chaque ruban
	-- est tendu entre deux points écartés de RIBBON_WIDTH, tourné vers la caméra, et s'affine jusqu'à 0.
	local function make(partName: string, side: number)
		local part = character:FindFirstChild(partName)
		if not (part and part:IsA("BasePart")) then
			return
		end
		local x = side * (part.Size.X / 2 + 0.15)
		local top = Instance.new("Attachment")
		top.Name = "DashTrailTop"
		top.Position = Vector3.new(x, -0.2 + RIBBON_WIDTH / 2, 0)
		top.Parent = part
		local bottom = Instance.new("Attachment")
		bottom.Name = "DashTrailBottom"
		bottom.Position = Vector3.new(x, -0.2 - RIBBON_WIDTH / 2, 0)
		bottom.Parent = part
		local trail = Instance.new("Trail")
		trail.Name = "DashTrail"
		trail.Attachment0 = top
		trail.Attachment1 = bottom
		trail.Enabled = false
		trail.Lifetime = RIBBON_LIFE
		trail.MinLength = 0.05
		trail.FaceCamera = true
		trail.LightEmission = 1
		trail.LightInfluence = 0
		trail.Transparency = NumberSequence.new(0.25, 1)
		trail.WidthScale = NumberSequence.new(1, 0)
		trail.Parent = part
		table.insert(found, trail)
	end
	make("UpperTorso", -1)
	make("UpperTorso", 1)
	return found
end

-- Impact frame au départ de son propre dash (chiffres de ChatGPT, 2026-12-15) : une image noir et blanc éclaircie,
-- une image noir et blanc contrastée (0,025 s chacune, soit une image à 60 i/s), puis retour fondu en 0,04 s.
local IMPACT_FRAMES = {
	{ Brightness = 0.15, Contrast = 0, Saturation = -1 },
	{ Brightness = 0, Contrast = 0.65, Saturation = -1 },
}
local IMPACT_RETURN = 0.04
local impactEffect: ColorCorrectionEffect? = nil

local function impactFrame()
	local camera = workspace.CurrentCamera
	if not camera or impactEffect then
		return
	end
	local cc = Instance.new("ColorCorrectionEffect")
	cc.Name = "DashImpactFrame"
	cc.Parent = camera
	impactEffect = cc
	task.spawn(function()
		for _, look in IMPACT_FRAMES do
			cc.Brightness = look.Brightness
			cc.Contrast = look.Contrast
			cc.Saturation = look.Saturation
			RunService.RenderStepped:Wait()
		end
		local back = TweenService:Create(
			cc,
			TweenInfo.new(IMPACT_RETURN, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{ Brightness = 0, Contrast = 0, Saturation = 0 }
		)
		back.Completed:Connect(function()
			cc:Destroy()
			impactEffect = nil
		end)
		back:Play()
	end)
end

-- Lignes de vitesse d'anime pendant son propre dash (refaites le 2026-12-16 : les traits fins unis manquaient de
-- dynamisme). Coins épais hors de l'écran, pointe fine vers le centre (texture dessinée dans Blender). Deux salves
-- décalées ; chaque ligne jaillit vers le centre en 40 ms, puis sa base la rattrape et elle s'éteint.
-- Le centre reste dégagé : la pointe ne rentre jamais dans l'ellipse protégée (balles visibles).
-- À REMPLACER par le rbxassetid du groupe avant le commit (aperçu local, visible sur ce PC seulement).
local SCREEN_LINE_TEXTURE = "rbxasset://textures/vfx-preview/v1-aura_ligne_ecran.png"
local SCREEN_LINE_SALVOS = { { at = 0, count = 16 }, { at = 0.045, count = 11 } }
local SCREEN_LINE_SAFE = Vector2.new(0.27, 0.33) -- demi-axes de l'ellipse protégée, en part de l'écran
local SCREEN_LINE_REACH = { 0.0, 0.18 } -- pointe : au bord de l'ellipse protégée, ou un peu plus loin
local SCREEN_LINE_THICK = { 0.007, 0.022 } -- épaisseur de la base, en part de la hauteur de l'écran
local SCREEN_LINE_SHOOT = 0.04 -- secondes : la pointe jaillit vers le centre
local SCREEN_LINE_LIFE = { 0.12, 0.17 } -- secondes de vie d'une ligne
local SCREEN_LINE_DARK = Color3.fromRGB(45, 95, 190) -- liseré : lisible sur le ciel et les arènes claires

-- Poussière du départ au sol (chiffres de ChatGPT, 2026-12-15) : 7 grains bas, gris clair, projetés vers l'arrière
-- et un peu sur les côtés, 5 à 12° au-dessus du sol.
local function dashDust(position: Vector3, dir: Vector3)
	local anchor = holder(position, 0.4)
	-- Face avant de l'attache = arrière du dash, relevée de 8° (± 3,5° d'écart : 4,5 à 11,5°).
	anchor.CFrame = CFrame.lookAt(position, position - dir) * CFrame.Angles(math.rad(8), 0, 0)
	local attachment = Instance.new("Attachment")
	attachment.Parent = anchor
	local e = Instance.new("ParticleEmitter")
	e.Enabled = false
	e.Texture = DUST_TEXTURE
	e.Color = ColorSequence.new(DUST_GRAY)
	-- Tailles de ChatGPT x3 : à 0,18-0,45 stud, la poussière était invisible vue de la caméra de jeu (2026-12-15).
	e.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.7, 0.15), -- 0,55 à 0,85
		NumberSequenceKeypoint.new(1, 1.2, 0.15), -- 1,05 à 1,35
	})
	e.Transparency = NumberSequence.new(0.25, 1)
	e.Lifetime = NumberRange.new(0.1, 0.16)
	e.Speed = NumberRange.new(10, 16)
	e.Drag = 8
	e.Rotation = NumberRange.new(0, 360)
	e.EmissionDirection = Enum.NormalId.Front
	e.SpreadAngle = Vector2.new(20, 3.5)
	e.Parent = attachment
	e:Emit(7)
end

-- Arrivée du dash, au vrai moment où le déplacement s'arrête. Au sol : petit anneau plat sous les pieds (même
-- texture que l'onde de départ), blanc sur bleu ciel. En l'air : 4 étoiles fines, pas d'anneau qui enferme.
local ARRIVAL_LIFE = 0.08 -- secondes (5 images)
local ARRIVAL_RADIUS = { 0.25, 1.7 } -- studs

local function arrivalRing(position: Vector3)
	local plate = holder(position, ARRIVAL_LIFE + 0.05)
	plate.Transparency = 0.999 -- à 1, la SurfaceGui disparaît aussi
	plate.Size = Vector3.new(ARRIVAL_RADIUS[1] * 2, 0.05, ARRIVAL_RADIUS[1] * 2)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Top
	gui.LightInfluence = 0
	gui.PixelsPerStud = 40
	gui.Parent = plate
	local labels: { ImageLabel } = {}
	for _, layer in { { color = SKY, scale = 1.12 }, { color = Color3.new(1, 1, 1), scale = 1 } } do
		local image = Instance.new("ImageLabel")
		image.BackgroundTransparency = 1
		image.Image = RING_TEXTURE
		image.ImageColor3 = layer.color
		image.ImageTransparency = 0.35
		image.AnchorPoint = Vector2.new(0.5, 0.5)
		image.Position = UDim2.fromScale(0.5, 0.5)
		image.Size = UDim2.fromScale(layer.scale, layer.scale)
		image.Parent = gui
		table.insert(labels, image)
	end
	local info = TweenInfo.new(ARRIVAL_LIFE, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	local size = ARRIVAL_RADIUS[2] * 2
	TweenService:Create(plate, info, { Size = Vector3.new(size, 0.05, size) }):Play()
	for _, image in labels do
		TweenService:Create(image, info, { ImageTransparency = 1 }):Play()
	end
end

local function arrivalSparks(position: Vector3)
	burst(position, {
		texture = SPARK_LONG,
		count = 4,
		color = ColorSequence.new(Color3.new(1, 1, 1), SKY),
		size = NumberSequence.new(0.8, 0),
		life = NumberRange.new(0.08, 0.12),
		speed = NumberRange.new(10, 16),
		lightEmission = 1,
		drag = 6,
	})
end

-- Sens du dash à l'horizontale : la vitesse si elle est nette, sinon le regard du personnage.
local function flatDirection(part: BasePart): Vector3
	local v = part.AssemblyLinearVelocity
	local flat = Vector3.new(v.X, 0, v.Z)
	local look = Vector3.new(part.CFrame.LookVector.X, 0, part.CFrame.LookVector.Z)
	return if flat.Magnitude > 10 then flat.Unit elseif look.Magnitude > 0.1 then look.Unit else Vector3.zAxis
end

local function screenSpeedLines()
	local gui = Instance.new("ScreenGui")
	gui.Name = "DashSpeedLines"
	gui.IgnoreGuiInset = true
	gui.ScreenInsets = Enum.ScreenInsets.None -- tout l'écran, encoche comprise : les lignes partent du vrai bord
	gui.ResetOnSpawn = false
	gui.DisplayOrder = -1 -- sous l'interface du jeu
	gui.Parent = player:WaitForChild("PlayerGui")
	local camera = workspace.CurrentCamera
	local screen = if gui.AbsoluteSize.X > 0
		then gui.AbsoluteSize
		elseif camera then camera.ViewportSize
		else Vector2.new(1280, 720)
	local w, h = screen.X, screen.Y
	local center = Vector2.new(w / 2, h / 2)

	type SpeedLine = {
		born: number,
		life: number,
		dir: Vector2, -- du centre vers le bord
		outer: number, -- pixels du centre : base, hors de l'écran
		edge: number, -- pixels du centre : bord de l'écran
		tip: number, -- pixels du centre : là où la pointe s'arrête
		thick: number,
		light: ImageLabel,
		dark: ImageLabel,
	}
	local lines: { SpeedLine } = {}
	local function image(color: Color3, z: number): ImageLabel
		local label = Instance.new("ImageLabel")
		label.BackgroundTransparency = 1
		label.Image = SCREEN_LINE_TEXTURE
		label.ImageColor3 = color
		label.ImageTransparency = 1
		label.AnchorPoint = Vector2.new(0.5, 0.5) -- tourne autour de son milieu
		label.ZIndex = z
		label.Parent = gui
		return label
	end
	for _, salvo in SCREEN_LINE_SALVOS do
		local turn = math.random() * math.pi * 2
		for j = 1, salvo.count do
			-- Réparties autour de l'écran, chacune dans sa part (jamais deux collées), angles irréguliers.
			local a = turn + (j - 1 + 0.15 + math.random() * 0.7) / salvo.count * math.pi * 2
			local dir = Vector2.new(math.cos(a), math.sin(a))
			local edge = math.min(w / 2 / math.max(math.abs(dir.X), 1e-3), h / 2 / math.max(math.abs(dir.Y), 1e-3))
			local safe = 1 / math.sqrt((dir.X / (SCREEN_LINE_SAFE.X * w)) ^ 2 + (dir.Y / (SCREEN_LINE_SAFE.Y * h)) ^ 2)
			local thick = lerpNumber(SCREEN_LINE_THICK[1], SCREEN_LINE_THICK[2], math.random() ^ 1.5) * h
			table.insert(lines, {
				born = salvo.at,
				life = lerpNumber(SCREEN_LINE_LIFE[1], SCREEN_LINE_LIFE[2], math.random()),
				dir = dir,
				outer = edge + thick * 3,
				edge = edge,
				tip = math.min(
					safe + (edge - safe) * lerpNumber(SCREEN_LINE_REACH[1], SCREEN_LINE_REACH[2], math.random()),
					edge * 0.9
				),
				thick = thick,
				light = image(
					if math.random() < 0.35 then SKY:Lerp(Color3.new(1, 1, 1), 0.6) else Color3.new(1, 1, 1),
					2
				),
				dark = image(SCREEN_LINE_DARK, 1),
			})
		end
	end

	local t0 = os.clock()
	local connection: RBXScriptConnection
	connection = RunService.RenderStepped:Connect(function()
		local now = os.clock() - t0
		local alive = false
		for _, line in lines do
			local age = now - line.born
			if age < 0 or age > line.life then
				line.light.ImageTransparency = 1
				line.dark.ImageTransparency = 1
				alive = alive or age < 0
				continue
			end
			alive = true
			local k = age / line.life
			-- La pointe jaillit du bord vers le centre (sortie rapide), la base la rattrape sur la fin.
			local shoot = 1 - (1 - math.min(age / SCREEN_LINE_SHOOT, 1)) ^ 3
			local tip = lerpNumber(line.edge * 0.97, line.tip, shoot)
			local chase = math.clamp((k - 0.4) / 0.6, 0, 1) ^ 2
			local base = lerpNumber(line.outer, tip + line.thick, chase)
			local length = math.max(base - tip, 1)
			local mid = center + line.dir * ((base + tip) / 2)
			-- Apparition nerveuse : pleine dès la 1re image, léger scintillement, extinction sur le dernier tiers.
			local opacity = (if k < 0.65 then 1 else 1 - (k - 0.65) / 0.35) * (0.85 + math.random() * 0.15)
			local rotation = math.deg(math.atan2(-line.dir.Y, -line.dir.X)) -- base épaisse dehors, pointe vers le centre
			line.light.Position = UDim2.fromOffset(mid.X, mid.Y)
			line.light.Size = UDim2.fromOffset(length, line.thick)
			line.light.Rotation = rotation
			line.light.ImageTransparency = 1 - opacity
			line.dark.Position = line.light.Position
			line.dark.Size = UDim2.fromOffset(length + 6, line.thick + 4)
			line.dark.Rotation = rotation
			line.dark.ImageTransparency = 1 - opacity * 0.55
		end
		if not alive then
			connection:Disconnect()
			gui:Destroy()
		end
	end)
	Debris:AddItem(gui, 0.5) -- filet de sécurité
end

-- Effets du dash sur un personnage. `own` : son propre dash (zoom caméra en plus). `grounded` : au sol ou non, tel
-- que Controllers/Dash l'a décidé pour son propre dash ; pour les autres joueurs, on regarde sous leurs pieds.
function CharacterFx.dash(character: Model, own: boolean, grounded: boolean?)
	local part = root(character)
	if not part then
		return
	end
	if own then
		lastLocalDash = os.clock()
		Camera.kick(Config.Camera.DashKick)
		if Settings.get().CameraFx > 0 then -- effets de caméra coupés dans les Réglages : pas de flash ni de lignes
			impactFrame()
			screenSpeedLines()
		end
	end
	-- Poussière seulement au sol : en l'air, le pas d'air a ses propres effets (FigureFx).
	local onGround = grounded
	if onGround == nil then
		local humanoid = character:FindFirstChildOfClass("Humanoid")
		local reach = (if humanoid then humanoid.HipHeight else 2) + part.Size.Y / 2 + 0.5
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = { character }
		onGround = workspace:Raycast(part.Position, Vector3.new(0, -reach, 0), params) ~= nil
	end
	if onGround then
		-- Une image d'attente : le dash a alors donné sa vitesse, la poussière part dans le bon sens.
		task.defer(function()
			RunService.Heartbeat:Wait()
			if part.Parent then
				local feet = part.Position - Vector3.new(0, 2.6, 0)
				dashDust(feet, flatDirection(part))
				burst(feet + Vector3.new(0, 0.4, 0), { -- 3 étoiles fines qui claquent au départ
					texture = SPARK_LONG,
					count = 3,
					color = ColorSequence.new(Color3.new(1, 1, 1), SKY),
					size = NumberSequence.new(0.7, 0),
					life = NumberRange.new(0.08, 0.12),
					speed = NumberRange.new(8, 12),
					lightEmission = 1,
					drag = 6,
				})
			end
		end)
		FigureFx.groundDash(character, own) -- onde de choc et traînées bleues, comme le pas d'air
	end
	-- Arrivée : à la fin réelle du déplacement (Config.Dash.Duration), jamais avant.
	task.delay(Config.Dash.Duration, function()
		local humanoid = character:FindFirstChildOfClass("Humanoid")
		if not part.Parent or (humanoid and humanoid.Health <= 0) then
			return
		end
		if onGround then
			local params = RaycastParams.new()
			params.FilterType = Enum.RaycastFilterType.Exclude
			params.FilterDescendantsInstances = { character }
			local hit = workspace:Raycast(part.Position, Vector3.new(0, -8, 0), params)
			if hit then
				arrivalRing(hit.Position + Vector3.new(0, 0.05, 0))
				return
			end
		end
		arrivalSparks(part.Position)
	end)
	local owner = Players:GetPlayerFromCharacter(character)
	local ghostly = owner ~= nil and owner:GetAttribute("Ghost") == true
	-- Traînée blanche cachée sous une traînée achetée (#160), sauf en Fantôme : sa couleur bleue montre le bonus.
	local covered = owner ~= nil and not ghostly and Cosmetics.hasTrail(owner)
	local lit = trails(character)
	for _, trail in lit do
		trail.Color = if ghostly then ColorSequence.new(GHOST_COLOR) else RIBBON_COLOR
		trail.Enabled = not covered
	end
	-- Fantôme : corps translucide et bleuté le temps du dash (affichage local, chaque client le fait pour tous).
	local glow: Highlight? = nil
	local faded: { [BasePart]: number } = {} -- valeur d'avant : les scripts caméra la règlent pour son propre corps
	if ghostly then
		local h = Instance.new("Highlight")
		h.FillColor = GHOST_COLOR
		h.FillTransparency = 0.4
		h.OutlineTransparency = 1
		h.DepthMode = Enum.HighlightDepthMode.Occluded
		h.Parent = character
		glow = h
		for _, item in character:GetDescendants() do
			if item:IsA("BasePart") and item.Name ~= "HumanoidRootPart" then
				faded[item] = item.LocalTransparencyModifier
				item.LocalTransparencyModifier = math.max(item.LocalTransparencyModifier, GHOST_TRANSPARENCY)
			end
		end
	end
	task.delay(Config.Dash.Duration + 0.05, function()
		for _, trail in lit do
			trail.Enabled = false
		end
		if glow then
			glow:Destroy()
		end
		for item, before in faded do
			item.LocalTransparencyModifier = before
		end
	end)
end

local function chest(character: Model?): Vector3?
	if not character then
		return nil
	end
	local torso = character:FindFirstChild("UpperTorso") or character:FindFirstChild("Torso")
	if torso and torso:IsA("BasePart") then
		return torso.Position
	end
	local part = root(character)
	return part and part.Position
end

local rebornAt: { [Player]: number } = {}

local function onHit(target: Player)
	if os.clock() - (rebornAt[target] or 0) < 0.5 then
		return -- renaissance du Phénix : elle a son propre effet
	end
	local untilTime = target:GetAttribute("InvincibleUntil")
	local at = chest(target.Character)
	if typeof(untilTime) ~= "number" or untilTime <= workspace:GetServerTimeNow() or not at then
		return
	end
	sparks(at, 16, Color3.fromRGB(255, 210, 80))
	shockwave(at, Color3.new(1, 1, 1), 7, 0.25)
end

local function onEliminated(target: Player)
	local character = target.Character
	local at = chest(character)
	if not (character and at) then
		return
	end
	smoke(at, 24, 1.6)
	sparks(at, 24, Color3.fromRGB(255, 230, 90))
	shockwave(at, Color3.fromRGB(255, 70, 70), 12, 0.4)
	-- Disparition dans un nuage de fumée au départ vers la tribune.
	task.delay(math.max(Config.Round.EliminationDelay - 0.1, 0), function()
		local last = chest(character)
		if last and character.Parent then
			smoke(last, 18, 1.3)
		end
	end)
end

-- Phénix : renaissance en flammes dorées.
local function onPhoenix(target: Player)
	local at = chest(target.Character)
	if at then
		sparks(at, 30, Color3.fromRGB(255, 120, 30))
		shockwave(at, GOLD, 14, 0.5)
	end
end

-- Roi de l'arène : aura dorée tant que l'attribut ArenaKing est vrai (aussi après une réapparition).
local function updateAura(target: Player)
	local character = target.Character
	local torso = character and character:FindFirstChild("UpperTorso")
	if not (torso and torso:IsA("BasePart")) then
		return
	end
	local aura = torso:FindFirstChild("KingAura")
	local on = target:GetAttribute("ArenaKing") == true
	if on and not aura then
		local emitter = Instance.new("ParticleEmitter")
		emitter.Name = "KingAura"
		emitter.Texture = SPARK
		emitter.Color = ColorSequence.new(GOLD)
		emitter.LightEmission = 1
		emitter.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.8),
			NumberSequenceKeypoint.new(1, 0),
		})
		emitter.Lifetime = NumberRange.new(0.6, 1)
		emitter.Rate = 12 -- mobile : reste léger
		emitter.Speed = NumberRange.new(1, 3)
		emitter.SpreadAngle = Vector2.new(180, 180)
		emitter.Parent = torso
	elseif not on and aura then
		aura:Destroy()
	end
end

local function announceLegendary(target: Player, attribute: string, id: string)
	if target:GetAttribute(attribute) == true then
		local bonus = BonusData.byId[id]
		Announcer.show(string.format(Texts.LegendaryTaken, target.DisplayName, bonus and bonus.name or id))
	end
end

local function watch(target: Player): { RBXScriptConnection }
	local wasAlive = target:GetAttribute("Alive") == true
	task.spawn(updateAura, target) -- arrivé en cours de manche : le roi a déjà son aura
	return {
		target:GetAttributeChangedSignal("Phoenix"):Connect(function()
			if target:GetAttribute("Phoenix") == true then
				announceLegendary(target, "Phoenix", "Phoenix")
			elseif
				-- sinon : Phénix remplacé par une autre carte joker
				(target:GetAttribute("Joker") == "Phoenix" or target:GetAttribute("Joker2") == "Phoenix")
				and target:GetAttribute("Lives") == 1
				and target:GetAttribute("Alive") == true
			then
				rebornAt[target] = os.clock()
				onPhoenix(target) -- Phénix consommé en pleine manche : il vient de renaître
			end
		end),
		target:GetAttributeChangedSignal("ArenaKing"):Connect(function()
			announceLegendary(target, "ArenaKing", "ArenaKing")
			updateAura(target)
		end),
		target:GetAttributeChangedSignal("EternalShield"):Connect(function()
			announceLegendary(target, "EternalShield", "EternalShield")
		end),
		target:GetAttributeChangedSignal("AuraStorm"):Connect(function()
			announceLegendary(target, "AuraStorm", "AuraStorm")
		end),
		target.CharacterAdded:Connect(function(character)
			character:WaitForChild("UpperTorso", 10)
			updateAura(target)
		end),
		target:GetAttributeChangedSignal("DashingUntil"):Connect(function()
			local untilTime = target:GetAttribute("DashingUntil")
			if typeof(untilTime) ~= "number" or untilTime <= workspace:GetServerTimeNow() then
				return
			end
			-- Son propre dash a déjà ses effets (lancés à l'appui) : pas de doublon à la réponse du serveur.
			if target == player and os.clock() - lastLocalDash < 1 then
				return
			end
			local character = target.Character
			if character then
				CharacterFx.dash(character, false)
			end
		end),
		target:GetAttributeChangedSignal("InvincibleUntil"):Connect(function()
			onHit(target)
		end),
		target:GetAttributeChangedSignal("Alive"):Connect(function()
			local alive = target:GetAttribute("Alive") == true
			local phase = ReplicatedStorage:GetAttribute("Phase")
			-- Fin de manche : Round remet Alive à false alors que la phase est encore End, pas d'effet.
			if wasAlive and not alive and phase ~= "End" and phase ~= "Lobby" then
				onEliminated(target)
			end
			wasAlive = alive
		end),
	}
end

local connections: { [Player]: { RBXScriptConnection } } = {}

function CharacterFx.start()
	local function add(target: Player)
		connections[target] = watch(target)
	end
	Players.PlayerAdded:Connect(add)
	Players.PlayerRemoving:Connect(function(target)
		local list = connections[target]
		if list then
			for _, connection in list do
				connection:Disconnect()
			end
		end
		connections[target] = nil
		rebornAt[target] = nil
	end)
	for _, target in Players:GetPlayers() do
		add(target)
	end
end

CharacterFx.sparks = sparks -- réutilisés par Controllers/BonusFx
CharacterFx.shockwave = shockwave
CharacterFx.ring = ring -- aussi par Controllers/ComboFx

return CharacterFx
