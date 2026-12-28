--!strict
-- Démonstration d'un cosmétique (boutique, vestiaire) : un sosie du personnage du joueur, sur une scène unie loin
-- au-dessus de la carte, rejoue l'objet en boucle. Le vrai personnage est bloqué quand un menu est ouvert : sur lui, une
-- traînée ou une figure ne se verrait jamais. Tout est local : les autres joueurs ne voient rien, le serveur non plus.
-- - Traînées : dashs aller-retour. Figures : le bond avant puis la roue. Emotes : l'emote en boucle. Le reste : debout.
-- Les effets sont ceux du jeu (Cosmetics, FigureFx, EmoteFx), qui acceptent un personnage sans joueur.
-- Pas de init/start : créé et détruit par Controllers/CharacterStage.

local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Animations = require(script.Parent.Animations)
local Ballistics = require(ReplicatedStorage.Shared.Util.Ballistics)
local Config = require(ReplicatedStorage.Shared.Config)
local Cosmetics = require(script.Parent.Cosmetics)
local EmoteFx = require(script.Parent.EmoteFx)
local Emotes = require(script.Parent.Emotes)
local Equipped = require(ReplicatedStorage.Shared.Util.Equipped)
local FigureFx = require(script.Parent.FigureFx)

local CENTER = Vector3.new(0, 3000, 0) -- loin de la carte : ni décor ni joueurs dans le champ
local WALL = 60 -- studs derrière le sosie
local CYCLE = 2.2 -- secondes entre deux gestes
local LOAD_WAIT = 3 -- secondes d'attente des animations, au plus
-- Violet moyen : les effets clairs comme les effets sombres (encre, éclipse) s'y détachent. Le mur, à contre-jour, reçoit
-- moins de lumière que le sol : couleur plus claire.
local WALL_COLOR = Color3.fromHex("8070bc")
local FLOOR_COLOR = Color3.fromHex("544a86")
local FRONT = math.pi -- face à la caméra, qui regarde vers -Z

-- Ce qui doit tenir à l'écran, en studs ; Up : milieu de l'image au-dessus du milieu du corps.
export type Frame = { Width: number, Height: number, Up: number }
local STILL: Frame = { Width = 0, Height = 15, Up = 1 }
local FRAMES: { [string]: Frame } = {
	Trails = { Width = Config.Dash.Distance + 6, Height = 14, Up = 0.4 },
	Figures = { Width = 28, Height = 17, Up = 3 },
	Emotes = { Width = 0, Height = 18, Up = 2 }, -- décors au-dessus de la tête (balle géante de Clean Cut)
}

type Leg = { duration: number, reach: number, height: number, track: AnimationTrack?, start: () -> () }

export type Demo = {
	center: Vector3,
	frame: () -> Frame,
	show: (category: string?, id: string?) -> (),
	turn: (angle: number) -> (),
	destroy: () -> (),
}

local CosmeticDemo = {}

-- Copie du personnage sans ses scripts ni ses effets (aussi pour la roue d'emotes) ; l'animation d'attente est lue dans son script Animate.
function CosmeticDemo.copyOf(character: Model): (Model, Animation?)
	local archivable = character.Archivable
	character.Archivable = true
	local copy = character:Clone()
	character.Archivable = archivable
	copy.Name = "CosmeticDemo"
	local animate = copy:FindFirstChild("Animate")
	local idleSet = animate and animate:FindFirstChild("idle")
	local idle = idleSet and idleSet:FindFirstChildOfClass("Animation")
	if idle then
		idle.Parent = nil
	end
	for _, item in copy:GetDescendants() do
		if item:IsA("BasePart") then
			item.CanCollide, item.CanTouch, item.CanQuery = false, false, false
			item.Anchored = item.Name == "HumanoidRootPart"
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
			or item:IsA("Highlight")
			or item:IsA("ForceField")
		then
			item:Destroy()
		end
	end
	return copy, idle
end

local function plate(parent: Instance, size: Vector3, position: Vector3, color: Color3)
	local part = Instance.new("Part")
	part.Anchored, part.CanCollide, part.CanTouch, part.CastShadow = true, false, false, false
	part.Material = Enum.Material.SmoothPlastic
	part.Color = color
	part.Size = size
	part.Position = position
	part.Parent = parent
end

-- nil si le personnage n'est pas là ou pas complet.
function CosmeticDemo.new(): Demo?
	local player = Players.LocalPlayer
	local character = player.Character
	local original = character and character:FindFirstChildOfClass("Humanoid")
	if not (character and original and original.RootPart and original.Health > 0) then
		return nil
	end
	local copy, idle = CosmeticDemo.copyOf(character)
	local root = copy:FindFirstChild("HumanoidRootPart")
	local humanoid = copy:FindFirstChildOfClass("Humanoid")
	local animator = humanoid and humanoid:FindFirstChildOfClass("Animator")
	if not (root and root:IsA("BasePart") and humanoid and animator) then
		copy:Destroy()
		return nil
	end
	humanoid.EvaluateStateMachine = false -- décor : ni chute ni marche à calculer
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None

	local set = Instance.new("Folder")
	set.Name = "CosmeticDemoSet"
	local ground = humanoid.HipHeight + root.Size.Y / 2
	-- Le sol garde CanQuery : les effets des figures cherchent le sol sous le personnage.
	local below = CENTER - Vector3.new(0, ground + 0.5, 0)
	plate(set, Vector3.new(1000, 1, 1000), below, FLOOR_COLOR)
	plate(set, Vector3.new(1000, 1000, 1), CENTER - Vector3.new(0, 0, WALL), WALL_COLOR)
	set.Parent = workspace
	copy:PivotTo(CFrame.new(CENTER) * CFrame.Angles(0, FRONT, 0))
	copy.Parent = workspace
	task.spawn(FigureFx.watch, copy)
	task.spawn(EmoteFx.watch, copy)

	local yaw = 0
	local shown: string? = nil -- objet montré et équipés, pour ne pas repartir de zéro sans raison
	local frame = STILL
	local look: Cosmetics.Look? = nil
	local tracks: { AnimationTrack } = {}
	local legs: { Leg } = {} -- gestes joués l'un après l'autre, une fois vers la droite, une fois vers la gauche
	local intro: AnimationTrack?, loop: AnimationTrack? = nil, nil -- emote
	local chosenAt, began, lastTurn = 0, 0, -1

	local function load(name: string, published: string?): AnimationTrack?
		local animation = Instance.new("Animation")
		animation.Name = name -- lu par FigureFx et EmoteFx
		animation.AnimationId = Animations.source(name, published or "")
		if animation.AnimationId == "" then
			return nil
		end
		local track = animator:LoadAnimation(animation)
		track.Priority = Enum.AnimationPriority.Action
		track.Looped = false
		table.insert(tracks, track)
		return track
	end

	if idle then
		local track = animator:LoadAnimation(idle)
		track.Priority = Enum.AnimationPriority.Idle
		track.Looped = true
		track:Play()
	end

	local function trailLeg(): Leg
		local track = load("Dash", Config.Animations.Dash.Id)
		return {
			duration = Config.Dash.Duration,
			reach = Config.Dash.Distance,
			height = 0,
			track = track,
			start = function()
				if track then
					track:Play(0.05)
				end
				if look then
					Cosmetics.play(look, copy, Config.Dash.Duration)
				end
			end,
		}
	end

	-- Même bond que Controllers/Figures : la partie en l'air de l'animation dure exactement le saut.
	local function figureLeg(style: string, name: Animations.Figure): Leg
		local styles = Config.FigureStyles[style]
		local track = load(`{style}_{name}`, styles and styles[name]) or load(name, Config.Animations[name].Id)
		local air = Ballistics.figureAirTime()
		local timing = (Config.Figures.Airborne :: any)[name]
		return {
			duration = air,
			reach = Config.Figures.Speed * air,
			height = Config.Jump.Height,
			track = track,
			start = function()
				if not track then
					return
				end
				track:Play(0.05)
				track.TimePosition = math.max(timing.Takeoff - 0.05, 0)
				track:AdjustSpeed((timing.Impact - timing.Takeoff) / air)
				task.delay(air, function()
					if track.IsPlaying then
						track:AdjustSpeed(Config.Figures.RecoverySpeed)
					end
				end)
			end,
		}
	end

	local function show(category: string?, id: string?)
		local raw = player:GetAttribute("Equipped")
		local key = `{category} {id} {raw}`
		if key == shown then
			return
		end
		shown = key
		for _, track in tracks do
			track:Stop(0.1)
			track:Destroy()
		end
		table.clear(tracks)
		legs, intro, loop = {}, nil, nil
		Cosmetics.undress(look)
		local equipped: { [string]: string? } = Equipped.decode(raw) :: any
		if category and id then
			equipped[category] = id
		end
		look = Cosmetics.dress(copy, equipped)
		frame = if category and id then FRAMES[category] or STILL else STILL
		chosenAt, began, lastTurn = os.clock(), 0, -1
		if not id then
			return
		elseif category == "Trails" then
			legs = { trailLeg() }
		elseif category == "Figures" then
			legs = { figureLeg(id, "JumpOverCourt"), figureLeg(id, "RoueSautee") }
			local style = ReplicatedStorage.Assets.Cosmetics.Figures:FindFirstChild(id)
			if style then
				task.spawn(ContentProvider.PreloadAsync, ContentProvider, { style })
			end
		elseif category == "Emotes" then
			local entry = Config.Emotes[id]
			if entry then
				intro, loop = load(`{id}_Intro`, entry.Intro), load(`{id}_Loop`, entry.Loop)
				if loop then
					loop.Looped = true
				end
				local first = intro or loop
				if first then
					first:Play(0.2)
				end
			end
		end
	end

	local function stand(x: number, y: number, facing: number)
		copy:PivotTo(CFrame.new(CENTER) * CFrame.Angles(0, yaw, 0) * CFrame.new(x, y, 0) * CFrame.Angles(0, facing, 0))
	end

	local function loading(): boolean
		for _, leg in legs do
			if leg.track and leg.track.Length == 0 then
				return true
			end
		end
		return false
	end

	local connection = RunService.Heartbeat:Connect(function()
		if intro and loop then
			Emotes.follow(intro, loop)
		end
		if #legs == 0 then
			stand(0, 0, FRONT)
			return
		end
		local now = os.clock()
		if began == 0 and (not loading() or now - chosenAt > LOAD_WAIT) then
			-- Figures : FigureFx ignore un bond relancé trop tôt après celui de l'objet montré juste avant.
			began = now + (if legs[1].height > 0 then Config.Figures.Cooldown * 0.8 else 0.3)
		end
		if began == 0 or now < began then
			stand(-legs[1].reach / 2, 0, FRONT)
			return
		end
		local elapsed = now - began
		local turn = elapsed // CYCLE
		local leg = legs[turn % #legs + 1]
		local side = if turn % 2 == 0 then 1 else -1
		local facing = -side * math.pi / 2
		if turn ~= lastTurn then
			lastTurn = turn
			stand(-side * leg.reach / 2, 0, facing) -- l'éclat du départ naît ici
			leg.start()
		end
		local p = math.min(elapsed % CYCLE / leg.duration, 1)
		stand(side * leg.reach * (p - 0.5), 4 * leg.height * p * (1 - p), facing)
	end)

	return {
		center = CENTER,
		frame = function()
			return frame
		end,
		show = show,
		turn = function(angle: number)
			yaw += angle
		end,
		destroy = function()
			connection:Disconnect()
			Cosmetics.undress(look)
			copy:Destroy()
			set:Destroy()
		end,
	}
end

return CosmeticDemo
