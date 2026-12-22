--!strict
-- Cinématique d'arrivée dans une arène, côté affichage : la caméra survole l'arène en plongée, puis descend se placer
-- derrière le joueur.
-- - Lobby (1re arène) : survol tant que le serveur attend le groupe (Systems/Round), descente pendant « Prêt… » ;
-- - Reveal (arènes suivantes) : court survol, puis descente avant la vague. Dans le Colisée, la caméra arrive de
--   l'extérieur et entre par une arcade dont la porte s'ouvre (décor : blender/entree_colisee.luau).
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

local LEAD = math.rad(90) -- départ d'un quart de tour avant le joueur : la descente finit de tourner vers lui
local DIVE = 2 -- secondes de descente (moins que Config.Round.StartingDuration)
local TILT = math.rad(35) -- plongée à l'arrivée : la caméra passe au-dessus de la tribune derrière le joueur
local STEP = "ArenaCinematic"

-- Trajet avant la descente : à `t` secondes du début, angle, distance et hauteur depuis le centre du sol (studs),
-- point regardé, et ouverture de la porte (0 à 1). Mesurés dans les 5 arènes : rien de traversé, descente comprise, et
-- le vide autour du décor ne se voit pas. À revérifier si on change le décor.
type Flight = (t: number) -> (number, number, number, Vector3, number)
type Door = { leaf: Model, closed: CFrame, open: number }

local player = Players.LocalPlayer
local lastPhase: any = nil
local active = false
local startedAt = 0
local diveAt = 0
local startAngle = 0
local doors: { Door } = {}
local turn = 0 -- angle qui reste à tourner vers le joueur
local head: Vector3? = nil -- dernière position connue de la tête, depuis le centre de l'arène

local function smooth(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

-- Cercle autour de l'arène. `facing` : direction de départ fixe ; sans elle, un quart de tour avant le joueur (LEAD).
local function orbit(radius: number, height: number, look: Vector3, speed: number, facing: number?): Flight
	return function(t)
		return (facing or startAngle) + t * speed, radius, height, look, 0
	end
end

-- Colisée : de l'extérieur, côté soleil, jusqu'au terrain en passant sous l'arcade ouverte.
local GATE = math.rad(-159) -- direction de l'arcade (AZ dans blender/entree_colisee.luau)
local RUN = 7 -- secondes ; un peu plus que le temps avant la descente, qui prend le relais pendant qu'elle ralentit
local function enterColosseum(t: number): (number, number, number, Vector3, number)
	local run = TweenService:GetValue(math.min(t / RUN, 1), Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
	local radius = math.lerp(230, 40, run)
	local outside = smooth((radius - 130) / 100) -- 1 au départ, 0 dans l'axe de l'arcade avant d'y entrer (façade à 117)
	local inside = smooth((56 - radius) / 16) -- la porte est à 60
	return GATE - math.rad(35) * outside,
		radius,
		6.5 + 40 * outside + 16 * inside,
		Vector3.new(0, 6.5 + 22 * outside - 3 * inside, 0),
		smooth((130 - radius) / 30)
end

local DEFAULT = orbit(40, 36, Vector3.zero, math.rad(10))
local FLIGHTS: { [string]: Flight } = {
	Gladiator = enterColosseum,
	-- Face au vampire (vers +Z) pendant son « 6-7 » ; assez bas pour que le bord du cratère cache le vide.
	Inferno = orbit(75, 28, Vector3.new(0, 15, 20), math.rad(5.5), math.rad(-102)),
}
local flight = DEFAULT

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

-- Battants de la porte du Colisée, relevés fermés (ils le sont toujours hors cinématique).
local function findDoors(): { Door }
	local arena = workspace:FindFirstChild("Arena")
	local decor = arena and arena:FindFirstChild("Decor")
	local entrance = decor and decor:FindFirstChild("Entree")
	local gate = entrance and entrance:FindFirstChild("Porte")
	local found: { Door } = {}
	for _, leaf in if gate then gate:GetChildren() else {} do
		local open = leaf:GetAttribute("Open")
		if leaf:IsA("Model") and typeof(open) == "number" then
			table.insert(found, { leaf = leaf, closed = leaf:GetPivot(), open = math.rad(open) })
		end
	end
	return found
end

local function moveDoors(alpha: number)
	for _, door in doors do
		door.leaf:PivotTo(door.closed * CFrame.Angles(0, door.open * alpha, 0))
	end
end

local function stop()
	active = false
	moveDoors(0)
	doors = {}
	RunService:UnbindFromRenderStep(STEP)
end

local function update()
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local now = os.clock()
	local angle, radius, height, look, door = flight(now - startedAt)
	local progress = math.clamp((now - diveAt) / DIVE, 0, 1)
	trackHead()
	if door > 0 then
		if #doors == 0 then
			doors = findDoors() -- la nouvelle arène peut arriver un peu après le début
		end
		moveDoors(door * (1 - smooth(progress * 2))) -- refermée pendant la descente
	end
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

-- Survol, puis descente dans `untilDive` secondes (math.huge : quand la phase Starting arrive).
local function begin(untilDive: number)
	if active or Settings.get().CameraFx == 0 then
		return
	end
	active = true
	local theme = Config.Arena.Order[ReplicatedStorage:GetAttribute("Arena") :: number] or ""
	local planned = (Config.Arena.RevealDuration[theme] or Config.Round.RevealDuration) - DIVE - 0.5
	local now = os.clock()
	diveAt = now + untilDive
	-- Prévenu en retard (connexion lente) : on prend le trajet en route, sinon la descente commencerait sous les gradins.
	startedAt = now - math.max(planned - untilDive, 0)
	turn = 0
	trackHead()
	flight = FLIGHTS[theme] or DEFAULT
	startAngle = (if head then math.atan2(head.Z, head.X) else 0) - LEAD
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
		local endsAt = ReplicatedStorage:GetAttribute("EndsAt") :: number
		begin(endsAt - workspace:GetServerTimeNow() - DIVE - 0.5) -- la durée dépend de l'arène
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
