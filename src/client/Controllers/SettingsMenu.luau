--!strict
-- Menu Réglages, hub et partie : touche du dash et touche des figures (clavier et souris seulement), volume des
-- effets sonores. Bouton roue dentée à droite, au-dessus du rappel des touches (Controllers/ControlsHint).
-- Changer une touche : clic dessus, puis appui sur la nouvelle (Retour arrière ou un 2e clic annule) ; la touche de l'autre action, si
-- c'est la même, s'échange. Les changements partent au serveur à la fermeture (SaveSettings, Systems/Settings)
-- et reviennent par l'attribut Settings (Controllers/Settings). Menu ouvert : le joueur ne bouge plus (Freeze).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Freeze = require(script.Parent.Freeze)
local Net = require(ReplicatedStorage.Shared.Net)
local Settings = require(script.Parent.Settings)
local SettingsRules = require(ReplicatedStorage.Shared.Util.Settings)
local Texts = require(ReplicatedStorage.Shared.Texts)

local SettingsMenu = {}

local DISPLAY = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.ExtraBold)
local BODY = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.SemiBold)
local PANEL = Color3.fromRGB(20, 24, 40)
local BUTTON = Color3.fromRGB(45, 52, 84)
local GOLD = Color3.fromRGB(255, 210, 70)
local RED = Color3.fromRGB(255, 90, 90)
local ROW = 44 -- px
local WIDTH = 340 -- px
local ICON = "rbxasset://textures/ui/Settings/MenuBarIcons/GameSettingsTab.png"

local function round(parent: GuiObject, radius: number)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, radius)
	corner.Parent = parent
end

local function text(class: "TextLabel" | "TextButton", value: string, font: Font, size: number): any
	local t = Instance.new(class) :: any
	t.Text = value
	t.FontFace = font
	t.TextSize = size
	t.TextColor3 = Color3.new(1, 1, 1)
	t.BackgroundTransparency = 1
	return t
end

local function button(value: string, width: number): TextButton
	local b = text("TextButton", value, DISPLAY, 16) :: TextButton
	b.BackgroundTransparency = 0
	b.BackgroundColor3 = BUTTON
	b.Size = UDim2.fromOffset(width, 32)
	round(b, 8)
	return b
end

-- Ligne : libellé à gauche, contrôles à droite (placés par l'appelant).
local function row(parent: Instance, order: number, label: string): Frame
	local frame = Instance.new("Frame")
	frame.BackgroundTransparency = 1
	frame.Size = UDim2.new(1, 0, 0, ROW)
	frame.LayoutOrder = order
	frame.Parent = parent
	local name = text("TextLabel", label, BODY, 16)
	name.Size = UDim2.fromScale(0.5, 1)
	name.TextXAlignment = Enum.TextXAlignment.Left
	name.Parent = frame
	return frame
end

local function right(control: GuiObject, offset: number)
	control.AnchorPoint = Vector2.new(1, 0.5)
	control.Position = UDim2.new(1, -offset, 0.5, 0)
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
	open.AnchorPoint = Vector2.new(1, 1)
	open.Position = UDim2.new(1, -10, 0.62, -66) -- juste au-dessus du rappel des touches (ControlsHint)
	open.Size = UDim2.fromOffset(36, 36)
	open.BackgroundColor3 = PANEL
	open.BackgroundTransparency = 0.45
	open.Parent = gui
	round(open, 8)

	local backdrop = text("TextButton", "", BODY, 1) :: TextButton
	backdrop.Name = "Backdrop"
	backdrop.AutoButtonColor = false
	backdrop.BackgroundTransparency = 0.6
	backdrop.BackgroundColor3 = Color3.new()
	backdrop.Size = UDim2.new(1, 0, 1, 60)
	backdrop.Position = UDim2.fromOffset(0, -60)
	backdrop.Visible = false
	backdrop.Parent = gui

	local window = Instance.new("Frame")
	window.Name = "Window"
	window.Active = true
	window.AnchorPoint = Vector2.new(0.5, 0.5)
	window.Position = UDim2.fromScale(0.5, 0.5)
	window.AutomaticSize = Enum.AutomaticSize.Y
	window.Size = UDim2.fromOffset(WIDTH, 0)
	window.BackgroundColor3 = PANEL
	window.Visible = false
	window.Parent = gui
	round(window, 12)
	local padding = Instance.new("UIPadding")
	for _, side in { "PaddingTop", "PaddingBottom", "PaddingLeft", "PaddingRight" } do
		(padding :: any)[side] = UDim.new(0, 16)
	end
	padding.Parent = window
	local layout = Instance.new("UIListLayout")
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, 6)
	layout.Parent = window

	local title = row(window, 1, Texts.Settings.Title)
	local titleLabel = title:FindFirstChildOfClass("TextLabel") :: TextLabel
	titleLabel.FontFace = DISPLAY
	titleLabel.TextSize = 22
	local close = button("X", 32)
	close.Name = "Close"
	close.Modal = true -- libère la souris (caméra libre, première personne) tant que le menu est ouvert
	right(close, 0)
	close.Parent = title

	local refresh: () -> () = function() end -- définie plus bas, une fois tout construit
	local draft = Settings.get()
	local capturing: string? = nil -- "Dash" ou "Figure" : touche en attente
	local message = ""
	local keyButtons: { [string]: TextButton } = {}
	local keyRows: { Frame } = {}

	for i, action in { "Dash", "Figure" } :: { "Dash" | "Figure" } do
		local frame = row(window, 1 + i, Texts.Settings[action])
		local b = button("", 130)
		b.Name = action
		right(b, 0)
		b.Parent = frame
		b.Activated:Connect(function()
			capturing = if capturing == action then nil else action
			message = ""
			refresh()
		end)
		keyButtons[action] = b
		table.insert(keyRows, frame)
	end

	local hint = text("TextLabel", "", BODY, 14)
	hint.Size = UDim2.new(1, 0, 0, 18)
	hint.LayoutOrder = 4
	hint.Parent = window

	local volumeRow = row(window, 5, Texts.Settings.Volume)
	local plus = button("+", 32)
	plus.Name = "VolumeUp"
	right(plus, 0)
	plus.Parent = volumeRow
	local volume = text("TextLabel", "", DISPLAY, 16)
	volume.Size = UDim2.fromOffset(60, 32)
	right(volume, 36)
	volume.Parent = volumeRow
	local minus = button("-", 32)
	minus.Name = "VolumeDown"
	right(minus, 100)
	minus.Parent = volumeRow
	for b, step in { [minus] = -0.1, [plus] = 0.1 } do
		b.Activated:Connect(function()
			draft.Volume = math.clamp(math.round((draft.Volume + step) * 10) / 10, 0, 1)
			refresh()
		end)
	end

	local reset = button(Texts.Settings.Reset, WIDTH - 32)
	reset.Name = "Reset"
	reset.LayoutOrder = 6
	reset.Parent = window
	reset.Activated:Connect(function()
		draft = SettingsRules.default()
		capturing = nil
		message = ""
		refresh()
	end)

	refresh = function()
		local keyboard = UserInputService.PreferredInput == Enum.PreferredInput.KeyboardAndMouse
		for _, frame in keyRows do
			frame.Visible = keyboard
		end
		for action, b in keyButtons do
			b.Text = if capturing == action then "..." else Settings.label((draft :: any)[action])
			b.TextColor3 = if capturing == action then GOLD else Color3.new(1, 1, 1)
		end
		hint.Visible = keyboard
		hint.Text = if capturing then Texts.Settings.Press else message
		hint.TextColor3 = if capturing then GOLD else RED
		volume.Text = `{math.round(draft.Volume * 100)} %`
	end

	local release: (() -> ())? = nil
	local function setOpen(visible: boolean)
		if window.Visible == visible then
			return
		end
		window.Visible = visible
		backdrop.Visible = visible
		open.Visible = not visible
		capturing = nil
		message = ""
		if visible then
			draft = Settings.get()
			release = Freeze.hold("SettingsOpen", function()
				setOpen(false)
			end)
			refresh()
		else
			if release then
				release()
				release = nil
			end
			local saved = Settings.get()
			if draft.Dash ~= saved.Dash or draft.Figure ~= saved.Figure or draft.Volume ~= saved.Volume then
				Net.fireServer("SaveSettings", draft.Dash, draft.Figure, draft.Volume)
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

	UserInputService.InputBegan:Connect(function(input: InputObject)
		local action = capturing
		if not action or input.UserInputType ~= Enum.UserInputType.Keyboard then
			return
		end
		capturing = nil
		local name = input.KeyCode.Name
		if input.KeyCode == Enum.KeyCode.Backspace then -- Échap ouvre le menu de Roblox
			message = ""
		elseif SettingsRules.keys[name] then
			local other = if action == "Dash" then "Figure" else "Dash"
			local raw = draft :: any
			if raw[other] == name then
				raw[other] = raw[action] -- même touche que l'autre action : on les échange
			end
			raw[action] = name
			message = ""
		else
			message = Texts.Settings.Forbidden
		end
		refresh()
	end)
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(function()
		refresh()
	end)

	refresh()
	gui.Parent = player:WaitForChild("PlayerGui")
end

return SettingsMenu
