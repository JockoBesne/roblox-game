--!strict
-- Caméra du joueur (issue #96 puis demandes de Paul), hub et partie.
-- - Zoom : à chaque apparition elle démarre dézoomée au maximum (voir toute l'arène, retour de Gwendal) ; la molette
--   rapproche jusqu'à la première personne (Config.Camera.MinZoom).
-- - Clic droit (PC) : un appui, la caméra suit la souris sans tenir de bouton ; un autre, elle se fige. Mode
--   « CameraToggle » de Roblox, réglé par le serveur (init.server.luau : le client n'a pas le droit).
-- - Sensibilité de la souris : celle du menu Réglages (Shared/Util/Settings.Mouse).
-- - Effets ponctuels, qui retombent seuls : le champ de vision s'ouvre au dash (Camera.kick, appelé par CharacterFx),
--   et la caméra suit la direction d'une figure (Camera.figure, appelé par Figures) : elle penche du côté d'une roue,
--   s'ouvre vers l'avant pour un saut. Rien en continu (un penché permanent donnait le mal de mer). Seul ce module
--   écrit FieldOfView.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.Config)
local Settings = require(script.Parent.Settings)

local Camera = {}

local player = Players.LocalPlayer
local settings = Config.Camera

local kick = 0 -- degrés de champ de vision ajoutés
local roll = 0 -- degrés de penché

local function zoomOut()
	-- Plancher du zoom au maximum un court instant (la caméra du nouveau personnage a le temps de se brancher),
	-- la caméra recule, puis on rend la main jusqu'à la première personne.
	player.CameraMinZoomDistance = player.CameraMaxZoomDistance
	task.wait(0.2)
	player.CameraMinZoomDistance = settings.MinZoom
end

-- Force des effets choisie dans le menu Réglages (0 : aucun, 1 : normal).
local strength = 1

-- Impulsion du champ de vision (degrés).
function Camera.kick(degrees: number)
	kick = math.min(kick + degrees * strength, settings.MaxKick)
end

-- Effet d'une figure partie dans `direction` (horizontale) : penché du côté où elle part, ouverture si elle va
-- vers l'avant de la caméra.
function Camera.figure(direction: Vector3)
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local side = direction:Dot(camera.CFrame.RightVector)
	local ahead = direction:Dot(camera.CFrame.LookVector)
	roll = -side * settings.FigureRoll * strength
	Camera.kick(settings.FigureKick * math.max(ahead, 0.3))
end

local function update(dt: number)
	local camera = workspace.CurrentCamera
	-- Caméra scriptée (cinématique) : on n'y touche pas, sinon le penché s'additionnerait image après image.
	if not camera or camera.CameraType ~= Enum.CameraType.Custom then
		return
	end
	local fade = math.exp(-dt * 3 / settings.KickFade)
	kick *= fade
	roll *= fade
	camera.FieldOfView = settings.Fov + kick
	local firstPerson = (camera.CFrame.Position - camera.Focus.Position).Magnitude < 1
	if not firstPerson then -- en première personne, un penché donnerait mal au cœur
		camera.CFrame *= CFrame.Angles(0, 0, math.rad(roll))
	end
end

function Camera.start()
	local function refresh()
		local chosen = Settings.get()
		strength = chosen.CameraFx
		UserInputService.MouseDeltaSensitivity = chosen.Mouse -- s'ajoute au réglage du menu de Roblox
	end
	refresh()
	Settings.changed.connect(refresh)
	player.CharacterAdded:Connect(zoomOut)
	if player.Character then
		task.spawn(zoomOut)
	end
	-- Juste après la caméra de Roblox : on ajuste ce qu'elle vient de calculer pour cette image.
	RunService:BindToRenderStep("DynamicCamera", Enum.RenderPriority.Camera.Value + 1, update)
end

return Camera
