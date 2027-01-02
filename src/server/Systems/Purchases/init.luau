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
local ChestRules = require(script.Parent.Chests.ChestRules)
local Chests = require(script.Parent.Chests)
local ExerciseAd = require(script.Parent.ExerciseAd)
local Place = require(ReplicatedStorage.Shared.Place)
local PlayerData = require(script.Parent.PlayerData)
local PurchaseRules = require(script.PurchaseRules)
local Revive = require(script.Parent.Revive)
local Robux = require(ReplicatedStorage.Shared.Robux)
local Testers = require(script.Parent.Parent.Testers)

local LOAD_WAIT = 30 -- secondes : un reçu peut arriver avant la sauvegarde
local PASS_TRIES = 4 -- réponses « pas le pass » avant d'y croire
local PASS_TRIES_BOUGHT = 15 -- juste après l'achat : Roblox peut tarder à le savoir
local PASS_WAIT = 30 -- secondes, au plus, entre deux essais

local Purchases = {}

type Receipt = { PlayerId: number, ProductId: number, PurchaseId: string, CurrencySpent: number }

-- ChestsAllowed (Systems/Chests) n'existe qu'au hub, un peu après l'arrivée : un reçu en attente peut venir avant.
local function chestsAllowed(player: Player): boolean
	local limit = os.clock() + LOAD_WAIT
	while
		Place == "Hub"
		and player:GetAttribute("ChestsAllowed") == nil
		and player.Parent == Players
		and os.clock() < limit
	do
		task.wait(0.5)
	end
	return player:GetAttribute("ChestsAllowed") == true
end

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
	-- Coffre : ouvert au hub seulement (l'animation y est), et là où le hasard payant est permis. Sinon le reçu attend.
	if offer.chest and not chestsAllowed(player) then
		return later
	end
	local honored = false
	local drawn: ChestRules.Drawn? = nil
	PlayerData.apply(player, function(data)
		local coins
		local given = offer
		if offer == Robux.revive and not table.find(data.Receipts, receipt.PurchaseId) and not Revive.grant(player) then
			given = PurchaseRules.inCoins(offer, receipt.CurrencySpent)
		end
		coins, drawn = PurchaseRules.grant(data, given, receipt.PurchaseId, receipt.CurrencySpent)
		honored = true
		if coins > 0 then
			Analytics.coinsBought(player, coins, data.Coins, offer.id)
		end
		return honored
	end)
	if not honored then
		warn(`[Achats] reçu {receipt.PurchaseId} non honoré ({offer.id})`)
		return later
	end
	if drawn and offer.chest then
		Chests.reveal(player, offer.chest, drawn)
	end
	local written = PlayerData.waitSaved(player, function(data)
		return table.find(data.Receipts, receipt.PurchaseId) ~= nil
	end)
	return if written then Enum.ProductPurchaseDecision.PurchaseGranted else later
end

local checking: { [Player]: number } = {} -- réponses attendues par la vérification en cours

-- Demande à Roblox si le joueur a le pass (jamais au client). Un appel raté est retenté tant que le joueur est là.
local function checkPass(player: Player, tries: number)
	if Testers[player.UserId] and not RunService:IsStudio() then
		player:SetAttribute("CoinPass", true)
		return
	end
	if Robux.coinPass == 0 then
		return
	end
	-- La fin d'achat d'un pass peut être simulée par le client, en boucle : une seule vérification à la fois.
	if player:GetAttribute("CoinPass") == true then
		return
	end
	if checking[player] then -- achat pendant la vérification de l'arrivée : elle continue plus longtemps
		checking[player] = math.max(checking[player], tries)
		return
	end
	checking[player] = tries
	local answers, try = 0, 0
	while player.Parent == Players and answers < checking[player] do
		try += 1
		local ok, status = pcall(function()
			return (MarketplaceService :: any):GetPassOwnershipAsync(player, Robux.coinPass)
		end)
		if ok and status.Active then -- possédé, ou essai gratuit en cours
			player:SetAttribute("CoinPass", true)
			break
		elseif ok then
			answers += 1
		else
			warn(`[Achats] pass de {player.UserId} : {status}`)
		end
		task.wait(math.min(2 * try, PASS_WAIT)) -- juste après l'achat, la réponse peut avoir un peu de retard
	end
	checking[player] = nil
end

function Purchases.init()
	MarketplaceService.ProcessReceipt = processReceipt :: any
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, pass, bought)
		if bought and pass == Robux.coinPass then
			checkPass(player, PASS_TRIES_BOUGHT)
		end
	end)
	Players.PlayerAdded:Connect(function(player)
		checkPass(player, PASS_TRIES)
	end)
	for _, player in Players:GetPlayers() do
		task.spawn(checkPass, player, PASS_TRIES)
	end
end

return Purchases
