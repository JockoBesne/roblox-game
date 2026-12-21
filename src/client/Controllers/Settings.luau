--!strict
-- Réglages du joueur en vigueur (attribut Settings écrit par Systems/PlayerData, Shared/Util/Settings). Le menu qui
-- les change est Controllers/SettingsMenu.
-- - Déplacement et saut : touches posées sur les actions des scripts de contrôle de Roblox (Input Action System,
--   StarterPlayer.PlayerModule.InputContexts.CharacterContext). Il faut Workspace.PlayerScriptsUseInputActionSystem
--   sur Enabled dans la place (propriété « Comportement », réglée à la main dans Studio) ; sinon ces actions
--   n'existent pas : Settings.movable() est faux et le menu cache ces touches.
-- - Dash, figures, boutique, menu : lus par leurs modules avec Settings.inputs(action).
--   Settings.get() : réglages en vigueur (par défaut tant que la sauvegarde n'est pas chargée).
--   Settings.changed : signal, à chaque changement de l'attribut.
--   Settings.inputs(action) : touche du clavier puis bouton de la manette d'une action.
--   Settings.label(name) : texte d'une touche ou d'un bouton (nom de Enum.KeyCode) ; AZERTY : la lettre imprimée.
--   Settings.shown(name) : élément d'écran affiché (Shared/Util/Settings.shows).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local UserInputService = game:GetService("UserInputService")

local SettingsRules = require(ReplicatedStorage.Shared.Util.Settings)
local Signal = require(ReplicatedStorage.Shared.Util.Signal)
local Texts = require(ReplicatedStorage.Shared.Texts)

local Settings = {
	changed = Signal.new() :: Signal.Signal<>,
}

local player = Players.LocalPlayer
local character: Instance? = nil -- CharacterContext des scripts de Roblox, s'il existe

local function code(name: string): Enum.KeyCode
	return (Enum.KeyCode :: any)[name]
end

function Settings.get(): SettingsRules.Data
	return SettingsRules.decode(player:GetAttribute("Settings"))
end

-- Boutons de la souris : ContextActionService les veut en UserInputType.
local MOUSE: { [string]: Enum.UserInputType } = {
	MouseLeftButton = Enum.UserInputType.MouseButton1,
	MouseMiddleButton = Enum.UserInputType.MouseButton3,
}

function Settings.inputs(action: string): { any } -- Enum.KeyCode, ou Enum.UserInputType pour la souris
	local settings = Settings.get()
	local list: { any } = {}
	local key = settings.Keys[action]
	if key then
		table.insert(list, MOUSE[key] or code(key))
		if key == "LeftShift" then
			table.insert(list, Enum.KeyCode.RightShift) -- les deux Shift (sinon le droit verrouille la caméra de Roblox)
		end
	end
	local button = settings.Pad[action]
	if button then
		table.insert(list, code(button))
	end
	return list
end

function Settings.shown(name: string): boolean
	return Settings.get().Show[name] ~= false
end

function Settings.movable(): boolean
	return character ~= nil
end

-- Contexte de déplacement et de saut des scripts de Roblox, s'il existe (Controllers/Freeze le coupe).
function Settings.characterContext(): InputContext?
	return character :: InputContext?
end

local NAMES: { [string]: string } = {
	Space = Texts.Controls.Space,
	LeftShift = Texts.Controls.Shift,
	LeftControl = Texts.Controls.Ctrl,
	MouseLeftButton = Texts.Controls.Click,
	MouseMiddleButton = Texts.Controls.MiddleClick,
	ButtonA = "A",
	ButtonB = "B",
	ButtonX = "X",
	ButtonY = "Y",
	ButtonL1 = "L1",
	ButtonR1 = "R1",
	ButtonL2 = "L2",
	ButtonR2 = "R2",
	DPadUp = Texts.Controls.PadUp,
	DPadDown = Texts.Controls.PadDown,
	DPadLeft = Texts.Controls.PadLeft,
	DPadRight = Texts.Controls.PadRight,
}

function Settings.label(name: string): string
	local known = NAMES[name]
	if known then
		return known
	end
	local text = UserInputService:GetStringForKeyCode(code(name))
	return if text ~= "" and text ~= " " then text:upper() else name
end

-- Touches du déplacement et du saut sur les actions de Roblox.
local function applyCharacter()
	local context = character
	if not context then
		return
	end
	local settings = Settings.get()
	local move = context:FindFirstChild("MoveAction")
	local keyboard = move and move:FindFirstChild("KeyboardPrimaryBinding")
	if keyboard and keyboard:IsA("InputBinding") then
		keyboard.Up = code(settings.Keys.Forward)
		keyboard.Down = code(settings.Keys.Back)
		keyboard.Left = code(settings.Keys.Left)
		keyboard.Right = code(settings.Keys.Right)
	end
	local jump = context:FindFirstChild("JumpAction")
	local jumpKey = jump and jump:FindFirstChild("KeyboardBinding")
	if jumpKey and jumpKey:IsA("InputBinding") then
		jumpKey.KeyCode = code(settings.Keys.Jump)
	end
	local jumpPad = jump and jump:FindFirstChild("GamepadBinding")
	if jumpPad and jumpPad:IsA("InputBinding") then
		jumpPad.KeyCode = code(settings.Pad.Jump)
	end
end

function Settings.init()
	player:GetAttributeChangedSignal("Settings"):Connect(function()
		applyCharacter()
		Settings.changed.fire()
	end)
end

function Settings.start()
	-- Les scripts de contrôle créent leurs actions au démarrage du joueur : on les attend un peu.
	local module = StarterPlayer:WaitForChild("PlayerModule", 10)
	local contexts = module and module:WaitForChild("InputContexts", 5)
	local found = contexts and contexts:WaitForChild("CharacterContext", 5)
	if found and found:IsA("InputContext") then
		character = found
		applyCharacter()
		Settings.changed.fire() -- le menu et le rappel des touches montrent maintenant le déplacement
	end
end

return Settings
