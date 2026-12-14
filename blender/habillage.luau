-- Habillage de l'intérieur des arènes Sport, Forêt, Néon et Gladiateur : dessins plats sur la face intérieure du mur
-- et marquages au sol, en blocs et cylindres lisses (peu de triangles, presque aucun appel de dessin en plus sur
-- téléphone).
-- Sport : buts dessinés autour des canons des panneaux 1 et 13, paniers de basket au-dessus des canons 7 et 19,
--   tableaux des scores, tableaux du coach, maillots numérotés, podiums avec coupe, haltères, crosses de hockey et
--   écharpes de supporter ; au sol, surfaces de réparation, points et arcs de penalty, échelles de rythme et plots.
-- Forêt : lierre qui pend du rebord, champignons en console, balises de sentier blanc et rouge, poteaux indicateurs ;
--   au sol, flèches de piste (en bâtons ou en cailloux) qui font le tour, ronds de champignons et feuilles mortes.
-- Néon : bande violette, enseignes au néon (égaliseur, cœur, éclair, vinyle, notes, étoile, bouton lecture, casque,
--   onde) et chevrons roses au-dessus des canons ; au sol, médaillon lumineux au centre, deux pistes de danse dans
--   les cases de la grille et chevrons qui font le tour.
-- Gladiateur : liserés dorés autour de la bande rouge, plaques en chiffres romains au-dessus des canons, trophées
--   d'armes à côté des boucliers, traits de comptage près des portes ; au sol, traces de roues, lances brisées,
--   boucliers tombés et couronne de laurier au centre.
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
		local p = flat(c:GetBoundingBox().Position) -- le pivot est loin derrière le mur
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
		-- u d'un point du monde (pour se caler sur un canon).
		function w.u(p: Vector3): number
			return (p - face):Dot(tangent)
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

-- Nombre en chiffres à sept segments (comme un tableau d'affichage), haut de `h`, trait `t`, centré en (u, v).
-- Les traits verticaux vont jusqu'au milieu : le 1, le 7 et le 0 n'ont pas de trou.
local SEGMENTS = {
	["0"] = "abcdef",
	["1"] = "bc",
	["2"] = "abdeg",
	["3"] = "abcdg",
	["4"] = "bcfg",
	["5"] = "acdfg",
	["6"] = "acdefg",
	["7"] = "abc",
	["8"] = "abcdefg",
	["9"] = "abcdfg",
}
local function digits(w, text: string, u, v, h, t, color, layer, material: Enum.Material?)
	local cw = h / 2
	local vl, vc = h / 2 - t, h / 4 - t / 2 -- longueur et hauteur des traits verticaux
	for i = 1, #text do
		local ch = text:sub(i, i)
		local x = u + (i - (#text + 1) / 2) * cw * 1.5
		local side = if ch == "1" then 0 else cw / 2 - t / 2 -- le 1 est centré
		local seg = {
			a = { x, v + h / 2 - t / 2, cw, t },
			g = { x, v, cw, t },
			d = { x, v - h / 2 + t / 2, cw, t },
			f = { x - side, v + vc, t, vl },
			b = { x + side, v + vc, t, vl },
			e = { x - side, v - vc, t, vl },
			c = { x + side, v - vc, t, vl },
		}
		for s in SEGMENTS[ch]:gmatch(".") do
			local r = seg[s]
			w.rect("Chiffre", r[1], r[2], r[3], r[4], color, layer, 0, material)
		end
	end
end

-- Flèche de (u1, v1) à (u2, v2), pointe comprise.
local function arrow(w, u1, v1, u2, v2, wd, color, layer)
	w.line("Fleche", u1, v1, u2, v2, wd, color, layer)
	local a = math.atan2(v2 - v1, u2 - u1)
	for _, s in { 1, -1 } do
		local b = a + math.pi + s * math.rad(30)
		w.line("Fleche", u2, v2, u2 + 0.45 * math.cos(b), v2 + 0.45 * math.sin(b), wd, color, layer)
	end
end

-- Sens de la marche `d` et côté `n` (vers le mur) au point d'angle `ang` (radians) d'un cercle autour du centre.
local function frame(ang: number): (Vector3, Vector3)
	return Vector3.new(-math.sin(ang), 0, math.cos(ang)), Vector3.new(math.cos(ang), 0, math.sin(ang))
end

build("Sport", 201, function(a)
	local LINE = a.arena.Decor.MidLine.Color:ToHex() -- même blanc que la ligne médiane
	local BLUE = a.arena.Wall.WallSegment2.Color:ToHex() -- couleurs des panneaux, pour les équipes
	local RED = a.arena.Wall.WallSegment1.Color:ToHex()
	local NAVY, DARK, WOOD = "1E2230", "1A1A1A", "B07A45"
	local JERSEYS = { { "FFFFFF", RED }, { RED, "FFFFFF" }, { "FFD21F", NAVY } } -- maillot, liseré et numéro
	local NUMBERS = { "10", "7", "9", "5", "11", "8", "3", "4" }
	for _, n in { 1, 7, 13, 19 } do
		assert(a.cannonSeg[n], "Sport : un canon est attendu devant le panneau " .. n)
	end

	-- Les deux moitiés du mur (panneaux 1 à 12 et 13 à 24) portent les mêmes dessins.
	local jersey = 0
	for n = 1, 24 do
		a.group("Mur", "Panneau" .. n)
		local w = a.wall(n)
		local k = (n - 1) % 12 + 1
		if k == 1 then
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
		elseif k == 7 then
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
		elseif k == 4 then
			-- Tableau des scores : boîtier, écran, couleurs des deux équipes et score lumineux.
			local score = if n == 4 then { "2", "1" } else { "3", "2" }
			w.rect("Boitier", 0, 7.4, 10, 6, "3A4150", 0)
			w.rect("Ecran", 0, 7.4, 9.4, 5.4, "101217", 1)
			for i, s in { -1, 1 } do
				w.rect("Equipe", s * 2.4, 9.45, 3.2, 0.5, if s < 0 then BLUE else RED, 2)
				digits(w, score[i], s * 2.4, 6.9, 3, 0.45, "FFD21F", 2, Enum.Material.Neon)
			end
			w.rect("Tiret", 0, 6.9, 0.9, 0.4, "FFD21F", 2, 0, Enum.Material.Neon)
		elseif k == 10 then
			-- Tableau du coach : terrain à la craie, joueurs en ronds et en croix, flèches de l'action.
			local BOARD, CHALK = "2F6B4A", "F2F2F2"
			w.rect("Cadre", 0, 7, 9.6, 6.6, "8A6A45", 0)
			w.rect("Tableau", 0, 7, 9, 6, BOARD, 1)
			for _, s in { -1, 1 } do
				w.line("Craie", -4, s * 2.5 + 7, 4, s * 2.5 + 7, 0.12, CHALK, 2)
				w.line("Craie", s * 4, 4.5, s * 4, 9.5, 0.12, CHALK, 2)
				w.line("Craie", s * 4, 5.8, s * 3, 5.8, 0.12, CHALK, 2)
				w.line("Craie", s * 3, 5.8, s * 3, 8.2, 0.12, CHALK, 2)
				w.line("Craie", s * 3, 8.2, s * 4, 8.2, 0.12, CHALK, 2)
			end
			w.disc("Rond", 0, 7, 1.8, CHALK, 2)
			w.disc("Rond", 0, 7, 1.56, BOARD, 3)
			w.line("Craie", 0, 4.5, 0, 9.5, 0.12, CHALK, 4)
			for _, p in { { -2.3, 8.3 }, { -2.3, 5.7 }, { -1.5, 7 } } do
				w.disc("Rond", p[1], p[2], 0.8, "5AA9FF", 4)
				w.disc("Rond", p[1], p[2], 0.52, BOARD, 5)
			end
			for _, p in { { 1.6, 8.2 }, { 1.5, 5.8 }, { 2.4, 7 } } do
				w.line("Croix", p[1] - 0.3, p[2] - 0.3, p[1] + 0.3, p[2] + 0.3, 0.16, "FF5A5A", 4)
				w.line("Croix", p[1] - 0.3, p[2] + 0.3, p[1] + 0.3, p[2] - 0.3, 0.16, "FF5A5A", 4)
			end
			arrow(w, -1.8, 5.55, 0.8, 5, 0.12, "FFE066", 6)
			arrow(w, -1.05, 7.3, 0.9, 8.6, 0.12, "FFE066", 6)
		elseif k == 3 then
			-- Podium 1, 2, 3, et la coupe sur la plus haute marche.
			for _, s in { { 0, 3.4, "F2C230", "1" }, { -2.7, 2.4, "C9D1D9", "2" }, { 2.7, 1.8, "C27C3A", "3" } } do
				w.rect("Marche", s[1], 3.2 + s[2] / 2, 2.6, s[2], s[3], 0)
				digits(w, s[4], s[1], 3.2 + s[2] / 2, 1.3, 0.28, NAVY, 1)
			end
			local GOLD, SHADE = "F2C230", "C9971A"
			w.rect("Socle", 0, 6.8, 1.5, 0.4, "5A3E26", 0)
			w.rect("Pied", 0, 7.45, 0.35, 0.9, GOLD, 0)
			w.rect("Noeud", 0, 7.55, 0.75, 0.22, SHADE, 1)
			w.rect("Coupe", 0, 8.15, 1, 0.5, GOLD, 0)
			w.rect("Coupe", 0, 8.95, 1.8, 1.1, GOLD, 0)
			w.rect("Bord", 0, 9.55, 2.1, 0.22, SHADE, 1)
			w.rect("Reflet", -0.45, 8.9, 0.2, 0.75, "FFE58A", 1)
			for _, s in { -1, 1 } do
				w.line("Anse", s * 0.85, 9.25, s * 1.4, 9.25, 0.2, GOLD, 0)
				w.line("Anse", s * 1.4, 9.25, s * 1.4, 8.7, 0.2, GOLD, 0)
				w.line("Anse", s * 1.4, 8.7, s * 0.55, 8.25, 0.2, GOLD, 0)
			end
		elseif k == 5 then
			-- Haltère : barre, bagues et disques de fonte.
			w.rect("Barre", 0, 6.5, 8.6, 0.35, "9AA1A9", 0)
			for _, s in { -1, 1 } do
				w.rect("Bague", s * 1.75, 6.5, 0.3, 0.9, "9AA1A9", 1)
				w.rect("Disque", s * 2.35, 6.5, 0.75, 3.4, NAVY, 1)
				w.rect("Disque", s * 3.2, 6.5, 0.65, 2.5, "323A4D", 1)
				w.rect("Reflet", s * 2.35 - 0.2, 6.5, 0.12, 2.6, "4A5570", 2)
			end
		elseif k == 9 then
			-- Crosses de hockey croisées (ruban noir au manche et à la lame) et palet.
			for i, s in { -1, 1 } do
				w.line("Crosse", -s * 3, 9.6, s * 1.9, 3.9, 0.36, WOOD, i - 1)
				w.line("Lame", s * 1.75, 3.75, s * 3.5, 3.95, 0.6, WOOD, i - 1)
				w.line("Ruban", s * 2.3, 3.81, s * 3.2, 3.92, 0.6, DARK, 2)
				w.line("Ruban", -s * 3, 9.6, -s * 2.35, 8.85, 0.38, DARK, 2)
			end
			w.disc("Palet", 0, 3.3, 1.1, DARK, 0)
		elseif k == 11 then
			-- Écharpe de supporter bleu et blanc, avec ses franges.
			local u1, v1, u2, v2 = -5.2, 8.4, 5.2, 6.6
			local len = math.sqrt((u2 - u1) ^ 2 + (v2 - v1) ^ 2)
			local du, dv = (u2 - u1) / len, (v2 - v1) / len
			w.line("Echarpe", u1, v1, u2, v2, 1.5, BLUE, 0)
			for i = 1, 4 do
				local t = len * i / 5
				w.rect("Bande", u1 + du * t, v1 + dv * t, 0.9, 1.5, "FFFFFF", 1, math.deg(math.atan2(dv, du)))
			end
			for _, e in { { u1, v1, -1 }, { u2, v2, 1 } } do
				for i = -1.5, 1.5 do
					local su, sv = e[1] - dv * 0.4 * i, e[2] + du * 0.4 * i
					w.line("Frange", su, sv, su + du * e[3] * 0.7, sv + dv * e[3] * 0.7, 0.14, "FFFFFF", 0)
				end
			end
		else
			-- Maillot numéroté : manches, col en V, revers et bas de couleur.
			jersey += 1
			local c = JERSEYS[(jersey - 1) % 3 + 1]
			w.rect("Maillot", 0, 5.6, 3.4, 4.2, c[1], 0)
			for _, s in { -1, 1 } do
				w.line("Manche", s * 1.3, 7.1, s * 2.9, 6, 1.3, c[1], 0)
				local L = math.sqrt(1.6 ^ 2 + 1.1 ^ 2)
				local du, dv = s * 1.6 / L, -1.1 / L
				local cu, cv = s * 2.9 - du * 0.2, 6 - dv * 0.2
				w.line("Revers", cu + dv * 0.65, cv - du * 0.65, cu - dv * 0.65, cv + du * 0.65, 0.28, c[2], 1)
				w.line("Col", s * 0.65, 7.58, 0, 7.05, 0.25, c[2], 1)
			end
			w.rect("Bas", 0, 3.7, 3.4, 0.3, c[2], 1)
			digits(w, NUMBERS[jersey], 0, 5.3, 2.2, 0.38, c[2], 1)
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

-- Néon et Gladiateur : chaque dessin du mur est une liste de traits (u, v) autour du centre `u0` du panneau.
-- Trait de (u1, v1) à (u2, v2), allongé d'une demi-largeur aux deux bouts : les angles se rejoignent sans trou.
local function tube(w, u1, v1, u2, v2, wd, color, layer)
	local du, dv = u2 - u1, v2 - v1
	local k = wd / 2 / math.sqrt(du * du + dv * dv)
	return w.line("Trait", u1 - du * k, v1 - dv * k, u2 + du * k, v2 + dv * k, wd, color, layer)
end
-- Ligne brisée (fermée si `closed`) ; renvoie ses pièces.
local function poly(w, pts, wd, color, layer, closed: boolean?): { BasePart }
	local list = {}
	for i = 1, #pts - (if closed then 0 else 1) do
		local p, q = pts[i], pts[i % #pts + 1]
		table.insert(list, tube(w, p[1], p[2], q[1], q[2], wd, color, layer))
	end
	return list
end
local function glow(parts: { BasePart })
	for _, p in parts do
		p.Material = Enum.Material.Neon
	end
end

build("Neon", 203, function(a)
	local rng = a.rng
	local CYAN, VIOLET, PINK, YELLOW = "00E5FF", "9D4DFF", "FF3FD1", "FFE14D"
	local seg1 = a.arena.Wall.WallSegment1
	local WALL, NIGHT = seg1.Color:ToHex(), a.arena.Floor.Color:ToHex()
	local T = 0.22 -- largeur d'un tube néon
	-- Pièce couleur du mur posée sur un tube : fait le creux d'un dessin.
	local function hollow(p: BasePart)
		p.Material = seg1.Material
	end
	local function lit(p: BasePart): BasePart
		p.Material = Enum.Material.Neon
		return p
	end

	-- Enseignes au néon, centrées en (u0, 6.3), entre v 3.6 et 9 et à moins de 3.7 studs de u0.
	local SIGNS = {
		function(w, u0) -- égaliseur
			for i, h in { 1.8, 3.2, 4.6, 3.8, 2.6, 4.2, 2.2 } do
				local u = u0 + i - 4
				lit(w.rect("Barre", u, 3.8 + h / 2, 0.7, h, CYAN, 0))
				lit(w.rect("Crete", u, 3.8 + h + 0.25, 0.7, 0.3, PINK, 0))
			end
		end,
		function(w, u0) -- double croche
			for _, n in { { -1.6, 4.6, -1, 8 }, { 1.4, 4.1, 2, 7.5 } } do
				lit(w.disc("Note", u0 + n[1], n[2], 1.3, VIOLET, 0))
				lit(w.line("Hampe", u0 + n[3], n[2], u0 + n[3], n[4], T, VIOLET, 0))
			end
			lit(w.line("Barre", u0 - 1.1, 7.98, u0 + 2.1, 7.48, 0.5, VIOLET, 0))
			lit(w.line("Barre", u0 - 1.1, 7.28, u0 + 2.1, 6.78, 0.4, VIOLET, 0))
		end,
		function(w, u0) -- éclair
			local pts = { { 0.6, 9 }, { -1.6, 5.8 }, { 0, 5.8 }, { -0.8, 3.6 }, { 1.8, 7 }, { 0.2, 7 }, { 1.4, 9 } }
			for _, p in pts do
				p[1] += u0
			end
			glow(poly(w, pts, T, YELLOW, 0, true))
		end,
		function(w, u0) -- disque vinyle
			for i, d in { { 5, CYAN }, { 4.56 }, { 3.4, VIOLET }, { 3.06 }, { 1.5, PINK }, { 0.3 } } do
				local p = w.disc("Vinyle", u0, 6.3, d[1], d[2] or WALL, i - 1)
				if d[2] then
					lit(p)
				else
					hollow(p)
				end
			end
		end,
		function(w, u0) -- cœur : deux ronds et un carré sur la pointe, le creux par-dessus
			for layer, h in { { 3, 1.06, 7.26, 6.2, PINK }, { 2.4, 0.849, 7.189, 6.34, WALL } } do
				local parts = {
					w.disc("Coeur", u0 - h[2], h[3], h[1], h[5], layer - 1),
					w.disc("Coeur", u0 + h[2], h[3], h[1], h[5], layer - 1),
					w.rect("Coeur", u0, h[4], h[1], h[1], h[5], layer - 1, 45),
				}
				for _, p in parts do
					if layer == 1 then
						lit(p)
					else
						hollow(p)
					end
				end
			end
		end,
		function(w, u0) -- bouton lecture
			glow(poly(w, { { u0 - 3, 4.2 }, { u0 + 3, 4.2 }, { u0 + 3, 8.4 }, { u0 - 3, 8.4 } }, T, CYAN, 0, true))
			glow(poly(w, { { u0 - 0.9, 7.6 }, { u0 - 0.9, 5 }, { u0 + 1.4, 6.3 } }, T, PINK, 0, true))
		end,
		function(w, u0) -- casque
			local arc = {}
			for k = 0, 6 do
				local t = math.pi * k / 6
				table.insert(arc, { u0 + 2.4 * math.cos(t), 6.2 + 2.4 * math.sin(t) })
			end
			glow(poly(w, arc, T, VIOLET, 0))
			for _, s in { -1, 1 } do
				lit(w.rect("Ecouteur", u0 + s * 2.4, 5.6, 1.1, 2, CYAN, 1))
				lit(w.rect("Coussin", u0 + s * 1.75, 5.6, 0.35, 1.4, PINK, 0))
			end
		end,
		function(w, u0) -- onde
			local pts = {}
			for k = 0, 14 do
				local u = -3.6 + 7.2 * k / 14
				table.insert(pts, { u0 + u, 6.3 + 1.3 * math.sin(2 * math.pi * u / 3.6) })
			end
			glow(poly(w, pts, T, CYAN, 0))
		end,
		function(w, u0) -- étoile
			local pts = {}
			for k = 0, 9 do
				local t, r = math.pi / 2 + k * math.pi / 5, if k % 2 == 0 then 2.6 else 1.05
				table.insert(pts, { u0 + r * math.cos(t), 6.3 + r * math.sin(t) })
			end
			glow(poly(w, pts, T, YELLOW, 0, true))
		end,
	}

	local count = 0
	for n = 1, 24 do
		a.group("Mur", "Panneau" .. n)
		local w = a.wall(n)
		lit(w.rect("Bande", 0, 9.6, 15.8, 0.3, VIOLET, 0))
		local u0: number? = 0
		if a.cannonSeg[n] then
			-- Le canon le plus proche du panneau : chevrons au-dessus, enseigne à côté s'il y a la place.
			local cu = math.huge
			for _, c in a.arena.Cannons:GetChildren() do
				local u = w.u(c:GetBoundingBox().Position)
				if math.abs(u) < math.abs(cu) then
					cu = u
				end
			end
			local x = math.clamp(cu, -6.3, 6.3)
			for _, v in { 8.5, 7.6 } do
				glow(poly(w, { { x - 0.9, v + 0.45 }, { x, v - 0.35 }, { x + 0.9, v + 0.45 } }, T, PINK, 0))
			end
			u0 = if math.abs(cu) > 2.5 then cu - 6.5 * math.sign(cu) else nil
		end
		if u0 then
			SIGNS[count % #SIGNS + 1](w, u0)
			count += 1
		end
	end

	-- Points lumineux du sol (blender/details.luau) : rien ne se pose dessus.
	for _, l in a.arena.Decor:GetDescendants() do
		if l:IsA("Attachment") and l.Name:match("^Lueur") then
			local p = l.WorldPosition
			a.claim(a.at(p.X - a.center.X, p.Z - a.center.Z, 0), 1)
		end
	end

	-- Médaillon au centre : anneaux lumineux et étoile rose.
	assert(a.free(a.at(0, 0, 0), 7), "Neon : le centre n'est pas libre")
	a.claim(a.at(0, 0, 0), 7)
	a.group("Sol", "Medaillon")
	local refl = a.arena.Floor.Reflectance
	for _, r in { { 14, 0.08, 0, CYAN }, { 13.2, 0.04, 0.06 }, { 9, 0.04, 0.08, VIOLET }, { 8.4, 0.04, 0.1 } } do
		local p = a.puck("Anneau", 0, 0, r[1], r[2], r[3], r[4] or NIGHT)
		if r[4] then
			lit(p)
		else
			p.Reflectance = refl
		end
	end
	for k = 0, 9 do
		local function pt(i: number): (number, number)
			local t, r = -math.pi / 2 + i * math.pi / 5, if i % 2 == 0 then 3.4 else 1.4
			return r * math.cos(t), r * math.sin(t)
		end
		local x1, z1 = pt(k)
		local x2, z2 = pt(k + 1)
		local dx, dz = x2 - x1, z2 - z1
		local e = 0.15 / math.sqrt(dx * dx + dz * dz)
		local p = lit(a.stripe("Etoile", x1 - dx * e, z1 - dz * e, x2 + dx * e, z2 + dz * e, 0.3, 0.04, PINK))
		p.Position += Vector3.new(0, 0.12, 0)
	end

	-- Deux pistes de danse de 3 × 3 dalles, dans des cases de la grille loin l'une de l'autre.
	local cells = {}
	for _, x in { -42, -30, -18, -6, 6, 18, 30, 42 } do
		for _, z in { -42, -30, -18, -6, 6, 18, 30, 42 } do
			local p = a.at(x, z, 0)
			if math.sqrt(x * x + z * z) <= 48 and a.free(p, 7.6) then
				table.insert(cells, p)
			end
		end
	end
	local first = cells[rng:NextInteger(1, #cells)]
	local picked = { first }
	for _ = 1, 300 do
		local c = cells[rng:NextInteger(1, #cells)]
		if (c - first).Magnitude > 40 then
			table.insert(picked, c)
			break
		end
	end
	assert(#picked == 2, "Neon : pas de place pour deux pistes de danse")
	local TILES = { CYAN, VIOLET, PINK }
	for i, c in picked do
		a.claim(c, 5.5)
		a.group("Sol", "PisteDeDanse" .. i)
		for x = -1, 1 do
			for z = -1, 1 do
				local cf = CFrame.new(c + Vector3.new(x * 3.6, 0.025, z * 3.6))
				local p = a.part("Dalle", Vector3.new(3.4, 0.03, 3.4), cf, TILES[(x + z + 3) % 3 + 1], Enum.Material.Neon)
				p.Transparency = 0.5
			end
		end
	end

	-- Doubles chevrons roses sur un cercle de 45 studs, tous dans le même sens de tour.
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
		assert(ang, "Neon : pas de place pour le chevron " .. k + 1)
		local d, n = frame(ang)
		local c = n * 45
		a.claim(a.at(c.X, c.Z, 0), 3)
		a.group("Sol", "Chevron" .. k + 1)
		for _, s in { -0.5, 0.9 } do
			local tip = c + d * s
			for _, side in { 1, -1 } do
				local back = d * c35 + n * side * s35
				local p1, p2 = tip + back * 0.17, tip - back * 1.4
				local p = lit(a.stripe("Chevron", p1.X, p1.Z, p2.X, p2.Z, 0.35, 0.04, PINK))
				p.Position += Vector3.new(0, 0.045, 0)
				p.Transparency = 0.35
			end
		end
	end
end)

build("Gladiator", 204, function(a)
	local rng = a.rng
	local GOLD, BRONZE, DARK, RED = "D4A537", "B0753A", "7E5426", "8E1F1A"
	local WOOD, STEEL, LAUREL = "6B4A2B", "A9AFB7", "4F6B2E"
	local SHIELD_LEFT = { [5] = true, [8] = true, [11] = true, [17] = true, [20] = true, [23] = true } -- bouclier à droite
	local SHIELD_RIGHT = { [6] = true, [9] = true, [12] = true, [21] = true, [24] = true } -- (18 : mur fissuré)
	local TALLY = { [2] = true, [14] = true }
	-- Losange (carré sur la pointe) de côté `s`, sa diagonale dans la direction `deg`.
	local function diamond(w, u, v, s, deg, color, layer)
		return w.rect("Pointe", u, v, s, s, color, layer, deg + 45)
	end
	-- Chiffres romains (I et V seulement), hauts de 1 stud.
	local function roman(w, text: string, u, v, color, layer)
		local WIDTH = { I = 0.18, V = 0.7 }
		local total = -0.22
		for ch in text:gmatch(".") do
			total += WIDTH[ch] + 0.22
		end
		local x = u - total / 2
		for ch in text:gmatch(".") do
			local c = x + WIDTH[ch] / 2
			if ch == "I" then
				w.rect("Chiffre", c, v, 0.18, 1, color, layer)
			else
				w.line("Chiffre", c - 0.27, v + 0.5, c, v - 0.45, 0.18, color, layer)
				w.line("Chiffre", c + 0.27, v + 0.5, c, v - 0.45, 0.18, color, layer)
			end
			x += WIDTH[ch] + 0.22
		end
	end
	-- Épée courte (glaive) de la garde vers la pointe : poignée, garde, pommeau, lame.
	local function gladius(w, hu, hv, tu, tv, layer)
		local du, dv = tu - hu, tv - hv
		local len = math.sqrt(du * du + dv * dv)
		du, dv = du / len, dv / len
		local deg = math.deg(math.atan2(dv, du))
		w.line("Poignee", hu, hv, hu + du * 0.9, hv + dv * 0.9, 0.28, WOOD, layer)
		w.rect("Garde", hu + du * 0.95, hv + dv * 0.95, 0.3, 1.3, GOLD, layer + 1, deg)
		w.disc("Pommeau", hu, hv, 0.45, GOLD, layer + 1)
		w.line("Lame", hu + du * 1.05, hv + dv * 1.05, hu + du * 4.3, hv + dv * 4.3, 0.5, STEEL, layer)
		diamond(w, hu + du * 4.3, hv + dv * 4.3, 0.354, deg, STEEL, layer)
	end

	-- Trophées d'armes sur la moitié libre des panneaux à bouclier, centrés en (cu, 6.1).
	local TROPHIES = {
		function(w, cu) -- lances croisées et bouclier rond
			for i, s in { 1, -1 } do
				local u1, u2 = cu - 1.9 * s, cu + 1.9 * s
				w.line("Hampe", u1, 3.6, u2, 7.9, 0.2, WOOD, i - 1)
				local deg = math.deg(math.atan2(4.3, u2 - u1))
				local du, dv = (u2 - u1) / 5.75, 4.3 / 5.75
				diamond(w, u2 + du * 0.35, 7.9 + dv * 0.35, 0.6, deg, STEEL, i)
			end
			for i, d in { { 2.6, BRONZE }, { 2.1, DARK }, { 0.6, GOLD } } do
				w.disc("Bouclier", cu, 5.9, d[1], d[2], i + 1)
			end
		end,
		function(w, cu) -- glaives croisés
			gladius(w, cu + 1.5, 4.2, cu - 1.3, 8, 0)
			gladius(w, cu - 1.5, 4.2, cu + 1.3, 8, 2)
		end,
		function(w, cu) -- couronne de laurier et ruban
			for _, s in { -1, 1 } do
				for k = 0, 5 do
					local t = math.rad(-90 + s * (25 + 27 * k))
					local r = if k % 2 == 0 then 2.15 else 1.75
					local tilt = if k % 2 == 0 then 30 else -30
					w.rect("Feuille", cu + r * math.cos(t), 6.1 + r * math.sin(t), 0.75, 0.32, LAUREL, 0, math.deg(t) + 90 + s * tilt)
				end
			end
			for _, s in { -1, 1 } do
				w.line("Ruban", cu, 4.35, cu + 0.6 * s, 3.5, 0.22, RED, 1)
			end
			w.disc("Noeud", cu, 4.35, 0.4, RED, 1)
		end,
		function(w, cu) -- trident et filet
			for k = -1, 1 do
				w.line("Filet", cu - 1.2 + k * 0.8, 3.9, cu + 1.2 + k * 0.8, 6.1, 0.08, "8A7A5A", 0)
				w.line("Filet", cu + 1.2 + k * 0.8, 3.9, cu - 1.2 + k * 0.8, 6.1, 0.08, "8A7A5A", 0)
			end
			w.line("Filet", cu - 2, 6.1, cu + 2, 6.1, 0.1, "8A7A5A", 0)
			local bu, bv, tu, tv = cu + 0.6, 3.8, cu - 0.4, 7.3
			w.line("Hampe", bu, bv, tu, tv, 0.2, WOOD, 1)
			local len = math.sqrt((tu - bu) ^ 2 + (tv - bv) ^ 2)
			local du, dv = (tu - bu) / len, (tv - bv) / len
			w.line("Traverse", tu + dv * 0.8, tv - du * 0.8, tu - dv * 0.8, tv + du * 0.8, 0.18, STEEL, 2)
			for k = -1, 1 do
				local su, sv = tu + dv * 0.7 * k, tv - du * 0.7 * k
				w.line("Dent", su, sv, su + du * 0.9, sv + dv * 0.9, 0.16, STEEL, 2)
			end
		end,
	}

	local plates, trophy = 0, 0
	for n = 1, 24 do
		a.group("Mur", "Panneau" .. n)
		local w = a.wall(n)
		-- Liserés dorés au-dessus et au-dessous de la bande rouge.
		w.rect("Lisere", 0, 9, 15.8, 0.12, GOLD, 0, 0, Enum.Material.Metal)
		w.rect("Lisere", 0, 10.65, 15.8, 0.12, GOLD, 0, 0, Enum.Material.Metal)
		if a.cannonSeg[n] then
			-- Plaque à oreilles (tabula ansata) numérotée au-dessus du canon.
			plates += 1
			w.rect("Plaque", 0, 7.75, 3.8, 1.7, GOLD, 0, 0, Enum.Material.Metal)
			for _, s in { -1, 1 } do
				w.rect("Plaque", s * 2, 7.75, 1, 1, GOLD, 0, 45, Enum.Material.Metal)
			end
			w.rect("Plaque", 0, 7.75, 3.5, 1.4, "5C3D1E", 1)
			roman(w, ({ "I", "II", "III", "IV", "V", "VI", "VII", "VIII" })[plates], 0, 7.75, GOLD, 2)
		end
		if SHIELD_LEFT[n] or SHIELD_RIGHT[n] then
			trophy += 1
			TROPHIES[(trophy - 1) % #TROPHIES + 1](w, if SHIELD_LEFT[n] then -3.6 else 3.6)
		end
		if TALLY[n] then
			-- Traits de comptage gravés près de la porte : deux paquets de cinq et trois traits.
			for _, u0 in { -5, -3.4 } do
				for k = 0, 3 do
					w.rect("Trait", u0 + 0.3 * k, 5.2, 0.14, 1, "6E6253", 0)
				end
				w.line("Trait", u0 - 0.2, 4.8, u0 + 1.1, 5.6, 0.14, "6E6253", 0)
			end
			for _, u in { -1.8, -1.5, -1.2 } do
				w.rect("Trait", u, 5.2, 0.14, 1, "6E6253", 0)
			end
		end
	end
	assert(plates == 8, "Gladiator : 8 canons attendus")

	-- Ornières de char : trois arcs de deux traces parallèles, effacées par endroits.
	a.group("Sol", "Ornieres")
	for i = 0, 2 do
		local start = math.rad(120 * i + rng:NextNumber(0, 70))
		for _, r in { 44.2, 45.8 } do
			for k = 0, 9 do
				local t1, t2 = start + math.rad(5 * k), start + math.rad(5 * k + 5)
				local mid = a.at(r * math.cos((t1 + t2) / 2), r * math.sin((t1 + t2) / 2), 0)
				if a.free(mid, 0.4) and rng:NextNumber() > 0.15 then
					local p = a.stripe("Orniere", r * math.cos(t1), r * math.sin(t1), r * math.cos(t2), r * math.sin(t2), 0.3, 0.03, "B08A55")
					p.Position += Vector3.new(0, 0.025, 0)
				end
			end
		end
	end

	-- Lances brisées : la moitié avec la pointe, et le bout de la hampe un peu plus loin.
	for i = 1, 3 do
		local p = a.freeSpot(16, 50, 3)
		assert(p, "Gladiator : pas de place pour la lance " .. i)
		local rel = p - a.center
		local t = rng:NextNumber(0, 2 * math.pi)
		local d, n = Vector3.new(math.cos(t), 0, math.sin(t)), Vector3.new(-math.sin(t), 0, math.cos(t))
		a.group("Sol", "Lance" .. i)
		local s1, s2 = rel - d * 2, rel + d * 1.5
		a.stick("Hampe", s1.X, s1.Z, s2.X, s2.Z, 0.2, 0, WOOD, Enum.Material.Wood)
		local tip = a.at(rel.X + d.X * 1.85, rel.Z + d.Z * 1.85, 0.1)
		a.part("Pointe", Vector3.new(0.55, 0.05, 0.55), CFrame.lookAt(tip, tip + d) * CFrame.Angles(0, math.pi / 4, 0), STEEL, Enum.Material.Metal)
		local b1, b2 = rel - d * 2.5 + n * 0.5, rel - d * 3.6 + n * 0.8
		a.stick("Hampe", b1.X, b1.Z, b2.X, b2.Z, 0.2, 0, WOOD, Enum.Material.Wood)
	end

	-- Boucliers ronds tombés à plat.
	for i = 1, 2 do
		local p = a.freeSpot(16, 50, 2)
		assert(p, "Gladiator : pas de place pour le bouclier " .. i)
		local rel = p - a.center
		a.group("Sol", "Bouclier" .. i)
		a.puck("Bouclier", rel.X, rel.Z, 2.6, 0.14, 0, BRONZE, Enum.Material.Metal)
		a.puck("Bouclier", rel.X, rel.Z, 2.1, 0.03, 0.14, DARK)
		a.puck("Umbo", rel.X, rel.Z, 0.6, 0.1, 0.17, GOLD, Enum.Material.Metal)
	end

	-- Couronne de laurier dorée au centre, ouverte vers +X, nouée de rouge de l'autre côté.
	assert(a.free(a.at(0, 0, 0), 6), "Gladiator : le centre n'est pas libre")
	a.claim(a.at(0, 0, 0), 6)
	a.group("Sol", "Couronne")
	for _, s in { -1, 1 } do
		for k = 0, 6 do
			local t = math.pi + s * (0.35 + 0.36 * k)
			local r = if k % 2 == 0 then 4.85 else 4.15
			local pos = a.at(r * math.cos(t), r * math.sin(t), 0.045)
			local tangent = Vector3.new(-math.sin(t), 0, math.cos(t)) * s
			local tilt = if k % 2 == 0 then -0.4 else 0.4
			a.part("Feuille", Vector3.new(0.5, 0.04, 1.2), CFrame.lookAt(pos, pos + tangent) * CFrame.Angles(0, tilt * s, 0), "8A6136")
		end
	end
	for _, s in { -1, 1 } do
		local p = a.stripe("Ruban", -4.5, 0, -5.6, 0.7 * s, 0.3, 0.03, RED)
		p.Position += Vector3.new(0, 0.025, 0)
	end
end)
