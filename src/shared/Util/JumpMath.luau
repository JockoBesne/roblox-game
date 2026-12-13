--!strict
-- Calculs de saut. Module pur : des nombres en entrée, des nombres en sortie (testé par JumpMath_Test).

local JumpMath = {}

-- Temps en l'air (secondes) d'un bond qui monte de `height` studs, lancé à `above` studs au-dessus du sol, jusqu'au
-- retour au sol. Sert à caler le salto du double saut pour qu'il finisse pile à la réception.
-- Entrées hors bornes : gravité ou hauteur invalide → 0 ; hauteur au-dessus du sol négative ou NaN → 0.
function JumpMath.airtime(gravity: number, height: number, above: number): number
	if not (gravity > 0) or not (height >= 0) or gravity == math.huge or height == math.huge then
		return 0
	end
	if not (above >= 0) or above == math.huge then
		above = 0
	end
	local up = math.sqrt(2 * gravity * height) -- vitesse de départ vers le haut
	return (up + math.sqrt(up * up + 2 * gravity * above)) / gravity
end

return JumpMath
