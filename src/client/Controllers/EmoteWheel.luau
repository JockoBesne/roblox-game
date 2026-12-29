--!strict
-- Roue d'emotes (partout, aussi pendant une manche ; jamais pendant l'exercice de l'arène libre) : les emotes
-- des emplacements du vestiaire, et celle de l'aura si elle en a une (Shared/Util/Equipped.wheel). Jouées par
-- Controllers/Emotes.
-- - Garder la touche « Emote » (G, croix vers le bas), viser avec la souris ou le stick droit, relâcher : l'emote part.
-- - Téléphone : garder le bouton rond et glisser le doigt ; ou un simple appui, puis toucher une emote.
-- - Ordinateur : aussi un petit bouton en bas à droite, puis cliquer une emote.
-- - Appui bref sur la touche, sans viser : arrête l'emote en cours, sinon joue la première.
-- Dans chaque bulle, un sosie du personnage fait l'emote (Controllers/CosmeticDemo.copyOf) ; sur téléphone, seul celui
-- de la bulle visée bouge, les autres gardent la pose.

local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Cartoon = require(script.Parent.Cartoon)
local Catalog = require(ReplicatedStorage.Shared.Catalog)
local Config = require(ReplicatedStorage.Shared.Config)
local CosmeticDemo = require(script.Parent.CosmeticDemo)
local Emotes = require(script.Parent.Emotes)
local Equipped = require(ReplicatedStorage.Shared.Util.Equipped)
local Freeze = require(script.Parent.Freeze)
local Settings = require(script.Parent.Settings)
local Shop = require(script.Parent.Shop)
local Sparkles = require(script.Parent.Sparkles)
local Texts = require(ReplicatedStorage.Shared.Texts)
local TouchButtons = require(script.Parent.TouchButtons)
local XPBar = require(script.Parent.XPBar)

local ACTION = "Emote"
local STICK = "EmoteWheelStick"
local TAP = 0.25 -- secondes : plus court, c'est un appui bref
local MOVED = 14 -- px à parcourir avant que la souris ou le doigt vise
local DEAD = 0.3 -- centre de la roue qui ne vise rien, en part du rayon
local GROW = TweenInfo.new(0.16, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
local SHRINK = TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
local BULBS = 20 -- ampoules du bord
local ORBIT = 0.302 -- distance des bulles au centre, en part de la largeur de la roue
local BUBBLE = 0.25 -- largeur d'une bulle, idem
local BULB = Color3.fromHex("fff6c8")

type Disc = {
	button: TextButton,
	scale: UIScale,
	edge: UIStroke,
	glow: ImageLabel,
	rays: ImageLabel,
	colors: Cartoon.Pair,
	track: AnimationTrack?,
}

-- finger : doigt qui tient le bouton ; stick : direction du stick droit ; held : la touche est encore tenue.
type Wheel = {
	root: TextButton,
	center: Vector2,
	radius: number,
	pop: UIScale,
	discs: { Disc },
	hub: Frame,
	pointer: Frame,
	name: TextLabel,
	ids: { string },
	picked: number?,
	from: Vector2,
	finger: InputObject?,
	stick: Vector2?,
	held: boolean,
	openedAt: number,
}

local EmoteWheel = {}

local player = Players.LocalPlayer
local gui: ScreenGui
local button: TextButton
local cap: Frame
local wheel: Wheel? = nil
local ids: { string } = {} -- emotes de la roue ; vide : rien à jouer, ou exercice en cours

-- Un menu ou le choix des cartes bonus occupe l'écran.
local function busy(): boolean
	return Freeze.held() or player:FindFirstChildOfClass("PlayerGui"):FindFirstChild("BonusCards") ~= nil
end

local function close(chosen: number?)
	local open = wheel
	wheel = nil
	if not open then
		return
	end
	ContextActionService:UnbindAction(STICK)
	local root = open.root
	root.Modal, root.Active, root.Interactable = false, false, false -- la souris et les clics reviennent tout de suite
	TweenService:Create(root, SHRINK, { BackgroundTransparency = 1 }):Play()
	local disc = chosen and open.discs[chosen]
	if disc then -- gerbe d'étoiles là où était la bulle
		local burst = Instance.new("Frame")
		burst.Name = "Burst"
		burst.BackgroundTransparency = 1
		burst.AnchorPoint = Vector2.new(0.5, 0.5)
		local size = disc.button.AbsoluteSize
		local at = disc.button.AbsolutePosition + size / 2 - gui.AbsolutePosition
		burst.Position = UDim2.fromOffset(at.X, at.Y)
		burst.Size = UDim2.fromOffset(open.radius * 2, open.radius * 2)
		burst.Parent = gui
		Sparkles.burst(burst, Vector2.new(0.5, 0.5), disc.colors, 2)
		task.delay(1.2, burst.Destroy, burst)
	end
	local shrink = TweenService:Create(open.pop, SHRINK, { Scale = 0 })
	shrink.Completed:Once(function()
		root:Destroy()
	end)
	shrink:Play()
end

local function choose(index: number)
	local id = ids[index]
	if not wheel then
		return -- déjà en train de se fermer
	end
	close(index)
	if id then
		Emotes.play(id)
	end
end

local function lively(): boolean
	return UserInputService.PreferredInput ~= Enum.PreferredInput.Touch
end

local function pick(open: Wheel, index: number?)
	if open.picked == index then
		return
	end
	open.picked = index
	for i, disc in open.discs do
		local on = i == index
		local scale = if on then 1.15 elseif index then 0.92 else 1
		TweenService:Create(disc.scale, GROW, { Scale = scale }):Play()
		TweenService:Create(disc.glow, GROW, { ImageTransparency = if on then 0 else 1 }):Play()
		TweenService:Create(disc.rays, GROW, { ImageTransparency = if on then 0.25 else 1 }):Play()
		disc.edge.Color = if on then Color3.new(1, 1, 1) else Cartoon.INK
		disc.button.ZIndex = if on then 5 else 4
		if disc.track and not lively() then
			disc.track:AdjustSpeed(if on then 1 else 0)
		end
	end
	local item = index and Catalog.byId[open.ids[index]]
	open.name.Text = if item then Cartoon.upper(item.name) else Texts.ShopCategories.Emotes
	Cartoon.paint(open.hub, if index then open.discs[index].colors else Cartoon.YELLOW, true)
	open.pointer.Visible = index ~= nil
	if index then -- l'étoile fait le tour du centre par le plus court chemin
		local turn = ((index - 1) / #open.ids * 360 - open.pointer.Rotation + 180) % 360 - 180
		TweenService:Create(open.pointer, GROW, { Rotation = open.pointer.Rotation + turn }):Play()
	end
end

local function circle(parent: Instance, class: string, name: string, x: number, y: number, size: number): any
	local disc = Instance.new(class) :: any
	disc.Name = name
	if class == "TextButton" then
		disc.Text = ""
		disc.AutoButtonColor = false
		disc.Selectable = false
	end
	disc.BorderSizePixel = 0
	disc.AnchorPoint = Vector2.new(0.5, 0.5)
	disc.Position = UDim2.fromScale(x, y)
	disc.Size = UDim2.fromScale(size, size)
	disc.Parent = parent
	Cartoon.corner(disc, UDim.new(0.5, 0))
	return disc
end

-- Dessin de Controllers/XPBar centré dans `parent`, de côté `size` × sa largeur.
local function picture(parent: Instance, sprite: { number }, size: number, z: number, colors: Cartoon.Pair): ImageLabel
	local image = XPBar.picture(parent, sprite, Vector2.zero, 0, z, colors)
	image.Position = UDim2.fromScale(0.5, 0.5)
	image.Size = UDim2.fromScale(size, size)
	return image
end

-- Animation sans fin, arrêtée quand l'image est détruite.
local function forever(image: GuiObject, info: TweenInfo, goal: { [string]: any })
	local tween = TweenService:Create(image, info, goal)
	image.Destroying:Connect(function()
		tween:Cancel()
	end)
	tween:Play()
end

-- Reflet de verre, en haut à gauche d'un rond.
local function shiny(parent: Instance)
	local glint = Instance.new("Frame")
	glint.Name = "Glint"
	glint.BorderSizePixel = 0
	glint.BackgroundColor3 = Color3.new(1, 1, 1)
	glint.BackgroundTransparency = 0.35
	glint.AnchorPoint = Vector2.new(0.5, 0.5)
	glint.Position = UDim2.fromScale(0.21, 0.23)
	glint.Size = UDim2.fromScale(0.2, 0.075)
	glint.Rotation = -44
	glint.ZIndex = 2
	glint.Parent = parent
	Cartoon.corner(glint, UDim.new(0.5, 0))
end

-- Sosie du personnage qui fait l'emote dans sa bulle.
local function doll(disc: Disc, id: string)
	local character = player.Character
	local original = character and character:FindFirstChildOfClass("Humanoid")
	if not (character and original and original.RootPart and original.Health > 0) then
		return
	end
	local copy = CosmeticDemo.copyOf(character)
	local root = copy:FindFirstChild("HumanoidRootPart")
	local humanoid = copy:FindFirstChildOfClass("Humanoid")
	local animator = humanoid and humanoid:FindFirstChildOfClass("Animator")
	if not (root and root:IsA("BasePart") and humanoid and animator) then
		copy:Destroy()
		return
	end
	humanoid.EvaluateStateMachine = false
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None

	local view = Instance.new("ViewportFrame")
	view.Name = "Doll"
	view.BackgroundTransparency = 1
	view.AnchorPoint = Vector2.new(0.5, 1)
	view.Position = UDim2.fromScale(0.5, 0.97)
	view.Size = UDim2.fromScale(1.06, 1.06) -- la tête et les mains dépassent un peu de la bulle
	view.Ambient = Color3.fromRGB(175, 168, 195)
	view.LightColor = Color3.fromRGB(255, 250, 240)
	view.LightDirection = Vector3.new(0.5, -1, 0.9)
	view.ZIndex = 3
	local ground = humanoid.HipHeight + root.Size.Y / 2 -- du milieu du corps aux pieds
	local tall = ground * 1.95 -- la tête et les bras levés tiennent
	local eye = Instance.new("Camera")
	eye.FieldOfView = 25
	local middle = Vector3.new(0, tall / 2 - ground, 0)
	local back = tall / 2 / math.tan(math.rad(eye.FieldOfView / 2))
	eye.CFrame = CFrame.lookAt(middle + Vector3.new(0, 0.04, -1) * back, middle)
	eye.Parent = view
	view.CurrentCamera = eye
	local world = Instance.new("WorldModel")
	world.Parent = view
	copy:PivotTo(CFrame.identity) -- regarde vers -Z, donc vers la caméra
	copy.Parent = world
	view.Parent = disc.button

	local animation = Instance.new("Animation")
	animation.AnimationId = Config.Emotes[id].Loop
	local track = animator:LoadAnimation(animation)
	track.Looped = true
	track:Play(0)
	disc.track = track
	if not lively() then
		while track.Length == 0 and view.Parent do
			task.wait()
		end
		track.TimePosition = track.Length * 0.4 -- une pose qui montre le geste
		track:AdjustSpeed(if disc.edge.Color == Cartoon.INK then 0 else 1)
	end
end

-- `at` : centre voulu (la souris) ; nil : le milieu de l'écran.
local function show(at: Vector2?, finger: InputObject?, held: boolean)
	close()
	if busy() then
		return
	end
	local screen = gui.AbsoluteSize
	local radius = math.clamp(math.min(screen.X, screen.Y) * 0.4, 118, 250)
	local margin = Vector2.one * math.min(radius * 1.1, math.min(screen.X, screen.Y) / 2)
	local center = (at or screen / 2):Max(margin):Min(screen - margin)

	local root = Instance.new("TextButton") -- arrête les clics (figure) et libère la souris
	root.Name = "Wheel"
	root.Text = ""
	root.AutoButtonColor = false
	root.Selectable = false
	root.Modal = true
	root.BackgroundColor3 = Color3.fromHex("0b0820")
	root.BackgroundTransparency = 1
	root.Size = UDim2.fromScale(1, 1)
	root.Parent = gui
	root.Activated:Connect(function()
		close()
	end)

	TweenService:Create(root, TweenInfo.new(0.2), { BackgroundTransparency = 0.6 }):Play()

	local body = Instance.new("Frame")
	body.Name = "Body"
	body.BackgroundTransparency = 1
	body.AnchorPoint = Vector2.new(0.5, 0.5)
	body.Position = UDim2.fromOffset(center.X, center.Y)
	body.Size = UDim2.fromOffset(radius * 2, radius * 2)
	body.Parent = root
	local pop = Instance.new("UIScale")
	pop.Scale = 0.6
	pop.Parent = body
	TweenService:Create(pop, GROW, { Scale = 1 }):Play()

	-- Bord doré et ses ampoules, qui s'allument une sur deux.
	local thin = radius < 170
	local rim = circle(body, "TextButton", "Rim", 0.5, 0.5, 1)
	rim.Activated:Connect(function()
		close()
	end)
	Cartoon.paint(rim, Cartoon.YELLOW)
	Cartoon.outline(rim, if thin then 3 else 4)
	for i = 1, BULBS do
		local angle = i / BULBS * 2 * math.pi
		local bulb = circle(body, "Frame", "Bulb", 0.5 + math.sin(angle) * 0.478, 0.5 - math.cos(angle) * 0.478, 0.022)
		bulb.BackgroundColor3 = BULB
		bulb.ZIndex = 2
		local blink = TweenInfo.new(0.55, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true, i % 2 * 0.55)
		forever(bulb, blink, { BackgroundColor3 = Color3.fromHex("d9691a") })
	end

	-- Fond violet, avec des rayons doux qui tournent et des étoiles.
	local plate = circle(body, "Frame", "Plate", 0.5, 0.5, 0.91)
	plate.ZIndex = 3
	Cartoon.paint(plate, { Color3.fromHex("4a378c"), Cartoon.WINDOW[2] })
	Cartoon.outline(plate, if thin then 2 else 3)
	local beams = picture(plate, XPBar.RAYS, 0.98, 1, Cartoon.VIOLET)
	beams.ImageTransparency = 0.72
	forever(beams, TweenInfo.new(40, Enum.EasingStyle.Linear, Enum.EasingDirection.In, -1), { Rotation = 360 })
	local halo = picture(plate, XPBar.GLOW, 0.8, 1, Cartoon.VIOLET)
	halo.ImageTransparency = 0.55
	local stars = circle(plate, "Frame", "Stars", 0.5, 0.5, 0.7)
	stars.BackgroundTransparency = 1
	Sparkles.twinkle(stars, 8, Cartoon.WHITE, 2)

	-- Bouton du centre : le nom de l'emote visée, et l'étoile qui la montre.
	local pointer = Instance.new("Frame")
	pointer.Name = "Pointer"
	pointer.BackgroundTransparency = 1
	pointer.AnchorPoint = Vector2.new(0.5, 0.5)
	pointer.Position = UDim2.fromScale(0.5, 0.5)
	pointer.Size = UDim2.fromScale(0.27, 0.27)
	pointer.Visible = false
	pointer.ZIndex = 7
	pointer.Parent = body
	local star = picture(pointer, XPBar.STAR, 0.3, 1, { Color3.new(1, 1, 1), Cartoon.YELLOW[1] })
	star.Position = UDim2.fromScale(0.5, 0.02)
	local hub = circle(body, "Frame", "Hub", 0.5, 0.5, 0.25)
	hub.ZIndex = 6
	Cartoon.paint(hub, Cartoon.YELLOW, true)
	Cartoon.outline(hub, if thin then 3 else 4)
	shiny(hub)
	local name = Cartoon.label(hub, "Name", Texts.ShopCategories.Emotes, 30, nil, if thin then 2 else 3)
	name.TextWrapped = true
	name.AnchorPoint = Vector2.new(0.5, 0.5)
	name.Position = UDim2.fromScale(0.5, 0.46)
	name.Size = UDim2.fromScale(0.86, 0.54)

	local discs: { Disc } = {}
	for i, id in ids do
		local angle = (i - 1) / #ids * 2 * math.pi
		local item = Catalog.byId[id]
		local colors = Shop.RARITY[item.rarity]
		local disc = circle(body, "TextButton", id, 0.5, 0.5, 0)
		disc.ZIndex = 4
		-- Les bulles sortent du centre l'une après l'autre.
		TweenService
			:Create(
				disc,
				TweenInfo.new(0.26, Enum.EasingStyle.Back, Enum.EasingDirection.Out, 0, false, (i - 1) * 0.025),
				{
					Position = UDim2.fromScale(0.5 + math.sin(angle) * ORBIT, 0.5 - math.cos(angle) * ORBIT),
					Size = UDim2.fromScale(BUBBLE, BUBBLE),
				}
			)
			:Play()
		disc.BackgroundTransparency = 1
		local glow = picture(disc, XPBar.GLOW, 1.7, 0, colors)
		glow.ImageTransparency = 1
		local rays = picture(disc, XPBar.RAYS, 1.45, 0, { Color3.new(1, 1, 1), colors[1] })
		rays.ImageTransparency = 1
		forever(rays, TweenInfo.new(9, Enum.EasingStyle.Linear, Enum.EasingDirection.In, -1), { Rotation = 360 })
		local ball = circle(disc, "Frame", "Ball", 0.5, 0.5, 1)
		ball.ZIndex = 1
		Cartoon.paint(ball, { colors[1]:Lerp(Color3.new(1, 1, 1), 0.25), colors[2] })
		local edge = Cartoon.outline(ball, if thin then 3 else 4)
		local shine = picture(ball, XPBar.GLOW, 0.95, 1, Cartoon.WHITE) -- lumière derrière le personnage
		shine.ImageTransparency = 0.45
		shiny(ball)
		local tag = Instance.new("Frame")
		tag.Name = "Tag"
		tag.BorderSizePixel = 0
		tag.AnchorPoint = Vector2.new(0.5, 0.5)
		tag.Position = UDim2.fromScale(0.5, 0.88)
		tag.Size = UDim2.fromScale(0.98, 0.25)
		tag.ZIndex = 4
		tag.Parent = disc
		Cartoon.paint(tag, Cartoon.WINDOW)
		Cartoon.corner(tag, UDim.new(0.5, 0))
		Cartoon.outline(tag, 2, colors[1])
		local label = Cartoon.label(tag, "Label", Cartoon.upper(item.name), 18, nil, 0)
		label.AnchorPoint = Vector2.new(0.5, 0.5)
		label.Position = UDim2.fromScale(0.5, 0.5)
		label.Size = UDim2.fromScale(0.88, 0.74)
		local scale = Instance.new("UIScale")
		scale.Parent = disc
		disc.Activated:Connect(function()
			choose(i)
		end)
		discs[i] = { button = disc, scale = scale, edge = edge, glow = glow, rays = rays, colors = colors, track = nil }
	end
	task.spawn(function() -- un sosie par image : la roue s'ouvre sans à-coup
		for i, id in ids do
			task.wait()
			if not wheel or wheel.root ~= root then
				return
			end
			task.spawn(doll, discs[i], id)
		end
	end)

	wheel = {
		root = root,
		center = center,
		radius = radius,
		pop = pop,
		discs = discs,
		hub = hub,
		pointer = pointer,
		name = name,
		ids = ids,
		picked = nil,
		from = if finger
			then Vector2.new(finger.Position.X, finger.Position.Y)
			else UserInputService:GetMouseLocation(),
		finger = finger,
		stick = nil,
		held = held,
		openedAt = os.clock(),
	}
	-- Au-dessus de la caméra de Roblox, qui se sert aussi du stick droit.
	ContextActionService:BindActionAtPriority(STICK, function(_, _, input)
		if wheel then
			wheel.stick = Vector2.new(input.Position.X, -input.Position.Y)
		end
		return Enum.ContextActionResult.Sink
	end, false, Enum.ContextActionPriority.High.Value + 1, Enum.KeyCode.Thumbstick2)
end

local function aim()
	local open = wheel
	if not open then
		return
	elseif busy() then
		close() -- un menu vient de s'ouvrir
		return
	end
	local direction: Vector2
	if open.stick then
		if open.stick.Magnitude < 0.5 then
			return -- stick relâché avant le bouton : le choix reste
		end
		direction = open.stick
	elseif open.finger then
		if not open.held then
			return -- appui bref : le joueur touche une emote
		end
		direction = Vector2.new(open.finger.Position.X, open.finger.Position.Y) - open.from
		if direction.Magnitude < MOVED * 2 then
			pick(open, nil)
			return
		end
	else
		local mouse = UserInputService:GetMouseLocation()
		direction = mouse - open.center
		if direction.Magnitude < open.radius * DEAD or (mouse - open.from).Magnitude < MOVED then
			pick(open, nil)
			return
		end
	end
	pick(open, Equipped.sector(direction.X, direction.Y, #open.ids))
end

local function release()
	local open = wheel
	if not open or not open.held then
		return
	end
	aim() -- dernière position
	open.held = false
	if open.picked then
		choose(open.picked)
	elseif not open.finger and os.clock() - open.openedAt > TAP then -- au doigt : la roue reste ouverte, il touche une emote
		close()
	elseif Emotes.playing() then
		close()
		Emotes.stop()
	elseif not open.finger then
		choose(1)
	end
end

local function onAction(_: string, state: Enum.UserInputState, input: InputObject): Enum.ContextActionResult
	-- Menu ouvert, ou bouton choisi avec la croix de la manette : la touche ne sert pas à l'emote.
	if not wheel and (busy() or GuiService.SelectedObject) then
		return Enum.ContextActionResult.Pass
	end
	local touch = input.UserInputType == Enum.UserInputType.Touch
	if state == Enum.UserInputState.Begin then
		if wheel then
			close() -- roue laissée ouverte par un appui bref
		elseif touch then
			show(nil, input, true)
			local watch: RBXScriptConnection
			watch = input:GetPropertyChangedSignal("UserInputState"):Connect(function() -- même hors du bouton
				if input.UserInputState == Enum.UserInputState.End then
					watch:Disconnect()
					release()
				elseif input.UserInputState == Enum.UserInputState.Cancel then
					watch:Disconnect()
					close()
				end
			end)
		else
			local gamepad = input.UserInputType.Name:sub(1, 7) == "Gamepad"
			show(if gamepad then nil else UserInputService:GetMouseLocation(), nil, true)
		end
	elseif not touch then
		if state == Enum.UserInputState.End then
			release()
		elseif state == Enum.UserInputState.Cancel then
			close()
		end
	end
	return Enum.ContextActionResult.Sink
end

-- Relie la touche et les boutons aux emotes de la roue ; rien sans emote, ou pendant
-- l'exercice de l'arène libre (une emote l'arrêterait).
local bound = ""
local function bind()
	ids = if player:GetAttribute("ExerciseSince") ~= nil
		then {}
		else Equipped.wheel(Equipped.decode(player:GetAttribute("Equipped")))
	button.Visible = #ids > 0 and UserInputService.PreferredInput == Enum.PreferredInput.KeyboardAndMouse
	local settings = Settings.get()
	Cartoon.setText(cap, Settings.label(settings.Keys.Emote))
	local wanted = if #ids > 0 then `{table.concat(ids, " ")} {settings.Keys.Emote} {settings.Pad.Emote}` else ""
	if wanted == bound then
		return
	end
	bound = wanted
	close()
	if #ids == 0 then
		ContextActionService:UnbindAction(ACTION)
		return
	end
	Emotes.preload(ids)
	ContextActionService:BindAction(ACTION, onAction, true, table.unpack(Settings.inputs("Emote")))
	ContextActionService:SetTitle(ACTION, "Emote")
	TouchButtons.place(ACTION, 0.3, -0.75, 0.6) -- au-dessus du saut, à droite de la figure
end

function EmoteWheel.start()
	gui = Instance.new("ScreenGui")
	gui.Name = "EmoteWheel"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true -- mêmes coordonnées que la souris
	gui.DisplayOrder = 9 -- sous les menus
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = player:WaitForChild("PlayerGui")
	button = Cartoon.button(gui, "Open", Texts.ShopCategories.Emotes, Cartoon.YELLOW, 18)
	button.AnchorPoint = Vector2.new(1, 1)
	button.Position = UDim2.new(1, -10, 1, -10)
	button.Size = UDim2.fromOffset(138, 44)
	local text = button:FindFirstChild("Label") :: TextLabel
	text.Position, text.Size = UDim2.fromScale(0.63, 0.44), UDim2.fromScale(0.62, 0.56)
	cap = Instance.new("Frame") -- la touche, sur une capsule blanche
	cap.BorderSizePixel = 0
	cap.AnchorPoint = Vector2.new(0.5, 0.5)
	cap.Position = UDim2.fromScale(0.17, 0.44)
	cap.Size = UDim2.fromOffset(30, 27)
	cap.Parent = button
	Cartoon.paint(cap, Cartoon.WHITE, true)
	Cartoon.corner(cap, UDim.new(0.3, 0))
	Cartoon.outline(cap, 2)
	local key = Cartoon.label(cap, "Label", "", 18, Cartoon.INK, 0)
	key.AnchorPoint = Vector2.new(0.5, 0.5)
	key.Position = UDim2.fromScale(0.5, 0.42)
	key.Size = UDim2.fromScale(0.86, 0.7)
	button.Selectable = false
	button.Activated:Connect(function()
		show(nil, nil, false)
	end)

	RunService.RenderStepped:Connect(aim)
	bind()
	Settings.changed.connect(bind)
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(bind)
	player:GetAttributeChangedSignal("Equipped"):Connect(bind)
	player:GetAttributeChangedSignal("ExerciseSince"):Connect(bind)
	player:GetAttributeChangedSignal("Alive"):Connect(function()
		close() -- éliminé, ou la manche commence
	end)
end

return EmoteWheel
