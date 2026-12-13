-- Arène sportive : le grand stade autour de la tribune (étage de gradins plein de spectateurs,
-- toit, couronne de projecteurs), pour que les joueurs en tribune ne voient plus le vide.
-- À coller dans la barre de commande de Studio (View › Command Bar).
-- 1. Ouvrir src/arenes/Sportif.rbxl.
-- 2. File › Import 3D de blender/stade.fbx (fabriqué par blender/stade.py), sans rien changer aux options.
-- 3. Coller tout le script, Entrée. Relançable : il refait Arena.Decor.Stade à chaque fois.
-- Ne touche pas aux objets du contrat (Floor, Wall, Cannons, SpawnPoints, Tribune, FieldBarrier) ni au Lobby.
-- Dans Arena.Decor : enlève les 4 mâts (Pole1…4), accroche leurs projecteurs sous le bord du toit et le tableau
-- d'affichage sous le toit (ils étaient dans le passage du nouvel étage).
local ServerStorage = game:GetService("ServerStorage")
local arena = workspace.Arena
local floor = arena.Floor
local center = floor.Position
local thick = math.min(floor.Size.X, floor.Size.Y, floor.Size.Z)
local top = center.Y + thick / 2 -- dessus du sol jouable
local frame = CFrame.new(center.X, top, center.Z)
local decorRoot = arena.Decor

-- Couleur et matière de chaque maillage (mêmes couleurs que COLORS dans stade.py). Ombre : non pour les petits.
local LOOK = {
	Concrete = { "BEBEC3", Enum.Material.Concrete, true },
	SeatsBlue = { "235AC8", Enum.Material.SmoothPlastic, true },
	SeatsRed = { "CD3232", Enum.Material.SmoothPlastic, true },
	Metal = { "2B2D33", Enum.Material.Metal, true },
	Roof = { "E8EAEE", Enum.Material.SmoothPlastic, true },
	Lights = { "F4F8FF", Enum.Material.Neon, false },
	Crowd1 = { "FF2E88", Enum.Material.SmoothPlastic, false },
	Crowd2 = { "00C8FF", Enum.Material.SmoothPlastic, false },
	Crowd3 = { "F2F2F2", Enum.Material.SmoothPlastic, false },
	Crowd4 = { "FFC83A", Enum.Material.SmoothPlastic, false },
	Crowd5 = { "2A2F45", Enum.Material.SmoothPlastic, false },
	Heads1 = { "F1C27D", Enum.Material.SmoothPlastic, false },
	Heads2 = { "C68642", Enum.Material.SmoothPlastic, false },
	Heads3 = { "8D5524", Enum.Material.SmoothPlastic, false },
}

-- Lignes PIECE affichées par stade.py : { nom, centre x, y, z, taille x, y, z } (repère Blender).
local PIECES = {
	{ "Lights", 0.0, 0.0, 74.6, 179.028, 179.028, 0.8 },
	{ "Concrete", 0.0, 0.0, 40.55, 230.0, 230.0, 41.3 },
	{ "SeatsBlue", 0.0, 0.0, 45.6, 230.0, 230.0, 31.2 },
	{ "SeatsRed", 0.0, 0.0, 45.6, 229.723, 229.723, 31.2 },
	{ "Metal", 0.0, 0.0, 39.6, 234.0, 234.0, 79.2 },
	{ "Roof", 0.0, 0.0, 77.1, 234.0, 234.0, 4.2 },
	{ "Crowd1", 0.271, -0.07, 46.4, 227.969, 228.289, 32.8 },
	{ "Crowd2", 1.215, -1.467, 46.4, 225.519, 225.624, 32.8 },
	{ "Crowd3", -0.096, -0.534, 46.4, 224.361, 225.806, 32.8 },
	{ "Crowd4", -1.268, -0.877, 46.4, 225.256, 226.118, 32.8 },
	{ "Crowd5", -0.211, 1.208, 46.4, 228.04, 225.456, 32.8 },
	{ "Heads1", 0.391, -0.11, 47.65, 227.615, 228.235, 32.1 },
	{ "Heads2", -0.218, -0.23, 47.65, 227.907, 226.915, 32.1 },
	{ "Heads3", -0.146, 0.0, 47.65, 227.356, 227.731, 32.1 },
}

-- Maillages importés de stade.fbx : rangés une fois pour toutes dans ServerStorage.DecorSources.
local sources = ServerStorage:FindFirstChild("DecorSources") or Instance.new("Folder")
sources.Name = "DecorSources"
sources.Parent = ServerStorage
for _, d in workspace:GetDescendants() do
	if d:IsA("MeshPart") and d.Name:match("^Stade_") and not d:IsDescendantOf(arena) then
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

local old = decorRoot:FindFirstChild("Stade")
if old then
	old:Destroy()
end
local stade = Instance.new("Model")
stade.Name = "Stade"
stade.Parent = decorRoot

local function setDeco(p: BasePart)
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.Parent = stade
end

-- Un point (x, y, z) de Blender est en (x, z, -y) dans frame ; l'import 3D de Studio retourne les maillages,
-- d'où le demi-tour (comme dans inferno.luau).
local missing = {}
for _, p in PIECES do
	local name, x, y, z, sx, sy, sz = table.unpack(p)
	local src = sources:FindFirstChild("Stade_" .. name) :: MeshPart?
	if not src then
		table.insert(missing, "Stade_" .. name)
		continue
	end
	local m = src:Clone()
	m:ClearAllChildren() -- SurfaceAppearance ajoutée par l'import : la Color doit rester la vraie couleur
	local ms = m.MeshSize
	m.Size = ms * (math.max(sx, sy, sz) / math.max(ms.X, ms.Y, ms.Z))
	m.CFrame = frame * CFrame.new(x, z, -y) * CFrame.Angles(0, math.pi, 0)
	local look = LOOK[name]
	m.Color = Color3.fromHex(look[1])
	m.Material = look[2]
	m.CastShadow = look[3]
	m.CollisionFidelity = Enum.CollisionFidelity.Box
	setDeco(m)
end

-- Les 4 mâts des projecteurs traversaient le nouvel étage : on les enlève et on accroche leurs têtes sous le bord
-- du toit (rayon 91, 69 studs de haut), dans le même angle. Leurs lumières et faisceaux suivent.
for i = 1, 4 do
	local pole = decorRoot:FindFirstChild("Pole" .. i)
	if pole then
		pole:Destroy()
	end
end
local floodlights = decorRoot:FindFirstChild("Floodlights")
if floodlights then
	for _, p in floodlights:GetChildren() do
		if not p:IsA("BasePart") then
			continue -- les têtes déjà rangées (Floodlight1…4) quand on relance
		end
		local flat = Vector3.new(p.Position.X - center.X, 0, p.Position.Z - center.Z)
		-- une pièce d'une tête : en hauteur et loin du centre (pas la lumière centrale ni une source de faisceau)
		if p.Position.Y > top + 35 and flat.Magnitude > 60 then
			local a = math.atan2(flat.Z, flat.X)
			local k = math.round((math.deg(a) - 22.5) / 90) % 4 + 1
			local head = floodlights:FindFirstChild("Floodlight" .. k)
			if not head then
				head = Instance.new("Model")
				head.Name = "Floodlight" .. k
				head.Parent = floodlights
			end
			p.Parent = head
		end
	end
	local heads = {}
	for k = 1, 4 do
		local head = floodlights:FindFirstChild("Floodlight" .. k) :: Model?
		if head then
			local cf = head:GetBoundingBox()
			head.WorldPivot = CFrame.new(cf.Position)
			local a = math.rad(22.5 + (k - 1) * 90)
			head:PivotTo(CFrame.new(center.X + math.cos(a) * 91, top + 69, center.Z + math.sin(a) * 91))
			heads[k] = head:GetPivot().Position
		end
	end
	-- Faisceaux : leur bout haut (resté à l'ancienne tête) suit la tête déplacée.
	for _, att in floodlights:GetDescendants() do
		local w = att:IsA("Attachment") and att.WorldPosition
		local flat = w and Vector3.new(w.X - center.X, 0, w.Z - center.Z)
		-- seulement les attachments des sources de faisceau (pas ceux des têtes), en hauteur et loin du centre
		if w and flat and att.Parent and att.Parent.Parent == floodlights and w.Y > top + 35 and flat.Magnitude > 60 then
			local ang = math.deg(math.atan2(flat.Z, flat.X))
			local k = math.round((ang - 22.5) / 90) % 4 + 1
			if heads[k] then
				att.WorldPosition = heads[k]
			end
		end
	end
end

-- Tableau d'affichage : suspendu sous le toit, du côté où il était, en plus grand. Deux câbles le tiennent.
local board = decorRoot:FindFirstChild("Scoreboard") :: Part?
if board then
	local rot = board.CFrame.Rotation
	local dir = Vector3.new(board.Position.X - center.X, 0, board.Position.Z - center.Z).Unit
	board.Size = Vector3.new(42, 16.8, 1)
	board.CFrame = CFrame.new(Vector3.new(center.X, top + 60, center.Z) + dir * 87) * rot
	local boardTop = top + 60 + board.Size.Y / 2
	local roofUnder = top + 75 + (87 - 88) / 27 * 3 + 0.5 -- dessous du toit au rayon 87 (un peu dedans)
	for _, side in { -1, 1 } do
		local cable = Instance.new("Part")
		cable.Name = "ScoreboardCable"
		cable.Size = Vector3.new(0.3, roofUnder - boardTop, 0.3)
		cable.CFrame = board.CFrame * CFrame.new(side * 16, board.Size.Y / 2 + cable.Size.Y / 2, 0)
		cable.Color = Color3.fromHex("2B2D33")
		cable.Material = Enum.Material.Metal
		cable.CastShadow = false
		setDeco(cable)
	end
end

if #missing > 0 then
	warn("Stade : maillages introuvables (File › Import 3D de blender/stade.fbx ?) :", table.concat(missing, ", "))
end
print("Stade posé :", #stade:GetChildren(), "pièces")
