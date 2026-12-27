--!strict
-- Vie d'une carte bonus (dessinée par Controllers/CardFace) : arrivée, animations, choix. Chaque rareté est un
-- élément qui apporte la carte :
--   Commune : une tornade la fait monter en tournant, les feuilles volent.
--   Rare : des cristaux poussent sur elle et l'enferment, puis la glace éclate.
--   Épique : la fumée et les éclairs s'amassent, la carte en jaillit dans un souffle violet.
--   Légendaire : l'arène s'éteint, la foudre d'or frappe, la carte s'écrase au sol dans les flammes et l'écran tremble.
-- Effets dessinés image par image (Controllers/Flipbook). Tout vit sous l'emplacement : quand l'écran se ferme, les
-- effets disparaissent avec lui.

local Debris = game:GetService("Debris")
local TweenService = game:GetService("TweenService")

local BonusData = require(game:GetService("ReplicatedStorage").Shared.BonusData)
local CardFace = require(script.Parent.CardFace)
local Cartoon = require(script.Parent.Cartoon)
local Flipbook = require(script.Parent.Flipbook)
local XPBar = require(script.Parent.XPBar)

local CardReveal = { Place = "Match" } -- partie seulement (Shared/Bootstrap)

local WHITE = Color3.new(1, 1, 1)
local ICE: Cartoon.Pair = { WHITE, WHITE } -- planche déjà en couleurs
-- Le bas d'une flamme est clair, le haut foncé.
local FIRE: Cartoon.Pair = { Color3.fromHex("ff4a1f"), Color3.fromHex("ffe98a") }
local GOLD: Cartoon.Pair = { Color3.fromHex("fffbe0"), Color3.fromHex("ffd23d") }

export type Parts = {
	root: GuiObject, -- bloc titre + cartes (secousse)
	veil: Frame, -- voile sombre derrière (assombri par la légendaire)
	slot: Frame, -- emplacement de la carte : les effets s'y accrochent
	face: CardFace.Face,
	home: UDim2, -- position de repos de root (la secousse y revient, même si deux légendaires se suivent)
	lite: boolean, -- petit écran : moitié moins de particules
}

-- Durée jusqu'à la carte lisible et cliquable.
local TIMES: { [BonusData.Rarity]: number } = { Common = 0.8, Rare = 0.95, Epic = 1.3, Legendary = 1.5 }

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

-- Secousse qui s'amortit : une valeur après l'autre. Pas de tweens retardés : sur une même propriété, le suivant
-- annule aussitôt le précédent.
local function shake(object: Instance, property: string, count: number, value: (number) -> any)
	task.spawn(function()
		for step = 1, count do
			if not object.Parent then
				return
			end
			local force = (1 - step / count) * (if step % 2 == 0 then 1 else -1)
			tween(object, 0.04, { [property] = value(force) }, Enum.EasingStyle.Sine)
			task.wait(0.04)
		end
	end)
end

-- Aller-retour sans fin, tout en douceur.
local function sway(object: Instance, time: number, props: { [string]: any }, delay: number?)
	tween(object, time, props, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, delay, -1, true)
end

local function layer(slot: Instance, name: string, z: number): Frame
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.BackgroundTransparency = 1
	frame.Size = UDim2.fromScale(1, 1)
	frame.ZIndex = z
	frame.Parent = slot
	return frame
end

-- Écran fermé, ou choix déjà fait : la carte ne se retourne plus.
local function gone(parts: Parts): boolean
	return parts.slot.Parent == nil or parts.face.card:GetAttribute("Done") == true
end

-- Lueur douce qui gonfle et s'éteint.
local function bloom(parent: Instance, colors: Cartoon.Pair, size: number, time: number)
	local glow = CardFace.picture(parent, XPBar.GLOW, 0.5, 0.5, size * 0.4, 1, colors)
	tween(glow, time, { Size = UDim2.fromScale(size, size) }, Enum.EasingStyle.Quart)
	tween(glow, time, { ImageTransparency = 1 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	Debris:AddItem(glow, time + 0.1)
end

-- Souffle d'énergie : part de la carte et se dissipe en s'étirant.
local function blast(parent: Instance, colors: Cartoon.Pair, size: number, time: number)
	local image = Flipbook.blast(parent, size * 0.35, colors)
	image.Rotation = math.random(0, 360)
	tween(image, time, { Size = UDim2.fromScale(size, size) }, Enum.EasingStyle.Quint)
	tween(image, time, { ImageTransparency = 1 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	Debris:AddItem(image, time + 0.1)
end

-- Gerbe de particules du rang : elles jaillissent, puis retombent.
local function burst(parent: Instance, look: CardFace.Look, count: number, reach: number)
	for i = 1, count do
		local angle = (i + math.random() * 0.8) / count * math.pi * 2
		local far = reach * (0.4 + math.random() * 0.6)
		local size = 0.06 + math.random() ^ 2 * 0.14
		local bit = CardFace.picture(parent, look.bit, 0.5, 0.5, size, 1, look.light)
		bit.Rotation = math.random(0, 360)
		local x, y = 0.5 + math.cos(angle) * far, 0.45 + math.sin(angle) * far * CardFace.RATIO
		task.spawn(function()
			local rise = 0.35 + math.random() * 0.2
			tween(
				bit,
				rise,
				{ Position = UDim2.fromScale(x, y), Rotation = bit.Rotation + 160 },
				Enum.EasingStyle.Quart
			)
			task.wait(rise)
			tween(
				bit,
				0.5,
				{ Position = UDim2.fromScale(x + (x - 0.5) * 0.1, y + 0.22), Rotation = bit.Rotation + 90 },
				Enum.EasingStyle.Quad,
				Enum.EasingDirection.In
			)
			tween(bit, 0.5, { ImageTransparency = 1 }, nil, Enum.EasingDirection.In)
		end)
		Debris:AddItem(bit, 1.2)
	end
end

-- Aura d'une carte posée : elle reste collée à ses bords, sans jamais atteindre la voisine.
local function aura(face: CardFace.Face, slot: Instance, lite: boolean)
	local kind, light = face.look.aura, face.look.light
	local behind, before = layer(slot, "Aura", 1), layer(slot, "Sparks", 3)
	if kind == "Storm" or kind == "Ice" then -- nappe de fumée ou de froid au pied de la carte
		for side = -1, 1, 2 do
			local mist = Flipbook.play(behind, "Smoke", 0.5 + side * 0.36, 0.86, 0.85, 1, light, 14, true)
			mist.ImageTransparency = 1
			mist.Rotation = if side == 1 then 200 else 20
			tween(mist, 0.6, { ImageTransparency = if kind == "Storm" then 0.35 else 0.55 })
		end
	end
	local pause = ({ Wind = 0.9, Ice = 0.45, Storm = 0.28, Fire = 0.08 })[kind] * (if lite then 2 else 1)
	task.spawn(function()
		while behind:IsDescendantOf(game) and not face.card:GetAttribute("Done") do
			local side = if math.random() < 0.5 then 0 else 1
			local y = 0.1 + math.random() * 0.85
			if kind == "Fire" then
				local size = 0.32 + math.random() * 0.2
				-- Trois fois sur quatre sur un côté, sinon le long du bas.
				local x = if math.random() < 0.75 then side else math.random()
				Flipbook.play(behind, "Flame", x, if x == side then y else 1, size, 1, FIRE, 22)
			elseif kind == "Storm" then
				Flipbook.arc(before, side, y, 0.22 + math.random() * 0.14, light, 0.09)
			else
				local star = CardFace.picture(before, XPBar.STAR, side, y, 0, 1, light)
				star.Rotation = math.random(-20, 20)
				local size = 0.1 + math.random() * 0.06
				tween(
					star,
					0.3,
					{ Size = UDim2.fromScale(size, size) },
					Enum.EasingStyle.Sine,
					Enum.EasingDirection.Out,
					0,
					1,
					true
				)
				Debris:AddItem(star, 1.3)
			end
			task.wait(pause * (0.6 + math.random() * 0.8))
		end
	end)
end

-- Animations d'une carte posée face visible, jusqu'à la fermeture de l'écran.
function CardReveal.idle(face: CardFace.Face, slot: Instance, lite: boolean)
	local look = face.look
	aura(face, slot, lite)
	sway(face.glow, 1.3, { ImageTransparency = 0.35 })
	face.art.Rotation = -2
	sway(face.art, 1.7, { Position = UDim2.fromScale(0.5, 0.43) })
	sway(face.art, 2.4, { Rotation = 2 })
	for i, hinge in face.hinges do
		local side = if i == 1 then 1 else -1
		local rest = hinge.Rotation
		hinge.Rotation = rest + side * 4
		sway(hinge, 1.2, { Rotation = rest - side * 5 })
	end
	if face.emblem then
		sway(face.emblem, 1.4, { Position = face.emblem.Position - UDim2.fromScale(0, 0.012) })
	end
	if face.shine then -- le reflet traverse la carte, sort au quart du trajet, puis une pause
		tween(face.shine, 2.6, { Position = UDim2.fromScale(4, 0.5) }, Enum.EasingStyle.Linear, nil, 0.3, -1)
	end
	for i, bit in face.bits do
		if lite and i % 2 == 0 then
			bit:Destroy()
			continue
		end
		local x = 0.06 + 0.88 * (i * 0.618 % 1)
		local size = 0.06 + i * 0.37 % 1 * 0.06
		local from, to = 1.12, -0.12
		if look.falls then
			from, to = to, from
		end
		bit.Position = UDim2.fromScale(x, from)
		bit.Size = UDim2.fromScale(size, size)
		bit.Rotation = i * 47 % 360
		local drift = if i % 2 == 0 then 0.12 else -0.12
		tween(
			bit,
			2.6 + i * 0.29 % 1.4,
			{ Position = UDim2.fromScale(x + drift, to), Rotation = bit.Rotation + drift * 900 },
			Enum.EasingStyle.Linear,
			nil,
			i * 0.43 % 2,
			-1
		)
	end
	local flames = face.fire
	if flames then
		task.spawn(function()
			local step = 0
			while flames:IsDescendantOf(game) do
				step += 1
				XPBar.fireStep(flames, step)
				task.wait(1 / XPBar.FIRE_RATE)
			end
		end)
	end
end

local function showFront(face: CardFace.Face)
	face.back.Visible = false
	face.front.Visible = true
end

-- La carte tourne sur elle-même en ralentissant, et finit face visible. Attend la fin. `flips` impair.
local function spin(parts: Parts, flips: number, time: number)
	local face = parts.face
	local card = face.card
	for i = 1, flips do
		local half = time / flips * (0.5 + i / (flips + 1)) / 2
		tween(card, half, { Size = UDim2.fromScale(0, 1) }, Enum.EasingStyle.Sine, Enum.EasingDirection.In)
		task.wait(half)
		if gone(parts) then
			return
		end
		if i == flips then
			showFront(face)
			tween(card, 0.3, { Size = UDim2.fromScale(1, 1) }, Enum.EasingStyle.Back)
		else
			tween(card, half, { Size = UDim2.fromScale(1, 1) }, Enum.EasingStyle.Sine)
			task.wait(half)
		end
	end
end

local function enterCommon(parts: Parts, behind: Frame, before: Frame)
	local face = parts.face
	local light = face.look.light
	Flipbook.play(behind, "Tornado", 0.5, 0.42, 2.1, 1, light, 20)
	local front = Flipbook.play(before, "Tornado", 0.5, 0.55, 1.7, 1, light, 22)
	front.ImageTransparency = 0.25
	face.card.Position = UDim2.fromScale(0.5, 0.95)
	face.scale.Scale = 0.15
	face.card.Visible = true
	tween(face.card, 0.45, { Position = UDim2.fromScale(0.5, 0.5) }, Enum.EasingStyle.Back)
	tween(face.scale, 0.45, { Scale = 1 }, Enum.EasingStyle.Back)
	spin(parts, 3, 0.5)
	if gone(parts) then
		return
	end
	Flipbook.play(before, "Slash", 0.5, 0.5, 1.7, 1, light, 34)
	burst(before, face.look, if parts.lite then 7 else 14, 0.75)
end

local function enterRare(parts: Parts, behind: Frame, before: Frame)
	local face = parts.face
	face.card.Position = UDim2.fromScale(0.5, 0.1)
	face.scale.Scale = 0.6
	face.card.Rotation = -8
	face.card.Visible = true
	tween(
		face.card,
		0.22,
		{ Position = UDim2.fromScale(0.5, 0.5), Rotation = 0 },
		Enum.EasingStyle.Quad,
		Enum.EasingDirection.In
	)
	tween(face.scale, 0.22, { Scale = 1 })
	-- Les cristaux poussent devant la carte et derrière elle, puis éclatent tous ensemble.
	local back = Flipbook.play(behind, "Ice", 0.5, 0.3, 1.75, 1, ICE, 15)
	back.ImageTransparency = 0.15
	for _, spot in { Vector2.new(0.3, 0.7), Vector2.new(0.72, 0.64), Vector2.new(0.5, 0.42) } do
		Flipbook.play(before, "Ice", spot.X, spot.Y, 1.25, 1, ICE, 15)
	end
	task.wait(0.46)
	if gone(parts) then
		return
	end
	showFront(face)
	face.scale.Scale = 1.14
	tween(face.scale, 0.35, { Scale = 1 }, Enum.EasingStyle.Back)
	shake(face.card, "Rotation", 6, function(force)
		return 3 * force
	end)
	bloom(behind, face.look.light, 2.4, 0.5)
	blast(behind, face.look.light, 2.2, 0.6)
	burst(before, face.look, if parts.lite then 8 else 16, 0.85)
end

local function enterEpic(parts: Parts, behind: Frame, before: Frame)
	local face = parts.face
	local light = face.look.light
	-- La fumée s'amasse, les éclairs s'accélèrent.
	local smokes = {}
	for i = 1, 4 do
		local angle = i * math.pi / 2
		local smoke = Flipbook.play(
			behind,
			"Smoke",
			0.5 + math.cos(angle) * 0.7,
			0.5 + math.sin(angle) * 0.5,
			1.5,
			1,
			face.look.rim,
			18,
			true
		)
		smoke.Rotation = i * 90
		smoke.ImageTransparency = 1
		tween(smoke, 0.5, { Position = UDim2.fromScale(0.5, 0.5), ImageTransparency = 0.1, Rotation = i * 90 + 120 })
		table.insert(smokes, smoke)
	end
	for i = 1, 9 do
		Flipbook.arc(before, 0.25 + math.random() * 0.5, 0.25 + math.random() * 0.5, 0.5 + i * 0.06, light, 0.08)
		task.wait(0.09 - i * 0.006)
		if gone(parts) then
			return
		end
	end
	face.scale.Scale = 0
	face.card.Rotation = -30
	face.card.Visible = true
	tween(face.scale, 0.42, { Scale = 1 }, Enum.EasingStyle.Back)
	tween(face.card, 0.42, { Rotation = 0 }, Enum.EasingStyle.Back)
	blast(behind, light, 2.6, 0.7)
	spin(parts, 3, 0.38)
	if gone(parts) then
		return
	end
	for _, smoke in smokes do
		tween(smoke, 0.6, { ImageTransparency = 1, Size = UDim2.fromScale(2.2, 2.2) })
		Debris:AddItem(smoke, 0.7)
	end
	bloom(behind, light, 3, 0.6)
	blast(behind, face.look.rim, 3, 0.8)
	burst(before, face.look, if parts.lite then 10 else 20, 1)
	for _ = 1, 5 do
		Flipbook.arc(before, math.random(), math.random(), 0.6, light, 0.12)
	end
	shake(face.card, "Rotation", 8, function(force)
		return 4 * force
	end)
end

local function enterLegendary(parts: Parts, behind: Frame, before: Frame)
	local face = parts.face
	-- Le silence : tout s'éteint, l'énergie tourne là où la carte va tomber.
	tween(parts.veil, 0.35, { BackgroundTransparency = 0.12 })
	local wind = Flipbook.play(behind, "Wind", 0.5, 0.5, 2.2, 1, GOLD, 24, true)
	wind.ImageTransparency = 1
	tween(wind, 0.5, { ImageTransparency = 0.1, Size = UDim2.fromScale(0.9, 0.9) }, nil, Enum.EasingDirection.In)
	task.wait(0.5)
	if gone(parts) then
		return
	end
	-- La foudre d'or, deux fois.
	for i = 1, 2 do
		local bolt = Flipbook.play(before, "Bolt", 0.5 + (i - 1.5) * 0.24, -0.05, 2.3, 1, GOLD, 26)
		bolt.Rotation = (i - 1.5) * 14
		bloom(before, GOLD, 2.6, 0.3)
		task.wait(0.12)
	end
	if gone(parts) then
		return
	end
	wind:Destroy()
	-- La carte s'écrase.
	showFront(face)
	face.card.Rotation = 9
	face.scale.Scale = 2.1
	face.card.Visible = true
	tween(face.scale, 0.2, { Scale = 0.94 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	tween(face.card, 0.2, { Rotation = 0 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	task.wait(0.2)
	if gone(parts) then
		return
	end
	tween(face.scale, 0.4, { Scale = 1 }, Enum.EasingStyle.Elastic)
	bloom(behind, GOLD, 4.4, 0.7)
	blast(behind, face.look.rim, 3.8, 0.9)
	blast(before, GOLD, 2.4, 0.5)
	local count = if parts.lite then 5 else 10
	for i = 0, count do -- une couronne de flammes jaillit tout autour
		local x = i / count
		Flipbook.play(behind, "Flame", -0.1 + x * 1.2, if i % 2 == 0 then 0.12 else 0.02, 0.9, 1, FIRE, 17)
	end
	burst(before, face.look, if parts.lite then 14 else 28, 1.3)
	shake(parts.root, "Position", 11, function(force)
		return parts.home + UDim2.fromOffset(16 * force, -9 * force)
	end)
	tween(parts.veil, 0.8, { BackgroundTransparency = 0.38 }, Enum.EasingStyle.Sine)
end

local ENTER: { [BonusData.Rarity]: (Parts, Frame, Frame) -> () } = {
	Common = enterCommon,
	Rare = enterRare,
	Epic = enterEpic,
	Legendary = enterLegendary,
}

-- Durée entre le départ de la carte et sa face visible.
function CardReveal.time(rarity: BonusData.Rarity): number
	return TIMES[rarity]
end

-- Fait entrer la carte après `delay` secondes. Elle n'est cliquable qu'une fois visible.
function CardReveal.play(rarity: BonusData.Rarity, parts: Parts, delay: number)
	local face, slot = parts.face, parts.slot
	face.front.Visible = false
	face.back.Visible = true
	face.card.Visible = false
	face.card.Interactable = false
	task.delay(delay, function()
		if gone(parts) then
			return
		end
		slot.ZIndex = 2 -- l'entrée passe devant les voisines
		local behind, before = layer(slot, "Behind", 1), layer(slot, "Before", 3)
		ENTER[rarity](parts, behind, before)
		if gone(parts) then
			return
		end
		face.card.Interactable = true
		CardReveal.idle(face, slot, parts.lite)
		task.wait(1.2)
		behind:Destroy()
		before:Destroy()
		if not gone(parts) then -- choisie entre-temps : elle reste devant
			slot.ZIndex = 1
		end
	end)
end

-- La carte choisie bondit et libère son pouvoir ; les autres tombent.
function CardReveal.pick(faces: { CardFace.Face }, chosen: CardFace.Face?, lite: boolean)
	for _, face in faces do
		face.card.Interactable = false
		face.card:SetAttribute("Done", true)
		local slot = face.card:FindFirstAncestorWhichIsA("Frame")
		slot = if slot then slot.Parent :: Frame? else nil
		if slot then
			for _, name in { "Behind", "Aura", "Sparks" } do
				local effects = slot:FindFirstChild(name)
				if effects then
					effects:Destroy()
				end
			end
		end
		if face == chosen then
			if slot then
				slot.ZIndex = 3
				local behind, before = layer(slot, "PickBehind", 1), layer(slot, "PickBefore", 4)
				blast(behind, face.look.rim, 3, 0.5)
				bloom(behind, face.look.light, 3, 0.45)
				burst(before, face.look, if lite then 10 else 20, 1.1)
				Flipbook.play(before, "Slash", 0.5, 0.5, 2, 1, face.look.light, 36)
			end
			tween(face.scale, 0.16, { Scale = 1.16 }, Enum.EasingStyle.Back)
			task.delay(0.24, tween, face.scale, 0.24, { Scale = 0 }, Enum.EasingStyle.Back, Enum.EasingDirection.In)
		else
			tween(
				face.card,
				0.35,
				{ Position = UDim2.fromScale(0.5, 1.8), Rotation = 14 },
				Enum.EasingStyle.Back,
				Enum.EasingDirection.In
			)
			tween(face.scale, 0.35, { Scale = 0.5 }, nil, Enum.EasingDirection.In)
		end
	end
end
CardReveal.PICK = 0.5 -- secondes avant de fermer l'écran

-- Survol ou sélection à la manette : la carte grandit et penche un peu.
function CardReveal.focus(pivot: GuiObject, scale: UIScale, on: boolean)
	tween(scale, 0.16, { Scale = if on then 1.06 else 1 }, Enum.EasingStyle.Back)
	tween(pivot, 0.16, { Rotation = if on then -2 else 0 }, Enum.EasingStyle.Back)
end

return CardReveal
