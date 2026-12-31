--!strict
-- Hub : ce que les écrans qui vendent en Robux ont en commun (Controllers/Shop et CoinOffer) : prix, paquets de pièces en
-- vente et dessins des lots. Prix toujours lus sur Roblox, qui les adapte à chaque joueur.
--   RobuxOffers.label(id) : « symbole Robux + prix » ; seulement BUY tant que le prix n'est pas arrivé.
--   RobuxOffers.coinPacks() : paquets de pièces en vente, du plus petit au plus gros.
--   RobuxOffers.picture(cadre, id) : dessin d'un lot, centré. nil si l'offre n'en a pas (un objet, un coffre).
--   RobuxOffers.changed : un prix vient d'arriver.

local MarketplaceService = game:GetService("MarketplaceService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Catalog = require(ReplicatedStorage.Shared.Catalog)
local Robux = require(ReplicatedStorage.Shared.Robux)
local Signal = require(ReplicatedStorage.Shared.Util.Signal)
local Texts = require(ReplicatedStorage.Shared.Texts)

local ROBUX = utf8.char(0xE002) -- symbole Robux des polices de Roblox
-- Lots et pièces : leur case dans la planche (art/monnaie/paquets.png, 3 x 2) et leur couleur, plus riche à chaque palier.
local SHEET, CELL = "rbxassetid://109030524828101", 320 -- px
local PACKS: { [string]: { cell: Vector2, rarity: Catalog.Rarity } } = {
	Coins1000 = { cell = Vector2.new(0, 0), rarity = "Common" },
	Coins5000 = { cell = Vector2.new(1, 0), rarity = "Rare" },
	Coins15000 = { cell = Vector2.new(2, 0), rarity = "Epic" },
	CoinPass = { cell = Vector2.new(0, 1), rarity = "Legendary" },
	Welcome = { cell = Vector2.new(1, 1), rarity = "Rare" },
	EpicPack = { cell = Vector2.new(2, 1), rarity = "Epic" },
}

local RobuxOffers = {
	Place = "Hub", -- hub seulement (Shared/Bootstrap)
	COIN_PASS = "CoinPass", -- id du game pass « Pièces x2 »
	changed = Signal.new() :: Signal.Signal<>,
}

local prices: { [string]: number } = {} -- par id d'offre
local withdrawn: { [string]: boolean } = {} -- Roblox a répondu, sans prix : retirée de la vente

function RobuxOffers.label(id: string): string
	local price = prices[id]
	return if price then `{ROBUX} {price}` else Texts.ShopBuy
end

function RobuxOffers.coinPacks(): { Robux.Offer }
	local list = {}
	for _, offer in Robux.coinPacks do
		if not withdrawn[offer.id] then
			table.insert(list, offer)
		end
	end
	return list
end

function RobuxOffers.rarity(id: string): Catalog.Rarity
	local pack = PACKS[id]
	return if pack then pack.rarity else "Epic"
end

function RobuxOffers.picture(parent: GuiObject, id: string): ImageLabel?
	local pack = PACKS[id]
	if not pack then
		return nil
	end
	local image = Instance.new("ImageLabel")
	image.Name = "Pack"
	image.AnchorPoint = Vector2.new(0.5, 0.5)
	image.BackgroundTransparency = 1
	image.Image = SHEET
	image.ImageRectOffset = pack.cell * CELL
	image.ImageRectSize = Vector2.one * CELL
	image.SizeConstraint = Enum.SizeConstraint.RelativeYY
	image.Position = UDim2.fromScale(0.5, 0.5)
	image.Size = UDim2.fromScale(0.98, 0.98)
	image.ZIndex = parent.ZIndex + 1
	image.Parent = parent
	return image
end

-- Prix demandé à Roblox (3 essais). Raté : le bouton dit seulement BUY, et la fenêtre de Roblox montre le prix.
local function ask(id: string, number: number, kind: Enum.InfoType)
	task.spawn(function()
		for try = 1, 3 do
			local ok, info = pcall(function()
				return MarketplaceService:GetProductInfoAsync(number, kind)
			end)
			if ok then
				if typeof(info.PriceInRobux) == "number" then
					prices[id] = info.PriceInRobux
				else
					withdrawn[id] = true
				end
				RobuxOffers.changed.fire()
				return
			end
			task.wait(3 * try)
		end
	end)
end

function RobuxOffers.start()
	for _, offer in Robux.offers do
		if offer.product ~= 0 then
			ask(offer.id, offer.product, Enum.InfoType.Product)
		end
	end
	if Robux.coinPass ~= 0 then
		ask(RobuxOffers.COIN_PASS, Robux.coinPass, Enum.InfoType.GamePass)
	end
end

return RobuxOffers
