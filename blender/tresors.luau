-- À lancer dans Studio après File › Import 3D de blender/tresors.fbx (créateur : le groupe), dans une copie locale.
-- Trophée Treasure Hunter (#209) : monte les 5 objets dans Workspace.TreasureHunter, côte à côte, à leur vraie taille.
-- Pivot de chaque Model : son point d'attache (en bas pour un objet posé, en haut pour un objet pendu) ; avant vers -Z. Relançable.
local OBJETS: { { any } } = { -- nom, hauteur en studs, pendu ?
	{ "Glaive", 3, true },
	{ "Enceinte", 2.1, false },
	{ "Lanterne", 3, true },
	{ "Chauvesouris", 2.4, true },
	{ "Coupe", 3, false },
}
-- Mêmes hex que COULEURS de tresors.py
local LOOK: { [string]: { any } } = {
	Steel = { "AEB7C1", Enum.Material.Metal },
	Edge = { "E4E9EE", Enum.Material.Metal },
	Bronze = { "B07A35", Enum.Material.Metal },
	Hilt = { "4A2C1A", Enum.Material.SmoothPlastic },
	Red = { "A3202B", Enum.Material.Fabric },
	Cabinet = { "1B1D26", Enum.Material.SmoothPlastic },
	Cone = { "2E3240", Enum.Material.SmoothPlastic },
	Chrome = { "8791A3", Enum.Material.Metal },
	Glow = { "00E5FF", Enum.Material.Neon },
	Moss = { "4F6E2C", Enum.Material.Grass },
	Root = { "5A4330", Enum.Material.Wood },
	Bark = { "4B3626", Enum.Material.Wood },
	Lamp = { "FFC24A", Enum.Material.Neon },
	Leaf = { "4F7D3A", Enum.Material.SmoothPlastic },
	Fur = { "2B1C22", Enum.Material.SmoothPlastic },
	Wing = { "6B2433", Enum.Material.SmoothPlastic },
	Claw = { "D9C7A2", Enum.Material.SmoothPlastic },
	Eye = { "FF6A1A", Enum.Material.Neon },
	Gold = { "A97B2B", Enum.Material.Metal },
	Soot = { "211C1B", Enum.Material.Slate },
	Lava = { "FF5A14", Enum.Material.Neon },
}

local old = workspace:FindFirstChild("TreasureHunter")
local folder = Instance.new("Folder")
for i, o in OBJETS do
	local name: string, height: number, hung: boolean = o[1], o[2], o[3]
	local parts: { MeshPart }, lo, hi = {}, Vector3.one * math.huge, -Vector3.one * math.huge
	for _, d in workspace:GetDescendants() do
		if
			d:IsA("MeshPart")
			and d.Name:match("^Tresors_" .. name .. "%u%l+$")
			and not (old and d:IsDescendantOf(old))
		then
			table.insert(parts, d)
			local half = d.ExtentsSize / 2
			lo, hi = lo:Min(d.ExtentsCFrame.Position - half), hi:Max(d.ExtentsCFrame.Position + half)
		end
	end
	assert(#parts > 0, "maillages introuvables : Tresors_" .. name .. " (importer blender/tresors.fbx)")
	local k = height / (hi.Y - lo.Y) -- l'import grossit tout d'un même facteur
	local base = Vector3.new((lo.X + hi.X) / 2, lo.Y, (lo.Z + hi.Z) / 2)
	local at = CFrame.new(i * 5 - 15, 5, 0)
	local model = Instance.new("Model")
	model.Name = name
	for _, s in parts do
		local look = LOOK[s.Name:match("(%u%l+)$") :: string]
		assert(look, "couleur absente de LOOK : " .. s.Name)
		local m = s:Clone()
		m:ClearAllChildren() -- SurfaceAppearance de l'import
		m.Size = s.Size * k
		m.CFrame = at * CFrame.new((s.Position - base) * k) * s.CFrame.Rotation
		m.Color, m.Material = Color3.fromHex(look[1]), look[2]
		m.Anchored, m.CanCollide, m.CanTouch, m.CanQuery = true, false, false, false
		m.CollisionFidelity = Enum.CollisionFidelity.Box
		m.Parent = model
	end
	model.WorldPivot = at * CFrame.new(0, if hung then height else 0, 0)
	model.Parent = folder
	print(name, #parts, "pièces, facteur d'import", 1 / k)
end
if old then
	old:Destroy()
end
folder.Name = "TreasureHunter"
folder.Parent = workspace
return true
