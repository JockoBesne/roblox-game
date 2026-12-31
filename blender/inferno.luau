-- Habillage de l'arène Inferno : cratère de volcan plein de lave, vampire géant en pose « 6-7 », crânes,
-- zombies, chauves-souris, braises et cendres. À coller dans la barre de commande de Studio (View › Command Bar).
-- 1. Ouvrir src/arenes/Inferno.rbxl (copie de Sportif.rbxl).
-- 2. File › Import 3D de blender/inferno.fbx (fabriqué par blender/inferno.py) puis de blender/objets_Inferno.fbx
--    (blender/objets.py), sans rien changer aux options.
-- 3. Coller tout le script, Entrée. Relançable : il refait Arena.Decor à chaque fois.
-- 4. Relancer ensuite blender/inferno_volcan.luau : ce script efface Decor.Volcan et remet l'ancienne montagne.
-- Ne touche pas aux objets du contrat (Floor, Wall, Cannons, SpawnPoints, Tribune, FieldBarrier) sauf leur couleur
-- et leur matière, ni à la lampe des canons (colorée par le code), ni au Lobby.
local THEME = "Inferno"

local ServerStorage = game:GetService("ServerStorage")
local Lighting = game:GetService("Lighting")
local arena = workspace.Arena
local floor = arena.Floor
local center = floor.Position
local thick = math.min(floor.Size.X, floor.Size.Y, floor.Size.Z)
local top = center.Y + thick / 2 -- dessus du sol jouable
local R = math.max(floor.Size.X, floor.Size.Y, floor.Size.Z) / 2
local mid = Vector3.new(center.X, top, center.Z)
local rnd = Random.new(13)
local LAVA_Y = top - 6 -- surface de la mer de lave
local CYL = CFrame.Angles(0, 0, math.rad(90)) -- un cylindre Roblox est couché sur X

-- Maillages importés d'inferno.fbx : rangés une fois pour toutes dans ServerStorage.DecorSources.
local sources = ServerStorage:FindFirstChild("DecorSources") or Instance.new("Folder")
sources.Name = "DecorSources"
sources.Parent = ServerStorage
for _, d in workspace:GetDescendants() do
	if d:IsA("MeshPart") and d.Name:match("^Inferno_") and not d:IsDescendantOf(arena) then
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

local function hidden(cf: CFrame): Part
	local p = part(Vector3.one, cf, "000000", Enum.Material.SmoothPlastic)
	p.Transparency = 1
	p.CastShadow = false
	return p
end

local function restyle(container: Instance, color: string, material: Enum.Material)
	for _, p in container:GetDescendants() do
		if p:IsA("BasePart") and p.Transparency < 1 then
			p.Color = Color3.fromHex(color)
			p.Material = material
		end
	end
end

local function at(angle: number, radius: number, y: number): Vector3
	return Vector3.new(center.X + math.cos(angle) * radius, y, center.Z + math.sin(angle) * radius)
end

-- Bord du cratère (rayon 150, décalé de 25 vers le vampire : OFF dans inferno.py), mesuré depuis le centre de l'arène.
local function rimDist(angle: number): number
	local b = 25 * math.sin(angle)
	return b + math.sqrt(b * b - 25 * 25 + 150 * 150)
end

-- Repère d'un objet de Blender posé en pos et tourné vers target : le visage (-Y dans Blender) regarde target.
local function facing(pos: Vector3, target: Vector3): CFrame
	return CFrame.lookAt(pos, Vector3.new(target.X, pos.Y, target.Z)) * CFrame.Angles(0, math.pi, 0)
end

-- Pose les pièces d'un groupe de Blender dans le repère frame, agrandies × scale. Chaque pièce :
-- { nom, centre x, y, z, taille x, y, z } tels qu'affichés par inferno.py (lignes PIECE). Un point (x, y, z) de
-- Blender est en (x, z, -y) dans frame ; l'import 3D de Studio retourne les maillages, d'où le demi-tour (comme
-- pour le Colisée de l'arène Gladiateur).
local missing = {}
local function group(frame: CFrame, scale: number, pieces: { { any } }): { [string]: MeshPart }
	local out = {}
	for _, p in pieces do
		local name, x, y, z, sx, sy, sz = table.unpack(p)
		local src = sources:FindFirstChild("Inferno_" .. name) :: MeshPart?
		if not src then
			missing["Inferno_" .. name] = true
			continue
		end
		local m = src:Clone()
		m:ClearAllChildren()
		local ms = m.MeshSize
		m.Size = ms * (scale * math.max(sx, sy, sz) / math.max(ms.X, ms.Y, ms.Z))
		m.CFrame = frame * CFrame.new(x * scale, z * scale, -y * scale) * CFrame.Angles(0, math.pi, 0)
		m.CollisionFidelity = Enum.CollisionFidelity.Box
		setDeco(m)
		out[name] = m
	end
	return out
end

-- Point (x, y, z) de Blender, dans le monde.
local function point(frame: CFrame, scale: number, x: number, y: number, z: number): Vector3
	return (frame * CFrame.new(x * scale, z * scale, -y * scale)).Position
end

local function fire(parent: BasePart, size: number, light: number?, bright: number?)
	local f = Instance.new("Fire")
	f.Size = size
	f.Heat = 9
	f.Color = Color3.fromHex("FF5A14")
	f.SecondaryColor = Color3.fromHex("FFC04A")
	f.Parent = parent
	if light then
		local l = Instance.new("PointLight")
		l.Color = Color3.fromHex("FF7A2A")
		l.Range = light
		l.Brightness = bright or 2
		l.Parent = parent
	end
end

local function particles(parent: BasePart, props: { [string]: any })
	local e = Instance.new("ParticleEmitter")
	for k, v in props do
		(e :: any)[k] = v
	end
	e.Parent = parent
	return e
end

local BASALT, OBSIDIAN, EMBER = "2A2424", "17121A", "FF5A14"

-- Terrain : dalles de basalte en relief, fendues de vraies fissures de lave (le sol reste calme pour bien voir les
-- balles). Le Floor garde sa collision et sa taille (contrat) mais devient invisible : les dalles le remplacent à
-- l'écran, leur dessus reste à moins de 0,1 stud du sol jouable.
floor.Color, floor.Material, floor.Reflectance = Color3.fromHex("3A3232"), Enum.Material.Basalt, 0
floor.Transparency, floor.CastShadow = 1, false
local ground = group(CFrame.new(mid), 1, {
	{ "FloorStone", 0.14, 0.49, -0.11, 122.12, 123.1, 0.36 },
	{ "FloorScorch", 1.19, 0.24, -0.17, 119.03, 122.05, 0.46 },
	{ "FloorHot", 3.46, 0.36, -0.38, 110.53, 120.92, 0.24 },
	{ "FloorCracks", 3.81, 0.28, -0.42, 114.32, 122.22, 0.04 },
})
for name, look in
	{
		FloorStone = { "3A3232", Enum.Material.Basalt },
		FloorScorch = { "241C1C", Enum.Material.Basalt },
		FloorHot = { "C8400F", Enum.Material.Neon },
		FloorCracks = { "FF5A14", Enum.Material.Neon },
	}
do
	local m = ground[name]
	if m then
		m.Color, m.Material, m.Reflectance = Color3.fromHex(look[1]), look[2], 0
		m.CastShadow = name == "FloorStone" or name == "FloorScorch"
	end
end

-- Muret d'obsidienne, liseré de lave sur le dessus ; gradins de basalte, sièges rouge sombre ; canons de fer noir.
restyle(arena.Wall, OBSIDIAN, Enum.Material.Basalt)
for _, seg in arena.Wall:GetChildren() do
	if seg:IsA("BasePart") then
		part(
			Vector3.new(seg.Size.X + 0.05, 0.3, seg.Size.Z + 0.1),
			seg.CFrame * CFrame.new(0, seg.Size.Y / 2 + 0.15, 0),
			EMBER,
			Enum.Material.Neon
		)
	end
end
restyle(arena.Tribune, BASALT, Enum.Material.Basalt)
restyle(arena.Tribune.Seats, "4A0E12", Enum.Material.SmoothPlastic)
for _, c in arena.Cannons:GetChildren() do
	local base, barrel = c:FindFirstChild("Base"), c:FindFirstChild("Barrel")
	if base and base:IsA("BasePart") then
		base.Color, base.Material = Color3.fromHex("201A1A"), Enum.Material.Basalt
	end
	if barrel and barrel:IsA("BasePart") then
		barrel.Color, barrel.Material = Color3.fromHex("2E2626"), Enum.Material.CorrodedMetal
	end
end

-- L'île de basalte sous l'arène (son bord dépasse des gradins), et le lac de lave du cratère tout autour.
part(
	Vector3.new(40, 168, 168),
	CFrame.new(center.X, top - 1.05 - 20, center.Z) * CYL,
	BASALT,
	Enum.Material.Basalt,
	Enum.PartType.Cylinder
)
part(
	Vector3.new(2, 310, 310),
	CFrame.new(center.X, LAVA_Y - 1, center.Z + 25) * CYL, -- cratère décalé de 25 vers le vampire (OFF, inferno.py)
	"FF5A14", -- lave en fusion : elle brille dans les fissures de la croûte (LavaCrust, plus bas)
	Enum.Material.Neon,
	Enum.PartType.Cylinder
).CastShadow =
	false

-- Entre les canons (tous les 36°, à partir de +X) : crânes et braseros en alternance sur le muret.
for i = 0, 9 do
	local a = math.rad(i * 36 + 18)
	local pos = at(a, R + 0.5, top + 12)
	if i % 2 == 0 then
		group(facing(pos, mid), 0.65, {
			{ "Skulls", 0.07, 0.62, 2.05, 6.22, 3.69, 4.09 },
			{ "SkullHoles", 0.2, -0.37, 1.99, 4.41, 1.68, 2.84 },
		})
	else
		local bowl = part(
			Vector3.new(1.6, 2.6, 2.6),
			CFrame.new(pos + Vector3.new(0, 0.8, 0)) * CYL,
			"1A1414",
			Enum.Material.CorrodedMetal,
			Enum.PartType.Cylinder
		)
		fire(bowl, 4, if i % 4 == 1 then 24 else nil)
	end
end

-- Salle d'attente : rien de géant devant elle (on garde la vue sur l'arène).
local lobbyCf, lobbySize = workspace.Lobby:GetBoundingBox()
local function nearLobby(p: Vector3): boolean
	local q = lobbyCf:PointToObjectSpace(p)
	return math.abs(q.X) < lobbySize.X / 2 + 20 and math.abs(q.Z) < lobbySize.Z / 2 + 20
end

-- Zombies géants qui sortent de la lave derrière la tribune, bras tendu vers l'arène : assez grands pour dépasser
-- la tribune, vus depuis le terrain et depuis les gradins d'en face. Pas devant le vampire (60° à 120°).
local hands = {} -- main levée de chaque zombie : une cage y pend au bout d'une chaîne
for _, deg in { 12, 45, 145, 178, 215, 250, 292, 328 } do
	local pos = at(math.rad(deg + rnd:NextNumber(-5, 5)), rnd:NextNumber(94, 104), LAVA_Y - 1)
	if nearLobby(pos) then
		continue
	end
	local frame = facing(pos, mid) * CFrame.Angles(0, math.rad(rnd:NextNumber(-20, 20)), 0)
	local zs = rnd:NextNumber(6.5, 7.5)
	local z = group(frame, zs, {
		{ "ZombieSkin", 0.08, -1.38, 3.36, 4.7, 2.32, 6.89 },
		{ "ZombieCloth", -0.01, -0.27, 1.8, 3.98, 2.01, 4.64 },
	})
	table.insert(hands, point(frame, zs, -1.9, -2.05, 6.05))
	if z.ZombieSkin then
		z.ZombieSkin.Material, z.ZombieSkin.CastShadow = Enum.Material.SmoothPlastic, false
		z.ZombieSkin.Color = Color3.fromHex("8DB06E")
	end
	if z.ZombieCloth then
		z.ZombieCloth.Material, z.ZombieCloth.CastShadow = Enum.Material.Fabric, false
	end
end

-- Aiguilles de roche qui sortent de la lave.
for i = 0, 7 do
	local a = math.rad(i * 45 + rnd:NextNumber(5, 40))
	local pos = at(a, rnd:NextNumber(100, rimDist(a) - 22), LAVA_Y)
	if not nearLobby(pos) then
		local s = group(facing(pos, mid), rnd:NextNumber(4, 7), { { "Spire", 0.02, -0.0, 3.32, 1.46, 1.4, 6.65 } })
		if s.Spire then
			s.Spire.Material = Enum.Material.Basalt
		end
	end
end

-- Le vampire géant, face à la salle d'attente de l'autre côté, enfoncé dans la lave jusqu'à la taille.
local V = 1.6
local vFrame = facing(at(math.rad(90), 138, LAVA_Y), mid)
local v = group(vFrame, V, {
	{ "VampireBody", 0.0, -1.42, 22.5, 50.77, 19.05, 51.0 },
	{ "VampireHead", 0.0, -1.66, 50.7, 26.2, 16.69, 19.8 },
	{ "VampireDark", 0.0, -1.79, 29.07, 34.81, 17.93, 64.21 },
	{ "VampireShadow", 0.0, -5.17, 34.35, 22.1, 12.17, 47.39 },
	{ "VampireShade", -0.04, -7.78, 47.34, 8.0, 2.27, 11.42 },
	{ "VampireEyes", 0.0, -6.88, 51.9, 8.37, 1.19, 1.11 },
	{ "VampireFangs", 0.0, -8.9, 44.6, 3.57, 1.15, 2.39 },
	{ "VampireVeins", 0.09, -9.48, 21.06, 11.74, 4.23, 20.4 },
	{ "VampireHorns", 0.0, 0.96, 51.92, 51.0, 15.47, 40.76 },
	{ "VampireCape", 0.87, 7.49, 34.4, 56.46, 16.39, 70.81 },
	{ "VampireLining", 0.86, 2.25, 34.4, 55.72, 26.48, 70.81 },
	{ "VampireWings", 0.0, 16.71, 44.0, 124.0, 10.98, 64.0 },
	{ "VampireArmL", -26.78, -14.26, 31.25, 16.95, 25.9, 17.89 },
	{ "VampireArmR", 26.77, -14.26, 24.13, 16.94, 25.9, 11.12 },
})
local looks = {
	VampireBody = { "BDB5C2", Enum.Material.SmoothPlastic },
	VampireHead = { "BDB5C2", Enum.Material.SmoothPlastic },
	VampireArmL = { "BDB5C2", Enum.Material.SmoothPlastic },
	VampireArmR = { "BDB5C2", Enum.Material.SmoothPlastic },
	VampireDark = { "120A0E", Enum.Material.SmoothPlastic },
	VampireShadow = { "7D7390", Enum.Material.SmoothPlastic }, -- ombre moyenne
	VampireShade = { "4A2238", Enum.Material.SmoothPlastic },
	VampireVeins = { "FF5A14", Enum.Material.Neon },
	VampireEyes = { "FF2020", Enum.Material.Neon },
	VampireFangs = { "E8DFC8", Enum.Material.SmoothPlastic },
	VampireHorns = { "2B2322", Enum.Material.Basalt },
	VampireCape = { "1A1216", Enum.Material.Fabric },
	VampireLining = { "8E0E1E", Enum.Material.Fabric },
	VampireWings = { "2A1219", Enum.Material.SmoothPlastic },
}
for name, look in looks do
	local m = v[name]
	if m then
		m.Color, m.Material = Color3.fromHex(look[1]), look[2]
		m.CastShadow = false -- géant lointain : pas d'ombre sur l'arène
	end
end
if v.VampireEyes then
	local glow = Instance.new("PointLight")
	glow.Color, glow.Range, glow.Brightness = Color3.fromHex("FF2020"), 16, 1 -- lueur sur le visage seulement
	glow.Parent = v.VampireEyes
end
-- Reflet orangé de la lave qui éclaire le visage par en dessous (sinon il est noyé dans la nuit).
local under = Instance.new("PointLight")
under.Color, under.Range, under.Brightness, under.Shadows = Color3.fromHex("FF8A3A"), 50, 0.6, false
under.Parent = hidden(CFrame.new(point(vFrame, V, 0, -28, 36)))
-- Lumière froide de face, douce : sans elle l'ambiance rouge rend la peau rosée ; trop forte, elle écrase les
-- ombres peintes (pièce VampireShadow) et le vampire redevient plat.
-- Portée max 60 : placée assez près pour toucher la tête et les deux avant-bras.
local key = Instance.new("SpotLight")
key.Color, key.Brightness, key.Range, key.Angle, key.Shadows = Color3.fromHex("C8CCFF"), 0.7, 60, 100, false
key.Parent = hidden(CFrame.lookAt(point(vFrame, V, 0, -25, 41.25), point(vFrame, V, 0, -8, 36)))
key.Parent.Name = "VampireKeyLight"
-- Coudes : point de pivot pour l'animation « 6-7 » à venir (les avant-bras montent et descendent).
for _, side in { { "VampireArmL", -22, -5, 26 }, { "VampireArmR", 22, -5, 26 } } do
	local arm = v[side[1]]
	if arm then
		local e = Instance.new("Attachment")
		e.Name = "Elbow"
		e.Parent = arm
		e.WorldPosition = point(vFrame, V, side[2], side[3], side[4])
	end
end
-- Boules de feu au-dessus des paumes, et médaillon rouge sur la poitrine.
for _, palm in { { -30.55, -19.75, 38.7 }, { 30.55, -19.75, 21.7 } } do
	local p = point(vFrame, V, palm[1], palm[2], palm[3] + 4)
	local ball = part(Vector3.one * 5 * V, CFrame.new(p), "FF7A1A", Enum.Material.Neon, Enum.PartType.Ball)
	ball.Transparency = 0.15
	fire(ball, 18, 16, 0.4) -- lumière courte et faible : elle chauffe les paumes, pas tout l'avant-bras
end
part(Vector3.one * 2.4 * V, CFrame.new(point(vFrame, V, 0, -9.3, 33)), "C80A1E", Enum.Material.Neon, Enum.PartType.Ball)

-- Lune de sang géante derrière le vampire : ses ailes sombres se découpent dessus, vues du terrain et des gradins
-- (centre calé entre la ligne de vue du milieu du terrain et celle des gradins d'en face). Elle sort de la lave.
local moonPos = point(vFrame, 1, 0, 175, 121)
part(Vector3.one * 280, CFrame.new(moonPos), "8C1A0E", Enum.Material.Neon, Enum.PartType.Ball)
part(Vector3.one * 350, CFrame.new(moonPos), "6A0C08", Enum.Material.Neon, Enum.PartType.Ball).Transparency = 0.85

-- Chauves-souris immobiles : en nuée autour de la tête du vampire, quelques-unes au-dessus de l'arène.
local head = point(vFrame, V, 0, 0, 58)
for i = 1, 16 do
	local pos = if i <= 10
		then head + Vector3.new(rnd:NextNumber(-60, 60), rnd:NextNumber(-10, 45), rnd:NextNumber(-25, 25))
		else at(rnd:NextNumber(0, math.pi * 2), rnd:NextNumber(30, 70), top + rnd:NextNumber(40, 60))
	local frame = CFrame.new(pos)
		* CFrame.Angles(0, rnd:NextNumber(0, math.pi * 2), 0)
		* CFrame.Angles(math.rad(rnd:NextNumber(-15, 15)), 0, math.rad(rnd:NextNumber(-25, 25)))
	local b = group(frame, rnd:NextNumber(1.5, 2.5), { { "Bat", -0.0, -0.02, 1.15, 4.2, 1.03, 2.3 } })
	if b.Bat then
		b.Bat.Material, b.Bat.CastShadow = Enum.Material.SmoothPlastic, false
	end
end

-- Le grand volcan : l'arène et le vampire sont dans son cratère plein de lave. Crête basse et quelques rochers, brèches
-- par où la lave déborde ; les coulées partent de l'île de l'arène et du vampire et dévalent 400 studs de pente.
local DROP = 400
local mount = group(CFrame.new(center.X, LAVA_Y, center.Z), 1, {
	{ "Mountain", 0.0, 0.0, -198.43, 2000.0, 2000.0, 412.94 },
	{ "MountainLava", -35.05, 0.0, -197.85, 1669.6, 1805.6, 406.11 },
	{ "LavaCrust", -0.37, -25.11, 0.64, 292.66, 292.84, 0.83 },
	{ "LavaCrustHot", -0.38, -25.02, 0.33, 294.15, 294.15, 0.54 },
})
if mount.Mountain then
	mount.Mountain.Material, mount.Mountain.CastShadow = Enum.Material.Basalt, false
	mount.Mountain.Color = Color3.fromHex("2A2020")
end
if mount.MountainLava then
	mount.MountainLava.Material, mount.MountainLava.CastShadow = Enum.Material.Neon, false
	mount.MountainLava.Color = Color3.fromHex("FF6A1A")
end
if mount.LavaCrust then -- plaques de roche refroidie qui flottent sur la lave du cratère
	mount.LavaCrust.Material, mount.LavaCrust.CastShadow = Enum.Material.Basalt, false
	mount.LavaCrust.Color = Color3.fromHex("1E1614")
end
if mount.LavaCrustHot then -- bord encore chaud des plaques : rougeoie entre la croûte et la lave
	mount.LavaCrustHot.Material, mount.LavaCrustHot.CastShadow = Enum.Material.Neon, false
	mount.LavaCrustHot.Color = Color3.fromHex("8C2A0A")
end

-- Un petit volcan dans la plaine, en contrebas, cratère qui fume ; trois jets de feu qui jaillissent de la lave.
local VOL = 4.6
local vol = group(facing(at(math.rad(210), 820, LAVA_Y - DROP), mid), VOL, {
	{ "Volcano", 0.0, -0.08, 19.0, 100.0, 100.09, 38.0 },
	{ "VolcanoLava", 2.91, 3.97, 20.68, 75.67, 91.6, 38.51 },
})
if vol.Volcano then
	vol.Volcano.Material, vol.Volcano.CastShadow = Enum.Material.Basalt, false
end
if vol.VolcanoLava then
	vol.VolcanoLava.Material, vol.VolcanoLava.CastShadow = Enum.Material.Neon, false
	vol.VolcanoLava.Color = Color3.fromHex("FF5A14")
end
local crater = hidden(CFrame.new(at(math.rad(210), 820, LAVA_Y - DROP + 38 * VOL)))
particles(crater, {
	Rate = 2,
	Lifetime = NumberRange.new(12, 16),
	Speed = NumberRange.new(8, 12),
	SpreadAngle = Vector2.new(12, 12),
	Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 30), NumberSequenceKeypoint.new(1, 90) }),
	Color = ColorSequence.new(Color3.fromHex("3A2A26")),
	Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(1, 1) }),
	Acceleration = Vector3.new(6, 1, 0),
	LightInfluence = 1,
})
for _, a in { 40, 150, 330 } do
	local jet = hidden(CFrame.new(at(math.rad(a), rnd:NextNumber(95, rimDist(math.rad(a)) - 20), LAVA_Y)))
	particles(jet, {
		Rate = 25,
		Lifetime = NumberRange.new(1.2, 1.8),
		Speed = NumberRange.new(30, 40),
		SpreadAngle = Vector2.new(8, 8),
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 5), NumberSequenceKeypoint.new(1, 1) }),
		Color = ColorSequence.new(Color3.fromHex("FFC04A"), Color3.fromHex("FF3A0A")),
		LightEmission = 1,
		Acceleration = Vector3.new(0, -25, 0),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 1) }),
	})
end

-- Braises qui montent et cendres qui tombent sur le terrain (peu de particules : mobile).
local sky = hidden(CFrame.new(mid + Vector3.new(0, 45, 0)))
sky.Size = Vector3.new(130, 2, 130)
local ground = hidden(CFrame.new(mid + Vector3.new(0, 1, 0)))
ground.Size = Vector3.new(160, 2, 160)
for _, z in { sky, ground } do
	particles(z, {
		Shape = Enum.ParticleEmitterShape.Box,
		ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume,
		Rate = if z == sky then 8 else 6,
		Lifetime = NumberRange.new(9, 12),
		Speed = if z == sky then NumberRange.new(3, 4.5) else NumberRange.new(3, 5),
		EmissionDirection = if z == sky then Enum.NormalId.Bottom else Enum.NormalId.Top,
		SpreadAngle = Vector2.new(20, 20),
		Size = NumberSequence.new(if z == sky then 0.25 else 0.18),
		Color = ColorSequence.new(Color3.fromHex(if z == sky then "8A8484" else "FF8A2A")),
		LightEmission = if z == sky then 0 else 1,
		Rotation = NumberRange.new(0, 360),
		RotSpeed = NumberRange.new(-90, 90),
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.15, 0.2),
			NumberSequenceKeypoint.new(1, 1),
		}),
	})
end

-- Terrain bien éclairé par 4 lumières orangées au-dessus (les balles restent bien visibles).
for i = 0, 3 do
	local l = Instance.new("SpotLight")
	l.Face = Enum.NormalId.Bottom
	l.Angle = 120
	l.Range = 70
	l.Brightness = 3
	l.Color = Color3.fromHex("FFD2B0")
	l.Parent = hidden(CFrame.new(at(math.rad(i * 90 + 45), 28, top + 32)))
end

-- OBJETS : maillages de blender/objets.py (objets_Inferno.fbx). Gargouilles sur des piliers derrière la tribune,
-- cage pendue à une chaîne dans la main levée de chaque zombie. L'avant des objets suit -Z de leur repère.
local LOOK = {
	Iron = { "3A3533", Enum.Material.CorrodedMetal },
	Bone = { "EDE3C8", Enum.Material.SmoothPlastic },
	Dark = { "24262E", Enum.Material.SmoothPlastic },
	Gargoyle = { "5A5560", Enum.Material.Slate },
	Eye = { "FF6A1A", Enum.Material.Neon },
}
-- Pose l'objet obj (Gargoyle, Chain, Cage) à l'échelle scale (1 = taille de objets.py), le bas au milieu sur cf.
local function place(obj: string, scale: number, cf: CFrame)
	local parts = {}
	local lo, hi = Vector3.one * math.huge, -Vector3.one * math.huge
	for _, s in sources:GetChildren() do
		if s:IsA("BasePart") and s.Name:match("^Inferno_" .. obj .. "%u") then
			table.insert(parts, s)
			lo = lo:Min(s.Position - s.Size / 2)
			hi = hi:Max(s.Position + s.Size / 2)
		end
	end
	if #parts == 0 then
		missing["Inferno_" .. obj] = true
		return
	end
	local base = Vector3.new((lo.X + hi.X) / 2, lo.Y, (lo.Z + hi.Z) / 2)
	local k = scale / 100 -- l'import grossit tout × 100 (socle de la cage : 3,2 dans objets.py, 320 importé)
	for _, s in parts do
		local m = s:Clone()
		m:ClearAllChildren()
		m.Size = s.Size * k
		m.CFrame = cf * CFrame.new((s.Position - base) * k)
		local look = LOOK[s.Name:match("(%u%l+)$")]
		m.Color, m.Material = Color3.fromHex(look[1]), look[2]
		m.CastShadow = look[2] ~= Enum.Material.Neon
		m.CollisionFidelity = Enum.CollisionFidelity.Box
		setDeco(m)
	end
end
-- Gargouilles alignées sur les crânes du muret, la tête au-dessus du dernier rang (pas côté vampire ni salle d'attente).
for _, deg in { 18, 162, 198, 342, 234, 306 } do
	local p = at(math.rad(deg), 77, top + 22)
	local cf = CFrame.lookAt(p, Vector3.new(mid.X, p.Y, mid.Z))
	part(Vector3.new(5, 23, 5), cf - Vector3.new(0, 11.5, 0), BASALT, Enum.Material.Basalt)
	place("Gargoyle", 1.5, cf)
end
-- Chaîne de 16,7 × 0,4 (objets.py) puis cage de 7,1 × 1,4, accrochées l'une à l'autre (0,5 de recouvrement).
for _, palm in hands do
	local cf = CFrame.lookAt(palm, Vector3.new(mid.X, palm.Y, mid.Z)) -- squelette tourné vers l'arène
	place("Chain", 0.4, cf - Vector3.new(0, 16.7 * 0.4, 0))
	place("Cage", 1.4, cf - Vector3.new(0, 16.7 * 0.4 + 7.1 * 1.4 - 0.5, 0))
end

-- Nuit rouge : ciel sans étoiles, brume rouge sombre, léger halo autour de la lave (Bloom discret : en mode joueur
-- un Bloom fort fait tout baver).
local grade = Lighting:FindFirstChildOfClass("ColorCorrectionEffect") or Instance.new("ColorCorrectionEffect")
grade.Name = "ColorCorrection"
grade.TintColor = Color3.fromRGB(255, 225, 210)
grade.Contrast = 0.12
grade.Saturation = 0.1
grade.Parent = Lighting
local settings: { [string]: any } = {
	ClockTime = 0,
	Brightness = 2,
	ExposureCompensation = 0.1,
	Ambient = Color3.new(0.85, 0.62, 0.55), -- assez clair en qualité graphique minimale, où Roblox n'affiche plus les lampes
	OutdoorAmbient = Color3.new(0.88, 0.64, 0.56),
	EnvironmentDiffuseScale = 0.6,
	EnvironmentSpecularScale = 0.3,
}
for k, val in settings do
	(Lighting :: any)[k] = val
end
local effects: { [string]: { [string]: any } } = {
	Atmosphere = {
		Density = 0.3,
		Offset = 0.1,
		Color = Color3.fromHex("5A1A14"),
		Decay = Color3.fromHex("2A0A08"),
		Glare = 0,
		Haze = 1,
	},
	Bloom = { Enabled = true, Intensity = 0.3, Size = 16, Threshold = 1.8 },
	SunRays = { Enabled = false },
	Sky = { StarCount = 0, CelestialBodiesShown = false },
}
for name, props in effects do
	local fx = Lighting:FindFirstChild(name)
	if fx then
		for k, val in props do
			(fx :: any)[k] = val
		end
	end
end

arena:SetAttribute("Theme", THEME)
arena:SetAttribute("CannonCount", 10)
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
	warn("Maillages introuvables (faire File › Import 3D de blender/inferno.fbx) : " .. table.concat(names, ", "))
end
