--!strict
-- Rappel des touches, en petit à droite de l'écran (hub et partie) : se déplacer, sauter, double saut, dash, figure,
-- boutique (hub), réglages. Caché si le joueur l'a décoché dans le menu Réglages (Settings.shown("Controls")).
-- Clavier et souris seulement : sur téléphone, les boutons à l'écran suffisent ; à la manette, pas de rappel pour
-- l'instant. Suit UserInputService.PreferredInput (un joueur qui passe du clavier au tactile le voit disparaître).
-- Les lettres viennent de Controllers/Settings.label : un clavier AZERTY voit Z Q S D, pas W A S D. Les touches sont
-- celles du menu Réglages (Controllers/SettingsMenu) : le rappel se refait quand elles changent.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Place = require(ReplicatedStorage.Shared.Place)
local Settings = require(script.Parent.Settings)
local Texts = require(ReplicatedStorage.Shared.Texts)

local ControlsHint = {}

local ROW_HEIGHT = 22 -- px
local WIDTH = 190 -- px

local function rows(): { { string } }
	local t = Texts.Controls
	local mouseFigure = UserInputService.MouseEnabled and not UserInputService.TouchEnabled
	local key = Settings.label
	local keys = Settings.get().Keys
	local move = key(keys.Forward) .. key(keys.Left) .. key(keys.Back) .. key(keys.Right)
	local list = {
		{ move, t.Move },
		{ key(keys.Jump), t.Jump },
		{ key(keys.Jump) .. " ×2", t.DoubleJump },
		{ key(keys.Dash), t.Dash },
		-- Même règle que Controllers/Figures : le clic gauche ne lance une figure qu'avec une souris, sans écran tactile.
		{ key(keys.Figure) .. (if mouseFigure then " / " .. t.Click else ""), t.Figure },
	}
	if Place == "Hub" then
		table.insert(list, { key(keys.Interact), t.Shop })
	end
	table.insert(list, { key(keys.Menu), t.Menu })
	return list
end

local function build(): ScreenGui
	local gui = Instance.new("ScreenGui")
	gui.Name = "ControlsHint"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = -1 -- sous les autres écrans (récap, cartes)

	local list = rows()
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
			label.Position = UDim2.fromOffset(if column == 1 then 8 else 82, 4 + (i - 1) * ROW_HEIGHT)
			label.Size = UDim2.fromOffset(if column == 1 then 70 else WIDTH - 88, ROW_HEIGHT)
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
	local function refresh()
		if gui then
			gui.Enabled = UserInputService.PreferredInput == Enum.PreferredInput.KeyboardAndMouse
				and Settings.shown("Controls")
		end
	end
	local function rebuild()
		if gui then
			gui:Destroy()
		end
		local new = build()
		gui = new
		refresh()
		new.Parent = playerGui
	end
	rebuild()
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(refresh)
	Settings.changed.connect(rebuild)
end

return ControlsHint
