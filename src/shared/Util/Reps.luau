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

-- Poids en kilos de l'objet n° `tier` de l'arène `theme` : entre deux repères de Config.Training.Free.Weights, il est
-- multiplié d'autant à chaque objet. Arrondi à deux chiffres (6 100, 240 000 000).
function Reps.weight(theme: string, tier: number): number
	local marks = FREE.Weights[theme]
	local at = tier + 1 -- les repères comptent à partir de 1, comme à l'écran
	local i = 1
	while i < #marks - 1 and at > marks[i + 1][1] do
		i += 1
	end
	local from, to = marks[i], marks[i + 1]
	local exact = from[2] * (to[2] / from[2]) ^ ((at - from[1]) / (to[1] - from[1]))
	local digit = 10 ^ (math.floor(math.log10(exact) + 1e-9) - 1)
	return math.round(exact / digit) * digit
end

-- Vitesse de la musique avec l'haltère n° `tier` : de 1 à TempoMax.
function Reps.tempo(tier: number): number
	return 1 + (FREE.TempoMax - 1) * tier / #FREE.Tiers
end

-- Répétitions que vaut un squat à l'écran : il suit la musique, pas le rythme du serveur, et les deux comptes se rejoignent.
function Reps.perSquat(reps: number): number
	return FREE.SquatBeats * FREE.Beat / Reps.tempo(Reps.tier(reps)) / Reps.seconds(reps)
end

-- Kilos affichés pour une répétition : une levée normale à l'écran (Reps.perSquat) montre tout le poids de l'objet.
function Reps.kilos(theme: string, tier: number): number
	return Reps.weight(theme, tier) / Reps.perSquat(FREE.Tiers[tier] or 0)
end

-- Vitesse à donner au prochain squat (1 : normale) pour qu'il finisse pile sur la musique. `beat` : temps joués au haut de
-- ce squat ; `every` : temps par squat. En retard, il accélère ; en avance, il ralentit.
function Reps.catchUp(beat: number, every: number): number
	local late = (beat + every / 2) % every - every / 2
	return math.clamp(every / (every - late), 0.8, 1.25)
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
