--!strict
-- Le gardien de l'aura légendaire « Le Gardien recollé » : héros de manga en 24 pièces, rafale de coups, plaques qui éclatent puis se ressoudent.
-- `pose(t)` : même formule que gardien.py, pour l'aperçu. Objets : gardien.py.
-- Repère : centre du corps, l'arrière vers +Z. En jeu, un module client reprendra `placer`.
local AssetService = game:GetService("AssetService")

local Gardien = {}

local BASE = Vector3.new(0, 3.42, 0.95) -- le milieu des épaules du gardien
local ROSACE, PANS = Vector3.new(0, 1.12, 0.54), 10 -- milieu de la rosace, depuis BASE
local CYCLE, CASSE = 7, 2.2 -- la rafale ouvre le cycle ; les plaques éclatent à CASSE puis se ressoudent
local OS = 0.86 -- longueur du bras et de l'avant-bras
local V = "rbxasset://textures/vfx-preview/" -- images et objets visibles sur ce PC seulement tant qu'ils ne sont pas publiés

-- Rempli par poser_animees.py : adresse de chaque fichier et centre de chaque pièce (le maillage est centré).
local FICHIERS: { [string]: string } = {}
local CENTRES: { [string]: { number } } = {}

export type Piece = { sorte: string, cadre: CFrame, taille: number }
-- Un geste du gardien. Les poings sont dans le repère du torse, à l'échelle 1 ; `casse` : 0 entier, 1 plaques écartées ;
-- `loin`, `vitrail` : écartement et échelle des pans de la rosace.
export type Geste = {
	corps: CFrame,
	echelle: number,
	droit: Vector3,
	gauche: Vector3,
	casse: number,
	loin: number,
	vitrail: number,
}

-- ordre de pose() dans gardien.py : pièces du torse, bras, pans de la rosace
local NOMS = {
	"Torse",
	"Tete",
	"PecD",
	"PecG",
	"DosD",
	"DosG",
	"EpauleD",
	"EpauleG",
	"BrasD",
	"AvantD",
	"PoingD",
	"BrasG",
	"AvantG",
	"PoingG",
}
for _ = 1, PANS do
	table.insert(NOMS, "Pan")
end

local function doux(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

local sin, cos, angles = math.sin, math.cos, CFrame.Angles

-- 0 : pièce en place, 1 : écartée. Tout éclate d'un coup, puis les pièces reviennent l'une après l'autre.
function Gardien.brise(t: number, i: number): number
	local e = (t - CASSE) % CYCLE
	return doux(e / 0.12) * (1 - doux((e - 0.9 - 0.07 * (i % 10)) / 0.5))
end

-- Place du poing dans le repère du torse : garde ouverte, ou rafale. s : 1 côté droit, -1 côté gauche.
function Gardien.poing(t: number, s: number): Vector3
	local e, f = t % CYCLE, 2 * math.pi * t
	local garde = Vector3.new(s * 1.86, -0.98 + 0.06 * sin(f / 3.3 + s), -0.42 + 0.05 * sin(f / 4.7 - s))
	local x = (e * 3 + (if s < 0 then 0.5 else 0)) % 1
	local k = if x < 0.3 then doux(x / 0.3) else 1 - doux((x - 0.3) / 0.7)
	local coup = Vector3.new(s * 1.45, -0.10, 0.10):Lerp(Vector3.new(s * 0.55, 0.12, -1.52), k)
	return garde:Lerp(coup, doux(e / 0.2) * (1 - doux((e - 1.7) / 0.4)))
end

-- Cadre d'un os : y de a vers b, x vers l'extérieur du corps.
local function segment(a: Vector3, b: Vector3, dehors: Vector3, s: number): CFrame
	local y = (b - a).Unit
	return CFrame.fromMatrix(a, s * (dehors - y * dehors:Dot(y)).Unit, y)
end

-- Geste de l'aura.
function Gardien.geste(t: number): Geste
	local f = 2 * math.pi * t
	return {
		corps = CFrame.new(BASE + Vector3.new(0, 0.08 * sin(f / 4.3), 0))
			* angles(0, 0.08 * sin(f / 6.3), 0)
			* angles(-0.16 + 0.03 * sin(f / 4.9), 0, 0),
		echelle = 1,
		droit = Gardien.poing(t, 1),
		gauche = Gardien.poing(t, -1),
		casse = 0,
		loin = 0,
		vitrail = 1,
	}
end

-- `geste` : celui de l'emote ; sans lui, l'aura et ses brisures régulières.
function Gardien.pose(t: number, geste: Geste?): ({ Piece }, { [string]: Vector3 })
	local f = 2 * math.pi * t
	local g = geste or Gardien.geste(t)
	local corps, taille = g.corps, g.echelle
	local function brise(i: number): number
		return if geste then g.casse else Gardien.brise(t, i)
	end
	local membres: { [string]: CFrame } = {}
	for _, s in { 1, -1 } do
		local l = if s > 0 then "D" else "G"
		local epaule, cible, dehors =
			Vector3.new(s, 0.16, 0), if s > 0 then g.droit else g.gauche, Vector3.new(s, 0.15, 0.7)
		local n = (cible - epaule).Unit
		local d = math.min((cible - epaule).Magnitude, 2 * OS - 0.02)
		local coude = epaule + n * d / 2 + (dehors - n * dehors:Dot(n)).Unit * math.sqrt(OS ^ 2 - d * d / 4)
		local main = epaule + n * d
		membres["Bras" .. l] = segment(epaule, coude, dehors, s)
		local avant = segment(coude, main, dehors, s)
		membres["Avant" .. l], membres["Poing" .. l] = avant, avant.Rotation + main
	end
	local o, suivis = {}, {}
	for n, nom in NOMS do
		local i, q = n - 1, CENTRES[nom]
		local c = Vector3.new(q[1], q[2], q[3])
		local cadre: CFrame
		if nom == "Pan" then
			local j = i - 14
			local loin = 0.04 + 0.04 * sin(f / 3.7 + 2.4 * j) + 0.4 * brise(j) + g.loin
			cadre = CFrame.new(ROSACE)
				* angles(0, 0, 2 * math.pi * (j / PANS + t / 60))
				* CFrame.new(c * g.vitrail + Vector3.new(0, loin, 0))
		elseif membres[nom] then
			cadre = membres[nom] * CFrame.new(c)
		else
			local k = if i > 1 then brise(i) else 0
			cadre = CFrame.new(c + c / math.max(0.01, c.Magnitude) * 0.34 * k)
				* angles(0.5 * k * sin(2.1 * i), 0, 0)
				* angles(0, 0, 0.4 * k * cos(1.3 * i))
		end
		cadre = corps * (cadre.Rotation + cadre.Position * taille)
		o[n] = { sorte = nom, cadre = cadre, taille = if nom == "Pan" then taille * g.vitrail else taille }
		if nom:sub(1, 5) == "Poing" then
			suivis[nom] = cadre.Position
		end
	end
	suivis.Rosace = corps * (ROSACE * taille)
	return o, suivis
end

-- Un fichier de ce PC ne marche pas directement dans une SurfaceAppearance (« Local asset is not supported ») :
-- il faut passer par une image modifiable. En jeu, l'objet publié portera la sienne.
local function habiller(): SurfaceAppearance
	local function image(nom: string): Content
		return Content.fromObject(AssetService:CreateEditableImageAsync(Content.fromUri(V .. FICHIERS[nom])))
	end
	local peau = AssetService:CreateSurfaceAppearanceAsync({
		ColorMap = image("GardienPeau1.png"),
		EmissiveMask = image("GardienLueur1.png"),
	})
	peau.EmissiveStrength, peau.EmissiveTint = 1.4, Color3.new(1, 1, 1)
	return peau
end

Gardien.EPEE = { "EpeeGarde", "EpeeLame1", "EpeeLame2", "EpeeLame3", "EpeeLame4", "EpeeLame5" }
function Gardien.centre(sorte: string): Vector3
	return Vector3.new(CENTRES[sorte][1], CENTRES[sorte][2], CENTRES[sorte][3])
end

-- `armes` : avec les six morceaux de l'épée de l'emote.
function Gardien.fabriquer(armes: boolean?): Model
	local modele = Instance.new("Model")
	modele.Name = "Gardien"
	local peau, sortes = habiller(), {}
	for sorte in CENTRES do
		if not armes and sorte:sub(1, 4) == "Epee" then
			continue
		end
		local p = AssetService:CreateMeshPartAsync(Content.fromUri(V .. FICHIERS["Gardien" .. sorte .. ".mesh"]))
		p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
		p.Material = Enum.Material.SmoothPlastic
		p.TextureContent = Content.fromUri(V .. FICHIERS["GardienPeau1.png"]) -- secours, sans lueur : reste dans la map enregistrée
		p:SetAttribute("Taille", p.MeshSize)
		sortes[sorte] = p
	end
	local noms: { [string]: string } = {}
	for n, nom in NOMS do
		noms["Eclat" .. n] = nom
	end
	for _, nom in if armes then Gardien.EPEE else {} do
		noms[nom] = nom
	end
	for n, nom in noms do
		local p, q = sortes[nom]:Clone(), peau:Clone()
		q.Archivable = false -- une image modifiable ne s'enregistre pas dans la map
		p.Name, q.Parent, p.Parent = n, p, modele
	end
	for _, p in sortes do
		p:Destroy()
	end
	return modele
end

-- `centre` : le centre du corps du joueur ; `porteur` : ses points marqués `Porte` suivent les poings et la rosace.
function Gardien.placer(
	modele: Model,
	porteur: Instance,
	centre: CFrame,
	t: number,
	geste: Geste?
): { [string]: Vector3 }
	local pieces, suivis = Gardien.pose(t, geste)
	local parts, cadres = {}, {}
	for n, q in pieces do
		local p = modele:FindFirstChild("Eclat" .. n) :: BasePart
		local taille = (p:GetAttribute("Taille") :: Vector3) * q.taille
		if (p.Size - taille).Magnitude > 1e-3 then
			p.Size = taille
		end
		parts[n], cadres[n] = p, centre * q.cadre
	end
	workspace:BulkMoveTo(parts, cadres, Enum.BulkMoveMode.FireCFrameChanged)
	for _, a in porteur:GetChildren() do
		local nom = a:GetAttribute("Porte")
		if nom and a:IsA("Attachment") and suivis[nom :: string] then
			a.WorldPosition = centre * (suivis[nom :: string] + (a:GetAttribute("Ecart") :: Vector3))
		end
	end
	return suivis
end

-- Aperçu dans la map sans lancer de partie : à relancer après chaque ouverture de Studio.
function Gardien.apercu(socle: BasePart): Model
	local vieux = socle:FindFirstChild("Gardien")
	if vieux then
		vieux:Destroy()
	end
	local modele = Gardien.fabriquer()
	modele.Parent = socle
	local lien: RBXScriptConnection
	lien = game:GetService("RunService").Heartbeat:Connect(function()
		if modele:IsDescendantOf(workspace) then
			Gardien.placer(modele, socle, CFrame.new(socle.Position), os.clock() % 1000)
		else
			lien:Disconnect()
		end
	end)
	return modele
end

return Gardien
