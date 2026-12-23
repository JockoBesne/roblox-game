--!strict
-- Arène libre (#224) : le petit jeu par-dessus l'exercice.
-- - De temps en temps (Config.Training.Free.HitEvery), un orbe d'énergie flotte près du personnage : un anneau se referme
--   dessus, on clique, et l'énergie part dans l'haltère. Anneau refermé et doré : « PARFAIT ! », et chaque parfait d'affilée
--   rapporte plus. Rater un orbe ne casse pas la série, cliquer trop tôt ou trop tard oui.
-- - Mode furie : pas d'orbe, la lumière monte des bords et l'énergie est aspirée vers le personnage.
-- - Nouvel haltère : grande révélation à ses couleurs.
-- Que des images douces (planches de Controllers/ExerciseGear), jamais de bandes ni de formes pleines.
-- Affichage seulement : le serveur compte les orbes (Systems/Exercise). Appelé par Controllers/ExerciseView.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Cartoon = require(script.Parent.Cartoon)
local Config = require(ReplicatedStorage.Shared.Config)
local ExerciseGear = require(script.Parent.ExerciseGear)
local Reps = require(ReplicatedStorage.Shared.Util.Reps)
local Sounds = require(script.Parent.Sounds)
local Texts = require(ReplicatedStorage.Shared.Texts)

local ExerciseGame = {}

local T = Texts.Training
local EVERY = Config.Training.Free.HitEvery
local WHITE = Color3.new(1, 1, 1)
local SIZE = 130 -- pixels d'un orbe
local LIFE = 6 -- secondes à l'écran
local FIRST = 4 -- secondes avant le premier
local PERFECT, LATE = 0.5, 0.75 -- parts de la vie où l'anneau touche l'orbe, puis repart : cliquer entre les deux est parfait
local SCALE = { 0, 2, 4, 7, 9, 12 } -- demi-tons : la note monte à chaque « Parfait » d'affilée
local FLY = 0.4 -- secondes de l'orbe à l'haltère
local BAR = Vector2.new(0, -60) -- où est l'haltère à l'écran, depuis le centre
local MOTES = 170 -- étincelles à l'écran, au plus

type Mote = { image: ImageLabel, at: Vector2, speed: Vector2, age: number, life: number, size: number, drag: number }
type Orb = {
	gui: TextButton,
	born: number,
	at: Vector2,
	pair: Cartoon.Pair,
	spins: { [ImageLabel]: number },
	owed: number,
}

local root: Frame? = nil -- cadre de tous les effets, centré, à l'échelle de l'écran
local screen: ScreenGui? = nil
local connection: RBXScriptConnection? = nil
local motes: { Mote } = {}
local orb: Orb? = nil
local edges: { ImageLabel } = {} -- lueurs de la furie
local fury = false
local gearTier = 0
local nextAt = 0
local owed = 0
local boom, force = 0, 0 -- dernière secousse : heure et force
local streak = 0 -- « Parfait » d'affilée
local way = 1 -- côté du prochain orbe

local function shake(amount: number)
	boom, force = os.clock(), amount
end

local function px(size: number): UDim2
	return UDim2.fromOffset(size, size)
end

local function middle(at: Vector2): UDim2
	return UDim2.new(0.5, at.X, 0.5, at.Y)
end

local function tween(
	object: Instance,
	seconds: number,
	goal: { [string]: any },
	style: Enum.EasingStyle?,
	wait: number?
)
	local info = TweenInfo.new(seconds, style or Enum.EasingStyle.Quad, Enum.EasingDirection.Out, 0, false, wait or 0)
	TweenService:Create(object, info, goal):Play()
end

-- Image qui s'ouvre en s'effaçant.
local function burst(
	parent: Frame,
	sheet: ExerciseGear.Sheet,
	at: Vector2,
	color: Color3,
	reach: number,
	seconds: number,
	z: number
)
	local image = ExerciseGear.sprite(parent, sheet, px(reach * 0.15), color, 0, z)
	image.Position = middle(at)
	image.Rotation = math.random(0, 360)
	tween(image, seconds, { Size = px(reach), Rotation = image.Rotation + 50 }, Enum.EasingStyle.Quint)
	tween(image, seconds, { ImageTransparency = 1 })
	task.delay(seconds, image.Destroy, image)
end

local function mote(parent: Frame, at: Vector2, speed: Vector2, color: Color3, size: number, life: number, drag: number)
	if #motes >= MOTES then
		return
	end
	local sheet = if math.random() < 0.6 then ExerciseGear.GLOW else ExerciseGear.STAR
	local image = ExerciseGear.sprite(parent, sheet, px(0), color, 0, 45)
	image.Rotation = math.random(0, 360)
	table.insert(motes, { image = image, at = at, speed = speed, age = 0, life = life, size = size, drag = drag })
end

-- Gerbe d'étincelles tout autour de `at`.
local function spray(parent: Frame, at: Vector2, colors: { Color3 }, count: number, power: number)
	for _ = 1, count do
		local angle = math.random() * math.pi * 2
		local speed = Vector2.new(math.cos(angle), math.sin(angle)) * power * (0.25 + math.random() * 0.75)
		mote(parent, at, speed, colors[math.random(#colors)], 14 + math.random() * 34, 0.6 + math.random() * 0.7, 2.6)
	end
end

-- Étincelle aspirée de loin vers `at`.
local function gather(parent: Frame, at: Vector2, from: number, color: Color3, life: number)
	local angle = math.random() * math.pi * 2
	local offset = Vector2.new(math.cos(angle), math.sin(angle)) * from
	mote(parent, at + offset, -offset / life, color, 12 + math.random() * 18, life, 0)
end

local function stepMotes(dt: number)
	for i = #motes, 1, -1 do
		local m = motes[i]
		m.age += dt
		if m.age >= m.life then
			m.image:Destroy()
			motes[i] = motes[#motes]
			motes[#motes] = nil
		else
			local u = m.age / m.life
			m.speed *= math.max(0, 1 - m.drag * dt)
			m.at += m.speed * dt
			m.image.Position = middle(m.at)
			m.image.Size = px(m.size * math.sin(math.pi * math.min(1, 0.15 + u * 0.85)))
			m.image.ImageTransparency = u * u
		end
	end
end

-- Mot qui claque puis s'envole.
local function word(parent: Frame, value: string, at: Vector2, size: number, color: Color3, seconds: number)
	local label = Cartoon.label(parent, "Word", value, size, color, 4)
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.Size = UDim2.fromOffset(700, size * 1.2)
	label.Position = middle(at)
	label.ZIndex = 60
	local scale = Instance.new("UIScale")
	scale.Scale = 0.2
	scale.Parent = label
	tween(scale, 0.3, { Scale = 1 }, Enum.EasingStyle.Back)
	tween(label, 0.4, { Position = middle(at - Vector2.new(0, 50)), TextTransparency = 1 }, nil, seconds)
	local stroke = label:FindFirstChildOfClass("UIStroke")
	if stroke then
		tween(stroke, 0.4, { Transparency = 1 }, nil, seconds)
	end
	task.delay(seconds + 0.4, label.Destroy, label)
end

local function removeOrb()
	if orb then
		orb.gui:Destroy()
		orb = nil
	end
end

local function hit(parent: Frame, target: Orb, onHit: (boolean, number) -> ())
	if orb ~= target then
		return
	end
	local age = (os.clock() - target.born) / LIFE
	local perfect = age >= PERFECT and age <= LATE
	streak = if perfect then streak + 1 else 0
	local reps = Reps.orb(streak)
	local at, pair = target.at, target.pair
	removeOrb()
	local colors = { pair[1], pair[2], WHITE }
	burst(parent, ExerciseGear.GLOW, at, pair[1], if perfect then 620 else 460, 0.6, 38)
	burst(parent, ExerciseGear.RAYS, at, WHITE, if perfect then 560 else 380, 0.7, 39)
	burst(parent, ExerciseGear.VORTEX, at, pair[1], if perfect then 640 else 440, 0.7, 40)
	spray(parent, at, colors, if perfect then 50 + math.min(streak, 6) * 8 else 36, if perfect then 1000 else 720)
	local text = if not perfect then T.Nice elseif streak > 1 then string.format(T.Streak, streak) else T.Perfect
	word(parent, text, at, if perfect then 50 + math.min(streak, 6) * 4 else 40, pair[1], 0.7)
	word(parent, string.format(T.OrbReps, reps), at + Vector2.new(0, 56), 34, Cartoon.YELLOW[1], 0.7)
	shake(if perfect then 12 else 6)
	if perfect then
		Sounds.exercise("Perfect", gearTier, 2 ^ (SCALE[math.min(streak, #SCALE)] / 12))
	else
		Sounds.exercise("Orb", gearTier)
	end
	-- L'énergie file vers l'haltère en semant des étincelles, puis il s'embrase (onHit).
	local comet = ExerciseGear.sprite(parent, ExerciseGear.GLOW, px(150), pair[1]:Lerp(WHITE, 0.4), 0, 50)
	comet.Position = middle(at)
	tween(comet, FLY, { Position = middle(BAR), Size = px(60) }, Enum.EasingStyle.Sine)
	task.spawn(function()
		for i = 1, 12 do
			task.wait(FLY / 12)
			if root ~= parent then
				return
			end
			spray(parent, at:Lerp(BAR, i / 12), colors, 2, 130)
		end
		comet:Destroy()
		burst(parent, ExerciseGear.GLOW, BAR, pair[1], 900, 0.7, 37)
		spray(parent, BAR, colors, 30, 900)
		onHit(perfect, reps)
	end)
end

-- Un orbe à gauche ou à droite du personnage, jamais dessus ni sous l'interface.
local function spawn(parent: Frame, onHit: (boolean, number) -> ())
	way = -way
	local touch = UserInputService.TouchEnabled -- loin du bouton HUB et des boutons Dash, Figure et saut
	local at = Vector2.new(
		way * math.random(230, if touch then 310 else 380),
		math.random(if touch then 0 else -40, if touch then 70 else 130)
	)
	local pair = ExerciseGear.colors(gearTier)
	local button = Instance.new("TextButton")
	button.Name = "Target"
	button.Text = ""
	button.BackgroundTransparency = 1
	button.Selectable = false
	button.AnchorPoint = Vector2.new(0.5, 0.5)
	button.Position = middle(at)
	button.Size = px(SIZE)
	button.ZIndex = 40
	button.Parent = parent
	local function layer(sheet: ExerciseGear.Sheet, size: number, color: Color3, clear: number, z: number): ImageLabel
		return ExerciseGear.sprite(button, sheet, UDim2.fromScale(size, size), color, clear, z)
	end
	layer(ExerciseGear.GLOW, 2.6, pair[2], 0.15, 40)
	local rays = layer(ExerciseGear.RAYS, 2.1, pair[1], 0.3, 41)
	local swirl = layer(ExerciseGear.VORTEX, 1.35, pair[1], 0, 42)
	layer(ExerciseGear.GLOW, 1.1, pair[1]:Lerp(WHITE, 0.6), 0, 43)
	local star = layer(ExerciseGear.STAR, 0.8, WHITE, 0, 44)
	local closing = layer(ExerciseGear.RING, 4, WHITE, 0.9, 45)
	tween(closing, LIFE * PERFECT, { Size = UDim2.fromScale(1.25, 1.25) }, Enum.EasingStyle.Linear)
	tween(closing, LIFE * PERFECT, { ImageTransparency = 0 }, Enum.EasingStyle.Linear)
	tween(closing, 0.2, { ImageColor3 = Cartoon.YELLOW[1] }, nil, LIFE * PERFECT)
	-- Pas un tween retardé : il annulerait tout de suite celui qui referme l'anneau (même propriété).
	task.delay(LIFE * LATE, function()
		if closing.Parent then
			tween(closing, 0.3, { Size = UDim2.fromScale(1.9, 1.9), ImageColor3 = WHITE })
		end
	end)
	local scale = Instance.new("UIScale")
	scale.Scale = 0
	scale.Parent = button
	tween(scale, 0.45, { Scale = 1 }, Enum.EasingStyle.Back)
	burst(parent, ExerciseGear.GLOW, at, pair[1], 420, 0.6, 39)

	local target: Orb = {
		gui = button,
		born = os.clock(),
		at = at,
		pair = pair,
		spins = { [rays] = 30, [swirl] = -160, [star] = 60 },
		owed = 0,
	}
	orb = target
	button.MouseButton1Down:Connect(function()
		hit(parent, target, onHit)
	end)
end

local function stepOrb(parent: Frame, target: Orb, dt: number, now: number)
	local age = now - target.born
	if age >= LIFE then
		orb = nil
		local scale = target.gui:FindFirstChildOfClass("UIScale")
		if scale then
			tween(scale, 0.3, { Scale = 0 })
		end
		task.delay(0.3, target.gui.Destroy, target.gui)
		return
	end
	target.gui.Position = middle(target.at + Vector2.new(math.sin(age * 1.7) * 8, math.sin(age * 2.6) * 11))
	for image, speed in target.spins do
		image.Rotation += speed * dt
	end
	target.owed += dt * 16
	while target.owed >= 1 do
		target.owed -= 1
		gather(parent, target.at, 95 + math.random() * 70, target.pair[1]:Lerp(WHITE, math.random() * 0.6), 0.8)
	end
end

local function step(dt: number, onHit: (boolean, number) -> ())
	local parent, now = root, os.clock()
	if not parent then
		return
	end
	if now >= nextAt and not fury then
		nextAt = now + EVERY[1] + math.random() * (EVERY[2] - EVERY[1])
		removeOrb()
		spawn(parent, onHit)
	end
	if orb then
		stepOrb(parent, orb, dt, now)
	end
	if fury then
		local pair = ExerciseGear.colors(gearTier)
		owed += dt * 45
		while owed >= 1 do
			owed -= 1
			gather(parent, BAR, 450 + math.random() * 200, pair[math.random(2)]:Lerp(WHITE, math.random() * 0.5), 0.9)
		end
		for i, edge in edges do
			edge.ImageTransparency = 0.35 + 0.2 * math.sin(now * 7 + i * 1.6)
		end
	end
	stepMotes(dt)
	local s = force * math.max(0, 1 - (now - boom) / 0.4)
	parent.Position = middle(Vector2.new((math.random() - 0.5) * 2 * s, (math.random() - 0.5) * 2 * s))
end

-- Haltère en main : ses couleurs sont celles des orbes et de la furie.
function ExerciseGame.setTier(tier: number)
	gearTier = tier
end

-- Un palier franchi : le nouvel haltère sort de la lumière.
function ExerciseGame.reveal(tier: number)
	gearTier = tier
	local parent = root
	if not parent then
		return
	end
	local pair = ExerciseGear.colors(tier)
	local colors = { pair[1], pair[2], WHITE }
	local power = 1 + tier / 60 -- de 1 à 2 : plus l'haltère est rare, plus c'est grand
	burst(parent, ExerciseGear.GLOW, BAR, WHITE, 1700, 0.7, 36)
	burst(parent, ExerciseGear.GLOW, BAR, pair[1], 1500 * power, 1.3, 35)
	burst(parent, ExerciseGear.SPIRAL, BAR, pair[2], 1000 * power, 1.8, 34)
	burst(parent, ExerciseGear.RAYS, BAR, pair[1], 1300 * power, 2.2, 37)
	for i = 0, 2 do
		task.delay(i * 0.22, function()
			if root == parent then
				burst(parent, ExerciseGear.GLOW, BAR, colors[i + 1], 1100 * power, 0.8, 38)
				spray(parent, BAR, colors, 30, 900 * power)
			end
		end)
	end
	word(parent, T.NewGear, Vector2.new(0, 120), 30, WHITE, 1.9)
	word(parent, T.Gear[tier + 1], Vector2.new(0, 170), 74, pair[1], 1.9)
	shake(14 * power)
	Sounds.exercise("NewGear", tier)
end

function ExerciseGame.setFury(on: boolean)
	local gui, parent = screen, root
	if on == fury or not (gui and parent) then
		return
	end
	fury = on
	for _, edge in edges do
		tween(edge, 0.4, { ImageTransparency = 1 })
		task.delay(0.4, edge.Destroy, edge)
	end
	table.clear(edges)
	nextAt = os.clock() + EVERY[1]
	if not on then
		return
	end
	removeOrb()
	local pair = ExerciseGear.colors(gearTier)
	-- Grandes lueurs qui débordent de chaque côté de l'écran.
	for i, place in { Vector2.new(0, 0.5), Vector2.new(1, 0.5), Vector2.new(0.5, 1.1) } do
		local edge = ExerciseGear.sprite(gui, ExerciseGear.GLOW, UDim2.fromScale(0.9, 1.7), pair[i % 2 + 1], 1, 1)
		edge.Position = UDim2.fromScale(place.X, place.Y)
		edges[i] = edge
	end
	burst(parent, ExerciseGear.GLOW, BAR, Cartoon.YELLOW[1], 1600, 0.9, 36)
	burst(parent, ExerciseGear.RAYS, BAR, WHITE, 1500, 1.2, 37)
	spray(parent, BAR, { pair[1], pair[2], Cartoon.YELLOW[1], WHITE }, 80, 1300)
	word(parent, T.Fury, Vector2.new(0, 150), 78, Cartoon.YELLOW[1], 1.2)
	shake(20)
	Sounds.exercise("Fury", gearTier)
end

function ExerciseGame.stop()
	if connection then
		connection:Disconnect()
		connection = nil
	end
	if screen then
		screen:Destroy()
		screen = nil
	end
	root = nil
	orb = nil
	fury = false
	streak = 0
	table.clear(motes)
	table.clear(edges)
end

-- `onHit(parfait, répétitions)` : l'énergie d'un orbe vient d'arriver sur l'haltère.
function ExerciseGame.start(onHit: (boolean, number) -> ())
	ExerciseGame.stop()
	local gui = Instance.new("ScreenGui")
	gui.Name = "ExerciseGame"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 7 -- sous les jauges et le bouton (Controllers/ExerciseView)
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	screen = gui
	local parent = Instance.new("Frame")
	parent.Name = "Stage"
	parent.AnchorPoint = Vector2.new(0.5, 0.5)
	parent.Position = UDim2.fromScale(0.5, 0.5)
	parent.Size = UDim2.fromOffset(1000, 700)
	parent.BackgroundTransparency = 1
	parent.ZIndex = 2
	parent.Parent = gui
	local view = workspace.CurrentCamera.ViewportSize
	local scale = Instance.new("UIScale")
	scale.Scale = math.min(1.2, view.X / 1000, view.Y / 700)
	scale.Parent = parent
	root = parent
	nextAt = os.clock() + FIRST
	connection = RunService.RenderStepped:Connect(function(dt)
		step(dt, onHit)
	end)
end

return ExerciseGame
