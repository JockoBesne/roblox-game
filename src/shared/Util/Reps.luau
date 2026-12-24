--!strict
-- Répétitions de l'arène libre (#224) : palier du matériel et compte en direct. Testé dans tests/Cases/Reps_Test.luau.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)

local FREE = Config.Training.Free

local Reps = {}

export type Game = { energy: number, furyUntil: number, streak: number } -- orbes touchés, fin de la furie (heure du serveur), « Parfait » d'affilée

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

-- Durée d'une répétition avec l'haltère du total `reps` : de RepSeconds à RepFastest, plus vite à chaque haltère.
function Reps.seconds(reps: number): number
	return FREE.RepSeconds * (FREE.RepFastest / FREE.RepSeconds) ^ (Reps.tier(reps) / #FREE.Tiers)
end

-- L'écran montre deux levées par répétition comptée par le serveur : le rythme est vif, les paliers ne changent pas.
Reps.LIFTS = 2

-- Kilos d'une levée avec l'haltère n° `tier`, arrondis à 5.
function Reps.kilos(tier: number): number
	local least, most = FREE.Kilos[1], FREE.Kilos[2]
	return math.round(least * (most / least) ^ (tier / #FREE.Tiers) / 5) * 5
end

-- Total en ce moment : `total` sauvegardé, plus l'exercice en cours depuis `since` (heure du serveur).
function Reps.live(total: number, since: number, now: number): number
	return total + math.max(0, math.floor((now - since) / Reps.seconds(total)))
end

-- Répétitions d'un orbe, le `streak`-ième « Parfait » d'affilée (0 : pas parfait) : une de plus à chaque fois.
function Reps.orb(streak: number): number
	return FREE.HitReps + math.clamp(streak - 1, 0, FREE.StreakMax)
end

-- Répétitions données par une pub : une part de l'haltère en cours, 0 s'il n'y a plus rien à remplir.
function Reps.adBonus(reps: number): number
	local nextAt = Reps.nextAt(reps)
	return if nextAt then math.ceil((nextAt - (FREE.Tiers[Reps.tier(reps)] or 0)) * FREE.Ad.Share) else 0
end

-- Un orbe touché à `now`, avec `total` répétitions : répétitions gagnées. La jauge pleine lance la furie, dont les répétitions en plus sont
-- comptées d'avance ; pendant la furie, la jauge attend.
function Reps.hit(game: Game, now: number, perfect: boolean, total: number): number
	game.streak = if perfect then game.streak + 1 else 0
	local gained = Reps.orb(game.streak)
	if now < game.furyUntil then
		return gained
	end
	game.energy += 1
	if game.energy < FREE.FuryHits then
		return gained
	end
	game.energy = 0
	game.furyUntil = now + FREE.FurySeconds
	return gained + math.floor(FREE.FurySeconds * (FREE.FurySpeed - 1) / Reps.seconds(total))
end

return Reps
