--!strict
-- Fin du tuto (GAME.md, section 6) : premier passage à l'AFK FARM (attribut Tutorial = 2, amené ici par
-- Controllers/PortalTour). Une bulle en haut de l'écran explique en faisant, sans rien bloquer :
-- 1. il s'entraîne tout seul ; 2. taper le disque doré ; 3. la jauge des premiers XP se remplit, et ils tombent ;
-- 4. le bouton HUB, pour repartir quand on veut.
-- Rien à annoncer au serveur : ses premières répétitions sauvegardées suffisent (PlayerDataRules.sanitize).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Arenas = require(script.Parent.Arenas)
local Cartoon = require(script.Parent.Cartoon)
local Config = require(ReplicatedStorage.Shared.Config)
local Sounds = require(script.Parent.Sounds)
local Sparkles = require(script.Parent.Sparkles)
local Texts = require(ReplicatedStorage.Shared.Texts)
local TutorialView = require(script.Parent.TutorialView)
local WaveParty = require(script.Parent.WaveParty)
local XPBar = require(script.Parent.XPBar)

local AfkCoach = { Place = "Match" } -- partie seulement (Shared/Bootstrap)

local T = Texts.Tutorial
local READ = 4.5 -- s pour lire une bulle
local HIT_WAIT = 25 -- s au plus pour taper un disque : ensuite on continue sans lui
local TOP, HIDDEN = UDim2.new(0.5, 0, 0, 10), UDim2.fromScale(0.5, -0.35)
local IN = TweenInfo.new(0.5, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
local OUT = TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.In)

local player = Players.LocalPlayer

local function number(name: string): number
	local value = player:GetAttribute(name)
	return if typeof(value) == "number" then value else 0
end

-- Attend que `test` soit vrai, `seconds` au plus.
local function await(test: () -> boolean, seconds: number)
	local stop = os.clock() + seconds
	while not test() and os.clock() < stop do
		task.wait(0.1)
	end
end

local function coach()
	local playerGui = player:WaitForChild("PlayerGui")
	local gui = Instance.new("ScreenGui")
	gui.Name = "AfkCoach"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true -- tout en haut : plus bas, elle cacherait les disques dorés
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = 16 -- au-dessus du bouton HUB (Controllers/Replay), qu'elle montre
	gui.Parent = playerGui

	local bubble = Arenas.panel(gui, "Bubble", Cartoon.WINDOW, UDim.new(0.2, 0), 5)
	bubble.AnchorPoint = Vector2.new(0.5, 0)
	bubble.Position = HIDDEN
	bubble.Size = UDim2.fromScale(0.42, 0.15)
	local title, setTitle = TutorialView.headline(bubble, 46)
	title.Position = UDim2.fromScale(0.5, 0.33)
	title.Size = UDim2.fromScale(0.92, 0.46)
	local line = Cartoon.label(bubble, "Line", "", 24, nil, 2)
	line.Position = UDim2.fromScale(0.04, 0.58)
	line.Size = UDim2.fromScale(0.92, 0.28)
	Sparkles.twinkle(bubble, 6, Cartoon.YELLOW, 4)

	local showing = false
	local function hide()
		if showing then
			showing = false
			TweenService:Create(bubble, OUT, { Position = HIDDEN }):Play()
			task.wait(OUT.Time)
		end
	end
	local function say(text: string, detail: string, colors: Cartoon.Pair)
		hide()
		showing = true
		setTitle(text, colors)
		line.Text = detail
		TweenService:Create(bubble, IN, { Position = TOP }):Play()
		Sounds.play("Pop")
		task.wait(IN.Time * 0.6)
		Sparkles.burst(bubble, Vector2.new(0.5, 0.5), colors, 5)
	end

	local target: string? = nil -- nom du bouton montré par la flèche : disque doré (ExerciseGame) ou HUB (Replay)
	TutorialView.pointer(gui, function()
		local screen = target and playerGui:FindFirstChild(if target == "Hub" then "Replay" else "ExerciseGame")
		local found = screen and screen:FindFirstChild(target :: string, true)
		return if found and found:IsA("GuiObject") and found.Visible then found else nil
	end)

	local before = number("ExerciseXP")

	-- 1. Tout seul.
	say(T.CoachAuto, T.CoachAutoLine, Cartoon.BLUE)
	task.wait(READ)

	-- 2. Le disque doré. La jauge de furie, ou la furie elle-même, dit qu'il a été touché.
	local energy, fury = number("ExerciseEnergy"), number("ExerciseFury")
	local function hit(): boolean
		return number("ExerciseEnergy") > energy or number("ExerciseFury") > fury
	end
	say(T.CoachHit, T.CoachHitLine, Cartoon.YELLOW)
	target = "Target"
	await(hit, HIT_WAIT)
	target = nil
	if hit() then
		say(T.Nice, T.CoachNiceLine, Cartoon.GREEN)
		Sounds.play("Milestone")
		task.wait(2.2)
	end

	-- 3. Les premiers XP : la jauge suit le vrai versement du serveur (toutes les StepSeconds secondes).
	local every = Config.Training.StepSeconds
	local function paid(): boolean
		return number("ExerciseXP") > before
	end
	if not paid() and player:GetAttribute("ExerciseLimit") ~= true then
		say(T.CoachXP, string.format(T.CoachXPLine, every), Cartoon.VIOLET)
		local bar = Arenas.panel(bubble, "Wait", Cartoon.WINDOW[2], UDim.new(0.5, 0), 3)
		bar.AnchorPoint = Vector2.new(0.5, 0.5)
		bar.Position = UDim2.fromScale(0.5, 1)
		bar.Size = UDim2.fromScale(0.8, 0.2)
		local fill = Instance.new("Frame")
		fill.Name = "Fill"
		fill.BorderSizePixel = 0
		fill.Size = UDim2.fromScale(0.08, 1)
		fill.Parent = bar
		Cartoon.paint(fill, Cartoon.GREEN)
		Cartoon.corner(fill, UDim.new(0.5, 0))
		TweenService:Create(fill, TweenInfo.new(every, Enum.EasingStyle.Quad), { Size = UDim2.fromScale(0.95, 1) })
			:Play()
		await(paid, every + 5)
		bar:Destroy()
	end
	if paid() then
		local gained = XPBar.spaced(number("ExerciseXP") - before)
		say(string.format(T.CoachGain, gained), T.CoachGainLine, Cartoon.GREEN)
		Sounds.play("Level")
		task.spawn(WaveParty.play)
		Sparkles.burst(bubble, Vector2.new(0.2, 0.5), Cartoon.YELLOW, 6)
		Sparkles.burst(bubble, Vector2.new(0.8, 0.5), Cartoon.YELLOW, 6)
		task.wait(READ)
	end

	-- 4. Repartir.
	say(T.CoachHub, string.format(T.CoachHubLine, Config.Training.DailySeconds // 60), Cartoon.BLUE)
	target = "Hub"
	task.wait(READ + 2.5)
	target = nil
	hide()
	gui:Destroy()
end

function AfkCoach.start()
	while player:GetAttribute("Tutorial") == nil do -- sauvegarde pas encore chargée
		player:GetAttributeChangedSignal("Tutorial"):Wait()
	end
	if player:GetAttribute("Tutorial") ~= 2 then
		return
	end
	while player:GetAttribute("ExerciseSince") == nil do -- posé par Systems/Exercise : AFK FARM seulement
		player:GetAttributeChangedSignal("ExerciseSince"):Wait()
	end
	task.wait(1.5) -- le temps que l'écran s'ouvre
	coach()
end

return AfkCoach
