--!strict
-- Réglages du joueur en vigueur (attribut Settings écrit par Systems/PlayerData, Shared/Util/Settings) : touches du
-- dash et des figures, volume des effets. Le menu qui les change est Controllers/SettingsMenu.
--   Settings.get() : réglages en vigueur (par défaut tant que la sauvegarde n'est pas chargée).
--   Settings.changed : signal, à chaque changement de l'attribut.
--   Settings.inputs(action) : touches d'une action, clavier puis manette (Controllers/Dash, Figures, Freeze).
--   Settings.label(name) : texte d'une touche (nom de Enum.KeyCode) ; sur un clavier AZERTY, la lettre imprimée.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local SettingsRules = require(ReplicatedStorage.Shared.Util.Settings)
local Signal = require(ReplicatedStorage.Shared.Util.Signal)
local Texts = require(ReplicatedStorage.Shared.Texts)

local Settings = {
	changed = Signal.new() :: Signal.Signal<>,
}

local player = Players.LocalPlayer

function Settings.get(): SettingsRules.Data
	return SettingsRules.decode(player:GetAttribute("Settings"))
end

function Settings.inputs(action: "Dash" | "Figure"): { Enum.KeyCode }
	local settings = Settings.get()
	local key = if action == "Dash" then settings.Dash else settings.Figure
	local list = { (Enum.KeyCode :: any)[key], if action == "Dash" then Enum.KeyCode.ButtonB else Enum.KeyCode.ButtonY }
	if key == "LeftShift" then
		table.insert(list, Enum.KeyCode.RightShift) -- les deux Shift (sinon le droit verrouille la caméra de Roblox)
	end
	return list
end

local NAMES: { [string]: string } = { LeftShift = Texts.Controls.Shift, LeftControl = Texts.Controls.Ctrl }

function Settings.label(name: string): string
	local known = NAMES[name]
	if known then
		return known
	end
	local text = UserInputService:GetStringForKeyCode((Enum.KeyCode :: any)[name])
	return if text ~= "" and text ~= " " then text:upper() else name
end

function Settings.init()
	player:GetAttributeChangedSignal("Settings"):Connect(function()
		Settings.changed.fire()
	end)
end

return Settings
