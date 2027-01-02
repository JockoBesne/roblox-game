--!strict
-- Écran du tuto (#352) : ordre en grand, les 5 arènes, appareil dessiné avec la touche demandée, bouton Passer et rideau.
-- Affichage seulement, piloté par Controllers/Tutorial. Pas de init/start.
-- Touche demandée : sur l'appareil du joueur, dessiné au centre (Controllers/TutorialDevice). Au téléphone, en plus, une
-- flèche sur le vrai bouton, les autres assombris (TouchButtons.highlight).
-- Passer : un clic, la touche « interagir » de la manette, ou Retour arrière au clavier (jamais une touche du jeu :
-- Shared/Util/Settings.keys), car la souris est bloquée quand la caméra la suit.

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Arenas = require(script.Parent.Arenas)
local Cartoon = require(script.Parent.Cartoon)
local Config = require(ReplicatedStorage.Shared.Config)
local Settings = require(script.Parent.Settings)
local Sounds = require(script.Parent.Sounds)
local Texts = require(ReplicatedStorage.Shared.Texts)
local TouchButtons = require(script.Parent.TouchButtons)
local TutorialArrows = require(script.Parent.TutorialArrows)
local TutorialDevice = require(script.Parent.TutorialDevice)

export type View = {
	gui: ScreenGui,
	title: (text: string, colors: Cartoon.Pair, line: string?) -> (), -- line : phrase courte sous l'ordre
	-- "Move", "Jump", "Double", "Dash", "Figure", "Cursor" (clic droit, R3), "Turn" (tourner la caméra) ; nil : rien
	prompt: (action: string?) -> (),
	progress: (arena: number) -> (), -- les arènes jusqu'à celle-ci s'allument, elle est mise en avant
	cover: () -> (), -- ferme le rideau (attend la fin)
	uncover: () -> (),
	destroy: () -> (),
}

local KEYS = "rbxasset://textures/ui/Controls/" -- dessins de touches fournis par Roblox
local SKIP = "TutorialSkip"
local POP = TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out)

local TutorialView = {}

-- Doigt qui glisse sur la moitié droite de l'écran (téléphone : tourner la caméra).
local function finger(gui: ScreenGui): (ImageLabel, TutorialDevice.Animate)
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

-- Emblème rond d'une arène : son dessin, ou « ? » dans l'ombre si elle n'est pas encore montrée.
function TutorialView.emblem(parent: Instance, i: number, open: boolean): Frame
	local badge = Instance.new("Frame")
	badge.Name = "Arena" .. i
	badge.AnchorPoint = Vector2.new(0.5, 0.5)
	badge.BorderSizePixel = 0
	badge.BackgroundColor3 = Cartoon.WINDOW[2]
	badge.SizeConstraint = Enum.SizeConstraint.RelativeYY
	badge.Parent = parent
	Cartoon.corner(badge, UDim.new(0.5, 0))
	Cartoon.outline(badge, 4, if open then Color3.new(1, 1, 1) else Cartoon.INK)
	local image = Arenas.image(badge, i)
	if image then
		Cartoon.corner(image, UDim.new(0.5, 0))
		image.ImageColor3 = if open then Color3.new(1, 1, 1) else Color3.fromHex("3a3050")
	end
	local mark = Cartoon.label(badge, "Mark", if open then "" else "?", 60)
	mark.AnchorPoint = Vector2.new(0.5, 0.5)
	mark.Position = UDim2.fromScale(0.5, 0.48)
	mark.Size = UDim2.fromScale(0.7, 0.7)
	mark.ZIndex = 2
	Instance.new("UIScale").Parent = badge
	return badge
end

-- Le chemin des 5 arènes, en haut. Renvoie la fonction qui allume jusqu'à une arène.
local function makeRoad(gui: ScreenGui): (number) -> ()
	local count = #Config.Arena.Order
	local bar = Instance.new("Frame")
	bar.Name = "Progress"
	bar.AnchorPoint = Vector2.new(0.5, 0)
	bar.BackgroundTransparency = 1
	bar.Position = UDim2.fromScale(0.5, 0.015)
	bar.Size = UDim2.fromScale(0.09 * count, 0.09)
	bar.SizeConstraint = Enum.SizeConstraint.RelativeYY
	bar.Parent = gui
	local wide = Instance.new("UIAspectRatioConstraint")
	wide.AspectRatio = count * 1.35
	wide.Parent = bar
	local function line(name: string, color: Color3): Frame
		local f = Instance.new("Frame")
		f.Name = name
		f.AnchorPoint = Vector2.new(0, 0.5)
		f.BorderSizePixel = 0
		f.BackgroundColor3 = color
		f.Position = UDim2.fromScale(0.5 / count, 0.5)
		f.Size = UDim2.fromScale(1 - 1 / count, 0.1)
		f.Parent = bar
		Cartoon.corner(f, UDim.new(0.5, 0))
		return f
	end
	line("Road", Cartoon.INK)
	local walked = line("Walked", Cartoon.YELLOW[1])
	walked.Size = UDim2.fromScale(0, 0.1)
	local badges: { Frame } = {}
	local function badge(i: number, open: boolean, now: boolean)
		if badges[i] then
			badges[i]:Destroy()
		end
		local b = TutorialView.emblem(bar, i, open)
		b.Position = UDim2.fromScale((i - 0.5) / count, 0.5)
		b.Size = UDim2.fromScale(0.86, 0.86)
		if now then
			local stroke = b:FindFirstChildOfClass("UIStroke") :: UIStroke
			stroke.Color = Cartoon.YELLOW[1]
			local scale = b:FindFirstChildOfClass("UIScale") :: UIScale
			scale.Scale = 2.2
			TweenService:Create(scale, POP, { Scale = 1.28 }):Play()
			b.ZIndex = 3
		end
		badges[i] = b
	end
	return function(arena: number)
		for i = 1, count do
			badge(i, i <= arena, i == arena)
		end
		TweenService:Create(walked, POP, { Size = UDim2.fromScale(math.max(arena - 1, 0) / count, 0.1) }):Play()
	end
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

-- Bouton Passer, en haut à droite, avec la touche de l'appareil en cours. Les invites du hub sont coupées pendant le
-- tuto : la touche « interagir » de la manette est libre. Renvoie la fonction qui rend ces touches.
function TutorialView.skipButton(gui: ScreenGui, skip: () -> ()): () -> ()
	local pad = Settings.get().Pad.Interact
	local skipButton: TextButton? = nil
	-- Le bouton est refait quand on change d'appareil : l'icône de sa touche change la place du texte.
	local function draw()
		local old = skipButton
		local input = UserInputService.PreferredInput
		local key = if input == Enum.PreferredInput.Gamepad
			then (Enum.KeyCode :: any)[pad]
			elseif input == Enum.PreferredInput.KeyboardAndMouse then Enum.KeyCode.Backspace
			else nil
		local image = if key then UserInputService:GetImageForKeyCode(key) else ""
		if key == Enum.KeyCode.Backspace then -- pas de dessin renvoyé pour les touches du clavier
			image = KEYS .. "key_single.png"
		end
		local text = Texts.Tutorial.Skip
		if input == Enum.PreferredInput.Gamepad and image == "" then
			text = `{Settings.label(pad)}  {text}`
		end
		local b = Cartoon.button(gui, "Skip", text, Cartoon.GREY, 26)
		skipButton = b
		b.AnchorPoint = Vector2.new(1, 0)
		b.Position = UDim2.new(1, -16, 0.05, 0)
		b.Size = UDim2.fromScale(0.13, 0.085)
		b.ZIndex = 20
		local minimum = Instance.new("UISizeConstraint")
		minimum.MinSize = Vector2.new(110, 40)
		minimum.Parent = b
		b.Activated:Connect(skip)
		if old then -- l'appelant a pu le déplacer
			b.AnchorPoint, b.Position = old.AnchorPoint, old.Position
			old:Destroy()
		end
		if image ~= "" then
			local icon = Instance.new("ImageLabel")
			icon.Name = "Key"
			icon.AnchorPoint = Vector2.new(0.5, 0.5)
			icon.BackgroundTransparency = 1
			icon.Image = image
			icon.ScaleType = Enum.ScaleType.Fit
			if key == Enum.KeyCode.Backspace then
				local sign = Instance.new("ImageLabel")
				sign.BackgroundTransparency = 1
				sign.Image = KEYS .. "backspace.png"
				sign.Size = UDim2.fromScale(1, 1)
				sign.Parent = icon
			end
			Cartoon.withIcon(b, icon, 0.62)
		end
	end
	draw()
	local inputs = UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(draw)
	ContextActionService:BindActionAtPriority(SKIP, function(_, state)
		if state == Enum.UserInputState.Begin then
			skip()
		end
		return Enum.ContextActionResult.Sink
	end, false, Enum.ContextActionPriority.High.Value + 2, (Enum.KeyCode :: any)[pad], Enum.KeyCode.Backspace)
	return function()
		inputs:Disconnect()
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
	title.Position = UDim2.fromScale(0.5, 0.185) -- au-dessus du compteur de combo
	title.Size = UDim2.fromScale(0.6, 0.12)

	local line = Cartoon.label(gui, "Line", "", 34, nil, 3) -- sous la touche, loin de la balle et du combo
	line.AnchorPoint = Vector2.new(0.5, 1)
	line.Position = UDim2.fromScale(0.5, 0.99)
	line.Size = UDim2.fromScale(0.52, 0.1) -- entre le joystick et les boutons d'un téléphone
	line.TextWrapped = true

	local setRoad = makeRoad(gui)

	local unbindSkip = TutorialView.skipButton(gui, skip)

	local card = Instance.new("Frame")
	card.Name = "Prompt"
	card.AnchorPoint = Vector2.new(0.5, 0.5)
	card.BackgroundTransparency = 1
	card.Position = UDim2.fromScale(0.5, 0.765)
	card.Size = UDim2.fromScale(0.42, 0.23) -- entre le joystick et les boutons d'un téléphone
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
	local animate: TutorialDevice.Animate? = nil -- appareil, à chaque image
	local slide: TutorialDevice.Animate? = nil -- doigt sur l'écran
	local hand: GuiObject? = nil
	local function draw()
		card:ClearAllChildren()
		if hand then
			hand:Destroy()
			hand = nil
		end
		target, animate, slide = nil, nil, nil
		local action = current
		local input = UserInputService.PreferredInput
		local touch = input == Enum.PreferredInput.Touch
		local camera = action == "Turn" or action == "Cursor"
		local button = if action == "Double" then "Jump" else action -- la touche du saut, deux fois
		local highlighted = TouchButtons.highlight(if touch and not camera then button else nil)
		pointer.Visible = touch and action ~= nil and not camera
		card.Visible = action ~= nil
		if not action then
			return
		end
		local spot: Vector2? = nil
		if touch and camera then
			hand, slide = finger(gui)
		elseif touch then
			local stick = if action == "Move" then playerGui:FindFirstChild("ThumbstickStart", true) else nil
			target = highlighted or (if stick and stick:IsA("GuiObject") then stick else nil)
			if highlighted then -- le joueur a pu déplacer ses boutons
				local middle = highlighted.AbsolutePosition + highlighted.AbsoluteSize / 2 - gui.AbsolutePosition
				spot = middle / gui.AbsoluteSize
			end
		end
		animate = TutorialDevice.draw(card, input, action, spot)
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
		if slide then
			slide(os.clock())
		end
		if not pointer.Visible then
			return
		end
		local hop = math.abs(math.sin(os.clock() * 5)) * 0.03
		if target then
			local at = target.AbsolutePosition - gui.AbsolutePosition
			pointer.Position = UDim2.new(0, at.X + target.AbsoluteSize.X / 2, -hop, at.Y - 6)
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
		gui = gui,
		title = function(text, colors, detail)
			setTitle(text, colors)
			line.Text = detail or ""
		end,
		prompt = function(action)
			current = action
			draw()
		end,
		progress = setRoad,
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
