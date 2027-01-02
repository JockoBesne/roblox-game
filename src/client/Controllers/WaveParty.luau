--!strict
-- Petite fête de fin de vague (GAME.md, issue #146) : au début de la pause, une fois les balles éclatées, deux gerbes
-- partent du haut du muret, à gauche et à droite de l'écran (les cartes bonus occupent le centre), et retombent devant.
-- Effet : ReplicatedStorage.Assets.Celebrations.<Theme> (thème de Workspace.Arena), une Attachment dont chaque
-- ParticleEmitter est à l'arrêt et porte l'attribut EmitCount. Tout a disparu avant la vague suivante (3,2 s).

local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Ballistics = require(ReplicatedStorage.Shared.Util.Ballistics)
local Images = require(script.Parent.Images)
local Quality = require(script.Parent.Quality)

local WaveParty = { Place = "Match" } -- partie seulement (Shared/Bootstrap)

local DELAY = 0.35 -- s : les balles éclatent d'abord
local GAP = 0.15 -- s entre les deux gerbes
local SIDES = { 0.34, 0.66 } -- place sur la largeur de l'écran : entre les compteurs des bords et le titre des cartes
local WALL_TOP = 12 -- studs au-dessus du sol, le même dans les cinq arènes
local LEAN = math.rad(40) -- penchée vers le terrain : plus haut, elle sort de l'écran avec la caméra du jeu
local LIFE = 3.2 -- s : plus que la particule la plus longue

-- Point du haut du muret vu à cet endroit de l'écran, tourné vers les gradins (nil : l'arène n'est pas de ce côté).
local function spot(side: number): CFrame?
	local camera = workspace.CurrentCamera
	local view = camera.ViewportSize
	local direction = camera:ViewportPointToRay(view.X * side, view.Y / 2).Direction
	local flat = Vector3.new(direction.X, 0, direction.Z)
	if flat.Magnitude < 1e-3 then
		return nil
	end
	local center, radius = Ballistics.arena()
	local from = camera.CFrame.Position
	local distance = Ballistics.exitDistance(from, flat.Unit, center, radius)
	if distance == 0 then
		return nil
	end
	local wall = from + flat.Unit * distance
	local at = Vector3.new(wall.X, center.Y + WALL_TOP, wall.Z)
	return CFrame.lookAlong(at, Vector3.new(wall.X - center.X, 0, wall.Z - center.Z)) * CFrame.Angles(LEAN, 0, 0)
end

-- Une gerbe aux couleurs de l'arène `theme`, à cet endroit du monde (aussi Controllers/PortalTour).
function WaveParty.spray(theme: string, at: CFrame)
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local folder = assets and assets:FindFirstChild("Celebrations")
	local template = folder and folder:FindFirstChild(theme)
	if not (template and template:IsA("Attachment")) then
		return
	end
	local spray = template:Clone()
	spray.CFrame = at -- le Terrain est à l'origine : repère du monde
	spray.Parent = workspace.Terrain
	for _, emitter in spray:GetChildren() do
		local count = emitter:GetAttribute("EmitCount")
		if emitter:IsA("ParticleEmitter") and typeof(count) == "number" then
			emitter:Emit(Quality.count(count))
		end
	end
	Debris:AddItem(spray, LIFE)
end

local function play()
	local arena = workspace:FindFirstChild("Arena")
	local theme = arena and arena:GetAttribute("Theme")
	if typeof(theme) ~= "string" then
		return
	end
	for index, side in SIDES do
		if index > 1 then
			task.wait(GAP)
		end
		local at = spot(side)
		if at then
			WaveParty.spray(theme, at)
		end
	end
end

WaveParty.play = play -- aussi à la fin du tuto (Controllers/Tutorial)

function WaveParty.start()
	-- Images chargées d'avance : la première fête ne dure que 2 à 3 s.
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	task.spawn(Images.load, { assets and assets:FindFirstChild("Celebrations") })
	local last = ReplicatedStorage:GetAttribute("Phase")
	ReplicatedStorage:GetAttributeChangedSignal("Phase"):Connect(function()
		local phase = ReplicatedStorage:GetAttribute("Phase")
		if last == "Wave" and phase == "Pause" then
			task.delay(DELAY, play)
		end
		last = phase
	end)
end

return WaveParty
