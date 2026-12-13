--!strict
-- Dash côté joueur (GAME.md, section 2) : Shift au clavier, B à la manette, gros bouton rond sur mobile.
-- Le glissement part tout de suite (le client simule son propre personnage), puis Dash(direction) prévient le
-- serveur, qui vérifie la recharge (Systems/Dash). Recharge lue dans l'attribut DashCooldown du joueur.
-- Jauge : le HUD (issue #14) lira l'attribut DashReadyAt du joueur.

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Animations = require(script.Parent.Animations)
local CharacterFx = require(script.Parent.CharacterFx)
local Config = require(ReplicatedStorage.Shared.Config)
local Figures = require(script.Parent.Figures)
local Net = require(ReplicatedStorage.Shared.Net)
local TouchButtons = require(script.Parent.TouchButtons)

local ACTION = "Dash"

local Dash = {}

local player = Players.LocalPlayer
local lastDashAt = -math.huge

local BLOCKED: { [Enum.HumanoidStateType]: boolean } = {
	[Enum.HumanoidStateType.Dead] = true,
	[Enum.HumanoidStateType.Physics] = true,
	[Enum.HumanoidStateType.PlatformStanding] = true,
	[Enum.HumanoidStateType.Seated] = true,
}

-- Prêt si le serveur a fini la recharge (DashReadyAt, même horloge que lui : pas de refus dû au délai réseau),
-- et pas de double appui avant que l'attribut n'arrive.
local function ready(): boolean
	local readyAt = player:GetAttribute("DashReadyAt")
	if typeof(readyAt) == "number" and workspace:GetServerTimeNow() < readyAt then
		return false
	end
	return os.clock() - lastDashAt >= Config.Dash.Duration * 2
end

-- Dash en l'air : petit rebond puis gravité réduite pendant Config.Dash.Air.Hang s (ou jusqu'à la réception).
local function hang(root: BasePart, humanoid: Humanoid, attachment: Attachment)
	local air = Config.Dash.Air
	local lift = Instance.new("VectorForce")
	lift.Name = "AirDashLift" -- retiré par Jump (double saut) et Figures : sinon ils monteraient en gravité réduite
	lift.Attachment0 = attachment
	lift.RelativeTo = Enum.ActuatorRelativeTo.World
	lift.ApplyAtCenterOfMass = true
	lift.Force = Vector3.new(0, root.AssemblyMass * workspace.Gravity * (1 - air.Gravity), 0)
	lift.Parent = root
	-- Vitesse remplacée (pas ajoutée) : même en pleine montée d'un double saut, on ne monte que de Pop.
	local v = root.AssemblyLinearVelocity
	root.AssemblyLinearVelocity = Vector3.new(v.X, math.sqrt(2 * workspace.Gravity * air.Gravity * air.Pop), v.Z)
	local start = os.clock()
	local landed: RBXScriptConnection? = nil
	local function stop()
		if landed then
			landed:Disconnect()
			landed = nil
		end
		lift:Destroy()
	end
	landed = humanoid.StateChanged:Connect(function(_, new)
		if
			os.clock() - start > 0.1
			and (new == Enum.HumanoidStateType.Landed or new == Enum.HumanoidStateType.Running)
		then
			stop()
		end
	end)
	task.delay(air.Hang, stop)
end

local function dash()
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local attachment = root and root:FindFirstChild("RootAttachment")
	if not (humanoid and root and root:IsA("BasePart") and attachment and attachment:IsA("Attachment")) then
		return
	end
	if root.Anchored then
		return -- figé (élimination en cours)
	end
	if humanoid.Health <= 0 or humanoid.Sit or BLOCKED[humanoid:GetState()] or not ready() then
		return
	end

	-- Direction de la course, ou devant soi à l'arrêt ; toujours horizontale.
	local move = humanoid.MoveDirection
	local flat = Vector3.new(move.X, 0, move.Z)
	if flat.Magnitude < 0.1 then
		local look = root.CFrame.LookVector
		flat = Vector3.new(look.X, 0, look.Z)
	end
	if flat.Magnitude < 0.1 then
		return
	end
	local direction = flat.Unit
	lastDashAt = os.clock()
	Figures.cancel()

	local push = Instance.new("LinearVelocity")
	push.Attachment0 = attachment
	push.RelativeTo = Enum.ActuatorRelativeTo.World
	push.ForceLimitMode = Enum.ForceLimitMode.PerAxis
	local force = root.AssemblyMass * 2000 -- assez pour la vitesse voulue en 1 ou 2 images, sans projeter le décor
	push.MaxAxesForce = Vector3.new(force, 0, force) -- horizontal seulement : la gravité reste
	local distance = player:GetAttribute("DashDistance") -- bonus Dash long, écrit par le serveur
	if typeof(distance) ~= "number" then
		distance = Config.Dash.Distance
	end
	push.VectorVelocity = direction * (distance :: number / Config.Dash.Duration)
	push.Parent = root
	task.delay(Config.Dash.Duration, function()
		push:Destroy()
		-- Ramène l'élan à la vitesse de marche (pas à zéro) : en l'air, le dash ne porte pas plus loin que prévu,
		-- mais saut + dash reste fluide au lieu de tomber comme une pierre.
		local v = root.AssemblyLinearVelocity
		local after = Vector3.new(v.X, 0, v.Z)
		local keep = humanoid.WalkSpeed * Config.Jump.AirMomentum
		if after.Magnitude > keep then
			after = after.Unit * keep
		end
		root.AssemblyLinearVelocity = Vector3.new(after.X, v.Y, after.Z)
	end)

	CharacterFx.dash(character, true)
	if humanoid.FloorMaterial == Enum.Material.Air then
		-- Dash en l'air : le pas d'air de Gwendal (#91).
		hang(root, humanoid, attachment)
		Animations.play("PasDAir", Config.Dash.Air.AnimSpeed, Config.Dash.Air.AnimFrom)
	else
		Animations.play("Dash")
	end
	Net.fireServer("Dash", direction)
end

function Dash.start()
	-- Priorité haute : passe avant le verrouillage de caméra de Roblox, qui utilise aussi Shift.
	ContextActionService:BindActionAtPriority(
		ACTION,
		function(_, state)
			if state == Enum.UserInputState.Begin then
				dash()
			end
			return Enum.ContextActionResult.Sink
		end,
		true,
		Enum.ContextActionPriority.High.Value,
		Enum.KeyCode.LeftShift,
		Enum.KeyCode.RightShift,
		Enum.KeyCode.ButtonB
	)
	ContextActionService:SetTitle(ACTION, "Dash")
	-- Mobile : gros bouton rond juste à gauche du bouton de saut.
	TouchButtons.place(ACTION, -1.02, 0.05, 0.92)
end

return Dash
