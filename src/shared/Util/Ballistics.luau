--!strict
-- Trajectoire et touches des balles : ligne droite, sans gravité. Utilisé par le serveur (qui décide des touches)
-- et par les clients (qui affichent les balles au même endroit). Testé dans tests/Cases/Ballistics_Test.luau.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)

local Ballistics = {}

-- Position d'une balle à l'heure `now` (temps serveur).
function Ballistics.position(origin: Vector3, direction: Vector3, speed: number, firedAt: number, now: number): Vector3
	return origin + direction * (speed * (now - firedAt))
end

-- Vrai si une balle allant de `from` à `to` pendant la dernière image touche un joueur dont la HumanoidRootPart est
-- en `root` (on teste tout le trajet de l'image : une balle rapide ne traverse pas un joueur sans le toucher).
-- Le corps est un cylindre vertical des pieds à la tête, de rayon BodyRadius. La tolérance réduit la zone de
-- touche, en largeur comme en hauteur (le saut de 5 studs passe au-dessus d'une roulante ou d'une balle à la poitrine).
function Ballistics.hits(from: Vector3, to: Vector3, root: Vector3): boolean
	local b = Config.Balls
	local path = Vector3.new(to.X - from.X, 0, to.Z - from.Z)
	local length2 = path:Dot(path)
	local t = if length2 > 0
		then math.clamp(Vector3.new(root.X - from.X, 0, root.Z - from.Z):Dot(path) / length2, 0, 1)
		else 0
	local ball = from:Lerp(to, t)
	local reach = b.Radius - b.HitTolerance
	local horizontal = Vector3.new(ball.X - root.X, 0, ball.Z - root.Z).Magnitude
	if horizontal >= reach + b.BodyRadius then
		return false
	end
	return ball.Y + reach > root.Y - b.BodyBelow and ball.Y - reach < root.Y + b.BodyAbove
end

-- Distance que parcourt une balle (direction horizontale unitaire) avant de sortir du cercle de l'arène.
function Ballistics.exitDistance(origin: Vector3, direction: Vector3, center: Vector3, radius: number): number
	local offset = Vector3.new(origin.X - center.X, 0, origin.Z - center.Z)
	local along = offset:Dot(direction)
	local discriminant = along * along - offset:Dot(offset) + radius * radius
	return if discriminant > 0 then math.max(0, -along + math.sqrt(discriminant)) else 0
end

-- Direction horizontale de `from` vers `to`, ou nil si les deux points sont l'un sur l'autre.
function Ballistics.aim(from: Vector3, to: Vector3): Vector3?
	local flat = Vector3.new(to.X - from.X, 0, to.Z - from.Z)
	return if flat.Magnitude > 1e-3 then flat.Unit else nil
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
