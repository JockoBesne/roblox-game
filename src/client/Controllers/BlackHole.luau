--!strict
-- Trou noir entre deux arènes (issue #72), pendant la phase Transition. Affichage seulement, lancé par
-- Controllers/Transition : BlackHole.open(sol, durée, couleur de la prochaine arène) → fonction qui range tout.
-- - Le trou : boule noire, disque de lumière en trois couches qui tournent plus vite au centre, halo courbé par la
--   gravité (art/transition/dessins.py). Il s'ouvre d'un coup, son disque prend la couleur de la prochaine arène.
-- - L'aspiration : joueurs et morceaux du sol montent, tournent dans le disque et sont avalés. Son propre personnage
--   passe devant la caméra et s'étire (« spaghettification ») sur une copie : le vrai attend, caché dans la boule.
-- - La caméra : elle descend au bord de l'arène, regarde le trou, puis plonge dedans ; la boule noire remplit l'écran.
--   Réglage « Effets de caméra » à 0 : la caméra ne bouge pas.
-- Le serveur fige les personnages et les monte tout droit (Systems/Round) ; ici on écrit leur trajet par-dessus à chaque
-- image, en retenant la dernière position donnée par le serveur : on la remet à la fin, sinon on raterait l'arrivée.

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.Config)
local Images = require(script.Parent.Images)
local Quality = require(script.Parent.Quality)
local Settings = require(script.Parent.Settings)
local Sounds = require(script.Parent.Sounds)

local BlackHole = {}

-- Réglages visuels (le graphiste peut les ajuster ici). Tailles en studs, moments en part de la durée (0 à 1).
local DISK_IMAGE = "rbxassetid://120695086926345" -- art/transition/TrouNoirDisque1.png
local HALO_IMAGE = "rbxassetid://131906089682907" -- art/transition/TrouNoirHalo1.png
local WAVE_IMAGE = "rbxassetid://105870742326979" -- onde de choc, 4 × 4 images (art/trainees/OndeChoc1.png)
local STREAK_IMAGE = "rbxasset://textures/particles/sparkles_main.dds"
local FALL = "rbxassetid://507767968" -- chute de Roblox (R15)
local RADIUS = 14 -- boule
local DISK = 46 -- rayon du disque de lumière
local HALO = 2.7 -- demi-côté du dessin du halo, en rayons de la boule (même nombre dans dessins.py)
local OPENING = math.rad(15) -- disque vu presque par la tranche : c'est ce qui fait la silhouette du trou noir
local ROLL = math.rad(10) -- et un peu penché
local SPACE = Color3.fromHex("0d0420") -- le ciel devient l'espace
local VIOLET = Color3.fromHex("8b4dff") -- couleur du voyage, comme le portail PLAY NOW
local HOT = Color3.fromHex("ffd0ff") -- lumière juste avant d'être avalée
-- Couches du disque : taille, tours par seconde, éclat, transparence.
local LAYERS = { { 1.3, 0.35, 1.2, 0.4 }, { 1, 0.6, 2.4, 0 }, { 0.78, 1, 2, 0 } }

local OPEN_AT, OPEN_FOR = 0.03, 0.22
local PULL_AT, PULL_FOR = 0.09, 0.58 -- un joueur : décollage, puis temps pour être avalé
local TURNS = 1.15 -- tours autour de la boule
local ORBIT = 40 -- rayon d'entrée dans le disque
local LOOK_FOR = 0.3 -- la caméra se place
local DIVE_AT, DIVE_FOR = 0.5, 0.46 -- puis plonge
local EDGE, LOW = 0.75, 5 -- place de la caméra : part du rayon de l'arène, hauteur
local STRETCH = 4.5 -- longueur ajoutée au corps, en tailles du corps
local CHUNKS = if UserInputService.TouchEnabled then 14 else 26 -- morceaux du sol arrachés
local SKY_AT = 110 -- le faux ciel est derrière les gradins : plus près, il les couperait
local STARS = 220
local STEP = "BlackHole"

export type Frame = { center: Vector3, right: Vector3, normal: Vector3, near: Vector3 }
type Body = {
	root: BasePart,
	start: Vector3,
	phase: number,
	server: CFrame,
	written: CFrame?,
	trail: Trail,
	fall: AnimationTrack?,
}
type Limb = { part: BasePart, offset: CFrame, size: Vector3 }
type Chunk = { part: Part, start: Vector3, phase: number, delay: number, axis: Vector3 }

local player = Players.LocalPlayer

local function smooth(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

-- Repère du disque vu depuis `from` : right à droite de l'écran, near vers la caméra, normal vers le haut.
function BlackHole.frame(center: Vector3, from: Vector3): Frame
	local view = CFrame.lookAt(from, center) * CFrame.Angles(0, 0, -ROLL)
	local tilted = view * CFrame.Angles(OPENING, 0, 0)
	return { center = center, right = tilted.RightVector, normal = tilted.UpVector, near = -tilted.LookVector }
end

-- Où est, au moment `w` de sa chute (0 : au sol, 1 : avalé), ce qui part de `start` et entre dans le disque à `phase`.
function BlackHole.path(frame: Frame, start: Vector3, phase: number, w: number): Vector3
	w = math.clamp(w, 0, 1)
	local angle = phase + TURNS * 2 * math.pi * w ^ 1.5 -- de plus en plus vite
	local reach = ORBIT * (1 - w ^ 2.4)
	local orbit = frame.center + (frame.right * math.cos(angle) + frame.near * math.sin(angle)) * reach
	return start:Lerp(orbit, smooth(w / 0.75))
end

local function ghost(name: string, size: Vector3, parent: Instance): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide, part.CanTouch, part.CanQuery, part.CastShadow = false, false, false, false
	part.Transparency = 1
	part.Size = size
	part.Parent = parent
	return part
end

-- Une face de `part` couverte d'une surface éclairée par elle-même.
local function surface(part: Part, face: Enum.NormalId, brightness: number): SurfaceGui
	local gui = Instance.new("SurfaceGui")
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	gui.CanvasSize = Vector2.new(1024, 1024)
	gui.LightInfluence = 0
	gui.Brightness = brightness
	gui.Parent = part
	return gui
end

local function picture(gui: SurfaceGui, image: string, color: Color3, transparency: number): ImageLabel
	local label = Instance.new("ImageLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Image = image
	label.ImageColor3 = color
	label.ImageTransparency = transparency
	label.Parent = gui
	return label
end

-- Copie de son personnage dans la pose du moment, seulement ce qui se voit, à étirer morceau par morceau.
local function copyBody(character: Model, root: BasePart, parent: Instance): { Limb }
	local wasArchivable = character.Archivable
	character.Archivable = true
	local copy = character:Clone()
	character.Archivable = wasArchivable
	local limbs: { Limb } = {}
	if not copy then
		return limbs
	end
	for _, item in copy:GetDescendants() do
		if
			item:IsA("JointInstance")
			or item:IsA("Constraint")
			or item:IsA("WeldConstraint") -- n'est pas une Constraint pour Roblox
			or item:IsA("NoCollisionConstraint")
			or item:IsA("LuaSourceContainer")
			or item:IsA("ParticleEmitter")
			or item:IsA("Trail")
			or item:IsA("Beam")
			or item:IsA("Light")
			or item:IsA("Sound")
			or item:IsA("Highlight")
			or item:IsA("LayerCollector")
			or item:IsA("Animator")
		then
			item:Destroy()
		elseif item:IsA("Humanoid") then -- gardé pour les vêtements
			item.EvaluateStateMachine = false
			item.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
			item.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
		end
	end
	for _, item in copy:GetDescendants() do
		if item:IsA("BasePart") then
			item.Anchored = true
			item.LocalTransparencyModifier = 0 -- caché en première personne
			item.CanCollide, item.CanTouch, item.CanQuery, item.CastShadow = false, false, false, false
			table.insert(limbs, { part = item, offset = root.CFrame:ToObjectSpace(item.CFrame), size = item.Size })
		elseif item:IsA("Decal") then
			item.LocalTransparencyModifier = 0
		end
	end
	copy.Name = "Stretched"
	copy.Parent = parent
	return limbs
end

-- Étire le corps `long` fois dans sa hauteur, et l'amincit d'autant.
local function stretch(limbs: { Limb }, at: CFrame, long: number)
	local thin = 1 / math.sqrt(long)
	local scale = Vector3.new(thin, long, thin)
	for _, limb in limbs do
		local turn = limb.offset.Rotation
		limb.part.CFrame = at * CFrame.new(limb.offset.Position * scale) * turn
		limb.part.Size = limb.size
			* Vector3.new(
				(turn.XVector * scale).Magnitude,
				(turn.YVector * scale).Magnitude,
				(turn.ZVector * scale).Magnitude
			)
	end
end

local function makeTrail(root: BasePart): Trail
	local trail = Instance.new("Trail")
	trail.Name = "BlackHoleTrail"
	for i, height in { 0.9, -0.9 } do
		local attachment = Instance.new("Attachment")
		attachment.Name = "BlackHoleTrail"
		attachment.Position = Vector3.new(0, height, 0)
		attachment.Parent = root
		if i == 1 then
			trail.Attachment0 = attachment
		else
			trail.Attachment1 = attachment
		end
	end
	trail.FaceCamera = true
	trail.Color = ColorSequence.new(HOT, VIOLET)
	trail.LightEmission = 1
	trail.LightInfluence = 0
	trail.Brightness = 2
	trail.Lifetime = 0.45
	trail.WidthScale = NumberSequence.new(1, 0)
	trail.Transparency = NumberSequence.new(0.15, 1)
	trail.Enabled = false
	trail.Parent = root
	return trail
end

local function gather(limbsOf: Model): (BasePart?, Humanoid?)
	local root = limbsOf:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil, limbsOf:FindFirstChildOfClass("Humanoid")
end

-- Ouvre le trou noir au-dessus de `ground` (sol rond de l'arène ; nil sans carte). `duration` : celle de Transition.
function BlackHole.open(ground: BasePart?, duration: number, nextColor: Color3): () -> ()
	local camera = workspace.CurrentCamera
	local floor = if ground then ground.Position else Vector3.zero
	local arenaRadius = if ground then math.max(ground.Size.Y, ground.Size.Z) / 2 else Config.Arena.Radius
	local filmed = Settings.get().CameraFx > 0
	local center = floor + Vector3.new(0, Config.Arena.BlackHoleHeight, 0)
	-- Caméra au bord de l'arène, du côté où elle est déjà : elle tourne le moins possible.
	local side = (camera.CFrame.Position - floor) * Vector3.new(1, 0, 1)
	side = if side.Magnitude > 3 then side.Unit else -(camera.CFrame.LookVector * Vector3.new(1, 0, 1)).Unit
	local shot = floor + side * arenaRadius * EDGE + Vector3.new(0, LOW, 0)
	local view = CFrame.lookAt(shot, center)
	local frame = BlackHole.frame(center, shot)
	local flat = CFrame.fromMatrix(center, frame.right, frame.normal)
	local facing = CFrame.lookAt(center, shot) * CFrame.Angles(0, 0, ROLL)

	local holder = Instance.new("Folder")
	holder.Name = "BlackHole"
	holder.Parent = workspace

	-- Le trou.
	local ball = ghost("Ball", Vector3.one, holder)
	ball.Shape = Enum.PartType.Ball
	ball.Color = Color3.new(0, 0, 0)
	ball.Material = Enum.Material.Neon -- noir pur : aucun reflet
	ball.Transparency = 0
	ball.CFrame = CFrame.new(center)
	local light = Instance.new("PointLight")
	light.Range = 60
	light.Brightness = 0
	light.Parent = ball
	local disks = {}
	for i, layer in LAYERS do
		local part = ghost("Disk", Vector3.one, holder)
		local labels = {}
		-- Le dessous ne se voit que si la caméra n'est pas placée par nous.
		local faces = { Enum.NormalId.Top }
		if not filmed then
			table.insert(faces, Enum.NormalId.Bottom)
		end
		for _, face in faces do
			table.insert(labels, picture(surface(part, face, layer[3]), DISK_IMAGE, VIOLET, layer[4]))
		end
		table.insert(disks, { part = part, labels = labels, size = layer[1], speed = layer[2], lift = i * 0.05 })
	end
	local halo = ghost("Halo", Vector3.one, holder)
	halo.CFrame = facing
	local haloGui = surface(halo, Enum.NormalId.Front, 2)
	local haloImage = picture(haloGui, HALO_IMAGE, VIOLET:Lerp(HOT, 0.45), 0)

	-- L'espace, derrière le trou : un grand écran qui cache le ciel, même sur un téléphone très large, caméra penchée.
	local sky: CanvasGroup? = nil
	if filmed then
		local wall = ghost("Space", Vector3.new(1600, 1200, 0.1), holder)
		wall.CFrame = facing * CFrame.new(0, 0, SKY_AT)
		local group = Instance.new("CanvasGroup")
		group.Size = UDim2.fromScale(1, 1)
		group.BackgroundColor3 = SPACE
		group.BorderSizePixel = 0
		group.GroupTransparency = 1
		for _ = 1, STARS do
			local star = Instance.new("Frame")
			star.BorderSizePixel = 0
			star.BackgroundColor3 = HOT
			star.BackgroundTransparency = 0.2 + 0.6 * math.random()
			star.Position = UDim2.fromScale(math.random(), math.random())
			local width = if math.random() < 0.25 then 2 else 1
			star.Size = UDim2.fromOffset(width, width)
			star.Parent = group
		end
		group.Parent = surface(wall, Enum.NormalId.Front, 1)
		sky = group
	end
	local shade = Instance.new("ColorCorrectionEffect")
	shade.Name = "BlackHole"
	shade.Parent = Lighting

	-- Particules : l'onde de l'ouverture, puis des traits de lumière qui tombent vers la boule.
	local wave = Instance.new("ParticleEmitter")
	wave.Texture = WAVE_IMAGE
	wave.FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4
	wave.FlipbookMode = Enum.ParticleFlipbookMode.OneShot
	wave.Color = ColorSequence.new(HOT, VIOLET)
	wave.LightEmission = 1
	wave.Brightness = 3
	wave.Size = NumberSequence.new(20, 200)
	wave.Lifetime = NumberRange.new(0.6)
	wave.Speed = NumberRange.new(0)
	wave.Rate = 0
	wave.Parent = ball
	local source = ghost("Streaks", Vector3.one * DISK * 2.2, holder)
	source.CFrame = CFrame.new(center)
	local streaks = Instance.new("ParticleEmitter")
	streaks.Texture = STREAK_IMAGE
	streaks.Shape = Enum.ParticleEmitterShape.Sphere
	streaks.ShapeInOut = Enum.ParticleEmitterShapeInOut.Inward
	streaks.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
	streaks.Orientation = Enum.ParticleOrientation.VelocityParallel
	streaks.Squash = NumberSequence.new(1.5, 3)
	streaks.Color = ColorSequence.new(VIOLET, HOT)
	streaks.LightEmission = 1
	streaks.Brightness = 3
	streaks.Size = NumberSequence.new(0.6, 1.6)
	streaks.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.3, 0.2),
		NumberSequenceKeypoint.new(1, 0.4),
	})
	streaks.Speed = NumberRange.new(DISK * 2)
	streaks.Lifetime = NumberRange.new(0.4)
	streaks.Rate = Quality.count(if UserInputService.TouchEnabled then 30 else 70)
	streaks.Enabled = false
	streaks.Parent = source

	-- Ceux qui sont aspirés. Son propre personnage entre par la droite, pour passer devant la caméra.
	local bodies: { Body } = {}
	for i, other in Players:GetPlayers() do
		local character = other.Character
		local root, humanoid = nil :: BasePart?, nil :: Humanoid?
		if character then
			root, humanoid = gather(character)
		end
		if not root or not root:IsDescendantOf(workspace) then
			continue
		end
		local fall: AnimationTrack? = nil
		local animator = humanoid and humanoid:FindFirstChildOfClass("Animator")
		if humanoid and animator and humanoid.RigType == Enum.HumanoidRigType.R15 then
			local animation = Instance.new("Animation")
			animation.AnimationId = FALL
			local track = animator:LoadAnimation(animation)
			track.Priority = Enum.AnimationPriority.Action4
			track.Looped = true
			fall = track
		end
		table.insert(bodies, {
			root = root,
			start = root.Position,
			phase = if other == player then math.rad(-35) else i * 2.4,
			server = root.CFrame,
			trail = makeTrail(root),
			fall = fall,
		})
	end
	local chunks: { Chunk } = {}
	for i = 1, CHUNKS do
		local size = 0.7 + 2 * math.random()
		local part = ghost("Chunk", Vector3.new(size, size * 0.8, size * 0.5), holder)
		part.Transparency = 0
		if ground then
			part.Material, part.Color = ground.Material, ground.Color:Lerp(Color3.new(), 0.3 * math.random())
		end
		local angle, far = math.random() * 2 * math.pi, arenaRadius * 0.9 * math.sqrt(math.random())
		table.insert(chunks, {
			part = part,
			start = floor + Vector3.new(math.cos(angle) * far, -size, math.sin(angle) * far), -- sort du sol
			phase = i * 2.4,
			delay = 0.2 * math.random(),
			axis = Random.new():NextUnitVector(),
		})
	end

	local limbs: { Limb }? = nil
	local glow: Highlight? = nil
	local waved = false
	local dived = false
	Sounds.play("HoleRumble")
	local began = os.clock()
	local cameraFrom = camera.CFrame
	local fov = camera.FieldOfView

	-- Retient ce que le serveur a écrit depuis la dernière image.
	local function listen(body: Body)
		if body.root.CFrame ~= body.written then
			body.server = body.root.CFrame
		end
	end

	local function moveBody(body: Body, t: number)
		local root = body.root
		if not root:IsDescendantOf(workspace) then
			return
		end
		listen(body)
		local w = (t - PULL_AT) / PULL_FOR
		if w <= 0 then
			return
		end
		if not body.trail.Enabled then
			body.trail.Enabled = true
			if body.fall then
				body.fall:Play(0.2)
			end
		end
		local position = BlackHole.path(frame, body.start, body.phase, w)
		-- Le corps se couche dans le sens de sa chute, tête la première.
		local ahead = BlackHole.path(frame, body.start, body.phase, w + 0.01) - position
		local up = Vector3.yAxis
		if ahead.Magnitude > 1e-3 then
			up = up:Lerp(ahead.Unit, smooth(w / 0.35)).Unit
		end
		local back = shot - position
		local right = up:Cross(back)
		right = if right.Magnitude > 1e-3 then right.Unit else frame.right
		local at = CFrame.fromMatrix(position, right, up)
		local character = root.Parent
		if filmed and character == player.Character and character and character:IsA("Model") and w > 0.3 then
			local mine = limbs or copyBody(character, root, holder)
			if not limbs then
				limbs = mine
				local copy = holder:FindFirstChild("Stretched")
				if copy then
					local shine = Instance.new("Highlight")
					shine.FillColor = HOT
					shine.OutlineTransparency = 1
					shine.DepthMode = Enum.HighlightDepthMode.Occluded
					shine.Parent = copy
					glow = shine
					-- La traînée continue sur la copie : le vrai personnage saute au centre du trou.
					local copyRoot = copy:FindFirstChild("HumanoidRootPart")
					for _, tip in { body.trail.Attachment0, body.trail.Attachment1 } do
						if tip and copyRoot then
							tip.Parent = copyRoot
						end
					end
				end
			end
			stretch(mine, at, 1 + STRETCH * smooth((w - 0.3) / 0.55))
			if glow then
				glow.FillTransparency = 1 - 0.75 * smooth((w - 0.35) / 0.5)
			end
			at = CFrame.new(center) -- le vrai, caché dans la boule
		end
		root.CFrame = at
		body.written = root.CFrame
	end

	local function update()
		local t = (os.clock() - began) / duration
		if t >= DIVE_AT and not dived then
			dived = true
			Sounds.play("HoleWhoosh")
		end
		-- Ouverture : dépasse sa taille puis se pose.
		local x = math.clamp((t - OPEN_AT) / OPEN_FOR, 0, 1) - 1
		local open = math.max(1 + 2.2 * x ^ 3 + 1.2 * x ^ 2, 0.001)
		local fade = smooth(t / LOOK_FOR)
		-- Du violet à la prochaine arène en passant par un éclat clair : mélangées, les deux couleurs font du gris.
		local shift = 2 * smooth((t - 0.35) / 0.35)
		local color = if shift < 1 then VIOLET:Lerp(HOT, shift) else HOT:Lerp(nextColor, shift - 1)
		local time = t * duration
		ball.Size = Vector3.one * RADIUS * 2 * open
		light.Color = color
		light.Brightness = 5 * open
		for i, disk in disks do
			local size = DISK * 2 * disk.size * open
			disk.part.Size = Vector3.new(size, 0.05, size)
			disk.part.CFrame = flat
				* CFrame.new(0, disk.lift, 0)
				* CFrame.Angles(0, -disk.speed * time * 2 * math.pi, 0)
			for _, label in disk.labels do
				label.ImageColor3 = if i == #disks then color:Lerp(HOT, 0.6) else color
			end
		end
		halo.Size = Vector3.new(1, 1, 0.05 / (RADIUS * HALO * 2)) * RADIUS * HALO * 2 * open
		haloImage.ImageColor3 = color:Lerp(HOT, 0.45)
		haloGui.Brightness = 2 + 0.25 * math.sin(time * 9) + 0.15 * math.sin(time * 23)
		shade.TintColor = Color3.new(1, 1, 1):Lerp(Color3.fromHex("b9a3e6"), fade)
		shade.Contrast = 0.12 * fade
		if sky then
			sky.GroupTransparency = 1 - fade
		end
		if not waved and t >= OPEN_AT then
			waved = true
			wave:Emit(1)
			streaks.Enabled = true
		end

		for _, body in bodies do
			moveBody(body, t)
		end
		for _, chunk in chunks do
			local w = (t - PULL_AT - chunk.delay) / PULL_FOR
			chunk.part.CFrame = CFrame.new(BlackHole.path(frame, chunk.start, chunk.phase, w))
				* CFrame.fromAxisAngle(chunk.axis, 9 * math.max(w, 0))
		end

		if filmed then
			local dive = math.clamp((t - DIVE_AT) / DIVE_FOR, 0, 1) ^ 2.4
			-- D'abord un peu sous le trou : l'arène reste visible en bas de l'écran.
			local aim = CFrame.lookAt(shot, center - Vector3.new(0, 9 * (1 - smooth((t - DIVE_AT) / 0.25)), 0))
			local at = cameraFrom:Lerp(aim, fade)
			local position = at.Position:Lerp(center - view.LookVector * RADIUS * 1.02, dive)
			camera.CFrame = CFrame.new(position) * at.Rotation * CFrame.Angles(0, 0, math.rad(28) * dive)
			camera.FieldOfView = fov + (78 - fov) * fade + 25 * smooth((t - 0.66) / 0.3)
		else
			camera.CFrame = cameraFrom -- sinon elle suivrait le personnage dans sa spirale
		end
	end

	-- Après Controllers/Camera (+ 1) et Controllers/Cinematic (+ 2).
	RunService:BindToRenderStep(STEP, Enum.RenderPriority.Camera.Value + 3, update)

	return function()
		RunService:UnbindFromRenderStep(STEP)
		if os.clock() - began < duration * 0.9 then -- la partie finit en route ; sinon le souffle s'éteint dans le noir
			Sounds.stop("HoleRumble")
			Sounds.stop("HoleWhoosh")
		end
		for _, body in bodies do
			if body.root.Parent then
				listen(body)
				body.root.CFrame = body.server
			end
			if body.fall then
				body.fall:Stop(0)
				body.fall:Destroy()
			end
			for _, end_ in { body.trail.Attachment0, body.trail.Attachment1 } do
				if end_ then
					end_:Destroy()
				end
			end
			body.trail:Destroy()
		end
		shade:Destroy()
		holder:Destroy()
	end
end

-- À appeler d'avance : sans leurs images, le trou s'ouvrirait vide.
function BlackHole.preload()
	Images.load({ DISK_IMAGE, HALO_IMAGE, WAVE_IMAGE, STREAK_IMAGE } :: { any })
end

return BlackHole
