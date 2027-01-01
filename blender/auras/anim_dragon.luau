--!strict
-- Dragon de jade de l'aura légendaire « Dragon de jade » : il nage sans fin autour du joueur en chassant sa perle de feu.
-- `pose(t)` donne la place de chaque pièce à l'instant t (repère : centre du corps, l'arrière vers +Z), même formule que
-- pose() dans dragon.py, pour l'aperçu. Objets : dragon.py. En jeu, un module client reprendra `pose` et `placer`.
local AssetService = game:GetService("AssetService")

local Dragon = {}

local ANNEAUX, PAS, VITESSE, TETE = 30, 0.40, 4.2, 1.28 -- anneaux du corps, longueur d'un anneau, studs/s, échelle de la tête
local PATTES = { { 2.5, -1 }, { 2.5, 1 }, { 7.4, -1 }, { 7.4, 1 } } -- distance derrière la tête, côté
local V = "rbxasset://textures/vfx-preview/" -- images et objets visibles sur ce PC seulement tant qu'ils ne sont pas publiés
local TOUR = 720 -- points de la table du trajet

-- Rempli par poser_animees.py : adresse de chaque fichier et centre de chaque pièce (le maillage est centré).
local FICHIERS: { [string]: string } = {}
local CENTRES: { [string]: { number } } = {}

export type Pieces = { [string]: CFrame }

local function rayon(s: number): number
	if s < 0.35 then
		return 0.21 + 0.085 * math.sin(math.pi * math.min(1, s / 0.7))
	end
	local q = (s - 0.35) / 0.65
	return 0.295 * (1 - q ^ 1.5) + 0.06 * q
end

-- Deux tours autour du corps : dans le dos à hauteur des épaules, puis derrière les genoux.
local points: { Vector3 }, longueurs: { number } = {}, {}
for k = 0, TOUR do
	local a = 4 * math.pi * k / TOUR
	local c = math.cos(a / 2)
	points[k + 1] = Vector3.new((2.6 + 0.12 * c) * math.sin(a), -0.12 + 1.5 * c, (1.8 + 0.1 * c) * math.cos(a))
	longueurs[k + 1] = if k == 0 then 0 else longueurs[k] + (points[k + 1] - points[k]).Magnitude
end
local TOTAL = longueurs[TOUR + 1]

local function lieu(s: number): Vector3
	s %= TOTAL
	local bas, haut = 1, TOUR + 1
	while haut - bas > 1 do
		local m = (bas + haut) // 2
		if longueurs[m] <= s then
			bas = m
		else
			haut = m
		end
	end
	return points[bas]:Lerp(points[haut], (s - longueurs[bas]) / (longueurs[haut] - longueurs[bas]))
end

-- À la distance d derrière la tête, avec l'ondulation de la nage.
local function point(t: number, d: number): Vector3
	local p = lieu(VITESSE * t - d)
	local f, e = 2 * math.pi * (d / 3.4 - 0.9 * t), math.min(1, 0.25 + math.abs(d) / 3)
	return p + Vector3.new(0, 0.17 * e * math.sin(f), 0) + Vector3.new(p.X, 0, p.Z).Unit * (0.10 * e * math.cos(f))
end

export type Point = (number) -> Vector3 -- place à la distance d derrière la tête
export type Dos = (Vector3, Vector3) -> Vector3 -- sens du dos à une place donnée, connaissant l'avant

local function cadre(point: Point, dos: Dos, d: number, l: number): CFrame
	local p = point(d)
	local avant = (point(d - l) - point(d + l)).Unit
	local droite = avant:Cross(dos(p, avant)).Unit
	return CFrame.fromMatrix(p, droite, droite:Cross(avant), -avant)
end

-- Cadre de chaque pièce quand le corps suit un trajet. `choix(d)` donne le trajet de la pièce placée à la distance d,
-- ou rien si elle est cachée ; `e` : échelle du dragon ; `t` : horloge des pattes.
function Dragon.articuler(choix: (number) -> (Point?, Dos?), e: number, t: number): Pieces
	local o: Pieces = {}
	local function poser(nom: string, d: number, l: number): CFrame?
		local point, dos = choix(d * e)
		if point and dos then
			o[nom] = cadre(point, dos, d * e, l * e)
			return o[nom]
		end
		return nil
	end
	poser("Tete", -0.12, 0.3)
	poser("Queue", ANNEAUX * PAS + 0.02, 0.2)
	for k = 1, ANNEAUX do
		poser("Corps" .. k, (k - 0.5) * PAS, 0.2)
	end
	for i, q in PATTES do
		local d, s = q[1], q[2]
		local r, a = rayon(d / (ANNEAUX * PAS)) * e, 0.35 * math.sin(2 * math.pi * (d / 3.4 - 0.9 * t) + (s + 1) * 1.2)
		local c = poser("Patte" .. i, d, 0.2)
		if c then
			o["Patte" .. i] = c * CFrame.new(s * r * 0.75, -r * 0.35, 0) * CFrame.Angles(a, 0, 0)
		end
	end
	return o
end

-- Nage de l'aura : cadre de chaque pièce, plus les deux points suivis par des particules, Perle et Queue.
-- `corriger(d, p)` déplace chaque point du trajet (l'emote s'en sert pour faire plonger le dragon).
function Dragon.pose(t: number, corriger: ((number, Vector3) -> Vector3)?): (Pieces, { [string]: Vector3 })
	local function place(d: number): Vector3
		local p = point(t, d)
		return if corriger then corriger(d, p) else p
	end
	local function dos(p: Vector3): Vector3
		return Vector3.new(p.X * 0.12, 0.9, p.Z * 0.12)
	end
	local o = Dragon.articuler(function()
		return place, dos
	end, 1, t)
	return o, { Perle = place(-2.6), Queue = place(ANNEAUX * PAS + 1) }
end

Dragon.LONGUEUR = ANNEAUX * PAS

-- Peau dont seul le bord des écailles luit. Un fichier de ce PC ne marche pas directement dans une SurfaceAppearance
-- (« Local asset is not supported ») : il faut passer par une image modifiable. En jeu, l'objet publié portera la sienne.
function Dragon.habiller(): SurfaceAppearance
	local function image(nom: string): Content
		return Content.fromObject(AssetService:CreateEditableImageAsync(Content.fromUri(V .. FICHIERS[nom])))
	end
	local peau = AssetService:CreateSurfaceAppearanceAsync({
		ColorMap = image("DragonPeau1.png"),
		EmissiveMask = image("DragonLueur1.png"),
	})
	peau.EmissiveStrength, peau.EmissiveTint = 1.4, Color3.new(1, 1, 1)
	return peau
end

function Dragon.piece(nom: string, sorte: string, echelle: Vector3, peau: SurfaceAppearance): MeshPart
	local p = AssetService:CreateMeshPartAsync(Content.fromUri(V .. FICHIERS["Dragon" .. sorte .. ".mesh"]))
	local c = CENTRES[sorte]
	p.Name = nom
	p.Size = p.MeshSize * echelle
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, sorte ~= "Corps"
	p.Material = Enum.Material.SmoothPlastic
	p.TextureContent = Content.fromUri(V .. FICHIERS["DragonPeau1.png"]) -- secours, sans lueur : reste dans la map enregistrée
	peau:Clone().Parent = p
	p:SetAttribute("Centre", Vector3.new(c[1], c[2], c[3]) * echelle)
	return p
end

function Dragon.fabriquer(): Model
	local modele = Instance.new("Model")
	modele.Name = "Dragon"
	local peau = Dragon.habiller()
	Dragon.piece("Tete", "Tete", Vector3.one * TETE, peau).Parent = modele
	Dragon.piece("Queue", "Queue", Vector3.one, peau).Parent = modele
	local anneau = Dragon.piece("Corps", "Corps", Vector3.one, peau)
	for k = 1, ANNEAUX do
		local r = rayon((k - 0.5) / ANNEAUX)
		local p, e = anneau:Clone(), Vector3.new(r, r, PAS)
		p.Name, p.Size = "Corps" .. k, p.Size * e
		p:SetAttribute("Centre", (p:GetAttribute("Centre") :: Vector3) * e)
		p.Parent = modele
	end
	anneau:Destroy()
	for i, q in PATTES do
		Dragon.piece("Patte" .. i, if q[2] < 0 then "PatteG" else "PatteD", Vector3.one, peau).Parent = modele
	end
	local perle = Instance.new("Part")
	perle.Name, perle.Shape, perle.Size = "Perle", Enum.PartType.Ball, Vector3.one * 0.44
	perle.Color, perle.Material = Color3.fromHex("ff7a4a"), Enum.Material.Neon
	perle.Anchored, perle.CanCollide, perle.CanTouch, perle.CanQuery, perle.CastShadow =
		true, false, false, false, false
	perle.Parent = modele
	for _, q in modele:GetDescendants() do
		q.Archivable = not q:IsA("SurfaceAppearance") -- une image modifiable ne s'enregistre pas dans la map
	end
	return modele
end

-- Place les pièces données et cache les autres. `echelle` : 1 pour l'aura, plus grand pour l'emote.
function Dragon.montrer(modele: Instance, centre: CFrame, pieces: Pieces, echelle: number)
	local change = (modele:GetAttribute("Echelle") or 1) ~= echelle
	local parts, cadres = {}, {}
	for _, p in modele:GetChildren() do
		if p:IsA("MeshPart") then
			local origine = p:GetAttribute("Centre") :: Vector3
			if change then
				local taille = p:GetAttribute("Taille") or p.Size
				p:SetAttribute("Taille", taille)
				p.Size = (taille :: Vector3) * echelle
			end
			local c = pieces[p.Name]
			local cache = if c then 0 else 1
			if p.Transparency ~= cache then
				p.Transparency = cache
			end
			if c then
				table.insert(parts, p)
				table.insert(cadres, centre * c * CFrame.new(origine * echelle))
			end
		end
	end
	modele:SetAttribute("Echelle", echelle)
	workspace:BulkMoveTo(parts, cadres, Enum.BulkMoveMode.FireCFrameChanged)
end

-- Les points de l'aura marqués `Porte` suivent la perle ou la queue.
function Dragon.suivre(porteur: Instance, centre: CFrame, suivis: { [string]: Vector3 })
	for _, a in porteur:GetChildren() do
		local nom = a:GetAttribute("Porte")
		if nom and a:IsA("Attachment") and suivis[nom :: string] then
			a.WorldPosition = centre * (suivis[nom :: string] + (a:GetAttribute("Ecart") :: Vector3))
		end
	end
end

-- `centre` : le centre du corps du joueur.
function Dragon.placer(modele: Model, porteur: Instance, centre: CFrame, t: number)
	local pieces, suivis = Dragon.pose(t)
	Dragon.montrer(modele, centre, pieces, 1)
	local perle = modele:FindFirstChild("Perle") :: BasePart
	perle.CFrame = centre * CFrame.new(suivis.Perle)
	Dragon.suivre(porteur, centre, suivis)
end

-- Aperçu dans la map sans lancer de partie : à relancer après chaque ouverture de Studio.
function Dragon.apercu(socle: BasePart): Model
	local vieux = socle:FindFirstChild("Dragon")
	if vieux then
		vieux:Destroy()
	end
	local modele = Dragon.fabriquer()
	modele.Parent = socle
	local lien: RBXScriptConnection
	lien = game:GetService("RunService").Heartbeat:Connect(function()
		if modele:IsDescendantOf(workspace) then
			Dragon.placer(modele, socle, CFrame.new(socle.Position), os.clock() % 1000)
		else
			lien:Disconnect()
		end
	end)
	return modele
end

return Dragon
