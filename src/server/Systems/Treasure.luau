--!strict
-- Trophée caché Treasure Hunter (#209) : en arène libre, un objet venu d'une autre arène est caché dans le décor.
-- Le client le montre et le ramasse (Controllers/Treasure) ; ici, on le note dans la sauvegarde, une fois par arène, et
-- Systems/Achievements débloque le trophée au cinquième. Le serveur ne vérifie pas où le joueur a cliqué : tricher ne
-- ferait gagner que ce trophée.
-- Attributs du Player : Treasures, TreasureHere (Shared/Types).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AchievementRules = require(script.Parent.Achievements.AchievementRules)
local Check = require(ReplicatedStorage.Shared.Util.Check)
local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)
local PlayerData = require(script.Parent.PlayerData)
local Round = require(script.Parent.Round)

local Treasure = { Place = "Match" } -- partie seulement (Shared/Bootstrap)

local function theme(): string
	return Config.Arena.Order[Round.getState().arena]
end

local function publish(player: Player)
	if not Round.isFree() then
		return
	end
	PlayerData.apply(player, function(data)
		player:SetAttribute("Treasures", AchievementRules.stat(data, "TreasureHunter"))
		player:SetAttribute("TreasureHere", AchievementRules.hasTreasure(data, theme())) -- en dernier : le client l'attend
		return false
	end)
end

function Treasure.init()
	PlayerData.changed.connect(publish) -- à l'arrivée, puis à chaque changement
	Net.on("FindTreasure", Check.none, function(player)
		if Round.isFree() then
			PlayerData.apply(player, function(data)
				return AchievementRules.findTreasure(data, theme())
			end)
		end
	end, { rate = 1, burst = 3 })
end

function Treasure.start()
	while not Round.modeKnown() do
		task.wait(0.1)
	end
	for _, player in Players:GetPlayers() do
		publish(player) -- sauvegarde chargée avant que l'arène soit connue
	end
end

return Treasure
