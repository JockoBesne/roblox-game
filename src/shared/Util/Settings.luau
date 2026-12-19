--!strict
-- Réglages du joueur (menu Réglages, Controllers/Settings) : touche du dash, touche des figures, volume des effets
-- sonores. Règle pure, client et serveur : touches permises, valeurs par défaut, nettoyage d'une valeur reçue d'un
-- client ou lue dans une sauvegarde. Sauvegardés par Systems/PlayerData (attribut Settings, JSON).
-- Testé dans tests/Cases/Settings_Test.

local HttpService = game:GetService("HttpService")

export type Data = { Dash: string, Figure: string, Volume: number }

local Settings = {}

-- Noms de Enum.KeyCode. Les KeyCode suivent la place de la touche (W = Z sur un clavier AZERTY) : on interdit les
-- touches du déplacement (W A S D), de la boutique (F, Controllers/Shop) et du zoom de la caméra Roblox (I, O).
local BANNED = { W = true, A = true, S = true, D = true, F = true, I = true, O = true }
Settings.keys = {} :: { [string]: true }
for byte = string.byte("A"), string.byte("Z") do
	local letter = string.char(byte)
	if not BANNED[letter] then
		Settings.keys[letter] = true
	end
end
-- Pas les chiffres : sur un clavier AZERTY ils s'affichent & é " ' ( … et servent à la barre d'objets de Roblox.
Settings.keys.LeftShift = true
Settings.keys.LeftControl = true

function Settings.default(): Data
	return { Dash = "LeftShift", Figure = "E", Volume = 1 }
end

-- Exactement vrai pour deux touches permises et différentes et un volume entre 0 et 1 (faux pour NaN).
-- Sert aussi de validation du remote SaveSettings (Systems/Settings).
function Settings.valid(dash: unknown, figure: unknown, volume: unknown): boolean
	return typeof(dash) == "string"
		and typeof(figure) == "string"
		and Settings.keys[dash :: string] == true
		and Settings.keys[figure :: string] == true
		and dash ~= figure
		and typeof(volume) == "number"
		and (volume :: number) >= 0
		and (volume :: number) <= 1
end

-- Valeur sauvegardée ou décodée : gardée si valide, sinon les réglages par défaut.
function Settings.clean(raw: unknown): Data
	if typeof(raw) == "table" then
		local t = raw :: any
		if Settings.valid(t.Dash, t.Figure, t.Volume) then
			return { Dash = t.Dash, Figure = t.Figure, Volume = t.Volume }
		end
	end
	return Settings.default()
end

-- Attribut Settings d'un joueur (JSON) ; absent ou abîmé : les réglages par défaut.
function Settings.decode(raw: unknown): Data
	if typeof(raw) ~= "string" then
		return Settings.default()
	end
	local ok, data = pcall(HttpService.JSONDecode, HttpService, raw :: string)
	return Settings.clean(if ok then data else nil)
end

return Settings
