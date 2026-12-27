--!strict
-- Règles pures de la boutique en pièces (GAME.md, section 9), appliquées à la sauvegarde d'un joueur.
-- Le prix vient toujours du catalogue (Shared/Catalog), jamais du client. Testé dans tests/Cases/ShopRules_Test.luau.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Catalog = require(ReplicatedStorage.Shared.Catalog)
local PlayerDataRules = require(ServerScriptService.Server.Systems.PlayerData.PlayerDataRules)

type Data = PlayerDataRules.Data

local ShopRules = {}

-- Achète l'objet `id` : vrai si l'achat est fait (pièces retirées et objet ajouté ensemble).
-- Refusé : objet inconnu, déjà possédé, pas vendu en pièces (légendaire, mythique), pas assez de pièces.
function ShopRules.buy(data: Data, id: string): boolean
	local entry = Catalog.byId[id]
	local price = entry and entry.price
	if not price or data.Owned[id] or data.Coins < price then
		return false
	end
	data.Coins -= price
	data.Owned[id] = true
	return true
end

-- Équipe l'objet `id` dans sa catégorie (un seul par catégorie, remplace le précédent). Le redemander ne change
-- rien (un double tap n'annule pas). Refusé (faux) si l'objet est inconnu ou pas possédé.
function ShopRules.equip(data: Data, id: string): boolean
	local entry = Catalog.byId[id]
	if not entry or not data.Owned[id] or data.Equipped[entry.category] == id then
		return false
	end
	data.Equipped[entry.category] = id
	return true
end

-- Retire l'objet équipé dans `category`. Faux s'il n'y avait rien à retirer.
function ShopRules.unequip(data: Data, category: string): boolean
	if data.Equipped[category] == nil then
		return false
	end
	data.Equipped[category] = nil
	return true
end

return ShopRules
