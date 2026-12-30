--!strict
-- Arène libre (#224) : le matériel tenu par le personnage et les effets autour de lui, style dessin animé. Appelé par
-- Controllers/ExerciseView ; affichage seulement, visible du joueur seul (il est seul dans son arène).
-- - Au repos : l'haltère cerné de noir, une petite secousse et des éclats à chaque levée.
-- - Bonus (orbe touché) et furie : le personnage prend la couleur, une gerbe de peinture monte derrière lui.
-- Matériel : ReplicatedStorage.Assets.Training.<Theme>.T0 à T59 (contrat de Chêne, un Model dont le PrimaryPart est
-- « Grip »). Tractions : T<n>.Load (PrimaryPart « Waist »), la charge pendue au bassin ; Grip est alors une barre fixe
-- et le personnage quitte le sol. Pompes (Forest) : Grip est posé sur son dos. S'il manque un palier, le dernier modèle en dessous ; sans aucun modèle, Controllers/ExerciseGear.

local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Camera = require(script.Parent.Camera)
local Cartoon = require(script.Parent.Cartoon)
local Config = require(ReplicatedStorage.Shared.Config)
local ExerciseGear = require(script.Parent.ExerciseGear)
local Sounds = require(script.Parent.Sounds)

local LIFT = 0.06 -- studs : les effets au sol, juste au-dessus
local LOOK = 0.35 -- pendu : la caméra vise plus bas que lui, à cette part de sa hauteur, pour voir la charge entière
local LOOK_UP = 0.6 -- pompes : elle vise plus haut, à cette part de la hauteur du centre de la pierre
local FULL = UDim2.fromScale(1, 1)
local WHITE = Color3.new(1, 1, 1)
local BONUS, FURY = Color3.fromHex("a33bff"), Color3.fromHex("ff7a1f") -- teinte du personnage et de la peinture

local NOTES = { 0, 4, 7, 9, 7, 4, 2, -3 } -- demi-tons : la note de chaque levée, accordée à la musique
local lifts = 0

local ExerciseFx = {}

local gear: Model? = nil
local animate: ((number) -> ())? = nil
local contour: Highlight? = nil -- trait noir autour de l'haltère, qui devient blanc un instant à chaque levée
local tint: Highlight? = nil -- couleur du personnage pendant un bonus
local paint: { Instance } = {} -- émetteurs du bonus et leurs points d'attache
local turning: RBXScriptConnection? = nil
local grown: Model? = nil -- personnage agrandi
local planted: { Instance } = {} -- appuis des pieds
local lifted = 0 -- studs : hauteur ajoutée au personnage (pendu à la barre, ou mains au sol pour les pompes)
local hung: { hands: Vector3, waist: Vector3 }? = nil -- mains et bassin bras tendus, vus du corps, à la taille 1
local palms: number? = nil -- pompes : hauteur des mains au-dessus du sol, à la taille 1, à rattraper
local decor: { { part: BasePart, at: Vector3, reach: number, hidden: number } } = {} -- ce qui peut cacher la pierre
local cleared: Vector3? = nil -- d'où la vue est déjà dégagée : rien à refaire tant que la caméra n'a pas bougé
local rock: MeshPart? = nil -- sous ses pieds, pour un objet plus grand que l'arène (Config.Training.Free.Giant)
local away: { Instance } = {} -- décor retiré le temps de cet objet, et d'où il vient
local home: Instance? = nil
local freed: { BallSocketConstraint } = {} -- articulations des jambes sans leurs limites, à rendre à la fin

local function source(theme: string, tier: number): Model?
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local training = assets and assets:FindFirstChild("Training")
	local folder = training and training:FindFirstChild(theme)
	for n = tier, 0, -1 do
		local made = folder and folder:FindFirstChild(`T{n}`)
		if made and made:IsA("Model") and made.PrimaryPart then
			return made
		end
	end
	return nil
end

-- Matériel d'un palier, et la fonction qui l'anime à chaque image s'il en a une.
function ExerciseFx.build(theme: string, tier: number): (Model, ((number) -> ())?)
	local made = source(theme, tier)
	if made then
		return made:Clone(), nil
	end
	return ExerciseGear.build(tier)
end

-- Charge pendue au bassin (tractions) ; nil pour une barre tenue.
function ExerciseFx.load(model: Model?): Model?
	local load = model and model:FindFirstChild("Load")
	return if load and load:IsA("Model") and load.PrimaryPart then load else nil
end

-- Pompes : la pierre est posée sur le dos, pas tenue dans les mains.
local function onBack(theme: string): boolean
	return Config.Training.Free.Arenas[theme] == "PushUp"
end

-- Faut-il mesurer sa pose (ExerciseFx.measure) avant de placer le matériel ? Sinon, ses pieds sont collés au sol (plant).
function ExerciseFx.measured(theme: string, tier: number): boolean
	return onBack(theme) or ExerciseFx.load(source(theme, tier)) ~= nil
end

-- Plus grande dimension du modèle de Chêne (de la charge seule, pour des tractions), et distance de son centre au-dessus
-- des mains ou sous le bassin ; 0 pour un haltère du code, toujours petit.
function ExerciseFx.reach(theme: string, tier: number): (number, number)
	local made = source(theme, tier)
	local load = ExerciseFx.load(made)
	local seen = load or made
	if not (seen and seen.PrimaryPart) then
		return 0, 0
	end
	local size = seen:GetExtentsSize()
	local rise = seen.PrimaryPart.CFrame:PointToObjectSpace(seen:GetBoundingBox().Position).Y
	return math.max(size.X, size.Y, size.Z), math.max(0, if load then -rise else rise)
end

local function drop()
	if rock then
		rock:Destroy()
		rock = nil
	end
	for _, item in away do
		item.Parent = home
	end
	table.clear(away)
	if gear then
		gear:Destroy()
		gear, contour = nil, nil
		animate = nil
	end
end

-- Change la taille du personnage, pieds au même endroit (affichage seulement : il est figé par le serveur).
local function resize(character: Model, size: number)
	local root, humanoid = character:FindFirstChild("HumanoidRootPart"), character:FindFirstChildOfClass("Humanoid")
	if not (character.Parent and root and root:IsA("BasePart") and humanoid) then
		return
	end
	local before = humanoid.HipHeight + root.Size.Y / 2
	local at = root.CFrame
	character:ScaleTo(size)
	root.CFrame = at + Vector3.new(0, humanoid.HipHeight + root.Size.Y / 2 - before, 0)
end

-- Il grandit avec ses haltères. Le matériel est à remettre ensuite (hold).
function ExerciseFx.grow(character: Model, tier: number)
	drop()
	resize(character, ExerciseGear.size(tier))
	grown = character
end

-- Fin d'un bonus.
function ExerciseFx.calm()
	if tint then
		TweenService:Create(tint, TweenInfo.new(0.35), { FillTransparency = 1 }):Play()
		Debris:AddItem(tint, 0.35)
		tint = nil
	end
	for _, emitter in paint do
		if emitter:IsA("ParticleEmitter") then
			emitter.Enabled = false
		end
		Debris:AddItem(emitter, 1.2)
	end
	table.clear(paint)
end

-- Personnage à `height` studs du sol (affichage seulement, comme sa taille) ; la caméra vise `look` studs plus haut que lui.
local function raise(character: Model, height: number, look: number)
	local root = character:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		root.CFrame += Vector3.new(0, height - lifted, 0)
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.CameraOffset = Vector3.new(0, look, 0)
	end
	lifted = height
end

-- Demi-dimensions d'une pièce dans le monde, même tournée.
local function extent(part: BasePart): Vector3
	local at, half = part.CFrame, part.Size / 2
	return at.XVector:Abs() * half.X + at.YVector:Abs() * half.Y + at.ZVector:Abs() * half.Z
end

local function bottom(part: BasePart): number
	return part.Position.Y - extent(part).Y
end

-- Pompes : la caméra recule plus loin que les premiers arbres et les gradins. Ceux qui passent entre elle et la pierre
-- s'effacent, chez ce joueur seulement.
local function survey(ground: Vector3)
	local arena = workspace:FindFirstChild("Arena")
	for _, part in if arena then arena:GetDescendants() else {} do
		if part:IsA("BasePart") and part.Transparency < 1 then
			local at = (part.Position - ground) * Vector3.new(1, 0, 1)
			local half = extent(part)
			local reach = math.max(half.X, half.Z)
			-- Le sol et ce qui est à ses pieds restent.
			if at.Magnitude > 45 and at.Magnitude > reach and part.Position.Y + half.Y > ground.Y + 2 then
				table.insert(decor, { part = part, at = part.Position, reach = reach, hidden = 0 })
			end
		end
	end
end

-- `wide` : demi-largeur de la pierre, qui est en `center`.
local function clearView(center: Vector3, wide: number, dt: number)
	local eye = workspace.CurrentCamera.CFrame.Position
	local way = (center - eye) * Vector3.new(1, 0, 1)
	local far = way.Magnitude
	if far < 1 or (cleared and (cleared - eye).Magnitude < 0.2) then
		return
	end
	way = way.Unit
	local fading = false
	for _, item in decor do
		local to = (item.at - eye) * Vector3.new(1, 0, 1)
		local depth = to:Dot(way)
		local aside = (to - way * depth).Magnitude
		local blocks = depth > -item.reach
			and depth < far - wide
			and aside < item.reach + wide * math.max(depth, 0) / far
		local hidden = math.clamp(item.hidden + (if blocks then dt else -dt) * 5, 0, 1)
		if hidden ~= item.hidden then
			item.hidden = hidden
			item.part.LocalTransparencyModifier = hidden
			fading = true
		end
	end
	cleared = if fading then nil else eye
end

-- Fin de l'exercice : plus de matériel, pieds libres et au sol, taille normale.
function ExerciseFx.stop()
	drop()
	ExerciseFx.calm()
	hung, palms = nil, nil
	if grown then
		raise(grown, 0, 0)
		resize(grown, 1)
		grown = nil
	end
	if turning then
		turning:Disconnect()
		turning = nil
	end
	for _, item in decor do
		item.part.LocalTransparencyModifier = 0
	end
	table.clear(decor)
	cleared = nil
	for _, instance in planted do
		instance:Destroy()
	end
	table.clear(planted)
	for _, joint in freed do
		joint.LimitsEnabled = true
	end
	table.clear(freed)
end

-- Milieu des deux mains, vu du corps.
local function between(left: BasePart, right: BasePart, root: BasePart): CFrame
	return CFrame.new(root.CFrame:PointToObjectSpace((left.Position + right.Position) / 2))
end

local function feet(character: Model): Vector3?
	local root = character:FindFirstChild("HumanoidRootPart")
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if root and root:IsA("BasePart") and humanoid then
		local down = humanoid.HipHeight + root.Size.Y / 2 + (if palms then lifted else 0) -- pompes : le sol reste le vrai
		return root.Position - Vector3.new(0, down - LIFT, 0)
	end
	return nil
end

-- Bras tendus, où sont ses mains et son bassin (tractions : milieu de la boucle) ou le dessous de ses mains (pompes : début).
-- Mesuré sur lui : la longueur des bras change d'un avatar à l'autre. À appeler avant hold ; attend deux images.
function ExerciseFx.measure(character: Model, theme: string, track: AnimationTrack)
	local left, right = character:FindFirstChild("LeftHand"), character:FindFirstChild("RightHand")
	local root, waist = character:FindFirstChild("HumanoidRootPart"), character:FindFirstChild("LowerTorso")
	if
		not (left and left:IsA("BasePart") and right and right:IsA("BasePart"))
		or not (root and root:IsA("BasePart") and waist and waist:IsA("BasePart"))
	then
		return
	end
	track:AdjustSpeed(0)
	track.TimePosition = if onBack(theme) then 0 else track.Length / 2
	RunService.RenderStepped:Wait()
	RunService.RenderStepped:Wait()
	if grown ~= character then
		return -- arrêté pendant l'attente
	end
	local size = character:GetScale()
	local ground = feet(character)
	if onBack(theme) then
		if ground then
			survey(ground)
			palms = (math.min(bottom(left), bottom(right)) - ground.Y + LIFT) / size
		end
		return
	end
	hung = {
		hands = between(left, right, root).Position / size,
		waist = root.CFrame:PointToObjectSpace(waist.Position) / size,
	}
end

-- Hauteur des pieds pour que la charge pendue touche tout juste le sol, bras tendus.
local function clearance(load: Model, waist: Vector3, root: BasePart, humanoid: Humanoid): number
	local box, size = load:GetBoundingBox()
	local below = size.Y / 2 - (load.PrimaryPart :: BasePart).CFrame:PointToObjectSpace(box.Position).Y
	return math.max(0, below - waist.Y - humanoid.HipHeight - root.Size.Y / 2)
end

-- Objet plus grand que l'arène : le personnage monte sur un rocher, et ce que l'objet traverserait disparaît du décor.
local function tower(character: Model, theme: string, tier: number)
	local giant = Config.Training.Free.Giant[theme]
	if not giant or tier < giant.Tier then
		raise(character, 0, 0)
		return
	end
	raise(character, giant.Height, 0)
	local top = feet(character)
	local stone = source("Forest", 9) -- pierre nue à la base plate : retournée, son dessus est plat
	local mesh = stone and stone:FindFirstChildWhichIsA("MeshPart")
	if top and mesh then
		local made = mesh:Clone()
		made.Name = "Rocher"
		made.Size = Vector3.new(40, 34, 38) -- une butte : la moitié du bas est sous le sol
		made.CFrame = CFrame.new(top - Vector3.new(0, LIFT + made.Size.Y / 2, 0)) * CFrame.Angles(math.pi, 0, 0)
		made.Material = Enum.Material.Basalt
		made.Color = Color3.fromHex("6b5054")
		made.Anchored = true
		made.CanCollide, made.CanTouch, made.CanQuery = false, false, false
		made.Parent = workspace
		rock = made
	end
	local arena = workspace:FindFirstChild("Arena")
	home = arena and arena:FindFirstChild("Decor")
	for _, item in (if home then home:GetChildren() else {}) :: { Instance } do
		-- Ses boules (feu et médaillon) n'ont pas de nom.
		local hide = item:IsA("Part") and item.Shape == Enum.PartType.Ball and item.Size.X < 9
		for _, name in giant.Hide do
			hide = hide or item.Name:sub(1, #name) == name
		end
		if hide then
			table.insert(away, item)
			item.Parent = nil
		end
	end
end

-- Pompes : où poser la pierre, vu du corps ; au milieu du dos, à sa surface.
local function back(torso: BasePart, root: BasePart, size: number): CFrame
	return CFrame.new(root.CFrame:PointToObjectSpace(torso.CFrame * Vector3.new(0, -0.3 * size, torso.Size.Z / 2)))
end

-- Barre tenue à deux mains : elle suit leur milieu à chaque image, mais reste droite comme le corps. Les poignets, eux,
-- tournent : ils feraient basculer les plus grands poids (90 studs) jusque dans le sol.
-- Tractions (après measure) : la barre ne bouge pas, c'est la charge qui suit le bassin.
-- Pompes (après measure) : la pierre suit le dos, toujours droite elle aussi.
function ExerciseFx.hold(character: Model, theme: string, tier: number)
	drop()
	local left, right = character:FindFirstChild("LeftHand"), character:FindFirstChild("RightHand")
	local root = character:FindFirstChild("HumanoidRootPart")
	if not (left and left:IsA("BasePart") and right and right:IsA("BasePart") and root and root:IsA("BasePart")) then
		return -- pas un R15 complet : l'exercice continue sans matériel
	end
	local model, step = ExerciseFx.build(theme, tier)
	local grip = model.PrimaryPart :: BasePart
	local rest, size = hung, character:GetScale()
	local humanoid, torso = character:FindFirstChildOfClass("Humanoid"), character:FindFirstChild("LowerTorso")
	local load, belt = ExerciseFx.load(model), nil :: Weld?
	local spine = if onBack(theme) then character:FindFirstChild("UpperTorso") else nil
	local function place(): CFrame
		if spine and spine:IsA("BasePart") then
			return back(spine, root, size)
		end
		return between(left, right, root)
	end
	local at = place()
	local wide = 0
	if spine then
		local reach, rise = ExerciseFx.reach(theme, tier)
		raise(character, -(palms or 0) * size, rise * LOOK_UP)
		wide = reach / 2
	end
	if load and rest and humanoid then
		at = CFrame.new(rest.hands * size)
		local height = clearance(load, rest.waist * size, root, humanoid)
		raise(character, height, -height * LOOK)
	elseif not spine then
		tower(character, theme, tier)
	end
	model:PivotTo(root.CFrame * at)
	local held = Instance.new("Weld")
	held.Part0, held.Part1 = root, grip
	held.C0 = at
	held.Parent = grip
	if load and rest and humanoid then
		local slung = Instance.new("Weld")
		slung.Part0, slung.Part1 = root, load.PrimaryPart
		slung.C0 = CFrame.new(rest.waist * size)
		load:PivotTo(root.CFrame * slung.C0)
		slung.Parent = load.PrimaryPart
		belt = slung
	end
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") then
			p.Anchored = false
			p.Massless = true
			p.CanCollide = false
			p.CanTouch = false
			p.CanQuery = false
			local base = if load and belt and p:IsDescendantOf(load) then load.PrimaryPart :: BasePart else grip
			if p ~= base then
				local weld = Instance.new("WeldConstraint")
				weld.Part0, weld.Part1 = base, p
				weld.Parent = p
			end
		end
	end
	local line = Instance.new("Highlight")
	line.OutlineColor = Cartoon.INK
	line.FillColor = WHITE
	line.FillTransparency = 1
	line.DepthMode = Enum.HighlightDepthMode.Occluded
	line.Parent = model
	contour = line
	model.Name = "Materiel"
	model.Parent = workspace -- pas dans le personnage : sa teinte de bonus ne doit pas couvrir l'haltère
	gear = model
	animate = function(dt)
		if belt and torso and torso:IsA("BasePart") then
			belt.C0 = CFrame.new(root.CFrame:PointToObjectSpace(torso.Position))
		else
			held.C0 = place()
		end
		if spine then
			clearView(root.Position, wide, dt)
		end
		if step then
			step(dt)
		end
	end
	if not turning then
		turning = RunService.RenderStepped:Connect(function(dt)
			if animate then
				animate(dt)
			end
		end)
	end
end

-- Pieds collés au sol là où ils sont : l'animation est faite pour un personnage standard ; avec des jambes plus longues ou
-- plus courtes, ils glisseraient et décolleraient. À appeler une fois le personnage en position, debout.
function ExerciseFx.plant(character: Model)
	local root, humanoid = character:FindFirstChild("HumanoidRootPart"), character:FindFirstChildOfClass("Humanoid")
	local ground = feet(character)
	if not (root and root:IsA("BasePart") and humanoid and ground) then
		return
	end
	-- IKControl respecte les limites des articulations de Roblox (hanche à 40°) : trop serrées pour un squat.
	for _, joint in character:GetDescendants() do
		if joint:IsA("BallSocketConstraint") and joint.LimitsEnabled then
			local limb = joint.Parent
			if limb and (limb.Name:find("Leg") or limb.Name:find("Foot")) then
				joint.LimitsEnabled = false
				table.insert(freed, joint)
			end
		end
	end
	for _, side in { "Left", "Right" } do
		local foot = character:FindFirstChild(side .. "Foot")
		local thigh = character:FindFirstChild(side .. "UpperLeg")
		if not (foot and foot:IsA("BasePart") and thigh) then
			continue
		end
		local at = Vector3.new(foot.Position.X, ground.Y - LIFT + foot.Size.Y / 2, foot.Position.Z)
		local target = Instance.new("Attachment")
		target.Name = "Appui" .. side
		target.Parent = root
		local out = math.rad(if side == "Left" then 12 else -12) -- pointes un peu ouvertes
		target.WorldCFrame = CFrame.new(at) * root.CFrame.Rotation * CFrame.Angles(0, out, 0)
		local ik = Instance.new("IKControl")
		ik.Name = "Appui" .. side
		ik.Type = Enum.IKControlType.Transform
		ik.ChainRoot = thigh
		ik.EndEffector = foot
		ik.Target = target
		ik.SmoothTime = 0
		ik.Parent = humanoid
		table.insert(planted, target)
		table.insert(planted, ik)
	end
end

-- Image de lumière à plat sur le sol ; `reach` : rayon en studs.
local function decal(
	at: Vector3,
	sheet: ExerciseGear.Sheet,
	color: Color3,
	reach: number,
	clear: number
): (Part, ImageLabel)
	local holder = Instance.new("Part")
	holder.Name = "Lumiere"
	holder.Anchored = true
	holder.CanCollide = false
	holder.CanTouch = false
	holder.CanQuery = false
	holder.Transparency = 1
	holder.Size = Vector3.new(reach * 2, 0.05, reach * 2)
	holder.Position = at
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Top
	gui.LightInfluence = 0
	gui.Brightness = 1.5
	gui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	gui.CanvasSize = Vector2.new(512, 512)
	gui.Parent = holder
	local image = ExerciseGear.sprite(gui, sheet, FULL, color, clear, 1)
	holder.Parent = workspace
	return holder, image
end

-- Onde de lumière qui s'ouvre au sol.
local function ring(at: Vector3, color: Color3, reach: number, duration: number)
	local holder, image = decal(at, ExerciseGear.RING, color, reach, 0)
	image.Size = UDim2.fromScale(0.15, 0.15)
	image.Rotation = math.random(0, 360)
	local info = TweenInfo.new(duration, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
	TweenService:Create(image, info, { Size = FULL, ImageTransparency = 1 }):Play()
	Debris:AddItem(holder, duration)
end

-- Pièce invisible qui porte un émetteur, le temps que ses particules s'éteignent.
local function spot(at: Vector3, size: Vector3, life: number): Part
	local holder = Instance.new("Part")
	holder.Name = "Souffle"
	holder.Anchored = true
	holder.CanCollide = false
	holder.CanTouch = false
	holder.CanQuery = false
	holder.Transparency = 1
	holder.Size = size
	holder.Position = at
	holder.Parent = workspace
	Debris:AddItem(holder, life)
	return holder
end

-- Nuages de poussière cernés de noir, qui filent vers `way` (ou tout autour, à plat).
local function dust(at: Vector3, count: number, color: Color3, size: number, speed: number, way: Vector3?)
	local holder = spot(at, Vector3.one * 0.1, 1)
	if way then
		holder.CFrame = CFrame.lookAlong(at, way)
	end
	local e = Instance.new("ParticleEmitter")
	e.Enabled = false
	e.Texture = ExerciseGear.CLOUD
	e.FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4
	e.FlipbookMode = Enum.ParticleFlipbookMode.OneShot
	e.Color = ColorSequence.new(color)
	e.LightInfluence = 0
	e.Size = NumberSequence.new(size * 0.7, size * 1.2)
	e.Lifetime = NumberRange.new(0.4, 0.65)
	e.Speed = NumberRange.new(speed * 0.6, speed)
	e.Drag = 5
	e.Rotation = NumberRange.new(-20, 20)
	e.EmissionDirection = if way then Enum.NormalId.Front else Enum.NormalId.Top
	e.SpreadAngle = if way then Vector2.new(22, 22) else Vector2.new(84, 84)
	e.Parent = holder
	e:Emit(count)
end

ExerciseFx.dust = dust -- aussi sous les mascottes (Controllers/PerfectParty)

-- Gouttes de sueur qui giclent de sa tête et retombent.
local function sweat(character: Model, count: number)
	local head = character:FindFirstChild("Head")
	if not (head and head:IsA("BasePart")) then
		return
	end
	local e = Instance.new("ParticleEmitter")
	e.Enabled = false
	e.Texture = ExerciseGear.SWEAT
	e.Color = ColorSequence.new(Color3.fromHex("8fe3ff"))
	e.LightInfluence = 0
	e.Size = NumberSequence.new(0.55, 0.35)
	e.Lifetime = NumberRange.new(0.5, 0.7)
	e.Speed = NumberRange.new(7, 11)
	e.Acceleration = Vector3.new(0, -34, 0)
	e.SpreadAngle = Vector2.new(55, 55)
	e.Parent = head
	e:Emit(count)
	Debris:AddItem(e, 0.8)
end

-- Gerbes de peinture (art/haltere/Peinture.png) : posées par le code dans une pièce ou sur le personnage.
local function brush(parent: Instance, color: Color3, size: number, life: number, rate: number): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Texture = ExerciseGear.PAINT
	e.FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4
	e.FlipbookMode = Enum.ParticleFlipbookMode.OneShot
	e.Color = ColorSequence.new(color)
	e.LightInfluence = 0
	e.Brightness = 1.35
	e.Rate = rate
	e.Enabled = rate > 0
	e.Lifetime = NumberRange.new(life * 0.8, life * 1.2)
	e.Speed = NumberRange.new(0.5, 2)
	e.EmissionDirection = Enum.NormalId.Top
	e.Size = NumberSequence.new(size * 0.8, size * 1.15)
	e.Parent = parent
	return e
end

-- L'explosion d'un bouton touché : éclair blanc au sol, colonne de peinture blanche, nuages soufflés tout autour.
local function blast(at: Vector3, power: number)
	local disc, image = decal(at, ExerciseGear.GLOW, WHITE, 11 * power, 0)
	TweenService:Create(image, TweenInfo.new(0.5), { ImageTransparency = 1 }):Play()
	Debris:AddItem(disc, 0.5)
	ring(at, WHITE, 12 * power, 0.7)
	local column = brush(spot(at + Vector3.new(0, 4, 0), Vector3.new(2, 0.1, 2), 1), WHITE, 10 * power, 0.35, 0)
	column.ZOffset = -2
	column:Emit(2)
	for i = 1, 10 do
		local angle = i / 10 * math.pi * 2
		local way = Vector3.new(math.cos(angle), 0.12, math.sin(angle))
		dust(at + way * 2 + Vector3.new(0, 0.8, 0), 1, WHITE, 3.4 * power, 30 * power, way)
	end
end

-- Début d'un bonus (orbe touché) ou de la furie : il prend la couleur, la peinture monte derrière lui.
function ExerciseFx.blaze(character: Model, fury: boolean, power: number)
	ExerciseFx.calm()
	local root, at = character:FindFirstChild("HumanoidRootPart"), feet(character)
	if not (root and root:IsA("BasePart") and at) then
		return
	end
	local color = if fury then FURY else BONUS
	blast(at, power)
	Camera.kick(if fury then 10 else 7)
	Sounds.tuned("Blast", 1, true)
	local light = Instance.new("Highlight")
	light.FillColor = color
	light.FillTransparency = 0
	light.OutlineTransparency = 1
	light.DepthMode = Enum.HighlightDepthMode.Occluded
	light.Parent = character
	TweenService:Create(light, TweenInfo.new(0.4), { FillTransparency = 0.35 }):Play()
	tint = light
	local size = root.Size.Y / 2
	local inner = if fury then Cartoon.YELLOW[1] else Cartoon.VIOLET[1]
	for i, layer in { { size = 8.5, color = color }, { size = 6, color = inner } } do
		local tall = layer.size * size * (if fury then 1.25 else 1)
		local foot = Instance.new("Attachment") -- le pied des flammes, à 87 % de l'image, est posé au sol
		foot.Position = Vector3.new(0, at.Y - root.Position.Y + tall * 0.4, 0)
		foot.Parent = root
		table.insert(paint, foot)
		local e = brush(foot, layer.color, tall, 0.55, 9)
		e.ZOffset = -2.5 + i * 0.5 -- derrière lui, où que soit la caméra
		e:Emit(2)
		table.insert(paint, e)
	end
	local stars = Instance.new("ParticleEmitter")
	stars.Texture = ExerciseGear.STAR.image
	stars.Color = ColorSequence.new(WHITE, color:Lerp(WHITE, 0.5))
	stars.LightEmission = 0.8
	stars.LightInfluence = 0
	stars.Rate = 26
	stars.Lifetime = NumberRange.new(0.5, 0.9)
	stars.Speed = NumberRange.new(4, 11)
	stars.SpreadAngle = Vector2.new(180, 180)
	stars.Size = NumberSequence.new(0.9, 0)
	stars.Parent = root
	table.insert(paint, stars)
end

-- Haut du squat : l'haltère claque, ses pieds soufflent la poussière et il transpire. `boosted` : pendant un bonus.
function ExerciseFx.rep(character: Model, tier: number, boosted: boolean)
	local root, at, line = character:FindFirstChild("HumanoidRootPart"), feet(character), contour
	if not (root and root:IsA("BasePart") and at and line) then
		return
	end
	lifts += 1
	Sounds.tuned("Lift", 2 ^ (NOTES[lifts % #NOTES + 1] / 12))
	Camera.kick(if boosted then 2.4 else 0.8 + tier * 0.03)
	line.FillTransparency = if boosted then 0.15 else 0.6
	TweenService:Create(line, TweenInfo.new(0.22), { FillTransparency = 1 }):Play()
	local size = root.Size.Y / 2
	for _, way in { -1, 1 } do
		if hung then
			break -- pendu : pas de poussière sous ses pieds
		end
		local out = root.CFrame.RightVector * way + Vector3.new(0, 0.15, 0)
		local color = if boosted then WHITE else Color3.fromHex("fff3dc")
		dust(at + out * 1.6 * size + Vector3.new(0, 0.4, 0), if boosted then 2 else 1, color, 1.5 * size, 11, out)
	end
	sweat(character, if boosted then 6 else 2)
end

-- Nouvel haltère (l'écran : ExerciseGame.reveal).
function ExerciseFx.party(character: Model)
	local at = feet(character)
	if at then
		blast(at, 1.3)
		ring(at, Cartoon.YELLOW[1], 18, 1.1)
	end
end

return ExerciseFx
