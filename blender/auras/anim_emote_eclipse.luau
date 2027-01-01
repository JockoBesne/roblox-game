--!strict
-- Emote de l'aura mythique « Éclipse ». Il fait lever un soleil rouge dans son dos, y pousse la lune du bout du bras et ferme le
-- poing : noir complet, une case de manga. Il s'abat : le sol se fend, douze lames géantes en jaillissent. Il s'élève alors
-- devant l'éclipse, les lames en couronne, puis la prend dans sa main et l'écrase.
-- Aperçu dans la map (Studio en édition) ; en jeu, un module client reprendra les mêmes temps.
-- Poses et effets : emote_eclipse_poses.py (qui vérifie que les temps sont les mêmes ici). Lames : eclipse.py.
-- Repère : centre du corps debout (3 studs au-dessus du sol), l'arrière vers +Z.
local HttpService = game:GetService("HttpService")
local RunService = game:GetService("RunService")

local Eclipse = require(script.Parent.anim_eclipse)

local Emote = {}

local PAUSE = 1.5 -- debout avant de commencer
local LEVER = 0.15 -- le soleil se lève, les lames s'envolent
local PASSE = 1.35 -- la lune entre devant le soleil
local TOTALITE = 3.35 -- noir complet : case de manga
local CHUTE = 3.72 -- il s'abat
local COUP = 4.02 -- le poing touche le sol, les lames jaillissent
local RELEVE = 4.85 -- les lames s'arrachent du sol et rejoignent l'éclipse
local BOUCLE = 6.05 -- début du vol devant l'éclipse
local DEPART = 11.05 -- l'éclipse descend dans sa main
local ECRASE = 11.95 -- il ferme le poing
local RETOUR = 12.45 -- l'aura repousse
local DUREE = 14.2 -- durée d'un tour d'aperçu
local SOL = -3
local HAUT, VOL = Vector3.new(0, 3.6, 0), Vector3.new(0, 2.6, 0) -- place de l'éclipse : pendant le passage, puis pendant le vol
local DOS = Vector3.new(0, 0, 1.2) -- la couronne de lames, un peu derrière
local GRAND, LARGE = 1.5, 3.55 -- échelle et rayon de la grande couronne
local CERCLE, PIQUE = 3.3, 1.95 -- lames plantées : distance du joueur, échelle
local ENCRE, BLANC = Color3.fromHex("050103"), Color3.fromHex("fff6f2")

local function doux(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

-- Dépasse un peu la cible, puis revient.
local function ressort(x: number): number
	x = math.clamp(x, 0, 1)
	local q = x - 1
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
	lames: Model,
	plumes: Model, -- les ailes de l'aura
	supports: { [string]: BasePart },
	effets: { Effet },
	astres: { ParticleEmitter }, -- couches de l'aura cachées pendant l'emote
	silhouette: Highlight,
	pistes: { [string]: AnimationTrack },
	animateur: Animator,
	sousPieds: CFrame,
	e: number,
}

-- Prépare la scène autour d'un personnage R15 qui porte l'aura et le dossier EmoteEclipse (supports et effets de la fiche).
function Emote.monter(rig: Model): Scene
	local dossier = rig:FindFirstChild("EmoteEclipse") :: Instance
	for _, nom in { "Lame", "Plume", "Lames", "Silhouette" } do
		local vieux = dossier:FindFirstChild(nom)
		if vieux then
			vieux:Destroy()
		end
	end
	local racine = rig:FindFirstChild("HumanoidRootPart") :: BasePart
	local humanoide = rig:FindFirstChildOfClass("Humanoid") :: Humanoid
	local lames, plumes = Eclipse.fabriquer("Lame"), Eclipse.fabriquer("Plume")
	lames.Parent, plumes.Parent = dossier, dossier
	local supports: { [string]: BasePart } = {}
	for _, p in dossier:GetChildren() do
		if p:IsA("BasePart") then
			supports[p.Name] = p
		end
	end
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
	local cache = { Lune = true, Rayons = true, Diamant = true, Foudre = true, SolFendu = true }
	for _, p in rig:GetDescendants() do
		if p:IsA("ParticleEmitter") and not p:IsDescendantOf(dossier) and cache[p.Name] then
			p.Enabled = true
			table.insert(astres, p)
		end
	end
	-- la case de manga : le personnage en noir, détouré de rouge
	local silhouette = Instance.new("Highlight")
	silhouette.Name, silhouette.Enabled = "Silhouette", false
	silhouette.FillTransparency = 0
	silhouette.OutlineColor, silhouette.OutlineTransparency = Color3.fromHex("ff2024"), 0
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
		lames = lames,
		plumes = plumes,
		supports = supports,
		effets = effets,
		astres = astres,
		silhouette = silhouette,
		pistes = {
			leve = piste("EclipseLeve", false),
			flotte = piste("EclipseFlotte", true),
			ecrase = piste("EclipseEcrase", false),
		},
		animateur = animateur,
		sousPieds = CFrame.new(0, -humanoide.HipHeight - racine.Size.Y / 2 - SOL, 0),
		e = -PAUSE,
	}
end

-- ------------------------------------------------------------ les lames
-- Lame plantée : elles forment un cercle autour de lui, penchées vers l'extérieur. `sort` : 0 sous terre, 1 dressée.
local function plantee(i: number, sort: number): Eclipse.Lame
	local a = 2 * math.pi * (i - 0.5) / Eclipse.LAMES
	local dehors, taille = Vector3.new(math.sin(a), 0, math.cos(a)), Eclipse.longueur(i) * PIQUE
	local y = (Vector3.yAxis + dehors * 0.62).Unit
	local x = Vector3.yAxis:Cross(dehors)
	local base = dehors * CERCLE + Vector3.new(0, SOL, 0) - y * (0.3 + (taille + 0.2) * (1 - sort))
	return { cadre = CFrame.fromMatrix(base, x, y), taille = taille }
end

local function lames(e: number, horloge: number, ciel: Vector3): { Eclipse.Lame }
	-- la grande couronne : elle s'envole en se refermant, s'ouvre avec la lune, claque à la totalité
	local u = doux((e - LEVER) / 1.2)
	local fin = doux((e - DEPART - 0.15) / 0.68)
	local plie = 1.3 * doux((e - 0.5) / 0.8)
		- 0.5 * doux((e - PASSE) / (TOTALITE - PASSE))
		- 0.8 * ressort((e - TOTALITE) / 0.16)
	local o = Eclipse.couronne({
		centre = Eclipse.CENTRE:Lerp(ciel + DOS * (1 - fin), u),
		rayon = mele(Eclipse.RAYON, LARGE, u) * (1 - fin),
		angle = 9 * horloge + 150 * u + 10 * math.max(0, e - LEVER) + 260 * fin * fin,
		taille = mele(1, GRAND, u) * (1 - fin),
		plie = plie + 1.1 * fin,
		souffle = horloge,
	})
	if e < CHUTE - 0.1 or e > RELEVE + 1.3 then
		return o
	end
	for i, l in o do
		local rang = (i * 5) % Eclipse.LAMES -- elles ne partent pas toutes en même temps
		if e < COUP then
			-- elles se retournent et plongent dans le sol, la pointe la première
			local v = math.clamp((e - (CHUTE - 0.1) - 0.008 * rang) / 0.3, 0, 1)
			local p = plantee(i, 1)
			local vise = Vector3.new(p.cadre.X, SOL, p.cadre.Z)
			local bas = CFrame.fromMatrix(
				vise + Vector3.new(0, 0.2 - 3.4 * doux((v - 0.6) / 0.4), 0),
				p.cadre.RightVector,
				-Vector3.yAxis
			)
			local tourne = l.cadre.Rotation:Lerp(bas.Rotation, doux(v * 1.8))
			o[i] = {
				cadre = CFrame.new(l.cadre.Position:Lerp(bas.Position, v * v)) * tourne,
				taille = if v >= 1 then 0 else l.taille,
			}
		else
			local p = plantee(i, ressort((e - COUP - 0.012 * rang) / 0.17))
			local v = doux((e - RELEVE - 0.03 * rang) / 0.85)
			if v > 0 then -- elles s'arrachent, montent et reprennent leur place dans la couronne
				local arc = Vector3.new(0, 1.4 * math.sin(math.pi * v), 0)
				o[i] = {
					cadre = CFrame.new(p.cadre.Position:Lerp(l.cadre.Position, v) + arc)
						* p.cadre.Rotation:Lerp(l.cadre.Rotation, v),
					taille = mele(p.taille, l.taille, v),
				}
			else
				o[i] = p
			end
		end
	end
	return o
end

-- Tout ce qui n'est pas le personnage, à l'instant e (e < 0 : pas commencée).
function Emote.image(s: Scene, e: number, horloge: number)
	local centre = s.racine.CFrame * s.sousPieds
	local main = s.rig:FindFirstChild("RightHand") :: BasePart
	local torse = s.rig:FindFirstChild("UpperTorso") :: BasePart
	local paume = centre:PointToObjectSpace(main.Position)
	-- le soleil monte de sous le sol ; pendant le vol l'éclipse descend derrière le joueur ; à la fin elle vient dans sa main
	local ciel = HAUT:Lerp(VOL, doux((e - RELEVE) / (BOUCLE - RELEVE)))
		- Vector3.new(0, 9.5 * (1 - doux((e - LEVER) / 1.35)), 0)
	ciel = ciel:Lerp(paume + Vector3.new(0, 0.55, -0.1), doux((e - DEPART - 0.15) / 0.63))
	local reste = 1 - doux((e - PASSE) / (TOTALITE - PASSE))
	s.supports.Ciel.CFrame = centre * CFrame.new(ciel)
	s.supports.Lune.CFrame = centre * CFrame.new(ciel + Vector3.new(7.6 * reste, 2.4 * reste * reste, 0))
	s.supports.Poing.CFrame = centre * CFrame.new(paume)
	s.supports.Corps.CFrame = centre * CFrame.new(centre:PointToObjectSpace(torse.Position))
	-- les ailes s'envolent et deviennent la couronne ; à la fin elles rejaillissent
	local ronde, ailes =
		lames(e, horloge, ciel), Eclipse.pose(horloge, if e < RETOUR then 1 else ressort((e - RETOUR) / 0.6))
	local v = if e < RETOUR then doux((e - LEVER) / 0.55) else 0
	for i, l in ailes do
		l.cadre = l.cadre:Lerp(ronde[i].cadre, v)
		l.taille *= 1 - v
		ronde[i].taille *= v
	end
	Eclipse.montrer(s.lames, centre, ronde)
	Eclipse.montrer(s.plumes, centre, ailes)
	-- images d'impact : lui en blanc, puis en noir, toujours détouré de rouge
	local clair = (e >= TOTALITE and e < TOTALITE + 0.1) or (e >= COUP and e < COUP + 0.08)
	s.silhouette.Enabled = clair or (e >= TOTALITE and e < TOTALITE + 0.32)
	s.silhouette.FillColor = if clair then BLANC else ENCRE
end

local ETAPES: { { quand: number, faire: (Scene) -> () } } = {
	{
		quand = 0,
		faire = function(s)
			s.pistes.leve:Play(0.1)
		end,
	},
	{
		quand = LEVER,
		faire = function(s) -- la petite lune de l'aura laisse la place à la grande
			for _, p in s.astres do
				p.Enabled = false
				p:Clear()
			end
		end,
	},
	{
		quand = BOUCLE - 0.05,
		faire = function(s)
			s.pistes.flotte:Play(0.05)
			s.pistes.leve:Stop(0.05)
		end,
	},
	{
		quand = DEPART,
		faire = function(s)
			s.pistes.ecrase:Play(0.1)
			s.pistes.flotte:Stop(0.1)
		end,
	},
	{
		quand = RETOUR + 0.15,
		faire = function(s)
			for _, p in s.astres do
				p.Enabled = true
				if p.Name ~= "Diamant" and p.Name ~= "Foudre" then
					p:Emit(1)
				end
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

-- Pour le contrôle (relever_emote.luau) : pièces visibles, supports suivis par les effets.
function Emote.releve(s: Scene): ({ Instance }, { [string]: CFrame }, string?)
	local suivis = {}
	for nom, p in s.supports do
		suivis[nom] = p.CFrame
	end
	local pieces = s.lames:GetChildren()
	for _, p in s.plumes:GetChildren() do
		table.insert(pieces, p)
	end
	return pieces, suivis, if s.silhouette.Enabled then s.silhouette.FillColor:ToHex() else nil
end

Emote.DOSSIER = "EmoteEclipse"
Emote.REPERES = {
	Sol = Vector3.new(0, SOL, 0),
	Aura = Vector3.new(0, 1.2, 0),
	Ciel = HAUT,
	Lune = HAUT,
	Poing = Vector3.zero,
	Corps = Vector3.zero,
}

return Emote
