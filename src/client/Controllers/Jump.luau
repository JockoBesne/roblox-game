--!strict
-- Saut côté joueur : double saut pour tout le monde (#68) et enchaînement saut + dash (issue #59).
-- - Double saut : Config.Jump.AirJumps = bonds en l'air permis avant de retoucher le sol.
--   Le 2e bond repart vers le haut de Config.Jump.DoubleJumpHeight
--   (vitesse verticale remise à neuf, même en pleine chute), avec le salto avant qui prend appui sur l'air, calé sur
--   le temps en l'air, puis une petite flexion à la réception.
-- - Saut depuis le sol : Config.Jump.Height studs, animation Jump ; pendant un dash, l'animation du dash laisse la place au salto.
-- Le client simule son propre personnage : le contrôle des déplacements (Systems/Movement) borne la hauteur.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Animations = require(script.Parent.Animations)
local Figures = require(script.Parent.Figures)
local Sounds = require(script.Parent.Sounds)
local Config = require(ReplicatedStorage.Shared.Config)
local JumpMath = require(ReplicatedStorage.Shared.Util.JumpMath)

local Jump = {}

local player = Players.LocalPlayer
local airJumpsUsed = 0
local leftGroundAt = 0
local lastAirJumpAt = 0
local lastRequestAt = 0

local saltoUntil = 0 -- fin prévue du salto du double saut (+ marge) : la réception ne suit que lui
local SALTO_LENGTH = 0.7 -- durée de Animations.SaltoAvant, si elle n'est pas encore chargée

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

-- Hauteur des pieds au-dessus du sol (rayon vers le bas), ou nil au-dessus du vide.
local function feetAboveGround(character: Model, root: BasePart, humanoid: Humanoid): number?
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.CollisionGroup = Config.PlayersGroup
	params.FilterDescendantsInstances = { character }
	local hit = workspace:Raycast(root.Position, Vector3.new(0, -60, 0), params)
	if not hit then
		return nil
	end
	return math.max(root.Position.Y - hit.Position.Y - (humanoid.HipHeight + root.Size.Y / 2), 0)
end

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
	-- Temps en l'air de ce 2e bond, d'après la hauteur des pieds au-dessus du sol (mesurée avant de repartir).
	-- Avec le bonus Ressort, le bond monte plus haut : le salto dure d'autant plus longtemps.
	local height = leap(Config.Jump.DoubleJumpHeight)
	local above = feetAboveGround(character, root, humanoid)
	local air = JumpMath.airtime(workspace.Gravity, height, above or Config.Jump.SaltoDefaultAbove)
	local v = root.AssemblyLinearVelocity
	local up = math.sqrt(2 * workspace.Gravity * height)
	root.AssemblyLinearVelocity = Vector3.new(v.X, up, v.Z)
	-- Salto avant qui prend appui sur l'air (Gwendal), joué à la vitesse qui le fait finir pile à la réception.
	-- La plateforme d'air et le ruban des pieds sont posés par Controllers/AirStepFx, vus par tous.
	Animations.stop("PasDAir")
	Animations.stop("AirFlip")
	local length = Animations.length("SaltoAvant") or SALTO_LENGTH
	Animations.play("SaltoAvant", if air > 0 then length / air else 1, 0)
	saltoUntil = now + air + 0.4
	-- Avec la carte Ressort, c'est le « boing » de Controllers/AirStepFx qui sonne : les deux ensemble se brouillent.
	if jumpBonus() <= 0 then
		local pitch = Config.Jump.AirStepPitch
		Sounds.play("AirStep", 1 + (math.random() * 2 - 1) * pitch)
	end
end

local function onCharacter(character: Model)
	local humanoid = character:WaitForChild("Humanoid", 10)
	if not (humanoid and humanoid:IsA("Humanoid")) then
		return
	end
	setJumpHeight(humanoid)
	airJumpsUsed = 0
	saltoUntil = 0 -- un nouveau personnage n'hérite pas de la réception de l'ancien
	humanoid.StateChanged:Connect(function(_, new)
		if new == Enum.HumanoidStateType.Jumping then
			leftGroundAt = os.clock()
			-- Saut pendant le dash : salto au lieu de garder la pose du dash. Sinon, notre saut.
			if Animations.isPlaying("Dash") then
				Animations.stop("Dash")
				Animations.play("AirFlip")
			elseif not Animations.figurePlaying() then
				Animations.play("Jump")
			end
		elseif new == Enum.HumanoidStateType.Freefall then
			if leftGroundAt == 0 then
				leftGroundAt = os.clock() -- tombé d'un rebord, sans sauter
			end
		elseif new == Enum.HumanoidStateType.Landed or new == Enum.HumanoidStateType.Running then
			airJumpsUsed = 0
			leftGroundAt = 0
			Animations.stop("Jump") -- au sol, la course reprend (Jump est au-dessus, en priorité Action)
			-- Réception du salto du double saut : petite flexion, sauf si une figure (ou le dash en l'air) l'a remplacé,
			-- ou si un touché, l'élimination ou la victoire se joue (la flexion les couperait).
			if os.clock() < saltoUntil then
				saltoUntil = 0
				if
					not Animations.figurePlaying()
					and not Animations.isPlaying("Hit")
					and not Animations.isPlaying("Eliminated")
					and not Animations.isPlaying("Victory")
				then
					Animations.play("ReceptionSalto")
				end
			end
		end
	end)
end

function Jump.start()
	player.CharacterAdded:Connect(onCharacter)
	if player.Character then
		task.spawn(onCharacter, player.Character)
	end
	UserInputService.JumpRequest:Connect(airJump)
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
