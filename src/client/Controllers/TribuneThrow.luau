--!strict
-- Partie : les lancers de la tribune à l'écran (issue #248). Visée (courbe et cercle au sol), vol des balles et
-- glissade sur la glace ; les dessins au sol sont dans TribuneZones, les balles dans TribuneBalls. Affichage et saisie : le serveur (Systems/Tribune) décide de tout.
-- Controllers/TribuneView branche son bouton « Lancer » sur TribuneThrow.wire ; sur PC on peut aussi maintenir le
-- clic sur le terrain ; à la manette, maintenir R2 et viser avec la caméra (milieu de l'écran).

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Cartoon = require(script.Parent.Cartoon)
local Sounds = require(script.Parent.Sounds)
local Ballistics = require(ReplicatedStorage.Shared.Util.Ballistics)
local Config = require(ReplicatedStorage.Shared.Config)
local Freeze = require(script.Parent.Freeze)
local Net = require(ReplicatedStorage.Shared.Net)
local Texts = require(ReplicatedStorage.Shared.Texts)
local TribuneBalls = require(script.Parent.TribuneBalls)
local TribuneRules = require(ReplicatedStorage.Shared.Util.TribuneRules)
local TribuneZones = require(script.Parent.TribuneZones)
local Types = require(ReplicatedStorage.Shared.Types)

local TribuneThrow = { Place = "Match" } -- partie seulement (Shared/Bootstrap)

local DOTS = 22
local GREY = Color3.fromRGB(140, 140, 150)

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
local ring: TribuneZones.Target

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
	Sounds.play(`TribuneThrow{data.kind}` :: any)

	-- La balle 3D qui tournoie, encrée, avec deux rubans (cœur blanc, couleur large) et les particules de son élément.
	local ball = TribuneBalls.build(data.kind)
	local outline = Instance.new("Highlight")
	outline.FillTransparency = 1
	outline.OutlineColor = Cartoon.INK
	outline.DepthMode = Enum.HighlightDepthMode.Occluded
	outline.Parent = ball
	local rider = part(Enum.PartType.Block, Vector3.one, color, 1) -- suit la balle sans tourner : rubans droits
	rider.Parent = ball
	local ribbons =
		{ { color = color, half = 1.5, life = 0.45 }, { color = Color3.new(1, 1, 1), half = 0.55, life = 0.22 } }
	for i, look in ribbons do
		local top, bottom = Instance.new("Attachment"), Instance.new("Attachment")
		top.Position, bottom.Position = Vector3.new(0, look.half, 0), Vector3.new(0, -look.half, 0)
		top.Parent, bottom.Parent = rider, rider
		local trail = Instance.new("Trail")
		trail.Attachment0, trail.Attachment1 = top, bottom
		trail.Color = ColorSequence.new(look.color)
		trail.Transparency = NumberSequence.new(i * 0.15, 0.5)
		trail.WidthScale = NumberSequence.new(1, 0)
		trail.Lifetime = look.life
		trail.LightInfluence = 0
		trail.FaceCamera = true
		trail.Parent = rider
	end
	TribuneZones.flight(rider, data.kind)
	ball:PivotTo(CFrame.new(data.from))
	ball.Parent = folder
	-- Où elle va tomber : les joueurs ont le temps de sortir.
	local target = TribuneZones.target(folder, data.at)
	target.paint(color)

	local start = data.landsAt - t.FlightTime
	local spin = CFrame.identity
	local connection: RBXScriptConnection
	connection = RunService.RenderStepped:Connect(function(dt: number)
		local a = math.clamp((workspace:GetServerTimeNow() - start) / t.FlightTime, 0, 1)
		if ball.Parent then
			spin *= CFrame.Angles(dt * 9, dt * 4, 0)
			local at = TribuneRules.arc(data.from, data.at, a)
			ball:PivotTo(CFrame.new(at) * spin)
			rider.CFrame = CFrame.new(at)
		end
		if a >= 1 then
			connection:Disconnect()
			-- Sans dossier, la vague s'est finie pendant le vol.
			if ball.Parent and table.find(zones, zone) then
				TribuneZones.impact(folder, data.at, data.kind)
				TribuneZones.zone(folder, data.at, data.kind, zone.endsAt - zone.landsAt)
				local during = generation
				task.delay(if data.kind == "Fire" then t.FireIgnite else 0, function()
					if during == generation then
						Sounds.play(`Zone{data.kind}` :: any)
					end
				end)
				if data.kind == "Frag" then
					local mine = generation
					task.delay(t.FragWarn, function()
						if mine == generation then
							TribuneZones.impact(folder, data.at, data.kind)
						end
					end)
				end
			end
			ball:Destroy()
			target.part:Destroy()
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
	ring.part.Parent = nil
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
	if aiming and aiming.KeyCode == Enum.KeyCode.ButtonR2 then
		if Freeze.held() or GuiService.MenuIsOpen then -- un menu s'ouvre pendant la visée : annulée
			aiming = nil
			hideAim()
			return
		end
		aimScreen = workspace.CurrentCamera.ViewportSize / 2 - GuiService:GetGuiInset()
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
	ring.part.Position = at + Vector3.new(0, 0.3, 0)
	ring.paint(color)
	ring.part.Parent = folder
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
	ring = TribuneZones.target(folder, Vector3.zero)
	ring.part.Parent = nil
	wait = Instance.new("BillboardGui")
	wait.Size = UDim2.fromOffset(140, 36)
	wait.StudsOffsetWorldSpace = Vector3.new(0, 4, 0)
	wait.AlwaysOnTop = true
	wait.Enabled = false
	wait.Parent = ring.part
	Cartoon.label(wait, "Text", Texts.TribuneWait, 28)

	Net.onClient("TribuneThrown", onThrown)
	UserInputService.InputBegan:Connect(function(input, processed)
		local click = input.UserInputType == Enum.UserInputType.MouseButton1 and not processed
		if click or (input.KeyCode == Enum.KeyCode.ButtonR2 and not Freeze.held() and not GuiService.MenuIsOpen) then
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
			or (
				input.UserInputType == held.UserInputType
				and input.KeyCode == held.KeyCode -- manette : lâcher un autre bouton ne lance pas
				and input.UserInputType ~= Enum.UserInputType.Touch
			)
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
