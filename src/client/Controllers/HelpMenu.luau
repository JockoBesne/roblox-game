--!strict
-- Hub : tuiles AIDE et TON AVIS du menu de gauche (Controllers/HubButtons), et la fenêtre « Comment jouer ? ».
-- Quatre onglets : règles, touches (celles que le joueur a choisies, ou les boutons à l'écran sur téléphone), bonus
-- (toutes les cartes de Shared/BonusData) et combos. Textes : Shared/Texts.Help.
-- TON AVIS ouvre la fenêtre d'avis de Roblox (note et commentaire) : les réponses se lisent dans le Creator Hub,
-- Audience › Feedback. Elle ne marche ni dans Studio, ni pour le propriétaire du jeu, et une fois par jour au plus.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SocialService = game:GetService("SocialService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local BonusData = require(ReplicatedStorage.Shared.BonusData)
local CardFace = require(script.Parent.CardFace)
local Cartoon = require(script.Parent.Cartoon)
local ControlsHint = require(script.Parent.ControlsHint)
local Freeze = require(script.Parent.Freeze)
local HubButtons = require(script.Parent.HubButtons)
local Texts = require(ReplicatedStorage.Shared.Texts)
local Tutorial = require(script.Parent.Tutorial)

local T = Texts.Help
local PINK: Cartoon.Pair = { Color3.fromHex("ff9bcb"), Color3.fromHex("e0458c") }
local TABS = {
	{ id = "Rules", icon = "Ball" },
	{ id = "Keys", icon = "Keys" },
	{ id = "Bonuses", icon = "Cards" },
	{ id = "Combos", icon = "Flame" },
}

local HelpMenu = { Place = "Hub" } -- hub seulement (Shared/Bootstrap)

local function place(gui: GuiObject, x: number, y: number, w: number, h: number)
	gui.Position = UDim2.fromScale(x, y)
	gui.Size = UDim2.fromScale(w, h)
end

local asking = false
local function askFeedback()
	if asking then
		return -- la fenêtre de Roblox est déjà ouverte
	end
	asking = true
	local ok, problem = pcall(function()
		(SocialService :: any):PromptFeedbackSubmissionAsync()
	end)
	asking = false
	if not ok then
		warn("[HelpMenu] fenêtre d'avis indisponible :", problem)
	end
end

function HelpMenu.start()
	while workspace.CurrentCamera.ViewportSize.Y <= 1 do -- les premières images, la taille vaut 1 × 1
		task.wait()
	end
	-- ponytail: mise en page choisie une fois (téléphone en paysage ou non), comme la boutique.
	local compact = workspace.CurrentCamera.ViewportSize.Y < 500
	local rowHeight = if compact then 52 else 60 -- px : les cinq règles tiennent sans défiler

	local gui = Instance.new("ScreenGui")
	gui.Name = "HelpMenu"
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = 12 -- comme les autres menus du hub
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

	local openButton = HubButtons.new(gui, "Help", T.Open, Cartoon.RED, compact)
	local feedbackButton = HubButtons.new(gui, "Feedback", T.Feedback, PINK, compact)

	local backdrop = Instance.new("TextButton")
	backdrop.Name = "Backdrop"
	backdrop.Text = ""
	backdrop.AutoButtonColor = false
	backdrop.Selectable = false
	backdrop.BackgroundColor3 = Color3.fromHex("0b0820")
	backdrop.BackgroundTransparency = 0.45
	backdrop.Size = UDim2.new(1, 0, 1, 60)
	backdrop.Position = UDim2.fromOffset(0, -60) -- remonte sous la barre de Roblox
	backdrop.Visible = false
	backdrop.Parent = gui

	local radius = if compact then 14 else 24
	local window = Instance.new("Frame")
	window.Name = "Window"
	window.Active = true
	window.AnchorPoint = Vector2.new(0.5, 0.5)
	window.Position = UDim2.fromScale(0.5, 0.5)
	window.Size = if compact then UDim2.fromScale(0.94, 0.92) else UDim2.fromScale(0.9, 0.86)
	window.BorderSizePixel = 0
	window.Visible = false
	window.Parent = gui
	Cartoon.paint(window, Cartoon.WINDOW)
	Cartoon.corner(window, UDim.new(0, radius))
	Cartoon.outline(window, if compact then 3 else 5)
	if not compact then
		local ratio = Instance.new("UIAspectRatioConstraint")
		ratio.AspectRatio = 1.45
		ratio.Parent = window
		local limit = Instance.new("UISizeConstraint")
		limit.MaxSize = Vector2.new(1040, 716)
		limit.Parent = window
	end
	local windowScale = Instance.new("UIScale")
	windowScale.Parent = window

	local headerH = if compact then 0.15 else 0.13
	local title = Cartoon.label(Cartoon.header(window, headerH, radius), "Title", T.Title, 44, nil, 3)
	place(title, 0.1, 0.16, 0.8, 0.66)
	local close = Cartoon.button(window, "Close", "X", Cartoon.RED, 30)
	close.AnchorPoint = Vector2.new(0.5, 0.5)
	close.SizeConstraint = Enum.SizeConstraint.RelativeYY
	close.Position = UDim2.new(1, -6, 0, 6)
	close.Size = UDim2.fromScale(headerH * 0.62, headerH * 0.62)
	close.Modal = true -- libère la souris tant que la fenêtre est ouverte

	-- Bas de la fenêtre : donner son avis.
	local ask = Cartoon.label(window, "Ask", T.Ask, 24, Cartoon.MUTED, 0)
	ask.TextXAlignment = Enum.TextXAlignment.Left
	place(ask, 0.03, 0.87, 0.5, 0.08)
	local send = Cartoon.button(window, "Send", T.Send, Cartoon.GREEN, 28)
	place(send, 0.57, 0.845, 0.4, 0.125)
	local sendIcon = HubButtons.icon(send, "Feedback")
	sendIcon.Position = UDim2.fromScale(0.13, 0.42)
	sendIcon.Size = UDim2.fromScale(0.95, 0.95)
	place(send:FindFirstChild("Label") :: TextLabel, 0.6, 0.44, 0.7, 0.56)

	local list = Instance.new("ScrollingFrame")
	list.Name = "List"
	list.BackgroundTransparency = 1
	list.BorderSizePixel = 0
	list.AutomaticCanvasSize = Enum.AutomaticSize.Y
	list.CanvasSize = UDim2.new()
	list.ScrollBarThickness = 6
	list.ScrollBarImageColor3 = Cartoon.YELLOW[1]
	list.ScrollingDirection = Enum.ScrollingDirection.Y
	place(list, 0.26, headerH + 0.02, 0.725, 0.81 - headerH)
	list.Parent = window
	local pad = Instance.new("UIPadding") -- les contours ne sont pas coupés, la barre ne couvre rien
	pad.PaddingTop = UDim.new(0, 4)
	pad.PaddingLeft = UDim.new(0, 4)
	pad.PaddingRight = UDim.new(0, 14)
	pad.PaddingBottom = UDim.new(0, 6)
	pad.Parent = list
	local layout = Instance.new("UIListLayout")
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, if compact then 7 else 9)
	layout.Parent = list

	local count = 0
	local function row(): Frame
		count += 1
		local r = Instance.new("Frame")
		r.Name = "Row"
		r.LayoutOrder = count
		r.BorderSizePixel = 0
		r.Size = UDim2.new(1, 0, 0, rowHeight)
		r.Parent = list
		Cartoon.paint(r, Cartoon.ROW)
		Cartoon.corner(r, UDim.new(0, if compact then 10 else 16))
		Cartoon.outline(r, 3)
		return r
	end

	local function info(icon: string, name: string, text: string, color: Color3?)
		local r = row()
		local picture = HubButtons.icon(r, icon)
		picture.Position = UDim2.fromScale(0.075, 0.5)
		picture.Size = UDim2.fromScale(0.88, 0.88)
		local head = Cartoon.label(r, "Name", name, 25, color, 2)
		head.TextXAlignment = Enum.TextXAlignment.Left
		place(head, 0.16, 0.1, 0.82, 0.42)
		local body = Cartoon.label(r, "Text", text, 18, Cartoon.MUTED, 0)
		body.TextXAlignment = Enum.TextXAlignment.Left
		place(body, 0.16, 0.54, 0.82, 0.32)
	end

	local function key(name: string, action: string)
		local r = row()
		local cap = Instance.new("Frame")
		cap.Name = "Key"
		cap.BorderSizePixel = 0
		place(cap, 0.03, 0.17, 0.3, 0.66)
		cap.Parent = r
		Cartoon.paint(cap, Cartoon.WHITE, true)
		Cartoon.corner(cap, UDim.new(0.25, 0))
		Cartoon.outline(cap, 3)
		place(Cartoon.label(cap, "Text", name, 24, Cartoon.INK, 0), 0.06, 0.12, 0.88, 0.62)
		local text = Cartoon.label(r, "Action", action, 25, nil, 2)
		text.TextXAlignment = Enum.TextXAlignment.Left
		place(text, 0.38, 0.27, 0.6, 0.46)
	end

	local shut: () -> ()
	local function replay()
		local b = Cartoon.button(list, "Replay", Texts.Tutorial.Replay, Cartoon.GREEN, 26)
		b.LayoutOrder = -1 -- en haut, sinon il faut descendre pour le trouver
		b.Size = UDim2.new(1, 0, 0, rowHeight * 0.85)
		b.Activated:Connect(function()
			shut()
			Tutorial.play()
		end)
	end

	local current = "Rules"
	local tabButtons: { [string]: TextButton } = {}
	local function draw()
		for _, child in list:GetChildren() do
			if child:IsA("GuiObject") then
				child:Destroy()
			end
		end
		count = 0
		list.CanvasPosition = Vector2.zero
		for id, b in tabButtons do
			Cartoon.paint(b, if id == current then Cartoon.YELLOW else Cartoon.BLUE, true)
		end
		if current == "Keys" then
			local input = UserInputService.PreferredInput
			local rows: { { string } } = if input == Enum.PreferredInput.Touch
				then T.Touch
				else ControlsHint.rows(input == Enum.PreferredInput.Gamepad)
			for _, r in rows do
				key(r[1], r[2])
			end
			replay()
		elseif current == "Bonuses" then
			info("Cards", T.BonusTitle, T.BonusText)
			for _, bonus in BonusData.list do
				local name = ("%s  ·  %s"):format(bonus.name, Texts.Rarity[bonus.rarity])
				info("Star", name, bonus.description, CardFace.LOOKS[bonus.rarity].rim[1])
			end
		else
			local rows: { { icon: string, name: string, text: string } } = if current == "Combos"
				then T.Combos
				else T.Rules
			for _, r in rows do
				info(r.icon, r.name, r.text)
			end
		end
	end

	local tabH = (0.79 - headerH) / #TABS
	for i, tab in TABS do
		local b = Cartoon.button(window, tab.id, (T.Tabs :: any)[tab.id], Cartoon.BLUE, 24)
		place(b, 0.02, headerH + 0.03 + (i - 1) * tabH, 0.225, tabH - 0.03)
		local icon = HubButtons.icon(b, tab.icon)
		icon.Position = UDim2.fromScale(0.17, 0.42)
		icon.Size = UDim2.fromScale(0.72, 0.72)
		place(b:FindFirstChild("Label") :: TextLabel, 0.63, 0.44, 0.62, 0.5)
		b.Activated:Connect(function()
			current = tab.id
			draw()
		end)
		tabButtons[tab.id] = b
	end

	local release: (() -> ())? = nil
	local pop = TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
	local function setOpen(visible: boolean)
		if window.Visible == visible then
			return
		end
		window.Visible = visible
		backdrop.Visible = visible
		gui.DisplayOrder = if visible then 14 else 12 -- ouverte, elle couvre les boutons des autres menus
		openButton.Visible = not visible
		feedbackButton.Visible = not visible
		if visible then
			release = Freeze.hold("HelpOpen", function()
				setOpen(false)
			end)
			current = "Rules"
			draw()
			windowScale.Scale = 0.92
			TweenService:Create(windowScale, pop, { Scale = 1 }):Play()
		else
			local chosen = GuiService.SelectedObject
			if chosen and chosen:IsDescendantOf(window) then
				GuiService.SelectedObject = nil -- manette : ne pas rester sur un bouton invisible
			end
			if release then
				release()
				release = nil
			end
		end
	end
	shut = function()
		setOpen(false)
	end
	openButton.Activated:Connect(function()
		setOpen(true)
	end)
	close.Activated:Connect(function()
		setOpen(false)
	end)
	backdrop.Activated:Connect(function()
		setOpen(false)
	end)
	feedbackButton.Activated:Connect(askFeedback)
	send.Activated:Connect(askFeedback)
end

return HelpMenu
