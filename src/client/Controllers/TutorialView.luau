--!strict
-- Écran du tuto (#352) : ordre en grand, avancée, touche demandée, bouton Passer et rideau. Affichage seulement, piloté
-- par Controllers/Tutorial. Pas de init/start.
-- Touche demandée : au centre au clavier et à la manette (celle des Réglages du joueur), animée comme le geste à faire,
-- ou flèche posée sur le vrai bouton au téléphone, les autres assombris (TouchButtons.highlight).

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
	title: (text: string, colors: Cartoon.Pair, line: string?) -> (), -- line : phrase courte sous l'ordre
	-- "Move", "Jump", "Double", "Dash", "Figure", "Cursor" (clic droit, R3), "Turn" (tourner la caméra) ; nil : rien
	prompt: (action: string?) -> (),
	progress: (done: number) -> (),
	cover: () -> (), -- ferme le rideau (attend la fin)
	uncover: () -> (),
	destroy: () -> (),
}

type Animate = (clock: number) -> ()

local PRESS = 1.2 -- s entre deux appuis montrés
local SKIP = "TutorialSkip"
local POP = TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out)

local TutorialView = {}

-- Enfoncement (0 à 1) d'une touche montrée, `late` s après le début de chaque cycle.
local function press(clock: number, late: number): number
	local t = (clock - late) % PRESS
	return if t < 0.3 then math.sin(t / 0.3 * math.pi) else 0
end

-- Dessin officiel d'un bouton de manette (Xbox, PlayStation…). nil : aucun pour cette manette.
local function padIcon(parent: Instance, name: string): ImageLabel?
	local image = UserInputService:GetImageForKeyCode((Enum.KeyCode :: any)[name])
	if image == "" then
		return nil
	end
	local icon = Instance.new("ImageLabel")
	icon.Name = "Key"
	icon.BackgroundTransparency = 1
	icon.Image = image
	icon.AnchorPoint = Vector2.new(0.5, 0.5)
	icon.Position = UDim2.fromScale(0.5, 0.6)
	icon.Size = UDim2.fromScale(0.66, 0.66)
	icon.SizeConstraint = Enum.SizeConstraint.RelativeYY
	icon.Parent = parent
	return icon
end

-- Souris : `right`, son bouton droit s'allume et s'enfonce ; sinon elle glisse de gauche à droite.
local function mouse(parent: Instance, right: boolean): Animate
	local body = Instance.new("Frame")
	body.Name = "Mouse"
	body.AnchorPoint = Vector2.new(0.5, 0.5)
	body.BorderSizePixel = 0
	body.Position = UDim2.fromScale(0.5, 0.6)
	body.Size = UDim2.fromScale(0.52, 0.78)
	body.SizeConstraint = Enum.SizeConstraint.RelativeYY
	body.Parent = parent
	Cartoon.paint(body, Cartoon.WHITE, true)
	Cartoon.corner(body, UDim.new(0.48, 0))
	Cartoon.outline(body, 4)
	local function piece(x: number, w: number, h: number, color: Color3): Frame
		local f = Instance.new("Frame")
		f.AnchorPoint = Vector2.new(0.5, 0.5)
		f.BackgroundColor3 = color
		f.BorderSizePixel = 0
		f.Position = UDim2.fromScale(x, 0.26)
		f.Size = UDim2.fromScale(w, h)
		f.Parent = body
		Cartoon.corner(f, UDim.new(0.45, 0))
		return f
	end
	piece(0.28, 0.32, 0.34, Cartoon.WHITE[2])
	local button = piece(0.72, 0.32, 0.34, Cartoon.WHITE[2])
	piece(0.5, 0.08, 0.2, Cartoon.INK)
	local scale = Instance.new("UIScale")
	scale.Parent = button
	return function(clock)
		if right then
			local down = press(clock, 0)
			button.BackgroundColor3 = Cartoon.YELLOW[1]:Lerp(Cartoon.YELLOW[2], down)
			scale.Scale = 1.12 - 0.3 * down
			body.Rotation = 3 * down
		else
			body.Position = UDim2.fromScale(0.5 + 0.13 * math.sin(clock * 3), 0.6)
			body.Rotation = 7 * math.cos(clock * 3)
		end
	end
end

-- Doigt qui glisse sur la moitié droite de l'écran (téléphone : tourner la caméra).
local function finger(gui: ScreenGui): (ImageLabel, Animate)
	local hand = Instance.new("ImageLabel")
	hand.Name = "Finger"
	hand.BackgroundTransparency = 1
	hand.Image = "rbxasset://textures/ui/Controls/TouchTapIcon.png"
	hand.ScaleType = Enum.ScaleType.Fit
	hand.AnchorPoint = Vector2.new(0.5, 0.5)
	hand.Size = UDim2.fromScale(0.2, 0.2)
	hand.SizeConstraint = Enum.SizeConstraint.RelativeYY
	hand.ZIndex = 5
	hand.Parent = gui
	return hand,
		function(clock)
			hand.Position = UDim2.fromScale(0.64 + 0.09 * math.sin(clock * 2.6), 0.5)
			hand.Rotation = 8 * math.cos(clock * 2.6)
		end
end

-- Grosse touche de clavier, ou bouton de manette sans dessin. Renvoie sa taille, pour l'enfoncer.
local function keycap(parent: Instance, text: string, x: number, y: number): UIScale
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
	local scale = Instance.new("UIScale")
	scale.Parent = cap
	return scale
end

local function makeDots(gui: ScreenGui, count: number): { Frame }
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
	for i = 1, count do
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

-- `count` : nombre d'étapes ; `skip` : le joueur appuie sur Passer.
function TutorialView.new(count: number, skip: () -> ()): View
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

	local line = Cartoon.label(gui, "Line", "", 34, nil, 3) -- sous la touche, loin de la balle et du combo
	line.AnchorPoint = Vector2.new(0.5, 1)
	line.Position = UDim2.fromScale(0.5, 0.99)
	line.Size = UDim2.fromScale(0.52, 0.1) -- entre le joystick et les boutons d'un téléphone
	line.TextWrapped = true

	local dots = makeDots(gui, count)

	local unbindSkip = TutorialView.skipButton(gui, skip)

	local card = Instance.new("Frame")
	card.Name = "Prompt"
	card.AnchorPoint = Vector2.new(0.5, 0.5)
	card.BackgroundTransparency = 1
	card.Position = UDim2.fromScale(0.5, 0.8)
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
	local animate: Animate? = nil -- geste montré, à chaque image
	local hand: GuiObject? = nil
	local function draw()
		card:ClearAllChildren()
		if hand then
			hand:Destroy()
			hand = nil
		end
		target, animate = nil, nil
		local action = current
		local touch = UserInputService.PreferredInput == Enum.PreferredInput.Touch
		local camera = action == "Turn" or action == "Cursor"
		local double = action == "Double"
		local button = if double then "Jump" else action -- le double saut est la touche du saut, deux fois
		local highlighted = TouchButtons.highlight(if touch and not camera then button else nil)
		pointer.Visible = action ~= nil and not camera
		card.Visible = action ~= nil and not touch
		if touch then
			if camera then
				hand, animate = finger(gui)
				return
			end
			local stick = if action == "Move" then playerGui:FindFirstChild("ThumbstickStart", true) else nil
			target = highlighted or (if stick and stick:IsA("GuiObject") then stick else nil)
			return
		elseif not action then
			return
		end
		local settings = Settings.get()
		local gamepad = UserInputService.PreferredInput == Enum.PreferredInput.Gamepad
		-- Une touche qui s'enfonce, deux fois de suite pour le double saut.
		local function tap(scale: UIScale)
			animate = function(clock)
				scale.Scale = 1 - 0.18 * math.max(press(clock, 0), if double then press(clock, 0.35) else 0)
			end
		end
		if gamepad then
			local name = if action == "Move"
				then "Thumbstick1"
				elseif action == "Turn" then "Thumbstick2"
				elseif action == "Cursor" then "ButtonR3"
				else settings.Pad[button :: string]
			local key = padIcon(card, name)
			if key and (action == "Move" or action == "Turn") then
				animate = function(clock)
					key.Position = UDim2.fromScale(0.5 + 0.05 * math.sin(clock * 3), 0.6)
				end
			elseif key then
				local scale = Instance.new("UIScale")
				scale.Parent = key
				tap(scale)
			else
				local text = if action == "Move"
					then Texts.Controls.Stick
					elseif camera then "R3"
					else Settings.label(name)
				tap(keycap(card, text, 0.5, 0.7))
			end
		elseif camera then
			animate = mouse(card, action == "Cursor")
		elseif action == "Move" then -- en croix, comme sur le clavier ; elles s'enfoncent l'une après l'autre
			local keys = {
				keycap(card, Settings.label(settings.Keys.Forward), 0.5, 0.2),
				keycap(card, Settings.label(settings.Keys.Left), 0.38, 0.72),
				keycap(card, Settings.label(settings.Keys.Back), 0.5, 0.72),
				keycap(card, Settings.label(settings.Keys.Right), 0.62, 0.72),
			}
			animate = function(clock)
				for i, scale in keys do
					scale.Scale = 1 - 0.18 * press(clock, i * PRESS / #keys)
				end
			end
		else
			local text = Settings.label(settings.Keys[button :: string])
			tap(keycap(card, if double then text .. " ×2" else text, 0.5, 0.7))
		end
		local scale = Instance.new("UIScale")
		scale.Scale = 0.6
		scale.Parent = card
		TweenService:Create(scale, POP, { Scale = 1 }):Play()
	end
	local inputs = UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(draw)
	local frames = RunService.RenderStepped:Connect(function()
		if animate then
			animate(os.clock())
		end
		if not pointer.Visible then
			return
		end
		local hop = math.abs(math.sin(os.clock() * 5)) * 0.03
		if target then
			local at = target.AbsolutePosition - gui.AbsolutePosition
			pointer.Position = UDim2.new(0, at.X + target.AbsoluteSize.X / 2, -hop, at.Y - 6)
		elseif card.Visible then
			pointer.Position = UDim2.fromScale(0.5, (if current == "Move" then 0.71 else 0.76) - hop)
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
		title = function(text, colors, detail)
			setTitle(text, colors)
			line.Text = detail or ""
		end,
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
