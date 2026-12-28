--!strict
-- Achats en Robux (Shared/Robux), au hub et en partie. Seul endroit qui répond aux reçus Roblox
-- (MarketplaceService.ProcessReceipt, un seul par serveur) ; les pubs de l'arène libre sont passées à Systems/ExerciseAd.
-- - Un reçu n'est validé qu'une fois la sauvegarde vraiment écrite ; sinon Roblox le renvoie à la prochaine visite.
-- - Le même reçu n'est jamais honoré deux fois (Receipts, dans la sauvegarde).
-- - Attribut CoinPass sur le Player : il a le game pass « Pièces x2 » (lu par Systems/Lives et la boutique).

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Analytics = require(script.Parent.Parent.Analytics)
local ExerciseAd = require(script.Parent.ExerciseAd)
local PlayerData = require(script.Parent.PlayerData)
local PurchaseRules = require(script.PurchaseRules)
local Robux = require(ReplicatedStorage.Shared.Robux)
local Testers = require(script.Parent.Parent.Testers)

local LOAD_WAIT = 30 -- secondes : un reçu peut arriver avant la sauvegarde
local PASS_TRIES = 4 -- réponses « pas le pass » avant d'y croire
local PASS_WAIT = 30 -- secondes, au plus, entre deux essais

local Purchases = {}

type Receipt = { PlayerId: number, ProductId: number, PurchaseId: string }

local function processReceipt(receipt: Receipt): Enum.ProductPurchaseDecision
	local later = Enum.ProductPurchaseDecision.NotProcessedYet
	local player = Players:GetPlayerByUserId(receipt.PlayerId)
	if not player or not PlayerData.waitLoaded(player, LOAD_WAIT) then
		return later
	end
	local offer = Robux.byProduct(receipt.ProductId)
	if not offer then
		return ExerciseAd.processReceipt(receipt)
	end
	local honored = false
	PlayerData.apply(player, function(data)
		local coins
		honored, coins = PurchaseRules.grant(data, offer, receipt.PurchaseId)
		if coins > 0 then
			Analytics.coinsBought(player, coins, data.Coins, offer.id)
		end
		return honored
	end)
	if not honored then
		warn(`[Achats] reçu {receipt.PurchaseId} non honoré ({offer.id})`)
		return later
	end
	local written = PlayerData.waitSaved(player, function(data)
		return table.find(data.Receipts, receipt.PurchaseId) ~= nil
	end)
	return if written then Enum.ProductPurchaseDecision.PurchaseGranted else later
end

-- Demande à Roblox si le joueur a le pass (jamais au client). Un appel raté est retenté tant que le joueur est là.
local function checkPass(player: Player)
	if Testers[player.UserId] and not RunService:IsStudio() then
		player:SetAttribute("CoinPass", true)
		return
	end
	if Robux.coinPass == 0 then
		return
	end
	local answers, try = 0, 0
	while player.Parent == Players and answers < PASS_TRIES do
		try += 1
		local ok, status = pcall(function()
			return (MarketplaceService :: any):GetPassOwnershipAsync(player, Robux.coinPass)
		end)
		if ok and status.Active then -- possédé, ou essai gratuit en cours
			player:SetAttribute("CoinPass", true)
			return
		elseif ok then
			answers += 1
		else
			warn(`[Achats] pass de {player.UserId} : {status}`)
		end
		task.wait(math.min(2 * try, PASS_WAIT)) -- juste après l'achat, la réponse peut avoir un peu de retard
	end
end

function Purchases.init()
	MarketplaceService.ProcessReceipt = processReceipt :: any
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, pass, bought)
		if bought and pass == Robux.coinPass then
			checkPass(player)
		end
	end)
	Players.PlayerAdded:Connect(checkPass)
	for _, player in Players:GetPlayers() do
		task.spawn(checkPass, player)
	end
end

return Purchases
