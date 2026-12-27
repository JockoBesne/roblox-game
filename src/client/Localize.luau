--!strict
-- Met Texts dans la langue du joueur, avant le chargement des contrôleurs (certains lisent Texts au require).
-- Dans Studio, l'attribut PseudoLocale de Workspace (long, ar, ja, th) affiche de fausses traductions.
-- ponytail: un changement de langue en cours de partie prend effet à la prochaine connexion.
local LocalizationService = game:GetService("LocalizationService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Localization = require(ReplicatedStorage.Shared.Util.Localization)
local Texts = require(ReplicatedStorage.Shared.Texts)

return function()
	local pseudo = RunService:IsStudio() and workspace:GetAttribute("PseudoLocale")
	if type(pseudo) == "string" then
		Localization.map(Texts, function(_, source)
			return Localization.pseudo(pseudo, source)
		end)
		return
	end
	local ok, translator = pcall(function()
		return LocalizationService:GetTranslatorForPlayerAsync(Players.LocalPlayer)
	end)
	if ok then
		Localization.apply(Texts, function(key, args)
			return translator:FormatByKey(key, args)
		end)
	end
end
