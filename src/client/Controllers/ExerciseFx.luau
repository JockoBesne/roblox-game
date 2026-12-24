--!strict
-- Arène libre (#224) : le matériel tenu par le personnage et les effets de chaque répétition. Appelé par
-- Controllers/ExerciseView ; affichage seulement, visible du joueur seul (il est seul dans son arène).
-- Matériel : ReplicatedStorage.Assets.Training.<Theme>.T0 à T59 (contrat de Chêne, un Model dont le PrimaryPart est
-- « Grip »). Tant qu'il n'existe pas, un haltère provisoire (Controllers/ExerciseGear).

local Debris = game:GetService("Debris")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Camera = require(script.Parent.Camera)
local ExerciseGear = require(script.Parent.ExerciseGear)
local Sounds = require(script.Parent.Sounds)

local RING_EVERY = 10 -- répétitions entre deux ondes au sol avec le premier haltère ; à chaque répétition avec les derniers
local VEIL = 160 -- studs
local LIFT = 0.06 -- studs : les effets au sol, juste au-dessus
local GOLD = Color3.fromRGB(255, 214, 92)

local FULL = UDim2.fromScale(1, 1)
local WHITE = Color3.new(1, 1, 1)

local ExerciseFx = {}

type Aura = { gui: BillboardGui, scale: UIScale, turns: { [ImageLabel]: number }, ground: Part }

local gear: Model? = nil
local animate: ((number) -> ())? = nil
local bloom: BloomEffect? = nil
local aura: Aura? = nil
local veil: BillboardGui? = nil
local flames: { ParticleEmitter } = {} -- mode furie
local turning: RBXScriptConnection? = nil
local grown: Model? = nil -- personnage agrandi
local planted: { Instance } = {} -- appuis des pieds
local freed: { BallSocketConstraint } = {} -- articulations des jambes sans leurs limites, à rendre à la fin

local function build(theme: string, tier: number): (Model, ((number) -> ())?)
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local training = assets and assets:FindFirstChild("Training")
	local folder = training and training:FindFirstChild(theme)
	local made = folder and folder:FindFirstChild(`T{tier}`)
	if made and made:IsA("Model") and made.PrimaryPart then
		return made:Clone(), nil
	end
	return ExerciseGear.build(tier)
end

local function drop()
	if gear then
		gear:Destroy()
		gear = nil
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

-- Fin de l'exercice : plus de matériel, pieds libres, taille normale.
function ExerciseFx.stop()
	drop()
	if grown then
		resize(grown, 1)
		grown = nil
	end
	for _, fire in flames do
		fire:Destroy()
	end
	table.clear(flames)
	if turning then
		turning:Disconnect()
		turning = nil
	end
	if aura then
		aura.gui:Destroy()
		aura.ground:Destroy()
		aura = nil
	end
	if bloom then
		bloom:Destroy()
		bloom = nil
	end
	if veil then
		veil:Destroy()
		veil = nil
	end
	for _, instance in planted do
		instance:Destroy()
	end
	table.clear(planted)
	for _, joint in freed do
		joint.LimitsEnabled = true
	end
	table.clear(freed)
end

-- Barre posée sur le haut du dos, à la hauteur des mains : juste pour toutes les tailles de personnage. À appeler une fois
-- le personnage en position (les mains déjà levées).
function ExerciseFx.hold(character: Model, theme: string, tier: number)
	drop()
	local torso = character:FindFirstChild("UpperTorso")
	local left, right = character:FindFirstChild("LeftHand"), character:FindFirstChild("RightHand")
	if not (torso and torso:IsA("BasePart") and left and left:IsA("BasePart") and right and right:IsA("BasePart")) then
		return -- pas un R15 complet : l'exercice continue sans matériel
	end
	local model, step = build(theme, tier)
	local grip = model.PrimaryPart :: BasePart
	local hands = torso.CFrame:PointToObjectSpace((left.Position + right.Position) / 2)
	local behind = math.max(hands.Z, torso.Size.Z / 2 + 0.12)
	model:PivotTo(torso.CFrame * CFrame.new(0, hands.Y, behind))
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") then
			p.Anchored = false
			p.Massless = true
			p.CanCollide = false
			p.CanTouch = false
			p.CanQuery = false
			local weld = Instance.new("WeldConstraint")
			weld.Part0 = if p == grip then torso else grip
			weld.Part1 = p
			weld.Parent = p
		end
	end
	model.Name = "Materiel"
	model.Parent = character
	gear = model
	animate = step
end

local function feet(character: Model): Vector3?
	local root = character:FindFirstChild("HumanoidRootPart")
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if root and root:IsA("BasePart") and humanoid then
		return root.Position - Vector3.new(0, humanoid.HipHeight + root.Size.Y / 2 - LIFT, 0)
	end
	return nil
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

-- Un seul émetteur par effet, posé dans une pièce invisible le temps que ses particules s'éteignent.
local function puff(at: Vector3, count: number, color: Color3, size: number, speed: number, light: number, life: number)
	local holder = Instance.new("Part")
	holder.Name = "Souffle"
	holder.Anchored = true
	holder.CanCollide = false
	holder.CanTouch = false
	holder.CanQuery = false
	holder.Transparency = 1
	holder.Size = Vector3.new(1.6, 0.1, 1)
	holder.Position = at
	local emitter = Instance.new("ParticleEmitter")
	emitter.Enabled = false
	emitter.Texture = if light > 0
		then "rbxasset://textures/particles/sparkles_main.dds"
		else "rbxasset://textures/particles/smoke_main.dds"
	emitter.Color = ColorSequence.new(color)
	emitter.LightEmission = light
	emitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, size * 0.4),
		NumberSequenceKeypoint.new(1, if light > 0 then 0 else size),
	})
	emitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, if light > 0 then 0 else 0.7),
		NumberSequenceKeypoint.new(1, 1),
	})
	emitter.Lifetime = NumberRange.new(life * 0.6, life)
	emitter.Speed = NumberRange.new(speed * 0.5, speed)
	emitter.Drag = 4
	emitter.Rotation = NumberRange.new(0, 360)
	emitter.SpreadAngle = if light > 0 then Vector2.new(70, 70) else Vector2.new(85, 85)
	emitter.Parent = holder
	holder.Parent = workspace
	emitter:Emit(count)
	Debris:AddItem(holder, life + 0.2)
end

-- Voile sombre derrière lui, comme celui du tirage au sort : le ciel s'éteint, la scène ressort. Il s'efface vers le sol.
local function buildVeil(root: BasePart)
	local gui = Instance.new("BillboardGui")
	gui.Name = "Voile"
	gui.Adornee = root
	gui.Size = UDim2.fromScale(VEIL, VEIL)
	gui.StudsOffset = Vector3.new(0, 0, -5)
	gui.LightInfluence = 0
	gui.Parent = root
	local dark = Instance.new("Frame")
	dark.Size = FULL
	dark.BorderSizePixel = 0
	dark.BackgroundColor3 = Color3.fromRGB(14, 6, 34)
	dark.Parent = gui
	local shade = Instance.new("UIGradient")
	shade.Rotation = 90
	shade.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.25),
		NumberSequenceKeypoint.new(0.47, 0.3),
		NumberSequenceKeypoint.new(0.52, 1),
		NumberSequenceKeypoint.new(1, 1),
	})
	shade.Parent = dark
	veil = gui
end

-- Aura derrière le personnage, aux couleurs de l'haltère : halo, spirale et rayons dessinés, qui tournent doucement. Elle
-- s'efface en bas, avant de toucher le sol, où une tache de lumière prend le relais.
local function buildAura(root: BasePart, tier: number, fury: boolean, at: Vector3)
	if aura then
		aura.gui:Destroy()
		aura.ground:Destroy()
	end
	local pair = ExerciseGear.colors(tier)
	local reach = (if fury then 26 else 15) + tier * 0.16
	local gui = Instance.new("BillboardGui")
	gui.Name = "Aura"
	gui.Adornee = root
	gui.Size = UDim2.fromScale(reach, reach)
	gui.StudsOffset = Vector3.new(0, 1.5, -3) -- derrière lui, vu de la caméra
	gui.LightInfluence = 0
	gui.Brightness = 1.2
	gui.Parent = root
	local middle = Instance.new("Frame")
	middle.AnchorPoint = Vector2.new(0.5, 0.5)
	middle.Position = UDim2.fromScale(0.5, 0.5)
	middle.Size = FULL
	middle.BackgroundTransparency = 1
	middle.Parent = gui
	local scale = Instance.new("UIScale")
	scale.Parent = middle
	local fast = if fury then 4 else 1
	local size = UDim2.fromScale(0.8, 0.8)
	local spiral = ExerciseGear.sprite(middle, ExerciseGear.SPIRAL, size, pair[2]:Lerp(pair[1], 0.3), 0.55, 2)
	local rays = ExerciseGear.sprite(middle, ExerciseGear.RAYS, FULL, pair[1], if fury then 0 else 0.35, 3)
	local glow = ExerciseGear.sprite(middle, ExerciseGear.GLOW, size, pair[1]:Lerp(WHITE, 0.2), 0.1, 4)
	for _, image in { spiral, rays, glow } do
		ExerciseGear.fade(image, 0.5 + 2.4 / reach)
	end
	local ground = decal(at, ExerciseGear.GLOW, pair[1], 8 + tier * 0.05, 0.5)
	aura = {
		gui = gui,
		scale = scale,
		turns = { [spiral] = -22 * fast, [rays] = 9 * fast },
		ground = ground,
	}
end

local function buildFlames(character: Model, tier: number)
	local pair = ExerciseGear.colors(tier)
	for _, name in { "UpperTorso", "LowerTorso", "Head" } do
		local limb = character:FindFirstChild(name)
		if limb and limb:IsA("BasePart") then
			local fire = Instance.new("ParticleEmitter")
			fire.Texture = ExerciseGear.FLAME
			fire.FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4
			fire.FlipbookMode = Enum.ParticleFlipbookMode.OneShot
			fire.Color = ColorSequence.new(pair[1]:Lerp(WHITE, 0.4), pair[2])
			fire.LightEmission = 0.6
			fire.Brightness = 2
			fire.LightInfluence = 0
			fire.Rate = 14
			fire.Lifetime = NumberRange.new(0.4, 0.8)
			fire.Speed = NumberRange.new(2, 5)
			fire.SpreadAngle = Vector2.new(40, 40)
			fire.Acceleration = Vector3.new(0, 14, 0)
			fire.Rotation = NumberRange.new(-20, 20)
			fire.Size = NumberSequence.new(2.4, 4)
			fire.Transparency = NumberSequence.new(0.45, 1)
			fire.ZOffset = -1.5
			fire.Parent = limb
			table.insert(flames, fire)
		end
	end
end

local function clearFlames()
	for _, fire in flames do
		fire.Enabled = false
		Debris:AddItem(fire, 1)
	end
	table.clear(flames)
end

-- Allume l'aura du matériel, ou celle du mode furie.
function ExerciseFx.glow(character: Model, tier: number, fury: boolean)
	local root = character:FindFirstChild("HumanoidRootPart")
	if not (root and root:IsA("BasePart")) then
		return
	end
	if not veil then
		buildVeil(root)
	end
	if not bloom then
		-- Éclat doux sur tout ce qui brille, le temps de l'exercice.
		local soft = Instance.new("BloomEffect")
		soft.Intensity, soft.Size, soft.Threshold = 0.5, 36, 1.6
		soft.Parent = Lighting
		bloom = soft
	end
	buildAura(root, tier, fury, feet(character) or root.Position)
	clearFlames()
	if fury then
		buildFlames(character, tier)
	end
	if not turning then
		turning = RunService.RenderStepped:Connect(function(dt)
			if animate then
				animate(dt)
			end
			if aura then
				for image, speed in aura.turns do
					ExerciseGear.turn(image, speed * dt)
				end
			end
		end)
	end
end

-- Éclat sur l'haltère, à chaque répétition et à chaque orbe ; `clear` : 0 très fort, 1 invisible.
local function flashGear(clear: number)
	local model = gear
	if not model then
		return
	end
	local light = Instance.new("Highlight")
	light.FillColor = Color3.new(1, 1, 1)
	light.FillTransparency = clear
	light.OutlineTransparency = 1
	light.DepthMode = Enum.HighlightDepthMode.Occluded
	light.Parent = model
	TweenService:Create(light, TweenInfo.new(0.25), { FillTransparency = 1 }):Play()
	Debris:AddItem(light, 0.3)
end

-- Fin de la remontée. Plus l'haltère est gros, plus ça tape.
function ExerciseFx.rep(character: Model, reps: number, tier: number, fury: boolean)
	Camera.kick(if fury then 4 else 1.2 + tier * 0.05)
	flashGear(0.75)
	if aura then
		aura.scale.Scale = 1.2
		TweenService
			:Create(aura.scale, TweenInfo.new(1.2, Enum.EasingStyle.Sine, Enum.EasingDirection.Out), { Scale = 1 })
			:Play()
	end
	local at = feet(character)
	if at then
		local color = ExerciseGear.colors(tier)[1]
		puff(at, 6 + tier // 5, Color3.fromRGB(225, 225, 230), 1.6 + tier * 0.02, 7 + tier * 0.15, 0, 0.7)
		if fury or reps % math.max(1, RING_EVERY - tier // 6) == 0 then
			ring(at, color, 10 + tier * 0.1, 1.1)
		end
	end
end

-- L'énergie d'un orbe arrive sur l'haltère : il s'embrase d'un coup.
function ExerciseFx.charge(character: Model, tier: number)
	local grip = gear and gear.PrimaryPart
	local at = feet(character)
	if not (grip and at) then
		return
	end
	local color = ExerciseGear.colors(tier)[1]
	Sounds.exercise("Bass", tier)
	Camera.kick(7)
	flashGear(0)
	ring(at, color, 13 + tier * 0.1, 0.9)
	for _, way in { -1, 1 } do
		local spot = (grip.CFrame * CFrame.new(way * (grip.Size.X / 2 - 1), 0, 0)).Position
		puff(spot, 26, color, 1.3 + tier * 0.02, 20 + tier * 0.2, 1, 1)
	end
end

-- Nouvel haltère : ondes et gerbe d'étincelles au sol (l'écran : ExerciseGame.reveal).
function ExerciseFx.party(character: Model, tier: number)
	local at = feet(character)
	if not at then
		return
	end
	local color = ExerciseGear.colors(tier)[1]
	for i = 0, 2 do
		task.delay(i * 0.25, ring, at, if i == 1 then GOLD else color, 14 + i * 4, 1.3)
	end
	puff(at + Vector3.new(0, 3, 0), 60, color, 1.8, 40, 1, 1.6)
end

return ExerciseFx
