--!strict
-- Points du score d'une Coupe (GAME.md, section 7), sans rien toucher au jeu. Testé dans tests/Cases/ScoreRules_Test.

local Config = require(game:GetService("ReplicatedStorage").Shared.Config)

local ScoreRules = {}

-- Vague survécue ; la vague finale ajoute les cœurs restants.
function ScoreRules.waveSurvived(final: boolean, lives: number): number
	local hearts = if final then math.max(math.floor(lives), 0) else 0
	return Config.Score.PerWave + hearts * Config.Score.PerHeartAtEnd
end

-- Figure validée (une esquive pendant la figure), avec le combo en cours (compté au plus Config.Score.MaxFigureCombo).
function ScoreRules.figure(combo: number): number
	return Config.Score.PerFigureCombo * math.clamp(math.floor(combo), 0, Config.Score.MaxFigureCombo)
end

return ScoreRules
