--!strict
-- Couronne et projecteur du dernier survivant (Systems/Crown).
-- - Attribut Crown d'un joueur : couronne dorée posée sur sa tête (créée ici, chez chaque client) ;
-- - ReplicatedStorage LastSurvivor : annonce, lumière un peu plus basse (les balles doivent rester bien visibles)
--   et colonne de lumière qui suit le survivant.

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Texts = require(ReplicatedStorage.Shared.Texts)
local Announcer = require(script.Parent.Announcer)
local Sounds = require(script.Parent.Sounds)

local GOLD = Color3.fromRGB(255, 196, 40)
local RUBY = Color3.fromRGB(255, 60, 90)
local WARM = Color3.fromRGB(255, 238, 190)
local DIM = -0.14 -- luminosité retirée au reste de l'arène
local HEIGHT = 40 -- studs : haut de la colonne de lumière

local Crown = {}

local function part(size: Vector3, color: Color3, material: Enum.Material): Part
	local p = Instance.new("Part")
	p.Size, p.Color, p.Material = size, color, material
	p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow, p.Massless = false, false, false, false, true
	return p
end

local function sparks(parent: Instance, rate: number, speed: NumberRange, size: number): ParticleEmitter
	local emitter = Instance.new("ParticleEmitter")
	emitter.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	emitter.Color = ColorSequence.new(WARM, GOLD)
	emitter.LightEmission, emitter.LightInfluence = 1, 0
	emitter.Rate, emitter.Speed = rate, speed
	emitter.Lifetime = NumberRange.new(0.7, 1.4)
	emitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.2, size),
		NumberSequenceKeypoint.new(1, 0),
	})
	emitter.Rotation = NumberRange.new(0, 360)
	emitter.Parent = parent
	return emitter
end

local function build(head: BasePart): Model
	local model = Instance.new("Model")
	model.Name = "CrownFx"
	local base = CFrame.new(0, head.Size.Y / 2 + 0.45, 0)
	local function add(size: Vector3, color: Color3, material: Enum.Material, offset: CFrame)
		local piece = part(size, color, material)
		piece.CFrame = head.CFrame * offset
		local joint = Instance.new("WeldConstraint")
		joint.Part0, joint.Part1 = head, piece
		joint.Parent = piece
		piece.Parent = model
	end
	local glow = Instance.new("PointLight")
	glow.Color, glow.Range, glow.Brightness = GOLD, 9, 2
	glow.Parent = head
	glow.Name = "CrownGlow"
	local shine = Instance.new("Attachment")
	shine.Name = "CrownShine"
	shine.Position = base.Position + Vector3.new(0, 0.4, 0)
	shine.Parent = head
	sparks(shine, 5, NumberRange.new(0.3, 1.2), 0.35).Parent = shine
	for i = 1, 8 do
		local side = base * CFrame.Angles(0, i * math.pi / 4, 0) * CFrame.new(0, 0, -0.62)
		add(Vector3.new(0.56, 0.36, 0.14), GOLD, Enum.Material.Metal, side)
		add(Vector3.new(0.18, 0.46, 0.14), GOLD, Enum.Material.Metal, side * CFrame.new(0, 0.38, 0))
		add(Vector3.one * 0.2, if i % 2 == 0 then WARM else RUBY, Enum.Material.Neon, side * CFrame.new(0, 0.66, 0))
	end
	return model
end

local function refresh(player: Player)
	local character = player.Character
	local head = character and character:FindFirstChild("Head")
	if not character or not head or not head:IsA("BasePart") then
		return
	end
	local old = character:FindFirstChild("CrownFx")
	if player:GetAttribute("Crown") ~= true then
		if old then
			old:Destroy()
			for _, name in { "CrownGlow", "CrownShine" } do
				local extra = head:FindFirstChild(name)
				if extra then
					extra:Destroy()
				end
			end
		end
	elseif not old then
		build(head).Parent = character
	end
end

local function watch(player: Player)
	player:GetAttributeChangedSignal("Crown"):Connect(function()
		refresh(player)
	end)
	local function arrived(character: Model)
		if character:WaitForChild("Head", 10) then
			refresh(player)
		end
	end
	player.CharacterAdded:Connect(arrived)
	if player.Character then
		task.spawn(arrived, player.Character)
	end
end

local spot: { Instance } = {}
local follow: RBXScriptConnection? = nil

local function lightsOff()
	if follow then
		follow:Disconnect()
		follow = nil
	end
	for _, instance in spot do
		instance:Destroy()
	end
	table.clear(spot)
end

local function glowPart(size: Vector3, color: Color3): Part
	local p = part(size, color, Enum.Material.Neon)
	p.Anchored = true
	p.Parent = workspace
	table.insert(spot, p)
	return p
end

-- Anneau de segments au sol : placé à chaque image (rayon et angle libres).
local function ring(count: number, color: Color3): { Part }
	local segments = {}
	for i = 1, count do
		segments[i] = glowPart(Vector3.new(1, 0.12, 0.3), color)
	end
	return segments
end

local function place(segments: { Part }, center: Vector3, radius: number, turn: number, fade: number)
	local length = 2 * math.pi * radius / #segments * 0.6
	for i, segment in segments do
		segment.Size = Vector3.new(length, 0.12, 0.3)
		segment.CFrame = CFrame.new(center)
			* CFrame.Angles(0, turn + i * 2 * math.pi / #segments, 0)
			* CFrame.new(0, 0, radius)
		segment.Transparency = fade
	end
end

local function column(anchor: Part, color: Color3, top: number, bottom: number, fade: number): Beam
	local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
	a0.Position, a1.Position = Vector3.new(0, HEIGHT, 0), Vector3.new(0, -3, 0)
	a0.Parent, a1.Parent = anchor, anchor
	local beam = Instance.new("Beam")
	beam.Attachment0, beam.Attachment1 = a0, a1
	beam.Width0, beam.Width1 = top * 5, bottom * 3 -- large à la frappe, puis se resserre
	beam.FaceCamera, beam.LightEmission, beam.LightInfluence = true, 1, 0
	beam.Color = ColorSequence.new(color)
	beam.Transparency = NumberSequence.new({ -- s'efface au sol, sans bord net
		NumberSequenceKeypoint.new(0, fade),
		NumberSequenceKeypoint.new(0.75, fade),
		NumberSequenceKeypoint.new(1, 1),
	})
	beam.Parent = anchor
	TweenService:Create(beam, TweenInfo.new(0.6, Enum.EasingStyle.Quint), { Width0 = top, Width1 = bottom }):Play()
	return beam
end

local function lightsOn(player: Player)
	local shade = Instance.new("ColorCorrectionEffect")
	shade.Brightness, shade.TintColor = 0.35, WARM -- éclair
	shade.Parent = Lighting
	table.insert(spot, shade)
	TweenService:Create(shade, TweenInfo.new(0.7, Enum.EasingStyle.Quad), {
		Brightness = DIM,
		Contrast = 0.12,
		TintColor = Color3.new(1, 1, 1),
	}):Play()

	local anchor = glowPart(Vector3.one * 0.2, WARM)
	anchor.Transparency = 1
	column(anchor, GOLD, 4, 9, 0.6) -- halo
	column(anchor, WARM, 0.8, 3, 0.35) -- cœur
	local streaks = column(anchor, WARM, 3, 3, 0.1) -- éclats qui montent dans la colonne
	streaks.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	streaks.TextureMode, streaks.TextureLength, streaks.TextureSpeed = Enum.TextureMode.Wrap, 5, -0.8
	local light = Instance.new("PointLight")
	light.Color, light.Range, light.Brightness = GOLD, 22, 1.5
	light.Parent = anchor
	local rise = sparks(anchor, 22, NumberRange.new(4, 9), 0.7)
	rise.EmissionDirection = Enum.NormalId.Top
	rise.SpreadAngle = Vector2.new(25, 25)
	local burst = sparks(anchor, 0, NumberRange.new(14, 30), 1.3)
	burst.SpreadAngle, burst.Drag = Vector2.new(180, 180), 4
	task.defer(burst.Emit, burst, 60)

	local inner, outer, wave = ring(12, GOLD), ring(18, WARM), ring(24, GOLD)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local born = os.clock()
	follow = RunService.RenderStepped:Connect(function()
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if not character or not root or not root:IsA("BasePart") then
			return
		end
		anchor.CFrame = CFrame.new(root.Position)
		params.FilterDescendantsInstances = { character, table.unpack(spot) }
		local hit = workspace:Raycast(root.Position, Vector3.new(0, -30, 0), params)
		local floor = if hit then hit.Position + Vector3.new(0, 0.1, 0) else root.Position - Vector3.new(0, 3, 0)
		local age = os.clock() - born
		place(inner, floor, 3, age * 1.6, 0.1)
		place(outer, floor, 4.4 + 0.25 * math.sin(age * 3), -age, 0.45)
		-- Onde de choc : deux fois à l'apparition, puis éteinte.
		local t = age / 0.7
		place(wave, floor, 2 + 22 * (t % 1), 0, if t < 2 then t % 1 else 1)
	end)
end

local function onSurvivorChanged()
	lightsOff()
	local id = ReplicatedStorage:GetAttribute("LastSurvivor")
	local survivor = if typeof(id) == "number" and id ~= 0 then Players:GetPlayerByUserId(id) else nil
	if survivor then
		if survivor == Players.LocalPlayer then -- les autres voient sa lumière, sans phrase à l'écran
			Announcer.show(Texts.LastSurvivor)
			Sounds.play("LastOne")
		end
		lightsOn(survivor)
	end
end

function Crown.start()
	Players.PlayerAdded:Connect(watch)
	for _, player in Players:GetPlayers() do
		watch(player)
	end
	ReplicatedStorage:GetAttributeChangedSignal("LastSurvivor"):Connect(onSurvivorChanged)
	onSurvivorChanged()
end

return Crown
