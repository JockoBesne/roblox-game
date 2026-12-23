-- Hub : podium du top 3 de la semaine (#261), une île volante par joueur, à gauche des panneaux de classement.
-- Objets faits par blender/objets.py (thème Podium). À lancer dans une copie du hub, après hub.luau et objets_hub.luau.
-- 1. File › Import 3D de blender/objets_Podium.fbx, sans rien changer aux options.
-- 2. Coller tout le script dans la barre de commande, Entrée. Relançable : il refait Workspace.Hub.Podium en entier.
-- Contrat proposé à Paul (#261) : Hub.Podium.Rank1, Rank2, Rank3, avec dans chacun
--   Screen     : la carte, sur la face avant (Front), largeur / hauteur = 0,7 ;
--   StatueSpot : pièce invisible au ras du socle, son CFrame = les pieds de la statue, tournée vers l'avant (-Z).
--                Statue de 8,5 studs pour le n°1, de 7 pour les n°2 et n°3 (plus haute, elle touche le cadre).

local ServerStorage = game:GetService("ServerStorage")
local hub = workspace.Hub
local SAMPLE = false -- true, dans une copie locale seulement : cartes et statues de joueurs inventés, pour juger le rendu

local LOOK = {
	Pearl = { "F3F0F8", Enum.Material.Marble },
	Violet = { "7B4DFF", Enum.Material.SmoothPlastic },
	Rock = { "6E6390", Enum.Material.Slate },
	Leaf = { "5E9E4A", Enum.Material.Grass },
	Crystal = { "9B6BFF", Enum.Material.Neon },
	Trim = { "F2C14E", Enum.Material.Metal }, -- remplacée par la couleur du rang
}
-- Origine de chaque dessin depuis le milieu du bas de sa boîte (« origine » affichée par objets.py : x, y, z de Blender).
local ORIGIN = {
	Islet = { -0.023, -0.029, 14.334 },
	Block = { 0, 0.06, 0 },
	Frame = { 0, -0.15, 10.3 },
	Crown = { 0, -0.3, 3.048 },
	One = { -0.002, 0, 0.78 },
	Two = { 0, 0, 0.78 },
	Three = { 0.012, 0, 0.803 },
}
local LOOK_AT = Vector3.new(0, 0, 15) -- vers quoi les îles sont tournées
local CARD_W, CARD_H = 10, 14.286 -- carte à l'échelle 1 : largeur / hauteur = 0,7 (ProfileCard.RATIO)
-- angle sur le tour de la place, rayon, dessus de l'île, échelle de l'île et du socle, statue, échelle de la carte
local RANKS = {
	{
		angle = 132,
		radius = 90,
		top = 8.5,
		scale = 1.28,
		statue = 8.5,
		card = 1.4,
		number = "One",
		color = "FFC83D",
		light = "FFF38A",
	},
	{
		angle = 119,
		radius = 81,
		top = 6,
		scale = 1,
		statue = 7,
		card = 1.05,
		number = "Two",
		color = "C9D3E0",
		light = "FFFFFF",
	},
	{
		angle = 145,
		radius = 81,
		top = 4,
		scale = 1,
		statue = 7,
		card = 1.05,
		number = "Three",
		color = "B8703A",
		light = "F0A868",
	},
}
-- Joueurs inventés, chacun avec un style de carte du jeu (`rim` et `accent` : couleurs de RANKS, Controllers/XPBar).
local SAMPLES = {
	{ -- style 350, néon
		name = "Player One",
		level = 387,
		rim = { "FF8FE0", "3A5BFF" },
		accent = { "5EF7FF", "FF3FD0" },
		title = "AURA KING",
		stats = { "🏆 42", "🔥 x312", "🌊 25" },
	},
	{ -- style 200, toxique
		name = "Player Two",
		level = 214,
		rim = { "E4FF5C", "4FB800" },
		accent = { "D4FF3D", "2FC22B" },
		title = "MAIN CHARACTER",
		stats = { "🏆 18", "🔥 x204", "🌊 25" },
	},
	{ -- style 70, rubis
		name = "Player Three",
		level = 76,
		rim = { "FF8A8A", "C4102C" },
		accent = { "FFB52E", "FF3324" },
		title = "NPC",
		stats = { "🏆 7", "🔥 x156", "🌊 22" },
	},
}

-- Maillages importés : rangés une fois pour toutes dans ServerStorage.DecorSources.
local sources = ServerStorage:FindFirstChild("DecorSources") or Instance.new("Folder")
sources.Name = "DecorSources"
sources.Parent = ServerStorage
local imported = {}
for _, d in workspace:GetDescendants() do
	-- pas les pièces déjà posées, même si le podium a été sorti du hub
	if d:IsA("MeshPart") and d.Name:match("^Podium_") and not d:FindFirstAncestor("Podium") then
		table.insert(imported, d)
	end
end
if #imported > 0 then -- nouvel import : il remplace tout l'ancien, même les maillages qui n'existent plus
	for _, s in sources:GetChildren() do
		if s.Name:match("^Podium_") then
			s:Destroy()
		end
	end
end
for _, d in imported do
	local model = d.Parent
	d.Parent = sources
	if model ~= workspace and model:IsA("Model") and #model:GetChildren() == 0 then
		model:Destroy()
	end
end
assert(sources:FindFirstChild("Podium_BlockPearl"), "maillages absents : importer blender/objets_Podium.fbx")
local K = 10.2 / sources.Podium_BlockPearl.Size.X -- l'import grossit tout d'un même facteur : la marche du socle fait 10,2

local function quiet(p: BasePart, parent: Instance)
	p.Anchored = true
	p.CanCollide, p.CanTouch, p.CanQuery = false, false, false
	p.Parent = parent
end

-- Pose l'objet `obj`, l'origine de son dessin sur `cf`, l'avant suivant -Z de `cf`.
local function place(obj: string, cf: CFrame, scale: number, parent: Instance, trim: Color3)
	local lo, hi, parts = Vector3.one * math.huge, -Vector3.one * math.huge, {}
	for _, s in sources:GetChildren() do
		if s.Name:match("^Podium_" .. obj .. "%u%l+$") then
			table.insert(parts, s)
			lo, hi = lo:Min(s.Position - s.Size / 2), hi:Max(s.Position + s.Size / 2)
		end
	end
	assert(#parts > 0, "maillage introuvable : Podium_" .. obj)
	local base = Vector3.new((lo.X + hi.X) / 2, lo.Y, (lo.Z + hi.Z) / 2)
	local o = ORIGIN[obj]
	local origin = Vector3.new(-o[1], o[3], o[2]) -- Blender (x, y, z) → Studio (-x, z, y)
	for _, s in parts do
		local m = s:Clone()
		m:ClearAllChildren()
		m.Size = s.Size * K * scale
		m.CFrame = cf * CFrame.new(((s.Position - base) * K - origin) * scale)
		local color = s.Name:match("(%u%l+)$")
		m.Color = if color == "Trim" then trim else Color3.fromHex(LOOK[color][1])
		m.Material = LOOK[color][2]
		m.CollisionFidelity = Enum.CollisionFidelity.Box
		quiet(m, parent)
	end
end

-- Statue d'exemple : le corps d'un mannequin de la boutique, d'un seul métal, haute de h, debout sur cf.
local function statue(parent: Instance, cf: CFrame, h: number, color: Color3)
	local source = hub.Mannequins.Trails
	local root = source.HumanoidRootPart
	local feet, head = math.huge, -math.huge
	for _, p in source:GetChildren() do
		if p:IsA("MeshPart") then
			local y = root.CFrame:PointToObjectSpace(p.Position).Y
			feet, head = math.min(feet, y - p.Size.Y / 2), math.max(head, y + p.Size.Y / 2)
		end
	end
	local k = h / (head - feet)
	local model = Instance.new("Model")
	model.Name = "Statue"
	for _, p in source:GetChildren() do
		if p:IsA("MeshPart") then
			local c = p:Clone()
			c:ClearAllChildren()
			local rel = root.CFrame:ToObjectSpace(p.CFrame)
			c.Size = p.Size * k
			c.CFrame = cf * (CFrame.new((rel.Position - Vector3.new(0, feet, 0)) * k) * rel.Rotation)
			c.Color, c.Material, c.Transparency = color, Enum.Material.Metal, 0
			quiet(c, model)
		end
	end
	model.Parent = parent
end

-- Carte d'exemple, d'après Controllers/ProfileCard : le fond, le portrait et le niveau ont les couleurs du style choisi par
-- le joueur ; seul le pourtour a la couleur de sa place (or, argent, bronze). Sans les animations de la vraie carte.
local hex = Color3.fromHex
local INK = hex("1B1030")
local RAYS = "rbxassetid://135422422446130" -- planche de Controllers/XPBar
local function box(parent: Instance, x: number, y: number, w: number, h: number, pair, corner: number): Frame
	local f = Instance.new("Frame")
	f.BorderSizePixel = 0
	f.Position, f.Size = UDim2.fromScale(x, y), UDim2.fromScale(w, h)
	local g = Instance.new("UIGradient")
	g.Rotation = 90
	g.Color = ColorSequence.new(pair[1], pair[2])
	g.Parent = f
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(corner, 0)
	c.Parent = f
	local s = Instance.new("UIStroke")
	s.Thickness, s.Color = 3, INK
	s.Parent = f
	f.Parent = parent
	return f
end
local function label(
	parent: Instance,
	x: number,
	y: number,
	w: number,
	h: number,
	value: string,
	color: Color3?
): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Position, l.Size = UDim2.fromScale(x, y), UDim2.fromScale(w, h)
	l.FontFace = Font.fromEnum(Enum.Font.FredokaOne)
	l.Text, l.TextScaled = value, true
	l.TextColor3 = color or Color3.new(1, 1, 1)
	local s = Instance.new("UIStroke")
	s.Thickness, s.Color = 3, INK
	s.Parent = l
	l.Parent = parent
	return l
end
local function picture(parent: Instance, image: string, y: number, anchor: number, size: number): ImageLabel
	local l = Instance.new("ImageLabel")
	l.BackgroundTransparency = 1
	l.AnchorPoint, l.Position = Vector2.new(0.5, anchor), UDim2.fromScale(0.5, y)
	l.SizeConstraint, l.Size = Enum.SizeConstraint.RelativeYY, UDim2.fromScale(size, size)
	l.Image = image
	l.Parent = parent
	return l
end
local function card(screen: BasePart, r, sample)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.CanvasSize = Vector2.new(420, 600)
	gui.LightInfluence = 0
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = screen
	local rim, accent = { hex(sample.rim[1]), hex(sample.rim[2]) }, { hex(sample.accent[1]), hex(sample.accent[2]) }
	local border = box(gui, 0, 0, 1, 1, { hex(r.light), hex(r.color) }, 0.07) -- la place
	local inner = box(border, 0.035, 0.0245, 0.93, 0.951, { accent[2]:Lerp(hex("2B2152"), 0.35), hex("1B1438") }, 0.055)
	label(inner, 0.05, 0.022, 0.62, 0.075, sample.name).TextXAlignment = Enum.TextXAlignment.Left
	label(box(inner, 0.7, 0.025, 0.25, 0.07, rim, 0.35), 0.08, 0.14, 0.84, 0.7, "Lv " .. sample.level)
	local art = box(inner, 0.05, 0.115, 0.9, 0.45, accent, 0.07)
	local rays = picture(art, RAYS, 0.52, 0.5, 0.98)
	rays.ImageRectOffset, rays.ImageRectSize = Vector2.new(0, 768), Vector2.new(256, 256)
	rays.ImageTransparency = 0.35
	picture(art, "rbxthumb://type=AvatarBust&id=1&w=420&h=420", 1, 1, 0.97)
	label(
		box(inner, 0.12, 0.525, 0.76, 0.085, { hex("FFF38A"), hex("FFA51F") }, 0.3),
		0.05,
		0.12,
		0.9,
		0.72,
		sample.title
	)
	for i, medal in { "🌊", "🔥", "⭐" } do
		local x = 0.05 + (i - 1) * 0.31
		label(box(inner, x, 0.635, 0.28, 0.2, { hex("3D3170"), hex("30265C") }, 0.16), 0.15, 0.12, 0.7, 0.76, medal)
		label(
			box(inner, x, 0.865, 0.28, 0.095, { hex("2B2152"), hex("1B1438") }, 0.3),
			0.06,
			0.16,
			0.88,
			0.68,
			sample.stats[i],
			hex("FFE14D")
		)
	end
end

local function part(name: string, size: Vector3, cf: CFrame, parent: Instance): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size, p.CFrame = size, cf
	p.Color, p.Material = hex("1B1438"), Enum.Material.SmoothPlastic
	quiet(p, parent)
	return p
end

local podium = Instance.new("Model")
podium.Name = "Podium"
for i, r in RANKS do
	local a = math.rad(r.angle)
	local at = Vector3.new(math.cos(a) * r.radius, r.top, math.sin(a) * r.radius)
	local base = CFrame.lookAt(at, Vector3.new(LOOK_AT.X, r.top, LOOK_AT.Z))
	local color = Color3.fromHex(r.color)
	local m = Instance.new("Model")
	m.Name = "Rank" .. i
	place("Islet", base, r.scale, m, color)
	place("Block", base, r.scale, m, color)
	place(r.number, base * CFrame.new(0, 1.9 * r.scale, -5.3 * r.scale), r.scale, m, color)
	local step = 3.4 * r.scale
	local feet = base * CFrame.new(0, step, 0)
	local spot = part("StatueSpot", Vector3.new(1, 0.05, 1), feet, m)
	spot.Transparency, spot.CastShadow = 1, false
	local middle = base * CFrame.new(0, step + r.statue + 0.6 + 10.3 * r.card, 0) -- 10,3 : du milieu au bas du pendant
	place("Frame", middle, r.card, m, color)
	if i == 1 then
		place("Crown", middle, r.card, m, color)
	end
	local screen = part("Screen", Vector3.new(CARD_W, CARD_H, 0.2) * r.card, middle, m)
	if SAMPLE then
		card(screen, r, SAMPLES[i])
		statue(m, feet, r.statue, color)
	end
	m.Parent = podium
end
-- L'ancien podium n'est retiré qu'une fois le nouveau construit en entier.
local old = hub:FindFirstChild("Podium")
if old then
	old:Destroy()
end
podium.Parent = hub
-- Îlot du décor derrière le podium : rangé, pas supprimé (objets_hub.luau le repose).
local objets = hub.Decor:FindFirstChild("Objets")
local islet = objets and objets:FindFirstChild("Islet3")
if islet then
	local stowed = ServerStorage:FindFirstChild("Islet3")
	if stowed then
		stowed:Destroy()
	end
	islet.Parent = ServerStorage
end
print("Podium posé : " .. #podium:GetDescendants() .. " objets")
