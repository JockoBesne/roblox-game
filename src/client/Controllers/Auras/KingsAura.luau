--!strict
-- King's Aura (légendaire). Sur le joueur : une cape qui ondule et se soulève à la course (cinq pans, deux galons d'or et un
-- ourlet d'hermine, en rubans), une couronne qui flotte à plat au-dessus de la tête.
-- Emote : la main de justice apparaît dans sa main droite, un coup au sol fait sortir le trône, il s'y installe et toise tout
-- le monde. Mêmes temps que l'animation (art/auras/emotes.py) ; objets dans ReplicatedStorage.Assets.Cosmetics.

local Players = game:GetService("Players")

local Kit = require(script.Parent.Kit)

local KingsAura = {}

local smooth = Kit.smooth

-- ------------------------------------------------------------------ la cape
local PANS, LONG, OURLET = 5, 3.95, 0.1 -- ourlet : dernière part de la longueur
local SOL = -2.72 -- le tissu ne traverse pas le sol
local VITE = 33 -- studs/s : la cape vole à plein (un dash) ; à la course normale, un peu plus de la moitié
local CALME, PRESSE = 2.6, 3 -- vitesse des ondes à l'arrêt, et ce que la course ajoute

type Courbe = {
	p0: Vector3,
	p1: Vector3,
	p2: Vector3,
	p3: Vector3,
	y0: Vector3,
	y1: Vector3,
	l0: number,
	l1: number,
}

-- Courbe du tissu à la position u de sa largeur (-1 bord gauche, 1 bord droit). `phase` : horloge des ondes, qui avance plus vite
-- à la course ; `elan` de 0 à 1 : la cape se soulève ; `assis` de 0 à 1 : elle raccourcit et se colle au dos, devant le dossier.
local function fil(
	u: number,
	t: number,
	phase: number,
	elan: number,
	assis: number
): (Vector3, Vector3, Vector3, Vector3)
	local long, calme = LONG * (1 - 0.6 * assis), 1 - 0.9 * assis
	local rafale = 0.5 + 0.32 * math.sin(0.9 * t) + 0.18 * math.sin(2.1 * t + 1)
	local a = math.rad((20 + 20 * rafale + 34 * elan) * calme) -- angle d'envol
	local bas, dos = Vector3.new(0, -math.cos(a), math.sin(a)), Vector3.new(0, math.sin(a), math.cos(a))
	-- vague qui descend le long du tissu et file sur le côté
	local function onde(retard: number, force: number): number
		return calme
			* force
			* (math.sin(phase - retard + 0.9 * u) + 0.35 * math.sin(1.7 * phase - 1.6 * retard - 1.5 * u))
	end
	local cote = 0.3 * calme * math.sin(0.55 * phase - 1.4) -- la cape balance de gauche à droite
	local p0 = Vector3.new(1.05 * u, 1 - 0.1 * u * u, 0.56 - 0.12 * u * u)
	local p1 = p0 + bas * long * 0.3 + Vector3.new(0.12 * u, 0, 0) + dos * (0.18 * calme + onde(0.3, 0.06))
	local p2 = p0
		+ bas * long * 0.66
		+ Vector3.new(0.45 * u + cote * 0.6 + 0.1 * calme * math.sin(phase - 1 + 2 * u), 0, 0)
		+ dos * onde(1.5, 0.34)
	local p3 = p0
		+ bas * long
		+ Vector3.new(0.85 * u + cote * 1.5 + 0.18 * calme * math.sin(phase - 2.4 + 2 * u), 0, 0)
		+ dos * onde(2.9, 0.55)
	return p0, p1, p2, Vector3.new(p3.X, math.max(p3.Y, SOL), p3.Z)
end

local function coupe(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, k: number)
	local a, b, c = p0:Lerp(p1, k), p1:Lerp(p2, k), p2:Lerp(p3, k)
	local d, e = a:Lerp(b, k), b:Lerp(c, k)
	return a, d, d:Lerp(e, k), e, c
end

local function cape(t: number, phase: number, elan: number, assis: number): { [string]: Courbe }
	local sortie: { [string]: Courbe } = {}
	local function ruban(nom: string, u: number, l0: number, l1: number, de: number, a: number)
		local p0, p1, p2, p3 = fil(u, t, phase, elan, assis)
		local g0, _, _, g3 = fil(u - 0.05, t, phase, elan, assis)
		local d0, _, _, d3 = fil(u + 0.05, t, phase, elan, assis)
		local y0, y1 = (d0 - g0).Unit, (d3 - g3).Unit -- sens de la largeur : les pans voisins se touchent
		if a < 1 then
			local q1, q2, q3 = coupe(p0, p1, p2, p3, a)
			p1, p2, p3 = q1, q2, q3
		elseif de > 0 then
			local _, _, q0, q1, q2 = coupe(p0, p1, p2, p3, de)
			p0, p1, p2 = q0, q1, q2
			y0 = y1
		end
		sortie[nom] =
			{ p0 = p0, p1 = p1, p2 = p2, p3 = p3, y0 = y0, y1 = y1, l0 = l0 + (l1 - l0) * de, l1 = l0 + (l1 - l0) * a }
	end
	for i = 1, PANS do
		local u = (2 * i - 1) / PANS - 1
		ruban("Pan" .. i, u, 2.1 / PANS * 1.32, 3.8 / PANS * 1.32, 0, 1 - OURLET + 0.02)
		ruban("Ourlet" .. i, u, 2.1 / PANS * 1.32, 3.8 / PANS * 1.32, 1 - OURLET, 1)
	end
	ruban("Galon1", -1, 0.13, 0.2, 0, 1 - OURLET + 0.02)
	ruban("Galon2", 1, 0.13, 0.2, 0, 1 - OURLET + 0.02)
	return sortie
end

-- Pose un ruban : le point de fin est rangé dans le point de départ. `decalage` : le centre du corps, vu du torse.
local function tendre(depart: Attachment, c: Courbe, decalage: CFrame)
	local ruban, fin = depart:FindFirstChildOfClass("Beam"), depart:FindFirstChild("Fin") :: Attachment?
	if not (ruban and fin) then
		return
	end
	local x0, x1 = c.p1 - c.p0, c.p3 - c.p2
	local function repere(p: Vector3, x: Vector3, y: Vector3): CFrame
		local ux = x.Unit
		return CFrame.fromMatrix(p, ux, (y - ux * y:Dot(ux)).Unit)
	end
	local a = repere(c.p0, x0, c.y0)
	depart.CFrame = decalage * a
	fin.CFrame = a:Inverse() * repere(c.p3, x1, c.y1)
	ruban.CurveSize0, ruban.CurveSize1 = x0.Magnitude, x1.Magnitude
	ruban.Width0, ruban.Width1 = c.l0, c.l1
end

function KingsAura.wear(worn: Kit.Worn): (now: number, dt: number) -> ()
	local rubans: { [string]: Attachment } = {}
	local noms = cape(0, 0, 0, 0)
	for _, point in worn.points do
		if noms[point.Name] then
			rubans[point.Name] = point
		end
	end
	local couronne = Kit.read(worn.model)
	local owner = Players:GetPlayerFromCharacter(worn.character)
	local elan, phase = 0, 0
	return function(now, dt)
		local vitesse = (worn.root.AssemblyLinearVelocity * Vector3.new(1, 0, 1)).Magnitude
		elan += (math.min(vitesse / VITE, 1) - elan) * (1 - math.exp(-6 * dt))
		phase += (CALME + PRESSE * elan) * dt
		local decalage = CFrame.new(0, worn.torso.Size.Y / 2 - 1, 0) -- la cape part du haut du torse
		for nom, c in cape(now, phase, elan, worn.sit) do
			local ruban = rubans[nom]
			if ruban then
				tendre(ruban, c, decalage)
			end
		end
		-- Toujours à plat, même quand la tête penche. Le dernier survivant porte déjà la couronne de Controllers/Crown.
		local place = CFrame.new(worn.head.Position + Vector3.new(0, worn.head.Size.Y / 2 + 1.03, 0))
			* CFrame.Angles(0, math.rad(22.5 * now), 0)
		local libre = not (owner and owner:GetAttribute("Crown") == true)
		Kit.place(couronne, CFrame.identity, function()
			return if libre then place else nil
		end)
	end
end

-- ------------------------------------------------------------------ l'emote
local MARCHE = 0.8 -- hauteur du trône où posent les pieds
local JUSTICE, COUP, SORTIE = 0.35, 1.0, 0.75 -- apparition de la main de justice, coup au sol, durée de sortie du trône
local DEPART = 11.5 -- il se relève, tout rentre dans le sol

local function rebond(x: number): number -- dépasse un peu puis se pose
	local q = math.clamp(x, 0, 1) - 1
	return 1 + 2.4 * q * q * q + 1.4 * q * q
end

function KingsAura.emote(stage: Kit.Stage, worns: { [Model]: Kit.Worn }): ((e: number) -> (), () -> ())
	local dossier = stage.folder :: any
	local trone, justice = Kit.read(dossier.Trone), Kit.read(dossier.Justice)
	local sol, bout = dossier.Sol :: BasePart, dossier.Bout :: BasePart
	local main = stage.character:FindFirstChild("RightHand") :: BasePart?
	return function(e)
		if not main then
			return
		end
		local base = stage.root.CFrame * CFrame.new(0, stage.ground - 3, 0) -- le sol, sous ses pieds
		sol.CFrame = base * CFrame.new(0, 0.1, 0.3)
		local fin = 1 - smooth((e - DEPART) / 0.45)
		-- trône : il pousse du sol
		local h = if e < COUP then 0 else rebond((e - COUP) / SORTIE) * fin
		local l = 0.55 + 0.45 * math.min(1, h)
		Kit.place(trone, base, function()
			return if h > 0.02 then CFrame.identity else nil, Vector3.new(l, h, l)
		end)
		-- main de justice : d'abord tenue droite, puis plantée au sol et penchée vers la main
		local poing = base:PointToObjectSpace((main.CFrame * CFrame.new(0, -0.16, 0)).Position)
		local plante = smooth((e - COUP + 0.14) / 0.14)
		local monte = smooth((e - COUP - 0.1) / 0.6)
		local pied = Vector3.new(2.1, 0, -1.5):Lerp(Vector3.new(1.78, MARCHE, -1.68), monte)
		local penche = (poing - pied).Unit
		local axe = Vector3.new(0, 1, 0):Lerp(penche, plante).Unit
		local origine = poing:Lerp(pied + penche * 3.04, plante)
		local cadre = CFrame.fromMatrix(origine, axe:Cross(Vector3.zAxis).Unit, axe)
		local j = if e < JUSTICE then 0 else rebond((e - JUSTICE) / 0.3) * fin
		Kit.place(justice, base, function()
			return if j > 0.02 then cadre else nil, Vector3.new(math.min(j, 1), j, math.min(j, 1))
		end)
		bout.CFrame = base * cadre * CFrame.new(0, 2.6, 0)
		local worn = worns[stage.character]
		if worn then -- cape rangée contre le dos quand il est assis
			worn.sit = smooth((e - COUP + 0.1) / 0.3) * (1 - smooth((e - DEPART - 0.1) / 0.7))
		end
	end, function()
		local worn = worns[stage.character]
		if worn then
			worn.sit = 0
		end
	end
end

return KingsAura
