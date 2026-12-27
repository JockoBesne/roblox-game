--!strict
-- Effet de la carte Ressort (#92, cahier des charges de Gwendal) : le sol devient du caoutchouc sous les pieds.
-- Au décollage, il se creuse, puis se soulève en vague circulaire qui rebondit deux ou trois fois avant de redevenir plat.
-- Vu par tous, au saut depuis le sol, seulement pour les joueurs qui ont la carte (JumpBonus > 0). Affichage seulement,
-- aucun remote : chaque client regarde les animations jouées par tous les personnages (Roblox les montre déjà à tout le
-- monde) ; le saut (Animations.Jump, ou AirFlip pour le saut pendant un dash) déclenche l'effet. Son : pour soi seulement.
--
-- Le vrai sol de l'arène ne peut pas se déformer : on pose dessus une « peau » de la même matière et de la même couleur
-- (anneaux de cylindres à moitié enfoncés), qu'on soulève. Un creux ne peut pas descendre sous le sol : il se lit par
-- le bord qui se relève tout autour et une ombre au centre, comme dans un dessin animé. Contour foncé (Highlight)
-- pour le style cartoon.
-- Déroulé (0,6 s, tout disparaît ensuite) :
--   0,00-0,08 le sol se creuse sous le pied (ombre au centre, petit bourrelet autour) ;
--   0,08 libération : la grande vague part, le centre rebondit en bosse, trait d'onde orange (couleur de la carte),
--        des mottes du sol sautent ; la caméra de celui qui saute tremble un instant ;
--   0,17 et 0,27 deux ondulations plus petites suivent ; chaque vague monte, redescend et rebondit en s'amortissant,
--        avec une ombre à son pied côté intérieur (le relief se lit de loin).
-- 1, 2 ou 3 cartes : même effet, plus grand (SCALE) et plus haut, plus de mottes.
-- Téléphone : 3 anneaux de 20 morceaux, une bosse et 6 à 10 mottes, détruits aussitôt.
-- Double saut (Controllers/AirStepFx, SpringFx.playAir) : les mêmes vagues dans l'air sous les pieds, en caoutchouc
-- orange de la carte ; ni mottes, ni ombres, ni bosse (rien à arracher, pas de sol, le perso est au centre).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local Sounds = require(script.Parent.Sounds)

local SpringFx = { Place = "Match" } -- partie seulement (Shared/Bootstrap)

-- Couleurs de la carte (cahier des charges).
local MAIN = Color3.fromHex("#FF8C24")
local OUTLINE = Color3.fromHex("#542B16")
-- Double saut : couleurs de l'air (celles de la plateforme d'air, Controllers/AirStepFx) et verre translucide,
-- pour que l'air semble se distordre (Glass déforme ce qu'on voit à travers, sur les réglages graphiques élevés).
local AIR_TINT = Color3.fromRGB(235, 245, 255) -- presque incolore : on voit la déformation, pas une couleur
local AIR_GLASS = 0.9 -- transparence des vagues d'air au plus haut ; elles s'effacent en retombant

-- Réglages.
local DURATION = 0.6
local RELEASE = 0.08 -- fin du creusement, départ de la vague
local SCALE = { 1, 1.25, 1.55 } -- taille selon le nombre de cartes
local CLUMPS = { 6, 8, 10 } -- mottes de sol projetées, selon le nombre de cartes
local GRAVITY = 70 -- studs/s², chute des mottes (plus que le jeu : elles retombent avant la fin de l'effet)
local SEGMENTS = 20 -- morceaux par anneau
local MAX_ABOVE = 4 -- studs : pieds plus haut que ça au déclenchement = pas un saut depuis le sol
-- Secousse de caméra, pour celui qui saute seulement : amplitude (studs) et durée (s).
local SHAKE = 0.12
local SHAKE_TIME = 0.14

-- Les vagues : départ (s), rayon de départ et d'arrivée, hauteur max (studs, × taille), durée de l'élargissement.
type WaveSpec = { start: number, from: number, to: number, height: number, spread: number }
local WAVES: { WaveSpec } = {
	{ start = RELEASE, from = 1.2, to = 4.6, height = 1.5, spread = 0.36 },
	{ start = 0.17, from = 0.9, to = 3.4, height = 0.8, spread = 0.3 },
	{ start = 0.27, from = 0.7, to = 2.4, height = 0.4, spread = 0.26 },
}

export type Look = { material: Enum.Material, variant: string, color: Color3 }
type Wave = { spec: WaveSpec, parts: { Part }, shadow: CylinderHandleAdornment }
-- Motte : départ (repère du sol), vitesse (repère du sol), rotation par seconde, taille.
type Clump = { part: Part, from: Vector3, velocity: Vector3, spin: Vector3, size: number }
export type Effect = {
	model: Model,
	holder: Part,
	scale: number,
	look: Look,
	waves: { Wave },
	dome: Part,
	dip: CylinderHandleAdornment,
	lineDark: CylinderHandleAdornment,
	line: CylinderHandleAdornment,
	clumps: { Clump },
	air: boolean, -- version du double saut, dans l'air
}

local function clamp01(x: number): number
	return math.clamp(x, 0, 1)
end

local function outQuad(x: number): number
	return 1 - (1 - x) * (1 - x)
end

-- 0 avant `from`, 1 après `to`, linéaire entre les deux.
local function span(t: number, from: number, to: number): number
	return clamp01((t - from) / (to - from))
end

-- Hauteur d'une vague de caoutchouc `age` secondes après son départ : monte vite, redescend sous le sol (rien à voir),
-- remonte moins haut, et ainsi de suite en s'amortissant.
local function bounce(age: number): number
	if age <= 0 then
		return 0
	end
	return math.max(math.exp(-4.5 * age) * math.sin(age * 20), 0) / 0.72 -- pic ramené à 1
end

local function skinPart(look: Look, shape: Enum.PartType): Part
	local part = Instance.new("Part")
	part.Shape = shape
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.CastShadow = false
	part.Material = look.material
	part.MaterialVariant = look.variant
	-- Un peu plus clair que le sol : le dessus de la bosse attrape la lumière, on la lit comme du relief.
	part.Color = look.color:Lerp(Color3.new(1, 1, 1), 0.15)
	part.Transparency = 1
	part.Size = Vector3.one * 0.1
	return part
end

local function ring(holder: Part, color: Color3): CylinderHandleAdornment
	local new = Instance.new("CylinderHandleAdornment")
	new.Adornee = holder
	new.Color3 = color
	new.AlwaysOnTop = false
	new.Angle = 360
	new.Transparency = 1
	new.Parent = holder
	return new
end

function SpringFx.build(ground: CFrame, cards: number, look: Look, seed: number?, air: boolean?): Effect
	local scale = SCALE[math.clamp(cards, 1, #SCALE)]
	local model = Instance.new("Model")
	model.Name = "RessortFx"
	local holder = Instance.new("Part")
	holder.Name = "Centre"
	holder.Anchored = true
	holder.CanCollide = false
	holder.CanTouch = false
	holder.CanQuery = false
	holder.Transparency = 1
	holder.Size = Vector3.one * 0.2
	holder.CFrame = ground
	holder.Parent = model

	local shade = look.color:Lerp(Color3.new(0, 0, 0), 0.55)
	local effect: Effect = {
		model = model,
		holder = holder,
		scale = scale,
		look = look,
		waves = {},
		dome = skinPart(look, Enum.PartType.Ball),
		dip = ring(holder, shade),
		lineDark = ring(holder, OUTLINE),
		line = ring(holder, MAIN),
		clumps = {},
		air = air == true,
	}
	effect.dome.Parent = model
	for _, spec in WAVES do
		local wave: Wave = { spec = spec, parts = {}, shadow = ring(holder, shade) }
		for _ = 1, SEGMENTS do
			local part = skinPart(look, Enum.PartType.Cylinder)
			part.Parent = model
			table.insert(wave.parts, part)
		end
		table.insert(effect.waves, wave)
	end

	-- Mottes du sol arrachées à la libération : vers l'extérieur et vers le haut, en tournant.
	local random = Random.new(seed or os.clock() * 1000)
	local count = if air then 0 else CLUMPS[math.clamp(cards, 1, #CLUMPS)]
	for i = 1, count do
		local angle = (i + random:NextNumber(-0.35, 0.35)) / count * 2 * math.pi
		local out = Vector3.new(math.cos(angle), 0, math.sin(angle))
		local part = skinPart(look, Enum.PartType.Block)
		part.Color = look.color -- vraie couleur du sol : ce sont des morceaux arrachés
		part.Parent = model
		table.insert(effect.clumps, {
			part = part,
			from = out * 1.1 * scale,
			velocity = out * random:NextNumber(9, 14) * scale + Vector3.new(0, random:NextNumber(14, 20), 0),
			spin = Vector3.new(random:NextNumber(-12, 12), random:NextNumber(-12, 12), random:NextNumber(-12, 12)),
			size = random:NextNumber(0.45, 0.75) * scale,
		})
	end

	-- Contour foncé de tout ce qui dépasse du sol : le trait du dessin animé. Pas en l'air : on ne doit voir que la
	-- déformation du décor, aucun trait.
	if not air then
		local outline = Instance.new("Highlight")
		outline.FillTransparency = 1
		outline.OutlineColor = OUTLINE
		outline.OutlineTransparency = 0
		outline.DepthMode = Enum.HighlightDepthMode.Occluded
		outline.Adornee = model
		outline.Parent = model
	end

	model.Parent = workspace
	return effect
end

local hidden = CFrame.new(0, -500, 0)

-- Place tout l'effet au moment `t` (secondes depuis le saut). Rien ne dépend du temps réel : on peut le figer pour le regarder.
function SpringFx.pose(e: Effect, t: number)
	local s = e.scale
	local ground = e.holder.CFrame
	local flat = CFrame.Angles(math.rad(90), 0, 0)
	local parts: { BasePart } = {}
	local frames: { CFrame } = {}

	-- 1. Creux : ombre au centre pendant l'appui, qui s'efface après la libération.
	local press = outQuad(span(t, 0, RELEASE))
	local after = span(t, RELEASE, RELEASE + 0.12)
	e.dip.CFrame = CFrame.new(0, 0.02, 0) * flat
	e.dip.Radius = (0.6 + 0.7 * press) * s
	e.dip.InnerRadius = 0
	e.dip.Height = 0.02
	e.dip.Transparency = if t < RELEASE + 0.12 and not e.air then 0.35 + 0.65 * after else 1

	-- 2. Vagues : anneaux de cylindres à moitié enfoncés ; hauteur visible = rayon du cylindre.
	for i, wave in e.waves do
		local spec = wave.spec
		local radius = (spec.from + (spec.to - spec.from) * outQuad(span(t, spec.start, spec.start + spec.spread))) * s
		local height = spec.height * s * bounce(t - spec.start)
		if i == 1 and t < RELEASE then
			-- Pendant l'appui, le bord se relève déjà un peu autour du creux (anticipation).
			radius = spec.from * s
			height = 0.35 * s * press
		end
		if e.air then
			height *= 0.5 -- en l'air on voit le tube entier (dessus et dessous) : moitié moins épais, même volume qu'au sol
		end
		-- Ombre au pied de la vague, côté intérieur : le creux qui la suit, pour qu'on lise le relief de loin.
		local shadow = wave.shadow
		shadow.CFrame = CFrame.new(0, 0.03, 0) * flat
		shadow.Radius = math.max(radius - 0.5 * height, 0.05)
		shadow.InnerRadius = math.max(radius - 1.9 * height, 0)
		shadow.Height = 0.02
		shadow.Transparency = if height < 0.05 or e.air then 1 else 1 - 0.7 * math.min(height / (spec.height * s), 1)
		local thick = 2 * height
		-- Chevauchement : bouche les encoches au sol ; en verre translucide, il ferait des rayures sombres, d'où moins.
		local length = 2 * math.pi * radius / SEGMENTS + thick * (if e.air then 0.25 else 0.9)
		for k, part in wave.parts do
			if height < 0.025 then
				part.Transparency = 1
				table.insert(parts, part)
				table.insert(frames, hidden)
			else
				local angle = (k - 0.5) / SEGMENTS * 2 * math.pi
				local at = Vector3.new(math.cos(angle) * radius, 0, math.sin(angle) * radius)
				local tangent = Vector3.new(-math.sin(angle), 0, math.cos(angle))
				part.Size = Vector3.new(length, thick, thick)
				part.Transparency = if e.air
					then AIR_GLASS + (1 - AIR_GLASS) * 0.6 * (1 - math.min(height / (0.5 * spec.height * s), 1))
					else 0
				table.insert(parts, part)
				table.insert(frames, ground * CFrame.fromMatrix(at, tangent, Vector3.yAxis))
			end
		end
	end

	-- 3. Le centre rebondit : une bosse qui sort juste après la libération et se rentre.
	local domeHeight = 0.8 * s * bounce(t - RELEASE - 0.02)
	if domeHeight < 0.025 or e.air then
		e.dome.Transparency = 1
		table.insert(parts, e.dome)
		table.insert(frames, hidden)
	else
		local width = 1.6 * s
		e.dome.Size = Vector3.one * width
		e.dome.Transparency = 0
		table.insert(parts, e.dome)
		-- Boule enfoncée : seule sa calotte dépasse, de `domeHeight`.
		table.insert(frames, ground * CFrame.new(0, domeHeight - width / 2, 0))
	end

	-- 4. Mottes : vol en cloche à partir de la libération, rapetissent en fin de course, cachées sous le sol.
	local flight = t - RELEASE
	for _, clump in e.clumps do
		local at = clump.from + clump.velocity * flight + Vector3.new(0, -0.5 * GRAVITY * flight * flight, 0)
		local size = clump.size * (1 - span(t, DURATION - 0.15, DURATION))
		table.insert(parts, clump.part)
		if flight <= 0 or at.Y < -0.2 or size < 0.05 then
			clump.part.Transparency = 1
			table.insert(frames, hidden)
		else
			clump.part.Transparency = 0
			clump.part.Size = Vector3.one * size
			local turn = clump.spin * flight
			table.insert(frames, ground * CFrame.new(at) * CFrame.Angles(turn.X, turn.Y, turn.Z))
		end
	end
	workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)

	-- 5. Trait d'onde orange (la couleur de la carte), devant la grande vague.
	local line = span(t, RELEASE, 0.45)
	local first = WAVES[1]
	local lineRadius = (
		first.from + (first.to - first.from) * outQuad(span(t, first.start, first.start + first.spread))
	)
			* s
		+ first.height * s * bounce(t - first.start)
		+ 0.35 * s
	local lineAlpha = if t < RELEASE or t >= 0.45 or e.air then 1 else 0.1 + 0.9 * line ^ 2
	local width = (0.22 - 0.12 * line) * s
	e.line.CFrame = CFrame.new(0, 0.05, 0) * flat
	e.line.Radius = lineRadius
	e.line.InnerRadius = math.max(lineRadius - width, 0)
	e.line.Height = 0.05
	e.line.Transparency = lineAlpha
	e.lineDark.CFrame = CFrame.new(0, 0.04, 0) * flat
	e.lineDark.Radius = lineRadius + 0.06
	e.lineDark.InnerRadius = math.max(lineRadius - width - 0.06, 0)
	e.lineDark.Height = 0.05
	e.lineDark.Transparency = lineAlpha
end

function SpringFx.destroy(e: Effect)
	e.model:Destroy()
end

-- Joue l'effet en temps réel, puis le détruit.
function SpringFx.play(ground: CFrame, cards: number, look: Look, air: boolean?)
	local effect = SpringFx.build(ground, cards, look, nil, air)
	local started = os.clock()
	SpringFx.pose(effect, 0)
	local connection: RBXScriptConnection
	connection = RunService.Heartbeat:Connect(function()
		local t = os.clock() - started
		if t >= DURATION then
			connection:Disconnect()
			SpringFx.destroy(effect)
			return
		end
		SpringFx.pose(effect, t)
	end)
end

-- Double saut : les vagues dans l'air, à plat sous les pieds `feet`.
function SpringFx.playAir(feet: Vector3, cards: number)
	SpringFx.play(CFrame.new(feet), cards, { material = Enum.Material.Glass, variant = "", color = AIR_TINT }, true)
end

-- Sol sous le personnage : repère posé sur le sol (Y = normale) et son aspect, ou nil s'il est trop haut (double saut)
-- ou au-dessus du vide.
local function groundUnder(character: Model, root: BasePart, humanoid: Humanoid): (CFrame?, Look?)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.CollisionGroup = Config.PlayersGroup
	params.FilterDescendantsInstances = { character }
	local hit = workspace:Raycast(root.Position, Vector3.new(0, -(MAX_ABOVE + 8), 0), params)
	if not hit then
		return nil, nil
	end
	local above = root.Position.Y - hit.Position.Y - (humanoid.HipHeight + root.Size.Y / 2)
	if above > MAX_ABOVE then
		return nil, nil
	end
	local surface = hit.Instance
	local look: Look = if surface:IsA("BasePart") and not surface:IsA("Terrain")
		then { material = surface.Material, variant = surface.MaterialVariant, color = surface.Color }
		else { material = hit.Material, variant = "", color = workspace.Terrain:GetMaterialColor(hit.Material) }
	local up = hit.Normal
	local forward = root.CFrame.LookVector - up * root.CFrame.LookVector:Dot(up)
	if forward.Magnitude < 0.01 then
		forward = Vector3.zAxis
	end
	return CFrame.lookAt(hit.Position, hit.Position + forward.Unit, up), look
end

-- Petite secousse de la caméra à la libération : on sent la poussée du pied (`factor` < 1 : plus légère, pour le
-- double saut, Controllers/AirStepFx). Passe par Humanoid.CameraOffset, que la caméra de Roblox applique d'elle-même
-- (personne d'autre ne s'en sert dans le jeu), remis à zéro à la fin.
function SpringFx.shake(humanoid: Humanoid, factor: number?)
	local started = os.clock()
	local connection: RBXScriptConnection
	connection = RunService.RenderStepped:Connect(function()
		local age = os.clock() - started
		if age >= SHAKE_TIME or humanoid.Parent == nil then
			connection:Disconnect()
			humanoid.CameraOffset = Vector3.zero
			return
		end
		local strength = SHAKE * (factor or 1) * (1 - age / SHAKE_TIME)
		humanoid.CameraOffset =
			Vector3.new(math.sin(age * 90) * strength * 0.5, -math.abs(math.cos(age * 70)) * strength, 0)
	end)
end

local JUMPS: { [string]: boolean } = {
	[Config.Animations.Jump.Id] = true, -- saut depuis le sol
	[Config.Animations.AirFlip.Id] = true, -- saut pendant un dash au sol
}

local function onCharacter(target: Player, character: Model)
	local humanoid = character:WaitForChild("Humanoid", 10)
	local root = character:WaitForChild("HumanoidRootPart", 10)
	if not (humanoid and humanoid:IsA("Humanoid") and root and root:IsA("BasePart")) then
		return
	end
	local animator = humanoid:WaitForChild("Animator", 10)
	if not (animator and animator:IsA("Animator")) then
		return
	end
	local lastAt = 0
	animator.AnimationPlayed:Connect(function(track)
		local bonus = target:GetAttribute("JumpBonus")
		if typeof(bonus) ~= "number" or bonus <= 0 or not JUMPS[track.Animation.AnimationId] then
			return
		end
		-- Un effet par saut : la même animation peut être relancée deux fois de suite (saut, puis salto du dash).
		local now = os.clock()
		if now - lastAt < 0.3 then
			return
		end
		local ground, look = groundUnder(character, root, humanoid)
		if ground and look then
			lastAt = now
			SpringFx.play(ground, math.round(bonus / 2), look)
			if target == Players.LocalPlayer then
				Sounds.play("Spring")
				task.delay(RELEASE, SpringFx.shake, humanoid)
			end
		end
	end)
end

function SpringFx.start()
	local function add(target: Player)
		target.CharacterAdded:Connect(function(character)
			onCharacter(target, character)
		end)
		if target.Character then
			task.spawn(onCharacter, target, target.Character)
		end
	end
	Players.PlayerAdded:Connect(add)
	for _, target in Players:GetPlayers() do
		add(target)
	end
end

return SpringFx
