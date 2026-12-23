--!strict
-- Difficulté d'une vague (GAME.md, section 6). Module pur : des nombres en entrée, des nombres en sortie.
-- Tous les réglages sont dans Config.Difficulty.
local Config = require(script.Parent.Parent.Config)
local Types = require(script.Parent.Parent.Types)

export type WaveDifficulty = {
	interval: number, -- secondes entre deux tirs, nombre de joueurs compris
	speed: number, -- vitesse des balles, en studs/s
	rollingChance: number, -- probabilité qu'un tir soit une balle roulante (0 à 1)
	doubleShotChance: number, -- probabilité qu'un tir soit double (0 à 1)
	fastChance: number,
	bigChance: number,
	bounceChance: number,
	salvoChance: number, -- probabilité qu'un tir simple soit une salve de 3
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

	local inferno = wave >= cfg.InfernoFromWave
	if inferno then
		interval *= cfg.InfernoInterval
		speed += cfg.InfernoSpeed
	end

	return {
		fastChance = if wave >= cfg.FastFromWave then cfg.FastChance else 0,
		bigChance = if wave >= cfg.BigFromWave then cfg.BigChance else 0,
		bounceChance = if wave >= cfg.BounceFromWave then cfg.BounceChance else 0,
		salvoChance = if inferno then cfg.SalvoChance else 0,
		interval = interval,
		speed = speed,
		rollingChance = rollingChance,
		doubleShotChance = doubleShotChance,
	}
end

-- Vagues infinies de l'entraînement (#224), un seul joueur : types de balles de l'arène (rang `arena`) dès la vague 1,
-- cadence, vitesse et tirs doubles de la vague jouée, puis une montée sans fin après Config.Training.Endless.FromWave.
function Difficulty.forTraining(wave: number, arena: number): WaveDifficulty
	local cfg, endless = Config.Difficulty, Config.Training.Endless
	wave = atLeastOne(wave)
	local d = Difficulty.forWave(arena * Config.Round.WavesPerArena, 1) -- types et salves : dernière vague de l'arène
	local pace = Difficulty.forWave(math.min(wave, cfg.InfernoFromWave - 1), 1) -- sans les bonus de l'Inferno
	local inferno = arena * Config.Round.WavesPerArena >= cfg.InfernoFromWave
	local extra = math.max(0, wave - endless.FromWave)
	d.interval = pace.interval * (if inferno then cfg.InfernoInterval else 1) * endless.IntervalFactor ^ extra
	d.interval = math.max(d.interval, endless.MinInterval)
	d.speed = pace.speed + (if inferno then cfg.InfernoSpeed else 0) + endless.SpeedStep * extra
	d.speed = math.min(d.speed, endless.MaxSpeed)
	d.doubleShotChance = Difficulty.forWave(wave, 1).doubleShotChance
	return d
end

-- Type de la balle pour un tirage `roll` entre 0 et 1 : les chances se suivent, le reste est une balle normale.
function Difficulty.kind(d: WaveDifficulty, roll: number): Types.BallKind
	local chances: { { kind: Types.BallKind, chance: number } } = {
		{ kind = "Rolling", chance = d.rollingChance },
		{ kind = "Fast", chance = d.fastChance },
		{ kind = "Big", chance = d.bigChance },
		{ kind = "Bounce", chance = d.bounceChance },
	}
	for _, entry in chances do
		roll -= entry.chance
		if roll < 0 then
			return entry.kind
		end
	end
	return "Normal"
end

return Difficulty
