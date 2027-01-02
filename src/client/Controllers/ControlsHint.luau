--!strict
-- Rappel des touches, en petit à droite de l'écran (hub et partie) : se déplacer, sauter, double saut, dash, figure,
-- emote (si une est équipée), boutique (hub), réglages, et le curseur : clic droit à la souris (caméra libre ou curseur,
-- Controllers/Camera) ; à la manette (clic du stick droit, R3), qui sert à cliquer sur les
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

local Cartoon = require(script.Parent.Cartoon)
local Equipped = require(ReplicatedStorage.Shared.Util.Equipped)
local Place = require(ReplicatedStorage.Shared.Place)
local Settings = require(script.Parent.Settings)
local Texts = require(ReplicatedStorage.Shared.Texts)

local ControlsHint = {}

local ROW_HEIGHT = 27 -- px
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
	if #Equipped.wheel(Equipped.decode(Players.LocalPlayer:GetAttribute("Equipped"))) > 0 then
		table.insert(list, { key(keys.Emote), t.Emote })
	end
	if Place == "Hub" then
		table.insert(list, { key(keys.Interact), t.Shop })
	end
	table.insert(list, { key(keys.Menu), t.Menu })
	table.insert(list, { if gamepad then "R3" else t.RightClick, t.Cursor })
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
	panel.Size = UDim2.fromOffset(WIDTH, ROW_HEIGHT * #list + 12)
	panel.BorderSizePixel = 0
	panel.BackgroundTransparency = 0.3 -- discret : il est toujours là
	panel.Parent = gui
	Cartoon.paint(panel, Cartoon.WINDOW)
	Cartoon.corner(panel, UDim.new(0, 14))
	Cartoon.outline(panel, 2.5).Transparency = 0.3

	for i, row in list do
		local y = 6 + (i - 0.5) * ROW_HEIGHT
		local key = Instance.new("Frame")
		key.AnchorPoint = Vector2.new(0.5, 0.5)
		key.AutomaticSize = Enum.AutomaticSize.X
		key.BorderSizePixel = 0
		key.Position = UDim2.fromOffset(50, y)
		key.Size = UDim2.fromOffset(0, ROW_HEIGHT - 5)
		key.Parent = panel
		Cartoon.paint(key, Cartoon.WHITE, true)
		Cartoon.corner(key, UDim.new(0, 7))
		Cartoon.outline(key, 2)
		local letter = Cartoon.label(key, "Key", row[1], 13, Cartoon.INK, 0)
		letter.TextScaled = false
		letter.TextSize = 13
		letter.AutomaticSize = Enum.AutomaticSize.X
		letter.Size = UDim2.new(0, 24, 1, -3)
		local space = Instance.new("UIPadding")
		space.PaddingLeft = UDim.new(0, 7)
		space.PaddingRight = UDim.new(0, 7)
		space.Parent = letter

		local action = Cartoon.label(panel, "Action", row[2], 15, nil, 1.5)
		action.AnchorPoint = Vector2.new(0, 0.5)
		action.Position = UDim2.fromOffset(102, y)
		action.Size = UDim2.fromOffset(WIDTH - 108, ROW_HEIGHT)
		action.TextXAlignment = Enum.TextXAlignment.Left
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
		-- Arène libre : le personnage est figé, ces touches n'y servent pas ; à la manette, il reste le curseur (R3).
		local useful = input == Enum.PreferredInput.Gamepad or ReplicatedStorage:GetAttribute("Phase") ~= "Free"
		new.Enabled = input ~= Enum.PreferredInput.Touch and useful and Settings.shown("Controls")
		new.Parent = playerGui
	end
	rebuild()
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(rebuild)
	Settings.changed.connect(rebuild)
	ReplicatedStorage:GetAttributeChangedSignal("Phase"):Connect(function()
		if ReplicatedStorage:GetAttribute("Phase") == "Free" then
			rebuild()
		end
	end)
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
