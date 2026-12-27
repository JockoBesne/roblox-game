--!strict
-- Boutique en pièces, côté serveur (#158) : le client demande, le serveur décide.
-- - Buy(id) : achète un objet du catalogue (Shared/Catalog) avec les pièces sauvegardées.
-- - Equip(id) : équipe un objet possédé (un par catégorie, remplace le précédent).
-- - Unequip(category) : retire l'objet équipé dans une catégorie du catalogue.
-- Le résultat se lit dans les attributs du joueur publiés par Systems/PlayerData : Wallet, Owned, Equipped.
-- Hub seulement : on n'achète ni n'équipe pendant une Coupe.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Analytics = require(script.Parent.Parent.Analytics)
local Catalog = require(ReplicatedStorage.Shared.Catalog)
local Check = require(ReplicatedStorage.Shared.Util.Check)
local Net = require(ReplicatedStorage.Shared.Net)
local PlayerData = require(script.Parent.PlayerData)
local ShopRules = require(script.ShopRules)

local MAX_ID = 40 -- octets : plus long que tous les ids du catalogue

local Shop = { Place = "Hub" } -- hub seulement (Shared/Bootstrap)

local function validId(id: unknown): boolean
	return Check.string(id, MAX_ID)
end

local function validCategory(category: unknown): boolean
	return Check.string(category, MAX_ID) and table.find(Catalog.categories, category :: any) ~= nil
end

function Shop.init()
	Net.on("Buy", validId, function(player, id: string)
		PlayerData.apply(player, function(data)
			if not ShopRules.buy(data, id) then
				return false
			end
			Analytics.coinsSpent(player, Catalog.byId[id].price :: number, data.Coins, id)
			return true
		end)
	end, { rate = 2, burst = 4 })
	Net.on("Equip", validId, function(player, id: string)
		PlayerData.apply(player, function(data)
			return ShopRules.equip(data, id)
		end)
	end, { rate = 4, burst = 6 })
	Net.on("Unequip", validCategory, function(player, category: string)
		PlayerData.apply(player, function(data)
			return ShopRules.unequip(data, category)
		end)
	end, { rate = 4, burst = 6 })
end

return Shop
