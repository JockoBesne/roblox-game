--!strict
-- Carte Tempête d'aura (appelé par Controllers/BonusFx), vu par tous. Affichage seulement.
--   Tempête (AuraStormAt) : le symbole de la carte jaillit au-dessus du joueur, un éclair doré part de lui vers chaque balle que
--   le serveur fait éclater (BallPopped, au même instant), et une vague court au sol jusqu'au bord de l'arène. Un seul éclat,
--   jamais de clignotement ; les balles ont déjà disparu, rien n'est caché.
--   Entre deux : quelques petits arcs aux mains tant que la tempête de cette vague n'est pas partie.
-- Pas de foudre qui tombe du ciel : c'est le palier x250 du combo (Controllers/ComboFx).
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
	bolt = "", -- eclair.png : se répète dans la longueur
	sign = "", -- symbole.png
	hit = "", -- impact.png
	wave = "", -- vague.png
	spark = "", -- etincelle.png
}

-- Réglages visuels.
local BEFORE, AFTER = 0.12, 0.35 -- secondes : balles éclatées autour de la tempête qui reçoivent un éclair
local MAX_BOLTS = 16 -- mobile : au-delà, la balle éclate comme d'habitude
local REACH, HOLD, BOLT_TIME = 0.07, 0.16, 0.42 -- secondes : l'éclair touche la balle, commence à s'amincir, a disparu
local BOLT_WIDTH, BOLT_LENGTH = 3, 12 -- studs : largeur de la bande, longueur d'un motif
local HIT = 1.9 -- studs : rayon de l'éclat
local SIGN, SIGN_UP = 1.5, 4.6 -- studs : rayon du symbole, hauteur au-dessus de la poitrine
local WAVE_TIME = 0.75 -- secondes
local ARCS = 8 -- petits arcs par seconde et par main

local spent: { [Player]: boolean } = {} -- tempête déjà partie pendant cette vague
local pops: { { at: number, position: Vector3 } } = {} -- dernières balles éclatées
type Storm = { target: Player, start: number, count: number, bolt: (position: Vector3) -> () }
local storms: { Storm } = {}

local function chestOf(target: Player): BasePart?
	local character = target.Character
	local chest = character and (character:FindFirstChild("UpperTorso") or character:FindFirstChild("HumanoidRootPart"))
	return if chest and chest:IsA("BasePart") then chest else nil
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

-- Un seul dessin qui jaillit, tient, puis s'efface en grossissant un peu.
local function pop(parent: Instance, image: string, radius: number, life: number, turn: number)
	local emitter = Instance.new("ParticleEmitter")
	emitter.Enabled = false
	emitter.Texture = image
	emitter.LightInfluence = 0
	emitter.Brightness = 1.7
	emitter.Lifetime = NumberRange.new(life)
	emitter.Speed = NumberRange.new(0)
	emitter.Rotation = NumberRange.new(-turn, turn)
	emitter.ZOffset = 1
	emitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.3 * radius),
		NumberSequenceKeypoint.new(0.2, 1.12 * radius),
		NumberSequenceKeypoint.new(0.35, radius),
		NumberSequenceKeypoint.new(1, 1.15 * radius),
	})
	emitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.5, 0),
		NumberSequenceKeypoint.new(1, 1),
	})
	emitter.Parent = parent
	emitter:Emit(1)
end

local function wave(feet: Vector3)
	local _, radius = Ballistics.arena()
	local plate = holder(Vector3.new(radius * 2, 0.05, radius * 2))
	plate.Position = feet
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Top
	gui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	gui.CanvasSize = Vector2.new(1024, 1024)
	gui.LightInfluence = 0
	gui.Brightness = 1.7
	local label = Instance.new("ImageLabel")
	label.BackgroundTransparency = 1
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.Position = UDim2.fromScale(0.5, 0.5)
	label.Image = IMAGES.wave
	label.Parent = gui
	gui.Parent = plate
	local start = os.clock()
	local function step()
		local u = math.min((os.clock() - start) / WAVE_TIME, 1)
		local size = 0.04 + 0.96 * (1 - (1 - u) ^ 2)
		label.Size = UDim2.fromScale(size, size)
		label.Rotation = 40 * u
		label.ImageTransparency = math.max(0, u - 0.45) / 0.55
	end
	step()
	plate.Parent = workspace
	local running = RunService.PreRender:Connect(step)
	task.delay(WAVE_TIME, function()
		running:Disconnect()
		plate:Destroy()
	end)
end

-- La tempête part de ce joueur.
function AuraStormFx.strike(target: Player)
	spent[target] = true
	AuraStormFx.update(target)
	local chest = chestOf(target)
	if not chest then
		return
	end
	Sounds.moment("AuraStorm", target == Players.LocalPlayer)
	local base = holder(Vector3.one * 0.1)
	base.Position = chest.Position
	local hand = Instance.new("Attachment") -- départ des éclairs, il suit le joueur
	hand.Parent = base
	local above = Instance.new("Attachment")
	above.Position = Vector3.new(0, SIGN_UP, 0)
	above.Parent = base
	base.Parent = workspace

	local bolts: { { beam: Beam, tip: Attachment, goal: Vector3, start: number } } = {}
	local storm: Storm = { target = target, start = os.clock(), count = 0, bolt = nil :: any }
	function storm.bolt(position: Vector3)
		if storm.count >= MAX_BOLTS then
			return
		end
		storm.count += 1
		local tip = Instance.new("Attachment")
		tip.WorldPosition = base.Position
		tip.Parent = base
		local beam = Instance.new("Beam")
		beam.Attachment0, beam.Attachment1 = hand, tip
		beam.Texture = IMAGES.bolt
		beam.TextureMode = Enum.TextureMode.Wrap
		beam.TextureLength = BOLT_LENGTH
		beam.TextureSpeed = 0
		beam:SetTextureOffset(math.random())
		beam.FaceCamera = true
		beam.LightInfluence = 0
		beam.Brightness = 1.7
		beam.Segments = 1
		beam.Transparency = NumberSequence.new(0)
		beam.Parent = base
		table.insert(bolts, { beam = beam, tip = tip, goal = position, start = os.clock() })
		local spot = Instance.new("Attachment")
		spot.Parent = base
		spot.WorldPosition = position
		task.delay(REACH * 0.7, pop, spot, IMAGES.hit, HIT, 0.4, 180)
	end
	table.insert(storms, storm)

	local function step()
		local body = chestOf(target)
		if body then
			hand.WorldPosition = body.Position
			above.WorldPosition = body.Position + Vector3.new(0, SIGN_UP, 0)
		end
		for _, bolt in bolts do
			local t = os.clock() - bolt.start
			local from = hand.WorldPosition
			bolt.tip.WorldPosition = from:Lerp(bolt.goal, math.clamp(t / REACH, 0.05, 1))
			local left = 1 - math.clamp((t - HOLD) / (BOLT_TIME - HOLD), 0, 1) -- il s'amincit au lieu de clignoter
			bolt.beam.Width0, bolt.beam.Width1 = BOLT_WIDTH * left, BOLT_WIDTH * left
			bolt.beam.Enabled = left > 0
		end
	end
	local running = RunService.PreRender:Connect(step)
	pop(above, IMAGES.sign, SIGN, 0.8, 0)
	wave(Vector3.new(chest.Position.X, Ballistics.arena().Y + 0.27, chest.Position.Z))
	for _, one in pops do -- les balles ont pu éclater juste avant
		if os.clock() - one.at <= BEFORE then
			storm.bolt(one.position)
		end
	end
	task.delay(AFTER, function()
		local i = table.find(storms, storm)
		if i then
			table.remove(storms, i)
		end
	end)
	task.delay(AFTER + 1, function()
		running:Disconnect()
		base:Destroy()
	end)
end

-- Petits arcs aux mains : la tempête de cette vague est prête.
function AuraStormFx.update(target: Player)
	local character = target.Character
	local ready = target:GetAttribute("AuraStorm") == true
		and target:GetAttribute("Alive") == true
		and ReplicatedStorage:GetAttribute("Phase") == "Wave"
		and not spent[target]
	for _, name in { "LeftHand", "RightHand" } do
		local hand = character and character:FindFirstChild(name)
		if not hand then
			continue
		end
		local arcs = hand:FindFirstChild("AuraStormArcs") :: ParticleEmitter?
		if ready and not arcs then
			local new = Instance.new("ParticleEmitter")
			new.Name = "AuraStormArcs"
			new.Texture = IMAGES.spark
			new.LightInfluence = 0
			new.Brightness = 1.7
			new.Size = NumberSequence.new(0.55, 0.4)
			new.Lifetime = NumberRange.new(0.18, 0.28)
			new.Rate = ARCS
			new.Speed = NumberRange.new(0.5, 1.5)
			new.SpreadAngle = Vector2.new(180, 180)
			new.Rotation = NumberRange.new(0, 360)
			new.LockedToPart = true
			new.Parent = hand
		elseif arcs and not ready then
			arcs:Destroy()
		end
	end
end

function AuraStormFx.forget(target: Player)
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
			storm.bolt(position)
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

return AuraStormFx
