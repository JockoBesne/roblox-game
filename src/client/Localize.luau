--!strict
-- Met les textes du jeu (Shared/TextSources) dans la langue du joueur, avant le chargement des contrôleurs (certains les lisent au require).
-- Dans Studio, l'attribut PseudoLocale de Workspace (long, ar, ja, th) affiche de fausses traductions.
-- ponytail: un changement de langue en cours de partie prend effet à la prochaine connexion.
local LocalizationService = game:GetService("LocalizationService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Localization = require(ReplicatedStorage.Shared.Util.Localization)
local TextSources = require(ReplicatedStorage.Shared.TextSources)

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
