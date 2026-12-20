--!strict
-- Menu Réglages, hub et partie, en trois onglets :
-- - CONTRÔLES : touche du clavier (clavier et souris) ou bouton de la manette (manette) de chaque action. Clic dessus,
--   puis appui sur la nouvelle ; au clavier, Retour arrière annule (Échap ouvre le menu de Roblox) ; à la manette,
--   le bouton actuel annule. Une touche déjà prise par une autre action s'échange avec elle. Caché sur téléphone
--   (les boutons à l'écran ne se changent pas).
-- - AFFICHAGE : éléments d'écran affichés ou non (Shared/Util/Settings.shows), force des effets de caméra.
-- - SON : volume des effets.
-- Ouverture : roue dentée en haut à droite (sous les pièces), ou la touche « Ouvrir les réglages » (P, croix haut).
-- Les changements partent au serveur à la fermeture (SaveSettings, Systems/Settings) et reviennent par l'attribut
-- Settings (Controllers/Settings). Menu ouvert : le joueur ne bouge plus (Freeze) ; à la manette, B le ferme.

local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Freeze = require(script.Parent.Freeze)
local Net = require(ReplicatedStorage.Shared.Net)
local Settings = require(script.Parent.Settings)
local SettingsRules = require(ReplicatedStorage.Shared.Util.Settings)
local Texts = require(ReplicatedStorage.Shared.Texts)

local SettingsMenu = {}

local T = Texts.Settings
local DISPLAY = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.ExtraBold)
local BODY = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.SemiBold)
local PANEL = Color3.fromRGB(20, 24, 40)
local BUTTON = Color3.fromRGB(45, 52, 84)
local ACTIVE = Color3.fromRGB(90, 110, 220)
local ON = Color3.fromRGB(60, 170, 100)
local GOLD = Color3.fromRGB(255, 210, 70)
local RED = Color3.fromRGB(255, 90, 90)
local ROW = 44 -- px : assez haut pour un doigt
local ICON = "rbxasset://textures/ui/Settings/MenuBarIcons/GameSettingsTab.png"
local TOGGLE = "SettingsToggle"
local STEP = 0.1 -- volume
local FX_STEP = 0.25 -- effets de caméra
local CAPTURE_DELAY = 0.2 -- s : l'appui qui lance la capture n'est pas pris pour la nouvelle touche

type Capture = { kind: "Keys" | "Pad", action: string, since: number }

local function round(parent: GuiObject, radius: number)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, radius)
	corner.Parent = parent
end

local function label(value: string, font: Font, size: number): TextLabel
	local t = Instance.new("TextLabel")
	t.Text = value
	t.FontFace = font
	t.TextSize = size
	t.TextColor3 = Color3.new(1, 1, 1)
	t.BackgroundTransparency = 1
	t.TextWrapped = true
	return t
end

local function button(name: string, value: string, width: number): TextButton
	local b = Instance.new("TextButton")
	b.Name = name
	b.Text = value
	b.FontFace = DISPLAY
	b.TextSize = 15
	b.TextColor3 = Color3.new(1, 1, 1)
	b.BackgroundColor3 = BUTTON
	b.Size = UDim2.fromOffset(width, ROW - 8)
	b.AutoButtonColor = true
	round(b, 8)
	return b
end

-- Ligne : libellé à gauche, contrôles alignés à droite par un UIListLayout horizontal.
local function row(parent: Instance, order: number, name: string, text: string): Frame
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.BackgroundTransparency = 1
	frame.Size = UDim2.new(1, 0, 0, ROW)
	frame.LayoutOrder = order
	frame.Parent = parent
	local caption = label(text, BODY, 15)
	caption.Size = UDim2.fromScale(0.5, 1)
	caption.TextXAlignment = Enum.TextXAlignment.Left
	caption.Parent = frame
	local controls = Instance.new("Frame")
	controls.Name = "Controls"
	controls.BackgroundTransparency = 1
	controls.AnchorPoint = Vector2.new(1, 0)
	controls.Position = UDim2.fromScale(1, 0)
	controls.Size = UDim2.fromScale(0.5, 1)
	controls.Parent = frame
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Right
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, 6)
	layout.Parent = controls
	return controls
end

-- Égalité de deux réglages (le JSON ne garantit pas l'ordre des clés).
local function same(a: any, b: any): boolean
	if typeof(a) ~= "table" or typeof(b) ~= "table" then
		return a == b
	end
	for k, v in a do
		if not same(v, b[k]) then
			return false
		end
	end
	for k in b do
		if a[k] == nil then
			return false
		end
	end
	return true
end

function SettingsMenu.start()
	local player = Players.LocalPlayer
	local gui = Instance.new("ScreenGui")
	gui.Name = "SettingsMenu"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 11 -- sous la boutique (12) : son voile couvre la roue dentée, pas de réglages par-dessus

	local open = Instance.new("ImageButton")
	open.Name = "Open"
	open.Image = ICON
	open.AnchorPoint = Vector2.new(1, 0)
	open.Position = UDim2.new(1, -12, 0, 64) -- sous les pièces (Controllers/Wallet)
	open.Size = UDim2.fromOffset(40, 40)
	open.BackgroundColor3 = PANEL
	open.BackgroundTransparency = 0.3
	open.Parent = gui
	round(open, 10)

	local backdrop = Instance.new("TextButton")
	backdrop.Name = "Backdrop"
	backdrop.Text = ""
	backdrop.AutoButtonColor = false
	backdrop.Selectable = false
	backdrop.BackgroundTransparency = 0.6
	backdrop.BackgroundColor3 = Color3.new()
	backdrop.Size = UDim2.new(1, 0, 1, 60)
	backdrop.Position = UDim2.fromOffset(0, -60)
	backdrop.Visible = false
	backdrop.Parent = gui

	-- Fenêtre : presque tout l'écran d'un téléphone, plafonnée sur ordinateur.
	local window = Instance.new("Frame")
	window.Name = "Window"
	window.Active = true
	window.AnchorPoint = Vector2.new(0.5, 0.5)
	window.Position = UDim2.fromScale(0.5, 0.5)
	window.Size = UDim2.fromScale(0.94, 0.88)
	window.BackgroundColor3 = PANEL
	window.Visible = false
	window.Parent = gui
	round(window, 14)
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(540, 620)
	limit.Parent = window
	local padding = Instance.new("UIPadding")
	padding.PaddingTop = UDim.new(0, 12)
	padding.PaddingBottom = UDim.new(0, 12)
	padding.PaddingLeft = UDim.new(0, 16)
	padding.PaddingRight = UDim.new(0, 16)
	padding.Parent = window

	local title = label(T.Title, DISPLAY, 22)
	title.Size = UDim2.new(1, -50, 0, 36)
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.Parent = window
	local close = button("Close", "X", 36)
	close.AnchorPoint = Vector2.new(1, 0)
	close.Position = UDim2.fromScale(1, 0)
	close.Modal = true -- libère la souris (caméra libre, première personne) tant que le menu est ouvert
	close.Parent = window

	local tabsFrame = Instance.new("Frame")
	tabsFrame.Name = "Tabs"
	tabsFrame.BackgroundTransparency = 1
	tabsFrame.Position = UDim2.fromOffset(0, 44)
	tabsFrame.Size = UDim2.new(1, 0, 0, ROW - 4)
	tabsFrame.Parent = window
	local tabsLayout = Instance.new("UIListLayout")
	tabsLayout.FillDirection = Enum.FillDirection.Horizontal
	tabsLayout.SortOrder = Enum.SortOrder.LayoutOrder
	tabsLayout.Padding = UDim.new(0, 6)
	tabsLayout.Parent = tabsFrame

	local body = Instance.new("ScrollingFrame")
	body.Name = "Body"
	body.BackgroundTransparency = 1
	body.BorderSizePixel = 0
	body.Position = UDim2.fromOffset(0, 92)
	body.Size = UDim2.new(1, 0, 1, -92 - 72)
	body.AutomaticCanvasSize = Enum.AutomaticSize.Y
	body.CanvasSize = UDim2.new()
	body.ScrollBarThickness = 6
	local inner = Instance.new("UIPadding")
	inner.PaddingRight = UDim.new(0, 12) -- les boutons ne passent pas sous la barre de défilement
	inner.Parent = body
	body.ScrollingDirection = Enum.ScrollingDirection.Y
	body.Selectable = false
	body.Parent = window

	local hint = label("", BODY, 13)
	hint.Name = "Hint"
	hint.AnchorPoint = Vector2.new(0, 1)
	hint.Position = UDim2.new(0, 0, 1, -42)
	hint.Size = UDim2.new(1, 0, 0, 28)
	hint.Parent = window
	local reset = button("Reset", T.Reset, 200)
	reset.AnchorPoint = Vector2.new(0.5, 1)
	reset.Position = UDim2.fromScale(0.5, 1)
	reset.Size = UDim2.new(1, 0, 0, ROW - 8)
	reset.Parent = window

	local draft = Settings.get()
	local tab = "Controls" -- "Controls", "Display" ou "Sound"
	local capture: Capture? = nil
	local capturedAt = 0 -- os.clock() de la fin de la dernière capture
	local message = ""
	local refresh: () -> () = function() end -- définie plus bas

	local function startCapture(kind: "Keys" | "Pad", action: string)
		if os.clock() - capturedAt < CAPTURE_DELAY then
			return -- l'appui qui vient de choisir la touche (A à la manette) ne relance pas une capture
		end
		local current = capture
		capture = if current
				and current.kind == kind
				and current.action == action
			then nil
			else { kind = kind, action = action, since = os.clock() }
		message = ""
		if capture and kind == "Pad" then
			GuiService.SelectedObject = nil -- sinon A, le bouton qui valide, relancerait la capture au lieu d'être choisi
		end
		refresh()
	end

	-- Déplacement et saut cachés (place sans les nouveaux contrôles de Roblox) : leurs touches restent les leurs,
	-- sinon un échange invisible ferait par exemple avancer avec Shift.
	local HIDDEN = { Forward = true, Back = true, Left = true, Right = true, Jump = true }
	local function assign(kind: "Keys" | "Pad", action: string, key: string): boolean
		local map = draft[kind]
		if not Settings.movable() then
			for other, value in map do
				if HIDDEN[other] and value == key then
					return false
				end
			end
		end
		return SettingsRules.assign(kind, map, action, key)
	end

	local function controlsRows(order: number): number
		local gamepad = UserInputService.PreferredInput == Enum.PreferredInput.Gamepad
		local kind: "Keys" | "Pad" = if gamepad then "Pad" else "Keys"
		local actions: { string } = if gamepad then SettingsRules.padActions else SettingsRules.keyActions
		local section = label(if gamepad then T.Gamepad else T.Keyboard, DISPLAY, 16)
		section.Size = UDim2.new(1, 0, 0, 28)
		section.TextXAlignment = Enum.TextXAlignment.Left
		section.TextColor3 = GOLD
		section.LayoutOrder = order
		section.Parent = body
		for _, action in actions do
			local character = action == "Forward"
				or action == "Back"
				or action == "Left"
				or action == "Right"
				or action == "Jump"
			if not (character and not Settings.movable()) then
				order += 1
				local controls = row(body, order, kind .. action, (T.Actions :: any)[action])
				local waiting = capture and capture.kind == kind and capture.action == action
				local b = button("Bind", if waiting then "..." else Settings.label(draft[kind][action]), 150)
				b.TextColor3 = if waiting then GOLD else Color3.new(1, 1, 1)
				b.Parent = controls
				b.Activated:Connect(function()
					startCapture(kind, action)
				end)
			end
		end
		if not Settings.movable() then
			order += 1
			local note = label(T.NoMove, BODY, 13)
			note.Size = UDim2.new(1, 0, 0, 36)
			note.TextColor3 = Color3.fromRGB(180, 185, 210)
			note.LayoutOrder = order
			note.Parent = body
		end
		return order
	end

	local function stepper(order: number, name: string, text: string, value: number, step: number, set: (number) -> ())
		local controls = row(body, order, name, text)
		local minus = button("Down", "-", 40)
		minus.LayoutOrder = 1
		minus.Parent = controls
		local shown = label(`{math.round(value * 100)} %`, DISPLAY, 15)
		shown.Size = UDim2.fromOffset(64, ROW - 8)
		shown.LayoutOrder = 2
		shown.Parent = controls
		local plus = button("Up", "+", 40)
		plus.LayoutOrder = 3
		plus.Parent = controls
		for b, sign in { [minus] = -1, [plus] = 1 } do
			b.Activated:Connect(function()
				set(math.clamp(math.round((value + sign * step) / step) * step, 0, 1))
				refresh()
			end)
		end
	end

	local function displayRows(order: number)
		local touch = UserInputService.PreferredInput == Enum.PreferredInput.Touch
		for _, name in SettingsRules.shows do
			if name == "Controls" and touch then
				continue -- le rappel des touches n'existe pas sur téléphone
			end
			order += 1
			local controls = row(body, order, "Show" .. name, (T.Shows :: any)[name])
			local on = draft.Show[name]
			local b = button("Toggle", if on then T.On else T.Off, 90)
			b.BackgroundColor3 = if on then ON else BUTTON
			b.Parent = controls
			b.Activated:Connect(function()
				draft.Show[name] = not draft.Show[name]
				refresh()
			end)
		end
		stepper(order + 1, "CameraFx", T.CameraFx, draft.CameraFx, FX_STEP, function(v)
			draft.CameraFx = v
		end)
	end

	local tabButtons: { [string]: TextButton } = {}
	for i, name in { "Controls", "Display", "Sound" } do
		local b = button(name, (T.Tabs :: any)[name], 120)
		b.LayoutOrder = i
		b.Size = UDim2.new(1 / 3, -4, 1, 0)
		b.Parent = tabsFrame
		b.Activated:Connect(function()
			tab = name
			capture = nil
			message = ""
			refresh()
		end)
		tabButtons[name] = b
	end

	refresh = function()
		local touch = UserInputService.PreferredInput == Enum.PreferredInput.Touch
		tabButtons.Controls.Visible = not touch
		for _, b in tabButtons do
			b.Size = UDim2.new(if touch then 0.5 else 1 / 3, -4, 1, 0)
		end
		if touch and tab == "Controls" then
			tab = "Display"
		end
		for name, b in tabButtons do
			b.BackgroundColor3 = if name == tab then ACTIVE else BUTTON
		end

		-- Garde la sélection de la manette sur le même bouton après la reconstruction.
		local selected = GuiService.SelectedObject
		local selectedPath = if selected and selected:IsDescendantOf(body) then selected:GetFullName() else nil
		for _, child in body:GetChildren() do
			child:Destroy()
		end
		local layout = Instance.new("UIListLayout")
		layout.SortOrder = Enum.SortOrder.LayoutOrder
		layout.Padding = UDim.new(0, 4)
		layout.Parent = body
		if tab == "Controls" then
			controlsRows(0)
		elseif tab == "Display" then
			displayRows(0)
		else
			stepper(1, "Volume", T.Volume, draft.Volume, STEP, function(v)
				draft.Volume = v
			end)
			if touch then
				local note = label(T.Touch, BODY, 13)
				note.Size = UDim2.new(1, 0, 0, 36)
				note.TextColor3 = Color3.fromRGB(180, 185, 210)
				note.LayoutOrder = 2
				note.Parent = body
			end
		end
		if selectedPath then
			for _, d in body:GetDescendants() do
				if d:GetFullName() == selectedPath and d:IsA("GuiObject") then
					GuiService.SelectedObject = d
				end
			end
		end

		local current = capture
		if current then
			hint.Text = if current.kind == "Pad" then T.PressPad else T.Press
			hint.TextColor3 = GOLD
		else
			hint.Text = message
			hint.TextColor3 = RED
		end
	end

	reset.Activated:Connect(function()
		draft = SettingsRules.default()
		capture = nil
		message = ""
		refresh()
	end)

	local release: (() -> ())? = nil
	local function setOpen(visible: boolean)
		if window.Visible == visible then
			return
		end
		window.Visible = visible
		backdrop.Visible = visible
		open.Visible = not visible
		capture = nil
		message = ""
		if visible then
			draft = Settings.get()
			release = Freeze.hold("SettingsOpen", function()
				-- B peut être le bouton qu'on choisit : capture en cours, ou finie à l'instant par ce même appui.
				if not capture and os.clock() - capturedAt > CAPTURE_DELAY then
					setOpen(false)
				end
			end)
			refresh()
			if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
				GuiService.SelectedObject = tabButtons[tab]
			end
		else
			if GuiService.SelectedObject and GuiService.SelectedObject:IsDescendantOf(window) then
				GuiService.SelectedObject = nil
			end
			if release then
				release()
				release = nil
			end
			if not same(draft, Settings.get()) then
				Net.fireServer("SaveSettings", HttpService:JSONEncode(draft))
			end
		end
	end
	open.Activated:Connect(function()
		setOpen(true)
	end)
	close.Activated:Connect(function()
		setOpen(false)
	end)
	backdrop.Activated:Connect(function()
		setOpen(false)
	end)

	-- Touche « Ouvrir les réglages » (clavier et manette), au-dessus du blocage de Freeze pour pouvoir refermer.
	local function bindToggle()
		ContextActionService:BindActionAtPriority(TOGGLE, function(_, state, input)
			if capture then
				return Enum.ContextActionResult.Pass -- la touche est peut-être celle qu'on choisit
			end
			if window.Visible and input.KeyCode.Name:sub(1, 4) == "DPad" then
				return Enum.ContextActionResult.Pass -- menu ouvert : la croix navigue, B ferme
			end
			if state == Enum.UserInputState.Begin then
				setOpen(not window.Visible)
			end
			return Enum.ContextActionResult.Sink
		end, false, Enum.ContextActionPriority.High.Value + 2, table.unpack(Settings.inputs("Menu")))
	end
	bindToggle()
	Settings.changed.connect(bindToggle)

	UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
		local current = capture
		if not current or os.clock() - current.since < CAPTURE_DELAY then
			return
		end
		if processed and UserInputService:GetFocusedTextBox() then
			return -- frappe dans le chat
		end
		local name = input.KeyCode.Name
		if current.kind == "Keys" then
			if input.UserInputType ~= Enum.UserInputType.Keyboard then
				return
			end
			local ok = input.KeyCode == Enum.KeyCode.Backspace or assign("Keys", current.action, name)
			message = if ok then "" else T.Forbidden
		else
			if not input.UserInputType.Name:match("^Gamepad") then
				return
			end
			local ok = name == draft.Pad[current.action] or assign("Pad", current.action, name) -- l'actuel annule
			message = if ok then "" else T.Forbidden
		end
		capture = nil
		capturedAt = os.clock()
		refresh()
		if current.kind == "Pad" then
			local line = body:FindFirstChild("Pad" .. current.action)
			local again = line and line:FindFirstChild("Bind", true)
			if again and again:IsA("GuiObject") then
				GuiService.SelectedObject = again
			end
		end
	end)
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(function()
		capture = nil
		if window.Visible then
			refresh()
		end
	end)
	Settings.changed.connect(function()
		if window.Visible then
			refresh() -- les touches du déplacement apparaissent quand les scripts de Roblox sont prêts
		end
	end)

	refresh()
	gui.Parent = player:WaitForChild("PlayerGui")
end

return SettingsMenu
