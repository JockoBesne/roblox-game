--!strict
-- Règles des vies et des pièces, sans rien toucher au jeu. Testé dans tests/Cases/LivesRules_Test.luau.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)

local LivesRules = {}

-- Pièces pour avoir survécu à la vague `wave` : la base + le palier éventuel, × le multiplicateur (Tirelire).
function LivesRules.coinsForWave(wave: number, multiplier: number?): number
	local coins = (Config.Coins.PerWave + (Config.Coins.Milestones[wave] or 0)) * (multiplier or 1)
	return math.floor(coins + 1e-6) -- 85 × 1,4 vaut 118,999… en calcul machine : on veut 119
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

return LivesRules
