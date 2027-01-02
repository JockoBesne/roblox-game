--!strict
-- Règles pures du passe de saison (Shared/Pass), sur la sauvegarde. `today` = Daily.day.
-- Testé dans tests/Cases/PassRules_Test.luau.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Pass = require(ReplicatedStorage.Shared.Pass)

-- Ce que ces règles lisent et écrivent de la sauvegarde (PlayerDataRules.Data).
type Data = { Coins: number, Owned: { [string]: boolean }, Pass: Pass.State }

local MAX_STARS = Pass.tiers * Pass.starsPerTier

local PassRules = {}

function PassRules.empty(): Pass.State
	return { Season = 0, Stars = 0, Gold = false, Claimed = {} }
end

-- Nouvelle saison : tout repart de zéro. Vrai si elle vient de commencer pour ce joueur.
-- Sauvegarde d'une saison plus récente (serveur resté sur l'ancienne version) : on n'y touche pas.
function PassRules.refresh(data: Data): boolean
	if data.Pass.Season >= Pass.season then
		return false
	end
	data.Pass = PassRules.empty()
	data.Pass.Season = Pass.season
	return true
end

-- Passe Or de la saison en cours : ses avantages (Pass.perks) comptent. Vérifie la saison : en partie, refresh n'est
-- pas passé.
function PassRules.gold(data: { Pass: Pass.State }): boolean
	return data.Pass.Gold and data.Pass.Season >= Pass.season
end

-- Étoiles gagnées (défi récupéré, Coupe finie) ; rien après la fin de la saison.
function PassRules.addStars(data: Data, amount: number, today: number)
	PassRules.refresh(data)
	if today < Pass.endDay and amount > 0 then
		data.Pass.Stars = math.min(data.Pass.Stars + math.floor(amount), MAX_STARS)
	end
end

-- Vagues survécues d'une Coupe : celle où on est éliminé ne compte pas.
function PassRules.cupStars(wave: number, won: boolean): number
	return math.max(if won then wave else wave - 1, 0) * Pass.starsPerWave
end

-- Achète le passe Or. Faux : déjà acheté, saison finie ou pas assez de pièces.
function PassRules.buy(data: Data, today: number): boolean
	PassRules.refresh(data)
	if data.Pass.Gold or today >= Pass.endDay or data.Coins < Pass.price then
		return false
	end
	data.Coins -= Pass.price
	data.Pass.Gold = true
	return true
end

-- Récupère une case. Renvoie les pièces données, et faux si elle n'est pas (ou plus) à récupérer.
function PassRules.claim(data: Data, tier: number, gold: boolean): (number, boolean)
	PassRules.refresh(data)
	local reward = Pass.reward(tier, gold)
	if not reward or not Pass.claimable(data.Pass, tier, gold) then
		return 0, false
	end
	data.Pass.Claimed[Pass.key(tier, gold)] = true
	if reward.item and not data.Owned[reward.item] then
		data.Owned[reward.item] = true
		return 0, true
	end
	data.Coins += reward.coins
	return reward.coins, true
end

-- Récupère toutes les cases prêtes. Renvoie les pièces données, et faux s'il n'y en avait aucune.
function PassRules.claimAll(data: Data): (number, boolean)
	local coins, some = 0, false
	for tier = 1, Pass.tiers do
		for _, gold in { false, true } do
			local given, taken = PassRules.claim(data, tier, gold)
			coins += given
			some = some or taken
		end
	end
	return coins, some
end

-- Sauvegarde abîmée : ce qui est illisible repart de zéro, le reste (passe acheté, cases prises) est gardé.
function PassRules.sanitize(raw: any)
	local saved = if typeof(raw.Pass) == "table" then raw.Pass else {}
	local function count(value: any, max: number): number
		return if typeof(value) == "number"
				and value >= 0
				and value < math.huge
			then math.min(math.floor(value), max)
			else 0
	end
	local claimed = {}
	if typeof(saved.Claimed) == "table" then
		for key, value in saved.Claimed do
			if typeof(key) == "string" and value == true then
				claimed[key] = true
			end
		end
	end
	raw.Pass = {
		Season = count(saved.Season, 1e6),
		Stars = count(saved.Stars, MAX_STARS),
		Gold = saved.Gold == true,
		Claimed = claimed,
	}
end

return PassRules
