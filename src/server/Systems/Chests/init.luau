--!strict
-- Coffres de la boutique (#172), au hub. Le client demande, le serveur tire (ChestRules) et enregistre l'objet, puis
-- prévient le client, qui joue l'ouverture (Controllers/ChestOpening). Le coffre en Robux passe par Systems/Purchases.
-- - OpenChest(id) : achète et ouvre un coffre en pièces.
-- - Attributs sur le Player : Chests (JSON, ChestRules.State : garantie du violet, coffres du jour) ; ChestsAllowed
--   (boolean : Roblox permet le hasard payant à ce joueur). Absent ou faux : les coffres sont cachés et refusés.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local PolicyService = game:GetService("PolicyService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Analytics = require(script.Parent.Parent.Analytics)
local Catalog = require(ReplicatedStorage.Shared.Catalog)
local Check = require(ReplicatedStorage.Shared.Util.Check)
local ChestRules = require(script.ChestRules)
local Daily = require(ReplicatedStorage.Shared.Daily)
local Net = require(ReplicatedStorage.Shared.Net)
local PlayerData = require(script.Parent.PlayerData)

local MAX_ID = 40 -- octets
local POLICY_WAIT = 30 -- secondes, au plus, entre deux essais

local Chests = { Place = "Hub" } -- hub seulement (Shared/Bootstrap)

local rng = Random.new()

local function validId(id: unknown): boolean
	return Check.string(id, MAX_ID)
end

-- Montre le résultat au joueur ; un mythique est annoncé à tous les autres.
function Chests.reveal(player: Player, id: string, drawn: ChestRules.Drawn)
	Net.fireClient("ChestOpened", player, id, drawn.rarity, drawn.item or "", drawn.coins)
	if drawn.rarity == "Mythic" and drawn.item then
		for _, other in Players:GetPlayers() do
			if other ~= player then
				Net.fireClient("MythicFound", other, player.DisplayName, drawn.item)
			end
		end
	end
end

-- Pays où le hasard payant est interdit : pas de coffres. Tant que Roblox n'a pas répondu, pas de coffres non plus.
local function checkPolicy(player: Player)
	local try = 0
	while player.Parent == Players do
		try += 1
		local ok, policy = pcall(PolicyService.GetPolicyInfoForPlayerAsync, PolicyService, player)
		if ok then
			player:SetAttribute("ChestsAllowed", policy.ArePaidRandomItemsRestricted == false)
			return
		end
		warn(`[Coffres] règles de {player.UserId} : {policy}`)
		task.wait(math.min(2 * try, POLICY_WAIT))
	end
end

function Chests.init()
	PlayerData.changed.connect(function(player)
		PlayerData.update(player, function(data)
			player:SetAttribute("Chests", HttpService:JSONEncode(data.Chests))
		end)
	end)
	Net.on("OpenChest", validId, function(player, id: string)
		if player:GetAttribute("ChestsAllowed") ~= true then
			return
		end
		local drawn: ChestRules.Drawn? = nil
		PlayerData.apply(player, function(data)
			local result = ChestRules.buy(data, id, Daily.day(os.time()), rng)
			if result then
				Analytics.coinsSpent(player, Catalog.chestById[id].price or 0, data.Coins - result.coins, id)
				if result.coins > 0 then
					Analytics.coinsEarned(player, result.coins, data.Coins, "CoffreDoublon")
				end
			end
			drawn = result
			return result ~= nil
		end)
		if drawn then
			Chests.reveal(player, id, drawn)
		end
	end, { rate = 1, burst = 2 })
end

function Chests.start()
	Players.PlayerAdded:Connect(checkPolicy)
	for _, player in Players:GetPlayers() do
		task.spawn(checkPolicy, player)
	end
end

return Chests
