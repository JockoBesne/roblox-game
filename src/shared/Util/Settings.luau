--!strict
-- Réglages du joueur (menu Réglages, Controllers/SettingsMenu) : touches du clavier et boutons de la manette de chaque
-- action, langue, sensibilité de la souris, volume général et de chaque famille de sons, éléments affichés à l'écran, force des effets de caméra. Règle
-- pure, client et serveur : touches permises, valeurs par défaut, nettoyage d'une valeur reçue d'un client ou lue dans
-- une sauvegarde.
-- Sauvegardés par Systems/PlayerData (attribut Settings, JSON). Testé dans tests/Cases/Settings_Test.

local HttpService = game:GetService("HttpService")

export type Data = {
	Keys: { [string]: string }, -- action (Settings.keyActions) → nom de Enum.KeyCode du clavier
	Pad: { [string]: string }, -- action (Settings.padActions) → nom de Enum.KeyCode de la manette
	Volume: number, -- volume général, 0 à 1
	Mix: { [string]: number }, -- famille de sons (Settings.mixes) → son volume, 0 à 1, multiplié par le général
	Show: { [string]: boolean }, -- élément (Settings.shows) → affiché
	Effects: string, -- Settings.effects : qualité des effets (Controllers/Quality)
	CameraFx: number, -- force des effets de caméra (dash, figures), 0 à 1
	Mouse: number, -- sensibilité de la souris, Settings.MOUSE_MIN à MOUSE_MAX (1 : celle de Roblox)
	-- Boutons tactiles déplacés ou agrandis (Controllers/TouchButtons) : action → { x, y, taille? }. x et y en tailles du
	-- bouton de saut d'origine ; taille : 1 (ou absente) pour celle d'origine.
	Touch: { [string]: { number } },
	Language: string, -- Settings.languages
}

local Settings = {}

-- Ordre d'affichage dans le menu. Interact : parler au vendeur (boutique). Menu : ouvrir les réglages.
Settings.keyActions = { "Forward", "Back", "Left", "Right", "Jump", "Dash", "Figure", "Emote", "Interact", "Menu" }
Settings.padActions = { "Jump", "Dash", "Figure", "Emote", "Interact", "Menu" }
Settings.effects = { "auto", "high", "low" } -- ordre du menu ; auto : Basse si le jeu rame (Util/Quality)
Settings.shows = { "Controls", "Combo", "Coins" }
-- Familles de sons, par groupe et dans l'ordre du menu. Quel son va dans laquelle : Controllers/Sounds.
Settings.mixes = {
	{ Name = "Mood", Mixes = { "Music", "Ambience", "Character" } },
	{ Name = "Match", Mixes = { "Combo", "Balls", "Hits", "Rounds", "Cards", "Tribune", "Scenes" } },
	{ Name = "Hub", Mixes = { "Menus", "Chests", "Training" } },
}
Settings.MAX_JSON = 2000 -- octets, remote SaveSettings : de la marge sur les réglages les plus longs (Settings_Test)
Settings.touchButtons = { "Jump", "Dash", "Figure", "Emote" }
-- Langues du menu : « auto » suit le compte Roblox, « en » est la langue de Texts, les autres ont leur fichier dans
-- Shared/Locales. Nom affiché, dans la langue elle-même : languageNames.
Settings.languages = { "auto", "en", "fr", "es", "pt", "de", "it", "ru", "zh", "ko", "ja", "ar" }
Settings.languageNames = {
	en = "English",
	fr = "Français",
	es = "Español",
	pt = "Português",
	de = "Deutsch",
	it = "Italiano",
	ru = "Русский",
	zh = "简体中文",
	ko = "한국어",
	ja = "日本語",
	ar = "العربية",
} :: { [string]: string }
local TOUCH_MAX = 30 -- tailles du bouton de saut : plus large que le plus large des écrans
Settings.TOUCH_SIZE_MIN = 0.7 -- taille d'un bouton tactile : plus petit, le doigt le rate
Settings.TOUCH_SIZE_MAX = 2
Settings.MOUSE_MIN = 0.1 -- jamais 0 : la caméra ne tournerait plus
Settings.MOUSE_MAX = 3

local DEFAULT_KEYS = {
	Forward = "W",
	Back = "S",
	Left = "A",
	Right = "D",
	Jump = "Space",
	Dash = "LeftShift",
	Figure = "E",
	Emote = "G",
	Interact = "F",
	Menu = "P",
}
local DEFAULT_PAD = {
	Jump = "ButtonA",
	Dash = "ButtonB",
	Figure = "ButtonY",
	Emote = "DPadDown",
	Interact = "ButtonX",
	Menu = "DPadUp",
}
-- Emote est arrivée après les premières sauvegardes : elle y prend la première touche libre de cette liste, sans toucher
-- à celles du joueur. Plus de choix que d'autres actions qui pourraient les occuper : il en reste toujours une.
local EMOTE_CHOICES: { [string]: { string } } = {
	Keys = { "G", "H", "J", "K", "L", "B", "N", "V", "C", "X" },
	Pad = { "DPadDown", "DPadLeft", "DPadRight" },
}

-- Noms de Enum.KeyCode, souris comprise. Les KeyCode suivent la place de la touche (W = Z sur un clavier AZERTY).
-- Interdites : le zoom de la caméra de Roblox (I, O), le clic droit (caméra libre), et tout ce qui n'est pas ici
-- (Échap, Tab, chat, console, flèches qui déplacent et tournent aussi la caméra, Retour arrière qui annule le choix).
Settings.keys = {} :: { [string]: true }
for byte = string.byte("A"), string.byte("Z") do
	local letter = string.char(byte)
	if letter ~= "I" and letter ~= "O" then
		Settings.keys[letter] = true
	end
end
for _, name in { "Zero", "One", "Two", "Three", "Four", "Five", "Six", "Seven", "Eight", "Nine" } do
	Settings.keys[name] = true
	Settings.keys["Keypad" .. name] = true
end
for _, name in
	{
		"Space",
		"LeftShift",
		"LeftControl",
		"RightControl",
		"LeftAlt",
		"RightAlt",
		"Return",
		"CapsLock",
		"Comma",
		"Period",
		"Semicolon",
		"Quote",
		"LeftBracket",
		"RightBracket",
		"Minus",
		"Equals",
		"BackSlash",
		"MouseLeftButton",
		"MouseMiddleButton",
	}
do
	Settings.keys[name] = true
end

-- Boutons de manette. Pas les sticks (déplacement, caméra), ni Start (menu Roblox), ni Select (navigation de l'écran).
Settings.buttons = {} :: { [string]: true }
for _, name in
	{
		"ButtonA",
		"ButtonB",
		"ButtonX",
		"ButtonY",
		"ButtonL1",
		"ButtonR1",
		"ButtonL2",
		"ButtonR2",
		"DPadUp",
		"DPadDown",
		"DPadLeft",
		"DPadRight",
	}
do
	Settings.buttons[name] = true
end

-- La croix sert aussi à se déplacer dans les menus à la manette : seulement pour parler, ouvrir les réglages et
-- lancer son emote, qui l'ignore dans un menu (Controllers/Freeze avale les touches du dash et des figures quand un menu
-- est ouvert).
local DPAD_ACTIONS = { Interact = true, Menu = true, Emote = true }

-- Touche permise pour cette action ? kind : "Keys" (clavier) ou "Pad" (manette).
function Settings.allowed(kind: string, action: string, key: string): boolean
	if kind == "Keys" then
		-- L'invite du vendeur ne se déclenche pas à la souris.
		return Settings.keys[key] == true and not (action == "Interact" and key:sub(1, 5) == "Mouse")
	end
	return Settings.buttons[key] == true and (key:sub(1, 4) ~= "DPad" or DPAD_ACTIONS[action] == true)
end

-- Donne `key` à `action` ; l'action qui l'avait prend l'ancienne touche (échange). Faux, sans rien changer, si
-- l'échange donnerait une touche interdite à l'autre action.
function Settings.assign(kind: string, map: { [string]: string }, action: string, key: string): boolean
	if not Settings.allowed(kind, action, key) then
		return false
	end
	for other, value in map do
		if value == key and other ~= action then
			if not Settings.allowed(kind, other, map[action]) then
				return false
			end
			map[other] = map[action]
		end
	end
	map[action] = key
	return true
end

function Settings.default(): Data
	local mix: { [string]: number } = {}
	for _, group in Settings.mixes do
		for _, name in group.Mixes do
			mix[name] = 1
		end
	end
	return {
		Keys = table.clone(DEFAULT_KEYS),
		Pad = table.clone(DEFAULT_PAD),
		Volume = 1,
		Mix = mix,
		Show = { Controls = true, Combo = true, Coins = true },
		Effects = "auto",
		CameraFx = 1,
		Mouse = 1,
		Touch = {},
		Language = "auto",
	}
end

local function between(value: unknown, min: number, max: number): boolean
	return typeof(value) == "number" and value >= min and value <= max -- faux pour NaN
end

local function freeForEmote(map: { [any]: any }, kind: string): string?
	local taken: { [any]: true } = {}
	for _, key in map do
		taken[key] = true
	end
	for _, key in EMOTE_CHOICES[kind] do
		if not taken[key] then
			return key
		end
	end
	return nil
end

-- Une table action → touche : chaque action a une touche permise, toutes différentes ; sinon `fallback`.
local function bindings(raw: unknown, kind: string, actions: { string }, fallback: { [string]: string })
	if typeof(raw) ~= "table" then
		return table.clone(fallback)
	end
	local result: { [string]: string } = {}
	local used: { [string]: true } = {}
	for _, action in actions do
		local key = (raw :: any)[action]
		if action == "Emote" and key == nil then
			key = freeForEmote(raw :: any, kind)
		end
		if typeof(key) ~= "string" or not Settings.allowed(kind, action, key) or used[key] then
			return table.clone(fallback)
		end
		result[action] = key
		used[key] = true
	end
	return result
end

-- Valeur sauvegardée, décodée ou reçue : chaque partie valide est gardée, le reste repart du défaut.
-- Les sauvegardes d'avant le menu complet ({ Dash, Figure, Volume }) gardent leurs touches du dash et des figures.
function Settings.clean(raw: unknown): Data
	local result = Settings.default()
	if typeof(raw) ~= "table" then
		return result
	end
	local t = raw :: any
	local keys = t.Keys
	if keys == nil and typeof(t.Dash) == "string" and typeof(t.Figure) == "string" then
		-- Échanges : une ancienne touche peut être devenue celle d'une nouvelle action (P : ouvrir les réglages).
		keys = table.clone(DEFAULT_KEYS)
		Settings.assign("Keys", keys, "Dash", t.Dash)
		Settings.assign("Keys", keys, "Figure", t.Figure)
	end
	result.Keys = bindings(keys, "Keys", Settings.keyActions, DEFAULT_KEYS)
	result.Pad = bindings(t.Pad, "Pad", Settings.padActions, DEFAULT_PAD)
	if between(t.Volume, 0, 1) then
		result.Volume = t.Volume
	end
	if typeof(t.Mix) == "table" then
		for name in result.Mix do
			if between(t.Mix[name], 0, 1) then
				result.Mix[name] = t.Mix[name]
			end
		end
	end
	if table.find(Settings.effects, t.Effects) then
		result.Effects = t.Effects
	end
	if between(t.CameraFx, 0, 1) then
		result.CameraFx = t.CameraFx
	end
	if between(t.Mouse, Settings.MOUSE_MIN, Settings.MOUSE_MAX) then
		result.Mouse = t.Mouse
	end
	if table.find(Settings.languages, t.Language) then
		result.Language = t.Language
	end
	if typeof(t.Touch) == "table" then
		for _, name in Settings.touchButtons do
			local v = t.Touch[name]
			if
				typeof(v) == "table"
				and between(v[1], -TOUCH_MAX, TOUCH_MAX)
				and between(v[2], -TOUCH_MAX, TOUCH_MAX)
			then
				local size = if between(v[3], Settings.TOUCH_SIZE_MIN, Settings.TOUCH_SIZE_MAX) then v[3] else nil
				result.Touch[name] = { v[1], v[2], size }
			end
		end
	end
	if typeof(t.Show) == "table" then
		for _, name in Settings.shows do
			if typeof(t.Show[name]) == "boolean" then
				result.Show[name] = t.Show[name]
			end
		end
	end
	return result
end

-- Texte JSON (attribut Settings, remote SaveSettings) ; absent ou abîmé : les réglages par défaut.
function Settings.decode(raw: unknown): Data
	if typeof(raw) ~= "string" then
		return Settings.default()
	end
	local ok, data = pcall(HttpService.JSONDecode, HttpService, raw :: string)
	return Settings.clean(if ok then data else nil)
end

return Settings
