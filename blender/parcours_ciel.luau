-- Hub : parcours de plateformes très dur (Workspace.Hub.SkyTrial). Départ caché dans le vide derrière le point d'arrivée,
-- on passe sous l'île, on ressort derrière les portails, puis on monte vers le ciel.
-- Un fouillis d'objets d'entraînement (ReplicatedStorage.Assets.Training) agrandis ou réduits, posés sans régularité.
-- À coller dans la barre de commande Studio, dans une copie du hub synchronisée avec Rojo. Relançable : refait tout.
-- Contrat avec Controllers/SkyTrial : SkyTrial.Steps = les objets (ils ne portent plus un joueur qui tombe).
-- SkyTrial.Gift = le cadeau du sommet (Systems/SkyTrial).
-- Aucun point de sauvegarde : une chute ramène sur la place (attribut Bottom = hauteur où le vide ramène le joueur).
-- Walls remplace Decor.Barrier (même mur invisible autour de la place) avec un seul passage, derrière le point d'arrivée :
-- depuis les portails, on ne peut pas rejoindre la suite du parcours.
--
-- Chaque objet est essayé à des endroits au hasard (toujours les mêmes, voir SEED). Les portées viennent des vrais gestes
-- du jeu (Config : saut, double saut, dash en l'air qui flotte, figure), et un objet n'est gardé que si :
-- - le saut simulé depuis l'objet d'avant passe sans rien cogner, avec peu de bons moments pour appuyer (`wins`) ;
-- - les gestes plus simples n'y suffisent pas ;
-- - aucun objet d'avant (sauf le dernier) ne permet de l'atteindre : pas d'étape qu'on saute.

local Shared = game:GetService("ReplicatedStorage").Shared
local Config = require(Shared.Config)
local training = game:GetService("ReplicatedStorage").Assets.Training
local hub = workspace.Hub

local SEED = 7
local START = Vector3.new(0, -22, 79) -- sous la brume, au ras du bord
local UNDER = 6 -- nombre d'objets sous l'île
local OVER = 78 -- hauteur à partir de laquelle on repasse au-dessus de la place (le mur invisible s'arrête à 65)
local FALL = 7.5 -- un peu moins que FALL de Controllers/SkyTrial : plus bas que ça sous son appui, on est tombé

-- Sauts : montée et vide à franchir, de bord à bord. `moves` : gestes prévus (J saut, F figure, D double saut, A dash) ;
-- `not` : gestes qui ne doivent pas suffire ; `wins` : essais simulés réussis, au moins et au plus (part du total).
type Kind = { rise: { number }, gap: { number }, moves: string, easier: { string }, wins: { number } }
local KINDS: { [string]: Kind } = {
	tall = { rise = { 11.5, 14.4 }, gap = { 2, 9 }, moves = "JD", easier = {}, wins = { 0.02, 0.5 } },
	mid = { rise = { 5, 11 }, gap = { 22, 34 }, moves = "JDA", easier = { "JD", "FD" }, wins = { 0.03, 0.5 } },
	far = { rise = { 3.5, 7 }, gap = { 27, 36 }, moves = "JDA", easier = { "JD", "FD" }, wins = { 0.03, 0.5 } },
	ultra = { rise = { -3, 4 }, gap = { 36, 45 }, moves = "FDA", easier = { "JD", "FD", "JDA" }, wins = { 0.02, 0.6 } },
	flat = { rise = { -2, 1 }, gap = { 14, 20 }, moves = "JD", easier = {}, wins = { 0.03, 0.9 } },
	short = { rise = { 3, 6 }, gap = { 4, 10 }, moves = "JD", easier = {}, wins = { 0.03, 1 } },
	drop = { rise = { -6.5, -3 }, gap = { 22, 38 }, moves = "JDA", easier = { "JD" }, wins = { 0.03, 1 } },
}
-- L'ordre des sauts. Un petit saut (short, flat) suit toujours un grand vide et précède une grande montée ou un grand vide :
-- sinon on le sauterait. L'objet est tiré au sort dans POOL, chacun une seule fois.
local PATH = {
	-- Sous l'île
	"drop",
	"drop",
	"drop",
	"ultra",
	"far",
	"far",
	-- Derrière les portails, puis dans le ciel
	"tall",
	"mid",
	"short",
	"tall",
	"far",
	"tall",
	"mid",
	"short",
	"tall",
	"ultra",
	"flat",
	"ultra",
	"tall",
	"mid",
	"tall",
	"far",
	"tall",
	"mid",
	"short",
	"tall",
	"mid",
	"tall",
	"ultra",
	"tall",
	"mid",
	"tall",
	"far",
	"tall",
	"mid",
	"ultra",
	"mid",
}
local SUMMIT = { "Gladiator", 58, 0.4 } -- mont Olympe
-- arène, palier, échelle
local POOL: { { any } } = {
	{ "Gladiator", 3, 2.2 }, -- casque
	{ "Gladiator", 8, 1.2 }, -- coffre au butin
	{ "Gladiator", 12, 1.1 }, -- trône
	{ "Gladiator", 14, 1.1 }, -- table du banquet
	{ "Gladiator", 15, 1 }, -- tambour des rameurs
	{ "Gladiator", 16, 1 },
	{ "Gladiator", 17, 1 },
	{ "Gladiator", 20, 0.8 }, -- catapulte
	{ "Gladiator", 21, 0.8 },
	{ "Gladiator", 32, 0.5 }, -- obélisque
	{ "Gladiator", 38, 0.7 }, -- galère
	{ "Gladiator", 42, 0.6 }, -- aqueduc
	{ "Inferno", 1, 1.2 }, -- boule de cristal
	{ "Inferno", 3, 1.1 }, -- enclume
	{ "Inferno", 4, 1.2 }, -- œuf de dragon
	{ "Inferno", 6, 1.2 }, -- sablier
	{ "Inferno", 8, 1.4 }, -- épée
	{ "Inferno", 9, 1.1 }, -- cercueil
	{ "Inferno", 13, 0.9 }, -- cage
	{ "Inferno", 16, 1.1 }, -- crâne de dragon
	{ "Inferno", 17, 1.2 }, -- moto
	{ "Inferno", 18, 0.9 }, -- cloche
	{ "Inferno", 20, 1 },
	{ "Inferno", 24, 1.2 }, -- barque
	{ "Inferno", 25, 1 },
	{ "Inferno", 27, 0.8 }, -- grand orgue
	{ "Inferno", 28, 0.8 },
	{ "Inferno", 31, 0.6 }, -- monster truck
	{ "Inferno", 35, 1 }, -- train
	{ "Inferno", 54, 0.5 }, -- dragon d'os
	{ "Neon", 17, 0.9 },
	{ "Neon", 24, 0.8 },
	{ "Neon", 33, 0.5 },
	{ "Neon", 37, 0.6 }, -- deux taxis au bout d'une barre
	{ "Neon", 43, 0.6 }, -- zeppelins
	{ "Neon", 48, 0.4 },
	{ "Forest", 6, 1 },
	{ "Forest", 7, 0.8 },
	{ "Forest", 8, 0.8 },
	{ "Forest", 9, 0.7 },
	{ "Forest", 11, 0.7 },
	{ "Forest", 12, 0.6 },
	{ "Forest", 17, 0.5 },
	{ "Forest", 24, 0.4 },
	{ "Sport", 20, 1 }, -- haltères
	{ "Sport", 32, 1 },
	{ "Sport", 47, 0.6 },
	{ "Sport", 55, 0.35 },
}

-- Attaches et chaînes de l'exercice : pas dans le parcours.
local SKIP = { "Grip", "Waist", "Belt", "Chain", "Bar", "Sky", "Rope" }

local old = hub:FindFirstChild("SkyTrial")
if old then
	old:Destroy()
end
local trial = Instance.new("Model")
trial.Name = "SkyTrial"
local function folder(name: string): Folder
	local f = Instance.new("Folder")
	f.Name = name
	f.Parent = trial
	return f
end
local steps, walls, decor = folder("Steps"), folder("Walls"), folder("Decor")
trial.Parent = hub

local rng = Random.new(SEED)
local barrier = hub.Decor.Barrier

-- Le mur invisible, en segments : comme Barrier, mais ouvert derrière le point d'arrivée (deux segments en moins).
local SIDES, INNER, OUTER, TOP = 40, 69.4, 71, 65
for i = 1, SIDES do
	if i == 1 or i == SIDES then
		continue
	end
	local wall = Instance.new("Part")
	wall.Name = "Wall"
	wall.Size = Vector3.new(2 * OUTER * math.tan(math.pi / SIDES) + 0.2, TOP, OUTER - INNER)
	wall.CFrame = CFrame.Angles(0, (i - 0.5) * 2 * math.pi / SIDES, 0) * CFrame.new(0, TOP / 2, (INNER + OUTER) / 2)
	wall.Transparency, wall.Anchored, wall.CastShadow, wall.CanTouch = 1, true, false, false
	wall.Parent = walls
end
barrier.CanCollide = false

-- La roche sous l'île ne se touche pas : on la moule en blocs, le temps du calcul, pour ne pas y passer la tête.
local mould = Instance.new("Folder")
mould.Name = "ParcoursMoule"
mould.Parent = workspace
local CELL = 3
for _, name in { "Hub_IslandRock", "Hub_IslandCrystal" } do
	local rock = hub.Decor.Objets:FindFirstChild(name, true) :: MeshPart
	local mesh = game:GetService("AssetService"):CreateEditableMeshAsync(rock.MeshContent)
	local scale = rock.Size / rock.MeshSize
	for x = -72, 72, CELL do
		for z = -72, 72, CELL do
			local a = rock.CFrame:PointToObjectSpace(Vector3.new(x + 0.1, -60, z + 0.1)) / scale
			local b = rock.CFrame:PointToObjectSpace(Vector3.new(x + 0.1, 0, z + 0.1)) / scale
			local face, point = mesh:RaycastLocal(a, b - a)
			local y = if face then rock.CFrame:PointToWorldSpace(point * scale).Y else 0
			if y < -1.5 then
				local block = Instance.new("Part")
				block.Anchored, block.Size = true, Vector3.new(CELL, -y, CELL)
				block.Position = Vector3.new(x, y / 2, z)
				block.Parent = mould
			end
		end
	end
	mesh:Destroy()
	task.wait()
end

local function build(arena: string, tier: number, scale: number): Model
	local model = Instance.new("Model")
	for _, part in training[arena]["T" .. tier]:GetDescendants() do
		if part:IsA("BasePart") and not table.find(SKIP, part.Name) then
			local copy = part:Clone()
			copy:ClearAllChildren()
			copy.Anchored, copy.CanCollide, copy.CanQuery = true, true, true
			copy.CanTouch, copy.CastShadow = false, false
			copy.Parent = model
		end
	end
	model:ScaleTo(scale)
	model.WorldPivot = CFrame.new(model:GetBoundingBox().Position)
	model:PivotTo(CFrame.new(0, 3000, 0)) -- loin de tout, pour mesurer
	model.Parent = steps
	return model
end

-- Un geste image par image, comme Controllers/Jump, Dash et Figures. `air`/`dash` : instants du double saut et du dash,
-- `wait` : temps avant d'avancer. `visit(x, y, v, dt)` à chaque pas ; il renvoie vrai pour arrêter.
local G = workspace.Gravity
local WALK = game:GetService("StarterPlayer").CharacterWalkSpeed
type Moves = { figure: boolean, air: number?, dash: number?, wait: number }
local function fly(m: Moves, dt: number, visit: (number, number, number) -> boolean)
	local figure = Config.Figures.Gravity
	local v = math.sqrt(2 * G * (if m.figure then figure else 1) * Config.Jump.Height)
	local figureEnd = if m.figure then 2 * v / (G * figure) + 0.1 else 0
	local x, y, t, hang, push = 0, 0, 0, 0, 0
	local air, dash = m.air, m.dash
	while y > -FALL and t < 3 do
		if dash and t >= dash then
			dash, figureEnd = nil, math.min(figureEnd, t)
			v = math.sqrt(2 * G * Config.Dash.Air.Gravity * Config.Dash.Air.Pop)
			hang, push = t + Config.Dash.Air.Hang, t + Config.Dash.Duration
		end
		if air and t >= air and t >= figureEnd then
			air, hang = nil, 0
			v = math.sqrt(2 * G * Config.Jump.DoubleJumpHeight)
		end
		local g = G * (if t < figureEnd then figure elseif t < hang then Config.Dash.Air.Gravity else 1)
		local speed = if t < push
			then Config.Dash.Distance / Config.Dash.Duration
			elseif t < figureEnd then Config.Figures.Speed
			elseif t < m.wait then 0
			else WALK
		v -= g * dt
		y += v * dt
		x += speed * dt
		t += dt
		if visit(x, y, v) then
			return
		end
	end
end

-- Tous les essais d'un enchaînement (« JDA »…).
local function tries(moves: string, step: number): { Moves }
	local list: { Moves } = {}
	local figure = moves:sub(1, 1) == "F"
	for air = if figure then 0.7 else 0.12, 1.5, step do
		if moves:find("A") then
			for dash = 0.12, 1.5, step do
				table.insert(list, { figure = figure, air = air, dash = dash, wait = 0 })
			end
		else
			for wait = 0, if figure then 0 else 0.5, 0.1 do
				table.insert(list, { figure = figure, air = air, wait = wait })
			end
		end
	end
	return list
end

-- Plus grand vide franchi selon la montée, sans obstacle : REACH[gestes][montée en demi-studs].
local REACH: { [string]: { [number]: number } } = {}
local TRIES: { [string]: { Moves } } = {}
for _, moves in { "JD", "FD", "JDA", "FDA" } do
	local best: { [number]: number } = {}
	for _, m in tries(moves, 0.04) do
		fly(m, 1 / 120, function(x, y, v)
			if v < 0 then
				for r = -2 * FALL, math.floor(y * 2) do
					best[r] = math.max(best[r] or 0, x)
				end
			end
			return false
		end)
	end
	REACH[moves] = best
	TRIES[moves] = tries(moves, 0.09)
	task.wait()
end

-- Endroits où l'on tient debout à l'aise, vus du dessus (repère du modèle), puis toutes les surfaces à peu près plates :
-- de quoi tenir sur la pointe des pieds pour tricher.
local GRID = 0.5
local function spots(model: Model): ({ Vector3 }, { Vector3 })
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { model }
	local size = model:GetExtentsSize()
	local nx, nz = math.floor(size.X / 2 / GRID), math.floor(size.Z / 2 / GRID)
	local heights: { [number]: { [number]: number } } = {}
	local flat: { Vector3 } = {}
	for x = -nx, nx do
		heights[x] = {}
		for z = -nz, nz do
			local from = Vector3.new(x * GRID, 3000 + size.Y / 2 + 2, z * GRID)
			local hit = workspace:Raycast(from, Vector3.new(0, -size.Y - 4, 0), params)
			if hit then
				heights[x][z] = hit.Position.Y - 3000
				if hit.Normal.Y > 0.7 then
					table.insert(flat, Vector3.new(x, hit.Position.Y - 3000, z))
				end
			end
		end
	end
	local stand: { Vector3 } = {}
	for _, p in flat do
		local level, clear = 0, true
		for dx = -2, 2 do
			local column = heights[p.X + dx]
			for dz = -2, 2 do
				local h = column and column[p.Z + dz]
				if h and h > p.Y + 0.8 then
					clear = false -- collé à une paroi : le corps ne rentrerait pas
				elseif h and math.abs(dx) + math.abs(dz) == 1 and math.abs(h - p.Y) < 0.5 then
					level += 1
				end
			end
		end
		if level >= 2 and clear then
			table.insert(stand, Vector3.new(p.X * GRID, p.Y, p.Z * GRID))
		end
	end
	local loose: { Vector3 } = {}
	-- Grille plus fine, jusqu'au ras du bord : un rebord de quelques dixièmes de stud suffit pour tricher.
	local fine = math.max(0.2, math.max(size.X, size.Z) / 80)
	for x = -size.X / 2, size.X / 2, fine do
		for z = -size.Z / 2, size.Z / 2, fine do
			local hit =
				workspace:Raycast(Vector3.new(x, 3000 + size.Y / 2 + 2, z), Vector3.new(0, -size.Y - 4, 0), params)
			if hit and hit.Normal.Y > 0.7 then
				table.insert(loose, hit.Position - Vector3.new(0, 3000, 0))
			end
		end
	end
	return stand, loose
end

local function flatten(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

-- Les appuis qu'on rejoint à pied (ou d'un petit saut) depuis `from`.
local function connected(stand: { Vector3 }, from: Vector3): { Vector3 }
	local left, group, i = table.clone(stand), { from }, 1
	while i <= #group and #left > 0 do
		local at = group[i]
		for j = #left, 1, -1 do
			if flatten(left[j] - at).Magnitude < 3 and math.abs(left[j].Y - at.Y) < 4 then
				table.insert(group, left[j])
				left[j] = left[#left]
				left[#left] = nil
			end
		end
		i += 1
	end
	return group
end

-- Au plus `n` appuis, en gardant ceux du bord (les plus loin du milieu d'abord).
local function thin(points: { Vector3 }, n: number): { Vector3 }
	local list = table.clone(points)
	table.sort(list, function(a, b)
		return flatten(a).Magnitude > flatten(b).Magnitude
	end)
	local kept: { Vector3 } = {}
	local apart = 0.4
	while true do
		table.clear(kept)
		for _, p in list do
			local ok = true
			for _, q in kept do
				if (p - q).Magnitude < apart then
					ok = false
					break
				end
			end
			if ok then
				table.insert(kept, p)
			end
		end
		if #kept <= n then
			return kept
		end
		apart *= 1.4
	end
end

-- Le meilleur saut d'un ensemble d'appuis à l'autre : marge (studs) entre la portée et le vide, négative = hors d'atteinte.
local function margin(from: { Vector3 }, to: { Vector3 }, moves: string): (number, Vector3, Vector3)
	local best, a, b = -math.huge, from[1], to[1]
	local reach = REACH[moves]
	for _, p in from do
		for _, q in to do
			local far = reach[math.ceil((q.Y - p.Y) * 2)]
			if far then
				local slack = far - flatten(q - p).Magnitude
				if slack > best then
					best, a, b = slack, p, q
				end
			end
		end
	end
	return best, a, b
end

-- Essais simulés qui arrivent sans rien cogner, et celui du milieu.
local BODY = Vector3.new(2, 4.6, 2)
local params = RaycastParams.new()
params.FilterDescendantsInstances = { barrier }
local function try(from: Vector3, to: Vector3, moves: string): (number, Moves?)
	local flat = flatten(to - from)
	local reach, dir, rise = flat.Magnitude, flat.Unit, to.Y - from.Y
	local good: { Moves } = {}
	for _, m in TRIES[moves] do
		local x0, y0, won = 0, 0.3, false
		fly(m, 1 / 40, function(x, y, v)
			x = math.min(x, reach)
			y += 0.3
			if reach - x < 0.6 and v < 0 and y <= rise + 0.3 then
				won = y0 >= rise - 0.2
				return true
			end
			local a = from + dir * x0 + Vector3.new(0, y0 + BODY.Y / 2 + 0.3, 0)
			local b = from + dir * x + Vector3.new(0, y + BODY.Y / 2 + 0.3, 0)
			if
				(y < rise - 2 and v < 0 and not m.air and not m.dash)
				or workspace:Blockcast(CFrame.new(a), BODY, b - a, params)
			then
				return true
			end
			x0, y0 = x, y
			return false
		end)
		if won then
			table.insert(good, m)
		end
	end
	return #good / #TRIES[moves], good[math.ceil(#good / 2)]
end

-- Vrai si `model` laisse la place de se tenir debout à cet appui.
local body = Instance.new("Part")
body.Size, body.Anchored = Vector3.new(3, 6, 3), true
local function roomAt(spot: Vector3, model: Model): boolean
	local overlap = OverlapParams.new()
	overlap.FilterType = Enum.RaycastFilterType.Include
	overlap.FilterDescendantsInstances = { model }
	body.CFrame = CFrame.new(spot + Vector3.new(0, 3.6, 0))
	body.Parent = workspace
	local clear = #workspace:GetPartsInPart(body, overlap) == 0
	body.Parent = nil
	return clear
end

-- Un objet au-dessus ou au-dessous de la place, ou dehors ; jamais à portée de quelqu'un resté sur l'île.
local function free(model: Model): boolean
	local cf, size = model:GetBoundingBox()
	local middle = cf:PointToObjectSpace(Vector3.new(0, cf.Y, 0))
	local near = cf
		* Vector3.new(math.clamp(middle.X, -size.X / 2, size.X / 2), 0, math.clamp(middle.Z, -size.Z / 2, size.Z / 2))
	local half = size.Y / 2
	if Vector3.new(near.X, 0, near.Z).Magnitude < 73 and cf.Y - half < TOP + 2 and cf.Y + half > -1.5 then
		return false
	end
	local overlap = OverlapParams.new()
	overlap.FilterDescendantsInstances = { model, barrier }
	overlap.MaxParts = 1
	for _, part in model:GetChildren() do
		if #workspace:GetPartsInPart(part, overlap) > 0 then
			return false
		end
	end
	return true
end

-- Le chemin voulu : `at` est-il au bon endroit pour l'objet `i`, en venant de `from` ?
local function onRoute(i: number, from: Vector3, at: Vector3): boolean
	if i <= UNDER then
		-- Sous l'île, d'un bord à l'autre, en zigzag.
		local z = START.Z - i * (START.Z + 92) / UNDER
		return math.abs(at.X) < 52 and math.abs(at.Z - z) < (if i == UNDER then 10 else 17)
	elseif at.Y < OVER then
		return math.abs(at.X) < 62 and at.Z < -80 and at.Z > -140
	end
	local far = if i > #PATH - 4 then 45 else 72
	return flatten(at).Magnitude < math.max(far, flatten(from).Magnitude - 6)
end

type Placed = {
	entry: { any },
	model: Model,
	from: Vector3,
	target: Vector3,
	moves: string,
	wins: number,
	stand: { Vector3 }, -- appuis atteints en arrivant
	loose: { Vector3 }, -- toutes ses surfaces
	bounds: { number }, -- rayon, bas et haut des surfaces
	rest: Vector3,
	note: string,
}
local done: { Placed } = {}
local startStand: { Vector3 } = {}
for i = 0, 7 do
	table.insert(startStand, START + CFrame.Angles(0, i * math.pi / 4, 0) * Vector3.new(4, 0, 0))
end

-- Vrai si le nouvel objet ne gêne aucun saut ni appui déjà placé.
local function harmless(model: Model): boolean
	local cf, size = model:GetBoundingBox()
	local radius = flatten(size).Magnitude / 2 + 3
	for _, jump in done do
		if not roomAt(jump.rest, model) or not roomAt(jump.target, model) or not roomAt(jump.from, model) then
			return false
		end
	end
	for _, jump in done do
		local line = flatten(jump.target - jump.from)
		local along = math.clamp(flatten(cf.Position - jump.from):Dot(line) / line:Dot(line), 0, 1)
		local near = flatten(jump.from + line * along - cf.Position).Magnitude < radius
		local level = cf.Y - size.Y / 2 < math.max(jump.from.Y, jump.target.Y) + 24
			and cf.Y + size.Y / 2 > math.min(jump.from.Y, jump.target.Y) - 9
		if near and level and try(jump.from, jump.target, jump.moves) < jump.wins * 0.9 then
			return false
		end
	end
	return true
end

-- Aucun raccourci : de tous les objets d'avant sauf le dernier, `points` est hors d'atteinte, même en rasant les bords.
local EDGE = 1
local HOIST = 1 -- on se hisse d'un stud
local function bounds(points: { Vector3 }, middle: Vector3): { number }
	local radius, low, high = 0, math.huge, -math.huge
	for _, p in points do
		radius = math.max(radius, flatten(p - middle).Magnitude)
		low, high = math.min(low, p.Y), math.max(high, p.Y)
	end
	return { radius, low, high }
end
local function noShortcut(points: { Vector3 }, middle: Vector3): boolean
	local mine = bounds(points, middle)
	for k = 0, #done - 1 do
		local before = if k == 0 then startStand else done[k].loose
		local at = if k == 0 then START else done[k].model:GetPivot().Position
		local theirs = if k == 0 then { 4.5, START.Y, START.Y } else done[k].bounds
		if
			flatten(at - middle).Magnitude - mine[1] - theirs[1] > 52
			or mine[2] - theirs[3] > 18
			or mine[3] < theirs[2] - 8
		then
			continue -- bien trop loin, trop haut ou trop bas
		end
		local raised: { Vector3 } = {}
		for _, p in before do
			table.insert(raised, p + Vector3.new(0, HOIST, 0))
		end
		if margin(raised, points, "FDA") > -EDGE or margin(raised, points, "JDA") > -EDGE then
			return false
		end
	end
	return true
end

-- Une place pour l'objet `i` ; nil si aucun essai ne convient.
local TRIALS = 250
local why: { [string]: number } = {}
local function place(i: number): Placed?
	local kind = KINDS[PATH[i]]
	local entry
	if i == #PATH then
		entry = SUMMIT
	else
		repeat
			entry = POOL[rng:NextInteger(1, #POOL)]
			local used = false
			for _, placed in done do
				used = used or placed.entry == entry
			end
		until not used
	end
	local before = if i == 1 then startStand else done[i - 1].stand
	local from = if i == 1 then START else done[i - 1].rest
	local model = build(entry[1], entry[2], entry[3])
	model.Name = string.format("%02d_%s%d", i, entry[1], entry[2])
	local all, surfaces = spots(model)
	if #all == 0 then
		model:Destroy()
		return nil
	end
	local edge, tips = thin(all, 40), thin(surfaces, 60)
	local tricks = if i == 1 then startStand else done[i - 1].loose
	table.clear(why)
	local function no(reason: string)
		why[reason] = (why[reason] or 0) + 1
	end
	local valid = 0
	for n = 1, 6 * TRIALS do
		if valid >= TRIALS then
			break
		elseif n % 60 == 0 then
			task.wait()
		end
		local heading = rng:NextNumber(0, 2 * math.pi)
		local gap = rng:NextNumber(kind.gap[1], kind.gap[2])
		local rise = rng:NextNumber(kind.rise[1], kind.rise[2])
		local start = before[rng:NextInteger(1, #before)]
		local target = start + Vector3.new(math.cos(heading) * gap, rise, math.sin(heading) * gap)
		local cf = CFrame.new(target)
			* CFrame.Angles(0, rng:NextNumber(0, 2 * math.pi), 0)
			* CFrame.new(-edge[rng:NextInteger(1, #edge)])
		-- Recalé une fois : le vrai saut va de bord à bord, pas forcément entre les deux points tirés au sort.
		local first: { Vector3 } = {}
		for _, p in edge do
			table.insert(first, cf * p)
		end
		local _, near, there = margin(before, first, kind.moves)
		local line = flatten(there - near)
		if line.Magnitude > 0.1 then
			cf += line.Unit * (gap - line.Magnitude) + Vector3.new(0, rise - (there.Y - near.Y), 0)
		end
		if not onRoute(i, from, cf.Position) then
			continue
		end
		valid += 1
		if valid % 40 == 0 then
			task.wait()
		end
		local points: { Vector3 } = {}
		for _, p in edge do
			table.insert(points, cf * p)
		end
		local loose: { Vector3 } = {}
		for _, p in tips do
			table.insert(loose, cf * p)
		end
		local slack, a, b = margin(before, points, kind.moves)
		local realGap, realRise = flatten(b - a).Magnitude, b.Y - a.Y
		if
			slack < 0.5
			or realGap < kind.gap[1]
			or realGap > kind.gap[2]
			or realRise < kind.rise[1]
			or realRise > kind.rise[2]
		then
			no("saut")
			continue
		end
		local easy = false
		for _, moves in kind.easier do
			easy = easy or margin(tricks, loose, moves) > -0.5
		end
		if easy then
			no("facile")
			continue
		end
		if not noShortcut(loose, cf.Position) then
			no("raccourci")
			continue
		end
		model:PivotTo(cf)
		if not free(model) then
			no("place")
			continue
		end
		local wins, best = try(a, b, kind.moves)
		if not best or wins < kind.wins[1] or wins > kind.wins[2] then
			no("simulation")
			continue
		end
		if not harmless(model) then
			no("gêne")
			continue
		end
		local group = connected(all, cf:PointToObjectSpace(b))
		local middle = Vector3.zero
		for _, p in group do
			middle += p / #group
		end
		local rest = group[1]
		for _, p in group do
			if (p - middle).Magnitude < (rest - middle).Magnitude then
				rest = p
			end
		end
		local stand: { Vector3 } = {}
		for _, p in thin(group, 40) do
			table.insert(stand, cf * p)
		end
		model:SetAttribute("Order", i)
		model:SetAttribute("Kind", PATH[i])
		model:SetAttribute("From", a)
		model:SetAttribute("In", b)
		model:SetAttribute("Out", cf * rest)
		model:SetAttribute("Figure", best.figure)
		model:SetAttribute("AirJump", best.air)
		model:SetAttribute("Dash", best.dash)
		model:SetAttribute("Wait", best.wait)
		return {
			entry = entry,
			model = model,
			from = a,
			target = b,
			moves = kind.moves,
			wins = wins,
			stand = stand,
			loose = loose,
			bounds = bounds(loose, cf.Position),
			rest = cf * rest,
			note = string.format(
				"%s %s +%.1f à %.1f, réussite %d%%",
				model.Name,
				PATH[i],
				realRise,
				realGap,
				wins * 100
			),
		}
	end
	model:Destroy()
	return nil
end

-- Bloqué : on essaie d'autres objets, puis on en enlève un, deux ou trois et on repart de là.
local blocked, stuck = 0, 0
while #done < #PATH do
	assert(trial.Parent, "relancé ailleurs")
	local i = #done + 1
	local placed = place(i)
	if placed then
		table.insert(done, placed)
		stuck = 0
		trial:SetAttribute("Progress", placed.note)
	else
		blocked += 1
		local reasons = ""
		for reason, n in why do
			reasons ..= ` {reason} {n}`
		end
		trial:SetAttribute("Progress", `bloqué à l'objet {i} ({blocked}) :{reasons}`)
		assert(blocked < 1500, `bloqué à l'objet {i} :{reasons}`)
		stuck += 1
		if stuck >= 6 then
			stuck = 0
			for _ = 1, math.min(rng:NextInteger(1, 3), #done) do
				(table.remove(done) :: Placed).model:Destroy()
			end
		end
	end
end
trial:SetAttribute("Progress", nil)
local top = done[#done].rest
local report = { `{#done} objets, {blocked} essais ratés, sommet à {math.round(top.Y)} studs` }
for _, placed in done do
	table.insert(report, placed.note)
end

-- Cadeau au sommet, au-dessus de l'appui : donné par Systems/SkyTrial, caché une fois pris (Controllers/SkyTrial).
local gift = Instance.new("Model")
gift.Name = "Gift"
local function wrap(size: Vector3, at: CFrame, color: string)
	local part = Instance.new("Part")
	part.Size, part.CFrame, part.Color = size, at, Color3.fromHex(color)
	part.Material = if color == "FFC83D" then Enum.Material.Neon else Enum.Material.SmoothPlastic
	part.Anchored, part.CastShadow = true, false
	part.CanCollide, part.CanTouch, part.CanQuery = false, false, false
	part.Parent = gift
end
local heart = CFrame.new(top + Vector3.new(0, 9, 0))
wrap(Vector3.new(4, 3, 4), heart, "7B3FE4")
wrap(Vector3.new(4.4, 1, 4.4), heart * CFrame.new(0, 1.9, 0), "9A5CFF")
wrap(Vector3.new(0.8, 4.02, 4.5), heart * CFrame.new(0, 0.5, 0), "FFC83D")
wrap(Vector3.new(4.5, 4.02, 0.8), heart * CFrame.new(0, 0.5, 0), "FFC83D")
for _, side in { -1, 1 } do
	wrap(Vector3.new(1.8, 0.9, 0.7), heart * CFrame.new(side * 0.9, 3, 0) * CFrame.Angles(0, 0, side * 0.5), "FFC83D")
end
gift.WorldPivot = heart
gift.Parent = trial

-- Dalle de départ, dans le vide. Hors de Steps : elle porte aussi celui qui saute du muret.
local slab = Instance.new("Part")
slab.Name, slab.Shape, slab.Size = "Start", Enum.PartType.Cylinder, Vector3.new(1, 9, 9)
slab.CFrame = CFrame.new(START - Vector3.new(0, 0.5, 0)) * CFrame.Angles(0, 0, math.pi / 2)
slab.Color, slab.Material = Color3.fromHex("F2C14E"), Enum.Material.Metal
slab.Anchored, slab.CanTouch, slab.CastShadow = true, false, false
slab.Parent = decor

local bottom = START.Y
for _, placed in done do
	bottom = math.min(bottom, placed.target.Y)
end
trial:SetAttribute("Bottom", bottom - 15)
mould:Destroy()

return table.concat(report, "\n")
