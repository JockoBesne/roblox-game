--!strict
-- Règles pures de la boutique en pièces (GAME.md, section 9), appliquées à la sauvegarde d'un joueur.
-- Le prix vient toujours du catalogue (Shared/Catalog), jamais du client. Testé dans tests/Cases/ShopRules_Test.luau.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Catalog = require(ReplicatedStorage.Shared.Catalog)
local Config = require(ReplicatedStorage.Shared.Config)
local Equipped = require(ReplicatedStorage.Shared.Util.Equipped)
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

-- Équipe l'objet `id` dans sa catégorie (un seul par catégorie, remplace le précédent ; une emote prend le premier
-- emplacement ouvert libre, sinon le premier). Le redemander ne change rien (un double tap n'annule pas). Refusé (faux)
-- si l'objet est inconnu ou pas possédé.
function ShopRules.equip(data: Data, id: string): boolean
	local entry = Catalog.byId[id]
	if not entry or not data.Owned[id] or Equipped.keyOf(data.Equipped, id) then
		return false
	end
	local key: string = entry.category
	if key == "Emotes" then
		for slot = 1, PlayerDataRules.emoteSlots(data) do
			if data.Equipped[Equipped.EMOTE_SLOTS[slot]] == nil then
				key = Equipped.EMOTE_SLOTS[slot]
				break
			end
		end
	end
	data.Equipped[key] = id
	return true
end

-- Retire l'objet équipé sous `key` (catégorie ou emplacement d'emote). Faux s'il n'y avait rien à retirer.
function ShopRules.unequip(data: Data, key: string): boolean
	if data.Equipped[key] == nil then
		return false
	end
	data.Equipped[key] = nil
	return true
end

-- Met l'emote `id` dans l'emplacement `slot` de la roue. Déjà dans un autre : les deux s'échangent. Refusé :
-- emplacement fermé, objet inconnu, pas possédé ou pas une emote.
function ShopRules.setEmote(data: Data, slot: number, id: string): boolean
	local entry = Catalog.byId[id]
	if not entry or entry.category ~= "Emotes" or not data.Owned[id] then
		return false
	end
	local key = Equipped.EMOTE_SLOTS[slot]
	if not key or slot > PlayerDataRules.emoteSlots(data) or data.Equipped[key] == id then
		return false
	end
	local other = Equipped.keyOf(data.Equipped, id)
	if other then
		data.Equipped[other] = data.Equipped[key]
	end
	data.Equipped[key] = id
	return true
end

-- Achète l'emplacement `slot` : le prix payé, ou nil si refusé. Seulement le premier emplacement fermé : un double envoi
-- n'en achète pas deux.
function ShopRules.buyEmoteSlot(data: Data, slot: number): number?
	local price = Config.EmoteSlots.Prices[data.EmoteSlots + 1]
	if not price or slot ~= PlayerDataRules.emoteSlots(data) + 1 or data.Coins < price then
		return nil
	end
	data.Coins -= price
	data.EmoteSlots += 1
	return price
end

return ShopRules
