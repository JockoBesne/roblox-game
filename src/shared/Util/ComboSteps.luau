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

-- Vitesse du son de la `hits`-ième esquive de suite : un demi-ton de plus à chaque fois, chaque série de cinq part plus
-- haut que la précédente, et tout redescend après quinze. Le son monte toujours, sans rester coincé dans l'aigu.
function ComboSteps.pitch(hits: number): number
	local place = (math.max(hits, 1) - 1) % 15
	return 2 ^ ((place % 5 + 2 * (place // 5)) / 12)
end

-- Poids du coup d'une esquive : 1, 2 à x10, 3 à x20.
function ComboSteps.force(combo: number): number
	return if combo >= 20 then 3 elseif combo >= 10 then 2 else 1
end

-- Jingle d'un palier, de plus en plus fort : 1 (x5) à 5 (x100 et plus).
function ComboSteps.jingle(step: number): number
	return if step >= 100 then 5 elseif step >= 50 then 4 elseif step >= 20 then 3 elseif step >= 10 then 2 else 1
end

-- Petits coups avant le gros, et seconde où il tombe dans ce jingle (mêmes valeurs que dans art/sons/combos.py).
ComboSteps.BEAT = 0.1
function ComboSteps.slamAt(jingle: number): (number, number)
	if jingle >= 4 then
		return 0, 0 -- x50 et plus : l'entrée en scène part tout de suite
	end
	return jingle + 1, (jingle + 1) * ComboSteps.BEAT + 0.06
end

-- Nombre affiché au cran `step` sur `steps` quand le total défile.
function ComboSteps.count(total: number, step: number, steps: number): number
	return math.max(1, math.floor(total * step / steps + 0.5))
end

return ComboSteps
