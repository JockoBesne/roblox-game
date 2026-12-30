--!strict
-- Emote de la King's Aura : la main de justice apparaît dans la main droite, un coup au sol fait sortir le trône,
-- le roi s'y installe et toise tout le monde. Aperçu dans la map (Studio en édition) ; en jeu, un module client reprendra
-- les mêmes temps. Animations : fiches/emote_roi_*.json. Objets : trone.py.
local AssetService = game:GetService("AssetService")
local RunService = game:GetService("RunService")

local Cape = require(script.Parent.anim_cape)

local Emote = {}

local V = "rbxasset://textures/vfx-preview/"
local VERSION = "_v7"
local IMAGES = { -- images de blender/auras/images, visibles sur ce PC seulement tant qu'elles ne sont pas publiées
	eclat = "b926736e-EclatDiamant1.png",
	brume = "ca7d643e-BrumeRare1.png",
	rayon = "a8b4e186-RayonRoyal1.png",
	sceau = "33885f81-CercleRoyal1.png",
}
local MARCHE = 0.8 -- hauteur du trône où posent les pieds
local JUSTICE, COUP, SORTIE = 0.35, 1.0, 0.75 -- apparition de la main de justice, coup au sol, durée de sortie du trône
local ASSIS, DEPART, DUREE = 3.6, 11.5, 13.5 -- début de la boucle assise, début du départ, durée d'un tour d'aperçu
local PAUSE = 1.5 -- debout avant de commencer

type Piece = { centre: Vector3, couleur: string, matiere: Enum.Material, reflet: number? }
local METAL, LISSE, TISSU, NEON =
	Enum.Material.Metal, Enum.Material.SmoothPlastic, Enum.Material.Fabric, Enum.Material.Neon
local PIECES: { [string]: { [string]: Piece } } = {
	Trone = {
		Gold = { centre = Vector3.new(0, 4.439, -0.35), couleur = "e0a22c", matiere = METAL },
		Dark = { centre = Vector3.new(0, 4.0561, -0.35), couleur = "1d0c12", matiere = LISSE, reflet = 0.06 },
		Velvet = { centre = Vector3.new(0, 2.429, -0.8487), couleur = "8c0a1c", matiere = TISSU },
		Ember = { centre = Vector3.new(0, 4.0994, -0.25), couleur = "e8101f", matiere = NEON },
		Ruby = { centre = Vector3.new(0, 4.6933, 0.494), couleur = "b00a22", matiere = LISSE, reflet = 0.2 },
	},
	Justice = {
		Gold = { centre = Vector3.new(-0.0477, 0.145, 0), couleur = "f0b436", matiere = METAL },
		Dark = { centre = Vector3.zero, couleur = "4a0812", matiere = TISSU },
		Ruby = { centre = Vector3.new(0, 1.72, 0), couleur = "e8101f", matiere = NEON },
	},
	Couronne = {
		Gold = { centre = Vector3.new(0, 0.0483, 0), couleur = "f0b436", matiere = METAL },
		Dark = { centre = Vector3.new(0, 0.0138, 0), couleur = "2a0a10", matiere = LISSE, reflet = 0.06 },
		Ember = { centre = Vector3.new(0, 0.0552, 0), couleur = "f0061a", matiere = NEON },
	},
}

local function fabriquer(nom: string): Model
	local modele = Instance.new("Model")
	modele.Name = nom
	for couleur, q in PIECES[nom] do
		local p = AssetService:CreateMeshPartAsync(Content.fromUri(V .. nom .. couleur .. VERSION .. ".mesh"))
		p.Name = couleur
		p.Color, p.Material, p.Reflectance = Color3.fromHex(q.couleur), q.matiere, q.reflet or 0
		p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery = true, false, false, false
		p.CastShadow = couleur == "Dark"
		p:SetAttribute("Centre", q.centre)
		p:SetAttribute("Taille", p.MeshSize)
		p.Parent = modele
	end
	return modele
end

-- Place un objet à l'échelle voulue depuis son origine ; à presque zéro, il disparaît.
local function placer(modele: Model, cadre: CFrame, echelle: Vector3)
	local visible = echelle.Y > 0.02
	for _, p in modele:GetChildren() do
		if p:IsA("MeshPart") then
			p.Transparency = if visible then 0 else 1
			if visible then
				local taille = (p:GetAttribute("Taille") :: Vector3) * echelle
				if (p.Size - taille).Magnitude > 1e-3 then
					p.Size = taille
				end
				p.CFrame = cadre * CFrame.new((p:GetAttribute("Centre") :: Vector3) * echelle)
			end
		end
	end
end

-- La couronne flotte `hauteur` au-dessus du centre de `porteur` (la tête, ou le socle de la map) : toujours à plat et bien
-- centrée, même quand la tête penche ; elle tourne lentement sur elle-même. À relancer après chaque ouverture de Studio.
function Emote.couronne(porteur: BasePart, hauteur: number): Model
	local vieille = porteur:FindFirstChild("Couronne")
	if vieille then
		vieille:Destroy()
	end
	local modele = fabriquer("Couronne")
	modele.Parent = porteur
	local function poser()
		local tour = CFrame.Angles(0, math.rad(22.5 * (os.clock() % 16)), 0)
		placer(modele, CFrame.new(porteur.Position + Vector3.new(0, hauteur, 0)) * tour, Vector3.one)
	end
	poser()
	local lien: RBXScriptConnection
	lien = RunService.Heartbeat:Connect(function()
		if modele:IsDescendantOf(workspace) then
			poser()
		else
			lien:Disconnect()
		end
	end)
	return modele
end

-- Autres objets pour la même emote (version 2 : anim_couronne_roi.luau) ; sans eux, ceux d'origine.
export type Objets = { fabriquer: (string) -> Model, sceau: string, couleurs: { string } }

type Etincelles = {
	image: string,
	rate: number,
	vie: { number },
	taille: number,
	couleurs: { string },
	vitesse: { number },
	etal: number,
	acc: number?,
	frein: number?,
	boite: Vector3?,
	tourne: number?,
}
local OR = { "fff0b8", "ffab1e" }

local function particules(parent: Instance, nom: string, e: Etincelles): ParticleEmitter
	local p = Instance.new("ParticleEmitter")
	p.Name = nom
	p.Texture = V .. e.image
	p.Rate, p.Enabled = e.rate, false
	p.Lifetime = NumberRange.new(e.vie[1], e.vie[2])
	p.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.2, e.taille, e.taille * 0.35),
		NumberSequenceKeypoint.new(1, 0),
	})
	p.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.2),
		NumberSequenceKeypoint.new(0.45, 0),
		NumberSequenceKeypoint.new(0.6, 0.5), -- scintillement
		NumberSequenceKeypoint.new(0.75, 0),
		NumberSequenceKeypoint.new(1, 1),
	})
	p.Color = ColorSequence.new(Color3.fromHex(e.couleurs[1]), Color3.fromHex(e.couleurs[2]))
	p.Brightness, p.LightEmission, p.LightInfluence = 1.8, 1, 0
	p.Speed = NumberRange.new(e.vitesse[1], e.vitesse[2])
	p.SpreadAngle = Vector2.new(e.etal, e.etal)
	p.Acceleration = Vector3.new(0, e.acc or 0, 0)
	p.Drag = e.frein or 0
	p.RotSpeed = NumberRange.new(-(e.tourne or 0), e.tourne or 0)
	p.EmissionDirection = Enum.NormalId.Top
	p.LockedToPart = false
	p.Parent = parent
	return p
end

export type Scene = {
	rig: Model,
	racine: BasePart,
	main: BasePart,
	dossier: Folder,
	trone: Model,
	justice: Model,
	sol: BasePart,
	bout: BasePart,
	fx: { [string]: ParticleEmitter },
	pistes: { installe: AnimationTrack, trone: AnimationTrack },
	animateur: Animator,
	cape: { [string]: Attachment },
	decalage: CFrame,
	sousPieds: CFrame, -- le sol, vu de la racine
}

-- Prépare la scène autour d'un personnage R15 qui porte déjà l'aura.
function Emote.monter(rig: Model, objets: Objets?): Scene
	local vieux = rig:FindFirstChild("EmoteRoi")
	if vieux then
		vieux:Destroy()
	end
	local racine, main = rig:FindFirstChild("HumanoidRootPart") :: BasePart, rig:FindFirstChild("RightHand") :: BasePart
	local dossier = Instance.new("Folder")
	dossier.Name = "EmoteRoi"
	local function support(nom: string, taille: Vector3): BasePart
		local p = Instance.new("Part")
		p.Name, p.Size, p.Transparency = nom, taille, 1
		p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
		p.Parent = dossier
		return p
	end
	local sol, bout = support("Sol", Vector3.new(5.6, 0.2, 4.8)), support("Bout", Vector3.new(0.5, 1, 0.5))
	local humanoide = rig:FindFirstChildOfClass("Humanoid") :: Humanoid
	local sousPieds = CFrame.new(0, -humanoide.HipHeight - racine.Size.Y / 2, 0)
	sol.CFrame = racine.CFrame * sousPieds * CFrame.new(0, 0.1, 0.3)
	local eclat, brume, rayon, sceau =
		IMAGES.eclat, IMAGES.brume, IMAGES.rayon, if objets then objets.sceau else IMAGES.sceau
	local fx: { [string]: ParticleEmitter } = {}
	-- la main de justice : éclat d'or, puis quelques scintillements
	fx.Naissance = particules(bout, "Naissance", {
		image = eclat,
		rate = 0,
		vie = { 0.5, 1 },
		taille = 0.55,
		couleurs = OR,
		vitesse = { 2, 6 },
		etal = 180,
		frein = 4,
	})
	fx.Scintille = particules(bout, "Scintille", {
		image = eclat,
		rate = 5,
		vie = { 0.6, 1.1 },
		taille = 0.34,
		couleurs = OR,
		vitesse = { 0.2, 0.8 },
		etal = 180,
		acc = 0.6,
	})
	-- le coup au sol : poussière d'or qui file au ras du sol et sceau qui s'élargit
	fx.Poussiere = particules(sol, "Poussiere", {
		image = eclat,
		rate = 0,
		vie = { 0.6, 1.3 },
		taille = 0.5,
		couleurs = OR,
		vitesse = { 5, 13 },
		etal = 80,
		frein = 4.5,
		acc = -3,
	})
	local onde = particules(sol, "Onde", {
		image = sceau,
		rate = 0,
		vie = { 0.75, 0.75 },
		taille = 1,
		couleurs = if objets then objets.couleurs else { "ffe9a8", "ff9d1a" },
		vitesse = { 0.01, 0.01 },
		etal = 0,
		tourne = 40,
	})
	onde.Orientation = Enum.ParticleOrientation.VelocityPerpendicular
	onde.Shape, onde.ShapeInOut = Enum.ParticleEmitterShape.Box, Enum.ParticleEmitterShapeInOut.Outward
	onde.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.5),
		NumberSequenceKeypoint.new(0.35, 5.2),
		NumberSequenceKeypoint.new(1, 6.8),
	})
	onde.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.1),
		NumberSequenceKeypoint.new(0.4, 0.35),
		NumberSequenceKeypoint.new(1, 1),
	})
	local centre = Instance.new("Attachment") -- au centre, pas n'importe où dans la boîte
	centre.Name = "Centre"
	centre.Position = Vector3.new(0, 0.05, -0.3)
	centre.Parent = sol
	onde.Parent = centre
	fx.Onde = onde
	-- la sortie du trône : gerbe d'or et rayons ; ensuite, une pluie d'or lente autour de lui
	fx.Gerbe = particules(sol, "Gerbe", {
		image = eclat,
		rate = 110,
		vie = { 0.7, 1.5 },
		taille = 0.42,
		couleurs = OR,
		vitesse = { 6, 13 },
		etal = 12,
		frein = 1.6,
	})
	local rayons = particules(sol, "Rayons", {
		image = rayon,
		rate = 16,
		vie = { 0.5, 0.9 },
		taille = 5,
		couleurs = { "fff4cf", "ffb52e" },
		vitesse = { 0.01, 0.01 },
		etal = 0,
	})
	rayons.Orientation = Enum.ParticleOrientation.FacingCameraWorldUp
	rayons.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.3, 0.35),
		NumberSequenceKeypoint.new(1, 1),
	})
	rayons.Brightness = 1.2
	fx.Rayons = rayons
	fx.PluieOr = particules(sol, "PluieOr", {
		image = eclat,
		rate = 9,
		vie = { 2.2, 3.6 },
		taille = 0.3,
		couleurs = OR,
		vitesse = { 1, 2.2 },
		etal = 10,
		frein = 0.15,
	})
	local voile = particules(sol, "Voile", {
		image = brume,
		rate = 0,
		vie = { 0.6, 1 },
		taille = 3.4,
		couleurs = { "ffcf6a", "8a3a08" },
		vitesse = { 1, 4 },
		etal = 70,
		frein = 2,
	})
	voile.FlipbookLayout, voile.FlipbookMode = Enum.ParticleFlipbookLayout.Grid4x4, Enum.ParticleFlipbookMode.OneShot
	voile.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.15, 0.55),
		NumberSequenceKeypoint.new(1, 1),
	})
	voile.Brightness, voile.LightEmission, voile.Rotation = 1, 0.6, NumberRange.new(-180, 180)
	fx.Voile = voile
	local faire = if objets then objets.fabriquer else fabriquer
	local trone, justice = faire("Trone"), faire("Justice")
	trone.Parent, justice.Parent = dossier, dossier
	dossier.Parent = rig
	-- animations
	local animateur = humanoide:FindFirstChildOfClass("Animator") or Instance.new("Animator", humanoide)
	local function piste(nom: string, boucle: boolean): AnimationTrack
		local a = Instance.new("Animation")
		a.AnimationId = game:GetService("AnimationClipProvider")
			:RegisterAnimationClip(script.Parent:FindFirstChild(nom) :: AnimationClip)
		local t = animateur:LoadAnimation(a)
		t.Looped, t.Priority = boucle, Enum.AnimationPriority.Action
		return t
	end
	local cape: { [string]: Attachment } = {}
	for nom in Cape.pose(0, 0) do
		local a = rig:FindFirstChild(nom, true)
		if a and a:IsA("Attachment") then
			cape[nom] = a
		end
	end
	return {
		rig = rig,
		racine = racine,
		main = main,
		dossier = dossier,
		trone = trone,
		justice = justice,
		sol = sol,
		bout = bout,
		fx = fx,
		pistes = { installe = piste("RoiInstalle", false), trone = piste("RoiTrone", true) },
		animateur = animateur,
		cape = cape,
		decalage = CFrame.new(0, (rig:FindFirstChild("UpperTorso") :: BasePart).Size.Y / 2 - 1, 0), -- la cape part du haut du torse
		sousPieds = sousPieds,
	}
end

local function doux(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

local function rebond(x: number): number -- dépasse un peu puis se pose
	x = math.clamp(x, 0, 1) - 1
	return 1 + 2.4 * x * x * x + 1.4 * x * x
end

-- Objets et cape à l'instant e de l'emote (e < 0 : pas commencée), d'après la pose du moment.
function Emote.image(s: Scene, e: number, horloge: number)
	local base = s.racine.CFrame * s.sousPieds
	local fin = 1 - doux((e - DEPART) / 0.45)
	-- trône : il pousse du sol
	local h = if e < COUP then 0 else rebond((e - COUP) / SORTIE) * fin
	local l = 0.55 + 0.45 * math.min(1, h)
	placer(s.trone, base, Vector3.new(l, math.max(h, 0), l))
	-- main de justice : d'abord tenue droite, puis plantée au sol et penchée vers la main
	local poing = base:PointToObjectSpace((s.main.CFrame * CFrame.new(0, -0.16, 0)).Position)
	local plante = doux((e - COUP + 0.14) / 0.14)
	local monte = doux((e - COUP - 0.1) / 0.6)
	local pied = Vector3.new(2.1, 0, -1.5):Lerp(Vector3.new(1.78, MARCHE, -1.68), monte)
	local droit, penche = Vector3.yAxis, (poing - pied).Unit
	local axe = droit:Lerp(penche, plante).Unit
	local origine = poing:Lerp(pied + penche * 3.04, plante)
	local cadre = base * CFrame.fromMatrix(origine, axe:Cross(Vector3.zAxis).Unit, axe)
	local j = if e < JUSTICE then 0 else rebond((e - JUSTICE) / 0.3) * fin
	placer(s.justice, cadre, Vector3.new(math.min(j, 1), j, math.min(j, 1)))
	s.bout.CFrame = cadre * CFrame.new(0, 2.6, 0)
	-- cape : rangée contre le dos quand il est assis
	local assis = if e < 0 then 0 else doux((e - COUP + 0.1) / 0.3) * (1 - doux((e - DEPART - 0.1) / 0.7))
	for nom, c in Cape.pose(horloge % 1000, 0, assis) do
		local a = s.cape[nom]
		if a then
			Cape.placer(a, c, s.decalage)
		end
	end
end

-- Joue l'emote en boucle dans la map : à relancer après chaque ouverture de Studio.
function Emote.apercu(rig: Model, objets: Objets?): Scene
	local s = Emote.monter(rig, objets)
	local jeton = os.clock()
	s.rig:SetAttribute("Boucle", jeton)
	local e, vus = -PAUSE, {} :: { [string]: boolean }
	local function a(nom: string, quand: number, faire: () -> ())
		if e >= quand and not vus[nom] then
			vus[nom] = true
			faire()
		end
	end
	local fx, p = s.fx, s.pistes
	local lien: RBXScriptConnection
	lien = RunService.Heartbeat:Connect(function(dt: number)
		if not s.rig.Parent or s.rig:GetAttribute("Boucle") ~= jeton then
			lien:Disconnect()
			return
		end
		dt = math.min(dt, 0.1)
		e += dt
		a("Debut", 0, function()
			p.installe:Play(0.15)
		end)
		a("Justice", JUSTICE, function()
			fx.Naissance:Emit(26)
			fx.Scintille.Enabled = true
		end)
		a("Coup", COUP, function()
			fx.Onde:Emit(1)
			fx.Poussiere:Emit(34)
			fx.Voile:Emit(8)
			fx.Gerbe.Enabled, fx.Rayons.Enabled = true, true
		end)
		a("Sorti", COUP + SORTIE + 0.1, function()
			fx.Gerbe.Enabled, fx.Rayons.Enabled = false, false
			fx.PluieOr.Enabled = true
		end)
		a("Assis", ASSIS - 0.05, function()
			p.trone:Play(0.05)
			p.installe:Stop(0.05)
		end)
		a("Depart", DEPART, function()
			p.trone:Stop(0.45)
			fx.PluieOr.Enabled, fx.Scintille.Enabled = false, false
			fx.Poussiere:Emit(40)
			fx.Voile:Emit(8)
			fx.Naissance:Emit(14)
		end)
		if e >= DUREE then
			e, vus = -PAUSE, {}
		end
		s.animateur:StepAnimations(dt)
		s.rig:SetAttribute("Temps", e)
		Emote.image(s, e, os.clock())
	end)
	return s
end

return Emote
