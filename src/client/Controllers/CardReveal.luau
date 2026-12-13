--!strict
-- Apparition d'une carte bonus selon sa rareté (écran de BonusCards). Affichage seulement, sans texture importée :
-- formes en Frame + UIGradient, légères pour le téléphone. Plus la carte est rare, plus l'arrivée est forte.
--   Commune : monte et rebondit, reflet qui balaie la carte, petite poussière.
--   Rare : anneau qui se resserre puis la carte se retourne, éclair blanc, étincelles bleues ; lueur qui respire.
--   Épique : lumière aspirée, la carte arrive en tournoyant, onde de choc, traits de lumière ; rayons violets.
--   Légendaire : l'écran s'assombrit, un rayon doré tombe du ciel, la carte descend dans la lumière, grand éclair,
--   rayons de soleil qui tournent et poussière d'or qui monte (« rencontre divine »).
-- Tout vit sous la carte ou l'écran : quand l'écran se ferme, les effets disparaissent avec lui.

local Debris = game:GetService("Debris")
local TweenService = game:GetService("TweenService")

local BonusData = require(game:GetService("ReplicatedStorage").Shared.BonusData)

local WHITE = Color3.new(1, 1, 1)
local GOLD_LIGHT = Color3.fromRGB(255, 244, 196)

local CardReveal = { Place = "Match" } -- partie seulement (Shared/Bootstrap)

export type Parts = {
	screen: ScreenGui, -- écran des cartes (éclair plein écran)
	root: GuiObject, -- bloc titre + cartes (secousse)
	veil: Frame, -- voile sombre derrière (assombri par la légendaire)
	slot: Frame, -- emplacement de la carte : les effets s'y accrochent, hors du découpage de la carte
	card: GuiObject, -- la carte elle-même (centrée dans l'emplacement)
	art: GuiObject, -- le dessin du bonus (flotte une fois la carte posée)
	home: UDim2, -- position de repos de root (la secousse y revient, même si deux légendaires se suivent)
}

local function tween(
	object: Instance,
	time: number,
	props: { [string]: any },
	style: Enum.EasingStyle?,
	direction: Enum.EasingDirection?,
	delay: number?,
	repeats: number?,
	reverses: boolean?
): Tween
	local info = TweenInfo.new(
		time,
		style or Enum.EasingStyle.Quad,
		direction or Enum.EasingDirection.Out,
		repeats or 0,
		reverses or false,
		delay or 0
	)
	local t = TweenService:Create(object, info, props)
	t:Play()
	if repeats == -1 then -- en boucle : arrêté quand l'écran (donc l'objet) est détruit
		object.Destroying:Once(function()
			t:Cancel()
		end)
	end
	return t
end

-- Calque d'effets posé sur l'emplacement (même taille), devant ou derrière la carte.
local function layer(slot: Frame, name: string, z: number): Frame
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.BackgroundTransparency = 1
	frame.Size = UDim2.fromScale(1, 1)
	frame.ZIndex = z
	frame.Parent = slot
	return frame
end

-- Disque ou anneau carré (taille en fraction de la largeur de la carte), centré en (x, y).
local function round(parent: Instance, size: number, x: number?, y: number?): Frame
	local frame = Instance.new("Frame")
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Position = UDim2.fromScale(x or 0.5, y or 0.5)
	frame.Size = UDim2.fromScale(size, size)
	frame.BorderSizePixel = 0
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = frame
	local square = Instance.new("UIAspectRatioConstraint")
	square.Parent = frame
	frame.Parent = parent
	return frame
end

local function fadeEnds(parent: Instance, rotation: number, middle: number)
	local gradient = Instance.new("UIGradient")
	gradient.Rotation = rotation
	gradient.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.5, middle),
		NumberSequenceKeypoint.new(1, 1),
	})
	gradient.Parent = parent
end

-- Étincelle à quatre branches : deux traits fins qui s'éteignent vers leurs pointes.
local function sparkle(parent: Instance, color: Color3, size: number): Frame
	local holder = round(parent, size)
	holder.BackgroundTransparency = 1
	for _, rotation in { 0, 90 } do
		local bar = Instance.new("Frame")
		bar.AnchorPoint = Vector2.new(0.5, 0.5)
		bar.Position = UDim2.fromScale(0.5, 0.5)
		bar.Size = UDim2.fromScale(1, 0.16)
		bar.Rotation = rotation
		bar.BackgroundColor3 = color
		bar.BorderSizePixel = 0
		fadeEnds(bar, 0, 0)
		bar.Parent = holder
	end
	return holder
end

-- Gerbe d'étincelles qui part du centre (distance en largeurs de carte ; la carte est 4/3 plus haute que large).
local function burst(parent: Instance, count: number, colors: { Color3 }, distance: number, size: number, time: number)
	for i = 1, count do
		local angle = (i / count + math.random() * 0.08) * math.pi * 2
		local reach = distance * (0.6 + math.random() * 0.5)
		local spark = sparkle(parent, colors[(i - 1) % #colors + 1], size * (0.6 + math.random() * 0.6))
		spark.Rotation = math.random(0, 45)
		local target = UDim2.fromScale(0.5 + math.cos(angle) * reach, 0.5 + math.sin(angle) * reach * 0.75)
		tween(spark, time, { Position = target, Rotation = spark.Rotation + 120 }, Enum.EasingStyle.Quart)
		tween(
			spark,
			time * 0.6,
			{ Size = UDim2.fromScale(0, 0) },
			Enum.EasingStyle.Quad,
			Enum.EasingDirection.In,
			time * 0.4
		)
		Debris:AddItem(spark, time + 0.1)
	end
end

-- Onde qui s'élargit et s'efface.
local function ring(
	parent: Instance,
	color: Color3,
	from: number,
	to: number,
	time: number,
	thickness: number,
	delay: number?
)
	local frame = round(parent, from)
	frame.BackgroundTransparency = 1
	local stroke = Instance.new("UIStroke")
	stroke.Color = color
	stroke.Thickness = thickness
	stroke.Parent = frame
	tween(frame, time, { Size = UDim2.fromScale(to, to) }, Enum.EasingStyle.Quart, nil, delay)
	tween(stroke, time, { Thickness = 0, Transparency = 1 }, Enum.EasingStyle.Quad, nil, delay)
	Debris:AddItem(frame, time + (delay or 0) + 0.1)
end

-- Voile blanc qui couvre la carte puis s'efface (impact).
local function flash(card: GuiObject, color: Color3, time: number)
	local frame = Instance.new("Frame")
	frame.Name = "Flash"
	frame.Size = UDim2.fromScale(1, 1)
	frame.BackgroundColor3 = color
	frame.BorderSizePixel = 0
	frame.ZIndex = 10
	Instance.new("UICorner").Parent = frame
	frame.Parent = card
	tween(frame, time, { BackgroundTransparency = 1 })
	Debris:AddItem(frame, time + 0.1)
end

-- Reflet en diagonale qui traverse la carte (la carte découpe ce qui dépasse).
local function sheen(card: GuiObject, delay: number)
	local band = Instance.new("Frame")
	band.Name = "Sheen"
	band.AnchorPoint = Vector2.new(0.5, 0.5)
	band.Position = UDim2.fromScale(-0.4, 0.5)
	band.Size = UDim2.fromScale(0.35, 1.6)
	band.Rotation = 18
	band.BackgroundColor3 = WHITE
	band.BorderSizePixel = 0
	band.ZIndex = 9
	fadeEnds(band, 0, 0.55)
	band.Parent = card
	tween(
		band,
		0.45,
		{ Position = UDim2.fromScale(1.4, 0.5) },
		Enum.EasingStyle.Quad,
		Enum.EasingDirection.InOut,
		delay
	)
	Debris:AddItem(band, delay + 0.6)
end

-- Halo derrière la carte : trois cadres arrondis de plus en plus grands et pâles, qui respirent.
local function glow(back: Frame, color: Color3, strength: number)
	local group = Instance.new("CanvasGroup")
	group.Name = "Glow"
	group.BackgroundTransparency = 1
	group.AnchorPoint = Vector2.new(0.5, 0.5)
	group.Position = UDim2.fromScale(0.5, 0.5)
	group.Size = UDim2.fromScale(1.5, 1.4)
	group.GroupTransparency = 1
	group.Parent = back
	for i, grow in { 0.04, 0.09, 0.16 } do
		local frame = Instance.new("Frame")
		frame.AnchorPoint = Vector2.new(0.5, 0.5)
		frame.Position = UDim2.fromScale(0.5, 0.5)
		frame.Size = UDim2.fromScale((1 + grow) / 1.5, (1 + grow * 0.75) / 1.4)
		frame.BackgroundColor3 = color
		frame.BackgroundTransparency = 1 - strength / (i + 0.5)
		frame.BorderSizePixel = 0
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0.08 + grow * 0.6, 0)
		corner.Parent = frame
		frame.Parent = group
	end
	tween(group, 0.3, { GroupTransparency = 0 })
	tween(group, 1.1, { GroupTransparency = 0.45 }, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, 0.3, -1, true)
end

-- Rayons de soleil derrière la carte, qui tournent lentement. Chaque rayon part du centre vers le bord.
local function rays(back: Frame, color: Color3, count: number, size: number, opacity: number): Frame
	local wheel = round(back, size)
	wheel.Name = "Rays"
	wheel.BackgroundTransparency = 1
	for i = 1, count do
		local arm = Instance.new("Frame")
		arm.BackgroundTransparency = 1
		arm.Size = UDim2.fromScale(1, 1)
		arm.Rotation = i * 360 / count
		arm.Parent = wheel
		local beam = Instance.new("Frame")
		beam.AnchorPoint = Vector2.new(0.5, 0)
		beam.Position = UDim2.fromScale(0.5, 0)
		beam.Size = UDim2.fromScale(if i % 2 == 0 then 0.05 else 0.09, 0.5)
		beam.BackgroundColor3 = color
		beam.BorderSizePixel = 0
		local fade = Instance.new("UIGradient")
		fade.Rotation = 90 -- transparent au bout, plein près du centre
		fade.Transparency = NumberSequence.new(1, opacity)
		fade.Parent = beam
		beam.Parent = arm
	end
	tween(wheel, 24, { Rotation = 360 }, Enum.EasingStyle.Linear, nil, nil, -1)
	return wheel
end

-- Une fois l'impact passé, la carte passe derrière ses voisines : ses rayons et son halo restent, sans les couvrir.
local function behindNeighbours(slot: Frame, after: number)
	task.delay(after, function()
		slot.ZIndex = 0
	end)
end

local function common(parts: Parts, delay: number, _color: Color3)
	local card, slot = parts.card, parts.slot
	local scale = card:FindFirstChildOfClass("UIScale") :: UIScale
	card.Position = UDim2.fromScale(0.5, 0.68)
	scale.Scale = 0.8
	tween(card, 0.4, { Position = UDim2.fromScale(0.5, 0.5) }, Enum.EasingStyle.Back, nil, delay)
	tween(scale, 0.4, { Scale = 1 }, Enum.EasingStyle.Back, nil, delay)
	sheen(card, delay + 0.3)
	task.delay(delay + 0.3, function()
		if slot.Parent then
			local front = layer(slot, "Dust", 3)
			for i = 1, 5 do
				local puff = round(front, 0.08, 0.2 + i * 0.12, 0.98)
				puff.BackgroundColor3 = Color3.fromRGB(220, 226, 236)
				puff.BackgroundTransparency = 0.4
				tween(puff, 0.45, {
					Position = UDim2.fromScale(0.2 + i * 0.12 + (i - 3) * 0.04, 1.02),
					Size = UDim2.fromScale(0.16, 0.16),
					BackgroundTransparency = 1,
				})
			end
			Debris:AddItem(front, 0.6)
		end
	end)
end

local function rare(parts: Parts, delay: number, color: Color3)
	local card, slot = parts.card, parts.slot
	local back, front = layer(slot, "Back", 1), layer(slot, "Front", 3)
	card.Size = UDim2.fromScale(0, 1) -- de profil : la carte se retourne vers le joueur
	-- Anticipation : un anneau bleu se resserre sur la place de la carte.
	local gather = round(front, 1.6)
	gather.BackgroundTransparency = 1
	gather.Visible = false
	local stroke = Instance.new("UIStroke")
	stroke.Color = color
	stroke.Thickness = 2
	stroke.Transparency = 0.6
	stroke.Parent = gather
	task.delay(delay, function()
		gather.Visible = true
	end)
	tween(gather, 0.22, { Size = UDim2.fromScale(0.2, 0.2) }, Enum.EasingStyle.Quad, Enum.EasingDirection.In, delay)
	tween(stroke, 0.22, { Transparency = 0, Thickness = 6 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In, delay)
	Debris:AddItem(gather, delay + 0.25)
	tween(card, 0.35, { Size = UDim2.fromScale(1, 1) }, Enum.EasingStyle.Back, nil, delay + 0.18)
	task.delay(delay + 0.25, function()
		if not slot.Parent then
			return
		end
		flash(card, WHITE, 0.35)
		ring(front, color, 0.4, 1.7, 0.5, 6)
		burst(front, 10, { color, WHITE, Color3.fromRGB(150, 205, 255) }, 0.85, 0.16, 0.55)
		glow(back, color, 0.5)
		sheen(card, 0.15)
	end)
end

local function epic(parts: Parts, delay: number, color: Color3)
	local card, slot = parts.card, parts.slot
	local light = Color3.fromRGB(226, 190, 255)
	local scale = card:FindFirstChildOfClass("UIScale") :: UIScale
	local back, front = layer(slot, "Back", 1), layer(slot, "Front", 3)
	scale.Scale = 0
	card.Rotation = -200
	-- Anticipation : des points de lumière violette sont aspirés vers le centre.
	for i = 1, 10 do
		local angle = i / 10 * math.pi * 2
		local dot = round(front, 0.07, 0.5 + math.cos(angle) * 0.9, 0.5 + math.sin(angle) * 0.68)
		dot.BackgroundColor3 = if i % 2 == 0 then WHITE else light
		dot.BackgroundTransparency = 1
		tween(dot, 0.05, { BackgroundTransparency = 0 }, nil, nil, delay)
		tween(
			dot,
			0.3,
			{ Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.02, 0.02) },
			Enum.EasingStyle.Quad,
			Enum.EasingDirection.In,
			delay
		)
		Debris:AddItem(dot, delay + 0.32)
	end
	-- La carte jaillit en tournoyant, dépasse un peu sa taille et se pose.
	tween(card, 0.38, { Rotation = 0 }, Enum.EasingStyle.Quart, nil, delay + 0.22)
	tween(scale, 0.45, { Scale = 1 }, Enum.EasingStyle.Back, nil, delay + 0.22) -- dépasse un peu puis se pose
	task.delay(delay + 0.5, function()
		if not slot.Parent then
			return
		end
		flash(card, light, 0.4)
		ring(front, color, 0.5, 2.1, 0.55, 8)
		ring(front, light, 0.3, 1.5, 0.45, 4, 0.08)
		burst(front, 16, { color, WHITE, light }, 1.05, 0.2, 0.65)
		-- Traits de lumière qui filent vers l'extérieur.
		for i = 1, 8 do
			local arm = Instance.new("Frame")
			arm.BackgroundTransparency = 1
			arm.AnchorPoint = Vector2.new(0.5, 0.5)
			arm.Position = UDim2.fromScale(0.5, 0.5)
			arm.Size = UDim2.fromScale(0.6, 0.6)
			arm.Rotation = i * 45 + 22
			arm.Parent = front
			local streak = Instance.new("Frame")
			streak.AnchorPoint = Vector2.new(0.5, 1)
			streak.Position = UDim2.fromScale(0.5, 0.4)
			streak.Size = UDim2.fromScale(0.025, 0.25)
			streak.BackgroundColor3 = WHITE
			streak.BorderSizePixel = 0
			fadeEnds(streak, 90, 0)
			streak.Parent = arm
			tween(
				streak,
				0.4,
				{ Position = UDim2.fromScale(0.5, -0.9), Size = UDim2.fromScale(0.01, 0.6), BackgroundTransparency = 1 },
				Enum.EasingStyle.Quart
			)
			Debris:AddItem(arm, 0.5)
		end
		-- Secousse qui s'amortit.
		for step, angle in { 4, -3, 2, -1, 0 } do
			tween(card, 0.05, { Rotation = angle }, Enum.EasingStyle.Sine, nil, step * 0.05)
		end
		glow(back, color, 0.6)
		local wheel = rays(back, light, 8, 1.8, 0.7)
		wheel.Size = UDim2.fromScale(0, 0)
		tween(wheel, 0.5, { Size = UDim2.fromScale(1.8, 1.8) }, Enum.EasingStyle.Back)
		behindNeighbours(slot, 0.7)
		sheen(card, 0.35) -- après la secousse : une carte tournée ne découpe plus le reflet
	end)
end

local function legendary(parts: Parts, delay: number, color: Color3)
	local card, slot, screen = parts.card, parts.slot, parts.screen
	local scale = card:FindFirstChildOfClass("UIScale") :: UIScale
	local back, front = layer(slot, "Back", 1), layer(slot, "Front", 3)
	card.Position = UDim2.fromScale(0.5, -0.9)
	scale.Scale = 1.3
	card.Visible = false
	-- 1. Le monde retient son souffle : l'arène s'assombrit.
	tween(parts.veil, 0.35, { BackgroundTransparency = 0.2 }, nil, nil, delay)
	-- 2. Un rayon de lumière dorée tombe du ciel sur la place de la carte.
	local shaft = Instance.new("Frame")
	shaft.Name = "Shaft"
	shaft.AnchorPoint = Vector2.new(0.5, 1)
	shaft.Position = UDim2.fromScale(0.5, 0.55) -- le bas du rayon reste caché derrière la carte
	shaft.Size = UDim2.fromScale(0, 8)
	shaft.BackgroundColor3 = GOLD_LIGHT
	shaft.BackgroundTransparency = 0.15
	shaft.BorderSizePixel = 0
	shaft.ZIndex = 0
	fadeEnds(shaft, 0, 0)
	shaft.Parent = back
	tween(shaft, 0.3, { Size = UDim2.fromScale(0.95, 8) }, Enum.EasingStyle.Quart, nil, delay + 0.15)
	-- 3. La carte descend dans la lumière, lentement, plus grande qu'à la fin.
	task.delay(delay + 0.3, function()
		card.Visible = true
	end)
	tween(card, 0.55, { Position = UDim2.fromScale(0.5, 0.5) }, Enum.EasingStyle.Quint, nil, delay + 0.3)
	tween(scale, 0.55, { Scale = 1 }, Enum.EasingStyle.Quint, nil, delay + 0.3)
	-- 4. Elle touche : éclair sur tout l'écran, ondes, gerbe d'or, l'écran tremble.
	task.delay(delay + 0.75, function()
		if not slot.Parent then
			return
		end
		local blind = Instance.new("Frame")
		blind.Name = "HolyFlash"
		blind.Size = UDim2.new(1, 0, 1, 80)
		blind.Position = UDim2.fromOffset(0, -80)
		blind.BackgroundColor3 = GOLD_LIGHT
		blind.BackgroundTransparency = 0.05
		blind.BorderSizePixel = 0
		blind.ZIndex = 50
		blind.Parent = screen
		tween(blind, 0.7, { BackgroundTransparency = 1 }, Enum.EasingStyle.Quad)
		Debris:AddItem(blind, 0.8)
		flash(card, WHITE, 0.5)
		ring(front, color, 0.5, 2.6, 0.7, 10)
		ring(front, WHITE, 0.3, 2, 0.55, 5, 0.06)
		ring(front, color, 0.3, 3.2, 0.9, 4, 0.16)
		burst(front, 24, { color, WHITE, GOLD_LIGHT }, 1.3, 0.24, 0.85)
		local root = parts.root
		local home = parts.home
		for step, offset in { 10, -8, 6, -4, 2, 0 } do
			tween(
				root,
				0.04,
				{ Position = home + UDim2.fromOffset(offset, -offset * 0.5) },
				Enum.EasingStyle.Sine,
				nil,
				step * 0.04
			)
		end
		-- 5. Ce qui reste : rayons de soleil qui tournent, halo qui respire, rayon adouci, poussière d'or qui monte.
		tween(shaft, 0.8, { BackgroundTransparency = 0.7, Size = UDim2.fromScale(0.8, 8) }, Enum.EasingStyle.Sine)
		tween(parts.veil, 0.8, { BackgroundTransparency = 0.35 }, Enum.EasingStyle.Sine, nil, 0.3)
		glow(back, color, 0.8)
		local wheel = rays(back, GOLD_LIGHT, 10, 2.1, 0.5)
		wheel.Size = UDim2.fromScale(0, 0)
		tween(wheel, 0.6, { Size = UDim2.fromScale(2.1, 2.1) }, Enum.EasingStyle.Back)
		behindNeighbours(slot, 1)
		for i = 1, 9 do
			local x = if i % 2 == 0 then -0.1 + i * 0.012 else 1.1 - i * 0.012 -- de part et d'autre de la carte
			local mote = round(back, 0.035 + (i % 3) * 0.012, x, 1.05)
			mote.BackgroundColor3 = if i % 2 == 0 then GOLD_LIGHT else color
			local rise = 1.6 + (i % 4) * 0.35
			tween(
				mote,
				rise,
				{ Position = UDim2.fromScale(x + (i % 2 - 0.5) * 0.15, -0.1), BackgroundTransparency = 1 },
				Enum.EasingStyle.Sine,
				nil,
				(i * 0.37) % 1.2,
				-1
			)
		end
		sheen(card, 0.25)
	end)
end

local PLAY = { Common = common, Rare = rare, Epic = epic, Legendary = legendary }

-- Après l'apparition, la carte vit selon son rang : bord où court la lumière, étincelles qui scintillent sur le
-- bord, dessin qui flotte. Commune : seulement le dessin qui flotte, doucement.
type Life = {
	settle: number, -- secondes avant que la carte soit posée
	lights: { Color3 }?, -- couleurs qui tournent sur le bord (nil : bord fixe)
	spin: number, -- durée d'un tour de lumière
	thickness: number,
	sparks: number, -- étincelles sur le bord
	float: number, -- amplitude du flottement du dessin (fraction de sa hauteur)
	sway: number, -- balancement du dessin, en degrés
}
local LIFE: { [BonusData.Rarity]: Life } = {
	Common = { settle = 0.5, spin = 0, thickness = 3, sparks = 0, float = 0.03, sway = 0 },
	Rare = {
		settle = 0.6,
		lights = { Color3.fromRGB(60, 140, 255), WHITE, Color3.fromRGB(60, 140, 255) },
		spin = 3,
		thickness = 4,
		sparks = 3,
		float = 0.04,
		sway = 0,
	},
	Epic = {
		settle = 0.8,
		lights = { Color3.fromRGB(170, 80, 255), Color3.fromRGB(255, 170, 240), WHITE, Color3.fromRGB(170, 80, 255) },
		spin = 2.4,
		thickness = 5,
		sparks = 6,
		float = 0.05,
		sway = 2,
	},
	Legendary = {
		settle = 1.2,
		lights = {
			Color3.fromRGB(255, 195, 40),
			WHITE,
			Color3.fromRGB(255, 140, 30),
			GOLD_LIGHT,
			Color3.fromRGB(255, 195, 40),
		},
		spin = 1.8,
		thickness = 6,
		sparks = 10,
		float = 0.05,
		sway = 3,
	},
}

-- Point au hasard sur le bord de la carte (coordonnées de l'emplacement).
local function edgePoint(): (number, number)
	local t = math.random() * 3.5 -- les côtés comptent plus que le haut et le bas (carte en hauteur)
	if t < 1 then
		return t, 0
	elseif t < 2 then
		return t - 1, 1
	elseif t < 2.75 then
		return 0, (t - 2) / 0.75
	end
	return 1, (t - 2.75) / 0.75
end

local function live(rarity: BonusData.Rarity, parts: Parts, delay: number, color: Color3)
	local life = LIFE[rarity]
	task.delay(delay + life.settle, function()
		local slot, card, art = parts.slot, parts.card, parts.art
		if not slot.Parent then
			return
		end
		local stroke = card:FindFirstChildOfClass("UIStroke")
		local lights = life.lights
		if stroke and lights then
			stroke.Color = WHITE -- la couleur vient du dégradé qui tourne
			stroke.Thickness = life.thickness
			local keys = {}
			for i, c in lights do
				table.insert(keys, ColorSequenceKeypoint.new((i - 1) / (#lights - 1), c))
			end
			local run = Instance.new("UIGradient")
			run.Color = ColorSequence.new(keys)
			run.Parent = stroke
			tween(run, life.spin, { Rotation = 360 }, Enum.EasingStyle.Linear, nil, nil, -1)
		end
		if life.sparks > 0 then
			local edge = layer(slot, "Edge", 3)
			for i = 1, life.sparks do
				local x, y = edgePoint()
				local spark = sparkle(edge, if i % 3 == 0 then color else WHITE, 0)
				spark.Position = UDim2.fromScale(x, y)
				local size = 0.08 + math.random() * 0.07
				tween(
					spark,
					0.5 + math.random() * 0.4,
					{ Size = UDim2.fromScale(size, size), Rotation = 90 },
					Enum.EasingStyle.Sine,
					Enum.EasingDirection.InOut,
					math.random() * 1.5,
					-1,
					true
				)
			end
		end
		tween(
			art,
			1.6,
			{ Position = UDim2.fromScale(0.5, 0.5 - life.float) },
			Enum.EasingStyle.Sine,
			Enum.EasingDirection.InOut,
			nil,
			-1,
			true
		)
		if life.sway > 0 then
			art.Rotation = -life.sway
			tween(art, 2.3, { Rotation = life.sway }, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, nil, -1, true)
		end
	end)
end

-- Lance l'apparition de la carte après `delay` secondes.
function CardReveal.play(rarity: BonusData.Rarity, parts: Parts, delay: number)
	local color = BonusData.rarityColors[rarity]
	PLAY[rarity](parts, delay, color)
	live(rarity, parts, delay, color)
end

return CardReveal
