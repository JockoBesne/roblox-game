--!strict
-- Cinématique d'arrivée dans une arène, côté affichage : la caméra passe devant les personnages du décor (public et
-- mascotte, cerf, androïdes, César, vampire), puis descend se placer derrière le joueur.
-- - Lobby (1re arène) : passage tant que le serveur attend le groupe (Systems/Round), descente pendant « Prêt… » ;
-- - Reveal (arènes suivantes) : passage, puis descente avant la vague. Dans le Colisée, la caméra arrive de
--   l'extérieur et entre par une arcade dont la porte s'ouvre (décor : blender/entree_colisee.luau).
-- Retardataire (arrivé après FlyoverEndsAt, ou en cours de Coupe) : pas de cinématique d'arrivée.
-- Toute autre phase rend la caméra aussitôt : jamais de tirs pendant la cinématique.
-- La caméra de Roblox tourne toujours en dessous (pas de CameraType Scriptable) et on écrit par-dessus : elle repart de
-- la direction où on la laisse. En Scriptable, elle se recalait d'un coup derrière le personnage à la fin.
-- Réglage « Effets de caméra » à 0 : pas de cinématique.

local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local Mascot = require(script.Parent.Mascot)
local Settings = require(script.Parent.Settings)

local Cinematic = { Place = "Match" } -- partie seulement (Shared/Bootstrap)

local DIVE = 2 -- secondes de descente (moins que Config.Round.StartingDuration)
local TILT = math.rad(35) -- plongée à l'arrivée : la caméra passe au-dessus de la tribune derrière le joueur
local STEP = "ArenaCinematic"

-- Trajet avant la descente : à `t` secondes du début, place de la caméra depuis le centre du sol (studs), direction
-- regardée (tour et inclinaison, en radians) et ouverture de la porte (0 à 1). Mesurés dans les 5 arènes : rien de
-- traversé, descente comprise, et le vide autour du décor ne se voit pas. À revérifier si on change le décor.
type Flight = (t: number) -> (Vector3, number, number, number)
type Key = { t: number, at: Vector3, look: Vector3 }
type Door = { leaf: Model, closed: CFrame, open: number }

local player = Players.LocalPlayer
local lastPhase: any = nil
local active = false
local startedAt = 0
local diveAt = 0
local doors: { Door } = {}
local turn = 0 -- tour qui reste à faire vers le joueur
local head: Vector3? = nil -- dernière position connue de la tête, depuis le centre de l'arène

local function smooth(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

local function shortest(angle: number): number
	return (angle + math.pi) % (2 * math.pi) - math.pi
end

local function aim(from: Vector3, to: Vector3): (number, number)
	local direction = (to - from).Unit
	return math.atan2(direction.Z, direction.X), math.asin(direction.Y)
end

local function key(t: number, x: number, y: number, z: number, lookX: number, lookY: number, lookZ: number): Key
	return { t = t, at = Vector3.new(x, y, z), look = Vector3.new(lookX, lookY, lookZ) }
end

-- Trajet lissé qui passe par chaque étape à l'heure dite ; après la dernière, la caméra attend.
local function path(keys: { Key }): Flight
	local places: { Vector3 }, aims: { Vector3 } = {}, {} -- aims : tour, inclinaison
	for i, step in keys do
		local yaw, pitch = aim(step.at, step.look)
		if i > 1 then
			yaw = aims[i - 1].X + shortest(yaw - aims[i - 1].X)
		end
		places[i], aims[i] = step.at, Vector3.new(yaw, pitch, 0)
	end
	local function slope(points: { Vector3 }, i: number): Vector3
		local a, b = math.max(i - 1, 1), math.min(i + 1, #keys)
		return (points[b] - points[a]) / (keys[b].t - keys[a].t)
	end
	return function(t)
		t = math.clamp(t, keys[1].t, keys[#keys].t)
		local i = 1
		while i < #keys - 1 and t > keys[i + 1].t do
			i += 1
		end
		local long = keys[i + 1].t - keys[i].t
		local u = (t - keys[i].t) / long
		local function between(points: { Vector3 }): Vector3
			return points[i] * (2 * u ^ 3 - 3 * u ^ 2 + 1)
				+ slope(points, i) * (u ^ 3 - 2 * u ^ 2 + u) * long
				+ points[i + 1] * (3 * u ^ 2 - 2 * u ^ 3)
				+ slope(points, i + 1) * (u ^ 3 - u ^ 2) * long
		end
		local facing = between(aims)
		return between(places), facing.X, facing.Y, 0
	end
end

-- Colisée : de l'extérieur, côté soleil, jusqu'au terrain en passant sous l'arcade ouverte, puis César dans sa loge.
local GATE = math.rad(-159) -- direction de l'arcade (AZ dans blender/entree_colisee.luau)
local RUN = 5.5 -- secondes ; César prend le relais pendant qu'elle ralentit
local CAESAR = Vector3.new(0, 40.5, 78.5) -- son visage : 13 studs de haut avec son socle, sous un toit à 45,5
local function enterColosseum(t: number): (Vector3, number, number, number)
	local run = TweenService:GetValue(math.min(t / RUN, 1), Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
	local radius = math.lerp(230, 40, run)
	local outside = smooth((radius - 130) / 100) -- 1 au départ, 0 dans l'axe de l'arcade avant d'y entrer (façade à 117)
	local inside = smooth((56 - radius) / 16) -- la porte est à 60
	local angle = GATE - math.rad(35) * outside
	local place = Vector3.new(math.cos(angle) * radius, 6.5 + 40 * outside + 16 * inside, math.sin(angle) * radius)
	local look = Vector3.new(0, 6.5 + 22 * outside - 3 * inside, 0)
	local toCaesar, closer = smooth((t - 4.6) / 2.2), smooth((t - 6) / 3)
	place = place:Lerp(Vector3.new(-14 + 7 * closer, 44.1 - 0.8 * closer, 49.5 + 9 * closer), toCaesar)
	local yaw, pitch = aim(place, look:Lerp(CAESAR, toCaesar))
	return place, yaw, pitch, smooth((130 - radius) / 30)
end

local MASCOT_AT = 4 -- s : la mascotte du Stade part en courant quand la caméra arrive sur elle (Controllers/Mascot)

-- Étapes : secondes, place de la caméra, point regardé. La dernière étape, lointaine, garde un mouvement lent si l'attente
-- du groupe dure. Durée utile = Config.Arena.RevealDuration moins la descente (DIVE + 0,5).
local DEFAULT = path({ -- Stade : au ras du public, la coupe, puis la mascotte en face et sa célébration
	key(0, -24, 40, 62, -66, 44, 56),
	key(1.5, -45, 38, 34, -76, 40, 2),
	key(2.7, -42, 37.5, 10, -76, 38, -4),
	key(4.1, 4, 41, 14, 72, 38, -3),
	key(5.6, 40, 41, 12, 78, 38, 0),
	key(7.5, 50, 40, 9, 78, 38, 0),
	key(16, 46, 40, -12, 78, 38, 0),
})
local FLIGHTS: { [string]: Flight } = {
	Forest = path({ -- le cerf, de face puis de profil
		key(0, -38, 33, -44, -84, 37, -31),
		key(3, -58, 34, -21, -85, 37, -31),
		key(4.5, -36, 38, 6, -66, 24, -26),
		key(16, 10, 40, 30, -40, 10, -20),
	}),
	Neon = path({ -- un androïde DJ, vol au-dessus des gradins, puis sa partenaire en face
		key(0, -58, 33, -13, -78, 36, 0),
		key(2.1, -64, 35, 3, -78, 36.5, 0),
		key(3, -42, 40, 22, -48, 35, 78),
		key(3.7, 4, 42, 32, 62, 34, 50),
		key(4.5, 55, 36, 13, 80, 36, 0),
		key(6.5, 64, 35, -3, 78, 36, 0),
		key(16, 50, 34, -20, 78, 36, 0),
	}),
	Gladiator = enterColosseum,
	Inferno = path({ -- d'en bas : le volcan, son crâne de démon frôlé entre les cornes, la porte de griffes, puis le vampire
		-- et son « 6-7 » (Controllers/SixSeven). Décor : blender/inferno_volcan.luau
		key(0, 36, -255, -450, 5, -95, -240),
		key(1.4, -16, -180, -362, 5, -62, -230),
		key(2.4, -6, -85, -318, 4, 0, -190),
		key(3.2, 2, 8, -258, 0, 62, -60),
		key(4, 0, 44, -172, 0, 60, 130),
		key(4.8, 0, 44, -92, 0, 58, 130),
		key(8, 0, 41, 40, 0, 59, 130),
		key(16, 14, 42, 42, 0, 58, 130),
	}),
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
	local place, yaw, pitch, door = flight(now - startedAt)
	local progress = math.clamp((now - diveAt) / DIVE, 0, 1)
	trackHead()
	if door > 0 then
		if #doors == 0 then
			doors = findDoors() -- la nouvelle arène peut arriver un peu après le début
		end
		moveDoors(door * (1 - smooth(progress * 2))) -- refermée pendant la descente
	end
	if progress > 0 and head then
		-- Descente en ligne droite, pendant que la caméra se retourne vers le joueur.
		-- Zoom : celui que Roblox vient de calculer (la molette marche aussi pendant le survol) ; 1re personne : on
		-- s'arrête juste derrière la tête.
		local zoom = math.max((camera.CFrame.Position - camera.Focus.Position).Magnitude, 5)
		local alpha = TweenService:GetValue(progress, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
		local side = math.atan2(head.Z, head.X)
		local radius = Vector2.new(head.X, head.Z).Magnitude + zoom * math.cos(TILT)
		local goal = Vector3.new(math.cos(side) * radius, head.Y + zoom * math.sin(TILT), math.sin(side) * radius)
		-- Par le plus court, puis toujours dans le même sens (sinon demi-tour d'un coup en passant à l'opposé).
		turn += shortest(side + math.pi - yaw - turn)
		place, yaw, pitch = place:Lerp(goal, alpha), yaw + turn * alpha, math.lerp(pitch, -TILT, alpha)
	end
	local direction = Vector3.new(math.cos(yaw) * math.cos(pitch), math.sin(pitch), math.sin(yaw) * math.cos(pitch))
	camera.CFrame = CFrame.lookAlong(center() + place, direction)
	if progress >= 1 then
		stop()
	end
end

local function currentTheme(): string
	return Config.Arena.Order[ReplicatedStorage:GetAttribute("Arena") :: number] or ""
end

-- Passage, puis descente dans `untilDive` secondes. `planned` : durée prévue du trajet avant la descente.
local function begin(untilDive: number, planned: number)
	if active or Settings.get().CameraFx == 0 then
		return
	end
	active = true
	local now = os.clock()
	diveAt = now + untilDive
	-- Prévenu en retard (connexion lente) : on prend le trajet en route, sinon la descente commencerait sous les gradins.
	startedAt = now - math.max(planned - untilDive, 0)
	turn = 0
	flight = FLIGHTS[currentTheme()] or DEFAULT
	if flight == DEFAULT then
		Mascot.celebrate(startedAt + MASCOT_AT - now)
	end
	RunService:BindToRenderStep(STEP, Enum.RenderPriority.Camera.Value + 2, update) -- après Controllers/Camera (+ 1)
end

-- 1re arène : le passage attend la fin de l'écran de chargement, sinon il se jouerait derrière. Retardataire : rien.
local function flyOver()
	if ReplicatedStorage:GetAttribute("Phase") ~= "Lobby" or player.Presence ~= Enum.PlayerPresence.Connected then
		return
	end
	-- FlyoverEndsAt : absent tant que personne n'a chargé. L'attente du groupe peut finir avant (chargement très long).
	local flyover = (ReplicatedStorage:GetAttribute("FlyoverEndsAt") :: number?) or math.huge
	local waiting = (ReplicatedStorage:GetAttribute("EndsAt") :: number?) or math.huge
	local left = math.min(flyover, waiting) - workspace:GetServerTimeNow()
	if left > 0 then
		begin(left, Config.Round.ArrivalDuration)
		diveAt = math.huge -- c'est la phase Starting qui lance la descente
	end
end

local function onRoundChanged()
	local phase = ReplicatedStorage:GetAttribute("Phase")
	local previous = lastPhase
	if phase == previous then
		return
	end
	lastPhase = phase
	if phase == "Lobby" then
		flyOver()
	elseif phase == "Starting" then
		diveAt = os.clock()
	elseif phase == "Reveal" and previous ~= nil then
		local endsAt = ReplicatedStorage:GetAttribute("EndsAt") :: number
		local long = Config.Arena.RevealDuration[currentTheme()] or Config.Round.RevealDuration -- dépend de l'arène
		begin(endsAt - workspace:GetServerTimeNow() - DIVE - 0.5, long - DIVE - 0.5)
	elseif active then
		stop()
	end
end

-- Décor de la prochaine arène, envoyé une arène à l'avance (Systems/Round) : prêt quand la caméra passe devant.
local function preload(object: Instance)
	if object.Name == "NextDecor" then
		task.wait(1) -- ses pièces arrivent avec lui
		ContentProvider:PreloadAsync({ object })
	end
end

function Cinematic.start()
	ReplicatedStorage.ChildAdded:Connect(preload)
	local waiting = ReplicatedStorage:FindFirstChild("NextDecor")
	if waiting then
		task.spawn(preload, waiting)
	end
	Settings.changed.connect(function()
		if active and Settings.get().CameraFx == 0 then
			stop() -- réglages chargés (ou changés) après le début du survol
		end
	end)
	ReplicatedStorage:GetAttributeChangedSignal("EndsAt"):Connect(onRoundChanged)
	player:GetPropertyChangedSignal("Presence"):Connect(flyOver)
	onRoundChanged() -- arrivée pendant l'attente du groupe : le survol commence tout de suite
end

return Cinematic
