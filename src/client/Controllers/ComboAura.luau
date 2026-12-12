--!strict
-- Aura de combo (issue #107), vue par tous. Affichage seulement : lit l'attribut Combo écrit par Systems/Combo.
-- - Combo x5 : feu orange qui monte des pieds, braises, lueur. Combo x10 : feu bleu.
-- - Chaque figure en plus fait grandir l'aura un tout petit peu : plus haute, plus dense, plus lumineuse.
--   Jamais plus large que le corps (GAME.md, section 9 : le joueur ne doit pas paraître plus gros).
-- - À chaque palier (x5, x10, x15, x20) : gerbe de flammes et éclair de lumière, façon tirage gacha.
-- Mobile d'abord : un seul jeu d'émetteurs par joueur, débits plafonnés, aucune collision ni requête.
-- Textures intégrées à Roblox en attendant celles du graphiste.

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local ComboAura = {}

-- Réglages visuels (le graphiste peut les ajuster ici).
local FIRE = "rbxasset://textures/particles/fire_main.dds"
local SPARK = "rbxasset://textures/particles/sparkles_main.dds"
local FROM = 5 -- l'aura s'allume à ce combo
local BLUE_FROM = 10 -- feu bleu à partir de ce combo
local GROW_MAX = 15 -- figures au-delà de FROM après lesquelles l'aura ne grandit plus
local MILESTONES = { [5] = true, [10] = true, [15] = true, [20] = true }

type Palette = { core: Color3, mid: Color3, deep: Color3, light: Color3 }
local ORANGE: Palette = {
	core = Color3.fromRGB(255, 230, 140),
	mid = Color3.fromRGB(255, 130, 30),
	deep = Color3.fromRGB(200, 40, 0),
	light = Color3.fromRGB(255, 140, 50),
}
local BLUE: Palette = {
	core = Color3.fromRGB(225, 245, 255),
	mid = Color3.fromRGB(70, 170, 255),
	deep = Color3.fromRGB(20, 60, 230),
	light = Color3.fromRGB(80, 170, 255),
}

type Aura = {
	holder: Part,
	flames: ParticleEmitter,
	embers: ParticleEmitter,
	burst: ParticleEmitter,
	light: PointLight,
}

local auras: { [Player]: Aura? } = {}

local function colors(p: Palette): ColorSequence
	return ColorSequence.new({
		ColorSequenceKeypoint.new(0, p.core),
		ColorSequenceKeypoint.new(0.3, p.mid),
		ColorSequenceKeypoint.new(1, p.deep),
	})
end

local function emitter(parent: Instance, texture: string): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Texture = texture
	e.LightEmission = 1
	e.LockedToPart = false
	e.EmissionDirection = Enum.NormalId.Top
	e.Rate = 0
	e.Parent = parent
	return e
end

-- Disque invisible sous les pieds, soudé au personnage : les flammes partent de son contour.
local function build(character: Model): Aura?
	local root = character:FindFirstChild("HumanoidRootPart")
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not (root and root:IsA("BasePart") and humanoid) then
		return nil
	end
	local holder = Instance.new("Part")
	holder.Name = "ComboAura"
	holder.Shape = Enum.PartType.Cylinder
	holder.Size = Vector3.new(0.2, 2.6, 2.6) -- cylindre couché : axe X ; tourné plus bas pour être à plat
	holder.Transparency = 1
	holder.CanCollide = false
	holder.CanTouch = false
	holder.CanQuery = false
	holder.Massless = true
	holder.CastShadow = false
	local down = humanoid.HipHeight + root.Size.Y / 2 - 0.1
	holder.CFrame = root.CFrame * CFrame.new(0, -down, 0) * CFrame.Angles(0, 0, math.rad(90))
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = root
	weld.Part1 = holder
	weld.Parent = holder

	-- Langues de feu qui montent du contour des pieds, serrées contre le corps.
	local flames = emitter(holder, FIRE)
	flames.Shape = Enum.ParticleEmitterShape.Cylinder
	flames.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
	flames.ShapeInOut = Enum.ParticleEmitterShapeInOut.Outward
	flames.EmissionDirection = Enum.NormalId.Right -- axe du cylindre couché = haut du joueur
	flames.Speed = NumberRange.new(5, 8)
	flames.Acceleration = Vector3.new(0, 4, 0)
	flames.Drag = 2
	flames.SpreadAngle = Vector2.new(6, 6)
	flames.Rotation = NumberRange.new(-20, 20)
	flames.RotSpeed = NumberRange.new(-60, 60)
	flames.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.15, 0.25),
		NumberSequenceKeypoint.new(0.7, 0.55),
		NumberSequenceKeypoint.new(1, 1),
	})

	-- Braises qui s'échappent vers le haut.
	local embers = emitter(holder, SPARK)
	embers.Shape = Enum.ParticleEmitterShape.Cylinder
	embers.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	embers.EmissionDirection = Enum.NormalId.Right
	embers.Speed = NumberRange.new(6, 11)
	embers.Drag = 1.5
	embers.SpreadAngle = Vector2.new(15, 15)
	embers.Lifetime = NumberRange.new(0.6, 1.1)
	embers.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.35),
		NumberSequenceKeypoint.new(1, 0),
	})
	embers.Transparency = NumberSequence.new(0.1)

	-- Gerbe des paliers : flammes projetées vers le haut d'un coup.
	local burst = emitter(holder, FIRE)
	burst.Shape = Enum.ParticleEmitterShape.Cylinder
	burst.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
	burst.ShapeInOut = Enum.ParticleEmitterShapeInOut.Outward
	burst.EmissionDirection = Enum.NormalId.Right
	burst.Speed = NumberRange.new(14, 22)
	burst.Drag = 5
	burst.SpreadAngle = Vector2.new(10, 10)
	burst.Lifetime = NumberRange.new(0.35, 0.6)
	burst.Rotation = NumberRange.new(0, 360)
	burst.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1.6),
		NumberSequenceKeypoint.new(1, 0.4),
	})
	burst.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(1, 1),
	})

	local light = Instance.new("PointLight")
	light.Range = 10
	light.Brightness = 0
	light.Shadows = false
	light.Parent = root

	holder.Parent = character
	return { holder = holder, flames = flames, embers = embers, burst = burst, light = light }
end

local function auraOf(player: Player): Aura?
	local character = player.Character
	if not character then
		return nil
	end
	local aura = auras[player]
	if aura and aura.holder.Parent == character then
		return aura
	end
	local built = build(character)
	auras[player] = built
	return built
end

local function update(player: Player, combo: number, previous: number)
	local aura = if combo >= FROM then auraOf(player) else auras[player]
	if not aura then
		return
	end
	if combo < FROM then
		aura.flames.Rate = 0
		aura.embers.Rate = 0
		TweenService:Create(aura.light, TweenInfo.new(0.4), { Brightness = 0 }):Play()
		return
	end
	-- 0 au premier palier, 1 quand l'aura a fini de grandir.
	local grow = math.clamp((combo - FROM) / GROW_MAX, 0, 1)
	local palette = if combo >= BLUE_FROM then BLUE else ORANGE
	local scale = 1 + 0.6 * grow
	aura.flames.Color = colors(palette)
	aura.flames.Rate = 22 + 28 * grow
	aura.flames.Lifetime = NumberRange.new(0.35 * scale, 0.6 * scale) -- plus haute, pas plus large
	aura.flames.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.9 * scale),
		NumberSequenceKeypoint.new(0.4, 1.1 * scale),
		NumberSequenceKeypoint.new(1, 0.2),
	})
	aura.embers.Color = ColorSequence.new(palette.core, palette.mid)
	aura.embers.Rate = 4 + 10 * grow
	aura.burst.Color = colors(palette)
	aura.light.Color = palette.light
	TweenService:Create(aura.light, TweenInfo.new(0.3), { Brightness = 1.2 + 1.3 * grow }):Play()
	-- Palier franchi (deux figures dans la même image peuvent sauter le palier exact).
	for milestone in MILESTONES do
		if previous < milestone and combo >= milestone then
			aura.burst:Emit(18)
			aura.embers:Emit(20)
			aura.light.Brightness = 6
			TweenService:Create(
				aura.light,
				TweenInfo.new(0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
				{ Brightness = 1.2 + 1.3 * grow }
			):Play()
			break
		end
	end
end

local function number(player: Player, name: string): number
	local value = player:GetAttribute(name)
	return if typeof(value) == "number" then value else 0
end

local function watch(player: Player)
	local previous = number(player, "Combo")
	player:GetAttributeChangedSignal("Combo"):Connect(function()
		local combo = number(player, "Combo")
		update(player, combo, previous)
		previous = combo
	end)
	player.CharacterAdded:Connect(function()
		auras[player] = nil -- l'ancien disque part avec l'ancien personnage
		previous = number(player, "Combo")
		task.defer(update, player, previous, previous) -- pas de gerbe de palier à la réapparition
	end)
end

function ComboAura.start()
	Players.PlayerAdded:Connect(watch)
	for _, player in Players:GetPlayers() do
		watch(player)
	end
	Players.PlayerRemoving:Connect(function(player)
		auras[player] = nil
	end)
end

return ComboAura
