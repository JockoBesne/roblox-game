--!strict
-- Le samouraï de l'aura légendaire « Samouraï des âmes » : squelette spectral en armure qui entoure le joueur, bras en garde ;
-- toutes les 8 secondes il ouvre sa gueule d'oni et referme les bras. Objets : spectre_sculpt.py.
-- `pose(t)` : même formule que spectre.py, pour l'aperçu.
-- Repère : centre du corps, l'arrière vers +Z. En jeu, un module client reprendra `placer`.
local AssetService = game:GetService("AssetService")

local Spectre = {}

local G = 2.45 -- échelle de la tête
local COU, MACHOIRE = Vector3.new(0, 3.16, 0.66), Vector3.new(0, 0.44, 0.06) * G
local BRAS, AVANT = 2.2, 2.3 -- longueurs des os
local BAS, CYCLE, GARDE, TOURS = -0.55, 8, 5, 5
local POIGNEE = Vector3.new(-0.22, 0.53, 0) * 1.75 -- dans le poing, là où passe le sabre
local V = "rbxasset://textures/vfx-preview/" -- images et objets visibles sur ce PC seulement tant qu'ils ne sont pas publiés

-- Rempli par poser_animees.py : adresse de chaque fichier et centre de chaque pièce (le maillage est centré).
local FICHIERS: { [string]: string } = {}
local CENTRES: { [string]: { number } } = {}

-- Un geste : mains et regard dans le repère du corps, à l'échelle 1. `gueule` : 0 fermée, 1 grande ouverte.
-- `lame` : direction du sabre ; elle ferme le poing droit autour de la poignée. `fourreau` : direction du fourreau tenu à gauche.
-- `tient` : 1 quand `droit` et `gauche` désignent ce que la main serre, 0 quand ils désignent le poignet.
export type Geste = {
	corps: CFrame,
	echelle: number,
	droit: Vector3,
	gauche: Vector3,
	regard: CFrame,
	gueule: number,
	lame: Vector3?,
	fourreau: Vector3?,
	tientD: number?,
	tientG: number?,
}

local CORPS = { "Cage", "EpauleD", "EpauleG" }
local EMOTE = { PoingD = true, PoingG = true, Poignee = true, Lame = true, Saya = true, Regard = true }

local sin, cos, angles = math.sin, math.cos, CFrame.Angles

local function doux(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

function Spectre.centre(sorte: string): Vector3
	return Vector3.new(CENTRES[sorte][1], CENTRES[sorte][2], CENTRES[sorte][3])
end

-- Tout le guerrier est un spectre, sauf le visage : plein, sinon Studio dessine l'arrière du casque par-dessus.
function Spectre.opacite(nom: string): number
	if nom == "Crane" or nom == "Machoire" or nom == "Regard" then
		return 1
	elseif nom:sub(1, 6) == "Epaule" or nom == "Casque" then
		return 0.54
	elseif nom:sub(1, 4) == "Main" or nom:sub(1, 5) == "Poing" then
		return 0.72
	elseif nom:sub(1, 4) == "Lame" or nom:sub(1, 7) == "Poignee" or nom:sub(1, 4) == "Saya" then
		return 1
	end
	return 0.62
end

-- Cadre d'un os : y de a vers b, x vers l'extérieur du corps.
local function segment(a: Vector3, b: Vector3, dehors: Vector3, s: number): CFrame
	local y = (b - a).Unit
	return CFrame.fromMatrix(a, s * (dehors - y * dehors:Dot(y)).Unit, y)
end

-- Geste de l'aura.
function Spectre.geste(t: number): Geste
	local f, e = 2 * math.pi * t, t % CYCLE - GARDE
	local k = doux(e / 0.35) * (1 - doux((e - 1.5) / 0.8))
	local corps = CFrame.new(0, BAS + 0.07 * sin(f / 4.3), 0) * angles(-0.03 + 0.02 * sin(f / 4.3) - 0.05 * k, 0, 0)
	local function main(s: number): Vector3
		local garde = Vector3.new(s * 2.70, -0.45 + 0.10 * sin(f / 3.7 + s), -2.05 + 0.08 * sin(f / 4.7 - s))
		return corps:PointToObjectSpace(garde:Lerp(Vector3.new(s * 2.05, -0.30 + 0.30 * s, -2.10), k))
	end
	return {
		corps = corps,
		echelle = 1,
		droit = main(1),
		gauche = main(-1),
		regard = angles(0, 0.22 * sin(f / 7.1) * (1 - k), 0) * angles(-0.12 + 0.04 * sin(f / 5.3) + 0.14 * k, 0, 0),
		gueule = k + 0.115 * sin(f / 2.9),
	}
end

-- Places des pièces et points suivis, dans le repère du joueur.
function Spectre.pose(t: number, geste: Geste?): ({ [string]: CFrame }, { [string]: Vector3 })
	local g = geste or Spectre.geste(t)
	local cadres: { [string]: CFrame }, suivis: { [string]: Vector3 } = {}, {}
	local tete = g.regard + COU
	local machoire = tete * CFrame.new(MACHOIRE) * angles(-0.16 - 0.26 * g.gueule, 0, 0)
	local reperes: { [string]: CFrame } = { Crane = tete, Casque = tete, Machoire = machoire }
	if geste then
		reperes.Regard = tete -- pièce de l'emote seulement
	end
	for _, nom in CORPS do
		reperes[nom] = CFrame.identity
	end
	suivis.Tete, suivis.Gueule = tete * Vector3.new(0, 1.9, 0.9), tete * Vector3.new(0, 0.1, -1.0)
	for _, s in { 1, -1 } do
		local l = if s > 0 then "D" else "G"
		local epaule, cible = Vector3.new(s * 2.52, 2.50, 0.80), if s > 0 then g.droit else g.gauche
		local dehors = Vector3.new(s * 0.85, -0.55, 0.45)
		local axe = if s > 0 then g.lame else g.fourreau
		local prise = Vector3.new(s * POIGNEE.X, POIGNEE.Y, POIGNEE.Z)
		local bras, avant, main
		local poignet, repos = cible, epaule
		for _ = 1, if geste then 5 else 1 do -- la main se règle sur ce qu'elle serre, le poignet sur la main
			local ecart = cible - repos
			if geste then -- l'épaule accompagne le bras qui va loin
				ecart = poignet - repos
				epaule = repos + ecart.Unit * math.clamp(ecart.Magnitude - 3.8, 0, 0.75)
				ecart = poignet - epaule
			end
			local n = ecart.Unit
			local d = math.clamp(ecart.Magnitude, 0.6, BRAS + AVANT - 0.03)
			local a = (BRAS ^ 2 - AVANT ^ 2 + d * d) / (2 * d)
			local coude = epaule + n * a + (dehors - n * dehors:Dot(n)).Unit * math.sqrt(BRAS ^ 2 - a * a)
			local bout = epaule + n * d
			bras, avant = segment(epaule, coude, dehors, s), segment(coude, bout, dehors, s)
			main = avant.Rotation + bout
			if axe then -- le poing : poignée en travers de la paume, dans le prolongement de l'avant-bras
				local z = axe.Unit
				local y = avant.UpVector - z * z:Dot(avant.UpVector)
				y = if y.Magnitude > 0.05 then y.Unit else (dehors - z * dehors:Dot(z)).Unit
				main = CFrame.fromMatrix(bout, y:Cross(z), y, z)
			end
			poignet = cible - main.Rotation * prise * ((if s > 0 then g.tientD else g.tientG) or 0)
		end
		reperes["Bras" .. l], reperes["Avant" .. l] = bras, avant
		if geste then
			reperes["Epaule" .. l] = CFrame.new(epaule - repos)
		end
		reperes[(if axe then "Poing" else "Main") .. l] = main
		if axe then
			suivis["Prise" .. l] = main * prise
		end
		suivis["Oeil" .. l] = tete * (Vector3.new(s * 0.158, 0.604, -0.372) * G)
		suivis["Main" .. l] = main * Vector3.new(0, 0.8, 0)
		suivis["Epaule" .. l] = epaule + Vector3.new(s * 0.25, 0.45, 0)
	end
	for nom, c in reperes do
		local q = c * CFrame.new(Spectre.centre(nom))
		cadres[nom] = g.corps * (q.Rotation + q.Position * g.echelle)
	end
	for nom, p in suivis do
		suivis[nom] = g.corps * (p * g.echelle)
	end
	for j = 0, TOURS - 1 do -- la tempête autour des pieds
		local f = 2 * math.pi * t
		local a, r = 2 * math.pi * (t / 2.6 + j / TOURS), 2.2 + 0.45 * sin(f / 3.1 + 2 * j)
		suivis["Tour" .. j + 1] = Vector3.new(r * cos(a), -2.35 + 0.45 * sin(f / 2.3 + 1.7 * j), r * sin(a))
	end
	return cadres, suivis
end

-- Un fichier de ce PC ne marche pas directement dans une SurfaceAppearance (« Local asset is not supported ») :
-- il faut passer par une image modifiable. En jeu, l'objet publié portera la sienne.
local function habiller(): SurfaceAppearance
	local function image(nom: string): Content
		return Content.fromObject(AssetService:CreateEditableImageAsync(Content.fromUri(V .. FICHIERS[nom])))
	end
	local peau = AssetService:CreateSurfaceAppearanceAsync({
		ColorMap = image("SpectrePeau1.png"),
		EmissiveMask = image("SpectreLueur1.png"),
	})
	peau.EmissiveStrength, peau.EmissiveTint = 1.4, Color3.new(1, 1, 1)
	return peau
end

-- `armes` : avec le poing fermé et les deux katanas de l'emote (« J » : celui du joueur).
function Spectre.fabriquer(armes: boolean?): Model
	local modele = Instance.new("Model")
	modele.Name = "Spectre"
	local peau = habiller()
	for sorte in CENTRES do
		if EMOTE[sorte] and not armes then
			continue
		end
		local p = AssetService:CreateMeshPartAsync(Content.fromUri(V .. FICHIERS["Spectre" .. sorte .. ".mesh"]))
		p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
		p.Material = Enum.Material.SmoothPlastic
		p.TextureContent = Content.fromUri(V .. FICHIERS["SpectrePeau1.png"]) -- secours, sans lueur : reste dans la map enregistrée
		p:SetAttribute("Taille", p.MeshSize)
		for _, nom in
			if sorte == "Lame" or sorte == "Poignee" or sorte == "Saya" then { sorte, sorte .. "J" } else { sorte }
		do
			local q, h = p:Clone(), peau:Clone()
			if sorte == "Regard" then -- des yeux de lumière, pas de matière
				q.Material, q.Color, q.TextureContent = Enum.Material.Neon, Color3.fromHex("d9b8ff"), Content.none
				h:Destroy()
				q.Name, q.Parent = nom, modele
				continue
			end
			h.Archivable = false -- une image modifiable ne s'enregistre pas dans la map
			q.Name, q.Transparency = nom, 1 - Spectre.opacite(nom)
			h.Parent, q.Parent = q, modele
		end
		p:Destroy()
	end
	return modele
end

-- `centre` : le centre du corps du joueur ; `porteur` : ses points marqués `Porte` suivent les mains, les yeux, les épaules.
function Spectre.placer(
	modele: Model,
	porteur: Instance,
	centre: CFrame,
	t: number,
	geste: Geste?
): { [string]: Vector3 }
	local places, suivis = Spectre.pose(t, geste)
	local echelle = if geste then geste.echelle else 1
	local parts, cadres = {}, {}
	for nom, c in places do
		local p = modele:FindFirstChild(nom) :: BasePart
		local taille = (p:GetAttribute("Taille") :: Vector3) * echelle
		if (p.Size - taille).Magnitude > 1e-3 then
			p.Size = taille
		end
		table.insert(parts, p)
		table.insert(cadres, centre * c)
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
function Spectre.apercu(socle: BasePart): Model
	local vieux = socle:FindFirstChild("Spectre")
	if vieux then
		vieux:Destroy()
	end
	local modele = Spectre.fabriquer()
	modele.Parent = socle
	local lien: RBXScriptConnection
	lien = game:GetService("RunService").Heartbeat:Connect(function()
		if modele:IsDescendantOf(workspace) then
			Spectre.placer(modele, socle, CFrame.new(socle.Position), os.clock() % 1000)
		else
			lien:Disconnect()
		end
	end)
	return modele
end

return Spectre
