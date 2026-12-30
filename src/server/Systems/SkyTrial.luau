--!strict
-- Hub : coffre au sommet du parcours du ciel (Workspace.Hub.SkyTrial.Chest, carte : blender/parcours_sommet.luau).
-- S'ouvre une seule fois par joueur, gratuitement, avec les chances du coffre Config.SkyTrial.Chest. L'invite de Roblox est
-- créée ici : son déclenchement arrive au serveur, sans remote. L'ouverture est jouée par Controllers/SkyChest.
-- Sauvegarde : Progress.SkyTrial (1 = pris). Attribut du Player : SkyGift (Shared/Types).
-- ponytail: un tricheur qui se téléporte au sommet ouvre aussi ce coffre (une fois) ; suivre les étapes s'il vaut plus.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local AchievementRules = require(script.Parent.Achievements.AchievementRules)
local Analytics = require(script.Parent.Parent.Analytics)
local Catalog = require(ReplicatedStorage.Shared.Catalog)
local ChestRules = require(script.Parent.Chests.ChestRules)
local Chests = require(script.Parent.Chests)
local Config = require(ReplicatedStorage.Shared.Config)
local PlayerData = require(script.Parent.PlayerData)

local SkyTrial = { Place = "Hub" } -- hub seulement (Shared/Bootstrap)

local REACH = 14 -- studs, du coffre au joueur

local rng = Random.new()

local function publish(player: Player)
	PlayerData.apply(player, function(data)
		player:SetAttribute("SkyGift", AchievementRules.hasSkyGift(data))
		-- TEST, à retirer avec les checkpoints : sans sauvegarde, le tuto couperait l'invite à chaque essai.
		local trial = Workspace:FindFirstChild("SkyTrial", true)
		if trial and trial:GetAttribute("Checkpoints") == true and data.Tutorial ~= 3 then
			data.Tutorial = 3
			return true
		end
		return false
	end)
end

local function open(player: Player)
	local chest = Catalog.chestById[Config.SkyTrial.Chest]
	local drawn: ChestRules.Drawn? = nil
	PlayerData.apply(player, function(data)
		if not AchievementRules.takeSkyGift(data) then
			return false
		end
		local before = data.Coins
		drawn = ChestRules.draw(data, chest, rng)
		if not drawn then -- il a déjà tout
			data.Coins += chest.refund
			drawn = { rarity = chest.rarity, item = nil, coins = chest.refund }
		end
		if data.Coins > before then
			Analytics.coinsEarned(player, data.Coins - before, data.Coins, "Parcours")
		end
		return true
	end)
	if drawn then
		Chests.reveal(player, chest.id, drawn)
	end
end

function SkyTrial.init()
	PlayerData.changed.connect(publish) -- à l'arrivée, puis à chaque changement
end

function SkyTrial.start()
	local hub = Workspace:FindFirstChild("Hub")
	local trial = hub and hub:FindFirstChild("SkyTrial")
	local chest = trial and trial:FindFirstChild("Chest")
	local lock = chest and chest:FindFirstChild("Lock")
	if not (lock and lock:IsA("BasePart")) then
		return
	end
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "Prompt"
	prompt.MaxActivationDistance = REACH - 3
	prompt.RequiresLineOfSight = false
	prompt.Triggered:Connect(function(player)
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") and (root.Position - lock.Position).Magnitude < REACH then
			open(player)
		end
	end)
	prompt.Parent = lock
end

return SkyTrial
