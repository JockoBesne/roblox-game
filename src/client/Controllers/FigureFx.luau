--!strict
-- Effets visuels des 3 figures de style (#91), vus par tous. Affichage seulement, aucun remote.
-- Chaque client regarde les animations jouées par tous les personnages (Roblox les montre déjà à tout le monde) et
-- pose les effets sur les repères des animations : Saut, Impact, Releve, Poussee, FinDash.
-- Effets faits par script et validés par Gwendal dans sa copie d'essai (animations.rbxl) :
-- - JumpOverCourt (avant) : images rémanentes serrées et lignes de vitesse en l'air, poussière et graviers.
-- - RoueSautee (côté) : ruban aux pieds qui dessine l'arc, images rémanentes en l'air, « pouf » sous chaque pied.
-- - PasDAir (dash en l'air) : onde de choc en anneaux de Beams au point de départ, traînées de vitesse pendant le dash.
-- Styles de la boutique (#160) : couleur et effets du modèle ReplicatedStorage.Assets.Cosmetics.Figures.<Id>, écrit par
-- art/figures/effets.py (le contrat est en tête de ce fichier). Sans modèle, les effets de base.
-- Téléphone : les images rémanentes (copies du corps, l'effet le plus lourd) pour son propre personnage, et pour au plus
-- MAX_OTHER_GHOSTS autres joueurs proches. Tout le reste est éphémère (Debris), sans collision ni requête.

local ContentProvider = game:GetService("ContentProvider")
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Animations = require(script.Parent.Animations)
local Config = require(ReplicatedStorage.Shared.Config)
local Equipped = require(ReplicatedStorage.Shared.Util.Equipped)

-- Réglages visuels.
local COLOR = Color3.fromRGB(220, 235, 255) -- blanc bleuté : rubans, anneaux, lignes
local GHOST_COLOR = Color3.fromRGB(215, 225, 240)
local PEBBLE_COLOR = Color3.fromRGB(150, 135, 115)
local GHOST_RANGE = 60 -- studs : au-delà, pas d'images rémanentes sur les autres joueurs
local MAX_OTHER_GHOSTS = 2 -- autres joueurs avec images rémanentes en même temps
local OTHER_GHOST_STEP = 1 / 8 -- secondes entre deux images rémanentes d'un autre joueur
local STYLE_FADE = 1.5 -- secondes gardées après la figure pour les effets d'un style (le plus long dure 1,25 s)
local OWN_HERO_OPACITY = 0.3 -- opacité du grand final sur son propre écran : on doit voir les balles à travers
local SHADOW_FADE = TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
local GHOST_HOLD = 0.06 -- secondes où la silhouette reste figée avant de s'effacer
local GHOST_FADE = TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.In)

type Figure = Animations.Figure

local FigureFx = {}

local player = Players.LocalPlayer
local folder: Folder? = nil
type Look = { figure: Figure, style: string? }
local lookById: { [string]: Look } = {} -- par numéro d'animation, et par nom pour celles pas encore publiées (Studio)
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
local function ghostSnapshot(character: Model, root: BasePart, transparency: number, color: Color3)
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
				copy.Color = color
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
-- 1. Onde de choc au point de départ : 3 anneaux en Beams (liseré foncé, bleu ciel, blanc) perpendiculaires au dash.
--    L'anneau blanc part petit et épais (le claquement), puis tout s'élargit et s'efface. L'onde reste sur place pendant
--    que le joueur file : on voit qu'il l'a traversée.
-- 2. Traînées de vitesse autour du corps pendant le dash : traits blancs lumineux + un sur trois bleu ciel.
-- 3. Rien ne reste : tout est détruit au bout de SHOCK_LIFE / Config.Dash.Duration.
local AIR_DARK = Color3.fromRGB(45, 95, 190)
local AIR_MID = Color3.fromRGB(140, 200, 255)
local AIR_LIGHT = Color3.fromRGB(230, 246, 255)
local SHOCK_POP = 0.04 -- secondes du claquement (anneau blanc petit et épais)
local SHOCK_LIFE = 0.22 -- durée de l'onde de choc
local STREAK_RATE = 120 -- traînées par seconde pendant son propre dash (moitié pour les autres joueurs)
local STREAK_RADIUS = { 1.6, 2.6 } -- studs : cercle autour du corps d'où partent les traînées
local OVER = math.rad(1.5) -- chevauchement des quarts d'anneau : pas de jour entre eux
local K = 4 / 3 * math.tan((math.pi / 2 + 2 * OVER) / 4) -- courbure d'un quart d'anneau en Beam (Bézier)

type Ring = { atts: { { Attachment } }, beams: { Beam } }

local function outQuad(t: number): number
	t = math.clamp(t, 0, 1)
	return 1 - (1 - t) * (1 - t)
end

local function newRing(anchor: Part, color: Color3, emission: number, z: number): Ring
	local r: Ring = { atts = {}, beams = {} }
	for i = 1, 4 do
		local a0 = Instance.new("Attachment")
		a0.Parent = anchor
		local a1 = Instance.new("Attachment")
		a1.Parent = anchor
		local beam = Instance.new("Beam")
		beam.Attachment0 = a0
		beam.Attachment1 = a1
		beam.Color = ColorSequence.new(color)
		beam.LightEmission = emission
		beam.LightInfluence = 0
		beam.FaceCamera = true
		beam.Segments = 12
		beam.ZOffset = z
		beam.Parent = anchor
		r.atts[i] = { a0, a1 }
		r.beams[i] = beam
	end
	return r
end

-- Point de l'anneau à l'angle `angle` (plan XZ de l'ancre), orienté le long du cercle.
local function place(attachment: Attachment, angle: number, radius: number)
	attachment.CFrame = CFrame.fromMatrix(
		Vector3.new(math.cos(angle) * radius, 0, math.sin(angle) * radius),
		Vector3.new(-math.sin(angle), 0, math.cos(angle)),
		Vector3.yAxis
	)
end

local function setRing(r: Ring, radius: number, width: number, transparency: number)
	local hidden = transparency >= 1
	for i, pair in r.atts do
		local angle = (i - 1) * math.pi / 2
		place(pair[1], angle - OVER, radius)
		place(pair[2], angle + math.pi / 2 + OVER, radius)
	end
	local alpha = NumberSequence.new(math.clamp(transparency, 0, 1))
	for _, beam in r.beams do
		beam.Enabled = not hidden
		beam.CurveSize0 = K * radius
		beam.CurveSize1 = K * radius
		beam.Width0 = width
		beam.Width1 = width
		beam.Transparency = alpha
	end
end

-- Onde de choc au point de départ du dash, perpendiculaire à `dir`.
local function airShock(center: Vector3, dir: Vector3)
	local right = dir:Cross(Vector3.yAxis)
	right = right.Unit -- `dir` est horizontal (airDash) : jamais parallèle à la verticale
	local anchor = fxPart(COLOR, 1)
	anchor.Name = "PasDAirOnde"
	anchor.Size = Vector3.one * 0.2
	anchor.CFrame = CFrame.fromMatrix(center, right, dir) -- l'axe Y de l'ancre suit le dash : anneaux dans le plan XZ
	local dark = newRing(anchor, AIR_DARK, 0, 0)
	local mid = newRing(anchor, AIR_MID, 0.5, 1)
	local light = newRing(anchor, AIR_LIGHT, 0.9, 2)
	local function render(t: number)
		-- Largeur toujours bien plus petite que le rayon : sinon les quarts d'anneau se chevauchent en croix blanche.
		if t < SHOCK_POP then
			local k = t / SHOCK_POP
			setRing(dark, lerp(1.4, 1.9, k), 0.4, 0.3)
			setRing(mid, lerp(1.2, 1.7, k), 0.3, 0.15)
			setRing(light, lerp(1, 1.4, k), 0.6, 0) -- claquement : anneau blanc serré et épais
		else
			local k = outQuad((t - SHOCK_POP) / (SHOCK_LIFE - SHOCK_POP))
			-- Le liseré foncé s'efface en dernier : c'est lui qui rend l'onde lisible sur le ciel clair.
			setRing(dark, lerp(1.9, 5.5, k), lerp(0.4, 0.1, k), lerp(0.2, 1, k ^ 1.8))
			setRing(mid, lerp(1.7, 5, k), lerp(0.3, 0.08, k), lerp(0.15, 1, k ^ 1.3))
			setRing(light, lerp(1.4, 3.6, k), lerp(0.6, 0.06, k), lerp(0, 1, k * 1.6))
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

-- Émetteur de traînées de vitesse : trait fin qui part vers l'arrière (face Back de l'attache), lancé à la main.
local function streakEmitter(color: Color3, emission: number, brightness: number): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	e.Color = ColorSequence.new(color)
	e.LightEmission = emission
	e.LightInfluence = 0
	e.Brightness = brightness
	e.Size = NumberSequence.new(0.6, 0.2)
	e.Squash = NumberSequence.new(3.5)
	e.Transparency = NumberSequence.new(0, 1)
	e.Lifetime = NumberRange.new(0.15, 0.22)
	e.Speed = NumberRange.new(20, 30)
	e.Drag = 4
	e.Orientation = Enum.ParticleOrientation.VelocityParallel
	e.Rotation = NumberRange.new(-90) -- sans ça, l'image se couche en travers du mouvement
	e.EmissionDirection = Enum.NormalId.Back
	e.Rate = 0
	e.Enabled = false
	return e
end

-- Traînées de vitesse pendant le dash : elles partent d'un cercle AUTOUR du corps, pas du corps. Vues de derrière
-- (caméra du joueur), des traits qui filent vers la caméra se réduisent à des points ; écartés du corps, la
-- perspective les ouvre en rayons, comme un tunnel de vitesse. `own` : son propre dash (deux fois plus de traits).
local function airStreaks(torso: BasePart, root: BasePart, humanoid: Humanoid, dir: Vector3, own: boolean)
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
		if os.clock() - start >= Config.Dash.Duration or not torso.Parent or humanoid.Health <= 0 then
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
			local radius = lerp(STREAK_RADIUS[1], STREAK_RADIUS[2], math.random())
			at.CFrame = CFrame.new(math.cos(angle) * radius, math.sin(angle) * radius, -math.random())
			if count % 3 == 0 then
				blue:Emit(1)
			else
				bright:Emit(1)
			end
		end
	end)
end

-- Pas d'air : on attend une image que le dash ait donné sa vitesse, pour viser dans le vrai sens du dash.
local function airDash(torso: BasePart, root: BasePart, humanoid: Humanoid, own: boolean)
	task.defer(function()
		RunService.Heartbeat:Wait()
		if not torso.Parent then
			return
		end
		local v = root.AssemblyLinearVelocity
		local flat = Vector3.new(v.X, 0, v.Z)
		local look = root.CFrame.LookVector
		local flatLook = Vector3.new(look.X, 0, look.Z)
		-- Toujours à l'horizontale, même si le corps penche : sinon les anneaux penchent aussi.
		local dir = if flat.Magnitude > 10
			then flat.Unit
			elseif flatLook.Magnitude > 0.1 then flatLook.Unit
			else Vector3.zAxis
		airShock(torso.Position, dir)
		airStreaks(torso, root, humanoid, dir, own)
	end)
end

-- Ruban blanc bleuté le long du bas de chaque jambe : il dessine l'arc de la roue.
local function legRibbons(character: Model, lifetime: number, color: Color3): { Trail }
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
			trail.Color = ColorSequence.new(color)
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
	params.CollisionGroup = Config.PlayersGroup
	params.FilterDescendantsInstances = { character, fxFolder() }
	local hit = workspace:Raycast(root.Position, Vector3.new(0, -60, 0), params)
	if hit then
		return hit.Position.Y
	end
	return root.Position.Y - (humanoid.HipHeight + root.Size.Y / 2)
end

local function styleModel(style: string?): Instance?
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local cosmetics = assets and assets:FindFirstChild("Cosmetics")
	local styles = cosmetics and cosmetics:FindFirstChild("Figures")
	return if styles and style then styles:FindFirstChild(style) else nil
end

-- Effets d'un style, posés sur le personnage le temps d'une figure.
type Dressing = {
	burst: (moment: string, wait: number?) -> (),
	air: (on: boolean) -> (),
	finish: () -> (),
	hasTrail: boolean,
}

-- Son propre grand final : ses grandes images (immobiles, face à la caméra) passent devant les balles qui arrivent de
-- face. On les rend transparentes ; les autres joueurs les voient en entier.
local function fadeHero(point: Attachment)
	for _, emitter in point:GetChildren() do
		if
			emitter:IsA("ParticleEmitter")
			and emitter.Orientation == Enum.ParticleOrientation.FacingCamera
			and emitter.Speed.Max < 0.1
		then
			local keys = {}
			for _, key in emitter.Transparency.Keypoints do
				table.insert(keys, NumberSequenceKeypoint.new(key.Time, 1 - (1 - key.Value) * OWN_HERO_OPACITY))
			end
			emitter.Transparency = NumberSequence.new(keys)
		end
	end
end

local function dress(
	character: Model,
	root: BasePart,
	humanoid: Humanoid,
	model: Instance,
	figure: Figure,
	own: boolean
): Dressing
	local copy = model:Clone()
	-- Départ et réception : posés au sol, sur une ancre qui ne suit pas le joueur.
	local anchor = fxPart(COLOR, 1)
	anchor.Name = "FigureFxStyle"
	anchor.Size = Vector3.one * 0.2
	local points: { Attachment } = {}
	local ribbons: { any } = {} -- Trail ou Beam
	local shadow: Highlight? = nil -- silhouette du corps en vol
	local hasTrail = false
	for _, child in copy:GetChildren() do
		local only = child:GetAttribute("Figure")
		if only and only ~= figure then
			child:Destroy()
		elseif child:IsA("Highlight") then
			child.Adornee = character
			shadow = child
		elseif child:IsA("Attachment") then
			local part = child:GetAttribute("Part")
			local onBody = if typeof(part) == "string" then bodyPart(character, part) else nil
			local grounded = child.Name == "Start" or child.Name == "Arrival" or child.Name == "Hero"
			child.Parent = onBody or if grounded and not child:GetAttribute("Follow") then anchor else root
			table.insert(points, child)
			if own and child.Name == "Hero" then
				fadeHero(child)
			end
		elseif child:IsA("Trail") or child:IsA("Beam") then
			hasTrail = hasTrail or child:IsA("Trail")
			table.insert(ribbons, child)
		end
	end
	copy.Parent = fxFolder()

	local function each(moment: string, callback: (ParticleEmitter) -> ())
		for _, point in points do
			if point.Name == moment then
				for _, emitter in point:GetChildren() do
					if emitter:IsA("ParticleEmitter") then
						callback(emitter)
					end
				end
			end
		end
	end

	return {
		hasTrail = hasTrail,
		burst = function(moment, wait)
			if moment ~= "Dodge" then
				local look = root.CFrame.LookVector
				local ground =
					Vector3.new(root.Position.X, groundHeight(character, root, humanoid) + 3, root.Position.Z)
				anchor.CFrame = CFrame.lookAt(ground, ground + Vector3.new(look.X, 0, look.Z))
			end
			each(moment, function(emitter)
				local count = (emitter:GetAttribute("EmitCount") :: any) or 0
				local delay = ((emitter:GetAttribute("EmitDelay") :: any) or 0) + (wait or 0)
				if delay > 0 then
					task.delay(delay, emitter.Emit, emitter, count)
				else
					emitter:Emit(count)
				end
			end)
		end,
		air = function(on)
			for _, ribbon in ribbons do
				ribbon.Enabled = on
			end
			local body = shadow
			if body and on then
				body.Enabled = true
			elseif body then
				-- Un seul fondu (`finish` rappelle air), puis on la retire : invisible, elle cacherait les autres contours du
				-- personnage (touché, carte joker, figure suivante).
				shadow = nil
				TweenService:Create(body, SHADOW_FADE, { FillTransparency = 1, OutlineTransparency = 1 }):Play()
				Debris:AddItem(body, SHADOW_FADE.Time)
			end
			each("Along", function(emitter)
				emitter.Enabled = on
			end)
		end,
		finish = function() -- on laisse les dernières particules finir leur vie
			Debris:AddItem(copy, STYLE_FADE)
			Debris:AddItem(anchor, STYLE_FADE)
			for _, point in points do
				Debris:AddItem(point, STYLE_FADE)
			end
		end,
	}
end

local function play(character: Model, figure: Figure, track: AnimationTrack, style: string?)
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
	local footHigh, footLow = 2.5, 0.45 -- « pouf » : pied passé au-dessus de footHigh puis revenu sous footLow
	if figure == "PasDAir" then
		footHigh, footLow = 2, 0.5
	end
	local footPoufs = figure ~= "JumpOverCourt"

	local model = styleModel(style)
	local dressing = if model then dress(character, root, humanoid, model, figure, own) else nil
	local color: Color3 = (model and model:GetAttribute("Color") :: any) or COLOR
	local ghostColor: Color3 = (model and model:GetAttribute("GhostColor") :: any) or GHOST_COLOR
	local ghostStep = if not own then OTHER_GHOST_STEP elseif figure == "JumpOverCourt" then 1 / 16 else 1 / 10
	local ghostTransparency = if figure == "JumpOverCourt" then 0.35 else 0.45
	if model then -- figure de la boutique : c'est le geste qu'on doit voir, les images rémanentes passent devant la caméra
		ghostStep, ghostTransparency = OTHER_GHOST_STEP, 0.72
	end

	local inAir = false
	local ribbons: { Trail } = if figure == "RoueSautee" and not (dressing and dressing.hasTrail)
		then legRibbons(character, 0.3, color)
		else {}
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
		emitter.Color = ColorSequence.new(if model then color else Color3.new(1, 1, 1))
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

	if dressing then
		-- Attributs du joueur (ou du mannequin, dans une démo) : combo et esquives en figure, écrits par le serveur.
		local owner: Instance = Players:GetPlayerFromCharacter(character) or character
		local function tens(): number
			local combo = owner:GetAttribute("Combo")
			return if typeof(combo) == "number" then combo // 10 else 0
		end
		-- `jumped` et non `inAir` : avec le délai du réseau, une esquive de fin de saut arrive juste après la réception.
		local before, jumped, down = math.huge, false, false
		local function hero() -- une dizaine de combo passée pendant la figure
			if down and tens() > before then
				before = math.huge
				dressing.burst("Hero")
			end
		end
		on("Saut", function()
			before, jumped = tens(), true
			dressing.burst("Start")
			dressing.air(true)
		end)
		on("Impact", function()
			dressing.air(false)
			-- SnapDelay : après la roue, ce style ne réagit qu'à son claquement de doigts.
			dressing.burst("Arrival", if figure == "RoueSautee" then (model :: any):GetAttribute("SnapDelay") else nil)
			down = true
			hero()
		end)
		table.insert(connections, owner:GetAttributeChangedSignal("Combo"):Connect(hero))
		table.insert(
			connections,
			owner:GetAttributeChangedSignal("LastTrickAt"):Connect(function()
				if jumped then
					dressing.burst("Dodge")
				end
			end)
		)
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
		if dressing then
			dressing.air(false)
			dressing.finish()
		end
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
					ghostSnapshot(character, root, ghostTransparency, ghostColor)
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
		local look: Look? = lookById[assetNumber(animation.AnimationId)] or lookById[animation.Name]
		if look then
			play(character, look.figure, track, look.style)
		end
	end)
end

-- Aussi pour les mannequins de la boutique (#161) : attributs Combo et LastTrickAt posés sur le modèle.
FigureFx.watch = watchCharacter

local watched: { [Player]: { RBXScriptConnection } } = {}

-- Une particule vit moins d'une seconde : sans ça, la première figure finit avant l'arrivée de ses images.
local function preload(target: Player)
	local model = styleModel(Equipped.decode(target:GetAttribute("Equipped")).Figures)
	if model then
		ContentProvider:PreloadAsync({ model })
	end
end

local function watchPlayer(target: Player)
	task.spawn(preload, target)
	if target.Character then
		task.spawn(watchCharacter, target.Character)
	end
	watched[target] = {
		target.CharacterAdded:Connect(watchCharacter),
		target:GetAttributeChangedSignal("Equipped"):Connect(function()
			preload(target)
		end),
	}
end

function FigureFx.start()
	local figures: { Figure } = { "JumpOverCourt" :: Figure, "RoueSautee" :: Figure, "PasDAir" :: Figure }
	for _, figure: Figure in figures do
		local entry = Config.Animations[figure]
		if entry and entry.Id ~= "" then
			lookById[assetNumber(entry.Id)] = { figure = figure }
		end
	end
	for style, ids in Config.FigureStyles do
		for figure, id in ids do
			local look: Look = { figure = figure :: Figure, style = style }
			lookById[`{style}_{figure}`] = look
			if id ~= "" then
				lookById[assetNumber(id)] = look
			end
		end
	end
	for _, target in Players:GetPlayers() do
		watchPlayer(target)
	end
	Players.PlayerAdded:Connect(watchPlayer)
	Players.PlayerRemoving:Connect(function(target)
		local connections = watched[target]
		if connections then
			for _, connection in connections do
				connection:Disconnect()
			end
			watched[target] = nil
		end
	end)
end

return FigureFx
