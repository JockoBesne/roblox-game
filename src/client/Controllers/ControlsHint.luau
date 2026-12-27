--!strict
-- Rappel des touches, en petit à droite de l'écran (hub et partie) : se déplacer, sauter, double saut, dash, figure,
-- emote (si une est équipée), boutique (hub), réglages ; à la manette, aussi le curseur (clic du stick droit, R3), qui sert à cliquer sur les
-- boutons à l'écran. Caché si le joueur l'a décoché dans le menu Réglages (Settings.shown("Controls")).
-- Clavier ou manette : sur téléphone, les boutons à l'écran suffisent. Suit UserInputService.PreferredInput (un
-- joueur qui passe du clavier à la manette ou au tactile voit le rappel changer ou disparaître).
-- Les lettres viennent de Controllers/Settings.label : un clavier AZERTY voit Z Q S D, pas W A S D. Les touches sont
-- celles du menu Réglages (Controllers/SettingsMenu) : le rappel se refait quand elles changent.

local ContextActionService = game:GetService("ContextActionService")
local GamepadService = game:GetService("GamepadService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Equipped = require(ReplicatedStorage.Shared.Util.Equipped)
local Place = require(ReplicatedStorage.Shared.Place)
local Settings = require(script.Parent.Settings)
local Texts = require(ReplicatedStorage.Shared.Texts)

local ControlsHint = {}

local ROW_HEIGHT = 22 -- px
local WIDTH = 206 -- px

-- Aussi pour la fenêtre d'aide (Controllers/HelpMenu) : { touche, action }.
function ControlsHint.rows(gamepad: boolean): { { string } }
	local t = Texts.Controls
	local key = Settings.label
	local keys = if gamepad then Settings.get().Pad else Settings.get().Keys
	local move = if gamepad then t.Stick else key(keys.Forward) .. key(keys.Left) .. key(keys.Back) .. key(keys.Right)
	local list = {
		{ move, t.Move },
		{ key(keys.Jump), t.Jump },
		{ key(keys.Jump) .. " ×2", t.DoubleJump },
		{ key(keys.Dash), t.Dash },
		{ key(keys.Figure), t.Figure },
	}
	if Equipped.decode(Players.LocalPlayer:GetAttribute("Equipped")).Emotes then
		table.insert(list, { key(keys.Emote), t.Emote })
	end
	if Place == "Hub" then
		table.insert(list, { key(keys.Interact), t.Shop })
	end
	table.insert(list, { key(keys.Menu), t.Menu })
	if gamepad then
		table.insert(list, { "R3", t.Cursor })
	end
	return list
end

local function build(gamepad: boolean): ScreenGui
	local gui = Instance.new("ScreenGui")
	gui.Name = "ControlsHint"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = -1 -- sous les autres écrans (récap, cartes)

	local list = ControlsHint.rows(gamepad)
	local panel = Instance.new("Frame")
	panel.AnchorPoint = Vector2.new(1, 0.5)
	panel.Position = UDim2.new(1, -10, 0.62, 0)
	panel.Size = UDim2.fromOffset(WIDTH, ROW_HEIGHT * #list + 8)
	panel.BackgroundColor3 = Color3.fromRGB(20, 24, 40)
	panel.BackgroundTransparency = 0.45
	panel.Parent = gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = panel

	for i, row in list do
		for column = 1, 2 do
			local label = Instance.new("TextLabel")
			label.BackgroundTransparency = 1
			label.Position = UDim2.fromOffset(if column == 1 then 8 else 98, 4 + (i - 1) * ROW_HEIGHT)
			label.Size = UDim2.fromOffset(if column == 1 then 86 else WIDTH - 104, ROW_HEIGHT)
			label.Font = if column == 1 then Enum.Font.FredokaOne else Enum.Font.GothamMedium
			label.TextSize = 14
			label.TextColor3 = if column == 1 then Color3.fromRGB(255, 210, 70) else Color3.new(1, 1, 1)
			label.TextXAlignment = Enum.TextXAlignment.Left
			label.TextTruncate = Enum.TextTruncate.AtEnd
			label.Text = row[column]
			label.Parent = panel
		end
	end
	return gui
end

function ControlsHint.start()
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	local gui: ScreenGui? = nil
	local function rebuild()
		if gui then
			gui:Destroy()
		end
		local input = UserInputService.PreferredInput
		local new = build(input == Enum.PreferredInput.Gamepad)
		gui = new
		new.Enabled = input ~= Enum.PreferredInput.Touch and Settings.shown("Controls")
		new.Parent = playerGui
	end
	rebuild()
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(rebuild)
	Settings.changed.connect(rebuild)
	Players.LocalPlayer:GetAttributeChangedSignal("Equipped"):Connect(rebuild)

	-- Manette : clic du stick droit = curseur virtuel de Roblox (stick pour viser, A pour cliquer), et retour.
	-- Priorité au-dessus du blocage de Controllers/Freeze, pour s'en servir dans les menus.
	ContextActionService:BindActionAtPriority("GamepadCursor", function(_, state)
		if state == Enum.UserInputState.Begin then
			if GamepadService.GamepadCursorEnabled then
				GamepadService:DisableGamepadCursor()
			else
				GuiService.SelectedObject = nil -- sinon la croix garde un bouton sélectionné en plus du curseur
				GamepadService:EnableGamepadCursor(nil)
			end
		end
		return Enum.ContextActionResult.Sink
	end, false, Enum.ContextActionPriority.High.Value + 2, Enum.KeyCode.ButtonR3)
end

return ControlsHint
