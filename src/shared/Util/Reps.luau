--!strict
-- Répétitions de l'arène libre (#224) : palier du matériel et compte en direct. Testé dans tests/Cases/Reps_Test.luau.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)

local FREE = Config.Training.Free

local Reps = {}

-- Palier du matériel : 0 au départ, puis 1 à #Tiers.
function Reps.tier(reps: number): number
	local tier = 0
	for i, at in FREE.Tiers do
		if reps >= at then
			tier = i
		end
	end
	return tier
end

-- Répétitions du prochain palier ; nil au dernier.
function Reps.nextAt(reps: number): number?
	return FREE.Tiers[Reps.tier(reps) + 1]
end

-- Total en ce moment : `total` sauvegardé, plus l'exercice en cours depuis `since` (heure du serveur).
function Reps.live(total: number, since: number, now: number): number
	return total + math.max(0, math.floor((now - since) / FREE.RepSeconds))
end

return Reps
