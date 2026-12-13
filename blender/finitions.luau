-- Finitions des arènes (#135, « rendu plus lisse ») :
--  * un rebord arrondi (un tube par pan de mur) en haut du muret des cinq arènes, à la place des anciennes
--    plaques plates ;
--  * des bandes de tonte sur la pelouse du stade (Sport), découpées en rond au bord du terrain.
-- À coller dans la barre de commande de Studio (View › Command Bar), dans la place du groupe.
-- Relançable : refait <Arène>.Decor.Rebord et Decor.Tonte. Ne touche pas aux objets du contrat
-- (Floor, Wall, Cannons, SpawnPoints, Tribune, FieldBarrier).
local ServerStorage = game:GetService("ServerStorage")

-- Rebord de chaque thème : couleur, matière, diamètre (studs), hauteur du centre au-dessus du muret.
local REBORD = {
	Sport = { "F2F2F2", Enum.Material.SmoothPlastic, 1.4, 0.1 },
	Gladiator = { "C9B48E", Enum.Material.Limestone, 1.6, 0.15 },
	Forest = { "4F6E32", Enum.Material.Grass, 1.5, 0.1 },
	Inferno = { "FF5A14", Enum.Material.Neon, 0.6, 0.15 },
	Neon = { "00E5FF", Enum.Material.Neon, 0.6, 0.15 },
}

local function decorPart(p: BasePart)
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = false
end

-- Anciennes plaques posées sur le muret (une par pan) : à peu près la longueur d'un pan, fines, juste au-dessus.
local function isOldCap(p: Instance, center: Vector3, wallTop: number): boolean
	if not p:IsA("BasePart") or p.Name ~= "Part" then
		return false
	end
	local s = p.Size
	local w = p.Position - center
	local r = Vector2.new(w.X, w.Z).Magnitude
	return s.X > 15.9
		and s.X < 16.4
		and s.Y <= 0.7
		and s.Z >= 1
		and s.Z <= 2
		and math.abs(p.Position.Y - wallTop - 0.3) < 0.5
		and r > 59.8
		and r < 61.2
end

local function rebord(arena: Model, look)
	local decor = arena:FindFirstChild("Decor") :: Folder
	local wall = arena:FindFirstChild("Wall")
	if not decor or not wall then
		warn("Pas de Decor ou de Wall dans " .. arena:GetFullName())
		return
	end
	local center = (arena:FindFirstChild("Floor") :: BasePart).Position
	local seg1 = wall:FindFirstChildWhichIsA("BasePart") :: BasePart
	local wallTop = seg1.Position.Y + seg1.Size.Y / 2

	local old = {}
	for _, p in decor:GetChildren() do
		if isOldCap(p, center, wallTop) then
			table.insert(old, p)
		end
	end
	if #old > 0 and #old ~= 24 then
		warn(("%s : %d anciennes plaques trouvées au lieu de 24, je n'y touche pas"):format(arena.Name, #old))
		old = {}
	end
	for _, p in old do
		p:Destroy()
	end

	local prev = decor:FindFirstChild("Rebord")
	if prev then
		prev:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = "Rebord"
	local color, material, d, lift = Color3.fromHex(look[1]), look[2], look[3], look[4]
	for _, seg in wall:GetChildren() do
		if seg:IsA("BasePart") then
			local tube = Instance.new("Part")
			tube.Name = "Rebord"
			tube.Shape = Enum.PartType.Cylinder -- axe du cylindre = X du pan, le long du mur
			tube.Size = Vector3.new(seg.Size.X + 0.2, d, d)
			tube.CFrame = seg.CFrame * CFrame.new(0, seg.Size.Y / 2 + lift, 0)
			tube.Color = color
			tube.Material = material
			tube.TopSurface = Enum.SurfaceType.Smooth
			tube.BottomSurface = Enum.SurfaceType.Smooth
			decorPart(tube)
			tube.Parent = folder
		end
	end
	folder.Parent = decor
	print(
		("%s : rebord arrondi (%d tubes), %d anciennes plaques retirées"):format(
			arena.Name,
			#folder:GetChildren(),
			#old
		)
	)
end

-- Bandes de tonte : 11 bandes parallèles à la ligne médiane, la centrale foncée ; une seule pièce (union découpée
-- par un disque au rayon du terrain), 5 cm d'épaisseur, sous les lignes peintes.
local function tonte(arena: Model)
	local floor = arena:FindFirstChild("Floor") :: BasePart
	local decor = arena:FindFirstChild("Decor") :: Folder
	local prev = decor:FindFirstChild("Tonte")
	if prev then
		prev:Destroy()
	end
	local c = floor.Position
	local top = c.Y + math.min(floor.Size.X, floor.Size.Y, floor.Size.Z) / 2
	local radius = math.max(floor.Size.X, floor.Size.Y, floor.Size.Z) / 2
	local h, n = 0.05, 11
	local w = radius * 2 / n
	local tmp = {}
	for i = -4, 4, 2 do
		local band = Instance.new("Part")
		band.Size = Vector3.new(w, h, radius * 2)
		band.CFrame = CFrame.new(c.X + i * w, top + h / 2, c.Z)
		band.Anchored = true
		band.Parent = workspace
		table.insert(tmp, band)
	end
	local disc = Instance.new("Part")
	disc.Shape = Enum.PartType.Cylinder
	disc.Size = Vector3.new(h, radius * 2 - 0.2, radius * 2 - 0.2)
	disc.CFrame = CFrame.new(c.X, top + h / 2, c.Z) * CFrame.Angles(0, 0, math.pi / 2)
	disc.Anchored = true
	disc.Parent = workspace
	table.insert(tmp, disc)

	local ok, result = pcall(function()
		local bands = tmp[1]:UnionAsync({ tmp[2], tmp[3], tmp[4], tmp[5] }, Enum.CollisionFidelity.Box)
		bands.Parent = workspace
		table.insert(tmp, bands)
		return disc:IntersectAsync({ bands }, Enum.CollisionFidelity.Box, Enum.RenderFidelity.Precise)
	end)
	for _, p in tmp do
		p:Destroy()
	end
	if not ok then
		warn("Tonte : découpe impossible (" .. tostring(result) .. ")")
		return
	end
	result.Name = "Tonte"
	result.UsePartColor = true
	result.Color = floor.Color:Lerp(Color3.new(0, 0, 0), 0.15)
	result.Material = floor.Material
	decorPart(result)
	result.Parent = decor
	print(("%s : bandes de tonte posées"):format(arena.Name))
end

local arenas = { workspace:FindFirstChild("Arena") }
for _, a in (ServerStorage:FindFirstChild("Arenas") :: Folder):GetChildren() do
	table.insert(arenas, a)
end
for _, arena in arenas do
	local theme = arena and arena:GetAttribute("Theme")
	if theme and REBORD[theme] then
		rebord(arena, REBORD[theme])
		if theme == "Sport" then
			tonte(arena)
		end
	end
end
