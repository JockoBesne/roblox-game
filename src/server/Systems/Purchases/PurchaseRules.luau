--!strict
-- Règles pures des achats en Robux (Shared/Robux), sur la sauvegarde. Testé dans tests/Cases/PurchaseRules_Test.luau.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local PlayerDataRules = require(ServerScriptService.Server.Systems.PlayerData.PlayerDataRules)
local Robux = require(ReplicatedStorage.Shared.Robux)

local PurchaseRules = {}

-- Donne l'offre payée par le reçu `receipt`, une seule fois. Renvoie (reçu honoré, maintenant ou avant ; pièces données).
-- Faux : le joueur a déjà tous les objets de l'offre. Le reçu n'est alors pas validé (rien n'a été donné). La boutique ne
-- propose jamais ce cas (Robux.available) : ne pas « lister » ces produits hors du jeu dans le Creator Hub.
function PurchaseRules.grant(data: PlayerDataRules.Data, offer: Robux.Offer, receipt: string): (boolean, number)
	if table.find(data.Receipts, receipt) then
		return true, 0
	end
	local new = #offer.items == 0
	for _, id in offer.items do
		new = new or not data.Owned[id]
	end
	if not new then
		return false, 0
	end
	PlayerDataRules.receive(data, receipt)
	for _, id in offer.items do
		data.Owned[id] = true
	end
	data.Coins += offer.coins
	return true, offer.coins
end

return PurchaseRules
