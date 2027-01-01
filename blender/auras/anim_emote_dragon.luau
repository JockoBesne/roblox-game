--!strict
-- Emote du Dragon de jade : le petit dragon de l'aura plonge dans le bassin, une carpe géante en jaillit, franchit la Porte
-- du Dragon au-dessus du joueur et en ressort dragon géant. Il descend en spirale autour de lui, replonge, puis sort sous
-- ses pieds et le soulève sur sa tête, la perle dans la main.
-- Aperçu dans la map (Studio en édition) ; en jeu, un module client reprendra les mêmes temps.
-- Poses : emote_dragon_poses.py. Effets : fiches/L2_emote.json. Objets : dragon.py.
-- Repère : centre du corps debout (3 studs au-dessus du sol), l'arrière vers +Z.
local HttpService = game:GetService("HttpService")
local RunService = game:GetService("RunService")

local Dragon = require(script.Parent.anim_dragon)

local Emote = {}

local PAUSE = 1.5 -- debout avant de commencer
local PLONGE = 0.1 -- le petit dragon plonge, tête la première
local CARPE, PORTE = 1.35, 2.2 -- la carpe jaillit ; elle franchit la porte
local MONTEE = 4.4 -- la tête du dragon arrive sous les pieds
local BOUCLE, DEPART = 5.9, 11 -- début de la boucle sur la tête, début de la descente
local POSE = DEPART + 1.1 -- de retour au sol
local RETOUR, DUREE = 12.3, 14 -- le petit dragon ressort ; durée d'un tour d'aperçu
local ECHELLE, VITE = 2.6, 17 -- taille et vitesse (studs/s) du dragon géant
local SOL = -3
local CENTRE_PORTE = Vector3.new(0, 6.2, -0.9)
local TETE = 1.28 * ECHELLE
local APPUI = Vector3.new(0, 0.33, -0.1) * TETE -- où les pieds se posent sur la tête

local function doux(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

-- ------------------------------------------------------------ trajet en spirale, de la porte jusqu'au bassin
local PAS = 260
local spirale, longueurs: { number } = {} :: { Vector3 }, {}
for k = 0, PAS do
	local u = k / PAS
	local a = math.pi + 2 * math.pi * 1.6 * u
	local r = if u < 0.45 then 0.9 + 2.9 * math.sin(u / 0.45 * math.pi / 2) else 3.8 - 2.1 * doux((u - 0.45) / 0.55)
	local y = CENTRE_PORTE.Y + 0.9 * math.sin(math.pi * math.min(1, u / 0.3)) - 10.6 * doux((u - 0.1) / 0.9)
	spirale[k + 1] = Vector3.new(r * math.sin(a), y, r * math.cos(a))
	longueurs[k + 1] = if k == 0 then 0 else longueurs[k] + (spirale[k + 1] - spirale[k]).Magnitude
end

-- Point à la longueur s d'une ligne brisée ; hors de la ligne, on continue tout droit.
local function lieu(points: { Vector3 }, sommes: { number }, s: number): Vector3
	local n = #points
	local bas, haut = 1, n
	while haut - bas > 1 do
		local m = (bas + haut) // 2
		if sommes[m] <= s then
			bas = m
		else
			haut = m
		end
	end
	return points[bas] + (points[haut] - points[bas]) * ((s - sommes[bas]) / (sommes[haut] - sommes[bas]))
end

local plongee = spirale[1] -- où il entre dans l'eau
for _, p in spirale do
	if p.Y > SOL then
		plongee = p
	end
end

local function dosSpirale(p: Vector3, avant: Vector3): Vector3
	local raide = math.abs(avant.Y)
	return Vector3.yAxis * (1 - raide) + Vector3.new(p.X, 0, p.Z).Unit * (raide + 0.1)
end

-- ------------------------------------------------------------ le cou, du bassin jusqu'à la tête
local function dosCou(): Vector3
	return Vector3.new(0, 0.7, 0.7)
end

local function cou(tete: CFrame, e: number): ((number) -> Vector3, number)
	local k = math.clamp((tete.Y - SOL) / 5.9, 0, 1)
	local balance = math.cos(math.pi / 2 * (e - BOUCLE))
	local nuque = tete * CFrame.new(0, 0, 0.12 * ECHELLE)
	local p0 = nuque.Position
	local p1 = p0 + nuque:VectorToWorldSpace(Vector3.new(-1.3 * k * balance, -0.35 * k, 2.9 * k + 0.4))
	local p2 = Vector3.new(2.3 * k * balance, SOL + 0.3 * (tete.Y - SOL), 2.2 * k + 0.5)
	local p3 = Vector3.new(0, SOL - 1.6, 0.5)
	local points, sommes: { number } = {} :: { Vector3 }, {}
	for i = 0, 24 do
		local t = i / 24
		local q = 1 - t
		points[i + 1] = p0 * q ^ 3 + p1 * 3 * q * q * t + p2 * 3 * q * t * t + p3 * t ^ 3
		sommes[i + 1] = if i == 0 then 0 else sommes[i] + (points[i + 1] - points[i]).Magnitude
	end
	return function(d: number): Vector3
		return if d < 0 then p0 + nuque.LookVector * -d else lieu(points, sommes, d)
	end,
		sommes[25]
end

-- ------------------------------------------------------------ la carpe
local PLI = 0.32 * 3.2 -- longueur de la pièce du milieu
local function carpe(e: number): (Dragon.Pieces, number)
	local u = (e - CARPE) / (PORTE - CARPE)
	if u < 0 or u > 1 then
		return {}, 1
	end
	local function place(q: number): Vector3
		local y = -4.6 + (CENTRE_PORTE.Y + 4.6) * (1 - (1 - 0.86 * q) ^ 2) / (1 - 0.14 ^ 2)
		return Vector3.new(2.4 * (1 - q), y, -1.9 + q)
	end
	local p, avant = place(u), (place(u + 0.02) - place(u - 0.02)).Unit
	local droite = avant:Cross(Vector3.new(0.7, 0.7, 0)).Unit
	local vrille = CFrame.Angles(0, 0, 0.5 * math.sin(u * 5))
	local corps = CFrame.fromMatrix(p, droite, droite:Cross(avant), -avant) * vrille
	local w, k = 2 * math.pi * 3.2 * e, 1.2 * (1 - 0.85 * doux((u - 0.9) / 0.1))
	local milieu = corps * CFrame.Angles(0, -0.12 * math.sin(w - 0.6), 0)
	return {
		KoiTete = corps * CFrame.Angles(0, 0.14 * math.sin(w), 0),
		KoiCorps = milieu,
		KoiQueue = milieu * CFrame.new(0, 0, PLI * k) * CFrame.Angles(0, 0.55 * math.sin(w - 1.5), 0),
	},
		k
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
	dragon: Model,
	koi: Model,
	perle: BasePart,
	supports: { [string]: BasePart },
	effets: { Effet },
	porte: { [string]: { ParticleEmitter } }, -- effets de l'aura accrochés à la perle et à la queue
	pistes: { [string]: AnimationTrack },
	animateur: Animator,
	sousPieds: CFrame,
	e: number,
}

-- Prépare la scène autour d'un personnage R15 qui porte l'aura et le dossier EmoteDragon (supports et effets de la fiche).
function Emote.monter(rig: Model): Scene
	local dossier = rig:FindFirstChild("EmoteDragon") :: Instance
	for _, nom in { "Dragon", "Koi" } do
		local vieux = dossier:FindFirstChild(nom)
		if vieux then
			vieux:Destroy()
		end
	end
	local racine = rig:FindFirstChild("HumanoidRootPart") :: BasePart
	local humanoide = rig:FindFirstChildOfClass("Humanoid") :: Humanoid
	local dragon, koi, peau = Dragon.fabriquer(), Instance.new("Model"), Dragon.habiller()
	koi.Name = "Koi"
	for _, nom in { "KoiTete", "KoiCorps", "KoiQueue" } do
		local p = Dragon.piece(nom, nom, Vector3.one, peau)
		p.Transparency = 1
		p.Parent = koi
		for _, q in p:GetChildren() do
			q.Archivable = false
		end
	end
	dragon.Parent, koi.Parent = dossier, dossier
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
	local porte: { [string]: { ParticleEmitter } } = { Perle = {}, Queue = {} }
	for _, a in racine:GetChildren() do
		local nom, fx = a:GetAttribute("Porte"), a:FindFirstChildOfClass("ParticleEmitter")
		if nom and fx then
			table.insert(porte[nom :: string], fx)
		end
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
		dossier = dossier,
		dragon = dragon,
		koi = koi,
		perle = dragon:FindFirstChild("Perle") :: BasePart,
		supports = supports,
		effets = effets,
		porte = porte,
		pistes = {
			appelle = piste("DragonAppelle", false),
			tete = piste("DragonTete", true),
			descend = piste("DragonDescend", false),
		},
		animateur = animateur,
		sousPieds = CFrame.new(0, -humanoide.HipHeight - racine.Size.Y / 2 - SOL, 0),
		e = -PAUSE,
	}
end

-- La tête sort de l'eau et vient toucher les pieds : on lit la pose du moment, donc rien ne glisse jamais.
local function sousLesPieds(rig: Model, centre: CFrame, e: number): CFrame
	local function semelle(nom: string): Vector3
		local p = rig:FindFirstChild(nom) :: BasePart
		return centre:PointToObjectSpace((p.CFrame * CFrame.new(0, -p.Size.Y / 2, 0)).Position)
	end
	local g, d = semelle("LeftFoot"), semelle("RightFoot")
	local cote = Vector3.new(1, math.clamp((d.Y - g.Y) / math.max(0.4, d.X - g.X), -0.3, 0.3), 0)
	local cadre = CFrame.fromMatrix((g + d) / 2, cote.Unit, Vector3.new(-cote.Y, 1, 0).Unit)
	local fond = 4.2 * (1 - doux((e - MONTEE) / 0.35)) + 4.6 * doux((e - POSE) / 0.4)
	return CFrame.new(0, -fond, 0) * cadre * CFrame.Angles(-0.1, 0, 0) * CFrame.new(-APPUI)
end

-- Tout ce qui n'est pas le personnage, à l'instant e (e < 0 : pas commencée).
function Emote.image(s: Scene, e: number, horloge: number)
	local centre = s.racine.CFrame * s.sousPieds
	local pieces: Dragon.Pieces, suivis: { [string]: Vector3 }, echelle = {}, {}, 1
	if e < PORTE or e >= RETOUR then
		-- le dragon de l'aura : il plonge, la queue suit la tête ; à la fin il ressort de la même façon
		local fin = e >= RETOUR
		pieces, suivis = Dragon.pose(horloge % 1000, function(d: number, p: Vector3): Vector3
			local x = doux((e - (if fin then RETOUR else PLONGE) - (d + 2.6) / 16) / 0.55)
			local w = if fin then 1 - x else x
			return Vector3.new(p.X * (1 - 0.45 * w), p.Y - 7.5 * w, p.Z * (1 - 0.45 * w))
		end)
	else
		echelle = ECHELLE
		local tete = sousLesPieds(s.rig, centre, e)
		local surTete = e >= MONTEE and e < POSE + 0.45
		local pointCou, longueurCou = cou(tete, e)
		local avance = VITE * (e - PORTE)
		local function pointSpirale(d: number): Vector3
			local onde = 0.2 * math.sin(2 * math.pi * (d / 9 - 0.9 * e))
			return lieu(spirale, longueurs, avance - d) + Vector3.new(0, onde * math.clamp((avance - d) / 4, 0, 1), 0)
		end
		pieces = Dragon.articuler(function(d: number)
			if surTete and d < longueurCou then
				return pointCou, dosCou
			elseif avance - d > 0 and avance - d < longueurs[PAS + 1] then
				return pointSpirale, dosSpirale
			end
			return nil, nil
		end, ECHELLE, e)
		if surTete then
			pieces.Tete = tete
		end
		local bout = avance - (Dragon.LONGUEUR + 1) * ECHELLE
		if bout > 0 then
			suivis.Queue = lieu(spirale, longueurs, bout)
		end
		s.supports.Gueule.CFrame = centre * tete * CFrame.new(0, -0.12 * TETE, -0.75 * TETE)
	end
	for nom, c in pieces do -- sous l'eau : caché, même au-dessus d'un sol transparent
		if c.Y < SOL - 0.9 * echelle then
			pieces[nom] = nil
		end
	end
	Dragon.montrer(s.dragon, centre, pieces, echelle)
	local koi, taille = carpe(e)
	Dragon.montrer(s.koi, centre, koi, taille)
	if koi.KoiCorps then
		s.supports.Carpe.CFrame = centre * koi.KoiCorps
	end
	-- la perle : avec le petit dragon, puis de la porte à la main du joueur, puis rendue au bassin
	local main = s.rig:FindFirstChild("RightHand") :: BasePart
	local paume = centre:PointToObjectSpace(main.Position) + Vector3.new(0, 0.85 + 0.07 * math.sin(3 * e), 0)
	local p, gros = suivis.Perle, 0.44
	if e >= PORTE + 0.05 and e < DEPART + 0.75 then
		gros = 0.62
		local u = doux((e - PORTE - 0.05) / 0.95)
		p = CENTRE_PORTE:Lerp(paume, u) + Vector3.new(0, 0, -1.6 * math.sin(math.pi * u))
		if e > DEPART + 0.2 then
			u = (e - DEPART - 0.2) / 0.55
			p = paume:Lerp(Vector3.new(0, SOL - 0.4, -1.4), u)
				+ Vector3.new(0, 1.6 * math.sin(math.pi * u), -math.sin(math.pi * u))
		end
	end
	local vue = p ~= nil and p.Y > SOL - 0.2
	s.perle.Transparency = if vue then 0 else 1
	if p then
		suivis.Perle = p
		s.perle.Size = Vector3.one * gros
		s.perle.CFrame = centre * CFrame.new(p)
	end
	local queue = suivis.Queue
	for nom, liste in s.porte do
		local actif = if nom == "Perle" then vue else queue ~= nil and queue.Y > SOL
		for _, fx in liste do
			fx.Enabled = actif
		end
	end
	Dragon.suivre(s.racine, centre, suivis)
end

local ETAPES: { { quand: number, faire: (Scene) -> () } } = {
	{
		quand = 0,
		faire = function(s)
			s.pistes.appelle:Play(0.15)
		end,
	},
	{
		quand = BOUCLE - 0.05,
		faire = function(s)
			s.pistes.tete:Play(0.05)
			s.pistes.appelle:Stop(0.05)
		end,
	},
	{
		quand = DEPART,
		faire = function(s)
			s.pistes.descend:Play(0.1)
			s.pistes.tete:Stop(0.1)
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
		Emote.avancer(s, math.min(dt, 0.1), os.clock())
		rig:SetAttribute("Temps", s.e)
	end)
	return s
end

-- Où les pieds touchent la tête du dragon géant (pour le contrôle).
function Emote.appui(s: Scene): Vector3
	local tete = s.dragon:FindFirstChild("Tete") :: BasePart
	return tete.CFrame * (APPUI - (tete:GetAttribute("Centre") :: Vector3) * ECHELLE)
end

Emote.TEMPS = { montee = MONTEE, pose = POSE }
Emote.REPERES = {
	Porte = CENTRE_PORTE,
	Plongee = Vector3.new(plongee.X, SOL, plongee.Z),
	Bassin = Vector3.new(0, SOL, 0),
	Carpe = Vector3.zero,
	Gueule = Vector3.zero,
}

-- Pour le contrôle (relever_emote.luau) : pièces visibles, supports suivis par les effets.
function Emote.releve(s: Scene): ({ Instance }, { [string]: CFrame }, string?)
	local pieces, suivis = s.dragon:GetChildren(), { Perle = s.perle.CFrame }
	for _, p in s.koi:GetChildren() do
		table.insert(pieces, p)
	end
	for nom, p in s.supports do
		suivis[nom] = p.CFrame
	end
	for _, a in s.racine:GetChildren() do
		if a:IsA("Attachment") and a:GetAttribute("Porte") == "Queue" then
			suivis.Queue = a.WorldCFrame
		end
	end
	return pieces, suivis, nil
end

return Emote
