--!strict
-- Règles pures des bonus : tirage des cartes et validation du choix. Testé dans tests/Cases/BonusRules_Test.luau.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local BonusData = require(ReplicatedStorage.Shared.BonusData)
local Config = require(ReplicatedStorage.Shared.Config)

local BonusRules = {}

export type Owned = { [string]: number } -- id → nombre de fois pris pendant la manche

-- Le joueur peut-il encore recevoir ce bonus ? (cumul max, Vie en plus inutile à 5 cœurs, légendaires seulement à
-- partir de la vague LegendaryFromWave). Les cartes joker restent proposées quand les deux cases sont pleines : on en remplace une, ou on jette.
function BonusRules.eligible(bonus: BonusData.Bonus, owned: Owned, lives: number, wave: number): boolean
	if bonus.max and (owned[bonus.id] or 0) >= bonus.max then
		return false
	end
	if bonus.id == "ExtraLife" and lives >= Config.Lives.Max then
		return false
	end
	if bonus.id == "Pact" and lives <= 1 then
		return false -- il coûte un cœur : jamais le dernier
	end
	if bonus.rarity == "Legendary" and wave < Config.Bonuses.LegendaryFromWave then
		return false
	end
	return true
end

-- Case (1 ou 2) où va une nouvelle carte joker : une case libre d'abord, sinon celle choisie par le joueur.
-- nil : les deux sont pleines et le choix ne désigne aucune case. `held` : BonusData.heldJokers.
function BonusRules.jokerSlot(held: { string }, chosen: number): number?
	local free = table.find(held, "")
	if free then
		return free
	end
	return if held[chosen] then chosen else nil
end

-- Poids d'une rareté au tirage : Trèfle et le niveau du joueur rendent les cartes joker plus fréquentes.
local function weight(rarity: BonusData.Rarity, clovers: number, boost: number): number
	local base = BonusData.rarityWeights[rarity]
	return if rarity == "Epic" or rarity == "Legendary"
		then base * Config.Bonuses.CloverWeight ^ clovers * (1 + boost)
		else base
end

-- Vitesse de marche, en multiple de la vitesse de base. `momentum` : Élan en cours (esquive en figure récente).
function BonusRules.speed(owned: Owned, lives: number, momentum: boolean): number
	local b = Config.Bonuses
	return 1
		+ 0.1 * (owned.LightFeet or 0)
		+ (if momentum then b.MomentumSpeed * (owned.Momentum or 0) else 0)
		+ (if lives == 1 and owned.Adrenaline then b.AdrenalineSpeed else 0)
end

-- Recharge du dash en secondes. `pact` : Pacte du vampire tenu (la carte peut avoir été remplacée).
function BonusRules.dashCooldown(owned: Owned, lives: number, pact: boolean): number
	local cooldown = Config.Dash.Cooldown
		- 0.5 * (owned.FastDash or 0)
		- (if lives == 1 and owned.Adrenaline then Config.Bonuses.AdrenalineCooldown else 0)
	return math.max(Config.Dash.MinCooldown, if pact then cooldown / 2 else cooldown)
end

-- Vrai si le combo vient de franchir un multiple de `every` (une esquive peut ajouter plusieurs points d'un coup).
function BonusRules.crossed(previous: number, combo: number, every: number): boolean
	return combo // every > previous // every
end

-- Cartes qui ne rapportent que des pièces : inutiles en entraînement.
local COINS_ONLY = { PiggyBank = true, ArenaKing = true, Grazer = true, Flawless = true }

-- Tire jusqu'à `count` cartes différentes : d'abord la rareté (60/28/10/2, parmi les raretés qui ont encore un bonus
-- possible), puis un bonus de cette rareté.
-- `wave` : vague qui vient de se terminer (0 si inconnue : pas de légendaire). `levelBoost` : Util/Level.boost.
-- `noCoins` : entraînement, sans pièces ; les cartes qui n'en font gagner que là ne sont pas proposées.
function BonusRules.draw(
	owned: Owned,
	lives: number,
	count: number,
	rng: Random,
	wave: number?,
	levelBoost: number?,
	noCoins: boolean?
): { string }
	local boost = levelBoost or 0
	local clovers = owned.Clover or 0
	local pool: { [BonusData.Rarity]: { string } } = {}
	for _, bonus in BonusData.list do
		if not (noCoins and COINS_ONLY[bonus.id]) and BonusRules.eligible(bonus, owned, lives, wave or 0) then
			local ids = pool[bonus.rarity] or {}
			table.insert(ids, bonus.id)
			pool[bonus.rarity] = ids
		end
	end

	local picked: { string } = {}
	for _ = 1, count do
		local total = 0
		for rarity, ids in pool do
			if #ids > 0 then
				total += weight(rarity :: BonusData.Rarity, clovers, boost)
			end
		end
		if total == 0 then
			break
		end
		local roll = rng:NextNumber() * total
		for rarity, ids in pool do
			if #ids > 0 then
				roll -= weight(rarity :: BonusData.Rarity, clovers, boost)
				if roll < 0 then
					table.insert(picked, table.remove(ids, rng:NextInteger(1, #ids)) :: string)
					break
				end
			end
		end
	end
	return picked
end

-- Le choix reçu fait-il partie de l'offre du joueur ?
function BonusRules.isValidChoice(offer: { string }?, id: string): boolean
	return offer ~= nil and table.find(offer, id) ~= nil
end

return BonusRules
