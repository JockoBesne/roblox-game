--!strict
-- Fin du tuto (Controllers/Tutorial), dans le même stade :
-- 1. Le défi : 15 s de balles, et les 5 arènes défilent autour du joueur. Chaque geste utilisé s'allume en bas ; le combo
--    monte à chaque balle évitée. On ne peut pas perdre : une touche remet seulement le combo à zéro.
-- 2. La note (Shared/Tutorial.grade) : C, B, A ou S, avec « Encore ! » pour faire mieux tout de suite.
-- 3. La mission : le chemin des 5 arènes, et la vague à atteindre pour la suivante.
-- Chez ce joueur seulement, sans récompense : rien n'est envoyé au serveur.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Animations = require(script.Parent.Animations)
local Arenas = require(script.Parent.Arenas)
local Ballistics = require(ReplicatedStorage.Shared.Util.Ballistics)
local Balls = require(script.Parent.Balls)
local Cartoon = require(script.Parent.Cartoon)
local CharacterFx = require(script.Parent.CharacterFx)
local Config = require(ReplicatedStorage.Shared.Config)
local Dash = require(script.Parent.Dash)
local Figures = require(script.Parent.Figures)
local Freeze = require(script.Parent.Freeze)
local Rules = require(ReplicatedStorage.Shared.Tutorial)
local Sounds = require(script.Parent.Sounds)
local Texts = require(ReplicatedStorage.Shared.Texts)
local TutorialView = require(script.Parent.TutorialView)
local TutorialWorlds = require(script.Parent.TutorialWorlds)
local Types = require(ReplicatedStorage.Shared.Types)
local WaveParty = require(script.Parent.WaveParty)

local T = Texts.Tutorial

local TutorialFinal = {}

local WORLD_TIME = 3 -- s par arène : 15 s en tout
local GAPS = { 1.1, 1, 0.85, 0.75, 0.65 } -- s entre deux balles, arène par arène
local SPEEDS = { 34, 37, 40, 44, 48 } -- studs/s, arène par arène
local SAFE = 1 -- s sans nouvelle touche, comme dans une partie
local FAR = 22 -- studs : pas de canon plus près que cela
local CALM = 0.6 -- s avant d'accepter un choix : à la manette, le bouton du saut est aussi celui qui valide
local WAIT = 30 -- s avant de continuer tout seul
local GRADES: { [string]: Cartoon.Pair } =
	{ S = Cartoon.YELLOW, A = Cartoon.GREEN, B = Cartoon.BLUE, C = Cartoon.VIOLET }
local POP = TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
local STAMP = TweenInfo.new(0.28, Enum.EasingStyle.Quad, Enum.EasingDirection.In)

local player = Players.LocalPlayer
local nextId = -1000 -- négatifs, et loin de ceux de Controllers/Tutorial

type Stopped = () -> boolean

local function rootPart(): BasePart?
	local character = player.Character
	return character and character.PrimaryPart
end

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

-- Attend `seconds` ou que `done` soit vrai. Faux si le joueur a passé le tuto.
local function pause(seconds: number, stopped: Stopped, done: (() -> boolean)?): boolean
	local stop = os.clock() + seconds
	while os.clock() < stop and not stopped() and not (done and done()) do
		task.wait()
	end
	return not stopped()
end

local function pop(gui: GuiObject, from: number)
	local scale = gui:FindFirstChildOfClass("UIScale") or Instance.new("UIScale")
	scale.Parent = gui
	scale.Scale = from
	TweenService:Create(scale, POP, { Scale = 1 }):Play()
end

-- Ramené au centre : on voit arriver les balles de partout, et la caméra n'est pas collée au muret.
function TutorialFinal.recenter(limit: number)
	local root = rootPart()
	local center = Ballistics.arena()
	if root and root.Parent and flat(root.Position - center).Magnitude > limit then
		local move = flat(center - root.Position);
		(root.Parent :: Model):PivotTo((root.Parent :: Model):GetPivot() + move)
		root.AssemblyLinearVelocity = Vector3.zero
		local camera = workspace.CurrentCamera
		camera.CFrame += move
		CharacterFx.ring(center + Vector3.new(0, 0.2, 0), ColorSequence.new(Cartoon.YELLOW[1]), 9, 0.5)
		Sounds.play("Blast", 1.5)
	end
end

-- Le défi ---------------------------------------------------------------------------------------------------------

local MOVES = { "Jump", "Double", "Dash", "Trick" } -- mêmes noms que les étapes et que leurs textes

-- Une pastille par geste, et le temps qui reste.
local function panel(gui: Instance): (Frame, (string) -> (), (number) -> ())
	local bar = Instance.new("Frame")
	bar.Name = "Challenge"
	bar.AnchorPoint = Vector2.new(0.5, 1)
	bar.BackgroundTransparency = 1
	bar.Position = UDim2.fromScale(0.5, 0.97)
	bar.Size = UDim2.fromScale(0.46, 0.12) -- entre le joystick et les boutons d'un téléphone
	bar.Parent = gui
	local track = Arenas.panel(bar, "Time", Cartoon.WINDOW, UDim.new(0.5, 0), 3)
	track.Size = UDim2.fromScale(1, 0.2)
	local fill = Instance.new("Frame")
	fill.BorderSizePixel = 0
	fill.Size = UDim2.fromScale(1, 1)
	fill.Parent = track
	Cartoon.corner(fill, UDim.new(0.5, 0))
	Cartoon.paint(fill, Cartoon.YELLOW)
	local chips: { [string]: Frame } = {}
	for i, move in MOVES do
		local chip = Arenas.panel(bar, move, Cartoon.GREY, UDim.new(0.4, 0), 3)
		chip.AnchorPoint = Vector2.new(0.5, 1)
		chip.Position = UDim2.fromScale((i - 0.5) / #MOVES, 1)
		chip.Size = UDim2.fromScale(0.235, 0.66)
		local label = Cartoon.label(chip, "Label", (T :: any)[move], 26)
		label.AnchorPoint = Vector2.new(0.5, 0.5)
		label.Position = UDim2.fromScale(0.5, 0.5)
		label.Size = UDim2.fromScale(0.88, 0.72)
		chips[move] = chip
	end
	return bar,
		function(move)
			Cartoon.paint(chips[move], Cartoon.GREEN)
			pop(chips[move], 1.5)
		end,
		function(left)
			fill.Size = UDim2.fromScale(left, 1)
		end
end

type Ball = { data: Types.BallFired, last: Vector3, near: boolean }

-- Renvoie les touches reçues et le nombre de gestes utilisés.
local function challenge(
	stadium: Model,
	view: TutorialView.View,
	worlds: TutorialWorlds.Worlds,
	stopped: Stopped
): (number, number)
	local balls: { [number]: Ball } = {}
	local bar, tick, timer = panel(view.gui)
	local used: { [string]: boolean } = {}
	local count, hits, combo = 0, 0, 0
	local safeUntil = 0
	local function use(move: string)
		if not used[move] then
			used[move] = true
			count += 1
			tick(move)
			Sounds.play("Pop", 1 + 0.12 * count)
		end
	end
	local function setCombo(value: number)
		combo = value
		player:SetAttribute("ComboUntil", workspace:GetServerTimeNow() + 20)
		player:SetAttribute("Combo", value)
	end

	local function fire(speed: number, rolling: boolean)
		local root = rootPart()
		local cannons = stadium:FindFirstChild("Cannons")
		if not (root and cannons) then
			return
		end
		local muzzles: { BasePart } = {}
		for _, cannon in cannons:GetChildren() do
			local muzzle = cannon:FindFirstChild("Muzzle")
			if muzzle and muzzle:IsA("BasePart") and flat(muzzle.Position - root.Position).Magnitude > FAR then
				table.insert(muzzles, muzzle)
			end
		end
		if #muzzles == 0 then
			return
		end
		local center, radius = Ballistics.arena()
		local height = center.Y + if rolling then Config.Balls.Radius else Config.Balls.ChestHeight
		local muzzle = muzzles[math.random(#muzzles)].Position
		local origin = Vector3.new(muzzle.X, height, muzzle.Z)
		local direction = flat(root.Position - origin).Unit
		local now = workspace:GetServerTimeNow()
		nextId -= 1
		local data: Types.BallFired = {
			id = nextId,
			kind = if rolling then "Rolling" else "Normal",
			origin = origin,
			direction = direction,
			speed = speed,
			firedAt = now,
			expiresAt = now + Ballistics.exitDistance(origin, direction, center, radius) / speed,
			floorY = if rolling then height else nil,
		}
		Balls.show(data)
		Sounds.burst("CannonFire", 0.94 + math.random() * 0.12)
		balls[data.id] = { data = data, last = origin, near = false }
	end

	local began = os.clock()
	local world, nextBall, shots = 0, 0.6, 0
	while not stopped() do
		local t = os.clock() - began
		local wanted = t // WORLD_TIME + 1
		if wanted > #Config.Arena.Order then
			break
		end
		if wanted ~= world then
			world = wanted
			view.progress(world)
			worlds.go(Config.Arena.Order[world], true)
		end
		if t >= nextBall then
			nextBall = t + GAPS[world]
			shots += 1
			fire(SPEEDS[world], shots % 2 == 0)
		end
		timer(1 - t / (WORLD_TIME * #Config.Arena.Order))

		local root = rootPart()
		local humanoid = root and root.Parent and root.Parent:FindFirstChildOfClass("Humanoid")
		if humanoid and humanoid:GetState() == Enum.HumanoidStateType.Jumping then
			use("Jump")
		end
		if Animations.isPlaying("SaltoAvant") then
			use("Double")
		end
		if Dash.active() then
			use("Dash")
		end
		if Figures.leaping() then
			use("Trick")
		end

		local now = workspace:GetServerTimeNow()
		for id, ball in balls do
			local d = ball.data
			local position = Ballistics.position(d.origin, d.direction, d.speed, d.firedAt, now, d.floorY)
			if not root or now >= d.expiresAt then
				balls[id] = nil
			elseif
				os.clock() > safeUntil
				and not Figures.leaping()
				and Ballistics.hits(ball.last, position, root.Position)
			then
				-- En pleine figure, le corps est roulé en boule : on ne compte pas de touche.
				Balls.remove(id, position)
				balls[id] = nil
				hits += 1
				safeUntil = os.clock() + SAFE
				setCombo(0)
				Sounds.play("Hit")
				Animations.play("Hit")
			elseif not ball.near and flat(position - root.Position):Dot(d.direction) > 2 then
				ball.near = true -- passée : évitée
				setCombo(combo + 1)
			end
			ball.last = position
		end
		task.wait()
	end
	for id in balls do
		Balls.remove(id, nil)
	end
	bar:Destroy()
	return hits, count
end

-- Cartes ----------------------------------------------------------------------------------------------------------

type Choice = { text: string, colors: Cartoon.Pair }

-- Fenêtre du jeu, au milieu ; `buttons` : texte et couleur, de gauche à droite. Renvoie le numéro du bouton choisi, ou du
-- dernier au bout de WAIT secondes ; 0 si le joueur passe le tuto.
local function ask(gui: Instance, size: UDim2, buttons: { Choice }, stopped: Stopped, fill: (card: Frame) -> ()): number
	local card = Arenas.panel(gui, "Card", Cartoon.WINDOW, UDim.new(0.08, 0), 5)
	card.AnchorPoint = Vector2.new(0.5, 0.5)
	card.Position = UDim2.fromScale(0.5, 0.57)
	card.Size = size
	card.ZIndex = 10
	pop(card, 0.5)
	Sounds.play("UiOpen")
	local chosen = 0
	local opened = os.clock()
	local connections: { RBXScriptConnection } = {}
	local release = Freeze.hold("TutorialFinal")
	local ok, problem = pcall(function(): any -- une erreur ne doit pas laisser le joueur figé
		local width = 0.9 / math.max(#buttons, 2)
		local first: TextButton? = nil
		for i, button in buttons do
			local b = Cartoon.button(card, "Button" .. i, button.text, button.colors, 30)
			b.AnchorPoint = Vector2.new(0.5, 1)
			b.Position = UDim2.fromScale(0.5 + (i - (#buttons + 1) / 2) * (width + 0.02), 0.94)
			b.Size = UDim2.fromScale(width, 0.2)
			b.Modal = true -- libère la souris (caméra libre au clic droit, première personne)
			b.Activated:Connect(function()
				if chosen == 0 and os.clock() - opened > CALM then
					chosen = i
				end
			end)
			first = first or b
		end
		local function focus()
			if
				card.Parent
				and os.clock() - opened > CALM
				and UserInputService.PreferredInput == Enum.PreferredInput.Gamepad
				and not GuiService.SelectedObject
			then
				GuiService.SelectedObject = first
			end
		end
		task.delay(CALM + 0.05, focus)
		table.insert(connections, UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(focus))
		-- Réglages refermés par-dessus la carte : la sélection revient ici.
		table.insert(
			connections,
			GuiService:GetPropertyChangedSignal("SelectedObject"):Connect(function()
				task.defer(focus)
			end)
		)
		fill(card)
		return nil
	end)
	if not ok then
		warn("[Tutorial]", problem)
	end
	local going = pause(WAIT, stopped, function()
		return chosen ~= 0
	end)
	for _, connection in connections do
		connection:Disconnect()
	end
	Freeze.freeStick(card)
	release()
	card:Destroy()
	return if not going then 0 elseif chosen == 0 then #buttons else chosen
end

local function text(
	parent: Instance,
	value: string,
	y: number,
	height: number,
	maxSize: number,
	color: Color3?
): TextLabel
	local label = Cartoon.label(parent, "Line", value, maxSize, color)
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.Position = UDim2.fromScale(0.5, y)
	label.Size = UDim2.fromScale(0.9, height)
	return label
end

-- La note tombe comme un coup de tampon. Renvoie vrai pour recommencer.
local function showGrade(gui: Instance, hits: number, moves: number, best: string, stopped: Stopped): boolean
	local grade = Rules.grade(hits, moves)
	local top = grade == "S"
	local go: Choice = { text = T.Continue, colors = Cartoon.GREEN }
	local buttons = if top then { go } else { { text = T.Again, colors = Cartoon.YELLOW }, go }
	local choice = ask(gui, UDim2.fromScale(0.44, 0.56), buttons, stopped, function(card)
		local medal = Instance.new("Frame") -- la couleur fait l'effet : Roblox plafonne un texte à 100 pixels
		medal.Name = "Grade"
		medal.AnchorPoint = Vector2.new(0.5, 0.5)
		medal.BorderSizePixel = 0
		medal.Position = UDim2.fromScale(0.27, 0.34)
		medal.Size = UDim2.fromScale(0.46, 0.46)
		medal.SizeConstraint = Enum.SizeConstraint.RelativeYY
		medal.Visible = false
		medal.Parent = card
		Cartoon.corner(medal, UDim.new(0.5, 0))
		Cartoon.outline(medal, 6, Color3.new(1, 1, 1))
		Cartoon.paint(medal, GRADES[grade])
		local letter = Cartoon.label(medal, "Letter", grade, 100, nil, 5)
		letter.AnchorPoint = Vector2.new(0.5, 0.5)
		letter.Position = UDim2.fromScale(0.5, 0.48)
		letter.Size = UDim2.fromScale(0.9, 0.8)
		for i, line in
			{
				if hits == 0 then T.NoHit else string.format(T.Hits, hits),
				string.format(T.Moves, moves, #MOVES),
				string.format(T.Best, best),
			}
		do
			local label = text(card, line, 0.13 + 0.15 * (i - 1), 0.12, 34, if i == 3 then Cartoon.MUTED else nil)
			label.Position = UDim2.fromScale(0.71, label.Position.Y.Scale)
			label.Size = UDim2.fromScale(0.46, 0.12)
		end
		text(card, if top then T.Perfect else T.NextGrade, 0.64, 0.1, 26, Cartoon.YELLOW[1])
		task.delay(0.35, function()
			if not medal.Parent then
				return
			end
			medal.Visible = true
			medal.Rotation = -14
			local scale = Instance.new("UIScale")
			scale.Scale = 3
			scale.Parent = medal
			local down = TweenService:Create(scale, STAMP, { Scale = 1 })
			TweenService:Create(medal, STAMP, { Rotation = -6 }):Play()
			down:Play()
			down.Completed:Wait()
			Sounds.play(if top then "Victory" else "UiReward")
			if top or grade == "A" then
				task.spawn(WaveParty.play)
			end
		end)
	end)
	return choice == 1 and not top
end

-- Le chemin des 5 arènes : celles atteintes en couleur, la prochaine qui appelle, les autres dans l'ombre.
local function showMission(gui: Instance, stopped: Stopped)
	local goal = 2
	while goal <= #Config.Arena.Order and Arenas.reached(goal) do
		goal += 1
	end
	if goal > #Config.Arena.Order then
		return -- rejoué par un joueur qui les a toutes vues
	end
	local name = (Texts.ArenaNames :: any)[Config.Arena.Order[goal]]
	local pulse: RBXScriptConnection? = nil
	ask(gui, UDim2.fromScale(0.7, 0.66), { { text = T.Go, colors = Cartoon.GREEN } }, stopped, function(card)
		text(card, T.Mission, 0.1, 0.13, 46, Cartoon.YELLOW[1])
		local road = Instance.new("Frame")
		road.BackgroundTransparency = 1
		road.Position = UDim2.fromScale(0.04, 0.18)
		road.Size = UDim2.fromScale(0.92, 0.34)
		road.Parent = card
		for i in Config.Arena.Order do
			local x = (i - 0.5) / #Config.Arena.Order
			if i > 1 then -- pointillés depuis l'arène d'avant
				for d = 1, 3 do
					local dot = Instance.new("Frame")
					dot.AnchorPoint = Vector2.new(0.5, 0.5)
					dot.BorderSizePixel = 0
					dot.BackgroundColor3 = if i <= goal then Cartoon.YELLOW[1] else Cartoon.GREY[2]
					dot.Position = UDim2.fromScale(x - (0.5 + (d - 2) * 0.14) / #Config.Arena.Order, 0.42)
					dot.Size = UDim2.fromScale(0.07, 0.07)
					dot.SizeConstraint = Enum.SizeConstraint.RelativeYY
					dot.Parent = road
					Cartoon.corner(dot, UDim.new(0.5, 0))
				end
			end
			local badge = TutorialView.emblem(road, i, i <= goal)
			if i == goal then
				(badge:FindFirstChildOfClass("UIStroke") :: UIStroke).Color = Cartoon.YELLOW[1]
			end
			badge.Position = UDim2.fromScale(x, 0.42)
			badge.Size = UDim2.fromScale(0.8, 0.8)
			local wave = Cartoon.label(road, "Wave", string.format(Texts.Wave, Arenas.firstWave(i)), 24)
			wave.AnchorPoint = Vector2.new(0.5, 1)
			wave.Position = UDim2.fromScale(x, 1.06)
			wave.Size = UDim2.fromScale(0.18, 0.2)
			wave.TextTransparency = if i > goal then 0.5 else 0
			if i == goal then
				local scale = badge:FindFirstChildOfClass("UIScale") :: UIScale
				pulse = RunService.RenderStepped:Connect(function()
					scale.Scale = 1.08 + 0.08 * math.sin(os.clock() * 5)
				end)
			end
		end
		text(card, string.format(T.MissionLine, Arenas.firstWave(goal), name), 0.6, 0.085, 30)
		local tip = text(card, T.ReadyLine, 0.685, 0.065, 22, Cartoon.MUTED)
		tip.FontFace = Cartoon.FONT
	end)
	if pulse then
		pulse:Disconnect()
	end
end

-- Tout à la suite. S'arrête dès que `stopped()` est vrai.
function TutorialFinal.play(
	stadium: Model,
	view: TutorialView.View,
	worlds: TutorialWorlds.Worlds,
	stopped: Stopped,
	graded: () -> ()
)
	view.title(T.Ready, Cartoon.YELLOW, T.FinalLine)
	if not pause(2.6, stopped) then
		return
	end
	local order = { S = 4, A = 3, B = 2, C = 1 }
	local best = "C"
	while true do
		TutorialFinal.recenter(12)
		for i = 3, 1, -1 do
			view.title(tostring(i), Cartoon.YELLOW)
			Sounds.play(`CountTick{i}` :: any)
			if not pause(0.7, stopped) then
				return
			end
		end
		view.title(Cartoon.upper(Texts.Go), Cartoon.GREEN)
		Sounds.play("CountGo")
		task.delay(0.8, function()
			view.title("", Cartoon.GREEN)
		end)
		local hits, moves = challenge(stadium, view, worlds, stopped)
		player:SetAttribute("Combo", 0)
		if stopped() then
			return
		end
		graded()
		local grade = Rules.grade(hits, moves)
		best = if order[grade] > order[best] then grade else best
		if not showGrade(view.gui, hits, moves, best, stopped) then
			break
		end
	end
	if stopped() then
		return
	end
	Animations.play("Victory")
	showMission(view.gui, stopped)
end

return TutorialFinal
