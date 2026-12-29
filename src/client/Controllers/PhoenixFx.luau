--!strict
-- Carte Phénix, à la renaissance (appelé par Controllers/CharacterFx), vu par tous : un grand oiseau de feu jaillit du
-- joueur vers le ciel. Affichage seulement.
--   0 s : le corps s'illumine, un cercle de feu s'ouvre au sol, des flammes montent.
--   0 à 0,4 s : l'oiseau s'envole, petit et ailes repliées. 0,4 à 1,5 s : ailes ouvertes, au-dessus des têtes.
--   1,5 à 2 s : il monte, s'efface et se défait en plumes de feu.
--   Ensuite : une petite flamme dans le dos du joueur jusqu'à la fin de son invincibilité.
-- Les balles restent visibles : l'oiseau ne grandit qu'au-dessus des têtes, il est translucide de près, et il ne reste en bas
-- que des flammes fines.
-- L'oiseau : trois plaques tournées vers la caméra de chacun (un corps, deux ailes qui battent). Images dessinées par
-- art/cartes-bonus/effets/phenix.py, déjà en couleur.

local ContentProvider = game:GetService("ContentProvider")
local Debris = game:GetService("Debris")
local RunService = game:GetService("RunService")

local Ballistics = require(game:GetService("ReplicatedStorage").Shared.Util.Ballistics)

local PhoenixFx = {}

-- Images d'art/cartes-bonus/effets, publiées au nom du groupe. Vide : rien ne s'affiche à cet endroit.
local IMAGES = {
	wing = "rbxassetid://118208646902058", -- aile.png : 4 images de 512
	body = "rbxassetid://90759148002083", -- corps.png : 2 images de 512 x 1024
	ring = "rbxassetid://83339146926581", -- cercle.png
	flame = "rbxassetid://131643381060857", -- flamme.flipbook.png : 16 images
	feather = "rbxassetid://138626286009238", -- plume.png
}

-- Réglages visuels.
local DURATION = 2 -- secondes, de la renaissance à la disparition de l'oiseau
local BODY = 2.7 -- studs par unité du dessin : corps haut de 4 unités, donc environ 10 studs
local WING = 5.6 -- pareil pour une aile (2 unités de côté) : 19 studs d'une pointe à l'autre
local SHOULDER = Vector3.new(0.1, 0.5, 0) -- attache des ailes sur le corps, en unités
local FLICKER = 10 -- images par seconde des flammes de l'oiseau
local RING = 20 -- studs : diamètre du cercle de feu
local RING_TIME = 0.55
-- Vu de près (surtout par celui qui renaît, sa caméra plonge vers le sol), l'oiseau passe devant l'arène : il est translucide,
-- les balles se voient au travers. Vu de loin, il est devant le décor et reste plein.
local NEAR, FAR = 35, 65 -- studs entre la caméra et lui
local NEAR_FADE = 0.45
local HOT = Color3.fromRGB(255, 240, 190)
local FIRE = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 232, 150)),
	ColorSequenceKeypoint.new(0.35, Color3.fromRGB(255, 150, 40)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(205, 30, 10)),
})

-- Courbes de l'oiseau : { seconde, valeur }.
type Curve = { { number } }
local HEIGHT: Curve = { { 0, 3 }, { 0.4, 10.5 }, { 0.75, 15.5 }, { 1.5, 23 }, { 2, 33 } } -- centre du corps au-dessus du sol
local SCALE: Curve = { { 0, 0.12 }, { 0.4, 0.42 }, { 0.62, 1.06 }, { 0.8, 1 }, { 1.5, 1.04 }, { 2, 1.15 } }
local FOLD: Curve = { { 0, 78 }, { 0.36, 70 }, { 0.62, 0 }, { 2, 0 } } -- degrés : ailes ramenées vers l'arrière
local BEAT: Curve = -- degrés : ailes levées (+) ou baissées (-)
	{ { 0, 42 }, { 0.38, 40 }, { 0.66, -20 }, { 0.98, 20 }, { 1.24, -18 }, { 1.52, 18 }, { 1.8, -22 }, { 2, -10 } }
local FADE: Curve = { { 0, 0.45 }, { 0.3, 0.2 }, { 0.5, 0 }, { 1.45, 0 }, { 2, 1 } } -- transparence

local function at(curve: Curve, t: number): number
	for i = 2, #curve do
		local from, to = curve[i - 1], curve[i]
		if t <= to[1] then
			local u = math.clamp((t - from[1]) / (to[1] - from[1]), 0, 1)
			return from[2] + (to[2] - from[2]) * u * u * (3 - 2 * u)
		end
	end
	return curve[#curve][2]
end

local function holder(position: Vector3, size: Vector3): Part
	local part = Instance.new("Part")
	part.Name = "PhoenixFx"
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.CastShadow = false
	part.Transparency = 1
	part.Size = size
	part.Position = position
	return part
end

local function picture(part: Part, face: Enum.NormalId, canvas: Vector2, image: string): ImageLabel
	local gui = Instance.new("SurfaceGui")
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	gui.CanvasSize = canvas
	gui.LightInfluence = 0
	gui.Brightness = 1.6
	local label = Instance.new("ImageLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Image = image
	label.Parent = gui
	gui.Parent = part
	return label
end

local function flames(parent: Instance, props: { [string]: any }): ParticleEmitter
	local emitter = Instance.new("ParticleEmitter")
	emitter.Enabled = false
	emitter.Texture = IMAGES.flame
	emitter.FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4
	emitter.FlipbookMode = Enum.ParticleFlipbookMode.OneShot
	emitter.Orientation = Enum.ParticleOrientation.FacingCameraWorldUp
	emitter.Color = FIRE
	emitter.LightEmission = 0.5
	emitter.LightInfluence = 0
	emitter.Brightness = 2
	for key, value in props do
		(emitter :: any)[key] = value
	end
	emitter.Parent = parent
	return emitter
end

type Bird = {
	folder: Folder,
	ground: Vector3,
	plates: { Part }, -- corps, aile à droite de l'image, aile à gauche
	labels: { ImageLabel },
	light: PointLight,
}

local function newBird(ground: Vector3): Bird
	local folder = Instance.new("Folder")
	folder.Name = "Phoenix"
	local small = Vector3.one * 0.1
	local body = holder(ground, small)
	local right, left = holder(ground, small), holder(ground, small)
	local labels = {
		picture(body, Enum.NormalId.Front, Vector2.new(512, 1024), IMAGES.body),
		picture(right, Enum.NormalId.Front, Vector2.new(512, 512), IMAGES.wing),
		picture(left, Enum.NormalId.Front, Vector2.new(512, 512), IMAGES.wing),
	}
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 140, 40)
	light.Range = 30
	light.Parent = body
	for _, part in { body, right, left } do
		part.Parent = folder
	end
	return { folder = folder, ground = ground, plates = { body, right, left }, labels = labels, light = light }
end

-- Pose l'oiseau tel qu'il est à la seconde `t`, tourné vers `eye`. Ne dépend que de `t` : on peut le figer pour le regarder.
local function pose(bird: Bird, t: number, eye: Vector3)
	local scale = at(SCALE, t)
	local center = bird.ground + Vector3.new(0, at(HEIGHT, t), 0)
	local flat = Vector3.new(eye.X - center.X, 0, eye.Z - center.Z)
	local facing = if flat.Magnitude > 0.1 then flat.Unit else Vector3.zAxis
	-- Penché vers la caméra d'un tiers de l'angle : il garde l'air de monter.
	local tilt = math.atan2(eye.Y - center.Y, math.max(flat.Magnitude, 1)) / 3
	local frame = CFrame.lookAt(center, center + facing) * CFrame.Angles(tilt, 0, 0)

	local body, right, left = bird.plates[1], bird.plates[2], bird.plates[3]
	local unit = BODY * scale
	body.Size = Vector3.new(2 * unit, 4 * unit, 0.05)
	body.CFrame = frame
	local wing = WING * scale
	local fold, beat = math.rad(at(FOLD, t)), math.rad(at(BEAT, t))
	for side, part in { [-1] = right, [1] = left } do -- la droite de l'image est du côté -X de la plaque
		part.Size = Vector3.new(2 * wing, 2 * wing, 0.05)
		part.CFrame = frame
			* CFrame.new(side * SHOULDER.X * unit, SHOULDER.Y * unit, 0.06)
			* CFrame.Angles(0, -side * fold, 0)
			* CFrame.Angles(0, 0, side * beat)
			* CFrame.new(side * wing, 0.3 * wing, 0) -- l'attache est dessinée 0,3 unité sous le milieu
	end

	local close = 1 - math.clamp(((eye - center).Magnitude - NEAR) / (FAR - NEAR), 0, 1)
	local transparency = 1 - (1 - at(FADE, t)) * (1 - NEAR_FADE * close)
	local step = math.floor(t * FLICKER)
	for _, label in bird.labels do
		label.ImageTransparency = transparency
	end
	bird.labels[1].ImageRectOffset = Vector2.new(step % 2 * 512, 0)
	bird.labels[1].ImageRectSize = Vector2.new(512, 1024)
	local x, y = step % 2 * 512, math.floor(step / 2) % 2 * 512
	bird.labels[2].ImageRectOffset = Vector2.new(x, y)
	bird.labels[2].ImageRectSize = Vector2.new(512, 512)
	bird.labels[3].ImageRectOffset = Vector2.new(x + 512, y) -- même dessin en miroir
	bird.labels[3].ImageRectSize = Vector2.new(-512, 512)
	bird.light.Brightness = 3 * (1 - transparency)
end

local function fly(ground: Vector3)
	local bird = newBird(ground)
	local body = bird.plates[1]
	local trail = flames(body, {
		Rate = 26,
		Size = NumberSequence.new(1.6, 0.5),
		Lifetime = NumberRange.new(0.35, 0.6),
		Speed = NumberRange.new(0, 2),
		SpreadAngle = Vector2.new(180, 180),
		Rotation = NumberRange.new(-25, 25),
		Transparency = NumberSequence.new(0.35),
		ZOffset = -1,
	})
	local feathers = Instance.new("ParticleEmitter")
	feathers.Enabled = false
	feathers.Texture = IMAGES.feather
	feathers.Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(190, 60, 40))
	feathers.LightInfluence = 0
	feathers.Brightness = 1.6
	feathers.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.9),
		NumberSequenceKeypoint.new(0.6, 0.8),
		NumberSequenceKeypoint.new(1, 0),
	})
	feathers.Lifetime = NumberRange.new(0.9, 1.5)
	feathers.Speed = NumberRange.new(3, 9)
	feathers.SpreadAngle = Vector2.new(180, 180)
	feathers.Acceleration = Vector3.new(0, -7, 0)
	feathers.Drag = 2
	feathers.Rotation = NumberRange.new(0, 360)
	feathers.RotSpeed = NumberRange.new(-120, 120)
	feathers.Parent = body

	local start, shed = os.clock(), false
	local function step()
		local t = os.clock() - start
		if t >= DURATION and bird.labels[1].Parent then
			for _, label in bird.labels do
				label:Destroy() -- les plumes finissent de tomber sans lui
			end
		end
		if t < DURATION then
			pose(bird, t, workspace.CurrentCamera.CFrame.Position)
			trail.Enabled = t > 0.05 and t < 1.6
			if t > 1.5 and not shed then
				shed = true
				feathers:Emit(22)
			end
		end
	end
	step()
	bird.folder.Parent = workspace
	local link = RunService.PreRender:Connect(step)
	task.delay(DURATION + 1.2, function()
		link:Disconnect()
		bird.folder:Destroy()
	end)
end

local function fireRing(ground: Vector3)
	local plate = holder(ground, Vector3.new(RING, 0.05, RING))
	local label = picture(plate, Enum.NormalId.Top, Vector2.new(512, 512), IMAGES.ring)
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.Position = UDim2.fromScale(0.5, 0.5)
	local start = os.clock()
	local function step()
		local u = math.min((os.clock() - start) / RING_TIME, 1)
		local size = 0.12 + 0.88 * (1 - (1 - u) ^ 3)
		label.Size = UDim2.fromScale(size, size)
		label.Rotation = 50 * u
		label.ImageTransparency = math.max(0, u - 0.35) / 0.65
	end
	step()
	plate.Parent = workspace
	local link = RunService.PreRender:Connect(step)
	task.delay(RING_TIME, function()
		link:Disconnect()
		plate:Destroy()
	end)
end

-- Le corps s'illumine un instant : le seul éclair de l'effet, il ne déborde pas du personnage.
local function flash(character: Model)
	local glow = Instance.new("Highlight")
	glow.Name = "PhoenixFlash"
	glow.FillColor = HOT
	glow.OutlineColor = Color3.fromRGB(255, 120, 20)
	glow.FillTransparency = 0
	glow.DepthMode = Enum.HighlightDepthMode.Occluded
	glow.Parent = character
	local start = os.clock()
	local link = RunService.PreRender:Connect(function()
		local u = math.clamp((os.clock() - start - 0.07) / 0.35, 0, 1)
		glow.FillTransparency = u
		glow.OutlineTransparency = u
	end)
	task.delay(0.45, function()
		link:Disconnect()
		glow:Destroy()
	end)
end

-- Images chargées dès qu'un joueur a la carte : à la renaissance, l'oiseau doit être là tout de suite.
local ready = false
function PhoenixFx.prepare()
	if ready then
		return
	end
	ready = true
	local list = {}
	for _, image in IMAGES do
		if image ~= "" then
			table.insert(list, image)
		end
	end
	task.spawn(function()
		ContentProvider:PreloadAsync(list)
	end)
end

-- `untilTime` : fin de l'invincibilité (temps du serveur).
function PhoenixFx.play(character: Model, untilTime: number)
	local root = character:FindFirstChild("HumanoidRootPart")
	local torso = character:FindFirstChild("UpperTorso") or root
	if not (root and root:IsA("BasePart") and torso and torso:IsA("BasePart")) then
		return
	end
	-- Au-dessus des autres anneaux du sol (0,1 à 0,23) : à la même hauteur, ils scintilleraient.
	local ground = Vector3.new(root.Position.X, Ballistics.arena().Y + 0.26, root.Position.Z)
	flash(character)
	fireRing(ground)
	fly(ground)

	local column = holder(ground + Vector3.new(0, 1, 0), Vector3.new(3, 0.2, 3))
	local burst = flames(column, {
		Size = NumberSequence.new(1.2, 2.2),
		Lifetime = NumberRange.new(0.35, 0.6),
		Speed = NumberRange.new(6, 14),
		SpreadAngle = Vector2.new(14, 14),
		Drag = 2,
		Transparency = NumberSequence.new(0.2),
	})
	column.Parent = workspace
	burst:Emit(12)
	Debris:AddItem(column, 1)

	-- La flamme dans le dos dit combien de temps il reste invincible : elle faiblit, puis s'éteint avec elle.
	local back = Instance.new("Attachment")
	back.Name = "PhoenixBack"
	back.Position = Vector3.new(0, 0.3, 0.6)
	local flame = flames(back, {
		Rate = 14,
		Size = NumberSequence.new(1, 0.7),
		Lifetime = NumberRange.new(0.3, 0.5),
		Speed = NumberRange.new(2, 3.5),
		SpreadAngle = Vector2.new(12, 12),
		Transparency = NumberSequence.new(0.25),
	})
	flame.Enabled = true
	back.Parent = torso
	local left = math.clamp(untilTime - workspace:GetServerTimeNow(), 0.1, 10)
	task.delay(left - 1.1, function()
		flame.Rate = 6
		flame.Size = NumberSequence.new(0.6, 0.3)
	end)
	task.delay(left - 0.45, function() -- les dernières flammes meurent avec l'invincibilité, jamais après
		flame.Enabled = false
		Debris:AddItem(back, 0.6)
	end)
end

PhoenixFx.newBird, PhoenixFx.pose = newBird, pose -- essais dans Studio : figer l'oiseau à un instant donné

return PhoenixFx
