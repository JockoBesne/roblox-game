--!strict
-- Partie : les lancers de la tribune à l'écran (issue #248). Visée (courbe et cercle au sol), vol des balles, zones
-- au sol et glissade sur la glace. Affichage et saisie : le serveur (Systems/Tribune) décide de tout.
-- Controllers/TribuneView branche son bouton « Lancer » sur TribuneThrow.wire ; sur PC on peut aussi maintenir le
-- clic sur le terrain.

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Cartoon = require(script.Parent.Cartoon)
local Ballistics = require(ReplicatedStorage.Shared.Util.Ballistics)
local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)
local Texts = require(ReplicatedStorage.Shared.Texts)
local TribuneRules = require(ReplicatedStorage.Shared.Util.TribuneRules)
local Types = require(ReplicatedStorage.Shared.Types)

local TribuneThrow = { Place = "Match" } -- partie seulement (Shared/Bootstrap)

local DOTS = 22
local INK = Color3.fromHex("1b1030")
local GREY = Color3.fromRGB(140, 140, 150)
local SPARKLES = "rbxasset://textures/particles/sparkles_main.dds"
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local FIRE = "rbxasset://textures/particles/fire_main.dds"

type Zone = { kind: string, at: Vector3, landsAt: number, endsAt: number }

local player = Players.LocalPlayer
local folder: Folder
local zones: { Zone } = {}
local generation = 0 -- change à chaque fin de vague : les effets en attente sont abandonnés
local wait: BillboardGui -- « Attends… » au point visé quand la zone est refusée
local aiming: InputObject? = nil
local aimScreen = Vector2.zero
local aimAt: Vector3? = nil
local origin: GuiObject? = nil -- bouton d'où part la visée : relâcher dessus annule
local dots: { BasePart } = {}
local ring: BasePart

local function info(kind: string): any
	return (Config.Tribune.Balls :: any)[kind]
end

local function part(shape: Enum.PartType, size: Vector3, color: Color3, transparency: number): Part
	local p = Instance.new("Part")
	p.Shape = shape
	p.Size = size
	p.Color = color
	p.Material = Enum.Material.Neon
	p.Transparency = transparency
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = false
	return p
end

-- Disque posé au sol (cylindre couché).
local function disc(at: Vector3, radius: number, color: Color3, transparency: number): Part
	local p = part(Enum.PartType.Cylinder, Vector3.new(0.2, radius * 2, radius * 2), color, transparency)
	p.CFrame = CFrame.new(at + Vector3.new(0, 0.15, 0)) * CFrame.Angles(0, 0, math.pi / 2)
	p.Parent = folder
	return p
end

local function emitter(
	parent: Instance,
	texture: string,
	color: Color3,
	size: number,
	lifetime: number,
	speed: number,
	rate: number
): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Texture = texture
	e.Color = ColorSequence.new(color:Lerp(Color3.new(1, 1, 1), 0.2), color)
	e.LightEmission = 0.6
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size), NumberSequenceKeypoint.new(1, 0) })
	e.Lifetime = NumberRange.new(lifetime * 0.6, lifetime)
	e.Speed = NumberRange.new(speed * 0.5, speed)
	e.SpreadAngle = Vector2.new(30, 30)
	e.Rotation = NumberRange.new(0, 360)
	e.Rate = rate
	e.Parent = parent
	return e
end

-- Gerbe au point d'impact : des éclats et un nuage cartoon.
local function burst(at: Vector3, color: Color3)
	local holder = part(Enum.PartType.Block, Vector3.one, color, 1)
	holder.Position = at + Vector3.new(0, 1, 0)
	holder.Parent = folder
	local sparks = emitter(holder, SPARKLES, color, 2.2, 0.8, 30, 0)
	sparks.SpreadAngle = Vector2.new(180, 180)
	sparks.Acceleration = Vector3.new(0, -50, 0)
	sparks:Emit(40)
	local puff = emitter(holder, SMOKE, Color3.new(1, 1, 1):Lerp(color, 0.3), 5, 0.6, 14, 0)
	puff.SpreadAngle = Vector2.new(180, 40)
	puff.LightEmission = 0.2
	puff:Emit(14)
	local shock = disc(at, 1, Color3.new(1, 1, 1), 0.2)
	local reach = Config.Tribune.ZoneRadius * 2.6
	TweenService:Create(shock, TweenInfo.new(0.35, Enum.EasingStyle.Quart), {
		Size = Vector3.new(0.2, reach, reach),
		Transparency = 1,
	}):Play()
	Debris:AddItem(shock, 0.4)
	Debris:AddItem(holder, 1.5)
end

-- La zone au sol après l'arrivée : disque, bord et particules de la balle.
local function showZone(zone: Zone)
	local t = Config.Tribune
	local color: Color3 = info(zone.kind).Color
	local life = zone.endsAt - zone.landsAt
	local radius = t.ZoneRadius
	local floor = disc(zone.at, radius, color, 0.55)
	local edge = disc(zone.at - Vector3.new(0, 0.05, 0), radius + 0.5, INK, 0.3)
	Debris:AddItem(floor, life)
	Debris:AddItem(edge, life)

	local holder = part(Enum.PartType.Block, Vector3.new(radius * 1.4, 0.2, radius * 1.4), color, 1)
	holder.Position = zone.at + Vector3.new(0, 0.3, 0)
	holder.Parent = folder
	Debris:AddItem(holder, life)

	if zone.kind == "Frag" then
		-- Avertissement : le disque clignote jusqu'à l'éclatement.
		TweenService
			:Create(floor, TweenInfo.new(t.FragWarn / 6, Enum.EasingStyle.Linear, Enum.EasingDirection.Out, 5, true), {
				Transparency = 0.1,
			})
			:Play()
		local mine = generation
		task.delay(life, function()
			if mine == generation then
				burst(zone.at, color)
			end
		end)
	elseif zone.kind == "Fire" then
		-- Il s'allume progressivement : pâle, puis les flammes.
		floor.Transparency = 0.9
		TweenService:Create(floor, TweenInfo.new(t.FireIgnite, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
			Transparency = 0.3,
		}):Play()
		task.delay(t.FireIgnite, function()
			if holder.Parent then
				burst(zone.at, color)
				emitter(holder, FIRE, color, 4, 0.8, 8, 60)
				emitter(holder, SPARKLES, Color3.fromRGB(255, 220, 90), 0.8, 1.2, 12, 20)
			end
		end)
	elseif zone.kind == "Ice" then
		floor.Material = Enum.Material.Glass
		floor.Transparency = 0.35
		emitter(holder, SPARKLES, color, 1.1, 1, 3, 30)
	else
		emitter(holder, SMOKE, color, 2, 1.4, 2, 14)
		emitter(holder, SPARKLES, color, 0.9, 1, 4, 10)
	end
end

local function onThrown(data: Types.TribuneThrown)
	local t = Config.Tribune
	local color: Color3 = info(data.kind).Color
	local zone: Zone = {
		kind = data.kind,
		at = data.at,
		landsAt = data.landsAt,
		endsAt = data.landsAt + (if data.kind == "Frag" then t.FragWarn else t.ZoneTime),
	}
	table.insert(zones, zone)

	local ball = part(Enum.PartType.Ball, Vector3.one * 3, color, 0)
	ball.Material = Enum.Material.SmoothPlastic
	ball.Position = data.from
	local outline = Instance.new("Highlight")
	outline.FillTransparency = 1
	outline.OutlineColor = INK
	outline.DepthMode = Enum.HighlightDepthMode.Occluded
	outline.Parent = ball
	local top, bottom = Instance.new("Attachment"), Instance.new("Attachment")
	top.Position, bottom.Position = Vector3.new(0, 1.3, 0), Vector3.new(0, -1.3, 0)
	top.Parent, bottom.Parent = ball, ball
	local trail = Instance.new("Trail")
	trail.Attachment0, trail.Attachment1 = top, bottom
	trail.Color = ColorSequence.new(color)
	trail.Transparency = NumberSequence.new(0.2, 1)
	trail.Lifetime = 0.3
	trail.Parent = ball
	ball.Parent = folder
	emitter(ball, SPARKLES, color, 1, 0.5, 2, 30)

	local start = data.landsAt - t.FlightTime
	local connection: RBXScriptConnection
	connection = RunService.RenderStepped:Connect(function()
		local a = math.clamp((workspace:GetServerTimeNow() - start) / t.FlightTime, 0, 1)
		if ball.Parent then
			ball.Position = TribuneRules.arc(data.from, data.at, a)
		end
		if a >= 1 then
			connection:Disconnect()
			if ball.Parent and table.find(zones, zone) then
				ball:Destroy()
				burst(data.at, color)
				showZone(zone)
			else
				ball:Destroy() -- la vague s'est finie pendant le vol
			end
		end
	end)
end

local function holding(): string
	local kind = player:GetAttribute("HeldBall")
	local phase = ReplicatedStorage:GetAttribute("Phase")
	local out = player:GetAttribute("Alive") == false
	return if typeof(kind) == "string" and phase == "Wave" and out then kind else ""
end

local function hideAim()
	for _, dot in dots do
		dot.Parent = nil
	end
	ring.Parent = nil
end

-- Point du sol sous le doigt ou la souris.
local function floorPoint(screen: Vector2): Vector3?
	local camera = workspace.CurrentCamera
	if not camera then
		return nil
	end
	local center, radius = Ballistics.arena()
	local ray = camera:ScreenPointToRay(screen.X, screen.Y)
	if ray.Direction.Y > -0.02 then
		return nil -- vers le ciel : on garde le point précédent
	end
	local distance = (center.Y - ray.Origin.Y) / ray.Direction.Y
	return TribuneRules.clamp(ray.Origin + ray.Direction * distance, center, radius)
end

local function drawAim()
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local kind = holding()
	if not (root and root:IsA("BasePart")) or kind == "" then
		aiming = nil
		hideAim()
		return
	end
	local at = floorPoint(aimScreen) or aimAt
	aimAt = at
	if not at then
		return
	end
	local taken = {}
	for _, zone in zones do
		table.insert(taken, zone.at)
	end
	local allowed = TribuneRules.canPlace(taken, at)
	local color: Color3 = if allowed then info(kind).Color else GREY
	wait.Enabled = not allowed
	local shift = (os.clock() * 1.5) % 1 -- les points avancent le long de la courbe
	for i, dot in dots do
		dot.Position = TribuneRules.arc(root.Position, at, (i - 1 + shift) / DOTS)
		dot.Color = color
		dot.Parent = folder
	end
	local size = Config.Tribune.ZoneRadius * 2 * (1 + 0.04 * math.sin(os.clock() * 8))
	ring.Size = Vector3.new(0.2, size, size)
	ring.CFrame = CFrame.new(at + Vector3.new(0, 0.2, 0)) * CFrame.Angles(0, 0, math.pi / 2)
	ring.Color = color
	ring.Parent = folder
end

local function begin(input: InputObject, from: GuiObject?)
	if holding() ~= "" then
		aiming, origin, aimAt = input, from, nil
		aimScreen = Vector2.new(input.Position.X, input.Position.Y)
	end
end

local function release(input: InputObject)
	local at = aimAt
	aiming = nil
	hideAim()
	local from = origin
	if from then
		local p = Vector2.new(input.Position.X, input.Position.Y) - from.AbsolutePosition
		if p.X >= 0 and p.Y >= 0 and p.X <= from.AbsoluteSize.X and p.Y <= from.AbsoluteSize.Y then
			return -- relâché sur le bouton : annulé
		end
	end
	if at and holding() ~= "" then
		Net.fireServer("ThrowBall", at)
	end
end

-- Le bouton « Lancer » de Controllers/TribuneView : maintenir, glisser vers le terrain, lâcher.
function TribuneThrow.wire(button: GuiButton)
	button.InputBegan:Connect(function(input)
		if
			input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch
		then
			begin(input, button)
		end
	end)
end

-- Glissade : dans une zone de glace, la vitesse ne change que peu à peu. Le client contrôle sa physique.
local slide: Vector3? = nil
local function skate(dt: number)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local now = workspace:GetServerTimeNow()
	local dashing = player:GetAttribute("DashingUntil")
	local icy = false
	if root and root:IsA("BasePart") and player:GetAttribute("Alive") == true then
		for _, zone in zones do
			if zone.kind == "Ice" and now >= zone.landsAt and TribuneRules.inside(root.Position, zone.at) then
				icy = true
				break
			end
		end
	end
	if not (icy and humanoid and root and root:IsA("BasePart")) or (typeof(dashing) == "number" and now < dashing) then
		slide = nil
		return
	end
	local velocity = root.AssemblyLinearVelocity
	local current = slide or Vector3.new(velocity.X, 0, velocity.Z)
	local goal = humanoid.MoveDirection * humanoid.WalkSpeed
	local nextSlide = current:Lerp(goal, math.min(1, dt * Config.Tribune.IceGrip))
	slide = nextSlide
	root.AssemblyLinearVelocity = Vector3.new(nextSlide.X, velocity.Y, nextSlide.Z)
end

local function clear()
	generation += 1
	table.clear(zones)
	aiming = nil
	hideAim()
	folder:ClearAllChildren()
end

function TribuneThrow.start()
	folder = Instance.new("Folder")
	folder.Name = "Tribune"
	folder.Parent = workspace
	for _ = 1, DOTS do
		table.insert(dots, part(Enum.PartType.Ball, Vector3.one * 0.9, GREY, 0.1))
	end
	ring = part(Enum.PartType.Cylinder, Vector3.one, GREY, 0.6)
	wait = Instance.new("BillboardGui")
	wait.Size = UDim2.fromOffset(140, 36)
	wait.StudsOffsetWorldSpace = Vector3.new(0, 4, 0)
	wait.AlwaysOnTop = true
	wait.Enabled = false
	wait.Parent = ring
	Cartoon.label(wait, "Text", Texts.TribuneWait, 28)

	Net.onClient("TribuneThrown", onThrown)
	UserInputService.InputBegan:Connect(function(input, processed)
		if not processed and input.UserInputType == Enum.UserInputType.MouseButton1 then
			begin(input, nil)
		end
	end)
	UserInputService.InputChanged:Connect(function(input: InputObject)
		local held = aiming
		if not held then
			return
		end
		local mouse = held.UserInputType == Enum.UserInputType.MouseButton1
			and input.UserInputType == Enum.UserInputType.MouseMovement
		if mouse or input == held then
			aimScreen = Vector2.new(input.Position.X, input.Position.Y)
		end
	end)
	UserInputService.InputEnded:Connect(function(input: InputObject)
		local held = aiming
		if not held then
			return
		end
		if
			input == held
			or (input.UserInputType == held.UserInputType and input.UserInputType ~= Enum.UserInputType.Touch)
		then
			release(input)
		end
	end)
	ReplicatedStorage:GetAttributeChangedSignal("Phase"):Connect(function()
		if ReplicatedStorage:GetAttribute("Phase") ~= "Wave" then
			clear()
		end
	end)
	RunService.RenderStepped:Connect(function()
		if aiming then
			drawAim()
		end
		local now = workspace:GetServerTimeNow()
		for i = #zones, 1, -1 do
			if now >= zones[i].endsAt then
				table.remove(zones, i)
			end
		end
	end)
	RunService.Heartbeat:Connect(skate)
end

return TribuneThrow
