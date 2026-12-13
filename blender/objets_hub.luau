-- Hub : objets de décor faits par blender/objets.py (thème Hub). À lancer après blender/hub.luau.
-- À coller dans la barre de commande de Studio (View › Command Bar), dans la place du hub.
-- 1. File › Import 3D de blender/objets_Hub.fbx, sans rien changer aux options.
-- 2. Coller tout le script, Entrée. Relançable : il refait tout ce qu'il pose à chaque fois.
-- Les maillages remplacent l'habillage simple de hub.luau (lampadaires, fontaine, arches, grand panneau des classements,
-- roche sous la place). Les anciennes pièces solides restent, invisibles, pour qu'on s'y cogne comme avant ; les
-- maillages ne font que se voir. Aucun nom du contrat (#129) ne change.
local ServerStorage = game:GetService("ServerStorage")
local hub = workspace.Hub
local decor = hub.Decor

-- Couleur, matière et transparence d'après la fin du nom du maillage (couleurs de hub.luau et de objets.py).
local LOOK = {
	Pearl = { "F3F0F8", Enum.Material.Marble },
	Lilac = { "DCD2F5", Enum.Material.SmoothPlastic },
	Violet = { "7B4DFF", Enum.Material.SmoothPlastic },
	Gold = { "F2C14E", Enum.Material.Metal },
	Aura = { "B48CFF", Enum.Material.Neon },
	Rock = { "6E6390", Enum.Material.Slate },
	Leaf = { "5E9E4A", Enum.Material.Grass },
	Cloth = { "7B4DFF", Enum.Material.Fabric },
	Lamp = { "FFF1D6", Enum.Material.Neon },
	Crystal = { "9B6BFF", Enum.Material.Neon },
	Water = { "9B8CFF", Enum.Material.SmoothPlastic, 0.15 },
	Wood = { "6B4A2B", Enum.Material.Wood },
}

-- Maillages importés : rangés une fois pour toutes dans ServerStorage.DecorSources.
local sources = ServerStorage:FindFirstChild("DecorSources") or Instance.new("Folder")
sources.Name = "DecorSources"
sources.Parent = ServerStorage
for _, d in workspace:GetDescendants() do
	if d:IsA("MeshPart") and d.Name:match("^Hub_") and not d:IsDescendantOf(hub) then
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

-- L'import grossit tout d'un même facteur : le coussin du banc fait 4,8 studs de large dans objets.py.
local IMPORT = sources.Hub_BenchViolet.Size.X / 4.8

-- Pose l'objet `obj` (taille de objets.py), le bas au milieu sur `cf`, l'avant suivant -Z de `cf`.
-- `back` : c'est le dos de l'objet (et non son milieu) qui est sur `cf` (façade collée contre un mur).
local function place(obj: string, cf: CFrame, parent: Instance, name: string, back: boolean?): Model
	local old = parent:FindFirstChild(name)
	if old then
		old:Destroy()
	end
	local parts = {}
	local lo, hi = Vector3.one * math.huge, -Vector3.one * math.huge
	for _, s in sources:GetChildren() do
		if s:IsA("MeshPart") and s.Name:match("^Hub_" .. obj .. "%u") then
			table.insert(parts, s)
			lo = lo:Min(s.Position - s.Size / 2)
			hi = hi:Max(s.Position + s.Size / 2)
		end
	end
	assert(#parts > 0, "maillage introuvable : Hub_" .. obj .. " (importer blender/objets_Hub.fbx)")
	local base = Vector3.new((lo.X + hi.X) / 2, lo.Y, if back then hi.Z else (lo.Z + hi.Z) / 2)
	local k = 1 / IMPORT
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
		m.Transparency = look[3] or 0
		m.Anchored = true
		m.CanCollide = false
		m.CanTouch = false
		m.CanQuery = false
		m.CollisionFidelity = Enum.CollisionFidelity.Box
		m.Parent = model
	end
	model.Parent = parent
	return model
end

-- Ancienne pièce remplacée : invisible, mais on s'y cogne toujours.
local function hide(p: BasePart)
	p.Transparency = 1
	p.CastShadow = false
end

local function destroyAll(parent: Instance, name: string)
	for _, c in parent:GetChildren() do
		if c.Name == name then
			c:Destroy()
		end
	end
end

-- Point à plat (y du point), tourné vers `target`.
local function facing(p: Vector3, target: Vector3): CFrame
	return CFrame.lookAt(p, Vector3.new(target.X, p.Y, target.Z))
end

local root = decor:FindFirstChild("Objets")
if root then
	root:Destroy()
end
root = Instance.new("Model")
root.Name = "Objets"
root.Parent = decor

-- Lampadaires : à la place des LampPost (gardés pour la collision) et des LampGlobe.
local lamps = 0
for _, post in decor:GetChildren() do
	if post.Name == "LampPost" then
		lamps += 1
		hide(post)
		local p = post.Position - Vector3.new(0, 5, 0)
		place("Lamp", facing(p, Vector3.zero), root, "Lamp" .. lamps)
	end
end
destroyAll(decor, "LampGlobe")

-- Fontaine : la vasque, l'eau et le jet sont dans le maillage ; l'Orb (et ses étincelles) reste dans les griffes.
local fountain = decor.Basin.Position - Vector3.new(0, 0.8, 0)
hide(decor.Basin)
hide(decor.Spout)
destroyAll(decor, "Water")
place("Fountain", CFrame.new(fountain), root, "Fountain")

-- Île sous la place (à la place des trois cylindres Rock) : le dessus juste sous le sol (bas du sol en y = -1).
destroyAll(decor, "Rock")
local island = place("Island", CFrame.identity, root, "Island")
local box, size = island:GetBoundingBox()
island:PivotTo(island:GetPivot() + Vector3.new(0, -1 - (box.Y + size.Y / 2), 0))

-- Arche PLAY NOW : même ouverture que le Frame (gardé pour la collision), le Veil et la Zone n'ont pas bougé.
local playNow = hub.PlayNow
hide(playNow.Frame)
place("PlayArch", playNow.Zone.CFrame * CFrame.new(0, -6, 0), playNow, "Arch")

-- Arches des arènes (Inferno compris) ; la pierre (Gem) avance devant la clé de voûte, plus profonde que l'ancien cadre.
for _, portal in hub.ArenaPortals:GetChildren() do
	local top = portal.Base.CFrame * CFrame.new(0, 0.3, 0)
	hide(portal.Frame)
	place("ArenaArch", top, portal, "Arch")
	portal.Gem.CFrame = top * CFrame.new(0, 9.75, -1.05) * CFrame.Angles(0, 0, math.pi / 4)
end

-- Grand panneau des classements : un seul cadre pour les deux écrans (Screen, inchangés), l'arche PLAY NOW au milieu.
-- Il suit les écrans : son milieu est entre les deux, au sol (bas des écrans à 5 studs).
local boards = hub.Leaderboards
for _, board in boards:GetChildren() do
	hide(board.Back)
	destroyAll(board, "Trim")
	destroyAll(board, "Cadre")
end
local screen = boards.BestScore.Screen
local mid = (screen.Position + boards.Wins.Screen.Position) / 2 - Vector3.new(0, screen.Size.Y / 2 + 5, 0)
place("BoardFrame", screen.CFrame.Rotation + mid, root, "Classements")

-- Boutique : façade du comptoir, lambrequin au bord de l'auvent, jardinières de part et d'autre, caisses derrière.
local shop = hub.Shop
local stall = shop.Counter.CFrame * CFrame.new(0, -1.7, 1.5)
place("CounterPanel", stall * CFrame.new(0, 0, -3), shop, "CounterPanel", true)
place("Valance", stall * CFrame.new(0, 7.8, -4.2), shop, "Valance")
for i, x in { -8.5, 8.5 } do
	place("Planter", stall * CFrame.new(x, 0, 0.5), root, "Planter" .. i)
end
place("Crates", stall * CFrame.new(9.5, 0, 4.5) * CFrame.Angles(0, math.rad(-15), 0), root, "Crates")

-- Bannières à l'arrivée, de part et d'autre de l'allée, tournées vers le Spawn.
local spawn = hub.Spawn.Position
for i, x in { -8, 8 } do
	local p = Vector3.new(x, 0, spawn.Z - 9)
	place("Banner", facing(p, Vector3.new(x, 0, spawn.Z)), root, "Banner" .. i)
end

-- Braseros sur l'estrade (dessus en y = 0,45), devant les montants de l'arche PLAY NOW.
for i, x in { -10.5, 10.5 } do
	local p = Vector3.new(x, 0.45, -23)
	place("Brazier", facing(p, spawn), root, "Brazier" .. i)
end

-- Bancs tournés vers la fontaine.
for i, dz in { 13.5, -13.5 } do
	place("Bench", facing(fountain + Vector3.new(0, 0, dz), fountain), root, "Bench" .. i)
end

-- Cristaux au pied de la colonne de l'Inferno.
local foot = decor.InfernoColumn.Position * Vector3.new(1, 0, 1)
for i, c in { { -5, 4, 25 }, { 5.5, 2.5, -40 } } do
	local p = foot + Vector3.new(c[1], 0, c[2])
	place("CrystalCluster", facing(p, spawn) * CFrame.Angles(0, math.rad(c[3]), 0), root, "Crystals" .. i)
end

-- Îlots volants hors de la place, de part et d'autre de l'Inferno vu de l'arrivée.
place("Islet", CFrame.new(-78, 10, -92) * CFrame.Angles(0, math.rad(30), 0), root, "Islet1")
place("Islet", CFrame.new(82, 3, -78) * CFrame.Angles(0, math.rad(-40), 0), root, "Islet2")

local shown, hidden = 0, 0
for _, d in hub:GetDescendants() do
	local rig = d:FindFirstAncestorOfClass("Model")
	if d:IsA("BasePart") and not (rig and rig:FindFirstChildOfClass("Humanoid")) then
		if d.Transparency < 1 then
			shown += 1
		else
			hidden += 1
		end
	end
end
print(("Objets du hub posés : %d pièces visibles, %d invisibles (personnages à part)"):format(shown, hidden))
