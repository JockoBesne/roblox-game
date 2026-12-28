--!strict
-- Carte Tempête d'aura (appelé par Controllers/BonusFx), vu par tous. Affichage seulement.
--   Tempête (AuraStormAt) : l'aura du joueur s'enflamme et devient un cyclone doré coiffé d'un nuage d'orage. Les balles que le
--   serveur vient de faire éclater (BallPopped, au même instant) sont arrachées du sol, dorées, aspirées en spirale, puis
--   recrachées au ciel (LET_GO) où elles éclatent, pendant qu'une rafale court au sol. Ces balles-là ne sont que du décor.
--   Entre deux : un petit tourbillon aux pieds tant que la tempête de cette vague n'est pas partie.
-- Le cyclone et l'aura sont derrière le joueur : on se voit toujours. Pas de foudre qui tombe du ciel : c'est le palier x250
-- du combo (Controllers/ComboFx).
-- Images : art/cartes-bonus/effets/tempete.py et tempete_cyclone.py.

local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local BallAssets = require(ReplicatedStorage.Shared.Util.BallAssets)
local Ballistics = require(ReplicatedStorage.Shared.Util.Ballistics)
local Net = require(ReplicatedStorage.Shared.Net)
local Sounds = require(script.Parent.Sounds)
local Types = require(ReplicatedStorage.Shared.Types)

local AuraStormFx = { Place = "Match" } -- partie seulement (Shared/Bootstrap)

-- Images à publier au nom du groupe ; vide : rien ne s'affiche à cet endroit.
local IMAGES = {
	aura = "", -- aura.flipbook.png : 4 x 4 cases de 256
	cyclone = "", -- cyclone.flipbook.png : 4 x 4 cases de 256, un tiers de tour
	gust = "", -- rafale.png
	swirl = "", -- tourbillon.png
	hit = "", -- impact.png
}

-- Réglages visuels. Secondes depuis le départ de la tempête.
local RISE, RISEN = 0.1, 0.42 -- le cyclone monte, il est debout
local LET_GO, DURATION = 1.15, 1.5 -- il lâche tout (le son tombe dessus), il a disparu
local CAUGHT = 0.9 -- durée du voyage d'une balle jusqu'au cyclone
local FLUNG = 0.22 -- puis de son envol, avant d'éclater
local BEFORE, AFTER = 0.12, 0.35 -- balles éclatées autour du départ qui sont emportées
local MAX_BALLS = 14 -- mobile : au-delà, la balle éclate comme d'habitude
-- Studs.
local CYCLONE_BY_DISTANCE, SMALL, BIG = 0.42, 8, 15 -- côté de l'image : par stud de distance de la caméra, bornes
local AURA = 8.2
local GUST_TIME = 0.7 -- la rafale traverse l'arène
local SWIRL, SWIRL_CLEAR = 5, 0.3 -- tourbillon aux pieds : largeur, transparence
local HIT = 1.3 -- rayon de l'éclat d'une balle au ciel
local GOLD = Color3.fromRGB(196, 112, 14) -- balles emportées : or sombre, le néon l'éclaircit
local CAUGHT_SIZE, LAST_SIZE = 0.75, 0.4 -- leur taille en quittant le sol, puis dans le cyclone (× la vraie balle)

type Ball = { model: Model, from: Vector3, start: number, life: number, angle: number, done: boolean }
type Storm = { start: number, count: number, catch: (id: number, position: Vector3) -> () }

local spent: { [Player]: boolean } = {} -- tempête déjà partie pendant cette vague
local kinds: { [number]: Types.BallKind } = {} -- forme de chaque balle tirée pendant cette vague
local pops: { { at: number, id: number, position: Vector3 } } = {} -- dernières balles éclatées
local storms: { Storm } = {}
local swirls: { [Player]: { plate: Part, label: ImageLabel } } = {}
local link: RBXScriptConnection? = nil

local function rootOf(target: Player): BasePart?
	local character = target.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

local function holder(size: Vector3): Part
	local part = Instance.new("Part")
	part.Name = "AuraStormFx"
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.CastShadow = false
	part.Transparency = 1
	part.Size = size
	return part
end

local function picture(part: Part, face: Enum.NormalId, image: string, cell: number?): ImageLabel
	local gui = Instance.new("SurfaceGui")
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	gui.CanvasSize = Vector2.new(512, 512)
	gui.LightInfluence = 0
	gui.Brightness = 1.6
	local label = Instance.new("ImageLabel")
	label.BackgroundTransparency = 1
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.Position = UDim2.fromScale(0.5, 0.5)
	label.Size = UDim2.fromScale(1, 1)
	label.Image = image
	if cell then
		label.ImageRectSize = Vector2.new(cell, cell)
	end
	label.Parent = gui
	gui.Parent = part
	return label
end

-- Case d'une planche 4 x 4 ; `u` : 0 à 1 fait le tour des seize images.
local function show(label: ImageLabel, u: number)
	local i = math.floor(u % 1 * 16)
	label.ImageRectOffset = Vector2.new(i % 4, i // 4) * 256
end

local function gust(feet: Vector3)
	local _, radius = Ballistics.arena()
	local plate = holder(Vector3.new(radius * 2, 0.05, radius * 2))
	plate.Position = feet
	local label = picture(plate, Enum.NormalId.Top, IMAGES.gust)
	local start = os.clock()
	local function step()
		local u = math.min((os.clock() - start) / GUST_TIME, 1)
		local size = 0.05 + 0.95 * (1 - (1 - u) ^ 2)
		label.Size = UDim2.fromScale(size, size)
		label.Rotation = 110 * u
		label.ImageTransparency = math.max(0, u - 0.35) / 0.65
	end
	step()
	plate.Parent = workspace
	local running = RunService.PreRender:Connect(step)
	task.delay(GUST_TIME, function()
		running:Disconnect()
		plate:Destroy()
	end)
end

-- Copie dorée d'une balle : du décor, sans ombre ni collision.
local function goldenBall(id: number): Model
	local kind: Types.BallKind = kinds[id] or "Normal"
	local template = BallAssets.find("Ball" .. kind)
	local ball: BasePart
	if template and template:IsA("BasePart") then
		ball = template:Clone()
	else
		local sphere = Instance.new("Part")
		sphere.Shape = Enum.PartType.Ball
		sphere.Size = Vector3.one * Ballistics.radius(kind) * 2
		ball = sphere
	end
	local parts: { Instance } = ball:GetDescendants()
	table.insert(parts, ball)
	for _, part in parts do
		if part:IsA("BasePart") then
			part.Color = part.Color:Lerp(GOLD, 0.85)
			part.Material = Enum.Material.Neon
			part.CanCollide, part.CanTouch, part.CanQuery, part.CastShadow = false, false, false, false
		elseif part:IsA("ParticleEmitter") or part:IsA("Trail") then
			(part :: any).Enabled = false
		end
	end
	ball.Anchored = true
	local model = Instance.new("Model") -- certaines balles ont plusieurs morceaux : elles rétrécissent d'un bloc
	model.Name = "AuraStormBall"
	ball.Parent = model
	model.PrimaryPart = ball
	model:ScaleTo(CAUGHT_SIZE)
	return model
end

local function burst(parent: Instance, position: Vector3)
	local spot = Instance.new("Attachment")
	spot.Parent = parent
	spot.WorldPosition = position
	local emitter = Instance.new("ParticleEmitter")
	emitter.Enabled = false
	emitter.Texture = IMAGES.hit
	emitter.LightInfluence = 0
	emitter.Brightness = 1.6
	emitter.Lifetime = NumberRange.new(0.32)
	emitter.Speed = NumberRange.new(0)
	emitter.Rotation = NumberRange.new(0, 360)
	emitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.3 * HIT),
		NumberSequenceKeypoint.new(0.3, 1.1 * HIT),
		NumberSequenceKeypoint.new(1, 1.3 * HIT),
	})
	emitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.5, 0),
		NumberSequenceKeypoint.new(1, 1),
	})
	emitter.Parent = spot
	emitter:Emit(1)
end

type Scene =
	{ folder: Folder, aura: Part, cyclone: Part, auraLabel: ImageLabel, cycloneLabel: ImageLabel, full: number }

local function newScene(full: number): Scene
	local folder = Instance.new("Folder")
	folder.Name = "AuraStorm"
	local aura, cyclone = holder(Vector3.new(AURA, AURA, 0.05)), holder(Vector3.new(full, full, 0.05))
	local auraLabel = picture(aura, Enum.NormalId.Front, IMAGES.aura, 256)
	local cycloneLabel = picture(cyclone, Enum.NormalId.Front, IMAGES.cyclone, 256)
	aura.Parent, cyclone.Parent = folder, folder
	return {
		folder = folder,
		aura = aura,
		cyclone = cyclone,
		auraLabel = auraLabel,
		cycloneLabel = cycloneLabel,
		full = full,
	}
end

-- Pose l'aura et le cyclone tels qu'ils sont à la seconde `t`. Ne dépend que de `t` : on peut les figer pour les regarder.
local function pose(it: Scene, t: number, body: Vector3, floor: number, eye: Vector3)
	local leave = math.clamp((t - LET_GO) / (DURATION - LET_GO), 0, 1)
	local lit = math.clamp(t / 0.14, 0, 1)
	local flare = 0.55 + 0.45 * lit + 0.12 * math.sin(math.pi * lit) + 0.25 * leave
	it.aura.Size = Vector3.new(AURA * flare, AURA * flare, 0.05)
	local center = body + Vector3.new(0, 0.9 + AURA * (flare - 1) * 0.4, 0)
	it.aura.CFrame = CFrame.lookAt(center, eye) * CFrame.new(0, 0, 1.2) -- derrière le joueur
	show(it.auraLabel, t * 2.2)
	it.auraLabel.ImageTransparency = 1 - 0.9 * lit * (1 - leave)

	local up = math.clamp((t - RISE) / (RISEN - RISE), 0, 1)
	local tall = 1 - (1 - up) ^ 3 + 0.1 * math.sin(math.pi * up)
	local wide = (0.55 + 0.45 * tall) * (1 + 0.55 * leave)
	local height = math.max(it.full * tall * (1 - 0.12 * leave), 0.1)
	it.cyclone.Size = Vector3.new(it.full * wide, height, 0.05)
	local feet = Vector3.new(body.X, floor + height * 0.47, body.Z)
	it.cyclone.CFrame = CFrame.lookAt(feet, Vector3.new(eye.X, feet.Y, eye.Z)) * CFrame.new(0, 0, 2.2)
	show(it.cycloneLabel, (t - RISE) * 3.6)
	it.cycloneLabel.ImageTransparency = if up <= 0 then 1 else 1 - math.min(up * 4, 1) * (1 - leave)
end

-- La tempête part de ce joueur.
function AuraStormFx.strike(target: Player)
	spent[target] = true
	AuraStormFx.update(target)
	local root = rootOf(target)
	if not root then
		return
	end
	Sounds.moment("AuraStorm", target == Players.LocalPlayer)
	local distance = (root.Position - workspace.CurrentCamera.CFrame.Position).Magnitude
	local it = newScene(math.clamp(distance * CYCLONE_BY_DISTANCE, SMALL, BIG))
	local floor = Ballistics.arena().Y + 0.27
	local body = root.Position
	local base = holder(Vector3.one * 0.1) -- porte les éclats du ciel
	base.Position = body
	base.Parent = it.folder

	local balls: { Ball } = {}
	local storm: Storm = { start = os.clock(), count = 0, catch = nil :: any }
	function storm.catch(id: number, position: Vector3)
		if storm.count >= MAX_BALLS then
			return
		end
		storm.count += 1
		local out = position - body
		local model = goldenBall(id)
		model:PivotTo(CFrame.new(position))
		model.Parent = it.folder
		table.insert(balls, {
			model = model,
			from = position,
			start = os.clock(),
			life = CAUGHT + 0.15 * math.random(),
			angle = math.atan2(out.Z, out.X),
			done = false,
		})
	end
	table.insert(storms, storm)

	-- Où est une balle emportée : elle se rapproche en spirale en montant, puis file vers le ciel.
	local function ballAt(ball: Ball, t: number): Vector3
		local u = math.min(t / ball.life, 1)
		local far = Vector3.new(ball.from.X - body.X, 0, ball.from.Z - body.Z).Magnitude
		local near = 0.2 * it.full
		local radius = far + (near - far) * u ^ 1.5
		local angle = ball.angle - 3.4 * math.pi * u ^ 2.4 -- dans le sens du cyclone
		local out = Vector3.new(math.cos(angle), 0, math.sin(angle))
		local height = ball.from.Y + (floor + 0.72 * it.full - ball.from.Y) * u ^ 1.7
		local flung = math.max(t - ball.life, 0)
		return Vector3.new(body.X, height, body.Z) + out * (radius + 26 * flung) + Vector3.new(0, 42 * flung, 0)
	end

	local let = false
	local function step()
		local now = os.clock()
		local t = now - storm.start
		local present = rootOf(target)
		if present then
			body = present.Position
		end
		pose(it, math.min(t, DURATION), body, floor, workspace.CurrentCamera.CFrame.Position)
		for _, ball in balls do
			if ball.done then
				continue
			end
			local age = now - ball.start
			local position = ballAt(ball, age)
			ball.model:PivotTo(CFrame.Angles(age * 9, age * 7, 0) + position)
			local pulled = math.floor(math.min(age / ball.life, 1) * 8) / 8 -- par paliers : moins de calcul sur téléphone
			local size = CAUGHT_SIZE + (LAST_SIZE - CAUGHT_SIZE) * pulled
			if math.abs(ball.model:GetScale() - size) > 0.01 then
				ball.model:ScaleTo(size)
			end
			if age >= ball.life + FLUNG then
				ball.done = true
				ball.model:Destroy()
				burst(base, position)
			end
		end
		if t >= LET_GO and not let then
			let = true
			gust(Vector3.new(body.X, floor, body.Z))
		end
	end
	for _, one in pops do -- les balles ont pu éclater juste avant
		if os.clock() - one.at <= BEFORE then
			storm.catch(one.id, one.position)
		end
	end
	step()
	it.folder.Parent = workspace
	local running = RunService.PreRender:Connect(step)
	task.delay(AFTER, function()
		local i = table.find(storms, storm)
		if i then
			table.remove(storms, i)
		end
	end)
	task.delay(AFTER + CAUGHT + 0.15 + FLUNG + 0.5, function()
		running:Disconnect()
		it.folder:Destroy()
	end)
end

local function turnSwirls()
	local now = os.clock()
	local floor = Ballistics.arena().Y + 0.24
	for target, swirl in swirls do
		local root = rootOf(target)
		if root then
			swirl.plate.Position = Vector3.new(root.Position.X, floor, root.Position.Z)
			swirl.label.Rotation = 240 * now % 360
		end
	end
end

-- Petit tourbillon aux pieds : la tempête de cette vague est prête.
function AuraStormFx.update(target: Player)
	local ready = target.Parent == Players
		and target:GetAttribute("AuraStorm") == true
		and target:GetAttribute("Alive") == true
		and ReplicatedStorage:GetAttribute("Phase") == "Wave"
		and not spent[target]
	local swirl = swirls[target]
	if ready and not swirl then
		local plate = holder(Vector3.new(SWIRL, 0.05, SWIRL))
		plate.Name = "AuraStormSwirl"
		local label = picture(plate, Enum.NormalId.Top, IMAGES.swirl)
		label.ImageTransparency = SWIRL_CLEAR
		swirls[target] = { plate = plate, label = label }
		turnSwirls()
		plate.Parent = workspace
	elseif swirl and not ready then
		swirl.plate:Destroy()
		swirls[target] = nil
	end
	if next(swirls) and not link then
		link = RunService.PreRender:Connect(turnSwirls)
	elseif link and not next(swirls) then
		link:Disconnect()
		link = nil
	end
end

function AuraStormFx.forget(target: Player)
	spent[target] = true
	AuraStormFx.update(target) -- range son tourbillon
	spent[target] = nil
end

function AuraStormFx.start()
	Net.onClient("BallFired", function(data: Types.BallFired)
		kinds[data.id] = data.kind
	end)
	Net.onClient("BallPopped", function(id: number, position: Vector3)
		local now = os.clock()
		while pops[1] and now - pops[1].at > BEFORE do
			table.remove(pops, 1)
		end
		table.insert(pops, { at = now, id = id, position = position })
		local storm = storms[#storms]
		if storm then
			storm.catch(id, position)
		end
	end)
	ReplicatedStorage:GetAttributeChangedSignal("Phase"):Connect(function()
		if ReplicatedStorage:GetAttribute("Phase") == "Wave" then
			table.clear(spent) -- une tempête par vague (Systems/CardReactions)
			table.clear(kinds)
		end
		for _, target in Players:GetPlayers() do
			AuraStormFx.update(target)
		end
	end)
	local list = {}
	for _, id in IMAGES do
		if id ~= "" then
			table.insert(list, id)
		end
	end
	task.spawn(function()
		ContentProvider:PreloadAsync(list)
	end)
end

AuraStormFx.newScene, AuraStormFx.pose = newScene, pose -- essais dans Studio : figer la tempête à un instant donné

return AuraStormFx
