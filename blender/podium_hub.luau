-- Hub : podium du top 3 de la semaine (#261), une île volante par joueur, à gauche des panneaux de classement.
-- Déjà posé dans la place du hub (modèle publié sur le groupe : 77269424626385) : ne pas le relancer là-bas sans prévenir Paul.
-- Objets faits par blender/objets.py (thème Podium). Pour le reposer, dans une copie du hub :
-- 1. File › Import 3D de blender/objets_Podium.fbx, sans rien changer aux options.
-- 2. Coller tout le script dans la barre de commande, Entrée. Relançable : il refait Workspace.Hub.Podium en entier.
-- Contrat avec Controllers/Podium, qui y met les cartes et les statues : Hub.Podium.Rank1, Rank2, Rank3, avec dans chacun
--   Screen     : la carte, sur la face avant (Front), largeur / hauteur = 0,7 ;
--   StatueSpot : pièce invisible au ras du socle, son CFrame = les pieds de la statue, tournée vers l'avant (-Z).
-- Podium_Frame* et Podium_Crown* ne se voient que si les cadres sculptés du code ne chargent pas.

local ServerStorage = game:GetService("ServerStorage")
local hub = workspace.Hub

local LOOK = {
	Pearl = { "F3F0F8", Enum.Material.Marble },
	Violet = { "7B4DFF", Enum.Material.SmoothPlastic },
	Rock = { "6E6390", Enum.Material.Slate },
	Leaf = { "5E9E4A", Enum.Material.Grass },
	Crystal = { "9B6BFF", Enum.Material.Neon },
	Trim = { "F2C14E", Enum.Material.Metal }, -- remplacée par la couleur du rang
}
-- Origine de chaque dessin depuis le milieu du bas de sa boîte (« origine » affichée par objets.py : x, y, z de Blender).
local ORIGIN = {
	Islet = { -0.023, -0.029, 14.334 },
	Block = { 0, 0.06, 0 },
	Frame = { 0, -0.15, 10.3 },
	Crown = { 0, -0.3, 3.048 },
	One = { -0.002, 0, 0.78 },
	Two = { 0, 0, 0.78 },
	Three = { 0.012, 0, 0.803 },
}
local LOOK_AT = Vector3.new(0, 0, 15) -- vers quoi les îles sont tournées
local CARD_W, CARD_H = 10, 14.286 -- carte à l'échelle 1 : largeur / hauteur = 0,7 (ProfileCard.RATIO)
-- angle sur le tour de la place, rayon, dessus de l'île, échelle de l'île et du socle, statue, échelle de la carte
local RANKS = {
	{
		angle = 126,
		radius = 90,
		top = 11.5,
		scale = 1.28,
		statue = 8.5,
		card = 1.4,
		number = "One",
		color = "FFC83D",
	},
	{
		angle = 113,
		radius = 81,
		top = 9,
		scale = 1,
		statue = 7,
		card = 1.05,
		number = "Two",
		color = "C9D3E0",
	},
	{
		angle = 139,
		radius = 81,
		top = 7,
		scale = 1,
		statue = 7,
		card = 1.05,
		number = "Three",
		color = "B8703A",
	},
}

-- Maillages importés : rangés une fois pour toutes dans ServerStorage.DecorSources.
local sources = ServerStorage:FindFirstChild("DecorSources") or Instance.new("Folder")
sources.Name = "DecorSources"
sources.Parent = ServerStorage
local imported = {}
for _, d in workspace:GetDescendants() do
	-- pas les pièces déjà posées, même si le podium a été sorti du hub
	if d:IsA("MeshPart") and d.Name:match("^Podium_") and not d:FindFirstAncestor("Podium") then
		table.insert(imported, d)
	end
end
if #imported > 0 then -- nouvel import : il remplace tout l'ancien, même les maillages qui n'existent plus
	for _, s in sources:GetChildren() do
		if s.Name:match("^Podium_") then
			s:Destroy()
		end
	end
end
for _, d in imported do
	local model = d.Parent
	d.Parent = sources
	if model ~= workspace and model:IsA("Model") and #model:GetChildren() == 0 then
		model:Destroy()
	end
end
assert(sources:FindFirstChild("Podium_BlockPearl"), "maillages absents : importer blender/objets_Podium.fbx")
local K = 10.2 / sources.Podium_BlockPearl.Size.X -- l'import grossit tout d'un même facteur : la marche du socle fait 10,2

local function quiet(p: BasePart, parent: Instance)
	p.Anchored = true
	p.CanCollide, p.CanTouch, p.CanQuery = false, false, false
	p.Parent = parent
end

-- Pose l'objet `obj`, l'origine de son dessin sur `cf`, l'avant suivant -Z de `cf`.
local function place(obj: string, cf: CFrame, scale: number, parent: Instance, trim: Color3)
	local lo, hi, parts = Vector3.one * math.huge, -Vector3.one * math.huge, {}
	for _, s in sources:GetChildren() do
		if s.Name:match("^Podium_" .. obj .. "%u%l+$") then
			table.insert(parts, s)
			lo, hi = lo:Min(s.Position - s.Size / 2), hi:Max(s.Position + s.Size / 2)
		end
	end
	assert(#parts > 0, "maillage introuvable : Podium_" .. obj)
	local base = Vector3.new((lo.X + hi.X) / 2, lo.Y, (lo.Z + hi.Z) / 2)
	local o = ORIGIN[obj]
	local origin = Vector3.new(-o[1], o[3], o[2]) -- Blender (x, y, z) → Studio (-x, z, y)
	for _, s in parts do
		local m = s:Clone()
		m:ClearAllChildren()
		m.Size = s.Size * K * scale
		m.CFrame = cf * CFrame.new(((s.Position - base) * K - origin) * scale)
		local color = s.Name:match("(%u%l+)$")
		m.Color = if color == "Trim" then trim else Color3.fromHex(LOOK[color][1])
		m.Material = LOOK[color][2]
		m.CollisionFidelity = Enum.CollisionFidelity.Box
		quiet(m, parent)
	end
end

local function part(name: string, size: Vector3, cf: CFrame, parent: Instance): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size, p.CFrame = size, cf
	p.Color, p.Material = Color3.fromHex("1B1438"), Enum.Material.SmoothPlastic
	quiet(p, parent)
	return p
end

local podium = Instance.new("Model")
podium.Name = "Podium"
for i, r in RANKS do
	local a = math.rad(r.angle)
	local at = Vector3.new(math.cos(a) * r.radius, r.top, math.sin(a) * r.radius)
	local base = CFrame.lookAt(at, Vector3.new(LOOK_AT.X, r.top, LOOK_AT.Z))
	local color = Color3.fromHex(r.color)
	local m = Instance.new("Model")
	m.Name = "Rank" .. i
	place("Islet", base, r.scale, m, color)
	place("Block", base, r.scale, m, color)
	place(r.number, base * CFrame.new(0, 1.9 * r.scale, -5.3 * r.scale), r.scale, m, color)
	local step = 3.4 * r.scale
	local feet = base * CFrame.new(0, step, 0)
	local spot = part("StatueSpot", Vector3.new(1, 0.05, 1), feet, m)
	spot.Transparency, spot.CastShadow = 1, false
	local middle = base * CFrame.new(0, step + r.statue + 0.6 + 10.3 * r.card, 0) -- 10,3 : du milieu au bas du pendant
	place("Frame", middle, r.card, m, color)
	if i == 1 then
		place("Crown", middle, r.card, m, color)
	end
	part("Screen", Vector3.new(CARD_W, CARD_H, 0.2) * r.card, middle, m)
	m.Parent = podium
end
-- L'ancien podium n'est retiré qu'une fois le nouveau construit en entier.
local old = hub:FindFirstChild("Podium")
if old then
	old:Destroy()
end
podium.Parent = hub
print("Podium posé : " .. #podium:GetDescendants() .. " objets")
