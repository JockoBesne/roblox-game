-- À coller dans la barre de commande de Studio (View › Command Bar), après File › Import 3D de
-- blender/entrainement_<THEME>.fbx (créateur : le groupe). Matériel de l'arène libre (#224, lot 2b).
-- Monte les paliers dans Workspace.TrainingExport.<THEME> (Models T0 à T59) : le bon modèle, à la bonne taille, avec ses
-- couleurs, soudé à « Grip » (PrimaryPart, le point posé sur le dos ; l'avant du joueur regarde -Z, et le beau côté de la
-- pierre +Z : la caméra est derrière lui). Des bonshommes orange (Workspace.TrainingApercu, à ne pas exporter) donnent
-- l'échelle. Ensuite : clic droit sur le dossier <THEME> ›
-- Save to File › assets/Training/<THEME>.rbxm, puis, pour Forest, python art/pierre/effets_pierres.py : le fichier neuf n'a plus
-- ses effets. Relançable. À lancer dans une copie locale, jamais dans « Partie » : les
-- modèles (108 studs) arrivent au milieu de Workspace ; TrainingExport et TrainingApercu n'ont rien à faire dans la carte.
local ServerStorage = game:GetService("ServerStorage")
local ONLY: { number }? = nil -- { 0, 24, 59 } : ces paliers seulement ; nil : les 60

-- Écrit par entrainement.py, ne pas modifier à la main.
-- PARTS : maillage -> taille puis centre depuis Grip (studs). TIERS : palier -> forme, agrandissement, couleurs (« * » : Neon).
-- <données>
local THEME = "Forest"
-- stylua: ignore start
local PARTS: { [string]: { number } } = {
	Forest_T0Rock = { 1.182, 1.021, 1.070, 0.012, 0.510, -0.002 },
	Forest_T1Moss = { 13.239, 6.830, 12.897, -0.778, 10.273, 0.480 },
	Forest_T1Rock = { 14.403, 13.422, 13.657, -0.258, 6.711, 0.168 },
	Forest_T2Cap = { 25.663, 7.891, 11.049, -0.065, 25.506, -4.102 },
	Forest_T2Fungus = { 22.538, 10.570, 8.307, -0.001, 22.407, -4.130 },
	Forest_T2Moss = { 25.747, 12.781, 24.511, 0.439, 18.491, -0.067 },
	Forest_T2Rock = { 26.175, 24.377, 25.776, 0.536, 12.189, -0.562 },
	Forest_T3Moss = { 40.267, 21.118, 40.227, -1.197, 31.195, 0.838 },
	Forest_T3Rock = { 41.065, 41.204, 40.632, -0.980, 20.602, 0.832 },
	Forest_T3Rune = { 22.069, 22.961, 11.038, 0.008, 23.654, -14.944 },
	Forest_T4Bark = { 42.444, 26.864, 18.609, 0.574, 41.608, -3.724 },
	Forest_T4Gem = { 30.457, 47.584, 30.350, -3.087, 35.340, -12.592 },
	Forest_T4Leaf = { 46.428, 29.442, 22.966, 0.357, 46.155, -3.380 },
	Forest_T4Moss = { 48.751, 28.545, 51.500, 1.679, 38.625, -1.201 },
	Forest_T4Rock = { 53.224, 52.404, 53.766, 2.773, 26.202, -0.445 },
	Forest_T5Bark = { 48.121, 27.464, 39.228, -0.331, 48.745, -0.494 },
	Forest_T5Leaf = { 51.682, 30.193, 41.812, -0.447, 51.857, -0.280 },
	Forest_T5Moss = { 68.195, 39.864, 63.550, -0.357, 45.446, 2.189 },
	Forest_T5Rock = { 70.147, 65.007, 67.326, 0.286, 32.504, 1.865 },
	Forest_T5Water = { 39.352, 68.036, 34.303, 0.192, 43.325, -15.820 },
	Forest_T6Bark = { 79.940, 67.724, 74.335, -1.216, 43.951, -0.668 },
	Forest_T6Leaf = { 80.447, 32.022, 72.929, 1.114, 82.296, 0.691 },
	Forest_T6Moss = { 73.463, 17.845, 74.436, -0.294, 42.007, -1.578 },
	Forest_T6Rock = { 77.181, 51.010, 75.420, -0.617, 25.505, -1.678 },
	Forest_T6Water = { 58.698, 49.020, 63.107, 2.946, 44.526, -5.310 },
	Forest_T7Bark = { 89.410, 38.843, 80.306, 3.282, 67.011, 7.731 },
	Forest_T7Cap = { 33.110, 12.156, 21.500, -15.695, 65.129, -27.950 },
	Forest_T7Fungus = { 30.943, 21.486, 16.576, -16.339, 59.946, -30.268 },
	Forest_T7Gem = { 93.227, 36.386, 24.761, -4.882, 64.368, -19.119 },
	Forest_T7Leaf = { 93.679, 56.156, 84.747, 3.410, 78.420, 7.993 },
	Forest_T7Moss = { 105.935, 84.969, 101.264, -0.215, 57.446, 1.796 },
	Forest_T7Rock = { 107.591, 99.558, 102.648, -0.212, 49.779, 2.104 },
	Forest_T7Water = { 57.087, 72.868, 71.832, -4.033, 41.594, -12.314 },
}
local TIERS: { [number]: { any } } = {
	[0] = { 0, 1.0000, { Rock = "E4DFD0" }, "CRAIE" },
	[1] = { 0, 2.0141, { Rock = "C9A36B" }, "GRÈS" },
	[2] = { 0, 3.0282, { Rock = "B5694A" }, "ARGILE" },
	[3] = { 0, 4.0424, { Rock = "727880" }, "SCHISTE" },
	[4] = { 0, 5.0565, { Rock = "9A9896" }, "GRANIT" },
	[5] = { 0, 6.0706, { Rock = "C08E86" }, "GRANIT ROSE" },
	[6] = { 0, 7.0847, { Rock = "46505E" }, "ARDOISE" },
	[7] = { 0, 8.0989, { Rock = "303238" }, "BASALTE" },
	[8] = { 0, 9.1130, { Rock = "8E3B32" }, "JASPE" },
	[9] = { 0, 10.1271, { Rock = "4F9E78" }, "JADE" },
	[10] = { 1, 1.0000, { Moss = "8DBB4A", Rock = "7C7F74" }, "MOUSSE TENDRE" },
	[11] = { 1, 1.0910, { Moss = "4E8B3A", Rock = "7C7F74" }, "MOUSSE ÉPAISSE" },
	[12] = { 1, 1.1820, { Moss = "C9B84A", Rock = "7C7F74" }, "LICHEN" },
	[13] = { 1, 1.2731, { Moss = "2F7A46", Rock = "7C7F74" }, "FOUGÈRE" },
	[14] = { 1, 1.3641, { Moss = "A565B5", Rock = "7C7F74" }, "BRUYÈRE" },
	[15] = { 1, 1.4551, { Moss = "C8702B", Rock = "7C7F74" }, "AUTOMNE" },
	[16] = { 1, 1.5461, { Moss = "A8322A", Rock = "7C7F74" }, "FEUILLES ROUGES" },
	[17] = { 1, 1.6372, { Moss = "F0A8C8", Rock = "7C7F74" }, "PÉTALES" },
	[18] = { 1, 1.7282, { Moss = "6FC7A8", Rock = "7C7F74" }, "ROSÉE" },
	[19] = { 1, 1.8192, { Moss = "DDEFF5", Rock = "7C7F74" }, "GIVRE" },
	[20] = { 2, 1.0000, { Cap = "8A5A34", Fungus = "DCCB9E", Moss = "4E8B3A", Rock = "7C7F74" }, "BOLETS" },
	[21] = { 2, 1.0477, { Cap = "E09A2E", Fungus = "DCCB9E", Moss = "4E8B3A", Rock = "7C7F74" }, "GIROLLES" },
	[22] = { 2, 1.0953, { Cap = "C4302B", Fungus = "DCCB9E", Moss = "4E8B3A", Rock = "7C7F74" }, "AMANITES" },
	[23] = { 2, 1.1430, { Cap = "6A5FB8", Fungus = "DCCB9E", Moss = "4E8B3A", Rock = "7C7F74" }, "PIEDS BLEUS" },
	[24] = { 2, 1.1906, { Cap = "4E3A2A", Fungus = "DCCB9E", Moss = "7A8B4A", Rock = "7C7F74" }, "MORILLES" },
	[25] = { 2, 1.2383, { Cap = "F0785A", Fungus = "DCCB9E", Moss = "2F7A46", Rock = "7C7F74" }, "CORAIL" },
	[26] = { 2, 1.2859, { Cap = "26262F", Fungus = "DCCB9E", Moss = "4E8B3A", Rock = "9A9896" }, "ENCRE" },
	[27] = { 2, 1.3336, { Cap = "8CFF9A*", Fungus = "DCCB9E", Moss = "4E8B3A", Rock = "46505E" }, "FEU FOLLET" },
	[28] = { 2, 1.3812, { Cap = "9FD8FF*", Fungus = "DCCB9E", Moss = "4E8B3A", Rock = "3C4456" }, "CLAIR DE LUNE" },
	[29] = { 2, 1.4289, { Cap = "FF8A3A*", Fungus = "DCCB9E", Moss = "4E8B3A", Rock = "3A3230" }, "BRAISE" },
	[30] = { 3, 1.0000, { Moss = "4E8B3A", Rock = "7C7F74", Rune = "F2F2E8" }, "RUNES DE CRAIE" },
	[31] = { 3, 1.0323, { Moss = "4E8B3A", Rock = "7C7F74", Rune = "D98A3A" }, "RUNES D'OCRE" },
	[32] = { 3, 1.0645, { Moss = "4E8B3A", Rock = "7C7F74", Rune = "4FB4FF*" }, "RUNES D'EAU" },
	[33] = { 3, 1.0968, { Moss = "4E8B3A", Rock = "7C7F74", Rune = "8CFF5C*" }, "RUNES DE SÈVE" },
	[34] = { 3, 1.1291, { Moss = "4E8B3A", Rock = "7C7F74", Rune = "FFB52E*" }, "RUNES D'AMBRE" },
	[35] = { 3, 1.1614, { Moss = "4E8B3A", Rock = "7C7F74", Rune = "FF4438*" }, "RUNES DE SANG" },
	[36] = { 3, 1.1936, { Moss = "4E8B3A", Rock = "565E70", Rune = "C8D8FF*" }, "RUNES DE BRUME" },
	[37] = { 3, 1.2259, { Moss = "4E8B3A", Rock = "3A4050", Rune = "FFF27A*" }, "RUNES D'ORAGE" },
	[38] = { 3, 1.2582, { Moss = "4E8B3A", Rock = "2E2C3C", Rune = "A878FF*" }, "RUNES DE NUIT" },
	[39] = { 3, 1.2905, { Moss = "4E8B3A", Rock = "3C4641", Rune = "4DFFD2*" }, "RUNES ANCIENNES" },
	[40] = { 4, 1.0000, { Bark = "4B3626", Gem = "F2F6FF*", Leaf = "3E7A3A", Moss = "4E8B3A", Rock = "7C7F74" }, "QUARTZ" },
	[41] = { 4, 1.0244, { Bark = "4B3626", Gem = "FFD94A*", Leaf = "3E7A3A", Moss = "4E8B3A", Rock = "7C7F74" }, "CITRINE" },
	[42] = { 4, 1.0488, { Bark = "4B3626", Gem = "FF9A2E*", Leaf = "8A8A2E", Moss = "4E8B3A", Rock = "7C7F74" }, "AMBRE" },
	[43] = { 4, 1.0732, { Bark = "4B3626", Gem = "E8324A*", Leaf = "A8502A", Moss = "4E8B3A", Rock = "7C7F74" }, "GRENAT" },
	[44] = { 4, 1.0976, { Bark = "4B3626", Gem = "FF8FC8*", Leaf = "E8A0C0", Moss = "4E8B3A", Rock = "7C7F74" }, "QUARTZ ROSE" },
	[45] = { 4, 1.1220, { Bark = "4B3626", Gem = "A45BFF*", Leaf = "3E7A3A", Moss = "4E8B3A", Rock = "4A4458" }, "AMÉTHYSTE" },
	[46] = { 4, 1.1464, { Bark = "4B3626", Gem = "4A7BFF*", Leaf = "3E7A3A", Moss = "4E8B3A", Rock = "3E4658" }, "SAPHIR" },
	[47] = { 4, 1.1708, { Bark = "4B3626", Gem = "35E0D8*", Leaf = "3E7A3A", Moss = "4E8B3A", Rock = "3C4641" }, "TURQUOISE" },
	[48] = { 4, 1.1952, { Bark = "4B3626", Gem = "2FE07A*", Leaf = "3E7A3A", Moss = "4E8B3A", Rock = "33403A" }, "ÉMERAUDE" },
	[49] = { 4, 1.2196, { Bark = "4B3626", Gem = "E8C8FF*", Leaf = "9FD8C8", Moss = "4E8B3A", Rock = "D8D4E0" }, "OPALE" },
	[50] = { 5, 1.0000, { Bark = "4B3626", Leaf = "3E7A3A", Moss = "4E8B3A", Rock = "7C7F74", Water = "9EF5E6*" }, "MONT VERT" },
	[51] = { 5, 1.0196, { Bark = "4B3626", Leaf = "D0702A", Moss = "B08A3A", Rock = "7C7F74", Water = "9EF5E6*" }, "MONT D'AUTOMNE" },
	[52] = { 5, 1.0392, { Bark = "4B3626", Leaf = "F4A6CC", Moss = "8DBB6A", Rock = "7C7F74", Water = "9EF5E6*" }, "MONT CERISIER" },
	[53] = { 5, 1.0588, { Bark = "4B3626", Leaf = "5E8A78", Moss = "EAF4FA", Rock = "7C7F74", Water = "BFE6FF*" }, "MONT DES NEIGES" },
	[54] = { 5, 1.0785, { Bark = "4B3626", Leaf = "4A6A70", Moss = "7A9A98", Rock = "6E7888", Water = "E0ECFF*" }, "MONT DES BRUMES" },
	[55] = { 6, 1.0000, { Bark = "7A6E66", Leaf = "4A6078", Moss = "465A50", Rock = "3A4050", Water = "FFF27A*" }, "ARBRE D'ORAGE" },
	[56] = { 6, 1.0179, { Bark = "4A2E18", Leaf = "F0C040", Moss = "C89A3A", Rock = "7A6242", Water = "FFF4C8*" }, "ARBRE D'OR" },
	[57] = { 6, 1.0357, { Bark = "6A60A0", Leaf = "3F56B0", Moss = "34407A", Rock = "2E2E48", Water = "8CD4FF*" }, "ARBRE DE MINUIT" },
	[58] = { 6, 1.0536, { Bark = "E4DCEC", Leaf = "B05AE0", Moss = "2FA88A", Rock = "443C5E", Water = "FFB0F4*" }, "ARBRE DE L'AURORE" },
	[59] = { 7, 1.0000, { Bark = "FFFFFF", Cap = "FFFFFF", Fungus = "FFFFFF", Gem = "FFFFFF*", Leaf = "FFFFFF", Moss = "FFFFFF", Rock = "FFFFFF", Water = "FFFFFF*" }, "CŒUR DE LA FORÊT" },
}
-- stylua: ignore end
-- </données>

local sources = ServerStorage:FindFirstChild("DecorSources") or Instance.new("Folder")
sources.Name = "DecorSources"
sources.Parent = ServerStorage
for _, d in workspace:GetDescendants() do
	if d:IsA("MeshPart") and PARTS[d.Name] then
		local old = sources:FindFirstChild(d.Name)
		if old then
			old:Destroy()
		end
		local model = d.Parent
		d.Parent = sources
		if model and model ~= workspace and model:IsA("Model") and #model:GetDescendants() == 0 then
			model:Destroy() -- modèle vide laissé par l'import
		end
	end
end
local function source(name: string): MeshPart
	local s = sources:FindFirstChild(name)
	assert(s and s:IsA("MeshPart"), "maillage introuvable : " .. name .. " (importer le FBX)")
	return s
end
-- Les champignons du dernier palier sont devant (-Z) : si l'import les met derrière, il faut tout retourner.
local TURN = if source("Forest_T7Cap").Position.Z < source("Forest_T7Rock").Position.Z
	then CFrame.identity
	else CFrame.Angles(0, math.pi, 0)
local FACE = CFrame.Angles(0, math.pi, 0) -- champignons, runes et cascades vers la caméra

local function fresh(name: string): Folder
	local old = workspace:FindFirstChild(name)
	if old then
		old:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = name
	folder.Parent = workspace
	return folder
end
local export, preview = fresh("TrainingExport"), fresh("TrainingApercu")
local folder = Instance.new("Folder")
folder.Name = THEME
folder.Parent = export

local function off(part: BasePart, anchored: boolean)
	part.Anchored, part.Massless = anchored, true
	part.CanCollide, part.CanTouch, part.CanQuery = false, false, false
end

-- Bonhomme en pompe, sa taille au palier (Controllers/ExerciseGear.size) : le dos à y = 0 de `at`.
local function dummy(at: CFrame, size: number)
	for _, b in
		{
			{ 0, -0.5, 0.1, 2, 1, 2 },
			{ 0, -0.35, -1.5, 1.2, 1.2, 1.2 },
			{ -0.52, -0.55, 2.1, 0.96, 0.95, 2 },
			{ 0.52, -0.55, 2.1, 0.96, 0.95, 2 },
			{ -1.45, -1.2, -0.5, 0.85, 1.9, 0.85 },
			{ 1.45, -1.2, -0.5, 0.85, 1.9, 0.85 },
		}
	do
		local p = Instance.new("Part")
		p.Size = Vector3.new(b[4], b[5], b[6]) * size
		p.CFrame = at * CFrame.new(Vector3.new(b[1], b[2], b[3]) * size)
		p.Color, p.Material = Color3.fromHex("F2811D"), Enum.Material.SmoothPlastic
		off(p, true)
		p.Parent = preview
	end
end

local tiers = ONLY or {}
if not ONLY then
	for tier = 0, 59 do
		table.insert(tiers, tier)
	end
end
local x = 0
for _, tier in tiers do
	local shape, scale, colors = table.unpack(TIERS[tier])
	local prefix = `{THEME}_T{shape}`
	local body = 1 + 0.3 * tier / 59
	local half = 0
	for color in colors do
		local d = PARTS[prefix .. color]
		half = math.max(half, (d[1] / 2 + math.abs(d[4])) * scale)
	end
	x += half + 3
	local model = Instance.new("Model")
	model.Name = "T" .. tier
	local grip = Instance.new("Part")
	grip.Name = "Grip"
	grip.Size = Vector3.one * 0.2
	grip.Transparency = 1
	grip.CastShadow = false
	grip.CFrame = CFrame.new(x, 2.15 * body, 0)
	off(grip, false)
	grip.Parent = model
	model.PrimaryPart = grip
	for color, hex in colors do
		local d, s = PARTS[prefix .. color], source(prefix .. color)
		local size = Vector3.new(d[1], d[2], d[3])
		local ratio = s.Size / size -- l'import grossit tout d'un même facteur : sinon le maillage est tourné ou périmé
		assert((ratio / ratio.X - Vector3.one).Magnitude < 0.03, "proportions : " .. s.Name .. " " .. tostring(ratio))
		local m = s:Clone()
		m:ClearAllChildren() -- SurfaceAppearance de l'import : la Color doit rester la vraie couleur
		m.Name = color
		m.Size = size * scale
		m.CFrame = grip.CFrame * FACE * CFrame.new(Vector3.new(d[4], d[5], d[6]) * scale) * TURN
		m.Color = Color3.fromHex(hex:sub(1, 6))
		m.Material = if hex:sub(7) == "*" then Enum.Material.Neon else Enum.Material.SmoothPlastic
		m.CollisionFidelity = Enum.CollisionFidelity.Box
		off(m, false)
		local weld = Instance.new("WeldConstraint")
		weld.Part0, weld.Part1 = grip, m
		weld.Parent = m
		m.Parent = model
	end
	model.Parent = folder
	dummy(grip.CFrame, body)
	x += half + 3
end

-- Contrôle du contrat : tout au-dessus de Grip, réglages, soudures.
for _, tier in tiers do
	local model = folder["T" .. tier] :: Model
	local grip = model.PrimaryPart :: BasePart
	local low, parts = math.huge, 0
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") then
			assert(not (p.Anchored or p.CanCollide or p.CanTouch or p.CanQuery), "réglage : " .. p:GetFullName())
			if p ~= grip then
				low = math.min(low, p.Position.Y - p.Size.Y / 2 - grip.Position.Y)
				assert(p:FindFirstChildOfClass("WeldConstraint"), "soudure : " .. p:GetFullName())
				parts += 1
			end
		end
	end
	assert(math.abs(low) < 0.05 and grip.Name == "Grip", "dessous de " .. model.Name .. " : " .. low)
	print(model.Name, TIERS[tier][4], parts .. " pièces", model:GetExtentsSize(), "OK")
end
