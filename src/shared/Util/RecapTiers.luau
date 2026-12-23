--!strict
-- Palier d'une ligne du récap de fin de Coupe (Config.Recap.Tiers) : 0 = aucun, 1 Bronze, 2 Argent, 3 Or, 4 Aura,
-- 5 Mythique. Logique pure, partagée par l'affichage (Controllers/RunSummary) et testée (tests/Cases/RecapTiers_Test).

local RecapTiers = {}

RecapTiers.NAMES = { "BRONZE", "ARGENT", "OR", "AURA", "MYTHIQUE" }

-- `lower` : moins c'est mieux (touches reçues), le palier demande « au plus » la valeur.
function RecapTiers.of(thresholds: { number }?, value: number, lower: boolean?): number
	if not thresholds then
		return 0
	end
	local tier = 0
	for index, threshold in thresholds do
		if (lower and value <= threshold) or (not lower and value >= threshold) then
			tier = index
		end
	end
	return tier
end

return RecapTiers
