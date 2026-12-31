--!strict
-- « Presque ! » : l'objectif le plus proche à montrer après une Coupe perdue, pour donner envie de recommencer.

local Config = require(script.Parent.Parent.Config)

local Almost = {}

local CLOSE = 3 -- vagues : au-delà, ce n'est plus « presque »

-- Renvoie "Record" (vagues jusqu'à son record), "Arena" (vagues jusqu'à l'arène suivante) ou "Next" (prochaine vague),
-- avec le nombre. Rien après une victoire.
function Almost.goal(wave: number, won: boolean, best: number): (string?, number)
	if won then
		return nil, 0
	end
	local record = best - wave
	if record >= 1 and record <= CLOSE then
		return "Record", record
	end
	local per = Config.Round.WavesPerArena
	local first = math.ceil(wave / per) * per + 1 -- première vague de l'arène suivante
	if first <= Config.Round.FinalWave and first - wave <= CLOSE then
		return "Arena", first - wave
	end
	return "Next", math.min(wave + 1, Config.Round.FinalWave)
end

return Almost
