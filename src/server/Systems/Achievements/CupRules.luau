--!strict
-- Ce que les succès suivent pendant une Coupe, pour un joueur, sans rien toucher au jeu (en mémoire seulement : une
-- Coupe ne se reprend pas). Systems/Achievements appelle ces règles d'après les signaux de la partie, puis reporte les
-- valeurs renvoyées dans les compteurs (AchievementRules.record / add). Testé dans tests/Cases/CupRules_Test.luau.
-- « Perdre une vie » : un cœur perdu, Phénix compris ; une balle bloquée par la bulle n'en coûte pas.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Achievements = require(ReplicatedStorage.Shared.Achievements)
local Config = require(ReplicatedStorage.Shared.Config)

export type Cup = {
	livesLost: number, -- depuis le début de la Coupe
	arenaLivesLost: number, -- depuis l'arrivée dans l'arène en cours
	waveLivesLost: number, -- pendant la vague en cours
	dashed: boolean,
	cleanStadiumWaves: number, -- vagues de suite survécues sans perdre de vie dans le Stadium
	figures: { [string]: true }, -- figures différentes réussies
	figureKinds: number,
	lastFigure: string?, -- dernière figure du combo en cours
	alternations: number, -- changements de figure dans le combo en cours
	comboArenas: { [number]: true }, -- arènes où un combo de GRAND_SLAM_COMBO a été atteint
	airRollingJumps: number, -- balles roulantes sautées depuis le dernier envol
	firstRollingJumpAt: number, -- heure de la première d'entre elles
	survivorWaves: number, -- vagues survécues en dernier survivant
}

local HAT_TRICK_WAVES = 3
local GRAND_SLAM_COMBO = 50
-- Arène traversée sans perdre de vie, de sa 1re à sa dernière vague (rang dans Config.Arena.Order) → trophée caché.
local FLAWLESS_ARENA: { Achievements.Stat } = { "CleanSheet", "LightAsALeaf", "Glitch", "ThumbsUp", "Bloodless" }

local CupRules = {}

function CupRules.new(): Cup
	return {
		livesLost = 0,
		arenaLivesLost = 0,
		waveLivesLost = 0,
		dashed = false,
		cleanStadiumWaves = 0,
		figures = {},
		figureKinds = 0,
		lastFigure = nil,
		alternations = 0,
		comboArenas = {},
		airRollingJumps = 0,
		firstRollingJumpAt = 0,
		survivorWaves = 0,
	}
end

function CupRules.lifeLost(cup: Cup)
	cup.livesLost += 1
	cup.arenaLivesLost += 1
	cup.waveLivesLost += 1
end

function CupRules.dashed(cup: Cup)
	cup.dashed = true
end

-- Une vague commence : vague atteinte sans perdre de vie, et sans dasher (0 sinon).
function CupRules.waveStarted(cup: Cup, wave: number): (number, number)
	cup.waveLivesLost = 0
	return if cup.livesLost == 0 then wave else 0, if cup.dashed then 0 else wave
end

-- Le joueur arrive dans une nouvelle arène (Reveal).
function CupRules.arenaStarted(cup: Cup)
	cup.arenaLivesLost = 0
end

-- Vague survécue (et toujours en jeu) : trophées cachés gagnés, à mettre à 1.
function CupRules.waveSurvived(cup: Cup, wave: number, arena: number): { Achievements.Stat }
	local earned: { Achievements.Stat } = {}
	if arena == 1 then
		cup.cleanStadiumWaves = if cup.waveLivesLost == 0 then cup.cleanStadiumWaves + 1 else 0
		if cup.cleanStadiumWaves >= HAT_TRICK_WAVES then
			table.insert(earned, "HatTrick")
		end
	end
	local trophy = FLAWLESS_ARENA[arena]
	if trophy and wave % Config.Round.WavesPerArena == 0 and cup.arenaLivesLost == 0 then
		table.insert(earned, trophy)
	end
	return earned
end

-- Vague survécue avec `alive` joueurs encore en jeu sur `players` au départ : vagues survécues en dernier survivant
-- (Overtime). Jamais en solo.
function CupRules.survivorWave(cup: Cup, alive: number, players: number): number
	if alive == 1 and players > 1 then
		cup.survivorWaves += 1
	end
	return cup.survivorWaves
end

-- Combo atteint dans une arène : nombre d'arènes de la Coupe avec un combo de GRAND_SLAM_COMBO (Grand Slam).
function CupRules.combo(cup: Cup, arena: number, combo: number): number
	if combo >= GRAND_SLAM_COMBO then
		cup.comboArenas[arena] = true
	end
	local count = 0
	for _ in cup.comboArenas do
		count += 1
	end
	return count
end

-- Le combo est retombé à zéro (touche ou délai écoulé) : les figures repartent d'un nouveau combo.
function CupRules.comboEnded(cup: Cup)
	cup.lastFigure = nil
	cup.alternations = 0
end

-- Figure réussie : figures différentes de la Coupe, et changements de figure dans le combo en cours.
function CupRules.figure(cup: Cup, name: string): (number, number)
	if not cup.figures[name] then
		cup.figures[name] = true
		cup.figureKinds += 1
	end
	if cup.lastFigure and cup.lastFigure ~= name then
		cup.alternations += 1
	end
	cup.lastFigure = name
	return cup.figureKinds, cup.alternations
end

function CupRules.tookOff(cup: Cup)
	cup.airRollingJumps = 0
end

-- Balle roulante sautée (à l'heure `now`, temps serveur) : combien dans ce saut. Un saut ne dure pas plus que
-- MaxAirTime : au-delà, c'est un autre saut, même si l'envol n'a pas été vu (ressaut immédiat, sol touché entre deux
-- relevés de Combo).
function CupRules.rollingJumped(cup: Cup, now: number): number
	if cup.airRollingJumps == 0 or now - cup.firstRollingJumpAt > Config.Combo.MaxAirTime then
		cup.airRollingJumps = 0
		cup.firstRollingJumpAt = now
	end
	cup.airRollingJumps += 1
	return cup.airRollingJumps
end

-- Coupe gagnée : compteurs à augmenter de 1.
function CupRules.won(lives: number, arenaKing: boolean, players: number): { Achievements.Stat }
	local earned: { Achievements.Stat } = {}
	if lives == 1 then
		table.insert(earned, "ClutchWins")
	end
	if arenaKing then
		table.insert(earned, "RoyalWins")
	end
	if players >= 8 then
		table.insert(earned, "CrowdWins")
	end
	return earned
end

return CupRules
