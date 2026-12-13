--!strict
-- Changement d'arène (issue #72), côté affichage. Le serveur aspire les personnages et change d'arène ; ici :
-- - Transition : un trou noir s'ouvre au-dessus de l'arène et tourne, puis l'écran passe au noir ;
-- - Reveal : l'écran se rallume sur la nouvelle arène et son nom s'affiche en grand.
-- Visuel : ReplicatedStorage.Assets.BlackHole (Model, ~30 studs, fait par le graphiste), sinon une sphère noire.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Players = game:GetService("Players")

local Config = require(ReplicatedStorage.Shared.Config)
local Texts = require(ReplicatedStorage.Shared.Texts)
local Announcer = require(script.Parent.Announcer)

local Transition = { Place = "Match" } -- partie seulement (Shared/Bootstrap)

local SIZE = 30 -- diamètre du trou noir ouvert, en studs
local SPIN = 2 -- tours par seconde

local hole: Model? = nil
local spin: RBXScriptConnection? = nil
local curtain: Frame? = nil
local lastPhase: string? = nil

local function phase(): string
	local value = ReplicatedStorage:GetAttribute("Phase")
	return if typeof(value) == "string" then value else "Lobby"
end

-- Écran noir, sous les annonces (DisplayOrder 30) pour que le nom de l'arène passe devant.
local function getCurtain(): Frame
	if curtain then
		return curtain
	end
	local gui = Instance.new("ScreenGui")
	gui.Name = "Transition"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 25
	local frame = Instance.new("Frame")
	frame.Size = UDim2.fromScale(1, 1)
	frame.BackgroundColor3 = Color3.new(0, 0, 0)
	frame.BackgroundTransparency = 1
	frame.BorderSizePixel = 0
	frame.Parent = gui
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	curtain = frame
	return frame
end

local function fade(to: number, duration: number, delay: number?)
	local info = TweenInfo.new(duration, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, 0, false, delay or 0)
	TweenService:Create(getCurtain(), info, { BackgroundTransparency = to }):Play()
end

local function makeHole(): Model
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local template = assets and assets:FindFirstChild("BlackHole")
	if template and template:IsA("Model") then
		return template:Clone()
	end
	local model = Instance.new("Model")
	local core = Instance.new("Part")
	core.Shape = Enum.PartType.Ball
	core.Size = Vector3.one * SIZE
	core.Color = Color3.new(0, 0, 0)
	core.Material = Enum.Material.SmoothPlastic
	local ring = Instance.new("Part")
	ring.Shape = Enum.PartType.Cylinder
	ring.Size = Vector3.new(0.2, SIZE * 1.3, SIZE * 1.3)
	ring.Color = Color3.fromRGB(150, 70, 255)
	ring.Material = Enum.Material.Neon
	ring.Transparency = 0.65
	ring.CFrame = CFrame.Angles(0, 0, math.rad(90)) -- anneau à plat autour de la sphère
	for _, part in { ring, core } do
		part.Anchored = true
		part.CanCollide = false
		part.CanTouch = false
		part.CanQuery = false
		part.CastShadow = false
		part.Parent = model
	end
	model.PrimaryPart = core
	return model
end

local function removeHole()
	if spin then
		spin:Disconnect()
		spin = nil
	end
	if hole then
		hole:Destroy()
		hole = nil
	end
end

local function openHole()
	removeHole()
	local arena = workspace:FindFirstChild("Arena")
	local floor = arena and arena:FindFirstChild("Floor")
	local center = if floor and floor:IsA("BasePart") then floor.Position else Vector3.zero
	local at = CFrame.new(center + Vector3.new(0, Config.Arena.BlackHoleHeight, 0))
	local model = makeHole()
	model:ScaleTo(0.01)
	model:PivotTo(at)
	model.Parent = workspace
	hole = model
	local opened = os.clock()
	local growTime = Config.Round.TransitionDuration * 0.4
	spin = RunService.RenderStepped:Connect(function()
		local t = os.clock() - opened
		model:ScaleTo(math.max(0.01, math.min(1, t / growTime)))
		model:PivotTo(at * CFrame.Angles(0, t * SPIN * 2 * math.pi, 0))
	end)
end

local function onRoundChanged()
	local current = phase()
	if current == lastPhase then
		return
	end
	lastPhase = current
	local t = Config.Round.TransitionDuration
	if current == "Transition" then
		openHole()
		fade(0, t * 0.3, t * 0.7) -- noir à la fin de l'aspiration
	elseif current == "Reveal" then
		removeHole()
		getCurtain().BackgroundTransparency = 0
		fade(1, 1, 0.3) -- le temps que la nouvelle arène arrive
		local theme = Config.Arena.Order[ReplicatedStorage:GetAttribute("Arena") :: number] or ""
		local name = Texts.ArenaNames[theme]
		if name then
			Announcer.show(name, Config.Round.RevealDuration * 0.6)
		end
	else
		removeHole()
		if curtain and curtain.BackgroundTransparency < 1 then
			fade(1, 0.5)
		end
	end
end

function Transition.start()
	ReplicatedStorage:GetAttributeChangedSignal("EndsAt"):Connect(onRoundChanged)
	lastPhase = phase() -- arrivée en cours de route : pas d'effet rejoué
end

return Transition
