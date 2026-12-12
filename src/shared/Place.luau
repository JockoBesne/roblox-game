--!strict
-- La place où tourne le jeu (issue #85) : "Hub" (accueil, boutique, file d'attente) ou "Match" (une Coupe).
-- Un seul code pour les deux places ; chaque module dit où il sert avec son champ Place (voir Shared/Bootstrap).
-- Dans Studio, une copie locale peut se faire passer pour le hub : attribut Place = "Hub" sur Workspace.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)

export type Kind = "Hub" | "Match"

local function current(): Kind
	if RunService:IsStudio() and workspace:GetAttribute("Place") == "Hub" then
		return "Hub"
	end
	if Config.Places.Hub ~= 0 and game.PlaceId == Config.Places.Hub then
		return "Hub"
	end
	return "Match"
end

return current()
