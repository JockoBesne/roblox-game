--!strict
-- Règles des vies et des pièces, sans rien toucher au jeu. Testé dans tests/Cases/LivesRules_Test.luau.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)

local LivesRules = {}

-- Multiplicateur de pièces : 1 + la somme des bonus, Config.Coins.MaxMultiplier au plus.
function LivesRules.coinMultiplier(piggyBanks: number, arenaKing: boolean): number
	local c = Config.Coins
	return math.min(1 + c.PiggyBank * piggyBanks + (if arenaKing then c.ArenaKing else 0), c.MaxMultiplier)
end

-- Ajoute le game pass « Pièces x2 » et le groupe Roblox au multiplicateur de la manche, sous le même maximum.
function LivesRules.withPerks(multiplier: number, pass: boolean, group: boolean): number
	local c = Config.Coins
	local perks = (if pass then c.Pass else 0) + (if group then c.Group else 0)
	return math.min(math.max(1, multiplier) + perks, c.MaxMultiplier)
end

-- Pièces pour avoir survécu à la vague `wave` : la base + le palier éventuel, × le multiplicateur (Tirelire).
function LivesRules.coinsForWave(wave: number, multiplier: number?): number
	local coins = (Config.Coins.PerWave + (Config.Coins.Milestones[wave] or 0)) * (multiplier or 1)
	return math.floor(coins + 1e-6) -- 85 × 1,4 vaut 118,999… en calcul machine : on veut 119
end

-- Vrai si un cœur peut se perdre à l'heure `now`. Vague finie : la dernière peut attendre un joueur à terre
-- (Systems/Revive), les autres ont déjà survécu.
function LivesRules.exposed(phase: string, now: number, endsAt: number): boolean
	return phase == "Wave" and now < endsAt
end

-- Vrai si le corps du joueur est celui qui a déjà payé sa mort d'un cœur (`paid`). Mort avant la vague : il n'a rien payé
-- et reste touchable, sinon se réinitialiser juste avant offrirait quelques secondes à l'abri.
function LivesRules.spared(paid: Model?, character: Model?): boolean
	return paid ~= nil and paid == character
end

-- Une touche à l'heure `now` : renvoie (touche comptée ?, vies restantes, fin d'invincibilité).
-- Pendant l'invincibilité, la touche est ignorée.
function LivesRules.hit(lives: number, invincibleUntil: number, now: number): (boolean, number, number)
	if now < invincibleUntil or lives <= 0 then
		return false, lives, invincibleUntil
	end
	return true, lives - 1, now + Config.Lives.InvincibleTime
end

-- Bonus Récupération, à l'heure `now` : renvoie (vies, prochain retour de cœur ; 0 = rien en cours).
-- Un cœur revient quand `recoveryAt` est passé, jamais au-dessus de `maxLives` ; s'il en manque encore, le compte
-- repart pour Config.Lives.RecoveryTime. Chaque touche repousse `recoveryAt` (Lives.hit). Aucun compte en cours
-- alors qu'il manque des cœurs (carte prise après les avoir perdus) : le compte démarre.
function LivesRules.recover(lives: number, maxLives: number, recoveryAt: number, now: number): (number, number)
	if lives <= 0 or lives >= maxLives then
		return lives, 0 -- éliminé, ou plus rien à rendre
	end
	if recoveryAt <= 0 then
		return lives, now + Config.Lives.RecoveryTime
	end
	if now < recoveryAt then
		return lives, recoveryAt
	end
	lives += 1
	return lives, if lives < maxLives then now + Config.Lives.RecoveryTime else 0
end

-- Échéance d'un compte à rebours qui ne compte que pendant les vagues (Récupération, Bouclier éternel) : hors vague,
-- elle recule du temps écoulé. 0 = rien en cours.
function LivesRules.hold(at: number, elapsed: number, inWave: boolean): number
	if inWave or at <= 0 or elapsed ~= elapsed or elapsed <= 0 then
		return at
	end
	return at + elapsed
end

return LivesRules
