--!strict
-- Carte Tempête d'aura (appelé par Controllers/BonusFx), vu par tous. Affichage seulement.
--   Tempête (AuraStormAt), « l'œil de la tempête » : une spirale de vent doré s'enroule au sol de toute l'arène autour du
--   joueur, l'électricité court dans l'herbe. Les balles que le serveur vient de faire éclater (BallPopped, au même instant)
--   deviennent des filets de lumière que son aura aspire. Elle monte, puis explose (BURST) : colonne, souffle, étincelles.
--   Entre deux : une petite spirale aux pieds tant que la tempête de cette vague n'est pas partie.
-- Rien que de la lumière (LightEmission), au sol ou derrière le joueur : elle ne cache ni lui ni les vraies balles. Pas de
-- foudre qui tombe du ciel : c'est le palier x250 du combo (Controllers/ComboFx).
-- Images : art/cartes-bonus/effets/tempete.py.

local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Ballistics = require(ReplicatedStorage.Shared.Util.Ballistics)
local Net = require(ReplicatedStorage.Shared.Net)
local Sounds = require(script.Parent.Sounds)

local AuraStormFx = { Place = "Match" } -- partie seulement (Shared/Bootstrap)

-- Images à publier au nom du groupe ; vide : rien ne s'affiche à cet endroit.
local IMAGES = {
	aura = "", -- aura.png
	wind = "", -- vent.png
	bolts = "", -- foudre.png
	wave = "", -- onde.png
	glow = "", -- lueur.png
}

-- Réglages visuels. Secondes depuis le départ de la tempête.
local BURST, DURATION = 1.15, 2 -- l'explosion (le son tombe dessus), tout a disparu
local WAVE_TIME = 0.5 -- le souffle traverse l'arène
local CAUGHT = 0.85 -- voyage d'une balle éclatée jusqu'au joueur
local BEFORE, AFTER = 0.12, 0.35 -- balles éclatées autour du départ qui sont aspirées
local MAX_BALLS = 14 -- mobile : au-delà, la balle éclate comme d'habitude
local FLICKER = 0.07 -- l'électricité change de place
-- Studs.
local AURA_WIDE, AURA_HIGH = 11, 15 -- l'aura pendant la montée
local PILLAR_HIGH = 34 -- la colonne de l'explosion
local BOLTS = 0.75 -- électricité au sol : part du rayon de l'arène
local SWIRL = 6.5 -- petite spirale aux pieds
local AMBER, GOLD, PALE = Color3.fromRGB(255, 118, 20), Color3.fromRGB(255, 170, 60), Color3.fromRGB(255, 226, 160)
local WARM = Color3.fromRGB(255, 205, 160) -- teinte des images au sol : sans elle, l'or vire au citron sur l'herbe

type Orb = { spot: Attachment, from: Vector3, start: number, life: number, angle: number, done: boolean }
type Storm = { start: number, count: number, catch: (position: Vector3) -> () }
type Disc = { part: Part, beam: Beam, a: Attachment, b: Attachment }

local spent: { [Player]: boolean } = {} -- tempête déjà partie pendant cette vague
local pops: { { at: number, position: Vector3 } } = {} -- dernières balles éclatées
local storms: { Storm } = {}
local swirls: { [Player]: Disc } = {}
local link: RBXScriptConnection? = nil

local function rootOf(target: Player): BasePart?
	local character = target.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

local function holder(name: string): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.CastShadow = false
	part.Transparency = 1
	part.Size = Vector3.one * 0.1
	return part
end

local function ribbon(parent: Part, image: string, emission: number): (Beam, Attachment, Attachment)
	local a, b = Instance.new("Attachment"), Instance.new("Attachment")
	a.Parent, b.Parent = parent, parent
	local beam = Instance.new("Beam")
	beam.Attachment0, beam.Attachment1 = a, b
	beam.Texture = image
	beam.TextureMode = Enum.TextureMode.Stretch
	beam.TextureLength = 1
	beam.TextureSpeed = 0
	beam.LightEmission = emission
	beam.LightInfluence = 0
	beam.Segments = 1
	beam.Parent = parent
	return beam, a, b
end

-- Image posée à plat sur le sol, en lumière (un SurfaceGui ne sait pas briller).
local function disc(parent: Instance, image: string, emission: number, brightness: number): Disc
	local part = holder("AuraStormDisc")
	local beam, a, b = ribbon(part, image, emission)
	beam.FaceCamera = false
	beam.Brightness = brightness
	beam.Color = ColorSequence.new(WARM)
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

local function sparks(parent: Instance, props: { [string]: any }): ParticleEmitter
	local emitter = Instance.new("ParticleEmitter")
	emitter.Enabled = false
	emitter.Texture = IMAGES.glow
	emitter.LightEmission = 1
	emitter.LightInfluence = 0
	emitter.Color = ColorSequence.new(PALE, AMBER)
	for name, value in props do
		(emitter :: any)[name] = value
	end
	emitter.Parent = parent
	return emitter
end

-- Une balle éclatée devient un point de lumière qui laisse un filet derrière lui.
local function newOrb(parent: Part, position: Vector3): Attachment
	local spot, low = Instance.new("Attachment"), Instance.new("Attachment")
	spot.Parent, low.Parent = parent, spot
	low.Position = Vector3.new(0, -0.5, 0)
	spot.WorldPosition = position
	local high = Instance.new("Attachment")
	high.Position = Vector3.new(0, 0.5, 0)
	high.Parent = spot
	local trail = Instance.new("Trail")
	trail.Attachment0, trail.Attachment1 = high, low
	trail.Texture = IMAGES.glow -- étirée sur toute la longueur : bords et bouts fondus
	trail.TextureMode = Enum.TextureMode.Stretch
	trail.Lifetime = 0.28
	trail.FaceCamera = true
	trail.LightEmission = 1
	trail.LightInfluence = 0
	trail.Brightness = 1
	trail.Color = ColorSequence.new(GOLD, AMBER)
	trail.WidthScale = NumberSequence.new(1.1, 0.2)
	trail.Transparency = NumberSequence.new(0.1, 0.6)
	trail.Parent = spot
	local core = sparks(spot, {
		LockedToPart = true,
		Lifetime = NumberRange.new(CAUGHT + 0.2),
		Speed = NumberRange.new(0),
		Size = NumberSequence.new(1.7, 0.6),
		Color = ColorSequence.new(GOLD),
		Brightness = 2,
	})
	core:Emit(1)
	return spot
end

type Scene = {
	folder: Folder,
	base: Part, -- aux pieds du joueur
	shade: Disc,
	wind: Disc,
	bolts: Disc,
	wave: Disc,
	aura: { { beam: Beam, top: Attachment, wide: number, high: number } },
	light: PointLight,
	rise: ParticleEmitter,
	blast: ParticleEmitter,
	blown: boolean,
}

local function newScene(): Scene
	local folder = Instance.new("Folder")
	folder.Name = "AuraStorm"
	local base = holder("AuraStormBase")
	base.Parent = folder
	local shade = disc(folder, IMAGES.glow, 0, 1) -- le sol s'assombrit un peu : la lumière ressort dans toutes les arènes
	shade.beam.Color = ColorSequence.new(Color3.fromRGB(20, 8, 26))
	local wind = disc(folder, IMAGES.wind, 1, 1.2)
	local bolts = disc(folder, IMAGES.bolts, 1, 1.5)
	local wave = disc(folder, IMAGES.wave, 1, 1.6)
	local aura = {}
	for i, one in { { wide = 1.25, high = 0.8, speed = 1.1 }, { wide = 0.85, high = 1.1, speed = 1.7 } } do
		local beam, bottom, top = ribbon(base, IMAGES.aura, 0.9)
		bottom.Position = Vector3.new(0, -0.6, 0)
		beam.FaceCamera = true
		beam.Segments = 10
		beam.TextureMode = Enum.TextureMode.Static
		beam.TextureLength = 13 * one.high
		beam.TextureSpeed = -one.speed -- l'énergie monte
		beam.Brightness = 2.2
		beam.ZOffset = -1.5 - 0.2 * i -- derrière le joueur
		aura[i] = { beam = beam, top = top, wide = one.wide, high = one.high }
	end
	local light = Instance.new("PointLight")
	light.Color = AMBER
	light.Shadows = false
	light.Brightness = 0
	light.Parent = base
	local rise = sparks(base, { -- poussière d'or arrachée du sol
		Shape = Enum.ParticleEmitterShape.Cylinder,
		ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume,
		Rate = 34,
		Lifetime = NumberRange.new(0.4, 0.8),
		Speed = NumberRange.new(8, 18),
		EmissionDirection = Enum.NormalId.Top,
		SpreadAngle = Vector2.new(8, 8),
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 0) }),
		Squash = NumberSequence.new(1.5),
		Orientation = Enum.ParticleOrientation.VelocityParallel,
		Brightness = 2,
	})
	local blast = sparks(base, {
		Lifetime = NumberRange.new(0.45, 0.85),
		Speed = NumberRange.new(30, 70),
		EmissionDirection = Enum.NormalId.Top,
		SpreadAngle = Vector2.new(82, 82),
		Drag = 3,
		Acceleration = Vector3.new(0, -26, 0),
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.9), NumberSequenceKeypoint.new(1, 0) }),
		Squash = NumberSequence.new(2),
		Orientation = Enum.ParticleOrientation.VelocityParallel,
		Brightness = 3,
	})
	return {
		folder = folder,
		base = base,
		shade = shade,
		wind = wind,
		bolts = bolts,
		wave = wave,
		aura = aura,
		light = light,
		rise = rise,
		blast = blast,
		blown = false,
	}
end

-- Pose toute la scène telle qu'elle est à la seconde `t` : on peut aussi la figer pour la regarder.
local function pose(it: Scene, t: number, feet: Vector3)
	local _, radius = Ballistics.arena()
	local charge = math.clamp(t / BURST, 0, 1)
	local after = math.max(t - BURST, 0)
	local leave = math.clamp(after / (DURATION - BURST), 0, 1)
	local open = 1 - (1 - math.clamp(t / 0.3, 0, 1)) ^ 3
	it.base.CFrame = CFrame.new(feet)

	place(it.shade, feet, radius * 1.25 * open, 0, 1 - 0.7 * open * (1 - leave))
	-- Le vent se resserre vers l'œil en accélérant, puis il est soufflé.
	local wide = if after > 0 then 0.7 + 0.6 * leave else (1.05 - 0.35 * charge ^ 2) * open
	local blown = math.clamp(after / 0.4, 0, 1)
	place(
		it.wind,
		feet + Vector3.new(0, 0.03, 0),
		radius * wide,
		1.2 * t + 4 * charge ^ 3,
		1 - 0.95 * open * (1 - blown)
	)

	local step = math.floor(t / FLICKER)
	local lit = if after > 0 then (1 - leave) ^ 1.5 else 0.25 + 0.6 * charge
	local flash = if step * 7 % 5 < 2 then 0.35 else 1 -- elle crépite
	local reach = radius * BOLTS * (0.35 + 0.65 * charge) * (1 + 0.35 * leave)
	place(it.bolts, feet + Vector3.new(0, 0.06, 0), reach, step * 2.4, 1 - lit * flash * open)

	local gone = math.clamp(after / WAVE_TIME, 0, 1)
	local size = radius * 1.1 * (1 - (1 - gone) ^ 2)
	local seen = if after > 0 then 1 - math.clamp((gone - 0.55) / 0.45, 0, 1) else 0
	place(it.wave, feet + Vector3.new(0, 0.09, 0), math.max(size, 0.1), 0, 1 - seen)

	-- L'aura : elle grandit en battant, jaillit en colonne, puis s'amincit.
	local surge = 1 - (1 - math.clamp(after / 0.16, 0, 1)) ^ 2
	local beat = 1 + 0.06 * math.sin(t * 34)
	for _, one in it.aura do
		local high = AURA_HIGH * (0.45 + 0.55 * charge) * open * beat
		high = (high + (PILLAR_HIGH - high) * surge) * one.high
		local thick = AURA_WIDE * (0.7 + 0.3 * charge) * one.wide * (1 - 0.1 * surge) * (1 - 0.75 * leave)
		one.top.Position = Vector3.new(0, high, 0)
		one.beam.Width0, one.beam.Width1 = thick, thick * (0.45 + 0.35 * surge)
		local clear = 1 - (1 - leave) ^ 2.2 * open -- vite transparente : une balle peut passer derrière
		one.beam.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.18, clear),
			NumberSequenceKeypoint.new(0.55, math.min(clear + 0.25, 1)),
			NumberSequenceKeypoint.new(1, 1),
		})
	end
	it.light.Range = 18 + 14 * charge + 28 * surge
	it.light.Brightness = (1 + 2 * charge) * open * beat * (1 - leave) + 2.5 * math.max(surge - 2.2 * leave, 0)
	it.rise.Enabled = t < BURST
	if after > 0 and not it.blown then
		it.blown = true
		it.blast:Emit(38)
	end
end

local function ground(position: Vector3): Vector3
	return Vector3.new(position.X, Ballistics.arena().Y + 0.27, position.Z)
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
	local it = newScene()
	local orbs: { Orb } = {}
	local storm: Storm = { start = os.clock(), count = 0, catch = nil :: any }
	function storm.catch(position: Vector3)
		if storm.count >= MAX_BALLS then
			return
		end
		storm.count += 1
		local out = position - body
		table.insert(orbs, {
			spot = newOrb(it.base, position),
			from = position,
			start = os.clock(),
			life = CAUGHT * (0.8 + 0.2 * math.random()),
			angle = math.atan2(out.Z, out.X),
			done = false,
		})
	end
	table.insert(storms, storm)

	-- Où est un filet de lumière : il suit la spirale du vent en rasant le sol, puis entre dans l'aura.
	local function orbAt(orb: Orb, u: number): Vector3
		local far = Vector3.new(orb.from.X - body.X, 0, orb.from.Z - body.Z).Magnitude
		local radius = far * (1 - u ^ 2.2)
		local angle = orb.angle - 1.5 * math.pi * u ^ 1.6
		local height = orb.from.Y + (body.Y - orb.from.Y) * u + 1.5 * math.sin(math.pi * u)
		return Vector3.new(body.X + math.cos(angle) * radius, height, body.Z + math.sin(angle) * radius)
	end

	local function step()
		local now = os.clock()
		local present = rootOf(target)
		if present then
			body = present.Position
		end
		pose(it, math.min(now - storm.start, DURATION), ground(body))
		for _, orb in orbs do
			local u = (now - orb.start) / orb.life
			if u < 1 then
				orb.spot.WorldPosition = orbAt(orb, u)
			elseif not orb.done then
				orb.done = true
				orb.spot:Destroy()
			end
		end
	end
	for _, one in pops do -- les balles ont pu éclater juste avant
		if os.clock() - one.at <= BEFORE then
			storm.catch(one.position)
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
	task.delay(DURATION + 0.1, function()
		running:Disconnect()
		it.folder:Destroy()
	end)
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

-- Petite spirale aux pieds : la tempête de cette vague est prête.
function AuraStormFx.update(target: Player)
	local ready = target.Parent == Players
		and target:GetAttribute("AuraStorm") == true
		and target:GetAttribute("Alive") == true
		and ReplicatedStorage:GetAttribute("Phase") == "Wave"
		and not spent[target]
	local swirl = swirls[target]
	if ready and not swirl then
		local new = disc(workspace, IMAGES.wind, 1, 1.8)
		new.part.Name = "AuraStormSwirl"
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
	AuraStormFx.update(target) -- range sa spirale
	spent[target] = nil
end

function AuraStormFx.start()
	Net.onClient("BallPopped", function(_id: number, position: Vector3)
		local now = os.clock()
		while pops[1] and now - pops[1].at > BEFORE do
			table.remove(pops, 1)
		end
		table.insert(pops, { at = now, position = position })
		local storm = storms[#storms]
		if storm then
			storm.catch(position)
		end
	end)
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
