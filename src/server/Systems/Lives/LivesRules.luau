--!strict
-- Règles des vies et des pièces, sans rien toucher au jeu. Testé dans tests/Cases/LivesRules_Test.luau.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)

local LivesRules = {}

-- Pièces pour avoir survécu à la vague `wave` : la base + le palier éventuel.
function LivesRules.coinsForWave(wave: number): number
	return Config.Coins.PerWave + (Config.Coins.Milestones[wave] or 0)
end

-- Une touche à l'heure `now` : renvoie (touche comptée ?, vies restantes, fin d'invincibilité).
-- Pendant l'invincibilité, la touche est ignorée.
function LivesRules.hit(lives: number, invincibleUntil: number, now: number): (boolean, number, number)
	if now < invincibleUntil or lives <= 0 then
		return false, lives, invincibleUntil
	end
	return true, lives - 1, now + Config.Lives.InvincibleTime
end

return LivesRules
