--!strict
-- Saut côté joueur : double saut pour tout le monde (#68) et enchaînement saut + dash (issue #59).
-- - Double saut : Config.Jump.AirJumps = bonds en l'air permis avant de retoucher le sol.
--   Le 2e bond repart vers le haut de Config.Jump.DoubleJumpHeight (vitesse verticale remise à neuf, même en pleine
--   chute), avec un salto avant.
-- - Saut depuis le sol : Config.Jump.Height studs, animation Jump puis JumpLeft (un côté puis l'autre), même pendant un dash.
-- - En l'air, chaque geste finit en pose de chute, tenue jusqu'au sol. Réception : rien de plus après un petit saut ;
--   après une grande chute, roulade si le joueur court, flexion sinon.
-- Les effets, les sons et la caméra des gestes sont lancés par leur animation (Controllers/MoveFx).
-- Le client simule son propre personnage : le contrôle des déplacements (Systems/Movement) borne la hauteur.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Animations = require(script.Parent.Animations)
local Camera = require(script.Parent.Camera)
local Figures = require(script.Parent.Figures)
local Sounds = require(script.Parent.Sounds)
local Config = require(ReplicatedStorage.Shared.Config)

local Jump = {}

local player = Players.LocalPlayer
local airJumpsUsed = 0
local leftGroundAt = 0
local lastAirJumpAt = 0
local lastRequestAt = 0
local leftSide = false -- côté du prochain saut
local airborne = false
local rolledAt = 0
local fall = 0 -- plus grande vitesse de chute depuis le décollage (studs/s)

-- Vitesses de chute (studs/s) à la réception : son léger, appui de la caméra, roulade (chute d'environ 9 studs).
local SOFT_FROM, CAMERA_FROM, ROLL_FROM = 30, 44, 58
local ROLL_TIME = 0.44 -- secondes de roulade avant de reprendre la course
local REBOUND = -10 -- vitesse à partir de laquelle un nouvel élan vers le haut efface la chute d'avant
local FALL_FROM = 14 -- vitesse à partir de laquelle un personnage tombé d'un bord prend la pose de chute

-- Bonus Ressort (écrit par le serveur) : studs en plus sur chacun des deux bonds.
local function jumpBonus(): number
	local bonus = player:GetAttribute("JumpBonus")
	return if typeof(bonus) == "number" then bonus else 0
end

-- Niveau du joueur (LevelBoost, écrit par le serveur) : bonds un peu plus hauts, en proportion (+15 % au plus).
local function leap(height: number): number
	local boost = player:GetAttribute("LevelBoost")
	return (height + jumpBonus()) * (if typeof(boost) == "number" then 1 + boost else 1)
end

local function setJumpHeight(humanoid: Humanoid)
	humanoid.UseJumpPower = false
	humanoid.JumpHeight = leap(Config.Jump.Height)
end

local IN_AIR: { [Enum.HumanoidStateType]: boolean } = {
	[Enum.HumanoidStateType.Jumping] = true,
	[Enum.HumanoidStateType.Freefall] = true,
}

local function airJump()
	-- JumpRequest se répète à chaque image tant que la touche (ou le bouton mobile) reste enfoncée : seul un nouvel
	-- appui compte, sinon garder la touche enfoncée gâcherait le 2e bond tout de suite.
	local gap = os.clock() - lastRequestAt
	lastRequestAt = os.clock()
	if gap < 0.1 then
		return
	end
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not (character and humanoid and root and root:IsA("BasePart")) or root.Anchored or humanoid.Health <= 0 then
		return
	end
	if airJumpsUsed >= Config.Jump.AirJumps or not IN_AIR[humanoid:GetState()] or Figures.leaping() then
		return
	end
	-- JumpRequest arrive en rafale quand la touche reste enfoncée : on attend d'avoir vraiment quitté le sol,
	-- et un bond à la fois.
	local now = os.clock()
	if now - leftGroundAt < 0.08 or now - lastAirJumpAt < 0.25 then
		return
	end
	airJumpsUsed += 1
	lastAirJumpAt = now
	-- Double saut pendant le flottement du dash en l'air : gravité normale, sinon il monterait 2,5 fois plus haut.
	local lift = root:FindFirstChild("AirDashLift")
	if lift then
		lift:Destroy()
	end
	local height = leap(Config.Jump.DoubleJumpHeight)
	local v = root.AssemblyLinearVelocity
	local up = math.sqrt(2 * workspace.Gravity * height)
	root.AssemblyLinearVelocity = Vector3.new(v.X, up, v.Z)
	Animations.play("SaltoAvant")
end

-- Fin d'un geste en l'air. `speed` : vitesse de chute au contact.
local function land(humanoid: Humanoid, speed: number)
	for _, name: Animations.Name in { "Jump", "JumpLeft", "SaltoAvant", "PasDAir", "Fall" } :: { Animations.Name } do
		if Animations.isPlaying(name) then
			Animations.stop(name, 0.12)
		end
	end
	if Animations.figurePlaying() then
		return -- réception de la figure : son animation et Controllers/MoveFx
	end
	if speed > CAMERA_FROM then
		Camera.play("Landing", math.clamp((speed - CAMERA_FROM) / 36, 0.12, 1))
	end
	if speed < ROLL_FROM then
		if speed > SOFT_FROM then
			Sounds.move("Land", 0.45, 1.15)
		end
	elseif Animations.busy() then -- dash, touché, élimination, victoire : la réception ne les coupe pas
		Sounds.move("Land", 0.8)
	elseif humanoid.MoveDirection.Magnitude < 0.1 then
		Animations.play("ReceptionSalto")
	else
		Animations.play("Roll")
		local token = os.clock()
		rolledAt = token
		task.delay(ROLL_TIME, function()
			if rolledAt == token and Animations.isPlaying("Roll") then
				Animations.stop("Roll", 0.16)
			end
		end)
	end
end

local function onCharacter(character: Model)
	local humanoid = character:WaitForChild("Humanoid", 10)
	if not (humanoid and humanoid:IsA("Humanoid")) then
		return
	end
	setJumpHeight(humanoid)
	-- taille changée par le menu admin (ScaleTo) : le saut garde sa hauteur
	humanoid:GetPropertyChangedSignal("JumpHeight"):Connect(function()
		setJumpHeight(humanoid)
	end)
	airJumpsUsed = 0
	airborne, fall = false, 0
	humanoid.StateChanged:Connect(function(_, new)
		if new == Enum.HumanoidStateType.Jumping then
			leftGroundAt = os.clock()
			airborne = true
			-- Pendant le relevé d'une figure aussi : le saut le coupe, avec son geste et son bruit.
			if not Figures.leaping() then
				leftSide = not leftSide
				Animations.play(if leftSide then "JumpLeft" else "Jump")
			end
		elseif new == Enum.HumanoidStateType.Freefall then
			airborne = true
			if leftGroundAt == 0 then
				leftGroundAt = os.clock() -- tombé d'un rebord, sans sauter
			end
		elseif new == Enum.HumanoidStateType.Landed or new == Enum.HumanoidStateType.Running then
			airJumpsUsed = 0
			leftGroundAt = 0
			if airborne then
				airborne = false
				local speed = fall
				fall = 0
				land(humanoid, speed)
			end
		end
	end)
end

-- Vitesse de chute, relevée en l'air : au contact, elle est déjà retombée à zéro.
local function watchFall()
	if not airborne then
		return
	end
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not (humanoid and root and root:IsA("BasePart")) then
		return
	end
	local down = -root.AssemblyLinearVelocity.Y
	if root.Anchored or down < REBOUND then
		fall = 0 -- figé (éliminé, trou noir) ou reparti vers le haut (dash en l'air, double saut)
		return
	end
	fall = math.max(fall, down)
	if fall > FALL_FROM and humanoid:GetState() == Enum.HumanoidStateType.Freefall and not Animations.busy() then
		Animations.play("Fall")
	end
end

function Jump.start()
	player.CharacterAdded:Connect(onCharacter)
	if player.Character then
		task.spawn(onCharacter, player.Character)
	end
	UserInputService.JumpRequest:Connect(airJump)
	RunService.Heartbeat:Connect(watchFall)
	-- Carte Ressort prise (ou manche finie), niveau chargé : le saut change tout de suite, sans attendre la réapparition.
	local function refresh()
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if humanoid then
			setJumpHeight(humanoid)
		end
	end
	player:GetAttributeChangedSignal("JumpBonus"):Connect(refresh)
	player:GetAttributeChangedSignal("LevelBoost"):Connect(refresh)
end

return Jump
