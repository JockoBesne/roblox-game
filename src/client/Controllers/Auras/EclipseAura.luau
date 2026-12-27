--!strict
-- Éclipse (mythique). Sur le joueur : deux ailes de six plumes-sabres d'onyx, qui respirent et sursautent de temps en temps.
-- Emote : il fait lever un soleil rouge dans son dos, y pousse la lune du bout du bras et ferme le poing : noir complet, une case
-- de manga. Il s'abat : le sol se fend, douze lames géantes en jaillissent. Il s'élève alors devant l'éclipse, les lames en
-- couronne, puis la prend dans sa main et l'écrase.
-- Mêmes temps que l'animation (art/auras/emotes.py) et que les effets du modèle (attribut Quand).

local Kit = require(script.Parent.Kit)

local EclipseAura = {}

local smooth, spring, mix = Kit.smooth, Kit.spring, Kit.mix

local LAMES = 12
local GRANDE, PETITE = 2.0, 1.25 -- une grande, une petite ; en bas de la couronne elles sont plus courtes
local DOS_AILES, SURSAUT = Vector3.new(0, 1.2, 0.75), 9 -- entre les omoplates ; secondes entre deux sursauts des ailes
-- de haut en bas : cap (degrés depuis le haut), place de la base (x, y), longueur, finesse
local AILE = {
	{ 14, 1.10, 1.05, 3.2, 1.05 },
	{ 31, 1.20, 0.80, 3.9, 1.0 },
	{ 49, 1.12, 0.48, 3.7, 1.0 },
	{ 67, 0.98, 0.16, 3.1, 1.05 },
	{ 86, 0.82, -0.14, 2.4, 1.15 },
	{ 107, 0.66, -0.42, 1.7, 1.3 },
}
local SOL = -3

-- base de la lame, pointe vers +Y ; taille 0 : cachée ; fin : largeur, 1 par défaut
type Lame = { cadre: CFrame, taille: number, fin: number? }

-- Les ailes : `t` en secondes ; `k` : 0 repliées et cachées, 1 déployées (l'emote les fait rejaillir).
local function deployer(t: number, k: number): { Lame }
	local o: { Lame }, e = {}, t % SURSAUT
	local sursaut = smooth(e / 0.16) * (1 - smooth((e - 0.3) / 1.3)) -- de temps en temps elles s'ouvrent d'un coup
	for i = 1, LAMES do
		local j, cote = i - 1, 1
		if i > 6 then
			j, cote = LAMES - i, -1
		end
		local q = AILE[j + 1]
		local bat = math.sin(2 * math.pi * (t / 5 - 0.07 * j - (if cote < 0 then 0.09 else 0))) -- l'onde part du haut
		local a = cote * math.rad(q[1] * k + (2 + 0.8 * j) * bat + (4 + 2 * j) * sursaut)
		local penche = math.rad(20 + 4 * bat - 8 * sursaut) -- couchées vers l'arrière
		local x = cote * Vector3.new(math.cos(a), -math.sin(a), 0)
		local y = Vector3.new(math.sin(a), math.cos(a), 0) * math.cos(penche) + Vector3.zAxis * math.sin(penche)
		o[i] = {
			cadre = CFrame.fromMatrix(DOS_AILES + Vector3.new(cote * q[2], q[3], 0.07 * j), x, y),
			taille = q[4] * (if cote > 0 then 1 else 0.92) * k,
			fin = q[5],
		}
	end
	return o
end

-- Place les lames ; celles de taille nulle ou entièrement sous le sol sont cachées. `sorte` : Plume ou Lame.
local function montrer(pieces: Kit.Pieces, sorte: string, centre: CFrame, lames: { Lame })
	local parNom: { [string]: Lame } = {}
	for i, l in lames do
		parNom[sorte .. i] = l
	end
	Kit.place(pieces, centre, function(nom)
		local l = parNom[nom]
		if l.taille <= 0.03 or math.max(l.cadre.Y, (l.cadre * Vector3.new(0, l.taille, 0)).Y) <= SOL then
			return nil, nil
		end
		return l.cadre, Vector3.new(l.taille * (l.fin or 1), l.taille, l.taille)
	end)
end

function EclipseAura.wear(worn: Kit.Worn): (now: number, dt: number) -> ()
	local plumes = Kit.read(worn.model)
	return function(now)
		local centre = worn.root.CFrame * CFrame.new(0, 3 - worn.humanoid.HipHeight - worn.root.Size.Y / 2, 0)
		montrer(plumes, "Plume", centre, deployer(now, 1))
	end
end

-- ------------------------------------------------------------------ l'emote
local LEVER = 0.15 -- le soleil se lève, les lames s'envolent
local PASSE = 1.35 -- la lune entre devant le soleil
local TOTALITE = 3.35 -- noir complet : case de manga
local CHUTE = 3.72 -- il s'abat
local COUP = 4.02 -- le poing touche le sol, les lames jaillissent
local RELEVE = 4.85 -- les lames s'arrachent du sol et rejoignent l'éclipse
local BOUCLE = 6.05 -- début du vol devant l'éclipse
local DEPART = 11.05 -- l'éclipse descend dans sa main
local RETOUR = 12.45 -- l'aura repousse
local CENTRE, RAYON = Vector3.new(0, 1, 0.95), 2.42 -- la couronne à la taille de l'aura
local HAUT, VOL = Vector3.new(0, 3.6, 0), Vector3.new(0, 2.6, 0) -- place de l'éclipse : pendant le passage, puis pendant le vol
local DERRIERE = Vector3.new(0, 0, 1.2) -- la couronne de lames, un peu derrière
local GRAND, LARGE = 1.5, 3.55 -- échelle et rayon de la grande couronne
local CERCLE, PIQUE = 3.3, 1.95 -- lames plantées : distance du joueur, échelle
local ENCRE, BLANC, ROUGE = Color3.fromHex("050103"), Color3.fromHex("fff6f2"), Color3.fromHex("ff2024")
local ASTRES = { Lune = true, Rayons = true, Diamant = true, Foudre = true, SolFendu = true } -- couches de l'aura cachées

local function longueur(i: number): number
	return if i % 2 == 1 then GRANDE else PETITE
end

type Couronne = {
	centre: Vector3,
	rayon: number, -- distance entre le centre et la base des lames
	angle: number, -- en degrés
	taille: number, -- échelle des lames
	plie: number, -- couchées le long de l'anneau (radians) ; 0 : dressées vers l'extérieur
	souffle: number, -- horloge de la respiration
}

local function couronne(r: Couronne): { Lame }
	local o: { Lame } = {}
	for i = 1, LAMES do
		local a = math.rad(360 / LAMES * (i - 1) + r.angle)
		local s = math.sin(2 * math.pi * (r.souffle / 4 - (i - 1) / 6))
		local dehors, cote = Vector3.new(math.sin(a), math.cos(a), 0), Vector3.new(math.cos(a), -math.sin(a), 0)
		local ouvre = math.rad(14 + 5 * s) -- la couronne s'ouvre vers l'arrière et respire
		local y = dehors * math.cos(ouvre) + Vector3.zAxis * math.sin(ouvre)
		local base = r.centre + dehors * (r.rayon + 0.09 * s * r.taille)
		o[i] = {
			cadre = CFrame.fromMatrix(base, cote, y) * CFrame.Angles(0, 0, -r.plie),
			taille = longueur(i) * (0.76 + 0.24 * math.cos(a)) * r.taille,
		}
	end
	return o
end

-- Lame plantée : elles forment un cercle autour de lui, penchées vers l'extérieur. `sort` : 0 sous terre, 1 dressée.
local function plantee(i: number, sort: number): Lame
	local a = 2 * math.pi * (i - 0.5) / LAMES
	local dehors, taille = Vector3.new(math.sin(a), 0, math.cos(a)), longueur(i) * PIQUE
	local y = (Vector3.yAxis + dehors * 0.62).Unit
	local base = dehors * CERCLE + Vector3.new(0, SOL, 0) - y * (0.3 + (taille + 0.2) * (1 - sort))
	return { cadre = CFrame.fromMatrix(base, Vector3.new(0, 1, 0):Cross(dehors), y), taille = taille }
end

local function ronde(e: number, horloge: number, ciel: Vector3): { Lame }
	-- la grande couronne : elle s'envole en se refermant, s'ouvre avec la lune, claque à la totalité
	local u = smooth((e - LEVER) / 1.2)
	local fin = smooth((e - DEPART - 0.15) / 0.68)
	local plie = 1.3 * smooth((e - 0.5) / 0.8)
		- 0.5 * smooth((e - PASSE) / (TOTALITE - PASSE))
		- 0.8 * spring((e - TOTALITE) / 0.16)
	local o = couronne({
		centre = CENTRE:Lerp(ciel + DERRIERE * (1 - fin), u),
		rayon = mix(RAYON, LARGE, u) * (1 - fin),
		angle = 9 * horloge + 150 * u + 10 * math.max(0, e - LEVER) + 260 * fin * fin,
		taille = mix(1, GRAND, u) * (1 - fin),
		plie = plie + 1.1 * fin,
		souffle = horloge,
	})
	if e < CHUTE - 0.1 or e > RELEVE + 1.3 then
		return o
	end
	for i, l in o do
		local rang = (i * 5) % LAMES -- elles ne partent pas toutes en même temps
		if e < COUP then
			-- elles se retournent et plongent dans le sol, la pointe la première
			local v = math.clamp((e - (CHUTE - 0.1) - 0.008 * rang) / 0.3, 0, 1)
			local p = plantee(i, 1)
			local bas = CFrame.fromMatrix(
				Vector3.new(p.cadre.X, SOL + 0.2 - 3.4 * smooth((v - 0.6) / 0.4), p.cadre.Z),
				p.cadre.RightVector,
				-Vector3.yAxis
			)
			local tourne = l.cadre.Rotation:Lerp(bas.Rotation, smooth(v * 1.8))
			o[i] = {
				cadre = CFrame.new(l.cadre.Position:Lerp(bas.Position, v * v)) * tourne,
				taille = if v >= 1 then 0 else l.taille,
			}
		else
			local p = plantee(i, spring((e - COUP - 0.012 * rang) / 0.17))
			local v = smooth((e - RELEVE - 0.03 * rang) / 0.85)
			if v > 0 then -- elles s'arrachent, montent et reprennent leur place dans la couronne
				local arc = Vector3.new(0, 1.4 * math.sin(math.pi * v), 0)
				o[i] = {
					cadre = CFrame.new(p.cadre.Position:Lerp(l.cadre.Position, v) + arc)
						* p.cadre.Rotation:Lerp(l.cadre.Rotation, v),
					taille = mix(p.taille, l.taille, v),
				}
			else
				o[i] = p
			end
		end
	end
	return o
end

function EclipseAura.emote(stage: Kit.Stage, worns: { [Model]: Kit.Worn }): ((e: number) -> (), () -> ())
	local supports = stage.folder :: any
	local plumesModele, lamesModele = Kit.copy("EclipseAura", "Plume"), Instance.new("Model")
	for i = 1, LAMES do -- une seule lame dans le fichier
		local lame = supports.Lame:Clone()
		lame.Name = "Lame" .. i
		lame.Parent = lamesModele
	end
	supports.Lame:Destroy()
	plumesModele.Parent, lamesModele.Parent = stage.folder, stage.folder
	local plumes, lames = Kit.read(plumesModele), Kit.read(lamesModele)
	local main = stage.character:FindFirstChild("RightHand") :: BasePart?
	local torse = stage.character:FindFirstChild("UpperTorso") :: BasePart?
	local silhouette = Kit.silhouette(stage, lamesModele, ROUGE) -- la case de manga
	local astres = Kit.switch(function(nom)
		return ASTRES[nom] == true
	end, function(nom)
		return nom ~= "Diamant" and nom ~= "Foudre"
	end)
	local premiere = stage.root.CFrame * CFrame.new(0, stage.ground, 0)
	supports.Sol.CFrame = premiere * CFrame.new(0, SOL, 0)
	supports.Aura.CFrame = premiere * CFrame.new(0, 1.2, 0)
	return function(e)
		if not (main and torse) then
			return
		end
		local horloge = os.clock()
		local centre = stage.root.CFrame * CFrame.new(0, stage.ground, 0)
		local paume = centre:PointToObjectSpace(main.Position)
		-- le soleil monte de sous le sol ; pendant le vol l'éclipse descend derrière le joueur ; à la fin elle vient dans sa main
		local ciel = HAUT:Lerp(VOL, smooth((e - RELEVE) / (BOUCLE - RELEVE)))
			- Vector3.new(0, 9.5 * (1 - smooth((e - LEVER) / 1.35)), 0)
		ciel = ciel:Lerp(paume + Vector3.new(0, 0.55, -0.1), smooth((e - DEPART - 0.15) / 0.63))
		local reste = 1 - smooth((e - PASSE) / (TOTALITE - PASSE))
		supports.Ciel.CFrame = centre * CFrame.new(ciel)
		supports.Lune.CFrame = centre * CFrame.new(ciel + Vector3.new(7.6 * reste, 2.4 * reste * reste, 0))
		supports.Poing.CFrame = centre * CFrame.new(paume)
		supports.Corps.CFrame = centre * CFrame.new(centre:PointToObjectSpace(torse.Position))
		-- les ailes s'envolent et deviennent la couronne ; à la fin elles rejaillissent
		local grandes, ailes =
			ronde(e, horloge, ciel), deployer(horloge, if e < RETOUR then 1 else spring((e - RETOUR) / 0.6))
		local v = if e < RETOUR then smooth((e - LEVER) / 0.55) else 0
		for i, l in ailes do
			l.cadre = l.cadre:Lerp(grandes[i].cadre, v)
			l.taille *= 1 - v
			grandes[i].taille *= v
		end
		montrer(lames, "Lame", centre, grandes)
		montrer(plumes, "Plume", centre, ailes)
		-- images d'impact : lui en blanc, puis en noir, toujours détouré de rouge
		if (e >= TOTALITE and e < TOTALITE + 0.1) or (e >= COUP and e < COUP + 0.08) then
			silhouette(BLANC)
		else
			silhouette(if e >= TOTALITE and e < TOTALITE + 0.32 then ENCRE else nil)
		end
		local worn = worns[stage.character]
		if worn then
			worn.hidden = true
		end
		astres(worn, e < LEVER or e >= RETOUR + 0.15) -- la petite lune de l'aura laisse la place à la grande
	end, function()
		silhouette(nil)
		local worn = worns[stage.character]
		astres(worn, true)
		if worn then
			worn.hidden = false
		end
	end
end

return EclipseAura
