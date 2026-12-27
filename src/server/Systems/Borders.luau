--!strict
-- Hub, « Ma carte » : le joueur choisit la bordure de sa carte, de sa barre d'XP et de son portrait, parmi celles de son niveau ou
-- d'en dessous. SetBorder(champ, niveau) ; le choix est sauvegardé et revient dans les attributs CardBorder,
-- BarBorder et AvatarBorder (Systems/PlayerData).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Check = require(ReplicatedStorage.Shared.Util.Check)
local Net = require(ReplicatedStorage.Shared.Net)
local PlayerData = require(script.Parent.PlayerData)
local PlayerDataRules = require(script.Parent.PlayerData.PlayerDataRules)

local MAX_FIELD = 20 -- octets : plus long que les trois noms de champ

local Borders = { Place = "Hub" } -- hub seulement (Shared/Bootstrap)

local function valid(field: unknown, border: unknown): boolean
	return Check.string(field, MAX_FIELD) and typeof(border) == "number"
end

function Borders.init()
	Net.on("SetBorder", valid, function(player, field: string, border: number)
		PlayerData.apply(player, function(data)
			return PlayerDataRules.setBorder(data, field, border)
		end)
	end, { rate = 4, burst = 8 })
end

return Borders
