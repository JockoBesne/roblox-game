--!strict
-- Changement d'arène (issue #72), côté affichage. Le serveur aspire les personnages et change d'arène ; ici :
-- - Transition : un trou noir s'ouvre au-dessus de l'arène et avale tout le monde (Controllers/BlackHole) ;
-- - Reveal : l'écran s'ouvre en rond sur la nouvelle arène et son nom se joue en grand (Controllers/ArenaTitle) pendant
--   le survol de la caméra (Controllers/Cinematic) ;
-- - 1re arène (Lobby) : pas de trou noir, seulement le nom pendant le survol d'arrivée.

local ContentProvider = game:GetService("ContentProvider")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Players = game:GetService("Players")

local Config = require(ReplicatedStorage.Shared.Config)
local Texts = require(ReplicatedStorage.Shared.Texts)
local ArenaTitle = require(script.Parent.ArenaTitle)
local Arenas = require(script.Parent.Arenas)
local BlackHole = require(script.Parent.BlackHole)
local Music = require(script.Parent.Music)
local PortalWindow = require(script.Parent.PortalWindow)
local Sounds = require(script.Parent.Sounds)

local Transition = { Place = "Match" } -- partie seulement (Shared/Bootstrap)

-- Anneau d'énergie de la planche des portails (Controllers/PortalWindow) : il suit le bord de l'ouverture.
local RING_CELL, RING_AT, RING_RADIUS = 512, Vector2.new(0, 512), 0.43 -- rayon de l'anneau, en part de la case
local IRIS_FOR = 0.9 -- secondes pour que l'écran s'ouvre sur la nouvelle arène

-- Nom de la 1re arène : durée, et temps restant avant « Prêt… » en dessous duquel on ne le montre plus (retardataire).
local FIRST_FOR, FIRST_MIN = 4.8, 2.5

local closeHole: (() -> ())? = nil
local curtain: Frame? = nil
local fading: Tween? = nil -- fondu en cours ou programmé
local lastPhase: string? = nil
local greeted = false

local function phase(): string
	local value = ReplicatedStorage:GetAttribute("Phase")
	return if typeof(value) == "string" then value else "Lobby"
end

-- Écran noir, sous le nom de l'arène (DisplayOrder 30), qui passe devant.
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
	local tween = TweenService:Create(getCurtain(), info, { BackgroundTransparency = to })
	fading = tween
	tween:Play()
end

local function theme(): string
	return Config.Arena.Order[ReplicatedStorage:GetAttribute("Arena") :: number] or ""
end

local function removeHole()
	if closeHole then
		closeHole()
		closeHole = nil
	end
end

local function openHole()
	removeHole()
	local arena = workspace:FindFirstChild("Arena")
	local floor = arena and arena:FindFirstChild("Floor")
	-- Pendant Transition, l'attribut Arena est encore celle qu'on quitte.
	local nextArena = math.min((ReplicatedStorage:GetAttribute("Arena") :: number) + 1, #Config.Arena.Order)
	closeHole = BlackHole.open(
		if floor and floor:IsA("BasePart") then floor else nil,
		Config.Round.TransitionDuration,
		Arenas.color(nextArena)
	)
end

-- On sort de l'autre côté : l'écran noir s'ouvre en rond sur la nouvelle arène, bordé de lumière à sa couleur.
local function openIris(color: Color3)
	local black = getCurtain()
	local gui = black.Parent :: ScreenGui
	local iris = Instance.new("Frame")
	iris.AnchorPoint = Vector2.new(0.5, 0.5)
	iris.Position = UDim2.fromScale(0.5, 0.5)
	iris.BackgroundTransparency = 1
	iris.Size = UDim2.fromOffset(2, 2) -- à 0, le contour noir ne serait pas dessiné
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = iris
	local diagonal = gui.AbsoluteSize.Magnitude
	local dark = Instance.new("UIStroke") -- le noir autour du rond
	dark.Color = Color3.new(0, 0, 0)
	dark.Thickness = diagonal
	dark.Parent = iris
	local ring = Instance.new("ImageLabel")
	ring.AnchorPoint = Vector2.new(0.5, 0.5)
	ring.Position = UDim2.fromScale(0.5, 0.5)
	ring.Size = UDim2.fromScale(0.5 / RING_RADIUS, 0.5 / RING_RADIUS)
	ring.BackgroundTransparency = 1
	ring.Image = PortalWindow.SHEET
	ring.ImageRectOffset = RING_AT
	ring.ImageRectSize = Vector2.new(RING_CELL, RING_CELL)
	ring.ImageColor3 = color:Lerp(Color3.new(1, 1, 1), 0.35)
	ring.Parent = iris
	iris.Parent = gui
	black.BackgroundTransparency = 1
	local info = TweenInfo.new(IRIS_FOR, Enum.EasingStyle.Cubic, Enum.EasingDirection.In)
	TweenService:Create(ring, info, { Rotation = 120 }):Play()
	local open = TweenService:Create(iris, info, { Size = UDim2.fromOffset(diagonal * 1.2, diagonal * 1.2) })
	open.Completed:Once(function()
		iris:Destroy()
	end)
	open:Play()
	Sounds.play("HoleBoom")
end

local function showName(seconds: number)
	local name = Texts.ArenaNames[theme()]
	if name then
		ArenaTitle.show(theme(), name, seconds)
		Sounds.play(`Arrive{theme()}` :: any)
		Music.duck(seconds)
	end
end

-- Arrivée dans la 1re arène : le nom se joue à la fin du survol, juste avant « Prêt… », qui prend sa place.
local function greet()
	local endsAt = ReplicatedStorage:GetAttribute("FlyoverEndsAt")
	local loaded = Players.LocalPlayer.Presence == Enum.PlayerPresence.Connected -- plus d'écran de chargement
	if greeted or not loaded or phase() ~= "Lobby" or typeof(endsAt) ~= "number" then
		return
	end
	greeted = true
	local waiting = ReplicatedStorage:GetAttribute("EndsAt") :: number -- finit avant, si le chargement a été très long
	local left = math.min(endsAt, waiting) - workspace:GetServerTimeNow() - 0.2
	local seconds = math.min(FIRST_FOR, left)
	if seconds >= FIRST_MIN then
		task.delay(left - seconds, function()
			if phase() == "Lobby" then
				showName(seconds)
			end
		end)
	end
end

local function onRoundChanged()
	local current = phase()
	if current == lastPhase then
		return
	end
	lastPhase = current
	if fading then
		fading:Cancel() -- un noir programmé tomberait sur l'étape suivante
	end
	local t = Config.Round.TransitionDuration
	if current == "Transition" then
		openHole()
		fade(0, t * 0.08, t * 0.9) -- la boule remplit déjà l'écran
	elseif current == "Reveal" then
		removeHole()
		getCurtain().BackgroundTransparency = 0
		task.delay(0.3, function() -- le temps que la nouvelle arène arrive
			if lastPhase == "Reveal" then
				openIris(Arenas.color(ReplicatedStorage:GetAttribute("Arena") :: number))
				-- Le nom reste pendant le survol et s'efface quand la caméra redescend vers le joueur.
				local left = ReplicatedStorage:GetAttribute("EndsAt") :: number - workspace:GetServerTimeNow()
				showName(left * 0.8)
			end
		end)
	else
		removeHole()
		ArenaTitle.hide() -- partie finie pendant l'arrivée, ou « Prêt… » en avance
		if curtain and curtain.BackgroundTransparency < 1 then
			fade(1, 0.5)
		end
	end
end

function Transition.start()
	ReplicatedStorage:GetAttributeChangedSignal("EndsAt"):Connect(onRoundChanged)
	lastPhase = phase() -- arrivée en cours de route : pas d'effet rejoué
	ReplicatedStorage:GetAttributeChangedSignal("FlyoverEndsAt"):Connect(greet)
	Players.LocalPlayer:GetPropertyChangedSignal("Presence"):Connect(greet)
	greet()
	ArenaTitle.preload() -- sert en premier, dès l'arrivée
	BlackHole.preload()
	ContentProvider:PreloadAsync({ PortalWindow.SHEET })
end

return Transition
