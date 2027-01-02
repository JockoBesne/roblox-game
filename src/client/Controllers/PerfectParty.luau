--!strict
-- Arène libre (#224) : le « show », récompense des « Parfait » d'affilée. Affichage seulement, appelé par
-- Controllers/ExerciseGame. Une couleur par palier (celle des combos, COMBOS), et un seul texte à l'écran : le compteur.
-- - PerfectParty.count : compteur « xN » à ses pieds, et sa jauge jusqu'à la prochaine dizaine. Dès 10, un projecteur
--   suit le joueur et l'arène reste un peu plus sombre à chaque palier. Série perdue : il tombe, les lumières reviennent.
-- - PerfectParty.play : tous les 10, l'arène s'éteint, une onde part du joueur et fait surgir les mascottes, chacune dans
--   son projecteur ; le compteur grandit et prend un titre. Toujours un peu plus : une mascotte à 10, cinq à 50, des
--   confettis dès 30, des fontaines d'étincelles dès 60, des sauts en vague dès 70, une géante à 100 ; puis encore tous
--   les 10.
-- Mascottes : ReplicatedStorage.Mascots (Systems/Mascots). Placées d'après la caméra, derrière le joueur (devant les
-- énormes haltères) : elles ne cachent pas sa tête, et prennent la même place à l'écran quel que soit l'haltère.

local ContentProvider = game:GetService("ContentProvider")
local Debris = game:GetService("Debris")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Animations = require(script.Parent.Animations)
local Ballistics = require(ReplicatedStorage.Shared.Util.Ballistics)
local Camera = require(script.Parent.Camera)
local Cartoon = require(script.Parent.Cartoon)
local CharacterFx = require(script.Parent.CharacterFx)
local Combo = require(script.Parent.Combo)
local ComboFx = require(script.Parent.ComboFx)
local ComboSteps = require(ReplicatedStorage.Shared.Util.ComboSteps)
local Config = require(ReplicatedStorage.Shared.Config)
local ExerciseFx = require(script.Parent.ExerciseFx)
local ExerciseGear = require(script.Parent.ExerciseGear)
local Quality = require(script.Parent.Quality)
local Sounds = require(script.Parent.Sounds)
local Texts = require(ReplicatedStorage.Shared.Texts)

local PerfectParty = {}

local EVERY = 10
-- Palier de combo dont chaque dizaine reprend le titre, les couleurs, l'effet et le jingle (Controllers/Combo).
local COMBOS = { 5, 20, 50, 100, 150, 200, 250, 350, 450, 500 }

-- Réglages visuels. Place d'une mascotte à l'écran : x de -1 (bord gauche) à 1 ; h : sa hauteur, en part de l'écran.
type Place = { x: number, h: number }
local function row(middle: number, near: number, far: number): { Place }
	return {
		{ x = 0, h = middle },
		{ x = -0.45, h = near },
		{ x = 0.45, h = near },
		{ x = -0.75, h = far },
		{ x = 0.75, h = far },
	}
end
local CAST: { { Place } } = {
	{ { x = -0.42, h = 0.3 } },
	{ { x = -0.42, h = 0.3 }, { x = 0.42, h = 0.3 } },
	{ { x = 0, h = 0.36 }, { x = -0.45, h = 0.28 }, { x = 0.45, h = 0.28 } },
	{ { x = -0.38, h = 0.32 }, { x = 0.38, h = 0.32 }, { x = -0.74, h = 0.27 }, { x = 0.74, h = 0.27 } },
	row(0.38, 0.3, 0.25),
	row(0.39, 0.31, 0.26),
	row(0.4, 0.32, 0.27),
	row(0.41, 0.33, 0.28),
	row(0.42, 0.34, 0.29),
	row(0.5, 0.36, 0.3), -- plus haute, celle du milieu aurait la tête hors de l'écran
}
local RAIN, FOUNTAIN, OLA = 3, 6, 7 -- premier palier avec confettis, fontaines d'étincelles, sauts en vague
local STAY, STAY_MORE = 3.4, 0.25 -- s : durée d'une fête, et en plus à chaque palier (le bouton suivant : 7 s plus tard au moins)
local RISE, SINK = 0.5, 0.35 -- s pour sortir du sol, pour y rentrer
local BEHIND, ROOM = 16, 8 -- studs derrière le joueur, au moins ; et derrière le bout de son haltère
local FAR = 36 -- … et au plus : il faut de la place sur les côtés
local FRONT = 0.28 -- énorme haltère : devant lui, à cette part du chemin vers la caméra
local EDGE = 52 -- studs du centre : au-delà, elles entreraient dans le muret
local HOP, LEAN = 0.1, math.rad(7) -- celles sans animation sautent sur la musique : part de leur hauteur, et penché
local ARMS = math.rad(32) -- le vampire fait son « 6-7 »
local COUNTER, TITLE = 190, 256 -- hauteur du compteur et de son titre, depuis le centre de l'écran : le haut est la scène
local REST = 0.8 -- taille du compteur entre deux fêtes
local NIGHT = Color3.fromHex("1b1730") -- lumière d'ambiance quand l'arène est éteinte
local LAMP = 58 -- studs : portée des projecteurs
local CONFETTI = "rbxasset://textures/particles/SquareParticle.png"
local WHITE = Color3.new(1, 1, 1)

type Arm = { part: BasePart, elbow: CFrame, rest: CFrame, way: number } -- coude et repos dans le repère du modèle
type Actor = {
	model: Model,
	ground: CFrame, -- au sol, tournée vers la caméra
	height: number,
	feet: number, -- hauteur des pieds par rapport au pivot
	phase: number, -- décalage de ses sauts
	from: number,
	till: number,
	track: AnimationTrack?,
	arms: { Arm },
}
type Counter = {
	frame: Frame,
	label: TextLabel,
	scale: UIScale,
	colors: UIGradient,
	stroke: UIStroke?,
	gauge: ComboFx.Gauge,
	title: TextLabel,
	titleScale: UIScale,
	titleColors: UIGradient,
}
type Light = { Ambient: Color3, OutdoorAmbient: Color3, Brightness: number, EnvironmentDiffuseScale: number }

local actors: { Actor } = {}
local props: { Instance } = {} -- projecteurs, confettis et fontaines de la fête en cours
local stepping: RBXScriptConnection? = nil
local counter: Counter? = nil
local spotlight: SpotLight? = nil -- celui du joueur
local normal: Light? = nil -- lumière de l'arène, avant le show
local busyUntil = 0
local token = 0 -- numéro de la fête en cours : ce qui attend s'arrête s'il a changé

-- Fête due pour cette série : 1 à 10, 0 s'il n'y en a pas.
function PerfectParty.step(streak: number): number
	return if streak > 0 and streak % EVERY == 0 then math.min(streak // EVERY, #CAST) else 0
end

-- Secondes avant la fin de la fête en cours (0 : aucune) : rien d'autre ne s'affiche par-dessus.
function PerfectParty.left(): number
	return math.max(busyUntil - os.clock(), 0)
end

local function tween(object: Instance, seconds: number, goal: { [string]: any }, style: Enum.EasingStyle?)
	TweenService:Create(object, TweenInfo.new(seconds, style or Enum.EasingStyle.Quad), goal):Play()
end

local function rootOf(): BasePart?
	local character = Players.LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

-- Lumières ------------------------------------------------------------------------------------------------------------

-- Éteint l'arène : `level` de 0 (lumière normale) à 1 (nuit).
local function dim(level: number, seconds: number)
	local from: Light = normal
		or {
			Ambient = Lighting.Ambient,
			OutdoorAmbient = Lighting.OutdoorAmbient,
			Brightness = Lighting.Brightness,
			EnvironmentDiffuseScale = Lighting.EnvironmentDiffuseScale,
		}
	normal = from
	tween(Lighting, seconds, {
		Ambient = from.Ambient:Lerp(NIGHT, level),
		OutdoorAmbient = from.OutdoorAmbient:Lerp(NIGHT, level),
		Brightness = from.Brightness * (1 - 0.9 * level),
		EnvironmentDiffuseScale = from.EnvironmentDiffuseScale * (1 - level),
	})
end

-- Projecteur suspendu à `from`, tourné vers `at`, éteint.
local function lamp(from: Vector3, at: Vector3, angle: number, color: Color3): SpotLight
	local hook = Instance.new("Attachment")
	hook.CFrame = CFrame.lookAt(from, at) -- le Terrain est à l'origine : repère du monde
	hook.Parent = workspace.Terrain
	local light = Instance.new("SpotLight")
	light.Face = Enum.NormalId.Front
	light.Angle, light.Range = angle, LAMP
	light.Color, light.Brightness = color, 0
	light.Parent = hook
	return light
end

local function unhook(light: SpotLight, seconds: number)
	tween(light, seconds, { Brightness = 0 })
	local hook = light.Parent
	if hook then
		Debris:AddItem(hook, seconds)
	end
end

-- Projecteur du joueur, de la couleur du palier et plus fort à chaque fois ; `rank` 0 : éteint, l'arène se rallume.
local function follow(rank: number, color: Color3)
	local root, light = rootOf(), spotlight
	if light and (rank == 0 or not root) then
		unhook(light, 0.5)
		spotlight, light = nil, nil
	end
	if rank == 0 or not root then
		if normal then
			dim(0, 0.5)
			normal = nil
		end
		return
	end
	if not light then
		local at = root.Position
		light = lamp(at + Vector3.new(0, 34, 0) - root.CFrame.LookVector * 8, at, 45, color)
		spotlight = light
	end
	tween(light :: SpotLight, 0.3, { Color = color:Lerp(WHITE, 0.5), Brightness = 0.8 + rank * 0.1 })
end

-- Mascottes -----------------------------------------------------------------------------------------------------------

-- Bas et haut du personnage visible, depuis son pivot.
local function bounds(model: Model): (number, number)
	local pivot, low, high = model:GetPivot(), math.huge, -math.huge
	for _, part in model:GetDescendants() do
		if part:IsA("MeshPart") then
			local at, size = pivot:ToObjectSpace(part.CFrame), part.Size
			local half = (
				math.abs(at.RightVector.Y) * size.X
				+ math.abs(at.UpVector.Y) * size.Y
				+ math.abs(at.LookVector.Y) * size.Z
			) / 2
			low, high = math.min(low, at.Y - half), math.max(high, at.Y + half)
		end
	end
	return low, high
end

local CLIPS: { [string]: { name: string, id: string, loops: boolean } } = {
	Sport = { name = "RobaldoSiuuu", id = Config.MascotAnimation, loops = false },
	Gladiator = { name = "CesarScuba", id = Config.CesarAnimation, loops = true },
}

local function clipOf(name: string): Animation?
	local clip = CLIPS[name]
	if not clip then
		return nil
	end
	local animation = Instance.new("Animation")
	animation.AnimationId = Animations.source(clip.name, clip.id)
	return animation
end

local function trackOf(model: Model): AnimationTrack?
	local animation = clipOf(model.Name)
	local animator = model:FindFirstChildWhichIsA("Animator", true)
	if not (animation and animator) then
		return nil
	end
	if animation.AnimationId == "" then
		return nil -- pas encore publiée : elle saute comme les autres
	end
	local track = animator:LoadAnimation(animation)
	track.Looped = CLIPS[model.Name].loops
	track.Priority = Enum.AnimationPriority.Action
	return track
end

local function pose(actor: Actor, now: number)
	local age, left, tall = now - actor.from, actor.till - now, actor.height
	local up, tilt = 0, 0
	if age < RISE then
		up = (TweenService:GetValue(age / RISE, Enum.EasingStyle.Back, Enum.EasingDirection.Out) - 1) * tall * 1.05
	elseif left < SINK then
		up = -TweenService:GetValue(1 - left / SINK, Enum.EasingStyle.Quad, Enum.EasingDirection.In) * tall * 1.05
	end
	local swing = math.sin((Sounds.beat() or now / Config.Training.Free.Beat) * math.pi + actor.phase)
	local track = actor.track
	if track then
		if not track.Looped then
			-- Geste joué une fois, tenu sur sa dernière image : à la fin, la piste reprendrait la pose d'import.
			track.TimePosition = math.clamp(age, 0, math.max(track.Length - 0.05, 0))
		end
	else
		local calm = math.clamp((age - RISE) / 0.3, 0, 1)
		up += math.abs(swing) * HOP * tall * calm
		tilt = swing * LEAN * calm
	end
	local at = actor.ground * CFrame.new(0, up, 0) * CFrame.Angles(0, 0, tilt) * CFrame.new(0, -actor.feet, 0)
	actor.model:PivotTo(at)
	for _, arm in actor.arms do
		arm.part.CFrame = at * arm.elbow * CFrame.Angles(swing * ARMS * arm.way, 0, 0) * arm.elbow:Inverse() * arm.rest
	end
end

local function clear()
	for _, actor in actors do
		actor.model:Destroy()
	end
	table.clear(actors)
	for _, prop in props do
		prop:Destroy()
	end
	table.clear(props)
	if stepping then
		stepping:Disconnect()
		stepping = nil
	end
end

local function step()
	local now = os.clock()
	for i = #actors, 1, -1 do
		local actor = actors[i]
		if now >= actor.till then
			actor.model:Destroy()
			table.remove(actors, i)
		else
			pose(actor, now)
		end
	end
	if #actors == 0 then
		clear()
	end
end

-- Une mascotte sort du sol à `at`, tournée vers la caméra, haute de `height` studs, pour `stay` secondes.
local function enter(source: Model, at: Vector3, height: number, stay: number, color: Color3, phase: number)
	local model = source:Clone()
	local low, high = bounds(model)
	model:ScaleTo(model:GetScale() * height / (high - low))
	low, high = bounds(model)
	local pivot = model:GetPivot()
	local arms: { Arm } = {}
	for name, way in { Inferno_VampireArmL = -1, Inferno_VampireArmR = 1 } :: { [string]: number } do
		local part = model:FindFirstChild(name)
		local elbow = part and part:FindFirstChild("Elbow")
		if part and part:IsA("BasePart") and elbow and elbow:IsA("Attachment") then
			local place = CFrame.new(pivot:PointToObjectSpace(elbow.WorldPosition))
			table.insert(arms, { part = part, elbow = place, rest = pivot:ToObjectSpace(part.CFrame), way = way })
		end
	end
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			part.CanCollide, part.CanTouch, part.CanQuery = false, false, false
			part.CastShadow = false -- jusqu'à cinq personnages de plus sur téléphone
		end
	end
	local eye, now = workspace.CurrentCamera.CFrame.Position, os.clock()
	local actor: Actor = {
		model = model,
		ground = CFrame.lookAt(at, Vector3.new(eye.X, at.Y, eye.Z)),
		height = high - low,
		feet = low,
		phase = phase,
		from = now,
		till = now + stay,
		track = nil,
		arms = arms,
	}
	pose(actor, now)
	model.Parent = workspace
	local track = trackOf(model)
	if track then
		actor.track = track
		track:Play(0, 1, if track.Looped then 1 else 0)
	end
	table.insert(actors, actor)
	stepping = stepping or RunService.RenderStepped:Connect(step)

	local front = actor.ground.LookVector
	ExerciseFx.dust(at + front * 2 + Vector3.yAxis, 7, WHITE, height * 0.2, height * 1.4)
	local far = math.min(height * 1.2, LAMP * 0.6)
	local from = at + front * far + Vector3.new(0, math.min(height, LAMP * 0.4) + far * 0.4, 0)
	local light = lamp(from, at + Vector3.new(0, height * 0.5, 0), 65, color:Lerp(WHITE, 0.75))
	table.insert(props, light.Parent :: Instance)
	tween(light, 0.2, { Brightness = 1.4 })
	task.delay(stay - SINK, unhook, light, SINK)
end

-- Les mascottes, celle de l'arène d'abord.
local function company(): { Model }
	local folder = ReplicatedStorage:FindFirstChild("Mascots")
	local list: { Model } = {}
	local mine = Config.Arena.Order[ReplicatedStorage:GetAttribute("Arena") :: number]
	for _, name in { mine, "Sport", "Gladiator", "Neon", "Inferno", "Forest", "Diva" } do
		local model = folder and folder:FindFirstChild(name)
		if model and model:IsA("Model") and not table.find(list, model) then
			table.insert(list, model)
		end
	end
	return list
end

-- Particules ----------------------------------------------------------------------------------------------------------

local function stopAfter(emitter: ParticleEmitter, holder: Instance, seconds: number)
	task.delay(seconds, function()
		emitter.Enabled = false
	end)
	Debris:AddItem(holder, seconds + emitter.Lifetime.Max)
	table.insert(props, holder)
end

-- Confettis qui tombent de `at` (vers l'arrière du joueur), sur `wide` studs, aux couleurs du palier.
local function rain(at: CFrame, wide: number, color: Color3, rate: number, seconds: number)
	local cloud = Instance.new("Part")
	cloud.Anchored, cloud.CanCollide, cloud.CanTouch, cloud.CanQuery = true, false, false, false
	cloud.Transparency = 1
	cloud.CastShadow = false
	cloud.Size = Vector3.new(wide, 1, 12)
	cloud.CFrame = at
	for _, tint in { color, color:Lerp(WHITE, 0.55), WHITE } do
		local e = Instance.new("ParticleEmitter")
		e.Texture = CONFETTI
		e.Color = ColorSequence.new(tint)
		e.LightInfluence = 0
		e.EmissionDirection = Enum.NormalId.Bottom
		e.Speed = NumberRange.new(wide * 0.1, wide * 0.16)
		e.SpreadAngle = Vector2.new(20, 20)
		e.Lifetime = NumberRange.new(2.2, 2.8)
		e.Rotation = NumberRange.new(0, 360)
		e.RotSpeed = NumberRange.new(-220, 220)
		e.Size = NumberSequence.new(wide / 130)
		e.Rate = Quality.count(rate / 3)
		e.Parent = cloud
		stopAfter(e, cloud, seconds)
	end
	cloud.Parent = workspace
end

-- Fontaine d'étincelles, haute de `height` studs environ.
local function fountain(at: Vector3, height: number, color: Color3, seconds: number)
	local base = Instance.new("Attachment")
	base.Position = at
	base.Parent = workspace.Terrain
	local e = Instance.new("ParticleEmitter")
	e.Texture = ExerciseGear.STAR.image
	e.Color = ColorSequence.new(color:Lerp(WHITE, 0.75), color)
	e.LightEmission, e.LightInfluence = 0.6, 0
	e.Speed = NumberRange.new(height * 1.5, height * 2.1)
	e.Acceleration = Vector3.new(0, -height * 2.2, 0)
	e.SpreadAngle = Vector2.new(7, 7)
	e.Lifetime = NumberRange.new(0.9, 1.4)
	e.Size = NumberSequence.new(height / 12, 0)
	e.Rate = Quality.count(45)
	e.Parent = base
	stopAfter(e, base, seconds)
end

-- Compteur ------------------------------------------------------------------------------------------------------------

local function buildCounter(parent: Frame): Counter
	local frame = Instance.new("Frame")
	frame.Name = "Streak"
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Position = UDim2.new(0.5, 0, 0.5, COUNTER)
	frame.Size = UDim2.fromOffset(230, 84)
	frame.BackgroundTransparency = 1
	frame.ZIndex = 30
	frame.Parent = parent
	local label = Cartoon.label(frame, "Count", "", 76, WHITE, 4) -- premier texte du cadre : celui que ComboFx habille
	label.Size = UDim2.fromScale(1, 1)
	label.ZIndex = 3
	local title = Cartoon.label(parent, "StreakTitle", "", 58, WHITE, 4)
	title.AnchorPoint = Vector2.new(0.5, 0.5)
	title.Position = UDim2.new(0.5, 0, 0.5, TITLE)
	title.Size = UDim2.fromOffset(900, 70)
	title.ZIndex = 31
	local function dress(text: TextLabel, holder: GuiObject): (UIGradient, UIScale)
		local gradient, scale = Instance.new("UIGradient"), Instance.new("UIScale")
		gradient.Rotation = 90
		gradient.Parent, scale.Parent = text, holder
		return gradient, scale
	end
	local colors, scale = dress(label, frame)
	local titleColors, titleScale = dress(title, title)
	titleScale.Scale = 0
	return {
		frame = frame,
		label = label,
		scale = scale,
		colors = colors,
		stroke = label:FindFirstChildOfClass("UIStroke"),
		gauge = ComboFx.gauge(frame),
		title = title,
		titleScale = titleScale,
		titleColors = titleColors,
	}
end

-- Il grandit et prend le titre du palier, le temps de la fête.
local function headline(text: string, colors: ColorSequence, rank: number)
	local now = counter
	if now then
		now.title.Text = text
		now.titleColors.Color = colors
		now.titleScale.Scale = 0
		tween(now.titleScale, 0.35, { Scale = 0.75 + 0.025 * rank }, Enum.EasingStyle.Back)
		now.scale.Scale = 0.3
		tween(now.scale, 0.4, { Scale = 1 + 0.02 * rank }, Enum.EasingStyle.Back)
	end
end

local function calm()
	if counter then
		tween(counter.titleScale, 0.25, { Scale = 0 })
		tween(counter.scale, 0.3, { Scale = REST })
	end
end

-- Série en cours ; 0 ou 1 : pas de compteur.
function PerfectParty.count(parent: Frame, streak: number)
	local now = counter
	if streak < 2 then
		counter = nil
		follow(0, WHITE)
		if now then
			-- Il se décroche, gris, et tombe.
			now.title:Destroy()
			ComboFx.set(now.frame, nil)
			now.colors.Color = ColorSequence.new(Color3.fromHex("c9ccd8"), Color3.fromHex("6b6e80"))
			tween(now.frame, 0.5, { Position = now.frame.Position + UDim2.fromOffset(-20, 160), Rotation = -24 })
			tween(now.scale, 0.5, { Scale = 0 }, Enum.EasingStyle.Quint)
			Debris:AddItem(now.frame, 0.5)
			Sounds.play("ComboBreak" :: any)
		end
		return
	end
	local c = now or buildCounter(parent)
	counter = c
	local rank = math.min(streak // EVERY, #CAST)
	local colors, stroke, middle, style = Combo.paint(COMBOS[math.max(rank, 1)])
	c.label.Text = `x{streak}`
	c.colors.Color = if rank > 0 then colors else ColorSequence.new(WHITE)
	if c.stroke then
		c.stroke.Color = stroke
	end
	local toward = streak % EVERY / EVERY
	ComboFx.set(c.frame, if rank > 0 then style :: any else nil, middle)
	ComboFx.power(c.frame, toward)
	c.gauge.shown = -1 -- tout de suite au bon niveau : on n'y revient qu'au « Parfait » suivant
	ComboFx.fillGauge(c.gauge, 34 + 22 * #tostring(streak), if toward == 0 then 1 else toward, middle)
	c.scale.Scale = 1.3
	tween(c.scale, 0.35, { Scale = REST }, Enum.EasingStyle.Back)
	follow(rank, middle)
end

-- La fête n° `rank` (1 à 10). `reach` : largeur de l'haltère, en studs.
function PerfectParty.play(rank: number, reach: number)
	local root = rootOf()
	if not root then
		return
	end
	token += 1
	local mine = token
	clear()

	local combo = COMBOS[rank]
	local colors, _, color = Combo.paint(combo)
	local stay = STAY + STAY_MORE * rank
	busyUntil = os.clock() + stay
	Sounds.tuned(`ComboStep{ComboSteps.rank(combo)}` :: any, 1, true)
	local speed = Sounds.tuned(if rank == #CAST then "ShowStart3" elseif rank >= 5 then "ShowStart2" else "ShowStart1")
	Camera.kick(5 + rank)
	dim(0.6 + 0.03 * rank, 0.15)
	headline(Texts.ComboStreaks[combo], colors, rank)

	-- Le champ de la caméra, là où elles se tiennent (`back` studs derrière le joueur) : hauteur, et moitié de la largeur.
	local camera = workspace.CurrentCamera
	local ground = Vector3.new(root.Position.X, Ballistics.arena().Y, root.Position.Z)
	local ahead = camera.CFrame.LookVector * Vector3.new(1, 0, 1)
	ahead = if ahead.Magnitude > 0.01 then ahead.Unit else root.CFrame.LookVector
	local side = ahead:Cross(Vector3.yAxis)
	local far = (camera.CFrame.Position - root.Position).Magnitude
	local function view(back: number): (number, number)
		local tall = 2 * math.tan(math.rad(camera.FieldOfView / 2)) * (far + back)
		return tall, tall * camera.ViewportSize.X / camera.ViewportSize.Y / 2
	end
	local behind = math.clamp(reach / 2 + ROOM, BEHIND, FAR)
	local back = behind
	local tall, wide = view(back)
	local screenTall, screenWide, giant = tall, wide, tall
	if 0.8 * wide > math.sqrt(EDGE ^ 2 - back ^ 2) then
		-- Énorme haltère, caméra très loin : derrière, il les cacherait. Elles passent devant lui, et celle du milieu, qui
		-- cacherait le joueur, reste derrière ; vue de plus loin, elle a les pieds plus haut à l'écran.
		back, giant = -FRONT * far, tall * 0.68
		tall, wide = view(back)
	end
	local fit = math.min(1, math.sqrt(EDGE ^ 2 - back ^ 2) / (0.8 * wide)) -- écran très large : entre les murets quand même

	-- L'onde part du joueur ; elles surgissent sur son passage, celle du milieu en dernier.
	CharacterFx.ring(ground + Vector3.new(0, 0.1, 0), colors, 2 * (math.abs(back) + 0.4 * wide * fit), 1)
	local list = company()
	if back < 0 and rank >= RAIN and #list > 1 then
		list[1], list[2] = list[2], list[1] -- celle de l'arène devant : au milieu, un très gros haltère la cacherait
	end
	for i, place in CAST[rank] do
		local source = list[i]
		if source then
			local middle = place.x == 0
			local wait = if middle then 0.65 / (if rank == #CAST then speed else 1) else 0.15 + 0.4 * math.abs(place.x)
			local at = ground + (if middle then ahead * behind else ahead * back + side * (place.x * wide * fit))
			local height = place.h * (if middle then giant else tall * fit)
			local phase = if rank >= OLA then place.x * math.pi / 2 else 0
			task.delay(wait, function()
				if token == mine then
					enter(source, at, height, stay - wait, color, phase)
					if middle then
						Camera.kick(3 + rank)
						if rank < #CAST then -- la géante : déjà dans ShowStart3
							Sounds.tuned("ShowMiddle")
						end
					else
						Sounds.burst("ShowPop", 1 + 0.06 * (i - 1), true)
					end
				end
			end)
		end
	end
	local arena = Config.Arena.Order[ReplicatedStorage:GetAttribute("Arena") :: number]
	local cheer = `ShowCheer{Config.Sounds.Themes[arena]}`
	for name, at in
		{
			ShowConfetti = if rank >= RAIN then 0.45 else nil,
			ShowFountain = if rank >= FOUNTAIN then 1 else nil,
			[cheer] = 1,
			ShowEnd = stay - 0.35,
		} :: { [any]: number }
	do
		task.delay(at, function()
			if token == mine then
				Sounds.tuned(name)
			end
		end)
	end
	if rank >= RAIN then
		local top = CFrame.lookAlong(ground + ahead * (behind + 4) + Vector3.new(0, screenTall * 0.6, 0), ahead)
		rain(top, screenWide * 1.7, color, 14 + 7 * (rank - RAIN), stay - 1.5)
	end
	for pair = 1, (rank - FOUNTAIN) // 2 + 1 do
		for way = -1, 1, 2 do
			local at = ground + ahead * (behind + 3) + side * (way * (0.02 + 0.2 * pair) * screenWide)
			task.delay(0.8 + 0.2 * pair, function()
				if token == mine then
					fountain(at, screenTall * (0.12 + 0.018 * rank), color, stay - 2.4)
				end
			end)
		end
	end
	task.delay(stay - 0.3, function()
		if token == mine and counter then
			calm()
			dim(0.03 * rank, 0.8)
		end
	end)
end

-- Maillages et animations chargés d'avance : la première fête ne dure que quelques secondes.
function PerfectParty.preload()
	local folder = ReplicatedStorage:WaitForChild("Mascots", 20)
	if folder then
		ContentProvider:PreloadAsync({ folder, clipOf("Sport"), clipOf("Gladiator") } :: { any })
	end
end

function PerfectParty.stop()
	token += 1
	for name in Config.Sounds.Show do
		Sounds.stop(name :: any)
	end
	busyUntil = 0
	clear()
	if counter then
		ComboFx.set(counter.frame, nil)
		counter = nil
	end
	follow(0, WHITE)
end

return PerfectParty
