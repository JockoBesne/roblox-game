--!strict
-- Arène libre (#224) : une pub facultative remplit une part de l'haltère en cours (Config.Training.Free.Ad).
-- Le joueur la demande (Controllers/ExerciseAd) ; Roblox la montre, puis envoie un reçu une fois la pub vue en entier.
-- Seul ce reçu donne la récompense, une seule fois (PlayerDataRules.receive), et il n'est validé qu'une fois la
-- sauvegarde vraiment écrite : sinon Roblox le renvoie plus tard.
-- Seul endroit du jeu qui répond aux reçus (MarketplaceService.ProcessReceipt, un seul par serveur), et seulement en
-- partie, en arène libre. Au premier vrai achat en Robux : déplacer la réponse dans un système chargé partout.
-- Product = 0 : pas encore de produit créé sur Roblox, aucune pub n'est proposée.

local AdService = game:GetService("AdService")
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Check = require(ReplicatedStorage.Shared.Util.Check)
local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)
local PlayerData = require(script.Parent.PlayerData)
local PlayerDataRules = require(script.Parent.PlayerData.PlayerDataRules)
local Reps = require(ReplicatedStorage.Shared.Util.Reps)
local Round = require(script.Parent.Round)

local AD = Config.Training.Free.Ad

local ExerciseAd = { Place = "Match" } -- partie seulement (Shared/Bootstrap)

type Receipt = { PlayerId: number, ProductId: number, PurchaseId: string }

local watching: { [Player]: boolean } = {}

local function watch(player: Player)
	local reps = player:GetAttribute("ExerciseReps")
	if AD.Product == 0 or watching[player] or not Round.isFree() or typeof(reps) ~= "number" then
		return
	end
	if player:GetAttribute("ExerciseLimit") == true or Reps.adBonus(reps) == 0 then
		return
	end
	watching[player] = true
	local ok, err = pcall(function()
		AdService:ShowRewardedVideoAdAsync(player, AdService:CreateAdRewardFromDevProductId(AD.Product))
	end)
	watching[player] = nil
	if not ok then
		warn(`Pub impossible : {err}`)
	end
end

function ExerciseAd.processReceipt(receipt: Receipt): Enum.ProductPurchaseDecision
	local later = Enum.ProductPurchaseDecision.NotProcessedYet
	local player = Players:GetPlayerByUserId(receipt.PlayerId)
	if not player or receipt.ProductId ~= AD.Product or not Round.isFree() then
		return later -- donnée à la prochaine visite d'une arène libre
	end
	local theme = Config.Arena.Order[Round.getState().arena]
	PlayerData.apply(player, function(data)
		if PlayerDataRules.receive(data, receipt.PurchaseId) then
			local reps = data.Training.Reps[theme] or 0
			local bonus = Reps.adBonus(reps)
			data.Training.Reps[theme] = reps + bonus
			local before = player:GetAttribute("ExerciseBoost")
			player:SetAttribute("ExerciseReps", reps + bonus)
			player:SetAttribute("ExerciseBoost", (if typeof(before) == "number" then before else 0) + bonus)
		end
		return false
	end)
	local written = PlayerData.waitSaved(player, function(data)
		return table.find(data.Receipts, receipt.PurchaseId) ~= nil
	end)
	return if written then Enum.ProductPurchaseDecision.PurchaseGranted else later
end

function ExerciseAd.init()
	MarketplaceService.ProcessReceipt = ExerciseAd.processReceipt :: any
	Net.on("WatchAd", Check.none, watch, { rate = 0.2, burst = 2 })
	Players.PlayerRemoving:Connect(function(player)
		watching[player] = nil
	end)
end

return ExerciseAd
