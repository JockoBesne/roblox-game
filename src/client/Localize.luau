--!strict
-- Met les textes du jeu (Shared/TextSources) dans la langue du joueur, avant le chargement des contrôleurs (certains les lisent au require).
-- Langue : le choix du menu Réglages, sinon celle du compte Roblox. Une langue qui a son fichier (Shared/Locales)
-- vient de lui ; les autres, de la table de traduction du jeu sur le site Roblox.
-- Dans Studio, l'attribut PseudoLocale de Workspace (long, ar, ja, th) affiche de fausses traductions.
-- Un changement de langue prend effet au prochain chargement : au hub, le serveur y renvoie le joueur aussitôt
-- (Server/Systems/Settings) ; en partie, à son retour au hub.
local LocalizationService = game:GetService("LocalizationService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TeleportService = game:GetService("TeleportService")

local Localization = require(ReplicatedStorage.Shared.Util.Localization)
local Settings = require(ReplicatedStorage.Shared.Util.Settings)
local TextSources = require(ReplicatedStorage.Shared.TextSources)

local MEMORY = "Language" -- retenu d'une place à l'autre : pas de sauvegarde à attendre en arrivant
local WAIT = 5 -- s : sauvegarde plus lente que ça, le jeu démarre dans la langue du compte

local function chosen(player: Player): string
	local function saved(): string
		return Settings.decode(player:GetAttribute("Settings")).Language
	end
	local function remember()
		TeleportService:SetTeleportSetting(MEMORY, saved())
	end
	player:GetAttributeChangedSignal("Settings"):Connect(remember)
	if player:GetAttribute("Settings") == nil then
		local known = TeleportService:GetTeleportSetting(MEMORY)
		if type(known) == "string" then
			return known
		end
	end
	local limit = os.clock() + WAIT
	while player:GetAttribute("Settings") == nil and os.clock() < limit do
		task.wait()
	end
	if player:GetAttribute("Settings") ~= nil then
		remember()
	end
	return saved()
end

-- Les textes sont déjà traduits ici : Roblox ne les retraduit pas dans la langue du compte par-dessus le choix du joueur.
local function keepChoice(player: Player)
	local playerGui = player:WaitForChild("PlayerGui")
	local function keep(gui: Instance)
		if gui:IsA("LayerCollector") then
			gui.AutoLocalize = false
		end
	end
	playerGui.ChildAdded:Connect(keep)
	for _, gui in playerGui:GetChildren() do
		keep(gui)
	end
end

return function()
	local pseudo = RunService:IsStudio() and workspace:GetAttribute("PseudoLocale")
	if type(pseudo) == "string" then
		for prefix, texts in TextSources do
			Localization.map(texts, function(_, source)
				return Localization.pseudo(pseudo, source)
			end, prefix)
		end
		return
	end
	keepChoice(Players.LocalPlayer)
	local language = chosen(Players.LocalPlayer)
	if language == "auto" then
		language = LocalizationService.RobloxLocaleId:sub(1, 2):lower() -- « fr-fr » → « fr »
	end
	if language == "en" then
		return
	end
	local file = ReplicatedStorage.Shared.Locales:FindFirstChild(language)
	if file then
		local translations = (require :: any)(file) :: { [string]: string }
		for prefix, texts in TextSources do
			Localization.apply(texts, function(key)
				return translations[key]
			end, prefix)
		end
		return
	end
	local ok, translator = pcall(function()
		return LocalizationService:GetTranslatorForPlayerAsync(Players.LocalPlayer)
	end)
	if ok then
		for prefix, texts in TextSources do
			Localization.apply(texts, function(key, args)
				return translator:FormatByKey(key, args)
			end, prefix)
		end
	end
end
