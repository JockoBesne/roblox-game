-- ANCIEN César, remplacé le 28/12/2026 par blender/cesar_scuba.luau : le code ne le fait plus danser.
-- César fait dans Blender (blender/cesar.py), qui danse le « scuba » dans la loge de l'empereur de l'arène Gladiateur,
-- devant son trône, face à l'arène. À coller dans la barre de commande de Studio (View › Command Bar), dans la copie
-- de l'arène, après File › Import 3D de blender/cesar.fbx sans rien changer aux options. Relançable. S'il manque une
-- pièce, il s'arrête avec un message avant de toucher à l'ancien César.
-- Crée Arena.Decor.Cesar : une pièce par morceau et par couleur (Gladiator_Cesar<Morceau><Couleur>). Chaque pièce a
-- l'attribut Dance (Legs, Body, Head ou Wave) ; les pivots de la danse sont des Attachments : Hips (dans BodyToga),
-- Neck (HeadSkin), Elbow (WaveSkin). Le contrôleur client ScubaDance s'en sert. Décor seulement : aucune collision.
-- Si decor.luau refait le décor de l'arène, relancer ce script ensuite.

-- Couleur et matière par couleur de Blender (COLORS dans cesar.py).
local LOOK = {
	Skin = { "F2B98F", Enum.Material.SmoothPlastic },
	Toga = { "F5F2EA", Enum.Material.Fabric },
	Red = { "B3122A", Enum.Material.Fabric },
	Gold = { "E8B62E", Enum.Material.Metal },
	Laurel = { "3E9B35", Enum.Material.SmoothPlastic },
	Brown = { "5A3A22", Enum.Material.SmoothPlastic },
	Hair = { "8A7D70", Enum.Material.SmoothPlastic },
	Dark = { "241A16", Enum.Material.SmoothPlastic },
	Line = { "B5714A", Enum.Material.SmoothPlastic },
}
-- Pivot de chaque morceau qui bouge : nom de l'Attachment et pièce qui le porte.
local PIVOTS = { Hips = "BodyToga", Neck = "HeadSkin", Elbow = "WaveSkin" }

-- Loge (voir decor.luau) : estrade à 30 studs au-dessus du sol, à 80,5 studs du centre côté +Z ; la rambarde est
-- 5,6 studs devant, le trône 3 studs derrière. César se tient entre les deux.
local LOGE_HEIGHT, LOGE_DISTANCE = 30, 80.5 - 2.6

-- Centre et taille de la boîte de chaque maillage dans Blender (X, Y, Z de Blender : visage vers -Y, haut = +Z),
-- puis les pivots de la danse : écrit par cesar.py, ne pas modifier à la main.
local MEASURES = {
	-- DEBUT MESURES
	{ "BodyGold", 0.657, -0.558, 3.835, 0.475, 0.469, 0.531 },
	{ "BodyRed", 0.0, 0.057, 2.689, 2.383, 1.897, 3.267 },
	{ "BodySkin", 0.125, -0.332, 4.162, 2.79, 1.577, 1.266 },
	{ "BodyToga", 0.0, -0.011, 2.668, 2.6, 1.692, 3.123 },
	{ "HeadDark", 0.158, -0.694, 5.215, 0.941, 0.272, 0.788 },
	{ "HeadHair", -0.052, 0.363, 5.329, 2.111, 2.24, 2.027 },
	{ "HeadLaurel", -0.091, 0.444, 5.686, 2.402, 2.437, 0.898 },
	{ "HeadLine", 0.127, -0.582, 5.364, 1.321, 0.528, 1.307 },
	{ "HeadSkin", -0.068, -0.138, 5.195, 2.404, 2.64, 1.989 },
	{ "LegsBrown", 0.02, -0.235, 0.468, 1.8, 1.13, 0.935 },
	{ "LegsSkin", 0.02, -0.01, 1.035, 1.64, 0.62, 1.83 },
	{ "WaveSkin", 1.39, -1.658, 3.858, 0.621, 1.989, 0.657 },
	-- FIN PIECES
	Hips = { 0.0, 0.0, 1.5 },
	Neck = { 0.0, 0.147, 4.296 },
	Elbow = { 1.3, -0.883, 3.749 },
	-- FIN MESURES
}

local ServerStorage = game:GetService("ServerStorage")
local arena = workspace.Arena
assert(arena:GetAttribute("Theme") == "Gladiator", "Sortir d'abord l'arène Gladiateur")
local floor = arena.Floor
local center = floor.Position
local top = center.Y + math.min(floor.Size.X, floor.Size.Y, floor.Size.Z) / 2

-- Maillages importés : rangés une fois pour toutes dans ServerStorage.CesarSources.
local sources = ServerStorage:FindFirstChild("CesarSources") or Instance.new("Folder")
sources.Name = "CesarSources"
sources.Parent = ServerStorage
for _, d in workspace:GetDescendants() do
	if d:IsA("MeshPart") and d.Name:match("^Gladiator_Cesar%a+$") and not d:IsDescendantOf(arena) then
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

-- Repère de César : origine au sol entre ses pieds, -Z vers le centre de l'arène.
local feet = Vector3.new(center.X, top + LOGE_HEIGHT, center.Z + LOGE_DISTANCE)
local frame = CFrame.lookAt(feet, Vector3.new(center.X, feet.Y, center.Z))
-- Blender (x, y, z) → repère de César : sa gauche (+X Blender) est à -X, le haut à +Y, son dos (+Y Blender) à +Z.
local function place(x: number, y: number, z: number): CFrame
	return frame * CFrame.new(-x, z, y)
end

for _, m in ipairs(MEASURES) do -- les pièces seulement, pas les pivots
	local srcName = "Gladiator_Cesar" .. m[1]
	assert(sources:FindFirstChild(srcName), `Manque {srcName} : importer blender/cesar.fbx d'abord`)
end

local decor = arena.Decor
local old = decor:FindFirstChild("Cesar")
if old then
	old:Destroy()
end
local cesar = Instance.new("Model")
cesar.Name = "Cesar"
local parts = {}
for _, m in ipairs(MEASURES) do
	local piece = m[1] :: string
	local src = sources:FindFirstChild("Gladiator_Cesar" .. piece) :: MeshPart
	local group, color = piece:match("^(%u%l+)(%u%a+)$")
	local p = src:Clone()
	p:ClearAllChildren()
	local ms = p.MeshSize
	p.Size = ms * (math.max(m[5], m[6], m[7]) / math.max(ms.X, ms.Y, ms.Z)) -- 1 unité de Blender = 1 stud
	p.CFrame = place(m[2], m[3], m[4])
	p.Color, p.Material = Color3.fromHex(LOOK[color][1]), LOOK[color][2]
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = piece == "BodyToga" -- il bouge sans arrêt : une seule ombre, pour les téléphones
	p.CollisionFidelity = Enum.CollisionFidelity.Box
	p:SetAttribute("Dance", group)
	p.Parent = cesar
	parts[piece] = p
end
for name, piece in PIVOTS do
	local a = Instance.new("Attachment")
	a.Name = name
	a.Parent = parts[piece] -- d'abord accrochée à sa pièce : WorldCFrame dépend de la pièce
	a.WorldCFrame = place(table.unpack(MEASURES[name]))
end
cesar.WorldPivot = frame
cesar.ModelStreamingMode = Enum.ModelStreamingMode.Atomic -- toutes les pièces arrivent ensemble
cesar.Parent = decor
print("César posé dans la loge :", #cesar:GetChildren(), "pièces sur", #MEASURES)
