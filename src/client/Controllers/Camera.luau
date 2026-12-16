--!strict
-- Caméra du joueur (issue #96 puis demande de Paul), hub et partie.
-- - Zoom : à chaque apparition elle démarre dézoomée au maximum (voir toute l'arène, retour de Gwendal) ; la molette
--   rapproche jusqu'à la première personne (Config.Camera.MinZoom).
-- - Clic droit (PC) : un appui, la caméra suit la souris sans tenir de bouton ; un autre, elle se fige. Mode
--   « CameraToggle » de Roblox, réglé par le serveur (init.server.luau : le client n'a pas le droit).
-- - Dynamique : le champ de vision s'ouvre avec la vitesse (course, dash), une impulsion à chaque dash et chaque
--   esquive (Camera.kick, appelé par CharacterFx et Combo), et la caméra penche un peu dans les virages. Seul ce
--   module écrit FieldOfView : les effets passent par Camera.kick au lieu de le toucher eux-mêmes.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)

local Camera = {}

local player = Players.LocalPlayer
local settings = Config.Camera
local DASH_SPEED = Config.Dash.Distance / Config.Dash.Duration -- studs/s : vitesse pendant un dash

local kick = 0 -- degrés ajoutés, qui retombent seuls
local speedFov = 0 -- degrés ajoutés selon la vitesse, lissés
local roll = 0 -- radians, lissé

local function zoomOut()
	-- Plancher du zoom au maximum un court instant (la caméra du nouveau personnage a le temps de se brancher),
	-- la caméra recule, puis on rend la main jusqu'à la première personne.
	player.CameraMinZoomDistance = player.CameraMaxZoomDistance
	task.wait(0.2)
	player.CameraMinZoomDistance = settings.MinZoom
end

-- Impulsion du champ de vision (degrés), qui retombe en Config.Camera.KickFade s environ.
function Camera.kick(degrees: number)
	kick = math.min(kick + degrees, settings.MaxKick)
end

local function update(dt: number)
	local camera = workspace.CurrentCamera
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	-- Caméra scriptée (cinématique) : on n'y touche pas, sinon le penché s'additionnerait image après image.
	if
		not camera
		or camera.CameraType ~= Enum.CameraType.Custom
		or not root
		or not root:IsA("BasePart")
		or not humanoid
	then
		return
	end
	local velocity = root.AssemblyLinearVelocity
	local flat = Vector3.new(velocity.X, 0, velocity.Z)
	local walk = math.max(humanoid.WalkSpeed, 1) -- vitesse de marche réelle (bonus Pieds légers compris)

	-- Vitesse : rien en marchant, tout l'effet à la vitesse d'un dash.
	local fast = math.clamp((flat.Magnitude - walk) / math.max(DASH_SPEED - walk, 1), 0, 1)
	local smooth = 1 - math.exp(-settings.Smoothing * dt)
	speedFov += (fast * settings.SpeedFov - speedFov) * smooth
	kick *= math.exp(-dt * 3 / settings.KickFade)
	camera.FieldOfView = settings.Fov + speedFov + kick

	-- Penché : vitesse de côté par rapport à la caméra (pas en première personne : ça donnerait mal au cœur).
	local firstPerson = (camera.CFrame.Position - camera.Focus.Position).Magnitude < 1
	local side = if firstPerson then 0 else flat:Dot(camera.CFrame.RightVector) / walk
	local target = -math.clamp(side, -1, 1) * math.rad(settings.Roll)
	roll += (target - roll) * smooth
	camera.CFrame *= CFrame.Angles(0, 0, roll)
end

function Camera.start()
	player.CharacterAdded:Connect(zoomOut)
	if player.Character then
		task.spawn(zoomOut)
	end
	-- Juste après la caméra de Roblox : on ajuste ce qu'elle vient de calculer pour cette image.
	RunService:BindToRenderStep("DynamicCamera", Enum.RenderPriority.Camera.Value + 1, update)
end

return Camera
