--!strict
-- Unbreakable (légendaire, cadeau de BBCypher, #201). Sur le joueur : un gardien en 24 pièces flotte derrière lui, roue de coups
-- le vide, puis ses plaques éclatent et se ressoudent.
-- Emote : le gardien surgit, géant, et frappe l'air jusqu'à le briser ; le poing se ferme, les morceaux se ressoudent en une épée
-- colossale, plantée au sol ; bras croisés, il attend ; puis ils tranchent l'air et la lame se brise.
-- Formules de BBCypher (anim_gardien.luau, anim_emote_gardien.luau). Mêmes temps que l'animation (art/auras/emotes.py) et que les
-- effets du modèle (attribut Quand).

local Kit = require(script.Parent.Kit)

local Unbreakable = {}

local smooth, spring, mix = Kit.smooth, Kit.spring, Kit.mix
local sin, cos, angles = math.sin, math.cos, CFrame.Angles

-- ------------------------------------------------------------------ le gardien
local BASE = Vector3.new(0, 3.42, 0.95) -- le milieu de ses épaules
local ROSACE, PANS = Vector3.new(0, 1.12, 0.54), 10 -- milieu de la rosace, depuis BASE
local CYCLE, CASSE = 7, 2.2 -- la rafale ouvre le cycle ; les plaques éclatent à CASSE puis se ressoudent
local OS = 0.86 -- longueur du bras et de l'avant-bras

-- Les pièces du modèle, dans l'ordre (Eclat1, Eclat2…), et leur milieu ; les suivantes sont les pans de la rosace.
local CORPS: { { any } } = {
	{ "Torse", Vector3.new(-0.0006, -0.1993, -0.0226) },
	{ "Tete", Vector3.new(-0.0006, 1.1165, 0.102) },
	{ "PecD", Vector3.new(0.2124, -0.001, -0.483) },
	{ "PecG", Vector3.new(-0.2124, -0.001, -0.483) },
	{ "DosD", Vector3.new(0.395, -0.0778, 0.3897) },
	{ "DosG", Vector3.new(-0.395, -0.0778, 0.3897) },
	{ "EpauleD", Vector3.new(1.2171, 0.1838, 0.0174) },
	{ "EpauleG", Vector3.new(-1.2171, 0.1838, 0.0174) },
	{ "BrasD", Vector3.new(0.0252, 0.3442, -0.0038) },
	{ "AvantD", Vector3.new(0.0236, 0.4047, -0.0001) },
	{ "PoingD", Vector3.new(0.0029, 0.1993, 0.0292) },
	{ "BrasG", Vector3.new(-0.0252, 0.3442, -0.0038) },
	{ "AvantG", Vector3.new(-0.0236, 0.4047, -0.0001) },
	{ "PoingG", Vector3.new(-0.0029, 0.1993, 0.0292) },
}
local PAN = Vector3.new(0.0001, 1.1252, 0)

-- Un geste. Les poings sont vus du torse, à l'échelle 1.
type Geste = {
	corps: CFrame,
	echelle: number,
	droit: Vector3,
	gauche: Vector3,
	casse: number?, -- 0 entier, 1 plaques écartées ; nil : les brisures régulières de l'aura
	loin: number, -- écartement des pans de la rosace
	vitrail: number, -- leur échelle
}

-- 0 : pièce en place, 1 : écartée. Tout éclate d'un coup, puis les pièces reviennent l'une après l'autre.
local function brise(t: number, i: number): number
	local e = (t - CASSE) % CYCLE
	return smooth(e / 0.12) * (1 - smooth((e - 0.9 - 0.07 * (i % 10)) / 0.5))
end

-- Garde ouverte, ou rafale. s : 1 côté droit, -1 côté gauche.
local function poing(t: number, s: number): Vector3
	local e, f = t % CYCLE, 2 * math.pi * t
	local garde = Vector3.new(s * 1.86, -0.98 + 0.06 * sin(f / 3.3 + s), -0.42 + 0.05 * sin(f / 4.7 - s))
	local x = (e * 3 + (if s < 0 then 0.5 else 0)) % 1
	local k = if x < 0.3 then smooth(x / 0.3) else 1 - smooth((x - 0.3) / 0.7)
	local coup = Vector3.new(s * 1.45, -0.1, 0.1):Lerp(Vector3.new(s * 0.55, 0.12, -1.52), k)
	return garde:Lerp(coup, smooth(e / 0.2) * (1 - smooth((e - 1.7) / 0.4)))
end

local function gesteAura(t: number): Geste
	local f = 2 * math.pi * t
	return {
		corps = CFrame.new(BASE + Vector3.new(0, 0.08 * sin(f / 4.3), 0))
			* angles(0, 0.08 * sin(f / 6.3), 0)
			* angles(-0.16 + 0.03 * sin(f / 4.9), 0, 0),
		echelle = 1,
		droit = poing(t, 1),
		gauche = poing(t, -1),
		loin = 0,
		vitrail = 1,
	}
end

-- Cadre d'un os : y de a vers b, x vers l'extérieur du corps. `normale` : celle du plan du bras, pour que l'os ne se retourne
-- jamais d'un coup pendant une frappe.
local function segment(a: Vector3, b: Vector3, normale: Vector3, s: number): CFrame
	local y = (b - a).Unit
	return CFrame.fromMatrix(a, s * normale:Cross(y), y)
end

-- Pose le gardien ; rend la place de ses poings et de sa rosace.
local function poser(pieces: Kit.Pieces, centre: CFrame, t: number, g: Geste): { [string]: Vector3 }
	local corps, taille = g.corps, g.echelle
	local membres: { [string]: CFrame } = {}
	for _, s in { 1, -1 } do
		local l = if s > 0 then "D" else "G"
		local cible = if s > 0 then g.droit else g.gauche
		local epaule, dehors = Vector3.new(s, 0.16, 0), Vector3.new(s, 0.15, 0.7)
		local n = (cible - epaule).Unit
		local d = math.min((cible - epaule).Magnitude, 2 * OS - 0.02)
		local coude = epaule + n * d / 2 + (dehors - n * dehors:Dot(n)).Unit * math.sqrt(OS ^ 2 - d * d / 4)
		local main = epaule + n * d
		local normale = n:Cross(dehors).Unit
		local avant = segment(coude, main, normale, s)
		membres["Bras" .. l] = segment(epaule, coude, normale, s)
		membres["Avant" .. l], membres["Poing" .. l] = avant, avant.Rotation + main
	end
	local cadres: { [string]: CFrame }, suivis: { [string]: Vector3 } = {}, {}
	for n = 1, #CORPS + PANS do
		local i, piece = n - 1, CORPS[n]
		local cadre: CFrame
		if not piece then
			local j = n - #CORPS - 1
			local loin = 0.04 + 0.04 * sin(2 * math.pi * t / 3.7 + 2.4 * j) + 0.4 * (g.casse or brise(t, j)) + g.loin
			cadre = CFrame.new(ROSACE)
				* angles(0, 0, 2 * math.pi * (j / PANS + t / 60))
				* CFrame.new(PAN * g.vitrail + Vector3.new(0, loin, 0))
		elseif membres[piece[1]] then
			cadre = membres[piece[1]] * CFrame.new(piece[2])
		else
			local c: Vector3 = piece[2]
			local k = if n > 2 then g.casse or brise(t, i) else 0 -- le torse et la tête ne se brisent pas
			cadre = CFrame.new(c + c.Unit * 0.34 * k)
				* angles(0.5 * k * sin(2.1 * i), 0, 0)
				* angles(0, 0, 0.4 * k * cos(1.3 * i))
		end
		cadre = corps * (cadre.Rotation + cadre.Position * taille)
		cadres["Eclat" .. n] = cadre
		if piece then
			suivis[piece[1]] = cadre.Position
		end
	end
	suivis.Rosace = corps * (ROSACE * taille)
	Kit.place(pieces, centre, function(nom)
		local pan = (tonumber(string.sub(nom, 6)) or 0) > #CORPS
		return cadres[nom], Vector3.one * (if pan then taille * g.vitrail else taille)
	end)
	return suivis
end

-- Les cadres de ce module partent du milieu des pièces. Rend aussi ces milieux (l'épée).
local function lire(model: Instance): (Kit.Pieces, { [string]: Vector3 })
	local pieces, milieux = Kit.read(model), {}
	for nom, piece in pieces do
		milieux[nom], piece.center = piece.center, Vector3.zero
	end
	return pieces, milieux
end

function Unbreakable.wear(worn: Kit.Worn): (now: number, dt: number) -> ()
	local gardien = lire(worn.model)
	return function(now)
		local centre = worn.root.CFrame * CFrame.new(0, 3 - worn.humanoid.HipHeight - worn.root.Size.Y / 2, 0)
		Kit.carry(worn.points, centre, poser(gardien, centre, now, gesteAura(now)))
	end
end

-- ------------------------------------------------------------------ l'emote
local CERCLE = 0.5 -- le cercle de l'aura laisse la place à la grande rosace du sol
local SURGIT = 0.85 -- il se redresse d'un coup, le gardien surgit
local RAFALE = 1.7 -- le géant frappe le vide
local BRISE = 3.45 -- dernier coup : l'air vole en éclats
local POING = 4.95 -- il ferme le poing, l'épée se ressoude
local PLANTE = 6.25 -- le géant la plante dans le sol
local DEPART = 12 -- il décroise les bras
local TRANCHE = 13 -- d'un geste, ils tranchent l'air
local RETOUR = 13.5 -- il reprend sa place dans l'aura
local SOL = -3
local GRAND = 2 -- échelle du géant
local EPAISSE = Vector3.new(1.35, 1, 1.35) -- l'épée, plus large que son modèle
local EPEE = { "EpeeGarde", "EpeeLame1", "EpeeLame2", "EpeeLame3", "EpeeLame4", "EpeeLame5" }
local DEBOUT = CFrame.new(0, 5, 2.5)
local VITRE = Vector3.new(0, 4.1, -2.2) -- là où l'air se fêle
local PLANTEE = CFrame.new(3.6, 4.75, 0.9) * angles(0, 0.25, 0.05)
local BLANC, NOIR, ROSE = Color3.fromHex("fff4fa"), Color3.fromHex("0a0620"), Color3.fromHex("ff3a96")

local function sec(x: number): number -- part vite, se pose doucement
	return 1 - (1 - math.clamp(x, 0, 1)) ^ 3
end
local function vite(x: number): number -- part doucement, frappe
	return math.clamp(x, 0, 1) ^ 3
end

local function geste(
	corps: CFrame,
	droit: Vector3,
	gauche: Vector3,
	casse: number,
	loin: number,
	vitrail: number
): Geste
	return {
		corps = corps,
		echelle = GRAND,
		droit = droit,
		gauche = gauche,
		casse = casse,
		loin = loin,
		vitrail = vitrail,
	}
end

local function entre(a: Geste, b: Geste, u: number): Geste
	if u <= 0 then
		return a
	elseif u == 1 then
		return b
	end
	return {
		corps = a.corps:Lerp(b.corps, u),
		echelle = mix(a.echelle, b.echelle, u),
		droit = a.droit:Lerp(b.droit, u),
		gauche = a.gauche:Lerp(b.gauche, u),
		casse = mix(a.casse or 0, b.casse or 0, u),
		loin = mix(a.loin, b.loin, u),
		vitrail = mix(a.vitrail, b.vitrail, u),
	}
end

-- Il surgit, penché sur lui, bras écartés : une menace.
local function surgit(t: number, e: number): Geste
	local tremble = 0.06 * math.exp(-(e - SURGIT) * 3)
	return geste(
		DEBOUT * CFrame.new(tremble * sin(67 * t), tremble * sin(53 * t), 0) * angles(-0.22, 0, 0),
		Vector3.new(2.15, -0.45, -0.35),
		Vector3.new(-2.15, -0.45, -0.35),
		0.35 * math.exp(-(e - SURGIT) * 4),
		0.06,
		1.1
	)
end

-- Rafale : dix coups par seconde sur la vitre invisible, jamais au même endroit.
local function rafale(t: number, e: number): Geste
	local function coup(s: number): Vector3
		local x = (e - RAFALE) * 5 + (if s < 0 then 0.5 else 0)
		local n = math.floor(x)
		x -= n
		local k = if x < 0.28 then vite(x / 0.28) else 1 - smooth((x - 0.28) / 0.72)
		local cible = Vector3.new(s * 0.38 + 0.42 * sin(12.9 * n + s), -0.05 + 0.42 * sin(7.7 * n + 2 * s), -1.62)
		return Vector3.new(s * 1.55, 0.05, 0.45):Lerp(cible, k)
	end
	return geste(
		CFrame.new(0.04 * sin(61 * t), 4.35, 1.5) * angles(-0.24, 0.24 * sin(2 * math.pi * (e - RAFALE) * 5), 0),
		coup(1),
		coup(-1),
		0,
		0.06,
		1.1
	)
end

-- Le dernier coup, bras armé loin derrière puis tendu, tout le corps derrière.
local ARME = geste(
	CFrame.new(0.3, 4.6, 2.3) * angles(0.05, -0.75, 0),
	Vector3.new(1.75, 0.35, 1.1),
	Vector3.new(-0.9, 0.1, -1.2),
	0,
	0,
	1
)
local function percute(t: number, e: number): Geste
	local u, tremble = sec((e - BRISE) / 0.35), 0.07 * math.exp(-(e - BRISE) * 5)
	return geste(
		CFrame.new(tremble * sin(71 * t), 4.35 + tremble * sin(59 * t), 1.2 - 0.02 * (e - BRISE))
			* angles(-0.26, 0.55, 0),
		Vector3.new(0.45, 0.1, -1.6),
		Vector3.new(-1.65, -0.45, 0.55),
		0.75 * u,
		1.3 * u + 0.04 * sin(2 * t),
		1.1
	)
end

-- Il tient l'épée ; `epee` : place de la poignée.
local function tient(t: number, epee: CFrame, leve: number): Geste
	local corps = DEBOUT
		* CFrame.new(0, 0.1 * sin(1.5 * t), -0.1)
		* angles(-0.14 + 0.02 * sin(1.9 * t) + 0.18 * leve, 0.1 * leve - 0.1, 0)
	return geste(
		corps,
		corps:PointToObjectSpace(epee.Position) / GRAND,
		Vector3.new(-2.05, -0.78 + 0.04 * sin(1.7 * t), -0.3),
		0,
		0.05 + 0.02 * sin(2 * t),
		1.1 + 0.5 * (1 - leve)
	)
end

-- Le grand coup d'épée, de gauche à droite, au-dessus du joueur. u : 0 armé, 1 fini. Rend aussi la place de l'épée.
local function tranche(u: number): (Geste, CFrame)
	local corps = CFrame.new(0, 4.9 - 0.3 * sin(math.pi * u), 2) * angles(-0.12, mix(0.95, -0.85, u), 0)
	local droit = Vector3.new(-0.25, -0.05, -0.9):Lerp(Vector3.new(2.25, -0.1, -0.75), u)
		+ Vector3.new(0, 0, -0.55 * sin(math.pi * u))
	local a = math.rad(mix(-140, 125, u))
	local rayon, travers = Vector3.new(sin(a), 0.06, -cos(a)).Unit, Vector3.new(cos(a), 0, sin(a))
	return geste(corps, droit, Vector3.new(-2, -0.35, 0.35), 0, 0.05, 1.6),
		CFrame.fromMatrix(corps * (droit * GRAND), travers, -rayon)
end

-- Épée levée vers le ciel, puis abattue : `x` fait tourner la lame vers l'avant.
local function brandie(x: number): CFrame
	return CFrame.new(3.1, 7.3, 1.7) * angles(x, 0, 0)
end
local function epeeA(e: number, t: number): CFrame
	local haut = brandie(math.pi - 0.12 + 0.02 * sin(3 * t))
	if e < PLANTE - 0.42 then
		return haut
	elseif e < PLANTE - 0.16 then
		return haut:Lerp(brandie(math.pi + 0.5), smooth((e - PLANTE + 0.42) / 0.26))
	elseif e < PLANTE then
		local u = vite((e - PLANTE + 0.16) / 0.16)
		return CFrame.new(brandie(0).Position:Lerp(PLANTEE.Position, u))
			* angles(mix(math.pi + 0.5, 0, u), 0.25 * u, 0.05 * u)
	end
	return PLANTEE * angles(0, 0, 0.07 * math.exp(-(e - PLANTE) * 7) * sin(60 * (e - PLANTE)))
end

-- Le geste du géant et la place de l'épée à la seconde e.
local function jouer(e: number, t: number): (Geste, CFrame)
	local aura = gesteAura(t)
	if e < SURGIT - 0.05 or e >= RETOUR + 0.95 then
		return aura, PLANTEE
	elseif e < RAFALE then
		local debout = entre(aura, surgit(t, e), spring((e - SURGIT + 0.05) / 0.35))
		return entre(debout, rafale(t, e), smooth((e - RAFALE + 0.25) / 0.25)), PLANTEE
	elseif e < BRISE - 0.42 then
		return rafale(t, e), PLANTEE
	elseif e < BRISE - 0.12 then
		return entre(rafale(t, BRISE - 0.42), ARME, sec((e - BRISE + 0.42) / 0.26)), PLANTEE
	elseif e < BRISE then
		return entre(ARME, percute(t, BRISE), vite((e - BRISE + 0.12) / 0.12)), PLANTEE
	elseif e < DEPART + 0.25 then
		local epee = epeeA(e, t)
		local leve = 1 - smooth((e - PLANTE + 0.16) / 0.3)
		return entre(percute(t, e), tient(t, epee, leve), smooth((e - POING + 0.45) / 0.4)), epee
	elseif e < TRANCHE - 0.1 then
		local u = smooth((e - DEPART - 0.25) / (TRANCHE - DEPART - 0.45))
		local g, epee = tranche(0)
		local ici = PLANTEE:Lerp(epee, u) + Vector3.new(0, 1.6 * sin(math.pi * u), 0)
		local pris = tient(t, ici, 0)
		pris.corps = pris.corps:Lerp(g.corps, u)
		pris.droit = pris.corps:PointToObjectSpace(ici.Position) / GRAND
		pris.gauche = pris.gauche:Lerp(g.gauche, u)
		return pris, ici
	end
	local g, epee = tranche(sec((e - TRANCHE + 0.1) / 0.3))
	return entre(g, aura, smooth((e - RETOUR) / 0.8)), epee
end

-- Un morceau de l'épée et son échelle : éparpillés autour de lui après le choc, happés un à un quand le poing se ferme, brisés
-- après le grand coup. `milieu` : celui de la pièce, vu de la poignée.
local function morceau(i: number, e: number, t: number, epee: CFrame, milieu: Vector3): (CFrame, number)
	local cote = i * 1.05 + 0.4
	local place = epee * CFrame.new(milieu * EPAISSE)
	if e < POING + 0.12 * i then
		local flotte = CFrame.new(
			4.4 * cos(cote) * (if i % 2 == 0 then 1 else 0.86),
			2.6 + 2.5 * sin(cote * 1.7) + 0.1 * sin(1.3 * t + i),
			-0.9 + 1.5 * sin(cote * 2.3)
		) * angles(1.3 * i + 0.25 * t, 0.8 * i, 0.9 * i + 0.18 * t)
		return CFrame.new(VITRE)
			:Lerp(flotte, sec((e - BRISE) / 0.5))
			:Lerp(place, vite((e - POING - 0.12 * i + 0.22) / 0.22)),
			1
	elseif e < TRANCHE + 0.22 then
		return place, 1
	end
	local u = e - TRANCHE - 0.22
	local vole = place.Rotation * Vector3.new(1.5 * sin(5 * i), -1.2, 2.2 * cos(3 * i))
	return place * angles(2.4 * u * sin(i), 3 * u, 0) + vole * (sec(u / 0.6) * 1.6) + Vector3.new(0, -2.5 * u * u, 0),
		1 - smooth((u - 0.25) / 0.45)
end

function Unbreakable.emote(stage: Kit.Stage, worns: { [Model]: Kit.Worn }): ((e: number) -> (), () -> ())
	local supports = stage.folder :: any
	local modele = Kit.copy("Unbreakable", "Gardien")
	modele.Parent = stage.folder
	local gardien = lire(modele)
	local lames, milieux = lire(supports.Epee)
	for _, lame in lames do -- avec le gardien : la silhouette les prend aussi
		lame.part.Parent = modele
	end
	local main = stage.character:FindFirstChild("RightHand") :: BasePart?
	local torse = stage.character:FindFirstChild("UpperTorso") :: BasePart?
	local silhouette = Kit.silhouette(stage, modele, ROSE)
	local function cercle(nom: string): boolean
		return string.sub(nom, 1, 6) == "Cercle"
	end
	local astres = Kit.switch(cercle, cercle)
	local premiere = stage.root.CFrame * CFrame.new(0, stage.ground, 0)
	supports.Sol.CFrame = premiere * CFrame.new(0, SOL, 0)
	supports.Vitre.CFrame = premiere * CFrame.new(VITRE)
	supports.Pointe.CFrame = premiere * CFrame.new(PLANTEE.X, SOL, PLANTEE.Z + 0.3)
	return function(e)
		if not (main and torse) then
			return
		end
		local horloge = os.clock()
		local centre = stage.root.CFrame * CFrame.new(0, stage.ground, 0)
		local g, epee = jouer(e, horloge)
		local suivis = poser(gardien, centre, horloge, g)
		suivis.MainD = centre:PointToObjectSpace(main.Position)
		suivis.Corps = centre:PointToObjectSpace(torse.Position)
		suivis.Lame, suivis.Garde = epee * Vector3.new(0, -4.2, 0), epee.Position
		for _, nom in { "MainD", "Corps", "PoingD", "PoingG", "Rosace", "Lame", "Garde" } do
			supports[nom].CFrame = centre * CFrame.new(suivis[nom])
		end
		Kit.place(lames, centre, function(nom)
			if e < BRISE or e >= TRANCHE + 0.9 then
				return nil, nil
			end
			local cadre, taille = morceau(table.find(EPEE, nom) or 1, e, horloge, epee, milieux[nom])
			return cadre, EPAISSE * math.max(taille, 0.02)
		end)
		-- images d'impact : en blanc, puis en noir, détourés de rose
		local choc = e - (if e >= TRANCHE then TRANCHE else BRISE)
		silhouette(if choc < 0 or choc >= 0.24 then nil elseif choc < 0.09 then BLANC else NOIR)
		local worn = worns[stage.character]
		if worn then
			worn.hidden = true
			Kit.carry(worn.points, centre, suivis)
		end
		astres(worn, e < CERCLE or e >= RETOUR + 0.7)
	end, function()
		silhouette(nil)
		local worn = worns[stage.character]
		astres(worn, true)
		if worn then
			worn.hidden = false
		end
	end
end

return Unbreakable
