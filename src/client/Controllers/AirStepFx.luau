--!strict
-- Effets du double saut (salto avant qui prend appui sur l'air, Gwendal), vus par tous. Affichage seulement, aucun remote.
-- Chaque client regarde les animations jouées par tous les personnages (Roblox les montre déjà à tout le monde) : quand
-- l'un d'eux lance Animations.SaltoAvant, on pose sous ses pieds une « plateforme d'air » et on allume un ruban aux pieds
-- pendant la rotation. Effets faits par script et validés par Gwendal dans sa copie d'essai (animations.rbxl) :
-- - plateforme : 3 anneaux (Beams courbés, un liseré foncé pour rester lisible sur fond clair) qui s'écrasent un instant
--   sous l'appui (PRESS) puis s'élargissent et s'effacent (LIFE), un éclair blanc, et pour soi des traits et bouffées d'air ;
-- - ruban : traînée bleutée du bas des jambes aux pieds, entre RIBBON_FROM et RIBBON_TO secondes de l'animation.
-- Téléphone : 2 pièces et 12 Beams par saut, détruits aussitôt ; les particules seulement pour son propre saut.
-- Carte Ressort (JumpBonus > 0, #92) : à la place de la plateforme, les vagues de caoutchouc du saut au sol, dans l'air
-- (Controllers/SpringFx) ; ruban doré ; pour soi, « boing » plus aigu qu'au sol (à la place du pouf, Controllers/Jump)
-- et secousse de caméra plus légère.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local Sounds = require(script.Parent.Sounds)
local SpringFx = require(script.Parent.SpringFx)

-- Réglages visuels.
local DARK = Color3.fromRGB(45, 95, 190) -- liseré foncé : fait ressortir l'air sur fond clair
local MID = Color3.fromRGB(140, 200, 255)
local LIGHT = Color3.fromRGB(230, 246, 255)
local SPRING_LIGHT, SPRING_MID = Color3.fromHex("#FFD34E"), Color3.fromHex("#FF8C24") -- couleurs de la carte Ressort
local SPRING_PITCH = 1.3 -- le « boing » du double saut, plus aigu que celui du sol
local SPRING_SHAKE = 0.6 -- secousse : part de celle du saut depuis le sol
local PRESS = 0.05 -- secondes où la plateforme s'écrase sous l'appui
local LIFE = 0.34 -- durée totale de la plateforme
local RIBBON_FROM, RIBBON_TO = 0.1, 0.46 -- ruban allumé entre ces moments de l'animation (secondes, à vitesse 1)
local RIBBON_MAX = 1.5 -- secondes : le ruban s'éteint au plus tard après ce délai, quoi qu'il arrive
local MIN_GAP = 0.25 -- secondes entre deux plateformes d'un même personnage (un tricheur ne peut pas en abuser)
local OVER = math.rad(1.5) -- chevauchement des quarts d'anneau : pas de jour entre eux
local K = 4 / 3 * math.tan((math.pi / 2 + 2 * OVER) / 4) -- courbure d'un quart d'anneau en Beam (Bézier)

type Ring = { atts: { { Attachment } }, beams: { Beam } }
type Platform = { anchor: Part, dark: Ring, mid: Ring, inner: Ring, flash: Part }

local AirStepFx = {}

local player = Players.LocalPlayer
local folder: Folder? = nil
local saltoId = ""
local lastAt: { [Model]: number } = {}
local ribbons: { [Model]: { Trail } } = {}
local ribbonWatch: { [Model]: RBXScriptConnection } = {} -- suivi du ruban en cours, par personnage

-- Numéro seul : « rbxassetid://123 » et « http://www.roblox.com/asset/?id=123 » désignent la même animation.
local function assetNumber(id: string): string
	return string.match(id, "%d+$") or id
end

local function fxFolder(): Folder
	local current = folder
	if current and current.Parent then
		return current
	end
	local created = Instance.new("Folder")
	created.Name = "AirStepFx"
	created.Parent = workspace
	folder = created
	return created
end

local function lerp(a: number, b: number, t: number): number
	return a + (b - a) * math.clamp(t, 0, 1)
end

local function outQuad(t: number): number
	t = math.clamp(t, 0, 1)
	return 1 - (1 - t) * (1 - t)
end

local function fxPart(): Part
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.CastShadow = false
	return part
end

local function newRing(anchor: Part, color: Color3, emission: number, z: number): Ring
	local ring: Ring = { atts = {}, beams = {} }
	for i = 1, 4 do
		local a0 = Instance.new("Attachment")
		a0.Parent = anchor
		local a1 = Instance.new("Attachment")
		a1.Parent = anchor
		local beam = Instance.new("Beam")
		beam.Attachment0 = a0
		beam.Attachment1 = a1
		beam.Color = ColorSequence.new(color)
		beam.LightEmission = emission
		beam.LightInfluence = 0
		beam.FaceCamera = true
		beam.Segments = 12
		beam.ZOffset = z
		beam.Parent = anchor
		ring.atts[i] = { a0, a1 }
		ring.beams[i] = beam
	end
	return ring
end

-- Point de l'anneau à l'angle `angle`, orienté le long du cercle (la courbure du Beam suit cette direction).
local function place(attachment: Attachment, angle: number, radius: number)
	attachment.CFrame = CFrame.fromMatrix(
		Vector3.new(math.cos(angle) * radius, 0, math.sin(angle) * radius),
		Vector3.new(-math.sin(angle), 0, math.cos(angle)),
		Vector3.yAxis
	)
end

local function setRing(ring: Ring, radius: number, width: number, transparency: number)
	if transparency >= 1 then
		if ring.beams[1].Enabled then
			for _, beam in ring.beams do
				beam.Enabled = false -- anneau devenu invisible : plus rien à recalculer
			end
		end
		return
	end
	for i, pair in ring.atts do
		local angle = (i - 1) * math.pi / 2
		place(pair[1], angle - OVER, radius)
		place(pair[2], angle + math.pi / 2 + OVER, radius)
	end
	local alpha = NumberSequence.new(math.clamp(transparency, 0, 1))
	for _, beam in ring.beams do
		beam.CurveSize0 = K * radius
		beam.CurveSize1 = K * radius
		beam.Width0 = width
		beam.Width1 = width
		beam.Transparency = alpha
	end
end

local function render(p: Platform, t: number)
	if t < PRESS then
		-- Appui : l'air s'écrase sous les pieds.
		local k = t / PRESS
		setRing(p.dark, lerp(1.9, 2.4, k), 0.55, 0.25)
		setRing(p.mid, lerp(1.6, 2.1, k), 0.35, 0.1)
		setRing(p.inner, lerp(0.9, 1.1, k), 0.25, 0.35)
		local d = lerp(3.4, 2.8, k)
		p.flash.Size = Vector3.new(0.08, d, d)
		p.flash.Transparency = lerp(0.55, 0.15, k)
	else
		-- Éclatement : les anneaux s'élargissent vite puis ralentissent en s'effaçant.
		local k = outQuad((t - PRESS) / (LIFE - PRESS))
		setRing(p.dark, lerp(2.4, 7, k), lerp(0.55, 0.15, k), lerp(0.25, 1, k * 1.15))
		setRing(p.mid, lerp(2.1, 6.4, k), lerp(0.35, 0.12, k), lerp(0.1, 1, k))
		setRing(p.inner, lerp(1.1, 3.6, k), lerp(0.25, 0.08, k), lerp(0.35, 1, k * 1.3))
		local f = math.clamp((t - PRESS) / 0.08, 0, 1)
		local d = lerp(2.8, 3.8, f)
		p.flash.Size = Vector3.new(0.05, d, d)
		p.flash.Transparency = lerp(0.15, 1, f)
	end
end

-- Traits d'air qui fusent à l'horizontale et petites bouffées : seulement pour son propre saut.
local function burst(anchor: Part)
	local at = Instance.new("Attachment")
	at.Parent = anchor
	local streak = Instance.new("ParticleEmitter")
	streak.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	streak.Enabled = false
	streak.Rate = 0
	streak.EmissionDirection = Enum.NormalId.Front
	streak.Speed = NumberRange.new(24, 32)
	streak.Drag = 7
	streak.SpreadAngle = Vector2.new(6, 6)
	streak.Lifetime = NumberRange.new(0.16, 0.24)
	streak.Orientation = Enum.ParticleOrientation.VelocityParallel
	streak.Size = NumberSequence.new(0.5, 0.1)
	streak.Squash = NumberSequence.new(1.8)
	streak.Transparency = NumberSequence.new(0, 1)
	streak.Color = ColorSequence.new(LIGHT)
	streak.LightEmission = 0.6
	streak.LightInfluence = 0
	streak.Parent = at
	local puff = Instance.new("ParticleEmitter")
	puff.Texture = "rbxasset://textures/particles/smoke_main.dds"
	puff.Enabled = false
	puff.Rate = 0
	puff.EmissionDirection = Enum.NormalId.Front
	puff.Speed = NumberRange.new(5, 8)
	puff.Drag = 4
	puff.SpreadAngle = Vector2.new(20, 10)
	puff.Lifetime = NumberRange.new(0.3, 0.4)
	puff.RotSpeed = NumberRange.new(-90, 90)
	puff.Size = NumberSequence.new(1, 2.6)
	puff.Transparency = NumberSequence.new(0.45, 1)
	puff.Color = ColorSequence.new(MID)
	puff.LightEmission = 0
	puff.LightInfluence = 0
	puff.Parent = at
	for i = 1, 8 do
		local angle = (i + math.random() * 0.6) / 8 * math.pi * 2
		at.CFrame = CFrame.lookAt(Vector3.zero, Vector3.new(math.cos(angle), -0.25, math.sin(angle)))
		streak:Emit(1)
		if i % 2 == 0 then
			puff:Emit(1)
		end
	end
end

local function platform(at: Vector3, own: boolean)
	local anchor = fxPart()
	anchor.Name = "PlateformeAir"
	anchor.Transparency = 1
	anchor.Size = Vector3.one * 0.2
	anchor.CFrame = CFrame.new(at)
	local flash = fxPart()
	flash.Material = Enum.Material.Neon
	flash.Color = LIGHT
	flash.Shape = Enum.PartType.Cylinder
	flash.CFrame = CFrame.new(at) * CFrame.Angles(0, 0, math.rad(90))
	flash.Parent = anchor
	local p: Platform = {
		anchor = anchor,
		dark = newRing(anchor, DARK, 0, 0),
		mid = newRing(anchor, MID, 0.5, 1),
		inner = newRing(anchor, LIGHT, 0.8, 2),
		flash = flash,
	}
	render(p, 0)
	anchor.Parent = fxFolder()
	local start = os.clock()
	local burstDone = not own
	local connection: RBXScriptConnection
	connection = RunService.Heartbeat:Connect(function()
		local t = os.clock() - start
		if not burstDone and t >= PRESS then
			burstDone = true
			burst(anchor)
		end
		if t >= LIFE then
			connection:Disconnect()
			-- Les particules déjà lancées finissent leur vie (0,4 s au plus) avant de disparaître avec l'ancre.
			for _, child in anchor:GetChildren() do
				if child:IsA("Beam") or child:IsA("BasePart") then
					child:Destroy()
				end
			end
			task.delay(0.5, function()
				anchor:Destroy()
			end)
			return
		end
		render(p, t)
	end)
end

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
			trail.Color = ColorSequence.new(LIGHT, MID)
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
	if not (root and root:IsA("BasePart") and humanoid) then
		return
	end
	local now = os.clock()
	if now - (lastAt[character] or -math.huge) < MIN_GAP then
		return
	end
	lastAt[character] = now
	-- Plateforme sous les pieds, au moment de l'appui.
	local feet = root.Position - Vector3.new(0, humanoid.HipHeight + root.Size.Y / 2, 0)
	local owner = Players:GetPlayerFromCharacter(character)
	local bonus = owner and owner:GetAttribute("JumpBonus")
	local spring = typeof(bonus) == "number" and bonus > 0
	local cards = if typeof(bonus) == "number" then math.round(bonus / 2) else 0 -- 2 par carte, même calcul qu'au sol
	local own = character == player.Character
	if spring then
		SpringFx.playAir(feet, cards) -- 0 carte (bonus < 1) : SpringFx prend la plus petite taille
		if own then
			Sounds.play("Spring", SPRING_PITCH)
			task.delay(PRESS, SpringFx.shake, humanoid, SPRING_SHAKE)
		end
	else
		platform(feet, own)
	end
	-- Ruban : suit le temps de l'animation (sa vitesse est calée sur le temps en l'air), s'éteint quand elle s'arrête.
	-- Un seul suivi par personnage, et RIBBON_MAX secondes au plus : un salto figé ou en boucle (tricheur) ne laisse
	-- pas de suivi qui tourne indéfiniment chez les autres joueurs.
	local previous = ribbonWatch[character]
	if previous then
		previous:Disconnect()
	end
	local trails = legRibbons(character)
	for _, trail in trails do
		trail.Color = if spring then ColorSequence.new(SPRING_LIGHT, SPRING_MID) else ColorSequence.new(LIGHT, MID)
	end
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
		-- Studio : un brouillon de SaltoAvant (ReplicatedStorage.AnimationsAPublier) a un autre numéro que Config,
		-- donc pas d'effets pendant l'essai d'un brouillon. Normal, ce n'est pas une panne.
		local animation = track.Animation
		if animation and saltoId ~= "" and assetNumber(animation.AnimationId) == saltoId then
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
	saltoId = assetNumber(Config.Animations.SaltoAvant.Id)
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
