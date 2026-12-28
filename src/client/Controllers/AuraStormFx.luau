--!strict
-- Carte Tempête d'aura (appelé par Controllers/BonusFx et Controllers/Balls), vu par tous. Affichage seulement.
--   Tempête (AuraStormAt) : l'aura du joueur s'allume, puis son bord, un anneau d'or hérissé d'éclairs, s'agrandit au sol
--   jusqu'à couvrir l'arène. Chaque balle qu'il atteint est touchée par un arc parti de l'aura, se fige, crépite et disparaît.
--   Pour le serveur, toutes les balles ont déjà éclaté au même instant (BallPopped) : celles qu'on voit encore sont
--   sans danger, `catch` dit seulement à Controllers/Balls dans combien de secondes les effacer.
--   Entre deux : un petit anneau d'éclairs aux pieds tant que la tempête de cette vague n'est pas partie.
-- Tout est au sol, derrière le joueur ou très bref : ni lui ni les vraies balles ne sont cachés. Pas de foudre qui tombe du
-- ciel : c'est le palier x250 du combo (Controllers/ComboFx).
-- Images : art/cartes-bonus/effets/tempete.py, dans le style des trois autres légendaires.

local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Ballistics = require(ReplicatedStorage.Shared.Util.Ballistics)
local Sounds = require(script.Parent.Sounds)

local AuraStormFx = { Place = "Match" } -- partie seulement (Shared/Bootstrap)

-- Images d'art/cartes-bonus/effets, publiées au nom du groupe. Vide : rien ne s'affiche à cet endroit.
local IMAGES = {
	aura = "rbxassetid://92547340167554", -- aura.flipbook.png : 4 x 4 cases de 256, en boucle
	ring = "rbxassetid://95954733907475", -- cercle.png : un quart de disque, posé quatre fois
	floor = "rbxassetid://140112144988169", -- sol.png : pareil
	bolt1 = "rbxassetid://88290099774842", -- eclair1.png
	bolt2 = "rbxassetid://89364805609862", -- eclair2.png
	shock = "rbxassetid://82654059721818", -- choc.flipbook.png : 4 x 4 cases de 256, une seule fois
}

-- Réglages visuels. Secondes depuis le départ de la tempête.
local OPEN, GROWN = 0.2, 0.85 -- l'anneau part de l'aura, il couvre toute l'arène (le grand choc du son)
local DURATION = 1.35 -- tout a disparu
local ARC = 0.26 -- durée d'un arc
local LEAP = 0.05 -- l'arc met ce temps pour aller de l'aura à la balle
local SHOCK = 0.2 -- la balle touchée crépite, puis éclate (image 6 de choc)
local SHOCK_ALL = 0.52 -- les 16 images de choc
local AFTER = 0.4 -- balles éclatées jusque-là après le départ : pour cette tempête
local MAX_ARCS = 16 -- mobile : au-delà, la balle attend l'anneau mais sans arc
local FLICKER = 0.045 -- un arc change de forme
-- Studs.
local AURA = 10.5
local RING_LINE = 0.765 -- place de l'anneau dans son image (1 = le bord)
local ARC_MIN, ARC_MAX = 3.5, 8 -- largeur de l'image d'un arc : plus il est long, plus elle est large
local PILLARS = 10 -- petits éclairs dressés sur l'anneau
local FLOOR = 34 -- la foudre au sol ne grandit pas plus : au-delà, seul l'anneau continue
local SWIRL = 3.2 -- rayon du petit anneau aux pieds
local GOLD = Color3.fromRGB(255, 190, 64)

type Arc = {
	beams: { Beam },
	tip: Attachment,
	hand: Attachment,
	goal: Vector3,
	at: number,
	part: BasePart?,
	hit: boolean,
}
type Storm = {
	start: number,
	center: Vector3,
	reach: number,
	count: number,
	arc: (goal: Vector3, at: number, part: BasePart?) -> (),
}
type Disc = { part: Part, beams: { Beam } }

local spent: { [Player]: boolean } = {} -- tempête déjà partie pendant cette vague
local storm: Storm? = nil -- la dernière partie
local swirls: { [Player]: Disc } = {}
local link: RBXScriptConnection? = nil

local function rootOf(target: Player): BasePart?
	local character = target.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

local function ground(position: Vector3): Vector3
	return Vector3.new(position.X, Ballistics.arena().Y + 0.27, position.Z)
end

local function holder(name: string, size: Vector3): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.CastShadow = false
	part.Transparency = 1
	part.Size = size
	return part
end

-- Sans image, un Beam est un ruban blanc plein qui cacherait les balles : on ne l'allume pas (image vide ou refusée).
local broken: { [string]: boolean } = {}
local function drawable(image: string): boolean
	return image ~= "" and not broken[image]
end

local function ribbon(parent: Part, image: string): (Beam, Attachment, Attachment)
	local a, b = Instance.new("Attachment"), Instance.new("Attachment")
	a.Parent, b.Parent = parent, parent
	local beam = Instance.new("Beam")
	beam.Attachment0, beam.Attachment1 = a, b
	beam.Texture = image
	beam.TextureMode = Enum.TextureMode.Stretch
	beam.TextureLength = 1
	beam.TextureSpeed = 0
	beam.LightEmission = 0.25
	beam.LightInfluence = 0
	beam.Brightness = 1.6
	beam.Segments = 1
	beam.Enabled = drawable(image)
	beam.Parent = parent
	return beam, a, b
end

-- Disque à plat sur le sol, fait de quatre quarts : l'image reste nette même à la taille de l'arène.
local function disc(parent: Instance, name: string, image: string): Disc
	local part = holder(name, Vector3.one * 0.1)
	local beams = {}
	for i = 1, 4 do
		local beam = ribbon(part, image)
		beam.FaceCamera = false
		beams[i] = beam
	end
	part.Parent = parent
	return { part = part, beams = beams }
end

local FLAT = CFrame.Angles(math.pi / 2, 0, 0) -- la largeur du ruban, à plat
local function place(it: Disc, center: Vector3, radius: number, turn: number, clear: number)
	it.part.CFrame = CFrame.new(center) * CFrame.Angles(0, turn, 0)
	local fade = NumberSequence.new(math.clamp(clear, 0, 1))
	local lap = radius * 0.0015 -- les quarts se chevauchent d'un pixel : pas de ligne entre eux
	for i, beam in it.beams do
		local quarter = CFrame.Angles(0, i * math.pi / 2, 0)
		local a, b = beam.Attachment0 :: Attachment, beam.Attachment1 :: Attachment
		a.CFrame = quarter * CFrame.new(-lap, 0, (lap - radius) / 2) * FLAT
		b.CFrame = quarter * CFrame.new(radius, 0, (lap - radius) / 2) * FLAT
		beam.Width0, beam.Width1 = radius + lap, radius + lap
		beam.Transparency = fade
	end
end

-- L'électricité court sur la balle touchée, qui devient toute dorée.
local function shock(parent: Instance, position: Vector3, part: BasePart?)
	local size = 3
	if part then
		size = math.max(part.Size.X, part.Size.Y, part.Size.Z)
		local pieces: { Instance } = part:GetDescendants()
		table.insert(pieces, part)
		for _, piece in pieces do
			if piece:IsA("BasePart") then
				piece.Color = piece.Color:Lerp(GOLD, 0.75)
				piece.Material = Enum.Material.Neon
			end
		end
	end
	local spot = Instance.new("Attachment")
	spot.Parent = parent
	spot.WorldPosition = position
	local emitter = Instance.new("ParticleEmitter")
	emitter.Enabled = false
	emitter.Texture = IMAGES.shock
	emitter.FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4
	emitter.FlipbookMode = Enum.ParticleFlipbookMode.OneShot
	emitter.LightEmission = 0.25
	emitter.LightInfluence = 0
	emitter.Brightness = 1.8
	emitter.ZOffset = 1.5
	emitter.Lifetime = NumberRange.new(SHOCK_ALL)
	emitter.Speed = NumberRange.new(0)
	emitter.Rotation = NumberRange.new(0, 360)
	emitter.Size = NumberSequence.new(size * 1.7) -- la balle fait 0,3 de la case ; Size = moitié de la largeur
	emitter.Parent = spot
	emitter:Emit(1)
end

type Scene = {
	folder: Folder,
	base: Part,
	aura: Part,
	label: ImageLabel,
	ring: Disc,
	floor: Disc,
	pillars: { Beam },
	light: PointLight,
}

local function newScene(): Scene
	local folder = Instance.new("Folder")
	folder.Name = "AuraStorm"
	local base = holder("AuraStormBase", Vector3.one * 0.1) -- à la poitrine du joueur : les arcs en partent
	local light = Instance.new("PointLight")
	light.Color = GOLD
	light.Shadows = false
	light.Brightness = 0
	light.Parent = base
	base.Parent = folder
	local aura = holder("AuraStormAura", Vector3.new(AURA, AURA, 0.05))
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	gui.CanvasSize = Vector2.new(512, 512)
	gui.LightInfluence = 0
	gui.Brightness = 1.6
	local label = Instance.new("ImageLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Image = IMAGES.aura
	label.ImageRectSize = Vector2.new(256, 256)
	label.Parent = gui
	gui.Parent = aura
	aura.Parent = folder
	local pillars = {}
	for i = 1, PILLARS do
		local beam = ribbon(base, if i % 2 == 0 then IMAGES.bolt1 else IMAGES.bolt2)
		beam.FaceCamera = true
		pillars[i] = beam
	end
	return {
		folder = folder,
		base = base,
		aura = aura,
		label = label,
		ring = disc(folder, "AuraStormRing", IMAGES.ring),
		floor = disc(folder, "AuraStormFloor", IMAGES.floor),
		pillars = pillars,
		light = light,
	}
end

-- Rayon de l'anneau à la seconde `t` (0 à 1 de son plus grand rayon), et l'inverse : quand il atteint ce rayon.
local function grown(t: number): number
	return math.clamp((t - OPEN) / (GROWN - OPEN), 0, 1) ^ 1.25
end
local function reachedAt(part: number): number
	return OPEN + (GROWN - OPEN) * math.clamp(part, 0, 1) ^ 0.8
end

-- Pose la scène telle qu'elle est à la seconde `t` : on peut aussi la figer pour la regarder.
local function pose(it: Scene, t: number, body: Vector3, center: Vector3, reach: number, eye: Vector3)
	it.base.Position = body
	local leave = math.clamp((t - GROWN) / (DURATION - GROWN), 0, 1)
	local lit = math.clamp(t / 0.12, 0, 1)
	local pulse = math.max(1 - math.abs(t - GROWN) / 0.14, 0) -- elle gonfle au moment du grand choc
	local size = AURA * (0.45 + 0.55 * lit + 0.18 * math.sin(math.pi * lit) + 0.25 * pulse)
	local tall = size * (1 + 0.12 * pulse + 0.4 * leave)
	it.aura.Size = Vector3.new(size * (1 - 0.35 * leave), tall, 0.05)
	local middle = body + Vector3.new(0, 0.47 * tall - 3.4, 0) -- le bas de la flamme reste aux pieds
	it.aura.CFrame = CFrame.lookAt(middle, eye) * CFrame.new(0, 0, 1.2) -- derrière le joueur
	local cell = math.floor(t * 22) % 16
	it.label.ImageRectOffset = Vector2.new(cell % 4, cell // 4) * 256
	local near = math.clamp(((eye - middle).Magnitude - 4) / 6, 0, 1) -- caméra collée au joueur : l'aura couvrirait l'écran
	it.label.ImageTransparency = 1 - lit * (1 - leave) * near

	local flick = math.floor(t / FLICKER)
	local radius = math.max(reach * grown(t) * (1 + 0.1 * leave), 2.4 * lit)
	place(it.ring, center, radius / RING_LINE, 0.7 * t, 1 - lit * (1 - leave) ^ 1.5)
	local flash = if flick % 3 == 0 then 0.65 else 1 -- la foudre au sol tremble
	local inside = math.min(radius * 1.02, FLOOR + 6 * grown(t))
	local tail = 1 - math.clamp((t - 0.55) / (GROWN + 0.1 - 0.55), 0, 1) -- elle s'éteint pendant que l'anneau s'éloigne
	place(it.floor, center - Vector3.new(0, 0.03, 0), inside, -2.6 * t, 1 - 0.9 * flash * lit * tail)
	it.light.Range = 14 + 16 * grown(t)
	it.light.Brightness = (0.6 + 0.9 * pulse) * lit * (1 - leave)

	-- Petits éclairs dressés sur l'anneau : ils sautent d'un endroit à l'autre.
	local up = t > OPEN and leave < 0.5
	for i, beam in it.pillars do
		beam.Enabled = up and drawable(beam.Texture)
		if up then
			local angle = 2 * math.pi * ((i * 0.618 + flick * 0.377) % 1)
			local out = Vector3.new(math.cos(angle), 0, math.sin(angle))
			local foot = center + out * radius
			local high = (2.5 + 3 * ((i * 0.37 + flick * 0.71) % 1)) * (0.5 + 0.5 * grown(t)) * (1 + 0.6 * pulse)
			local a, b = beam.Attachment0 :: Attachment, beam.Attachment1 :: Attachment
			a.WorldPosition, b.WorldPosition = foot, foot + Vector3.new(0, high, 0) + out * high * 0.4
			beam.Width0, beam.Width1 = high * 0.4, high * 0.15
		end
	end
end

-- Pose un arc à `age` secondes du moment où il touche la balle.
local function poseArc(arc: Arc, age: number, body: Vector3)
	local on = age >= -LEAP and age < ARC
	for _, beam in arc.beams do
		beam.Enabled = on and drawable(beam.Texture)
	end
	if not on then
		return
	end
	local way = arc.goal - body
	local long = math.max(way.Magnitude, 0.1)
	local from = body + way / long * math.min(1.6, long / 2) -- le bord de l'aura
	arc.hand.WorldPosition = from
	arc.tip.WorldPosition = from:Lerp(arc.goal, math.clamp((age + LEAP) / LEAP, 0.05, 1))
	arc.hand.WorldCFrame = CFrame.lookAt(from, arc.goal) * CFrame.Angles(0, math.pi / 2, 0) -- l'axe X vers la balle, pour la courbe
	arc.tip.WorldCFrame = arc.hand.WorldCFrame.Rotation + arc.tip.WorldPosition
	local flick = math.floor((age + LEAP) / FLICKER)
	local fade = math.clamp(age / ARC, 0, 1)
	local wide = math.clamp(long * 0.2, ARC_MIN, ARC_MAX) * (1 - 0.55 * fade ^ 2)
	local clear = NumberSequence.new(math.max(0, fade - 0.6) / 0.4)
	for i, beam in arc.beams do -- le tronc, puis un fil plus mince qui s'enroule autour
		beam.Texture = if (flick + i) % 2 == 0 then IMAGES.bolt1 else IMAGES.bolt2
		local side = if (flick // 2 + i) % 2 == 0 then 1 else -1
		local bend = long * (if i == 1 then 0.1 else 0.22) * side
		beam.CurveSize0, beam.CurveSize1 = bend, -bend
		beam.Width0, beam.Width1 = wide * (if i == 1 then 1 else 0.5), wide * (if i == 1 then 0.8 else 0.45)
		beam.Transparency = clear
	end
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
	local body = root.Position
	local center, radius = Ballistics.arena()
	local reach = radius + Vector3.new(body.X - center.X, 0, body.Z - center.Z).Magnitude -- jusqu'au bord le plus loin
	local it = newScene()
	local arcs: { Arc } = {}
	local mine: Storm = { start = os.clock(), center = ground(body), reach = reach, count = 0, arc = nil :: any }
	function mine.arc(goal: Vector3, at: number, part: BasePart?)
		mine.count += 1
		if mine.count > MAX_ARCS then
			return
		end
		local beam, hand, tip = ribbon(it.base, IMAGES.bolt1)
		beam.FaceCamera = true
		beam.Segments = 10
		beam.Brightness = 2
		beam.Enabled = false
		local thin = beam:Clone()
		thin.Parent = it.base
		table.insert(
			arcs,
			{ beams = { beam, thin }, hand = hand, tip = tip, goal = goal, at = at, part = part, hit = false }
		)
	end
	storm = mine

	local function step()
		local t = os.clock() - mine.start
		local present = rootOf(target)
		if present then
			body = present.Position
		end
		pose(it, math.min(t, DURATION), body, mine.center, reach, workspace.CurrentCamera.CFrame.Position)
		for _, arc in arcs do
			local age = t - arc.at
			poseArc(arc, age, body)
			if age >= 0 and not arc.hit then
				arc.hit = true
				shock(it.base, arc.goal, arc.part)
			end
		end
	end
	step()
	it.folder.Parent = workspace
	local running = RunService.PreRender:Connect(step)
	task.delay(math.max(DURATION, GROWN + SHOCK_ALL) + 0.1, function()
		running:Disconnect()
		it.folder:Destroy()
		if storm == mine then
			storm = nil
		end
	end)
end

-- Une balle vient d'éclater (Controllers/Balls). Si c'est la tempête : un arc ira la toucher, et on renvoie dans combien
-- de secondes l'effacer. Sinon nil : elle s'efface tout de suite.
function AuraStormFx.catch(part: BasePart, position: Vector3): number?
	local now = storm
	if not now or os.clock() - now.start > AFTER then
		return nil
	end
	local far = Vector3.new(position.X - now.center.X, 0, position.Z - now.center.Z).Magnitude
	local at = reachedAt(far / now.reach)
	now.arc(position, at, part)
	return math.max(now.start + at + SHOCK - os.clock(), 0)
end

local function turnSwirls()
	local now = os.clock()
	for target, swirl in swirls do
		local root = rootOf(target)
		if root then
			place(swirl, ground(root.Position), SWIRL * (1 + 0.05 * math.sin(now * 5)), now * 1.8 % (2 * math.pi), 0.1)
		end
	end
end

-- Petit anneau aux pieds : la tempête de cette vague est prête.
function AuraStormFx.update(target: Player)
	local ready = target.Parent == Players
		and target:GetAttribute("AuraStorm") == true
		and target:GetAttribute("Alive") == true
		and ReplicatedStorage:GetAttribute("Phase") == "Wave"
		and not spent[target]
	local swirl = swirls[target]
	if ready and not swirl then
		local new = disc(workspace, "AuraStormSwirl", IMAGES.ring)
		swirls[target] = new
		turnSwirls()
	elseif swirl and not ready then
		swirl.part:Destroy()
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
	AuraStormFx.update(target) -- range son anneau
	spent[target] = nil
end

function AuraStormFx.start()
	ReplicatedStorage:GetAttributeChangedSignal("Phase"):Connect(function()
		if ReplicatedStorage:GetAttribute("Phase") == "Wave" then
			table.clear(spent) -- une tempête par vague (Systems/CardReactions)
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
		ContentProvider:PreloadAsync(list, function(id: string, status: Enum.AssetFetchStatus)
			broken[id] = status ~= Enum.AssetFetchStatus.Success
		end)
	end)
end

AuraStormFx.newScene, AuraStormFx.pose = newScene, pose -- essais dans Studio : figer la tempête à un instant donné

return AuraStormFx
