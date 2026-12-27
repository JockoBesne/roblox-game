--!strict
-- Effets du double saut avec la carte Ressort (JumpBonus > 0, #92), vus par tous. Affichage seulement, aucun remote.
-- Chaque client regarde les animations jouées par tous les personnages (Roblox les montre déjà à tout le monde) : quand
-- l'un d'eux lance Animations.SaltoAvant, on pose sous ses pieds les vagues de caoutchouc du saut au sol, dans l'air
-- (Controllers/SpringFx), et on allume un ruban doré aux pieds pendant la rotation, entre RIBBON_FROM et RIBBON_TO secondes
-- de l'animation. Pour soi, « boing » plus aigu qu'au sol et secousse de caméra plus légère.
-- Sans la carte, les effets du double saut sont dans Controllers/MoveFx.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Animations = require(script.Parent.Animations)
local Sounds = require(script.Parent.Sounds)
local SpringFx = require(script.Parent.SpringFx)

-- Réglages visuels.
local SPRING_LIGHT, SPRING_MID = Color3.fromHex("#FFD34E"), Color3.fromHex("#FF8C24") -- couleurs de la carte Ressort
local SPRING_PITCH = 1.3 -- le « boing » du double saut, plus aigu que celui du sol
local SPRING_SHAKE = 0.6 -- secousse : part de celle du saut depuis le sol
local PRESS = 0.05 -- secondes entre l'appui et la secousse
local RIBBON_FROM, RIBBON_TO = 0.1, 0.46 -- ruban allumé entre ces moments de l'animation (secondes, à vitesse 1)
local RIBBON_MAX = 1.5 -- secondes : le ruban s'éteint au plus tard après ce délai, quoi qu'il arrive
local MIN_GAP = 0.25 -- secondes entre deux effets d'un même personnage (un tricheur ne peut pas en abuser)

local AirStepFx = {}

local player = Players.LocalPlayer
local lastAt: { [Model]: number } = {}
local ribbons: { [Model]: { Trail } } = {}
local ribbonWatch: { [Model]: RBXScriptConnection } = {} -- suivi du ruban en cours, par personnage

-- Ruban de chaque pied, créé une fois par personnage (éteint en dehors du salto).
local function legRibbons(character: Model): { Trail }
	local existing = ribbons[character]
	if existing then
		return existing
	end
	local trails: { Trail } = {}
	for _, side in { "Left", "Right" } do
		local leg = character:FindFirstChild(side .. "LowerLeg")
		local foot = character:FindFirstChild(side .. "Foot")
		if leg and foot and leg:IsA("BasePart") and foot:IsA("BasePart") then
			local top = Instance.new("Attachment")
			top.Name = "AirStepTop"
			top.Position = Vector3.new(0, leg.Size.Y * 0.15, 0)
			top.Parent = leg
			local bottom = Instance.new("Attachment")
			bottom.Name = "AirStepBottom"
			bottom.Position = Vector3.new(0, -foot.Size.Y / 2, 0)
			bottom.Parent = foot
			local trail = Instance.new("Trail")
			trail.Name = "AirStepRibbon"
			trail.Attachment0 = top
			trail.Attachment1 = bottom
			trail.Lifetime = 0.28
			trail.MinLength = 0.05
			trail.FaceCamera = false
			trail.Color = ColorSequence.new(SPRING_LIGHT, SPRING_MID)
			trail.LightEmission = 0.4
			trail.LightInfluence = 0
			trail.Transparency = NumberSequence.new(0.2, 1)
			trail.WidthScale = NumberSequence.new(1, 0.2)
			trail.Enabled = false
			trail.Parent = leg
			table.insert(trails, trail)
		end
	end
	if #trails == 2 then
		ribbons[character] = trails -- mémorisé seulement complet : un personnage encore en chargement réessaie au saut suivant
	else
		for _, trail in trails do
			trail:Destroy()
		end
		trails = {}
	end
	return trails
end

local function setRibbons(trails: { Trail }, on: boolean)
	for _, trail in trails do
		if on and not trail.Enabled then
			trail:Clear()
		end
		trail.Enabled = on
	end
end

local function play(character: Model, track: AnimationTrack)
	local root = character:FindFirstChild("HumanoidRootPart")
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local owner = Players:GetPlayerFromCharacter(character)
	local bonus = owner and owner:GetAttribute("JumpBonus")
	if not (root and root:IsA("BasePart") and humanoid) or typeof(bonus) ~= "number" or bonus <= 0 then
		return
	end
	local now = os.clock()
	if now - (lastAt[character] or -math.huge) < MIN_GAP then
		return
	end
	lastAt[character] = now
	-- Vagues sous les pieds, au moment de l'appui.
	local feet = root.Position - Vector3.new(0, humanoid.HipHeight + root.Size.Y / 2, 0)
	-- 2 studs par carte, même calcul qu'au sol ; 0 carte (bonus < 1) : SpringFx prend la plus petite taille.
	SpringFx.playAir(feet, math.round(bonus / 2))
	if character == player.Character then
		Sounds.play("Spring", SPRING_PITCH)
		task.delay(PRESS, SpringFx.shake, humanoid, SPRING_SHAKE)
	end
	-- Ruban : suit le temps de l'animation, s'éteint quand elle s'arrête.
	-- Un seul suivi par personnage, et RIBBON_MAX secondes au plus : un salto figé ou en boucle (tricheur) ne laisse
	-- pas de suivi qui tourne indéfiniment chez les autres joueurs.
	local previous = ribbonWatch[character]
	if previous then
		previous:Disconnect()
	end
	local trails = legRibbons(character)
	local startedAt = os.clock()
	local connection: RBXScriptConnection
	connection = RunService.Heartbeat:Connect(function()
		local t = track.TimePosition
		local done = not track.IsPlaying or t > RIBBON_TO or not character.Parent or os.clock() - startedAt > RIBBON_MAX
		setRibbons(trails, not done and t >= RIBBON_FROM)
		if done then
			connection:Disconnect()
			if ribbonWatch[character] == connection then
				ribbonWatch[character] = nil
			end
		end
	end)
	ribbonWatch[character] = connection
end

local function watchCharacter(character: Model)
	local humanoid = character:WaitForChild("Humanoid", 10)
	local animator = humanoid and humanoid:WaitForChild("Animator", 10)
	if not (animator and animator:IsA("Animator")) then
		return
	end
	local played: RBXScriptConnection
	-- Coupée quand le personnage quitte le jeu (réapparition, départ du joueur).
	local removed: RBXScriptConnection
	removed = character.AncestryChanged:Connect(function()
		if not character.Parent then
			played:Disconnect()
			removed:Disconnect()
			lastAt[character] = nil
			ribbons[character] = nil
			local watch = ribbonWatch[character]
			if watch then
				watch:Disconnect()
				ribbonWatch[character] = nil
			end
		end
	end)
	played = animator.AnimationPlayed:Connect(function(track: AnimationTrack)
		if Animations.nameOf(track) == "SaltoAvant" then
			play(character, track)
		end
	end)
end

local characterAdded: { [Player]: RBXScriptConnection } = {}

local function watchPlayer(target: Player)
	if target.Character then
		task.spawn(watchCharacter, target.Character)
	end
	characterAdded[target] = target.CharacterAdded:Connect(watchCharacter)
end

function AirStepFx.start()
	for _, target in Players:GetPlayers() do
		watchPlayer(target)
	end
	Players.PlayerAdded:Connect(watchPlayer)
	Players.PlayerRemoving:Connect(function(target)
		local connection = characterAdded[target]
		if connection then
			connection:Disconnect()
			characterAdded[target] = nil
		end
	end)
end

return AirStepFx
