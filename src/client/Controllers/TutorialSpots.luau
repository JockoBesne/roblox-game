--!strict
-- Tuto, retour au hub : « c'est ici ! ». L'écran s'assombrit sauf un bouton, entouré d'un halo, avec une bulle : les
-- réglages (changer ses touches), la boutique, l'aide. Rien ne s'ouvre. Un clic, un appui ou A passe au suivant, sinon
-- il vient tout seul. Pas de init/start : appelé par Controllers/Tutorial.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Arenas = require(script.Parent.Arenas)
local Cartoon = require(script.Parent.Cartoon)
local Freeze = require(script.Parent.Freeze)
local Settings = require(script.Parent.Settings)
local Sounds = require(script.Parent.Sounds)
local Sparkles = require(script.Parent.Sparkles)
local Texts = require(ReplicatedStorage.Shared.Texts)
local TutorialView = require(script.Parent.TutorialView)

local TutorialSpots = {}

local T = Texts.Tutorial
local READ = 5.5 -- s pour lire une bulle
local FIND = 3 -- s : les menus reviennent quand le serveur a noté la fin du tuto
local MARGIN = 10 -- px autour du bouton
local EDGE = 200 -- px : le voile dépasse, pour couvrir aussi les côtés de l'encoche des téléphones
local BUBBLE = Vector2.new(0.42, 0.2) -- part de l'écran
local POP = TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out)

local function settingsLine(): string
	local input = UserInputService.PreferredInput
	if input == Enum.PreferredInput.Touch then
		return T.SpotButtons
	end
	local settings = Settings.get()
	local keys = if input == Enum.PreferredInput.Gamepad then settings.Pad else settings.Keys
	return string.format(T.SpotKeys, Settings.label(keys.Menu))
end

type Spot = { gui: string, button: string, title: string, line: string | () -> string, colors: Cartoon.Pair }
local SPOTS: { Spot } = {
	{
		gui = "SettingsMenu",
		button = "Open",
		title = Texts.Settings.Title,
		line = settingsLine,
		colors = Cartoon.BLUE,
	},
	{ gui = "Shop", button = "OpenShop", title = Texts.ShopTitle, line = T.SpotShop, colors = Cartoon.YELLOW },
	{ gui = "HelpMenu", button = "OpenHelp", title = Texts.Help.Open, line = T.SpotHelp, colors = Cartoon.RED },
}

local function find(spot: Spot): GuiObject?
	local screen = Players.LocalPlayer:WaitForChild("PlayerGui"):FindFirstChild(spot.gui)
	local button = screen and screen:FindFirstChild(spot.button, true)
	local shown = screen and screen:IsA("ScreenGui") and screen.Enabled
	return if shown and button and button:IsA("GuiObject") and button.Visible then button else nil
end

local function run(gui: ScreenGui, undo: { () -> () })
	local skipped, passed = false, false
	local shownAt = os.clock()
	-- Souris bloquée, l'appui et le relâchement arrivent tous les deux : un clic ne passe qu'une bulle.
	local function pass()
		passed = passed or os.clock() - shownAt > 0.4
	end
	local catcher = Instance.new("TextButton") -- tout l'écran : aucun menu ne s'ouvre pendant la visite
	catcher.Name = "Next"
	catcher.Text = ""
	catcher.AutoButtonColor = false
	catcher.BackgroundTransparency = 1
	catcher.Size = UDim2.fromScale(1, 1)
	catcher.Modal = true -- libère la souris
	local unseen = Instance.new("Frame") -- manette : A continue, sans cadre autour de l'écran
	unseen.BackgroundTransparency = 1
	catcher.SelectionImageObject = unseen
	catcher.Parent = gui
	catcher.Activated:Connect(pass)
	-- Souris encore bloquée (clic droit) : les boutons ne reçoivent pas ses clics.
	local clicks = UserInputService.InputBegan:Connect(function(input)
		local locked = UserInputService.MouseBehavior ~= Enum.MouseBehavior.Default
		if locked and input.UserInputType == Enum.UserInputType.MouseButton1 then
			pass()
		end
	end)
	table.insert(undo, function()
		clicks:Disconnect()
	end)
	table.insert(
		undo,
		TutorialView.skipButton(gui, function()
			skipped = true
		end)
	)
	local skip = gui:FindFirstChild("Skip")
	if skip and skip:IsA("GuiObject") then
		skip.AnchorPoint = Vector2.new(1, 1)
		skip.Position = UDim2.new(1, -16, 0.95, 0) -- en haut à droite, il y a les réglages
	end

	-- Quatre voiles autour du bouton montré.
	local shades: { Frame } = {}
	for i = 1, 4 do
		local shade = Instance.new("Frame")
		shade.Name = "Shade"
		shade.BorderSizePixel = 0
		shade.BackgroundColor3 = Cartoon.INK
		shade.BackgroundTransparency = 1
		shade.Parent = gui
		shades[i] = shade
		TweenService:Create(shade, TweenInfo.new(0.4), { BackgroundTransparency = 0.35 }):Play()
	end
	local halo = Instance.new("Frame")
	halo.Name = "Halo"
	halo.BackgroundTransparency = 1
	halo.ZIndex = 2
	halo.Parent = gui
	Cartoon.corner(halo, UDim.new(0, 14))
	local ring = Cartoon.outline(halo, 5, Cartoon.YELLOW[1])

	local bubble = Arenas.panel(gui, "Bubble", Cartoon.WINDOW, UDim.new(0.16, 0), 5)
	bubble.AnchorPoint = Vector2.new(0.5, 0.5)
	bubble.Size = UDim2.fromScale(BUBBLE.X, BUBBLE.Y)
	bubble.ZIndex = 3
	bubble.Visible = false
	local scale = Instance.new("UIScale")
	scale.Parent = bubble
	local title, setTitle = TutorialView.headline(bubble, 46)
	title.Position = UDim2.fromScale(0.5, 0.29)
	title.Size = UDim2.fromScale(0.92, 0.38)
	local line = Cartoon.label(bubble, "Line", "", 26, nil, 2)
	line.TextWrapped = true
	line.Position = UDim2.fromScale(0.05, 0.5)
	line.Size = UDim2.fromScale(0.9, 0.4)

	local target: GuiObject? = nil
	local low, high = Vector2.zero, gui.AbsoluteSize -- le trou, qui glisse d'un bouton à l'autre
	local function lay(f: Frame, x: number, y: number, x2: number, y2: number)
		f.Position = UDim2.fromOffset(x, y)
		f.Size = UDim2.fromOffset(math.max(x2 - x, 0), math.max(y2 - y, 0))
	end
	local frames = RunService.RenderStepped:Connect(function(dt)
		local screen = gui.AbsoluteSize
		if target then
			local at = target.AbsolutePosition - gui.AbsolutePosition
			local k = 1 - math.exp(-dt * 10)
			low = low:Lerp(at - Vector2.one * MARGIN, k)
			high = high:Lerp(at + target.AbsoluteSize + Vector2.one * MARGIN, k)
		end
		local right, bottom = screen.X + EDGE, screen.Y + EDGE
		-- Au pixel près : sinon un trait clair passe entre deux voiles.
		local x, y, x2, y2 = math.round(low.X), math.round(low.Y), math.round(high.X), math.round(high.Y)
		lay(shades[1], -EDGE, -EDGE, right, y)
		lay(shades[2], -EDGE, y2, right, bottom)
		lay(shades[3], -EDGE, y, x, y2)
		lay(shades[4], x2, y, right, y2)
		local beat = math.abs(math.sin(os.clock() * 4))
		lay(halo, low.X - 5 * beat, low.Y - 5 * beat, high.X + 5 * beat, high.Y + 5 * beat)
		ring.Transparency = 0.45 * beat
	end)
	table.insert(undo, function()
		frames:Disconnect()
	end)
	TutorialView.pointer(gui, function()
		return target
	end)

	for i, spot in SPOTS do
		local stop = os.clock() + FIND
		local button = find(spot)
		while not button and os.clock() < stop and not skipped do
			task.wait(0.1)
			button = find(spot)
		end
		if skipped then
			return
		elseif not button then
			continue
		end
		target = button
		-- Bouton du menu de gauche : bulle à sa droite. Bouton du haut : bulle dessous, après la flèche.
		local screen, half = gui.AbsoluteSize, BUBBLE / 2
		local at = (button.AbsolutePosition - gui.AbsolutePosition) / screen
		local size = button.AbsoluteSize / screen
		local x, y = at.X + size.X / 2, at.Y + size.Y / 2
		if x < 0.35 then
			x = at.X + size.X + 0.04 + half.X
		else
			y = at.Y + size.Y + 0.2 + half.Y
		end
		bubble.Position =
			UDim2.fromScale(math.clamp(x, half.X + 0.02, 0.98 - half.X), math.clamp(y, half.Y + 0.03, 0.97 - half.Y))
		setTitle(spot.title, spot.colors)
		line.Text = if type(spot.line) == "function" then spot.line() else spot.line
		bubble.Visible = true
		scale.Scale = 0.5
		TweenService:Create(scale, POP, { Scale = 1 }):Play()
		Sounds.play("Pop", 0.9 + 0.15 * i)
		Sparkles.burst(bubble, Vector2.new(0.5, 0.5), spot.colors, 5)
		if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
			GuiService.SelectedObject = catcher
		end
		passed, shownAt = false, os.clock()
		stop = shownAt + READ
		while not passed and not skipped and os.clock() < stop do
			if not find(SPOTS[1]) then
				return -- réglages ouverts avec leur touche : on lui laisse la fenêtre, sans le voile
			end
			task.wait()
		end
		if skipped then
			return
		end
	end
end

function TutorialSpots.show()
	local gui = Instance.new("ScreenGui")
	gui.Name = "TutorialSpots"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.ClipToDeviceSafeArea = false -- le voile va jusqu'au bord
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = 20 -- au-dessus de tous les menus du hub
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	local undo: { () -> () } = { Freeze.hold("TutorialSpots") }
	local ok, problem = pcall(function(): any
		run(gui, undo)
		return nil
	end)
	if not ok then
		warn("[TutorialSpots]", problem)
	end
	-- Une erreur ne doit jamais laisser le joueur figé sous le voile.
	Freeze.freeStick(gui)
	for i = #undo, 1, -1 do
		undo[i]()
	end
	gui:Destroy()
end

return TutorialSpots
