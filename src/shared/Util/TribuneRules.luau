--!strict
-- Règles des lancers depuis la tribune (issue #248), sans rien toucher au jeu. Utilisé par le serveur (qui décide)
-- et par le client (courbe de visée et vol). Testé dans tests/Cases/TribuneRules_Test.luau.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)

local TribuneRules = {}

-- Tirage pondéré pour un hasard `roll` dans [0, 1[ : un nom de `order`, selon les `Chance` de `items`.
local function pick(order: { string }, items: any, roll: number): string
	local total = 0
	for _, name in order do
		total += items[name].Chance
	end
	local left = roll * total
	for _, name in order do
		left -= items[name].Chance
		if left < 0 then
			return name
		end
	end
	return order[#order]
end

-- La balle et sa rareté : deux hasards indépendants.
function TribuneRules.draw(roll: number): string
	return pick(Config.Tribune.Order, Config.Tribune.Balls, roll)
end

function TribuneRules.drawRarity(roll: number): string
	return pick(Config.Tribune.RarityOrder, Config.Tribune.Rarities, roll)
end

-- Durée du tirage à l'écran : chaque palier de rareté monté l'allonge.
function TribuneRules.drawTime(rarity: string): number
	local t = Config.Tribune
	return t.DrawTime + t.ClimbTime * ((table.find(t.RarityOrder, rarity) or 1) - 1)
end

-- Point visé ramené dans l'arène (cercle `center`, `radius`), au sol.
function TribuneRules.clamp(point: Vector3, center: Vector3, radius: number): Vector3
	local flat = Vector3.new(point.X - center.X, 0, point.Z - center.Z)
	local reach = math.max(radius - 2, 0)
	if flat.Magnitude > reach then
		flat = flat.Unit * reach
	end
	return Vector3.new(center.X + flat.X, center.Y, center.Z + flat.Z)
end

-- Une zone de plus en `at` est-elle permise ? Jamais plus de MaxZones, et ZoneGap studs libres entre deux zones.
function TribuneRules.canPlace(zones: { Vector3 }, at: Vector3): boolean
	local t = Config.Tribune
	if #zones >= t.MaxZones then
		return false
	end
	for _, zone in zones do
		if Vector3.new(zone.X - at.X, 0, zone.Z - at.Z).Magnitude < 2 * t.ZoneRadius + t.ZoneGap then
			return false
		end
	end
	return true
end

-- Le joueur (HumanoidRootPart en `root`) est-il pris dans la zone `at` ? Un saut ne suffit pas à l'éviter.
function TribuneRules.inside(root: Vector3, at: Vector3): boolean
	local height = root.Y - at.Y
	return height > -4
		and height < 12
		and Vector3.new(root.X - at.X, 0, root.Z - at.Z).Magnitude <= Config.Tribune.ZoneRadius
end

-- Point de la courbe à l'avancement `a` (0 : départ, 1 : arrivée).
function TribuneRules.arc(from: Vector3, to: Vector3, a: number): Vector3
	return from:Lerp(to, a) + Vector3.new(0, 4 * Config.Tribune.ArcHeight * a * (1 - a), 0)
end

return TribuneRules
