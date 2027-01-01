--!strict
-- Étapes du parcours du ciel atteintes par un joueur : le coffre du sommet donne un légendaire, il faut donc y être monté.
-- Logique pure.
-- ponytail: bloque la téléportation et le vol tout droit, pas un script écrit pour passer par chaque objet.

export type Climb = { step: number, since: number? } -- plus haute étape atteinte ; heure de la première

local AHEAD = 3 -- étapes d'avance acceptées : un appui très court peut passer entre deux regards
local MIN_TIME = 40 -- secondes entre la première étape et le coffre

local SkyTrialRules = {}

function SkyTrialRules.new(): Climb
	return { step = 0, since = nil }
end

-- Le joueur est sur l'objet `order`. Une chute n'efface rien.
function SkyTrialRules.reach(climb: Climb, order: number, now: number)
	if order > climb.step and order <= climb.step + AHEAD then
		climb.step = order
		climb.since = climb.since or now
	end
end

function SkyTrialRules.canOpen(climb: Climb, last: number, now: number): boolean
	return last > 0 and climb.step >= last and climb.since ~= nil and now - climb.since >= MIN_TIME
end

-- Vrai si `point` est dans la boîte de l'objet, élargie : les pieds posés au bord, le corps au-dessus.
function SkyTrialRules.inside(box: CFrame, size: Vector3, point: Vector3): boolean
	local at = box:PointToObjectSpace(point)
	local half = size / 2
	return math.abs(at.X) <= half.X + 4 and math.abs(at.Z) <= half.Z + 4 and at.Y >= -half.Y and at.Y <= half.Y + 8
end

return SkyTrialRules
