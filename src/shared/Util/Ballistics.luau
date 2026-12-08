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

-- Vrai si une balle centrée en `ball` touche un joueur dont la HumanoidRootPart est en `root`.
-- Le corps est un cylindre vertical des pieds à la tête, de rayon BodyRadius. La tolérance réduit la zone de
-- touche, en largeur comme en hauteur (une balle roulante se passe avec le petit bond de 3 studs).
function Ballistics.hits(ball: Vector3, root: Vector3): boolean
	local b = Config.Balls
	local reach = b.Radius - b.HitTolerance
	local horizontal = Vector3.new(ball.X - root.X, 0, ball.Z - root.Z).Magnitude
	if horizontal >= reach + b.BodyRadius then
		return false
	end
	return ball.Y + reach > root.Y - b.BodyBelow and ball.Y - reach < root.Y + b.BodyAbove
end

-- Vrai quand la balle a quitté l'arène : au-delà du rayon et en s'éloignant du centre.
function Ballistics.isOut(position: Vector3, direction: Vector3, center: Vector3, radius: number): boolean
	local offset = Vector3.new(position.X - center.X, 0, position.Z - center.Z)
	return offset.Magnitude > radius and offset:Dot(direction) > 0
end

-- Direction horizontale de `from` vers `to`, ou nil si les deux points sont l'un sur l'autre.
function Ballistics.aim(from: Vector3, to: Vector3): Vector3?
	local flat = Vector3.new(to.X - from.X, 0, to.Z - from.Z)
	return if flat.Magnitude > 1e-3 then flat.Unit else nil
end

-- Centre de l'arène (au niveau du sol) et rayon. Sans carte : sol de la Baseplate (y = 0) à l'origine.
function Ballistics.arena(): (Vector3, number)
	local arena = workspace:FindFirstChild("Arena")
	local floor = arena and arena:FindFirstChild("Floor")
	if floor and floor:IsA("BasePart") then
		local size = floor.Size
		local thickness = math.min(size.X, size.Y, size.Z) -- sol plat : la plus petite dimension est l'épaisseur
		return floor.Position + Vector3.new(0, thickness / 2, 0), Config.Arena.Radius
	end
	return Vector3.zero, Config.Arena.Radius
end

return Ballistics
