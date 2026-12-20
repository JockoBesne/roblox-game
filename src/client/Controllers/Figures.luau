--!strict
-- Figures de style (#91), en plus du dash : clic gauche ou E au clavier, Y à la manette, bouton rond sur mobile.
-- Au sol : un bond qui porte loin et reste longtemps en l'air (gravité réduite pendant la figure), pour que
-- l'animation se voie en entier au lieu d'être coupée et accélérée :
-- - en avançant, en reculant ou à l'arrêt : JumpOverCourt, droit devant ;
-- - sur le côté (par rapport à la caméra) : RoueSautee. L'animation fait tourner la roue vers l'avant du personnage :
--   il se tourne donc vers le côté où il va, et la roue part de ce côté.
-- En l'air : rien (le pas d'air est l'animation du dash en l'air, Controllers/Dash).
-- Le bond est fait ici (vitesse et hauteur sous les limites de Systems/Movement), puis Figure() prévient le serveur
-- (Systems/Figures) : balles testées sur le corps de l'animation et esquives doublées. Les effets sont dans FigureFx.

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Animations = require(script.Parent.Animations)
local Camera = require(script.Parent.Camera)
local Ballistics = require(ReplicatedStorage.Shared.Util.Ballistics)
local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)
local Settings = require(script.Parent.Settings)
local TouchButtons = require(script.Parent.TouchButtons)

local ACTION = "Figure"

local Figures = {}

local player = Players.LocalPlayer
local lastFigureAt = -math.huge
local stopLeap: (() -> ())? = nil -- bond en cours : la fonction qui le termine

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

-- Vrai pendant un bond de figure (le double saut attend la fin : avec la gravité réduite, il monterait trop haut).
function Figures.leaping(): boolean
	return stopLeap ~= nil
end

-- Termine le bond en cours (un dash prend la main : deux poussées se battraient).
function Figures.cancel()
	local stop = stopLeap
	if stop then
		stop()
	end
end

-- Bond : vitesse verticale de départ `up`, élan horizontal `direction * speed`, gravité réduite à
-- Config.Figures.Gravity, pendant `duration` au plus (ou jusqu'à la réception). Le personnage se tourne vers `direction`.
local function leap(character: Model, direction: Vector3, up: number, duration: number)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root = character:FindFirstChild("HumanoidRootPart")
	local attachment = root and root:FindFirstChild("RootAttachment")
	if not (humanoid and root and root:IsA("BasePart") and attachment and attachment:IsA("Attachment")) then
		return
	end
	if stopLeap then
		stopLeap()
	end
	local dashLift = root:FindFirstChild("AirDashLift") -- posé juste après un dash en l'air : pas deux portances
	if dashLift then
		dashLift:Destroy()
	end

	local push = Instance.new("LinearVelocity")
	push.Attachment0 = attachment
	push.RelativeTo = Enum.ActuatorRelativeTo.World
	push.ForceLimitMode = Enum.ForceLimitMode.PerAxis
	local force = root.AssemblyMass * 2000
	push.MaxAxesForce = Vector3.new(force, 0, force) -- horizontal seulement
	push.VectorVelocity = direction * Config.Figures.Speed
	push.Parent = root
	local lift = Instance.new("VectorForce")
	lift.Attachment0 = attachment
	lift.RelativeTo = Enum.ActuatorRelativeTo.World
	lift.ApplyAtCenterOfMass = true
	lift.Force = Vector3.new(0, root.AssemblyMass * workspace.Gravity * (1 - Config.Figures.Gravity), 0)
	lift.Parent = root

	humanoid.AutoRotate = false
	root.CFrame = CFrame.lookAt(root.Position, root.Position + direction)
	local v = root.AssemblyLinearVelocity
	root.AssemblyLinearVelocity = Vector3.new(v.X, up, v.Z)

	local landed: RBXScriptConnection? = nil
	local function stop()
		if stopLeap ~= stop then
			return
		end
		stopLeap = nil
		if landed then
			landed:Disconnect()
		end
		push:Destroy()
		lift:Destroy()
		humanoid.AutoRotate = true
		-- Comme après un dash : on garde au plus la vitesse de marche, pas d'élan qui porte plus loin.
		local after = root.AssemblyLinearVelocity
		local horizontal = flat(after)
		local keep = humanoid.WalkSpeed * Config.Jump.AirMomentum
		if horizontal.Magnitude > keep then
			horizontal = horizontal.Unit * keep
		end
		root.AssemblyLinearVelocity = Vector3.new(horizontal.X, after.Y, horizontal.Z)
	end
	stopLeap = stop
	local start = os.clock()
	landed = humanoid.StateChanged:Connect(function(_, new)
		if
			os.clock() - start > 0.15
			and (new == Enum.HumanoidStateType.Landed or new == Enum.HumanoidStateType.Running)
		then
			stop()
		end
	end)
	task.delay(duration, stop)
end

local function figure()
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not (character and humanoid and root and root:IsA("BasePart")) or root.Anchored or humanoid.Health <= 0 then
		return
	end
	local dashingUntil = player:GetAttribute("DashingUntil")
	if typeof(dashingUntil) == "number" and workspace:GetServerTimeNow() < dashingUntil then
		return -- pendant un dash : les deux poussées se battraient
	end
	if os.clock() - lastFigureAt < Config.Figures.Cooldown or Animations.figurePlaying() then
		return
	end
	local look = flat(workspace.CurrentCamera.CFrame.LookVector)
	look = if look.Magnitude > 0.1 then look.Unit else flat(root.CFrame.LookVector).Unit
	local move = flat(humanoid.MoveDirection)
	local direction = if move.Magnitude > 0.1 then move.Unit else flat(root.CFrame.LookVector).Unit
	local gravity = workspace.Gravity * Config.Figures.Gravity

	local state = humanoid:GetState()
	if state == Enum.HumanoidStateType.Running or state == Enum.HumanoidStateType.Landed then
		lastFigureAt = os.clock()
		local side = move.Magnitude > 0.1 and math.abs(direction:Dot(look)) <= 0.5
		local name: Animations.Name = if side then "RoueSautee" else "JumpOverCourt"
		-- Même hauteur qu'un saut, mais gravité réduite : plus de temps en l'air, donc plus loin.
		local up = math.sqrt(2 * gravity * Config.Jump.Height)
		local air = Ballistics.figureAirTime()
		-- Le serveur publie FigureUntil (Systems/Figures) : corps de l'animation pour les balles, esquives doublées.
		Net.fireServer("Figure", name)
		-- Freefall et pas Jumping : le saut de Roblox imposerait sa propre vitesse (celle de Jump.Height).
		humanoid:ChangeState(Enum.HumanoidStateType.Freefall)
		leap(character, direction, up, air + 0.1)
		Camera.figure(direction)
		-- La partie en l'air de l'animation (Saut → Impact) dure exactement le bond ; on démarre juste avant le saut.
		local timing = Config.Figures.Airborne[name]
		if timing then
			local speed = (timing.Impact - timing.Takeoff) / air
			Animations.play(name, speed, math.max(timing.Takeoff - 0.05, 0))
			-- Au sol, la fin (se relever) passe plus vite : la figure ne traîne pas.
			task.delay(air, Animations.setSpeed, name, Config.Figures.RecoverySpeed)
		end
	end
end

function Figures.start()
	local bound = ""
	-- Touche choisie dans le menu Réglages (Controllers/Settings) ; relié de nouveau quand elle change.
	local function bind()
		local settings = Settings.get()
		local key = settings.Keys.Figure .. settings.Pad.Figure
		if key == bound then
			return
		end
		bound = key
		local inputs: { Enum.KeyCode | Enum.UserInputType } = Settings.inputs("Figure") :: any
		-- Clic gauche seulement avec une souris : sur mobile, le bouton rond suffit (un toucher ne lance pas de figure).
		if UserInputService.MouseEnabled and not UserInputService.TouchEnabled then
			table.insert(inputs, Enum.UserInputType.MouseButton1)
		end
		ContextActionService:BindAction(ACTION, function(_, state)
			if state == Enum.UserInputState.Begin then
				figure()
			end
			return Enum.ContextActionResult.Sink
		end, true, table.unpack(inputs))
		ContextActionService:SetTitle(ACTION, "Figure")
		-- Mobile : au-dessus, entre le dash et le saut.
		TouchButtons.place(ACTION, -0.55, -0.92, 0.75)
	end
	bind()
	Settings.changed.connect(bind)
end

return Figures
