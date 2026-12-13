-- Détails dans le terrain des arènes Gladiateur, Forêt et Néon (#135) : glaives dans le sable, impacts de balles
-- sur le mur, taches sombres, bûches, cailloux, et quelques particules (poussière, feuilles, lueurs qui pulsent).
-- À coller dans la barre de commande de Studio (View › Command Bar), dans la place Team Create.
-- 1. File › Import 3D de blender/objets_Gladiator.fbx puis de blender/objets_Forest.fbx (faits par
--    blender/objets.py), sans rien changer aux options.
-- 2. Coller tout le script, Entrée. Relançable : il refait <Arène>.Decor.Details à chaque fois.
-- Tout est traversable (ni collision, ni toucher, ni requête), ancré, et plus bas qu'une cheville : une balle de
-- 3 studs n'est jamais cachée. Rien sur les points d'apparition ni devant les canons.
local ServerStorage = game:GetService("ServerStorage")

-- Couleur et matière, d'après la fin du nom du maillage (mêmes couleurs que COLORS dans objets.py). Le sable et
-- l'herbe prennent la matière du sol pour s'y fondre ; les métaux sont en Metal pour leurs reflets.
local LOOK = {
	Steel = { "C3CAD2", Enum.Material.Metal },
	Bronze = { "B07A35", Enum.Material.Metal },
	Hilt = { "5C3B22", Enum.Material.Wood },
	Sand = { "D9B77E", Enum.Material.Sand },
	Marble = { "E6DDC8", Enum.Material.Marble },
	Rubble = { "A89E8A", Enum.Material.Limestone },
	Soot = { "2A2420", Enum.Material.SmoothPlastic },
	Bark = { "4B3626", Enum.Material.Wood },
	Heartwood = { "C9A46C", Enum.Material.Wood },
	Moss = { "4E8B3A", Enum.Material.SmoothPlastic },
	Fungus = { "DCCB9E", Enum.Material.SmoothPlastic },
	Grass = { "6A8C40", Enum.Material.SmoothPlastic },
	Slate = { "5E6259", Enum.Material.Slate },
	Stone = { "7C7F74", Enum.Material.Rock },
}
-- Largeur (X) de chaque objet dans objets.py : sert à retrouver le facteur de l'import.
local WIDTH = { Sword = 2.6532, Impact = 3.4998, Log = 3.3039, Pebbles = 2.3415 }
local BLOB = "rbxasset://textures/particles/explosion01_core_main.dds" -- tache ronde et floue, fournie par Roblox

-- Maillages importés : rangés une fois pour toutes dans ServerStorage.DecorSources.
local sources = ServerStorage:FindFirstChild("DecorSources") or Instance.new("Folder")
sources.Name = "DecorSources"
sources.Parent = ServerStorage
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
	if d:IsA("MeshPart") and (d.Name:match("^Gladiator_") or d.Name:match("^Forest_")) and not inArena(d) then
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

local function intangible(p: BasePart)
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
end

local function build(theme: string, seed: number, dress: (any) -> ())
	-- Dans Workspace, un dossier de skins de balle porte aussi le nom du thème : on prend celui qui a un sol.
	local arena = ServerStorage.Arenas:FindFirstChild(theme)
	for _, m in workspace:GetChildren() do
		if not arena and m.Name == theme and m:FindFirstChild("Floor") then
			arena = m
		end
	end
	local floor = arena.Floor
	local center = floor.Position
	local top = center.Y + math.min(floor.Size.X, floor.Size.Y, floor.Size.Z) / 2 -- dessus du sol jouable
	local old = arena.Decor:FindFirstChild("Details")
	if old then
		old:Destroy()
	end
	local root = Instance.new("Model")
	root.Name = "Details"
	local rng = Random.new(seed)

	-- Endroits à laisser libres (à plat) : points d'apparition, canons, puis chaque détail posé.
	local avoid = {}
	local function flat(v: Vector3): Vector3
		return Vector3.new(v.X, top, v.Z)
	end
	for _, s in arena.SpawnPoints:GetChildren() do
		table.insert(avoid, { flat(s:GetPivot().Position), 6 })
	end
	local cannons = {}
	for _, c in arena.Cannons:GetChildren() do
		table.insert(cannons, flat(c:GetPivot().Position))
		table.insert(avoid, { flat(c:GetPivot().Position), 10 })
	end

	-- Point libre du sol entre rmin et rmax studs du centre, à `gap` studs au moins des autres détails.
	local function freeSpot(rmin: number, rmax: number, gap: number): Vector3?
		for _ = 1, 300 do
			local a = rng:NextNumber(0, 2 * math.pi)
			local r = math.sqrt(rng:NextNumber(rmin * rmin, rmax * rmax))
			local p = Vector3.new(center.X + r * math.cos(a), top, center.Z + r * math.sin(a))
			local ok = true
			for _, q in avoid do
				if (q[1] - p).Magnitude < q[2] + gap then
					ok = false
					break
				end
			end
			if ok then
				table.insert(avoid, { p, gap })
				return p
			end
		end
		return nil
	end

	-- Copie l'objet `obj` de objets.py à l'échelle `scale` (1 = taille de objets.py), le milieu de son pied sur
	-- `cf` : le sol de objets.py (z = 0) suit le plan XZ de `cf`, son haut suit le haut de `cf`.
	local function place(obj: string, scale: number, cf: CFrame, name: string): Model
		local parts = {}
		local lo, hi = Vector3.one * math.huge, -Vector3.one * math.huge
		for _, s in sources:GetChildren() do
			if s.Name:match("^" .. theme .. "_" .. obj .. "%u") then
				table.insert(parts, s)
				lo = lo:Min(s.Position - s.Size / 2)
				hi = hi:Max(s.Position + s.Size / 2)
			end
		end
		assert(#parts > 0, theme .. "_" .. obj .. " manque : importer blender/objets_" .. theme .. ".fbx")
		local base = Vector3.new((lo.X + hi.X) / 2, lo.Y, (lo.Z + hi.Z) / 2)
		local k = scale / ((hi.X - lo.X) / WIDTH[obj])
		local model = Instance.new("Model")
		model.Name = name
		for _, s in parts do
			local m = s:Clone()
			m:ClearAllChildren()
			m.Size = s.Size * k
			m.CFrame = cf * CFrame.new((s.Position - base) * k) * s.CFrame.Rotation
			local look = LOOK[s.Name:match("(%u%l+)$")]
			m.Color = Color3.fromHex(look[1])
			m.Material = look[2]
			m.CollisionFidelity = Enum.CollisionFidelity.Box
			intangible(m)
			m.Parent = model
		end
		model.Parent = root
		return model
	end

	-- Posé à plat sur le sol en `p`, tourné au hasard.
	local function onFloor(p: Vector3): CFrame
		return CFrame.new(p) * CFrame.Angles(0, rng:NextNumber(0, 2 * math.pi), 0)
	end

	-- Tache floue (décalque) de `size` studs, couleur `color`, posée à plat sur `cf` (le haut de `cf` = dehors).
	local function stain(cf: CFrame, size: number, color: string, alpha: number, name: string)
		local p = Instance.new("Part")
		p.Name = name
		p.Size = Vector3.new(size, 0.05, size)
		p.CFrame = cf * CFrame.new(0, 0.04, 0) * CFrame.Angles(0, rng:NextNumber(0, 2 * math.pi), 0)
		p.Transparency = 1
		p.CastShadow = false
		intangible(p)
		local d = Instance.new("Decal")
		d.Face = Enum.NormalId.Top
		d.Texture = BLOB
		d.Color3 = Color3.fromHex(color)
		d.Transparency = alpha
		d.Parent = p
		p.Parent = root
	end

	-- Pièce invisible qui porte des particules : boîte de `w` × `h` × `w` studs, son bas à `y` studs du sol.
	local function emitterBox(name: string, w: number, h: number, y: number): Part
		local p = Instance.new("Part")
		p.Name = name
		p.Size = Vector3.new(w, h, w)
		p.CFrame = CFrame.new(center.X, top + y + h / 2, center.Z)
		p.Transparency = 1
		p.CastShadow = false
		intangible(p)
		p.Parent = root
		return p
	end

	dress({
		arena = arena,
		center = center,
		top = top,
		rng = rng,
		cannons = cannons,
		freeSpot = freeSpot,
		place = place,
		onFloor = onFloor,
		stain = stain,
		emitterBox = emitterBox,
	})
	root.Parent = arena.Decor

	-- Contrôle : tout traversable, et rien sur le sol de plus haut qu'une cheville (0.6 stud).
	for _, d in root:GetDescendants() do
		assert(
			not d:IsA("BasePart") or (d.Anchored and not (d.CanCollide or d.CanTouch or d.CanQuery)),
			d:GetFullName()
		)
	end
	local highest = 0
	for _, m in root:GetChildren() do
		if m:IsA("Model") and not m.Name:match("^Impact") then
			local cf, size = m:GetBoundingBox()
			highest = math.max(highest, cf.Position.Y + size.Y / 2 - top)
		end
	end
	print(
		theme,
		":",
		#root:GetDescendants(),
		"éléments, le plus haut à",
		math.round(highest * 100) / 100,
		"stud du sol"
	)
	assert(highest <= 0.6, theme .. " : un détail dépasse la cheville")
end

-- Particule : réglages communs, puis ceux de `props`.
local function particles(parent: Instance, name: string, props: { [string]: any }): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Name = name
	e.LightInfluence = 1
	for k, v in props do
		(e :: any)[k] = v
	end
	e.Parent = parent
	return e
end
local function seq(...: number): NumberSequence
	local pts, t = {}, { ... }
	for i = 1, #t, 2 do
		table.insert(pts, NumberSequenceKeypoint.new(t[i], t[i + 1]))
	end
	return NumberSequence.new(pts)
end

-- Gladiateur : glaives tombés dans le sable, impacts de balles sur le mur avec leur suie, taches sombres
-- (jamais rouges), et des voiles de sable qui glissent au ras du sol.
build("Gladiator", 135, function(a)
	for i = 1, 4 do
		local p = a.freeSpot(12, 50, 9)
		if p then
			a.place("Sword", 1.3, a.onFloor(p), "Glaive" .. i)
		end
	end

	-- Impacts : sur la face intérieure des segments du mur, loin des boucliers et des canons.
	local shields = {}
	for _, d in a.arena.Decor:GetChildren() do
		if d.Name:match("^Gladiator_Scutum") then
			table.insert(shields, d)
		end
	end
	local segs = a.arena.Wall:GetChildren()
	local n = 0
	for _ = 1, 200 do
		if n == 6 then
			break
		end
		local seg = segs[a.rng:NextInteger(1, #segs)]
		local scale = a.rng:NextNumber(0.9, 1.3)
		local inward = (Vector3.new(a.center.X, seg.Position.Y, a.center.Z) - seg.Position).Unit
		local tangent = Vector3.yAxis:Cross(inward).Unit
		local half = math.max(seg.Size.X, seg.Size.Z) / 2 - 2 * scale
		local h = a.rng:NextNumber(1.8 * scale, 6) -- sous la frise du mur (y 9)
		local pos = seg.Position
			+ inward * (math.min(seg.Size.X, seg.Size.Z) / 2 - 0.01)
			+ tangent * a.rng:NextNumber(-half, half)
			+ Vector3.new(0, a.top + h - seg.Position.Y, 0)
		local ok = true
		for _, c in a.cannons do
			ok = ok and (Vector3.new(pos.X, a.top, pos.Z) - c).Magnitude > 9
		end
		for _, s in shields do
			ok = ok and (s.Position - pos).Magnitude > math.max(s.Size.X, s.Size.Y, s.Size.Z) / 2 + 2 * scale
		end
		if ok then
			local roll = a.rng:NextNumber(0, 2 * math.pi)
			local right = tangent * math.cos(roll) + Vector3.yAxis * math.sin(roll)
			local cf = CFrame.fromMatrix(pos, right, inward)
			n += 1
			local m = a.place("Impact", scale, cf, "Impact" .. n)
			for _, p in m:GetChildren() do
				p.CastShadow = false
			end
			table.insert(shields, { Position = pos, Size = Vector3.one * 4 * scale })
			a.stain(cf, 4.2 * scale, "1E1915", 0.45, "SuieImpact" .. n)
		end
	end

	for i = 1, 5 do
		local p = a.freeSpot(6, 52, 5)
		if p then
			a.stain(CFrame.new(p), a.rng:NextNumber(4, 7), "4A3326", 0.55, "Tache" .. i)
		end
	end

	local dust = a.emitterBox("Poussiere", 84, 1, 0.5)
	particles(dust, "VoileDeSable", {
		Texture = "rbxasset://textures/particles/smoke_main.dds",
		Color = ColorSequence.new(Color3.fromHex("E3C590"), Color3.fromHex("C2A271")),
		Size = seq(0, 2, 0.3, 5, 1, 8),
		Transparency = seq(0, 1, 0.3, 0.86, 0.7, 0.9, 1, 1),
		Lifetime = NumberRange.new(6, 9),
		Rate = 1.2,
		Speed = NumberRange.new(2, 4),
		EmissionDirection = Enum.NormalId.Right,
		SpreadAngle = Vector2.new(0, 25),
		Acceleration = Vector3.new(0, 0.05, 0),
		Rotation = NumberRange.new(0, 360),
		RotSpeed = NumberRange.new(-10, 10),
		Shape = Enum.ParticleEmitterShape.Box,
		ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume,
	})
end)

-- Forêt : bûches moussues et cailloux dans l'herbe, plaques d'herbe plus sombres ou plus claires, et des
-- feuilles qui tombent doucement en tournoyant.
build("Forest", 136, function(a)
	for i = 1, 4 do
		local p = a.freeSpot(14, 50, 9)
		if p then
			a.place("Log", 1.25, a.onFloor(p), "Buche" .. i)
		end
	end
	for i = 1, 6 do
		local p = a.freeSpot(8, 52, 7)
		if p then
			a.place("Pebbles", 1.4, a.onFloor(p), "Cailloux" .. i)
		end
	end
	for i = 1, 6 do
		local p = a.freeSpot(0, 50, 2)
		if p then
			local color = if i % 2 == 0 then "8FA85A" else "3F5A2A"
			a.stain(CFrame.new(p), a.rng:NextNumber(14, 24), color, 0.75, "PlaqueHerbe" .. i)
		end
	end

	-- Elles naissent entre 16 et 24 studs et s'effacent avant de toucher l'herbe.
	local leaves = a.emitterBox("Feuilles", 84, 8, 16)
	for name, color in { FeuillesVertes = "7FA34A", FeuillesDorees = "D4A444" } do
		particles(leaves, name, {
			Texture = "rbxasset://textures/particles/SquareParticle.png",
			Color = ColorSequence.new(Color3.fromHex(color)),
			Size = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.42, 0.1),
				NumberSequenceKeypoint.new(1, 0.42, 0.1),
			}),
			Squash = seq(0, 0.6, 1, 0.6),
			Transparency = seq(0, 1, 0.08, 0, 0.85, 0, 1, 1),
			Lifetime = NumberRange.new(7, 9),
			Rate = 1.5,
			Speed = NumberRange.new(1.2, 1.6),
			EmissionDirection = Enum.NormalId.Bottom,
			SpreadAngle = Vector2.new(40, 40),
			Acceleration = Vector3.new(0.35, 0, 0.2),
			Rotation = NumberRange.new(0, 360),
			RotSpeed = NumberRange.new(-140, 140),
			Shape = Enum.ParticleEmitterShape.Box,
			ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume,
		})
	end
end)

-- Néon : des lueurs qui s'allument et s'éteignent à plat sur des croisements du quadrillage (tous les 12 studs),
-- cyan et violet comme le décor. Elles ne touchent pas aux points d'apparition ni aux canons.
build("Neon", 137, function(a)
	local spots = {}
	for i = -4, 4 do
		for j = -4, 4 do
			local p = Vector3.new(a.center.X + 12 * i, a.top, a.center.Z + 12 * j)
			if (p - Vector3.new(a.center.X, a.top, a.center.Z)).Magnitude <= 50 then
				table.insert(spots, p)
			end
		end
	end
	local holder = a.emitterBox("Lueurs", 1, 1, -2)
	local n = 0
	while n < 8 and #spots > 0 do
		local p = table.remove(spots, a.rng:NextInteger(1, #spots))
		local ok = true
		for _, c in a.cannons do
			ok = ok and (p - c).Magnitude > 10
		end
		for _, s in a.arena.SpawnPoints:GetChildren() do
			ok = ok and (p - Vector3.new(s:GetPivot().Position.X, a.top, s:GetPivot().Position.Z)).Magnitude > 6
		end
		if ok then
			n += 1
			local at = Instance.new("Attachment")
			at.Name = "Lueur" .. n
			at.Parent = holder
			at.WorldPosition = p + Vector3.new(0, 0.15, 0)
			particles(at, "Pulsation", {
				Texture = "rbxasset://textures/glow.png",
				Color = ColorSequence.new(Color3.fromHex(if n % 2 == 0 then "9D4DFF" else "00E5FF")),
				Size = seq(0, 0, 0.45, 4.5, 1, 5.5),
				Transparency = seq(0, 1, 0.35, 0.45, 1, 1),
				Lifetime = NumberRange.new(2.4),
				Rate = 0.45,
				Speed = NumberRange.new(0.01),
				EmissionDirection = Enum.NormalId.Top,
				Orientation = Enum.ParticleOrientation.VelocityPerpendicular,
				LightEmission = 1,
				LightInfluence = 0,
				Brightness = 1.5,
			})
		end
	end
end)
