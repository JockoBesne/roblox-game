--!strict
-- Vérifications des arguments reçus d'un client : tout est hostile par défaut (NaN, infini, mauvais type…).

local Check = {}

local function isFinite(n: number): boolean
	return n == n and n > -math.huge and n < math.huge -- n == n est faux pour NaN
end

-- Vector3 aux composantes finies, de longueur au plus `maxMagnitude`.
function Check.vector3(value: unknown, maxMagnitude: number): boolean
	if typeof(value) ~= "Vector3" then
		return false
	end
	local v = value :: Vector3
	return isFinite(v.X) and isFinite(v.Y) and isFinite(v.Z) and v.Magnitude <= maxMagnitude
end

-- Vrai si le client n'a envoyé aucun argument (remote sans message, comme Figure).
function Check.none(...: unknown): boolean
	return select("#", ...) == 0
end

-- Direction envoyée par un client : vecteur fini de longueur proche de 1 (un vecteur nul donnerait NaN avec .Unit).
-- Le serveur la renormalise quand même avant de s'en servir.
function Check.direction(value: unknown): boolean
	if not Check.vector3(value, 1.5) then
		return false
	end
	return (value :: Vector3).Magnitude >= 0.5
end

function Check.boolean(...: unknown): boolean
	return select("#", ...) == 1 and type((...)) == "boolean"
end

-- Entier entre `min` et `max` compris (NaN et infinis refusés).
function Check.integer(value: unknown, min: number, max: number): boolean
	return type(value) == "number" and value % 1 == 0 and value >= min and value <= max
end

-- Chaîne d'au plus `maxLength` octets.
function Check.string(value: unknown, maxLength: number): boolean
	return type(value) == "string" and #value <= maxLength
end

return Check
