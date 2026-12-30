--!strict
-- Hub : cadeau au bout du parcours du ciel (Workspace.Hub.SkyTrial.Gift, carte : blender/parcours_ciel.luau).
-- Donné une seule fois par joueur, quand le serveur le voit arrivé au cadeau : le client ne demande rien.
-- Sauvegarde : Progress.SkyTrial (1 = pris). Attribut du Player : SkyGift (Shared/Types).
-- ponytail: un tricheur qui se téléporte au sommet gagne aussi ce cadeau (une fois) ; suivre les étapes s'il vaut plus.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local AchievementRules = require(script.Parent.Achievements.AchievementRules)
local Config = require(ReplicatedStorage.Shared.Config)
local PlayerData = require(script.Parent.PlayerData)

local SkyTrial = { Place = "Hub" } -- hub seulement (Shared/Bootstrap)

local REACH = 9 -- studs, du cadeau au joueur
local CHECK = 0.25 -- secondes

local function publish(player: Player)
	PlayerData.apply(player, function(data)
		player:SetAttribute("SkyGift", AchievementRules.hasSkyGift(data))
		return false
	end)
end

local function give(player: Player)
	local taken = false
	PlayerData.apply(player, function(data)
		taken = AchievementRules.takeSkyGift(data)
		return false -- addCoins publie juste après
	end)
	if taken then
		PlayerData.addCoins(player, Config.SkyTrial.Coins, "Parcours")
	end
end

function SkyTrial.init()
	PlayerData.changed.connect(publish) -- à l'arrivée, puis à chaque changement
end

function SkyTrial.start()
	local hub = Workspace:FindFirstChild("Hub")
	local trial = hub and hub:FindFirstChild("SkyTrial")
	local gift = trial and trial:FindFirstChild("Gift")
	if not (gift and gift:IsA("Model")) then
		return
	end
	local at = gift:GetPivot().Position
	while true do
		task.wait(CHECK)
		for _, player in Players:GetPlayers() do
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart")
			if
				player:GetAttribute("SkyGift") == false
				and root
				and root:IsA("BasePart")
				and (root.Position - at).Magnitude < REACH
			then
				give(player)
			end
		end
	end
end

return SkyTrial
