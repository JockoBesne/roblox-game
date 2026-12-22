--!strict
-- Cinématique d'arrivée dans une arène, côté affichage : la caméra survole l'arène en plongée, puis descend se placer
-- derrière le joueur.
-- - Lobby (1re arène) : survol tant que le serveur attend le groupe (Systems/Round), descente pendant « Prêt… » ;
-- - Reveal (arènes suivantes) : court survol, puis descente avant la vague.
-- Toute autre phase rend la caméra aussitôt : jamais de tirs pendant la cinématique.
-- La caméra de Roblox tourne toujours en dessous (pas de CameraType Scriptable) et on écrit par-dessus : elle repart de
-- la direction où on la laisse. En Scriptable, elle se recalait d'un coup derrière le personnage à la fin.
-- Réglage « Effets de caméra » à 0 : pas de cinématique.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local Settings = require(script.Parent.Settings)

local Cinematic = { Place = "Match" } -- partie seulement (Shared/Bootstrap)

-- Survol, en studs depuis le centre du sol. Mesuré dans les 5 arènes : devant les tribunes, sous les chauves-souris
-- de l'Inferno et les anneaux de Néon. À revérifier si on change le décor en hauteur.
local RADIUS = 40
local HEIGHT = 36
local SPEED = math.rad(10) -- par seconde
local LEAD = math.rad(90) -- départ d'un quart de tour avant le joueur : la descente finit de tourner vers lui
local DIVE = 2 -- secondes de descente (moins que Config.Round.StartingDuration)
local TILT = math.rad(35) -- plongée à l'arrivée : la caméra passe au-dessus de la tribune derrière le joueur
local STEP = "ArenaCinematic"

local player = Players.LocalPlayer
local lastPhase: any = nil
local active = false
local startedAt = 0
local diveAt = 0
local startAngle = 0
local zoom = 0 -- distance de la caméra au joueur à la fin

local function center(): Vector3
	local arena = workspace:FindFirstChild("Arena")
	local floor = arena and arena:FindFirstChild("Floor")
	return if floor and floor:IsA("BasePart") then floor.Position else Vector3.zero
end

-- Point que suit la caméra de Roblox (la tête), depuis le centre de l'arène.
local function headOffset(): Vector3?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root.Position + Vector3.new(0, 1.5, 0) - center() else nil
end

local function stop()
	active = false
	RunService:UnbindFromRenderStep(STEP)
end

local function update()
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local now = os.clock()
	local angle = startAngle + (now - startedAt) * SPEED
	local radius, height, look = RADIUS, HEIGHT, Vector3.zero
	local progress = math.clamp((now - diveAt) / DIVE, 0, 1)
	local head = headOffset()
	if progress > 0 and head then
		-- Descente en spirale (angle, rayon et hauteur séparés) : on ne quitte jamais l'arène des yeux.
		local alpha = TweenService:GetValue(progress, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
		local turn = (math.atan2(head.Z, head.X) - angle + math.pi) % (2 * math.pi) - math.pi -- par le plus court
		angle += turn * alpha
		radius = math.lerp(radius, Vector2.new(head.X, head.Z).Magnitude + zoom * math.cos(TILT), alpha)
		height = math.lerp(height, head.Y + zoom * math.sin(TILT), alpha)
		look = look:Lerp(head, alpha)
	end
	local middle = center()
	local position = middle + Vector3.new(math.cos(angle) * radius, height, math.sin(angle) * radius)
	camera.CFrame = CFrame.lookAt(position, middle + look)
	if progress >= 1 then
		stop()
	end
end

-- Survol, puis descente dans `orbit` secondes (math.huge : quand la phase Starting arrive).
local function begin(orbit: number, finalZoom: number)
	if active or Settings.get().CameraFx == 0 then
		return
	end
	active = true
	startedAt = os.clock()
	diveAt = startedAt + orbit
	zoom = math.max(finalZoom, 5) -- 1re personne : on s'arrête juste derrière la tête
	local head = headOffset() or Vector3.zero
	startAngle = math.atan2(head.Z, head.X) - LEAD
	RunService:BindToRenderStep(STEP, Enum.RenderPriority.Camera.Value + 2, update) -- après Controllers/Camera (+ 1)
end

local function onRoundChanged()
	local phase = ReplicatedStorage:GetAttribute("Phase")
	if phase == lastPhase then
		return
	end
	lastPhase = phase
	if phase == "Lobby" then
		begin(math.huge, player.CameraMaxZoomDistance) -- la Coupe commence dézoomée (Controllers/Camera)
	elseif phase == "Starting" then
		diveAt = os.clock()
	elseif phase == "Reveal" then
		local camera = workspace.CurrentCamera
		local current = (camera.CFrame.Position - camera.Focus.Position).Magnitude -- le joueur retrouve son zoom
		begin(Config.Round.RevealDuration - DIVE - 0.5, current)
	elseif active then
		stop()
	end
end

function Cinematic.start()
	ReplicatedStorage:GetAttributeChangedSignal("EndsAt"):Connect(onRoundChanged)
	onRoundChanged() -- arrivée pendant l'attente du groupe : le survol commence tout de suite
end

return Cinematic
