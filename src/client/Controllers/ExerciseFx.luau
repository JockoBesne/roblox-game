--!strict
-- Arène libre (#224) : le matériel tenu par le personnage et les effets de chaque répétition. Appelé par
-- Controllers/ExerciseView ; affichage seulement, visible du joueur seul (il est seul dans son arène).
-- Matériel : ReplicatedStorage.Assets.Training.<Theme>.T0 à T5 (contrat de Chêne, un Model dont le PrimaryPart est
-- « Grip »). Tant qu'il n'existe pas, une barre provisoire dont la couleur change à chaque palier.

local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Sounds = require(script.Parent.Sounds)

-- Barre provisoire : couleur et matière par palier.
local LOOKS: { { color: Color3, material: Enum.Material } } = {
	{ color = Color3.fromRGB(70, 74, 86), material = Enum.Material.Metal },
	{ color = Color3.fromRGB(52, 132, 235), material = Enum.Material.SmoothPlastic },
	{ color = Color3.fromRGB(60, 200, 110), material = Enum.Material.SmoothPlastic },
	{ color = Color3.fromRGB(255, 120, 60), material = Enum.Material.SmoothPlastic },
	{ color = Color3.fromRGB(255, 200, 60), material = Enum.Material.Foil },
	{ color = Color3.fromRGB(190, 90, 255), material = Enum.Material.Neon },
}
local NOTES = { 1, 1.125, 1.25, 1.5 } -- quatre notes qui montent, puis on recommence
local RING_EVERY = 10 -- répétitions entre deux anneaux
local LIFT = 0.06 -- studs : les effets au sol, juste au-dessus
local GOLD = Color3.fromRGB(255, 214, 92)

local ExerciseFx = {}

local gear: Model? = nil
local planted: { Instance } = {} -- appuis des pieds
local freed: { BallSocketConstraint } = {} -- articulations des jambes sans leurs limites, à rendre à la fin

local function part(parent: Instance, name: string, shape: Enum.PartType, size: Vector3, cframe: CFrame): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Shape = shape
	p.Size = size
	p.CFrame = cframe
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.CastShadow = true
	p.Parent = parent
	return p
end

local function placeholder(tier: number): Model
	local look = LOOKS[tier + 1]
	local model = Instance.new("Model")
	local bar = part(model, "Grip", Enum.PartType.Cylinder, Vector3.new(6.4, 0.2, 0.2), CFrame.identity)
	bar.Color = Color3.fromRGB(200, 205, 215)
	bar.Material = Enum.Material.Metal
	for _, side in { -1, 1 } do
		for i, diameter in { 2.4, 1.8 } do
			local at = CFrame.new(side * (2.35 + (i - 1) * 0.32), 0, 0)
			local disc = part(model, "Disc", Enum.PartType.Cylinder, Vector3.new(0.3, diameter, diameter), at)
			disc.Color = if i == 1 then look.color else look.color:Lerp(Color3.new(1, 1, 1), 0.25)
			disc.Material = look.material
		end
		local cap = CFrame.new(side * 2.95, 0, 0)
		part(model, "Cap", Enum.PartType.Cylinder, Vector3.new(0.16, 0.45, 0.45), cap).Color = bar.Color
	end
	model.PrimaryPart = bar
	return model
end

local function build(theme: string, tier: number): Model
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local training = assets and assets:FindFirstChild("Training")
	local folder = training and training:FindFirstChild(theme)
	local made = folder and folder:FindFirstChild(`T{tier}`)
	if made and made:IsA("Model") and made.PrimaryPart then
		return made:Clone()
	end
	return placeholder(tier)
end

local function drop()
	if gear then
		gear:Destroy()
		gear = nil
	end
end

-- Fin de l'exercice : plus de matériel, pieds libres.
function ExerciseFx.stop()
	drop()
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
	local model = build(theme, tier)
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

-- Anneau de lumière plat qui s'ouvre au sol.
local function ring(at: Vector3, color: Color3, reach: number, duration: number)
	local holder = Instance.new("Part")
	holder.Name = "Anneau"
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
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 20
	gui.Parent = holder
	local circle = Instance.new("Frame")
	circle.AnchorPoint = Vector2.new(0.5, 0.5)
	circle.Position = UDim2.fromScale(0.5, 0.5)
	circle.Size = UDim2.fromScale(0.15, 0.15)
	circle.BackgroundTransparency = 1
	circle.Parent = gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = circle
	local stroke = Instance.new("UIStroke")
	stroke.Color = color
	stroke.Thickness = 7
	stroke.Transparency = 0.15
	stroke.Parent = circle
	holder.Parent = workspace
	local info = TweenInfo.new(duration, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
	TweenService:Create(circle, info, { Size = UDim2.fromScale(0.92, 0.92) }):Play()
	TweenService:Create(stroke, info, { Thickness = 0, Transparency = 1 }):Play()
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

-- Fin de la remontée. `reps` : le compte affiché.
function ExerciseFx.rep(character: Model, reps: number)
	Sounds.play("Rep", NOTES[(reps - 1) % #NOTES + 1])
	local at = feet(character)
	if at then
		puff(at, 5, Color3.fromRGB(225, 225, 230), 1.6, 5, 0, 0.7)
		if reps % RING_EVERY == 0 then
			ring(at, Color3.new(1, 1, 1), 7, 0.9)
		end
	end
	local grip = gear and gear.PrimaryPart
	if grip then
		for _, side in { -1, 1 } do
			puff((grip.CFrame * CFrame.new(side * 2.4, 0.9, 0)).Position, 2, GOLD, 0.7, 4, 1, 0.45)
		end
	end
end

-- Nouveau matériel : anneaux dorés et gerbe d'étincelles.
function ExerciseFx.party(character: Model)
	Sounds.play("Milestone")
	local at = feet(character)
	if not at then
		return
	end
	for i = 0, 2 do
		task.delay(i * 0.35, ring, at, GOLD, 9 + i * 2, 1.1)
	end
	puff(at + Vector3.new(0, 3, 0), 40, GOLD, 1.3, 26, 1, 1.4)
end

return ExerciseFx
