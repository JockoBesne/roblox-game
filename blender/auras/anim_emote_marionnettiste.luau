--!strict
-- Emote de l'aura légendaire « Le Marionnettiste ». Il s'éteint comme un pantin ; les deux mains le soulèvent, le font danser et
-- saluer de force. Il relève la tête, coupe tous ses fils d'un geste et retombe sur ses pieds. Alors ce sont ses mains à lui qui
-- lancent des fils : les géantes tombent au sol et s'inclinent, il les fait jouer, puis ferme le poing et elles se ferment avec lui.
-- Aperçu dans la map (Studio en édition) ; en jeu, un module client reprendra les mêmes temps.
-- Poses et effets : emote_marionnettiste_poses.py (qui vérifie que les temps sont les mêmes ici). Mains : marionnettiste.py.
-- Repère : centre du corps debout (3 studs au-dessus du sol), l'arrière vers +Z. s : 1 côté droit du joueur, -1 côté gauche.
local HttpService = game:GetService("HttpService")
local RunService = game:GetService("RunService")

local Mains = require(script.Parent.anim_marionnettiste)

local Emote = {}

local PAUSE = 1.5 -- debout avant de commencer
local LEVER = 0.10 -- il s'éteint, les mains montent et grandissent
local SOULEVE = 0.95 -- les fils tirent, il décolle
local DANSE = 1.65 -- quatre figures, une toutes les 0,38 s
local SALUE = 3.17 -- salut forcé
local TENSION = 3.75 -- écartelé, il relève la tête
local COUPE = 5.0 -- il coupe tous ses fils
local POSE = 5.45 -- il retombe sur ses pieds
local PREND = 6.25 -- ses mains lancent des fils
local PLANTE = 7.0 -- les géantes frappent le sol
local SALUT = 7.5 -- elles s'inclinent
local BOUCLE = 8.0 -- il les fait jouer
local DEPART = 13.0 -- il lève la main ouverte
local FERME = 13.75 -- il ferme le poing, elles aussi
local RETOUR = 14.15 -- elles reprennent leur place dans l'aura
local DUREE = 15.9 -- durée d'un tour d'aperçu
local BATTEMENTS = { SOULEVE, DANSE, DANSE + 0.38, DANSE + 0.76, DANSE + 1.14, SALUE, TENSION }
local SOL = -3
local GRAND = 1.55 -- échelle des mains pendant l'emote (1 : celles de l'aura)
local PLUS_GRAND = 1.85 -- une fois au sol : plus hautes que lui quand elles se dressent
local HAUTEUR = 0.92 -- du sol au poignet d'une géante plantée, à l'échelle 1
local BLANC, NOIR, ROSE = Color3.fromHex("fff4fa"), Color3.fromHex("08030a"), Color3.fromHex("ff3a96")
-- par doigt (index, majeur, annulaire, auriculaire, pouce) : partie du corps, point au repos (x côté main, y, z), mou
local ATTACHES = {
	{ "UpperArm", 1.12, 1.02, 0.50, 0.16 },
	{ "Hand", 1.66, -0.96, 0.48, 0.30 },
	{ "LowerArm", 2.04, 0.10, 0.40, 0.22 },
	{ "LowerLeg", 0.62, -1.42, -0.50, 0.10 },
	{ "Head", 0.42, 2.06, 0.30, 0.10 },
}
local CUISSE = 4 -- ce fil n'existe que pendant l'emote

local sin, angles = math.sin, CFrame.Angles

local function doux(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end
local function sec(x: number): number -- part vite, se pose doucement
	return 1 - (1 - math.clamp(x, 0, 1)) ^ 3
end
local function vite(x: number): number -- part doucement, frappe
	return math.clamp(x, 0, 1) ^ 2
end
local function ressort(x: number): number -- dépasse un peu, puis revient
	local q = math.clamp(x, 0, 1) - 1
	return 1 + 2.7 * q ^ 3 + 1.7 * q ^ 2
end
local function mele(a: number, b: number, u: number): number
	return a + (b - a) * u
end

-- ------------------------------------------------------------ scène
type Effet = {
	fx: ParticleEmitter,
	salves: { { number } }, -- instant, nombre
	marches: { { number } }, -- de, à
}
export type Scene = {
	rig: Model,
	racine: BasePart,
	dossier: Instance,
	mains: Model,
	supports: { [string]: BasePart },
	effets: { Effet },
	astres: { ParticleEmitter }, -- couches de l'aura cachées pendant l'emote
	silhouette: Highlight,
	pistes: { [string]: AnimationTrack },
	animateur: Animator,
	sousPieds: CFrame,
	points: { [number]: { { partie: BasePart, lieu: Vector3 } } }, -- où chaque fil est cousu
	coupes: { [string]: Vector3 }, -- chaque fil au moment où il casse, depuis son ongle
	fils: { Mains.Fil },
	e: number,
}

-- Prépare la scène autour d'un personnage R15 qui porte l'aura et le dossier EmoteMarionnettiste (supports et effets de la fiche).
function Emote.monter(rig: Model): Scene
	local dossier = rig:FindFirstChild("EmoteMarionnettiste") :: Instance
	for _, nom in { "Mains", "Silhouette" } do
		local vieux = dossier:FindFirstChild(nom)
		if vieux then
			vieux:Destroy()
		end
	end
	local racine = rig:FindFirstChild("HumanoidRootPart") :: BasePart
	local humanoide = rig:FindFirstChildOfClass("Humanoid") :: Humanoid
	local supports: { [string]: BasePart } = {}
	for _, p in dossier:GetChildren() do
		if p:IsA("BasePart") then
			supports[p.Name] = p
		end
	end
	local mains = Mains.fabriquer(10)
	mains.Parent = dossier
	local effets: { Effet } = {}
	for _, p in dossier:GetDescendants() do
		local quand = p:GetAttribute("Quand")
		if quand and p:IsA("ParticleEmitter") then
			local q = HttpService:JSONDecode(quand :: string)
			table.insert(effets, { fx = p, salves = q.salves or {}, marches = q.marches or {} })
			p.Enabled = false
		end
	end
	local astres: { ParticleEmitter } = {}
	for _, p in rig:GetDescendants() do
		if p:IsA("ParticleEmitter") and not p:IsDescendantOf(dossier) and p.Name:match("^Cercle") then
			p.Enabled = true
			table.insert(astres, p)
		end
	end
	-- image d'impact : le personnage en blanc puis en noir, détouré de rose
	local silhouette = Instance.new("Highlight")
	silhouette.Name, silhouette.Enabled = "Silhouette", false
	silhouette.FillTransparency = 0
	silhouette.OutlineColor, silhouette.OutlineTransparency = ROSE, 0
	silhouette.DepthMode = Enum.HighlightDepthMode.Occluded
	silhouette.Adornee, silhouette.Parent = rig, dossier
	local animateur = humanoide:FindFirstChildOfClass("Animator") or Instance.new("Animator", humanoide)
	for _, t in animateur:GetPlayingAnimationTracks() do -- aperçu arrêté en plein geste : on repart debout
		t:Stop(0)
	end
	for _, j in rig:GetDescendants() do
		if j:IsA("AnimationConstraint") or j:IsA("Motor6D") then
			j.Transform = CFrame.identity
		end
	end
	local function piste(nom: string, boucle: boolean): AnimationTrack
		local a = Instance.new("Animation")
		a.AnimationId = game:GetService("AnimationClipProvider")
			:RegisterAnimationClip(script.Parent:FindFirstChild(nom) :: AnimationClip)
		local t = animateur:LoadAnimation(a)
		t.Looped, t.Priority = boucle, Enum.AnimationPriority.Action
		return t
	end
	return {
		rig = rig,
		racine = racine,
		dossier = dossier,
		mains = mains,
		supports = supports,
		effets = effets,
		astres = astres,
		silhouette = silhouette,
		pistes = {
			danse = piste("PantinDanse", false),
			regne = piste("PantinRegne", true),
			ferme = piste("PantinFerme", false),
		},
		animateur = animateur,
		sousPieds = CFrame.new(0, -humanoide.HipHeight - racine.Size.Y / 2 - SOL, 0),
		points = {},
		coupes = {},
		fils = {},
		e = -PAUSE,
	}
end

local function membre(s: Scene, cote: number, nom: string): BasePart
	return s.rig:FindFirstChild(
			if nom == "Head" then nom else (if cote > 0 then "Right" else "Left") .. nom
		) :: BasePart
end

-- ------------------------------------------------------------ gestes des deux géantes
-- Ce que fait le corps à cet instant, dans le repère du joueur : c'est lui qui commande la place des mains, donc rien ne se décale.
type Corps = { main: Vector3, genou: Vector3 }

local function plis(f: (number) -> (number, number, number)): { { number } }
	local o = {}
	for j = 1, 5 do
		o[j] = { f(j) }
	end
	return o
end

-- Au-dessus de lui, doigts pendants : elles montent quand le poignet monte, et le doigt qui tire se replie.
local function maitre(s: number, t: number, c: Corps): Mains.Geste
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
		plis = plis(function(j: number)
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
local function tire(s: number, e: number, t: number, c: Corps): Mains.Geste
	local g = maitre(s, t, c)
	local k = 0.02 + 0.05 * doux((e - TENSION) / (COUPE - TENSION))
	g.poignet = CFrame.new(s * (0.75 + k * sin(61 * t)), 0.45 + k * sin(53 * t + s), 0) * g.poignet
	g.plis = plis(function(j: number)
		return if j == 5 then 0.35 else 0.62 + 0.05 * j, 0.95, 0.55
	end)
	return g
end

-- Les fils cassent : elles reculent, doigts écartés, et tremblent.
local function surprise(s: number, e: number, t: number): Mains.Geste
	local k = 0.05 * (1 - doux((e - COUPE - 0.5) / 0.8))
	return {
		poignet = CFrame.new(s * (3.1 + k * sin(47 * t)), 8.7 + 0.12 * sin(3 * t + s) + k * sin(39 * t + s), 1.0)
			* angles(0, s * 0.5, 0)
			* angles(0, 0, -s * 0.05)
			* angles(0.25, 0, 0)
			* angles(0, 0, math.pi),
		plis = plis(function(j: number)
			local w = 0.05 * sin(23 * t + 1.7 * j)
			return -0.20 + w, 0.10 + w, 0.12
		end),
		ecart = 1.55,
		echelle = GRAND,
	}
end

-- Ses fils à lui les attrapent : un à-coup vers le bas, doigts crochus.
local function saisie(s: number): Mains.Geste
	return {
		poignet = CFrame.new(s * 3.2, 7.7, 0.5)
			* angles(0, s * 0.5, 0)
			* angles(0, 0, -s * 0.22)
			* angles(-0.15, 0, 0)
			* angles(0, 0, math.pi),
		plis = plis(function(j: number)
			return if j == 5 then 0.3 else 0.75, 0.95, 0.6
		end),
		ecart = 1.3,
		echelle = GRAND,
	}
end

-- Entre ciel et sol, elles basculent toujours par l'extérieur : jamais à travers lui.
local function bascule(s: number, x: number, y: number, echelle: number): Mains.Geste
	return {
		poignet = CFrame.new(s * x, y, 0.4) * angles(0, s * 0.7, 0) * angles(0, 0, -s * math.pi / 2),
		plis = plis(function(j: number)
			return if j == 5 then 0.2 else 0.35, 0.5, 0.3
		end),
		ecart = 1.5,
		echelle = echelle,
	}
end

-- Plantée au sol comme un sujet à genoux, la paume vers lui. b : 0 dressée, 1 inclinée ; ouvre : doigts écartés.
local function plantee(s: number, t: number, b: number, ouvre: number): Mains.Geste
	local vie = 1 - 0.8 * b
	return {
		poignet = CFrame.new(s * 4.0, SOL, -0.45)
			* angles(0, s * 0.85, 0)
			* angles(-0.36 * b + 0.05 * sin(1.7 * t + s) * vie, 0, s * (0.05 * sin(2.2 * t) * vie - 0.05))
			* CFrame.new(0, HAUTEUR * PLUS_GRAND, 0),
		-- un vrai salut : les doigts serrés et presque droits se couchent d'un bloc, comme un buste
		plis = plis(function(j: number)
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

local function poing(s: number, t: number, e: number): Mains.Geste
	local k = 0.045 * (1 - doux((e - FERME) / 0.4))
	local g = plantee(s, t, 0, 0)
	g.poignet = CFrame.new(k * sin(57 * t), 0.15, k * sin(49 * t)) * g.poignet
	g.plis = plis(function(j: number)
		if j == 5 then
			return 0.55, 0.85, 0.75
		end
		return 1.45, 1.70, 1.05
	end)
	g.ecart, g.echelle = 0.35, PLUS_GRAND * 0.94
	return g
end

local function entre(a: Mains.Geste, b: Mains.Geste, u: number): Mains.Geste
	if u <= 0 then
		return a
	elseif u >= 1 then
		return b
	end
	return {
		poignet = a.poignet:Lerp(b.poignet, u),
		plis = plis(function(j: number)
			local p, q = a.plis[j], b.plis[j]
			return mele(p[1], q[1], u), mele(p[2], q[2], u), mele(p[3], q[3], u)
		end),
		ecart = mele(a.ecart, b.ecart, u),
		echelle = mele(a.echelle, b.echelle, u),
	}
end

-- De 0 (dressée) à 1 (inclinée) : pendant la boucle, c'est la hauteur de la main du joueur qui commande.
local function salut(e: number, c: Corps): number
	if e < BOUCLE then
		return 0.45 * (1 - doux((e - PLANTE - 0.10) / 0.30)) + doux((e - SALUT) / 0.24)
	end
	local b = 1 - math.clamp((c.main.Y - Emote.BASSE) / (Emote.HAUTE - Emote.BASSE), 0, 1)
	return b * (1 - doux((e - DEPART - 0.05) / 0.45))
end

local function geste(s: number, e: number, t: number, c: Corps): Mains.Geste
	local aura = Mains.geste(t, s)
	if e < LEVER or e >= RETOUR + 0.8 then
		return aura
	elseif e < TENSION then
		return entre(aura, maitre(s, t, c), doux((e - LEVER) / (SOULEVE - LEVER - 0.08)))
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
		local ouvre = 0.5 * (1 - doux((e - PLANTE) / 0.4)) + doux((e - DEPART - 0.1) / 0.45)
		return plantee(s, t, salut(e, c), ouvre)
	end
	if e < RETOUR then
		return entre(plantee(s, t, 0, 1), poing(s, t, e), ressort((e - FERME) / 0.13))
	end
	local loin = bascule(s, 3.0, 2.3, 1.15)
	return entre(entre(poing(s, t, e), loin, vite((e - RETOUR) / 0.38)), aura, doux((e - RETOUR - 0.22) / 0.58))
end

-- ------------------------------------------------------------ fils
local function battement(e: number): number
	local k = 0
	for _, b in BATTEMENTS do
		if e >= b then
			k = math.max(k, math.exp(-(e - b) * 5))
		end
	end
	return k
end

-- b : de combien la géante s'incline.
local function fil(
	s: Scene,
	cote: number,
	j: number,
	e: number,
	t: number,
	ongle: Vector3,
	cousu: Vector3,
	b: number
): Mains.Fil
	local bas = Vector3.new(0, -1, 0)
	if e < COUPE or e >= RETOUR + 0.7 then -- cousu au joueur
		local pousse = if e >= COUPE
			then (if j == CUISSE then 0 else doux((e - RETOUR - 0.7 - 0.05 * j) / 0.35))
			elseif j == CUISSE then doux((e - LEVER - 0.15) / 0.35)
			else 1
		local tendu = if e < LEVER or e > RETOUR then Mains.coup(t, cote) else doux((e - LEVER - 0.3) / 0.55)
		local tension = if e > TENSION and e < COUPE then 0.35 + 0.65 * doux((e - TENSION) / 1.2) else 0
		local vibre = if tension > 0 then 0.05 * tension * sin(70 * t + 2 * j) else 0
		return {
			depart = ongle,
			arrivee = ongle:Lerp(cousu, pousse),
			ventre = Vector3.new(vibre, -ATTACHES[j][5] * (1 - 0.9 * tendu) * pousse, 0),
			force = math.max(
				if e < LEVER or e > RETOUR then Mains.coup(t, cote) else 0.25 * tendu,
				battement(e),
				tension * (0.8 + 0.2 * sin(40 * t))
			),
			largeur = if pousse > 0.02 then 1 else 0,
		}
	elseif e < PREND then -- coupé : le bout qui reste pend à l'ongle, fouette et s'éteint
		local u, cle = e - COUPE, cote .. "/" .. j
		local avant = s.coupes[cle] or bas
		local long, calme = avant.Magnitude * (1 - 0.4 * doux(u / 0.5)), math.exp(-2.2 * u)
		local balance = Vector3.new(0.9 * sin(9 * u + 1.3 * j), 0.5 * sin(13 * u + j), 0.7 * sin(8 * u + 2 * j)) * calme
		local sens = avant.Unit:Lerp(bas + balance, doux(u / 0.22)).Unit
		return {
			depart = ongle,
			arrivee = ongle + sens * long,
			ventre = Vector3.new(sin(15 * u + 1.9 * j), 0, 0.6 * sin(12 * u + j)) * 0.55 * calme * math.min(1, 6 * u),
			force = 1 - doux(u / 0.35),
			largeur = 1.1 * (1 - doux((u - 0.5) / 0.6)),
		}
	end
	-- à lui de tenir les fils : de ses mains jusqu'aux ongles des géantes
	local lance, rentre = sec((e - PREND) / 0.16), doux((e - FERME - 0.06) / 0.2)
	return {
		depart = cousu,
		arrivee = cousu:Lerp(ongle, lance * (1 - rentre)),
		ventre = Vector3.new(0, -0.10 - 0.5 * b, 0) * lance * (1 - rentre),
		force = math.max(math.exp(-(e - PREND) * 3), if e >= FERME then 1 else 0, 0.3 * (1 - b)),
		largeur = if lance * (1 - rentre) > 0.02 then 1 else 0,
	}
end

-- Tout ce qui n'est pas le personnage, à l'instant e (e < 0 : pas commencée).
function Emote.image(s: Scene, e: number, horloge: number)
	local centre = s.racine.CFrame * s.sousPieds
	if e < 0 then -- debout : on coud les fils là où ils sont dans l'aura
		for _, cote in { 1, -1 } do
			s.points[cote] = {}
			for j, a in ATTACHES do
				local partie = membre(s, cote, a[1] :: string)
				local lieu = centre * Vector3.new(cote * (a[2] :: number), a[3] :: number, a[4] :: number)
				s.points[cote][j] = { partie = partie, lieu = partie.CFrame:PointToObjectSpace(lieu) }
			end
		end
	end
	local function lieu(nom: string, cote: number): Vector3
		return centre:PointToObjectSpace(membre(s, cote, nom).Position)
	end
	local gestes, corps, incline = {}, {}, {}
	for _, cote in { 1, -1 } do
		corps[cote] = { main = lieu("Hand", cote), genou = lieu("LowerLeg", cote) }
		gestes[cote] = geste(cote, e, horloge, corps[cote])
		incline[cote] = if e > PLANTE then salut(e, corps[cote]) else 0
	end
	local pieces, suivis = Mains.deux(gestes[1], gestes[-1])
	table.clear(s.fils)
	for _, cote in { 1, -1 } do
		for j = 1, 5 do
			local ongle, bout = Mains.ongle(pieces, cote, j), nil
			if e >= PREND and e < RETOUR + 0.7 then
				-- les fils partent de sa main ; à la fin, la droite les tient tous
				local passe = if cote < 0 then doux((e - DEPART) / 0.4) else 0
				local eventail = Vector3.new(0.10 * (j - 3), 0, 0)
				bout = corps[cote].main:Lerp(corps[1].main, passe) + eventail
			else
				local p = s.points[cote][j]
				bout = centre:PointToObjectSpace(p.partie.CFrame * p.lieu)
			end
			if e < COUPE then
				s.coupes[cote .. "/" .. j] = bout - ongle
			end
			table.insert(s.fils, fil(s, cote, j, e, horloge, ongle, bout, incline[cote]))
		end
	end
	Mains.montrer(s.mains, centre, pieces, s.fils)
	Mains.porter(s.racine, centre, suivis)
	for nom, p in suivis do
		s.supports[nom].CFrame = centre * CFrame.new(p)
	end
	s.supports.PoingD.CFrame = centre * CFrame.new(corps[1].main)
	s.supports.PoingG.CFrame = centre * CFrame.new(corps[-1].main)
	local torse = s.rig:FindFirstChild("UpperTorso") :: BasePart
	s.supports.Corps.CFrame = centre * CFrame.new(centre:PointToObjectSpace(torse.Position))
	-- image d'impact : lui en blanc, puis en noir, détouré de rose
	s.silhouette.Enabled = e >= COUPE and e < COUPE + 0.24
	s.silhouette.FillColor = if e < COUPE + 0.09 then BLANC else NOIR
end

local ETAPES: { { quand: number, faire: (Scene) -> () } } = {
	{
		quand = 0,
		faire = function(s)
			s.pistes.danse:Play(0.05)
		end,
	},
	{
		quand = LEVER,
		faire = function(s) -- le cercle de l'aura laisse la place à la scène
			for _, p in s.astres do
				p.Enabled = false
				p:Clear()
			end
		end,
	},
	{
		quand = BOUCLE - 0.05,
		faire = function(s)
			s.pistes.regne:Play(0.05)
			s.pistes.danse:Stop(0.05)
		end,
	},
	{
		quand = DEPART,
		faire = function(s)
			s.pistes.ferme:Play(0.1)
			s.pistes.regne:Stop(0.1)
		end,
	},
	{
		quand = RETOUR + 0.35,
		faire = function(s)
			for _, p in s.astres do
				p.Enabled = true
				p:Emit(1)
			end
		end,
	},
}

-- Avance l'emote de dt secondes.
function Emote.avancer(s: Scene, dt: number, horloge: number)
	local avant = s.e
	s.e += dt
	local function passe(quand: number): boolean
		return avant < quand and s.e >= quand
	end
	for _, q in ETAPES do
		if passe(q.quand) then
			q.faire(s)
		end
	end
	s.animateur:StepAnimations(dt)
	Emote.image(s, s.e, horloge)
	for _, q in s.effets do -- après la pose : les effets partent du bon endroit
		for _, salve in q.salves do
			if passe(salve[1]) then
				q.fx:Emit(salve[2])
			end
		end
		local actif = false
		for _, m in q.marches do
			actif = actif or (s.e >= m[1] and s.e < m[2])
		end
		q.fx.Enabled = actif
	end
	if s.e >= DUREE then
		s.e = -PAUSE
	end
end

-- Joue l'emote en boucle dans la map : à relancer après chaque ouverture de Studio.
function Emote.apercu(rig: Model): Scene
	local s = Emote.monter(rig)
	local jeton = os.clock()
	rig:SetAttribute("Boucle", jeton)
	local lien: RBXScriptConnection
	lien = RunService.Heartbeat:Connect(function(dt: number)
		if not rig:IsDescendantOf(workspace) or rig:GetAttribute("Boucle") ~= jeton then
			lien:Disconnect()
			return
		end
		Emote.avancer(s, math.min(dt, 0.1), os.clock() % 1000)
		rig:SetAttribute("Temps", s.e)
	end)
	return s
end

-- Pour le contrôle (relever_emote.luau) : pièces visibles, supports suivis par les effets, couleur de la silhouette, fils.
function Emote.releve(s: Scene): ({ Instance }, { [string]: CFrame }, string?, { { number } })
	local suivis, pieces, fils = {}, {}, {}
	for nom, p in s.supports do
		suivis[nom] = p.CFrame
	end
	for _, p in s.mains:GetChildren() do
		if p:IsA("MeshPart") then
			table.insert(pieces, p)
		end
	end
	for _, f in s.fils do
		if f.largeur > 0.02 then
			local m = (f.depart + f.arrivee) / 2 + f.ventre
			local q = { f.depart.X, f.depart.Y, f.depart.Z, m.X, m.Y, m.Z, f.arrivee.X, f.arrivee.Y, f.arrivee.Z }
			table.insert(q, (0.12 + 0.10 * f.force) * f.largeur)
			table.insert(fils, q)
		end
	end
	return pieces, suivis, if s.silhouette.Enabled then s.silhouette.FillColor:ToHex() else nil, fils
end

Emote.BASSE, Emote.HAUTE = 0.68, 2.2 -- hauteur de la main du joueur, bras bas et bras haut, pendant la boucle
Emote.DOSSIER = "EmoteMarionnettiste"
Emote.REPERES = {
	Sol = Vector3.new(0, SOL, 0),
	Corps = Vector3.zero,
	PoingD = Vector3.zero,
	PoingG = Vector3.zero,
	MainD = Vector3.zero,
	MainG = Vector3.zero,
	BrasD = Vector3.zero,
	BrasG = Vector3.zero,
}

return Emote
