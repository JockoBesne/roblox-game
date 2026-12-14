-- Habillage de l'intérieur des arènes Sport et Forêt : dessins plats sur la face intérieure du mur et marquages au
-- sol, en blocs et cylindres lisses (peu de triangles, presque aucun appel de dessin en plus sur téléphone).
-- Sport : buts dessinés autour des canons des panneaux 1 et 13, paniers de basket au-dessus des canons 7 et 19,
--   ballons de foot et de basket, médailles sur les panneaux bleus, étoiles sur les rouges ; au sol, surfaces de
--   réparation, points et arcs de penalty, échelles de rythme et plots de slalom.
-- Forêt : lierre qui pend du rebord, champignons en console, balises de sentier blanc et rouge, poteaux indicateurs ;
--   au sol, flèches de piste (en bâtons ou en cailloux) qui font le tour, ronds de champignons et feuilles mortes.
-- À coller dans la barre de commande de Studio (View › Command Bar), dans la place « Partie ». Relançable : il refait
-- <Arène>.Decor.Habillage à chaque fois.
-- Tout est traversable (ni collision, ni toucher, ni requête), ancré et sans ombre ; au sol, rien de plus haut qu'une
-- cheville (0.6 stud) : une balle de 3 studs n'est jamais cachée. Les objets en relief évitent les points
-- d'apparition, les canons et les détails déjà posés par blender/details.luau.
local ServerStorage = game:GetService("ServerStorage")
local ANKLE = 0.6 -- hauteur maximale au sol
local REBORD = 12 -- sur le mur, rien au-dessus du rebord (il cache le haut du mur à partir de 11.4)

local function intangible(p: BasePart)
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = false
end

local function build(theme: string, seed: number, dress: (any) -> ())
	-- L'arène du moment est sortie sous le nom Workspace.Arena (attribut Theme) ; les autres sont rangées.
	local arena = ServerStorage.Arenas:FindFirstChild(theme)
	for _, m in workspace:GetChildren() do
		if
			not arena
			and m:IsA("Model")
			and m:FindFirstChild("Floor")
			and (m.Name == theme or m:GetAttribute("Theme") == theme)
		then
			arena = m
		end
	end
	assert(arena, theme .. " : arène introuvable")
	local floor = arena.Floor
	local center = floor.Position
	local top = center.Y + math.min(floor.Size.X, floor.Size.Y, floor.Size.Z) / 2 -- dessus du sol jouable
	local root = Instance.new("Model")
	root.Name = "Habillage"
	for _, name in { "Mur", "Sol" } do
		Instance.new("Model", root).Name = name
	end
	local rng = Random.new(seed)

	-- Chaque dessin va dans son propre groupe (Habillage.Mur.Panneau7, Habillage.Sol.Fleche3…).
	local holder: Instance = root
	local function group(kind: string, name: string)
		holder = Instance.new("Model")
		holder.Name = name
		holder.Parent = root[kind]
	end
	local function part(name: string, size: Vector3, cf: CFrame, color: string, material: Enum.Material?, shape: Enum.PartType?): Part
		local p = Instance.new("Part")
		p.Name = name
		p.Shape = shape or Enum.PartType.Block
		p.Size = size
		p.CFrame = cf
		p.Color = Color3.fromHex(color)
		p.Material = material or Enum.Material.SmoothPlastic
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		intangible(p)
		p.Parent = holder
		return p
	end

	-- Panneaux du mur (WallSegment1 à 24) et ceux qui ont un canon devant eux.
	local segs, count = {}, 0
	for _, s in arena.Wall:GetChildren() do
		local n = tonumber(s.Name:match("^WallSegment(%d+)$"))
		if n then
			segs[n] = s
			count += 1
		end
	end
	assert(count == 24, theme .. " : il faut les 24 panneaux WallSegment1 à 24")
	local function flat(v: Vector3): Vector3
		return Vector3.new(v.X, top, v.Z)
	end
	local avoid, cannonSeg = {}, {}
	for _, s in arena.SpawnPoints:GetChildren() do
		table.insert(avoid, { flat(s:GetPivot().Position), 6 })
	end
	for _, c in arena.Cannons:GetChildren() do
		local p = flat(c:GetPivot().Position)
		table.insert(avoid, { p, 10 })
		local best, bestDist = 0, math.huge
		for n, s in segs do
			local d = (flat(s.Position) - p).Magnitude
			if d < bestDist then
				best, bestDist = n, d
			end
		end
		cannonSeg[best] = true
	end
	local details = arena.Decor:FindFirstChild("Details")
	for _, d in if details then details:GetChildren() else {} do
		if d:IsA("Model") then
			table.insert(avoid, { flat(d:GetBoundingBox().Position), 3 })
		end
	end

	-- Le point (à plat) `p` est-il à `r` studs au moins de tout ce qu'il faut laisser libre ?
	local function free(p: Vector3, r: number): boolean
		for _, q in avoid do
			if (q[1] - p).Magnitude < q[2] + r then
				return false
			end
		end
		return true
	end
	local function claim(p: Vector3, r: number)
		table.insert(avoid, { p, r })
	end
	-- Point libre du sol entre rmin et rmax studs du centre, gardé libre sur `r` studs.
	local function freeSpot(rmin: number, rmax: number, r: number): Vector3?
		for _ = 1, 300 do
			local a = rng:NextNumber(0, 2 * math.pi)
			local d = math.sqrt(rng:NextNumber(rmin * rmin, rmax * rmax))
			local p = Vector3.new(center.X + d * math.cos(a), top, center.Z + d * math.sin(a))
			if free(p, r) then
				claim(p, r)
				return p
			end
		end
		return nil
	end

	-- Sol : (x, z) en studs depuis le centre, y au-dessus du sol.
	local function at(x: number, z: number, y: number): Vector3
		return Vector3.new(center.X + x, top + y, center.Z + z)
	end
	-- Bande posée sur le sol de (x1, z1) à (x2, z2), large de `w`, épaisse de `h`.
	local function stripe(name, x1, z1, x2, z2, w, h, color, material: Enum.Material?)
		local a, b = at(x1, z1, h / 2), at(x2, z2, h / 2)
		return part(name, Vector3.new(w, h, (b - a).Magnitude), CFrame.lookAt((a + b) / 2, b), color, material)
	end
	-- Galette debout (axe vertical) de diamètre `d`, haute de `h`, son bas à `y` du sol.
	local function puck(name, x, z, d, h, y, color, material: Enum.Material?)
		local cf = CFrame.new(at(x, z, y + h / 2)) * CFrame.Angles(0, 0, math.pi / 2)
		return part(name, Vector3.new(h, d, d), cf, color, material, Enum.PartType.Cylinder)
	end
	-- Bâton couché de (x1, z1) à (x2, z2), de diamètre `d`, son bas à `y` du sol.
	local function stick(name, x1, z1, x2, z2, d, y, color, material: Enum.Material?)
		local a, b = at(x1, z1, y + d / 2), at(x2, z2, y + d / 2)
		local cf = CFrame.fromMatrix((a + b) / 2, (b - a).Unit, Vector3.yAxis)
		return part(name, Vector3.new((b - a).Magnitude, d, d), cf, color, material, Enum.PartType.Cylinder)
	end

	-- Mur : dessin sur la face intérieure du panneau `n`. u = studs vers la droite (vu du centre), v = studs
	-- au-dessus du sol, `layer` = couche (0 contre le mur, 1 par-dessus…), `angle` en degrés dans le plan du mur.
	local function wall(n: number)
		local seg = segs[n]
		local inward = (Vector3.new(center.X, seg.Position.Y, center.Z) - seg.Position).Unit
		local tangent = Vector3.yAxis:Cross(inward).Unit
		local face = seg.Position
			+ inward * (math.min(seg.Size.X, seg.Size.Z) / 2)
			+ Vector3.new(0, top - seg.Position.Y, 0)
		local function on(u: number, v: number, layer: number): Vector3
			return face + tangent * u + Vector3.yAxis * v + inward * (0.025 + 0.05 * layer)
		end
		local w = {}
		function w.rect(name, u, v, wd, h, color, layer, angle: number?, material: Enum.Material?)
			local cf = CFrame.fromMatrix(on(u, v, layer), tangent, Vector3.yAxis)
				* CFrame.Angles(0, 0, math.rad(angle or 0))
			return part(name, Vector3.new(wd, h, 0.04), cf, color, material)
		end
		function w.line(name, u1, v1, u2, v2, wd, color, layer)
			local du, dv = u2 - u1, v2 - v1
			local len = math.sqrt(du * du + dv * dv)
			return w.rect(name, (u1 + u2) / 2, (v1 + v2) / 2, len, wd, color, layer, math.deg(math.atan2(dv, du)))
		end
		function w.disc(name, u, v, d, color, layer)
			local cf = CFrame.fromMatrix(on(u, v, layer), inward, Vector3.yAxis)
			return part(name, Vector3.new(0.04, d, d), cf, color, nil, Enum.PartType.Cylinder)
		end
		-- Demi-galette horizontale à moitié dans le mur (champignon en console).
		function w.shelf(name, u, v, d, h, color)
			local cf = CFrame.fromMatrix(face + tangent * u + Vector3.yAxis * v, Vector3.yAxis, tangent)
			return part(name, Vector3.new(h, d, d), cf, color, nil, Enum.PartType.Cylinder)
		end
		return w
	end

	dress({
		arena = arena,
		rng = rng,
		cannonSeg = cannonSeg,
		group = group,
		part = part,
		wall = wall,
		at = at,
		stripe = stripe,
		puck = puck,
		stick = stick,
		free = free,
		claim = claim,
		freeSpot = freeSpot,
		center = center,
	})

	-- Contrôle avant de poser (en cas d'échec, l'ancien habillage reste) : tout traversable et ancré ; au sol sous
	-- la cheville, sur le mur sous le haut du rebord.
	local n, floorHigh, wallHigh = 0, 0, 0
	for _, p in root:GetDescendants() do
		if p:IsA("BasePart") then
			n += 1
			assert(p.Anchored and not (p.CanCollide or p.CanTouch or p.CanQuery), p:GetFullName())
			local c, s = p.CFrame, p.Size -- demi-hauteur réelle, pièce tournée comprise
			local half = (math.abs(c.RightVector.Y) * s.X + math.abs(c.UpVector.Y) * s.Y + math.abs(c.LookVector.Y) * s.Z) / 2
			local h = p.Position.Y + half - top
			if p:IsDescendantOf(root.Sol) then
				floorHigh = math.max(floorHigh, h)
			else
				wallHigh = math.max(wallHigh, h)
			end
		end
	end
	print(
		theme,
		":",
		n,
		"pièces ; au sol, le plus haut à",
		math.round(floorHigh * 100) / 100,
		"stud ; sur le mur, jusqu'à",
		math.round(wallHigh * 100) / 100
	)
	assert(floorHigh <= ANKLE, theme .. " : un objet au sol dépasse la cheville")
	assert(wallHigh <= REBORD, theme .. " : un dessin dépasse du rebord")
	local old = arena.Decor:FindFirstChild("Habillage")
	if old then
		old:Destroy()
	end
	root.Parent = arena.Decor
end

-- Étoile à cinq branches tracée en 5 traits, centre (u, v), rayon `r`.
local function star(w, u, v, r, wd, color, layer)
	for i = 0, 4 do
		local a, b = math.rad(90 + 72 * i), math.rad(90 + 72 * (i + 2))
		w.line("Etoile", u + r * math.cos(a), v + r * math.sin(a), u + r * math.cos(b), v + r * math.sin(b), wd, color, layer)
	end
end

-- Sens de la marche `d` et côté `n` (vers le mur) au point d'angle `ang` (radians) d'un cercle autour du centre.
local function frame(ang: number): (Vector3, Vector3)
	return Vector3.new(-math.sin(ang), 0, math.cos(ang)), Vector3.new(math.cos(ang), 0, math.sin(ang))
end

build("Sport", 201, function(a)
	local LINE = a.arena.Decor.MidLine.Color:ToHex() -- même blanc que la ligne médiane
	local DARK = "1A1A1A"
	local MEDALS = { { "F2C230", "D9A416" }, { "C9D1D9", "A9B3BD" }, { "C27C3A", "A5642B" } }
	for _, n in { 1, 7, 13, 19 } do
		assert(a.cannonSeg[n], "Sport : un canon est attendu devant le panneau " .. n)
	end

	local medal = 0
	for n = 1, 24 do
		a.group("Mur", "Panneau" .. n)
		local w = a.wall(n)
		if n == 1 or n == 13 then
			-- But autour du canon : fond sombre, filet, poteaux et barre transversale.
			w.rect("Fond", 0, 4, 13, 8, "2A2F3D", 0)
			for k = 1, 6 do
				w.rect("Filet", -6.5 + k * 13 / 7, 4, 0.15, 8, "C8CDD6", 1)
			end
			for k = 1, 4 do
				w.rect("Filet", 0, k * 8 / 5, 13, 0.15, "C8CDD6", 1)
			end
			w.rect("Poteau", -6.5, 4.25, 0.5, 8.5, "FFFFFF", 2)
			w.rect("Poteau", 6.5, 4.25, 0.5, 8.5, "FFFFFF", 2)
			w.rect("Barre", 0, 8.25, 13.5, 0.5, "FFFFFF", 2)
		elseif n == 7 or n == 19 then
			-- Panier de basket au-dessus du canon : planche, carré de visée, cercle et filet.
			w.rect("Cadre", 0, 9.3, 6.6, 3.8, "2B2F3A", 0)
			w.rect("Planche", 0, 9.3, 6.2, 3.4, "FFFFFF", 1)
			w.rect("Carre", 0, 9.5, 2.4, 0.2, "E8590C", 2)
			w.rect("Carre", 0, 7.9, 2.4, 0.2, "E8590C", 2)
			w.rect("Carre", -1.1, 8.7, 0.2, 1.8, "E8590C", 2)
			w.rect("Carre", 1.1, 8.7, 0.2, 1.8, "E8590C", 2)
			w.rect("Cercle", 0, 7.6, 2.9, 0.3, "E8590C", 3)
			w.line("Filet", -1.4, 7.45, -0.9, 6.3, 0.15, "FFFFFF", 1)
			w.line("Filet", 1.4, 7.45, 0.9, 6.3, 0.15, "FFFFFF", 1)
			w.line("Filet", -1.4, 7.45, 0.9, 6.3, 0.15, "FFFFFF", 1)
			w.line("Filet", 1.4, 7.45, -0.9, 6.3, 0.15, "FFFFFF", 1)
			w.rect("Filet", 0, 6.3, 1.95, 0.15, "FFFFFF", 1)
		elseif n == 4 or n == 16 then
			-- Ballon de foot : pentagone au centre, cinq autres au bord, et leurs coutures.
			w.disc("Contour", 0, 6, 7.3, DARK, 0)
			w.disc("Ballon", 0, 6, 7, "FFFFFF", 1)
			w.disc("Pentagone", 0, 6, 2.2, DARK, 2)
			for k = 0, 4 do
				local c, s = math.cos(math.rad(90 + 72 * k)), math.sin(math.rad(90 + 72 * k))
				w.disc("Pentagone", 2.7 * c, 6 + 2.7 * s, 1.6, DARK, 2)
				w.line("Couture", 1.05 * c, 6 + 1.05 * s, 1.95 * c, 6 + 1.95 * s, 0.15, DARK, 2)
			end
		elseif n == 10 or n == 22 then
			-- Ballon de basket : une croix et deux coutures en arc.
			w.disc("Contour", 0, 6, 7.3, DARK, 0)
			w.disc("Ballon", 0, 6, 7, "E87722", 1)
			w.line("Couture", 0, 2.55, 0, 9.45, 0.2, DARK, 2)
			w.line("Couture", -3.45, 6, 3.45, 6, 0.2, DARK, 2)
			local curve = { { 2, 2.87 }, { 1.3, 1.2 }, { 1.15, 0 }, { 1.3, -1.2 }, { 2, -2.87 } }
			for _, side in { -1, 1 } do
				for k = 1, 4 do
					local p, q = curve[k], curve[k + 1]
					w.line("Couture", side * p[1], 6 + p[2], side * q[1], 6 + q[2], 0.2, DARK, 2)
				end
			end
		elseif n % 2 == 0 then
			-- Panneau bleu : médaille d'or, d'argent ou de bronze avec son ruban.
			medal += 1
			local m = MEDALS[(medal - 1) % 3 + 1]
			w.line("Ruban", -1.5, 10.4, -0.25, 7.2, 0.9, "E03C3C", 0)
			w.line("Ruban", 1.5, 10.4, 0.25, 7.2, 0.9, "FFFFFF", 1)
			w.disc("Medaille", 0, 6, 3.4, m[1], 2)
			w.disc("Centre", 0, 6, 2.3, m[2], 3)
		else
			-- Panneau rouge : étoile blanche.
			star(w, 0, 6, 2.8, 0.5, "FFFFFF", 0)
		end
	end

	-- Surfaces de réparation devant les deux buts (les buts sont en x = ±60), comme la ligne médiane.
	for i, s in { -1, 1 } do
		a.group("Sol", "Surface" .. i)
		a.stripe("Surface", s * 44, -20.3, s * 44, 20.3, 0.6, 0.2, LINE)
		a.stripe("Surface", s * 44, -20, s * 56, -20, 0.6, 0.2, LINE)
		a.stripe("Surface", s * 44, 20, s * 56, 20, 0.6, 0.2, LINE)
		a.stripe("SixMetres", s * 54, -9.3, s * 54, 9.3, 0.6, 0.2, LINE)
		a.stripe("SixMetres", s * 54, -9, s * 58.8, -9, 0.6, 0.2, LINE)
		a.stripe("SixMetres", s * 54, 9, s * 58.8, 9, 0.6, 0.2, LINE)
		a.puck("Penalty", s * 49, 0, 1, 0.2, 0, LINE)
		-- Arc de 9 studs autour du point de penalty, seulement hors de la surface (x < 44).
		local spread = math.acos(5 / 9)
		for k = 0, 7 do
			local t1 = math.pi - spread + 2 * spread * k / 8 - 0.01
			local t2 = math.pi - spread + 2 * spread * (k + 1) / 8 + 0.01
			local x1, z1 = s * (49 + 9 * math.cos(t1)), 9 * math.sin(t1)
			local x2, z2 = s * (49 + 9 * math.cos(t2)), 9 * math.sin(t2)
			a.stripe("Arc", x1, z1, x2, z2, 0.6, 0.2, LINE)
		end
	end

	-- Échelles de rythme jaunes et plots de slalom, à 46 studs du centre, loin des canons et des apparitions.
	local function spot(deg: number, r: number, name: string): (Vector3, Vector3, Vector3)
		local d, n = frame(math.rad(deg))
		local c = n * 46
		local p = a.at(c.X, c.Z, 0)
		assert(a.free(p, r), "Sport : " .. name .. " sur un point d'apparition ou devant un canon")
		a.claim(p, r)
		return c, d, n
	end
	for i, deg in { 60, 240 } do
		local c, d, n = spot(deg, 5, "échelle")
		a.group("Sol", "Echelle" .. i)
		for _, side in { -0.9, 0.9 } do
			local p1, p2 = c + n * side - d * 4.6, c + n * side + d * 4.6
			a.stripe("Montant", p1.X, p1.Z, p2.X, p2.Z, 0.2, 0.12, "FFD21F")
		end
		for k = 0, 6 do
			local m = c + d * (-4.5 + 1.5 * k)
			a.stripe("Barreau", m.X - n.X, m.Z - n.Z, m.X + n.X, m.Z + n.Z, 0.2, 0.12, "FFD21F")
		end
	end
	for i, deg in { 120, 300 } do
		local c, d = spot(deg, 6, "slalom")
		a.group("Sol", "Plots" .. i)
		for k = -2, 2 do
			local p = c + d * (2.4 * k)
			local color = if k % 2 == 0 then "FF7A1A" else "FFD21F"
			a.puck("Plot", p.X, p.Z, 1.4, 0.18, 0, color)
			a.puck("Plot", p.X, p.Z, 0.75, 0.12, 0.18, color)
		end
	end
end)

build("Forest", 202, function(a)
	local rng = a.rng
	local IVY = { "3E7A35", "2F5D2A", "4E8B3A" }
	local SHELF = { [2] = true, [8] = true, [12] = true, [16] = true, [20] = true, [24] = true }
	local BLAZE = { [3] = true, [11] = true, [15] = true, [23] = true }
	local POST = { [7] = true, [19] = true }
	for n in SHELF do
		assert(not a.cannonSeg[n], "Forest : canon devant le panneau " .. n)
	end

	for n = 1, 24 do
		a.group("Mur", "Panneau" .. n)
		local w = a.wall(n)
		-- Lierre qui pend du rebord herbu (son haut est caché dessous), une feuille au bout et une sur le côté.
		-- Chaque brin a ses deux couches à lui (au-dessus du poteau indicateur s'il y en a un) : deux pièces plates
		-- qui se croisent dans le même plan scintilleraient.
		for i = 1, rng:NextInteger(0, 2) do
			local base = 2 * (i - 1) + (if POST[n] then 3 else 0)
			local u, len = rng:NextNumber(-6.5, 6.5), rng:NextNumber(2.5, 5)
			local tilt = math.rad(rng:NextNumber(-8, 8))
			local up = Vector2.new(-math.sin(tilt), math.cos(tilt)) -- axe de la liane (u, v), vers le haut
			local mid = Vector2.new(u, 11.7) - up * len / 2
			w.rect("Lierre", mid.X, mid.Y, rng:NextNumber(0.9, 1.5), len, IVY[rng:NextInteger(1, 3)], base, math.deg(tilt), Enum.Material.Grass)
			local tip = mid - up * len / 2
			w.rect("Feuille", tip.X, tip.Y, 0.85, 0.85, "6FA64A", base + 1, 45 + math.deg(tilt))
			local side = if rng:NextNumber() < 0.5 then -1 else 1
			local t = rng:NextNumber(-0.3, 0.2) * len
			w.rect("Feuille", mid.X + up.X * t + side * 0.75, mid.Y + up.Y * t, 0.6, 0.6, "5C9A40", base + 1, 45)
		end
		if SHELF[n] then
			-- Champignons en console, en petite grappe.
			local u0 = rng:NextNumber(-4, 4)
			for k = 1, rng:NextInteger(2, 3) do
				local color = if k % 2 == 0 then "C29A62" else "D8C39A"
				w.shelf("Champignon", u0 + rng:NextNumber(-1, 1), 1.2 + k * 1.1, rng:NextNumber(1.3, 1.9), 0.3, color)
			end
		end
		if BLAZE[n] then
			-- Balise de sentier de grande randonnée : blanc au-dessus du rouge.
			local u = rng:NextNumber(-4, 4)
			w.rect("Balise", u, 5.9, 1.8, 0.55, "F4F1E8", 0)
			w.rect("Balise", u, 5.35, 1.8, 0.55, "D42E2E", 0)
		end
		if POST[n] then
			-- Poteau indicateur : deux planches fléchées, l'une vers la droite, l'autre vers la gauche.
			w.rect("Poteau", 0, 4.6, 0.45, 5.2, "5A3E26", 0, 0, Enum.Material.Wood)
			for _, b in { { 0.4, 6.2, 3, 1 }, { -0.4, 4.8, -4, -1 } } do
				local cu, cv, ang, dir = b[1], b[2], math.rad(b[3]), b[4]
				local function pt(x: number, y: number): (number, number)
					return cu + x * math.cos(ang) - y * math.sin(ang), cv + x * math.sin(ang) + y * math.cos(ang)
				end
				w.rect("Planche", cu, cv, 4.4, 1.2, "C9A46C", 1, b[3], Enum.Material.Wood)
				local tx, ty = pt(1.6 * dir, 0)
				local sx, sy = pt(-1.6 * dir, 0)
				w.line("Fleche", sx, sy, tx, ty, 0.22, "3B2A1A", 2)
				for _, k in { 1, -1 } do
					local hx, hy = pt(1.05 * dir, 0.42 * k)
					w.line("Fleche", tx, ty, hx, hy, 0.22, "3B2A1A", 2)
				end
			end
		end
	end

	-- Flèches de piste sur un cercle de 45 studs, toutes dans le même sens de tour : en bâtons, puis en cailloux.
	local PEBBLE = { "8A8C86", "9C9E97", "7A7D75" }
	local c35, s35 = math.cos(math.rad(35)), math.sin(math.rad(35))
	for k = 0, 7 do
		local ang
		for _, shift in { 0, 7, -7, 14, -14, 21, -21 } do
			local t = math.rad(22.5 + 45 * k + shift)
			if a.free(a.at(45 * math.cos(t), 45 * math.sin(t), 0), 3) then
				ang = t
				break
			end
		end
		assert(ang, "Forest : pas de place pour la flèche " .. k + 1)
		local d, n = frame(ang)
		local c = n * 45
		a.claim(a.at(c.X, c.Z, 0), 3)
		local tip = c + d * 2.1
		a.group("Sol", "Fleche" .. k + 1)
		if k % 2 == 0 then
			local tail = c - d * 2.1
			a.stick("Baton", tail.X, tail.Z, tip.X, tip.Z, 0.3, 0, "4B3626", Enum.Material.Wood)
			for _, side in { 1, -1 } do
				local e = tip - (d * c35 + n * side * s35) * 1.7
				a.stick("Baton", tip.X, tip.Z, e.X, e.Z, 0.26, 0, "5C4330", Enum.Material.Wood)
			end
		else
			local spots = { c - d * 2.1, c - d * 1.05, c, c + d * 1.05, tip }
			for _, side in { 1, -1 } do
				table.insert(spots, tip - (d * c35 + n * side * s35) * 1.3)
			end
			for _, p in spots do
				local size = rng:NextNumber(0.6, 0.8)
				a.puck("Caillou", p.X, p.Z, size, rng:NextNumber(0.16, 0.26), 0, PEBBLE[rng:NextInteger(1, 3)], Enum.Material.Slate)
			end
		end
	end

	-- Ronds de champignons (ronds de sorcières) aux chapeaux couleur de la forêt magique.
	local CAPS = { { "2FD6C8", "B98CFF" }, { "FF7AD9", "B98CFF" } }
	for i = 1, 2 do
		local p = a.freeSpot(14, 42, 4.5)
		assert(p, "Forest : pas de place pour le rond de champignons " .. i)
		local rel = p - a.center
		a.group("Sol", "RondChampignons" .. i)
		local phase = rng:NextNumber(0, 2 * math.pi)
		for k = 1, 9 do
			local t = phase + 2 * math.pi * k / 9 + rng:NextNumber(-0.12, 0.12)
			local r = 3 + rng:NextNumber(-0.3, 0.3)
			local x, z = rel.X + r * math.cos(t), rel.Z + r * math.sin(t)
			local h = rng:NextNumber(0.22, 0.34)
			a.puck("Pied", x, z, 0.24, h, 0, "F2EBDD")
			a.puck("Chapeau", x, z, rng:NextNumber(0.65, 0.9), 0.18, h, CAPS[i][k % 2 + 1])
		end
	end

	-- Feuilles mortes éparpillées, juste au-dessus des plaques d'herbe (posées à 0.065 du sol).
	local LEAF = { "D4A444", "C8702E", "9A5A2A" }
	a.group("Sol", "FeuillesMortes")
	for _ = 1, 24 do
		local p = a.freeSpot(6, 55, 0.6)
		if p then
			local h = rng:NextNumber(0.04, 0.06)
			local cf = CFrame.new(p + Vector3.new(0, 0.08 + h / 2, 0)) * CFrame.Angles(0, rng:NextNumber(0, 2 * math.pi), 0)
			a.part("Feuille", Vector3.new(0.75, h, 0.45), cf, LEAF[rng:NextInteger(1, 3)])
		end
	end
end)
