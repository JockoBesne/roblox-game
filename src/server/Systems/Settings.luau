--!strict
-- Menu Réglages (Controllers/SettingsMenu), hub et partie : SaveSettings(json) à la fermeture du menu.
-- Un seul texte JSON plutôt qu'une table (règle de Net : arguments simples). Le serveur le décode et ne garde que ce
-- qui est permis (Shared/Util/Settings.clean), puis sauvegarde ; le résultat revient dans l'attribut Settings du
-- joueur (Systems/PlayerData).
-- Langue changée au hub : le joueur est renvoyé au hub, où ses textes se chargent dans cette langue (client/Localize).
-- Pas s'il est dans la file ou en partance (sa partie sera dans la bonne langue), ni en partie : il perdrait sa Coupe.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Check = require(ReplicatedStorage.Shared.Util.Check)
local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)
local Place = require(ReplicatedStorage.Shared.Place)
local SettingsRules = require(ReplicatedStorage.Shared.Util.Settings)
local PlayerData = require(script.Parent.PlayerData)
local Queue = require(script.Parent.Queue)
local Travel = require(script.Parent.Parent.Travel)

local MAX_JSON = 1000 -- octets : les réglages complets en font environ 400

local Settings = {}

local loaded: { [Player]: string } = {} -- langue sauvegardée à l'arrivée : celle des textes à l'écran
local restarting: { [Player]: true } = {} -- renvoyés au hub pour changer de langue

local function valid(json: unknown): boolean
	return Check.string(json, MAX_JSON)
end

function Settings.init()
	Net.on("SaveSettings", valid, function(player, json: string)
		local settings = SettingsRules.decode(json)
		PlayerData.apply(player, function(data)
			loaded[player] = loaded[player] or data.Settings.Language
			data.Settings = settings
			return true
		end)
		local before = loaded[player] -- nil : sauvegarde pas chargée
		if before and before ~= settings.Language and Place == "Hub" and Queue.hold(player) then
			restarting[player] = true
			Travel.send(Config.Places.Hub, { player }, nil, "changement de langue")
		end
	end, { rate = 1, burst = 3 })

	Travel.onFailed(function(player) -- la file le libère de son côté
		if restarting[player] then
			restarting[player] = nil
			player:SetAttribute("TravelFailedAt", workspace:GetServerTimeNow())
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		loaded[player] = nil
		restarting[player] = nil
	end)
end

return Settings
