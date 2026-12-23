--!strict
-- Répétitions de l'arène libre (#224) : palier du matériel et compte en direct. Testé dans tests/Cases/Reps_Test.luau.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)

local FREE = Config.Training.Free

local Reps = {}

export type Game = { energy: number, furyUntil: number } -- orbes touchés, fin de la furie (heure du serveur)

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

-- Un orbe touché à `now` : répétitions gagnées. La jauge pleine lance la furie, dont les répétitions en plus sont
-- comptées d'avance ; pendant la furie, la jauge attend.
function Reps.hit(game: Game, now: number): number
	if now < game.furyUntil then
		return FREE.HitReps
	end
	game.energy += 1
	if game.energy < FREE.FuryHits then
		return FREE.HitReps
	end
	game.energy = 0
	game.furyUntil = now + FREE.FurySeconds
	return FREE.HitReps + FREE.FurySeconds * (FREE.FurySpeed - 1) / FREE.RepSeconds
end

return Reps
