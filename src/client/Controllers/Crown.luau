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

local GOLD = Color3.fromRGB(255, 196, 40)
local RUBY = Color3.fromRGB(255, 60, 90)
local WARM = Color3.fromRGB(255, 238, 190)
local DIM = -0.1 -- luminosité retirée au reste de l'arène
local HEIGHT = 40 -- studs : haut de la colonne de lumière

local Crown = {}

local function part(size: Vector3, color: Color3, material: Enum.Material): Part
	local p = Instance.new("Part")
	p.Size, p.Color, p.Material = size, color, material
	p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow, p.Massless = false, false, false, false, true
	return p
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
	for i = 1, 8 do
		local side = base * CFrame.Angles(0, i * math.pi / 4, 0) * CFrame.new(0, 0, -0.55)
		add(Vector3.new(0.5, 0.3, 0.12), GOLD, Enum.Material.Metal, side)
		add(Vector3.new(0.16, 0.36, 0.12), GOLD, Enum.Material.Metal, side * CFrame.new(0, 0.3, 0))
		add(Vector3.one * 0.16, if i % 2 == 0 then WARM else RUBY, Enum.Material.Neon, side * CFrame.new(0, 0.52, 0))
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

local function lightsOn(player: Player)
	local shade = Instance.new("ColorCorrectionEffect")
	shade.Parent = Lighting
	TweenService:Create(shade, TweenInfo.new(0.8), { Brightness = DIM }):Play()

	local anchor = part(Vector3.one * 0.2, WARM, Enum.Material.Neon)
	anchor.Anchored, anchor.Transparency = true, 1
	local top, bottom = Instance.new("Attachment"), Instance.new("Attachment")
	top.Position, bottom.Position = Vector3.new(0, HEIGHT, 0), Vector3.new(0, -3, 0)
	top.Parent, bottom.Parent = anchor, anchor
	local beam = Instance.new("Beam")
	beam.Attachment0, beam.Attachment1 = top, bottom
	beam.Width0, beam.Width1 = 2, 8
	beam.FaceCamera, beam.LightEmission, beam.LightInfluence = true, 1, 0
	beam.Color = ColorSequence.new(WARM)
	beam.Transparency = NumberSequence.new(0.65, 0.9)
	beam.Parent = anchor
	local light = Instance.new("PointLight")
	light.Color, light.Range, light.Brightness = WARM, 14, 1.5
	light.Parent = anchor
	anchor.Parent = workspace

	spot = { shade, anchor }
	follow = RunService.RenderStepped:Connect(function()
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then
			anchor.CFrame = CFrame.new(root.Position)
		end
	end)
end

local function onSurvivorChanged()
	lightsOff()
	local id = ReplicatedStorage:GetAttribute("LastSurvivor")
	local survivor = if typeof(id) == "number" and id ~= 0 then Players:GetPlayerByUserId(id) else nil
	if survivor then
		Announcer.show(Texts.LastSurvivor)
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
