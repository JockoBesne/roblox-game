--!strict
-- Hub : panneau d'infos près de l'arrivée (#175), sur la face avant de Workspace.Hub.InfoPanel.Screen (6,2 x 4,2 studs).
-- Deux pages qui alternent : les nouvelles (Texts.InfoPanel), puis le prochain évènement avec son compte à rebours.
-- L'évènement se règle en direct (attributs EventName, EventStart et EventEnd, écrits par Systems/LiveEvent) ; sans lui,
-- les nouvelles restent. Panneau absent de la carte : rien ne s'affiche.
-- Une bulle flotte au-dessus, avec le nombre de nouveautés pas encore vues ; de près, elle devient un bouton (touche
-- « parler », X à la manette, clic ou doigt) qui ouvre la fenêtre « What's new » (Controllers/WhatsNewMenu).

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Cartoon = require(script.Parent.Cartoon)
local HubButtons = require(script.Parent.HubButtons)
local Juice = require(script.Parent.Juice)
local PassArt = require(script.Parent.PassArt)
local Settings = require(script.Parent.Settings)
local Texts = require(ReplicatedStorage.Shared.Texts)
local WhatsNewMenu = require(script.Parent.WhatsNewMenu)
local XPBar = require(script.Parent.XPBar)

local T = Texts.InfoPanel

local InfoPanel = { Place = "Hub" } -- hub seulement (Shared/Bootstrap)

local W, H = 620, 420 -- petit exprès, sans UIScale : Roblox plafonne les lettres à 100 px, agrandissement compris
local SWAP = 8 -- secondes par page
local FAR = 150 -- studs : plus loin, rien n'est dessiné
local NEAR = 12 -- studs : la bulle devient un bouton
local ABOVE = 5.4 -- studs entre le milieu de l'écran et celui de la bulle
local POP = TweenInfo.new(0.28, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
local PROMPT = "WhatsNew"
local WHITE = Color3.new(1, 1, 1)

local function place(gui: GuiObject, x: number, y: number, w: number, h: number)
	gui.Position = UDim2.fromOffset(x, y)
	gui.Size = UDim2.fromOffset(w, h)
end

-- Cadre cartoon avec son texte (enfant « Label »).
local function plate(parent: Instance, name: string, value: string, pair: Cartoon.Pair, y: number, h: number): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.BorderSizePixel = 0
	place(f, 24, y, W - 48, h)
	f.Parent = parent
	Cartoon.paint(f, pair, true)
	Cartoon.corner(f, UDim.new(0, 22))
	Cartoon.outline(f, 5)
	local l = Cartoon.label(f, "Label", value, 84, WHITE, 4)
	l.AnchorPoint = Vector2.new(0.5, 0.5)
	l.Position = UDim2.fromScale(0.5, 0.45) -- un peu haut : la bande du relief est en bas
	l.Size = UDim2.fromScale(0.94, 0.76)
	return f
end

local function text(parent: Instance, name: string, value: string, max: number, color: Color3, y: number, h: number)
	local l = Cartoon.label(parent, name, value, max, color, 4)
	place(l, 34, y, W - 68, h)
	return l
end

local function newPage(parent: Instance, name: string): Frame
	local page = Instance.new("Frame")
	page.Name = name
	page.BackgroundTransparency = 1
	page.AnchorPoint = Vector2.new(0.5, 0.5)
	page.Position = UDim2.fromScale(0.5, 0.5)
	page.Size = UDim2.fromScale(1, 1)
	page.Visible = false
	page.Parent = parent
	Instance.new("UIScale").Parent = page
	return page
end

-- Montre une page avec un petit rebond.
local function reveal(page: Frame)
	page.Visible = true
	local scale = page:FindFirstChildOfClass("UIScale") :: UIScale
	scale.Scale = 0.85
	TweenService:Create(scale, TweenInfo.new(0.35, Enum.EasingStyle.Back), { Scale = 1 }):Play()
end

-- Touches de l'invite : « parler » des Réglages, X à la manette.
local function setKeys(prompt: ProximityPrompt)
	local interact = Settings.inputs("Interact")
	prompt.KeyboardKeyCode = interact[1]
	prompt.GamepadKeyCode = interact[#interact]
end

local function newBubble(): { gui: BillboardGui, near: (boolean) -> (), refresh: () -> () }
	local gui = Instance.new("BillboardGui")
	gui.Name = "InfoBubble"
	gui.ResetOnSpawn = false
	gui.Active = true -- le bouton se clique ; le reste de la bulle laisse passer
	gui.AlwaysOnTop = true -- sinon le mur invisible du hub, entre la caméra et la bulle, arrête les clics
	gui.Size = UDim2.new(7, 56, 3, 24) -- studs, plus quelques pixels : de loin, elle reste visible
	gui.StudsOffsetWorldSpace = Vector3.new(0, ABOVE, 0)
	gui.MaxDistance = FAR
	gui.LightInfluence = 0
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

	local float = PassArt.box(gui, "Float")
	float.Size = UDim2.fromScale(1, 1)
	if not GuiService.ReducedMotionEnabled then
		local slow = TweenInfo.new(1.3, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true)
		TweenService:Create(float, slow, { Position = UDim2.fromScale(0, -0.1) }):Play()
	end

	-- De loin : une étoile sur ses rayons. Cliquable aussi : un joueur collé à toi prend l'invite pour sa carte.
	local far = Instance.new("TextButton")
	far.Name = "Far"
	far.Text = ""
	far.BackgroundTransparency = 1
	far.Selectable = false
	far.AnchorPoint = Vector2.new(0.5, 0.5)
	far.Position = UDim2.fromScale(0.5, 0.5)
	far.Size = UDim2.fromScale(1, 1)
	far.SizeConstraint = Enum.SizeConstraint.RelativeYY
	far.Parent = float
	far.Activated:Connect(function()
		WhatsNewMenu.open()
	end)
	local farScale = Instance.new("UIScale")
	farScale.Parent = far
	PassArt.sprite(far, "Glow", Cartoon.YELLOW, 0.5, 0.5, 1).ImageTransparency = 0.35
	Juice.spin(PassArt.sprite(far, "Rays", Cartoon.YELLOW, 0.5, 0.5, 1), 20)
	local star = HubButtons.icon(far, "Star")
	star.Position = UDim2.fromScale(0.5, 0.5)
	star.Size = UDim2.fromScale(0.72, 0.72)
	local farBadge = PassArt.badge(star)
	PassArt.place(star:FindFirstChild("Badge") :: Frame, 0.86, 0.14, 0.42, 0.42)

	-- De près : le bouton, avec sa touche (une étoile au doigt).
	local button = Cartoon.button(float, "Open", Texts.WhatsNew.Title, Cartoon.GREEN, 60)
	button.AnchorPoint = Vector2.new(0.5, 0.5)
	button.Selectable = false -- manette : sa touche suffit
	button.Visible = false
	PassArt.place(button, 0.5, 0.5, 1, 0.5)
	Juice.shine(button, true)
	PassArt.place(button:FindFirstChild("Label") :: TextLabel, 0.6, 0.44, 0.68, 0.6)
	local key = PassArt.box(button, "Key", Cartoon.WHITE, true)
	key.AnchorPoint = Vector2.new(0.5, 0.5)
	key.SizeConstraint = Enum.SizeConstraint.RelativeYY
	PassArt.place(key, 0.13, 0.46, 0.64, 0.64)
	Cartoon.corner(key, UDim.new(0.25, 0))
	Cartoon.outline(key, 2)
	local letter = Cartoon.label(key, "Letter", "", 60, Cartoon.INK, 0)
	PassArt.place(letter, 0.1, 0.06, 0.8, 0.72)
	local touch = HubButtons.icon(button, "Star")
	touch.Position = UDim2.fromScale(0.13, 0.44)
	touch.Size = UDim2.fromScale(0.95, 0.95)
	button.Activated:Connect(function()
		WhatsNewMenu.open()
	end)

	local function refresh()
		farBadge(WhatsNewMenu.unread())
		local input = UserInputService.PreferredInput
		key.Visible = input ~= Enum.PreferredInput.Touch
		touch.Visible = not key.Visible
		local settings = Settings.get()
		letter.Text = Settings.label(
			if input == Enum.PreferredInput.Gamepad then settings.Pad.Interact else settings.Keys.Interact
		)
	end
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(refresh)
	refresh()

	local function near(yes: boolean)
		refresh()
		TweenService:Create(farScale, POP, { Scale = if yes then 0 else 1 }):Play()
		button.Visible = yes
		if yes then
			Juice.cascade({ button })
		end
	end
	return { gui = gui, near = near, refresh = refresh }
end

function InfoPanel.start()
	local gui = Instance.new("SurfaceGui")
	gui.Name = "InfoPanel"
	gui.ResetOnSpawn = false
	gui.Active = false -- jamais de clic : le clic gauche peut être la touche d'une figure
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	gui.CanvasSize = Vector2.new(W, H)
	gui.ClipsDescendants = true
	gui.LightInfluence = 0
	gui.MaxDistance = FAR
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

	local back = Instance.new("Frame")
	back.Name = "Back"
	back.BorderSizePixel = 0
	back.Size = UDim2.fromScale(1, 1)
	back.Parent = gui
	Cartoon.paint(back, { Color3.fromHex("5a45c8"), Color3.fromHex("1f1645") })
	local rays = XPBar.picture(back, XPBar.RAYS, Vector2.new(W, H) / 2, 900, 1, { WHITE, WHITE })
	rays.ImageTransparency = 0.88

	local news = newPage(back, "News")
	news.ZIndex = 2
	plate(news, "Title", T.Out, Cartoon.YELLOW, 20, 104)
	text(news, "Line", T.OutLine, 52, WHITE, 132, 58)
	local card = Instance.new("Frame")
	card.Name = "Card"
	card.BorderSizePixel = 0
	place(card, 24, 200, W - 48, 200)
	card.Parent = news
	Cartoon.paint(card, Cartoon.ROW)
	Cartoon.corner(card, UDim.new(0, 22))
	Cartoon.outline(card, 5)
	text(news, "New", T.New, 60, Cartoon.YELLOW[1], 206, 118)
	text(news, "NewLine", T.NewLine, 48, WHITE, 326, 66)

	local event = newPage(back, "Event")
	event.ZIndex = 2
	local banner = plate(event, "Title", T.Next, Cartoon.VIOLET, 22, 92)
	local name = text(event, "EventName", "", 96, Cartoon.YELLOW[1], 126, 150)
	local timer = plate(event, "Timer", "", Cartoon.BLUE, 290, 106)

	local bubble = newBubble()
	bubble.gui.Parent = gui.Parent
	local invited: ProximityPrompt? = nil
	Settings.changed.connect(function()
		if invited then
			setKeys(invited)
		end
		bubble.refresh()
	end)

	local function invite(screen: BasePart)
		local prompt = Instance.new("ProximityPrompt")
		prompt.Name = PROMPT
		prompt.Style = Enum.ProximityPromptStyle.Custom -- la bulle, au lieu du carré gris de Roblox
		prompt.MaxActivationDistance = NEAR
		prompt.RequiresLineOfSight = false
		setKeys(prompt)
		prompt.PromptShown:Connect(function()
			bubble.near(true)
		end)
		prompt.PromptHidden:Connect(function()
			bubble.near(false)
		end)
		prompt.Triggered:Connect(function()
			WhatsNewMenu.open()
		end)
		prompt.Parent = screen
		invited = prompt
	end

	local shown: Frame? = nil
	local since = 0
	while true do
		-- Retrouvé à chaque fois : le panneau peut arriver tard, sortir puis revenir (streaming) ou manquer.
		local hub = Workspace:FindFirstChild("Hub")
		local holder = hub and hub:FindFirstChild("InfoPanel")
		local screen = holder and holder:FindFirstChild("Screen")
		gui.Adornee = if screen and screen:IsA("BasePart") then screen else nil
		bubble.gui.Adornee = gui.Adornee
		bubble.refresh()
		if screen and screen:IsA("BasePart") and not screen:FindFirstChild(PROMPT) then
			bubble.near(false) -- l'ancienne invite a pu partir sans prévenir
			invite(screen)
		end

		-- Relu à chaque seconde : une heure peut changer sans que le nom change.
		local state, left, value = WhatsNewMenu.event()
		if state ~= "None" then
			if name.Text ~= value then
				name.FontFace = Cartoon.fontFor(value) -- jamais traduit : son écriture peut différer de celle du jeu
				name.Text = value
			end
			-- En direct : le bandeau du haut l'annonce, en rouge, et le nom prend la place du compte à rebours.
			local live = state == "Live"
			Cartoon.setText(banner, if live then T.Live else T.Next)
			Cartoon.paint(banner, if live then Cartoon.RED else Cartoon.VIOLET, true)
			name.Size = UDim2.fromOffset(W - 68, if live then 260 else 150)
			timer.Visible = not live
			if not live then
				Cartoon.setText(timer, WhatsNewMenu.countdown(left))
			end
		end

		local wanted = shown or news
		if state == "None" then
			wanted = news
		elseif os.clock() - since >= SWAP then
			wanted = if shown == news then event else news
		end
		if wanted ~= shown then
			if shown then
				shown.Visible = false
			end
			reveal(wanted)
			shown, since = wanted, os.clock()
		end
		task.wait(1)
	end
end

return InfoPanel
