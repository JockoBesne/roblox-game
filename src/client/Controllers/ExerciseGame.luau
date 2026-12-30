--!strict
-- Arène libre (#224) : le petit jeu par-dessus l'exercice, style dessin animé.
-- - À chaque levée, des kilos sautent au-dessus de la tête (ExerciseGame.kilos), plus gros et violets en bonus.
-- - De temps en temps (Config.Training.Free.HitEvery), un disque de fonte doré surgit : un anneau se referme dessus, on
--   clique, tout explose. Anneau refermé et vert : « PARFAIT ! », et chaque parfait d'affilée rapporte plus. Rater un
--   bouton ne casse pas la série, cliquer trop tôt ou trop tard oui. Tous les 10, une fête de plus en plus grande
--   (Controllers/PerfectParty).
-- - Mode furie : pas de bouton, les bords de l'écran brûlent.
-- - Nouvel haltère : grande annonce dorée et pluie d'étoiles.
-- Affichage seulement : le serveur compte les orbes (Systems/Exercise). Appelé par Controllers/ExerciseView.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Cartoon = require(script.Parent.Cartoon)
local Config = require(ReplicatedStorage.Shared.Config)
local ExerciseFx = require(script.Parent.ExerciseFx)
local ExerciseGear = require(script.Parent.ExerciseGear)
local PerfectParty = require(script.Parent.PerfectParty)
local Reps = require(ReplicatedStorage.Shared.Util.Reps)
local Sounds = require(script.Parent.Sounds)
local Texts = require(ReplicatedStorage.Shared.Texts)
local XPBar = require(script.Parent.XPBar)

local ExerciseGame = {}

local T = Texts.Training
local EVERY = Config.Training.Free.HitEvery
local WHITE = Color3.new(1, 1, 1)
local SIZE = 130 -- pixels d'un orbe
local LIFE = 5 -- secondes à l'écran
local FIRST = 4 -- secondes avant le premier
local PERFECT, LATE = 0.36, 0.62 -- parts de la vie où l'anneau touche l'orbe, puis repart : cliquer entre les deux est parfait
local SCALE = { 0, 2, 4, 7, 9, 12 } -- demi-tons : la note monte à chaque « Parfait » d'affilée
local BAR = Vector2.new(0, -60) -- où est l'haltère à l'écran, depuis le centre
local FLAME: ExerciseGear.Sheet = { image = ExerciseGear.PAINT, cell = Vector2.new(256, 256), columns = 4 }
local GOLD = Color3.fromHex("ffa51f")
local MOTES = 170 -- étincelles à l'écran, au plus

type Mote = {
	image: ImageLabel,
	at: Vector2,
	speed: Vector2,
	age: number,
	life: number,
	size: number,
	drag: number,
	fall: number,
}
type Orb = { gui: TextButton, plate: ImageLabel, bolt: ImageLabel, born: number, at: Vector2 }

local root: Frame? = nil -- cadre de tous les effets, centré, à l'échelle de l'écran
local screen: ScreenGui? = nil
local border: ScreenGui? = nil -- calque des flammes : tout l'écran, encoche du téléphone comprise
local connection: RBXScriptConnection? = nil
local motes: { Mote } = {}
local orb: Orb? = nil
local edges: { ImageLabel } = {} -- flammes de la furie
local fury = false
local gearTier = 0
local nextAt = 0
local zoom: UIScale? = nil -- échelle du cadre
local side = 1 -- côté des prochains kilos
local boom, force = 0, 0 -- dernière secousse : heure et force
local streak = 0 -- « Parfait » d'affilée
local way = 1 -- côté du prochain bouton
local VIOLET = Cartoon.VIOLET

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

local function mote(
	parent: Frame,
	sheet: ExerciseGear.Sheet,
	at: Vector2,
	speed: Vector2,
	color: Color3,
	size: number,
	life: number,
	fall: number
)
	if #motes >= MOTES then
		return
	end
	local image = ExerciseGear.sprite(parent, sheet, px(0), color, 0, 45)
	image.Rotation = math.random(0, 360)
	table.insert(motes, {
		image = image,
		at = at,
		speed = speed,
		age = 0,
		life = life,
		size = size,
		drag = if fall > 0 then 0.9 else 2.6,
		fall = fall,
	})
end

-- Étoiles qui jaillissent puis retombent.
local function stars(parent: Frame, at: Vector2, count: number, power: number)
	for _ = 1, count do
		local angle = -math.pi / 2 + (math.random() - 0.5) * 2.6
		local speed = Vector2.new(math.cos(angle), math.sin(angle)) * power * (0.45 + math.random() * 0.55)
		local size = 34 + math.random() * 26
		mote(parent, ExerciseGear.BIGSTAR, at, speed, GOLD, size, 0.9 + math.random() * 0.5, 1500)
	end
end

-- Petites lueurs tout autour de `at`.
local function spray(parent: Frame, at: Vector2, color: Color3, count: number, power: number)
	for _ = 1, count do
		local angle = math.random() * math.pi * 2
		local speed = Vector2.new(math.cos(angle), math.sin(angle)) * power * (0.25 + math.random() * 0.75)
		mote(parent, ExerciseGear.STAR, at, speed, color, 16 + math.random() * 26, 0.5 + math.random() * 0.5, 0)
	end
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
			m.speed = m.speed * math.max(0, 1 - m.drag * dt) + Vector2.new(0, m.fall * dt)
			m.image.Rotation += (if m.fall > 0 then m.speed.X * 0.6 else 60) * dt
			m.at += m.speed * dt
			m.image.Position = middle(m.at)
			m.image.Size = px(m.size * math.sin(math.pi * math.min(1, 0.15 + u * 0.85)))
			m.image.ImageTransparency = u ^ 4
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

-- Au-dessus de sa tête, à l'écran, où que soit la caméra.
local function above(): Vector2
	local character, camera, scale = Players.LocalPlayer.Character, workspace.CurrentCamera, zoom
	local head = character and character:FindFirstChild("Head")
	if not (head and head:IsA("BasePart") and scale) then
		return BAR
	end
	local on, visible = camera:WorldToViewportPoint(head.Position + Vector3.new(0, 1.1, 0))
	if not visible then
		return BAR
	end
	local at = (Vector2.new(on.X, on.Y) - camera.ViewportSize / 2) / scale.Scale
	return Vector2.new(math.clamp(at.X, -400, 400), math.clamp(at.Y, -240, 200))
end

-- 6 000 → « 6,000 KG », 240 000 000 → « 240,000 T », 4,9e9 → « 4.9M T », 1,58e13 → « 15.8B T » (« 15,8 Md T » en français).
function ExerciseGame.weight(kilos: number): string
	local tons = kilos / 1000
	if tons < 10 then
		return string.format(T.Weights[1], XPBar.spaced(math.round(kilos)))
	elseif tons < 1e6 then
		return string.format(T.Weights[2], XPBar.spaced(math.round(tons)))
	end
	local unit = if tons < 1e9 then 3 else 4
	local value = tons / (if unit == 3 then 1e6 else 1e9)
	-- Trois chiffres, sans zéro inutile : on voit encore le compteur avancer.
	local text = string.format(if value < 10 then "%.2f" elseif value < 100 then "%.1f" else "%.0f", value)
	if string.find(text, ".", 1, true) then
		text = text:gsub("0+$", ""):gsub("%.$", ""):gsub("%.", Texts.DecimalSeparator)
	end
	return string.format(T.Weights[unit], text)
end

-- « +20 KG » qui saute, reste un instant, monte et s'efface. `boosted` : plus gros, dans la couleur du bonus.
function ExerciseGame.kilos(amount: number, boosted: boolean)
	local parent = root
	if not parent or PerfectParty.left() > 0 then
		return
	end
	side = -side
	local pair = if not boosted then Cartoon.BLUE elseif fury then Cartoon.YELLOW else Cartoon.VIOLET
	local size = if boosted then 50 + math.random(0, 10) else 36
	local at = above()
		+ Vector2.new(side * (if boosted then math.random(190, 230) else math.random(35, 70)), -math.random(0, 26))
	local holder = Instance.new("CanvasGroup") -- le mot et son icône s'effacent ensemble
	holder.Name = "Kilos"
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	holder.Position = middle(at)
	holder.Size = UDim2.fromOffset(size * 7.4, size * 1.7)
	holder.BackgroundTransparency = 1
	holder.Rotation = side * math.random(0, 5)
	holder.ZIndex = 50
	holder.Parent = parent
	local label = Cartoon.label(holder, "Value", `+{ExerciseGame.weight(amount)}`, size, pair[1], 4)
	label.Size = UDim2.new(1, -size * 1.7, 1, 0)
	label.TextXAlignment = Enum.TextXAlignment.Right
	local icon = ExerciseGear.sprite(holder, ExerciseGear.WEIGHT, px(size * 1.5), pair[1], 0, 2)
	icon.Position = UDim2.new(1, -size * 0.8, 0.5, 0)
	local scale = Instance.new("UIScale")
	scale.Scale = 0.3
	scale.Parent = holder
	tween(scale, 0.22, { Scale = 1 }, Enum.EasingStyle.Back)
	tween(holder, 1.1, { Position = middle(at - Vector2.new(0, 95)) }, Enum.EasingStyle.Sine)
	tween(holder, 0.45, { GroupTransparency = 1 }, nil, 0.65)
	task.delay(1.1, holder.Destroy, holder)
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
	local at = target.at
	removeOrb()
	PerfectParty.count(parent, streak)
	local rank = PerfectParty.step(streak) -- tous les 10 : la fête remplace le mot, l'éclair et la note
	-- Éclair violet sur tout l'écran.
	local gui = screen
	if gui and rank == 0 then
		local flash = Instance.new("Frame")
		flash.Size = UDim2.fromScale(1, 1)
		flash.BorderSizePixel = 0
		flash.BackgroundColor3 = VIOLET[1]
		flash.BackgroundTransparency = 0.45
		flash.Parent = gui
		tween(flash, 0.35, { BackgroundTransparency = 1 })
		task.delay(0.35, flash.Destroy, flash)
	end
	burst(parent, ExerciseGear.BURST, at, WHITE, if perfect then 420 else 300, 0.35, 39)
	burst(parent, ExerciseGear.RING, at, WHITE, if perfect then 560 else 400, 0.5, 40)
	stars(parent, at, if perfect then 10 + math.min(streak, 6) * 2 else 6, 760)
	spray(parent, at, VIOLET[1], 16, 620)
	local text = if not perfect then T.Nice elseif streak > 1 then string.format(T.Streak, streak) else T.Perfect
	local color = if perfect then Cartoon.YELLOW[1] else WHITE
	if rank == 0 then
		word(parent, text, at - Vector2.new(0, 40), if perfect then 54 + math.min(streak, 6) * 4 else 42, color, 0.8)
	end
	shake(if perfect then 12 else 6)
	if rank > 0 then
		local theme = Config.Arena.Order[ReplicatedStorage:GetAttribute("Arena") :: number]
		PerfectParty.play(rank, (ExerciseFx.reach(theme, gearTier)))
	elseif perfect then
		Sounds.exercise("Perfect", gearTier, Reps.tempo(gearTier) * 2 ^ (SCALE[math.min(streak, #SCALE)] / 12))
	else
		Sounds.exercise("Orb", gearTier)
	end
	onHit(perfect, reps)
end

-- Un bouton à gauche ou à droite du personnage, jamais dessus ni sous l'interface.
local function spawn(parent: Frame, onHit: (boolean, number) -> ())
	way = -way
	local touch = UserInputService.TouchEnabled -- loin du bouton HUB (Dash, Figure et saut sont cachés : Controllers/Freeze)
	local at = Vector2.new(
		way * math.random(230, if touch then 310 else 330),
		math.random(if touch then -20 else -120, if touch then 50 else 40)
	)
	local button = Instance.new("TextButton")
	button.Name = "Target"
	button.Text = ""
	button.BackgroundTransparency = 1
	button.Selectable = false
	button.AnchorPoint = Vector2.new(0.5, 0.5)
	button.Position = middle(at)
	button.Size = px(SIZE)
	button.ZIndex = 42
	button.Parent = parent
	local plate = ExerciseGear.sprite(button, ExerciseGear.PLATE, UDim2.fromScale(1.12, 1.12), Cartoon.YELLOW[1], 0, 4)
	local bolt = ExerciseGear.sprite(button, ExerciseGear.BOLT, UDim2.fromScale(0.62, 0.62), WHITE, 0, 6)
	-- L'anneau qui se referme : blanc, puis vert quand c'est le moment.
	local closing = Instance.new("Frame")
	closing.Name = "Closing"
	closing.AnchorPoint = Vector2.new(0.5, 0.5)
	closing.Position = UDim2.fromScale(0.5, 0.5)
	closing.Size = UDim2.fromScale(2.4, 2.4)
	closing.BackgroundTransparency = 1
	closing.Parent = button
	Cartoon.corner(closing, UDim.new(0.5, 0))
	local line = Cartoon.outline(closing, 7, WHITE)
	line.Transparency = 0.9
	tween(closing, LIFE * PERFECT, { Size = UDim2.fromScale(1.06, 1.06) }, Enum.EasingStyle.Linear)
	tween(line, LIFE * PERFECT, { Transparency = 0.05 }, Enum.EasingStyle.Linear)
	tween(line, 0.15, { Color = Cartoon.GREEN[1] }, nil, LIFE * PERFECT)
	-- Pas un tween retardé : il annulerait tout de suite celui qui referme l'anneau (même propriété).
	task.delay(LIFE * LATE, function()
		if closing.Parent then
			tween(closing, 0.4, { Size = UDim2.fromScale(1.5, 1.5) })
			tween(line, 0.4, { Transparency = 1 })
		end
	end)
	local scale = Instance.new("UIScale")
	scale.Scale = 0
	scale.Parent = button
	tween(scale, 0.35, { Scale = 1 }, Enum.EasingStyle.Back)
	burst(parent, ExerciseGear.BURST, at, Cartoon.YELLOW[1], 320, 0.45, 41)
	Sounds.tuned("Pop")

	local target: Orb = { gui = button, plate = plate, bolt = bolt, born = os.clock(), at = at }
	orb = target
	button.MouseButton1Down:Connect(function()
		hit(parent, target, onHit)
	end)
end

local function stepOrb(target: Orb, now: number)
	local age = now - target.born
	if age >= LIFE then
		orb = nil
		local scale = target.gui:FindFirstChildOfClass("UIScale")
		if scale then
			tween(scale, 0.25, { Scale = 0 })
		end
		task.delay(0.25, target.gui.Destroy, target.gui)
		return
	end
	-- Le disque roule sur lui-même, et l'éclair bat plus vite quand c'est le moment.
	local ready = age / LIFE >= PERFECT and age / LIFE <= LATE
	local beat = math.abs(math.sin(age * (if ready then 11 else 5)))
	target.plate.Rotation = age * (if ready then 160 else 70)
	target.bolt.Size = UDim2.fromScale(0.62, 0.62):Lerp(UDim2.fromScale(0.8, 0.8), beat * (if ready then 1 else 0.4))
	target.bolt.Rotation = math.sin(age * 6) * 6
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
		stepOrb(orb, now)
	end
	if fury then
		-- Dessin animé à 12 images par seconde : elles montent et redescendent (images 4 à 8 de la planche).
		for i, edge in edges do
			local at = 4 + math.abs((now * 12 + i * 3) // 1 % 8 - 4)
			edge.ImageRectOffset = Vector2.new(at % 4, at // 4) * FLAME.cell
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

-- Annonces descendues sous la bulle du tuto (Controllers/AfkCoach) tant qu'elle est là.
local function lowered(): number
	return if Players.LocalPlayer.PlayerGui:FindFirstChild("AfkCoach") then 85 else 0
end

-- Un palier franchi : le nouvel haltère (son nom : `name`) sort de la lumière.
function ExerciseGame.reveal(tier: number, name: string)
	gearTier = tier
	local parent, wait = root, PerfectParty.left()
	if not parent then
		return
	end
	if wait > 0 then
		-- Une fête à la fois ; plusieurs haltères d'affilée : seul le dernier est annoncé.
		task.delay(wait, function()
			if root == parent and gearTier == tier then
				ExerciseGame.reveal(tier, name)
			end
		end)
		return
	end
	local pair = ExerciseGear.colors(tier)
	local power = 1 + tier / 60 -- de 1 à 2 : plus l'haltère est rare, plus c'est grand
	burst(parent, ExerciseGear.GLOW, BAR, WHITE, 1700, 0.6, 36)
	burst(parent, ExerciseGear.BURST, BAR, Cartoon.YELLOW[1], 900 * power, 0.9, 37)
	stars(parent, Vector2.new(0, 60), 26, 1050)
	local low = lowered()
	word(parent, T.NewGear, Vector2.new(0, low - 270), 46, Cartoon.YELLOW[1], 1.9)
	word(parent, name, Vector2.new(0, low - 215), 66, pair[1], 1.9)
	shake(14 * power)
	Sounds.tuned("Level", 1, true)
end

local function ignite(parent: Frame, gui: ScreenGui)
	-- Grandes flammes dans les deux coins, de part et d'autre de la barre : rouges derrière, dorées devant.
	for i = 1, 8 do
		local from = if i % 2 == 0 then 0 else 1 -- bord gauche ou droit
		local rank = (i - 1) // 2 -- 0 au bord, 3 vers le milieu
		local front = rank % 2
		local color = if front == 1 then Cartoon.YELLOW[2] else Color3.fromHex("ff4a1f")
		local tall = (if UserInputService.TouchEnabled then 0.6 else 0.8) - rank * 0.13
		local edge = ExerciseGear.sprite(gui, FLAME, UDim2.fromScale(tall, tall), color, 0, 1 + front)
		edge.SizeConstraint = Enum.SizeConstraint.RelativeYY
		edge.AnchorPoint = Vector2.new(0.5, 0.85) -- le pied des flammes est à 85 % de l'image
		local place = UDim2.fromScale(math.abs(from - 0.02 - rank * 0.075), 1.02)
		edge.Position = place + UDim2.fromScale(0, 0.7)
		tween(edge, 0.45, { Position = place }, Enum.EasingStyle.Back, rank * 0.05)
		edges[i] = edge
	end
	burst(parent, ExerciseGear.GLOW, BAR, Cartoon.YELLOW[1], 1600, 0.7, 36)
	burst(parent, ExerciseGear.BURST, BAR, WHITE, 1000, 0.6, 37)
	stars(parent, BAR, 24, 1000)
	word(parent, T.Fury, Vector2.new(0, lowered() - 230), 78, Cartoon.YELLOW[1], 1.2)
	shake(20)
	Sounds.exercise("Fury", gearTier)
end

function ExerciseGame.setFury(on: boolean)
	local gui, parent = border, root
	if on == fury or not (gui and parent) then
		return
	end
	fury = on
	for _, edge in edges do
		tween(edge, 0.4, { Position = edge.Position + UDim2.fromScale(0, 0.7) }, Enum.EasingStyle.Back)
		task.delay(0.4, edge.Destroy, edge)
	end
	table.clear(edges)
	nextAt = os.clock() + EVERY[1]
	if not on then
		return
	end
	removeOrb()
	local wait = PerfectParty.left()
	if wait > 0 then
		task.delay(
			wait,
			function() -- les flammes cacheraient les mascottes : la furie compte déjà, elle se voit après
				if root == parent and fury and #edges == 0 then
					ignite(parent, gui)
				end
			end
		)
	else
		ignite(parent, gui)
	end
end

function ExerciseGame.close()
	if connection then
		connection:Disconnect()
		connection = nil
	end
	if screen then
		screen:Destroy()
		screen = nil
	end
	if border then
		border:Destroy()
		border = nil
	end
	PerfectParty.stop()
	root = nil
	orb = nil
	fury = false
	streak = 0
	table.clear(motes)
	table.clear(edges)
end

-- `onHit(parfait, répétitions)` : un bouton vient d'être touché. Pas nommée `start` : Shared/Bootstrap la lancerait
-- partout, même au hub et en Coupe.
function ExerciseGame.open(onHit: (boolean, number) -> ())
	ExerciseGame.close()
	local gui = Instance.new("ScreenGui")
	gui.Name = "ExerciseGame"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 7 -- sous les jauges et le bouton (Controllers/ExerciseView)
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	screen = gui
	local full = Instance.new("ScreenGui")
	full.Name = "ExerciseBorder"
	full.ResetOnSpawn = false
	full.ScreenInsets = Enum.ScreenInsets.None -- sinon les flammes sont coupées à côté de l'encoche
	full.DisplayOrder = 6 -- sous les boutons et les effets
	full.Parent = gui.Parent
	border = full
	local parent = Instance.new("Frame")
	parent.Name = "Stage"
	parent.AnchorPoint = Vector2.new(0.5, 0.5)
	parent.Position = UDim2.fromScale(0.5, 0.5)
	parent.Size = UDim2.fromOffset(1000, 700)
	parent.BackgroundTransparency = 1
	parent.ZIndex = 2
	parent.Parent = gui
	local scale = Instance.new("UIScale")
	scale.Parent = parent
	root, zoom = parent, scale
	nextAt = os.clock() + FIRST
	task.spawn(PerfectParty.preload)
	connection = RunService.RenderStepped:Connect(function(dt)
		local view = workspace.CurrentCamera.ViewportSize -- à chaque image : fenêtre agrandie, téléphone tourné
		scale.Scale = math.min(1.2, view.X / 1000, view.Y / 700)
		step(dt, onHit)
	end)
end

return ExerciseGame
