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

-- Images à publier au nom du groupe ; vide : rien ne s'affiche à cet endroit.
local IMAGES = {
	aura = "", -- aura.flipbook.png : 4 x 4 cases de 256
	ring = "", -- cercle.png
	wind = "", -- vent.png
	bolt = "", -- eclair.png
	shock = "", -- choc.flipbook.png : 2 x 2 cases de 256
}

-- Réglages visuels. Secondes depuis le départ de la tempête.
local OPEN, GROWN = 0.2, 0.85 -- l'anneau part de l'aura, il couvre toute l'arène (le grand choc du son)
local DURATION = 1.35 -- tout a disparu
local ARC = 0.26 -- durée d'un arc
local SHOCK = 0.2 -- la balle touchée crépite, puis disparaît
local AFTER = 0.4 -- balles éclatées jusque-là après le départ : pour cette tempête
local MAX_ARCS = 16 -- mobile : au-delà, la balle attend l'anneau mais sans arc
local FLICKER = 0.045 -- un arc change de forme
-- Studs.
local AURA = 9
local RING_LINE = 0.75 -- place de l'anneau dans son image (1 = le bord)
local ARC_WIDE, ARC_LONG = 4, 8 -- largeur d'un arc, longueur couverte par une image
local SWIRL = 3.1 -- rayon du petit anneau aux pieds
local GOLD = Color3.fromRGB(255, 190, 64)

type Arc = { beam: Beam, tip: Attachment, goal: Vector3, at: number, part: BasePart?, hit: boolean }
type Storm = {
	start: number,
	center: Vector3,
	reach: number,
	count: number,
	arc: (goal: Vector3, at: number, part: BasePart?) -> (),
}
type Disc = { part: Part, beam: Beam, a: Attachment, b: Attachment }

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
	beam.Parent = parent
	return beam, a, b
end

-- Image posée à plat sur le sol.
local function disc(parent: Instance, name: string, image: string): Disc
	local part = holder(name, Vector3.one * 0.1)
	local beam, a, b = ribbon(part, image)
	beam.FaceCamera = false
	part.Parent = parent
	return { part = part, beam = beam, a = a, b = b }
end

local function place(it: Disc, center: Vector3, radius: number, turn: number, clear: number)
	it.part.CFrame = CFrame.new(center) * CFrame.Angles(0, turn, 0)
	it.a.CFrame = CFrame.new(-radius, 0, 0) * CFrame.Angles(math.pi / 2, 0, 0) -- la largeur du ruban, à plat
	it.b.CFrame = CFrame.new(radius, 0, 0) * CFrame.Angles(math.pi / 2, 0, 0)
	it.beam.Width0, it.beam.Width1 = radius * 2, radius * 2
	it.beam.Transparency = NumberSequence.new(math.clamp(clear, 0, 1))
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
	emitter.FlipbookLayout = Enum.ParticleFlipbookLayout.Grid2x2
	emitter.FlipbookMode = Enum.ParticleFlipbookMode.Loop
	emitter.FlipbookFramerate = NumberRange.new(20)
	emitter.FlipbookStartRandom = true
	emitter.LightEmission = 0.25
	emitter.LightInfluence = 0
	emitter.Brightness = 1.8
	emitter.ZOffset = 1.5
	emitter.Lifetime = NumberRange.new(SHOCK + 0.14)
	emitter.Speed = NumberRange.new(0)
	emitter.Rotation = NumberRange.new(0, 360)
	-- Serrée sur la balle, puis s'ouvre quand elle disparaît. Taille d'une particule = moitié de sa largeur.
	emitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, size * 0.7),
		NumberSequenceKeypoint.new(0.6, size * 0.8),
		NumberSequenceKeypoint.new(1, size * 1.35),
	})
	emitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.75, 0),
		NumberSequenceKeypoint.new(1, 1),
	})
	emitter.Parent = spot
	emitter:Emit(1)
end

type Scene = { folder: Folder, base: Part, aura: Part, label: ImageLabel, ring: Disc, wind: Disc, light: PointLight }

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
	return {
		folder = folder,
		base = base,
		aura = aura,
		label = label,
		ring = disc(folder, "AuraStormRing", IMAGES.ring),
		wind = disc(folder, "AuraStormWind", IMAGES.wind),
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
	local pulse = math.max(1 - math.abs(t - GROWN) / 0.12, 0) -- elle gonfle au moment du grand choc
	local size = AURA * (0.5 + 0.5 * lit + 0.14 * math.sin(math.pi * lit) + 0.22 * pulse)
	it.aura.Size = Vector3.new(size, size * (1 + 0.35 * leave), 0.05)
	local middle = body + Vector3.new(0, 0.2 * size * (1 + 0.6 * leave), 0)
	it.aura.CFrame = CFrame.lookAt(middle, eye) * CFrame.new(0, 0, 1.2) -- derrière le joueur
	local cell = math.floor(t * 20) % 16
	it.label.ImageRectOffset = Vector2.new(cell % 4, cell // 4) * 256
	it.label.ImageTransparency = 1 - lit * (1 - leave)

	local radius = math.max(reach * grown(t) * (1 + 0.12 * leave), 2.4 * lit)
	place(it.ring, center, radius / RING_LINE, 0.9 * t, 1 - lit * (1 - leave))
	place(it.wind, center - Vector3.new(0, 0.03, 0), radius * 0.95, 5 * t, 1 - 0.75 * lit * (1 - leave) ^ 2)
	it.light.Range = 16 + 40 * grown(t)
	it.light.Brightness = (1.2 + 1.6 * pulse) * lit * (1 - leave)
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
		local beam, hand, tip = ribbon(it.base, IMAGES.bolt)
		hand.Name = "Hand"
		beam.FaceCamera = true
		beam.TextureMode = Enum.TextureMode.Wrap
		beam.TextureLength = ARC_LONG
		beam.Brightness = 2
		beam.Enabled = false
		table.insert(arcs, { beam = beam, tip = tip, goal = goal, at = at, part = part, hit = false })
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
			arc.beam.Enabled = age >= 0 and age < ARC
			if age < 0 or age >= ARC then
				continue
			end
			local way = arc.goal - body
			local from = arc.beam.Attachment0 :: Attachment
			from.WorldPosition = body + (if way.Magnitude > 0.1 then way.Unit * 1.6 else Vector3.zero) -- le bord de l'aura
			arc.tip.WorldPosition = arc.goal
			local flick = math.floor(age / FLICKER)
			arc.beam:SetTextureOffset(flick * 0.37 % 1)
			local wide = ARC_WIDE * (if flick % 2 == 0 then 1 else 0.75) * (1 - 0.6 * (age / ARC) ^ 2)
			arc.beam.Width0, arc.beam.Width1 = wide * 0.8, wide
			arc.beam.Transparency = NumberSequence.new(math.max(0, age / ARC - 0.6) / 0.4)
			if not arc.hit then
				arc.hit = true
				shock(it.base, arc.goal, arc.part)
			end
		end
	end
	step()
	it.folder.Parent = workspace
	local running = RunService.PreRender:Connect(step)
	task.delay(DURATION + 0.35, function()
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
			place(
				swirl,
				ground(root.Position),
				SWIRL / 2 * (1 + 0.05 * math.sin(now * 5)),
				now * 3.2 % (2 * math.pi),
				0.1
			)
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
		ContentProvider:PreloadAsync(list)
	end)
end

AuraStormFx.newScene, AuraStormFx.pose = newScene, pose -- essais dans Studio : figer la tempête à un instant donné

return AuraStormFx
