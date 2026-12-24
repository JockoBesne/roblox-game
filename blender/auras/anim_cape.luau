--!strict
-- Cape de la King's Aura : cinq pans de tissu, deux galons d'or et un ourlet d'hermine, en rubans (Beam) qui ondulent.
-- `pose(t, elan)` donne les courbes à l'instant t ; elan de 0 (à l'arrêt) à 1 (course, dash) : la cape se soulève et claque plus vite.
-- `assis` de 0 à 1 : la cape raccourcit et se colle au dos, pour tenir entre le dos et le dossier du trône.
-- Repère : centre du corps, l'arrière vers +Z. Même formule dans simuler_aura.py (fonction cape), pour l'aperçu.
local Cape = {}

local PANS, LONG, OURLET = 5, 3.95, 0.1 -- ourlet : dernière part de la longueur
local SOL = -2.72 -- le tissu ne traverse pas le sol

export type Courbe = {
	p0: Vector3,
	p1: Vector3,
	p2: Vector3,
	p3: Vector3,
	y0: Vector3,
	y1: Vector3,
	l0: number,
	l1: number,
}

-- Courbe du tissu à la position u de sa largeur (-1 bord gauche, 1 bord droit).
local function fil(u: number, t: number, elan: number, assis: number): (Vector3, Vector3, Vector3, Vector3)
	local long, calme = LONG * (1 - 0.6 * assis), 1 - 0.9 * assis
	local w = 2.6 + 3 * elan
	local rafale = 0.5 + 0.32 * math.sin(0.9 * t) + 0.18 * math.sin(2.1 * t + 1)
	local a = math.rad((20 + 20 * rafale + 34 * elan) * calme) -- angle d'envol
	local bas, dos = Vector3.new(0, -math.cos(a), math.sin(a)), Vector3.new(0, math.sin(a), math.cos(a))
	local function onde(
		retard: number,
		force: number
	): number -- vague qui descend le long du tissu et file sur le côté
		return calme
			* force
			* (math.sin(w * t - retard + 0.9 * u) + 0.35 * math.sin(1.7 * w * t - 1.6 * retard - 1.5 * u))
	end
	local cote = 0.3 * calme * math.sin(0.55 * w * t - 1.4) -- la cape balance de gauche à droite
	local p0 = Vector3.new(1.05 * u, 1 - 0.1 * u * u, 0.56 - 0.12 * u * u)
	local p1 = p0 + bas * long * 0.3 + Vector3.new(0.12 * u, 0, 0) + dos * (0.18 * calme + onde(0.3, 0.06))
	local p2 = p0
		+ bas * long * 0.66
		+ Vector3.new(0.45 * u + cote * 0.6 + 0.1 * calme * math.sin(w * t - 1 + 2 * u), 0, 0)
		+ dos * onde(1.5, 0.34)
	local p3 = p0
		+ bas * long
		+ Vector3.new(0.85 * u + cote * 1.5 + 0.18 * calme * math.sin(w * t - 2.4 + 2 * u), 0, 0)
		+ dos * onde(2.9, 0.55)
	if p3.Y < SOL then
		p3 = Vector3.new(p3.X, SOL, p3.Z)
	end
	return p0, p1, p2, Vector3.new(p3.X, p3.Y, p3.Z)
end

local function coupe(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, k: number)
	local a, b, c = p0:Lerp(p1, k), p1:Lerp(p2, k), p2:Lerp(p3, k)
	local d, e = a:Lerp(b, k), b:Lerp(c, k)
	return a, d, d:Lerp(e, k), e, c
end

function Cape.pose(t: number, elan: number, assis: number?): { [string]: Courbe }
	local sortie: { [string]: Courbe } = {}
	local function ruban(nom: string, u: number, l0: number, l1: number, de: number, a: number)
		local p0, p1, p2, p3 = fil(u, t, elan, assis or 0)
		local g0, _, _, g3 = fil(u - 0.05, t, elan, assis or 0)
		local d0, _, _, d3 = fil(u + 0.05, t, elan, assis or 0)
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

-- Pose un ruban : le point de fin est rangé dans le point de départ, l'aura se copie donc d'un bloc.
-- `decalage` : place du centre du corps dans la partie qui porte la cape (rien sur le socle de la map).
function Cape.placer(depart: Attachment, c: Courbe, decalage: CFrame?)
	local ruban, fin = depart:FindFirstChildOfClass("Beam") :: Beam, depart:FindFirstChild("Fin") :: Attachment
	local x0, x1 = c.p1 - c.p0, c.p3 - c.p2
	local function repere(p: Vector3, x: Vector3, y: Vector3): CFrame
		local ux = x.Unit
		return CFrame.fromMatrix(p, ux, (y - ux * y:Dot(ux)).Unit)
	end
	local a = repere(c.p0, x0, c.y0)
	depart.CFrame = if decalage then decalage * a else a
	fin.CFrame = a:Inverse() * repere(c.p3, x1, c.y1)
	ruban.CurveSize0, ruban.CurveSize1 = x0.Magnitude, x1.Magnitude
	ruban.Width0, ruban.Width1 = c.l0, c.l1
end

-- Aperçu dans la map sans lancer de partie : à relancer après chaque ouverture de Studio.
function Cape.apercu(socle: BasePart)
	local jeton = os.clock()
	socle:SetAttribute("Boucle", jeton)
	local lien: RBXScriptConnection
	lien = game:GetService("RunService").Heartbeat:Connect(function()
		if not socle.Parent or socle:GetAttribute("Boucle") ~= jeton then
			lien:Disconnect()
			return
		end
		for nom, c in Cape.pose(os.clock() % 1000, 0) do
			local a = socle:FindFirstChild(nom)
			if a then
				Cape.placer(a :: Attachment, c)
			end
		end
	end)
end

return Cape
