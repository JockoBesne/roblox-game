-- Arène sportive : objets de décor faits par blender/objets.py (coupe, dirigeable, caméras TV).
-- À coller dans la barre de commande de Studio (View › Command Bar), place avec Workspace.Arena = arène Sport.
-- 1. File › Import 3D de blender/objets_Sport.fbx, sans rien changer aux options.
-- 2. Coller tout le script, Entrée. Relançable : il refait Arena.Decor.Objets à chaque fois.
-- Rien sur le terrain : la coupe et les caméras sont sur la coursive derrière la tribune, le dirigeable
-- au-dessus du toit. Ne touche à aucun objet du contrat.
local ServerStorage = game:GetService("ServerStorage")
local arena = workspace.Arena
local floor = arena.Floor
local center = floor.Position
local thick = math.min(floor.Size.X, floor.Size.Y, floor.Size.Z)
local top = center.Y + thick / 2 -- dessus du sol jouable

-- Couleur et matière, d'après la fin du nom du maillage (mêmes couleurs que COLORS dans objets.py).
local LOOK = {
	Gold = { "E8B62E", Enum.Material.Metal },
	Dark = { "24262E", Enum.Material.SmoothPlastic },
	Grey = { "8A8F99", Enum.Material.SmoothPlastic },
	Red = { "C8202E", Enum.Material.SmoothPlastic },
	White = { "F2F2F2", Enum.Material.SmoothPlastic },
	Lens = { "3FA7D6", Enum.Material.Glass },
}

-- Maillages importés : rangés une fois pour toutes dans ServerStorage.DecorSources.
local sources = ServerStorage:FindFirstChild("DecorSources") or Instance.new("Folder")
sources.Name = "DecorSources"
sources.Parent = ServerStorage
for _, d in workspace:GetDescendants() do
	-- Les canons (Sport_Cannon*) restent pour blender/canons.luau.
	if
		d:IsA("MeshPart")
		and d.Name:match("^Sport_")
		and not d.Name:match("^Sport_Cannon")
		and not d:IsDescendantOf(arena)
	then
		local old = sources:FindFirstChild(d.Name)
		if old then
			old:Destroy()
		end
		local model = d.Parent
		d.Parent = sources
		if model ~= workspace and model:IsA("Model") and #model:GetDescendants() == 0 then
			model:Destroy()
		end
	end
end

-- L'import grossit tout d'un même facteur : le socle de la coupe fait 3 studs de large dans objets.py.
local IMPORT = sources.Sport_TrophyDark.Size.X / 3

local root = arena.Decor:FindFirstChild("Objets")
if root then
	root:Destroy()
end
root = Instance.new("Model")
root.Name = "Objets"
root.Parent = arena.Decor

-- Pose l'objet `obj` (Trophy, Blimp, TVCamera) à l'échelle `scale` (1 = taille de objets.py), le bas au
-- milieu sur `cf`. L'avant de l'objet (objectif de la caméra, plaque de la coupe) suit -Z de `cf`.
local function place(obj: string, scale: number, cf: CFrame, name: string)
	local parts = {}
	local lo, hi = Vector3.one * math.huge, -Vector3.one * math.huge
	for _, s in sources:GetChildren() do
		if s.Name:match("^Sport_" .. obj .. "%u") then
			table.insert(parts, s)
			lo = lo:Min(s.Position - s.Size / 2)
			hi = hi:Max(s.Position + s.Size / 2)
		end
	end
	local base = Vector3.new((lo.X + hi.X) / 2, lo.Y, (lo.Z + hi.Z) / 2)
	local k = scale / IMPORT
	local model = Instance.new("Model")
	model.Name = name
	for _, s in parts do
		local m = s:Clone()
		m:ClearAllChildren()
		m.Size = s.Size * k
		m.CFrame = cf * CFrame.new((s.Position - base) * k)
		local look = LOOK[s.Name:match("(%u%l+)$")]
		m.Color = Color3.fromHex(look[1])
		m.Material = look[2]
		m.Anchored = true
		m.CanCollide = false
		m.CanTouch = false
		m.CanQuery = false
		m.CollisionFidelity = Enum.CollisionFidelity.Box
		m.Parent = model
	end
	model.Parent = root
end

-- Point du stade à `r` studs du centre, angle `deg` (0° = +X, 90° = +Z), `y` studs au-dessus du terrain,
-- l'avant tourné vers le centre du terrain.
local function spot(r: number, deg: number, y: number): CFrame
	local a = math.rad(deg)
	local p = Vector3.new(center.X + r * math.cos(a), top + y, center.Z + r * math.sin(a))
	return CFrame.lookAt(p, Vector3.new(center.X, p.Y, center.Z))
end

-- Coupe : en face de l'endroit où apparaissent les spectateurs (TribuneSpawn, côté +X), sous le tableau
-- d'affichage, sur le haut de la tribune, plaque vers le terrain : vue des joueurs et de la tribune.
place("Trophy", 2, spot(73, 180, 19), "Coupe")

-- Éclairage de la coupe (la carte est de nuit) : un projecteur invisible devant elle, côté terrain et en
-- hauteur, plus une lueur dorée dans la coupe. Sans ombres, pour le téléphone.
do
	local coupe = root.Coupe
	local target = coupe:GetBoundingBox().Position
	local from = target + (center - Vector3.new(target.X, center.Y, target.Z)).Unit * 10 + Vector3.new(0, 10, 0)
	local p = Instance.new("Part")
	p.Name = "Projecteur"
	p.Size = Vector3.one * 0.5
	p.Transparency = 1
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = false
	p.CFrame = CFrame.lookAt(from, target)
	local spot = Instance.new("SpotLight")
	spot.Face = Enum.NormalId.Front
	spot.Color = Color3.fromHex("FFF1D6")
	spot.Brightness = 4
	spot.Range = 24
	spot.Angle = 50
	spot.Shadows = false
	spot.Parent = p
	p.Parent = coupe

	local glow = Instance.new("PointLight")
	glow.Name = "Lueur"
	glow.Color = Color3.fromHex("FFC94A")
	glow.Brightness = 1.5
	glow.Range = 14
	glow.Shadows = false
	glow.Parent = coupe.Sport_TrophyGold
end

-- Caméras TV sur la coursive (r 72.5 à 76.5, y 19.9), objectif vers le terrain. Autour de chaque angle
-- voulu, on prend la place la plus éloignée des sièges du dernier rang.
local seats = {}
for _, d in arena.Tribune.Seats.Row5:GetDescendants() do
	if d:IsA("BasePart") then
		table.insert(seats, Vector3.new(d.Position.X, 0, d.Position.Z))
	end
end
for i, want in { 225, 100, 320 } do
	local best, bestGap = want, -1
	for deg = want - 8, want + 8 do
		local p = spot(74.3, deg, 0).Position
		local flat = Vector3.new(p.X, 0, p.Z)
		local gap = math.huge
		for _, s in seats do
			gap = math.min(gap, (s - flat).Magnitude)
		end
		if gap > bestGap then
			best, bestGap = deg, gap
		end
	end
	place("TVCamera", 1.1, spot(74.3, best, 19.9), "CameraTV" .. i)
end

-- Dirigeable : au-dessus du toit (haut du toit à y 79), de profil face au terrain. Immobile.
place("Blimp", 3, spot(100, 150, 110), "Dirigeable")

print("Objets du stade posés :", #root:GetDescendants(), "pièces")
