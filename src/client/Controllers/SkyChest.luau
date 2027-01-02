--!strict
-- Hub : le grand coffre au sommet du parcours du ciel (Workspace.Hub.SkyTrial.Chest, pose : blender/parcours_sommet.luau).
-- Le serveur reçoit l'invite, tire et enregistre l'objet (Systems/SkyTrial), puis envoie ChestOpened comme pour un coffre de
-- la boutique. Ici, affichage seulement : le joueur frappe le coffre cinq fois, un cristal pousse à chaque coup, la lumière
-- monte jusqu'à la rareté de l'objet, tout s'éteint, il explose en colonne de lumière ; Controllers/ChestOpening montre
-- alors la carte. Coffre déjà ouvert (attribut SkyGift) : couvercle levé, plus d'invite.
-- La caméra s'écrit par-dessus celle de Roblox (comme Controllers/Cinematic). « Effets de caméra » à 0 : ni secousse, ni zoom.

local GuiService = game:GetService("GuiService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Admin = require(script.Parent.Admin)
local Catalog = require(ReplicatedStorage.Shared.Catalog)
local ChestClimb = require(ReplicatedStorage.Shared.Util.ChestClimb)
local ChestOpening = require(script.Parent.ChestOpening)
local Freeze = require(script.Parent.Freeze)
local Images = require(script.Parent.Images)
local Settings = require(script.Parent.Settings)
local ShinyText = require(script.Parent.ShinyText)
local Sounds = require(script.Parent.Sounds)
local Texts = require(ReplicatedStorage.Shared.Texts)

local SkyChest = { Place = "Hub" } -- hub seulement (Shared/Bootstrap)

-- Réglages visuels (le graphiste peut les ajuster ici). Durées en secondes, tailles en studs.
local GLOW = "rbxasset://textures/particles/explosion01_implosion_main.dds"
local STAR = "rbxasset://textures/particles/sparkles_main.dds"
local WAVE = "rbxassetid://105870742326979" -- onde de choc, 4 × 4 images (art/trainees/OndeChoc1.png)
local CORONA = "rbxassetid://140319658232366" -- couronne de lumière (art/coffres/Eclipse.png)
local WHITE, NIGHT = Color3.new(1, 1, 1), Color3.fromHex("5b3f9e")
local PLAIN = { Gold = true, Deep = true, Ivory = true, Inside = true, Rock = true } -- gardent leur couleur ; le reste prend celle de la lumière
local TAPS = ChestClimb.TAPS
local NOTES = { 0, 2, 4, 7, 9, 12, 14, 16, 19 } -- demi-tons, comme dans ChestOpening
local OPENS: { Sounds.Name } = { "ChestOpen1", "ChestOpen2", "ChestOpen3", "ChestOpen4", "ChestOpen5" }
local GAP = 0.32 -- entre deux coups
local CALM, HUSH = 0.6, 0.9 -- après le 5e coup, puis tout s'éteint
local WIDE, DIVE = 2.9, 0.45 -- plan large, puis la caméra plonge dans le coffre
local BACK = 0.8 -- retour au joueur
local OPEN = math.rad(112) -- couvercle levé
local FOLD, DROOP = math.rad(28), math.rad(24) -- ailes repliées vers l'avant et baissées, coffre fermé
local REST = 0.3 -- taille des cristaux au repos
local MOUTH = 3.6 -- hauteur de la bouche du coffre
local TALL = 600 -- colonne de lumière
local SHARDS = if UserInputService.TouchEnabled then 8 else 14
local STEP = "SkyChest"

local player = Players.LocalPlayer

local function ease(u: number, style: Enum.EasingStyle, direction: Enum.EasingDirection?): number
	return TweenService:GetValue(math.clamp(u, 0, 1), style, direction or Enum.EasingDirection.Out)
end

local function ghost(parent: Instance, size: Vector3, cf: CFrame): Part
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanCollide, part.CanTouch, part.CanQuery, part.CastShadow = false, false, false, false
	part.Transparency = 1
	part.Size, part.CFrame = size, cf
	part.Parent = parent
	return part
end

type Burst = {
	texture: string,
	size: NumberSequence,
	life: NumberRange,
	speed: NumberRange,
	spread: number?,
	pull: number?,
	light: number?,
	glow: number?,
	drag: number?,
	fade: number?,
	flat: boolean?,
}

local function emitter(parent: Instance, look: Burst): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Enabled = false
	e.Texture, e.Size, e.Lifetime, e.Speed = look.texture, look.size, look.life, look.speed
	e.SpreadAngle = Vector2.new(look.spread or 180, look.spread or 180)
	e.Acceleration = Vector3.new(0, look.pull or 0, 0)
	e.LightEmission, e.Brightness = look.light or 1, look.glow or 2
	e.LightInfluence, e.Drag = 0, look.drag or 0
	e.Rotation, e.RotSpeed = NumberRange.new(0, 360), NumberRange.new(-60, 60)
	e.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, look.fade or 0),
		NumberSequenceKeypoint.new(0.6, math.max(look.fade or 0, 0.2)),
		NumberSequenceKeypoint.new(1, 1),
	})
	if look.texture == WAVE then
		e.FlipbookLayout, e.FlipbookMode = Enum.ParticleFlipbookLayout.Grid4x4, Enum.ParticleFlipbookMode.OneShot
	end
	if look.flat then
		e.Orientation = Enum.ParticleOrientation.VelocityPerpendicular
		e.RotSpeed = NumberRange.new(0)
	end
	e.Parent = parent
	return e
end

local function fire(e: ParticleEmitter, count: number, a: Color3, b: Color3?)
	e.Color = ColorSequence.new(a, b or a)
	e:Emit(count)
end

-- Disque de lumière à plat (couronne), visible des deux côtés.
local function disc(parent: Instance, cf: CFrame): (Part, { ImageLabel })
	local part = ghost(parent, Vector3.new(1, 0.05, 1), cf)
	local images = {}
	for _, face in { Enum.NormalId.Top, Enum.NormalId.Bottom } do
		local gui = Instance.new("SurfaceGui")
		gui.Face, gui.SizingMode = face, Enum.SurfaceGuiSizingMode.FixedSize
		gui.CanvasSize, gui.LightInfluence, gui.Brightness = Vector2.new(512, 512), 0, 2.5
		gui.Parent = part
		local image = Instance.new("ImageLabel")
		image.BackgroundTransparency, image.Size, image.Image = 1, UDim2.fromScale(1, 1), CORONA
		image.Parent = gui
		table.insert(images, image)
	end
	return part, images
end

type Stage = {
	home: CFrame, -- pied du coffre, avant vers -Z
	body: Model,
	lid: Model,
	hinge: CFrame, -- depuis home
	wings: { { model: Model, joint: CFrame, side: number } }, -- joint : depuis home ; side : 1 = vers +X
	spires: { Model },
	rays: { BasePart },
	shard: BasePart, -- petit cristal lumineux, copié pour les éclats
	painted: { { part: BasePart, color: Color3 } },
}

local function pose(stage: Stage, offset: CFrame, angle: number)
	stage.body:PivotTo(stage.home * offset)
	stage.lid:PivotTo(stage.home * offset * stage.hinge * CFrame.Angles(angle, 0, 0))
	local shut = 1 - angle / OPEN -- les ailes se déplient avec le couvercle
	for _, wing in stage.wings do
		local turn = CFrame.Angles(0, wing.side * FOLD * shut, 0) * CFrame.Angles(0, 0, wing.side * DROOP * shut)
		wing.model:PivotTo(stage.home * offset * wing.joint * turn)
	end
end

local function paint(stage: Stage, color: Color3)
	for _, p in stage.painted do
		p.part.Color = p.color:Lerp(color, 0.8)
	end
end

local function read(chest: Instance): Stage?
	local body, lid = chest:WaitForChild("Body", 10), chest:WaitForChild("Lid", 10)
	local spires, rays = chest:WaitForChild("Spires", 10), chest:WaitForChild("Rays", 10)
	local wings = chest:WaitForChild("Wings", 10)
	if not (body and body:IsA("Model") and lid and lid:IsA("Model") and spires and rays and wings) then
		return nil
	end
	local home = body:GetPivot()
	local stage: Stage = {
		home = home,
		body = body,
		lid = lid,
		hinge = home:ToObjectSpace(lid:GetPivot()),
		wings = {},
		spires = {},
		rays = {},
		shard = (spires:WaitForChild("1"):WaitForChild("Sommet_SpireLight") :: BasePart):Clone(),
		painted = {},
	}
	for i = 1, TAPS do
		stage.spires[i] = spires:WaitForChild(tostring(i)) :: Model
		stage.rays[i] = rays:WaitForChild(tostring(i)) :: BasePart
	end
	for _, side in { 1, -1 } do
		local model = wings:WaitForChild(if side > 0 then "Right" else "Left") :: Model
		table.insert(stage.wings, { model = model, joint = home:ToObjectSpace(model:GetPivot()), side = side })
	end
	for _, part in chest:GetDescendants() do
		local kind = if part:IsA("BasePart") then string.match(part.Name, "(%u%l+)$") else nil
		if kind and part:IsA("BasePart") and not PLAIN[kind] then
			table.insert(stage.painted, { part = part, color = part.Color })
		end
	end
	return stage
end

local function show(stage: Stage, opening: ChestOpening.Opening, finished: () -> ())
	local home = stage.home
	local rank = table.find(Catalog.rarities, opening.item.rarity) or 3
	local rng = Random.new()
	local levels = ChestClimb.levels(rank, function()
		return rng:NextNumber()
	end)
	local strength = Settings.get().CameraFx
	local lights = ChestOpening.LIGHTS

	local fx = Instance.new("Folder")
	fx.Name = "SkyChestFx"
	fx.Parent = Workspace
	local tint = Instance.new("ColorCorrectionEffect")
	tint.Name = "SkyChestTint"
	tint.Parent = Lighting

	local heart = ghost(fx, Vector3.new(6, 1, 3), home * CFrame.new(0, MOUTH, 0))
	local ground = ghost(fx, Vector3.new(10, 0.2, 10), home * CFrame.new(0, 0.3, 0))
	local lamp = Instance.new("PointLight")
	lamp.Range, lamp.Brightness, lamp.Shadows = 45, 0, false
	lamp.Parent = heart
	local S, K = NumberSequence.new, NumberSequenceKeypoint.new
	local sparks = emitter(heart, {
		texture = STAR,
		size = S(1.4, 0),
		life = NumberRange.new(0.5, 1.2),
		speed = NumberRange.new(14, 34),
		pull = -30,
		glow = 4,
	})
	local flare = emitter(heart, {
		texture = GLOW,
		size = S({ K(0, 5), K(0.2, 16), K(1, 10) }),
		life = NumberRange.new(0.3),
		speed = NumberRange.new(0),
		fade = 0.25,
	})
	local ring = emitter(ground, {
		texture = WAVE,
		size = S(16, 34),
		life = NumberRange.new(0.5),
		speed = NumberRange.new(0.05),
		spread = 0,
		glow = 3,
		flat = true,
	})
	local dust = emitter(ground, { -- fumée sombre : la lumière se détache dessus
		texture = GLOW,
		size = S(5, 15),
		life = NumberRange.new(0.8, 1.6),
		speed = NumberRange.new(12, 30),
		light = 0,
		glow = 1,
		drag = 3,
		fade = 0.45,
	})
	local gather = emitter(ghost(fx, Vector3.one * 26, home * CFrame.new(0, MOUTH, 0)), { -- aspirée avant l'explosion
		texture = STAR,
		size = S(0.3, 1.3),
		life = NumberRange.new(0.5, 0.8),
		speed = NumberRange.new(16, 22),
		glow = 5,
	})
	gather.Shape, gather.ShapeStyle, gather.ShapeInOut =
		Enum.ParticleEmitterShape.Sphere, Enum.ParticleEmitterShapeStyle.Surface, Enum.ParticleEmitterShapeInOut.Inward
	local blast = emitter(heart, { -- l'explosion
		texture = STAR,
		size = S({ K(0, 3.5), K(0.7, 2), K(1, 0) }),
		life = NumberRange.new(1.4, 2.8),
		speed = NumberRange.new(45, 100),
		pull = -45,
		glow = 6,
		drag = 0.8,
	})
	local shock = emitter(ground, {
		texture = WAVE,
		size = S(30, 150),
		life = NumberRange.new(0.9),
		speed = NumberRange.new(0.05),
		spread = 0,
		glow = 4,
		flat = true,
	})
	local column: { Part } = {}
	for i = 1, 3 do
		local part = ghost(fx, Vector3.one, home)
		part.Shape, part.Material = Enum.PartType.Cylinder, Enum.Material.Neon
		column[i] = part
	end
	local seal, sealImages = disc(fx, home * CFrame.new(0, -0.45, 0)) -- tourne au sol, grandit à chaque coup
	local crown, crownImages = disc(fx, home * CFrame.new(0, 90, 0)) -- s'ouvre dans le ciel
	-- Éclats de cristal qui montent autour du coffre.
	local shards: { { part: BasePart, turn: number, far: number, high: number, spin: Vector3, out: Vector3 } } = {}
	for i = 1, SHARDS do
		local part = stage.shard:Clone()
		part.Size *= rng:NextNumber(0.35, 0.8)
		part.Transparency, part.Parent = 1, fx
		shards[i] = {
			part = part,
			turn = i / SHARDS * 2 * math.pi,
			far = rng:NextNumber(6.5, 9.5),
			high = rng:NextNumber(1, 6),
			spin = rng:NextUnitVector(),
			out = (rng:NextUnitVector() + Vector3.new(0, 0.7, 0)) * rng:NextNumber(35, 80),
		}
	end
	-- Feux d'artifice du plan large : heure après l'explosion, place, couleur.
	local rockets: { { at: number, e: ParticleEmitter, color: Color3 } } = {}
	for i = 1, 7 do
		local angle, side = (i - 4) * 0.42, rng:NextNumber(0.85, 1.15)
		local spot = ghost(
			fx,
			Vector3.one,
			home * CFrame.new(math.sin(angle) * 48 * side, rng:NextNumber(22, 50), math.cos(angle) * 34)
		)
		rockets[i] = {
			at = 0.5 + i * 0.3,
			color = lights[(i + rank) % 5 + 1],
			e = emitter(spot, {
				texture = STAR,
				size = S({ K(0, 2.6), K(0.6, 1.8), K(1, 0) }),
				life = NumberRange.new(1, 1.7),
				speed = NumberRange.new(22, 30),
				pull = -14,
				glow = 3,
				light = 0.6,
				drag = 1.5,
			}),
		}
	end

	-- Écran : tout toucher compte, « TOUCHE ! » en haut, l'éclair blanc.
	local gui = Instance.new("ScreenGui")
	gui.Name, gui.IgnoreGuiInset, gui.ResetOnSpawn = "SkyChest", true, false
	gui.DisplayOrder, gui.ZIndexBehavior = 39, Enum.ZIndexBehavior.Sibling -- sous ChestOpening
	local veil = Instance.new("TextButton")
	veil.Text, veil.AutoButtonColor, veil.Modal = "", false, true
	veil.BorderSizePixel, veil.BackgroundTransparency, veil.Size = 0, 1, UDim2.fromScale(1, 1)
	veil.BackgroundColor3 = WHITE
	local noFrame = Instance.new("Frame")
	noFrame.BackgroundTransparency = 1
	veil.SelectionImageObject = noFrame
	veil.Parent = gui
	local square = Instance.new("Frame")
	square.AnchorPoint, square.Position = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5)
	square.Size, square.BackgroundTransparency = UDim2.fromScale(1, 1), 1
	Instance.new("UIAspectRatioConstraint").Parent = square
	square.Parent = gui
	local word = ShinyText.word(square, "Tap", Texts.ChestTap, 2)
	word.frame.Position = UDim2.fromScale(0.5, 0.12)
	gui.Parent = player:WaitForChild("PlayerGui")

	-- Menus et compteurs cachés pendant le spectacle.
	local hidden: { ScreenGui } = {}
	for _, other in (player:WaitForChild("PlayerGui")):GetChildren() do
		if other:IsA("ScreenGui") and other ~= gui and other.Enabled then
			other.Enabled = false
			table.insert(hidden, other)
		end
	end

	local clock, queued, ready = 0, 0, 1.1 -- la caméra arrive d'abord
	local taps, level, lastTap = 0, 0, -10
	local hushAt, burstAt, cardAt = math.huge, math.huge, math.huge
	local burst, carded, over = false, false, math.huge
	local color, shake = lights[3], 0
	local function advance()
		if taps + queued < TAPS and clock > 0.5 then
			queued += 1
		end
	end
	veil.Activated:Connect(advance)
	local release = Freeze.hold("SkyChest", advance)
	if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
		GuiService.SelectedObject = veil
	end

	local function hit()
		taps += 1
		lastTap, ready = clock, clock + GAP
		local before = level
		level = levels[taps]
		color = lights[level]
		shake = 0.25 + 0.1 * taps + 0.1 * level
		Sounds.play("ChestKnock")
		Sounds.play("ChestNote", 2 ^ (NOTES[taps + level - 1] / 12))
		if level > before and taps > 1 then
			Sounds.play(if level == 5 then "ChestEclipse" elseif level == 4 then "ChestDawn" else "ChestEvolve")
			fire(shock, 1, color)
			shake += 0.4
		end
		paint(stage, color)
		fire(ring, 1, color, WHITE)
		fire(flare, 1, color)
		fire(sparks, 12 + 6 * taps, WHITE, color)
		fire(dust, 5, NIGHT, Color3.new())
		if taps == TAPS then
			hushAt = clock + CALM + (if level > before and level >= 4 then 0.8 else 0)
			burstAt = hushAt + HUSH
			cardAt = burstAt + WIDE + DIVE
		end
	end

	local function explode()
		burst, shake = true, 2.2
		Sounds.play(OPENS[rank])
		Sounds.play("AuraBoom")
		fire(blast, 70, color:Lerp(WHITE, 0.4), color)
		fire(blast, 20, WHITE)
		fire(flare, 3, WHITE, color)
		fire(shock, 1, WHITE, color)
		task.delay(0.15, fire, shock, 1, color)
		task.delay(0.35, fire, shock, 1, lights[3])
		fire(dust, 24, NIGHT, Color3.new())
		gather.Enabled = false
	end

	-- Place de la caméra et point regardé, depuis le pied du coffre.
	local function shot(): (Vector3, Vector3, number)
		local swing = 0.5 * math.sin(clock * 0.35) + 0.25
		local far = 19 - 1.2 * taps + 1.5 * ease((clock - lastTap) / 0.4, Enum.EasingStyle.Quad)
		local from, to, fov =
			Vector3.new(math.sin(swing) * far, 5.5, -math.cos(swing) * far), Vector3.new(0, 4.6, 0), 60
		if clock >= hushAt then -- on se penche dessus, au ras du sol
			local u = ease((clock - hushAt) / HUSH, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
			from = from:Lerp(Vector3.new(4, 2.2, -11), u)
			to, fov = to:Lerp(Vector3.new(0, 5.5, 0), u), 60 - 14 * u
		end
		if burst then -- projetée en arrière : la colonne tient dans l'image
			local since = clock - burstAt
			local u = ease(since / 0.55, Enum.EasingStyle.Quart)
			local drift = 0.12 + since * 0.09
			local wide = Vector3.new(math.sin(drift) * 72, 12 + since * 3, -math.cos(drift) * 72)
			from, to, fov = from:Lerp(wide, u), to:Lerp(Vector3.new(0, 25, 0), u), 46 + 24 * u
			local dive = ease((since - WIDE) / DIVE, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
			from, to = from:Lerp(Vector3.new(0, 11, -9), dive), to:Lerp(Vector3.new(0, 4, 0), dive)
		end
		return from, to, fov
	end

	-- Cache le personnage, son aura et son nom. Repassé de temps en temps : une pièce ou un personnage neufs comptent.
	local veiled, nextVeil = false, 0
	local function veilSelf(on: boolean)
		if on == veiled and (not on or clock < nextVeil) then
			return
		end
		veiled, nextVeil = on, clock + 0.3
		if player.Character then
			Admin.paint(player.Character, on)
		end
	end

	local closed = false
	local function close()
		closed = true
		veilSelf(false)
		RunService:UnbindFromRenderStep(STEP)
		release()
		if GuiService.SelectedObject == veil then
			GuiService.SelectedObject = nil
		end
		gui:Destroy()
		for _, other in hidden do
			other.Enabled = true
		end
		fx:Destroy()
		tint:Destroy()
		for i, spire in stage.spires do
			spire:ScaleTo(REST)
			stage.rays[i].Transparency = 0.7
		end
		finished()
	end

	local function frame(dt: number): any
		clock += math.min(dt, 1 / 15)
		if queued > 0 and clock >= ready then
			queued -= 1
			hit()
		end
		if not burst and clock >= burstAt then
			explode()
		end
		local since = clock - lastTap -- depuis le dernier coup
		local hush = math.clamp((clock - hushAt) / 0.25, 0, 1) * (if burst then 0 else 1)
		local after = if burst then clock - burstAt else -1
		shake *= math.exp(-dt * 6)

		-- Coffre : bond et couvercle qui claque à chaque coup, puis il s'élève en tremblant et s'ouvre d'un coup.
		local hop = math.clamp(since / 0.3, 0, 1)
		local lift = (0.5 + 0.25 * taps) * 4 * hop * (1 - hop)
		local nervous = 0.012 * taps * math.max(0, math.sin(clock * 3)) + 0.07 * hush
		local angle = OPEN * 0.16 * math.sin(math.pi * hop) * (if taps > 0 then 1 else 0)
		if hushAt < clock then
			lift += 2.6 * ease((clock - hushAt) / HUSH, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
		end
		if burst then
			lift = 2.6 * (1 - ease(after / 0.9, Enum.EasingStyle.Bounce))
			angle = OPEN * ease(after / 0.5, Enum.EasingStyle.Back)
		end
		pose(
			stage,
			CFrame.new(math.sin(clock * 61) * nervous, lift, 0)
				* CFrame.Angles(0, 0, math.sin(clock * 53) * nervous * 0.6),
			angle
		)

		-- Cristaux et traits de lumière au sol : un par coup ; ils éclatent avec le coffre.
		for i, spire in stage.spires do
			local grown = if i < taps then 1 elseif i == taps then ease(since / 0.4, Enum.EasingStyle.Back) else 0
			if burst then
				grown = math.max(0, 1 - after / 0.12)
			end
			local scale = REST + (1.15 - REST) * grown
			if math.abs(spire:GetScale() - scale) > 0.004 then
				spire:ScaleTo(math.max(scale, 0.05))
			end
			stage.rays[i].Transparency = 0.7 - 0.7 * math.clamp(grown, 0, 1)
		end
		for _, s in shards do
			local rising = math.clamp(taps / TAPS, 0, 1) * ease(clock / 2, Enum.EasingStyle.Sine)
			local turn = s.turn + clock * (0.5 + 0.25 * taps)
			local far = s.far * (1 - 0.85 * math.clamp((clock - hushAt) / HUSH, 0, 1) ^ 2)
			local at = home
				* Vector3.new(
					math.sin(turn) * far,
					s.high * rising + 0.5 * math.sin(clock * 2 + s.turn),
					math.cos(turn) * far
				)
			if burst then
				at = home * Vector3.new(0, MOUTH, 0) + s.out * after - Vector3.new(0, 25 * after * after, 0)
			end
			s.part.CFrame = CFrame.new(at) * CFrame.fromAxisAngle(s.spin, clock * 2 + s.turn)
			s.part.Color = color:Lerp(WHITE, 0.3)
			s.part.Transparency = if burst then math.clamp(after / 1.6, 0, 1) else 1 - rising
		end

		-- Lumières : disque au sol, colonne, couronne dans le ciel, ambiance.
		local wide = (10 + 5 * taps) * (1 + 0.12 * math.exp(-since * 6)) * (1 - 0.7 * hush) + math.max(after, 0) * 10
		seal.Size, seal.CFrame =
			Vector3.new(wide, 0.05, wide), home * CFrame.new(0, -0.45, 0) * CFrame.Angles(0, clock * 0.6, 0)
		for _, image in sealImages do
			image.ImageColor3 = color
			image.ImageTransparency = if taps == 0 then 1 else 0.25 + 0.6 * hush
		end
		crown.Transparency = 1
		local spread = 230 * ease(after / 1.4, Enum.EasingStyle.Quart)
		crown.Size, crown.CFrame =
			Vector3.new(math.max(spread, 1), 0.05, math.max(spread, 1)),
			home * CFrame.new(0, 90, 0) * CFrame.Angles(0, -clock * 0.35, 0)
		for _, image in crownImages do
			image.ImageColor3 = color:Lerp(WHITE, 0.25)
			image.ImageTransparency = if burst then 0.15 + 0.85 * math.clamp((after - 4) / 3, 0, 1) else 1
		end
		for i, part in column do
			local tall = math.max(TALL * ease(after / 0.3, Enum.EasingStyle.Quad), 0.1)
			local thick = ({ 1.8, 4, 8 })[i]
				* (1 + 1.2 * math.exp(-math.max(after, 0) * 5) + 0.06 * math.sin(clock * 21 + i))
				* (1 - 0.75 * math.clamp((after - WIDE) / 2.5, 0, 1))
			part.Size = Vector3.new(tall, thick, thick)
			part.CFrame = home * CFrame.new(0, MOUTH + tall / 2, 0) * CFrame.Angles(0, 0, math.pi / 2)
			part.Color = if i == 1 then color:Lerp(WHITE, 0.85) else color
			part.Transparency = if burst then ({ 0.05, 0.6, 0.82 })[i] + 0.95 * math.clamp((after - 5) / 2, 0, 1) else 1
		end
		gather.Enabled = hush > 0
		gather.Rate = 90
		gather.Color = ColorSequence.new(color, WHITE)
		lamp.Color = color
		lamp.Brightness = if burst
			then 12 * math.exp(-after) + 3
			else (0.6 * taps + 6 * math.exp(-since * 7)) * (1 - hush)
		for _, rocket in rockets do
			if after >= rocket.at then
				rocket.at = math.huge
				fire(rocket.e, 30, rocket.color)
			end
		end
		local dark = math.clamp(clock / 1.2, 0, 1) * math.clamp((over + BACK - clock) / BACK, 0, 1)
		tint.TintColor = WHITE:Lerp(NIGHT:Lerp(color, 0.25):Lerp(WHITE, 0.35), dark * 0.85)
		tint.Brightness = dark * (-0.06 - 0.02 * taps - 0.3 * hush - (if burst then 0.08 else 0))
			+ (if burst then 0.5 * math.exp(-after * 5) else 0)
		tint.Contrast = 0.2 * dark

		-- Écran.
		ShinyText.draw(
			word,
			clock,
			if taps + queued < TAPS then 1 else 1e6,
			ChestOpening.SHINES[math.max(level, 1)],
			(0.11 + 0.008 * math.sin(clock * 7)) * square.AbsoluteSize.X
		)
		local white = if burst
			then math.max(0.7 * math.exp(-after * 9), math.clamp((after - WIDE) / DIVE, 0, 1) ^ 3)
			else 0
		if carded then
			white = math.clamp(1 - (clock - cardAt) / 0.35, 0, 1)
		end
		veil.BackgroundTransparency = 1 - white
		if not carded and clock >= cardAt then
			carded = true
			ChestOpening.play({
				chest = opening.chest,
				item = opening.item,
				opened = true,
				done = function()
					over = clock
				end,
			})
		end

		-- Caméra : arrive du joueur, y revient à la fin.
		local camera = Workspace.CurrentCamera
		local from, to, fov = shot()
		local sway = Vector3.new(math.sin(clock * 47), math.cos(clock * 53), 0) * shake * strength
		local view = CFrame.lookAt(home * from, home * to) * CFrame.new(sway)
		local mine = ease(clock / 1.1, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
			* (1 - ease((clock - over) / BACK, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut))
		camera.CFrame = camera.CFrame:Lerp(view, mine)
		camera.FieldOfView = math.lerp(camera.FieldOfView, if strength > 0 then fov else 60, mine)
		-- Son personnage est devant le coffre : caché, sauf de loin.
		veilSelf(mine > 0.35 and not (burst and after < WIDE))
		if clock >= over + BACK then
			close()
		end
		return nil
	end
	RunService:BindToRenderStep(STEP, Enum.RenderPriority.Camera.Value + 2, function(dt)
		if closed then
			return
		end
		local ok, problem = pcall(frame, dt)
		if not ok then -- jamais de joueur figé : on range tout et on montre quand même l'objet
			warn("[SkyChest]", problem)
			close()
			if not carded then
				ChestOpening.play({ chest = opening.chest, item = opening.item, opened = true })
			end
		end
	end)
end

function SkyChest.start()
	local hub = Workspace:WaitForChild("Hub", 10)
	local trial = hub and hub:WaitForChild("SkyTrial", 10)
	local chest = trial and trial:WaitForChild("Chest", 10)
	local stage = chest and read(chest)
	if not chest or not stage then
		return
	end
	task.spawn(Images.load, { WAVE, CORONA })
	local prompt = chest:WaitForChild("Lock"):WaitForChild("Prompt", 30) -- créée par Systems/SkyTrial
	if not (prompt and prompt:IsA("ProximityPrompt")) then
		return
	end
	local asked, playing = -math.huge, false
	local function keys()
		local interact = Settings.inputs("Interact")
		prompt.KeyboardKeyCode = interact[1]
		prompt.GamepadKeyCode = interact[#interact]
	end
	local function refresh()
		local taken = player:GetAttribute("SkyGift")
		prompt.Enabled = taken == false and not playing
		if not playing then
			pose(stage, CFrame.identity, if taken == true then OPEN else 0)
		end
	end
	prompt.ActionText = Texts.SkyChestOpen
	keys()
	refresh()
	Settings.changed.connect(keys)
	player:GetAttributeChangedSignal("SkyGift"):Connect(function()
		playing = playing or os.clock() - asked < 10 -- son ouverture arrive : le couvercle attend
		refresh()
	end)
	prompt.Triggered:Connect(function()
		asked = os.clock()
	end)
	player:GetAttributeChangedSignal("SkyRefused"):Connect(function() -- pas monté par le parcours, ou trop vite
		asked = -math.huge
		prompt.ObjectText = Texts.SkyChestClimb
		local refusal = player:GetAttribute("SkyRefused")
		task.delay(4, function()
			if player:GetAttribute("SkyRefused") == refusal then
				prompt.ObjectText = ""
			end
		end)
	end)
	ChestOpening.takeOver = function(opening)
		if os.clock() - asked > 10 then
			playing = false -- réponse arrivée trop tard : le couvercle n'attend plus
			refresh()
			return false -- coffre de la boutique
		end
		asked, playing = -math.huge, true
		prompt.Enabled = false
		show(stage, opening, function()
			playing = false
			refresh()
		end)
		return true
	end
end

return SkyChest
