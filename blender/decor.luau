-- Habillage des arènes Forêt, Néon et Gladiateur (issue #26), et stade de nuit pour Sport. À coller dans la barre de commande de Studio (View › Command Bar).
-- 1. Ouvrir src/arenes/Sportif.rbxl, File › Save to File As : src/arenes/Foret.rbxl (ou Neon.rbxl).
-- 2. File › Import 3D de blender/decor.fbx (Forêt, Néon) ou blender/gladiator.fbx (Gladiateur), fabriqués par
--    blender/decor.py, sans rien changer aux options.
-- 3. Mettre THEME ci-dessous, coller tout le script, Entrée. Relançable : il refait Arena.Decor à chaque fois.
-- Ne touche pas aux objets du contrat (Floor, Wall, Cannons, SpawnPoints, Tribune, FieldBarrier) sauf leur couleur
-- et leur matière, ni à la lampe des canons (colorée par le code), ni au Lobby.
-- Sport : rien à importer, ouvrir src/arenes/Sportif.rbxl et lancer le script (il ne refait que les projecteurs).
local THEME = "Gladiator" -- "Sport", "Neon", "Forest" ou "Gladiator"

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
	local themed = d.Name:match("^Forest_") or d.Name:match("^Neon_") or d.Name:match("^Gladiator_")
	if d:IsA("MeshPart") and themed and not d:IsDescendantOf(arena) then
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

-- Sport : la déco (lignes, tableau, mâts) est faite à la main ; seuls ses projecteurs sont refaits (Decor.Floodlights).
local holder = if THEME == "Sport" then arena.Decor else arena
local decorName = if THEME == "Sport" then "Floodlights" else "Decor"
local old = holder:FindFirstChild(decorName)
if old then
	old:Destroy()
end
local decor = Instance.new("Model")
decor.Name = decorName
decor.Parent = holder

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

-- Lumière dans p : SpotLight tournée vers face si angle, sinon PointLight. Roblox limite la portée à 60 studs.
local function glow(p: BasePart, color: string, brightness: number, range: number, angle: number?, face: Enum.NormalId?)
	local l: any = Instance.new(if angle then "SpotLight" else "PointLight")
	if angle then
		l.Angle = angle
		l.Face = face or Enum.NormalId.Front
	end
	l.Color = Color3.fromHex(color)
	l.Brightness = brightness
	l.Range = range
	l.Parent = p
end

-- Source de lumière invisible (sur le chemin d'un faisceau trop long pour la portée de 60 studs).
local function emitter(cf: CFrame): Part
	local p = part(Vector3.one, cf, "FFFFFF", Enum.Material.SmoothPlastic)
	p.Transparency = 1
	p.CastShadow = false
	return p
end

-- Faisceau visible de a à b (Beam sans texture, qui s'efface vers b).
local function beam(holder: BasePart, a: Vector3, b: Vector3, w0: number, w1: number, color: string, alpha: number)
	local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
	a0.Parent, a1.Parent = holder, holder
	a0.WorldPosition, a1.WorldPosition = a, b
	local bm = Instance.new("Beam")
	bm.Attachment0, bm.Attachment1 = a0, a1
	bm.Width0, bm.Width1 = w0, w1
	bm.FaceCamera = true
	bm.Segments = 1
	bm.LightEmission = 1
	bm.LightInfluence = 0
	bm.Color = ColorSequence.new(Color3.fromHex(color))
	bm.Transparency = NumberSequence.new(alpha, 1)
	bm.Parent = holder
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
local function strip(seg: BasePart, y: number, height: number, front: boolean, color: string): Part
	local cf = seg.CFrame * CFrame.new(0, y, if front then -(seg.Size.Z / 2 + 0.05) else 0)
	local depth = if front then 0.1 else seg.Size.Z + 0.1
	return part(Vector3.new(seg.Size.X + 0.05, height, depth), cf, color, Enum.Material.Neon)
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
		glow(tip, "9FD8FF", 1.5, 60, 70, Enum.NormalId.Bottom)
	end
	-- Terrain : 4 projecteurs invisibles au-dessus, presque blancs pour que les balles se voient bien.
	for i = 0, 3 do
		glow(
			emitter(at(math.rad(i * 90 + 45), 28, top + 32)),
			if i % 2 == 0 then "C8F4FF" else "DCC8FF",
			2,
			60,
			110,
			Enum.NormalId.Bottom
		)
	end
	-- Lampadaires en haut de la tribune : mât fin, disque lumineux, cyan et violet en alternance.
	for i = 0, 9 do
		local a = math.rad(i * 36 + 18)
		local color = if i % 2 == 0 then CYAN else VIOLET
		part(Vector3.new(0.6, 10, 0.6), at(a, 72.2, top + 25), "2A3042", Enum.Material.Metal)
		local disc = part(
			Vector3.new(0.4, 3.2, 3.2),
			at(a, 72.2, top + 30.2) * CFrame.Angles(0, 0, math.rad(90)),
			color,
			Enum.Material.Neon,
			Enum.PartType.Cylinder
		)
		glow(disc, color, 1.5, 30)
	end
	-- Projecteurs de la ville qui balaient le ciel (faisceaux sans lumière réelle : légers sur mobile).
	for i = 0, 5 do
		local a = math.rad(i * 60 + 10)
		local base = at(a, 150 + (i % 3) * 45, top - 30).Position
		local sky = at(a + math.rad(25), 260, top + 380).Position
		beam(emitter(CFrame.new(base)), base, sky, 5, 16, if i % 2 == 0 then CYAN else VIOLET, 0.55)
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
	cannons("5A3D2B", Enum.Material.Wood, "8B5A2B", Enum.Material.Wood)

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
	-- Endroits réservés aux pièces fantaisie : aucun arbre tiré au hasard dessus.
	local GIANT = at(math.rad(90), 150, GROUND) -- en face de la salle d'attente
	local PORTAL = at(math.rad(0), 112, GROUND)
	local RING = at(math.rad(180), 118, GROUND)
	local reserved = { { GIANT, 48 }, { PORTAL, 24 }, { RING, 18 } }
	-- Arbres, rochers et champignons autour de la tribune. Positions tirées au hasard (graine fixe : même forêt à
	-- chaque relance), jamais dans la salle d'attente.
	local function spot(minR: number, maxR: number): CFrame?
		for _ = 1, 20 do
			local cf = at(rnd:NextNumber(0, math.pi * 2), rnd:NextNumber(minR, maxR), GROUND)
			local free = not nearLobby(cf)
			for _, r in reserved do
				free = free and (cf.Position - r[1].Position).Magnitude > r[2]
			end
			if free then
				return cf * CFrame.Angles(0, rnd:NextNumber(0, math.pi * 2), 0)
			end
		end
		return nil
	end
	local function glow(p: BasePart, color: string, range: number, brightness: number?)
		local light = Instance.new("PointLight")
		light.Color = Color3.fromHex(color)
		light.Range = range
		light.Brightness = brightness or 1
		light.Parent = p
	end
	-- Étincelles qui flottent dans tout le volume de la pièce (lucioles, poussière de fée).
	local function sparkles(p: BasePart, color: string, rate: number, size: number, speed: number)
		local e = Instance.new("ParticleEmitter")
		e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		e.Color = ColorSequence.new(Color3.fromHex(color))
		e.LightEmission = 1
		e.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(0.5, size),
			NumberSequenceKeypoint.new(1, 0),
		})
		e.Lifetime = NumberRange.new(4, 7)
		e.Rate = rate
		e.Speed = NumberRange.new(speed / 2, speed)
		e.SpreadAngle = Vector2.new(180, 180)
		e.RotSpeed = NumberRange.new(-40, 40)
		e.Shape = Enum.ParticleEmitterShape.Box
		e.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
		e.Parent = p
	end
	local function zone(size: Vector3, cf: CFrame): Part
		local z = part(size, cf, "FFFFFF", Enum.Material.SmoothPlastic)
		z.Transparency = 1
		z.CastShadow = false
		return z
	end
	local crowns = { "3E7A3A", "356B33", "4C8A3F" }
	local caps = { "2FD6C8", "B98CFF", "FF7AD9" } -- turquoise, lilas, rose
	local function mushroom(cf: CFrame, k: number, color: string?)
		local stem = mesh("Forest_MushroomStem", k, cf, nil, true)
		if stem then
			local cap = mesh(
				"Forest_MushroomCap",
				k,
				cf * CFrame.new(0, stem.Size.Y - 0.3 * k, 0),
				color or caps[rnd:NextInteger(1, 3)],
				true
			)
			if cap then
				cap.Material = Enum.Material.Neon
			end
			return cap
		end
		return nil
	end
	local function tree(cf: CFrame, k: number)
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
		return trunk
	end
	for i = 1, 46 do
		local cf = spot(95, 300)
		if cf then
			tree(cf, if i <= 14 then rnd:NextNumber(2.2, 2.8) else rnd:NextNumber(1.4, 2.4)) -- les 14 premiers : grands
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
	-- 4 champignons géants derrière la tribune, avec une lumière de leur couleur.
	for i = 0, 3 do
		local cf = at(math.rad(i * 90 + 45), 100, GROUND)
		if not nearLobby(cf) then
			local color = caps[i % 3 + 1]
			local cap = mushroom(cf, 4.5, color)
			if cap then
				glow(cap, color, 24, 1.2)
			end
		end
	end

	-- Fleurs lumineuses semées dans les sous-bois.
	local petals = { "FF7AD9", "FFD36E", "8FE3FF" }
	for _ = 1, 30 do
		local cf = spot(82, 200)
		if cf then
			local h = rnd:NextNumber(1.5, 3)
			part(Vector3.new(0.25, h, 0.25), cf * CFrame.new(0, h / 2, 0), "4F7A35", Enum.Material.Grass)
			local f = mesh(
				"Forest_Flower",
				rnd:NextNumber(0.9, 1.4),
				cf * CFrame.new(0, h - 0.2, 0),
				petals[rnd:NextInteger(1, 3)],
				true
			)
			if f then
				f.Material = Enum.Material.Neon
			end
		end
	end

	-- Cristaux qui sortent du sol, violets ou bleus (Neon seul, sans lumière : économie sur mobile).
	local gems = { "8E5CFF", "3FB6E0" }
	for i = 1, 12 do
		local cf = spot(85, 240)
		if cf then
			local color = gems[i % 2 + 1]
			local c = mesh("Forest_Crystal", rnd:NextNumber(1.2, 2.6), cf * CFrame.new(0, -0.6, 0), color, true)
			if c then
				c.Material = Enum.Material.Neon
			end
		end
	end
	-- Cristaux qui flottent au-dessus de la tribune (pointe en bas, penchés).
	for i = 0, 6 do
		local a = math.rad(i * 45 + 10)
		local cf = at(a, 92, top + rnd:NextNumber(50, 60))
		if not nearLobby(cf) then
			local color = gems[i % 2 + 1]
			local c = mesh(
				"Forest_Crystal",
				1.3,
				cf * CFrame.Angles(math.pi + rnd:NextNumber(-0.4, 0.4), rnd:NextNumber(0, 6), rnd:NextNumber(-0.4, 0.4)),
				color
			)
			if c then
				c.Material = Enum.Material.Neon
				glow(c, color, 20, 1.5)
			end
			sparkles(zone(Vector3.new(6, 6, 6), cf), color, 2, 0.5, 0.6)
		end
	end

	-- Lanternes suspendues sous les racines du muret.
	for i = 0, 7 do
		local a = math.rad(i * 45 + 22.5)
		local cf = at(a, R + 0.5, top + 15.5)
		part(Vector3.new(0.15, 2.4, 0.15), cf, "3A2A1E", Enum.Material.Wood)
		glow(
			part(
				Vector3.new(1.4, 1.4, 1.4),
				cf * CFrame.new(0, -1.8, 0),
				"FFC857",
				Enum.Material.Neon,
				Enum.PartType.Ball
			),
			"FFC857",
			12,
			0.8
		)
	end

	-- Arbre-maison géant : porte ronde et fenêtres éclairées, couronne de trois feuillages.
	local face = CFrame.lookAt(GIANT.Position, Vector3.new(center.X, GROUND, center.Z))
	local giant = mesh("Forest_TreeTrunk", 4.5, face, "4E3524", true)
	if giant then
		local crown = sources:FindFirstChild("Forest_TreeCrown")
		local h = crown and crown.MeshSize.Y * 3.5 or 0
		for _, c in { { 0, 0.42, 0, "3E7A3A" }, { -22, 0.62, 6, "4C8A3F" }, { 20, 0.58, -8, "356B33" } } do
			mesh("Forest_TreeCrown", 3.5, face * CFrame.new(c[1], giant.Size.Y - h * c[2], c[3]), c[4], true)
		end
		-- La porte et les fenêtres se posent sur l'écorce : rayon lancé vers le tronc (forme exacte du maillage).
		giant.CollisionFidelity = Enum.CollisionFidelity.PreciseConvexDecomposition
		giant.CanQuery = true
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Include
		params.FilterDescendantsInstances = { giant }
		local function bark(y: number, turn: number): CFrame?
			local dir = (face * CFrame.Angles(0, turn, 0)).LookVector
			local from = Vector3.new(GIANT.X, GROUND + y, GIANT.Z) + dir * 60
			local hit = workspace:Raycast(from, -dir * 60, params)
			return hit and CFrame.lookAt(hit.Position, hit.Position + dir) -- face avant (-Z) vers l'extérieur
		end
		local door = bark(4.5, 0)
		if door then
			local lit = "FFB347"
			part(Vector3.new(7.4, 7.6, 1), door * CFrame.new(0, -0.6, 0), "2E2016", Enum.Material.Wood)
			part(
				Vector3.new(1, 7.4, 7.4),
				door * CFrame.new(0, 3, 0) * CFrame.Angles(0, math.pi / 2, 0),
				"2E2016",
				Enum.Material.Wood,
				Enum.PartType.Cylinder
			)
			part(Vector3.new(6, 6.4, 1.2), door * CFrame.new(0, -1.2, 0), lit, Enum.Material.Neon)
			glow(
				part(
					Vector3.new(1.2, 6, 6),
					door * CFrame.new(0, 2, 0) * CFrame.Angles(0, math.pi / 2, 0),
					lit,
					Enum.Material.Neon,
					Enum.PartType.Cylinder
				),
				lit,
				20,
				1.5
			)
			for _, x in { -5, 5 } do
				glow(
					part(
						Vector3.new(1.2, 1.2, 1.2),
						door * CFrame.new(x, 2.5, -1),
						"FFC857",
						Enum.Material.Neon,
						Enum.PartType.Ball
					),
					"FFC857",
					10
				)
			end
		end
		for _, w in { { 30, -0.5 }, { 52, 0.45 }, { 72, -0.15 } } do
			local cf = bark(w[1], w[2])
			if cf then
				local disc = cf * CFrame.Angles(0, math.pi / 2, 0)
				part(Vector3.new(1, 5, 5), disc, "2E2016", Enum.Material.Wood, Enum.PartType.Cylinder)
				glow(
					part(Vector3.new(1.2, 4, 4), disc, "FFD27A", Enum.Material.Neon, Enum.PartType.Cylinder),
					"FFD27A",
					14
				)
				part(Vector3.new(4, 0.35, 1.3), cf, "2E2016", Enum.Material.Wood)
				part(Vector3.new(0.35, 4, 1.3), cf, "2E2016", Enum.Material.Wood)
			end
		end
		giant.CanQuery = false
		giant.CollisionFidelity = Enum.CollisionFidelity.Box
		for i = -2, 2 do
			mushroom(face * CFrame.new(i * 6 + rnd:NextNumber(-1, 1), 0, -18 + math.abs(i) * 3), rnd:NextNumber(1, 1.8))
		end
	end

	-- Portail runique : deux pierres levées, un linteau, un voile violet qui scintille.
	local gate = CFrame.lookAt(PORTAL.Position, Vector3.new(center.X, GROUND, center.Z))
	for _, x in { -7.5, 7.5 } do
		local stone = mesh("Forest_Rock", 1, gate, "6F7468")
		if stone then
			stone.Size = Vector3.new(4.5, 20, 4.5)
			stone.CFrame = gate * CFrame.new(x, 9.5, 0)
		end
		for y = 4, 16, 4 do
			part(Vector3.new(0.7, 1.8, 0.3), gate * CFrame.new(x, y, -2.3), "B98CFF", Enum.Material.Neon)
		end
	end
	local lintel = mesh("Forest_Rock", 1, gate, "6F7468")
	if lintel then
		lintel.Size = Vector3.new(22, 4, 5.5)
		lintel.CFrame = gate * CFrame.new(0, 20.5, 0)
	end
	local veil = part(
		Vector3.new(0.4, 17, 10.5),
		gate * CFrame.new(0, 9.5, 0) * CFrame.Angles(0, math.pi / 2, 0),
		"9B6BFF",
		Enum.Material.Neon,
		Enum.PartType.Cylinder
	)
	veil.Transparency = 0.45
	glow(veil, "9B6BFF", 26, 1.5)
	sparkles(zone(Vector3.new(10, 16, 3), gate * CFrame.new(0, 9.5, 0)), "D8C2FF", 8, 0.6, 1)
	for _, x in { -11, 11 } do
		local c = mesh("Forest_Crystal", 1.6, gate * CFrame.new(x, -0.6, 1) * CFrame.Angles(0, x, 0), "8E5CFF", true)
		if c then
			c.Material = Enum.Material.Neon
		end
	end

	-- Cercle de fées : champignons roses en rond, poussière dorée au milieu.
	for i = 0, 9 do
		local a = i * math.pi / 5
		mushroom(
			RING * CFrame.new(math.cos(a) * 9, 0, math.sin(a) * 9) * CFrame.Angles(0, -a, 0),
			rnd:NextNumber(0.7, 1.1),
			"FF7AD9"
		)
	end
	local dust = zone(Vector3.new(14, 6, 14), RING * CFrame.new(0, 3, 0))
	sparkles(dust, "FFE58A", 6, 0.5, 0.8)
	glow(dust, "FF9AE6", 18, 1)

	-- Îles flottantes au loin, avec un arbre, des champignons et parfois une cascade qui tombe dans le vide.
	local islandSrc = sources:FindFirstChild("Forest_Island")
	if not islandSrc then
		missing["Forest_Island"] = true
	end
	for i, a in { 20, 60, 135, 200, 330 } do
		local w = rnd:NextNumber(30, 44)
		local cf = at(math.rad(a), rnd:NextNumber(190, 230), top + rnd:NextNumber(70, 110))
			* CFrame.Angles(0, rnd:NextNumber(0, 6), 0)
		if islandSrc then
			local rock = mesh("Forest_Island", w / islandSrc.MeshSize.X, cf, nil, true)
			if rock then
				local surface = cf * CFrame.new(0, rock.Size.Y - 0.4, 0)
				part(
					Vector3.new(1, w * 0.85, w * 0.85),
					surface * CFrame.Angles(0, 0, math.pi / 2),
					"4F7A35",
					Enum.Material.Grass,
					Enum.PartType.Cylinder
				)
				tree(surface * CFrame.new(rnd:NextNumber(-3, 3), 0.5, rnd:NextNumber(-3, 3)), rnd:NextNumber(1.1, 1.5))
				mushroom(surface * CFrame.new(w * 0.25, 0.5, -w * 0.1), 1.2)
				if i % 2 == 1 then
					local fall = part(
						Vector3.new(3.5, 50, 0.6),
						surface * CFrame.new(0, -25, w * 0.36),
						"9FE8FF",
						Enum.Material.Neon
					)
					fall.Transparency = 0.4
					sparkles(zone(Vector3.new(4, 40, 2), fall.CFrame), "DFF8FF", 4, 0.8, 2)
				end
			end
		end
	end

	-- Lucioles dans les sous-bois autour de la tribune.
	for _, a in { 20, 100, 160, 220, 340 } do
		sparkles(zone(Vector3.new(70, 24, 70), at(math.rad(a), 110, GROUND + 12)), "E8FF7A", 2.8, 0.45, 1)
	end

	lighting({
		Lighting = {
			ClockTime = 17.8, -- un peu plus tard : les lumières fantaisie ressortent mieux
			Brightness = 1.7,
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

local function gladiator()
	local SAND, STONE, MARBLE, RED, GOLD, PURPLE = "D9B77E", "C9B48E", "E6DDC8", "8E1F1A", "D4A537", "5B2A6E"
	local GROUND = top - 0.3
	local mid = Vector3.new(center.X, top, center.Z)
	-- L'import FBX agrandit tout (cm → studs) : on ramène chaque objet à sa hauteur dans Blender.
	local function fit(name: string, height: number): number
		local src = sources:FindFirstChild(name) :: MeshPart?
		return if src then height / src.MeshSize.Y else 1
	end
	-- Repère tourné vers l'arène à l'angle a : -Z (LookVector) vers le centre, X le long du muret.
	local function facing(a: number, radius: number): CFrame
		return CFrame.lookAt(at(a, radius, top).Position, mid)
	end
	local function fire(parent: BasePart, size: number, light: boolean)
		local f = Instance.new("Fire")
		f.Size = size
		f.Heat = 6
		f.Color = Color3.fromHex("FF8A2B")
		f.SecondaryColor = Color3.fromHex("FFD36B")
		f.Parent = parent
		if light then
			local l = Instance.new("PointLight")
			l.Color = Color3.fromHex("FFA040")
			l.Range = 22
			l.Brightness = 1.4
			l.Parent = parent
		end
	end
	local function brazier(cf: CFrame, light: boolean)
		local b = mesh("Gladiator_Brazier", fit("Gladiator_Brazier", 3.4), cf, nil, true)
		if b then
			b.Material = Enum.Material.Metal
			local flame =
				part(Vector3.new(1, 1, 1), cf * CFrame.new(0, b.Size.Y - 0.2, 0), "000000", Enum.Material.SmoothPlastic)
			flame.Transparency = 1
			fire(flame, 3, light)
		end
	end

	-- Le sable, avec quelques taches plus sombres (le sol reste lisible : les balles se voient bien dessus).
	floor.Color, floor.Material, floor.Reflectance = Color3.fromHex(SAND), Enum.Material.Sand, 0
	for _ = 1, 7 do
		local d = rnd:NextNumber(8, 16)
		local cf = at(rnd:NextNumber(0, math.pi * 2), rnd:NextNumber(0, R - 2 - d / 2), top - 0.03)
		part(
			Vector3.new(0.1, d, d),
			cf * CFrame.Angles(0, 0, math.rad(90)),
			"C9A46B",
			Enum.Material.Sand,
			Enum.PartType.Cylinder
		)
	end
	-- Muret de marbre : chaperon de pierre et bandeau rouge peint côté terrain.
	restyle(arena.Wall, MARBLE, Enum.Material.Marble)
	for _, seg in arena.Wall:GetChildren() do
		part(
			Vector3.new(seg.Size.X + 0.1, 0.6, seg.Size.Z + 0.8),
			seg.CFrame * CFrame.new(0, seg.Size.Y / 2 + 0.3, 0),
			STONE,
			Enum.Material.Limestone
		)
		strip(seg, seg.Size.Y / 2 - 2.2, 1.4, true, RED).Material = Enum.Material.SmoothPlastic
	end
	restyle(arena.Tribune, STONE, Enum.Material.Limestone)
	restyle(arena.Tribune.Seats, MARBLE, Enum.Material.Marble)
	cannons("5A3D2B", Enum.Material.WoodPlanks, "A8742F", Enum.Material.Metal)
	part(
		Vector3.new(2, 240, 240),
		CFrame.new(center.X, GROUND - 1, center.Z) * CFrame.Angles(0, 0, math.rad(90)),
		"CFAE78",
		Enum.Material.Sand,
		Enum.PartType.Cylinder
	)

	-- Le Colisée : 6 secteurs de 60° par maillage. Centre et largeur affichés par decor.py (x, y, z Blender ;
	-- z = hauteur au-dessus du sol). L'import 3D de Studio retourne les maillages en miroir sur X (l'extérieur passe
	-- à l'intérieur) : chaque secteur est donc tourné d'un demi-tour, ce qui le remet à l'endroit. Le centre reste en
	-- (x, z, -y) : mesuré sur le public, qui n'est pas symétrique (sinon il déborde au-dessus des arches).
	local sectors = {
		{ "Gladiator_Facade", 107.99, -0.49, 36.5, 20.03, Enum.Material.Limestone, true },
		{ "Gladiator_Shadow", 100.07, 0, 30.5, 33.85, Enum.Material.SmoothPlastic, false },
		{ "Gladiator_Cavea", 89.04, 0, 36.1, 49.91, Enum.Material.Limestone, true },
		{ "Gladiator_VelariumCream", 97.59, -5.39, 67.12, 35.83, Enum.Material.Fabric, true },
		{ "Gladiator_VelariumRed", 97.59, 5.39, 67.12, 35.83, Enum.Material.Fabric, true },
		{ "Gladiator_CrowdWhite", 91.27, -0.11, 38.19, 44.46, Enum.Material.Fabric, false },
		{ "Gladiator_CrowdRed", 97.52, -2.37, 45.55, 31.13, Enum.Material.Fabric, false },
		{ "Gladiator_CrowdBlue", 97.21, 0.96, 45.56, 28.58, Enum.Material.Fabric, false },
		{ "Gladiator_CrowdHeads", 91.34, 0.42, 39.9, 44.22, Enum.Material.SmoothPlastic, false },
	}
	for _, s in sectors do
		local name, x, y, z, width, material, shadow = table.unpack(s)
		local src = sources:FindFirstChild(name) :: MeshPart?
		if not src then
			missing[name] = true
			continue
		end
		for k = 0, 5 do
			local cf = CFrame.new(center.X, top, center.Z)
				* CFrame.Angles(0, k * math.pi / 3, 0)
				* CFrame.new(x, z, -y)
				* CFrame.Angles(0, math.pi, 0)
			local m = mesh(name, width / src.MeshSize.X, cf)
			if m then
				m.Material, m.CastShadow = material, shadow
			end
		end
	end

	-- Entre les canons (tous les 45°) : 2 portes de bois face à face, ailleurs 2 boucliers et un brasero.
	for i = 0, 7 do
		local a = math.rad(i * 45 + 22.5)
		local g = facing(a, R)
		if i % 4 == 0 then
			part(Vector3.new(9, 9, 0.4), g * CFrame.new(0, 4.5, -0.2), "4A3020", Enum.Material.WoodPlanks)
			for _, y in { 2.2, 6.8 } do
				part(Vector3.new(9, 0.45, 0.2), g * CFrame.new(0, y, -0.5), "3A3633", Enum.Material.Metal)
			end
			for _, x in { -5.1, 5.1 } do
				part(Vector3.new(1.2, 10.5, 0.9), g * CFrame.new(x, 5.25, -0.4), STONE, Enum.Material.Limestone)
			end
			part(Vector3.new(11.4, 1.5, 0.9), g * CFrame.new(0, 11.25, -0.4), STONE, Enum.Material.Limestone)
		else
			for _, x in { -5, 5 } do
				local shield = mesh(
					"Gladiator_Scutum",
					fit("Gladiator_Scutum", 5.4),
					g * CFrame.new(x, 3.5, -0.45) * CFrame.Angles(0, math.pi, 0),
					nil,
					true
				)
				if shield then
					shield.Material = Enum.Material.SmoothPlastic
					part(
						Vector3.new(1.1, 1.1, 1.1),
						g * CFrame.new(x, 6.2, -1.05),
						GOLD,
						Enum.Material.Metal,
						Enum.PartType.Ball
					)
				end
			end
			brazier(g * CFrame.new(0, 12.6, 0.5), i % 2 == 0)
		end
	end

	-- Loge de l'empereur, à l'opposé de la salle d'attente : estrade, colonnes, toit, trône, deux braseros.
	local box = facing(math.rad(90), 80.5)
	part(Vector3.new(26, 10, 11), box * CFrame.new(0, 25, 0), MARBLE, Enum.Material.Marble)
	part(Vector3.new(22, 5.6, 0.2), box * CFrame.new(0, 26.4, -5.6), RED, Enum.Material.Fabric)
	for _, y in { 23.4, 29.4 } do
		part(Vector3.new(22.4, 0.4, 0.3), box * CFrame.new(0, y, -5.65), GOLD, Enum.Material.Metal)
	end
	part(Vector3.new(26, 2.2, 0.8), box * CFrame.new(0, 31.1, -5.1), MARBLE, Enum.Material.Marble)
	for _, x in { -11.5, 11.5 } do
		for _, z in { -4, 4.2 } do
			local c = mesh("Gladiator_Column", fit("Gladiator_Column", 12), box * CFrame.new(x, 30, z), nil, true)
			if c then
				c.Material = Enum.Material.Marble
			end
		end
	end
	part(Vector3.new(27, 1.2, 11.5), box * CFrame.new(0, 42.6, 0), MARBLE, Enum.Material.Marble)
	part(Vector3.new(27.6, 0.6, 12.2), box * CFrame.new(0, 43.5, 0), PURPLE, Enum.Material.Fabric)
	part(Vector3.new(27.2, 0.5, 0.3), box * CFrame.new(0, 41.8, -5.8), GOLD, Enum.Material.Metal)
	part(Vector3.new(10, 10, 0.2), box * CFrame.new(0, 36, 5.4), PURPLE, Enum.Material.Fabric)
	part(Vector3.new(3.6, 1.6, 3), box * CFrame.new(0, 30.8, 3), GOLD, Enum.Material.Metal)
	part(Vector3.new(3.6, 5, 0.6), box * CFrame.new(0, 33.1, 4.3), GOLD, Enum.Material.Metal)
	part(Vector3.new(3.2, 0.3, 2.6), box * CFrame.new(0, 31.75, 3), PURPLE, Enum.Material.Fabric)
	for _, x in { -12, 12 } do
		brazier(box * CFrame.new(x, 32.2, -4.6), true)
	end

	-- 12 bannières SPQR sur le haut des gradins, face à l'arène.
	for i = 0, 11 do
		local g = facing(math.rad(i * 30 + 15), 113.7)
		local banner = part(Vector3.new(7, 11, 0.2), g * CFrame.new(0, 60.5, 0), RED, Enum.Material.Fabric)
		part(Vector3.new(8, 0.4, 0.4), g * CFrame.new(0, 66.2, 0), GOLD, Enum.Material.Metal)
		part(Vector3.new(7, 0.5, 0.3), g * CFrame.new(0, 54.8, 0), GOLD, Enum.Material.Metal)
		local gui = Instance.new("SurfaceGui")
		gui.Face = Enum.NormalId.Front
		gui.PixelsPerStud = 20
		gui.LightInfluence = 1
		gui.Parent = banner
		local label = Instance.new("TextLabel")
		label.BackgroundTransparency = 1
		label.Size = UDim2.fromScale(1, 0.4)
		label.Position = UDim2.fromScale(0, 0.3)
		label.Text = "SPQR"
		label.Font = Enum.Font.Bodoni
		label.TextScaled = true
		label.TextColor3 = Color3.fromHex(GOLD)
		label.Parent = gui
	end

	-- Pétales de roses qui tombent sur le terrain et poussière dorée dans la lumière (peu de particules : mobile).
	local function emitter(size: Vector3, y: number, props: { [string]: any })
		local zone = part(size, CFrame.new(center.X, top + y, center.Z), "000000", Enum.Material.SmoothPlastic)
		zone.Transparency = 1
		local e = Instance.new("ParticleEmitter")
		e.Shape = Enum.ParticleEmitterShape.Box
		e.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
		for k, v in props do
			(e :: any)[k] = v
		end
		e.Parent = zone
	end
	emitter(Vector3.new(100, 2, 100), 45, {
		Rate = 4,
		Lifetime = NumberRange.new(14, 18),
		Speed = NumberRange.new(2.5, 3.5),
		EmissionDirection = Enum.NormalId.Bottom,
		SpreadAngle = Vector2.new(25, 25),
		Size = NumberSequence.new(0.35),
		Color = ColorSequence.new(Color3.fromHex("B0202A")),
		Rotation = NumberRange.new(0, 360),
		RotSpeed = NumberRange.new(-120, 120),
	})
	emitter(Vector3.new(110, 30, 110), 15, {
		Rate = 6,
		Lifetime = NumberRange.new(8, 10),
		Speed = NumberRange.new(0.2, 0.5),
		SpreadAngle = Vector2.new(180, 180),
		Size = NumberSequence.new(0.15),
		Color = ColorSequence.new(Color3.fromHex("FFE2A8")),
		LightEmission = 0.6,
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.5, 0.4),
			NumberSequenceKeypoint.new(1, 1),
		}),
	})

	-- Fin d'après-midi à Rome : soleil bas et doré, air poussiéreux, image un peu chaude (effet film).
	local grade = Lighting:FindFirstChildOfClass("ColorCorrectionEffect") or Instance.new("ColorCorrectionEffect")
	grade.Name = "ColorCorrection"
	grade.TintColor = Color3.fromRGB(255, 238, 215)
	grade.Contrast = 0.08
	grade.Saturation = 0.05
	grade.Parent = Lighting
	lighting({
		Lighting = {
			ClockTime = 16.6,
			GeographicLatitude = 41.9,
			Brightness = 2.6,
			Ambient = Color3.fromRGB(95, 75, 55),
			OutdoorAmbient = Color3.fromRGB(150, 120, 90),
			EnvironmentDiffuseScale = 0.6,
			EnvironmentSpecularScale = 0.3,
		},
		Effects = {
			Atmosphere = {
				Density = 0.2,
				Offset = 0.15,
				Color = Color3.fromHex("E9C9A0"),
				Decay = Color3.fromHex("B27A4E"),
				Glare = 0.5,
				Haze = 0.8,
			},
			Bloom = { Enabled = true, Intensity = 0.5, Size = 24, Threshold = 1.4 },
			SunRays = { Enabled = true, Intensity = 0.1, Spread = 0.7 },
			Sky = { StarCount = 0, CelestialBodiesShown = true },
		},
	})
end

-- Stade de nuit. Les 4 mâts (Pole1..4) sont faits à la main : on refait leur tête (cadre et 6 lampes) et on ajoute
-- la lumière. Une SpotLight porte à 60 studs au plus : sa source est posée sur le faisceau, à 35 % vers le
-- centre, grand angle (160°) : tout le terrain est couvert. Une lumière au-dessus du centre complète.
local function sport()
	local WHITE = "F4F8FF"
	local target = Vector3.new(center.X, top, center.Z)
	for i = 1, 4 do
		for _, name in { "LampHead", "Lamp" } do
			local o = arena.Decor:FindFirstChild(name .. i)
			if o then
				o:Destroy()
			end
		end
		local pole = arena.Decor:FindFirstChild("Pole" .. i) :: BasePart?
		if pole then
			local length = math.max(pole.Size.X, pole.Size.Y, pole.Size.Z)
			local head = pole.Position + Vector3.new(0, length / 2 + 4, 0)
			local cf = CFrame.lookAt(head, target)
			part(Vector3.new(1.5, 4, 1.5), CFrame.new(head - Vector3.new(0, 2, 0)), "2B2D33", Enum.Material.Metal)
			part(Vector3.new(13, 9, 1.2), cf, "2B2D33", Enum.Material.Metal)
			for x = -1, 1 do
				for y = -0.5, 0.5 do
					part(Vector3.new(3.6, 3.6, 0.3), cf * CFrame.new(x * 4.1, y * 4.1, -0.7), WHITE, Enum.Material.Neon)
				end
			end
			local src = emitter(CFrame.lookAt(head:Lerp(target, 0.35), target))
			glow(src, WHITE, 3, 60, 160)
			beam(src, head, target, 10, 40, WHITE, 0.88)
		end
	end
	glow(emitter(CFrame.new(target + Vector3.new(0, 40, 0))), WHITE, 2, 60, 150, Enum.NormalId.Bottom)
	-- Le tableau d'affichage reste lisible dans le noir.
	local board = arena.Decor:FindFirstChild("Scoreboard")
	local gui = board and board:FindFirstChildOfClass("SurfaceGui")
	if gui then
		gui.LightInfluence = 0
		gui.Brightness = 1.5
	end
	lighting({
		Lighting = {
			ClockTime = 22,
			Brightness = 1,
			Ambient = Color3.fromRGB(35, 40, 60),
			OutdoorAmbient = Color3.fromRGB(55, 65, 95),
			EnvironmentDiffuseScale = 0.2,
			EnvironmentSpecularScale = 0.5,
		},
		Effects = {
			Atmosphere = {
				Density = 0.3,
				Offset = 0.05,
				Color = Color3.fromHex("1E2740"),
				Decay = Color3.fromHex("0B1020"),
				Glare = 0,
				Haze = 1.2,
			},
			Bloom = { Enabled = true, Intensity = 0.7, Size = 30, Threshold = 1.3 },
			SunRays = { Enabled = false },
			Sky = { StarCount = 3000, CelestialBodiesShown = true },
		},
	})
end

arena:SetAttribute("Theme", THEME)
if THEME == "Sport" then
	sport()
elseif THEME == "Neon" then
	neon()
elseif THEME == "Forest" then
	forest()
elseif THEME == "Gladiator" then
	gladiator()
else
	error("THEME doit valoir Sport, Neon, Forest ou Gladiator")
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
	warn(
		"Maillages introuvables (faire File › Import 3D de blender/decor.fbx ou gladiator.fbx) : "
			.. table.concat(names, ", ")
	)
end
