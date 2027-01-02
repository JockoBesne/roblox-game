--!strict
-- Catalogue de la boutique en pièces (GAME.md, section 9, « Catalogue de lancement », issue #54). Données seulement :
-- les noms et les prix sont du game design (côté marketing). Lisible par les joueurs : jamais de secret ici.
-- - id : identifiant stable, gardé dans les sauvegardes (Owned, Equipped) et nom des effets dans
--   ReplicatedStorage.Assets.Cosmetics.<Catégorie>.<id> (#160). Ne jamais renommer un id.
-- - category : le nom de l'onglet de la boutique et du dossier d'effets.
-- Le serveur reprend toujours le prix d'ici (Systems/Shop) : celui affiché par le client ne compte pas.

export type Category = "Trails" | "Auras" | "Figures" | "Emotes"
export type Rarity = "Common" | "Rare" | "Epic" | "Legendary" | "Mythic"
export type Item = { id: string, name: string, category: Category, rarity: Rarity, price: number }
-- Coffre (#172). price : en pièces, nil = en Robux. odds : chance en % de chaque rareté (somme : 100). only : les seuls objets
-- d'une rareté que le coffre contient (Util/ChestOdds.pool). refund : pièces rendues quand le joueur a tout de la rareté tirée.
-- spill : quand il a tout d'une rareté, sa part passe à celle-ci. pity : au after-ième coffre d'affilée sans légendaire ni
-- mythique, ces chances remplacent odds.
export type Chest = {
	id: string, -- son nom : Texts.ShopChests
	rarity: Rarity,
	price: number?,
	odds: { [Rarity]: number },
	only: { [Rarity]: { string } },
	refund: number,
	spill: { [Rarity]: Rarity }?,
	pity: { after: number, odds: { [Rarity]: number } }?,
}

local Catalog = {}

-- ponytail: essais en Studio seulement (#159) : 300 pièces offertes et sauvegarde en mémoire (Systems/PlayerData).
Catalog.studioTest = if game:GetService("RunService"):IsStudio() then { coins = 300 } else nil

Catalog.categories = { "Trails", "Auras", "Figures", "Emotes" } :: { Category }
Catalog.rarities = { "Common", "Rare", "Epic", "Legendary", "Mythic" } :: { Rarity } -- du commun au mythique

-- Prix par rareté (GAME.md, section 9). Pas de mythique : jamais en pièces.
Catalog.prices = { Common = 500, Rare = 2000, Epic = 6000, Legendary = 15000 } :: { [Rarity]: number }

-- `price` : seulement pour Tiger Instinct, le grand but de ceux qui ne paient pas.
local function item(id: string, name: string, category: Category, rarity: Rarity, price: number?): Item
	return { id = id, name = name, category = category, rarity = rarity, price = price or Catalog.prices[rarity] }
end

Catalog.items = {
	-- Traînées de dash (12 ; Blackout, mythique, et Boneyard, légendaire, sont dans Catalog.reserved)
	item("InkStroke", "Ink Stroke", "Trails", "Common"),
	item("PetalStorm", "Petal Storm", "Trails", "Common"),
	item("Static", "Static", "Trails", "Common"),
	item("FlameStreak", "Flame Streak", "Trails", "Common"),
	item("WindRush", "Wind Rush", "Trails", "Common"),
	item("PhantomStep", "Phantom Step", "Trails", "Rare"),
	item("HeroLanding", "Hero Landing", "Trails", "Rare"),
	item("IceBreaker", "Ice Breaker", "Trails", "Rare"),
	item("ThunderGod", "Thunder God", "Trails", "Epic"),
	item("GreatWave", "Great Wave", "Trails", "Epic"),
	item("Thorns", "Thorns", "Trails", "Epic"),
	item("Rift", "Rift", "Trails", "Epic"),
	-- Auras, toutes de BBCypher
	item("SpiritGlow", "Spirit Glow", "Auras", "Common"),
	item("GhostFog", "Ghost Fog", "Auras", "Common"),
	item("LuckySpark", "Lucky Spark", "Auras", "Common"),
	item("LiveWire", "Live Wire", "Auras", "Common"),
	item("CosmicHaze", "Cosmic Haze", "Auras", "Common"),
	item("ToxicCloud", "Toxic Cloud", "Auras", "Common"),
	item("EmberDrift", "Ember Drift", "Auras", "Common"),
	item("ZenMist", "Zen Mist", "Auras", "Common"),
	item("Overheat", "Overheat", "Auras", "Common"),
	item("ThousandCuts", "Thousand Cuts", "Auras", "Common"),
	item("Sirocco", "Sirocco", "Auras", "Common"),
	item("Wisps", "Wisps", "Auras", "Common"),
	item("Downpour", "Downpour", "Auras", "Common"),
	item("BassDrop", "Bass Drop", "Auras", "Common"),
	item("SeaSpray", "Sea Spray", "Auras", "Common"),
	item("BattleAura", "Battle Aura", "Auras", "Rare"),
	item("Overcharged", "Overcharged", "Auras", "Rare"),
	item("JungleTwister", "Jungle Twister", "Auras", "Rare"),
	item("LivingInk", "Living Ink", "Auras", "Rare"),
	item("Chainbound", "Chainbound", "Auras", "Rare"),
	item("Interference", "Interference", "Auras", "Rare"),
	item("SoulFire", "Soul Fire", "Auras", "Rare"),
	item("Wildfire", "Wildfire", "Auras", "Rare"),
	item("SakuraTwister", "Sakura Twister", "Auras", "Rare"),
	item("BlackIce", "Black Ice", "Auras", "Epic"),
	item("AbyssCall", "Abyss Call", "Auras", "Epic"),
	item("Sagittarius", "Sagittarius", "Auras", "Epic"),
	item("Medusa", "Medusa", "Auras", "Epic"),
	-- Styles de figures (13 ; le 12e, TotalEclipse, est mythique : il attend les coffres, #172)
	item("Shinobi", "Shinobi", "Figures", "Common"),
	item("FreeRunner", "Free Runner", "Figures", "Common"),
	item("BBoy", "B-Boy", "Figures", "Common"),
	item("PerfectTen", "Perfect Ten", "Figures", "Common"),
	item("CrashDummy", "Crash Dummy", "Figures", "Common"),
	item("MartialSpirit", "Martial Spirit", "Figures", "Rare"),
	item("PrimaDonna", "Prima Donna", "Figures", "Rare"),
	item("ZeroGravity", "Zero Gravity", "Figures", "Rare"),
	item("Showstopper", "Showstopper", "Figures", "Epic"),
	item("SkySurfer", "Sky Surfer", "Figures", "Epic"),
	item("Valkyrie", "Valkyrie", "Figures", "Epic"),
	item("Matador", "Matador", "Figures", "Epic"),
	item("TigerInstinct", "Tiger Instinct", "Figures", "Legendary", 40000),
	-- Emotes (16 ; la 17e, CleanCut, se vend en Robux)
	item("PeaceSign", "Peace Sign", "Emotes", "Common"),
	item("Clap", "Clap", "Emotes", "Common"),
	item("LetsGo", "Let's Go!", "Emotes", "Common"),
	item("StadiumWave", "Stadium Wave", "Emotes", "Common"),
	item("Facepalm", "Facepalm", "Emotes", "Common"),
	item("Jawline", "Jawline", "Emotes", "Common"),
	item("DustOff", "Dust Off", "Emotes", "Common"),
	item("TooCool", "Too Cool", "Emotes", "Rare"),
	item("HypeHorn", "Hype Horn", "Emotes", "Rare"),
	item("VillainArc", "Villain Arc", "Emotes", "Rare"),
	item("AboveYou", "Above You", "Emotes", "Rare"),
	item("AuraFarmer", "Aura Farmer", "Emotes", "Rare"),
	item("PowerUp", "Power Up", "Emotes", "Epic"),
	item("DontLookBack", "Don't Look Back", "Emotes", "Epic"),
	item("Untouchable", "Untouchable", "Emotes", "Epic"),
	item("Checkmate", "Checkmate", "Emotes", "Epic"),
} :: { Item }

-- Objets jamais vendus en pièces : absents de la boutique, et leur prix infini rend l'achat impossible. Celui qui en a
-- déjà un le garde et peut le porter. Seul le compte testeur les a tous, sauf Catalog.gift (Systems/PlayerData).
local function reserved(id: string, name: string, category: Category, rarity: Rarity): Item
	return { id = id, name = name, category = category, rarity = rarity, price = math.huge }
end
Catalog.reserved = {
	reserved("FrostAura", "Frost Aura", "Auras", "Rare"), -- offre de bienvenue (#323)
	reserved("RavenMoon", "Raven Moon", "Auras", "Epic"), -- ces trois-là : en Robux (#323)
	reserved("NineTails", "Nine Tails", "Auras", "Epic"),
	reserved("Timekeeper", "Timekeeper", "Auras", "Epic"),
	reserved("KingsAura", "King's Aura", "Auras", "Legendary"), -- passe Or, dernier palier (Pass.items)
	reserved("JadeDragon", "Jade Dragon", "Auras", "Legendary"),
	reserved("Puppeteer", "Puppeteer", "Auras", "Legendary"),
	reserved("CleanCut", "Clean Cut", "Emotes", "Legendary"),
	reserved("Boneyard", "Boneyard", "Trails", "Legendary"), -- coffre violet seulement
	reserved("EclipseAura", "Eclipse", "Auras", "Mythic"),
	reserved("Eclipse", "Blackout", "Trails", "Mythic"), -- id inchangé : il est dans les sauvegardes
	reserved("Unbreakable", "Unbreakable", "Auras", "Legendary"), -- Catalog.gift
} :: { Item }
-- Cadeau de BBCypher à une seule joueuse (#201) : jamais vendu ni tiré, même un compte testeur ne l'a pas.
Catalog.gift = "Unbreakable"

-- Coffres de l'onglet CHESTS (chiffres de Gwendal, #337, 27/12/2026). Tirage et vente : Systems/Chests.
-- Coffres en pièces par jour et par joueur. BBCypher propose de l'enlever (math.huge) : Gwendal doit confirmer.
Catalog.chestsPerDay = 5
local COIN_LEGENDARIES = { "Puppeteer", "CleanCut" }
Catalog.chests = {
	{
		id = "CommonChest",
		rarity = "Common",
		price = 300,
		odds = { Common = 85, Rare = 13.9, Epic = 1, Legendary = 0.1 },
		only = { Legendary = COIN_LEGENDARIES },
		refund = 100,
		spill = { Legendary = "Epic" },
	},
	{
		id = "RareChest",
		rarity = "Rare",
		price = 1200,
		odds = { Rare = 90, Epic = 9.5, Legendary = 0.5 },
		only = { Legendary = COIN_LEGENDARIES },
		refund = 400,
		spill = { Legendary = "Epic" },
	},
	-- La figure mythique Total Eclipse s'ajoute à Mythic une fois publiée (Config.FigureStyles).
	{
		id = "EpicChest",
		rarity = "Epic",
		price = 4500,
		odds = { Epic = 97, Legendary = 2.7, Mythic = 0.3 },
		only = {
			Legendary = { "Puppeteer", "CleanCut", "Boneyard" },
			Mythic = { "EclipseAura", "Eclipse" }, -- « Eclipse » : la traînée Blackout
		},
		refund = 1500,
		spill = { Legendary = "Mythic", Mythic = "Legendary" },
		pity = { after = 15, odds = { Legendary = 90, Mythic = 10 } :: { [Rarity]: number } },
	},
	{
		id = "LegendaryChest", -- 499 Robux (Shared/Robux)
		rarity = "Legendary",
		odds = { Legendary = 100 },
		only = { Legendary = { "JadeDragon", "Puppeteer", "CleanCut" } },
		refund = 0, -- jamais de doublon : il ne se vend plus à qui a les trois
	},
} :: { Chest }

Catalog.chestById = {} :: { [string]: Chest }
for _, chest in Catalog.chests do
	Catalog.chestById[chest.id] = chest
end

-- Tous les objets, réservés compris ; et id → objet
Catalog.all = table.move(Catalog.reserved, 1, #Catalog.reserved, #Catalog.items + 1, table.clone(Catalog.items))
Catalog.byId = {} :: { [string]: Item }
for _, entry in Catalog.all do
	Catalog.byId[entry.id] = entry
end

return Catalog
