-- Arène Néon cyberpunk : murs sous les gradins remplis d'enceintes de tous formats, scène industrielle avec turbine et
-- androïde DJ, drones, câbles, lasers et fumée. Remplace l'ancien habillage (écrans dessinés, treillis, damier au sol)
-- et l'ancien robot.
-- 1. File › Import 3D de blender/objets_Neon.fbx (fait par blender/objets.py), sans rien changer aux options.
-- 2. Coller ce script dans la barre de commande de Studio (View › Command Bar), Entrée. Relançable : il refait
--    <Arène>.Decor.Habillage et <Arène>.Decor.Objets à chaque fois.
-- Tout est traversable (ni collision, ni toucher, ni requête) et ancré. Rien au sol, rien au-dessus du terrain sauf les
-- lasers, qui passent bien au-dessus des balles. Ne touche pas aux objets du contrat.
local ServerStorage = game:GetService("ServerStorage")

local CYAN, PINK, VIOLET, AMBER = "00E5FF", "FF3FD1", "9D4DFF", "FF8A1F"
-- Fin du nom du maillage -> hex, matière (mêmes hex que COLORS dans objets.py).
local LOOK: { [string]: { any } } = {
	Carbon = { "14161D", Enum.Material.SmoothPlastic },
	Gun = { "3A4150", Enum.Material.Metal },
	Chrome = { "8791A3", Enum.Material.Metal },
	Cabinet = { "1B1D26", Enum.Material.SmoothPlastic },
	Cone = { "2E3240", Enum.Material.SmoothPlastic },
	Cyan = { "00F0FF", Enum.Material.Neon },
	Magenta = { "FF2BD6", Enum.Material.Neon },
	Glow = { VIOLET, Enum.Material.Neon }, -- Glow, Flash, Cone, Cabinet : couleurs choisies pan par pan
	Flash = { CYAN, Enum.Material.Neon },
	Violet = { VIOLET, Enum.Material.Neon },
	Amber = { AMBER, Enum.Material.Neon },
	Pearl = { "C9CDDC", Enum.Material.SmoothPlastic },
	Dark = { "24262E", Enum.Material.SmoothPlastic },
	White = { "2A2E3A", Enum.Material.Metal }, -- coque des drones : gris acier et non plus blanc jouet
}

-- L'arène : rangée (place « Partie »), sortie sous son nom, ou Workspace.Arena au thème Neon (map locale).
local store = ServerStorage:FindFirstChild("Arenas")
local arena = store and store:FindFirstChild("Neon")
for _, m in workspace:GetChildren() do
	if
		not arena
		and m:IsA("Model")
		and m:FindFirstChild("Floor")
		and (m.Name == "Neon" or m:GetAttribute("Theme") == "Neon")
	then
		arena = m
	end
end
assert(arena, "arène Néon introuvable")
local floor, decor = arena.Floor, arena.Decor
local center = floor.Position
local top = center.Y + math.min(floor.Size.X, floor.Size.Y, floor.Size.Z) / 2

-- Maillages importés : rangés dans ServerStorage.DecorSources.
local sources = ServerStorage:FindFirstChild("DecorSources") or Instance.new("Folder")
sources.Name = "DecorSources"
sources.Parent = ServerStorage
for _, n in { "Neon_DJRobotMetal", "Neon_DJRobotDark" } do -- couleurs de l'ancien robot, à ne pas mélanger au nouveau
	local stale = sources:FindFirstChild(n)
	if stale then
		stale:Destroy()
	end
end
-- Une arène posée dans Workspace (celle-ci ou une copie) garde ses pièces : elles portent les mêmes noms.
local function inArena(d: Instance): boolean
	local m = d.Parent
	while m and m ~= workspace do
		if m:FindFirstChild("Floor") then
			return true
		end
		m = m.Parent
	end
	return false
end
for _, d in workspace:GetDescendants() do
	local ours = d:IsA("MeshPart")
		and (d.Name:match("^Neon_DJ") or d.Name:match("^Neon_Speaker") or d.Name:match("^Neon_Drone"))
	if ours and not inArena(d) then
		local old = sources:FindFirstChild(d.Name)
		if old then
			old:Destroy()
		end
		local model = d.Parent
		d.Parent = sources
		if model and model ~= workspace and model:IsA("Model") and #model:GetDescendants() == 0 then
			model:Destroy()
		end
	end
end
local ref = sources:FindFirstChild("Neon_SpeakersLowACabinet")
assert(ref, "maillages introuvables : importer d'abord blender/objets_Neon.fbx")
local K = 15.5 / ref.Size.X -- l'import grossit tout d'un même facteur

-- Copie `obj` (taille de objets.py × `scale`) : son bas au milieu sur `cf`, l'avant vers -Z ; `back` : son dos sur `cf` ;
-- `tints` : couleurs à la place de celles de LOOK, par fin de nom de maillage ("off" = lumière éteinte).
local function place(
	obj: string,
	cf: CFrame,
	parent: Instance,
	name: string,
	back: boolean?,
	tints: { [string]: string }?,
	scale: number?
): Model
	local parts, lo, hi = {}, Vector3.one * math.huge, -Vector3.one * math.huge
	for _, s in sources:GetChildren() do
		if s.Name:match("^Neon_" .. obj .. "%u%l+$") then
			table.insert(parts, s)
			lo = lo:Min(s.Position - s.Size / 2)
			hi = hi:Max(s.Position + s.Size / 2)
		end
	end
	assert(#parts > 0, "maillage introuvable : Neon_" .. obj)
	local k = K * (scale or 1)
	local base = Vector3.new((lo.X + hi.X) / 2, lo.Y, if back then hi.Z else (lo.Z + hi.Z) / 2)
	local model = Instance.new("Model")
	model.Name = name
	for _, s in parts do
		local kind = s.Name:match("(%u%l+)$")
		local look = LOOK[kind]
		assert(look, "couleur absente de LOOK : " .. s.Name)
		local m = s:Clone()
		m:ClearAllChildren() -- SurfaceAppearance de l'import : la Color doit rester la vraie couleur
		m.Size = s.Size * k
		m.CFrame = cf * CFrame.new((s.Position - base) * k)
		local tint = tints and tints[kind]
		if tint == "off" then
			look, tint = LOOK.Gun, nil
		end
		m.Color = Color3.fromHex(tint or look[1])
		m.Material = look[2]
		m.Anchored = true
		m.CanCollide = false
		m.CanTouch = false
		m.CanQuery = false
		m.CastShadow = false
		m.CollisionFidelity = Enum.CollisionFidelity.Box
		m.Parent = model
	end
	model.Parent = parent
	return model
end

local function fresh(name: string): Model
	local m = Instance.new("Model")
	m.Name = name
	return m
end

-- === Murs d'enceintes ===============================================================================================
-- Derrière chaque canon, une niche sans enceinte sur toute la hauteur du mur : trois fois plus large que le canon, au
-- fond clair et uni, pour qu'on ne prenne jamais un canon pour une enceinte. Les colonnes d'enceintes qui bordent la
-- niche ont leurs anneaux éteints (« off »). Un canon au milieu de son pan (Cannon1) a pour voisins deux pans entiers,
-- allumés, à 8 studs de lui.
local NICHE = 7 -- demi-largeur
local EDGE = 7.75 -- demi-largeur utile d'un pan de mur
local STEEL, BACK = Color3.fromHex("3A4150"), Color3.fromHex("5F6A84")
local habillage = fresh("Habillage")
local mur = fresh("Mur")
mur.Parent = habillage
local cannons = {}
for _, c in arena.Cannons:GetChildren() do
	table.insert(cannons, (c:GetBoundingBox()).Position)
end
-- Sept couleurs de lumière. Sans le jaune ni le rouge des balles Néon : ces deux-là restent aux canons.
local PALETTE = { CYAN, PINK, AMBER, "39FF6A", VIOLET, "2F7BFF", "1FFFC0" }
local BODIES = { "1B1D26", "1E2740", "2E1F3D", "143236" } -- caissons : noir, bleu nuit, prune, pétrole
-- Couleurs du bloc d'enceintes numéro i : deux lumières différentes, membranes teintées, caisson.
local function tints(i: number, off: boolean?): { [string]: string }
	local a, b = PALETTE[i * 3 % 7 + 1], PALETTE[(i * 3 + 2) % 7 + 1]
	return {
		Glow = if off then "off" else a,
		Flash = if off then "off" else b,
		Cone = Color3.fromHex("2E3240"):Lerp(Color3.fromHex(b), 0.35):ToHex(),
		Cabinet = BODIES[i % 4 + 1],
	}
end

local function slab(name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material, parent: Instance)
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = false
	p.Parent = parent
end

-- Remplit le mur du bord `from` du pan vers la niche (`to`) avec des blocs qui font toute la hauteur : un grand pan
-- réduit sur trois rangs, ou des colonnes de 2, 3 ou 4 enceintes. Renvoie le bord réel de la niche.
local BLOCKS = { { 10.7, 1 }, { 4.28, 2 }, { 2.853, 3 }, { 2.14, 4 } } -- largeur, étages (1 = grand pan)
local function fill(cf: CFrame, from: number, to: number, pan: Instance, n: number): number
	local room, dir = math.abs(to - from), math.sign(to - from)
	local best, bestScore = {}, 0
	for a = 0, 1 do
		for b = 0, 3 do
			for c = 0, 3 do
				for d = 0, 2 do
					local total = a * 10.7 + b * 4.28 + c * 2.853 + d * 2.14
					local score = total - 0.05 * (a + b + c + d)
					if total <= room + 0.05 and score > bestScore then
						best, bestScore = { a, b, c, d }, score
					end
				end
			end
		end
	end
	local x = from
	for i, count in best do
		local w, floors = BLOCKS[i][1], BLOCKS[i][2]
		for k = 1, count do
			local mid = x + dir * w / 2
			x += dir * w
			if floors == 1 then
				local s = w / 15.5
				local y = 0.12
				for j, kind in { "SpeakersLowB", "SpeakersHighC", "SpeakersLowA" } do
					local h = if j == 2 then 6.35 else 5.17
					place(kind, cf * CFrame.new(mid, y, 0), pan, "Rang" .. j, true, tints(2 * n + j), s)
					y += h * s
				end
			else
				local s, h = w / 3.8, 11.6 / floors
				for j = 1, floors do
					local at = cf * CFrame.new(mid, 0.12 + (j - 1) * h, 0)
					if (j + k) % 2 == 0 then -- une sur deux la tête en bas : les pavillons se touchent
						at *= CFrame.new(0, h, 0) * CFrame.Angles(0, 0, math.pi)
					end
					place("SpeakerSide", at, pan, `Pile{i}{k}{j}`, true, tints(2 * n + i + j + k, true), s)
				end
			end
		end
	end
	return x
end

for n = 1, 24 do
	local seg = arena.Wall["WallSegment" .. n]
	local inward = (Vector3.new(center.X, seg.Position.Y, center.Z) - seg.Position).Unit
	local face = seg.Position + inward * (math.min(seg.Size.X, seg.Size.Z) / 2)
	local cf = CFrame.lookAlong(Vector3.new(face.X, top, face.Z), inward)
	local R = ((face - center) * Vector3.new(1, 0, 1)).Magnitude
	local pan = fresh("Panneau" .. n)
	pan.Parent = mur

	-- Niche qui tombe (en tout ou en partie) sur ce pan : de u1 à u2 le long du mur.
	local u1, u2 = nil, nil
	for _, p in cannons do
		local q = cf:PointToObjectSpace(p)
		local angle, half = math.atan2(q.X, q.Z + R), NICHE / R
		if math.abs(angle) < math.pi / 4 then
			local a, b = R * math.tan(angle - half), R * math.tan(angle + half)
			if a < EDGE and b > -EDGE then
				u1, u2 = a, b
			end
		end
	end
	if not u1 or not u2 then
		local low, high = n % 3 + 1, (n * 2 + n // 3) % 3 + 1
		local kinds = { "A", "B", "C" }
		place("SpeakersLow" .. kinds[low], cf * CFrame.new(0, 0.12, 0), pan, "Bas", true, tints(2 * n))
		place("SpeakersHigh" .. kinds[high], cf * CFrame.new(0, 5.36, 0), pan, "Haut", true, tints(2 * n + 1))
		continue
	end
	local x1, x2 = -EDGE - 0.15, EDGE + 0.15
	for _, side in { { -EDGE, u1 }, { EDGE, u2 } } do
		local from, to = side[1], side[2]
		if math.abs(to) < EDGE + 0.15 then -- la niche s'arrête sur ce pan : enceintes puis montant en acier
			local x = fill(cf, from, to, pan, n)
			local s = -math.sign(from)
			slab(
				"Montant",
				Vector3.new(0.35, 11.7, 1.25),
				cf * CFrame.new(x + s * 0.175, 5.95, -0.625),
				STEEL,
				Enum.Material.Metal,
				pan
			)
			if from < 0 then
				x1 = x
			else
				x2 = x
			end
		end
	end
	slab(
		"Fond",
		Vector3.new(x2 - x1, 11.35, 0.08),
		cf * CFrame.new((x1 + x2) / 2, 6.125, -0.04),
		BACK,
		Enum.Material.SmoothPlastic,
		pan
	)
end

-- === Scènes, androïdes, drones ======================================================================================
local objets = fresh("Objets")
-- Deux scènes face à face, derrière le haut de la tribune : l'androïde côté du pan 13, sa partenaire en face. DECK =
-- dessus du plateau, plus haut que les dossiers du dernier rang (22) pour que la console se voie depuis le terrain.
local DECK = 24
local dir = ((arena.Wall.WallSegment13.Position - center) * Vector3.new(1, 0, 1)).Unit
local function stageAt(d: Vector3): CFrame
	return CFrame.lookAlong(Vector3.new(center.X, top + DECK, center.Z) + d * 79.6, -d)
end
local STAGES = {
	{ cf = stageAt(dir), n = "", robot = "DJRobot", colors = { PINK, CYAN } },
	{
		cf = stageAt(-dir),
		n = "2",
		robot = "DJDiva",
		colors = { VIOLET, AMBER },
		tints = { Cyan = AMBER, Magenta = VIOLET },
	},
}
for _, st in STAGES do
	place("DJStage", st.cf * CFrame.new(0, -7, 0), objets, "SceneDJ" .. st.n, false, st.tints)
	place(st.robot, st.cf * CFrame.new(0, 0, -1.4), objets, "RobotDJ" .. st.n)
end
for i, a in { 128, -128 } do -- deux drones caméra qui filment le terrain
	local pos = Vector3.new(center.X + 66.8 * math.cos(math.rad(a)), top + 31, center.Z + 66.8 * math.sin(math.rad(a)))
	place("Drone", CFrame.lookAt(pos, Vector3.new(center.X, top + 20, center.Z)), objets, "Drone" .. i, false, nil, 1.6)
end

-- Support invisible des lumières, lasers, fumées et câbles.
local fx = Instance.new("Part")
fx.Name = "Effets"
fx.Size = Vector3.one
fx.CFrame = STAGES[1].cf
fx.Transparency = 1
fx.Anchored = true
fx.CanCollide = false
fx.CanTouch = false
fx.CanQuery = false
fx.CastShadow = false
fx.Parent = objets
local function at(name: string, pos: Vector3, axis: Vector3?): Attachment
	local a = Instance.new("Attachment")
	a.Name = name
	a.Parent = fx
	a.WorldPosition = pos
	if axis then
		a.WorldAxis = axis
	end
	return a
end
local function ribbon(name: string, a0: Attachment, a1: Attachment, props: { [string]: any })
	local b = Instance.new("Beam")
	b.Name = name
	b.Attachment0, b.Attachment1 = a0, a1
	b.FaceCamera = true
	for k, v in props do
		(b :: any)[k] = v
	end
	b.Parent = fx
end

for _, st in STAGES do
	local stage = st.cf
	for i, s in { -1, 1 } do
		local color = Color3.fromHex(st.colors[i])
		-- Contre-jour coloré de chaque côté du robot.
		local light = Instance.new("PointLight")
		light.Color, light.Brightness, light.Range = color, 2.5, 26
		light.Parent = at("Lumiere" .. i .. st.n, (stage * CFrame.new(s * 6, 7, -5)).Position)
		-- Fumée lourde qui sort des côtés du plateau.
		local smoke = Instance.new("ParticleEmitter")
		smoke.Name = "Fumee"
		smoke.Texture = "rbxasset://textures/particles/smoke_main.dds"
		smoke.Color = ColorSequence.new(color:Lerp(Color3.fromHex("8A90B8"), 0.55))
		smoke.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 2), NumberSequenceKeypoint.new(1, 9) })
		smoke.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.2, 0.82),
			NumberSequenceKeypoint.new(1, 1),
		})
		smoke.Lifetime = NumberRange.new(4, 6)
		smoke.Rate = 3
		smoke.Speed = NumberRange.new(1.5, 3)
		smoke.SpreadAngle = Vector2.new(35, 35)
		smoke.RotSpeed = NumberRange.new(-15, 15)
		smoke.Rotation = NumberRange.new(0, 360)
		smoke.LightInfluence = 0.3
		smoke.Parent = at("Fumee" .. i .. st.n, (stage * CFrame.new(s * 10.5, 0.5, -4)).Position)
		-- Lasers fins qui partent de la poutre et passent au-dessus du terrain (au moins 34 studs).
		for j = 1, 2 do
			local from = (stage * CFrame.new(s * 3.2 * j, 16.5, -2.2)).Position
			local to = (stage * CFrame.new(s * (18 + 34 * j), 30 + 14 * j, -150)).Position
			ribbon("Laser", at("LaserDe" .. i .. j .. st.n, from), at("LaserVers" .. i .. j .. st.n, to), {
				Color = ColorSequence.new(if (i + j) % 2 == 0 then color else Color3.fromHex(VIOLET)),
				Transparency = NumberSequence.new(0.35, 0.95),
				LightEmission = 1,
				LightInfluence = 0,
				Width0 = 0.25,
				Width1 = 0.9,
				Segments = 1,
			})
		end
	end
end

-- Gros câbles électriques tendus d'une scène à l'autre, de lampadaire en lampadaire, au-dessus des gradins.
local base = math.atan2(dir.Z, dir.X)
local poles = {}
for i = 0, 9 do -- lampadaires de decor.luau : tous les 36°, à partir de 18° du pan 13
	local a = base + math.rad(18 + 36 * i)
	table.insert(poles, Vector3.new(center.X + 72.2 * math.cos(a), top + 29.5, center.Z + 72.2 * math.sin(a)))
end
local function tower(stage: CFrame, p: Vector3): Vector3 -- haut de la tour de cette scène la plus proche de p
	local a, b = (stage * CFrame.new(9.6, 17, -3)).Position, (stage * CFrame.new(-9.6, 17, -3)).Position
	return if (a - p).Magnitude < (b - p).Magnitude then a else b
end
local s1, s2 = STAGES[1].cf, STAGES[2].cf
local left = { tower(s1, poles[1]), poles[1], poles[2], poles[3], poles[4], poles[5], tower(s2, poles[5]) }
local right = { tower(s2, poles[6]), poles[6], poles[7], poles[8], poles[9], poles[10], tower(s1, poles[10]) }
for i = 1, 12 do
	local line = if i <= 6 then left else right
	local p, q = line[(i - 1) % 6 + 1], line[(i - 1) % 6 + 2]
	for k = 1, 2 do -- deux câbles par travée, l'un plus lâche que l'autre
		local d, sag = (q - p).Unit, 0.35 + 0.3 * k
		ribbon(
			"Cable",
			at("CableDe", p, (d - Vector3.yAxis * sag).Unit),
			at("CableVers", q, (d + Vector3.yAxis * sag).Unit),
			{
				Color = ColorSequence.new(Color3.fromHex("0A0B10")),
				Transparency = NumberSequence.new(0),
				LightEmission = 0,
				LightInfluence = 1,
				Width0 = 0.5 - 0.12 * k,
				Width1 = 0.5 - 0.12 * k,
				CurveSize0 = (q - p).Magnitude / 3,
				CurveSize1 = (q - p).Magnitude / 3,
				Segments = 12,
			}
		)
	end
end

-- === Contrôle, puis remplacement (en cas d'échec avant ici, l'ancien décor reste) ====================================
local count = 0
for _, root in { habillage, objets } do
	for _, p in root:GetDescendants() do
		if p:IsA("BasePart") then
			count += 1
			assert(p.Anchored and not (p.CanCollide or p.CanTouch or p.CanQuery), p:GetFullName())
			local r = ((p.Position - center) * Vector3.new(1, 0, 1)).Magnitude
			assert(r > 57 and p.Position.Y > top, p:GetFullName() .. " : sur le terrain ou sous le sol")
		end
	end
end
for _, name in { "Habillage", "Objets" } do
	local old = decor:FindFirstChild(name)
	if old then
		old:Destroy()
	end
end
habillage.Parent = decor
objets.Parent = decor
print(("Néon : %d pièces posées dans %s"):format(count, arena:GetFullName()))
