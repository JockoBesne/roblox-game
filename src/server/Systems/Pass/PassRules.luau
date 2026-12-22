--!strict
-- Règles pures du passe de saison (Shared/Pass), sur la sauvegarde. `today` = Daily.day.
-- Testé dans tests/Cases/PassRules_Test.luau.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Pass = require(ReplicatedStorage.Shared.Pass)

-- Ce que ces règles lisent et écrivent de la sauvegarde (PlayerDataRules.Data).
type Data = { Coins: number, Pass: Pass.State }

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

-- Récupère une case. Renvoie les pièces données, 0 si elle n'est pas (ou plus) à récupérer.
function PassRules.claim(data: Data, tier: number, gold: boolean): number
	PassRules.refresh(data)
	local reward = Pass.reward(tier, gold)
	if not reward or not Pass.claimable(data.Pass, tier, gold) then
		return 0
	end
	data.Pass.Claimed[Pass.key(tier, gold)] = true
	data.Coins += reward.coins
	return reward.coins
end

-- Récupère toutes les cases prêtes. Renvoie les pièces données.
function PassRules.claimAll(data: Data): number
	local coins = 0
	for tier = 1, Pass.tiers do
		coins += PassRules.claim(data, tier, false) + PassRules.claim(data, tier, true)
	end
	return coins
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
