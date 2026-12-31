-- Volcan de l'Inferno vu d'en bas : flancs déchiquetés, crâne de démon colossal qui vomit la lave, couronne de griffes
-- d'obsidienne enchaînées autour du cratère, pics de basalte, braises et panaches de cendre.
-- 1. File › Import 3D de blender/inferno_volcan.fbx (fabriqué par blender/inferno_volcan.py), sans changer les options.
-- 2. Lancer ce script en édition. Relançable : il refait Decor.Volcan et ne touche à rien d'autre dans l'arène, sauf
--    l'ancienne montagne (Inferno_Mountain, Inferno_MountainLava), rangée dans ServerStorage.DecorSources.AncienVolcan.
-- Marche que l'arène soit dans Workspace.Arena, rangée dans ServerStorage.Arenas ou sortie dans Workspace.
local ServerStorage = game:GetService("ServerStorage")

local arena: Model?
for _, place in { workspace, ServerStorage:FindFirstChild("Arenas") } do
	for _, m in place:GetChildren() do
		if m:IsA("Model") and m:FindFirstChild("Floor") and m:GetAttribute("Theme") == "Inferno" then
			arena = m
		end
	end
end
assert(arena, "arène Inferno introuvable")
local decor = arena:FindFirstChild("Decor") :: Instance
local floor = arena:FindFirstChild("Floor") :: BasePart
local lava = floor.Position + Vector3.new(0, floor.Size.X / 2 - 6, 0) -- surface de la mer de lave (cylindre couché : X)

-- Centre puis taille de chaque pièce dans Blender : lignes PIECE d'inferno_volcan.py.
local PIECES = {
	{ "Mountain", 0.0, 0.0, -204.21, 2000.0, 2000.0, 425.56 },
	{ "MountainLava", -35.05, 0.0, -197.22, 1669.6, 1805.6, 403.74 },
	{ "Crane", 5.66, 225.15, -81.57, 93.96, 115.04, 159.78 },
	{ "CraneDents", 5.44, 260.16, -122.01, 65.09, 37.76, 43.16 },
	{ "CraneCornes", 3.25, 266.76, -16.97, 189.75, 103.03, 54.49 },
	{ "CraneLave", 5.44, 263.04, -153.99, 41.56, 107.43, 107.76 },
	{ "CraneYeux", 5.53, 256.27, -72.47, 52.66, 6.82, 9.51 },
	{ "Griffes", -0.33, 16.53, 46.75, 367.16, 281.07, 161.98 },
	{ "GriffesLave", -0.05, 15.02, 40.01, 338.09, 252.32, 90.96 },
	{ "Chaines", -2.68, 17.57, 65.64, 334.41, 244.74, 44.45 },
	{ "Pics", -16.87, 61.95, -126.27, 658.16, 728.1, 338.87 },
}
local LOOK: { [string]: { any } } = {
	Mountain = { "423130", Enum.Material.Basalt },
	MountainLava = { "FF6A1A", Enum.Material.Neon },
	Crane = { "7A675A", Enum.Material.Slate },
	CraneDents = { "D8C6A4", Enum.Material.SmoothPlastic },
	CraneCornes = { "403238", Enum.Material.Basalt },
	CraneLave = { "FF6A1A", Enum.Material.Neon },
	CraneYeux = { "FFB02E", Enum.Material.Neon },
	Griffes = { "352932", Enum.Material.Basalt },
	GriffesLave = { "FF5A14", Enum.Material.Neon },
	Chaines = { "4E3F3C", Enum.Material.CorrodedMetal },
	Pics = { "3B2D2F", Enum.Material.Basalt },
}

local sources = ServerStorage:FindFirstChild("DecorSources") or Instance.new("Folder")
sources.Name = "DecorSources"
sources.Parent = ServerStorage
local store = sources:FindFirstChild("Volcan") or Instance.new("Folder")
store.Name = "Volcan"
store.Parent = sources
for _, d in workspace:GetDescendants() do -- maillages tout juste importés
	if d:IsA("MeshPart") and LOOK[d.Name:match("^Inferno_(%a+)$") or ""] and not d:IsDescendantOf(arena) then
		local old = store:FindFirstChild(d.Name)
		if old then
			old:Destroy()
		end
		local model = d.Parent
		d.Parent = store
		if model ~= workspace and model:IsA("Model") and not model:FindFirstChildWhichIsA("BasePart", true) then
			model:Destroy()
		end
	end
end
for _, p in PIECES do
	assert(store:FindFirstChild("Inferno_" .. p[1]), "à importer : Inferno_" .. p[1]) -- avant de toucher à l'arène
end

local old = decor:FindFirstChild("Volcan")
if old then
	old:Destroy()
end
for _, name in { "Inferno_Mountain", "Inferno_MountainLava" } do
	local m = decor:FindFirstChild(name)
	if m then
		local keep = sources:FindFirstChild("AncienVolcan") or Instance.new("Folder")
		keep.Name = "AncienVolcan"
		keep.Parent = sources
		m.Parent = keep
	end
end
local folder = Instance.new("Model")
folder.ModelStreamingMode = Enum.ModelStreamingMode.Persistent -- jamais à moitié chargé pendant la cinématique
folder.Name = "Volcan"
folder.Parent = decor

local function deco(p: BasePart)
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
	p.Parent = folder
end

-- Point (x, y, z) de Blender : (x, z, -y) dans Studio.
local function at(x: number, y: number, z: number): CFrame
	return CFrame.new(lava + Vector3.new(x, z, -y))
end

for _, p in PIECES do
	local name, x, y, z, sx, sy, sz = table.unpack(p)
	local m = (store:FindFirstChild("Inferno_" .. name) :: MeshPart):Clone()
	m:ClearAllChildren()
	m.Size = m.MeshSize * (math.max(sx, sy, sz) / math.max(m.MeshSize.X, m.MeshSize.Y, m.MeshSize.Z))
	m.CFrame = at(x, y, z) * CFrame.Angles(0, math.pi, 0) -- l'import retourne les maillages (comme inferno.luau)
	m.Color, m.Material = Color3.fromHex(LOOK[name][1]), LOOK[name][2]
	m.CollisionFidelity = Enum.CollisionFidelity.Box
	m.RenderFidelity = Enum.RenderFidelity.Precise -- vus de loin : pas de version simplifiée
	deco(m)
end

local function emitter(name: string, cf: CFrame, size: Vector3, props: { [string]: any }): BasePart
	local p = Instance.new("Part")
	p.Name, p.Size, p.CFrame, p.Transparency = name, size, cf, 1
	local e = Instance.new("ParticleEmitter")
	for k, v in props do
		(e :: any)[k] = v
	end
	e.Parent = p
	deco(p)
	return p
end

local function keys(...: number): NumberSequence
	local list, args = {}, { ... }
	for i = 1, #args, 2 do
		table.insert(list, NumberSequenceKeypoint.new(args[i], args[i + 1]))
	end
	return NumberSequence.new(list)
end

local function glow(parent: BasePart, color: string, brightness: number)
	local l = Instance.new("PointLight")
	l.Color, l.Range, l.Brightness, l.Shadows = Color3.fromHex(color), 60, brightness, false
	l.Parent = parent
end

-- Gueule du crâne : gerbe de lave et lumière ; lueur dans les orbites.
local mouth = emitter("Gueule", at(5.4, 284, -135), Vector3.new(24, 4, 8), {
	Rate = 30,
	Lifetime = NumberRange.new(1.2, 2),
	Speed = NumberRange.new(22, 40),
	SpreadAngle = Vector2.new(35, 35),
	Acceleration = Vector3.new(0, -40, 0),
	Size = keys(0, 3.5, 1, 0.5),
	Color = ColorSequence.new(Color3.fromHex("FFC04A"), Color3.fromHex("FF3A0A")),
	LightEmission = 1,
	Transparency = keys(0, 0, 0.7, 0.1, 1, 1),
})
glow(mouth, "FF7A2A", 4)
for _, x in { -14, 25 } do
	local eye = Instance.new("Part")
	eye.Name, eye.Size, eye.CFrame, eye.Transparency = "Orbite", Vector3.one, at(x, 268, -70), 1
	glow(eye, "FFA030", 1.5)
	deco(eye)
end

-- Braises qui montent le long de la pente, sur le chemin de la caméra.
for _, p in { { 0, 400, -215 }, { 0, 320, -130 }, { 0, 215, 5 } } do
	emitter("Braises", at(p[1], p[2], p[3]), Vector3.new(150, 10, 60), {
		Shape = Enum.ParticleEmitterShape.Box,
		ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume,
		Rate = 12,
		Lifetime = NumberRange.new(4, 6),
		Speed = NumberRange.new(14, 24),
		SpreadAngle = Vector2.new(25, 25),
		Size = keys(0, 1.3, 1, 0.3),
		Color = ColorSequence.new(Color3.fromHex("FF9A3A")),
		LightEmission = 1,
		Transparency = keys(0, 1, 0.1, 0, 0.8, 0.2, 1, 1),
	})
end

-- Panaches de cendre derrière la couronne de griffes (jamais devant le vampire ni sa lune).
for _, deg in { 5, 175, 222, 318 } do
	local a = math.rad(deg)
	emitter(
		"Cendre",
		CFrame.new(lava + Vector3.new(math.cos(a) * 215, -40, math.sin(a) * 215)),
		Vector3.new(30, 4, 30),
		{
			Rate = 1.2,
			Lifetime = NumberRange.new(11, 14),
			Speed = NumberRange.new(13, 18),
			SpreadAngle = Vector2.new(10, 10),
			Size = keys(0, 30, 1, 85),
			Color = ColorSequence.new(Color3.fromHex("7A2A14"), Color3.fromHex("241616")),
			LightInfluence = 0.3,
			Rotation = NumberRange.new(0, 360),
			RotSpeed = NumberRange.new(-6, 6),
			Transparency = keys(0, 1, 0.15, 0.45, 0.7, 0.7, 1, 1),
		}
	)
end

return ("Volcan posé dans %s : %d pièces"):format(arena:GetFullName(), #folder:GetChildren())
