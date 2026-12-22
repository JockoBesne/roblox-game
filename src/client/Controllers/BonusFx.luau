--!strict
-- Effets des cartes bonus sur le personnage, vus par tous. Affichage seulement : lus dans les attributs écrits par
-- le serveur (Systems/Bonuses, Lives, Dash), rien n'est décidé ici.
-- - Pieds légers : traînée bleue au ras du sol derrière les pieds (visible seulement quand on court), plus large à 2 cartes.
-- - Dash rapide : petit éclair cyan aux pieds quand le dash est rechargé.
-- - Tirelire : quelques reflets dorés au-dessus de la tête à chaque gain de pièces.
-- - Vie en plus : gerbe rose qui monte de la poitrine.
-- - Bouclier bulle : bulle autour du personnage tant qu'elle est prête, qui éclate quand elle bloque une balle.
-- - Jokers (effet durable) : contour lumineux du personnage à la couleur de la carte, plus
--   Fantôme : volutes bleues ; Phénix : braises qui montent ; Roi de l'arène : aura dorée (déjà dans CharacterFx).
-- - Onde de choc, Tempête d'aura, Sans-faute : onde ou reflets au moment où la carte agit (attributs ShockwaveAt,
--   AuraStormAt, FlawlessAt). Effets simples, à enrichir par le graphiste (#227).
-- Pas d'effet pour Réflexes, Souffle long, Frôleur et Œil de lynx : l'interface (combo, alerte des canons) les montre déjà.
-- Mobile d'abord : une traînée, deux émetteurs lents et un contour au plus par joueur ; les éclats passent par Debris.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local BonusData = require(game:GetService("ReplicatedStorage").Shared.BonusData)
local CharacterFx = require(script.Parent.CharacterFx)
local Config = require(ReplicatedStorage.Shared.Config)
local DashCharge = require(ReplicatedStorage.Shared.Util.DashCharge)

local BonusFx = { Place = "Match" } -- partie seulement (Shared/Bootstrap)

-- Réglages visuels (le graphiste peut les ajuster ici).
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local SPARK = "rbxasset://textures/particles/sparkles_main.dds"
local SPEED_COLOR = Color3.fromRGB(120, 220, 255)
local DASH_COLOR = Color3.fromRGB(90, 240, 255)
local GOLD = Color3.fromRGB(255, 200, 60)
local HEART = Color3.fromRGB(255, 90, 140)
local BUBBLE_COLOR = Color3.fromRGB(130, 210, 255)
local BUBBLE_SIZE = 6.5 -- studs : entoure un personnage R15 debout
local JOKER_OUTLINE: { [string]: Color3 } = {
	Ghost = Color3.fromRGB(150, 215, 255),
	Phoenix = Color3.fromRGB(255, 130, 40),
	ArenaKing = GOLD,
	AuraBubble = Color3.fromRGB(170, 80, 255),
	Pact = Color3.fromRGB(200, 20, 50),
	AuraStorm = Color3.fromRGB(255, 225, 120),
}

local function root(character: Model?): BasePart?
	local part = character and character:FindFirstChild("HumanoidRootPart")
	return if part and part:IsA("BasePart") then part else nil
end

local function torso(character: Model?): BasePart?
	local part = character and (character:FindFirstChild("UpperTorso") or character:FindFirstChild("Torso"))
	return if part and part:IsA("BasePart") then part else root(character)
end

local function stacks(target: Player, id: string): number
	local raw = target:GetAttribute("Bonuses")
	if typeof(raw) ~= "string" then
		return 0
	end
	local ok, owned = pcall(HttpService.JSONDecode, HttpService, raw)
	local n = ok and typeof(owned) == "table" and owned[id]
	return if typeof(n) == "number" then n else 0
end

-- Pieds légers : ruban entre deux points au ras du sol, de part et d'autre des pieds. Un Trail ne se voit que
-- quand il bouge : rien à l'arrêt, une traînée dès qu'on court.
local function updateSpeed(target: Player, character: Model)
	local part = root(character)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not (part and humanoid) then
		return
	end
	local count = stacks(target, "LightFeet")
	local trail = part:FindFirstChild("SpeedTrail")
	if count == 0 then
		-- Le personnage n'est pas recréé entre les manches : tout retirer (l'émetteur part avec SpeedA).
		for _, name in { "SpeedTrail", "SpeedA", "SpeedB" } do
			local found = part:FindFirstChild(name)
			if found then
				found:Destroy()
			end
		end
		return
	end
	if not (trail and trail:IsA("Trail")) then
		local a0 = Instance.new("Attachment")
		a0.Name = "SpeedA"
		a0.Parent = part
		local a1 = Instance.new("Attachment")
		a1.Name = "SpeedB"
		a1.Parent = part
		local new = Instance.new("Trail")
		new.Name = "SpeedTrail"
		new.Attachment0 = a0
		new.Attachment1 = a1
		new.FaceCamera = false
		new.LightEmission = 1
		new.Lifetime = 0.35
		new.MinLength = 0.1
		new.Color = ColorSequence.new(Color3.new(1, 1, 1), SPEED_COLOR)
		new.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.35),
			NumberSequenceKeypoint.new(1, 1),
		})
		new.WidthScale = NumberSequence.new(1, 0.2)
		new.Parent = part
		trail = new
		-- Particules de vitesse sous les pieds, allumées seulement pendant la course.
		local dust = Instance.new("ParticleEmitter")
		dust.Name = "SpeedSparks"
		dust.Enabled = false
		dust.Texture = SPARK
		dust.Color = ColorSequence.new(Color3.new(1, 1, 1), SPEED_COLOR)
		dust.LightEmission = 1
		dust.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.45),
			NumberSequenceKeypoint.new(1, 0),
		})
		dust.Lifetime = NumberRange.new(0.25, 0.4)
		dust.Rate = 18
		dust.Speed = NumberRange.new(0.5, 1.5)
		dust.SpreadAngle = Vector2.new(70, 70)
		dust.EmissionDirection = Enum.NormalId.Top
		dust.Parent = a0
		local running: RBXScriptConnection
		running = humanoid.Running:Connect(function(speed)
			if not dust.Parent then
				running:Disconnect() -- carte perdue : émetteur détruit
				return
			end
			dust.Enabled = speed > 2
		end)
	end
	local a0 = part:FindFirstChild("SpeedA") :: Attachment?
	local a1 = part:FindFirstChild("SpeedB") :: Attachment?
	if a0 and a1 then
		local y = -(humanoid.HipHeight + part.Size.Y / 2) + 0.15 -- au ras du sol, recalculé (avatar chargé tard)
		local half = if count >= 2 then 0.9 else 0.55 -- 2 cartes : ruban plus large et plus d'étincelles
		local dust = a0:FindFirstChild("SpeedSparks")
		if dust and dust:IsA("ParticleEmitter") then
			dust.Rate = if count >= 2 then 28 else 18
		end
		a0.Position = Vector3.new(-half, y, 0.4)
		a1.Position = Vector3.new(half, y, 0.4)
	end
end

-- Bouclier bulle : sphère en matière « champ de force », soudée au personnage, sans collision ni requête
-- (les balles ne la voient pas : seul l'attribut Shield compte côté serveur). Rangée hors du personnage, sinon le
-- contour du joker entourerait la bulle au lieu du corps.
local bubbles: { [Player]: BasePart } = {}

local function updateBubble(target: Player, character: Model, popped: boolean)
	local part = root(character)
	local bubble: BasePart? = bubbles[target]
	local held = bubble and bubble:FindFirstChildOfClass("WeldConstraint")
	if bubble and (not part or not held or held.Part0 ~= part or not bubble.Parent) then
		bubble:Destroy() -- personnage réapparu : la bulle suivait l'ancien
		bubbles[target] = nil
		bubble = nil
	end
	if not part then
		return
	end
	local on = target:GetAttribute("Shield") == true and target:GetAttribute("Alive") == true
	if on and not bubble then
		local new = Instance.new("Part")
		new.Name = "ShieldBubble"
		new.Shape = Enum.PartType.Ball
		new.Material = Enum.Material.ForceField
		new.Color = BUBBLE_COLOR
		new.Size = Vector3.one * 0.5
		new.CanCollide = false
		new.CanTouch = false
		new.CanQuery = false
		new.CastShadow = false
		new.Massless = true
		new.CFrame = part.CFrame
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = part
		weld.Part1 = new
		weld.Parent = new
		new.Parent = workspace
		bubbles[target] = new -- détruite à la réapparition (plus haut) ou au départ du joueur
		TweenService:Create(
			new,
			TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
			{ Size = Vector3.one * BUBBLE_SIZE }
		):Play()
	elseif not on and bubble then
		if popped then
			CharacterFx.sparks(bubble.Position, 14, BUBBLE_COLOR)
			CharacterFx.shockwave(bubble.Position, BUBBLE_COLOR, BUBBLE_SIZE * 1.6, 0.35)
		end
		bubble:Destroy()
		bubbles[target] = nil
	end
end

local function emitter(name: string, parent: Instance, props: { [string]: any })
	local found = parent:FindFirstChild(name)
	if found then
		return
	end
	local new = Instance.new("ParticleEmitter")
	new.Name = name
	for key, value in props do
		(new :: any)[key] = value
	end
	new.Parent = parent
end

-- Carte joker : contour du personnage à la couleur de la carte, et un émetteur lent selon la carte.
local function updateJoker(target: Player, character: Model)
	-- Un seul contour par personnage : celui de la 2e case s'il y en a un, sinon de la 1re.
	local held = BonusData.heldJokers(target)
	local outline = JOKER_OUTLINE[held[2]] or JOKER_OUTLINE[held[1]]

	local highlight = character:FindFirstChild("JokerOutline")
	if outline then
		if not (highlight and highlight:IsA("Highlight")) then
			local new = Instance.new("Highlight")
			new.Name = "JokerOutline"
			new.FillTransparency = 1
			new.DepthMode = Enum.HighlightDepthMode.Occluded
			new.Parent = character
			highlight = new
		end
		(highlight :: Highlight).OutlineColor = outline
	elseif highlight then
		highlight:Destroy()
	end

	local body = torso(character)
	if not body then
		return
	end
	if table.find(held, "Ghost") then
		emitter("GhostWisps", body, {
			Texture = SMOKE,
			Color = ColorSequence.new(Color3.fromRGB(200, 235, 255), Color3.fromRGB(110, 180, 255)),
			LightEmission = 1, -- lumineuses : sinon grises sur un sol sombre
			Brightness = 2,
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1),
				NumberSequenceKeypoint.new(0.3, 0.6),
				NumberSequenceKeypoint.new(1, 1),
			}),
			Size = NumberSequence.new(1, 2.2),
			Lifetime = NumberRange.new(0.9, 1.3),
			Rate = 5,
			Speed = NumberRange.new(1, 2),
			SpreadAngle = Vector2.new(60, 60),
			Acceleration = Vector3.new(0, 2, 0),
			LockedToPart = true, -- suivent le corps : pas de nuages gris laissés derrière en courant
		})
	else
		local found = body:FindFirstChild("GhostWisps")
		if found then
			found:Destroy()
		end
	end
	if table.find(held, "Phoenix") then
		emitter("PhoenixEmbers", body, {
			Texture = SPARK,
			Color = ColorSequence.new(Color3.fromRGB(255, 220, 120), Color3.fromRGB(255, 80, 20)),
			LightEmission = 1,
			Size = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.9),
				NumberSequenceKeypoint.new(1, 0),
			}),
			Lifetime = NumberRange.new(0.7, 1.1),
			Rate = 14,
			Speed = NumberRange.new(1.5, 3),
			SpreadAngle = Vector2.new(35, 35),
			Acceleration = Vector3.new(0, 4, 0),
			Drag = 1,
		})
	else
		local found = body:FindFirstChild("PhoenixEmbers")
		if found then
			found:Destroy()
		end
	end
end

local function chestOf(target: Player): Vector3?
	local body = torso(target.Character)
	return body and body.Position
end

local function sparkle(position: Vector3, count: number, color: Color3, up: number)
	local holder = Instance.new("Part")
	holder.Anchored = true
	holder.CanCollide = false
	holder.CanTouch = false
	holder.CanQuery = false
	holder.Transparency = 1
	holder.Size = Vector3.one * 0.2
	holder.Position = position
	holder.Parent = workspace
	game:GetService("Debris"):AddItem(holder, 1.5)
	local new = Instance.new("ParticleEmitter")
	new.Enabled = false
	new.Texture = SPARK
	new.Color = ColorSequence.new(Color3.new(1, 1, 1), color)
	new.LightEmission = 1
	new.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.9),
		NumberSequenceKeypoint.new(1, 0),
	})
	new.Lifetime = NumberRange.new(0.5, 0.9)
	new.Speed = NumberRange.new(2, 5)
	new.SpreadAngle = Vector2.new(50, 50)
	new.Acceleration = Vector3.new(0, up, 0)
	new.Drag = 2
	new.Parent = holder
	new:Emit(count)
end

local function refresh(target: Player)
	local character = target.Character
	if not character then
		return
	end
	updateSpeed(target, character)
	updateBubble(target, character, false)
	updateJoker(target, character)
end

local function watch(target: Player): { RBXScriptConnection }
	local lives = target:GetAttribute("Lives")
	local coins = target:GetAttribute("Coins")
	local readyToken = 0
	task.spawn(refresh, target) -- arrivé en cours de manche : les effets en cours s'affichent
	local function on(name: string, handler: () -> ()): RBXScriptConnection
		return target:GetAttributeChangedSignal(name):Connect(handler)
	end
	return {
		target.CharacterAdded:Connect(function(character)
			character:WaitForChild("HumanoidRootPart", 10)
			character:WaitForChild("Humanoid", 10)
			refresh(target)
		end),
		on("Bonuses", function()
			local character = target.Character
			if character then
				updateSpeed(target, character)
			end
		end),
		on("Shield", function()
			local character = target.Character
			if character then
				-- Bulle qui disparaît en pleine vague : elle vient de bloquer une balle.
				updateBubble(target, character, ReplicatedStorage:GetAttribute("Phase") == "Wave")
			end
		end),
		on("Alive", function()
			local character = target.Character
			if character then
				updateBubble(target, character, false)
			end
		end),
		on("Joker", function()
			refresh(target)
		end),
		on("Joker2", function()
			refresh(target)
		end),
		on("Ghost", function()
			refresh(target)
		end),
		on("Phoenix", function()
			refresh(target)
		end),
		on("ArenaKing", function()
			refresh(target)
		end),
		on("AuraBubble", function()
			refresh(target)
		end),
		on("Pact", function()
			refresh(target)
		end),
		on("AuraStorm", function()
			refresh(target)
		end),
		on("ShockwaveAt", function()
			local at = chestOf(target)
			if at then
				CharacterFx.shockwave(at, SPEED_COLOR, Config.Bonuses.ShockwaveRadius * 2, 0.45) -- taille réelle de l'effet
			end
		end),
		on("AuraStormAt", function()
			local at = chestOf(target)
			if at then
				CharacterFx.shockwave(at, GOLD, 120, 0.8) -- toute l'arène
				CharacterFx.sparks(at, 24, GOLD)
			end
		end),
		on("FlawlessAt", function()
			local at = chestOf(target)
			if at then
				sparkle(at + Vector3.new(0, 3.5, 0), 10, GOLD, 3)
			end
		end),
		on("Lives", function()
			local now = target:GetAttribute("Lives")
			local gained = typeof(now) == "number" and typeof(lives) == "number" and now > lives
			lives = now
			local at = chestOf(target)
			-- Vie en plus : seule source de cœur pendant la pause des bonus.
			if gained and at and ReplicatedStorage:GetAttribute("Phase") == "Pause" then
				sparkle(at, 12, HEART, 6)
				CharacterFx.shockwave(at, HEART, 7, 0.4)
			end
		end),
		on("Coins", function()
			local now = target:GetAttribute("Coins")
			local gained = typeof(now) == "number" and typeof(coins) == "number" and now > coins
			coins = now
			local character = target.Character
			local head = character and character:FindFirstChild("Head")
			if gained and head and head:IsA("BasePart") and stacks(target, "PiggyBank") > 0 then
				sparkle(head.Position + Vector3.new(0, 1.5, 0), 5, GOLD, 3)
			end
		end),
		on("DashSince", function() -- dash accepté : étincelles à chaque charge qui revient (Dash rapide seulement)
			readyToken += 1
			local token = readyToken
			local function waitNext()
				local cooldown = target:GetAttribute("DashCooldown")
				local stored, since = target:GetAttribute("DashStored"), target:GetAttribute("DashSince")
				if typeof(cooldown) ~= "number" or cooldown >= Config.Dash.Cooldown then
					return -- pas de Dash rapide
				end
				if typeof(stored) ~= "number" or typeof(since) ~= "number" then
					return
				end
				local now = workspace:GetServerTimeNow()
				local state = { stored = stored, since = since }
				local charges = target:GetAttribute("DashCharges")
				local at = DashCharge.nextAt(state, now, cooldown, if typeof(charges) == "number" then charges else 1)
				if not at then
					return
				end
				task.delay(math.max(0, at - now), function()
					local part = root(target.Character)
					if token ~= readyToken then
						return
					end
					if part and target:GetAttribute("Alive") == true then
						sparkle(part.Position - Vector3.new(0, 2.5, 0), 8, DASH_COLOR, 2)
					end
					waitNext() -- Double dash : la 2e charge suit
				end)
			end
			waitNext()
		end),
	}
end

local connections: { [Player]: { RBXScriptConnection } } = {}

function BonusFx.start()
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
		local bubble = bubbles[target]
		if bubble then
			bubble:Destroy()
		end
		bubbles[target] = nil
	end)
	for _, target in Players:GetPlayers() do
		add(target)
	end
end

return BonusFx
