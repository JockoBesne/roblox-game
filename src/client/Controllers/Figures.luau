--!strict
-- Figures de style (#91), en plus du dash : F au clavier, Y à la manette, bouton rond sur mobile.
-- Au sol : un saut normal (Config.Jump.Height) avec l'animation de la direction où l'on va, par rapport à la caméra :
-- devant = JumpOverCourt, derrière = SaltoArriere, sur le côté = RoueSautee, à l'arrêt = JumpOverCourt.
-- En l'air : PasDAir, sans élan en plus. Style seulement : aucun remote, le saut reste un saut normal pour le
-- serveur (Systems/Movement), et le combo compte déjà large en l'air (#107).

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Animations = require(script.Parent.Animations)
local Config = require(ReplicatedStorage.Shared.Config)

local ACTION = "Figure"

local Figures = {}

local player = Players.LocalPlayer
local lastFigureAt = -math.huge

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function groundFigure(humanoid: Humanoid): Animations.Name
	local move = flat(humanoid.MoveDirection)
	local look = flat(workspace.CurrentCamera.CFrame.LookVector)
	if move.Magnitude < 0.1 or look.Magnitude < 0.1 then
		return "JumpOverCourt"
	end
	local d = move.Unit:Dot(look.Unit)
	return if d > 0.5 then "JumpOverCourt" elseif d < -0.5 then "SaltoArriere" else "RoueSautee"
end

local function figure()
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not (humanoid and root and root:IsA("BasePart")) or root.Anchored or humanoid.Health <= 0 then
		return
	end
	if os.clock() - lastFigureAt < Config.Figures.Cooldown or Animations.figurePlaying() then
		return
	end
	local state = humanoid:GetState()
	if state == Enum.HumanoidStateType.Running or state == Enum.HumanoidStateType.Landed then
		lastFigureAt = os.clock()
		local name: Animations.Name = groundFigure(humanoid)
		humanoid:ChangeState(Enum.HumanoidStateType.Jumping)
		-- Temps en l'air d'un saut de Config.Jump.Height, plus une réception courte au sol.
		local air = 2 * math.sqrt(2 * Config.Jump.Height / workspace.Gravity)
		Animations.play(name, air + Config.Figures.Landing)
	elseif state == Enum.HumanoidStateType.Jumping or state == Enum.HumanoidStateType.Freefall then
		lastFigureAt = os.clock()
		Animations.play("PasDAir")
	end
end

function Figures.start()
	ContextActionService:BindAction(ACTION, function(_, state)
		if state == Enum.UserInputState.Begin then
			figure()
		end
		return Enum.ContextActionResult.Sink
	end, true, Enum.KeyCode.F, Enum.KeyCode.ButtonY)
	ContextActionService:SetTitle(ACTION, "Figure")
	-- Mobile : à gauche du bouton de dash.
	ContextActionService:SetPosition(ACTION, UDim2.new(1, -250, 1, -150))
	local button = ContextActionService:GetButton(ACTION)
	if button then
		button.Size = UDim2.fromOffset(70, 70)
	end
end

return Figures
