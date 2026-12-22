--!strict
-- Hub : effets d'entrée des portails d'arène (#224). Décor posé par blender/portails.luau ; un portail sans ce décor
-- est ignoré. Chacun ne voit que ses propres portails, comme dans Controllers/ArenaPortals.
-- Gladiator : arène atteinte, la herse s'enfonce dans le sol quand le joueur approche et remonte quand il s'éloigne.
-- S'il passe dessous, elle claque derrière lui et l'écran se remplit de lumière. Arène jamais atteinte : elle reste
-- fermée, et on s'y cogne.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)

local OPEN_AT, CLOSE_AT = 22, 27 -- studs : distance d'ouverture, puis de fermeture (l'écart évite les va-et-vient)
local OPEN_TIME, CLOSE_TIME, SLAM_TIME = 0.9, 0.7, 0.18 -- secondes
local SUN = Color3.fromRGB(255, 226, 160)

local PortalFx = { Place = "Hub" } -- hub seulement (Shared/Bootstrap)

-- L'écran se remplit de la lumière de l'arène, puis se rallume.
-- ponytail: l'entraînement n'existe pas encore (#224) ; quand il sera codé, l'écran devra rester plein jusqu'au départ.
local function sunlight()
	local gui = Instance.new("ScreenGui")
	gui.Name = "PortalLight"
	gui.IgnoreGuiInset = true
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 25
	local frame = Instance.new("Frame")
	frame.Size = UDim2.fromScale(1, 1)
	frame.BackgroundColor3 = SUN
	frame.BackgroundTransparency = 1
	frame.BorderSizePixel = 0
	frame.Parent = gui
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	TweenService:Create(frame, TweenInfo.new(0.45, Enum.EasingStyle.Quad), { BackgroundTransparency = 0 }):Play()
	task.wait(0.9)
	local out = TweenService:Create(frame, TweenInfo.new(0.7), { BackgroundTransparency = 1 })
	out:Play()
	out.Completed:Wait()
	gui:Destroy()
end

local function gladiator(portal: Instance)
	local gate = portal:WaitForChild("Gate", 10) :: Model?
	local fx = portal:WaitForChild("Fx", 10)
	local lit = portal:WaitForChild("Lit", 10)
	if not (gate and fx and lit) then
		return
	end
	local index = table.find(Config.Arena.Order, "Gladiator") :: number
	local player = Players.LocalPlayer
	local iron = gate:WaitForChild("Iron") :: BasePart
	local dust = fx:WaitForChild("Dust") :: ParticleEmitter
	local grit = fx:WaitForChild("Grit") :: ParticleEmitter
	local sparks = fx:WaitForChild("Arc"):WaitForChild("Sparks") :: ParticleEmitter
	local tunnel = lit:WaitForChild("Tunnel")
	local glow = tunnel:WaitForChild("SurfaceGui") :: SurfaceGui
	local light = tunnel:WaitForChild("SpotLight") :: SpotLight
	local suns: { Frame } = {}
	for _, name in { "GroundNear", "GroundFar" } do
		table.insert(suns, lit:WaitForChild(name):WaitForChild("SurfaceGui"):WaitForChild("Sun") :: Frame)
	end

	local closed = gate:GetPivot()
	local depth = gate:GetAttribute("Depth") :: number
	local down, from, goal = 0, 0, 0 -- 0 : fermée, 1 : enfoncée
	local clock, length = 0, 1
	local slam = false
	local lastZ: number? = nil -- côté du portail où était le joueur (devant : négatif)

	local function go(to: number, seconds: number, hard: boolean?)
		from, goal, clock, length, slam = down, to, 0, seconds, hard == true
		dust.Enabled = true
		grit.Enabled = true
		iron.CanCollide = false
	end

	local function animate(dt: number)
		clock += dt
		local a = math.min(clock / length, 1)
		local style = if slam then Enum.EasingDirection.In else Enum.EasingDirection.InOut
		down = if a < 1 then from + (goal - from) * TweenService:GetValue(a, Enum.EasingStyle.Quad, style) else goal
		local shake = if a < 1 then math.sin(clock * 75) * 0.035 else 0 -- le fer racle dans la fente
		gate:PivotTo(closed * CFrame.new(shake, -depth * down, 0))
		glow.Brightness = 0.7 + 1.3 * down
		light.Brightness = 0.5 + 2.5 * down
		for _, sun in suns do
			sun.BackgroundTransparency = 1 - 0.8 * down
		end
		if a < 1 then
			return
		end
		dust.Enabled = false
		grit.Enabled = false
		dust:Emit(if slam then 26 else 10)
		if goal == 0 then
			iron.CanCollide = true
			grit:Emit(if slam then 16 else 4)
			sparks:Emit(if slam then 22 else 5)
		end
	end

	RunService.Heartbeat:Connect(function(dt)
		if down ~= goal then
			animate(dt)
		end
		local root = player.Character and player.Character.PrimaryPart
		if not root then
			lastZ = nil
			return
		end
		local at = closed:PointToObjectSpace(root.Position)
		local best = player:GetAttribute("BestArena")
		local reached = typeof(best) == "number" and best >= index
		local distance = Vector2.new(at.X, at.Z).Magnitude
		-- Passé dessous : derrière la herse, assez loin pour qu'elle remonte sans le toucher.
		if goal == 1 and lastZ and lastZ < 1 and at.Z >= 1 and at.Z < 4 and math.abs(at.X) < 3 and at.Y < 9 then
			go(0, SLAM_TIME, true)
			task.spawn(sunlight)
		elseif goal == 0 and reached and at.Z < 0 and distance < OPEN_AT then
			go(1, OPEN_TIME)
		elseif goal == 1 and (not reached or distance > CLOSE_AT) then
			go(0, CLOSE_TIME)
		end
		lastZ = at.Z
	end)
end

function PortalFx.start()
	local hub = Workspace:WaitForChild("Hub", 30)
	local portals = hub and hub:WaitForChild("ArenaPortals", 30)
	local portal = portals and portals:WaitForChild("Gladiator", 30)
	if portal then
		gladiator(portal)
	end
end

return PortalFx
