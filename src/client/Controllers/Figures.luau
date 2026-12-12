--!strict
-- Figures de style (#91), en plus du dash : V au clavier, Y à la manette, bouton rond sur mobile.
-- Au sol : un bond qui porte loin et reste longtemps en l'air (gravité réduite pendant la figure), pour que
-- l'animation se voie en entier au lieu d'être coupée et accélérée :
-- - en avançant, en reculant ou à l'arrêt : JumpOverCourt, droit devant ;
-- - sur le côté (par rapport à la caméra) : RoueSautee, le personnage garde la caméra en face et file de côté.
-- En l'air : PasDAir, un petit appui sur l'air qui remonte un peu et pousse devant (réglage à affiner avec Gwendal).
-- Style seulement, aucun remote : vitesse et hauteur restent sous les limites du contrôle (Systems/Movement), et le
-- combo compte déjà large en l'air (#107). Les effets sont dans FigureFx.

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Animations = require(script.Parent.Animations)
local Config = require(ReplicatedStorage.Shared.Config)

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
-- Config.Figures.Gravity, pendant `duration` au plus (ou jusqu'à la réception). `face` : où le personnage regarde.
local function leap(character: Model, direction: Vector3, face: Vector3, up: number, duration: number)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root = character:FindFirstChild("HumanoidRootPart")
	local attachment = root and root:FindFirstChild("RootAttachment")
	if not (humanoid and root and root:IsA("BasePart") and attachment and attachment:IsA("Attachment")) then
		return
	end
	if stopLeap then
		stopLeap()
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
	root.CFrame = CFrame.lookAt(root.Position, root.Position + face)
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
		local air = 2 * up / gravity
		-- Freefall et pas Jumping : le saut de Roblox imposerait sa propre vitesse (celle de Jump.Height).
		humanoid:ChangeState(Enum.HumanoidStateType.Freefall)
		leap(character, direction, if side then look else direction, up, air + 0.1)
		Animations.play(name, air + Config.Figures.Landing)
	elseif state == Enum.HumanoidStateType.Jumping or state == Enum.HumanoidStateType.Freefall then
		lastFigureAt = os.clock()
		local up = math.sqrt(2 * gravity * Config.Figures.AirStepHeight)
		leap(character, direction, direction, up, Config.Figures.AirStepTime)
		Animations.play("PasDAir", Config.Figures.AirStepTime + Config.Figures.Landing)
	end
end

function Figures.start()
	ContextActionService:BindAction(ACTION, function(_, state)
		if state == Enum.UserInputState.Begin then
			figure()
		end
		return Enum.ContextActionResult.Sink
	end, true, Enum.KeyCode.V, Enum.KeyCode.ButtonY)
	ContextActionService:SetTitle(ACTION, "Figure")
	-- Mobile : à gauche du bouton de dash.
	ContextActionService:SetPosition(ACTION, UDim2.new(1, -250, 1, -150))
	local button = ContextActionService:GetButton(ACTION)
	if button then
		button.Size = UDim2.fromOffset(70, 70)
	end
end

return Figures
