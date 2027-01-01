--!strict
-- Règles pures du contrôle des déplacements. Testé dans tests/Cases/MovementRules_Test.luau.
--
-- Vitesse : un budget de distance par joueur. À chaque vérification, il se remplit de (vitesse de marche × tolérance
-- × temps) sans dépasser un plafond (CatchUpTime secondes de marche + marge), plus la distance d'un dash accepté par
-- le serveur ; la distance parcourue est retirée. Triche seulement si le budget ne suffit pas. Un joueur figé par le
-- lag accumule de quoi rattraper son retard, mais personne ne dépasse durablement vitesse × tolérance.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)

local MovementRules = {}

-- Budget de départ (après une réapparition ou une téléportation par le serveur).
function MovementRules.startBudget(): number
	return Config.Movement.Margin
end

-- Une vérification : renvoie (déplacement possible ?, nouveau budget).
-- `dashDistance` : longueur du dash accepté par le serveur depuis la dernière vérification (0 = pas de dash).
function MovementRules.step(
	budget: number,
	moved: number,
	dt: number,
	walkSpeed: number,
	dashDistance: number
): (boolean, number)
	local m = Config.Movement
	local rate = walkSpeed * m.SpeedTolerance
	local cap = rate * m.CatchUpTime + m.Margin
	local filled = math.min(budget + rate * dt, cap) + dashDistance
	if moved > filled then
		return false, filled
	end
	return true, filled - moved
end

-- Hauteur en plus permise : chacun des deux bonds (saut et double saut) monte de `jumpBonus` studs en plus (carte
-- Ressort), puis de `boost` en proportion (niveau du joueur), comme dans Controllers/Jump.
function MovementRules.extraHeight(jumpBonus: number, boost: number): number
	return 2 * jumpBonus + boost * (Config.Jump.Height + Config.Jump.DoubleJumpHeight + 2 * jumpBonus)
end

-- Vrai si `position` (HumanoidRootPart) est dans l'arène : dans le cercle, ni sous le sol ni plus haut qu'un bond.
-- `extraHeight` : hauteur en plus permise à ce joueur (extraHeight).
function MovementRules.inside(position: Vector3, center: Vector3, radius: number, extraHeight: number): boolean
	local flat = Vector3.new(position.X - center.X, 0, position.Z - center.Z).Magnitude
	local height = position.Y - center.Y
	return flat <= radius + Config.Movement.Margin
		and height >= Config.Movement.MinHeight
		and height <= Config.Movement.MaxHeight + extraHeight
end

-- Vrai si `position` est sur le terrain, au sens strict (sans la marge des joueurs en jeu) : sert à renvoyer en
-- tribune un éliminé qui a sauté par-dessus le mur.
function MovementRules.onField(position: Vector3, center: Vector3, radius: number): boolean
	local flat = Vector3.new(position.X - center.X, 0, position.Z - center.Z).Magnitude
	local height = position.Y - center.Y
	return flat < radius and height >= Config.Movement.MinHeight and height <= Config.Movement.MaxHeight
end

-- Vrai si ce joueur qui ne joue plus doit repartir en tribune. Pas tant que le serveur le fige : c'est l'animation
-- d'élimination (Round.eliminate), qui l'y emmène ensuite.
function MovementRules.trespassing(root: BasePart, center: Vector3, radius: number): boolean
	return not root.Anchored and MovementRules.onField(root.Position, center, radius)
end

return MovementRules
