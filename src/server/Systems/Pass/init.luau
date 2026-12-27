--!strict
-- Passe de saison, côté serveur (règles dans PassRules, données dans Shared/Pass). Le client demande, le serveur décide.
-- - Attribut Pass sur le Player (JSON : Pass.State), mis à jour à chaque changement de la sauvegarde.
-- - Les étoiles arrivent par les défis du jour (DailyRules) et la fin de Coupe (PlayerDataRules.finishCup).
-- - BuyPass() achète la voie Or en pièces ; ClaimPass(tier, gold) récupère une case ; ClaimPassAll() toutes les prêtes.
-- Hub seulement : l'interface n'existe que là.

local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Analytics = require(script.Parent.Parent.Analytics)
local Check = require(ReplicatedStorage.Shared.Util.Check)
local Daily = require(ReplicatedStorage.Shared.Daily)
local Net = require(ReplicatedStorage.Shared.Net)
local Pass = require(ReplicatedStorage.Shared.Pass)
local PlayerData = require(script.Parent.PlayerData)
local PassRules = require(script.PassRules)

local PassSystem = { Place = "Hub" } -- hub seulement (Shared/Bootstrap)

local function validCell(tier: unknown, gold: unknown): boolean
	return typeof(tier) == "number"
		and tier == math.floor(tier)
		and tier >= 1
		and tier <= Pass.tiers
		and typeof(gold) == "boolean"
end

function PassSystem.init()
	PlayerData.changed.connect(function(player)
		PlayerData.update(player, function(data)
			PassRules.refresh(data)
			player:SetAttribute("Pass", HttpService:JSONEncode(data.Pass))
		end)
	end)

	Net.on("BuyPass", Check.none, function(player)
		PlayerData.apply(player, function(data)
			if not PassRules.buy(data, Daily.day(os.time())) then
				return false
			end
			Analytics.coinsSpent(player, Pass.price, data.Coins, "PasseOr")
			return true
		end)
	end, { rate = 1, burst = 2 })

	local function claim(player: Player, take: (any) -> (number, boolean))
		PlayerData.apply(player, function(data)
			local coins, taken = take(data)
			if coins > 0 then
				Analytics.coinsEarned(player, coins, data.Coins, "Passe")
			end
			return taken -- même sans pièces : une case peut donner un objet
		end)
	end
	Net.on("ClaimPass", validCell, function(player, tier: number, gold: boolean)
		claim(player, function(data)
			return PassRules.claim(data, tier, gold)
		end)
	end, { rate = 5, burst = 10 })
	Net.on("ClaimPassAll", Check.none, function(player)
		claim(player, PassRules.claimAll)
	end, { rate = 1, burst = 2 })
end

return PassSystem
