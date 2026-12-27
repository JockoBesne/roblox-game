-- Hub : la grande boutique en arc de cercle (Workspace.Hub.Shop), avec une vraie scène par mannequin.
-- Remplace la boutique de hub.luau et objets_hub.luau : à lancer après eux, ou directement dans la place du hub.
-- 1. File › Import 3D de blender/objets_Boutique.fbx, sans rien changer aux options.
-- 2. Coller tout le script dans la barre de commande, Entrée. Relançable : il refait tout ce qu'il pose.
-- Ne change aucun nom du contrat : Shop.Seller (qui ne bouge pas) et Hub.Mannequins.<Nom> (seulement déplacés).
-- L'ancienne boutique et son pavage sont rangés dans ServerStorage.AncienneBoutique.
-- Mesures de shop_house (blender/objets.py) : angle depuis l'axe de la porte et distance au centre de l'île.
local ServerStorage = game:GetService("ServerStorage")
local hub = workspace.Hub
local shop = hub.Shop
local decor = hub.Decor

local AXIS = 24 -- angle de la porte sur la place (degrés, de +X vers +Z), comme dans hub.luau
local DOOR = 51.18 -- distance du centre à la façade de la porte : le y = 0 du dessin
local WIDTH = 85.4375 -- largeur du dessin, pour retrouver l'agrandissement de l'import
local ORIGIN = Vector3.new(0, 0.084, 0.203) -- origine du dessin depuis le milieu du bas de sa boîte
local FACADE, BACK = 52, 70 -- des ailes jusqu'au muret
local WALL, RIDGE_R, RIDGE = 16.8, 58.6, 23.8 -- haut de la corniche ; faîte du toit : distance et hauteur

local LOOK = {
	Pearl = { "F3F0F8", Enum.Material.Marble },
	Lilac = { "DCD2F5", Enum.Material.SmoothPlastic },
	Violet = { "7B4DFF", Enum.Material.SmoothPlastic },
	Gold = { "F2C14E", Enum.Material.Metal },
	Leaf = { "5E9E4A", Enum.Material.Grass },
	Velvet = { "4A2A9C", Enum.Material.Fabric }, -- rideaux du fond, plus sombres que le toit : les auras ressortent
	Lamp = { "FFF1D6", Enum.Material.Neon },
	Crystal = { "9B6BFF", Enum.Material.Neon },
	Wood = { "6B4A2B", Enum.Material.Wood },
	Pane = { "E6F0FF", Enum.Material.SmoothPlastic, 0.8 },
}
-- Mannequin → angle de sa place (à droite vu de face : +). Tous à 58 du centre, tournés vers la place.
local STAND = 58
local PLACES = {
	Trails = -27.1, -- au milieu du podium de dash : 14,8 studs de long, 7,4 de chaque côté
	Counters = -14.95,
	MannequinGolden = 14.95,
	MannequinFire = 23.05,
	MannequinElectric = 31.15,
}

-- Point à l'angle `f` de l'axe de la porte et à la distance `r` du centre, tourné vers le centre.
local function at(f: number, r: number, y: number): CFrame
	local a = math.rad(AXIS + f)
	local out = Vector3.new(math.cos(a), 0, math.sin(a))
	return CFrame.lookAlong(out * r + Vector3.yAxis * y, -out) -- pas lookAt : au centre même (r = 0), il n'a pas de direction
end

-- Maillages importés : rangés une fois pour toutes dans ServerStorage.DecorSources.
local sources = ServerStorage:FindFirstChild("DecorSources") or Instance.new("Folder")
sources.Name = "DecorSources"
sources.Parent = ServerStorage
for _, d in workspace:GetDescendants() do
	if
		d:IsA("MeshPart")
		and d.Name:match("^Boutique_")
		and not d:IsDescendantOf(hub)
		and not d:FindFirstAncestor("House")
	then
		local old = sources:FindFirstChild(d.Name)
		if old then
			old:Destroy()
		end
		local model = d.Parent
		d.Parent = sources
		if model ~= workspace and model:IsA("Model") and #model:GetChildren() == 0 then
			model:Destroy()
		end
	end
end
local meshes = {}
local lo, hi = Vector3.one * math.huge, -Vector3.one * math.huge
for _, s in sources:GetChildren() do
	if s:IsA("MeshPart") and s.Name:match("^Boutique_") then
		assert(LOOK[s.Name:match("(%u%l+)$")], `maillage en trop dans DecorSources : {s.Name}`)
		table.insert(meshes, s)
		lo, hi = lo:Min(s.Position - s.Size / 2), hi:Max(s.Position + s.Size / 2)
	end
end
-- Vérifié avant de toucher à quoi que ce soit : une couleur manquante laisserait un trou dans la façade.
for color in LOOK do
	assert(
		sources:FindFirstChild("Boutique_ShopHouse" .. color),
		`maillage absent : Boutique_ShopHouse{color} (importer blender/objets_Boutique.fbx)`
	)
end

local paving = decor:FindFirstChild("Pavage")
for _, name in { "Sport", "Forest", "Neon", "Gladiator" } do
	assert(hub.ArenaPortals:FindFirstChild(name), "portail absent : " .. name)
	for _, suffix in { "", "Bord" } do
		assert(
			not paving or paving:FindFirstChild("Portail" .. name .. suffix),
			`pavage absent : Portail{name}{suffix}`
		)
	end
end

-- L'ancienne boutique : tout sauf le vendeur, rangé. Seules les pièces posées par ce script (EnArc) sont effacées.
local archive = ServerStorage:FindFirstChild("AncienneBoutique")
local function retire(d: Instance?)
	if d and d:GetAttribute("EnArc") then
		d:Destroy()
	elseif d then
		d.Parent = archive
	end
end
if not archive then
	archive = Instance.new("Folder")
	archive.Name = "AncienneBoutique"
	archive.Parent = ServerStorage
end
for _, c in shop:GetChildren() do
	if c.Name ~= "Seller" then
		retire(c)
	end
end
if paving then -- le nouveau parvis fait partie de la maison
	retire(paving:FindFirstChild("Boutique"))
	retire(paving:FindFirstChild("BoutiqueBord"))
end

-- La maison.
local k = WIDTH / (hi.X - lo.X)
local base = Vector3.new((lo.X + hi.X) / 2, lo.Y, (lo.Z + hi.Z) / 2)
local house = Instance.new("Model")
house.Name = "House"
house:SetAttribute("EnArc", true)
for _, s in meshes do
	local m = s:Clone()
	m:ClearAllChildren()
	m.Size = s.Size * k
	m.CFrame = at(0, DOOR, 0) * CFrame.new((s.Position - base) * k - ORIGIN)
	local look = LOOK[s.Name:match("(%u%l+)$")]
	m.Color = Color3.fromHex(look[1])
	m.Material = look[2]
	m.Transparency = look[3] or 0
	m.Anchored = true
	m.CanCollide, m.CanTouch, m.CanQuery = false, false, false
	m.CollisionFidelity = Enum.CollisionFidelity.Box
	m.Parent = house
end
house.Parent = shop

-- Collision : blocs invisibles. Ceux des ailes et du toit vont jusqu'au muret et se chevauchent : aucun trou où un
-- joueur tombé du toit resterait coincé. x0, x1 : bords du bloc de part et d'autre de l'angle f.
local function solid(name: string, shape: Enum.PartType, size: Vector3, cf: CFrame)
	local p = Instance.new("Part")
	p.Name, p.Shape, p.Size, p.CFrame = name, shape, size, cf
	p.CastShadow = false
	p.Anchored = true
	p.CanTouch = false
	p:SetAttribute("EnArc", true)
	-- Invisible par un maillage vide, pas par Transparency : la caméra de Roblox traverse les pièces transparentes.
	local empty = Instance.new("SpecialMesh")
	empty.MeshType = Enum.MeshType.FileMesh
	empty.Parent = p
	p.Parent = shop
end
local function block(name: string, f: number, x0: number, x1: number, r0: number, r1: number, y0: number, y1: number)
	local size = Vector3.new(x1 - x0, y1 - y0, r1 - r0)
	solid(name, Enum.PartType.Block, size, at(f, 0, 0) * CFrame.new(-(x0 + x1) / 2, (y0 + y1) / 2, (r0 + r1) / 2))
end
local function roof(f: number, x0: number, x1: number)
	local r0 = FACADE - 0.8
	local size = Vector3.new(x1 - x0, RIDGE - WALL, RIDGE_R - r0) -- pente de devant : un coin, haut vers le muret
	local cf = CFrame.new(-(x0 + x1) / 2, (WALL + RIDGE) / 2, (r0 + RIDGE_R) / 2)
	solid("Roof", Enum.PartType.Wedge, size, at(f, 0, 0) * cf)
	block("RoofBack", f, x0, x1, RIDGE_R, BACK, WALL, RIDGE)
end
block("Body", 0, -8.5, 8.5, DOOR, BACK, 0, WALL)
block("Counter", 0, -6, 6, DOOR - 0.6, DOOR, 0, 3.4)
roof(0, -8.5, 8.5)
for _, s in { -1, 1 } do
	block("Porch", 0, s * 7.5 - 1, s * 7.5 + 1, DOOR - 1, DOOR, 0, WALL)
	for _, b in { { 14, -9, 6.1 }, { 23.5, -6.1, 6.1 }, { 37.5, -12, 0 } } do
		local x0, x1 = math.min(s * b[2], s * b[3]), math.max(s * b[2], s * b[3])
		block("Wing", s * b[1], x0, x1, FACADE, BACK, 0, WALL)
		roof(s * b[1], x0, x1)
	end
end

-- Mannequins : chacun sur sa scène, à la même hauteur qu'avant.
for name, f in PLACES do
	local model = hub.Mannequins:FindFirstChild(name)
	local root = model and model:FindFirstChild("HumanoidRootPart")
	if root then
		model:PivotTo(at(f, STAND, root.Position.Y) * root.CFrame:ToObjectSpace(model:GetPivot()))
	else
		warn("Mannequin absent : Hub.Mannequins." .. name)
	end
end

-- Tourne un objet du hub autour du centre de l'île, de `angle` degrés (de +X vers +Z).
local function turn(d: PVInstance, angle: number)
	d:PivotTo(CFrame.Angles(0, -math.rad(angle), 0) * d:GetPivot())
end

-- Portails resserrés de chaque côté de PLAY NOW (28° entre deux au lieu de 32°), avec leur pavage : la boutique respire.
for name, angle in { Sport = -146, Forest = -118, Neon = -62, Gladiator = -34 } do
	local portal = hub.ArenaPortals[name]
	local p = portal.Base.Position
	local delta = angle - math.deg(math.atan2(p.Z, p.X))
	turn(portal, delta)
	for _, suffix in { "", "Bord" } do
		if paving then
			turn(paving["Portail" .. name .. suffix], delta)
		end
	end
end

-- Objets du bord de l'île (60 à 67 du centre) à l'angle `from`, amenés à l'angle `to`. Plus rien à `from` : sans effet.
local function shift(from: number, to: number)
	for _, d in decor:GetDescendants() do
		if (d.Name == "LampPost" and d:IsA("BasePart")) or (d:IsA("Model") and d.Name:match("^%a+%d$")) then
			local p = if d:IsA("Model") then d:GetBoundingBox().Position else d.Position
			local r = math.sqrt(p.X ^ 2 + p.Z ^ 2)
			if r > 60 and r < 67 and math.abs(math.deg(math.atan2(p.Z, p.X)) - from) < 1.5 then
				turn(d, to - from)
			end
		end
	end
end
shift(-138, -132) -- lampadaires : au milieu de l'espace entre deux portails…
shift(-42, -48)
shift(-8, -19.7) -- … et entre le portail Gladiateur et la boutique, qui a pris sa place
shift(50.2, 74) -- cristaux : juste après le bout de la boutique

print(`Boutique posée : {#meshes} maillages, agrandissement de l'import corrigé (x{math.round(k * 1000) / 1000})`)
