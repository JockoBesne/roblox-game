--!strict
-- Fin de l'Inferno : le joueur « mog » le vampire (issue #253 ; GAME.md section 4, « La vague 25 »).
-- Vague 25 survécue (Phase End, Won) : caméra au ras du sol derrière le joueur, face au géant ; il lui tourne le dos,
-- croise les bras, son aura explose ; le vampire rate son « 6-7 », ses boules de feu s'éteignent, il s'enfonce derrière
-- les gradins, ses yeux clignotent puis s'éteignent, et « MOGGED » tombe à l'écran.
-- Côté client seulement, rien à valider. Le héros est une copie du joueur posée au centre de l'arène : la caméra fait
-- toujours le même trajet, sans mur devant, et le vrai personnage (caché) reste où le serveur l'a mis. Chaque
-- survivant se voit en héros ; un joueur éliminé voit un des survivants.
-- Réglage « Effets de caméra » à 0 : ni caméra ni copie, la même scène se passe autour du vrai personnage.
-- Tout est remis en place dès que la phase quitte End. Le récap attend la fin (Config.Round.VictoryRecapDelay).
-- Workspace.Arena.Decor (posé par blender/inferno.luau) : pièces ancrées Inferno_Vampire*, bras de Controllers/SixSeven.

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Texts = require(ReplicatedStorage.Shared.Texts)
local Cartoon = require(script.Parent.Cartoon)
local ComboFx = require(script.Parent.ComboFx)
local Freeze = require(script.Parent.Freeze)
local Images = require(script.Parent.Images)
local Quality = require(script.Parent.Quality)
local Recap = require(script.Parent.Recap)
local Settings = require(script.Parent.Settings)
local SixSeven = require(script.Parent.SixSeven)
local Sounds = require(script.Parent.Sounds)

local Mogged = { Place = "Match" } -- partie seulement (Shared/Bootstrap)

-- Réglages visuels (le graphiste peut les ajuster ici).
local AT = { -- secondes depuis la fin de la vague 25
	Turn = 0.9, -- il tourne le dos au vampire
	Aura = 1.25, -- son aura explose, les compteurs partent
	Fail = 1.9, -- le vampire rate son « 6-7 »
	Puff = 2.55, -- ses boules de feu s'éteignent
	Sink = 2.8, -- il s'enfonce…
	Peek = 3.4, -- …jusqu'aux yeux, qui dépassent des gradins
	Dark = 3.9, -- ses yeux s'éteignent
	Title = 4.1,
}
local PEEK, GONE = 34, 125 -- studs : enfoncé jusqu'aux yeux, puis cornes comprises
local COUNT_TIME = 1.1 -- secondes de défilement des compteurs
local SCORE = 999999 -- aura gagnée par le joueur, perdue par le vampire
local DEMON = 666666 -- aura du vampire au départ
local GOLD, AMBER = Color3.fromHex("FFD23C"), Color3.fromHex("FF9A0A")
local WARM = Color3.fromHex("FFF3C8")
local EYES, EYES_HOT, EYES_OFF = Color3.fromHex("FF2020"), Color3.fromHex("FF8468"), Color3.fromHex("14060A")
local RED_TINT, GOLD_TINT = Color3.fromHex("FFBDB0"), Color3.fromHex("FFECC4")
-- Images du groupe, communes avec l'aura R2-B (PR 201).
local FLAME = "rbxassetid://93882541118871" -- 4 × 4 images, une flamme jouée une fois
local HAZE = "rbxassetid://126175883842189"
local STAR = "rbxasset://textures/particles/sparkles_main.dds"
local GLOW = "rbxasset://textures/particles/explosion01_implosion_main.dds"
local WAVE = "rbxasset://textures/particles/explosion01_shockwave_main.dds"
local SMOKE = "rbxasset://textures/particles/explosion01_smoke_main.dds"
local STEP = "MoggedScene"

-- Pose du héros, bras croisés, menton levé, buste en arrière : rotation de chaque articulation (partie qui bouge).
-- Faite avec scripts/animate.mjs du skill roblox-vfx-animation.
local function turn(a: number, b: number, c: number, d: number, e: number, f: number, g: number, h: number, i: number)
	return CFrame.new(0, 0, 0, a, b, c, d, e, f, g, h, i)
end
local CROSSED: { [string]: CFrame } = {
	UpperTorso = CFrame.Angles(math.rad(7), 0, 0),
	Head = CFrame.Angles(math.rad(13), 0, 0),
	LeftUpperArm = turn(0.0944, -0.2356, -0.9673, -0.3163, 0.9142, -0.2535, 0.944, 0.3299, 0.0118),
	LeftLowerArm = CFrame.Angles(math.rad(95), 0, 0),
	RightUpperArm = turn(-0.1096, 0.2398, 0.9646, 0.8019, 0.5947, -0.0568, -0.5873, 0.7674, -0.2575),
	RightLowerArm = CFrame.Angles(math.rad(85), 0, 0),
	LeftUpperLeg = CFrame.Angles(0, 0, math.rad(-6.8)),
	LeftFoot = CFrame.Angles(0, 0, math.rad(-6.8)),
	RightUpperLeg = CFrame.Angles(0, 0, math.rad(6.8)),
	RightFoot = CFrame.Angles(0, 0, math.rad(6.8)),
}
local FACING = math.rad(-150) -- le héros tourne sur sa droite, presque face à la caméra

type Giant = {
	parts: { BasePart }, -- tout le vampire, sauf les bras et leurs boules de feu (Controllers/SixSeven)
	rest: { CFrame },
	arms: { SixSeven.Arm },
	pivot: Vector3, -- bas du corps : il se penche autour
	head: BasePart?,
	eyes: BasePart?,
	light: Light?,
	shine: number, -- force normale de cette lumière
}
type Scene = {
	began: number,
	base: CFrame, -- milieu du sol, -Z vers le vampire
	cinematic: boolean,
	giant: Giant?,
	root: BasePart?, -- celui du héros
	height: number, -- de son HumanoidRootPart au-dessus du sol
	joints: { [Instance]: string }, -- articulations de la copie : partie qu'elles font bouger
	pebbles: { BasePart },
	tint: ColorCorrectionEffect,
	made: { Instance }, -- tout ce qu'on a créé, détruit à la fin
	undo: { () -> () }, -- remet en place ce qu'on a caché ou éteint
	cues: { { at: number, run: () -> () } }, -- moments pas encore joués, dans l'ordre
	hidden: { Instance }, -- vrais personnages : la caméra de Roblox et le dash Fantôme les rendent visibles, on les recache
	strength: number, -- réglage « Effets de caméra », 0 à 1
}

local player = Players.LocalPlayer
local scene: Scene? = nil

local function ease(
	t: number,
	from: number,
	duration: number,
	style: Enum.EasingStyle?,
	way: Enum.EasingDirection?
): number
	local alpha = math.clamp((t - from) / duration, 0, 1)
	return TweenService:GetValue(alpha, style or Enum.EasingStyle.Sine, way or Enum.EasingDirection.InOut)
end

-- 1234567 → « 1,234,567 »
local function spaced(value: number): string
	local text = tostring(math.floor(math.abs(value)))
	local count = 1
	while count > 0 do
		text, count = string.gsub(text, "^(%d+)(%d%d%d)", "%1" .. Texts.ThousandsSeparator .. "%2")
	end
	return text
end

local function hue(color: Color3, last: Color3?): ColorSequence
	return ColorSequence.new(color, last or color)
end

local function curve(...: number): NumberSequence -- temps, valeur, temps, valeur…
	local list, keys = { ... }, {}
	for i = 1, #list, 2 do
		table.insert(keys, NumberSequenceKeypoint.new(list[i], list[i + 1]))
	end
	return NumberSequence.new(keys)
end

local function emitter(parent: Instance, texture: string, properties: { [string]: any }): ParticleEmitter
	local made = Instance.new("ParticleEmitter")
	made.Texture = texture
	made.Enabled, made.Rate = false, 0
	made.LightInfluence = 0
	for name, value in properties do
		(made :: any)[name] = value
	end
	made.Parent = parent
	return made
end

local function point(s: Scene, parent: Instance, position: Vector3): Attachment
	local made = Instance.new("Attachment")
	made.Position = position
	made.Parent = parent
	table.insert(s.made, made)
	return made
end

-- === Le vampire ====================================================================================================

local function findGiant(floor: BasePart, decor: Instance): Giant?
	local body = decor:FindFirstChild("Inferno_VampireBody")
	if not (body and body:IsA("BasePart")) then
		return nil
	end
	local arms = SixSeven.hold()
	local held = {}
	for _, arm in arms do
		held[arm.part], held[arm.fire] = true, true
	end
	local giant: Giant = {
		parts = {},
		rest = {},
		arms = arms,
		pivot = Vector3.new(body.Position.X, floor.Position.Y, body.Position.Z),
		head = nil,
		eyes = nil,
		light = nil,
		shine = 0,
	}
	for _, p in decor:GetChildren() do
		if p:IsA("BasePart") and not held[p] then
			-- Le médaillon n'a pas de nom : petite boule collée au corps.
			local medal = p:IsA("Part")
				and p.Shape == Enum.PartType.Ball
				and p.Size.X < 8
				and (p.Position - body.Position).Magnitude < 30
			if medal or string.find(p.Name, "^Inferno_Vampire") then
				table.insert(giant.parts, p)
				table.insert(giant.rest, p.CFrame)
			end
		end
	end
	local head, eyes = decor:FindFirstChild("Inferno_VampireHead"), decor:FindFirstChild("Inferno_VampireEyes")
	giant.head = if head and head:IsA("BasePart") then head else nil
	if eyes and eyes:IsA("BasePart") then
		giant.eyes = eyes
		giant.light = eyes:FindFirstChildWhichIsA("Light")
		giant.shine = if giant.light then giant.light.Brightness else 0
	end
	return giant
end

local function moveGiant(s: Scene, giant: Giant, t: number)
	-- Il se penche vers le joueur, sursaute quand l'aura explose, tremble en ratant son geste, puis s'enfonce.
	local lean = 4 * ease(t, 0, 0.7) - 9 * ease(t, AT.Aura, 0.15) + 5 * ease(t, AT.Fail, 0.5)
	local fear = ease(t, AT.Aura, 0.1) * (1 - ease(t, AT.Dark, 0.1))
	local sink = PEEK * ease(t, AT.Sink, AT.Peek - AT.Sink)
		+ (GONE - PEEK) * ease(t, AT.Dark + 0.12, 0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	local side = math.noise(t * 14, 0.5) * 2.2 * fear
	local spin = s.base.Rotation
	local offset = CFrame.new(giant.pivot)
		* spin
		* CFrame.new(side, -sink, 0)
		* CFrame.Angles(math.rad(lean), 0, 0)
		* spin:Inverse()
		* CFrame.new(-giant.pivot)
	local places = table.create(#giant.rest)
	for i, rest in giant.rest do
		places[i] = offset * rest
	end
	workspace:BulkMoveTo(giant.parts, places, Enum.BulkMoveMode.FireCFrameChanged)

	-- « Six… se… » : deux petits à-coups de plus en plus faibles, puis les deux mains retombent.
	local attempt = math.clamp((t - AT.Fail) / (AT.Puff - AT.Fail), 0, 1)
	local jerk = math.rad(20) * math.abs(math.sin(attempt * math.pi * 2)) * (1 - attempt * 0.7)
	local drop = ease(t, AT.Puff - 0.05, 0.4, Enum.EasingStyle.Bounce, Enum.EasingDirection.Out)
	for i, arm in giant.arms do
		-- Bras gauche : l'angle positif descend ; bras droit : il monte (Controllers/SixSeven).
		SixSeven.pose({ arm }, jerk + math.rad(if i == 1 then 48 else -22) * drop, offset)
	end

	local eyes, light = giant.eyes, giant.light
	if eyes then
		local glow = 0.5 - 0.5 * math.cos(t * 9) -- menaçant au début
		if t >= AT.Sink then
			glow = if math.floor((t - AT.Sink) ^ 1.6 * 8) % 2 == 0 then 0.4 else -1 -- clignote de plus en plus vite
		elseif t >= AT.Aura then
			glow = 0
		end
		local off = t >= AT.Dark or glow < 0
		eyes.Color = if off then EYES_OFF else EYES:Lerp(EYES_HOT, glow)
		if light then
			light.Enabled = not off
			light.Brightness = giant.shine * (1 + 2 * math.max(glow, 0))
		end
	end
end

-- Boules de feu soufflées comme des bougies : gerbe d'étincelles et bouffée de fumée.
local function puffOut(s: Scene, giant: Giant)
	Sounds.play("Flop")
	for _, arm in giant.arms do
		local ball = arm.fire
		local before = ball.Transparency
		for _, child in ball:GetChildren() do
			if child:IsA("Fire") or child:IsA("Light") then
				(child :: any).Enabled = false
				table.insert(s.undo, function()
					(child :: any).Enabled = true
				end)
			end
		end
		table.insert(s.undo, function()
			ball.Transparency = before
		end)
		TweenService:Create(ball, TweenInfo.new(0.12), { Transparency = 1 }):Play()
		local at = point(s, ball, Vector3.zero)
		emitter(at, STAR, {
			Color = hue(WARM, Color3.fromHex("FF5A14")),
			LightEmission = 1,
			Brightness = 3,
			Lifetime = NumberRange.new(0.5, 1.1),
			Speed = NumberRange.new(30, 75),
			SpreadAngle = Vector2.new(180, 180),
			Drag = 3,
			Acceleration = Vector3.new(0, -45, 0),
			Size = curve(0, 5, 1, 0),
		}):Emit(26)
		emitter(at, SMOKE, {
			Color = hue(Color3.fromHex("6E5A5A"), Color3.fromHex("2A2024")),
			LightInfluence = 0.4,
			Lifetime = NumberRange.new(0.7, 1.2),
			Speed = NumberRange.new(6, 14),
			SpreadAngle = Vector2.new(40, 40),
			EmissionDirection = Enum.NormalId.Top,
			Rotation = NumberRange.new(0, 360),
			RotSpeed = NumberRange.new(-60, 60),
			Size = curve(0, 7, 1, 20),
			Transparency = curve(0, 0.15, 0.4, 0.45, 1, 1),
		}):Emit(6)
	end
end

-- Braises et fumée qui jaillissent de derrière les gradins quand il coule.
local function splash(s: Scene, giant: Giant, count: number)
	count = Quality.count(count)
	local holder = Instance.new("Part")
	holder.Anchored, holder.Transparency = true, 1
	holder.CanCollide, holder.CanTouch, holder.CanQuery = false, false, false
	holder.Size = Vector3.new(70, 1, 12)
	holder.CFrame = s.base.Rotation + giant.pivot + Vector3.new(0, 26, 0)
	holder.Parent = workspace
	table.insert(s.made, holder)
	emitter(holder, STAR, {
		Color = hue(WARM, Color3.fromHex("FF4A0A")),
		LightEmission = 1,
		Brightness = 3,
		EmissionDirection = Enum.NormalId.Top,
		Lifetime = NumberRange.new(0.6, 1.3),
		Speed = NumberRange.new(35, 80),
		SpreadAngle = Vector2.new(25, 15),
		Acceleration = Vector3.new(0, -70, 0),
		Size = curve(0, 5, 1, 0),
	}):Emit(count)
	emitter(holder, SMOKE, {
		Color = hue(Color3.fromHex("B0461A"), Color3.fromHex("241618")), -- éclairée par la lave, puis sombre
		Lifetime = NumberRange.new(0.8, 1.4),
		EmissionDirection = Enum.NormalId.Top,
		Speed = NumberRange.new(10, 26),
		Drag = 1.5,
		Rotation = NumberRange.new(0, 360),
		RotSpeed = NumberRange.new(-40, 40),
		Size = curve(0, 12, 1, 34),
		Transparency = curve(0, 0.3, 0.5, 0.6, 1, 1),
	}):Emit(math.ceil(count / 5))
end

-- === Le héros ======================================================================================================

-- Moi si je suis encore en jeu, sinon un des survivants.
local function heroPlayer(): Player
	if player:GetAttribute("Alive") ~= true then
		for _, other in Players:GetPlayers() do
			if other:GetAttribute("Alive") == true and other.Character then
				return other
			end
		end
	end
	return player
end

-- Copie immobile du personnage, sans ses scripts, ses effets ni son compteur de combo.
local function copyOf(s: Scene, character: Model): (BasePart?, number)
	local archivable = character.Archivable
	character.Archivable = true
	local copy = character:Clone()
	character.Archivable = archivable
	local root, humanoid = copy:FindFirstChild("HumanoidRootPart"), copy:FindFirstChildOfClass("Humanoid")
	-- Mort au moment de la victoire : son corps est en morceaux, la scène se joue sans caméra.
	if not (root and root:IsA("BasePart") and humanoid and humanoid.Health > 0) then
		copy:Destroy()
		return nil, 0
	end
	for _, item in copy:GetDescendants() do
		if item:IsA("BasePart") then
			item.CanCollide, item.CanTouch, item.CanQuery = false, false, false
			item.Anchored = item == root
			item.LocalTransparencyModifier = 0
		elseif item:IsA("Decal") then
			item.LocalTransparencyModifier = 0
		elseif
			item:IsA("LuaSourceContainer")
			or item:IsA("ParticleEmitter")
			or item:IsA("Trail")
			or item:IsA("Beam")
			or item:IsA("BillboardGui")
			or item:IsA("Sound")
			or item:IsA("ForceField")
			or (item:IsA("Highlight") and item.Name ~= "JokerOutline") -- éclat blanc d'une touche, resté allumé
		then
			item:Destroy()
		elseif item:IsA("Motor6D") and item.Part1 then
			s.joints[item] = item.Part1.Name
		elseif item:IsA("AnimationConstraint") and item.Attachment1 and item.Attachment1.Parent then
			s.joints[item] = item.Attachment1.Parent.Name
		end
	end
	humanoid.EvaluateStateMachine = false -- décor : pas de marche ni de chute
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	copy.Name = "MoggedHero"
	copy.Parent = workspace
	table.insert(s.made, copy)
	return root, humanoid.HipHeight + root.Size.Y / 2
end

local GESTURE_TRAILS: { [string]: boolean } = {
	DashTrail = true,
	DashPath = true,
	MoveFxTrail = true,
	AirStepRibbon = true,
	FigureFxRibbon = true,
}

-- Cache tous les vrais personnages et ce qui brille sur eux, jusqu'à la fin de la scène.
local function hideEveryone(s: Scene)
	for _, other in Players:GetPlayers() do
		for _, item in if other.Character then other.Character:GetDescendants() else {} do
			if item:IsA("BasePart") or item:IsA("Decal") then
				table.insert(s.hidden, item)
			elseif
				(
					item:IsA("ParticleEmitter")
					or item:IsA("Beam")
					or item:IsA("Trail")
					or item:IsA("Light")
					or item:IsA("BillboardGui")
					or item:IsA("Highlight")
				) and item.Enabled
			then
				item.Enabled = false
				-- traînée d'un geste fini pendant la scène : rallumée au prochain (CharacterFx, Cosmetics, MoveFx, AirStepFx)
				if not GESTURE_TRAILS[item.Name] then
					table.insert(s.undo, function()
						item.Enabled = true
					end)
				end
			end
		end
	end
	for _, item in workspace:GetChildren() do
		if item.Name == "ShieldBubble" then -- bulle de bouclier, rangée hors du personnage (Controllers/BonusFx)
			table.insert(s.hidden, item)
		end
	end
	table.insert(s.undo, function()
		for _, item in s.hidden do
			(item :: any).LocalTransparencyModifier = 0
		end
	end)
end

-- L'aura explose : la nôtre à flammes (R2-B), en doré et en géant, onde de choc et poussière au sol.
local function igniteAura(s: Scene, root: BasePart)
	Sounds.play("AuraBoom")
	local ground = -s.height
	local function flames(position: Vector3, size: number, rate: number, front: number)
		local made = emitter(point(s, root, position), FLAME, {
			Color = hue(GOLD),
			Brightness = 2,
			LightEmission = 0.25,
			FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4,
			FlipbookMode = Enum.ParticleFlipbookMode.OneShot,
			Lifetime = NumberRange.new(0.45, 0.75),
			LockedToPart = true,
			Rate = rate,
			Rotation = NumberRange.new(-12, 12),
			Speed = NumberRange.new(0.6, 1.4),
			Size = NumberSequence.new({
				NumberSequenceKeypoint.new(0, size, size * 0.15),
				NumberSequenceKeypoint.new(1, size * 1.1, size * 0.15),
			}),
			ZOffset = front,
		})
		made.Enabled = true
		made:Emit(1)
	end
	flames(Vector3.new(0, 1.2, 0), 8, 7, -2.5) -- derrière lui, plus hautes que lui
	flames(Vector3.new(-1.5, -0.4, 0), 5.5, 6, -2)
	flames(Vector3.new(1.5, -0.4, 0), 5.5, 6, -2)
	flames(Vector3.new(-1.2, -2.1, 0), 2, 4, 0.6) -- devant, au ras du corps : la pose reste lisible
	flames(Vector3.new(1.1, -2.2, 0), 1.8, 4, 0.6)
	flames(Vector3.new(1.6, -0.3, 0), 1.6, 3, 0.6)
	flames(Vector3.new(-1.6, 0.1, 0), 1.7, 3, 0.6)
	for _, y in { 0.8, -2.2 } do
		emitter(point(s, root, Vector3.new(0, y, 0)), HAZE, {
			Color = hue(AMBER),
			LightEmission = 1,
			Lifetime = NumberRange.new(0.18),
			Rate = 30,
			Speed = NumberRange.new(9),
			Drag = 2,
			SpreadAngle = Vector2.new(30, -30),
			Rotation = NumberRange.new(-1080, 180),
			RotSpeed = NumberRange.new(-90, 90),
			Size = NumberSequence.new(4.2),
			ZOffset = -1.2,
		}).Enabled =
			true
	end

	local chest, floor = point(s, root, Vector3.new(0, 0.3, 0)), point(s, root, Vector3.new(0, ground + 0.2, 0))
	local rise = emitter(chest, STAR, {
		Color = hue(WARM, GOLD),
		LightEmission = 1,
		Brightness = 4,
		Lifetime = NumberRange.new(0.6, 1.3),
		Rate = 24,
		Speed = NumberRange.new(7, 20),
		SpreadAngle = Vector2.new(180, 180),
		Drag = 3,
		Acceleration = Vector3.new(0, 12, 0),
		Size = curve(0, 0.55, 1, 0),
	})
	rise.Enabled = true
	rise:Emit(45)
	emitter(chest, GLOW, { -- éclair très court, derrière lui
		Color = hue(WARM, GOLD),
		LightEmission = 1,
		Brightness = 4,
		Lifetime = NumberRange.new(0.16),
		Speed = NumberRange.new(0),
		Size = curve(0, 6, 0.3, 22, 1, 10),
		Transparency = curve(0, 0, 1, 1),
		ZOffset = -3,
	}):Emit(2)
	for i, color in { GOLD, WARM } do -- onde de choc à plat sur le sol
		emitter(floor, WAVE, {
			Color = hue(color),
			LightEmission = 1,
			Brightness = 3,
			Orientation = Enum.ParticleOrientation.VelocityPerpendicular,
			EmissionDirection = Enum.NormalId.Top,
			Lifetime = NumberRange.new(0.35 + 0.15 * i),
			Speed = NumberRange.new(0.001),
			Size = curve(0, 1, 0.5, 26, 1, 34),
			Transparency = curve(0, 0.1, 0.5, 0.5, 1, 1),
		}):Emit(1)
	end
	emitter(floor, SMOKE, { -- poussière de basalte chassée au ras du sol
		Color = hue(Color3.fromHex("8A6A58"), Color3.fromHex("3A2C2C")),
		LightInfluence = 0.5,
		Lifetime = NumberRange.new(0.7, 1.2),
		Speed = NumberRange.new(16, 30),
		SpreadAngle = Vector2.new(4, 180),
		EmissionDirection = Enum.NormalId.Front,
		Drag = 4,
		Rotation = NumberRange.new(0, 360),
		RotSpeed = NumberRange.new(-50, 50),
		Size = curve(0, 1.5, 1, 6),
		Transparency = curve(0, 0.35, 0.5, 0.65, 1, 1),
	}):Emit(18)

	local light = Instance.new("PointLight")
	light.Color, light.Range, light.Brightness = GOLD, 30, 8
	light.Parent = root
	table.insert(s.made, light)
	TweenService:Create(light, TweenInfo.new(0.6), { Brightness = 2.5 }):Play()

	for i = 1, 8 do -- cailloux soulevés par l'aura
		local rock = Instance.new("Part")
		rock.Name = "Pebble"
		rock.Size = Vector3.new(0.5, 0.35, 0.42) * (0.4 + 0.6 * (i * 0.37 % 1))
		rock.Color, rock.Material = Color3.fromHex("3A3030"), Enum.Material.Basalt
		rock.Anchored = true
		rock.CanCollide, rock.CanTouch, rock.CanQuery, rock.CastShadow = false, false, false, false
		rock.Parent = workspace
		s.pebbles[i] = rock
		table.insert(s.made, rock)
	end
end

local function floatPebbles(s: Scene, root: BasePart, t: number)
	for i, rock in s.pebbles do
		local angle = math.pi * (1 + i * 0.618 % 1) -- à sa gauche : jamais entre la caméra et le vampire
		local radius = 1.8 + 2.6 * (i * 0.37 % 1)
		local up = (0.8 + 4.5 * (i * 0.73 % 1)) * ease(t, AT.Aura, 0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		local bob = 0.15 * math.sin(t * 3 + i)
		rock.CFrame = CFrame.new(root.Position)
			* s.base.Rotation
			* CFrame.Angles(0, angle, 0)
			* CFrame.new(0, up + bob - s.height, radius)
			* CFrame.Angles(t * 0.8 + i, t * 0.6, i)
	end
end

local function poseHero(s: Scene)
	local t = os.clock() - s.began
	local weight = math.min(ease(t, AT.Turn + 0.1, 0.4, Enum.EasingStyle.Cubic, Enum.EasingDirection.Out), 1)
	local breath = math.rad(1.2) * math.sin(t * 2.4)
	local nod = math.rad(7) * ease(t, AT.Fail, 0.25) -- le petit coup de menton, pendant que le vampire rate son geste
	for joint, name in s.joints do
		local target = CFrame.new():Lerp(CROSSED[name] or CFrame.new(), weight)
		if name == "UpperTorso" then
			target *= CFrame.Angles(breath, 0, 0)
		elseif name == "Head" then
			target *= CFrame.Angles(nod - breath, 0, 0)
		end
		(joint :: any).Transform = target
	end
end

-- === La caméra =====================================================================================================

-- À `t` : position depuis le milieu du sol (-Z vers le vampire), degrés vers la droite, vers le haut, penché, champ.
local function shot(t: number): (Vector3, number, number, number, number)
	-- 1. Longue focale derrière le joueur : tout petit devant le géant.
	local from, right, up, roll, fov = Vector3.new(1.6, 1.3, 13 - 1.4 * t), 0, 12.5 + t, -2, 53
	-- 2. Grand-angle au ras du sol, tout près : le joueur à gauche, aussi grand que le vampire à droite.
	local near = Vector3.new(4.1, 1, 5) * (1.1 - 0.04 * (math.min(t, 8) - AT.Turn))
	local swing = ease(t, AT.Turn, 0.42, Enum.EasingStyle.Cubic)
	-- 3. Le vampire disparu, on se recentre sur le joueur.
	local last = ease(t, AT.Dark + 0.1, 0.9)
	return from:Lerp(near, swing),
		math.lerp(right, -16 - 17 * last, swing),
		math.lerp(up, 15 + last, swing),
		math.lerp(roll, 4 - 2 * last, swing),
		math.lerp(fov, 70 - 2 * last, swing)
end

local function moveCamera(s: Scene, t: number)
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local from, right, up, roll, fov = shot(t)
	local hit = 0 -- secousse : l'aura, puis le titre
	for at, power in { [AT.Aura] = 1, [AT.Title] = 0.6 } do
		if t >= at then
			hit = math.max(hit, power * math.exp(-(t - at) * 6))
		end
	end
	hit *= s.strength
	camera.CFrame = s.base
		* CFrame.new(from)
		* CFrame.Angles(0, math.rad(-right + 1.6 * hit * math.noise(t * 22, 1.5)), 0)
		* CFrame.Angles(math.rad(up + 2.2 * hit * math.noise(t * 22, 7.5)), 0, 0)
		* CFrame.Angles(0, 0, math.rad(roll + 2.5 * hit * math.noise(t * 18, 3.5)))
	camera.FieldOfView = fov + 9 * hit
end

-- === L'écran =======================================================================================================

-- Compteur d'aura au-dessus d'une tête : taille en studs, défile de `from` à `to`.
local function counter(
	s: Scene,
	head: BasePart,
	up: number,
	size: Vector2,
	color: Color3,
	from: number,
	to: number
): UIScale
	local gui = Instance.new("BillboardGui")
	gui.Name = "AuraCounter"
	gui.Adornee = head
	gui.AlwaysOnTop = true
	gui.LightInfluence = 0
	gui.ResetOnSpawn = false
	gui.Size = UDim2.fromScale(size.X, size.Y)
	gui.StudsOffsetWorldSpace = Vector3.new(0, up, 0)
	gui.Parent = player:WaitForChild("PlayerGui")
	table.insert(s.made, gui)
	local title = Cartoon.label(gui, "Title", Texts.MoggedAura, 200)
	title.Size = UDim2.fromScale(1, 0.4)
	local value = Cartoon.label(gui, "Value", "", 200, color, 3)
	value.Position, value.Size = UDim2.fromScale(0, 0.36), UDim2.fromScale(1, 0.64)
	local scale = Instance.new("UIScale")
	scale.Scale = 0
	scale.Parent = gui
	TweenService:Create(scale, TweenInfo.new(0.3, Enum.EasingStyle.Back), { Scale = 1 }):Play()

	local began = os.clock()
	local running: RBXScriptConnection
	running = RunService.RenderStepped:Connect(function()
		local alpha = ease(os.clock() - began, 0, COUNT_TIME, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		local now = math.lerp(from, to, alpha)
		value.Text = (if now < 0 then "-" else "+") .. spaced(now)
		if now < 0 then
			value.TextColor3 = Color3.fromHex("FF4A4A")
		end
		if alpha >= 1 or not gui.Parent then
			running:Disconnect()
		end
	end)
	return scale
end

local function screenGui(s: Scene): ScreenGui
	local gui = Instance.new("ScreenGui")
	gui.Name = "Mogged"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 14 -- sous le bouton « Rejouer » (15) et le récap (20)
	gui.Parent = player:WaitForChild("PlayerGui")
	table.insert(s.made, gui)
	return gui
end

-- Bandes noires de cinéma.
local function letterbox(gui: ScreenGui)
	for _, bottom in { 0, 1 } do
		local bar = Instance.new("Frame")
		bar.BackgroundColor3 = Color3.new(0, 0, 0)
		bar.BorderSizePixel = 0
		bar.AnchorPoint = Vector2.new(0, bottom)
		bar.Position = UDim2.fromScale(0, bottom)
		bar.Size = UDim2.fromScale(1, 0)
		bar.Parent = gui
		TweenService:Create(bar, TweenInfo.new(0.4), { Size = UDim2.fromScale(1, 0.08) }):Play()
	end
end

local function showTitle(s: Scene, gui: ScreenGui)
	local holder = Instance.new("Frame")
	holder.Name = "Title"
	holder.BackgroundTransparency = 1
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	holder.Position = UDim2.fromScale(0.5, 0.7) -- en bas : le visage du joueur reste visible
	holder.Size = UDim2.fromScale(0.8, 0.2)
	holder.Rotation = -7
	holder.Parent = gui
	local title = Cartoon.label(holder, "Mogged", Texts.Mogged, 170, nil, 5)
	Cartoon.paint(title, Cartoon.YELLOW)
	local scale = Instance.new("UIScale")
	scale.Scale = 2.6
	scale.Parent = holder
	TweenService:Create(scale, TweenInfo.new(0.22, Enum.EasingStyle.Quint, Enum.EasingDirection.In), { Scale = 1 })
		:Play()
	TweenService:Create(holder, TweenInfo.new(0.35, Enum.EasingStyle.Back), { Rotation = -3 }):Play()
	ComboFx.set(holder, "Nova") -- l'explosion du combo x150, derrière le mot
	table.insert(s.undo, function()
		ComboFx.set(holder, nil)
	end)
	local under = Cartoon.label(gui, "ArenaDefeated", Texts.ArenaDefeated, 44)
	under.AnchorPoint = Vector2.new(0.5, 0.5)
	under.Position, under.Size = UDim2.fromScale(0.5, 0.84), UDim2.fromScale(0.6, 0.07)
end

local function flash(s: Scene, brightness: number, tint: Color3)
	s.tint.Brightness = brightness
	TweenService:Create(s.tint, TweenInfo.new(0.45, Enum.EasingStyle.Quad), { Brightness = 0, TintColor = tint }):Play()
end

-- === Déroulé =======================================================================================================

local function step()
	local s = scene
	if not s then
		return
	end
	local t = os.clock() - s.began
	local cue = s.cues[1]
	while cue and t >= cue.at do
		table.remove(s.cues, 1)
		cue.run()
		cue = s.cues[1]
	end
	if s.giant and t < AT.Dark + 1 then -- ensuite il est sous le sol
		moveGiant(s, s.giant, t)
	end
	local root = s.root
	if root then
		if s.cinematic then
			local spin = FACING * ease(t, AT.Turn, 0.35, Enum.EasingStyle.Cubic)
			root.CFrame = s.base * CFrame.new(0, s.height, 0) * CFrame.Angles(0, spin, 0)
		end
		floatPebbles(s, root, t)
	end
	if s.cinematic then
		for _, item in s.hidden do
			(item :: any).LocalTransparencyModifier = 1
		end
		moveCamera(s, t)
	end
end

local function stop()
	local s = scene
	if not s then
		return
	end
	scene = nil
	RunService:UnbindFromRenderStep(STEP)
	for i = #s.undo, 1, -1 do
		s.undo[i]()
	end
	for _, item in s.made do
		item:Destroy()
	end
	local giant = s.giant
	if giant then
		workspace:BulkMoveTo(giant.parts, giant.rest, Enum.BulkMoveMode.FireCFrameChanged)
		SixSeven.pose(giant.arms, 0)
		if giant.eyes then
			giant.eyes.Color = EYES
		end
		if giant.light then
			giant.light.Enabled, giant.light.Brightness = true, giant.shine
		end
	end
	SixSeven.release()
end

local function play()
	stop()
	local arena = workspace:FindFirstChild("Arena")
	local floor, decor = arena and arena:FindFirstChild("Floor"), arena and arena:FindFirstChild("Decor")
	local tint = Instance.new("ColorCorrectionEffect")
	tint.Parent = Lighting
	local s: Scene = {
		began = os.clock(),
		base = CFrame.identity,
		cinematic = false,
		giant = nil,
		root = nil,
		height = 3,
		joints = {},
		pebbles = {},
		tint = tint,
		made = { tint },
		undo = {},
		cues = {},
		hidden = {},
		strength = Settings.get().CameraFx,
	}
	scene = s
	if player:GetAttribute("Alive") ~= true then
		Recap.hide() -- éliminé : son récap couvrirait la scène (celui du hub le remontre)
	end
	local gui = screenGui(s)
	TweenService:Create(tint, TweenInfo.new(0.5), { TintColor = RED_TINT }):Play()

	local giant = if floor and floor:IsA("BasePart") and decor then findGiant(floor, decor) else nil
	s.giant = giant
	local source = heroPlayer().Character
	if giant and floor and floor:IsA("BasePart") then
		-- Floor est un cylindre couché : son épaisseur est sa taille en X.
		local middle = floor.Position + Vector3.new(0, floor.Size.X / 2, 0)
		s.base = CFrame.lookAt(middle, Vector3.new(giant.pivot.X, middle.Y, giant.pivot.Z))
		if source and s.strength > 0 then
			s.root, s.height = copyOf(s, source)
			s.cinematic = s.root ~= nil
		end
	end
	if s.cinematic then
		hideEveryone(s)
		letterbox(gui)
		table.insert(s.undo, Freeze.hold("Mogged"))
		local posing = RunService.PreSimulation:Connect(function()
			poseHero(s)
		end)
		table.insert(s.undo, function()
			posing:Disconnect()
		end)
	else
		local real = source and source:FindFirstChild("HumanoidRootPart")
		s.root = if real and real:IsA("BasePart") then real else nil
	end

	local function cue(at: number, run: () -> ())
		table.insert(s.cues, { at = at, run = run })
		table.sort(s.cues, function(a, b)
			return a.at < b.at
		end)
	end
	local root = s.root
	local head = root and root.Parent and root.Parent:FindFirstChild("Head")
	cue(0, function()
		if giant then
			Sounds.play("Growl")
		end
	end)
	cue(AT.Aura, function()
		flash(s, 0.3, GOLD_TINT)
		if root and root.Parent then
			igniteAura(s, root)
		end
		if head and head:IsA("BasePart") then
			counter(s, head, 1.9, Vector2.new(3.4, 1.25), GOLD, 0, SCORE)
		end
		if giant and giant.head then
			local scale = counter(s, giant.head, 41, Vector2.new(78, 29), Color3.new(1, 1, 1), DEMON, -SCORE)
			cue(AT.Dark, function() -- son compteur disparaît avec lui
				TweenService
					:Create(scale, TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.In), { Scale = 0 })
					:Play()
			end)
		end
	end)
	if giant then
		cue(AT.Puff, function()
			puffOut(s, giant)
		end)
		cue(AT.Sink, function()
			Sounds.play("Glug")
			splash(s, giant, 20)
		end)
		cue(AT.Dark + 0.4, function()
			splash(s, giant, 45)
		end)
	end
	cue(AT.Title, function()
		flash(s, 0.18, GOLD_TINT)
		Sounds.play("MoggedTitle")
		showTitle(s, gui)
		if head and head:IsA("BasePart") then -- éclat dans le regard
			emitter(point(s, head, Vector3.new(0.22, 0.12, -0.62)), STAR, {
				Color = hue(Color3.new(1, 1, 1)),
				LightEmission = 1,
				Brightness = 6,
				Lifetime = NumberRange.new(0.45),
				Speed = NumberRange.new(0),
				RotSpeed = NumberRange.new(120),
				Size = curve(0, 0, 0.3, 2.6, 1, 0),
				ZOffset = 1.5,
			}):Emit(1)
		end
	end)
	RunService:BindToRenderStep(STEP, Enum.RenderPriority.Camera.Value + 3, step) -- après Camera (+ 1) et Cinematic (+ 2)
end

function Mogged.start()
	-- Chargées d'avance : la scène ne passe qu'une fois, sinon l'aura reste invisible.
	task.spawn(Images.load, { FLAME, HAZE, STAR, GLOW, WAVE, SMOKE })
	-- EndsAt est publié en dernier : Phase et Won sont à jour. Joueur arrivé pendant la fin : pas de scène.
	ReplicatedStorage:GetAttributeChangedSignal("EndsAt"):Connect(function()
		if ReplicatedStorage:GetAttribute("Phase") == "End" and ReplicatedStorage:GetAttribute("Won") == true then
			local ok, err = pcall(function()
				play()
			end)
			if not ok then
				warn(`[Mogged] {err}`)
				stop() -- jamais de joueur caché et figé à cause d'une erreur
			end
		else
			stop()
		end
	end)
	Settings.changed.connect(function()
		if scene and scene.cinematic and Settings.get().CameraFx == 0 then
			stop() -- effets de caméra coupés pendant la scène
		end
	end)
	-- End est la dernière phase : si le retour au hub rate (Systems/HubReturn), on rend la main au joueur.
	player:GetAttributeChangedSignal("ReplayFailedAt"):Connect(stop)
end

return Mogged
