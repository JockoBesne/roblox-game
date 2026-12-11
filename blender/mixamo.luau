-- À coller dans la barre de commande de Studio (View › Command Bar), dans la copie locale animations.rbxl.
-- Construit une KeyframeSequence R15 à partir des données de blender/mixamo.py.
-- Avant : coller le contenu du fichier produit par mixamo.py dans un StringValue
-- ServerStorage.AnimationsFigures.<DATA> (sa propriété Value).
-- Choisir la figure à construire avec FIGURE ; chaque figure a ses réglages dans FIGURES.
-- Les numéros d'image (first, last, marks, aerial) comptent les lignes des données : 1 = première image exportée.
local FIGURE = "Salto"
local FIGURES = {
	-- roue sautée validée (Cartwheel Mixamo, images 5 à 90 exportées)
	Roue = {
		data = "DonneesRoue",
		output = "RoueSautee",
		first = 7, -- lignes gardées (on coupe l'attente au début et à la fin)
		last = 80,
		-- repères lus par le script de test (effets) : nom, ligne
		marks = { { "Saut", 29 }, { "Impact", 54 }, { "Releve", 70 } },
		-- version sautée : nil pour garder le mouvement tel quel
		aerial = {
			lift = 1.2, -- studs de décollage au plus haut, en cloche entre les lignes l0 et l1
			l0 = 25,
			l1 = 59,
			-- free = true : entre l0 et l1, plus de recalage au sol (le corps tourne autour des hanches) ;
			-- la hauteur passe en douceur de celle de l0 à celle de l1. Pour les figures sans appui au sol.
			free = false,
			a0 = 24, -- bras : s'écartent de a0 à a1, restent écartés, reviennent de a2 à a3 (nil : bras de Mixamo)
			a1 = 31,
			a2 = 52,
			a3 = 60,
			armAngle = 70, -- écart des bras depuis le corps (90 = à l'horizontale)
			elbow = 35, -- pli des coudes vers l'avant
		},
	},
	-- salto arrière (Backflip Mixamo, sur place, 66 images exportées)
	Salto = {
		data = "DonneesSalto",
		output = "SaltoArriere",
		first = 5,
		last = 58,
		marks = { { "Saut", 20 }, { "Retourne", 35 }, { "Atterrissage", 42 } },
		aerial = { lift = 1.2, l0 = 21, l1 = 41, free = true },
	},
}
local fig = FIGURES[FIGURE]
local DATA, OUTPUT = fig.data, fig.output
local FIRST, LAST = fig.first, fig.last
local marks, aerial = fig.marks, fig.aerial
local SCALE = 2.1 -- mètres Mixamo -> studs (hauteur des hanches du mannequin / celle de Mixamo)

local folder = game.ServerStorage.AnimationsFigures
local rig = workspace.MannequinFigures
local rows = string.split(folder[DATA].Value, ";")
local NAMES = {
	"LowerTorso",
	"UpperTorso",
	"Head",
	"LeftUpperArm",
	"LeftLowerArm",
	"LeftHand",
	"RightUpperArm",
	"RightLowerArm",
	"RightHand",
	"LeftUpperLeg",
	"LeftLowerLeg",
	"LeftFoot",
	"RightUpperLeg",
	"RightLowerLeg",
	"RightFoot",
}
local PARENT = {
	UpperTorso = "LowerTorso",
	Head = "UpperTorso",
	LeftUpperArm = "UpperTorso",
	LeftLowerArm = "LeftUpperArm",
	LeftHand = "LeftLowerArm",
	RightUpperArm = "UpperTorso",
	RightLowerArm = "RightUpperArm",
	RightHand = "RightLowerArm",
	LeftUpperLeg = "LowerTorso",
	LeftLowerLeg = "LeftUpperLeg",
	LeftFoot = "LeftLowerLeg",
	RightUpperLeg = "LowerTorso",
	RightLowerLeg = "RightUpperLeg",
	RightFoot = "RightLowerLeg",
}
-- Mixamo est en T (bras à l'horizontale), le mannequin a les bras le long du corps
local CORR =
	{ LeftUpperArm = -1, LeftLowerArm = -1, LeftHand = -1, RightUpperArm = 1, RightLowerArm = 1, RightHand = 1 }

-- articulations du mannequin, pour savoir où est chaque partie
local JOINT = {}
for _, c in rig:GetDescendants() do
	if c:IsA("AnimationConstraint") then
		JOINT[c.Attachment1.Parent.Name] = { a0 = c.Attachment0.CFrame, a1inv = c.Attachment1.CFrame:Inverse() }
	end
end
local SIZE = {}
for _, n in NAMES do
	SIZE[n] = rig[n].Size
end
local groundRel = (workspace.SolFigures.Position.Y + workspace.SolFigures.Size.Y / 2) - rig.HumanoidRootPart.Position.Y

-- point le plus bas du corps (HumanoidRootPart à l'origine) : le mannequin n'a pas les proportions de Mixamo,
-- on recale donc la hauteur à chaque image pour que le corps touche juste le sol
local function lowest(poseCF)
	local world, low = {}, math.huge
	for _, n in NAMES do
		local parentCF = n == "LowerTorso" and CFrame.identity or world[PARENT[n]]
		local cf = parentCF * JOINT[n].a0 * poseCF[n] * JOINT[n].a1inv
		world[n] = cf
		local s = SIZE[n] / 2
		for _, sx in { -1, 1 } do
			for _, sy in { -1, 1 } do
				for _, sz in { -1, 1 } do
					low = math.min(low, (cf * Vector3.new(sx * s.X, sy * s.Y, sz * s.Z)).Y)
				end
			end
		end
	end
	return low
end

local function bell(a, b, i)
	if i <= a or i >= b then
		return 0
	end
	return math.sin(math.pi * (i - a) / (b - a)) ^ 2
end
local function plateau(a, b, c, d, i)
	if i <= a or i >= d then
		return 0
	end
	local t = if i < b then (i - a) / (b - a) elseif i > c then (d - i) / (d - c) else 1
	return t * t * (3 - 2 * t)
end

local old = folder:FindFirstChild(OUTPUT)
if old then
	old:Destroy()
end
local ks = Instance.new("KeyframeSequence")
ks.Name = OUTPUT
ks.Loop = false
ks.Priority = Enum.AnimationPriority.Action
-- 1er passage : la pose de chaque image et sa hauteur recalée au sol
local frames = {}
for i = FIRST, LAST do
	local v = string.split(rows[i], ",")
	for k, s in v do
		v[k] = tonumber(s)
	end
	local R = {}
	for n, part in NAMES do
		local x, y, z = v[4 + (n - 1) * 3], v[5 + (n - 1) * 3], v[6 + (n - 1) * 3]
		local r = CFrame.new(0, 0, 0, x, y, z, math.sqrt(math.max(0, 1 - x * x - y * y - z * z)))
		if CORR[part] then
			r *= CFrame.Angles(0, 0, CORR[part] * math.pi / 2)
		end
		R[part] = r
	end
	local clear = 0
	if aerial then
		clear = aerial.lift * bell(aerial.l0, aerial.l1, i)
		local wa = if aerial.a0 then plateau(aerial.a0, aerial.a1, aerial.a2, aerial.a3, i) else 0
		if wa > 0 then
			for _, side in { { "Left", -1 }, { "Right", 1 } } do
				local up = R.UpperTorso * CFrame.Angles(0, 0, side[2] * math.rad(aerial.armAngle))
				local low = up * CFrame.Angles(math.rad(aerial.elbow), 0, 0)
				R[side[1] .. "UpperArm"] = R[side[1] .. "UpperArm"]:Lerp(up, wa)
				R[side[1] .. "LowerArm"] = R[side[1] .. "LowerArm"]:Lerp(low, wa)
				R[side[1] .. "Hand"] = R[side[1] .. "Hand"]:Lerp(low, wa)
			end
		end
	end
	-- l'avance (z) est laissée au script qui déplace le personnage ; on garde le côté (x)
	local poseCF = {}
	for _, part in NAMES do
		poseCF[part] = if part == "LowerTorso"
			then CFrame.new(v[1] * SCALE, 0, 0) * R.LowerTorso
			else R[PARENT[part]]:Inverse() * R[part]
	end
	frames[i] = { pose = poseCF, ground = groundRel - lowest(poseCF), clear = clear }
end

-- en l'air (free) : la hauteur suit une ligne douce entre le décollage et l'atterrissage, sans recalage,
-- mais jamais plus bas que le sol
if aerial and aerial.free then
	local g0, g1 = frames[aerial.l0].ground, frames[aerial.l1].ground
	for i = aerial.l0 + 1, aerial.l1 - 1 do
		local t = (i - aerial.l0) / (aerial.l1 - aerial.l0)
		frames[i].ground = math.max(frames[i].ground, g0 + (g1 - g0) * t * t * (3 - 2 * t))
	end
end

-- 2e passage : les images de l'animation
for i = FIRST, LAST do
	local poseCF = frames[i].pose
	poseCF.LowerTorso = CFrame.new(0, frames[i].ground + frames[i].clear, 0) * poseCF.LowerTorso

	local kf = Instance.new("Keyframe")
	kf.Time = (i - FIRST) / 30
	local root = Instance.new("Pose")
	root.Name = "HumanoidRootPart"
	root.Parent = kf
	local poses = {}
	for _, part in NAMES do
		local p = Instance.new("Pose")
		p.Name = part
		p.EasingStyle = Enum.PoseEasingStyle.Linear
		p.CFrame = poseCF[part]
		p.Parent = if part == "LowerTorso" then root else poses[PARENT[part]]
		poses[part] = p
	end
	for _, m in marks do
		if m[2] == i then
			local km = Instance.new("KeyframeMarker")
			km.Name = m[1]
			km.Parent = kf
		end
	end
	kf.Parent = ks
end
ks.Parent = folder
print(OUTPUT, "créée :", (LAST - FIRST) / 30, "s")
