--!strict
-- Caméra du joueur (issue #96 puis demandes de Paul), hub et partie.
-- - Zoom : à chaque apparition elle démarre dézoomée au maximum (voir toute l'arène, retour de Gwendal) ; la molette
--   rapproche jusqu'à la première personne (Config.Camera.MinZoom).
-- - Clic droit (PC) : un appui, la caméra suit la souris sans tenir de bouton ; un autre, elle se fige. Mode
--   « CameraToggle » de Roblox, réglé par le serveur (init.server.luau : le client n'a pas le droit).
-- - Sensibilité de la souris : celle du menu Réglages (Shared/Util/Settings.Mouse).
-- - Effets ponctuels, qui retombent seuls : un réglage par geste (MOVES, Camera.play, appelé par MoveFx et Jump), le champ
--   de vision qui s'ouvre d'un coup (Camera.kick), et la caméra qui suit la direction d'une figure (Camera.figure, appelé
--   par Figures) : elle penche du côté d'une roue, s'ouvre vers l'avant pour un saut. En l'air, elle suit la hauteur du
--   joueur avec un petit retard. Aucun penché permanent (il donnait le mal de mer), et jamais la direction choisie par le
--   joueur. Seul ce module écrit FieldOfView.

local Lighting = game:GetService("Lighting")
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

-- Effets d'un geste : valeur de pointe, puis montée, tenue et retour en secondes. Un nouvel effet part de la valeur en
-- cours : pas d'à-coup, pas de cumul.
--   fov : degrés ; back : recul (part de la distance) ; height : studs ; saturation, contrast, light : couleurs de
--   l'image ; shake : secousse (studs), le long de la direction du geste
type Curve = { number }
export type Move = "Jump" | "Salto" | "AirDash" | "Dash" | "Landing" | "FigureLand"
local MOVES: { [Move]: { [string]: Curve } } = {
	Jump = { fov = { 3, 0.08, 0.12, 0.26 } },
	Salto = { fov = { 3, 0.12, 0.18, 0.3 } },
	AirDash = {
		fov = { 7, 0.07, 0.09, 0.32 },
		back = { 0.26, 0.08, 0.13, 0.4 },
		saturation = { -0.8, 0, 0.085, 0.15 },
		contrast = { -0.18, 0, 0.085, 0.15 },
		light = { 0.1, 0, 0.085, 0.15 },
		shake = { 0.35, 0, 0, 0.16 },
	},
	Dash = { -- le dash en l'air en plus discret : il sert toutes les 3 secondes
		fov = { 6, 0.07, 0.08, 0.28 },
		back = { 0.13, 0.08, 0.09, 0.32 },
		saturation = { -0.4, 0, 0.06, 0.13 },
		contrast = { -0.09, 0, 0.06, 0.13 },
		shake = { 0.18, 0, 0, 0.14 },
	},
	Landing = { fov = { -3, 0.055, 0, 0.19 }, height = { -0.9, 0.055, 0.01, 0.2 } },
	FigureLand = { height = { -0.55, 0.06, 0.02, 0.22 }, shake = { 0.12, 0, 0, 0.13 } },
}
local LAG, GROUND_LAG, LAG_MAX = 0.11, 0.06, 1.3 -- retard vertical : en l'air, au sol (s), et au plus (studs)
local SHAKE_PERIOD = 0.11 -- secondes d'un aller-retour de la secousse

type Channel = { value: number, from: number, start: number, curve: Curve }
local channels: { [string]: Channel } = {}
for _, name in { "fov", "back", "height", "saturation", "contrast", "light", "shake" } do
	channels[name] = { value = 0, from = 0, start = -math.huge, curve = { 0, 0, 0, 0 } }
end
local shakeDirection = Vector3.zero
local lagY: number? = nil -- hauteur du joueur vue par la caméra
local tint = Instance.new("ColorCorrectionEffect")
tint.Name = "GestesCouleur"

local function zoomOut()
	-- Plancher du zoom au maximum un court instant (la caméra du nouveau personnage a le temps de se brancher),
	-- la caméra recule, puis on rend la main jusqu'à la première personne.
	player.CameraMinZoomDistance = player.CameraMaxZoomDistance
	task.wait(0.2)
	player.CameraMinZoomDistance = settings.MinZoom
end

-- Première personne imposée (Controllers/TribuneCamera) : zoom bloqué au plus près. Relâchée : dézoom complet.
local farthest: number? = nil
function Camera.firstPerson(on: boolean)
	if on then
		farthest = farthest or player.CameraMaxZoomDistance
		player.CameraMinZoomDistance = settings.MinZoom
		player.CameraMaxZoomDistance = settings.MinZoom
	elseif farthest then
		player.CameraMaxZoomDistance = farthest
		farthest = nil
		task.spawn(zoomOut)
	end
end

Camera.zoomOut = zoomOut -- aussi au début du tuto (Controllers/Tutorial)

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

-- Effet d'un geste (MOVES). `scale` : force ; `direction` : sens de la secousse.
function Camera.play(name: Move, scale: number?, direction: Vector3?)
	shakeDirection = direction or shakeDirection
	for channel, curve in MOVES[name] do
		local c = channels[channel]
		c.from = c.value
		c.start = os.clock()
		c.curve = { curve[1] * (scale or 1), curve[2], curve[3], curve[4] }
	end
end

local function advance(c: Channel, now: number)
	local peak, rise, hold, fall = c.curve[1], c.curve[2], c.curve[3], c.curve[4]
	local t = now - c.start
	if t < rise then
		c.value = c.from + (peak - c.from) * (1 - (1 - t / rise) ^ 3)
	elseif t < rise + hold then
		c.value = peak
	elseif t < rise + hold + fall then
		local k = (t - rise - hold) / fall
		c.value = peak * (1 - k * k * (3 - 2 * k))
	else
		c.value = 0
	end
end

local function reset()
	for _, c in channels do
		c.value, c.start = 0, -math.huge
	end
	lagY = nil
	tint.Enabled = false
end

-- Effets des gestes, par-dessus la caméra de Roblox. `distance` : entre la caméra et le joueur.
local function updateMoves(dt: number, camera: Camera, distance: number)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not (root and root:IsA("BasePart") and humanoid and humanoid.Health > 0) then
		reset()
		return
	end
	local now = os.clock()
	for _, c in channels do
		advance(c, now)
	end
	camera.FieldOfView = math.clamp(camera.FieldOfView + channels.fov.value * strength, 50, 90)
	tint.Saturation = channels.saturation.value * strength
	tint.Contrast = channels.contrast.value * strength
	tint.Brightness = channels.light.value * strength
	tint.Enabled = tint.Saturation ~= 0 or tint.Contrast ~= 0 or tint.Brightness ~= 0
	local y = root.Position.Y
	local behind = lagY or y
	local delay = if humanoid.FloorMaterial == Enum.Material.Air then LAG else GROUND_LAG
	behind += (y - behind) * (1 - math.exp(-dt / delay))
	behind = math.clamp(behind, y - LAG_MAX, y + LAG_MAX)
	lagY = behind
	if distance < 2 then
		return -- première personne : la caméra ne bouge pas toute seule
	end
	local offset = Vector3.new(0, behind - y + channels.height.value, 0)
		- camera.CFrame.LookVector * distance * channels.back.value
	local shake = channels.shake
	if shake.value ~= 0 then -- sinon start peut valoir -inf : sinus invalide, caméra perdue
		offset += shakeDirection * shake.value * math.sin((now - shake.start) * 2 * math.pi / SHAKE_PERIOD)
	end
	camera.CFrame += offset * strength
end

local function update(dt: number)
	local camera = workspace.CurrentCamera
	-- Caméra scriptée (cinématique) : on n'y touche pas, sinon le penché s'additionnerait image après image.
	if not camera or camera.CameraType ~= Enum.CameraType.Custom then
		reset()
		return
	end
	local fade = math.exp(-dt * 3 / settings.KickFade)
	kick *= fade
	roll *= fade
	camera.FieldOfView = settings.Fov + kick
	local distance = (camera.CFrame.Position - camera.Focus.Position).Magnitude
	if distance >= 1 then -- en première personne, un penché donnerait mal au cœur
		camera.CFrame *= CFrame.Angles(0, 0, math.rad(roll))
	end
	updateMoves(dt, camera, distance)
end

function Camera.start()
	tint.Enabled = false
	tint.Parent = Lighting
	player.CharacterAdded:Connect(reset)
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
