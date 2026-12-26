--!strict
-- Effets visuels sur les personnages, vus par tous (issue #62). Affichage seulement.
-- - Dash (« flash step », #90) : petit nuage de poussière au départ, une traînée blanche droite et nette, et pour
--   son propre dash un coup de zoom de la caméra. Pas d'images fantômes : réservées au skin Phantom Step. Son propre dash part tout de suite (Controllers/Dash) ; celui des autres
--   suit l'attribut DashingUntil écrit par le serveur.
-- - Touché (InvincibleUntil relancé) : étincelles et onde de choc blanche.
-- - Élimination (Alive passe à false pendant la manche) : explosion de fumée et d'étoiles, onde rouge, puis
--   nouveau nuage quand le joueur part en tribune (Config.Round.EliminationDelay).
-- - Double saut : plateforme d'air et ruban des pieds, dans Controllers/AirStepFx.
-- - Bonus : corps translucide et bleuté au dash avec Fantôme, renaissance du Phénix, aura dorée du Roi
--   de l'arène, annonce à tout le serveur quand quelqu'un prend une légendaire.
-- Mobile d'abord : tout est éphémère (Debris), peu de particules, aucune collision ni requête.

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Announcer = require(script.Parent.Announcer)
local BonusData = require(ReplicatedStorage.Shared.BonusData)
local Camera = require(script.Parent.Camera)
local Config = require(ReplicatedStorage.Shared.Config)
local Cosmetics = require(script.Parent.Cosmetics)
local Texts = require(ReplicatedStorage.Shared.Texts)

-- Réglages visuels (le graphiste peut les ajuster ici).
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local SPARK = "rbxasset://textures/particles/sparkles_main.dds"
local DUST_COLOR = Color3.fromRGB(205, 195, 180) -- poussière du départ du dash
local GHOST_COLOR = Color3.fromRGB(120, 200, 255) -- dash avec le bonus Fantôme : on voit qu'il traverse les balles
local GHOST_TRANSPARENCY = 0.5 -- corps translucide pendant le dash Fantôme
local GOLD = Color3.fromRGB(255, 200, 60)

local CharacterFx = {}

local player = Players.LocalPlayer
local lastLocalDash = 0

local function root(character: Model?): BasePart?
	local part = character and character:FindFirstChild("HumanoidRootPart")
	return if part and part:IsA("BasePart") then part else nil
end

-- Petite pièce invisible, ancrée, sans collision : support des particules et des formes d'effet.
local function holder(position: Vector3, life: number): Part
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.CastShadow = false
	part.Transparency = 1
	part.Size = Vector3.one * 0.2
	part.Position = position
	part.Parent = workspace
	Debris:AddItem(part, life)
	return part
end

type Burst = {
	texture: string,
	count: number,
	color: ColorSequence,
	size: NumberSequence,
	life: NumberRange,
	speed: NumberRange,
	lightEmission: number?,
	drag: number?,
}

local function burst(position: Vector3, b: Burst)
	local attachment = Instance.new("Attachment")
	attachment.Parent = holder(position, b.life.Max + 0.5)
	local emitter = Instance.new("ParticleEmitter")
	emitter.Enabled = false
	emitter.Texture = b.texture
	emitter.Color = b.color
	emitter.Size = b.size
	emitter.Lifetime = b.life
	emitter.Speed = b.speed
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Rotation = NumberRange.new(0, 360)
	emitter.RotSpeed = NumberRange.new(-90, 90)
	emitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.2),
		NumberSequenceKeypoint.new(1, 1),
	})
	emitter.LightEmission = b.lightEmission or 0
	emitter.Drag = b.drag or 4
	emitter.Parent = attachment
	emitter:Emit(b.count)
end

local function smoke(position: Vector3, count: number, scale: number)
	burst(position, {
		texture = SMOKE,
		count = count,
		color = ColorSequence.new(Color3.fromRGB(235, 235, 240), Color3.fromRGB(150, 150, 165)),
		size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1.5 * scale),
			NumberSequenceKeypoint.new(1, 4 * scale),
		}),
		life = NumberRange.new(0.35, 0.6),
		speed = NumberRange.new(4 * scale, 9 * scale),
	})
end

local function sparks(position: Vector3, count: number, color: Color3)
	burst(position, {
		texture = SPARK,
		count = count,
		color = ColorSequence.new(Color3.new(1, 1, 1), color),
		size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 2.2),
			NumberSequenceKeypoint.new(1, 0),
		}),
		life = NumberRange.new(0.25, 0.45),
		speed = NumberRange.new(14, 24),
		lightEmission = 1,
		drag = 6,
	})
end

-- Sphère lumineuse qui grossit et s'efface : l'« onde de choc ».
local function shockwave(position: Vector3, color: Color3, size: number, duration: number)
	local ball = holder(position, duration + 0.1)
	ball.Shape = Enum.PartType.Ball
	ball.Material = Enum.Material.Neon
	ball.Color = color
	ball.Size = Vector3.one * 1
	ball.Transparency = 0.35
	TweenService:Create(
		ball,
		TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Size = Vector3.one * size, Transparency = 1 }
	):Play()
end

-- Anneau de lumière à plat au sol, qui s'ouvre jusqu'à `size` studs de diamètre (`closing` : qui se referme). Ne cache
-- pas les balles, contrairement à l'onde de choc : à préférer pour les grandes tailles.
local function ring(position: Vector3, colors: ColorSequence, size: number, duration: number, closing: boolean?)
	local width = size / 0.9 -- marge pour l'épaisseur du trait
	local plate = holder(position, duration + 0.1)
	plate.Size = Vector3.new(width, 0.05, width)
	plate.Position = position
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Top
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = math.min(20, 800 / width) -- grand anneau : image plus grossière, même mémoire
	gui.LightInfluence = 0
	local shape = Instance.new("Frame")
	shape.BackgroundTransparency = 1
	shape.AnchorPoint = Vector2.new(0.5, 0.5)
	shape.Position = UDim2.fromScale(0.5, 0.5)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = shape
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.new(1, 1, 1)
	local gradient = Instance.new("UIGradient")
	gradient.Color = colors
	gradient.Parent = stroke
	stroke.Parent = shape
	shape.Parent = gui
	gui.Parent = plate

	local thick = 0.04 * width * gui.PixelsPerStud
	local grow = TweenInfo.new(
		duration,
		Enum.EasingStyle.Quart,
		if closing then Enum.EasingDirection.In else Enum.EasingDirection.Out
	)
	local fade = TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.In) -- encore visible à sa taille finale
	shape.Size = if closing then UDim2.fromScale(0.9, 0.9) else UDim2.fromScale(0.05, 0.05)
	stroke.Thickness = if closing then thick / 4 else thick
	stroke.Transparency = if closing then 0.6 else 0
	TweenService
		:Create(shape, grow, { Size = if closing then UDim2.fromScale(0.05, 0.05) else UDim2.fromScale(0.9, 0.9) })
		:Play()
	TweenService:Create(
		stroke,
		fade,
		if closing then { Thickness = thick, Transparency = 0 } else { Thickness = thick / 8, Transparency = 1 }
	):Play()
end

-- Traînées créées une fois par personnage, allumées pendant le dash.
local function trails(character: Model): { Trail }
	local found: { Trail } = {}
	for _, item in character:GetDescendants() do
		if item:IsA("Trail") and item.Name == "DashTrail" then
			table.insert(found, item)
		end
	end
	if #found > 0 then
		return found
	end
	local function make(partName: string, half: number, width: number, life: number)
		local part = character:FindFirstChild(partName)
		if not (part and part:IsA("BasePart")) then
			return
		end
		local top = Instance.new("Attachment")
		top.Name = "DashTrailTop"
		top.Position = Vector3.new(0, half, 0)
		top.Parent = part
		local bottom = Instance.new("Attachment")
		bottom.Name = "DashTrailBottom"
		bottom.Position = Vector3.new(0, -half, 0)
		bottom.Parent = part
		local trail = Instance.new("Trail")
		trail.Name = "DashTrail"
		trail.Attachment0 = top
		trail.Attachment1 = bottom
		trail.Enabled = false
		trail.Lifetime = life
		trail.MinLength = 0.05
		trail.LightEmission = 1
		trail.Color = ColorSequence.new(Color3.new(1, 1, 1))
		trail.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.15),
			NumberSequenceKeypoint.new(1, 1),
		})
		trail.WidthScale = NumberSequence.new({
			NumberSequenceKeypoint.new(0, width),
			NumberSequenceKeypoint.new(1, 0),
		})
		trail.Parent = part
		table.insert(found, trail)
	end
	make("UpperTorso", 0.9, 1, 0.18)
	return found
end

-- Effets du dash sur un personnage. `own` : son propre dash (zoom caméra en plus). `grounded` : au sol ou non, tel
-- que Controllers/Dash l'a décidé pour son propre dash ; pour les autres joueurs, on regarde sous leurs pieds.
function CharacterFx.dash(character: Model, own: boolean, grounded: boolean?)
	local part = root(character)
	if not part then
		return
	end
	if own then
		lastLocalDash = os.clock()
		Camera.kick(Config.Camera.DashKick)
	end
	-- Poussière seulement au sol : en l'air, le pas d'air a ses propres effets (FigureFx).
	local onGround = grounded
	if onGround == nil then
		local humanoid = character:FindFirstChildOfClass("Humanoid")
		local reach = (if humanoid then humanoid.HipHeight else 2) + part.Size.Y / 2 + 0.5
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = { character }
		onGround = workspace:Raycast(part.Position, Vector3.new(0, -reach, 0), params) ~= nil
	end
	if onGround then
		burst(part.Position - Vector3.new(0, 2.5, 0), {
			texture = SMOKE,
			count = 5,
			color = ColorSequence.new(DUST_COLOR),
			size = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1),
				NumberSequenceKeypoint.new(1, 2.5),
			}),
			life = NumberRange.new(0.3, 0.45),
			speed = NumberRange.new(3, 6),
		})
	end
	local owner = Players:GetPlayerFromCharacter(character)
	local ghostly = owner ~= nil and owner:GetAttribute("Ghost") == true
	-- Traînée blanche cachée sous une traînée achetée (#160), sauf en Fantôme : sa couleur bleue montre le bonus.
	local covered = owner ~= nil and not ghostly and Cosmetics.hasTrail(owner)
	local lit = trails(character)
	for _, trail in lit do
		trail.Color = ColorSequence.new(if ghostly then GHOST_COLOR else Color3.new(1, 1, 1))
		trail.Enabled = not covered
	end
	-- Fantôme : corps translucide et bleuté le temps du dash (affichage local, chaque client le fait pour tous).
	local glow: Highlight? = nil
	local faded: { [BasePart]: number } = {} -- valeur d'avant : les scripts caméra la règlent pour son propre corps
	if ghostly then
		local h = Instance.new("Highlight")
		h.FillColor = GHOST_COLOR
		h.FillTransparency = 0.4
		h.OutlineTransparency = 1
		h.DepthMode = Enum.HighlightDepthMode.Occluded
		h.Parent = character
		glow = h
		for _, item in character:GetDescendants() do
			if item:IsA("BasePart") and item.Name ~= "HumanoidRootPart" then
				faded[item] = item.LocalTransparencyModifier
				item.LocalTransparencyModifier = math.max(item.LocalTransparencyModifier, GHOST_TRANSPARENCY)
			end
		end
	end
	task.delay(Config.Dash.Duration + 0.05, function()
		for _, trail in lit do
			trail.Enabled = false
		end
		if glow then
			glow:Destroy()
		end
		for item, before in faded do
			item.LocalTransparencyModifier = before
		end
	end)
end

local function chest(character: Model?): Vector3?
	if not character then
		return nil
	end
	local torso = character:FindFirstChild("UpperTorso") or character:FindFirstChild("Torso")
	if torso and torso:IsA("BasePart") then
		return torso.Position
	end
	local part = root(character)
	return part and part.Position
end

local rebornAt: { [Player]: number } = {}

local function onHit(target: Player)
	if os.clock() - (rebornAt[target] or 0) < 0.5 then
		return -- renaissance du Phénix : elle a son propre effet
	end
	local untilTime = target:GetAttribute("InvincibleUntil")
	local at = chest(target.Character)
	if typeof(untilTime) ~= "number" or untilTime <= workspace:GetServerTimeNow() or not at then
		return
	end
	sparks(at, 16, Color3.fromRGB(255, 210, 80))
	shockwave(at, Color3.new(1, 1, 1), 7, 0.25)
end

local function onEliminated(target: Player)
	local character = target.Character
	local at = chest(character)
	if not (character and at) then
		return
	end
	smoke(at, 24, 1.6)
	sparks(at, 24, Color3.fromRGB(255, 230, 90))
	shockwave(at, Color3.fromRGB(255, 70, 70), 12, 0.4)
	-- Disparition dans un nuage de fumée au départ vers la tribune.
	task.delay(math.max(Config.Round.EliminationDelay - 0.1, 0), function()
		local last = chest(character)
		if last and character.Parent then
			smoke(last, 18, 1.3)
		end
	end)
end

-- Phénix : renaissance en flammes dorées.
local function onPhoenix(target: Player)
	local at = chest(target.Character)
	if at then
		sparks(at, 30, Color3.fromRGB(255, 120, 30))
		shockwave(at, GOLD, 14, 0.5)
	end
end

-- Roi de l'arène : aura dorée tant que l'attribut ArenaKing est vrai (aussi après une réapparition).
local function updateAura(target: Player)
	local character = target.Character
	local torso = character and character:FindFirstChild("UpperTorso")
	if not (torso and torso:IsA("BasePart")) then
		return
	end
	local aura = torso:FindFirstChild("KingAura")
	local on = target:GetAttribute("ArenaKing") == true
	if on and not aura then
		local emitter = Instance.new("ParticleEmitter")
		emitter.Name = "KingAura"
		emitter.Texture = SPARK
		emitter.Color = ColorSequence.new(GOLD)
		emitter.LightEmission = 1
		emitter.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.8),
			NumberSequenceKeypoint.new(1, 0),
		})
		emitter.Lifetime = NumberRange.new(0.6, 1)
		emitter.Rate = 12 -- mobile : reste léger
		emitter.Speed = NumberRange.new(1, 3)
		emitter.SpreadAngle = Vector2.new(180, 180)
		emitter.Parent = torso
	elseif not on and aura then
		aura:Destroy()
	end
end

local function announceLegendary(target: Player, attribute: string, id: string)
	if target:GetAttribute(attribute) == true then
		local bonus = BonusData.byId[id]
		Announcer.show(string.format(Texts.LegendaryTaken, target.DisplayName, bonus and bonus.name or id))
	end
end

local function watch(target: Player): { RBXScriptConnection }
	local wasAlive = target:GetAttribute("Alive") == true
	task.spawn(updateAura, target) -- arrivé en cours de manche : le roi a déjà son aura
	return {
		target:GetAttributeChangedSignal("Phoenix"):Connect(function()
			if target:GetAttribute("Phoenix") == true then
				announceLegendary(target, "Phoenix", "Phoenix")
			elseif
				-- sinon : Phénix remplacé par une autre carte joker
				(target:GetAttribute("Joker") == "Phoenix" or target:GetAttribute("Joker2") == "Phoenix")
				and target:GetAttribute("Lives") == 1
				and target:GetAttribute("Alive") == true
			then
				rebornAt[target] = os.clock()
				onPhoenix(target) -- Phénix consommé en pleine manche : il vient de renaître
			end
		end),
		target:GetAttributeChangedSignal("ArenaKing"):Connect(function()
			announceLegendary(target, "ArenaKing", "ArenaKing")
			updateAura(target)
		end),
		target:GetAttributeChangedSignal("EternalShield"):Connect(function()
			announceLegendary(target, "EternalShield", "EternalShield")
		end),
		target:GetAttributeChangedSignal("AuraStorm"):Connect(function()
			announceLegendary(target, "AuraStorm", "AuraStorm")
		end),
		target.CharacterAdded:Connect(function(character)
			character:WaitForChild("UpperTorso", 10)
			updateAura(target)
		end),
		target:GetAttributeChangedSignal("DashingUntil"):Connect(function()
			local untilTime = target:GetAttribute("DashingUntil")
			if typeof(untilTime) ~= "number" or untilTime <= workspace:GetServerTimeNow() then
				return
			end
			-- Son propre dash a déjà ses effets (lancés à l'appui) : pas de doublon à la réponse du serveur.
			if target == player and os.clock() - lastLocalDash < 1 then
				return
			end
			local character = target.Character
			if character then
				CharacterFx.dash(character, false)
			end
		end),
		target:GetAttributeChangedSignal("InvincibleUntil"):Connect(function()
			onHit(target)
		end),
		target:GetAttributeChangedSignal("Alive"):Connect(function()
			local alive = target:GetAttribute("Alive") == true
			local phase = ReplicatedStorage:GetAttribute("Phase")
			-- Fin de manche : Round remet Alive à false alors que la phase est encore End, pas d'effet.
			if wasAlive and not alive and phase ~= "End" and phase ~= "Lobby" then
				onEliminated(target)
			end
			wasAlive = alive
		end),
	}
end

local connections: { [Player]: { RBXScriptConnection } } = {}

function CharacterFx.start()
	local function add(target: Player)
		connections[target] = watch(target)
	end
	Players.PlayerAdded:Connect(add)
	Players.PlayerRemoving:Connect(function(target)
		local list = connections[target]
		if list then
			for _, connection in list do
				connection:Disconnect()
			end
		end
		connections[target] = nil
		rebornAt[target] = nil
	end)
	for _, target in Players:GetPlayers() do
		add(target)
	end
end

CharacterFx.sparks = sparks -- réutilisés par Controllers/BonusFx
CharacterFx.shockwave = shockwave
CharacterFx.ring = ring -- aussi par Controllers/ComboFx

return CharacterFx
