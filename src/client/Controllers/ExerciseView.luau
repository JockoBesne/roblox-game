--!strict
-- Arène libre (#224) : bouton S'ENTRAÎNER / ARRÊTER, compteur de répétitions, barre vers le prochain matériel et XP
-- gagnée. Le serveur compte (Systems/Exercise, attributs Exercise* du Player) ; ici, on joue la boucle du mouvement et on
-- avance le compteur d'un cran à chaque répétition vue (repère « Rep » de l'animation), recalé sur le serveur.
-- Bouger, sauter, dasher ou une figure arrête l'exercice. La caméra se cale une fois devant le personnage, puis reste au joueur.
-- Roblox déconnecte après 20 min sans rien toucher : message à Config.Training.Free.IdleWarning.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Animations = require(script.Parent.Animations)
local Cartoon = require(script.Parent.Cartoon)
local Config = require(ReplicatedStorage.Shared.Config)
local ExerciseFx = require(script.Parent.ExerciseFx)
local Net = require(ReplicatedStorage.Shared.Net)
local Reps = require(ReplicatedStorage.Shared.Util.Reps)
local Texts = require(ReplicatedStorage.Shared.Texts)
local XPBar = require(script.Parent.XPBar)

local T = Texts.Training
local FREE = Config.Training.Free
local ZOOM = 12 -- studs : pendant l'exercice, la caméra peut venir plus près que d'habitude
local GRACE = 0.4 -- s après le départ : la touche encore enfoncée n'arrête pas l'exercice
local RESYNC = 2 -- répétitions d'écart avec le serveur avant de recaler le compteur
local POP = TweenInfo.new(0.18, Enum.EasingStyle.Back, Enum.EasingDirection.Out)

local ExerciseView = { Place = "Match" } -- partie seulement (Shared/Bootstrap)

local player = Players.LocalPlayer
local active: AnimationTrack? = nil -- boucle en cours
local startedAt = 0
local farZoom = player.CameraMinZoomDistance -- réglage du jeu, rendu à la fin de l'exercice
local shown = 0 -- répétitions affichées
local tier = 0
local refresh: () -> () = function() end
local pop: () -> () = function() end

local function number(name: string): number
	local value = player:GetAttribute(name)
	return if typeof(value) == "number" then value else 0
end

local function theme(): string
	return Config.Arena.Order[ReplicatedStorage:GetAttribute("Arena") :: number]
end

-- Compte du serveur, exercice en cours compris.
local function counted(): number
	local since = player:GetAttribute("ExerciseSince")
	if typeof(since) ~= "number" or player:GetAttribute("ExerciseLimit") == true then
		return number("ExerciseReps")
	end
	return Reps.live(number("ExerciseReps"), since, workspace:GetServerTimeNow())
end

local function onRep()
	local character = player.Character
	if not (active and character) then
		return
	end
	local real = counted()
	if player:GetAttribute("ExerciseLimit") == true then
		shown = real
	else
		shown += 1
		if math.abs(shown - real) > RESYNC then
			shown = real
		end
	end
	ExerciseFx.rep(character, shown)
	if Reps.tier(shown) > tier then
		tier = Reps.tier(shown)
		ExerciseFx.hold(character, theme(), tier)
		ExerciseFx.party(character)
	end
	refresh()
	pop()
end

-- Caméra devant le personnage, un peu de côté ; le joueur la reprend quand il veut.
local function frame(root: BasePart)
	local look = root.CFrame.LookVector
	local from = root.Position + look * 13 + root.CFrame.RightVector * 4 + Vector3.new(0, 2.5, 0)
	workspace.CurrentCamera.CFrame = CFrame.lookAt(from, root.Position)
	-- Le zoom appartient aux scripts de caméra de Roblox : on le force un instant par ses bornes.
	local far = player.CameraMaxZoomDistance
	player.CameraMinZoomDistance = ZOOM
	player.CameraMaxZoomDistance = ZOOM
	task.delay(0.1, function()
		player.CameraMaxZoomDistance = far
	end)
end

local function begin()
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local name = FREE.Arenas[theme()]
	if active or not (character and root and root:IsA("BasePart") and name) then
		return
	end
	startedAt = os.clock()
	shown = counted()
	tier = Reps.tier(shown)
	frame(root)
	local track = Animations.loop(name :: any)
	if not track then
		return -- animation absente : le compteur du serveur tourne quand même
	end
	active = track
	track:GetMarkerReachedSignal("Rep"):Connect(function()
		if active == track then
			onRep()
		end
	end)
	-- Un autre geste (dash, figure) l'a coupée : on arrête l'exercice.
	track.Stopped:Once(function()
		if active == track then
			Net.fireServer("StopExercise")
		end
	end)
	task.delay(0.35, function() -- les bras sont en place
		if active == track and player.Character == character then
			ExerciseFx.plant(character)
			ExerciseFx.hold(character, theme(), tier)
		end
	end)
end

local function finish()
	local track = active
	active = nil
	if track then
		track:Stop(0.25)
	end
	ExerciseFx.stop()
	player.CameraMinZoomDistance = farZoom
	shown = counted()
end

local function onSince()
	if player:GetAttribute("ExerciseSince") ~= nil then
		begin()
	else
		finish()
	end
	refresh()
end

local function interrupt()
	if player:GetAttribute("ExerciseSince") ~= nil and os.clock() - startedAt > GRACE then
		Net.fireServer("StopExercise")
	end
end

local function watch(character: Model)
	local humanoid = character:WaitForChild("Humanoid", 10)
	if humanoid and humanoid:IsA("Humanoid") then
		humanoid:GetPropertyChangedSignal("MoveDirection"):Connect(function()
			if humanoid.MoveDirection.Magnitude > 0.1 then
				interrupt()
			end
		end)
	end
end

local function build(): ScreenGui
	local gui = Instance.new("ScreenGui")
	gui.Name = "Exercise"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 8
	gui.Parent = player:WaitForChild("PlayerGui")
	local scale = Instance.new("UIScale")
	scale.Scale = if workspace.CurrentCamera.ViewportSize.Y < 500 then 0.62 else 1
	scale.Parent = gui

	local top = Instance.new("Frame")
	top.Name = "Counter"
	top.AnchorPoint = Vector2.new(0.5, 0)
	top.Position = UDim2.new(0.5, 0, 0, 14)
	top.Size = UDim2.fromOffset(380, 150)
	top.BackgroundTransparency = 1
	top.Parent = gui

	local count = Cartoon.label(top, "Reps", "0", 68, nil, 4)
	count.AnchorPoint = Vector2.new(0.5, 0.5)
	count.Position = UDim2.new(0.5, 0, 0, 34)
	count.Size = UDim2.new(1, 0, 0, 68)
	local bounce = Instance.new("UIScale")
	bounce.Parent = count
	local unit = Cartoon.label(top, "Unit", T.Reps, 22, Cartoon.MUTED, 2)
	unit.Position = UDim2.fromOffset(0, 66)
	unit.Size = UDim2.new(1, 0, 0, 24)

	local bar = Instance.new("Frame")
	bar.Name = "Bar"
	bar.Position = UDim2.fromOffset(30, 96)
	bar.Size = UDim2.new(1, -60, 0, 18)
	bar.BackgroundColor3 = Cartoon.INK
	bar.Parent = top
	Cartoon.corner(bar, UDim.new(0.5, 0))
	Cartoon.outline(bar, 3)
	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.Size = UDim2.fromScale(0, 1)
	fill.Parent = bar
	Cartoon.corner(fill, UDim.new(0.5, 0))
	Cartoon.paint(fill, Cartoon.YELLOW, true)
	local goal = Cartoon.label(top, "Goal", "", 20, nil, 2)
	goal.Position = UDim2.fromOffset(0, 120)
	goal.Size = UDim2.new(1, 0, 0, 24)

	local xp = Cartoon.label(gui, "XP", "", 30, Cartoon.GREEN[1], 3)
	xp.AnchorPoint = Vector2.new(0.5, 1)
	xp.Position = UDim2.new(0.5, 0, 1, -100)
	xp.Size = UDim2.fromOffset(620, 34)

	local button = Cartoon.button(gui, "Train", T.Start, Cartoon.GREEN, 34)
	button.AnchorPoint = Vector2.new(0.5, 1)
	button.Position = UDim2.new(0.5, 0, 1, -24)
	button.Size = UDim2.fromOffset(270, 66)
	button.Activated:Connect(function()
		Net.fireServer(if player:GetAttribute("ExerciseSince") ~= nil then "StopExercise" else "StartExercise")
	end)

	local idle = Cartoon.label(gui, "Idle", T.Idle, 34, Cartoon.YELLOW[1], 3)
	idle.AnchorPoint = Vector2.new(0.5, 0.5)
	idle.Position = UDim2.fromScale(0.5, 0.36)
	idle.Size = UDim2.fromOffset(760, 84)
	idle.Visible = false
	player.Idled:Connect(function(seconds: number)
		idle.Visible = seconds >= FREE.IdleWarning
	end)
	UserInputService.InputBegan:Connect(function()
		idle.Visible = false
	end)

	function pop()
		bounce.Scale = 1.18
		TweenService:Create(bounce, POP, { Scale = 1 }):Play()
	end
	function refresh()
		local loaded = player:GetAttribute("ExerciseReps") ~= nil
		gui.Enabled = ReplicatedStorage:GetAttribute("Phase") == "Free" and loaded
		if not gui.Enabled then
			return
		end
		local training = player:GetAttribute("ExerciseSince") ~= nil
		Cartoon.setText(button, if training then T.Stop else T.Start)
		Cartoon.paint(button, if training then Cartoon.RED else Cartoon.GREEN, true)
		local reps = if active then shown else counted()
		count.Text = XPBar.spaced(reps)
		local nextAt = Reps.nextAt(reps)
		local before = if Reps.tier(reps) > 0 then FREE.Tiers[Reps.tier(reps)] else 0
		goal.Text = if nextAt then string.format(T.NextGear, XPBar.spaced(nextAt)) else T.LastGear
		fill.Size = UDim2.fromScale(if nextAt then (reps - before) / (nextAt - before) else 1, 1)
		local gained = number("ExerciseXP")
		if player:GetAttribute("ExerciseLimit") == true then
			xp.Text = T.FreeLimit
		else
			xp.Text = if gained > 0 then string.format(T.XP, XPBar.spaced(gained)) else ""
		end
	end
	return gui
end

function ExerciseView.start()
	build()
	for _, name in { "ExerciseReps", "ExerciseXP", "ExerciseLimit" } do
		player:GetAttributeChangedSignal(name):Connect(function()
			refresh()
		end)
	end
	player:GetAttributeChangedSignal("ExerciseSince"):Connect(onSince)
	ReplicatedStorage:GetAttributeChangedSignal("Phase"):Connect(function()
		refresh()
	end)
	UserInputService.JumpRequest:Connect(interrupt)
	player.CharacterAdded:Connect(watch)
	if player.Character then
		task.spawn(watch, player.Character)
	end
	refresh()
end

return ExerciseView
