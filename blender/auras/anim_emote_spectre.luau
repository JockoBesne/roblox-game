--!strict
-- « La coupe des âmes », emote de l'aura légendaire « Samouraï des âmes ». Le joueur s'agenouille, les flammes sont aspirées ;
-- le samouraï jaillit, géant, et rugit ; tous deux plongent la main dans un portail et en tirent un katana ; en garde, sabre au fourreau ;
-- ils coupent ensemble, une ligne blanche, rien ne bouge ; ils se retournent, rengainent, et l'espace s'ouvre au « clic ».
-- Mêmes temps que emote_spectre_poses.py (vérifiés là-bas). Repère : centre du corps du joueur, l'avant vers -Z.
-- En jeu, un module client reprendra `monter`, `avancer` et `image`.
local HttpService = game:GetService("HttpService")
local RunService = game:GetService("RunService")
local Spectre = require(script.Parent.anim_spectre)

local Emote = {}

local PAUSE = 1.5
local PAUME = 0.6 -- la main frappe le sol
local SURGIT = 2.0
local RUGIT = 2.75
local DECHIRE = 4.45 -- le portail s'ouvre
local PLONGE = 5.0
local TIRE = 5.6
local SORT = 6.9 -- la lame est dehors, le portail claque
local FORME = 7.42 -- le fourreau se forme sur la lame
local BOUCLE = 7.8
local DEPART = 12.0
local COUPE = 12.6
local TOURNE = 13.25
local RENGAINE = 14.1
local CLIC = 15.0
local RETOUR = 15.6 -- la faille est encore ouverte : on la voit entière derrière le joueur
local DUREE = 17.8

local SOL, GRAND, PETIT = -3, 2, 0.75 -- échelles du géant et du katana du joueur
local LONG, GARDE = 4.593, 0.56 -- longueur de la lame, distance de la prise à la garde
local PORTAIL, PORTAIL_J = Vector3.new(9.5, 4.6, -0.4), Vector3.new(4.5, 1.0, -0.7)
-- le fourreau du géant, dans le repère de son corps : l'entrée à la hanche gauche, la pointe derrière lui
local BOUCHE, AXE = Vector3.new(-1.30, -0.15, -1.45), Vector3.new(-0.70, -0.34, 0.60).Unit
local FENTE = Vector3.new(0, 6.2, -8) -- là où l'espace est coupé
local BLANC, NOIR, VIOLET = Color3.fromHex("faf4ff"), Color3.fromHex("08030f"), Color3.fromHex("7a3cff")

local sin, cos, angles = math.sin, math.cos, CFrame.Angles

local function doux(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end
local function sec(x: number): number -- part vite, se pose doucement
	return 1 - (1 - math.clamp(x, 0, 1)) ^ 3
end
local function vite(x: number): number -- part doucement, frappe
	return math.clamp(x, 0, 1) ^ 3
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
	spectre: Model,
	supports: { [string]: BasePart },
	effets: { Effet },
	astres: { ParticleEmitter }, -- couches de l'aura
	silhouettes: { Highlight },
	pistes: { [string]: AnimationTrack },
	animateur: Animator,
	sousPieds: CFrame,
	e: number,
}

-- Prépare la scène autour d'un personnage R15 qui porte l'aura et le dossier EmoteSpectre (supports et effets de la fiche).
function Emote.monter(rig: Model): Scene
	local dossier = rig:FindFirstChild("EmoteSpectre") :: Instance
	for _, nom in { "Spectre", "SilhouetteJ", "SilhouetteG" } do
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
	local spectre = Spectre.fabriquer(true)
	spectre.Parent = dossier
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
		if p:IsA("ParticleEmitter") and not p:IsDescendantOf(dossier) then
			p.Enabled = true
			table.insert(astres, p)
		end
	end
	-- image d'impact : le joueur et le géant en noir, détourés de blanc
	local silhouettes = {}
	for nom, qui in { SilhouetteJ = rig, SilhouetteG = spectre } do
		local h = Instance.new("Highlight")
		h.Name, h.Enabled, h.FillTransparency, h.OutlineTransparency = nom, false, 0, 0
		h.DepthMode = Enum.HighlightDepthMode.Occluded
		h.Adornee, h.Parent = qui, dossier
		table.insert(silhouettes, h)
	end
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
		spectre = spectre,
		supports = supports,
		effets = effets,
		astres = astres,
		silhouettes = silhouettes,
		pistes = {
			ouvre = piste("SpectreOuvre", false),
			garde = piste("SpectreGarde", true),
			coupe = piste("SpectreCoupe", false),
		},
		animateur = animateur,
		sousPieds = CFrame.new(0, -humanoide.HipHeight - racine.Size.Y / 2 - SOL, 0),
		e = -PAUSE,
	}
end

-- ------------------------------------------------------------ gestes
-- Un instant de la scène. Mains, lame et tranchant dans le repère de la scène, que `tour` fait pivoter d'un bloc.
type Instantane = {
	corps: CFrame,
	echelle: number,
	droit: Vector3,
	gauche: Vector3,
	regard: CFrame,
	gueule: number,
	lame: Vector3,
	fil: Vector3, -- côté du tranchant
}

local function entre(a: Instantane, b: Instantane, u: number): Instantane
	return {
		corps = a.corps:Lerp(b.corps, u),
		echelle = mele(a.echelle, b.echelle, u),
		droit = a.droit:Lerp(b.droit, u),
		gauche = a.gauche:Lerp(b.gauche, u),
		regard = a.regard:Lerp(b.regard, u),
		gueule = mele(a.gueule, b.gueule, u),
		lame = a.lame:Lerp(b.lame, u),
		fil = a.fil:Lerp(b.fil, u),
	}
end

local DEVANT, COTE = Vector3.new(0, 0, -1), Vector3.new(1, 0, 0)

-- Le geste de l'aura, à sa taille normale.
local function aura(t: number): Instantane
	local g = Spectre.geste(t)
	return {
		corps = g.corps,
		echelle = 1,
		droit = g.corps * g.droit,
		gauche = g.corps * g.gauche,
		regard = g.regard,
		gueule = g.gueule,
		lame = COTE,
		fil = DEVANT,
	}
end

local function geant(
	corps: CFrame,
	droit: Vector3,
	gauche: Vector3,
	regard: CFrame,
	gueule: number,
	lame: Vector3?,
	fil: Vector3?
): Instantane
	return {
		corps = corps,
		echelle = GRAND,
		droit = droit,
		gauche = gauche,
		regard = regard,
		gueule = gueule,
		lame = lame or COTE,
		fil = fil or DEVANT,
	}
end

-- Il s'est replié sous la terre.
local function replie(): Instantane
	local g = geant(
		CFrame.new(0, -3.4, 1.6) * angles(-0.5, 0, 0),
		Vector3.new(0.5, -2.2, 0.2),
		Vector3.new(-0.5, -2.2, 0.2),
		angles(-0.5, 0, 0),
		0
	)
	g.echelle = 0.12
	return g
end

-- Il se déplie, bras croisés devant la face, puis les ouvre en rugissant.
local function croise(t: number): Instantane
	return geant(
		CFrame.new(0, 1.4 + 0.05 * sin(60 * t), 3.4) * angles(-0.35, 0, 0),
		Vector3.new(-1.6, 7.0, -1.6),
		Vector3.new(1.6, 6.2, -1.9),
		angles(-0.35, 0, 0),
		0
	)
end
local function rugit(t: number, e: number): Instantane
	local k = 1 - doux((e - RUGIT - 0.95) / 0.35)
	return geant(
		CFrame.new(0.07 * k * sin(71 * t), 1.5 + 0.07 * k * sin(59 * t), 3.4) * angles(-0.24, 0.05 * k * sin(17 * t), 0),
		Vector3.new(7.6, 3.4 + 0.12 * sin(43 * t) * k, -0.2),
		Vector3.new(-7.6, 3.4 + 0.12 * sin(47 * t) * k, -0.2),
		angles(0.10 + 0.22 * k, 0.08 * k * sin(9 * t), 0),
		0.1 + 1.25 * k
	)
end

-- La main vers le portail ; `u` : 0 tendue devant lui, 1 plongée dedans.
local function tend(t: number, u: number): Instantane
	return geant(
		CFrame.new(0.25 * u, 1.3 + 0.08 * sin(1.7 * t), 3.5) * angles(-0.14, -0.22 - 0.12 * u, -0.05 * u),
		(PORTAIL + Vector3.new(-2.9, 0.4, 0.5)):Lerp(PORTAIL + Vector3.new(0.1, 0, 0), u),
		Vector3.new(-6.0, 1.8, -0.8),
		angles(-0.10, -0.62, 0),
		0.12,
		COTE
	)
end

-- Il tire la lame à travers son corps : la prise s'éloigne du portail, la lame reste dans son axe.
local function tire(t: number, u: number): Instantane
	local g = geant(
		CFrame.new(-0.3 * u, 1.3, 3.5) * angles(-0.16, mele(-0.34, 0.45, u), 0.03),
		(PORTAIL + Vector3.new(0.1, 0, 0)):Lerp(Vector3.new(-0.8, 6.0, -2.0), u)
			+ Vector3.new(0, 0.05 * sin(80 * t) * (1 - u), 0),
		Vector3.new(-6.0, 1.8, -0.8):Lerp(Vector3.new(-6.4, 3.4, 0.4), u),
		angles(-0.10, mele(-0.62, -0.75, u), 0),
		0.12 + 0.5 * u
	)
	g.lame = (PORTAIL - g.droit).Unit
	return g
end

-- La lame levée : le bras part sur le côté, la lame en travers de l'avant-bras.
local function brandit(): Instantane
	return geant(
		CFrame.new(0, 1.5, 3.4) * angles(0.05, 0.10, 0),
		Vector3.new(7.2, 9.0, -1.6),
		Vector3.new(-6.2, 3.6, -1.2),
		angles(0.05, -0.1, 0),
		0.7,
		Vector3.new(-0.42, 0.90, 0.06)
	)
end

local function tangente(d: Vector3): Vector3
	return Vector3.new(-d.Z, 0, d.X)
end

-- L'entrée et la direction du fourreau pour un corps donné.
local function hanche(corps: CFrame): (Vector3, Vector3)
	return corps * (BOUCHE * GRAND), corps:VectorToWorldSpace(AXE)
end

-- Main gauche sur le fourreau, main droite sur la poignée, la garde à `sorti` de l'entrée.
local function tient(corps: CFrame, regard: CFrame, gueule: number, sorti: number): Instantane
	local bouche, axe = hanche(corps)
	return geant(
		corps,
		bouche - axe * ((GARDE + 0.08) * GRAND + sorti),
		bouche + axe * 0.42 * GRAND,
		regard,
		gueule,
		axe,
		tangente(axe)
	)
end

-- En garde, prêt à dégainer : même pose que le joueur, ramassé, le buste vrillé, les yeux sur l'adversaire.
-- `bas` : juste avant la coupe, il s'enfonce et le pouce pousse la garde hors du fourreau.
local function garde(t: number, bas: number): Instantane
	local souffle = sin(2 * math.pi * (t - BOUCLE) / 2.1)
	return tient(
		CFrame.new(0.3, 1.75 + 0.10 * souffle - 0.45 * bas, 2.9)
			* angles(0, 0.46 + 0.20 * bas, 0)
			* angles(-0.38 - 0.02 * souffle - 0.12 * bas, 0, 0),
		angles(0, -0.44 - 0.18 * bas, 0) * angles(0.26 + 0.08 * bas, 0, 0),
		0.10 + 0.05 * souffle + 0.25 * bas,
		0.55 * bas
	)
end

-- La coupe : de la hanche gauche jusqu'au bout du bras droit ; la main gauche tire le fourreau en arrière. u : 0 à 1.
local function coupe(u: number): Instantane
	local a, b = math.rad(mele(-124, 118, u)), math.rad(mele(-40, 66, u))
	local d = Vector3.new(sin(a), mele(-0.20, 0.04, u), -cos(a)).Unit
	local r = mele(5.0, 9.0, u)
	local corps = CFrame.new(0, 1.35, 2.6) * angles(0, mele(0.66, -0.62, u), 0) * angles(-0.30, 0, 0)
	local bouche, axe = hanche(corps)
	return geant(
		corps,
		Vector3.new(r * sin(b), mele(2.4, 4.2, u), 2.6 - r * cos(b)),
		bouche + axe * 0.42 * GRAND,
		angles(0.14, mele(-0.62, 0.55, u), 0),
		0.1,
		d,
		tangente(d)
	)
end

-- Il rengaine. u : 0 pointe à l'entrée, 1 la garde claque.
local function rengaine(t: number, u: number): Instantane
	local corps = CFrame.new(0.3, 1.7 + 0.04 * sin(1.5 * t), 3.1)
		* angles(0, mele(0.05, 0.46, u), 0)
		* angles(-0.12 - 0.10 * u, 0, 0)
	return tient(corps, angles(0, mele(0.10, -0.34, u), 0) * angles(-0.24, 0, 0), 0.05, LONG * GRAND * 0.98 * (1 - u))
end

local function insere(e: number): number -- lentement, un arrêt, puis le clic
	return 0.86 * doux((e - RENGAINE) / 0.62) + 0.14 * vite((e - CLIC + 0.09) / 0.09)
end

local function jouer(e: number, t: number): Instantane
	if e < PAUME or e >= RETOUR + 0.85 then
		return aura(t)
	elseif e < SURGIT then
		return entre(aura(t), replie(), vite((e - PAUME) / 0.75))
	elseif e < RUGIT then
		return entre(
			entre(replie(), croise(t), ressort((e - SURGIT) / 0.5)),
			rugit(t, e),
			vite((e - RUGIT + 0.16) / 0.16)
		)
	elseif e < PLONGE then
		return entre(rugit(t, e), tend(t, 0), doux((e - DECHIRE + 0.5) / 0.5))
	elseif e < TIRE then
		return tend(t, sec((e - PLONGE) / 0.32))
	elseif e < SORT then
		local u = (e - TIRE) / (SORT - TIRE)
		return tire(t, 0.55 * doux(u / 0.8) + 0.45 * vite((u - 0.45) / 0.55))
	elseif e < SORT + 0.32 then
		return entre(tire(t, 1), brandit(), sec((e - SORT) / 0.32))
	elseif e < COUPE - 0.5 then
		local u = doux((e - SORT - 0.30) / 0.42)
		local g = entre(brandit(), garde(e, 0), u)
		g.lame += DEVANT * 1.2 * sin(math.pi * u) -- la lame passe devant lui, pas à travers
		g.droit += DEVANT * 2.0 * sin(math.pi * u)
		return g
	elseif e < COUPE - 0.09 then
		return garde(e, doux((e - COUPE + 0.5) / 0.38))
	elseif e < TOURNE then
		return entre(garde(COUPE - 0.09, 1), coupe(vite((e - COUPE + 0.09) / 0.12)), doux((e - COUPE + 0.09) / 0.05))
	elseif e < RENGAINE then -- la lame repasse par le haut pendant qu'ils se retournent
		local u = (e - TOURNE) / (RENGAINE - TOURNE)
		local haut = brandit()
		haut.gueule = 0.1
		haut.gauche = coupe(1).gauche
		local v = doux((u - 0.45) / 0.55)
		local g = entre(entre(coupe(1), haut, doux(u / 0.55)), rengaine(t, 0), v)
		g.lame += DEVANT * 1.1 * sin(math.pi * v)
		return g
	end
	return entre(rengaine(t, insere(e)), aura(t), doux((e - RETOUR) / 0.8))
end

-- Le joueur et le géant pivotent ensemble : dos à la coupe, puis retour.
local function tour(e: number): number
	return math.pi * (doux((e - TOURNE) / 0.85) + doux((e - RETOUR - 0.75) / 0.95))
end

-- Un katana dans la scène : la poignée, et la lame coupée là où elle passe dans la déchirure `trou`.
local function katana(
	s: Scene,
	suffixe: string,
	centre: CFrame,
	prise: Vector3,
	d: Vector3,
	fil: Vector3,
	taille: number,
	trou: Vector3?
): Vector3
	local z = if trou then (trou - prise).Unit else d.Unit
	local x = fil:Cross(z).Unit
	local cadre = CFrame.fromMatrix(prise, x, z:Cross(x), z)
	local reste = 1
	if trou then
		reste = math.clamp(((trou - prise).Magnitude / taille - GARDE) / LONG, 0.004, 1)
	end
	local poignee = s.spectre:FindFirstChild("Poignee" .. suffixe) :: BasePart
	local lame = s.spectre:FindFirstChild("Lame" .. suffixe) :: BasePart
	poignee.Size = (poignee:GetAttribute("Taille") :: Vector3) * taille
	poignee.CFrame = centre * cadre * CFrame.new(Spectre.centre("Poignee") * taille)
	local c = Spectre.centre("Lame")
	lame.Size = (lame:GetAttribute("Taille") :: Vector3) * Vector3.new(1, 1, reste) * taille
	lame.CFrame = centre * cadre * CFrame.new(Vector3.new(c.X, c.Y * reste, GARDE + LONG * reste / 2) * taille)
	return cadre * Vector3.new(0, 0, (GARDE + LONG * reste * 0.5) * taille)
end

-- Un fourreau : son entrée, sa direction, le côté du tranchant ; `plein` : 0 pas encore là, 1 entier.
local function fourreau(
	s: Scene,
	suffixe: string,
	centre: CFrame,
	bouche: Vector3,
	d: Vector3,
	fil: Vector3,
	taille: number,
	plein: number
)
	local x = fil:Cross(d).Unit
	local cadre = CFrame.fromMatrix(bouche, x, d:Cross(x), d)
	local saya = s.spectre:FindFirstChild("Saya" .. suffixe) :: BasePart
	local c, k = Spectre.centre("Saya"), math.max(plein, 0.02)
	saya.Size = (saya:GetAttribute("Taille") :: Vector3) * Vector3.new(1, 1, k) * taille
	saya.CFrame = centre * cadre * CFrame.new(Vector3.new(c.X, c.Y * k, (c.Z - GARDE) * k) * taille)
end

-- Tout ce qui n'est pas le personnage, à l'instant e (e < 0 : pas commencée).
function Emote.image(s: Scene, e: number, horloge: number)
	local fixe = s.racine.CFrame * s.sousPieds
	local centre = fixe * angles(0, if e < 0 then 0 else tour(e), 0)
	local i = jouer(e, horloge)
	local arme = e >= PLONGE + 0.2 and e < RETOUR
	local ici = i.corps:Inverse()
	-- le fourreau se forme sur la lame, reste à la hanche pendant la coupe, puis part en fumée
	local plein = doux((e - FORME) / 0.32) * (1 - doux((e - RETOUR) / 0.25))
	local serre = plein > 0
	local geste: Spectre.Geste = {
		corps = i.corps,
		echelle = i.echelle,
		droit = (ici * i.droit) / i.echelle,
		gauche = (ici * i.gauche) / i.echelle,
		regard = i.regard,
		gueule = i.gueule,
		lame = if arme then ici:VectorToWorldSpace(i.lame.Unit) else nil,
		fourreau = if serre then AXE else nil,
		tientD = doux((e - PLONGE) / 0.2) * (1 - doux((e - RETOUR) / 0.4)),
		tientG = doux((e - FORME + 0.3) / 0.3) * (1 - doux((e - RETOUR) / 0.4)),
	}
	local suivis = Spectre.placer(s.spectre, s.racine, centre, horloge, if e < 0 then nil else geste)

	-- les flammes sont aspirées sous la main
	if e >= PAUME and e < SURGIT then
		local u = (e - PAUME) / 0.85
		for j = 1, 5 do
			local a = 2 * math.pi * (j / 5 + 1.1 * u)
			local r = 5.2 * (1 - math.clamp(u, 0, 1) ^ 1.6)
			suivis["Tour" .. j] =
				Vector3.new(0.35 + r * sin(a), SOL + 0.5 + 1.6 * math.clamp(1 - u, 0, 1), -0.9 + r * cos(a))
		end
	end
	suivis.Dos = i.corps * (Vector3.new(0, 1.2, 1.3) * i.echelle)

	local cache = e >= PAUME + 0.72 and e < SURGIT
	local ombre = e >= COUPE and e < COUPE + 0.45
	for _, p in s.spectre:GetChildren() do
		if p:IsA("BasePart") then
			local nom = p.Name
			local vu = not cache
			if nom:match("^Saya") or nom == "PoingG" then
				vu = serre
			elseif nom == "Regard" then
				vu = e >= SURGIT and e < RETOUR + 0.4
			elseif nom == "MainG" then
				vu = vu and not serre
			elseif nom == "PoingD" or nom:match("^Lame") or nom:match("^Poignee") then
				vu = arme and not (e >= CLIC and nom:match("^Lame"))
			elseif nom == "MainD" then
				vu = vu and not arme
			end
			p.Transparency = if not vu then 1 elseif ombre then 0 else 1 - Spectre.opacite(nom)
		end
	end

	local main = s.rig:FindFirstChild("RightHand") :: BasePart
	local poing = centre:PointToObjectSpace(main.CFrame * Vector3.new(0, -0.15, 0))
	suivis.MainJ = poing
	local gauche = s.rig:FindFirstChild("LeftHand") :: BasePart
	local bouche, axe = i.corps * (BOUCHE * i.echelle), i.corps:VectorToWorldSpace(AXE)
	local boucheJ = centre:PointToObjectSpace(gauche.CFrame * Vector3.new(0, -0.15, 0)) - axe * 0.32
	if serre then
		fourreau(s, "", centre, bouche, axe, tangente(axe), i.echelle, plein)
		fourreau(s, "J", centre, boucheJ, axe, tangente(axe), PETIT, plein)
	end
	if arme then
		local dedans = (e >= BOUCLE and e < COUPE - 0.05) or e >= RENGAINE
		local trou = if e < SORT then PORTAIL elseif dedans then bouche else nil
		local trouJ = if e < SORT then PORTAIL_J elseif dedans then boucheJ else nil
		local poigneeJ = poing
		if e < RENGAINE then -- sabre au fourreau : la poignée est dans son axe, la main vient s'y poser
			local pousse = 0.2 * doux((e - COUPE + 0.5) / 0.38)
			poigneeJ = poing:Lerp(
				boucheJ - axe * ((GARDE + 0.08) * PETIT + pousse),
				doux((e - FORME) / 0.3) * (1 - doux((e - COUPE + 0.06) / 0.05))
			)
		else
			poigneeJ = poing:Lerp(boucheJ - axe * (GARDE + 0.08) * PETIT, doux((e - RENGAINE - 0.3) / 0.32))
		end
		suivis.Lame = katana(s, "", centre, suivis.PriseD, i.lame, i.fil, GRAND, trou)
		suivis.LameJ = katana(s, "J", centre, poigneeJ, i.lame, i.fil, PETIT, trouJ)
	end
	suivis.Fourreau, suivis.FourreauJ = bouche, boucheJ
	for nom, p in s.supports do
		if suivis[nom] then
			p.CFrame = centre * CFrame.new(suivis[nom])
		end
	end
	-- image d'impact : tout en blanc une fraction de seconde, puis en noir détouré de blanc ; au clic, un éclair violet
	local clic = e >= CLIC and e < CLIC + 0.10
	for _, h in s.silhouettes do
		h.Enabled = ombre or clic
		h.FillColor = if clic or e < COUPE + 0.06 then BLANC else NOIR
		h.OutlineColor = if clic then VIOLET else BLANC
	end
end

-- Couches de l'aura : tout s'éteint quand les flammes sont aspirées. Celles du sol reviennent avec le géant ;
-- celles qui l'habillent, trop petites pour lui, et le cercle attendent la fin.
local FIN = { "^FlammeDos", "^FlammeEpaule", "^FlammePoing", "^Cercle", "^Fumee", "^Lisere", "^Foudre" }
local function allumer(s: Scene, oui: boolean, fin: boolean)
	for _, p in s.astres do
		if p.Name == "Regard" then -- les yeux ne s'éteignent jamais : voir ETAPES
			continue
		end
		local tard = false
		for _, motif in FIN do
			tard = tard or p.Name:match(motif) ~= nil
		end
		if not oui then
			p.Enabled = false
			p:Clear()
		elseif tard == fin then
			p.Enabled = true
			if p.Name:match("^Cercle") then
				p:Emit(1)
			end
		end
	end
end

local function yeux(s: Scene, oui: boolean)
	for _, p in s.astres do
		if p.Name == "Regard" then
			p.Enabled = oui
		end
	end
end

local ETAPES: { { quand: number, faire: (Scene) -> () } } = {
	{
		quand = 0,
		faire = function(s)
			s.pistes.ouvre:Play(0.05)
		end,
	},
	{
		quand = PAUME,
		faire = function(s)
			allumer(s, false, false)
		end,
	},
	{
		quand = PAUME + 0.35, -- il est passé sous terre
		faire = function(s)
			yeux(s, false)
		end,
	},
	{
		quand = RETOUR + 0.35, -- il est revenu à sa taille
		faire = function(s)
			yeux(s, true)
		end,
	},
	{
		quand = SURGIT,
		faire = function(s)
			allumer(s, true, false)
		end,
	},
	{
		quand = BOUCLE - 0.05,
		faire = function(s)
			s.pistes.garde:Play(0.05)
			s.pistes.ouvre:Stop(0.05)
		end,
	},
	{
		quand = DEPART,
		faire = function(s)
			s.pistes.coupe:Play(0.1)
			s.pistes.garde:Stop(0.1)
		end,
	},
	{
		quand = RETOUR + 0.6,
		faire = function(s)
			allumer(s, true, true)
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

-- Pour le contrôle (relever_emote.luau) : pièces visibles, supports suivis par les effets, couleur des silhouettes.
function Emote.releve(s: Scene): ({ Instance }, { [string]: CFrame }, string?)
	local suivis = {}
	for nom, p in s.supports do
		suivis[nom] = p.CFrame
	end
	local h = s.silhouettes[1]
	return s.spectre:GetChildren(), suivis, if h.Enabled then h.FillColor:ToHex() else nil
end

Emote.DOSSIER = "EmoteSpectre"
Emote.REPERES = {
	Sol = Vector3.new(0, SOL, 0),
	Paume = Vector3.new(0.35, SOL, -0.9),
	Portail = PORTAIL,
	PortailJ = PORTAIL_J,
	Fente = FENTE,
	Corps = Vector3.zero,
}
for _, nom in
	{
		"Fourreau",
		"FourreauJ",
		"Dos",
		"Tete",
		"Gueule",
		"OeilD",
		"OeilG",
		"EpauleD",
		"EpauleG",
		"MainD",
		"MainG",
		"MainJ",
		"Lame",
		"LameJ",
		"Tour1",
		"Tour2",
		"Tour3",
		"Tour4",
		"Tour5",
	}
do
	Emote.REPERES[nom] = Vector3.zero
end

return Emote
