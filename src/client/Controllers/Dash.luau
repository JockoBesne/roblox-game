--!strict
-- Dash côté joueur (GAME.md, section 2) : Shift au clavier, B à la manette, gros bouton rond sur mobile.
-- Le glissement part tout de suite (le client simule son propre personnage), puis Dash(direction) prévient le
-- serveur, qui vérifie qu'il reste une charge (Systems/Dash). Même règle ici pour ne pas glisser sans charge
-- (Shared/Util/DashCharge, attributs DashStored, DashSince, DashCooldown, DashCharges du joueur).

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Animations = require(script.Parent.Animations)
local CharacterFx = require(script.Parent.CharacterFx)
local Config = require(ReplicatedStorage.Shared.Config)
local Cosmetics = require(script.Parent.Cosmetics)
local DashCharge = require(ReplicatedStorage.Shared.Util.DashCharge)
local Emotes = require(script.Parent.Emotes)
local Figures = require(script.Parent.Figures)
local Net = require(ReplicatedStorage.Shared.Net)
local Settings = require(script.Parent.Settings)
local Sounds = require(script.Parent.Sounds)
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

local function number(name: string, default: number): number
	local value = player:GetAttribute(name)
	return if typeof(value) == "number" and value == value then value else default
end

-- Prêt s'il reste une charge d'après l'état publié par le serveur (même horloge que lui : pas de refus dû au délai
-- réseau), et pas de double appui avant que le nouvel état n'arrive.
local function ready(): boolean
	local state = { stored = number("DashStored", 1), since = number("DashSince", 0) }
	local now = workspace:GetServerTimeNow()
	if not DashCharge.canDash(state, now, number("DashCooldown", Config.Dash.Cooldown), number("DashCharges", 1)) then
		return false
	end
	return os.clock() - lastDashAt >= Config.Dash.Duration * 2
end

-- Dash en l'air : petit rebond puis gravité réduite pendant Config.Dash.Air.Hang s (ou jusqu'à la réception).
local function hang(root: BasePart, humanoid: Humanoid, attachment: Attachment)
	local air = Config.Dash.Air
	-- Deux dashs en l'air de suite (bonus Double dash) : une seule portance, sinon elles s'additionnent et on monte.
	local previous = root:FindFirstChild("AirDashLift")
	if previous then
		previous:Destroy()
	end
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

-- Pas d'air calé sur le vrai vol : pose en vol tenue après le dash, réception accélérée au contact avec le sol.
local airAnimationId = 0 -- un nouveau pas d'air (Double dash) prend la main : les minuteries du précédent se taisent
local function airAnimation(humanoid: Humanoid)
	local air = Config.Dash.Air
	Animations.play("PasDAir", air.AnimSpeed, air.AnimFrom)
	airAnimationId += 1
	local id = airAnimationId
	local start = os.clock()
	local done = false
	local landed: RBXScriptConnection
	local function finish()
		done = true
		landed:Disconnect()
	end
	landed = humanoid.StateChanged:Connect(function(_, new)
		if
			os.clock() - start > 0.1
			and (new == Enum.HumanoidStateType.Landed or new == Enum.HumanoidStateType.Running)
		then
			finish()
			if id == airAnimationId then
				Animations.setSpeed("PasDAir", air.AnimLandSpeed)
			end
		end
	end)
	task.delay((air.AnimHoldAt - air.AnimFrom) / air.AnimSpeed, function()
		if done or id ~= airAnimationId then
			return
		end
		if humanoid.FloorMaterial == Enum.Material.Air then
			Animations.setSpeed("PasDAir", air.AnimHoldSpeed)
		else
			-- Dash tout près du sol : la réception est passée avant qu'on l'écoute, on finit l'animation tout de suite.
			finish()
			Animations.setSpeed("PasDAir", air.AnimLandSpeed)
		end
	end)
	task.delay(3, function() -- jamais retombé (élimination, téléportation) : on lâche l'écoute
		if not done then
			finish()
			if id == airAnimationId then
				Animations.setSpeed("PasDAir", air.AnimLandSpeed)
			end
		end
	end)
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
	Emotes.stop()

	local push = Instance.new("LinearVelocity")
	push.Attachment0 = attachment
	push.RelativeTo = Enum.ActuatorRelativeTo.World
	push.ForceLimitMode = Enum.ForceLimitMode.PerAxis
	local force = root.AssemblyMass * 2000 -- assez pour la vitesse voulue en 1 ou 2 images, sans projeter le décor
	push.MaxAxesForce = Vector3.new(force, 0, force) -- horizontal seulement : la gravité reste
	local distance = number("DashDistance", Config.Dash.Distance) -- bonus Dash long, écrit par le serveur
	push.VectorVelocity = direction * (distance / Config.Dash.Duration)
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

	CharacterFx.dash(character, true, humanoid.FloorMaterial ~= Enum.Material.Air)
	Cosmetics.dash(player, Config.Dash.Duration) -- traînée équipée (#160)
	if humanoid.FloorMaterial == Enum.Material.Air then
		-- Dash en l'air : le pas d'air de Gwendal (#91).
		hang(root, humanoid, attachment)
		airAnimation(humanoid)
		Sounds.play("AirDash")
	else
		Animations.play("Dash")
	end
	Net.fireServer("Dash", direction)
end

function Dash.start()
	local bound = ""
	-- Touche choisie dans le menu Réglages (Controllers/Settings) ; relié de nouveau quand elle change.
	local function bind()
		local settings = Settings.get()
		local key = settings.Keys.Dash .. settings.Pad.Dash
		if key == bound then
			return
		end
		bound = key
		-- Priorité haute : passe avant le verrouillage de caméra de Roblox, qui utilise aussi Shift.
		ContextActionService:BindActionAtPriority(ACTION, function(_, state)
			if state == Enum.UserInputState.Begin then
				dash()
			end
			return Enum.ContextActionResult.Sink
		end, true, Enum.ContextActionPriority.High.Value, table.unpack(Settings.inputs("Dash")))
		ContextActionService:SetTitle(ACTION, "Dash")
		-- Mobile : gros bouton rond juste à gauche du bouton de saut.
		TouchButtons.place(ACTION, -1.02, 0.05, 0.92)
	end
	bind()
	Settings.changed.connect(bind)
end

return Dash
