--!strict
-- Paliers de combo franchis (Controllers/Combo). Au-delà du dernier palier, il en revient un tous les EVERY points.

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

return ComboSteps
