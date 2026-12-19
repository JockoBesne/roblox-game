--!strict
-- Menu Réglages (Controllers/Settings), hub et partie : SaveSettings(dash, figure, volume) à la fermeture du menu.
-- Le client demande, le serveur vérifie (Shared/Util/Settings) puis sauvegarde ; le résultat revient dans
-- l'attribut Settings du joueur (Systems/PlayerData).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)
local SettingsRules = require(ReplicatedStorage.Shared.Util.Settings)
local PlayerData = require(script.Parent.PlayerData)

local Settings = {}

function Settings.init()
	Net.on("SaveSettings", SettingsRules.valid, function(player, dash: string, figure: string, volume: number)
		PlayerData.apply(player, function(data)
			data.Settings = { Dash = dash, Figure = figure, Volume = volume }
			return true
		end)
	end, { rate = 1, burst = 3 })
end

return Settings
