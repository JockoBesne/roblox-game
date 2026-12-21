--!strict
-- Menu Réglages (Controllers/SettingsMenu), hub et partie : SaveSettings(json) à la fermeture du menu.
-- Un seul texte JSON plutôt qu'une table (règle de Net : arguments simples). Le serveur le décode et ne garde que ce
-- qui est permis (Shared/Util/Settings.clean), puis sauvegarde ; le résultat revient dans l'attribut Settings du
-- joueur (Systems/PlayerData).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Check = require(ReplicatedStorage.Shared.Util.Check)
local Net = require(ReplicatedStorage.Shared.Net)
local SettingsRules = require(ReplicatedStorage.Shared.Util.Settings)
local PlayerData = require(script.Parent.PlayerData)

local MAX_JSON = 1000 -- octets : les réglages complets en font environ 400

local Settings = {}

local function valid(json: unknown): boolean
	return Check.string(json, MAX_JSON)
end

function Settings.init()
	Net.on("SaveSettings", valid, function(player, json: string)
		local settings = SettingsRules.decode(json)
		PlayerData.apply(player, function(data)
			data.Settings = settings
			return true
		end)
	end, { rate = 1, burst = 3 })
end

return Settings
