--!strict
-- Jade Dragon (légendaire). Sur le joueur : un petit dragon nage sans fin autour de lui en chassant sa perle de feu.
-- Emote : il plonge dans le bassin, une carpe géante en jaillit, franchit la Porte du Dragon au-dessus du joueur et en ressort
-- dragon géant. Il descend en spirale autour de lui, replonge, puis sort sous ses pieds et le soulève sur sa tête, la perle dans
-- la main. Mêmes temps que l'animation (art/auras/emotes.py) et que les effets du modèle (attribut Quand).

local Kit = require(script.Parent.Kit)

local JadeDragon = {}

local smooth = Kit.smooth

-- ------------------------------------------------------------------ le dragon
local ANNEAUX, PAS, VITESSE = 30, 0.40, 4.2 -- anneaux du corps, longueur d'un anneau, studs/s
local LONGUEUR = ANNEAUX * PAS
local PATTES = { { 2.5, -1 }, { 2.5, 1 }, { 7.4, -1 }, { 7.4, 1 } } -- distance derrière la tête, côté
local TOUR = 720 -- points de la table du trajet
local PERLE = 0.44 -- studs

type Cadres = { [string]: CFrame }
type Point = (number) -> Vector3 -- place à la distance d derrière la tête
type Dos = (Vector3, Vector3) -> Vector3 -- sens du dos à une place donnée, connaissant l'avant

-- Ligne brisée, et la longueur parcourue à chacun de ses points.
type Ligne = { points: { Vector3 }, sommes: { number } }
local function ligne(n: number, place: (number) -> Vector3): Ligne
	local points: { Vector3 }, sommes: { number } = {}, {}
	for k = 0, n do
		points[k + 1] = place(k / n)
		sommes[k + 1] = if k == 0 then 0 else sommes[k] + (points[k + 1] - points[k]).Magnitude
	end
	return { points = points, sommes = sommes }
end

-- Point à la longueur s ; hors de la ligne, on continue tout droit.
local function lieu(l: Ligne, s: number): Vector3
	local points, sommes = l.points, l.sommes
	local bas, haut = 1, #points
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

-- Deux tours autour du corps : dans le dos à hauteur des épaules, puis derrière les genoux.
local ronde = ligne(TOUR, function(k)
	local a = 4 * math.pi * k
	local c = math.cos(a / 2)
	return Vector3.new((2.6 + 0.12 * c) * math.sin(a), -0.12 + 1.5 * c, (1.8 + 0.1 * c) * math.cos(a))
end)

-- À la distance d derrière la tête, avec l'ondulation de la nage.
local function nage(t: number, d: number): Vector3
	local p = lieu(ronde, (VITESSE * t - d) % ronde.sommes[TOUR + 1])
	local f, e = 2 * math.pi * (d / 3.4 - 0.9 * t), math.min(1, 0.25 + math.abs(d) / 3)
	return p + Vector3.new(0, 0.17 * e * math.sin(f), 0) + Vector3.new(p.X, 0, p.Z).Unit * (0.10 * e * math.cos(f))
end

local function rayon(s: number): number
	if s < 0.35 then
		return 0.21 + 0.085 * math.sin(math.pi * math.min(1, s / 0.7))
	end
	local q = (s - 0.35) / 0.65
	return 0.295 * (1 - q ^ 1.5) + 0.06 * q
end

local function cadre(point: Point, dos: Dos, d: number, l: number): CFrame
	local p = point(d)
	local avant = (point(d - l) - point(d + l)).Unit
	local droite = avant:Cross(dos(p, avant)).Unit
	return CFrame.fromMatrix(p, droite, droite:Cross(avant), -avant)
end

-- Cadre de chaque pièce quand le corps suit un trajet. `choix(d)` donne le trajet de la pièce placée à la distance d,
-- ou rien si elle est cachée ; `e` : échelle du dragon ; `t` : horloge des pattes.
local function articuler(choix: (number) -> (Point?, Dos?), e: number, t: number): Cadres
	local o: Cadres = {}
	local function poser(nom: string, d: number, l: number): CFrame?
		local point, dos = choix(d * e)
		if point and dos then
			local c = cadre(point, dos, d * e, l * e)
			o[nom] = c
			return c
		end
		return nil
	end
	poser("Tete", -0.12, 0.3)
	poser("Queue", LONGUEUR + 0.02, 0.2)
	for k = 1, ANNEAUX do
		poser("Corps" .. k, (k - 0.5) * PAS, 0.2)
	end
	for i, q in PATTES do
		local d, s = q[1], q[2]
		local r, a = rayon(d / LONGUEUR) * e, 0.35 * math.sin(2 * math.pi * (d / 3.4 - 0.9 * t) + (s + 1) * 1.2)
		local c = poser("Patte" .. i, d, 0.2)
		if c then
			o["Patte" .. i] = c * CFrame.new(s * r * 0.75, -r * 0.35, 0) * CFrame.Angles(a, 0, 0)
		end
	end
	return o
end

-- Le dragon de l'aura : cadre de chaque pièce, plus les deux points suivis par des particules, Perle et Queue.
-- `corriger(d, p)` déplace chaque point du trajet (l'emote s'en sert pour le faire plonger).
local function nager(t: number, corriger: ((number, Vector3) -> Vector3)?): (Cadres, { [string]: Vector3 })
	local function place(d: number): Vector3
		local p = nage(t, d)
		return if corriger then corriger(d, p) else p
	end
	local function dos(p: Vector3): Vector3
		return Vector3.new(p.X * 0.12, 0.9, p.Z * 0.12)
	end
	local o = articuler(function()
		return place, dos
	end, 1, t)
	return o, { Perle = place(-2.6), Queue = place(LONGUEUR + 1) }
end

function JadeDragon.wear(worn: Kit.Worn): (now: number, dt: number) -> ()
	local dragon, perle = Kit.read(worn.model), worn.model:FindFirstChild("Perle") :: BasePart
	return function(now)
		local centre = worn.root.CFrame * CFrame.new(0, 3 - worn.humanoid.HipHeight - worn.root.Size.Y / 2, 0)
		local cadres, suivis = nager(now)
		Kit.place(dragon, centre, function(nom)
			return cadres[nom], nil
		end)
		perle.Size = Vector3.one * PERLE -- l'entraînement change l'échelle du personnage et de ce qu'il porte
		perle.CFrame = centre * CFrame.new(suivis.Perle)
		Kit.carry(worn.points, centre, suivis)
	end
end

-- ------------------------------------------------------------------ l'emote
local PLONGE = 0.1 -- le petit dragon plonge, tête la première
local CARPE, PORTE = 1.35, 2.2 -- la carpe jaillit ; elle franchit la porte
local MONTEE = 4.4 -- la tête du dragon arrive sous les pieds
local BOUCLE, DEPART = 5.9, 11 -- début du balancement sur la tête, début de la descente
local POSE = DEPART + 1.1 -- de retour au sol
local RETOUR = 12.3 -- le petit dragon ressort
local ECHELLE, VITE = 2.6, 17 -- taille et vitesse (studs/s) du dragon géant
local SOL = -3
local CENTRE_PORTE = Vector3.new(0, 6.2, -0.9)
local TETE = 1.28 * ECHELLE
local APPUI = Vector3.new(0, 0.33, -0.1) * TETE -- où les pieds se posent sur la tête

-- Trajet en spirale, de la porte jusqu'au bassin.
local spirale = ligne(260, function(u)
	local a = math.pi + 2 * math.pi * 1.6 * u
	local r = if u < 0.45 then 0.9 + 2.9 * math.sin(u / 0.45 * math.pi / 2) else 3.8 - 2.1 * smooth((u - 0.45) / 0.55)
	local y = CENTRE_PORTE.Y + 0.9 * math.sin(math.pi * math.min(1, u / 0.3)) - 10.6 * smooth((u - 0.1) / 0.9)
	return Vector3.new(r * math.sin(a), y, r * math.cos(a))
end)
local FIN_SPIRALE = spirale.sommes[#spirale.sommes]

local plongee = spirale.points[1] -- où il entre dans l'eau
for _, p in spirale.points do
	if p.Y > SOL then
		plongee = p
	end
end

local function dosSpirale(p: Vector3, avant: Vector3): Vector3
	local raide = math.abs(avant.Y)
	return Vector3.yAxis * (1 - raide) + Vector3.new(p.X, 0, p.Z).Unit * (raide + 0.1)
end

local function dosCou(): Vector3
	return Vector3.new(0, 0.7, 0.7)
end

-- Le cou, du bassin jusqu'à la tête, et sa longueur.
local function cou(tete: CFrame, e: number): (Point, number)
	local k = math.clamp((tete.Y - SOL) / 5.9, 0, 1)
	local balance = math.cos(math.pi / 2 * (e - BOUCLE))
	local nuque = tete * CFrame.new(0, 0, 0.12 * ECHELLE)
	local p0 = nuque.Position
	local p1 = p0 + nuque:VectorToWorldSpace(Vector3.new(-1.3 * k * balance, -0.35 * k, 2.9 * k + 0.4))
	local p2 = Vector3.new(2.3 * k * balance, SOL + 0.3 * (tete.Y - SOL), 2.2 * k + 0.5)
	local p3 = Vector3.new(0, SOL - 1.6, 0.5)
	local l = ligne(24, function(t)
		local q = 1 - t
		return p0 * q ^ 3 + p1 * 3 * q * q * t + p2 * 3 * q * t * t + p3 * t ^ 3
	end)
	return function(d)
		return if d < 0 then p0 + nuque.LookVector * -d else lieu(l, d)
	end, l.sommes[25]
end

-- La carpe : ses trois pièces et leur échelle.
local PLI = 0.32 * 3.2 -- longueur de la pièce du milieu
local function carpe(e: number): (Cadres, number)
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
	local w, k = 2 * math.pi * 3.2 * e, 1.2 * (1 - 0.85 * smooth((u - 0.9) / 0.1))
	local milieu = corps * CFrame.Angles(0, -0.12 * math.sin(w - 0.6), 0)
	return {
		KoiTete = corps * CFrame.Angles(0, 0.14 * math.sin(w), 0),
		KoiCorps = milieu,
		KoiQueue = milieu * CFrame.new(0, 0, PLI * k) * CFrame.Angles(0, 0.55 * math.sin(w - 1.5), 0),
	},
		k
end

-- La tête sort de l'eau et vient toucher les pieds : on lit la pose du moment, donc rien ne glisse jamais.
local function sousLesPieds(gauche: BasePart, droit: BasePart, centre: CFrame, e: number): CFrame
	local function semelle(pied: BasePart): Vector3
		return centre:PointToObjectSpace((pied.CFrame * CFrame.new(0, -pied.Size.Y / 2, 0)).Position)
	end
	local g, d = semelle(gauche), semelle(droit)
	local cote = Vector3.new(1, math.clamp((d.Y - g.Y) / math.max(0.4, d.X - g.X), -0.3, 0.3), 0)
	local appui = CFrame.fromMatrix((g + d) / 2, cote.Unit, Vector3.new(-cote.Y, 1, 0).Unit)
	local fond = 4.2 * (1 - smooth((e - MONTEE) / 0.35)) + 4.6 * smooth((e - POSE) / 0.4)
	return CFrame.new(0, -fond, 0) * appui * CFrame.Angles(-0.1, 0, 0) * CFrame.new(-APPUI)
end

function JadeDragon.emote(stage: Kit.Stage, worns: { [Model]: Kit.Worn }): ((e: number) -> (), () -> ())
	local supports = stage.folder :: any
	local modele = Kit.copy("JadeDragon", "Dragon")
	modele.Parent = stage.folder
	local dragon, koi = Kit.read(modele), Kit.read(supports.Koi)
	local perle = modele:FindFirstChild("Perle") :: BasePart
	local character = stage.character
	local gauche = character:FindFirstChild("LeftFoot") :: BasePart?
	local droit = character:FindFirstChild("RightFoot") :: BasePart?
	local main = character:FindFirstChild("RightHand") :: BasePart?
	local premiere = stage.root.CFrame * CFrame.new(0, stage.ground, 0)
	supports.Porte.CFrame = premiere * CFrame.new(CENTRE_PORTE)
	supports.Plongee.CFrame = premiere * CFrame.new(plongee.X, SOL, plongee.Z)
	supports.Bassin.CFrame = premiere * CFrame.new(0, SOL, 0)
	local function allumer(worn: Kit.Worn, perleVue: boolean, queueVue: boolean) -- effets de l'aura accrochés au dragon
		for _, point in worn.points do
			local porte = point:GetAttribute("Porte")
			local fx = if porte then point:FindFirstChildOfClass("ParticleEmitter") else nil
			if fx then
				fx.Enabled = if porte == "Perle" then perleVue else queueVue
			end
		end
	end
	return function(e)
		if not (gauche and droit and main) then
			return
		end
		local centre = stage.root.CFrame * CFrame.new(0, stage.ground, 0)
		local cadres: Cadres, suivis: { [string]: Vector3 }, echelle = {}, {}, 1
		if e < PORTE or e >= RETOUR then
			-- le dragon de l'aura : il plonge, la queue suit la tête ; à la fin il ressort de la même façon
			local fin = e >= RETOUR
			cadres, suivis = nager(os.clock(), function(d, p)
				local x = smooth((e - (if fin then RETOUR else PLONGE) - (d + 2.6) / 16) / 0.55)
				local w = if fin then 1 - x else x
				return Vector3.new(p.X * (1 - 0.45 * w), p.Y - 7.5 * w, p.Z * (1 - 0.45 * w))
			end)
		else
			echelle = ECHELLE
			local tete = sousLesPieds(gauche, droit, centre, e)
			local surTete = e >= MONTEE and e < POSE + 0.45
			local pointCou, longueurCou = cou(tete, e)
			local avance = VITE * (e - PORTE)
			local function pointSpirale(d: number): Vector3
				local onde = 0.2 * math.sin(2 * math.pi * (d / 9 - 0.9 * e))
				return lieu(spirale, avance - d) + Vector3.new(0, onde * math.clamp((avance - d) / 4, 0, 1), 0)
			end
			cadres = articuler(function(d)
				if surTete and d < longueurCou then
					return pointCou, dosCou
				elseif avance - d > 0 and avance - d < FIN_SPIRALE then
					return pointSpirale, dosSpirale
				end
				return nil, nil
			end, ECHELLE, e)
			if surTete then
				cadres.Tete = tete
			end
			local bout = avance - (LONGUEUR + 1) * ECHELLE
			if bout > 0 then
				suivis.Queue = lieu(spirale, bout)
			end
			supports.Gueule.CFrame = centre * tete * CFrame.new(0, -0.12 * TETE, -0.75 * TETE)
		end
		Kit.place(dragon, centre, function(nom)
			local c = cadres[nom] -- sous l'eau : caché, même au-dessus d'un sol transparent
			return if c and c.Y >= SOL - 0.9 * echelle then c else nil, Vector3.one * echelle
		end)
		local poisson, taille = carpe(e)
		Kit.place(koi, centre, function(nom)
			return poisson[nom], Vector3.one * taille
		end)
		if poisson.KoiCorps then
			supports.Carpe.CFrame = centre * poisson.KoiCorps
		end
		-- la perle : avec le petit dragon, puis de la porte à la main du joueur, puis rendue au bassin
		local paume = centre:PointToObjectSpace(main.Position) + Vector3.new(0, 0.85 + 0.07 * math.sin(3 * e), 0)
		local p: Vector3?, gros = suivis.Perle, PERLE
		if e >= PORTE + 0.05 and e < DEPART + 0.75 then
			gros = 0.62
			local u = smooth((e - PORTE - 0.05) / 0.95)
			p = CENTRE_PORTE:Lerp(paume, u) + Vector3.new(0, 0, -1.6 * math.sin(math.pi * u))
			if e > DEPART + 0.2 then
				u = (e - DEPART - 0.2) / 0.55
				p = paume:Lerp(Vector3.new(0, SOL - 0.4, -1.4), u)
					+ Vector3.new(0, 1.6 * math.sin(math.pi * u), -math.sin(math.pi * u))
			end
		end
		local perleVue = p ~= nil and p.Y > SOL - 0.2
		perle.Transparency = if perleVue then 0 else 1
		if p then
			suivis.Perle = p
			perle.Size = Vector3.one * gros
			perle.CFrame = centre * CFrame.new(p)
		end
		local worn = worns[character]
		if worn then
			worn.hidden = true
			local queue: Vector3? = suivis.Queue
			allumer(worn, perleVue, queue ~= nil and queue.Y > SOL)
			Kit.carry(worn.points, centre, suivis)
		end
	end, function()
		local worn = worns[character]
		if worn then
			worn.hidden = false
			allumer(worn, true, true)
		end
	end
end

return JadeDragon
