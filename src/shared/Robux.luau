--!strict
-- Ce qui se vend en Robux (GAME.md, section 9, #323). Lu par le serveur (Systems/Purchases) et la boutique
-- (Controllers/Shop). Jamais de prix ici : le prix affiché vient toujours de Roblox (il change selon le joueur).
-- - product : numéro du produit de développeur sur Roblox. 0 = pas encore créé : l'offre n'apparaît nulle part.
-- - Un objet vendu ici ne doit plus l'être en pièces : le mettre dans Catalog.reserved.
-- - Un nouvel id d'offre = son nom et sa description dans Texts.ShopOffers (sauf un objet seul : ceux du catalogue).

export type Offer = {
	id: string,
	product: number,
	items: { string }, -- objets du catalogue donnés
	coins: number, -- pièces données
	chest: string?, -- coffre ouvert (Catalog.chests) : objet tiré au hasard, l'offre reste dans l'onglet des coffres
	days: number?, -- proposée seulement pendant ces jours après la première partie
}

local Robux = {}

-- Game pass « Pièces x2 » : pièces gagnées en Coupe seulement (Config.Coins.Pass). 0 = pas encore créé.
-- Pas d'essai gratuit sur ce pass : la boutique le montrerait comme déjà acheté.
Robux.coinPass = 2134523015 -- 299

-- Pièces rendues par Robux payé, si l'achat ne peut plus rien donner : le taux du plus gros paquet (15 000 pour 499).
Robux.coinsPerRobux = 30

Robux.offers = {
	{ id = "Welcome", product = 3754648090, items = { "FrostAura" }, coins = 5000, days = 7 }, -- 149
	{ id = "EpicPack", product = 3754648414, items = { "NineTails", "RavenMoon", "Timekeeper" }, coins = 0 }, -- 699
	{ id = "Coins1000", product = 3754648427, items = {}, coins = 1000 }, -- 49
	{ id = "Coins5000", product = 3754648434, items = {}, coins = 5000 }, -- 199
	{ id = "Coins15000", product = 3754648438, items = {}, coins = 15000 }, -- 499
	{ id = "NineTails", product = 3754648446, items = { "NineTails" }, coins = 0 }, -- 299
	{ id = "RavenMoon", product = 3754648458, items = { "RavenMoon" }, coins = 0 }, -- 299
	{ id = "Timekeeper", product = 3754648466, items = { "Timekeeper" }, coins = 0 }, -- 299
	{ id = "JadeDragon", product = 3754648473, items = { "JadeDragon" }, coins = 0 }, -- 699
	{ id = "Puppeteer", product = 3754648478, items = { "Puppeteer" }, coins = 0 }, -- 699
	{ id = "Eclipse", product = 0, items = { "Eclipse" }, coins = 0 }, -- traînée Blackout : produit 3754648484 créé à 699, hors vente tant que Gwendal n'a pas confirmé rareté et prix
	{ id = "CleanCut", product = 3754648496, items = { "CleanCut" }, coins = 0 }, -- 699
	{ id = "EclipseAura", product = 3754648504, items = { "EclipseAura" }, coins = 0 }, -- 1 699
	{ id = "LegendaryChest", product = 3754648512, items = {}, coins = 0, chest = "LegendaryChest" }, -- 499
} :: { Offer }

-- Seconde chance, au dernier cœur perdu (Systems/Revive). Hors de la liste : jamais montrée dans la boutique.
Robux.revive = { id = "Revive", product = 3755420229, items = {}, coins = 0 } :: Offer -- 19

-- Paquets de pièces seules, créés sur Roblox, du plus petit au plus gros.
Robux.coinPacks = {} :: { Offer }
for _, offer in Robux.offers do
	if offer.product ~= 0 and offer.coins > 0 and #offer.items == 0 and not offer.chest then
		table.insert(Robux.coinPacks, offer)
	end
end
table.sort(Robux.coinPacks, function(a, b)
	return a.coins < b.coins
end)

-- Paquet à mettre en avant quand il manque `missing` pièces : le plus petit qui suffit, sinon le plus gros ; et ce qui
-- manquera encore après. nil : rien ne manque, ou aucun paquet. `packs` : du plus petit au plus gros.
function Robux.pickCoins(packs: { Offer }, missing: number): (Offer?, number)
	local biggest = packs[#packs]
	if missing <= 0 or not biggest then
		return nil, math.max(missing, 0)
	end
	for _, offer in packs do
		if offer.coins >= missing then
			return offer, 0
		end
	end
	return biggest, missing - biggest.coins
end

function Robux.byProduct(product: number): Offer?
	if product ~= 0 and product == Robux.revive.product then
		return Robux.revive
	end
	for _, offer in Robux.offers do
		if product ~= 0 and offer.product == product then
			return offer
		end
	end
	return nil
end

-- Offre qui vend cet objet (ou ce coffre) tout seul, si elle existe sur Roblox.
function Robux.forItem(id: string): Offer?
	for _, offer in Robux.offers do
		if offer.product ~= 0 and offer.id == id then
			return offer
		end
	end
	return nil
end

-- L'offre peut être proposée : créée sur Roblox, dans les temps, et aucun de ses objets déjà possédé (le lot des trois
-- auras n'est plus proposé à qui en a une). `firstSeen` : première partie du joueur (os.time), 0 = pas encore connue.
function Robux.available(offer: Offer, owned: { [string]: boolean }, firstSeen: number, now: number): boolean
	if offer.product == 0 or (offer.days and now >= firstSeen + offer.days * 86400) then
		return false
	end
	for _, id in offer.items do
		if owned[id] then
			return false
		end
	end
	return true
end

return Robux
