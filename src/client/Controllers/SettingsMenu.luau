--!strict
-- Menu Réglages (style cartoon, Controllers/Cartoon), hub et partie, en trois onglets :
-- - CONTRÔLES : touche du clavier (clavier et souris) ou bouton de la manette (manette) de chaque action. Clic dessus,
--   puis appui sur la nouvelle ; au clavier, Retour arrière annule (Échap ouvre le menu de Roblox) ; à la manette,
--   le bouton actuel annule. Une touche déjà prise par une autre action s'échange avec elle. Caché sur téléphone
--   (les boutons à l'écran ne se changent pas). Au clavier, d'abord la sensibilité de la souris.
-- - AFFICHAGE : langue (liste déroulante ; au hub, le choix ferme le menu et le jeu redémarre, Server/Systems/Settings),
--   éléments d'écran affichés ou non (Shared/Util/Settings.shows), qualité des effets
--   (Controllers/Quality, tout de suite), force des effets de caméra.
-- - SON : volume général, puis celui de chaque famille de sons (Shared/Util/Settings.mixes) : on entend un exemple à
--   chaque changement ; toucher le pourcentage coupe la famille, ou la remet comme avant.
-- Ouverture : roue dentée en haut à droite, collée aux pièces, ou la touche « Ouvrir les réglages » (P, croix haut).
-- Les changements partent au serveur à la fermeture (SaveSettings, Systems/Settings) et reviennent par l'attribut
-- Settings (Controllers/Settings). Menu ouvert : le joueur ne bouge plus (Freeze) ; à la manette, B le ferme.

local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Badge = require(script.Parent.Badge)
local Cartoon = require(script.Parent.Cartoon)
local Freeze = require(script.Parent.Freeze)
local HubButtons = require(script.Parent.HubButtons)
local Juice = require(script.Parent.Juice)
local Net = require(ReplicatedStorage.Shared.Net)
local Place = require(ReplicatedStorage.Shared.Place)
local Quality = require(script.Parent.Quality)
local Settings = require(script.Parent.Settings)
local Sounds = require(script.Parent.Sounds)
local TouchButtons = require(script.Parent.TouchButtons)
local SettingsRules = require(ReplicatedStorage.Shared.Util.Settings)
local Texts = require(ReplicatedStorage.Shared.Texts)

local SettingsMenu = {}

-- Colle la roue dentée à gauche des pièces (Coins de Controllers/HUD en partie, de Controllers/Wallet au hub), dont
-- la largeur change, sur la ligne des boutons de Roblox ; au bord de l'écran si les pièces sont masquées.
local function stickToCoins(open: GuiObject, gui: ScreenGui, screen: ScreenGui, coins: GuiObject)
	local function place()
		local right = if screen.Enabled then coins.AbsolutePosition.X - gui.AbsolutePosition.X else gui.AbsoluteSize.X
		open.Position = UDim2.fromOffset(right - 24, -GuiService.TopbarInset.Height / 2)
	end
	place()
	coins:GetPropertyChangedSignal("AbsolutePosition"):Connect(place)
	screen:GetPropertyChangedSignal("Enabled"):Connect(place)
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(place)
	GuiService:GetPropertyChangedSignal("TopbarInset"):Connect(place)
end

local T = Texts.Settings
local ROW = 50 -- px : assez haut pour un doigt
local HEADER = 64 -- px : bandeau jaune
local ICON = "rbxasset://textures/ui/Settings/MenuBarIcons/GameSettingsTab.png"
local TOGGLE = "SettingsToggle"
local STEP = 0.1 -- volume, sensibilité de la souris
local FX_STEP = 0.25 -- effets de caméra
-- Boutons de la souris que l'on peut choisir (nom de Enum.KeyCode, Shared/Util/Settings) ; le droit, refusé
-- là-bas, ouvre la caméra libre.
local MOUSE: { [Enum.UserInputType]: string } = {
	[Enum.UserInputType.MouseButton1] = "MouseLeftButton",
	[Enum.UserInputType.MouseButton2] = "MouseRightButton",
	[Enum.UserInputType.MouseButton3] = "MouseMiddleButton",
}
local RESTART_DELAY = 0.6 -- s : le relâchement du clic qui vient d'être choisi ne relance pas une capture
local CAPTURE_DELAY = 0.2 -- s : l'appui qui lance la capture n'est pas pris pour la nouvelle touche
local SAVING = 2 -- s, temps laissé à une sauvegarde pour revenir du serveur
local LANGUAGE_ROW = 42 -- px : un choix de la liste des langues
local DIM = 0.55 -- transparence d'un onglet inactif
local TAB_COLORS: { [string]: Cartoon.Pair } =
	{ Controls = Cartoon.BLUE, Display = Cartoon.GREEN, Sound = Cartoon.VIOLET }

type Capture = { kind: "Keys" | "Pad", action: string, since: number }

-- Texte cartoon (Fredoka) ; contour foncé pour les titres et libellés, aucun pour les petites notes.
local function label(value: string, size: number, color: Color3?, stroke: number?): TextLabel
	local t = Instance.new("TextLabel")
	t.Text = value
	t.FontFace = Cartoon.FONT
	t.TextSize = size
	t.TextColor3 = color or Color3.new(1, 1, 1)
	t.BackgroundTransparency = 1
	t.TextWrapped = true
	if stroke and stroke > 0 then
		local edge = Instance.new("UIStroke")
		edge.Color = Cartoon.INK
		edge.Thickness = stroke
		edge.Parent = t
	end
	return t
end

local function button(parent: Instance, name: string, value: string, pair: Cartoon.Pair, width: number): TextButton
	local b = Cartoon.button(parent, name, value, pair, 18)
	b.Size = UDim2.fromOffset(width, ROW - 12)
	return b
end

-- Texte foncé sans contour (capsule de touche blanche), ou blanc contouré.
local function dark(b: GuiObject, on: boolean)
	local text = b:FindFirstChild("Label")
	if text and text:IsA("TextLabel") then
		text.TextColor3 = if on then Cartoon.WINDOW[1] else Color3.new(1, 1, 1)
		local line = text:FindFirstChildOfClass("UIStroke")
		if line then
			line.Enabled = not on
		end
	end
end

-- Ligne : panneau violet, libellé à gauche, contrôles alignés à droite par un UIListLayout horizontal.
local function row(parent: Instance, order: number, name: string, text: string): Frame
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.BorderSizePixel = 0
	frame.Size = UDim2.new(1, 0, 0, ROW)
	frame.LayoutOrder = order
	frame.Parent = parent
	Cartoon.paint(frame, Cartoon.ROW)
	Cartoon.corner(frame, UDim.new(0, 12))
	Cartoon.outline(frame, 2.5)
	local caption = label(text, 18, nil, 1.5)
	caption.Position = UDim2.fromOffset(14, 0)
	caption.Size = UDim2.new(0.5, -14, 1, 0)
	caption.TextXAlignment = Enum.TextXAlignment.Left
	caption.Parent = frame
	local controls = Instance.new("Frame")
	controls.Name = "Controls"
	controls.BackgroundTransparency = 1
	controls.AnchorPoint = Vector2.new(1, 0)
	controls.Position = UDim2.new(1, -10, 0, 0)
	controls.Size = UDim2.new(0.5, -10, 1, 0)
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

	local open = Instance.new("TextButton")
	open.Name = "Open"
	open.Text = ""
	open.AnchorPoint = Vector2.new(0.5, 0.5)
	open.Position = UDim2.new(1, -24, 0, -29) -- en attendant les pièces (stickToCoins)
	open.Size = UDim2.fromOffset(38, 38) -- 44 avec le contour, comme les pièces
	open.BorderSizePixel = 0
	open.Parent = gui
	Cartoon.corner(open, UDim.new(0.25, 0))
	Cartoon.outline(open, 3)
	Cartoon.glass(open)
	Cartoon.paint(open, Cartoon.BLUE, true)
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
	backdrop.Selectable = false
	backdrop.BackgroundTransparency = 0.45
	backdrop.BackgroundColor3 = Color3.fromHex("0b0820")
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
	window.Size = UDim2.fromScale(0.94, 0.96)
	window.BorderSizePixel = 0
	window.Visible = false
	window.Parent = gui
	local animate = Juice.window(window, backdrop)
	local opened = false -- pendant la fermeture, window.Visible reste vrai
	Cartoon.paint(window, Cartoon.WINDOW)
	Cartoon.corner(window, UDim.new(0, 20))
	Cartoon.outline(window, 4)
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(560, 640)
	limit.Parent = window

	-- Bandeau jaune ; le bouton fermer rouge dépasse du coin.
	local header = Instance.new("Frame")
	header.Name = "Header"
	header.BorderSizePixel = 0
	header.Size = UDim2.new(1, 0, 0, HEADER)
	header.Parent = window
	local yellow = Cartoon.YELLOW
	Cartoon.paint(header, yellow)
	Cartoon.corner(header, UDim.new(0, 20)) -- même rayon que la fenêtre
	local square = Instance.new("Frame") -- moitié basse sans coins arrondis
	square.Name = "Square"
	square.BorderSizePixel = 0
	square.Position = UDim2.fromScale(0, 0.5)
	square.Size = UDim2.fromScale(1, 0.5)
	square.Parent = header
	Cartoon.paint(square, { yellow[1]:Lerp(yellow[2], 0.5), yellow[2] })
	local headerLine = Instance.new("Frame")
	headerLine.Name = "Line"
	headerLine.BorderSizePixel = 0
	headerLine.BackgroundColor3 = Cartoon.INK
	headerLine.AnchorPoint = Vector2.new(0, 1)
	headerLine.Position = UDim2.fromScale(0, 1)
	headerLine.Size = UDim2.new(1, 0, 0, 3)
	headerLine.Parent = header
	local title = label(T.Title .. Texts.TitleMark, 32, nil, 3)
	title.Rotation = -2 -- comme Cartoon.title
	title.Position = UDim2.fromOffset(20, 12)
	title.Size = UDim2.new(1, -90, 1, -24)
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.Parent = header
	local close = Cartoon.button(header, "Close", "X", Cartoon.RED, 26)
	close.AnchorPoint = Vector2.new(0.5, 0.5)
	close.Position = UDim2.new(1, -8, 0, 8)
	close.Size = UDim2.fromOffset(46, 46)
	close.Modal = true -- libère la souris (caméra libre, première personne) tant que le menu est ouvert

	-- Contenu sous le bandeau.
	local content = Instance.new("Frame")
	content.Name = "Content"
	content.BackgroundTransparency = 1
	content.Position = UDim2.fromOffset(0, HEADER)
	content.Size = UDim2.new(1, 0, 1, -HEADER)
	content.Parent = window
	local padding = Instance.new("UIPadding")
	padding.PaddingTop = UDim.new(0, 12)
	padding.PaddingBottom = UDim.new(0, 14)
	padding.PaddingLeft = UDim.new(0, 16)
	padding.PaddingRight = UDim.new(0, 16)
	padding.Parent = content

	local tabsFrame = Instance.new("Frame")
	tabsFrame.Name = "Tabs"
	tabsFrame.BackgroundTransparency = 1
	tabsFrame.Size = UDim2.new(1, 0, 0, ROW - 6)
	tabsFrame.Parent = content
	local tabsLayout = Instance.new("UIListLayout")
	tabsLayout.FillDirection = Enum.FillDirection.Horizontal
	tabsLayout.SortOrder = Enum.SortOrder.LayoutOrder
	tabsLayout.Padding = UDim.new(0, 8)
	tabsLayout.Parent = tabsFrame

	local body = Instance.new("ScrollingFrame")
	body.Name = "Body"
	body.BackgroundTransparency = 1
	body.BorderSizePixel = 0
	body.Position = UDim2.fromOffset(0, ROW + 6)
	body.Size = UDim2.new(1, 0, 1, -(ROW + 6))
	body.AutomaticCanvasSize = Enum.AutomaticSize.Y
	body.CanvasSize = UDim2.new()
	body.ScrollBarThickness = 6
	body.ScrollBarImageColor3 = Cartoon.YELLOW[1]
	local inner = Instance.new("UIPadding")
	inner.PaddingTop = UDim.new(0, 3) -- les contours des lignes ne sont pas coupés
	inner.PaddingLeft = UDim.new(0, 3)
	inner.PaddingRight = UDim.new(0, 14) -- les boutons ne passent pas sous la barre de défilement
	inner.PaddingBottom = UDim.new(0, 34) -- en bas de la liste, « Par défaut » reste au-dessus de la ligne d'aide
	inner.Parent = body
	body.ScrollingDirection = Enum.ScrollingDirection.Y
	body.Selectable = false
	body.Parent = content

	local hint = label("", 15)
	hint.Name = "Hint"
	hint.AnchorPoint = Vector2.new(0, 1)
	hint.Position = UDim2.fromScale(0, 1)
	hint.Size = UDim2.new(1, 0, 0, 30)
	hint.BackgroundTransparency = 0 -- posée sur le bas de la liste, seulement quand elle a quelque chose à dire
	hint.BackgroundColor3 = Cartoon.WINDOW[1]
	hint.ZIndex = 5
	hint.Visible = false
	hint.Parent = content
	-- « Par défaut » en fin de liste : sur un téléphone en paysage, toute la hauteur reste à la liste.
	local reset = Cartoon.button(body, "Reset", T.Reset, Cartoon.BLUE, 22)
	reset.Size = UDim2.new(1, 0, 0, ROW - 4)
	reset.LayoutOrder = 1000

	local draft = Settings.get()
	local tab = "Controls" -- "Controls", "Display" ou "Sound"
	local capture: Capture? = nil
	local capturedAt = 0 -- os.clock() de la fin de la dernière capture
	local message = ""
	local refresh: () -> () = function() end -- définie plus bas
	local editButtons: () -> () = function() end -- idem
	local saveLanguage: () -> () = function() end -- idem
	local listing = false -- liste des langues dépliée

	local function startCapture(kind: "Keys" | "Pad", action: string)
		if os.clock() - capturedAt < RESTART_DELAY then
			return -- l'appui qui vient de choisir la touche (A à la manette, clic) ne relance pas une capture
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

	local kept: { [string]: number } = {} -- ligne coupée → son volume d'avant, à remettre
	local function stepper(
		order: number,
		name: string,
		text: string,
		value: number,
		step: number,
		set: (number) -> (),
		min: number?,
		max: number?,
		mutes: boolean? -- le pourcentage est un bouton : couper, remettre
	)
		local controls = row(body, order, name, text)
		local minus = button(controls, "Down", "-", Cartoon.BLUE, 42)
		minus.LayoutOrder = 1
		local toggle = if mutes then button(controls, "Mute", "", Cartoon.VIOLET, 76) else nil
		local shown = if toggle
			then toggle:FindFirstChild("Label") :: TextLabel
			else label("", 20, Cartoon.YELLOW[1], 1.5)
		if toggle then
			toggle.LayoutOrder = 2
		else
			shown.Size = UDim2.fromOffset(70, ROW - 12)
			shown.LayoutOrder = 2
			shown.Parent = controls
		end
		-- Sur place, sans refaire la liste : elle est longue, et on appuie souvent de suite.
		local function show()
			shown.Text = if toggle and value == 0 then T.Off else `{math.round(value * 100)}%`
			if toggle then
				Cartoon.paint(toggle, if value == 0 then Cartoon.GREY else Cartoon.VIOLET, true)
			end
		end
		show()
		if toggle then
			toggle.Activated:Connect(function()
				if not opened then
					return -- fenêtre en train de se fermer : déjà sauvegardé
				end
				if value > 0 then
					kept[name] = value
					value = 0
				else
					value = kept[name] or 1
				end
				set(value)
				show()
			end)
		end
		local plus = button(controls, "Up", "+", Cartoon.BLUE, 42)
		plus.LayoutOrder = 3
		for b, sign in { [minus] = -1, [plus] = 1 } do
			b.Activated:Connect(function()
				if not opened then
					return
				end
				local next = math.clamp(math.round((value + sign * step) / step) * step, min or 0, max or 1)
				value = math.round(next * 100) / 100 -- 0,3 et non 0,30000000000000004
				set(value)
				show()
			end)
		end
	end

	local function controlsRows(order: number): number
		if UserInputService.PreferredInput == Enum.PreferredInput.Touch then
			local move = Cartoon.button(body, "MoveButtons", T.MoveButtons, Cartoon.GREEN, 22)
			move.Size = UDim2.new(1, 0, 0, ROW - 4)
			move.LayoutOrder = order + 1
			move.Activated:Connect(function()
				editButtons()
			end)
			return order + 1
		end
		local gamepad = UserInputService.PreferredInput == Enum.PreferredInput.Gamepad
		local kind: "Keys" | "Pad" = if gamepad then "Pad" else "Keys"
		local actions: { string } = if gamepad then SettingsRules.padActions else SettingsRules.keyActions
		if not gamepad then -- en tête de liste : visible sans défiler
			stepper(order, "Mouse", T.Mouse, draft.Mouse, STEP, function(v)
				draft.Mouse = v
			end, SettingsRules.MOUSE_MIN, SettingsRules.MOUSE_MAX)
			order += 1
		end
		local section = label(if gamepad then T.Gamepad else T.Keyboard, 20, Cartoon.YELLOW[1], 2)
		section.Size = UDim2.new(1, 0, 0, 30)
		section.TextXAlignment = Enum.TextXAlignment.Left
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
				-- Capsule blanche ; en attente d'une touche : violette, et la ligne devient jaune.
				local b = button(
					controls,
					"Bind",
					if waiting then "..." else Settings.label(draft[kind][action]),
					if waiting then Cartoon.VIOLET else Cartoon.WHITE,
					150
				)
				dark(b, not waiting)
				local holder = controls.Parent
				if waiting and holder and holder:IsA("Frame") then
					Cartoon.paint(holder, Cartoon.YELLOW)
				end
				b.Activated:Connect(function()
					startCapture(kind, action)
				end)
			end
		end
		if not Settings.movable() then
			order += 1
			local note = label(T.NoMove, 14, Cartoon.MUTED)
			note.Size = UDim2.new(1, 0, 0, 36)
			note.LayoutOrder = order
			note.Parent = body
		end
		return order
	end

	local function displayRows(order: number)
		order += 1
		local function languageName(language: string): string
			return SettingsRules.languageNames[language] or T.LanguageAuto
		end
		local pick = button(
			row(body, order, "Language", T.Language),
			"Pick",
			`{languageName(draft.Language)}  {if listing then "▲" else "▼"}`,
			Cartoon.BLUE,
			160
		)
		local picked = pick:FindFirstChild("Label") :: TextLabel
		picked.FontFace = Cartoon.fontFor(picked.Text)
		pick.Activated:Connect(function()
			listing = not listing
			refresh()
			-- Téléphone : la liste dépliée remonte en haut, sinon on n'en verrait qu'une ligne.
			local short = body.AbsoluteSize.Y < 5 * LANGUAGE_ROW
			task.defer(function() -- hauteur de la liste connue seulement après la mise en page
				body.CanvasPosition = Vector2.new(0, if listing and short then ROW + 8 else 0)
			end)
		end)
		if listing then
			order += 1
			local list = Instance.new("Frame")
			list.Name = "Languages"
			list.BackgroundTransparency = 1
			list.AutomaticSize = Enum.AutomaticSize.Y
			list.Size = UDim2.fromScale(1, 0)
			list.LayoutOrder = order
			list.Parent = body
			local grid = Instance.new("UIGridLayout")
			grid.CellSize = UDim2.new(1 / 3, -6, 0, LANGUAGE_ROW) -- 3 colonnes : presque tout tient sur un téléphone
			grid.CellPadding = UDim2.fromOffset(8, 8)
			grid.SortOrder = Enum.SortOrder.LayoutOrder
			grid.Parent = list
			for i, language in SettingsRules.languages do
				local current = language == draft.Language
				local pair = if current then Cartoon.GREEN else Cartoon.VIOLET
				local choice = Cartoon.button(list, language, languageName(language), pair, 20)
				choice.LayoutOrder = i
				local name = choice:FindFirstChild("Label") :: TextLabel
				name.FontFace = Cartoon.fontFor(name.Text) -- chaque langue dans son écriture
				choice.Activated:Connect(function()
					listing = false
					draft.Language = language
					if Place == "Hub" then
						saveLanguage() -- le serveur redémarre le jeu, si ce n'est pas déjà la langue à l'écran
						return
					end
					refresh()
					local again = body:FindFirstChild("Pick", true)
					if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad and again then
						GuiService.SelectedObject = again :: GuiObject
					end
				end)
			end
		end
		order += 1
		local note = label(if Place == "Hub" then T.LanguageNote else T.LanguageNoteMatch, 14, Cartoon.MUTED)
		note.Size = UDim2.new(1, 0, 0, 20)
		note.LayoutOrder = order
		note.Parent = body
		order += 1
		local effects = row(body, order, "Effects", T.Effects)
		for i, mode in SettingsRules.effects do
			local pair = if mode == draft.Effects then Cartoon.GREEN else Cartoon.GREY
			local b = button(effects, mode, (T.EffectsModes :: any)[mode], pair, 72)
			b.LayoutOrder = i
			b.Activated:Connect(function()
				if not opened then
					return -- fenêtre en train de se fermer : déjà sauvegardé
				end
				draft.Effects = mode
				Quality.preview(mode)
				refresh()
			end)
		end
		local touch = UserInputService.PreferredInput == Enum.PreferredInput.Touch
		for _, name in SettingsRules.shows do
			if name == "Controls" and touch then
				continue -- le rappel des touches n'existe pas sur téléphone
			end
			order += 1
			local controls = row(body, order, "Show" .. name, (T.Shows :: any)[name])
			local on = draft.Show[name]
			local b =
				button(controls, "Toggle", if on then T.On else T.Off, if on then Cartoon.GREEN else Cartoon.GREY, 96)
			b.Activated:Connect(function()
				draft.Show[name] = not draft.Show[name]
				refresh()
			end)
		end
		stepper(order + 1, "CameraFx", T.CameraFx, draft.CameraFx, FX_STEP, function(v)
			draft.CameraFx = v
		end)
	end

	local function soundRows()
		stepper(1, "Volume", T.Volume, draft.Volume, STEP, function(v)
			draft.Volume = v
			Sounds.preview(draft, "Combo")
		end, 0, 1, true)
		local order = 1
		for _, group in SettingsRules.mixes do
			order += 1
			local section = label((T.MixGroups :: any)[group.Name], 20, Cartoon.YELLOW[1], 2)
			section.Name = "Group" .. group.Name
			section.Size = UDim2.new(1, 0, 0, 30)
			section.TextXAlignment = Enum.TextXAlignment.Left
			section.LayoutOrder = order
			section.Parent = body
			for _, mix in group.Mixes do
				order += 1
				stepper(order, "Mix" .. mix, (T.Mixes :: any)[mix], draft.Mix[mix], STEP, function(v)
					draft.Mix[mix] = v
					Sounds.preview(draft, mix)
				end, 0, 1, true)
			end
		end
	end

	local tabButtons: { [string]: TextButton } = {}
	for i, name in { "Controls", "Display", "Sound" } do
		local b = Cartoon.button(tabsFrame, name, (T.Tabs :: any)[name], TAB_COLORS[name], 20)
		Juice.sound(b, "UiTab")
		Cartoon.withIcon(
			b,
			if name == "Controls"
				then HubButtons.icon(b, "Keys")
				else Badge.icon(b, if name == "Display" then "Screen" else "Speaker")
		)
		b.LayoutOrder = i
		b.Size = UDim2.new(1 / 3, -6, 1, 0)
		b.Activated:Connect(function()
			tab = name
			capture = nil
			listing = false
			message = ""
			refresh()
		end)
		tabButtons[name] = b
	end

	refresh = function()
		for name, b in tabButtons do -- onglet actif : plein et un peu penché ; les autres plus pâles
			local active = name == tab
			local paint = b:FindFirstChild("Paint")
			if paint and paint:IsA("UIGradient") then
				paint.Transparency = NumberSequence.new(if active then 0 else DIM)
				local glass = b:FindFirstChild("Glass")
				if glass then
					glass:SetAttribute("Dull", not active)
				end
			end
			b.Rotation = if active then -2 else 0
		end

		-- Garde la sélection de la manette sur le même bouton après la reconstruction.
		local selected = GuiService.SelectedObject
		local selectedPath = if selected and selected:IsDescendantOf(body) then selected:GetFullName() else nil
		for _, child in body:GetChildren() do
			if child ~= inner and child ~= reset then -- la marge intérieure et « Par défaut » restent
				child:Destroy()
			end
		end
		local layout = Instance.new("UIListLayout")
		layout.SortOrder = Enum.SortOrder.LayoutOrder
		layout.Padding = UDim.new(0, 8)
		layout.Parent = body
		if tab == "Controls" then
			controlsRows(0)
		elseif tab == "Display" then
			displayRows(0)
		else
			soundRows()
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
			hint.TextColor3 = Cartoon.YELLOW[1]
		else
			hint.Text = message
			hint.TextColor3 = Cartoon.RED[1]
		end
		hint.Visible = hint.Text ~= ""
	end

	reset.Activated:Connect(function()
		if not opened then
			return
		end
		local language = draft.Language
		draft = SettingsRules.default()
		draft.Language = language -- sinon « Par défaut » redémarrerait le jeu
		Sounds.preview(draft)
		Quality.preview(draft.Effects)
		capture = nil
		message = ""
		refresh()
	end)

	local release: (() -> ())? = nil
	local sentAt = -math.huge -- os.clock() de la dernière sauvegarde envoyée
	local editing = false -- boutons en cours de déplacement : la touche Réglages ne fait rien
	local function setOpen(visible: boolean, save: boolean?)
		if editing or opened == visible then
			return
		end
		if visible and player:GetAttribute("Settings") == nil then
			return -- sauvegarde pas encore chargée : fermer le menu l'écraserait avec les réglages par défaut
		end
		opened = visible
		animate(visible)
		open.Visible = not visible
		gui.DisplayOrder = if visible then 14 else 11 -- ouverte, elle couvre les boutons des autres menus
		capture = nil
		message = ""
		if visible then
			if os.clock() - sentAt > SAVING then -- sinon l'attribut n'est peut-être pas revenu : garder ce qu'on a envoyé
				draft = Settings.get()
			end
			listing = false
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
			if save or not same(draft, Settings.get()) then
				sentAt = os.clock()
				Net.fireServer("SaveSettings", HttpService:JSONEncode(draft))
			end
		end
	end
	saveLanguage = function() -- envoyée même inchangée : c'est aussi le nouvel essai d'un redémarrage raté
		setOpen(false, true)
	end
	Juice.button(open)
	open.Activated:Connect(function()
		setOpen(true)
	end)
	-- Téléphone : la fenêtre s'efface le temps de placer les boutons, puis le menu se ferme et sauvegarde.
	editButtons = function()
		if not opened then
			return -- fenêtre en train de se fermer
		end
		editing = true
		window.Visible = false
		backdrop.Visible = false
		TouchButtons.edit(draft.Touch, function(touch)
			editing = false
			draft.Touch = touch
			window.Visible = true
			setOpen(false)
		end)
	end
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
			if opened and input.KeyCode.Name:sub(1, 4) == "DPad" then
				return Enum.ContextActionResult.Pass -- menu ouvert : la croix navigue, B ferme
			end
			if state == Enum.UserInputState.Begin then
				setOpen(not opened)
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
			local mouse = MOUSE[input.UserInputType]
			if mouse then
				name = mouse
			elseif input.UserInputType ~= Enum.UserInputType.Keyboard then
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
		if opened then
			refresh()
		end
	end)
	Settings.changed.connect(function()
		if opened then
			refresh() -- les touches du déplacement apparaissent quand les scripts de Roblox sont prêts
			task.defer(Sounds.preview, draft) -- après Sounds, qui remet les volumes sauvegardés au même signal
		end
	end)

	refresh()
	local playerGui = player:WaitForChild("PlayerGui")
	gui.Parent = playerGui
	-- math.huge : en partie, le HUD n'arrive qu'à la première phase.
	local screen = playerGui:WaitForChild(if Place == "Hub" then "Wallet" else "HUD", math.huge) :: ScreenGui
	stickToCoins(open, gui, screen, screen:WaitForChild("Coins") :: GuiObject)
end

return SettingsMenu
