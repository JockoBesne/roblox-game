--!strict
-- Hub : coffre au sommet du parcours du ciel (Workspace.Hub.SkyTrial.Chest, carte : blender/parcours_sommet.luau).
-- S'ouvre une seule fois par joueur, gratuitement, avec les chances du coffre Config.SkyTrial.Chest. L'invite de Roblox est
-- créée ici : son déclenchement arrive au serveur, sans remote. L'ouverture est jouée par Controllers/SkyChest.
-- Sauvegarde : Progress.SkyTrial (1 = pris). Attribut du Player : SkyGift (Shared/Types).
-- Il faut être monté : le serveur suit les objets touchés (Steps, attribut Order), règles dans SkyTrialRules.
-- Refusé : attribut SkyRefused du Player (compteur), Controllers/SkyChest affiche un message.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local AchievementRules = require(script.Parent.Achievements.AchievementRules)
local Analytics = require(script.Parent.Parent.Analytics)
local Catalog = require(ReplicatedStorage.Shared.Catalog)
local ChestRules = require(script.Parent.Chests.ChestRules)
local Chests = require(script.Parent.Chests)
local Config = require(ReplicatedStorage.Shared.Config)
local PlayerData = require(script.Parent.PlayerData)
local SkyTrialRules = require(script.SkyTrialRules)

local SkyTrial = { Place = "Hub" } -- hub seulement (Shared/Bootstrap)

local REACH = 14 -- studs, du coffre au joueur
local LOOK = 0.2 -- secondes entre deux regards sur les joueurs

type Step = { order: number, box: CFrame, size: Vector3 }

local rng = Random.new()
local climbs: { [Player]: SkyTrialRules.Climb } = {}

local function publish(player: Player)
	PlayerData.apply(player, function(data)
		player:SetAttribute("SkyGift", AchievementRules.hasSkyGift(data))
		return false
	end)
end

local function open(player: Player)
	local chest = Catalog.chestById[Config.SkyTrial.Chest]
	if not chest then -- réglage faux : ne pas lui faire perdre son cadeau
		warn(`[SkyTrial] coffre inconnu : {Config.SkyTrial.Chest}`)
		return
	end
	local drawn: ChestRules.Drawn? = nil
	PlayerData.apply(player, function(data)
		if not AchievementRules.takeSkyGift(data) then
			return false
		end
		local before = data.Coins
		drawn = ChestRules.draw(data, chest, rng)
		if not drawn then -- il a déjà tout
			local coins = Config.SkyTrial.Coins
			data.Coins += coins
			drawn = { rarity = chest.rarity, item = nil, coins = coins }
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

local function rootOf(player: Player): BasePart?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

local function look(player: Player, steps: { Step })
	local root = rootOf(player)
	if not root then
		return
	end
	local climb = climbs[player] or SkyTrialRules.new()
	climbs[player] = climb
	for _, step in steps do
		if step.order > climb.step and SkyTrialRules.inside(step.box, step.size, root.Position) then
			SkyTrialRules.reach(climb, step.order, os.clock())
		end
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
	local steps: { Step } = {}
	local last = 0
	local folder = trial:FindFirstChild("Steps")
	for _, model in if folder then folder:GetChildren() else {} do
		local order = model:GetAttribute("Order")
		if model:IsA("Model") and typeof(order) == "number" then
			local box, size = model:GetBoundingBox()
			table.insert(steps, { order = order, box = box, size = size })
			last = math.max(last, order)
		end
	end
	Players.PlayerRemoving:Connect(function(player)
		climbs[player] = nil
	end)
	task.spawn(function()
		while true do
			task.wait(LOOK)
			for _, player in Players:GetPlayers() do
				look(player, steps)
			end
		end
	end)

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "Prompt"
	prompt.MaxActivationDistance = REACH - 3
	prompt.RequiresLineOfSight = false
	prompt.Triggered:Connect(function(player)
		local root = rootOf(player)
		if not root or (root.Position - lock.Position).Magnitude >= REACH then
			return
		end
		look(player, steps)
		local climb = climbs[player]
		if climb and SkyTrialRules.canOpen(climb, last, os.clock()) then
			open(player)
		else
			player:SetAttribute("SkyRefused", (tonumber(player:GetAttribute("SkyRefused")) or 0) + 1)
		end
	end)
	prompt.Parent = lock
end

return SkyTrial
