--!strict
-- Catalogue de la boutique en pièces (GAME.md, section 9, « Catalogue de lancement », issue #54). Données seulement :
-- les noms et les prix sont du game design (côté marketing). Lisible par les joueurs : jamais de secret ici.
-- - id : identifiant stable, gardé dans les sauvegardes (Owned, Equipped) et nom des effets dans
--   ReplicatedStorage.Assets.Cosmetics.<Catégorie>.<id> (#160). Ne jamais renommer un id.
-- - price : nil = jamais vendu en pièces. C'est le cas des légendaires et des mythiques : coffre (#172) ou Robux seulement.
-- - category : le nom de l'onglet de la boutique et du dossier d'effets.
-- Le serveur reprend toujours le prix d'ici (Systems/Shop) : celui affiché par le client ne compte pas.

export type Category = "Trails" | "Auras" | "Figures" | "Counters" | "Emotes"
export type Rarity = "Common" | "Rare" | "Epic" | "Legendary" | "Mythic"
export type Item = { id: string, name: string, category: Category, rarity: Rarity, price: number? }
-- odds : chance en % de chaque rareté (somme : 100). Dans une rareté, tous les objets ont la même chance.
export type Chest = { id: string, name: string, rarity: Rarity, price: number, odds: { [Rarity]: number } }

local Catalog = {}

-- ponytail: essais en Studio seulement (#159) : 300 pièces offertes et sauvegarde en mémoire (Systems/PlayerData).
Catalog.studioTest = if game:GetService("RunService"):IsStudio() then { coins = 300 } else nil

Catalog.categories = { "Trails", "Auras", "Figures", "Counters", "Emotes" } :: { Category }
Catalog.rarities = { "Common", "Rare", "Epic", "Legendary", "Mythic" } :: { Rarity } -- du commun au mythique

-- Prix en pièces par rareté (GAME.md, section 9). Pas de prix : pas vendu en pièces.
Catalog.prices = { Common = 500, Rare = 2000, Epic = 6000 } :: { [Rarity]: number }

-- Coffres de l'onglet CHESTS (#172). EXEMPLES : prix et chances à fixer par Gwendal, rien n'est encore en vente.
-- TODO(Paul) : tirage et vente côté serveur, avec PolicyService (ArePaidRandomItemsRestricted). La boutique affiche des
-- chances égales entre les objets d'une rareté (Shop.oddsDetails) : un tirage qui écarte les doublons doit la changer aussi.
Catalog.chests = {
	{
		id = "CommonChest",
		name = "Common Chest",
		rarity = "Common",
		price = 300,
		odds = { Common = 85, Rare = 13, Epic = 1.89, Legendary = 0.1, Mythic = 0.01 },
	},
	{
		id = "RareChest",
		name = "Rare Chest",
		rarity = "Rare",
		price = 1200,
		odds = { Rare = 90, Epic = 9.45, Legendary = 0.5, Mythic = 0.05 },
	},
	{
		id = "EpicChest",
		name = "Epic Chest",
		rarity = "Epic",
		price = 4500,
		odds = { Epic = 97.9, Legendary = 2, Mythic = 0.1 },
	},
} :: { Chest }

local function item(id: string, name: string, category: Category, rarity: Rarity): Item
	return { id = id, name = name, category = category, rarity = rarity, price = Catalog.prices[rarity] }
end

Catalog.items = {
	-- Traînées de dash (10)
	item("InkStroke", "Ink Stroke", "Trails", "Common"),
	item("PetalStorm", "Petal Storm", "Trails", "Common"),
	item("Static", "Static", "Trails", "Common"),
	item("FlameStreak", "Flame Streak", "Trails", "Common"),
	item("WindRush", "Wind Rush", "Trails", "Common"),
	item("PhantomStep", "Phantom Step", "Trails", "Rare"),
	item("HeroLanding", "Hero Landing", "Trails", "Rare"),
	item("IceBreaker", "Ice Breaker", "Trails", "Rare"),
	item("ThunderGod", "Thunder God", "Trails", "Epic"),
	item("Eclipse", "Eclipse", "Trails", "Legendary"),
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
	item("FrostAura", "Frost Aura", "Auras", "Rare"),
	item("JungleTwister", "Jungle Twister", "Auras", "Rare"),
	item("LivingInk", "Living Ink", "Auras", "Rare"),
	item("Chainbound", "Chainbound", "Auras", "Rare"),
	item("Interference", "Interference", "Auras", "Rare"),
	item("SoulFire", "Soul Fire", "Auras", "Rare"),
	item("Wildfire", "Wildfire", "Auras", "Rare"),
	item("SakuraTwister", "Sakura Twister", "Auras", "Rare"),
	item("BlackIce", "Black Ice", "Auras", "Epic"),
	item("RavenMoon", "Raven Moon", "Auras", "Epic"),
	item("AbyssCall", "Abyss Call", "Auras", "Epic"),
	item("NineTails", "Nine Tails", "Auras", "Epic"),
	item("Timekeeper", "Timekeeper", "Auras", "Epic"),
	item("Sagittarius", "Sagittarius", "Auras", "Epic"),
	-- Styles de figures (11 ; le 12e, TotalEclipse, est mythique : il attend les coffres, #172)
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
	item("TigerInstinct", "Tiger Instinct", "Figures", "Legendary"),
	-- Compteurs de combo (0) : pas encore dessinés (#160)
	-- Emotes (16)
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
	item("CleanCut", "Clean Cut", "Emotes", "Legendary"),
	-- Les 4 grandes auras (objets et code : #332), chacune avec son emote
	item("KingsAura", "King's Aura", "Auras", "Legendary"),
	item("JadeDragon", "Jade Dragon", "Auras", "Legendary"),
	item("Puppeteer", "Puppeteer", "Auras", "Legendary"),
	item("EclipseAura", "Eclipse", "Auras", "Mythic"),
} :: { Item }

-- id → objet
Catalog.byId = {} :: { [string]: Item }
for _, entry in Catalog.items do
	Catalog.byId[entry.id] = entry
end

return Catalog
