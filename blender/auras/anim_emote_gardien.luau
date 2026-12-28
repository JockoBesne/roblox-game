--!strict
-- Emote de l'aura légendaire « Le Gardien recollé ». Il serre les poings, le gardien surgit, géant, et roue de coups le vide : l'air se fêle
-- comme une vitre, puis vole en éclats. Tout reste suspendu ; il ferme le poing, les morceaux se ressoudent en une épée colossale que
-- le géant plante au sol. Bras croisés, il attend. Puis il tranche l'air, la lame se brise et le gardien rentre dans l'aura.
-- Aperçu dans la map (Studio en édition) ; en jeu, un module client reprendra les mêmes temps.
-- Poses et effets : emote_gardien_poses.py (qui vérifie que les temps sont les mêmes ici). Gardien et épée : gardien.py.
-- Repère : centre du corps debout (3 studs au-dessus du sol), l'arrière vers +Z.
local HttpService = game:GetService("HttpService")
local RunService = game:GetService("RunService")

local Gardien = require(script.Parent.anim_gardien)

local Emote = {}

local PAUSE = 1.5 -- debout avant de commencer
local SURGIT = 0.85 -- il se redresse d'un coup, le gardien surgit
local RAFALE = 1.7 -- le géant frappe le vide
local BRISE = 3.45 -- dernier coup : l'air vole en éclats
local POING = 4.95 -- il ferme le poing, l'épée se ressoude
local PLANTE = 6.25 -- le géant la plante dans le sol
local BOUCLE = 7.0 -- bras croisés
local DEPART = 12.0 -- il décroise les bras
local TRANCHE = 13.0 -- d'un geste, ils tranchent l'air
local RETOUR = 13.5 -- il reprend sa place dans l'aura
local DUREE = 15.3 -- durée d'un tour d'aperçu
local SOL = -3
local GRAND = 2.0 -- échelle du géant
local EPAISSE = Vector3.new(1.35, 1, 1.35) -- l'épée, plus large que son modèle
local DEBOUT = CFrame.new(0, 5.0, 2.5)
local VITRE = Vector3.new(0, 4.1, -2.2) -- là où l'air se fêle
local PLANTEE = CFrame.new(3.6, 4.75, 0.9) * CFrame.Angles(0, 0.25, 0.05)
local BLANC, NOIR, ROSE = Color3.fromHex("fff4fa"), Color3.fromHex("0a0620"), Color3.fromHex("ff3a96")

local sin, angles = math.sin, CFrame.Angles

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
	gardien: Model,
	supports: { [string]: BasePart },
	effets: { Effet },
	astres: { ParticleEmitter }, -- couches de l'aura cachées pendant l'emote
	silhouette: Highlight,
	pistes: { [string]: AnimationTrack },
	animateur: Animator,
	sousPieds: CFrame,
	e: number,
}

-- Prépare la scène autour d'un personnage R15 qui porte l'aura et le dossier EmoteGardien (supports et effets de la fiche).
function Emote.monter(rig: Model): Scene
	local dossier = rig:FindFirstChild("EmoteGardien") :: Instance
	for _, nom in { "Gardien", "Silhouette" } do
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
	local gardien = Gardien.fabriquer(true)
	gardien.Parent = dossier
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
		gardien = gardien,
		supports = supports,
		effets = effets,
		astres = astres,
		silhouette = silhouette,
		pistes = {
			brise = piste("GardienBrise", false),
			garde = piste("GardienGarde", true),
			tranche = piste("GardienTranche", false),
		},
		animateur = animateur,
		sousPieds = CFrame.new(0, -humanoide.HipHeight - racine.Size.Y / 2 - SOL, 0),
		e = -PAUSE,
	}
end

-- ------------------------------------------------------------ gestes du géant
local function geste(
	corps: CFrame,
	droit: Vector3,
	gauche: Vector3,
	casse: number,
	loin: number,
	vitrail: number
): Gardien.Geste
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

local function entre(a: Gardien.Geste, b: Gardien.Geste, u: number): Gardien.Geste
	if u <= 0 then
		return a
	elseif u == 1 then
		return b
	end
	return {
		corps = a.corps:Lerp(b.corps, u),
		echelle = mele(a.echelle, b.echelle, u),
		droit = a.droit:Lerp(b.droit, u),
		gauche = a.gauche:Lerp(b.gauche, u),
		casse = mele(a.casse, b.casse, u),
		loin = mele(a.loin, b.loin, u),
		vitrail = mele(a.vitrail, b.vitrail, u),
	}
end

-- Il surgit, penché sur lui, bras écartés : une menace.
local function surgit(t: number, e: number): Gardien.Geste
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
local function rafale(t: number, e: number): Gardien.Geste
	local function coup(s: number): Vector3
		local x = (e - RAFALE) * 5 + (if s < 0 then 0.5 else 0)
		local n = math.floor(x)
		x -= n
		local k = if x < 0.28 then vite(x / 0.28) else 1 - doux((x - 0.28) / 0.72)
		local cible = Vector3.new(s * 0.38 + 0.42 * sin(12.9 * n + s), -0.05 + 0.42 * sin(7.7 * n + 2 * s), -1.62)
		return Vector3.new(s * 1.55, 0.05, 0.45):Lerp(cible, k)
	end
	local x = (e - RAFALE) * 5
	return geste(
		CFrame.new(0.04 * sin(61 * t), 4.35, 1.5) * angles(-0.24, 0.24 * sin(2 * math.pi * x), 0),
		coup(1),
		coup(-1),
		0,
		0.06,
		1.1
	)
end

-- Le dernier coup, bras armé loin derrière puis tendu, tout le corps derrière.
local function arme(): Gardien.Geste
	return geste(
		CFrame.new(0.3, 4.6, 2.3) * angles(0.05, -0.75, 0),
		Vector3.new(1.75, 0.35, 1.1),
		Vector3.new(-0.9, 0.1, -1.2),
		0,
		0,
		1
	)
end
local function percute(t: number, e: number): Gardien.Geste
	local u, tremble = sec((e - BRISE) / 0.35), 0.07 * math.exp(-(e - BRISE) * 5)
	return geste(
		CFrame.new(tremble * sin(71 * t), 4.35 + tremble * sin(59 * t), 1.2 - 0.02 * (e - BRISE))
			* angles(-0.26, 0.55, 0),
		Vector3.new(0.45, 0.10, -1.60),
		Vector3.new(-1.65, -0.45, 0.55),
		0.75 * u,
		1.3 * u + 0.04 * sin(2 * t),
		1.1
	)
end

-- Il tient l'épée ; `epee` : place de la poignée.
local function tient(t: number, epee: CFrame, leve: number): Gardien.Geste
	local corps = DEBOUT
		* CFrame.new(0, 0.10 * sin(1.5 * t), -0.1)
		* angles(-0.14 + 0.02 * sin(1.9 * t) + 0.18 * leve, 0.10 * leve - 0.10, 0)
	return geste(
		corps,
		corps:PointToObjectSpace(epee.Position) / GRAND,
		Vector3.new(-2.05, -0.78 + 0.04 * sin(1.7 * t), -0.30),
		0,
		0.05 + 0.02 * sin(2 * t),
		1.1 + 0.5 * (1 - leve)
	)
end

-- Le grand coup d'épée, de gauche à droite, au-dessus du joueur. u : 0 armé, 1 fini. Rend aussi la place de l'épée.
local function tranche(u: number): (Gardien.Geste, CFrame)
	local corps = CFrame.new(0, 4.9 - 0.3 * sin(math.pi * u), 2.0) * angles(-0.12, mele(0.95, -0.85, u), 0)
	local droit = Vector3.new(-0.25, -0.05, -0.90):Lerp(Vector3.new(2.25, -0.10, -0.75), u)
		+ Vector3.new(0, 0, -0.55 * sin(math.pi * u))
	local a = math.rad(mele(-140, 125, u))
	local rayon = Vector3.new(sin(a), 0.06, -math.cos(a)).Unit
	local travers = Vector3.new(math.cos(a), 0, sin(a))
	return geste(corps, droit, Vector3.new(-2.0, -0.35, 0.35), 0, 0.05, 1.6),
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
		return haut:Lerp(brandie(math.pi + 0.5), doux((e - PLANTE + 0.42) / 0.26))
	elseif e < PLANTE then
		local u = vite((e - PLANTE + 0.16) / 0.16)
		local lieu = brandie(0).Position:Lerp(PLANTEE.Position, u)
		return CFrame.new(lieu) * angles(mele(math.pi + 0.5, 0, u), 0.25 * u, 0.05 * u)
	end
	local tremble = 0.07 * math.exp(-(e - PLANTE) * 7)
	return PLANTEE * angles(0, 0, tremble * sin(60 * (e - PLANTE)))
end

local function jouer(e: number, t: number): (Gardien.Geste, CFrame)
	local aura = Gardien.geste(t)
	if e < SURGIT - 0.05 or e >= RETOUR + 0.95 then
		return aura, PLANTEE
	elseif e < RAFALE then
		return entre(
			entre(aura, surgit(t, e), ressort((e - SURGIT + 0.05) / 0.35)),
			rafale(t, e),
			doux((e - RAFALE + 0.25) / 0.25)
		),
			PLANTEE
	elseif e < BRISE - 0.42 then
		return rafale(t, e), PLANTEE
	elseif e < BRISE - 0.12 then
		return entre(rafale(t, BRISE - 0.42), arme(), sec((e - BRISE + 0.42) / 0.26)), PLANTEE
	elseif e < BRISE then
		return entre(arme(), percute(t, BRISE), vite((e - BRISE + 0.12) / 0.12)), PLANTEE
	elseif e < DEPART + 0.25 then
		local epee = epeeA(e, t)
		local leve = 1 - doux((e - PLANTE + 0.16) / 0.3)
		return entre(percute(t, e), tient(t, epee, leve), doux((e - POING + 0.45) / 0.4)), epee
	elseif e < TRANCHE - 0.10 then
		local u = doux((e - DEPART - 0.25) / (TRANCHE - DEPART - 0.45))
		local g, epee = tranche(0)
		local ici = PLANTEE:Lerp(epee, u) + Vector3.new(0, 1.6 * sin(math.pi * u), 0)
		local pris = tient(t, ici, 0)
		pris.corps = pris.corps:Lerp(g.corps, u)
		pris.droit = pris.corps:PointToObjectSpace(ici.Position) / GRAND
		pris.gauche = pris.gauche:Lerp(g.gauche, u)
		return pris, ici
	end
	local g, epee = tranche(sec((e - TRANCHE + 0.10) / 0.30))
	return entre(g, aura, doux((e - RETOUR) / 0.8)), epee
end

-- Les six morceaux : éparpillés autour de lui après le choc, happés un à un quand le poing se ferme, brisés après le grand coup.
local function morceau(i: number, e: number, t: number, epee: CFrame): (CFrame, number)
	local cote = i * 1.05 + 0.4
	local flotte = CFrame.new(
		4.4 * math.cos(cote) * (if i % 2 == 0 then 1 else 0.86),
		2.6 + 2.5 * sin(cote * 1.7) + 0.10 * sin(1.3 * t + i),
		-0.9 + 1.5 * sin(cote * 2.3)
	) * angles(1.3 * i + 0.25 * t, 0.8 * i, 0.9 * i + 0.18 * t)
	local c = Gardien.centre(Gardien.EPEE[i]) * EPAISSE
	local place = epee * CFrame.new(c)
	if e < POING + 0.12 * i then
		return CFrame.new(VITRE)
			:Lerp(flotte, sec((e - BRISE) / 0.5))
			:Lerp(place, vite((e - POING - 0.12 * i + 0.22) / 0.22)),
			1
	elseif e < TRANCHE + 0.22 then
		return place, 1
	end
	local u = e - TRANCHE - 0.22
	local vole = place.Rotation * Vector3.new(1.5 * sin(5 * i), -1.2, 2.2 * math.cos(3 * i))
	return place * angles(2.4 * u * sin(i), 3 * u, 0) + vole * (sec(u / 0.6) * 1.6) + Vector3.new(0, -2.5 * u * u, 0),
		1 - doux((u - 0.25) / 0.45)
end

-- Tout ce qui n'est pas le personnage, à l'instant e (e < 0 : pas commencée).
function Emote.image(s: Scene, e: number, horloge: number)
	local centre = s.racine.CFrame * s.sousPieds
	local function lieu(nom: string): Vector3
		return centre:PointToObjectSpace((s.rig:FindFirstChild(nom) :: BasePart).Position)
	end
	local g, epee = jouer(e, horloge)
	local suivis = Gardien.placer(s.gardien, s.racine, centre, horloge, if e < 0 then nil else g)
	suivis.MainD, suivis.Corps = lieu("RightHand"), lieu("UpperTorso")
	suivis.Lame = epee * Vector3.new(0, -4.2, 0)
	suivis.Garde = epee.Position
	for i, nom in Gardien.EPEE do
		local p = s.gardien:FindFirstChild(nom) :: BasePart
		local vu = e >= BRISE and e < TRANCHE + 0.9
		p.Transparency = if vu then 0 else 1
		if vu then
			local cadre, taille = morceau(i, e, horloge, epee)
			p.Size = (p:GetAttribute("Taille") :: Vector3) * EPAISSE * math.max(taille, 0.02)
			p.CFrame = centre * cadre
		end
	end
	for nom, p in suivis do
		s.supports[nom].CFrame = centre * CFrame.new(p)
	end
	-- images d'impact : lui en blanc, puis en noir, détouré de rose
	local choc = if e >= TRANCHE then TRANCHE else BRISE
	s.silhouette.Enabled = e >= choc and e < choc + 0.24
	s.silhouette.FillColor = if e < choc + 0.09 then BLANC else NOIR
end

local ETAPES: { { quand: number, faire: (Scene) -> () } } = {
	{
		quand = 0,
		faire = function(s)
			s.pistes.brise:Play(0.05)
		end,
	},
	{
		quand = 0.50,
		faire = function(s) -- le cercle de l'aura laisse la place à la grande rosace du sol
			for _, p in s.astres do
				p.Enabled = false
				p:Clear()
			end
		end,
	},
	{
		quand = BOUCLE - 0.05,
		faire = function(s)
			s.pistes.garde:Play(0.05)
			s.pistes.brise:Stop(0.05)
		end,
	},
	{
		quand = DEPART,
		faire = function(s)
			s.pistes.tranche:Play(0.1)
			s.pistes.garde:Stop(0.1)
		end,
	},
	{
		quand = RETOUR + 0.7,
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

-- Pour le contrôle (relever_emote.luau) : pièces visibles, supports suivis par les effets, couleur de la silhouette.
function Emote.releve(s: Scene): ({ Instance }, { [string]: CFrame }, string?)
	local suivis = {}
	for nom, p in s.supports do
		suivis[nom] = p.CFrame
	end
	return s.gardien:GetChildren(), suivis, if s.silhouette.Enabled then s.silhouette.FillColor:ToHex() else nil
end

Emote.DOSSIER = "EmoteGardien"
Emote.REPERES = {
	Sol = Vector3.new(0, SOL, 0),
	Corps = Vector3.zero,
	MainD = Vector3.zero,
	PoingD = Vector3.zero,
	PoingG = Vector3.zero,
	Vitre = VITRE,
	Pointe = Vector3.new(PLANTEE.X, SOL, PLANTEE.Z + 0.3),
	Lame = Vector3.zero,
	Garde = Vector3.zero,
	Rosace = Vector3.zero,
}

return Emote
