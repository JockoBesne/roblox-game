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
	local per = Config.Round.WavesPerArena
	local first = math.ceil(wave / per) * per + 1 -- première vague de l'arène suivante
	local arena = if first <= Config.Round.FinalWave then first - wave else math.huge
	local record = if best > wave then best - wave else math.huge
	-- Le plus proche des deux ; à égalité, le record.
	if record <= CLOSE and record <= arena then
		return "Record", record
	elseif arena <= CLOSE then
		return "Arena", arena
	end
	return "Next", math.min(wave + 1, Config.Round.FinalWave)
end

return Almost
