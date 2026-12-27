--!strict
-- Vie d'une carte bonus (dessinée par Controllers/CardFace) : arrivée, retournement, animations, choix.
--   Toutes arrivent de dos, distribuées depuis le bas. Puis, selon la rareté :
--   Commune : se retourne aussitôt, petite gerbe de feuilles. Rare : la lumière monte, bulles et étoiles.
--   Épique : la carte tremble, onde et grande gerbe violette. Légendaire : l'arène s'assombrit, la carte grandit et
--   s'illumine, puis éclat d'or, plumes, et l'écran tremble.
-- Tout vit sous l'emplacement ou l'écran : quand l'écran se ferme, les effets disparaissent avec lui.

local Debris = game:GetService("Debris")
local TweenService = game:GetService("TweenService")

local BonusData = require(game:GetService("ReplicatedStorage").Shared.BonusData)
local CardFace = require(script.Parent.CardFace)
local XPBar = require(script.Parent.XPBar)

local CardReveal = { Place = "Match" } -- partie seulement (Shared/Bootstrap)

-- art/portails/portails.py : anneau et éclat (cases de 512, blanc à teinter).
local WAVES = "rbxassetid://75490574423385"
CardReveal.WAVES = WAVES
local RING, FLASH = Vector2.new(0, 512), Vector2.new(512, 512)

local DEAL = 0.32 -- secondes : la carte arrive de dos
local TURN = 0.11 -- demi-tour, jusqu'au profil

export type Parts = {
	root: GuiObject, -- bloc titre + cartes (secousse)
	veil: Frame, -- voile sombre derrière (assombri par la légendaire)
	slot: Frame, -- emplacement de la carte : les effets s'y accrochent
	face: CardFace.Face,
	home: UDim2, -- position de repos de root (la secousse y revient, même si deux légendaires se suivent)
	lite: boolean, -- petit écran : moitié moins de particules
}

type Impact = {
	wait: number, -- suspense, de dos
	shake: number, -- tremblement pendant le suspense, en degrés
	stars: number,
	reach: number, -- en largeurs de carte
	ring: number,
	flash: number,
	rest: number, -- rang de profondeur une fois posée
}
local IMPACTS: { [BonusData.Rarity]: Impact } = {
	Common = { wait = 0, shake = 0, stars = 8, reach = 0.8, ring = 0, flash = 1.3, rest = 1 },
	Rare = { wait = 0.12, shake = 0, stars = 12, reach = 0.95, ring = 1.9, flash = 1.8, rest = 1 },
	Epic = { wait = 0.32, shake = 2.5, stars = 18, reach = 1.15, ring = 2.5, flash = 2.4, rest = 0 },
	Legendary = { wait = 0.65, shake = 4, stars = 26, reach = 1.5, ring = 3.2, flash = 3.2, rest = -1 },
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

-- Secousse : une valeur après l'autre, `time` secondes chacune. Pas de tweens retardés : sur une même propriété, le
-- suivant annule aussitôt le précédent.
local function shake(object: Instance, property: string, time: number, values: { any })
	task.spawn(function()
		for _, value in values do
			if not object.Parent then
				return
			end
			tween(object, time, { [property] = value }, Enum.EasingStyle.Sine)
			task.wait(time)
		end
	end)
end

-- Aller-retour sans fin, tout en douceur.
local function sway(object: Instance, time: number, props: { [string]: any }, delay: number?)
	tween(object, time, props, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, delay, -1, true)
end

local function layer(slot: Frame, name: string, z: number): Frame
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.BackgroundTransparency = 1
	frame.Size = UDim2.fromScale(1, 1)
	frame.ZIndex = z
	frame.Parent = slot
	return frame
end

-- Onde ou éclat qui grandit et s'efface.
local function wave(parent: Instance, cell: Vector2, color: Color3, to: number, time: number, delay: number?)
	local image = Instance.new("ImageLabel")
	image.AnchorPoint = Vector2.new(0.5, 0.5)
	image.Position = UDim2.fromScale(0.5, 0.5)
	image.Size = UDim2.fromScale(0.3, 0.3)
	image.SizeConstraint = Enum.SizeConstraint.RelativeXX
	image.BackgroundTransparency = 1
	image.Image = WAVES
	image.ImageRectOffset = cell
	image.ImageRectSize = Vector2.new(512, 512)
	image.ImageColor3 = color
	image.Rotation = math.random(0, 360)
	image.Parent = parent
	tween(
		image,
		time,
		{ Size = UDim2.fromScale(to, to), Rotation = image.Rotation + 40 },
		Enum.EasingStyle.Quart,
		nil,
		delay
	)
	tween(image, time, { ImageTransparency = 1 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In, delay)
	Debris:AddItem(image, time + (delay or 0) + 0.1)
end

-- Gerbe qui part du centre et retombe un peu : une étoile, puis une particule du rang.
local function burst(parent: Instance, look: CardFace.Look, count: number, reach: number)
	for i = 1, count do
		local angle = (i + math.random() * 0.6) / count * math.pi * 2
		local far = reach * (0.55 + math.random() * 0.45)
		local size = 0.1 + math.random() * 0.1
		local bit = CardFace.picture(parent, if i % 2 == 0 then look.bit else XPBar.STAR, 0.5, 0.5, size, 1, look.light)
		bit.Rotation = math.random(0, 360)
		local time = 0.6 + math.random() * 0.4
		local x, y = 0.5 + math.cos(angle) * far, 0.5 + math.sin(angle) * far * CardFace.RATIO
		tween(
			bit,
			time,
			{ Position = UDim2.fromScale(x, y + 0.08), Rotation = bit.Rotation + 150 },
			Enum.EasingStyle.Quart
		)
		tween(bit, time * 0.5, { Size = UDim2.new() }, nil, Enum.EasingDirection.In, time * 0.5)
		Debris:AddItem(bit, time + 0.1)
	end
end

-- Écran fermé, ou choix déjà fait : la carte ne se retourne plus.
local function gone(parts: Parts): boolean
	return parts.slot.Parent == nil or parts.face.card:GetAttribute("Done") == true
end

-- Animations d'une carte posée face visible, jusqu'à la fermeture de l'écran.
function CardReveal.idle(face: CardFace.Face, lite: boolean)
	local look = face.look
	tween(face.rays, 26, { Rotation = 360 }, Enum.EasingStyle.Linear, nil, nil, -1)
	sway(face.glow, 1.3, { ImageTransparency = 0.35 })
	face.art.Rotation = -2
	sway(face.art, 1.7, { Position = UDim2.fromScale(0.5, 0.43) })
	sway(face.art, 2.4, { Rotation = 2 })
	for i, hinge in face.hinges do
		local side = if i == 1 then 1 else -1
		hinge.Rotation = side * 4
		sway(hinge, 1.2, { Rotation = side * -5 })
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

-- La carte se met de profil, montre sa face et s'ouvre ; ses ornements jaillissent, l'éclat part.
local function turn(rarity: BonusData.Rarity, parts: Parts)
	local face, slot = parts.face, parts.slot
	local impact, look = IMPACTS[rarity], face.look
	slot.ZIndex = 2
	local card, ornaments = face.card, face.ornaments
	tween(card, TURN, { Size = UDim2.fromScale(0, 1) }, Enum.EasingStyle.Sine, Enum.EasingDirection.In)
	task.wait(TURN)
	if gone(parts) then
		return
	end
	face.back.Visible = false
	face.front.Visible = true
	card.Interactable = true
	ornaments.Size = UDim2.fromScale(0.3, 0.3)
	tween(card, 0.36, { Size = UDim2.fromScale(1, 1) }, Enum.EasingStyle.Back)
	tween(face.scale, 0.36, { Scale = 1 }, Enum.EasingStyle.Back)
	tween(ornaments, 0.5, { Size = UDim2.fromScale(1, 1) }, Enum.EasingStyle.Back, nil, 0.12)

	local behind, before = layer(slot, "Behind", 1), layer(slot, "Before", 3)
	wave(behind, FLASH, look.light[1], impact.flash, 0.55)
	if impact.ring > 0 then
		wave(behind, RING, look.light[2], impact.ring, 0.7)
	end
	burst(before, look, if parts.lite then impact.stars // 2 else impact.stars, impact.reach)
	Debris:AddItem(before, 1.2)

	if rarity == "Epic" or rarity == "Legendary" then -- ce qui reste derrière : un halo qui respire
		local halo = CardFace.picture(behind, XPBar.GLOW, 0.5, 0.5, 0, 1, look.light)
		halo.ImageTransparency = 0.25
		tween(halo, 0.6, { Size = UDim2.fromScale(2.1, 2.1) }, Enum.EasingStyle.Back)
		sway(halo, 1.4, { ImageTransparency = 0.6 }, 0.6)
	end
	if rarity == "Legendary" then
		wave(behind, RING, look.light[1], impact.ring * 0.8, 0.8, 0.12)
		local rays = CardFace.picture(behind, XPBar.RAYS, 0.5, 0.5, 0, 1, look.light)
		rays.ImageTransparency = 0.35
		tween(rays, 0.7, { Size = UDim2.fromScale(2.7, 2.7) }, Enum.EasingStyle.Back)
		tween(rays, 30, { Rotation = 360 }, Enum.EasingStyle.Linear, nil, nil, -1)
		tween(parts.veil, 0.8, { BackgroundTransparency = 0.4 }, Enum.EasingStyle.Sine, nil, 0.3)
		local places = {}
		for _, offset in { 10, -8, 6, -4, 2, 0 } do
			table.insert(places, parts.home + UDim2.fromOffset(offset, -offset * 0.5))
		end
		shake(parts.root, "Position", 0.04, places)
	end
	-- L'impact passé, une carte à halo passe derrière ses voisines : ses rayons et ses ailes ne les couvrent plus.
	task.wait(0.7)
	slot.ZIndex = impact.rest
end

-- Durée entre le départ de la carte et sa face visible.
function CardReveal.time(rarity: BonusData.Rarity): number
	return DEAL + IMPACTS[rarity].wait + TURN + 0.36
end

-- Distribue la carte de dos après `delay` secondes, puis la retourne. Elle n'est cliquable qu'une fois visible.
function CardReveal.play(rarity: BonusData.Rarity, parts: Parts, delay: number)
	local face = parts.face
	local impact = IMPACTS[rarity]
	local card = face.card
	face.front.Visible = false
	face.back.Visible = true
	card.Interactable = false
	card.Position = UDim2.fromScale(0.5, 1.9)
	card.Rotation = 24
	face.scale.Scale = 0.7
	tween(card, DEAL, { Position = UDim2.fromScale(0.5, 0.5), Rotation = 0 }, Enum.EasingStyle.Back, nil, delay)
	tween(face.scale, DEAL, { Scale = 0.94 }, nil, nil, delay)
	task.delay(delay + DEAL, function()
		if gone(parts) then
			return
		end
		if impact.wait > 0 then -- la couleur du rang perce à travers le dos
			local tint = face.backGlow:FindFirstChildOfClass("UIGradient")
			if tint then
				tint.Color = ColorSequence.new(face.look.light[1], face.look.light[2])
			end
			tween(
				face.backGlow,
				impact.wait,
				{ Size = UDim2.fromScale(1.7, 1.7), ImageTransparency = 0 },
				nil,
				Enum.EasingDirection.In
			)
			if rarity == "Legendary" then
				tween(parts.veil, impact.wait, { BackgroundTransparency = 0.2 })
				tween(face.scale, impact.wait, { Scale = 1.12 }, Enum.EasingStyle.Sine)
			end
			if impact.shake > 0 then
				local angles = {}
				local steps = math.floor(impact.wait / 0.05) - 1
				for step = 1, steps do
					angles[step] = if step == steps then 0 else impact.shake * step / steps * (step % 2 * 2 - 1)
				end
				shake(card, "Rotation", 0.05, angles)
			end
			task.wait(impact.wait)
			if gone(parts) then
				return
			end
		end
		CardReveal.idle(face, parts.lite)
		turn(rarity, parts)
	end)
end

-- La carte choisie bondit et éclate ; les autres tombent.
function CardReveal.pick(faces: { CardFace.Face }, chosen: CardFace.Face?, lite: boolean)
	for _, face in faces do
		face.card.Interactable = false
		face.card:SetAttribute("Done", true)
		local slot = face.card:FindFirstAncestorWhichIsA("Frame")
		local behind = slot and slot.Parent and slot.Parent:FindFirstChild("Behind")
		if behind then
			behind:Destroy()
		end
		if face == chosen then
			if slot then
				local before = layer(slot :: Frame, "Pick", 4)
				wave(before, FLASH, face.look.light[1], 2.2, 0.4)
				burst(before, face.look, if lite then 10 else 20, 1.2)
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
	tween(scale, 0.16, { Scale = if on then 1.08 else 1 }, Enum.EasingStyle.Back)
	tween(pivot, 0.16, { Rotation = if on then -2 else 0 }, Enum.EasingStyle.Back)
end

return CardReveal
