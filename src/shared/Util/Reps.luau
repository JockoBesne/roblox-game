--!strict
-- Répétitions de l'arène libre (#224) : palier du matériel et compte en direct. Testé dans tests/Cases/Reps_Test.luau.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)

local FREE = Config.Training.Free

local Reps = {}

export type Game = { energy: number, furyUntil: number, streak: number } -- orbes touchés, fin de la furie (heure du serveur), « Parfait » d'affilée

-- Durée d'une répétition avec l'haltère n° `tier` : de RepSeconds à RepFastest, plus vite à chaque haltère.
local function pace(tier: number): number
	return FREE.RepSeconds * (FREE.RepFastest / FREE.RepSeconds) ^ (tier / #FREE.Tiers)
end

-- Paliers de chaque arène : la courbe Free.Tiers, réduite pour que tout débloquer dure Free.Hours.
local tiersOf: { [string]: { number } } = {}
do
	local total, before = 0, 0
	for i, at in FREE.Tiers do
		total += (at - before) * pace(i - 1)
		before = at
	end
	for theme, hours in FREE.Hours do
		local tiers = {}
		for i, at in FREE.Tiers do
			tiers[i] = math.max(math.round(at * hours * 3600 / total), (tiers[i - 1] or 0) + 1)
		end
		tiersOf[theme] = tiers
	end
end

-- Répétitions à atteindre pour chaque nouvel haltère de l'arène `theme`.
function Reps.tiers(theme: string): { number }
	return tiersOf[theme]
end

-- Palier du matériel : 0 au départ, puis 1 à #Tiers.
function Reps.tier(theme: string, reps: number): number
	local tier = 0
	for i, at in tiersOf[theme] do
		if reps >= at then
			tier = i
		end
	end
	return tier
end

-- Répétitions du prochain palier ; nil au dernier.
function Reps.nextAt(theme: string, reps: number): number?
	return tiersOf[theme][Reps.tier(theme, reps) + 1]
end

-- Durée d'une répétition avec l'haltère du total `reps`.
function Reps.seconds(theme: string, reps: number): number
	return pace(Reps.tier(theme, reps))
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
function Reps.perSquat(theme: string, reps: number): number
	return FREE.SquatBeats * FREE.Beat / Reps.tempo(Reps.tier(theme, reps)) / Reps.seconds(theme, reps)
end

-- Kilos affichés pour une répétition : une levée normale à l'écran (Reps.perSquat) montre tout le poids de l'objet.
function Reps.kilos(theme: string, tier: number): number
	return Reps.weight(theme, tier) / Reps.perSquat(theme, tiersOf[theme][tier] or 0)
end

-- Vitesse à donner au prochain squat (1 : normale) pour qu'il finisse pile sur la musique. `beat` : temps joués au haut de
-- ce squat ; `every` : temps par squat. En retard, il accélère ; en avance, il ralentit.
function Reps.catchUp(beat: number, every: number): number
	local late = (beat + every / 2) % every - every / 2
	return math.clamp(every / (every - late), 0.8, 1.25)
end

-- Total en ce moment : `total` sauvegardé, plus l'exercice en cours depuis `since` (heure du serveur).
function Reps.live(theme: string, total: number, since: number, now: number): number
	return total + math.max(0, math.floor((now - since) / Reps.seconds(theme, total)))
end

-- Répétitions d'un orbe, le `streak`-ième « Parfait » d'affilée (0 : pas parfait) : une de plus à chaque fois.
function Reps.orb(streak: number): number
	return FREE.HitReps + math.clamp(streak - 1, 0, FREE.StreakMax)
end

-- Répétitions données par une pub : une part de l'haltère en cours, 0 s'il n'y a plus rien à remplir.
function Reps.adBonus(theme: string, reps: number): number
	local nextAt = Reps.nextAt(theme, reps)
	return if nextAt then math.ceil((nextAt - (tiersOf[theme][Reps.tier(theme, reps)] or 0)) * FREE.Ad.Share) else 0
end

-- Un orbe touché à `now`, avec `total` répétitions : répétitions gagnées. La jauge pleine lance la furie, dont les répétitions en plus sont
-- comptées d'avance ; pendant la furie, la jauge attend.
function Reps.hit(theme: string, game: Game, now: number, perfect: boolean, total: number): number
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
	return gained + math.floor(FREE.FurySeconds * (FREE.FurySpeed * FREE.FuryGain - 1) / Reps.seconds(theme, total))
end

return Reps
