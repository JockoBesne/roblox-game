--!strict
-- Arène libre (#224) : le matériel tenu par le personnage et les effets autour de lui, style dessin animé. Appelé par
-- Controllers/ExerciseView ; affichage seulement, visible du joueur seul (il est seul dans son arène).
-- - Au repos : l'haltère cerné de noir, une petite secousse et des éclats à chaque levée.
-- - Bonus (orbe touché) et furie : le personnage prend la couleur, une gerbe de peinture monte derrière lui.
-- Matériel : ReplicatedStorage.Assets.Training.<Theme>.T0 à T59 (contrat de Chêne, un Model dont le PrimaryPart est
-- « Grip »). S'il manque un palier, le dernier modèle en dessous ; sans aucun modèle, Controllers/ExerciseGear.

local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Camera = require(script.Parent.Camera)
local Cartoon = require(script.Parent.Cartoon)
local ExerciseGear = require(script.Parent.ExerciseGear)
local Sounds = require(script.Parent.Sounds)

local LIFT = 0.06 -- studs : les effets au sol, juste au-dessus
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
local paint: { ParticleEmitter } = {}
local turning: RBXScriptConnection? = nil
local grown: Model? = nil -- personnage agrandi
local planted: { Instance } = {} -- appuis des pieds
local freed: { BallSocketConstraint } = {} -- articulations des jambes sans leurs limites, à rendre à la fin

local function build(theme: string, tier: number): (Model, ((number) -> ())?)
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local training = assets and assets:FindFirstChild("Training")
	local folder = training and training:FindFirstChild(theme)
	for n = tier, 0, -1 do
		local made = folder and folder:FindFirstChild(`T{n}`)
		if made and made:IsA("Model") and made.PrimaryPart then
			return made:Clone(), nil
		end
	end
	return ExerciseGear.build(tier)
end

local function drop()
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
		emitter.Enabled = false
		Debris:AddItem(emitter, 1.2)
	end
	table.clear(paint)
end

-- Fin de l'exercice : plus de matériel, pieds libres, taille normale.
function ExerciseFx.stop()
	drop()
	ExerciseFx.calm()
	if grown then
		resize(grown, 1)
		grown = nil
	end
	if turning then
		turning:Disconnect()
		turning = nil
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

-- Milieu des deux mains, axe de l'une à l'autre, tourné comme la main droite.
local function between(left: BasePart, right: BasePart): CFrame
	local x = (right.Position - left.Position).Unit
	local z = x:Cross(right.CFrame.UpVector).Unit
	return CFrame.fromMatrix((left.Position + right.Position) / 2, x, z:Cross(x), z)
end

-- Barre tenue à deux mains : soudée à la main droite (aucun retard), et l'autre bout recalé sur la gauche à chaque image.
function ExerciseFx.hold(character: Model, theme: string, tier: number)
	drop()
	local left, right = character:FindFirstChild("LeftHand"), character:FindFirstChild("RightHand")
	if not (left and left:IsA("BasePart") and right and right:IsA("BasePart")) then
		return -- pas un R15 complet : l'exercice continue sans matériel
	end
	local model, step = build(theme, tier)
	local grip = model.PrimaryPart :: BasePart
	model:PivotTo(between(left, right))
	local held = Instance.new("Weld")
	held.Part0, held.Part1 = right, grip
	held.C0 = right.CFrame:ToObjectSpace(grip.CFrame)
	held.Parent = grip
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") then
			p.Anchored = false
			p.Massless = true
			p.CanCollide = false
			p.CanTouch = false
			p.CanQuery = false
			if p ~= grip then
				local weld = Instance.new("WeldConstraint")
				weld.Part0, weld.Part1 = grip, p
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
		held.C0 = right.CFrame:ToObjectSpace(between(left, right))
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

-- Gerbes de peinture (art/haltere/Peinture.png) : posées par le code dans une pièce ou sur le personnage.
local function brush(parent: Instance, color: Color3, size: number, life: number, rate: number): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Texture = ExerciseGear.PAINT
	e.FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4
	e.FlipbookMode = Enum.ParticleFlipbookMode.OneShot
	e.Color = ColorSequence.new(color)
	e.LightInfluence = 0
	e.Rate = rate
	e.Enabled = rate > 0
	e.Lifetime = NumberRange.new(life * 0.8, life * 1.2)
	e.Speed = NumberRange.new(0.5, 2)
	e.EmissionDirection = Enum.NormalId.Top
	e.Size = NumberSequence.new(size * 0.8, size * 1.15)
	e.Transparency = NumberSequence.new(0.1, 0.35)
	e.Parent = parent
	return e
end

local function spot(at: Vector3, size: Vector3, life: number): Part
	local holder = Instance.new("Part")
	holder.Name = "Peinture"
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

-- L'explosion d'un orbe touché : éclair blanc au sol, colonne qui monte, traînées blanches tout autour.
local function blast(at: Vector3, power: number)
	local disc, image = decal(at, ExerciseGear.GLOW, WHITE, 11 * power, 0)
	TweenService:Create(image, TweenInfo.new(0.5), { ImageTransparency = 1 }):Play()
	Debris:AddItem(disc, 0.5)
	ring(at, WHITE, 12 * power, 0.7)
	local column = brush(spot(at + Vector3.new(0, 4, 0), Vector3.new(2, 0.1, 2), 1), WHITE, 10 * power, 0.35, 0)
	column.LightEmission = 0.4
	column.ZOffset = -2
	column:Emit(2)
	for i = 1, 8 do
		local angle = i / 8 * math.pi * 2
		local out = Vector3.new(math.cos(angle), 0, math.sin(angle)) * 7 * power
		local streak = brush(spot(at + out + Vector3.new(0, 2, 0), Vector3.one * 0.1, 1.2), WHITE, 3.6 * power, 0.6, 0)
		streak.LightEmission = 0.3
		streak:Emit(1)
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
	Sounds.play("Blast")
	local light = Instance.new("Highlight")
	light.FillColor = color
	light.FillTransparency = 0
	light.OutlineTransparency = 1
	light.DepthMode = Enum.HighlightDepthMode.Occluded
	light.Parent = character
	TweenService:Create(light, TweenInfo.new(0.4), { FillTransparency = 0.35 }):Play()
	tint = light
	local size = root.Size.Y / 2
	for i, layer in { { 8.5, 0 }, { 6, 0.35 } } do
		local e = brush(root, color:Lerp(WHITE, layer[2]), layer[1] * size * (if fury then 1.25 else 1), 0.55, 9)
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

-- Haut de la levée : l'haltère claque et perd quelques éclats de sa matière. `boosted` : pendant un bonus.
function ExerciseFx.rep(tier: number, boosted: boolean)
	local grip, line = gear and gear.PrimaryPart, contour
	if not (grip and line) then
		return
	end
	lifts += 1
	Sounds.play("Lift", 2 ^ (NOTES[lifts % #NOTES + 1] / 12))
	Camera.kick(if boosted then 2.4 else 0.8 + tier * 0.03)
	line.FillTransparency = if boosted then 0.15 else 0.6
	TweenService:Create(line, TweenInfo.new(0.22), { FillTransparency = 1 }):Play()
	local color = ExerciseGear.colors(tier)[2]
	for _, way in { -1, 1 } do
		local at = (grip.CFrame * CFrame.new(way * (grip.Size.X / 2 - 1.2), 0.8, 0)).Position
		puff(at, if boosted then 7 else 3, color:Lerp(WHITE, if boosted then 0.5 else 0.15), 0.8, 12, 0, 0.45)
	end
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
