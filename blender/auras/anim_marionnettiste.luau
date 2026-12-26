--!strict
-- Mains de l'aura légendaire « Le Marionnettiste » : deux mains de porcelaine dont les doigts jouent, et huit fils de lumière.
-- `pose(t)` et `fils(t)` : mêmes formules que marionnettiste.py, pour l'aperçu. L'emote passe ses propres gestes à `deux` et `montrer`. Objets : marionnettiste.py.
-- Repère : centre du corps, l'arrière vers +Z. En jeu, un module client reprendra `placer`.
local AssetService = game:GetService("AssetService")

local Marionnettiste = {}

local E, COUP = 1.08, 7 -- échelle d'une main ; secondes entre deux coups de fil d'une même main
-- base (x vers le pouce, y, z), cap (degrés, vers le pouce), échelle ; de l'index à l'auriculaire, puis le pouce
local DOIGTS = {
	{ 0.335, 0.99, 0.01, 7, 0.98 },
	{ 0.115, 1.06, 0.035, 1.5, 1.08 },
	{ -0.110, 1.02, 0.02, -4, 1.0 },
	{ -0.315, 0.91, -0.01, -11, 0.82 },
	{ 0.30, 0.30, -0.06, 48, 1.06 },
}
local LONG = { 0.57, 0.41, 0.30 }
local BOUT = Vector3.new(0, 0.55, -0.07) -- bout de l'ongle, depuis la dernière articulation
-- fils : doigt, point du corps (x côté main, y, z), mou
local FILS = {
	{ 5, 0.42, 2.06, 0.30, 0.10 },
	{ 1, 1.12, 1.02, 0.50, 0.16 },
	{ 2, 1.66, -0.96, 0.48, 0.30 },
	{ 3, 2.04, 0.10, 0.40, 0.22 },
}
local V = "rbxasset://textures/vfx-preview/" -- images et objets visibles sur ce PC seulement tant qu'ils ne sont pas publiés

-- Rempli par poser_animees.py : adresse de chaque fichier et centre de chaque pièce (le maillage est centré).
local FICHIERS: { [string]: string } = {}
local CENTRES: { [string]: { number } } = {}

export type Main = { [string]: { cadre: CFrame, echelle: number } }
-- Un geste de la main : cadre du poignet, pli des trois phalanges de chaque doigt (radians), écartement des doigts, échelle.
export type Geste = { poignet: CFrame, plis: { { number } }, ecart: number, echelle: number }
-- `ventre` : de combien le milieu du fil s'écarte de la ligne droite ; `force` : 0 au repos, 1 fil qui flambe.
export type Fil = { depart: Vector3, arrivee: Vector3, ventre: Vector3, force: number, largeur: number }

local function doux(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

-- Coup de fil : la main tire d'un coup sec, puis redescend. s : 1 côté droit du joueur, -1 côté gauche.
function Marionnettiste.coup(t: number, s: number): number
	local e = (t + (if s < 0 then COUP / 2 else 0)) % COUP
	return doux(e / 0.14) * (1 - doux((e - 0.30) / 1.5))
end

local sin, angles = math.sin, CFrame.Angles

-- Geste de l'aura : la main flotte derrière l'épaule, les doigts jouent l'un après l'autre.
function Marionnettiste.geste(t: number, s: number): Geste
	local k, f = Marionnettiste.coup(t, s), 2 * math.pi * t
	local poignet = CFrame.new(
		s * (2.16 + 0.05 * sin(f / 5.3 + s)),
		3.98 + 0.10 * sin(f / 4.1 + 1.3 * s) + 0.42 * k,
		0.95 + 0.06 * sin(f / 6.1 - s)
	) * angles(0, s * (0.34 + 0.05 * sin(f / 6.7)), 0) * angles(0, 0, -s * (0.27 + 0.04 * sin(f / 4.7 + s) - 0.10 * k)) * angles(
		-0.24 - 0.16 * k + 0.05 * sin(f / 3.9 + 2 * s),
		0,
		0
	) * angles(0, 0, math.pi)
	local plis = {}
	for j in DOIGTS do
		local jeu = 0.5 + 0.5 * sin(f / 3.4 - 0.85 * (j - 1) + (if s > 0 then 0 else 2.1))
		local q = if j == 5
			then { 0.10 + 0.16 * jeu, 0.22 + 0.16 * jeu, 0.20 }
			else { 0.16 + 0.30 * jeu + 0.04 * (j - 1), 0.26 + 0.42 * jeu, 0.16 + 0.22 * jeu }
		for i in q do
			q[i] *= 1 - 0.55 * k
		end
		plis[j] = q
	end
	return { poignet = poignet, plis = plis, ecart = 1, echelle = 1 }
end

-- Cadre du poignet et des quinze phalanges d'une main qui fait ce geste.
function Marionnettiste.main(g: Geste, s: number): Main
	local lettre, k = if s > 0 then "D" else "G", E * g.echelle
	local o: Main = { ["Paume" .. lettre] = { cadre = g.poignet, echelle = k } }
	for j, q in DOIGTS do
		local e = k * q[5]
		local c = g.poignet * CFrame.new(s * q[1] * k, q[2] * k, q[3] * k) * angles(0, 0, -s * math.rad(q[4]) * g.ecart)
		if j == 5 then
			c *= angles(0, s * 0.75, 0)
		end
		for i = 1, 3 do
			c *= angles(-g.plis[j][i], 0, 0)
			o[`Doigt{lettre}{j}{i}`] = { cadre = c, echelle = e }
			c *= CFrame.new(0, LONG[i] * e, 0)
		end
	end
	return o
end

-- Bout de l'ongle du doigt j (1 : index, 5 : pouce).
function Marionnettiste.ongle(pieces: Main, s: number, j: number): Vector3
	local p = pieces[`Doigt{if s > 0 then "D" else "G"}{j}3`]
	return p.cadre * (BOUT * p.echelle)
end

-- Toutes les pièces, plus les points suivis par des particules (bras brisés).
function Marionnettiste.pose(t: number): (Main, { [string]: Vector3 })
	return Marionnettiste.deux(Marionnettiste.geste(t, 1), Marionnettiste.geste(t, -1))
end

function Marionnettiste.deux(droite: Geste, gauche: Geste): (Main, { [string]: Vector3 })
	local o, suivis = Marionnettiste.main(droite, 1), {}
	for nom, p in Marionnettiste.main(gauche, -1) do
		o[nom] = p
	end
	for _, l in { "D", "G" } do
		local p = o["Paume" .. l]
		suivis["Bras" .. l] = p.cadre * Vector3.new(0, -0.86 * p.echelle, 0)
		suivis["Main" .. l] = p.cadre * Vector3.new(0, 0.6 * p.echelle, 0)
	end
	return o, suivis
end

-- Fils de lumière, quatre par main, des ongles jusqu'au corps.
function Marionnettiste.fils(t: number, pieces: Main): { Fil }
	local o = {}
	for _, s in { 1, -1 } do
		local k = Marionnettiste.coup(t, s)
		for _, q in FILS do
			table.insert(o, {
				depart = Marionnettiste.ongle(pieces, s, q[1]),
				arrivee = Vector3.new(s * q[2], q[3], q[4]),
				ventre = Vector3.new(0, -q[5] * (1 - 0.9 * k), 0),
				force = k,
				largeur = 1,
			})
		end
	end
	return o
end

-- Peau dont les cassures luisent. Un fichier de ce PC ne marche pas directement dans une SurfaceAppearance
-- (« Local asset is not supported ») : il faut passer par une image modifiable. En jeu, l'objet publié portera la sienne.
local function habiller(): SurfaceAppearance
	local function image(nom: string): Content
		return Content.fromObject(AssetService:CreateEditableImageAsync(Content.fromUri(V .. FICHIERS[nom])))
	end
	local peau = AssetService:CreateSurfaceAppearanceAsync({
		ColorMap = image("MarionnettistePeau1.png"),
		EmissiveMask = image("MarionnettisteLueur1.png"),
	})
	peau.EmissiveStrength, peau.EmissiveTint = 1.4, Color3.new(1, 1, 1)
	return peau
end

local function piece(sorte: string, peau: SurfaceAppearance): MeshPart
	local p = AssetService:CreateMeshPartAsync(Content.fromUri(V .. FICHIERS["Marionnettiste" .. sorte .. ".mesh"]))
	local c = CENTRES[sorte]
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
	p.Material = Enum.Material.SmoothPlastic
	p.TextureContent = Content.fromUri(V .. FICHIERS["MarionnettistePeau1.png"]) -- secours, sans lueur : reste dans la map enregistrée
	p:SetAttribute("Centre", Vector3.new(c[1], c[2], c[3]))
	p:SetAttribute("Taille", p.MeshSize)
	peau:Clone().Parent = p
	return p
end

-- `fils` : nombre de fils (8 pour l'aura).
function Marionnettiste.fabriquer(fils: number?): Model
	local modele = Instance.new("Model")
	modele.Name = "Mains"
	local peau, sortes = habiller(), {}
	for sorte in CENTRES do
		sortes[sorte] = piece(sorte, peau)
	end
	for nom, q in (Marionnettiste.pose(0)) do
		local sorte = if CENTRES[nom] then nom else "Phalange" .. nom:sub(-1)
		local p = sortes[sorte]:Clone()
		p.Name, p.Size = nom, (p:GetAttribute("Taille") :: Vector3) * q.echelle
		p.Parent = modele
	end
	for _, p in sortes do
		p:Destroy()
	end
	local support = Instance.new("Part")
	support.Name, support.Transparency, support.Size = "Fils", 1, Vector3.one * 0.2
	support.Anchored, support.CanCollide, support.CanTouch, support.CanQuery, support.CastShadow =
		true, false, false, false, false
	for i = 1, fils or 2 * #FILS do
		local a, b, fil = Instance.new("Attachment"), Instance.new("Attachment"), Instance.new("Beam")
		a.Name, b.Name, fil.Name = "Depart" .. i, "Arrivee" .. i, "Fil" .. i
		fil.Attachment0, fil.Attachment1 = a, b
		fil.Texture = V .. FICHIERS["MarionnettisteFil1.png"]
		fil.TextureMode, fil.TextureLength, fil.TextureSpeed = Enum.TextureMode.Wrap, 1.6, 0.8 -- la lumière descend le long du fil
		fil.FaceCamera, fil.Segments = true, 12
		fil.LightEmission, fil.LightInfluence, fil.Brightness = 0.7, 0, 1.5
		fil.Transparency = NumberSequence.new(0)
		a.Parent, b.Parent, fil.Parent = support, support, support
	end
	support.Parent = modele
	for _, q in modele:GetDescendants() do
		q.Archivable = not q:IsA("SurfaceAppearance") -- une image modifiable ne s'enregistre pas dans la map
	end
	return modele
end

local function axe(p: Vector3, x: Vector3): CFrame
	local y = if math.abs(x.Z) < 0.9 then x:Cross(Vector3.zAxis).Unit else x:Cross(Vector3.yAxis).Unit
	return CFrame.fromMatrix(p, x, y)
end

-- Met les 32 pièces et les fils en place autour du centre du corps.
function Marionnettiste.montrer(modele: Model, centre: CFrame, pieces: Main, fils: { Fil })
	local parts, cadres = {}, {}
	for nom, q in pieces do
		local p = modele:FindFirstChild(nom) :: MeshPart
		local taille = (p:GetAttribute("Taille") :: Vector3) * q.echelle
		if (p.Size - taille).Magnitude > 1e-3 then
			p.Size = taille
		end
		table.insert(parts, p)
		table.insert(cadres, centre * q.cadre * CFrame.new((p:GetAttribute("Centre") :: Vector3) * q.echelle))
	end
	workspace:BulkMoveTo(parts, cadres, Enum.BulkMoveMode.FireCFrameChanged)
	local support = modele:FindFirstChild("Fils") :: BasePart
	support.CFrame = centre
	for i, f in fils do
		local fil = support:FindFirstChild("Fil" .. i) :: Beam
		fil.Enabled = f.largeur > 0.02
		if not fil.Enabled then
			continue
		end
		local milieu = (f.depart + f.arrivee) / 2 + f.ventre
		local u, v = milieu - f.depart, f.arrivee - milieu;
		(fil.Attachment0 :: Attachment).CFrame = axe(f.depart, u.Unit);
		(fil.Attachment1 :: Attachment).CFrame = axe(f.arrivee, v.Unit)
		fil.CurveSize0, fil.CurveSize1 = u.Magnitude * 2 / 3, v.Magnitude * 2 / 3
		-- le fil s'illumine quand la main tire
		fil.Width0, fil.Width1 = (0.13 + 0.10 * f.force) * f.largeur, (0.11 + 0.10 * f.force) * f.largeur
	end
end

-- `centre` : le centre du corps du joueur ; `porteur` : ses points marqués `Porte` suivent les bras brisés.
function Marionnettiste.placer(modele: Model, porteur: Instance, centre: CFrame, t: number)
	local pieces, suivis = Marionnettiste.pose(t)
	Marionnettiste.montrer(modele, centre, pieces, Marionnettiste.fils(t, pieces))
	Marionnettiste.porter(porteur, centre, suivis)
end

function Marionnettiste.porter(porteur: Instance, centre: CFrame, suivis: { [string]: Vector3 })
	for _, a in porteur:GetChildren() do
		local nom = a:GetAttribute("Porte")
		if nom and a:IsA("Attachment") and suivis[nom :: string] then
			a.WorldPosition = centre * (suivis[nom :: string] + (a:GetAttribute("Ecart") :: Vector3))
		end
	end
end

-- Aperçu dans la map sans lancer de partie : à relancer après chaque ouverture de Studio.
function Marionnettiste.apercu(socle: BasePart): Model
	local vieux = socle:FindFirstChild("Mains")
	if vieux then
		vieux:Destroy()
	end
	local modele = Marionnettiste.fabriquer()
	modele.Parent = socle
	local lien: RBXScriptConnection
	lien = game:GetService("RunService").Heartbeat:Connect(function()
		if modele:IsDescendantOf(workspace) then
			Marionnettiste.placer(modele, socle, CFrame.new(socle.Position), os.clock() % 1000)
		else
			lien:Disconnect()
		end
	end)
	return modele
end

return Marionnettiste
