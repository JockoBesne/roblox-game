--!strict
-- Trajectoire et touches des balles : ligne droite, sans gravité. Utilisé par le serveur (qui décide des touches)
-- et par les clients (qui affichent les balles au même endroit). Testé dans tests/Cases/Ballistics_Test.luau.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)

local Ballistics = {}

-- Position d'une balle à l'heure `now` (temps serveur). `floorY` (roulante) : la balle ne descend pas plus bas, elle
-- roule alors à plat.
function Ballistics.position(
	origin: Vector3,
	direction: Vector3,
	speed: number,
	firedAt: number,
	now: number,
	floorY: number?
): Vector3
	local p = origin + direction * (speed * (now - firedAt))
	return if floorY and p.Y < floorY then Vector3.new(p.X, floorY, p.Z) else p
end

-- Vrai si une balle allant de `from` à `to` pendant la dernière image touche un joueur dont la HumanoidRootPart est
-- en `root` (on teste tout le trajet de l'image : une balle rapide ne traverse pas un joueur sans le toucher).
-- Le corps est un cylindre vertical des pieds à la tête, de rayon BodyRadius. La tolérance réduit la zone de
-- touche, en largeur comme en hauteur (le saut de 6,5 studs passe au-dessus d'une roulante ou d'une balle à la poitrine).
-- `margin` agrandit la zone (frôlements : Config.Combo.NearMargin). `body` remplace le corps de Config.Balls
-- (figure : Config.Figures.Body).
export type Body = { Radius: number, Below: number, Above: number }

function Ballistics.hits(from: Vector3, to: Vector3, root: Vector3, margin: number?, body: Body?): boolean
	local b = Config.Balls
	local radius, below, above = b.BodyRadius, b.BodyBelow, b.BodyAbove
	if body then
		radius, below, above = body.Radius, body.Below, body.Above
	end
	local path = Vector3.new(to.X - from.X, 0, to.Z - from.Z)
	local length2 = path:Dot(path)
	local t = if length2 > 0
		then math.clamp(Vector3.new(root.X - from.X, 0, root.Z - from.Z):Dot(path) / length2, 0, 1)
		else 0
	local ball = from:Lerp(to, t)
	local reach = b.Radius - b.HitTolerance + (margin or 0)
	local horizontal = Vector3.new(ball.X - root.X, 0, ball.Z - root.Z).Magnitude
	if horizontal >= reach + radius then
		return false
	end
	return ball.Y + reach > root.Y - below and ball.Y - reach < root.Y + above
end

-- Distance que parcourt une balle (direction unitaire, qui peut monter ou descendre) avant de sortir du cercle de
-- l'arène vu de dessus. Une balle qui monte sort donc au-dessus du muret, puis disparaît.
function Ballistics.exitDistance(origin: Vector3, direction: Vector3, center: Vector3, radius: number): number
	local offset = Vector3.new(origin.X - center.X, 0, origin.Z - center.Z)
	local flat = Vector3.new(direction.X, 0, direction.Z)
	local a = flat:Dot(flat) -- < 1 si la balle monte ou descend : elle avance moins vite vue de dessus
	if a < 1e-6 then
		return 0
	end
	local along = offset:Dot(flat)
	local discriminant = along * along - a * (offset:Dot(offset) - radius * radius)
	return if discriminant > 0 then math.max(0, (-along + math.sqrt(discriminant)) / a) else 0
end

-- Direction unitaire de `from` vers `to`, hauteur comprise (issue #59 : la balle vise là où est le joueur, même en
-- l'air), ou nil si les deux points sont l'un au-dessus de l'autre. Pour une balle à plat, passer `to` à la hauteur
-- de `from`. Cible collée au canon (moins de 2 studs) : à plat, sinon la balle partirait presque à la verticale et
-- resterait en l'air des minutes.
function Ballistics.aim(from: Vector3, to: Vector3): Vector3?
	local offset = to - from
	local flat = Vector3.new(offset.X, 0, offset.Z)
	if flat.Magnitude <= 1e-3 then
		return nil
	end
	return if flat.Magnitude < 2 then flat.Unit else offset.Unit
end

-- Centre (dessus du sol) et rayon d'un sol plat rond ou carré, posé à plat : la plus petite dimension est
-- l'épaisseur, la plus grande le diamètre. Marche pour le cylindre couché de Studio comme pour un bloc.
function Ballistics.fromFloor(position: Vector3, size: Vector3): (Vector3, number)
	local thickness = math.min(size.X, size.Y, size.Z)
	return position + Vector3.new(0, thickness / 2, 0), math.max(size.X, size.Y, size.Z) / 2
end

-- Centre de l'arène (au niveau du sol) et rayon, lus sur Workspace.Arena.Floor : chaque arène a sa taille.
-- Sans carte : sol de la Baseplate (y = 0) à l'origine, rayon Config.Arena.Radius.
function Ballistics.arena(): (Vector3, number)
	local arena = workspace:FindFirstChild("Arena")
	local floor = arena and arena:FindFirstChild("Floor")
	if floor and floor:IsA("BasePart") then
		return Ballistics.fromFloor(floor.Position, floor.Size)
	end
	return Vector3.zero, Config.Arena.Radius
end

return Ballistics
