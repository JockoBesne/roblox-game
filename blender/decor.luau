-- Habillage des arènes Forêt et Néon (issue #26). À coller dans la barre de commande de Studio (View › Command Bar).
-- 1. Ouvrir src/arenes/Sportif.rbxl, File › Save to File As : src/arenes/Foret.rbxl (ou Neon.rbxl).
-- 2. File › Import 3D de blender/decor.fbx (fabriqué par blender/decor.py), sans rien changer aux options.
-- 3. Mettre THEME ci-dessous, coller tout le script, Entrée. Relançable : il refait Arena.Decor à chaque fois.
-- Ne touche pas aux objets du contrat (Floor, Wall, Cannons, SpawnPoints, Tribune, FieldBarrier) sauf leur couleur
-- et leur matière, ni à la lampe des canons (colorée par le code), ni au Lobby.
local THEME = "Neon" -- "Neon" ou "Forest"

local ServerStorage = game:GetService("ServerStorage")
local Lighting = game:GetService("Lighting")
local arena = workspace.Arena
local floor = arena.Floor
local center = floor.Position
local thick = math.min(floor.Size.X, floor.Size.Y, floor.Size.Z)
local top = center.Y + thick / 2 -- dessus du sol jouable
local R = math.max(floor.Size.X, floor.Size.Y, floor.Size.Z) / 2
local rnd = Random.new(7)

-- Maillages importés de decor.fbx : rangés une fois pour toutes dans ServerStorage.DecorSources.
local sources = ServerStorage:FindFirstChild("DecorSources") or Instance.new("Folder")
sources.Name = "DecorSources"
sources.Parent = ServerStorage
for _, d in workspace:GetDescendants() do
	if d:IsA("MeshPart") and (d.Name:match("^Forest_") or d.Name:match("^Neon_")) and not d:IsDescendantOf(arena) then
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

local old = arena:FindFirstChild("Decor")
if old then
	old:Destroy()
end
local decor = Instance.new("Model")
decor.Name = "Decor"
decor.Parent = arena

local function setDeco(p: BasePart)
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.Parent = decor
end

local function part(size: Vector3, cf: CFrame, color: string, material: Enum.Material, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Shape = shape or Enum.PartType.Block
	p.Size = size
	p.CFrame = cf
	p.Color = Color3.fromHex(color)
	p.Material = material
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.CastShadow = material ~= Enum.Material.Neon
	setDeco(p)
	return p
end

-- Copie d'un maillage, taille = taille d'origine × k. Si base, le bas de l'objet est posé sur cf.
local missing = {}
local function mesh(name: string, k: number, cf: CFrame, color: string?, base: boolean?): MeshPart?
	local src = sources:FindFirstChild(name)
	if not src then
		missing[name] = true
		return nil
	end
	local m = src:Clone()
	m:ClearAllChildren()
	m.Size = m.MeshSize * k
	m.CFrame = if base then cf * CFrame.new(0, m.Size.Y / 2, 0) else cf
	m.CollisionFidelity = Enum.CollisionFidelity.Box
	if color then
		m.Color = Color3.fromHex(color)
	end
	setDeco(m)
	return m
end

local function restyle(container: Instance, color: string, material: Enum.Material)
	for _, p in container:GetDescendants() do
		if p:IsA("BasePart") and p.Transparency < 1 then
			p.Color = Color3.fromHex(color)
			p.Material = material
		end
	end
end

-- Bandes le long des segments (muret, gradins) : face avant = côté centre (-Z local).
local function strip(seg: BasePart, y: number, height: number, front: boolean, color: string)
	local cf = seg.CFrame * CFrame.new(0, y, if front then -(seg.Size.Z / 2 + 0.05) else 0)
	local depth = if front then 0.1 else seg.Size.Z + 0.1
	part(Vector3.new(seg.Size.X + 0.05, height, depth), cf, color, Enum.Material.Neon)
end

local function lighting(t: { [string]: any })
	for k, v in t.Lighting do
		(Lighting :: any)[k] = v
	end
	for name, props in t.Effects do
		local fx = Lighting:FindFirstChild(name)
		if fx then
			for k, v in props do
				fx[k] = v
			end
		end
	end
end

local function cannons(base: string, baseMat: Enum.Material, barrel: string, barrelMat: Enum.Material)
	for _, c in arena.Cannons:GetChildren() do
		c.Base.Color, c.Base.Material = Color3.fromHex(base), baseMat
		c.Barrel.Color, c.Barrel.Material = Color3.fromHex(barrel), barrelMat
	end
end

local function steps(): { BasePart }
	local list = {}
	for _, p in arena.Tribune:GetChildren() do
		if p:IsA("BasePart") and p.Name:match("^Step") then
			table.insert(list, p)
		end
	end
	return list
end

local function at(angle: number, radius: number, y: number): CFrame
	return CFrame.new(center.X + math.cos(angle) * radius, y, center.Z + math.sin(angle) * radius)
end

-- Salle d'attente : rien de posé dedans ni tout autour (20 studs).
local lobbyCf, lobbySize = workspace.Lobby:GetBoundingBox()
local function nearLobby(cf: CFrame): boolean
	local p = lobbyCf:PointToObjectSpace(cf.Position)
	return math.abs(p.X) < lobbySize.X / 2 + 20 and math.abs(p.Z) < lobbySize.Z / 2 + 20
end

local function neon()
	local CYAN, VIOLET, NIGHT = "00E5FF", "9D4DFF", "0E1633"
	floor.Color, floor.Material, floor.Reflectance = Color3.fromHex(NIGHT), Enum.Material.SmoothPlastic, 0.08
	-- Quadrillage lumineux discret (le sol reste calme : 70 % transparent).
	for i = -4, 4 do
		local x = i * 12
		local half = math.sqrt(R * R - x * x) - 0.6
		for _, rot in { 0, math.pi / 2 } do
			local cf = CFrame.new(center.X, top + 0.02, center.Z) * CFrame.Angles(0, rot, 0) * CFrame.new(x, 0, 0)
			part(Vector3.new(0.25, 0.04, half * 2), cf, CYAN, Enum.Material.Neon).Transparency = 0.7
		end
	end
	restyle(arena.Wall, "0D0F16", Enum.Material.SmoothPlastic)
	for _, seg in arena.Wall:GetChildren() do
		strip(seg, seg.Size.Y / 2 + 0.15, 0.3, false, CYAN) -- liseré sur le dessus
		strip(seg, -seg.Size.Y / 2 + 0.25, 0.3, true, CYAN) -- liseré au pied, côté terrain
	end
	restyle(arena.Tribune, "1B2133", Enum.Material.SmoothPlastic)
	for _, s in steps() do
		strip(s, s.Size.Y / 2 - 0.1, 0.2, true, VIOLET) -- nez de marche
	end
	restyle(arena.Tribune.Seats, "2B3350", Enum.Material.SmoothPlastic)
	cannons("1A1E2A", Enum.Material.Metal, "2A3042", Enum.Material.Metal)

	-- Le gratte-ciel sous l'arène : un cylindre de 400 studs, liserés autour de la façade.
	local towerR, depth = 80, 400
	local up = CFrame.Angles(0, 0, math.rad(90)) -- un cylindre Roblox est couché sur X
	local tower = part(
		Vector3.new(depth, towerR * 2, towerR * 2),
		CFrame.new(center.X, top - 0.05 - depth / 2, center.Z) * up,
		"141A2A",
		Enum.Material.SmoothPlastic,
		Enum.PartType.Cylinder
	)
	tower.Reflectance = 0.15
	part(
		Vector3.new(0.6, towerR * 2 + 0.6, towerR * 2 + 0.6),
		CFrame.new(center.X, top - 0.45, center.Z) * up,
		CYAN,
		Enum.Material.Neon,
		Enum.PartType.Cylinder
	)
	for i, y in { 8, 30, 60, 100, 150, 220 } do
		part(
			Vector3.new(0.8, towerR * 2 + 0.4, towerR * 2 + 0.4),
			CFrame.new(center.X, top - y, center.Z) * up,
			if i % 2 == 0 then CYAN else VIOLET,
			Enum.Material.Neon,
			Enum.PartType.Cylinder
		)
	end
	for i = 0, 7 do
		local a = math.rad(i * 45 + 22.5)
		local cf = CFrame.lookAt(at(a, towerR + 0.1, top - 150).Position, Vector3.new(center.X, top - 150, center.Z))
		part(Vector3.new(1.2, 300, 0.2), cf, CYAN, Enum.Material.Neon)
	end
	-- Antennes au bord du toit, entre les canons.
	for i = 0, 3 do
		local a = math.rad(i * 90 + 22.5)
		part(Vector3.new(1, 50, 1), at(a, 77, top + 25), "2A3042", Enum.Material.Metal)
		local tip = part(Vector3.new(1.6, 1.6, 1.6), at(a, 77, top + 50.8), CYAN, Enum.Material.Neon)
		local light = Instance.new("SpotLight")
		light.Face = Enum.NormalId.Bottom
		light.Angle = 70
		light.Range = 60
		light.Brightness = 1.5
		light.Color = Color3.fromHex("9FD8FF")
		light.Parent = tip
	end
	-- Anneaux holographiques au-dessus de l'arène.
	local ring = sources:FindFirstChild("Neon_Ring")
	if ring then
		mesh(
			"Neon_Ring",
			150 / ring.MeshSize.X,
			CFrame.new(center.X, top + 55, center.Z) * CFrame.Angles(math.rad(8), 0, 0),
			CYAN
		)
		mesh(
			"Neon_Ring",
			110 / ring.MeshSize.X,
			CFrame.new(center.X, top + 68, center.Z) * CFrame.Angles(0, 0, math.rad(-6)),
			VIOLET
		)
	else
		missing.Neon_Ring = true
	end
	-- La ville : 3 maillages dans le même repère (toit = 0). Centres et largeurs affichés par decor.py (axe Y = z Blender).
	for name, c in
		{ Neon_City = { -119.11, 802.98 }, Neon_CityCyan = { -33.75, 804.18 }, Neon_CityViolet = { -25.76, 703.56 } }
	do
		local src = sources:FindFirstChild(name)
		local m = if src then mesh(name, c[2] / src.MeshSize.X, CFrame.new(center.X, top + c[1], center.Z)) else nil
		if not src then
			missing[name] = true
		end
		if m then
			m.Material = if name == "Neon_City" then Enum.Material.SmoothPlastic else Enum.Material.Neon
			m.CastShadow = false
		end
	end

	lighting({
		Lighting = {
			ClockTime = 0,
			Brightness = 1,
			Ambient = Color3.fromRGB(45, 50, 90),
			OutdoorAmbient = Color3.fromRGB(90, 100, 150),
			EnvironmentDiffuseScale = 0.3,
			EnvironmentSpecularScale = 0.6,
		},
		Effects = {
			Atmosphere = {
				Density = 0.38,
				Offset = 0.1,
				Color = Color3.fromHex("2A2F7A"),
				Decay = Color3.fromHex("0A0F2A"),
				Glare = 0,
				Haze = 1.5,
			},
			Bloom = { Enabled = true, Intensity = 0.8, Size = 28, Threshold = 1.2 },
			SunRays = { Enabled = false },
			Sky = { StarCount = 3000, CelestialBodiesShown = true },
		},
	})
end

local function forest()
	local GROUND = top - 0.3
	floor.Color, floor.Material, floor.Reflectance = Color3.fromHex("5E7D3B"), Enum.Material.Grass, 0
	restyle(arena.Wall, "6E4B30", Enum.Material.WoodPlanks)
	for _, seg in arena.Wall:GetChildren() do
		local moss = seg.CFrame * CFrame.new(0, seg.Size.Y / 2 + 0.25, 0)
		part(Vector3.new(seg.Size.X + 0.1, 0.5, seg.Size.Z + 0.6), moss, "4F6E32", Enum.Material.Grass)
	end
	restyle(arena.Tribune, "6F736A", Enum.Material.Slate)
	restyle(arena.Tribune.Seats, "8A6A45", Enum.Material.Wood)
	cannons("5A3D2B", Enum.Material.Wood, "4A4D45", Enum.Material.Slate)

	-- Sol de forêt autour de l'arène (la salle d'attente est posée dessus).
	part(
		Vector3.new(2, 640, 640),
		CFrame.new(center.X, GROUND - 1, center.Z) * CFrame.Angles(0, 0, math.rad(90)),
		"3F5A2B",
		Enum.Material.Grass,
		Enum.PartType.Cylinder
	)
	-- Grosses racines par-dessus le muret, entre les canons (les canons sont tous les 45°).
	local root = sources:FindFirstChild("Forest_Root")
	for i = 0, 7 do
		local a = math.rad(i * 45 + 22.5)
		local p = at(a, R + 0.5, top + 11.4).Position
		local tangent = Vector3.new(-math.sin(a), 0, math.cos(a))
		if root then
			mesh("Forest_Root", 14 / root.MeshSize.X, CFrame.fromMatrix(p, tangent, Vector3.yAxis), nil, true)
		end
	end
	-- Arbres, rochers et champignons autour de la tribune. Positions tirées au hasard (graine fixe : même forêt à
	-- chaque relance), jamais dans la salle d'attente.
	local function spot(minR: number, maxR: number): CFrame?
		for _ = 1, 20 do
			local cf = at(rnd:NextNumber(0, math.pi * 2), rnd:NextNumber(minR, maxR), GROUND)
			if not nearLobby(cf) then
				return cf * CFrame.Angles(0, rnd:NextNumber(0, math.pi * 2), 0)
			end
		end
		return nil
	end
	local crowns = { "3E7A3A", "356B33", "4C8A3F" }
	local function mushroom(cf: CFrame, k: number)
		local stem = mesh("Forest_MushroomStem", k, cf, nil, true)
		if stem then
			local cap = mesh("Forest_MushroomCap", k, cf * CFrame.new(0, stem.Size.Y - 0.3 * k, 0), nil, true)
			if cap then
				cap.Material = Enum.Material.Neon
			end
			return cap
		end
		return nil
	end
	for i = 1, 46 do
		local cf = spot(95, 300)
		if cf then
			local k = if i <= 14 then rnd:NextNumber(2.2, 2.8) else rnd:NextNumber(1.4, 2.4) -- les 14 premiers : grands
			local trunk = mesh("Forest_TreeTrunk", k, cf, nil, true)
			if trunk then
				local crown = sources:FindFirstChild("Forest_TreeCrown")
				local h = crown and crown.MeshSize.Y * k * 1.1 or 0
				mesh(
					"Forest_TreeCrown",
					k * 1.1,
					cf * CFrame.new(0, trunk.Size.Y - h * 0.35, 0),
					crowns[rnd:NextInteger(1, 3)],
					true
				)
			end
			if i % 3 == 0 then
				for _ = 1, rnd:NextInteger(1, 3) do
					mushroom(cf * CFrame.new(rnd:NextNumber(-8, 8), 0, rnd:NextNumber(5, 9)), rnd:NextNumber(0.8, 1.6))
				end
			end
		end
	end
	for _ = 1, 16 do
		local cf = spot(85, 280)
		if cf then
			mesh("Forest_Rock", rnd:NextNumber(1, 3), cf * CFrame.new(0, -0.4, 0), nil, true)
		end
	end
	-- 4 champignons géants derrière la tribune, avec une lumière turquoise.
	for i = 0, 3 do
		local cf = at(math.rad(i * 90 + 45), 100, GROUND)
		if not nearLobby(cf) then
			local cap = mushroom(cf, 4.5)
			if cap then
				local light = Instance.new("PointLight")
				light.Color = Color3.fromHex("2FD6C8")
				light.Range = 24
				light.Brightness = 1.2
				light.Parent = cap
			end
		end
	end

	lighting({
		Lighting = {
			ClockTime = 17.4,
			Brightness = 2,
			Ambient = Color3.fromRGB(70, 80, 60),
			OutdoorAmbient = Color3.fromRGB(110, 120, 90),
			EnvironmentDiffuseScale = 0.5,
			EnvironmentSpecularScale = 0.3,
		},
		Effects = {
			Atmosphere = {
				Density = 0.4,
				Offset = 0,
				Color = Color3.fromHex("C8D8A8"),
				Decay = Color3.fromHex("6A7A4A"),
				Glare = 0.3,
				Haze = 1.2,
			},
			Bloom = { Enabled = true, Intensity = 0.6, Size = 24, Threshold = 1.6 },
			SunRays = { Enabled = true, Intensity = 0.06, Spread = 0.6 },
			Sky = { StarCount = 0, CelestialBodiesShown = true },
		},
	})
end

arena:SetAttribute("Theme", THEME)
if THEME == "Neon" then
	neon()
elseif THEME == "Forest" then
	forest()
else
	error("THEME doit valoir Neon ou Forest")
end
local count = 0
for _, d in decor:GetDescendants() do
	if d:IsA("BasePart") then
		count += 1
	end
end
local names = {}
for name in missing do
	table.insert(names, name)
end
print(("Arène %s habillée : %d pièces de décor."):format(THEME, count))
if #names > 0 then
	warn("Maillages introuvables (faire File › Import 3D de blender/decor.fbx) : " .. table.concat(names, ", "))
end
