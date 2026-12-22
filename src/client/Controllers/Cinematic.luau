--!strict
-- Cinématique d'arrivée dans une arène, côté affichage : la caméra survole l'arène en plongée, puis descend se placer
-- derrière le joueur.
-- - Lobby (1re arène) : survol tant que le serveur attend le groupe (Systems/Round), descente pendant « Prêt… » ;
-- - Reveal (arènes suivantes) : court survol, puis descente avant la vague.
-- Retardataire (arrivé après FlyoverEndsAt, ou en cours de Coupe) : pas de cinématique d'arrivée.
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

-- Survol, en studs depuis le centre du sol : distance, hauteur et point regardé. `facing` : direction de départ fixe ;
-- sans elle, un quart de tour avant le joueur (LEAD). Mesuré dans les 5 arènes (rien de traversé, descente comprise) :
-- à revérifier si on change le décor en hauteur.
type Shot = { radius: number, height: number, look: Vector3, facing: number? }
local DEFAULT: Shot = { radius = 40, height = 36, look = Vector3.zero }
-- Plans larges, par thème : le décor en entier sans montrer le vide autour.
local WIDE: { [string]: Shot } = {
	Gladiator = { radius = 80, height = 60, look = Vector3.new(0, 10, 0) },
	-- Face au vampire (il est vers +Z), assez bas pour que le bord du cratère cache le vide.
	Inferno = { radius = 75, height = 28, look = Vector3.new(0, 15, 20), facing = math.rad(-102) },
}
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
local shot = DEFAULT
local turn = 0 -- angle qui reste à tourner vers le joueur
local head: Vector3? = nil -- dernière position connue de la tête, depuis le centre de l'arène

local function center(): Vector3
	local arena = workspace:FindFirstChild("Arena")
	local floor = arena and arena:FindFirstChild("Floor")
	return if floor and floor:IsA("BasePart") then floor.Position else Vector3.zero
end

-- Point que suit la caméra de Roblox. Sans personnage (réapparition), on garde le dernier connu.
local function trackHead()
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		head = root.Position + Vector3.new(0, 1.5, 0) - center()
	end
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
	local radius, height, look = shot.radius, shot.height, shot.look
	local progress = math.clamp((now - diveAt) / DIVE, 0, 1)
	trackHead()
	if progress > 0 and head then
		-- Descente en spirale (angle, rayon et hauteur séparés) : on ne quitte jamais l'arène des yeux.
		-- Zoom : celui que Roblox vient de calculer (la molette marche aussi pendant le survol) ; 1re personne : on
		-- s'arrête juste derrière la tête.
		local zoom = math.max((camera.CFrame.Position - camera.Focus.Position).Magnitude, 5)
		local alpha = TweenService:GetValue(progress, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
		-- Par le plus court, puis toujours dans le même sens (sinon demi-tour d'un coup en passant à l'opposé).
		local gap = math.atan2(head.Z, head.X) - angle - turn
		turn += (gap + math.pi) % (2 * math.pi) - math.pi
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
local function begin(orbit: number)
	if active or Settings.get().CameraFx == 0 then
		return
	end
	active = true
	startedAt = os.clock()
	diveAt = startedAt + orbit
	turn = 0
	trackHead()
	shot = WIDE[Config.Arena.Order[ReplicatedStorage:GetAttribute("Arena") :: number] or ""] or DEFAULT
	startAngle = shot.facing or (if head then math.atan2(head.Z, head.X) else 0) - LEAD
	RunService:BindToRenderStep(STEP, Enum.RenderPriority.Camera.Value + 2, update) -- après Controllers/Camera (+ 1)
end

local function isLate(): boolean
	local endsAt = ReplicatedStorage:GetAttribute("FlyoverEndsAt")
	return typeof(endsAt) == "number" and workspace:GetServerTimeNow() >= endsAt
end

local function onRoundChanged()
	local phase = ReplicatedStorage:GetAttribute("Phase")
	local previous = lastPhase
	if phase == previous then
		return
	end
	lastPhase = phase
	if phase == "Lobby" and not isLate() then
		begin(math.huge)
	elseif phase == "Starting" then
		diveAt = os.clock()
	elseif phase == "Reveal" and previous ~= nil then
		begin(Config.Round.RevealDuration - DIVE - 0.5)
	elseif active then
		stop()
	end
end

function Cinematic.start()
	Settings.changed.connect(function()
		if active and Settings.get().CameraFx == 0 then
			stop() -- réglages chargés (ou changés) après le début du survol
		end
	end)
	ReplicatedStorage:GetAttributeChangedSignal("EndsAt"):Connect(onRoundChanged)
	onRoundChanged() -- arrivée pendant l'attente du groupe : le survol commence tout de suite
end

return Cinematic
