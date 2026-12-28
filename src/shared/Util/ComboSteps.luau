--!strict
-- Paliers de combo franchis et choix des sons du combo (Controllers/Combo et ComboEnd, issue #362). Au-delà du dernier
-- palier, il en revient un tous les EVERY points.

local ComboSteps = {}

ComboSteps.EVERY = 50

-- Plus haut palier franchi en passant de `previous` à `combo`, 0 si aucun (deux figures dans la même image peuvent
-- sauter le palier exact). `steps` : paliers dans l'ordre, le dernier multiple de EVERY.
function ComboSteps.crossed(steps: { number }, previous: number, combo: number): number
	local best = 0
	for _, step in steps do
		if step > previous and step <= combo then
			best = step
		end
	end
	local beyond = combo - combo % ComboSteps.EVERY
	if beyond > steps[#steps] and beyond > previous then
		best = beyond
	end
	return best
end

-- Les paliers d'une table « palier → texte » (Texts.ComboStreaks), dans l'ordre.
function ComboSteps.sorted(texts: { [number]: string }): { number }
	local steps = {}
	for step in texts do
		table.insert(steps, step)
	end
	table.sort(steps)
	return steps
end

-- Rang d'un combo ou d'un palier, de 1 à 13 : même numéro pour le son de l'esquive, le jingle du palier et la suite de notes.
-- x1, x10, x20, x50, x100, puis un tous les 50 jusqu'à x500.
function ComboSteps.rank(combo: number): number
	if combo >= 100 then
		return math.min(5 + (combo - 100) // 50, 13)
	end
	return if combo >= 50 then 4 elseif combo >= 20 then 3 elseif combo >= 10 then 2 else 1
end

-- Suites de notes des rangs 3 à 13, en demi-tons : une mélodie par ambiance, qui recommence quand elle est finie.
local SUITES = {
	[3] = { 0, 2, 4, 7, 9, 2, 4, 7, 9, 12 }, -- givre
	[4] = { 0, 5, 3, 7, 5, 10, 7, 12 }, -- cristal
	[5] = { 0, 4, 7, 2, 5, 9, 4, 7, 12 }, -- or
	[6] = { 0, 0, 5, 3, 3, 8, 7, 7, 12 }, -- supernova
	[7] = { 0, 7, 2, 9, 4, 11, 5, 12 }, -- ruban
	[8] = { 0, 1, 3, 6, 5, 7, 9, 12 }, -- électricité
	[9] = { 0, 1, 0, 3, 1, 6, 3, 7 }, -- sombre
	[10] = { 0, 7, 4, 11, 7, 12, 9, 12 }, -- étoiles
	[11] = { 0, 12, 3, 12, 5, 12, 7, 12 }, -- console
	[12] = { 0, 2, 4, 5, 7, 9, 11, 12 }, -- anges
	[13] = { 0, -2, 3, 0, 5, 3, 7, 5 }, -- trou noir
}

-- Vitesse du son de la `hits`-ième esquive de suite dans ce rang. Rangs 1 et 2 : un demi-ton de plus à chaque fois, chaque
-- série de cinq part plus haut que la précédente, et tout redescend après quinze.
function ComboSteps.pitch(hits: number, rank: number): number
	local place = math.max(hits, 1) - 1
	local suite = SUITES[rank]
	if suite then
		return 2 ^ (suite[place % #suite + 1] / 12)
	end
	place %= 15
	return 2 ^ ((place % 5 + 2 * (place // 5)) / 12)
end

-- Petits coups avant le gros, et seconde où il tombe dans le jingle de ce rang (mêmes valeurs que dans art/sons/combos.py).
ComboSteps.BEAT = 0.1
function ComboSteps.slamAt(rank: number): (number, number)
	if rank >= 4 then
		return 0, 0.17
	end
	return rank + 1, (rank + 1) * ComboSteps.BEAT + 0.06
end

-- Chemin fait vers le palier suivant (0 à 1), et points qui manquent.
function ComboSteps.progress(steps: { number }, combo: number): (number, number)
	local from, to = 0, combo - combo % ComboSteps.EVERY + ComboSteps.EVERY
	for _, step in steps do
		if step > combo then
			to = step
			break
		end
		from = step
	end
	if combo >= steps[#steps] then
		from = to - ComboSteps.EVERY
	end
	return (combo - from) / (to - from), to - combo
end

-- Nombre affiché au cran `step` sur `steps` quand le total défile.
function ComboSteps.count(total: number, step: number, steps: number): number
	return math.max(1, math.floor(total * step / steps + 0.5))
end

return ComboSteps
