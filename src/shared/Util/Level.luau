--!strict
-- Niveau du joueur d'après son XP (GAME.md, section 7). Serveur (attribut Level) et client (barre de niveau du récap).
-- Courbe : il faut Step × (N − 1)² XP pour le niveau N. Avec Step = 20 : niveau 2 à 20 XP (toute Coupe finie après
-- au moins une vague survécue en donne au moins 30), niveau 10 à 1 620 XP (~3 h), niveau 50 à 48 020 XP (~50 h à ~1 000 XP/h), niveau 100 au plus.

local Config = require(game:GetService("ReplicatedStorage").Shared.Config)

local Level = {}

-- XP totale pour atteindre ce niveau.
function Level.xpAt(level: number): number
	return Config.Level.Step * (level - 1) ^ 2
end

-- Niveau atteint avec cette XP (1 au départ, Config.Level.Max au plus).
function Level.of(xp: number): number
	if xp ~= xp or xp <= 0 then
		return 1
	end
	return math.min(math.floor(math.sqrt(xp / Config.Level.Step)) + 1, Config.Level.Max)
end

-- Avancée dans le niveau en cours, de 0 à 1 (1 au niveau maximum).
function Level.progress(xp: number): number
	local level = Level.of(xp)
	if level >= Config.Level.Max then
		return 1
	end
	local from = Level.xpAt(level)
	return math.clamp((xp - from) / (Level.xpAt(level + 1) - from), 0, 1)
end

return Level
