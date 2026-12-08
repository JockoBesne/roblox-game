--!strict
-- Difficulté d'une vague (GAME.md, section 6). Module pur : des nombres en entrée, des nombres en sortie.
-- Tous les réglages sont dans Config.Difficulty.
local Config = require(script.Parent.Parent.Config)

export type WaveDifficulty = {
	interval: number, -- secondes entre deux tirs, nombre de joueurs compris
	speed: number, -- vitesse des balles, en studs/s
	rollingChance: number, -- probabilité qu'un tir soit une balle roulante (0 à 1)
	doubleShotChance: number, -- probabilité qu'un tir soit double (0 à 1)
}

local Difficulty = {}

-- Ramène une entrée à 1 au minimum (NaN compris : `not (x >= 1)` est vrai pour NaN).
local function atLeastOne(x: number): number
	if not (x >= 1) then
		return 1
	end
	return x
end

function Difficulty.forWave(wave: number, alivePlayers: number): WaveDifficulty
	local cfg = Config.Difficulty
	wave = atLeastOne(wave)
	alivePlayers = atLeastOne(alivePlayers)

	local w = math.min(wave, cfg.CapWave)
	local baseInterval = cfg.StartInterval - cfg.IntervalStep * (w - 1)
	local speed = cfg.StartSpeed + cfg.SpeedStep * (w - 1)
	local interval = baseInterval / (1 + cfg.ExtraShotsPerPlayer * (alivePlayers - 1))

	local rollingChance = if wave >= cfg.RollingFromWave then cfg.RollingChance else 0

	local doubleShotChance = 0
	if wave >= cfg.DoubleShotFromWave then
		local wavesAfterCap = math.max(0, wave - cfg.CapWave)
		doubleShotChance =
			math.min(cfg.DoubleShotChance + cfg.DoubleShotStepAfterCap * wavesAfterCap, cfg.DoubleShotMaxChance)
	end

	return {
		interval = interval,
		speed = speed,
		rollingChance = rollingChance,
		doubleShotChance = doubleShotChance,
	}
end

return Difficulty
