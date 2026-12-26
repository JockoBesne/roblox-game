--!strict
-- Lames d'onyx de l'aura mythique « Éclipse ». L'aura : deux ailes de six plumes-sabres, `pose(t)`, même formule que pose()
-- dans eclipse.py. L'emote : douze lames courbes en couronne, `couronne(r)`.
-- Repère : centre du corps, l'arrière vers +Z. En jeu, un module client reprendra `pose` et `montrer`.
local AssetService = game:GetService("AssetService")

local Eclipse = {}

local LAMES = 12
local GRANDE, PETITE = 2.0, 1.25 -- une grande, une petite ; en bas de la couronne elles sont plus courtes
local DOS, SURSAUT = Vector3.new(0, 1.2, 0.75), 9 -- entre les omoplates ; secondes entre deux sursauts des ailes
-- de haut en bas : cap (degrés depuis le haut), place de la base, longueur, finesse
local AILE = {
	{ 14, 1.10, 1.05, 3.2, 1.05 },
	{ 31, 1.20, 0.80, 3.9, 1.0 },
	{ 49, 1.12, 0.48, 3.7, 1.0 },
	{ 67, 0.98, 0.16, 3.1, 1.05 },
	{ 86, 0.82, -0.14, 2.4, 1.15 },
	{ 107, 0.66, -0.42, 1.7, 1.3 },
}
local V = "rbxasset://textures/vfx-preview/" -- images et objets visibles sur ce PC seulement tant qu'ils ne sont pas publiés
local SOL = -3

-- Rempli par poser_animees.py : adresse de chaque fichier et centre de la pièce (le maillage est centré).
local FICHIERS: { [string]: string } = {}
local CENTRES: { [string]: { number } } = {}

-- base de la lame, pointe vers +Y ; taille 0 : cachée ; fin : largeur, 1 par défaut
export type Lame = { cadre: CFrame, taille: number, fin: number? }
export type Reglage = {
	centre: Vector3,
	rayon: number, -- distance entre le centre et la base des lames
	angle: number, -- en degrés
	taille: number, -- échelle des lames
	plie: number, -- couchées le long de l'anneau (radians) ; 0 : dressées vers l'extérieur
	souffle: number, -- horloge de la respiration
}

Eclipse.LAMES = LAMES
Eclipse.CENTRE, Eclipse.RAYON = Vector3.new(0, 1, 0.95), 2.42

function Eclipse.longueur(i: number): number
	return if i % 2 == 1 then GRANDE else PETITE
end

function Eclipse.couronne(r: Reglage): { Lame }
	local o = {}
	for i = 1, LAMES do
		local a = math.rad(360 / LAMES * (i - 1) + r.angle)
		local s = math.sin(2 * math.pi * (r.souffle / 4 - (i - 1) / 6))
		local dehors, cote = Vector3.new(math.sin(a), math.cos(a), 0), Vector3.new(math.cos(a), -math.sin(a), 0)
		local ouvre = math.rad(14 + 5 * s) -- la couronne s'ouvre vers l'arrière et respire
		local y = dehors * math.cos(ouvre) + Vector3.zAxis * math.sin(ouvre)
		local base = r.centre + dehors * (r.rayon + 0.09 * s * r.taille)
		o[i] = {
			cadre = CFrame.fromMatrix(base, cote, y) * CFrame.Angles(0, 0, -r.plie),
			taille = Eclipse.longueur(i) * (0.76 + 0.24 * math.cos(a)) * r.taille,
		}
	end
	return o
end

local function doux(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

-- Les ailes : `t` en secondes ; `k` : 0 repliées et cachées, 1 déployées (l'emote les fait rejaillir).
function Eclipse.pose(t: number, k: number?): { Lame }
	local o, e, ouvre = {}, t % SURSAUT, k or 1
	local sursaut = doux(e / 0.16) * (1 - doux((e - 0.3) / 1.3)) -- de temps en temps elles s'ouvrent d'un coup
	for i = 1, LAMES do
		local j, cote = i - 1, 1
		if i > 6 then
			j, cote = LAMES - i, -1
		end
		local q = AILE[j + 1]
		local bat = math.sin(2 * math.pi * (t / 5 - 0.07 * j - (if cote < 0 then 0.09 else 0))) -- l'onde part du haut
		local a = cote * math.rad(q[1] * ouvre + (2 + 0.8 * j) * bat + (4 + 2 * j) * sursaut)
		local penche = math.rad(20 + 4 * bat - 8 * sursaut) -- couchées vers l'arrière
		local x = cote * Vector3.new(math.cos(a), -math.sin(a), 0)
		local y = Vector3.new(math.sin(a), math.cos(a), 0) * math.cos(penche) + Vector3.zAxis * math.sin(penche)
		o[i] = {
			cadre = CFrame.fromMatrix(DOS + Vector3.new(cote * q[2], q[3], 0.07 * j), x, y),
			taille = q[4] * (if cote > 0 then 1 else 0.92) * ouvre,
			fin = q[5],
		}
	end
	return o
end

-- Peau dont le tranchant et les fentes luisent. Un fichier de ce PC ne marche pas directement dans une SurfaceAppearance
-- (« Local asset is not supported ») : il faut passer par une image modifiable. En jeu, l'objet publié portera la sienne.
local function habiller(): SurfaceAppearance
	local function image(nom: string): Content
		return Content.fromObject(AssetService:CreateEditableImageAsync(Content.fromUri(V .. FICHIERS[nom])))
	end
	local peau = AssetService:CreateSurfaceAppearanceAsync({
		ColorMap = image("EclipsePeau1.png"),
		EmissiveMask = image("EclipseLueur1.png"),
	})
	peau.EmissiveStrength, peau.EmissiveTint = 1.6, Color3.new(1, 1, 1)
	return peau
end

-- `sorte` : "Plume" (ailes de l'aura) ou "Lame" (couronne de l'emote).
function Eclipse.fabriquer(sorte: string): Model
	local modele = Instance.new("Model")
	modele.Name = sorte
	local peau, c = habiller(), CENTRES[sorte]
	local lame = AssetService:CreateMeshPartAsync(Content.fromUri(V .. FICHIERS["Eclipse" .. sorte .. ".mesh"]))
	lame.Anchored, lame.CanCollide, lame.CanTouch, lame.CanQuery, lame.CastShadow = true, false, false, false, false
	lame.Material = Enum.Material.SmoothPlastic
	lame.TextureContent = Content.fromUri(V .. FICHIERS["EclipsePeau1.png"]) -- secours, sans lueur : reste dans la map enregistrée
	lame:SetAttribute("Centre", Vector3.new(c[1], c[2], c[3]))
	lame:SetAttribute("Taille", lame.MeshSize)
	for i = 1, LAMES do
		local p, q = lame:Clone(), peau:Clone()
		q.Archivable = false -- une image modifiable ne s'enregistre pas dans la map
		p.Name, q.Parent, p.Parent = sorte .. i, p, modele
	end
	lame:Destroy()
	return modele
end

-- Place les lames ; celles de taille nulle ou entièrement sous le sol sont cachées.
function Eclipse.montrer(modele: Instance, centre: CFrame, lames: { Lame })
	local parts, cadres = {}, {}
	for i, l in lames do
		local p = modele:FindFirstChild(modele.Name .. i) :: MeshPart
		local pointe = l.cadre * Vector3.new(0, l.taille, 0)
		local vue = l.taille > 0.03 and math.max(l.cadre.Y, pointe.Y) > SOL
		local cache = if vue then 0 else 1
		if p.Transparency ~= cache then
			p.Transparency = cache
		end
		if vue then
			local echelle = Vector3.new(l.taille * (l.fin or 1), l.taille, l.taille)
			local taille = (p:GetAttribute("Taille") :: Vector3) * echelle
			if (p.Size - taille).Magnitude > 1e-3 then
				p.Size = taille
			end
			table.insert(parts, p)
			table.insert(cadres, centre * l.cadre * CFrame.new((p:GetAttribute("Centre") :: Vector3) * echelle))
		end
	end
	workspace:BulkMoveTo(parts, cadres, Enum.BulkMoveMode.FireCFrameChanged)
end

-- Aperçu dans la map sans lancer de partie : à relancer après chaque ouverture de Studio.
function Eclipse.apercu(socle: BasePart): Model
	for _, nom in { "Plume", "Lames" } do
		local vieux = socle:FindFirstChild(nom)
		if vieux then
			vieux:Destroy()
		end
	end
	local modele = Eclipse.fabriquer("Plume")
	modele.Parent = socle
	local lien: RBXScriptConnection
	lien = game:GetService("RunService").Heartbeat:Connect(function()
		if modele:IsDescendantOf(workspace) then
			Eclipse.montrer(modele, CFrame.new(socle.Position), Eclipse.pose(os.clock() % 1000))
		else
			lien:Disconnect()
		end
	end)
	return modele
end

return Eclipse
