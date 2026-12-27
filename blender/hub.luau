-- Carte du hub (#129) : arrivée, portail « PLAY NOW », boutique et mannequins, classements, galerie des 5 arènes.
-- Noms cherchés par le code (contrat de l'issue #129), sous Workspace.Hub :
--   Spawn, PlayNow.Zone, Shop.Seller, Mannequins.{Trails, Counters, MannequinGolden, MannequinFire,
--   MannequinElectric} (#161),
--   Leaderboards.{BestScore, Wins}.Screen, ArenaPortals.<Arène>.Glow.
-- En plus, pour le code à venir : ArenaPortals.Inferno.Chains (les chaînes, à cacher une fois l'Inferno atteint).
-- À coller dans la barre de commande de Studio (View › Command Bar), dans la place du hub. Relançable : refait
-- Workspace.Hub en entier (l'ancien n'est retiré qu'à la fin, si tout s'est bien passé).
-- Le vendeur et les mannequins sont des personnages R15 téléchargés depuis Roblox : si la connexion coupe, relancer.
-- Téléphone d'abord (budget revu après mesure en partie lancée, le 13/12 : 110k triangles, 77 appels de dessin) :
--   200 pièces de décor visibles et 60 sortes de maillage+matière au plus (les copies coûtent presque rien),
--   300 000 triangles et 150 appels de dessin au plus depuis n'importe où (le reste pour les avatars),
--   2 émetteurs de particules, une seule lumière.
--   Mesure du 14/12 avec le décor Blender : 161k triangles, 116 appels de dessin, 77 sortes. Au-dessus du repère
--   de 60 sortes, accepté car la mesure reste sous 150 appels (claudeDesignArene.md, section 7).
local Players = game:GetService("Players")

local FONT = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.Heavy, Enum.FontStyle.Italic)
local SPARKLES = "rbxasset://textures/particles/sparkles_main.dds"
local DEG = math.pi / 180
local BLOCK, CYL, BALL = Enum.PartType.Block, Enum.PartType.Cylinder, Enum.PartType.Ball
local UP = CFrame.Angles(0, 0, math.pi / 2) -- cylindre debout (son axe X devient vertical)

-- Palette : place claire, violet de l'aura, or pour les finitions.
local WHITE = Color3.fromHex("F3F0F8")
local LILAC = Color3.fromHex("DCD2F5")
local VIOLET = Color3.fromHex("7B4DFF")
local GOLD = Color3.fromHex("F2C14E")
local ROCK = Color3.fromHex("6E6390")
local DARK = Color3.fromHex("2B2A3A") -- écrans, portail d'arène éteint
local STEEL = Color3.fromHex("4A4A52")

-- Place ronde de rayon 70, dessus du sol en y = 0. On arrive en z = +45, face au portail PLAY NOW (z = -28).
local SPAWN_Z, PORTAL_Z = 45, -28
-- Portails des arènes, de gauche à droite vu de l'arrivée : nom, couleur, angle sur la place (degrés, de +X vers +Z).
-- L'Inferno est à part : perché au centre, derrière PLAY NOW (le but de la Coupe), et enchaîné.
local ARENAS = {
	{ "Sport", "2E9E4F", -146 },
	{ "Forest", "5C8A2E", -118 },
	{ "Neon", "00E5FF", -62 },
	{ "Gladiator", "C9A15A", -34 },
}
local INFERNO = { "Inferno", "FF5A14" }
-- Boutique à droite de l'arrivée : une maison, cinq mannequins dans ses vitrines (x depuis le milieu du dos,
-- +x = à gauche vu de face).
local SHOP_ANGLE = 24
local MANNEQUINS = {
	{ "Trails", 21.5 },
	{ "Counters", 14 },
	{ "MannequinGolden", -14 },
	{ "MannequinFire", -18.5 },
	{ "MannequinElectric", -23 },
}
local LAMPS = { 68, 112, 140, -132, -48, -19.7 }

-- Point de la place à l'angle a (degrés) et au rayon r, à la hauteur y, tourné vers le centre.
local function onRing(a: number, r: number, y: number): CFrame
	local p = Vector3.new(math.cos(a * DEG) * r, y, math.sin(a * DEG) * r)
	return CFrame.lookAt(p, Vector3.new(0, y, 0))
end

local function container(parent: Instance, class: string, name: string): Instance
	local c = Instance.new(class)
	c.Name = name
	c.Parent = parent
	return c
end

-- Pièce ancrée et solide (on marche dessus, on s'y cogne) ; ghost() la rend intangible.
local function part(parent, name, shape, size, cf, color, material): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Shape = shape
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.Anchored = true
	p.CanTouch = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

-- Cylindre debout de diamètre d et de hauteur h, centré sur cf.
local function upright(parent, name, d, h, cf, color, material): Part
	return part(parent, name, CYL, Vector3.new(h, d, d), cf * UP, color, material)
end

local function ghost<T>(p: T): T
	local b = p :: any
	b.CanCollide = false
	b.CanQuery = false
	b.CanTouch = false
	return p
end

-- Opération CSG (UnionAsync, SubtractAsync) : les pièces passent par le Workspace et sont détruites ensuite.
-- fidelity : forme de collision, précise par défaut ; Box pour ce qui ne bloque rien (plus léger).
local function csg(op: string, a: BasePart, others: { BasePart }, fidelity: Enum.CollisionFidelity?): UnionOperation
	a.Anchored = true
	a.Parent = workspace
	for _, p in others do
		p.Anchored = true
		p.Parent = workspace
	end
	local ok, result = pcall(function()
		return (a :: any)[op](
			a,
			others,
			fidelity or Enum.CollisionFidelity.PreciseConvexDecomposition,
			Enum.RenderFidelity.Automatic
		)
	end)
	a:Destroy()
	for _, p in others do
		p:Destroy()
	end
	assert(ok, result)
	result.UsePartColor = true
	return result
end

local function rawPart(shape, size, cf): Part
	local p = Instance.new("Part")
	p.Shape = shape
	p.Size = size
	p.CFrame = cf
	return p
end

-- Forme d'arche pleine posée en y0 : rectangle w × h surmonté d'un demi-disque de diamètre w, épaisseur d.
local function archPieces(w: number, h: number, d: number, y0: number): { Part }
	return {
		rawPart(BLOCK, Vector3.new(w, h, d), CFrame.new(0, y0 + h / 2, 0)),
		rawPart(CYL, Vector3.new(d, w, w), CFrame.new(0, y0 + h, 0) * CFrame.Angles(0, math.pi / 2, 0)),
	}
end

local function arch(w: number, h: number, d: number, fidelity: Enum.CollisionFidelity?): UnionOperation
	local p = archPieces(w, h, d, 0)
	return csg("UnionAsync", p[1], { p[2] }, fidelity)
end

-- Cadre d'arche : ouverture w × h (plus le demi-cercle), montants et arc d'épaisseur t, profondeur d.
local function archFrame(w: number, h: number, t: number, d: number): UnionOperation
	return csg("SubtractAsync", arch(w + 2 * t, h, d), archPieces(w, h + 1, d + 1, -1))
end

-- Anneau debout centré sur l'axe de la place, entre les diamètres inner et outer, de y0 à y1.
local function ring(outer: number, inner: number, y0: number, y1: number): UnionOperation
	local cf = CFrame.new(0, (y0 + y1) / 2, 0) * UP
	local a = rawPart(CYL, Vector3.new(y1 - y0, outer, outer), cf)
	return csg("SubtractAsync", a, { rawPart(CYL, Vector3.new(y1 - y0 + 1, inner, inner), cf) })
end

-- Pose une forme construite autour de l'origine à l'endroit cf.
local function put(
	u: UnionOperation,
	parent: Instance,
	name: string,
	cf: CFrame,
	color: Color3,
	material
): UnionOperation
	u.Name = name
	u.CFrame = cf * u.CFrame
	u.Color = color
	u.Material = material or Enum.Material.SmoothPlastic
	u.CanTouch = false
	u.Parent = parent
	return u
end

local function label(p: BasePart, text: string, stroke: Color3)
	local gui = Instance.new("SurfaceGui")
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.LightInfluence = 0
	local t = Instance.new("TextLabel")
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundTransparency = 1
	t.Text = text
	t.TextScaled = true
	t.FontFace = FONT
	t.TextColor3 = Color3.new(1, 1, 1)
	local s = Instance.new("UIStroke")
	s.Color = stroke
	s.Thickness = 4
	s.Parent = t
	t.Parent = gui
	gui.Parent = p
end

local function sparkles(parent: Instance, color: Color3, rate: number)
	local e = Instance.new("ParticleEmitter")
	e.Texture = SPARKLES
	e.Color = ColorSequence.new(Color3.new(1, 1, 1), color)
	e.LightEmission = 1
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(1, 0) })
	e.Lifetime = NumberRange.new(1.5, 2.5)
	e.Rate = rate
	e.Speed = NumberRange.new(1.5, 3)
	e.EmissionDirection = Enum.NormalId.Top
	e.SpreadAngle = Vector2.new(25, 25)
	e.Parent = parent
end

-- Personnage R15 immobile (ancré), sans nom ni barre de vie au-dessus de la tête.
local function rig(name: string, colors: { [string]: Color3 }): Model
	local desc = Instance.new("HumanoidDescription")
	for prop, c in colors do
		(desc :: any)[prop] = c
	end
	local model: Model? = nil
	for _ = 1, 3 do
		local ok, m = pcall(Players.CreateHumanoidModelFromDescription, Players, desc, Enum.HumanoidRigType.R15)
		if ok then
			model = m
			break
		end
		warn(("%s : téléchargement raté (%s), nouvel essai"):format(name, tostring(m)))
		task.wait(1)
	end
	assert(model, name .. " : personnage impossible à télécharger, relancer le script")
	model.Name = name
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.CanTouch = false
		end
	end
	local hum = model:FindFirstChildOfClass("Humanoid") :: Humanoid
	hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	hum.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff;
	(model.PrimaryPart :: BasePart).Anchored = true
	return model
end

-- Pose un personnage debout sur une surface à la hauteur y, à l'endroit et dans le sens de cf.
local function stand(model: Model, parent: Instance, cf: CFrame, y: number)
	local hum = model:FindFirstChildOfClass("Humanoid") :: Humanoid
	local root = model.PrimaryPart :: BasePart
	local p = cf.Position
	model:PivotTo(CFrame.new(p.X, y + hum.HipHeight + root.Size.Y / 2, p.Z) * cf.Rotation)
	model.Parent = parent
end

-- Mannequin de vitrine : blanc, lisse, sans visage.
local function mannequin(name: string): Model
	local m = rig(name, {
		HeadColor = WHITE,
		TorsoColor = WHITE,
		LeftArmColor = WHITE,
		RightArmColor = WHITE,
		LeftLegColor = WHITE,
		RightLegColor = WHITE,
	})
	for _, d in m:GetDescendants() do
		if d:IsA("Decal") then
			d:Destroy()
		elseif d:IsA("BasePart") and d.Transparency < 1 then
			d.Material = Enum.Material.SmoothPlastic
		end
	end
	return m
end

local hub = Instance.new("Model")
hub.Name = "Hub"
hub.ModelStreamingMode = Enum.ModelStreamingMode.Persistent -- tout le hub chargé d'un bloc : le code trouve portails et écrans
local decor = container(hub, "Folder", "Decor")

-- Sol : place en marbre clair posée sur une île flottante, muret blanc bordé d'or, barrière invisible au-dessus.
upright(decor, "Floor", 140, 1, CFrame.new(0, -0.5, 0), WHITE, Enum.Material.Marble)
upright(decor, "Rock", 140, 6, CFrame.new(0, -4, 0), ROCK, Enum.Material.Slate)
upright(decor, "Rock", 110, 8, CFrame.new(0, -11, 0), ROCK:Lerp(DARK, 0.25), Enum.Material.Slate)
upright(decor, "Rock", 70, 11, CFrame.new(0, -20.5, 0), ROCK:Lerp(DARK, 0.5), Enum.Material.Slate)
put(ring(141, 139, 0, 3.5), decor, "Wall", CFrame.identity, WHITE)
put(ring(141.6, 138.4, 3.5, 3.9), decor, "WallTrim", CFrame.identity, GOLD)
-- Haute de 65 : saut, double saut et dash donnent ~20 studs depuis le toit de la boutique ou la colonne Inferno.
put(ring(141, 139, 3.9, 65), decor, "Barrier", CFrame.identity, WHITE).Transparency = 1
ghost(part(decor, "Walkway", BLOCK, Vector3.new(10, 0.1, 52), CFrame.new(0, 0, 13), LILAC))
upright(decor, "Dais", 31, 0.5, CFrame.new(0, 0.15, PORTAL_Z), GOLD)
upright(decor, "Dais", 29, 0.45, CFrame.new(0, 0.225, PORTAL_Z), LILAC)

-- Arrivée, face au portail.
local spawn = Instance.new("SpawnLocation")
spawn.Name = "Spawn"
spawn.Size = Vector3.new(12, 0.4, 12)
spawn.CFrame = CFrame.new(0, 0.2, SPAWN_Z)
spawn.Color = VIOLET
spawn.Material = Enum.Material.SmoothPlastic
spawn.TopSurface = Enum.SurfaceType.Smooth
spawn.Anchored = true
spawn.CanTouch = false
spawn.Neutral = true
spawn.Duration = 0
spawn.Parent = hub

-- Portail PLAY NOW : grande arche violette, voile lumineux, zone d'entrée invisible, enseigne.
local playNow = container(hub, "Model", "PlayNow")
local gate = CFrame.lookAt(Vector3.new(0, 0.45, PORTAL_Z), Vector3.new(0, 0.45, SPAWN_Z))
put(archFrame(12, 10, 2.5, 3), playNow, "Frame", gate, VIOLET)
local veil = ghost(
	put(
		arch(12, 10, 0.4, Enum.CollisionFidelity.Box),
		playNow,
		"Veil",
		gate,
		Color3.fromHex("A07BFF"),
		Enum.Material.Neon
	)
)
veil.Transparency = 0.45
sparkles(veil, VIOLET, 10)
local light = Instance.new("PointLight")
light.Color = VIOLET
light.Range = 18
light.Brightness = 2
light.Parent = veil
local zone = ghost(part(playNow, "Zone", BLOCK, Vector3.new(11, 12, 4), gate * CFrame.new(0, 6, 0), LILAC))
zone.Transparency = 1
zone.CanTouch = true
local sign = part(playNow, "Sign", BLOCK, Vector3.new(18, 4, 0.6), gate * CFrame.new(0, 21, 0), DARK)
label(sign, "PLAY NOW", VIOLET)

-- Classements : un grand panneau à gauche de l'arrivée, contre le muret derrière la fontaine, tourné vers le centre.
-- Meilleur score à gauche, Victoires à droite (vu de face). Écrans de 16 × 18, de 5 à 23 de haut, côte à côte (le cadre
-- de blender/objets.py les entoure).
local boards = container(hub, "Folder", "Leaderboards")
local wall = onRing(168, 62, 0)
for _, b in { { "BestScore", 1 }, { "Wins", -1 } } do
	local m = container(boards, "Model", b[1])
	local cf = wall * CFrame.new(b[2] * 9.1, 0, 0) -- +X de `wall` : la gauche de qui regarde le panneau
	part(m, "Back", BLOCK, Vector3.new(19, 24.1, 0.9), cf * CFrame.new(b[2] * 0.4, 12.05, 0.65), WHITE)
	part(m, "Screen", BLOCK, Vector3.new(16, 18, 0.4), cf * CFrame.new(0, 14, 0), DARK)
	part(m, "Trim", CYL, Vector3.new(19.6, 1.1, 1.1), cf * CFrame.new(b[2] * 0.4, 24.1, 0.65), GOLD)
end

-- Galerie des arènes : petites arches blanches, voile éteint (Glow, allumé par le code), pierre à la couleur de l'arène.
local portals = container(hub, "Folder", "ArenaPortals")
local smallFrame = archFrame(6, 6, 1.5, 1.5)
local smallGlow = arch(6, 6, 0.3, Enum.CollisionFidelity.Box)
local function arenaPortal(name: string, color: string, base: CFrame): (Model, CFrame)
	local m = container(portals, "Model", name) :: Model
	part(m, "Base", BLOCK, Vector3.new(11, 0.6, 4), base * CFrame.new(0, 0.3, 0), WHITE)
	local top = base * CFrame.new(0, 0.6, 0)
	put(smallFrame:Clone(), m, "Frame", top, WHITE)
	ghost(put(smallGlow:Clone(), m, "Glow", top, DARK))
	local gem = CFrame.new(0, 9.75, -0.9) * CFrame.Angles(0, 0, math.pi / 4)
	part(m, "Gem", BLOCK, Vector3.new(1.1, 1.1, 0.5), top * gem, Color3.fromHex(color))
	return m, top
end
for _, a in ARENAS do
	arenaPortal(a[1], a[2], onRing(a[3], 56, 0))
end

-- L'Inferno, perché sur une colonne de basalte derrière PLAY NOW, barré de chaînes tant qu'on ne l'a pas atteint.
-- Colonne assez haute pour que l'enseigne PLAY NOW ne cache pas le portail, vu depuis l'arrivée.
local COL_H = 30
local column = CFrame.new(0, 0, -58)
upright(
	decor,
	"InfernoColumn",
	9,
	COL_H,
	column * CFrame.new(0, COL_H / 2, 0),
	Color3.fromHex("3A2E2A"),
	Enum.Material.Basalt
)
ghost(
	upright(
		decor,
		"InfernoLava",
		13.4,
		0.2,
		column * CFrame.new(0, COL_H - 0.9, 0),
		Color3.fromHex(INFERNO[2]),
		Enum.Material.Neon
	)
)
upright(
	decor,
	"InfernoCap",
	13,
	1.2,
	column * CFrame.new(0, COL_H - 0.2, 0),
	Color3.fromHex("2B2220"),
	Enum.Material.Basalt
)
local capTop = COL_H + 0.4
local inferno, infernoTop =
	arenaPortal(INFERNO[1], INFERNO[2], CFrame.lookAt(Vector3.new(0, capTop, -58), Vector3.new(0, capTop, SPAWN_Z)))
local chains = container(inferno, "Model", "Chains")
local mid = infernoTop * CFrame.new(0, 4.5, -0.95)
for _, s in { 1, -1 } do
	ghost(
		part(
			chains,
			"Chain",
			BLOCK,
			Vector3.new(0.5, 9.5, 0.4),
			mid * CFrame.Angles(0, 0, s * 0.6),
			STEEL,
			Enum.Material.DiamondPlate
		)
	)
end
ghost(
	part(
		chains,
		"Lock",
		BLOCK,
		Vector3.new(1.6, 1.8, 0.7),
		mid * CFrame.new(0, 0, -0.3),
		GOLD:Lerp(DARK, 0.4),
		Enum.Material.Metal
	)
)
smallFrame:Destroy()
smallGlow:Destroy()

-- Boutique : maison de 59 × 10 (ShopHouse de blender/objets.py, posée par objets_hub.luau), le dos contre le muret.
-- Ici, la forme simple : corps, avant-corps de la porte, comptoir, toit. Le vendeur est derrière le comptoir de la porte,
-- les mannequins dans les deux vitrines (estrade à 2,5 de haut, au milieu à 6,5 devant le dos).
local shop = container(hub, "Model", "Shop")
local house = onRing(SHOP_ANGLE, 61.5, 0) -- milieu du dos ; devant = vers le centre de la place
part(shop, "Body", BLOCK, Vector3.new(59, 13.2, 10), house * CFrame.new(0, 6.6, -5), WHITE)
for _, x in { -7.5, 7.5 } do
	part(shop, "Porch", BLOCK, Vector3.new(2, 12.6, 1), house * CFrame.new(x, 6.3, -10.5), WHITE)
end
part(shop, "Counter", BLOCK, Vector3.new(12, 3.4, 0.6), house * CFrame.new(0, 1.7, -10.3), GOLD)
-- Toit : pente de devant (un coin, haut vers le dos) puis le dessus jusqu'au dos.
part(shop, "Roof", Enum.PartType.Wedge, Vector3.new(59, 5.6, 5.4), house * CFrame.new(0, 16, -8.1), VIOLET)
part(shop, "RoofBack", BLOCK, Vector3.new(59, 5.6, 5.4), house * CFrame.new(0, 16, -2.7), VIOLET)
stand(
	rig("Seller", { TorsoColor = VIOLET, LeftLegColor = DARK, RightLegColor = DARK }),
	shop,
	house * CFrame.new(0, 0, -6),
	0.1
)

-- Mannequins de vitrine : traînée et compteur dans la vitrine de gauche (vue de face), la traînée au bout pour avoir
-- la place du dash ; les trois auras dans celle de droite.
local mannequins = container(hub, "Folder", "Mannequins")
for _, m in MANNEQUINS do
	stand(mannequin(m[1]), mannequins, house * CFrame.new(m[2], 0, -6.5), 2.5)
end

-- Fontaine d'aura à gauche de l'arrivée.
local fountain = CFrame.new(-40, 0, 8)
upright(decor, "Basin", 14, 1.6, fountain * CFrame.new(0, 0.8, 0), WHITE, Enum.Material.Marble)
ghost(upright(decor, "Water", 12.6, 0.15, fountain * CFrame.new(0, 1.675, 0), Color3.fromHex("9B8CFF"))).Transparency =
	0.15
upright(decor, "Spout", 1.6, 4.4, fountain * CFrame.new(0, 3.8, 0), WHITE, Enum.Material.Marble)
local orb = ghost(
	part(
		decor,
		"Orb",
		BALL,
		Vector3.new(3.4, 3.4, 3.4),
		fountain * CFrame.new(0, 7.6, 0),
		Color3.fromHex("B48CFF"),
		Enum.Material.Neon
	)
)
sparkles(orb, VIOLET, 6)

-- Lampadaires le long du muret.
for _, a in LAMPS do
	local cf = onRing(a, 64, 0)
	upright(decor, "LampPost", 0.7, 10, cf * CFrame.new(0, 5, 0), WHITE)
	ghost(
		part(
			decor,
			"LampGlobe",
			BALL,
			Vector3.new(2.2, 2.2, 2.2),
			cf * CFrame.new(0, 10.9, 0),
			Color3.fromHex("FFF1D6"),
			Enum.Material.Neon
		)
	)
end

local old = workspace:FindFirstChild("Hub")
if old then
	old:Destroy()
end
hub.Parent = workspace
local count = 0
for _, d in hub:GetDescendants() do
	if d:IsA("BasePart") then
		count += 1
	end
end
print(("Hub construit : %d pièces (personnages compris)"):format(count))
