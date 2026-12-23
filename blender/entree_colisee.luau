-- Entrée du Colisée (arène Gladiateur) : une arcade de la façade ouverte jusqu'au terrain, sous les gradins, pour que
-- la caméra de la cinématique d'arrivée (Controllers/Cinematic) entre par là. À coller dans la barre de commande de
-- Studio après blender/decor.luau (qui refait Arena.Decor : relancer ce script ensuite). Relançable.
-- Contrat avec le code : Arena.Decor.Entree.Porte, deux Models « Battant… » dont le pivot est la charnière et dont
-- l'attribut Open (degrés) dit de combien ils tournent pour s'ouvrir. Fermés en jeu, ouverts pendant la cinématique.
-- Collisions du jeu inchangées : muret (invisible devant la porte, mais toujours solide), dessus des gradins et sièges.
local arena = game.ServerStorage.Arenas:FindFirstChild("Gladiator")

local AZ = -159 -- milieu d'une travée de la façade, à 1,5° de la porte de bois d'origine (-157,5°), côté soleil
local OLD_DOOR = -157.5
local HALF, DOOR_H = 4.5, 9 -- demi-largeur du passage (celle des arches de la façade), hauteur de la porte
local STONE, MARBLE, SAND = "C9B48E", "E6DDC8", "CFAE78"
local M = Enum.Material

local decor = arena.Decor
local center = arena.Floor.Position + Vector3.new(0, arena.Floor.Size.X / 2, 0) -- dessus du sol (cylindre couché)
local old = decor:FindFirstChild("Entree")
if old then
	old:Destroy()
end
local root = Instance.new("Model")
root.Name = "Entree"

-- Repère d'un azimut : x = côté, y = hauteur, z = -distance au centre.
local function frame(az: number): CFrame
	local a = math.rad(az)
	return CFrame.lookAt(center, center + Vector3.new(math.cos(a), 0, math.sin(a)))
end
local gate = frame(AZ)

local function azimuth(p: BasePart): (number, number)
	local d = p.Position - center
	return math.deg(math.atan2(d.Z, d.X)), Vector2.new(d.X, d.Z).Magnitude
end
local function near(az: number, target: number, range: number): boolean
	return math.abs((az - target + 180) % 360 - 180) < range
end

local function part(size: Vector3, cf: CFrame, color: string, material: Enum.Material, parent: Instance?): Part
	local p = Instance.new("Part")
	p.Size, p.CFrame = size, cf
	p.Color, p.Material = Color3.fromHex(color), material
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery = true, false, false, false
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Parent = parent or root
	return p
end
-- Boîte du passage : x0..x1, y0..y1, de la distance r0 à r1.
local function box(x0, x1, y0, y1, r0, r1, color, material, parent: Instance?): Part
	return part(
		Vector3.new(x1 - x0, y1 - y0, r1 - r0),
		gate * CFrame.new((x0 + x1) / 2, (y0 + y1) / 2, -(r0 + r1) / 2),
		color,
		material,
		parent
	)
end

-- 0. Couleurs du Colisée (celles de blender/decor.py) : l'import 3D les perd et laisse les maillages gris.
local COLORS = {
	Facade = "D9C7A0",
	Shadow = "3E3226",
	Cavea = "CDBB98",
	VelariumCream = "EDE3CC",
	VelariumRed = "9C2B22",
	CrowdWhite = "E3D7BF",
	CrowdRed = "9C2B22",
	CrowdBlue = "4E5F80",
	CrowdHeads = "B9855A",
	Brazier = "8C5A2B",
	Scutum = "8E1F1A",
	Column = "E8E0CC",
}
for _, m in decor:GetDescendants() do
	local hex = m:IsA("MeshPart") and COLORS[m.Name:gsub("^Gladiator_", "")]
	if hex then
		m.Color = Color3.fromHex(hex)
	end
end

-- 1. Gradins jouables : les 5 blocs au-dessus du passage perdent leur dessous (le dessus ne bouge pas).
local LOW = 12.6
for _, p in arena.Tribune:GetChildren() do
	if p:IsA("BasePart") and p.Name:match("^Step") and near(azimuth(p), AZ, 11) then
		local top = p.Position.Y + p.Size.Y / 2
		local height = top - (center.Y + LOW)
		p.Size = Vector3.new(p.Size.X, height, p.Size.Z)
		p.Position = Vector3.new(p.Position.X, top - height / 2, p.Position.Z)
	end
end

-- 2. Muret : les 2 segments restent solides mais invisibles, redessinés de chaque côté de la porte.
for _, seg in arena.Wall:GetChildren() do
	if seg:IsA("BasePart") and near(azimuth(seg), AZ, 12) then
		seg.Transparency = 1
		local side = math.sign(gate:PointToObjectSpace(seg.Position).X)
		local jamb = seg.CFrame:PointToObjectSpace(gate * Vector3.new(side * HALF, 0, -60.5)).X
		local far = -math.sign(jamb) * seg.Size.X / 2
		local width = math.abs(far - jamb)
		local flank = part(
			Vector3.new(width, seg.Size.Y, seg.Size.Z),
			seg.CFrame * CFrame.new((far + jamb) / 2, 0, 0),
			MARBLE,
			M.Marble
		)
		flank.Name = "MuretEntree"
	end
end
box(-HALF, HALF, DOOR_H, 12, 60, 61, MARBLE, M.Marble)

-- 3. Porte : l'ancienne (bois, ferrures, cadre) est cachée, la nouvelle a deux battants.
for _, p in decor:GetChildren() do
	if p:IsA("Part") and p.Name == "Part" then
		local az, r = azimuth(p)
		if r > 59.3 and r < 59.95 and near(az, OLD_DOOR, 6) and p.Size.X < 12 then
			p.Transparency = 1
		end
	end
end
for _, x in { -5.1, 5.1 } do
	box(x - 0.6, x + 0.6, 0, 10.5, 59.15, 60.05, STONE, M.Limestone)
end
box(-5.7, 5.7, 10.5, 12, 59.15, 60.05, STONE, M.Limestone)
local door = Instance.new("Model")
door.Name = "Porte"
door.ModelStreamingMode = Enum.ModelStreamingMode.Atomic -- les deux battants arrivent ensemble chez le joueur
door.Parent = root
for _, side in { -1, 1 } do
	local leaf = Instance.new("Model")
	leaf.Name = if side < 0 then "BattantG" else "BattantD"
	leaf.Parent = door
	local x0, x1 = math.min(0, side * HALF), math.max(0, side * HALF)
	local wood = box(x0, x1, 0, DOOR_H, 59.6, 60, "4A3020", M.WoodPlanks, leaf)
	for _, y in { 2.2, 6.8 } do
		box(x0, x1, y - 0.22, y + 0.22, 59.45, 59.6, "3A3633", M.Metal, leaf)
	end
	leaf.PrimaryPart = wood
	wood.PivotOffset = CFrame.new(side * (HALF / 2 - 0.25), 0, 0) -- charnière, contre le montant
	leaf:SetAttribute("Open", -side * 92) -- vers le passage
end

-- 4. Passage : dallage jusque dehors, plafond bas sous la tribune, puis voûte de la hauteur des arches.
local ROAD_END = 300
box(-HALF, HALF, -0.6, 0.03, 60, 117, STONE, M.Limestone)
box(-7, 7, -0.6, 0.02, 117, ROAD_END, "B8A17A", M.Cobblestone).Name = "Route"
for _, s in { -1, 1 } do
	local x0, x1 = math.min(s * HALF, s * (HALF + 1)), math.max(s * HALF, s * (HALF + 1))
	box(x0, x1, 0, 10, 61, 74, STONE, M.Limestone)
	box(x0, x1, 0, 9.5, 74, 114, STONE, M.Limestone)
	box(x0, x1, 9.5, 14.6, 73.5, 74.5, STONE, M.Limestone) -- raccord entre les deux hauteurs
end
box(-HALF - 1, HALF + 1, 10, LOW, 61, 74, STONE, M.Limestone)
box(-HALF - 1, HALF + 1, LOW, 14.6, 73.5, 74.5, STONE, M.Limestone)
for i = 0, 5 do
	local a = math.rad(15 + i * 30)
	local r = HALF * math.cos(math.rad(15)) + 0.3
	part(
		Vector3.new(2.6, 0.6, 40),
		gate * CFrame.new(math.cos(a) * r, 9.5 + math.sin(a) * r, -94) * CFrame.Angles(0, 0, a - math.pi / 2),
		STONE,
		M.Limestone
	)
end
for i, r in { 82, 104 } do
	for _, s in { -1, 1 } do
		local cf = gate * CFrame.new(s * (HALF - 0.35), 7, -r) * CFrame.Angles(0, 0, s * math.rad(20))
		part(Vector3.new(0.3, 1.8, 0.3), cf, "4A3020", M.Wood)
		local flame = part(Vector3.new(0.55, 0.8, 0.55), cf * CFrame.new(0, 1.2, 0), "FFA040", M.Neon)
		if s == (if i == 1 then 1 else -1) then
			local light = Instance.new("PointLight")
			light.Color, light.Range, light.Brightness = Color3.fromHex("FFB060"), 24, 1.2
			light.Parent = flame
		end
	end
end

-- 5. Fond sombre des arcades : le secteur de 60° qui contient l'entrée est refait en plaques, sans l'arche ouverte.
local SECTOR = 180
for _, m in decor:GetChildren() do
	if m.Name == "Gladiator_Shadow" and m:IsA("BasePart") and near(azimuth(m), SECTOR, 5) then
		m.Transparency = 1
	end
end
local shade = decor.Gladiator_Shadow -- même aspect que les autres secteurs
local function dark(az: number, w: number, y0: number, y1: number, r0: number, r1: number)
	local cf = frame(az) * CFrame.new(0, (y0 + y1) / 2, -(r0 + r1) / 2)
	local p = part(Vector3.new(w, y1 - y0, r1 - r0), cf, STONE, shade.Material)
	p.Color, p.CastShadow = shade.Color, false
end
for b = 0, 9 do
	local az = SECTOR - 27 + b * 6
	dark(az, 12.2, if near(az, AZ, 1) then 14.6 else 0, 51, 114, 114.2)
	if b % 2 == 0 then
		dark(az, 3, 32, 35, 93.8, 93.95) -- sortie du public
		for _, y in { 0.05, 18.05, 36.05 } do -- sol des arcades, une plaque pour 2 travées
			if y > 1 or not near(az + 3, AZ, 4) then
				dark(az + 3, 24.4, y - 0.1, y, 113.5, 116.4)
			end
		end
	else
		dark(az, 3, 58, 61, 116.9, 117.05) -- petite fenêtre de l'attique
	end
	if b == 3 or b == 6 then
		dark(az, 7.4, 36, 43.8, 104.9, 105) -- arche des gradins effondrés
	end
end

-- 6. Dehors : le sable jusqu'à l'horizon (pas de vide) et deux paires de colonnes à braseros devant l'arcade.
part(
	Vector3.new(2, 2048, 2048),
	CFrame.new(center - Vector3.yAxis * 1.45) * CFrame.Angles(0, 0, math.rad(90)),
	SAND,
	M.Sand
).Shape =
	Enum.PartType.Cylinder
local column = decor:FindFirstChild("Gladiator_Column")
local brazier = decor:FindFirstChild("Gladiator_Brazier")
local flame: BasePart? = nil
if brazier then
	for _, p in decor:GetChildren() do
		if p:IsA("BasePart") and p:FindFirstChildWhichIsA("Fire") and (p.Position - brazier.Position).Magnitude < 5 then
			flame = p
		end
	end
end
for i, r in { 127, 141 } do
	for _, x in { -9.5, 9.5 } do
		if column then
			local c = column:Clone()
			c.Size = column.Size * 1.3
			c.CFrame = gate * CFrame.new(x, c.Size.Y / 2 - 0.1, -r)
			c.Parent = root
			if i == 1 and brazier then
				local b = brazier:Clone()
				b.CFrame = gate * CFrame.new(x, c.Size.Y + b.Size.Y / 2 - 0.2, -r)
				b.Parent = root
				if flame then
					local f = flame:Clone()
					f.CFrame = b.CFrame + (flame.Position - brazier.Position)
					f.Parent = root
				end
			end
		end
	end
end
root.Parent = decor
return `Entree : {#root:GetDescendants()} instances, flamme trouvée : {flame ~= nil}, colonne : {column ~= nil}`
