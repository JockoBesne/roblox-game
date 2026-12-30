--!strict
-- Écran du tuto (#352) : ordre en grand, avancée, touche demandée, bouton Passer et rideau. Affichage seulement, piloté
-- par Controllers/Tutorial. Pas de init/start.
-- Touche demandée : au centre au clavier et à la manette (celle des Réglages du joueur), ou flèche posée sur le vrai
-- bouton au téléphone, les autres assombris (TouchButtons.highlight).

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Cartoon = require(script.Parent.Cartoon)
local Settings = require(script.Parent.Settings)
local Sounds = require(script.Parent.Sounds)
local Texts = require(ReplicatedStorage.Shared.Texts)
local TouchButtons = require(script.Parent.TouchButtons)
local TutorialArrows = require(script.Parent.TutorialArrows)

export type View = {
	title: (text: string, colors: Cartoon.Pair) -> (),
	prompt: (action: string?) -> (), -- "Move", "Jump", "Dash", "Figure" ; nil : rien
	progress: (done: number) -> (),
	cover: () -> (), -- ferme le rideau (attend la fin)
	uncover: () -> (),
	destroy: () -> (),
}

local COUNT = 4 -- gestes
local SKIP = "TutorialSkip"
local POP = TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out)

local TutorialView = {}

-- Grosse touche de clavier ou bouton de manette.
local function keycap(parent: Instance, text: string, x: number, y: number)
	local cap = Instance.new("Frame")
	cap.Name = "Key"
	cap.AnchorPoint = Vector2.new(0.5, 0.5)
	cap.Position = UDim2.fromScale(x, y)
	cap.Size = UDim2.fromScale(0, 0.46)
	cap.AutomaticSize = Enum.AutomaticSize.X
	cap.BorderSizePixel = 0
	cap.Parent = parent
	Cartoon.paint(cap, Cartoon.WHITE, true)
	Cartoon.corner(cap, UDim.new(0.2, 0))
	Cartoon.outline(cap, 4)
	local label = Cartoon.label(cap, "Text", text, 40, Cartoon.INK, 0)
	label.TextScaled = false
	label.TextSize = math.clamp(workspace.CurrentCamera.ViewportSize.Y * 0.045, 18, 40)
	label.Size = UDim2.fromScale(0, 0.84)
	label.AutomaticSize = Enum.AutomaticSize.X
	local space = Instance.new("UIPadding")
	space.PaddingLeft, space.PaddingRight = UDim.new(0, 18), UDim.new(0, 18)
	space.Parent = label
end

local function makeDots(gui: ScreenGui): { Frame }
	local bar = Instance.new("Frame")
	bar.Name = "Progress"
	bar.AnchorPoint = Vector2.new(0.5, 0)
	bar.BackgroundTransparency = 1
	bar.Position = UDim2.fromScale(0.5, 0.01)
	bar.Size = UDim2.fromScale(0.4, 0.065)
	bar.Parent = gui
	local row = Instance.new("UIListLayout")
	row.FillDirection = Enum.FillDirection.Horizontal
	row.HorizontalAlignment = Enum.HorizontalAlignment.Center
	row.SortOrder = Enum.SortOrder.LayoutOrder
	row.Padding = UDim.new(0, 10)
	row.Parent = bar
	local dots = {}
	for i = 1, COUNT do
		local dot = Instance.new("Frame")
		dot.Name = "Dot" .. i
		dot.LayoutOrder = i
		dot.BorderSizePixel = 0
		dot.Size = UDim2.fromScale(1, 1)
		dot.SizeConstraint = Enum.SizeConstraint.RelativeYY
		dot.Parent = bar
		Cartoon.corner(dot, UDim.new(0.5, 0))
		Cartoon.outline(dot, 3)
		local mark = Cartoon.label(dot, "Mark", "", 40)
		mark.AnchorPoint = Vector2.new(0.5, 0.5)
		mark.Position = UDim2.fromScale(0.5, 0.46)
		mark.Size = UDim2.fromScale(0.7, 0.7)
		dots[i] = dot
	end
	return dots
end

-- Titre en grand, qui saute à chaque nouveau texte.
function TutorialView.headline(parent: Instance, maxSize: number): (TextLabel, (string, Cartoon.Pair) -> ())
	local title = Cartoon.label(parent, "Title", "", maxSize, nil, 5)
	title.AnchorPoint = Vector2.new(0.5, 0.5)
	local paint = Instance.new("UIGradient")
	paint.Rotation = 90
	paint.Parent = title
	local titleScale = Instance.new("UIScale")
	titleScale.Parent = title
	return title,
		function(text: string, colors: Cartoon.Pair)
			title.Text = text
			paint.Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)),
				ColorSequenceKeypoint.new(0.45, colors[1]),
				ColorSequenceKeypoint.new(1, colors[2]),
			})
			titleScale.Scale = 1.7
			title.Rotation = -4
			TweenService:Create(titleScale, POP, { Scale = 1 }):Play()
			TweenService:Create(title, POP, { Rotation = 0 }):Play()
		end
end

-- Bouton Passer, en haut à droite. À la manette : la touche « interagir » (les invites du hub sont coupées pendant le
-- tuto). Renvoie la fonction qui rend cette touche.
function TutorialView.skipButton(gui: ScreenGui, skip: () -> ()): () -> ()
	local pad = Settings.get().Pad.Interact
	local onGamepad = UserInputService.PreferredInput == Enum.PreferredInput.Gamepad
	local skipText = if onGamepad then `{Settings.label(pad)}  {Texts.Tutorial.Skip}` else Texts.Tutorial.Skip
	local skipButton = Cartoon.button(gui, "Skip", skipText, Cartoon.GREY, 26)
	skipButton.AnchorPoint = Vector2.new(1, 0)
	skipButton.Position = UDim2.new(1, -16, 0.05, 0)
	skipButton.Size = UDim2.fromScale(0.13, 0.085)
	skipButton.ZIndex = 20
	local minimum = Instance.new("UISizeConstraint")
	minimum.MinSize = Vector2.new(110, 40)
	minimum.Parent = skipButton
	skipButton.Activated:Connect(skip)
	ContextActionService:BindActionAtPriority(SKIP, function(_, state)
		if state == Enum.UserInputState.Begin then
			skip()
		end
		return Enum.ContextActionResult.Sink
	end, false, Enum.ContextActionPriority.High.Value + 2, (Enum.KeyCode :: any)[pad])
	return function()
		ContextActionService:UnbindAction(SKIP)
	end
end

-- Flèche qui rebondit au-dessus de ce que `find` renvoie (rien : cachée), jusqu'à la destruction de `gui`.
function TutorialView.pointer(gui: ScreenGui, find: () -> GuiObject?)
	local pointer = Instance.new("Frame")
	pointer.Name = "Pointer"
	pointer.BackgroundTransparency = 1
	pointer.Size = UDim2.fromScale(0.13, 0.13)
	pointer.SizeConstraint = Enum.SizeConstraint.RelativeYY
	pointer.ZIndex = 30
	pointer.Visible = false
	pointer.Parent = gui
	TutorialArrows.draw(pointer, true)
	local frames = RunService.RenderStepped:Connect(function()
		local target = find()
		pointer.Visible = target ~= nil
		if not target then
			return
		end
		local hop = math.abs(math.sin(os.clock() * 5)) * 0.04
		local at = target.AbsolutePosition - gui.AbsolutePosition
		-- Bouton collé au haut de l'écran (HUB) : la flèche passe dessous et pointe vers le haut.
		local below = at.Y < pointer.AbsoluteSize.Y
		pointer.Rotation = if below then 180 else 0
		pointer.AnchorPoint = Vector2.new(0.5, if below then 0 else 1)
		local y = if below then at.Y + target.AbsoluteSize.Y + 6 else at.Y - 6
		pointer.Position = UDim2.new(0, at.X + target.AbsoluteSize.X / 2, if below then hop else -hop, y)
	end)
	gui.Destroying:Once(function()
		frames:Disconnect()
	end)
end

-- `skip` : le joueur appuie sur Passer.
function TutorialView.new(skip: () -> ()): View
	local gui = Instance.new("ScreenGui")
	gui.Name = "Tutorial"
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = 11 -- sous le menu Réglages
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	gui.Parent = playerGui

	local title, setTitle = TutorialView.headline(gui, 96)
	title.Position = UDim2.fromScale(0.5, 0.15) -- au-dessus du compteur de combo
	title.Size = UDim2.fromScale(0.6, 0.13)

	local dots = makeDots(gui)

	local unbindSkip = TutorialView.skipButton(gui, skip)

	local card = Instance.new("Frame")
	card.Name = "Prompt"
	card.AnchorPoint = Vector2.new(0.5, 0.5)
	card.BackgroundTransparency = 1
	card.Position = UDim2.fromScale(0.5, 0.82)
	card.Size = UDim2.fromScale(0.5, 0.2)
	card.Visible = false
	card.Parent = gui
	local pointer = Instance.new("Frame")
	pointer.Name = "Pointer"
	pointer.AnchorPoint = Vector2.new(0.5, 1)
	pointer.BackgroundTransparency = 1
	pointer.Size = UDim2.fromScale(0.1, 0.1)
	pointer.SizeConstraint = Enum.SizeConstraint.RelativeYY
	pointer.ZIndex = 5
	pointer.Visible = false
	pointer.Parent = gui
	TutorialArrows.draw(pointer, true)

	local current: string? = nil
	local target: GuiObject? = nil -- bouton tactile montré
	local function draw()
		card:ClearAllChildren()
		target = nil
		local action = current
		local touch = UserInputService.PreferredInput == Enum.PreferredInput.Touch
		local highlighted = TouchButtons.highlight(if touch then action else nil)
		pointer.Visible = action ~= nil
		card.Visible = action ~= nil and not touch
		if touch then
			local stick = if action == "Move" then playerGui:FindFirstChild("ThumbstickStart", true) else nil
			target = highlighted or (if stick and stick:IsA("GuiObject") then stick else nil)
			return
		elseif not action then
			return
		end
		local settings = Settings.get()
		local gamepad = UserInputService.PreferredInput == Enum.PreferredInput.Gamepad
		if action ~= "Move" then
			keycap(card, Settings.label((if gamepad then settings.Pad else settings.Keys)[action]), 0.5, 0.7)
		elseif gamepad then
			keycap(card, Texts.Controls.Stick, 0.5, 0.7)
		else -- en croix, comme sur le clavier
			keycap(card, Settings.label(settings.Keys.Forward), 0.5, 0.2)
			keycap(card, Settings.label(settings.Keys.Left), 0.38, 0.72)
			keycap(card, Settings.label(settings.Keys.Back), 0.5, 0.72)
			keycap(card, Settings.label(settings.Keys.Right), 0.62, 0.72)
		end
		local scale = Instance.new("UIScale")
		scale.Scale = 0.6
		scale.Parent = card
		TweenService:Create(scale, POP, { Scale = 1 }):Play()
	end
	local inputs = UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(draw)
	local frames = RunService.RenderStepped:Connect(function()
		if not pointer.Visible then
			return
		end
		local hop = math.abs(math.sin(os.clock() * 5)) * 0.03
		if target then
			local at = target.AbsolutePosition - gui.AbsolutePosition
			pointer.Position = UDim2.new(0, at.X + target.AbsoluteSize.X / 2, -hop, at.Y - 6)
		elseif card.Visible then
			pointer.Position = UDim2.fromScale(0.5, (if current == "Move" then 0.73 else 0.8) - hop)
		else -- téléphone, bouger : au-dessus du pouce gauche
			pointer.Position = UDim2.fromScale(0.16, 0.66 - hop)
		end
	end)

	-- Rideau rond qui se ferme et se rouvre, comme dans un dessin animé.
	local curtain = Instance.new("Frame")
	curtain.Name = "Curtain"
	curtain.AnchorPoint = Vector2.new(0.5, 0.5)
	curtain.Position = UDim2.fromScale(0.5, 0.5)
	curtain.Size = UDim2.new()
	curtain.SizeConstraint = Enum.SizeConstraint.RelativeXX
	curtain.BorderSizePixel = 0
	curtain.Visible = false
	curtain.ZIndex = 50
	curtain.Parent = gui
	Cartoon.paint(curtain, Cartoon.VIOLET)
	Cartoon.corner(curtain, UDim.new(0.5, 0))
	Cartoon.outline(curtain, 14)
	local function sweep(size: number, direction: Enum.EasingDirection)
		curtain.Visible = true
		local info = TweenInfo.new(0.4, Enum.EasingStyle.Quad, direction)
		local tween = TweenService:Create(curtain, info, { Size = UDim2.fromScale(size, size) })
		tween:Play()
		tween.Completed:Wait()
		curtain.Visible = size > 0
	end

	return {
		title = setTitle,
		prompt = function(action)
			current = action
			draw()
		end,
		progress = function(done)
			for i, dot in dots do
				local pair = if i <= done then Cartoon.GREEN elseif i == done + 1 then Cartoon.YELLOW else Cartoon.GREY
				Cartoon.paint(dot, pair)
				local mark = dot:FindFirstChild("Mark") :: TextLabel
				mark.Text = if i <= done then "✓" else tostring(i)
			end
		end,
		cover = function()
			Sounds.play("HoleWhoosh", 1.4)
			sweep(1.5, Enum.EasingDirection.In)
		end,
		uncover = function()
			sweep(0, Enum.EasingDirection.Out)
		end,
		destroy = function()
			inputs:Disconnect()
			frames:Disconnect()
			unbindSkip()
			TouchButtons.highlight(nil)
			gui:Destroy()
		end,
	}
end

return TutorialView
