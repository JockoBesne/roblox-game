-- Sommet du parcours du ciel : remplace le dernier objet de blender/parcours_ciel.luau par l'île et son coffre.
-- À lancer dans Studio (Edit) après avoir importé blender/sommet.fbx (File › Import 3D, options par défaut). Relançable.
-- Contrat avec le code (Controllers/SkyChest, Systems/SkyTrial), sous Workspace.Hub.SkyTrial :
--   Steps.<37_…>  l'île, solide (Marble, Stone) et le coffre plein (Block) ; attributs des sauts comme les autres objets
--   Chest.Body, Chest.Lid, Chest.Wings.Left / .Right (pivots : pied du coffre, charnières), Chest.Lock (l'invite), Chest.Spires.1-5, Chest.Rays.1-5
local ServerStorage = game:GetService("ServerStorage")
local trial = workspace.Hub.SkyTrial

local METAL, NEON, SMOOTH = Enum.Material.Metal, Enum.Material.Neon, Enum.Material.SmoothPlastic
local LOOK: { [string]: { any } } = {
	Ivory = { "f3e6cb", SMOOTH, 0.05 },
	Deep = { "b8690f", METAL, 0 },
	Gem = { "ff5a14", NEON, 0 },
	Inside = { "3a0a10", SMOOTH, 0 },
	Amethyst = { "9a4dff", SMOOTH, 0.18 },
	Marble = { "e9e2f7", Enum.Material.Marble, 0 },
	Gold = { "f2c14e", METAL, 0 },
	Stone = { "4b3a78", SMOOTH, 0 },
	Rock = { "33206b", Enum.Material.Slate, 0 },
	Rune = { "c58bff", NEON, 0 },
	Violet = { "9a4dff", SMOOTH, 0.18 },
	Light = { "d9a8ff", NEON, 0 },
}
local HINGE = Vector3.new(0, 1.06 * 3.2, 1.52 / 2 * 3.2) -- sommet.py : hauteur de la caisse, demi-profondeur
local WING = Vector3.new(1.22 * 3.2, 0.72 * 3.2, 0.1 * 3.2) -- épaule d'une aile, du côté +X
local FLOOR = 1.12 -- dessus de l'estrade
local RADIUS = 11
local GAP, RISE = 24.2, 10.6 -- le dernier saut, de bord à bord (kind « mid »)

-- Maillages importés, rangés dans ServerStorage.DecorSources. Tous ont la même origine : le dessus de l'île est à 0.
local sources = ServerStorage:FindFirstChild("DecorSources")
for _, d in workspace:GetDescendants() do
	if d:IsA("MeshPart") and d.Name:match("^Sommet_") and not d:IsDescendantOf(trial) then
		local old = sources:FindFirstChild(d.Name)
		if old then
			old:Destroy()
		end
		local model = d.Parent
		d.Parent = sources
		if model and model:IsA("Model") and model ~= workspace and #model:GetDescendants() == 0 then
			model:Destroy()
		end
	end
end
local marble = sources:FindFirstChild("Sommet_IslandMarble")
assert(marble, "importer d'abord blender/sommet.fbx")
local k = 22 / marble.Size.X
local origin = marble.Position + Vector3.new(0, 0.75 / k, 0)

local function piece(name: string, cf: CFrame, parent: Instance): MeshPart
	local source = sources:FindFirstChild("Sommet_" .. name)
	assert(source, "maillage absent : " .. name)
	local look = LOOK[name:match("(%u%l+)$")]
	local part = source:Clone()
	part:ClearAllChildren()
	part.Size = source.Size * k
	part.CFrame = cf * CFrame.new((source.Position - origin) * k)
	part.Color, part.Material, part.Reflectance = Color3.fromHex(look[1]), look[2], look[3]
	part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery = true, false, false, false
	part.CollisionFidelity = Enum.CollisionFidelity.Box
	part.Parent = parent
	return part
end

-- Où : on saute du dossier du trône (36) dans une direction où l'objet 35 est hors de portée.
local steps: { [number]: Model } = {}
for _, step in trial.Steps:GetChildren() do
	steps[step:GetAttribute("Order")] = step
end
local last, throne = steps[37], steps[36]
local seat = throne:GetAttribute("Out")
local function surface(model: Model, low: number, high: number): { Vector3 }
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { model }
	local box, size = model:GetBoundingBox(), model:GetExtentsSize()
	local points = {}
	for x = -size.X / 2, size.X / 2, 0.3 do
		for z = -size.Z / 2, size.Z / 2, 0.3 do
			local top = Vector3.new(box.X + x, box.Y + size.Y / 2 + 2, box.Z + z)
			local hit = workspace:Raycast(top, Vector3.new(0, -size.Y - 4, 0), params)
			if hit and hit.Normal.Y > 0.7 and hit.Position.Y > low and hit.Position.Y < high then
				table.insert(points, hit.Position)
			end
		end
	end
	return points
end
local level, before = surface(throne, seat.Y - 0.4, seat.Y + 0.4), surface(steps[35], 0, 1e4)
local best, from, middle, way = -math.huge, seat, seat, Vector3.zAxis
for degrees = 0, 355, 5 do
	local d = Vector3.new(math.sin(math.rad(degrees)), 0, math.cos(math.rad(degrees)))
	local edge = level[1]
	for _, p in level do
		if p:Dot(d) > edge:Dot(d) then
			edge = p
		end
	end
	edge -= d * 0.3
	local center = Vector3.new(edge.X, seat.Y + RISE, edge.Z) + d * (GAP + RADIUS)
	local near = math.huge -- vide laissé depuis l'objet 35
	for _, p in before do
		near = math.min(near, ((center - p) * Vector3.new(1, 0, 1)).Magnitude - RADIUS)
	end
	local score = math.min(near, 60) - 0.05 * (center * Vector3.new(1, 0, 1)).Magnitude -- et pas trop loin de la place
	if score > best then
		best, from, middle, way = score, edge, center, d
	end
end
assert(best > 44, "raccourci possible depuis l'objet 35 : vide " .. best)

local cf = CFrame.lookAt(middle, middle - way) -- la façade regarde celui qui arrive
local kept = {}
for _, name in { "Kind", "Order", "Figure", "AirJump", "Dash", "Wait" } do
	kept[name] = last:GetAttribute(name)
end
last:Destroy()
for _, name in { "Gift", "Chest" } do
	local old = trial:FindFirstChild(name)
	if old then
		old:Destroy()
	end
end

local island = Instance.new("Model")
island.Name = "37_Sommet"
for name, value in kept do
	island:SetAttribute(name, value)
end
local landing = middle - way * (RADIUS - 0.6)
island:SetAttribute("From", from)
island:SetAttribute("In", landing)
island:SetAttribute("Out", middle - way * (RADIUS - 2))
for _, name in { "IslandMarble", "IslandStone" } do
	local part = piece(name, cf, island)
	part.CanCollide, part.CanQuery, part.CollisionFidelity = true, true, Enum.CollisionFidelity.Hull
end
local block = Instance.new("Part") -- le coffre arrête le joueur
block.Name, block.Size, block.CFrame = "Block", Vector3.new(8, 6, 5), cf * CFrame.new(0, FLOOR + 3, 0)
block.Transparency, block.Anchored, block.CanTouch, block.CastShadow = 1, true, false, false
block.Parent = island
island.Parent = trial.Steps

local chest = Instance.new("Model")
chest.Name = "Chest"
for _, name in { "IslandGold", "IslandRune", "IslandRock", "IslandAmethyst" } do
	piece(name, cf, chest)
end
local foot = cf * CFrame.new(0, FLOOR, 0)
local function group(name: string, at: CFrame, prefix: string, kinds: { string }, parent: Instance): Model
	local model = Instance.new("Model")
	model.Name = name
	for _, kind in kinds do
		piece(prefix .. kind, at, model)
	end
	model.WorldPivot = at
	model.Parent = parent
	return model
end
group("Body", foot, "Chest", { "Ivory", "Gold", "GoldDeep", "Inside" }, chest)
group("Lid", foot * CFrame.new(HINGE), "Lid", { "Ivory", "Gold", "GoldDeep", "FireGem" }, chest)
local wings = Instance.new("Folder")
wings.Name = "Wings"
for _, name in { "WingLeft", "WingRight" } do -- l'import retourne X : le vrai côté se lit sur le maillage
	local side = math.sign(sources["Sommet_" .. name .. "Gold"].Position.X - origin.X)
	local joint = foot * CFrame.new(WING * Vector3.new(side, 1, 1))
	group(if side > 0 then "Right" else "Left", joint, name, { "Ivory", "Gold", "GoldDeep" }, wings)
end
wings.Parent = chest
local lock = Instance.new("Part")
lock.Name, lock.Size, lock.CFrame = "Lock", Vector3.one, foot * CFrame.new(0, 3.6, -3.4)
lock.Transparency, lock.Anchored, lock.CanCollide, lock.CanTouch, lock.CanQuery = 1, true, false, false, false
lock.Parent = chest

local spires, rays = Instance.new("Folder"), Instance.new("Folder")
spires.Name, rays.Name = "Spires", "Rays"
for i, degrees in { 122, -122, 62, -62, 180 } do -- 0 = devant, où l'on arrive ; le dernier derrière le coffre
	local at = cf * CFrame.Angles(0, math.rad(degrees), 0)
	local spire = group(tostring(i), at * CFrame.new(0, 0, -9.2), "Spire", { "Violet", "Light" }, spires)
	spire:ScaleTo(0.3)
	local ray = Instance.new("Part")
	ray.Name = tostring(i)
	ray.Size, ray.CFrame = Vector3.new(0.35, 0.1, 2.3), at * CFrame.new(0, 0.02, -7.1)
	ray.Color, ray.Material, ray.Transparency = Color3.fromHex("c58bff"), NEON, 0.7
	ray.Anchored, ray.CanCollide, ray.CanTouch, ray.CanQuery, ray.CastShadow = true, false, false, false, false
	ray.Parent = rays
end
spires.Parent, rays.Parent = chest, chest
chest.Parent = trial

return string.format("île à %s, vide depuis l'objet 35 : %.1f studs, import x%.3f", tostring(middle), best, 1 / k)
