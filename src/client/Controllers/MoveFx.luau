--!strict
-- Effets des gestes de base (Gwendal, 27/12), un seul style pour tous : cercles au pinceau, croissant blanc autour du
-- corps, filets blancs aux mains et aux pieds, copies dorées, poussière. Vus par tous, affichage seulement, aucun remote.
-- Chaque client regarde les animations jouées par tous les personnages (Roblox les montre déjà à tout le monde) :
-- saut, salto du double saut, dash en l'air, roulade, et les deux figures de base (les styles de la boutique gardent les
-- leurs, dans Controllers/FigureFx). Le dash au sol est lancé par Controllers/CharacterFx.
-- Pour son propre personnage, le même geste lance aussi son son (Sounds.move) et son effet de caméra (Camera.play).
-- Avec la carte Ressort, les bonds gardent les vagues de caoutchouc (Controllers/SpringFx et AirStepFx).
-- Les autres joueurs : moins de couches, pas de copies, rien au-delà de RANGE, et leurs effets s'effacent tout près de
-- moi comme leur corps (Controllers/NearFade) : on voit toujours les balles.

local ContentProvider = game:GetService("ContentProvider")
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Animations = require(script.Parent.Animations)
local Camera = require(script.Parent.Camera)
local Sounds = require(script.Parent.Sounds)

-- Images dessinées par calcul (art/gestes), publiées au nom du groupe.
local IMAGES = {
	ring = "rbxassetid://134224374188427",
	middle = "rbxassetid://80862844852763",
	heart = "rbxassetid://91939583376632",
	crescent = "rbxassetid://106444514902396",
}

-- Réglages visuels.
local WHITE = Color3.fromRGB(255, 252, 244)
local CREAM = Color3.fromRGB(255, 232, 196)
local SHADE = Color3.fromRGB(70, 42, 20) -- liseré foncé sous les images : lisible sur fond clair
local AMBER, GOLD = Color3.fromRGB(235, 80, 0), Color3.fromRGB(255, 135, 10) -- copies : le néon éclaircit
local RANGE = 90 -- studs : au-delà, aucun effet des autres joueurs
local NEAR, FAR = 9, 20 -- studs : effets des autres invisibles en dessous, entiers au-delà (comme NearFade)
local OTHER_OPACITY = 0.7 -- opacité des effets des autres joueurs, de loin
local FIRST_PERSON_OPACITY = 0.25 -- opacité de ses propres effets en première personne (sans copies dorées)
local MAX_OTHER_PLATES = 8 -- images des autres joueurs affichées en même temps
local MIN_GAP = 0.2 -- secondes entre deux gestes d'un autre joueur (un tricheur ne peut pas faire ramer les autres)
local FOOT_DELAYS = { 0.05, 0.12 } -- roue : pied droit puis pied gauche, après le contact avec le sol
local DASH_PUSH, DASH_END, SKID_END = 0.07, 0.25, 0.5 -- dash au sol : poussée, arrivée, reprise de la course (s)

type Layer = { image: string, size: number, spin: number, shade: boolean? }
type Picture = { label: ImageLabel, spin: number, flip: number, shade: boolean }
type View = { own: boolean, opacity: number }
type RingOptions = { life: number?, from: number?, to: number?, layers: { Layer }? }
type Rig = {
	hands: { Trail },
	feet: { Trail },
	arc: { Trail },
	tokens: { [string]: number },
	gesture: AnimationTrack?, -- geste dont les effets sont allumés
	swirl: (() -> ())?, -- croissant en cours : la fonction qui l'arrête
	lastAt: number,
}

local SWIRL: { Layer } = {
	{ image = IMAGES.ring, size = 1, spin = 200, shade = true },
	{ image = IMAGES.middle, size = 0.66, spin = -260 },
	{ image = IMAGES.heart, size = 0.36, spin = 420 },
}
local WAVE: { Layer } = {
	{ image = IMAGES.ring, size = 1, spin = 160, shade = true },
	{ image = IMAGES.middle, size = 0.74, spin = -120 },
}
local CRESCENT: { Layer } = { { image = IMAGES.crescent, size = 1, spin = 0, shade = true } }

local MoveFx = {}

local player = Players.LocalPlayer
local folder = Instance.new("Folder")
folder.Name = "MoveFx"
local rigs: { [Model]: Rig } = {}
local otherPlates = 0

local function bodyPart(character: Model, name: string): BasePart?
	local part = character:FindFirstChild(name)
	return if part and part:IsA("BasePart") then part else nil
end

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

-- Vue à la première personne : les effets de son propre corps passeraient devant la caméra et cacheraient les balles.
local function firstPerson(): boolean
	local camera = workspace.CurrentCamera
	return camera ~= nil and (camera.CFrame.Position - camera.Focus.Position).Magnitude < 2
end

-- Comment montrer les effets de ce personnage, ou nil s'il ne faut rien montrer.
local function viewOf(character: Model): View?
	if character == player.Character then
		return { own = true, opacity = if firstPerson() then FIRST_PERSON_OPACITY else 1 }
	end
	local root = bodyPart(character, "HumanoidRootPart")
	local mine = player.Character and bodyPart(player.Character, "HumanoidRootPart")
	local camera = workspace.CurrentCamera
	if not (root and camera) then
		return nil
	end
	if (camera.CFrame.Position - root.Position).Magnitude > RANGE then
		return nil
	end
	local near = if mine then math.clamp(((mine.Position - root.Position).Magnitude - NEAR) / (FAR - NEAR), 0, 1) else 1
	return if near > 0 then { own = false, opacity = near * OTHER_OPACITY } else nil
end

-- Point au sol sous le personnage.
local function feet(character: Model): Vector3
	local root, humanoid = bodyPart(character, "HumanoidRootPart"), character:FindFirstChildOfClass("Humanoid")
	if not (root and humanoid) then
		return character:GetPivot().Position
	end
	return root.Position - Vector3.new(0, humanoid.HipHeight + root.Size.Y / 2 - 0.08, 0)
end

-- Direction du geste : celle demandée au clavier pour soi, celle du déplacement pour les autres.
local function heading(character: Model, own: boolean): Vector3
	local root, humanoid = bodyPart(character, "HumanoidRootPart"), character:FindFirstChildOfClass("Humanoid")
	if not (root and humanoid) then
		return Vector3.zAxis
	end
	local move = flat(if own then humanoid.MoveDirection else root.AssemblyLinearVelocity)
	if move.Magnitude > 0.1 then
		return move.Unit
	end
	local look = flat(root.CFrame.LookVector)
	return if look.Magnitude > 0.1 then look.Unit else Vector3.zAxis
end

local function invisiblePart(size: Vector3, cframe: CFrame): Part
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.CastShadow = false
	part.Size = size
	part.CFrame = cframe
	part.Transparency = 1
	part.Parent = folder
	return part
end

-- Plaque invisible à deux faces qui porte les images. Pour les autres joueurs : deux couches au plus, sans liseré.
local function plate(
	view: View,
	cframe: CFrame,
	size: number,
	layers: { Layer },
	brightness: number
): (Part?, { Picture })
	local pictures: { Picture } = {}
	if not view.own then
		if otherPlates >= MAX_OTHER_PLATES then
			return nil, pictures
		end
		otherPlates += 1
	end
	local part = invisiblePart(Vector3.new(size, size, 0.05), cframe)
	for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
		local gui = Instance.new("SurfaceGui")
		gui.Face = face
		gui.LightInfluence = 0
		gui.Brightness = brightness
		gui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
		gui.CanvasSize = Vector2.new(512, 512)
		gui.Parent = part
		local flip = if face == Enum.NormalId.Back then -1 else 1
		for i, layer in layers do
			if not view.own and i > 2 then
				break
			end
			local shades: { boolean } = if layer.shade and view.own then { true, false } else { false }
			for _, shade in shades do
				local label = Instance.new("ImageLabel")
				label.BackgroundTransparency = 1
				label.AnchorPoint = Vector2.new(0.5, 0.5)
				label.Position = UDim2.fromScale(0.5, 0.5)
				local scale = layer.size * (if shade then 1.035 else 1)
				label.Size = UDim2.fromScale(scale, scale)
				label.Image = layer.image
				label.ImageColor3 = if shade then SHADE else WHITE
				label.ZIndex = if shade then 1 else 2
				if flip < 0 then -- même dessin, vu de derrière
					label.ImageRectOffset = Vector2.new(512, 0)
					label.ImageRectSize = Vector2.new(-512, 512)
				end
				label.Parent = gui
				table.insert(pictures, { label = label, spin = layer.spin, flip = flip, shade = shade })
			end
		end
	end
	return part, pictures
end

local function removePlate(view: View, part: Part)
	part:Destroy()
	if not view.own then
		otherPlates -= 1
	end
end

-- Cercles qui s'ouvrent sur place, perpendiculaires à `normal`. Ils ne suivent pas le corps.
local function rings(view: View, center: Vector3, normal: Vector3, options: RingOptions?)
	local o: RingOptions = options or {}
	local life, from, to = o.life or 0.34, o.from or 1, o.to or 4.4
	local up = if math.abs(normal.Y) > 0.9 then Vector3.xAxis else Vector3.yAxis
	local part, pictures = plate(view, CFrame.lookAt(center, center + normal, up), from * 2, o.layers or SWIRL, 2.4)
	if not part then
		return
	end
	local seed, start = math.random() * 360, os.clock()
	local connection: RBXScriptConnection? = nil
	local function render()
		local k = (os.clock() - start) / life
		if k >= 1 then
			if connection then
				connection:Disconnect()
			end
			removePlate(view, part)
			return
		end
		local radius = from + (to - from) * (1 - (1 - k) ^ 2.6)
		part.Size = Vector3.new(radius * 2, radius * 2, 0.05)
		local fade = math.clamp((k - 0.35) / 0.65, 0, 1) ^ 1.3
		for _, picture in pictures do
			picture.label.Rotation = (seed + picture.spin * k * life / 0.34) * picture.flip
			local transparency = if picture.shade then 0.55 + 0.45 * fade else fade
			picture.label.ImageTransparency = 1 - (1 - transparency) * view.opacity
		end
	end
	connection = RunService.RenderStepped:Connect(render)
	render()
end

-- Croissant blanc accroché au corps, qui tourne avec lui entre `from` et `to` secondes. "Waist" : vrille (side = sens) ;
-- "Flip" : salto.
local function swirl(
	view: View,
	character: Model,
	rig: Rig,
	axis: "Waist" | "Flip",
	from: number,
	to: number,
	side: number?
)
	if rig.swirl then
		rig.swirl()
	end
	local torso = bodyPart(character, "LowerTorso")
	if not torso then
		return
	end
	local radius = if axis == "Flip" then 2.9 else 2.35
	local offset = if axis == "Flip"
		then CFrame.new(0.85, 0.5, 0) * CFrame.Angles(0, -math.pi / 2, 0) * CFrame.Angles(0, 0, math.rad(200))
		else CFrame.new(0, 0.35, 0) * CFrame.Angles(math.pi / 2 * (side or 1), 0, 0)
	local part, pictures = plate(view, torso.CFrame * offset, radius * 2, CRESCENT, 2.2)
	if not part then
		return
	end
	local start = os.clock()
	local connection: RBXScriptConnection? = nil
	local function stop()
		if connection then
			connection:Disconnect()
			connection = nil
			removePlate(view, part)
		end
		if rig.swirl == stop then
			rig.swirl = nil
		end
	end
	local function render()
		local t = os.clock() - start
		if t > to + 0.1 or not torso:IsDescendantOf(workspace) then
			stop()
			return
		end
		part.CFrame = torso.CFrame * offset
		local alpha = math.clamp((t - from) / 0.05, 0, 1) * math.clamp(1 - (t - to) / 0.1, 0, 1) * view.opacity
		for _, picture in pictures do
			picture.label.ImageTransparency = 1 - alpha * (if picture.shade then 0.4 else 0.95)
		end
	end
	connection = RunService.RenderStepped:Connect(render)
	rig.swirl = stop
	render()
end

-- `dense` : nuage plus opaque et plus long.
local function dust(view: View, position: Vector3, count: number, size: number, dense: boolean?)
	local function clear(transparency: number): number
		return 1 - (1 - transparency) * view.opacity
	end
	local base = invisiblePart(Vector3.new(1, 0.2, 1), CFrame.new(position))
	local emitter = Instance.new("ParticleEmitter")
	emitter.Texture = "rbxasset://textures/particles/smoke_main.dds"
	emitter.Color = ColorSequence.new(Color3.fromRGB(240, 222, 196), Color3.fromRGB(225, 200, 170))
	emitter.Size = NumberSequence.new(0.5 * size, 1.9 * size)
	emitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, clear(if dense then 0.2 else 0.5)),
		NumberSequenceKeypoint.new(0.4, clear(if dense then 0.45 else 0.68)),
		NumberSequenceKeypoint.new(1, 1),
	})
	emitter.Lifetime = if dense then NumberRange.new(0.32, 0.5) else NumberRange.new(0.25, 0.42)
	emitter.Speed = NumberRange.new(2, 6)
	emitter.SpreadAngle = Vector2.new(75, 75)
	emitter.Rotation = NumberRange.new(0, 360)
	emitter.RotSpeed = NumberRange.new(-60, 60)
	emitter.Drag = 5
	emitter.Rate = 0
	emitter.EmissionDirection = Enum.NormalId.Top
	emitter.Parent = base
	emitter:Emit(if view.own then count else math.ceil(count / 2))
	Debris:AddItem(base, 0.6)
end

-- Copie dorée et translucide de son propre corps, laissée sur place.
local function ghost(character: Model, color: Color3, transparency: number, life: number)
	for _, child in character:GetChildren() do
		if not child:IsA("BasePart") or child.Name == "HumanoidRootPart" then
			continue
		end
		local copy = child:Clone()
		copy:ClearAllChildren()
		copy.Anchored = true
		copy.CanCollide = false
		copy.CanTouch = false
		copy.CanQuery = false
		copy.CastShadow = false
		copy.Material = Enum.Material.Neon
		copy.Color = color
		copy.Transparency = transparency
		if copy:IsA("MeshPart") then
			copy.TextureID = ""
		end
		copy.CFrame = child.CFrame
		copy.Parent = folder
		TweenService
			:Create(copy, TweenInfo.new(life, Enum.EasingStyle.Sine, Enum.EasingDirection.In), { Transparency = 1 })
			:Play()
		Debris:AddItem(copy, life + 0.02)
	end
end

-- Copies réparties sur le geste, de l'ambre à l'or. `going` : le geste est encore en cours.
local function ghosts(
	view: View,
	character: Model,
	going: () -> boolean,
	first: number,
	step: number,
	count: number,
	transparency: number,
	life: number
)
	if not view.own or firstPerson() then
		return
	end
	task.spawn(function()
		for i = 1, count do
			task.wait(if i == 1 then first else step)
			if not (character.Parent and going()) then
				return
			end
			ghost(character, AMBER:Lerp(GOLD, (i - 1) / (count - 1)), transparency, life)
		end
	end)
end

-- Filets ----------------------------------------------------------------------------------------------------------------

local function trail(
	parent: BasePart,
	a: Vector3,
	b: Vector3,
	color: Color3,
	life: number,
	transparency: number,
	tip: number
): Trail
	local top, bottom = Instance.new("Attachment"), Instance.new("Attachment")
	top.Name, bottom.Name = "MoveFxTop", "MoveFxBottom"
	top.Position, bottom.Position = a, b
	top.Parent, bottom.Parent = parent, parent
	local new = Instance.new("Trail")
	new.Name = "MoveFxTrail"
	new.Attachment0 = top
	new.Attachment1 = bottom
	new.Color = ColorSequence.new(color)
	new.WidthScale = NumberSequence.new(1, tip)
	new.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, transparency),
		NumberSequenceKeypoint.new(0.55, transparency + (1 - transparency) * 0.3),
		NumberSequenceKeypoint.new(1, 1),
	})
	new.Lifetime = life
	new.MinLength = 0.05
	new.FaceCamera = true
	new.LightEmission = 0.35
	new.LightInfluence = 0
	new.Enabled = false
	new.Parent = parent
	return new
end

-- Position, largeur et durée de chaque filet ; les autres joueurs n'ont que le premier.
local HAND_LINES = { { -0.26, 0.14, 0.5 }, { 0.04, 0.09, 0.44 }, { 0.24, 0.05, 0.32 } }
local FOOT_LINES = { { 0.3, 0.2, 0.42 }, { 0, 0.11, 0.36 }, { -0.3, 0.06, 0.28 } }

-- Filets d'un personnage, créés une fois, à son premier geste (nil s'il n'est pas encore chargé).
local function rigOf(character: Model, own: boolean): Rig?
	local existing = rigs[character]
	if existing then
		return existing
	end
	local rig: Rig = { hands = {}, feet = {}, arc = {}, tokens = {}, lastAt = -math.huge }
	local lines = if own then 3 else 1
	local limbs: { { hand: BasePart, foot: BasePart } } = {}
	for _, side in { "Left", "Right" } do
		local hand, foot = bodyPart(character, side .. "Hand"), bodyPart(character, side .. "Foot")
		if not (hand and foot) then
			return nil
		end
		table.insert(limbs, { hand = hand, foot = foot })
	end
	for _, limb in limbs do
		for i = 1, lines do
			local line = HAND_LINES[i]
			local at, half = Vector3.new(0, -0.15, line[1]), Vector3.new(0, line[2] / 2, 0)
			table.insert(rig.hands, trail(limb.hand, at - half, at + half, WHITE, line[3], 0.05, 0.15))
			line = FOOT_LINES[i]
			at, half = Vector3.new(line[1], -0.1, 0), Vector3.new(line[2] / 2, 0, 0)
			table.insert(rig.arc, trail(limb.foot, at - half, at + half, WHITE, line[3], 0.08, 0.2))
		end
		if own then
			local left, right = Vector3.new(-0.28, 0, 0.3), Vector3.new(0.28, 0, 0.3)
			table.insert(rig.feet, trail(limb.foot, left, right, CREAM, 0.42, 0.5, 0.8))
		end
	end
	rigs[character] = rig
	return rig
end

-- Allume un groupe de filets pendant `seconds` (0 : l'éteint).
local function lines(rig: Rig, name: "hands" | "feet" | "arc", seconds: number)
	local token = (rig.tokens[name] or 0) + 1
	rig.tokens[name] = token
	local group: { Trail } = if name == "hands" then rig.hands elseif name == "feet" then rig.feet else rig.arc
	for _, item in group do
		item.Enabled = seconds > 0
	end
	if seconds > 0 then
		task.delay(seconds, function()
			if rig.tokens[name] == token then
				lines(rig, name, 0)
			end
		end)
	end
end

-- Durée des filets des pieds : 1 = normale.
local function arcLife(rig: Rig, scale: number)
	for i, item in rig.arc do
		item.Lifetime = FOOT_LINES[(i - 1) % (#rig.arc // 2) + 1][3] * scale
	end
end

local function stopAll(rig: Rig)
	rig.gesture = nil
	lines(rig, "hands", 0)
	lines(rig, "feet", 0)
	lines(rig, "arc", 0)
	if rig.swirl then
		rig.swirl()
	end
end

-- Gestes ----------------------------------------------------------------------------------------------------------------

type Gesture = (view: View, character: Model, rig: Rig, track: AnimationTrack) -> ()

local function hasSpring(character: Model): boolean
	local owner = Players:GetPlayerFromCharacter(character)
	local bonus = owner and owner:GetAttribute("JumpBonus")
	return typeof(bonus) == "number" and bonus > 0
end

local function jump(side: number): Gesture
	return function(view, character, rig)
		swirl(view, character, rig, "Waist", 0.02, 0.4, side)
		if view.own then
			Camera.play("Jump")
		end
		if hasSpring(character) then
			return -- vagues et « boing » : Controllers/SpringFx
		end
		rings(view, feet(character), Vector3.yAxis)
		if view.own then
			Sounds.move("Jump")
		end
	end
end

local function salto(view: View, character: Model, rig: Rig)
	swirl(view, character, rig, "Flip", 0.08, 0.4)
	if view.own then
		Camera.play("Salto")
	end
	if hasSpring(character) then
		return -- Controllers/AirStepFx
	end
	rings(view, feet(character) - Vector3.new(0, 0.5, 0), Vector3.yAxis)
	if view.own then
		Sounds.move("Salto")
	end
end

-- Dash en l'air : trois ondes face au vol qui claquent l'une après l'autre, copies, filets et rubans.
local function airDash(view: View, character: Model, rig: Rig, track: AnimationTrack)
	local root = bodyPart(character, "HumanoidRootPart")
	if not root then
		return
	end
	local position, direction = root.Position, heading(character, view.own)
	rings(view, position + direction * 0.5, direction, { from = 1.4, to = 3.8, life = 0.17 })
	if view.own then
		task.delay(0.03, rings, view, position + direction * 2.4, direction, { from = 1.4, to = 4.6, life = 0.2 })
		Camera.play("AirDash", 1, direction)
		Sounds.move("AirDash")
	end
	task.delay(0.06, rings, view, position, direction, { from = 2.4, to = 6.4, life = 0.22, layers = WAVE })
	lines(rig, "hands", 0.62)
	lines(rig, "feet", 0.55)
	ghosts(view, character, function()
		return track.IsPlaying
	end, 0.04, 0.062, 4, 0.6, 0.26)
end

-- Figures de base. Réception : au vrai contact avec le sol pour soi, au repère Impact de l'animation pour les autres.
local function figure(
	character: Model,
	view: View,
	track: AnimationTrack,
	sound: Sounds.Move,
	landing: (direction: Vector3) -> ()
): (Vector3, () -> boolean)
	local root, humanoid = bodyPart(character, "HumanoidRootPart"), character:FindFirstChildOfClass("Humanoid")
	local look = if root then flat(root.CFrame.LookVector) else Vector3.zAxis -- Controllers/Figures vient de le tourner
	local direction = if look.Magnitude > 0.1 then look.Unit else Vector3.zAxis
	local flying, start = true, os.clock()
	local connections: { RBXScriptConnection } = {}
	local function finish()
		flying = false
		for _, connection in connections do
			connection:Disconnect()
		end
	end
	local function land()
		if not flying then
			return
		end
		finish()
		if view.own then
			Sounds.move((sound .. "Land") :: Sounds.Move)
			Camera.play("FigureLand")
		end
		landing(direction)
	end
	if not view.own then
		table.insert(connections, track:GetMarkerReachedSignal("Impact"):Connect(land))
	end
	table.insert(
		connections,
		track.Stopped:Connect(function()
			if flying and view.own then
				Sounds.cut(sound, 0.08) -- interrompue en l'air (dash, touché)
			end
			finish()
		end)
	)
	if view.own and humanoid then
		table.insert(
			connections,
			humanoid.StateChanged:Connect(function(_, new)
				if
					os.clock() - start > 0.15
					and (new == Enum.HumanoidStateType.Landed or new == Enum.HumanoidStateType.Running)
				then
					land()
				end
			end)
		)
		Sounds.move(sound)
	end
	return direction, function()
		return flying
	end
end

-- Plongeon : poussée au sol, le corps traverse une onde en montant, croissant pendant le retournement ; à la réception,
-- cercle sous les mains et terre soulevée le long du roulé.
local function dive(view: View, character: Model, rig: Rig, track: AnimationTrack)
	local direction, flying = figure(character, view, track, "Dive", function(way)
		local ground = feet(character)
		rings(view, ground + way * 0.8, Vector3.yAxis, { from = 0.8, to = 3.8, life = 0.28 })
		dust(view, ground + way * 0.8, 7, 1.4, true)
		for i = 1, if view.own then 3 else 1 do
			task.delay(0.07 * i, function()
				if character.Parent and track.IsPlaying then
					dust(view, feet(character) - way * 0.8, 3, 1.2, true)
				end
			end)
		end
	end)
	rings(view, feet(character), Vector3.yAxis, { from = 0.8, to = 4 })
	dust(view, feet(character) - direction * 0.6, 6, 1.2, true)
	lines(rig, "hands", 0.85)
	arcLife(rig, 0.5) -- la caméra suit de près : un filet trop long lui passerait sous le nez
	lines(rig, "arc", 0.62)
	swirl(view, character, rig, "Flip", 0.2, 0.56)
	task.delay(0.15, function()
		local torso = bodyPart(character, "UpperTorso")
		if torso and flying() then
			local normal = (direction + Vector3.yAxis * 0.5).Unit
			local wave: RingOptions = { from = 1.4, to = 4.2, life = 0.26, layers = WAVE }
			rings(view, torso.Position + direction * 2.2, normal, wave)
		end
	end)
	ghosts(view, character, flying, 0.09, 0.09, 3, 0.8, 0.18) -- légères : vues de dos, elles passent devant le joueur
end

-- Roue : les pieds dessinent l'arc, croissant dans le plan de la rotation ; chaque pied fait son cercle en se posant.
local function wheel(view: View, character: Model, rig: Rig, track: AnimationTrack)
	local direction, flying = figure(character, view, track, "Wheel", function()
		for i, name in { "RightFoot", "LeftFoot" } do -- le pied droit touche en premier
			task.delay(FOOT_DELAYS[i], function()
				local foot = bodyPart(character, name)
				if not foot then
					return
				end
				local at = Vector3.new(foot.Position.X, feet(character).Y, foot.Position.Z)
				local size = if i == 1 then 2.4 else 3.4
				rings(view, at, Vector3.yAxis, { from = 0.5, to = size, life = 0.24, layers = WAVE })
				dust(view, at, if i == 1 then 4 else 6, 1.2, true)
			end)
		end
	end)
	rings(view, feet(character), Vector3.yAxis, { from = 0.8, to = 4 })
	dust(view, feet(character) - direction * 0.6, 6, 1.2, true)
	lines(rig, "hands", 0.6)
	arcLife(rig, 1)
	lines(rig, "arc", 0.68)
	swirl(view, character, rig, "Flip", 0.06, 0.56)
	ghosts(view, character, flying, 0.1, 0.12, 4, 0.66, 0.28)
end

local GESTURES: { [string]: Gesture } = {
	Jump = jump(1),
	JumpLeft = jump(-1),
	SaltoAvant = salto,
	PasDAir = airDash,
	JumpOverCourt = dive,
	RoueSautee = wheel,
	Roll = function(view, character, rig)
		dust(view, feet(character), 7, 1.5)
		lines(rig, "hands", 0.45)
		if view.own then
			Sounds.move("Roll")
		end
	end,
	ReceptionSalto = function(view, character)
		dust(view, feet(character), 7, 1.5)
		if view.own then
			Sounds.move("Land")
		end
	end,
}

-- Dash au sol : cercle sous le pied d'appel, deux ondes creuses qui restent au point de départ (sans le cœur plein : le
-- joueur reste visible à travers), copies, filets, poussière, puis la terre soulevée par le dérapage.
function MoveFx.dash(character: Model)
	local view = viewOf(character)
	local root = bodyPart(character, "HumanoidRootPart")
	local rig = if view then rigOf(character, view.own) else nil
	if not (view and root and rig) then
		return
	end
	stopAll(rig)
	local own = view.own
	local position, direction = root.Position, heading(character, own)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local function skidding(): boolean
		return Animations.isPlaying("Dash") and humanoid ~= nil and humanoid.FloorMaterial ~= Enum.Material.Air
	end
	if own then
		Camera.play("Dash", 1, direction)
		Sounds.move("Dash")
	end
	rings(view, feet(character), Vector3.yAxis, { from = 0.8, to = 3.6, life = 0.26 })
	dust(view, feet(character) - direction * 0.8, 7, 1.2, true)
	task.delay(DASH_PUSH, function()
		rings(view, position - direction * 0.4, direction, { from = 1.2, to = 3.8, life = 0.18, layers = WAVE })
		if own then
			local wave: RingOptions = { from = 1.8, to = 5, life = 0.21, layers = WAVE }
			task.delay(0.035, rings, view, position - direction * 1.6, direction, wave)
		end
		if rig.gesture == nil then -- pas déjà enchaîné sur un saut
			lines(rig, "hands", SKID_END - DASH_PUSH)
			lines(rig, "feet", 0.36)
		end
		-- Plus légères qu'en l'air : vues de dos, elles passent devant le joueur.
		ghosts(view, character, skidding, 0.02, 0.055, 3, 0.72, 0.2)
	end)
	if own then
		task.spawn(function()
			local start = os.clock()
			task.wait(DASH_PUSH + 0.03)
			while os.clock() - start < SKID_END and character.Parent and skidding() do
				local arriving = os.clock() - start > DASH_END
				local ground = feet(character) - direction * 1.3
				dust(view, ground, if arriving then 5 else 2, if arriving then 1.45 else 1, true)
				task.wait(0.05)
			end
		end)
	end
end

local function onPlayed(character: Model, track: AnimationTrack)
	local gesture = GESTURES[Animations.nameOf(track) or ""]
	if not gesture then
		return
	end
	local view = viewOf(character)
	local rig = if view then rigOf(character, view.own) else nil
	if not (view and rig) then
		return
	end
	local now = os.clock()
	if not view.own and now - rig.lastAt < MIN_GAP then
		return
	end
	rig.lastAt = now
	stopAll(rig)
	rig.gesture = track
	track.Stopped:Once(function()
		if rig.gesture == track then
			stopAll(rig)
		end
	end)
	gesture(view, character, rig, track)
end

-- Fin contour blanc de son propre personnage. Un personnage n'affiche qu'un contour à la fois : le nôtre s'efface devant
-- les autres (carte joker, touché, Fantôme, silhouette d'un style ou d'une emote), rangés eux aussi dans le personnage.
-- On le sort du personnage au lieu de régler Enabled : les scènes (Mogged, BlackHole) s'en servent pour tout cacher.
local function outline(character: Model)
	local line = Instance.new("Highlight")
	line.Name = "MoveFxOutline"
	line.FillTransparency = 1
	line.OutlineColor = Color3.new(1, 1, 1)
	line.DepthMode = Enum.HighlightDepthMode.Occluded
	line.Parent = character
	local connection: RBXScriptConnection
	connection = RunService.Heartbeat:Connect(function()
		if not character:IsDescendantOf(workspace) then
			connection:Disconnect()
			line:Destroy()
			return
		end
		local free = true
		for _, child in character:GetChildren() do
			if child:IsA("Highlight") and child ~= line then
				free = false
			end
		end
		line.Parent = if free then character else folder
	end)
end

local function watchCharacter(character: Model)
	local humanoid = character:WaitForChild("Humanoid", 10)
	local animator = humanoid and humanoid:WaitForChild("Animator", 10)
	if not (animator and animator:IsA("Animator")) then
		return
	end
	local played = animator.AnimationPlayed:Connect(function(track: AnimationTrack)
		onPlayed(character, track)
	end)
	local removed: RBXScriptConnection
	removed = character.AncestryChanged:Connect(function()
		if not character:IsDescendantOf(workspace) then
			played:Disconnect()
			removed:Disconnect()
			local rig = rigs[character]
			if rig then
				stopAll(rig)
				rigs[character] = nil
			end
		end
	end)
	if character == player.Character then
		outline(character)
		-- Une copie presque invisible à l'arrivée : sans elle, le premier dash n'affiche que la tête (corps pas chargé).
		task.delay(1, ghost, character, GOLD, 0.98, 1)
	end
end

local characterAdded: { [Player]: RBXScriptConnection } = {}

local function watchPlayer(target: Player)
	if target.Character then
		task.spawn(watchCharacter, target.Character)
	end
	characterAdded[target] = target.CharacterAdded:Connect(watchCharacter)
end

function MoveFx.start()
	folder.Parent = workspace
	Players.PlayerAdded:Connect(watchPlayer)
	Players.PlayerRemoving:Connect(function(target)
		local connection = characterAdded[target]
		if connection then
			connection:Disconnect()
			characterAdded[target] = nil
		end
	end)
	for _, target in Players:GetPlayers() do
		watchPlayer(target)
	end
	-- Un cercle vit 0,3 s : sans ça, les premiers gestes finissent avant l'arrivée de leurs images.
	local images: { any } = {}
	for _, image in IMAGES do
		if image ~= "" then
			table.insert(images, image)
		end
	end
	ContentProvider:PreloadAsync(images)
end

return MoveFx
