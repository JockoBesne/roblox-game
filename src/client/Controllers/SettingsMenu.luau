--!strict
-- Menu Réglages (style cartoon, Controllers/Cartoon), hub et partie : touche du dash et touche des figures (clavier et souris seulement), volume des
-- effets sonores. Bouton roue dentée à droite, au-dessus du rappel des touches (Controllers/ControlsHint).
-- Changer une touche : clic dessus, puis appui sur la nouvelle (Retour arrière ou un 2e clic annule) ; la touche de l'autre action, si
-- c'est la même, s'échange. Les changements partent au serveur à la fermeture (SaveSettings, Systems/Settings)
-- et reviennent par l'attribut Settings (Controllers/Settings). Menu ouvert : le joueur ne bouge plus (Freeze).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Cartoon = require(script.Parent.Cartoon)
local Freeze = require(script.Parent.Freeze)
local Net = require(ReplicatedStorage.Shared.Net)
local Settings = require(script.Parent.Settings)
local SettingsRules = require(ReplicatedStorage.Shared.Util.Settings)
local Texts = require(ReplicatedStorage.Shared.Texts)

local SettingsMenu = {}

local ROW = 50 -- px
local WIDTH = 440 -- px
local HEADER = 64 -- px
local ICON = "rbxasset://textures/ui/Settings/MenuBarIcons/GameSettingsTab.png"

-- Texte foncé sans contour (sur fond blanc : capsules de touche).
local function dark(label: TextLabel)
	label.TextColor3 = Cartoon.WINDOW[1]
	local s = label:FindFirstChildOfClass("UIStroke")
	if s then
		s:Destroy()
	end
end

-- Ligne : panneau violet, libellé à gauche, contrôles à droite (placés par l'appelant).
local function row(parent: Instance, order: number, label: string): Frame
	local frame = Instance.new("Frame")
	frame.BorderSizePixel = 0
	frame.Size = UDim2.new(1, 0, 0, ROW)
	frame.LayoutOrder = order
	frame.Parent = parent
	Cartoon.paint(frame, Cartoon.ROW)
	Cartoon.corner(frame, UDim.new(0, 14))
	Cartoon.outline(frame, 3)
	local name = Cartoon.label(frame, "Name", label, 20, nil, 2)
	name.TextXAlignment = Enum.TextXAlignment.Left
	name.Position = UDim2.fromOffset(14, 10)
	name.Size = UDim2.new(0.5, 0, 1, -20)
	return frame
end

local function right(control: GuiObject, offset: number)
	control.AnchorPoint = Vector2.new(1, 0.5)
	control.Position = UDim2.new(1, -offset, 0.5, 0)
end

-- Capsule de touche : bouton blanc, lettre foncée.
local function keyCap(parent: Instance, name: string, width: number): TextButton
	local b = Cartoon.button(parent, name, "", Cartoon.WHITE, 18)
	b.Size = UDim2.fromOffset(width, 36)
	dark(b:FindFirstChild("Label") :: TextLabel)
	return b
end

function SettingsMenu.start()
	local player = Players.LocalPlayer
	local gui = Instance.new("ScreenGui")
	gui.Name = "SettingsMenu"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 11 -- sous la boutique (12) : son voile couvre la roue dentée, pas de réglages par-dessus

	local open = Instance.new("TextButton")
	open.Name = "Open"
	open.Text = ""
	open.AnchorPoint = Vector2.new(1, 1)
	open.Position = UDim2.new(1, -10, 0.62, -66) -- juste au-dessus du rappel des touches (ControlsHint)
	open.Size = UDim2.fromOffset(40, 40)
	open.BorderSizePixel = 0
	open.Parent = gui
	Cartoon.paint(open, Cartoon.BLUE, true)
	Cartoon.corner(open, UDim.new(0.25, 0))
	Cartoon.outline(open, 3)
	local gear = Instance.new("ImageLabel") -- enfant : le dégradé du bouton ne teinte pas l'icône
	gear.Image = ICON
	gear.ScaleType = Enum.ScaleType.Fit
	gear.BackgroundTransparency = 1
	gear.AnchorPoint = Vector2.new(0.5, 0.5)
	gear.Position = UDim2.fromScale(0.5, 0.46)
	gear.Size = UDim2.fromScale(0.7, 0.7)
	gear.Parent = open

	local backdrop = Instance.new("TextButton")
	backdrop.Name = "Backdrop"
	backdrop.Text = ""
	backdrop.AutoButtonColor = false
	backdrop.BackgroundTransparency = 0.45
	backdrop.BackgroundColor3 = Color3.fromHex("0b0820")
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
	window.BorderSizePixel = 0
	window.Visible = false
	window.Parent = gui
	Cartoon.paint(window, Cartoon.WINDOW)
	Cartoon.corner(window, UDim.new(0, 20))
	Cartoon.outline(window, 4)
	local windowLayout = Instance.new("UIListLayout")
	windowLayout.SortOrder = Enum.SortOrder.LayoutOrder
	windowLayout.Parent = window
	-- Petit écran (téléphone en paysage) : la fenêtre rétrécit pour tenir en hauteur.
	local scale = Instance.new("UIScale")
	scale.Parent = window
	local function fit()
		local height = workspace.CurrentCamera.ViewportSize.Y
		scale.Scale = math.clamp((height - 40) / 460, 0.6, 1)
	end
	fit()
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(fit)

	-- Bandeau jaune ; le bouton fermer rouge dépasse du coin.
	local header = Instance.new("Frame")
	header.Name = "Header"
	header.BorderSizePixel = 0
	header.Size = UDim2.new(1, 0, 0, HEADER)
	header.LayoutOrder = 0
	header.Parent = window
	local yellow = Cartoon.YELLOW
	Cartoon.paint(header, yellow)
	Cartoon.corner(header, UDim.new(0, 20)) -- même rayon que la fenêtre
	local square = Instance.new("Frame") -- moitié basse sans coins arrondis
	square.BorderSizePixel = 0
	square.Position = UDim2.fromScale(0, 0.5)
	square.Size = UDim2.fromScale(1, 0.5)
	square.Parent = header
	Cartoon.paint(square, { yellow[1]:Lerp(yellow[2], 0.5), yellow[2] })
	local line = Instance.new("Frame")
	line.BorderSizePixel = 0
	line.BackgroundColor3 = Cartoon.INK
	line.AnchorPoint = Vector2.new(0, 1)
	line.Position = UDim2.fromScale(0, 1)
	line.Size = UDim2.new(1, 0, 0, 3)
	line.Parent = header
	local title = Cartoon.label(header, "Title", Texts.Settings.Title .. " !", 34, nil, 3)
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.Position = UDim2.fromOffset(20, 10)
	title.Size = UDim2.new(1, -90, 1, -22)
	local close = Cartoon.button(header, "Close", "X", Cartoon.RED, 26)
	close.AnchorPoint = Vector2.new(0.5, 0.5)
	close.Position = UDim2.new(1, -8, 0, 8)
	close.Size = UDim2.fromOffset(46, 46)
	close.Modal = true -- libère la souris (caméra libre, première personne) tant que le menu est ouvert

	local content = Instance.new("Frame")
	content.Name = "Content"
	content.BackgroundTransparency = 1
	content.AutomaticSize = Enum.AutomaticSize.Y
	content.Size = UDim2.fromScale(1, 0)
	content.LayoutOrder = 1
	content.Parent = window
	local padding = Instance.new("UIPadding")
	padding.PaddingTop = UDim.new(0, 16)
	padding.PaddingBottom = UDim.new(0, 20)
	padding.PaddingLeft = UDim.new(0, 18)
	padding.PaddingRight = UDim.new(0, 18)
	padding.Parent = content
	local layout = Instance.new("UIListLayout")
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, 10)
	layout.Parent = content

	local refresh: () -> () = function() end -- définie plus bas, une fois tout construit
	local draft = Settings.get()
	local capturing: string? = nil -- "Dash" ou "Figure" : touche en attente
	local message = ""
	local keyButtons: { [string]: TextButton } = {}
	local keyRows: { Frame } = {}

	-- Touches fixes (Roblox les gère) : grisées, avec un cadenas.
	local move = Settings.label("W") .. Settings.label("A") .. Settings.label("S") .. Settings.label("D")
	for i, fixed in { { Texts.Controls.Move, move }, { Texts.Controls.Jump, Texts.Controls.Space } } do
		local frame = row(content, i, fixed[1])
		local cap = keyCap(frame, "Fixed", 110)
		Cartoon.setText(cap, fixed[2])
		cap.AutoButtonColor = false
		Cartoon.paint(cap, Cartoon.GREY, true)
		right(cap, 12)
		local lock = Cartoon.label(frame, "Lock", "🔒", 20, nil, 0)
		lock.Size = UDim2.fromOffset(26, 26)
		right(lock, 130)
		table.insert(keyRows, frame)
	end

	local keyFrames: { [string]: Frame } = {}
	for i, action in { "Dash", "Figure" } :: { "Dash" | "Figure" } do
		local frame = row(content, 2 + i, Texts.Settings[action])
		local b = keyCap(frame, action, 150)
		right(b, 12)
		b.Activated:Connect(function()
			capturing = if capturing == action then nil else action
			message = ""
			refresh()
		end)
		keyButtons[action] = b
		keyFrames[action] = frame
		table.insert(keyRows, frame)
	end

	local hint = Cartoon.label(content, "Hint", "", 15, Cartoon.MUTED, 0)
	hint.Size = UDim2.new(1, 0, 0, 18)
	hint.LayoutOrder = 5

	local volumeRow = row(content, 6, Texts.Settings.Volume)
	local plus = Cartoon.button(volumeRow, "VolumeUp", "+", Cartoon.BLUE, 22)
	plus.Size = UDim2.fromOffset(38, 36)
	right(plus, 12)
	local volume = Cartoon.label(volumeRow, "Value", "", 20, Cartoon.YELLOW[1])
	volume.Size = UDim2.fromOffset(64, 30)
	right(volume, 54)
	local minus = Cartoon.button(volumeRow, "VolumeDown", "-", Cartoon.BLUE, 22)
	minus.Size = UDim2.fromOffset(38, 36)
	right(minus, 122)
	for b, step in { [minus] = -0.1, [plus] = 0.1 } do
		b.Activated:Connect(function()
			draft.Volume = math.clamp(math.round((draft.Volume + step) * 10) / 10, 0, 1)
			refresh()
		end)
	end

	-- Pied : par défaut (bleu) et valider (vert, ferme et enregistre).
	local foot = Instance.new("Frame")
	foot.Name = "Foot"
	foot.BackgroundTransparency = 1
	foot.Size = UDim2.new(1, 0, 0, 48)
	foot.LayoutOrder = 7
	foot.Parent = content
	local reset = Cartoon.button(foot, "Reset", Texts.Settings.Reset, Cartoon.BLUE, 20)
	reset.Size = UDim2.fromScale(0.48, 1)
	reset.Activated:Connect(function()
		draft = SettingsRules.default()
		capturing = nil
		message = ""
		refresh()
	end)
	local done = Cartoon.button(foot, "Done", Texts.Settings.Done, Cartoon.GREEN, 20)
	done.AnchorPoint = Vector2.new(1, 0)
	done.Position = UDim2.fromScale(1, 0)
	done.Size = UDim2.fromScale(0.48, 1)

	refresh = function()
		local keyboard = UserInputService.PreferredInput == Enum.PreferredInput.KeyboardAndMouse
		for _, frame in keyRows do
			frame.Visible = keyboard
		end
		for action, b in keyButtons do
			local waiting = capturing == action
			Cartoon.setText(b, if waiting then "..." else Settings.label((draft :: any)[action]))
			Cartoon.paint(b, if waiting then Cartoon.VIOLET else Cartoon.WHITE, true)
			local label = b:FindFirstChild("Label") :: TextLabel?
			if label then
				label.TextColor3 = if waiting then Color3.new(1, 1, 1) else Cartoon.WINDOW[1]
			end
			-- Ligne en attente d'une touche : jaune.
			Cartoon.paint(keyFrames[action], if waiting then Cartoon.YELLOW else Cartoon.ROW)
		end
		hint.Visible = keyboard and (capturing ~= nil or message ~= "")
		hint.Text = if capturing then Texts.Settings.Press else message
		hint.TextColor3 = if capturing then Cartoon.YELLOW[1] else Cartoon.RED[1]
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
	done.Activated:Connect(function()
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
