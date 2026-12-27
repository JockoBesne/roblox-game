--!strict
-- Dessin d'une carte bonus, style cartoon (Controllers/BonusCards l'affiche, Controllers/CardReveal l'anime).
-- Une carte = crête (derrière l'étiquette, en haut) + corps (cadre en relief, fenêtre du dessin, ruban du nom, texte)
-- + étiquette de rareté + dos, visible tant que la carte n'est pas retournée. Plus la carte est rare, plus elle est
-- ornée : lauriers, cristaux, volutes et gemme, ailes d'or, couronne et feu.
-- Images déjà publiées de la barre d'XP (XPBar.picture). Tout est en parts de la carte : elle grandit et se retourne
-- d'un bloc. Pas de init/start : une boîte à outils.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BonusData = require(ReplicatedStorage.Shared.BonusData)
local CardArt = require(ReplicatedStorage.Shared.CardArt)
local Cartoon = require(script.Parent.Cartoon)
local Flipbook = require(script.Parent.Flipbook)
local Texts = require(ReplicatedStorage.Shared.Texts)
local XPBar = require(script.Parent.XPBar)

local CardFace = {}

CardFace.RATIO = 0.72 -- largeur / hauteur

type Sprite = { number }
export type Look = {
	rim: Cartoon.Pair, -- cadre
	ribbon: Cartoon.Pair, -- ruban du nom et étiquette
	scene: Cartoon.Pair, -- fond du dessin
	panel: Cartoon.Pair, -- fond du texte
	light: Cartoon.Pair, -- halo, rayons, étincelles
	side: Sprite, -- les deux moitiés de la crête, en haut de la carte
	sideTurn: number, -- ouverture de la crête, en degrés
	aura: "Wind" | "Ice" | "Storm" | "Fire", -- effets autour de la carte posée (CardReveal)
	bit: Sprite, -- ce qui vole dans la fenêtre du dessin
	falls: boolean,
	bits: number,
	emblem: Sprite?, -- en haut, au milieu
	fire: Cartoon.Pair?,
}

local function pair(light: string, dark: string): Cartoon.Pair
	return { Color3.fromHex(light), Color3.fromHex(dark) }
end

-- Mêmes couleurs de rareté que la boutique (Controllers/Shop).
local LOOKS: { [BonusData.Rarity]: Look } = {
	Common = {
		rim = pair("a6f58c", "2fae3a"),
		ribbon = Cartoon.GREEN,
		scene = pair("2f9a5c", "0f3b34"),
		panel = pair("23463f", "152b2c"),
		light = pair("e9ffc9", "7fe86a"),
		side = XPBar.LAUREL,
		sideTurn = 8,
		aura = "Wind",
		bit = XPBar.LEAF,
		falls = true,
		bits = 5,
	},
	Rare = {
		rim = pair("a5e6ff", "2a7de0"),
		ribbon = Cartoon.BLUE,
		scene = pair("2f7be0", "122a68"),
		panel = pair("24407c", "15234e"),
		light = pair("ffffff", "7fd6ff"),
		side = XPBar.CRYSTAL,
		sideTurn = 0,
		aura = "Ice",
		bit = XPBar.BUBBLE,
		falls = false,
		bits = 7,
	},
	Epic = {
		rim = pair("e6bdff", "8a3ff0"),
		ribbon = Cartoon.VIOLET,
		scene = pair("8a3fe6", "2c0f62"),
		panel = pair("44287e", "271450"),
		light = pair("ffe3ff", "d58cff"),
		side = XPBar.SWIRL,
		sideTurn = 4,
		aura = "Storm",
		bit = XPBar.STAR,
		falls = false,
		bits = 9,
		emblem = XPBar.GEM,
	},
	Legendary = {
		rim = pair("ffea7a", "ff9d1f"),
		ribbon = pair("ffc23d", "ff7a1f"),
		scene = pair("e8701c", "571a1c"),
		panel = pair("6a2f22", "3a1620"),
		light = pair("fffbd6", "ffd23d"),
		side = XPBar.FEATHERS,
		sideTurn = 12,
		aura = "Fire",
		bit = XPBar.FEATHER,
		falls = true,
		bits = 8,
		emblem = XPBar.CROWN,
		fire = pair("ffe14d", "ff4a1f"),
	},
}
CardFace.LOOKS = LOOKS

export type Face = {
	card: TextButton, -- la carte entière (CardReveal la déplace et la retourne)
	scale: UIScale, -- zoom de l'apparition
	front: Frame, -- tout sauf le dos
	back: Frame,
	ornaments: Frame,
	hinges: { Frame }, -- côté droit puis gauche : tournent autour de leur attache
	emblem: ImageLabel?,
	glow: ImageLabel,
	art: ImageLabel,
	bits: { ImageLabel },
	fire: ImageLabel?,
	shine: Frame?, -- reflet, découpé par la carte (pas sur téléphone)
	backGlow: ImageLabel,
	look: Look,
}

local function box(parent: Instance, name: string, x: number, y: number, w: number, h: number, z: number): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Position = UDim2.fromScale(x, y)
	f.Size = UDim2.fromScale(w, h)
	f.BackgroundTransparency = 1
	f.BorderSizePixel = 0
	f.ZIndex = z
	f.Parent = parent
	return f
end

local function paint(f: Frame, colors: Cartoon.Pair, radius: number, ink: number, relief: boolean?)
	f.BackgroundTransparency = 0
	Cartoon.paint(f, colors, relief)
	Cartoon.corner(f, UDim.new(radius, 0))
	if ink > 0 then
		Cartoon.outline(f, ink)
	end
end

-- Cadre dont les coins arrondis découpent vraiment ce qu'il contient.
local function clip(parent: Instance, name: string, x: number, y: number, w: number, h: number, z: number): CanvasGroup
	local group = Instance.new("CanvasGroup")
	group.Name = name
	group.AnchorPoint = Vector2.new(0.5, 0.5)
	group.Position = UDim2.fromScale(x, y)
	group.Size = UDim2.fromScale(w, h)
	group.BackgroundTransparency = 1
	group.BorderSizePixel = 0
	group.ZIndex = z
	group.Parent = parent
	return group
end

-- Dessin de la planche, de côté `size` × la largeur du parent.
local function picture(
	parent: Instance,
	sprite: Sprite,
	x: number,
	y: number,
	size: number,
	z: number,
	colors: Cartoon.Pair,
	flip: boolean?
): ImageLabel
	local image = XPBar.picture(parent, sprite, Vector2.zero, 0, z, colors, flip)
	image.Position = UDim2.fromScale(x, y)
	image.Size = UDim2.fromScale(size, size)
	image.SizeConstraint = Enum.SizeConstraint.RelativeXX
	return image
end
CardFace.picture = picture

-- Moitié de la crête : posée derrière l'étiquette, elle s'ouvre vers le haut sans dépasser les bords de la carte.
local function hinge(face: Frame, look: Look, side: number): Frame
	local size = 0.4
	local holder = box(face, "Side", 0.5 + side * 0.1, 0.035, size * 2, size * 2, 1)
	holder.SizeConstraint = Enum.SizeConstraint.RelativeXX
	holder.Rotation = side * look.sideTurn
	-- Attache du dessin (0,1 ; 0,72 de sa case, XPBar) posée au milieu de la charnière, qui fait deux cases de côté.
	picture(holder, look.side, 0.5 + side * 0.2, 0.5 - 0.11, 0.5, 1, look.rim, side < 0)
	return holder
end

-- note : ligne du bas (cumul, jokers pleins). lite : téléphone, sans reflet.
function CardFace.new(bonus: BonusData.Bonus, note: string?, lite: boolean): Face
	local look = LOOKS[bonus.rarity]
	local ink = math.clamp(workspace.CurrentCamera.ViewportSize.Y / 250, 1.5, 4)

	local card = Instance.new("TextButton")
	card.Name = "Card"
	card.AnchorPoint = Vector2.new(0.5, 0.5)
	card.Position = UDim2.fromScale(0.5, 0.5)
	card.Size = UDim2.fromScale(1, 1)
	card.Text = ""
	card.Modal = true -- libère la souris tant que les cartes sont là (caméra libre au clic droit, première personne)
	card.AutoButtonColor = false
	card.BackgroundTransparency = 1
	local scale = Instance.new("UIScale")
	scale.Parent = card

	local front = box(card, "Front", 0.5, 0.5, 1, 1, 1)
	local ornaments = box(front, "Ornaments", 0.5, 0.5, 1, 1, 1)
	local hinges = { hinge(ornaments, look, 1), hinge(ornaments, look, -1) }

	local body = box(front, "Body", 0.5, 0.5, 1, 1, 2)
	paint(body, look.rim, 0.09, ink, true)
	local inside = box(body, "Inside", 0.5, 0.488, 0.915, 0.925, 1)
	paint(inside, look.panel, 0.07, ink * 0.7)

	-- Fenêtre du dessin : décor de la couleur du rang, énergie, halo, dessin, particules, feu.
	local scene = clip(body, "Scene", 0.5, 0.29, 0.915, 0.53, 2)
	Cartoon.corner(scene, UDim.new(0.09, 0))
	local decor = box(scene, "Decor", 0.5, 0.5, 1, 1, 0) -- à part : un dégradé sur le groupe teinterait le dessin
	paint(decor, look.scene, 0, 0)
	Flipbook.play(scene, "Wind", 0.5, 0.45, 1.35, 1, look.light, 12, true).ImageTransparency = 0.55 -- énergie vivante
	local glow = picture(scene, XPBar.GLOW, 0.5, 0.45, 1.15, 2, look.light)
	glow.ImageTransparency = 0.6
	local bits = {}
	for _ = 1, look.bits do
		table.insert(bits, picture(scene, look.bit, 0.5, 1.3, 0.1, 3, look.light))
	end
	local fire: ImageLabel? = nil
	if look.fire then
		local flames = XPBar.fire(scene, look.fire)
		flames.AnchorPoint = Vector2.new(0.5, 1)
		flames.Position = UDim2.fromScale(0.5, 1)
		flames.Size = UDim2.fromScale(1.15, 0.5)
		flames.ZIndex = 3
		fire = flames
	end
	local art = Instance.new("ImageLabel")
	art.Name = "Art"
	art.AnchorPoint = Vector2.new(0.5, 0.5)
	art.Position = UDim2.fromScale(0.5, 0.47)
	art.Size = UDim2.fromScale(1, 0.86)
	art.BackgroundTransparency = 1
	art.Image = CardArt[bonus.id] or ""
	art.ScaleType = Enum.ScaleType.Fit
	art.ZIndex = 4
	art.Parent = scene

	-- Ruban du nom, un peu plus large que la carte.
	local ribbon = box(body, "Ribbon", 0.5, 0.575, 1.06, 0.125, 4)
	paint(ribbon, look.ribbon, 0.28, ink, true)
	local name = Cartoon.label(ribbon, "BonusName", bonus.name, 44, nil, ink * 0.7)
	name.AnchorPoint = Vector2.new(0.5, 0.5)
	name.Position = UDim2.fromScale(0.5, 0.43)
	name.Size = UDim2.fromScale(0.92, 0.68)

	local description =
		Cartoon.label(body, "Description", bonus.description, 28, Color3.new(1, 1, 1):Lerp(look.light[1], 0.35), 0)
	description.TextWrapped = true
	description.AnchorPoint = Vector2.new(0.5, 0.5)
	description.ZIndex = 3
	description.Position = UDim2.fromScale(0.5, if note then 0.74 else 0.785)
	description.Size = UDim2.fromScale(0.8, if note then 0.17 else 0.22)

	if note then
		local pill = box(body, "Owned", 0.5, 0.88, 0.7, 0.075, 3)
		paint(pill, { Color3.fromHex("120a26"), Color3.fromHex("120a26") }, 0.5, 0)
		pill.BackgroundTransparency = 0.35
		local text = Cartoon.label(pill, "Text", note, 20, look.light[1], 0)
		text.AnchorPoint = Vector2.new(0.5, 0.5)
		text.Position = UDim2.fromScale(0.5, 0.5)
		text.Size = UDim2.fromScale(0.86, 0.74)
	end

	-- Reflet, découpé par la carte.
	local shine: Frame? = nil
	if not lite then
		local gloss = clip(body, "Gloss", 0.5, 0.5, 1, 1, 6)
		Cartoon.corner(gloss, UDim.new(0.09, 0))
		local band = box(gloss, "Shine", -0.4, 0.5, 0.26, 1.6, 1)
		band.BackgroundTransparency = 0
		band.BackgroundColor3 = Color3.new(1, 1, 1)
		band.Rotation = 18
		local fade = Instance.new("UIGradient")
		fade.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.5, 0.5),
			NumberSequenceKeypoint.new(1, 1),
		})
		fade.Parent = band
		shine = band
	end

	local emblem: ImageLabel? = nil
	if look.emblem then
		emblem = picture(front, look.emblem, 0.5, -0.08, 0.27, 3, look.rim)
	end
	local tag = box(front, "Rarity", 0.5, 0.03, 0.62, 0.085, 4)
	tag.Rotation = -3
	paint(tag, Cartoon.WHITE, 0.4, ink * 0.8, true)
	local rarity = Cartoon.label(tag, "Text", Cartoon.upper(Texts.Rarity[bonus.rarity]), 26, look.scene[2], 0)
	rarity.AnchorPoint = Vector2.new(0.5, 0.5)
	rarity.Position = UDim2.fromScale(0.5, 0.42)
	rarity.Size = UDim2.fromScale(0.86, 0.68)

	-- Dos : le même pour toutes (la surprise reste entière), violet du jeu.
	local back = box(card, "Back", 0.5, 0.5, 1, 1, 5)
	back.Visible = false
	paint(back, Cartoon.VIOLET, 0.09, ink, true)
	local lining = box(back, "Lining", 0.5, 0.488, 0.89, 0.91, 1)
	paint(lining, Cartoon.WINDOW, 0.07, ink * 0.7)
	local backGlow = picture(back, XPBar.GLOW, 0.5, 0.49, 1, 2, Cartoon.VIOLET)
	backGlow.ImageTransparency = 0.35
	picture(back, XPBar.COIN, 0.5, 0.49, 0.5, 3, Cartoon.VIOLET)
	for _, corner in { Vector2.new(0.17, 0.12), Vector2.new(0.83, 0.86) } do
		picture(back, XPBar.STAR, corner.X, corner.Y, 0.14, 3, Cartoon.VIOLET)
	end

	return {
		card = card,
		scale = scale,
		front = front,
		back = back,
		ornaments = ornaments,
		hinges = hinges,
		emblem = emblem,
		glow = glow,
		art = art,
		bits = bits,
		fire = fire,
		shine = shine,
		backGlow = backGlow,
		look = look,
	}
end

return CardFace
