--!strict
-- Puppeteer (légendaire). Sur le joueur : deux mains de porcelaine flottent derrière ses épaules, leurs doigts jouent, et huit
-- fils de lumière vont des ongles à son corps.
-- Emote : il s'éteint comme un pantin ; les deux mains le soulèvent, le font danser et saluer de force. Il relève la tête, coupe
-- tous ses fils d'un geste et retombe sur ses pieds. Alors ce sont ses mains à lui qui lancent des fils : les géantes tombent au
-- sol et s'inclinent, il les fait jouer, puis ferme le poing et elles se ferment avec lui.
-- Mêmes temps que l'animation (art/auras/emotes.py) et que les effets du modèle (attribut Quand).
-- s : 1 côté droit du joueur, -1 côté gauche.

local Kit = require(script.Parent.Kit)

local Puppeteer = {}

local smooth, spring, mix = Kit.smooth, Kit.spring, Kit.mix
local sin, angles = math.sin, CFrame.Angles

-- ------------------------------------------------------------------ les mains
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
-- fils de l'aura : doigt, point du corps (x côté main, y, z), mou
local FILS = {
	{ 5, 0.42, 2.06, 0.30, 0.10 },
	{ 1, 1.12, 1.02, 0.50, 0.16 },
	{ 2, 1.66, -0.96, 0.48, 0.30 },
	{ 3, 2.04, 0.10, 0.40, 0.22 },
}

type Main = { [string]: { cadre: CFrame, echelle: number } }
-- Un geste de la main : cadre du poignet, pli des trois phalanges de chaque doigt (radians), écartement des doigts, échelle.
type Geste = { poignet: CFrame, plis: { { number } }, ecart: number, echelle: number }
-- `ventre` : de combien le milieu du fil s'écarte de la ligne droite ; `force` : 0 au repos, 1 fil qui flambe.
type Fil = { depart: Vector3, arrivee: Vector3, ventre: Vector3, force: number, largeur: number }

local function plis(f: (number) -> (number, number, number)): { { number } }
	local o = {}
	for j = 1, 5 do
		o[j] = { f(j) }
	end
	return o
end

-- Coup de fil : la main tire d'un coup sec, puis redescend.
local function coup(t: number, s: number): number
	local e = (t + (if s < 0 then COUP / 2 else 0)) % COUP
	return smooth(e / 0.14) * (1 - smooth((e - 0.30) / 1.5))
end

-- Geste de l'aura : la main flotte derrière l'épaule, les doigts jouent l'un après l'autre.
local function flotter(t: number, s: number): Geste
	local k, f = coup(t, s), 2 * math.pi * t
	local poignet = CFrame.new(
		s * (2.16 + 0.05 * sin(f / 5.3 + s)),
		3.98 + 0.10 * sin(f / 4.1 + 1.3 * s) + 0.42 * k,
		0.95 + 0.06 * sin(f / 6.1 - s)
	) * angles(0, s * (0.34 + 0.05 * sin(f / 6.7)), 0) * angles(0, 0, -s * (0.27 + 0.04 * sin(f / 4.7 + s) - 0.10 * k)) * angles(
		-0.24 - 0.16 * k + 0.05 * sin(f / 3.9 + 2 * s),
		0,
		0
	) * angles(0, 0, math.pi)
	local tire = 1 - 0.55 * k
	return {
		poignet = poignet,
		plis = plis(function(j)
			local jeu = 0.5 + 0.5 * sin(f / 3.4 - 0.85 * (j - 1) + (if s > 0 then 0 else 2.1))
			if j == 5 then
				return (0.10 + 0.16 * jeu) * tire, (0.22 + 0.16 * jeu) * tire, 0.20 * tire
			end
			return (0.16 + 0.30 * jeu + 0.04 * (j - 1)) * tire, (0.26 + 0.42 * jeu) * tire, (0.16 + 0.22 * jeu) * tire
		end),
		ecart = 1,
		echelle = 1,
	}
end

-- Ajoute à `o` le cadre du poignet et des quinze phalanges d'une main qui fait ce geste.
local function plier(g: Geste, s: number, o: Main)
	local lettre, k = if s > 0 then "D" else "G", E * g.echelle
	o["Paume" .. lettre] = { cadre = g.poignet, echelle = k }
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
end

-- Bout de l'ongle du doigt j (1 : index, 5 : pouce).
local function ongle(pieces: Main, s: number, j: number): Vector3
	local p = pieces[`Doigt{if s > 0 then "D" else "G"}{j}3`]
	return p.cadre * (BOUT * p.echelle)
end

-- Toutes les pièces, plus les points suivis par des particules : bras brisés et creux des mains.
local function deux(droite: Geste, gauche: Geste): (Main, { [string]: Vector3 })
	local o: Main, suivis: { [string]: Vector3 } = {}, {}
	plier(droite, 1, o)
	plier(gauche, -1, o)
	for _, l in { "D", "G" } do
		local p = o["Paume" .. l]
		suivis["Bras" .. l] = p.cadre * Vector3.new(0, -0.86 * p.echelle, 0)
		suivis["Main" .. l] = p.cadre * Vector3.new(0, 0.6 * p.echelle, 0)
	end
	return o, suivis
end

local function axe(p: Vector3, x: Vector3): CFrame
	local y = if math.abs(x.Z) < 0.9 then x:Cross(Vector3.zAxis).Unit else x:Cross(Vector3.yAxis).Unit
	return CFrame.fromMatrix(p, x, y)
end

-- Met les 32 pièces et les fils en place autour du centre du corps.
local function montrer(pieces: Kit.Pieces, support: BasePart, centre: CFrame, mains: Main, fils: { Fil })
	Kit.place(pieces, centre, function(nom)
		local q = mains[nom]
		return q.cadre, Vector3.one * q.echelle
	end)
	support.CFrame = centre
	for i, f in fils do
		local fil = support:FindFirstChild("Fil" .. i) :: Beam
		-- Largeur nulle plutôt que Enabled : Controllers/Mogged éteint lui-même les rubans pendant sa scène.
		if f.largeur <= 0.02 then
			fil.Width0, fil.Width1 = 0, 0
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

function Puppeteer.wear(worn: Kit.Worn): (now: number, dt: number) -> ()
	local pieces, support = Kit.read(worn.model), worn.model:FindFirstChild("Fils") :: BasePart
	return function(now)
		local centre = worn.root.CFrame * CFrame.new(0, 3 - worn.humanoid.HipHeight - worn.root.Size.Y / 2, 0)
		local mains, suivis = deux(flotter(now, 1), flotter(now, -1))
		local fils: { Fil } = {}
		for _, s in { 1, -1 } do
			local k = coup(now, s)
			for _, q in FILS do
				table.insert(fils, {
					depart = ongle(mains, s, q[1]),
					arrivee = Vector3.new(s * q[2], q[3], q[4]),
					ventre = Vector3.new(0, -q[5] * (1 - 0.9 * k), 0),
					force = k,
					largeur = 1,
				})
			end
		end
		montrer(pieces, support, centre, mains, fils)
		Kit.carry(worn.points, centre, suivis)
	end
end

-- ------------------------------------------------------------------ l'emote
local LEVER = 0.10 -- il s'éteint, les mains montent et grandissent
local SOULEVE = 0.95 -- les fils tirent, il décolle
local DANSE = 1.65 -- quatre figures, une toutes les 0,38 s
local SALUE = 3.17 -- salut forcé
local TENSION = 3.75 -- écartelé, il relève la tête
local COUPE = 5.0 -- il coupe tous ses fils
local PREND = 6.25 -- ses mains lancent des fils
local PLANTE = 7.0 -- les géantes frappent le sol
local SALUT = 7.5 -- elles s'inclinent
local BOUCLE = 8.0 -- il les fait jouer
local DEPART = 13.0 -- il lève la main ouverte
local FERME = 13.75 -- il ferme le poing, elles aussi
local RETOUR = 14.15 -- elles reprennent leur place dans l'aura
local BATTEMENTS = { SOULEVE, DANSE, DANSE + 0.38, DANSE + 0.76, DANSE + 1.14, SALUE, TENSION }
local SOL = -3
local GRAND = 1.55 -- échelle des mains pendant l'emote (1 : celles de l'aura)
local PLUS_GRAND = 1.85 -- une fois au sol : plus hautes que lui quand elles se dressent
local HAUTEUR = 0.92 -- du sol au poignet d'une géante plantée, à l'échelle 1
local BASSE, HAUTE = 0.68, 2.2 -- hauteur de la main du joueur, bras bas et bras haut, quand il les fait jouer
local BLANC, NOIR, ROSE = Color3.fromHex("fff4fa"), Color3.fromHex("08030a"), Color3.fromHex("ff3a96")
-- Où les fils sont cousus, par doigt (index, majeur, annulaire, auriculaire, pouce) : partie du corps, point vu de cette partie
-- (x côté main, y, z), mou. Personnage debout, ce sont les mêmes points que FILS.
local ATTACHES: { { any } } = {
	{ "UpperArm", -0.353, 0.402, 0.50, 0.16 },
	{ "Hand", 0.187, -0.284, 0.48, 0.30 },
	{ "LowerArm", 0.567, 0.112, 0.40, 0.22 },
	{ "LowerLeg", 0.12, 0.723, -0.50, 0.10 },
	{ "Head", 0.42, 0.196, 0.30, 0.10 },
}
local CUISSE = 4 -- ce fil n'existe que pendant l'emote

local function sec(x: number): number -- part vite, se pose doucement
	return 1 - (1 - math.clamp(x, 0, 1)) ^ 3
end

local function vite(x: number): number -- part doucement, frappe
	return math.clamp(x, 0, 1) ^ 2
end

-- Ce que fait le corps à cet instant : c'est lui qui commande la place des mains, donc rien ne se décale.
type Corps = { main: Vector3, genou: Vector3 }

-- Au-dessus de lui, doigts pendants : elles montent quand le poignet monte, et le doigt qui tire se replie.
local function maitre(s: number, t: number, c: Corps): Geste
	local monte = math.clamp((c.main.Y - 2.6) * 0.42, -1.5, 0.9)
	local haut = {
		0.35,
		math.clamp((c.main.Y - 0.5) / 4, 0, 1),
		math.clamp((c.main.Y - 0.5) / 5, 0, 1),
		math.clamp((c.genou.Y + 1.6) / 2.6, 0, 1),
		0.3,
	}
	return {
		poignet = CFrame.new(
			s * 2.10 + 0.38 * (c.main.X - s * 1.6) + 0.10 * sin(1.9 * t + s),
			8.35 + monte + 0.08 * sin(2.3 * t + 2 * s),
			0.15 + 0.3 * (c.main.Z - 0.2)
		)
			* angles(0, s * 0.42, 0)
			* angles(0, 0, -s * (0.16 + 0.10 * monte))
			* angles(-0.30 - 0.10 * monte, 0, 0)
			* angles(0, 0, math.pi),
		plis = plis(function(j)
			local q = haut[j]
			if j == 5 then
				return 0.10 + 0.2 * q, 0.25 + 0.3 * q, 0.2
			end
			return 0.10 + 0.62 * q, 0.22 + 0.80 * q, 0.15 + 0.35 * q
		end),
		ecart = 0.95,
		echelle = GRAND,
	}
end

-- Elles l'écartèlent, crispées ; ça tremble de plus en plus.
local function tire(s: number, e: number, t: number, c: Corps): Geste
	local g = maitre(s, t, c)
	local k = 0.02 + 0.05 * smooth((e - TENSION) / (COUPE - TENSION))
	g.poignet = CFrame.new(s * (0.75 + k * sin(61 * t)), 0.45 + k * sin(53 * t + s), 0) * g.poignet
	g.plis = plis(function(j)
		return if j == 5 then 0.35 else 0.62 + 0.05 * j, 0.95, 0.55
	end)
	return g
end

-- Les fils cassent : elles reculent, doigts écartés, et tremblent.
local function surprise(s: number, e: number, t: number): Geste
	local k = 0.05 * (1 - smooth((e - COUPE - 0.5) / 0.8))
	return {
		poignet = CFrame.new(s * (3.1 + k * sin(47 * t)), 8.7 + 0.12 * sin(3 * t + s) + k * sin(39 * t + s), 1.0)
			* angles(0, s * 0.5, 0)
			* angles(0, 0, -s * 0.05)
			* angles(0.25, 0, 0)
			* angles(0, 0, math.pi),
		plis = plis(function(j)
			local w = 0.05 * sin(23 * t + 1.7 * j)
			return -0.20 + w, 0.10 + w, 0.12
		end),
		ecart = 1.55,
		echelle = GRAND,
	}
end

-- Ses fils à lui les attrapent : un à-coup vers le bas, doigts crochus.
local function saisie(s: number): Geste
	return {
		poignet = CFrame.new(s * 3.2, 7.7, 0.5)
			* angles(0, s * 0.5, 0)
			* angles(0, 0, -s * 0.22)
			* angles(-0.15, 0, 0)
			* angles(0, 0, math.pi),
		plis = plis(function(j)
			return if j == 5 then 0.3 else 0.75, 0.95, 0.6
		end),
		ecart = 1.3,
		echelle = GRAND,
	}
end

-- Entre ciel et sol, elles basculent toujours par l'extérieur : jamais à travers lui.
local function bascule(s: number, x: number, y: number, echelle: number): Geste
	return {
		poignet = CFrame.new(s * x, y, 0.4) * angles(0, s * 0.7, 0) * angles(0, 0, -s * math.pi / 2),
		plis = plis(function(j)
			return if j == 5 then 0.2 else 0.35, 0.5, 0.3
		end),
		ecart = 1.5,
		echelle = echelle,
	}
end

-- Plantée au sol comme un sujet à genoux, la paume vers lui. b : 0 dressée, 1 inclinée ; ouvre : doigts écartés.
local function plantee(s: number, t: number, b: number, ouvre: number): Geste
	local vie = 1 - 0.8 * b
	return {
		poignet = CFrame.new(s * 4.0, SOL, -0.45)
			* angles(0, s * 0.85, 0)
			* angles(-0.36 * b + 0.05 * sin(1.7 * t + s) * vie, 0, s * (0.05 * sin(2.2 * t) * vie - 0.05))
			* CFrame.new(0, HAUTEUR * PLUS_GRAND, 0),
		-- un vrai salut : les doigts serrés et presque droits se couchent d'un bloc, comme un buste
		plis = plis(function(j)
			local w = 0.13 * vie * sin(3.4 * t - 0.8 * j + s) * (1 - ouvre)
			if j == 5 then
				return 0.12 + 0.30 * b + w, 0.18 + 0.25 * b, 0.15 + 0.1 * b
			end
			return 0.08 + 0.98 * b + 0.04 * j * b + w, 0.14 + 0.22 * b + w, 0.08 + 0.14 * b
		end),
		ecart = 1.2 - 0.85 * b + 0.15 * ouvre,
		echelle = PLUS_GRAND,
	}
end

local function poing(s: number, t: number, e: number): Geste
	local k = 0.045 * (1 - smooth((e - FERME) / 0.4))
	local g = plantee(s, t, 0, 0)
	g.poignet = CFrame.new(k * sin(57 * t), 0.15, k * sin(49 * t)) * g.poignet
	g.plis = plis(function(j)
		if j == 5 then
			return 0.55, 0.85, 0.75
		end
		return 1.45, 1.70, 1.05
	end)
	g.ecart, g.echelle = 0.35, PLUS_GRAND * 0.94
	return g
end

local function entre(a: Geste, b: Geste, u: number): Geste
	if u <= 0 then
		return a
	elseif u >= 1 then
		return b
	end
	return {
		poignet = a.poignet:Lerp(b.poignet, u),
		plis = plis(function(j)
			local p, q = a.plis[j], b.plis[j]
			return mix(p[1], q[1], u), mix(p[2], q[2], u), mix(p[3], q[3], u)
		end),
		ecart = mix(a.ecart, b.ecart, u),
		echelle = mix(a.echelle, b.echelle, u),
	}
end

-- De 0 (dressée) à 1 (inclinée) : quand il les fait jouer, c'est la hauteur de sa main qui commande.
local function salut(e: number, c: Corps): number
	if e < BOUCLE then
		return 0.45 * (1 - smooth((e - PLANTE - 0.10) / 0.30)) + smooth((e - SALUT) / 0.24)
	end
	local b = 1 - math.clamp((c.main.Y - BASSE) / (HAUTE - BASSE), 0, 1)
	return b * (1 - smooth((e - DEPART - 0.05) / 0.45))
end

local function geste(s: number, e: number, t: number, c: Corps): Geste
	local aura = flotter(t, s)
	if e < LEVER or e >= RETOUR + 0.8 then
		return aura
	elseif e < TENSION then
		return entre(aura, maitre(s, t, c), smooth((e - LEVER) / (SOULEVE - LEVER - 0.08)))
	elseif e < COUPE then
		return entre(maitre(s, t, c), tire(s, e, t, c), sec((e - TENSION) / 0.22))
	elseif e < PREND + 0.12 then
		return entre(tire(s, COUPE, t, c), surprise(s, e, t), sec((e - COUPE) / 0.30))
	elseif e < PREND + 0.26 then
		return entre(surprise(s, e, t), saisie(s), sec((e - PREND - 0.12) / 0.14))
	elseif e < PLANTE - 0.24 then
		return entre(saisie(s), bascule(s, 4.0, 3.8, GRAND), vite((e - PREND - 0.26) / (PLANTE - PREND - 0.50)))
	elseif e < PLANTE then
		return entre(bascule(s, 4.0, 3.8, GRAND), plantee(s, t, 0.45, 0.5), (e - PLANTE + 0.24) / 0.24)
	elseif e < FERME then
		local ouvre = 0.5 * (1 - smooth((e - PLANTE) / 0.4)) + smooth((e - DEPART - 0.1) / 0.45)
		return plantee(s, t, salut(e, c), ouvre)
	elseif e < RETOUR then
		return entre(plantee(s, t, 0, 1), poing(s, t, e), spring((e - FERME) / 0.13))
	end
	local loin = bascule(s, 3.0, 2.3, 1.15)
	return entre(entre(poing(s, t, e), loin, vite((e - RETOUR) / 0.38)), aura, smooth((e - RETOUR - 0.22) / 0.58))
end

local function battement(e: number): number
	local k = 0
	for _, b in BATTEMENTS do
		if e >= b then
			k = math.max(k, math.exp(-(e - b) * 5))
		end
	end
	return k
end

-- Un fil, du doigt `j` de la géante du côté `s` jusqu'au point `cousu`. `b` : de combien elle s'incline ; `coupe` : ce fil au
-- moment où il casse, depuis son ongle.
local function filer(
	s: number,
	j: number,
	e: number,
	t: number,
	bout: Vector3,
	cousu: Vector3,
	b: number,
	coupe: Vector3?
): Fil
	local bas = Vector3.new(0, -1, 0)
	if e < COUPE or e >= RETOUR + 0.7 then -- cousu au joueur
		local pousse = if e >= COUPE
			then (if j == CUISSE then 0 else smooth((e - RETOUR - 0.7 - 0.05 * j) / 0.35))
			elseif j == CUISSE then smooth((e - LEVER - 0.15) / 0.35)
			else 1
		local calme = e < LEVER or e > RETOUR
		local tendu = if calme then coup(t, s) else smooth((e - LEVER - 0.3) / 0.55)
		local tension = if e > TENSION and e < COUPE then 0.35 + 0.65 * smooth((e - TENSION) / 1.2) else 0
		local vibre = if tension > 0 then 0.05 * tension * sin(70 * t + 2 * j) else 0
		return {
			depart = bout,
			arrivee = bout:Lerp(cousu, pousse),
			ventre = Vector3.new(vibre, -ATTACHES[j][5] * (1 - 0.9 * tendu) * pousse, 0),
			force = math.max(
				if calme then coup(t, s) else 0.25 * tendu,
				battement(e),
				tension * (0.8 + 0.2 * sin(40 * t))
			),
			largeur = if pousse > 0.02 then 1 else 0,
		}
	elseif e < PREND then -- coupé : le bout qui reste pend à l'ongle, fouette et s'éteint
		local u, avant = e - COUPE, coupe or bas
		local long, calme = avant.Magnitude * (1 - 0.4 * smooth(u / 0.5)), math.exp(-2.2 * u)
		local balance = Vector3.new(0.9 * sin(9 * u + 1.3 * j), 0.5 * sin(13 * u + j), 0.7 * sin(8 * u + 2 * j)) * calme
		local sens = avant.Unit:Lerp(bas + balance, smooth(u / 0.22)).Unit
		return {
			depart = bout,
			arrivee = bout + sens * long,
			ventre = Vector3.new(sin(15 * u + 1.9 * j), 0, 0.6 * sin(12 * u + j)) * 0.55 * calme * math.min(1, 6 * u),
			force = 1 - smooth(u / 0.35),
			largeur = 1.1 * (1 - smooth((u - 0.5) / 0.6)),
		}
	end
	-- à lui de tenir les fils : de ses mains jusqu'aux ongles des géantes
	local lance, rentre = sec((e - PREND) / 0.16), smooth((e - FERME - 0.06) / 0.2)
	return {
		depart = cousu,
		arrivee = cousu:Lerp(bout, lance * (1 - rentre)),
		ventre = Vector3.new(0, -0.10 - 0.5 * b, 0) * lance * (1 - rentre),
		force = math.max(math.exp(-(e - PREND) * 3), if e >= FERME then 1 else 0, 0.3 * (1 - b)),
		largeur = if lance * (1 - rentre) > 0.02 then 1 else 0,
	}
end

function Puppeteer.emote(stage: Kit.Stage, worns: { [Model]: Kit.Worn }): ((e: number) -> (), () -> ())
	local supports = stage.folder :: any
	local modele = Kit.copy("Puppeteer", "Mains")
	local support = modele:FindFirstChild("Fils") :: BasePart
	for i = 9, 10 do -- l'aura a huit fils, l'emote dix
		local depart, arrivee, fil =
			Instance.new("Attachment"), Instance.new("Attachment"), (support :: any).Fil1:Clone()
		fil.Name, fil.Attachment0, fil.Attachment1 = "Fil" .. i, depart, arrivee
		depart.Parent, arrivee.Parent, fil.Parent = support, support, support
	end
	modele.Parent = stage.folder
	local pieces = Kit.read(modele)
	local silhouette = Kit.silhouette(stage, modele, ROSE)
	local astres = Kit.switch(function(nom) -- le cercle de l'aura laisse la place à la scène
		return string.match(nom, "^Cercle") ~= nil
	end, function()
		return true
	end)
	local character = stage.character
	local membres: { [number]: { [string]: BasePart } } = { [1] = {}, [-1] = {} }
	local entier = true
	for s, cote in { [1] = "Right", [-1] = "Left" } do
		for _, a in ATTACHES do
			local part = character:FindFirstChild(if a[1] == "Head" then "Head" else cote .. a[1])
			if part and part:IsA("BasePart") then
				membres[s][a[1]] = part
			else
				entier = false
			end
		end
	end
	local torse = character:FindFirstChild("UpperTorso") :: BasePart?
	supports.Sol.CFrame = stage.root.CFrame * CFrame.new(0, stage.ground + SOL, 0)
	local coupes: { [string]: Vector3 } = {}
	return function(e)
		if not (entier and torse) then
			return
		end
		local t = os.clock()
		local centre = stage.root.CFrame * CFrame.new(0, stage.ground, 0)
		local corps: { [number]: Corps }, gestes: { [number]: Geste }, incline: { [number]: number } = {}, {}, {}
		for _, s in { 1, -1 } do
			local c = {
				main = centre:PointToObjectSpace(membres[s].Hand.Position),
				genou = centre:PointToObjectSpace(membres[s].LowerLeg.Position),
			}
			corps[s], gestes[s], incline[s] = c, geste(s, e, t, c), if e > PLANTE then salut(e, c) else 0
		end
		local mains, suivis = deux(gestes[1], gestes[-1])
		local fils: { Fil } = {}
		for _, s in { 1, -1 } do
			for j, a in ATTACHES do
				local bout, cousu, cle = ongle(mains, s, j), nil, `{s}/{j}`
				if e >= PREND and e < RETOUR + 0.7 then
					-- les fils partent de sa main ; à la fin, la droite les tient tous
					local passe = if s < 0 then smooth((e - DEPART) / 0.4) else 0
					cousu = corps[s].main:Lerp(corps[1].main, passe) + Vector3.new(0.10 * (j - 3), 0, 0)
				else
					cousu = centre:PointToObjectSpace(membres[s][a[1]].CFrame * Vector3.new(s * a[2], a[3], a[4]))
				end
				if e < COUPE then
					coupes[cle] = cousu - bout
				end
				table.insert(fils, filer(s, j, e, t, bout, cousu, incline[s], coupes[cle]))
			end
		end
		montrer(pieces, support, centre, mains, fils)
		for nom, p in suivis do
			supports[nom].CFrame = centre * CFrame.new(p)
		end
		supports.PoingD.CFrame = centre * CFrame.new(corps[1].main)
		supports.PoingG.CFrame = centre * CFrame.new(corps[-1].main)
		supports.Corps.CFrame = centre * CFrame.new(centre:PointToObjectSpace(torse.Position))
		-- image d'impact : lui en blanc, puis en noir, détouré de rose
		silhouette(if e < COUPE or e >= COUPE + 0.24 then nil elseif e < COUPE + 0.09 then BLANC else NOIR)
		local worn = worns[character]
		if worn then
			worn.hidden = true
			Kit.carry(worn.points, centre, suivis)
		end
		astres(worn, e < LEVER or e >= RETOUR + 0.35)
	end, function()
		silhouette(nil)
		local worn = worns[character]
		astres(worn, true)
		if worn then
			worn.hidden = false
		end
	end
end

return Puppeteer
