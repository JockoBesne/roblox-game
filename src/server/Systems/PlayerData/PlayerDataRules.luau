--!strict
-- Contenu de la sauvegarde d'un joueur (GAME.md, section 8) et règles pures qui la modifient.
-- Ajouter un champ = l'ajouter à template() : ProfileStore le complète dans les anciennes sauvegardes (Reconcile).
-- Jamais de renommage ni de suppression d'un champ sans migration.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Catalog = require(ReplicatedStorage.Shared.Catalog)
local Config = require(ReplicatedStorage.Shared.Config)
local Daily = require(ReplicatedStorage.Shared.Daily)
local AchievementRules = require(script.Parent.Parent.Achievements.AchievementRules)
local ChestRules = require(script.Parent.Parent.Chests.ChestRules)
local CodeRules = require(script.Parent.Parent.Codes.CodeRules)
local DailyRules = require(script.Parent.Parent.Daily.DailyRules)
local PassRules = require(script.Parent.Parent.Pass.PassRules)
local RunStatsRules = require(script.Parent.Parent.RunStats.RunStatsRules)
local TrainingRules = require(script.Parent.Parent.Training.TrainingRules)
local Equipped = require(ReplicatedStorage.Shared.Util.Equipped)
local Leaderboard = require(ReplicatedStorage.Shared.Util.Leaderboard)
local Level = require(ReplicatedStorage.Shared.Util.Level)
local Pass = require(ReplicatedStorage.Shared.Pass)
local Settings = require(ReplicatedStorage.Shared.Util.Settings)

local RECEIPTS = 100 -- reçus gardés

local PlayerDataRules = {}

-- Dernière Coupe jouée, montrée une fois au retour au hub (récap, #163). Seen : déjà montrée.
export type Run = {
	Arena: number, -- arène atteinte (rang dans Config.Arena.Order)
	Wave: number, -- vague atteinte
	Won: boolean, -- vague finale survécue
	Score: number,
	Coins: number, -- pièces gagnées pendant la Coupe
	XP: number, -- XP gagnée
	NewRecord: boolean, -- meilleur score battu
	NewArena: boolean, -- arène jamais atteinte avant cette Coupe
	Stats: RunStatsRules.Counts, -- temps, combo, esquives, dashs… (Systems/RunStats) ; absent des vieilles sauvegardes
	Seen: boolean,
}

-- Ce que la partie sait d'une Coupe finie, pour un joueur (Systems/PlayerData).
export type Cup = {
	wave: number,
	won: boolean,
	score: number,
	coins: number,
	newArena: boolean,
	stats: RunStatsRules.Counts?,
	crown: boolean?, -- dernier survivant ou vainqueur (Systems/Crown)
	friend: boolean?, -- un ami Roblox sur le serveur (Systems/Friends)
}

export type Data = {
	Coins: number, -- porte-monnaie (les pièces de la manche en cours sont l'attribut Coins du Player)
	RoundsPlayed: number, -- manches jouées jusqu'au bout, même éliminé
	Wins: number, -- arènes vaincues
	BestWave: number, -- meilleure vague atteinte
	BestArena: number, -- arènes atteintes, 0 à #Config.Arena.Order (portails du hub, #157)
	Owned: { [string]: boolean }, -- objets du catalogue possédés (id → true), boutique #158
	Equipped: { [string]: string }, -- objet équipé par catégorie (catégorie → id ; emotes : Util/Equipped.EMOTE_SLOTS)
	EmoteSlots: number, -- emplacements d'emotes achetés, en plus de Config.EmoteSlots.Free
	BestScore: number, -- meilleur score d'une Coupe
	XP: number, -- niveau calculé par Shared/Util/Level
	XPVersion: number, -- 0 = ancienne courbe d'XP (avant le 22/12/2026), convertie au chargement (sanitize)
	LastRun: Run, -- récap du retour au hub
	Settings: Settings.Data, -- menu Réglages : touches et volume (Systems/Settings)
	Achievements: { [string]: number }, -- succès débloqués : id → date (os.time), Systems/Achievements
	Progress: { [string]: number }, -- compteurs des succès (AchievementRules)
	Crown: boolean, -- a gagné sa dernière Coupe : couronne au hub
	Title: string, -- id du succès dont le titre est porté, "" = aucun
	Showcase: { string }, -- ids des succès en vitrine sur la carte du joueur (AchievementRules.SHOWCASE)
	CardBorder: number, -- cadre choisi pour sa carte : un niveau de Level.borders, 0 = suit son niveau
	BarBorder: number, -- pareil pour la barre d'XP
	AvatarBorder: number, -- pareil pour le portrait affiché en partie
	Totals: RunStatsRules.Counts, -- cumul de toutes les Coupes finies depuis le 22/12/2026 (onglet STATS)
	Gift: DailyRules.Gift, -- cadeau de connexion (Systems/Daily)
	Challenges: DailyRules.Challenges, -- défis du jour (Systems/Daily)
	Weekly: DailyRules.Weekly, -- défi de la semaine (Systems/Daily)
	Codes: { [string]: boolean }, -- codes cadeaux déjà utilisés (Systems/Codes)
	Pass: Pass.State, -- passe de saison (Systems/Pass)
	Training: TrainingRules.Data, -- entraînement dans les arènes (Systems/Training)
	Receipts: { string }, -- derniers reçus Roblox déjà honorés, le plus récent à la fin (Systems/Purchases)
	Chests: ChestRules.State, -- coffres : garantie du violet, limite du jour (Systems/Chests)
	FirstSeen: number, -- première visite (os.time) : offre de bienvenue (Shared/Robux) ; 0 = pas encore notée
	Tutorial: number, -- tuto (Shared/Tutorial) : 0 = à faire, 1 = fait ou passé, 2 = première partie lancée, 3 = portails expliqués
	AdminMode: boolean, -- en mode admin (Systems/Admin, qui ne le lit que pour les comptes de Testers)
	TeamLevel: boolean, -- compte de l'équipe : a déjà reçu son niveau de départ (unlockAll)
}

local function emptyRun(): Run
	return {
		Arena = 0,
		Wave = 0,
		Won = false,
		Score = 0,
		Coins = 0,
		XP = 0,
		NewRecord = false,
		NewArena = false,
		Stats = RunStatsRules.empty(),
		Seen = true, -- rien à montrer
	}
end

function PlayerDataRules.template(): Data
	return {
		Coins = 0,
		RoundsPlayed = 0,
		Wins = 0,
		BestWave = 0,
		BestArena = 0,
		Owned = {},
		Equipped = {},
		EmoteSlots = 0,
		BestScore = 0,
		XP = 0,
		XPVersion = 0,
		LastRun = emptyRun(),
		Settings = Settings.default(),
		Achievements = {},
		Progress = {},
		Crown = false,
		Title = "",
		Showcase = { "", "", "" },
		CardBorder = 0,
		BarBorder = 0,
		AvatarBorder = 0,
		Totals = RunStatsRules.empty(),
		Gift = DailyRules.emptyGift(),
		Challenges = DailyRules.emptyChallenges(),
		Weekly = DailyRules.emptyWeekly(),
		Codes = {},
		Pass = PassRules.empty(),
		Training = TrainingRules.empty(),
		Receipts = {},
		Chests = ChestRules.empty(),
		FirstSeen = 0,
		Tutorial = 0,
		AdminMode = false,
		TeamLevel = false,
	}
end

-- Emplacements d'emotes ouverts : ceux offerts et ceux achetés.
function PlayerDataRules.emoteSlots(data: Data): number
	return Config.EmoteSlots.Free + data.EmoteSlots
end

local BORDERS = { "CardBorder", "BarBorder", "AvatarBorder" } -- champs que setBorder peut écrire

-- Même type que la valeur de départ ; un nombre est fini et positif ou nul (tous les compteurs de la sauvegarde).
local function valid(value: any, default: any): boolean
	if typeof(value) ~= typeof(default) then
		return false
	end
	return typeof(value) ~= "number" or (value >= 0 and value < math.huge) -- faux aussi pour NaN
end

-- Sauvegarde abîmée (champ du mauvais type) : le champ repart de sa valeur de départ plutôt que de tout bloquer.
function PlayerDataRules.sanitize(data: Data)
	local raw = data :: any
	for key, value in PlayerDataRules.template() :: any do
		if not valid(raw[key], value) then
			raw[key] = value
		end
	end
	-- Ancienne courbe (20 × (N − 1)² XP pour le niveau N, 100 au plus) : le joueur garde son niveau et son avancée.
	if raw.XPVersion < 1 then
		local old = math.min(math.sqrt(raw.XP / 20) + 1, 100)
		local level = math.floor(old)
		raw.XP = math.floor(Level.xpAt(level) + (old - level) * (Level.xpAt(level + 1) - Level.xpAt(level)))
		raw.XPVersion = 1
	end
	for _, field in BORDERS do
		if not Level.canWear(raw[field], Level.of(raw.XP)) then
			raw[field] = 0
		end
	end
	-- Tuto ajouté le 28/12/2026 : ceux qui ont déjà joué ne le voient pas.
	if raw.Tutorial == 0 and (raw.RoundsPlayed > 0 or raw.XP > 0) then
		raw.Tutorial = 2
	end
	raw.Settings = Settings.clean(raw.Settings)
	raw.Totals = RunStatsRules.clean(raw.Totals)
	AchievementRules.sanitize(raw)
	DailyRules.sanitize(raw)
	CodeRules.sanitize(raw)
	PassRules.sanitize(raw)
	TrainingRules.sanitize(raw)
	-- Déjà passé par l'AFK FARM : la visite des portails (Controllers/PortalTour) n'a plus rien à lui apprendre.
	if raw.Tutorial == 2 and next(raw.Training.Reps) then
		raw.Tutorial = 3
	end
	ChestRules.sanitize(raw)
	local receipts = {}
	for _, id in raw.Receipts do
		if typeof(id) == "string" then
			table.insert(receipts, id)
		end
	end
	raw.Receipts = receipts
	-- Statistiques nettoyées à part : abîmées, elles repartent de zéro sans faire perdre un récap pas encore vu.
	raw.LastRun.Stats = RunStatsRules.clean(raw.LastRun.Stats)
	for key, value in emptyRun() :: any do
		if raw.LastRun[key] == nil then
			raw.LastRun[key] = value -- champ ajouté après cette sauvegarde (ex. : Stats)
		elseif not valid(raw.LastRun[key], value) then
			raw.LastRun = emptyRun()
			break
		end
	end
	-- Tables : seulement des clés et valeurs du bon type.
	for id, owned in raw.Owned do
		if typeof(id) ~= "string" or owned ~= true then
			raw.Owned[id] = nil
		end
	end
	raw.EmoteSlots = math.min(math.floor(raw.EmoteSlots), #Config.EmoteSlots.Prices)
	-- Équipé : un objet du catalogue, de cette catégorie, possédé, dans un emplacement ouvert (un id retiré du catalogue est déséquipé,
	-- mais reste dans Owned : on ne reprend jamais un achat).
	for key, id in raw.Equipped do
		local entry = if typeof(id) == "string" then Catalog.byId[id] else nil
		local slot = table.find(Equipped.EMOTE_SLOTS, key)
		if
			not entry
			or entry.category ~= Equipped.category(key)
			or not raw.Owned[id]
			or (slot and slot > PlayerDataRules.emoteSlots(raw))
		then
			raw.Equipped[key] = nil
		end
	end
end

-- Compte testeur (Systems/PlayerData) : tout ce qui s'achète ou se débloque est ouvert. Ne retire jamais rien ; les
-- victoires, records et répétitions de l'arène libre restent ceux du joueur. Le niveau de départ (Config.Level.Team) n'est
-- donné qu'une fois : ensuite il monte avec l'XP gagnée, ou se choisit dans le menu admin.
function PlayerDataRules.unlockAll(data: Data)
	for _, item in Catalog.all do
		if item.id ~= Catalog.gift then
			data.Owned[item.id] = true
		end
	end
	data.EmoteSlots = #Config.EmoteSlots.Prices
	data.Coins = math.max(data.Coins, 1000000)
	if not data.TeamLevel then
		data.TeamLevel = true
		data.XP = Level.xpAt(Config.Level.Team)
	end
	data.BestArena = #Config.Arena.Order
	PassRules.refresh(data)
	data.Pass.Gold = true
	data.Pass.Stars = Pass.tiers * Pass.starsPerTier
end

-- Aura cadeau (Catalog.gift) : seulement au compte `owner` (nil ou autre chose qu'un numéro de compte : personne).
function PlayerDataRules.giveGift(data: Data, userId: number, owner: string?)
	if owner == tostring(userId) then
		data.Owned[Catalog.gift] = true
	end
end

-- Carte publique du joueur (podium du hub), d'après une sauvegarde déjà nettoyée.
function PlayerDataRules.card(data: Data): Leaderboard.Card
	return {
		l = Level.of(data.XP),
		b = data.CardBorder,
		a = data.AvatarBorder,
		t = data.Title,
		s = table.clone(data.Showcase),
		k = {
			AchievementRules.stat(data, "Wins"),
			AchievementRules.stat(data, "BestCombo"),
			AchievementRules.stat(data, "Wave"),
		},
	}
end

-- Bordure choisie pour la carte, la barre d'XP ou le portrait (0 = suivre le niveau). Vrai si ça change quelque chose.
function PlayerDataRules.setBorder(data: Data, field: string, border: number): boolean
	if not table.find(BORDERS, field) or not Level.canWear(border, Level.of(data.XP)) then
		return false
	end
	local saved = data :: any
	if saved[field] == border then
		return false
	end
	saved[field] = border
	return true
end

-- Reçu Roblox `id` (achat ou pub) : vrai la première fois seulement, pour ne jamais donner deux fois la même chose.
function PlayerDataRules.receive(data: Data, id: string): boolean
	if table.find(data.Receipts, id) then
		return false
	end
	table.insert(data.Receipts, id)
	if #data.Receipts > RECEIPTS then
		table.remove(data.Receipts, 1)
	end
	return true
end

-- Pièces gagnées : seulement un entier positif (jamais de retrait par cette voie).
function PlayerDataRules.addCoins(data: Data, amount: number)
	if amount == amount and amount > 0 and amount < math.huge then
		data.Coins += math.floor(amount)
	end
end

-- Arène n° `arena` atteinte (rang dans Config.Arena.Order) : on garde la plus loin. Vrai si elle est nouvelle.
function PlayerDataRules.recordArena(data: Data, arena: number): boolean
	if arena == arena and arena >= 1 and arena < math.huge and math.floor(arena) > data.BestArena then
		data.BestArena = math.floor(arena)
		return true
	end
	return false
end

-- Fin de manche pour un joueur qui l'a jouée jusqu'au bout.
function PlayerDataRules.recordRound(data: Data, waveReached: number, won: boolean)
	data.RoundsPlayed += 1
	data.BestWave = math.max(data.BestWave, waveReached)
	if won then
		data.Wins += 1
	end
end

-- Arène (rang dans Config.Arena.Order) de la vague `wave` : une toutes les WavesPerArena vagues.
local function arenaOf(wave: number): number
	return math.clamp(math.ceil(wave / Config.Round.WavesPerArena), 1, #Config.Arena.Order)
end

-- Bonus « un ami sur le serveur » et passe Or, additionnés, à l'entier.
function PlayerDataRules.withBonus(xp: number, friend: boolean?, gold: boolean?): number
	local bonus = (if friend then Config.Level.FriendBonus else 0) + (if gold then Pass.perks.XP else 0)
	return math.floor(xp * (1 + bonus) + 1e-6)
end

-- XP d'une Coupe finie à la vague `wave` : score × multiplicateur de l'arène atteinte (aussi montrée dans le récap
-- de la partie, Systems/RunStats). Rien sans vague survécue : sinon mourir exprès puis « Rejouer » paierait.
function PlayerDataRules.cupXP(wave: number, won: boolean, score: number, friend: boolean?, gold: boolean?): number
	if not won and wave <= 1 then
		return 0
	end
	local level = Config.Level
	local multiplier = if won then level.WinMultiplier else level.ArenaMultiplier[arenaOf(wave)]
	return PlayerDataRules.withBonus(math.max(math.floor(score), 0) * multiplier, friend, gold)
end

-- Fin de Coupe pour un joueur qui l'a jouée jusqu'au bout (même éliminé) : records, XP, défis du jour et récap du
-- retour au hub. `now` (os.time) et `rng` (tirage des défis) : à remplacer dans les tests.
function PlayerDataRules.finishCup(data: Data, cup: Cup, now: number?, rng: Random?)
	PlayerDataRules.recordRound(data, cup.wave, cup.won)
	data.Crown = cup.crown == true
	local today = Daily.day(now or os.time())
	-- Éliminé dès la vague 1 : ne compte pas pour Marathon, comme pour les défis (sinon mourir exprès suffirait).
	AchievementRules.finishCup(data, cup.won, if cup.won or cup.wave > 1 then today else nil)
	DailyRules.addCup(data, cup, today, rng or Random.new())
	PassRules.addStars(data, PassRules.cupStars(cup.wave, cup.won), today)
	local stats = RunStatsRules.clean(cup.stats)
	RunStatsRules.addTo(data.Totals, stats)
	local xp = PlayerDataRules.cupXP(cup.wave, cup.won, cup.score, cup.friend, PassRules.gold(data))
	local record = cup.score > data.BestScore
	Level.gain(data, xp)
	data.BestScore = math.max(data.BestScore, cup.score)
	data.LastRun = {
		Arena = arenaOf(cup.wave), -- celle où le joueur est arrivé, même s'il est parti avant la fin
		Wave = cup.wave,
		Won = cup.won,
		Score = cup.score,
		Coins = cup.coins,
		XP = xp,
		NewRecord = record,
		NewArena = cup.newArena,
		Stats = stats,
		Seen = false,
	}
end

return PlayerDataRules
