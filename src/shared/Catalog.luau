--!strict
-- Catalogue de la boutique en pièces (GAME.md, section 9, « Catalogue de lancement », issue #54). Données seulement :
-- les noms et les prix sont du game design (côté marketing). Lisible par les joueurs : jamais de secret ici.
-- - id : identifiant stable, gardé dans les sauvegardes (Owned, Equipped) et nom des effets dans
--   ReplicatedStorage.Assets.Cosmetics.<Catégorie>.<id> (#160). Ne jamais renommer un id.
-- - category : le nom des mannequins du hub (Workspace.Hub.Mannequins.<Catégorie>) et de l'onglet de la boutique.
-- Le serveur reprend toujours le prix d'ici (Systems/Shop) : celui affiché par le client ne compte pas.

export type Category = "Trails" | "Auras" | "Figures" | "Counters" | "Emotes"
export type Rarity = "Common" | "Rare" | "Epic" | "Legendary"
export type Item = { id: string, name: string, category: Category, rarity: Rarity, price: number }

local Catalog = {}

-- ponytail: offre d'essai décidée par Paul (17/12/2026) : toutes les auras à 10 pièces, aussi dans le jeu publié,
-- pour que les testeurs les essaient. Ce qui est acheté reste acquis. Remettre nil pour revenir aux prix de GAME.md.
Catalog.testAuraPrice = 10 :: number?
-- ponytail: essais en Studio seulement (#159) : 300 pièces offertes et sauvegarde en mémoire (Systems/PlayerData).
Catalog.studioTest = if game:GetService("RunService"):IsStudio() then { coins = 300 } else nil

Catalog.categories = { "Trails", "Auras", "Figures", "Counters", "Emotes" } :: { Category }
Catalog.rarities = { "Common", "Rare", "Epic", "Legendary" } :: { Rarity } -- du commun au légendaire

-- Prix par rareté (GAME.md, section 9).
Catalog.prices = { Common = 500, Rare = 2000, Epic = 6000, Legendary = 15000 } :: { [Rarity]: number }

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
	-- Auras (4)
	item("SpiritGlow", "Spirit Glow", "Auras", "Common"),
	item("EmberDrift", "Ember Drift", "Auras", "Common"),
	item("BattleAura", "Battle Aura", "Auras", "Rare"),
	item("FrostAura", "Frost Aura", "Auras", "Rare"),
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
} :: { Item }

-- TEST BOUTIQUE (branche à ne pas fusionner) : auras de plus, en Studio seulement. Uniquement les nôtres
-- (docs/auras/map-nos-auras.rbxl), avec les noms de Gwendal (23/12/2026, PR 201) et leurs ids définitifs ; leurs images
-- ne sont lisibles que sur le PC de BBCypher tant qu'elles ne sont pas publiées. Épiques et légendaires : à ajouter quand
-- Gwendal aura donné leurs noms et leurs prix.
if game:GetService("RunService"):IsStudio() then
	for _, entry in
		{
			item("GhostFog", "Ghost Fog", "Auras", "Common"),
			item("ZenMist", "Zen Mist", "Auras", "Common"),
			item("LuckySpark", "Lucky Spark", "Auras", "Common"),
			item("LiveWire", "Live Wire", "Auras", "Common"),
			item("CosmicHaze", "Cosmic Haze", "Auras", "Common"),
			item("ToxicCloud", "Toxic Cloud", "Auras", "Common"),
			item("Overcharged", "Overcharged", "Auras", "Rare"),
			item("SoulFire", "Soul Fire", "Auras", "Rare"),
			item("Wildfire", "Wildfire", "Auras", "Rare"),
			item("SakuraTwister", "Sakura Twister", "Auras", "Rare"),
			item("JungleTwister", "Jungle Twister", "Auras", "Rare"),
		}
	do
		table.insert(Catalog.items, entry)
	end
end

-- id → objet
Catalog.byId = {} :: { [string]: Item }
for _, entry in Catalog.items do
	Catalog.byId[entry.id] = entry
end

local auraPrice = Catalog.testAuraPrice
if auraPrice then
	for _, entry in Catalog.items do
		if entry.category == "Auras" then
			entry.price = auraPrice
		end
	end
end

return Catalog
