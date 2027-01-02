--!strict
-- Ouverture d'un coffre (issue #172) : affichage seulement. Le serveur a déjà tiré et enregistré l'objet, on le révèle.
--   ChestOpening.play({ chest = "Epic", item = Catalog.byId.FrostAura, done = function() end })
-- S'achètent : Common, Rare, Epic (pièces) et Legendary (Robux), voir Sold. Le coffre mythique (l'Éclipse) ne s'achète pas : on
-- ne le voit que si le coffre évolue. L'évolution en légendaire et en mythique a chacune sa scène.
-- Lancé par le message ChestOpened du serveur (start), pas par Controllers/Shop : il est chargé ici, les deux se chargeraient
-- en rond. Un mythique gagné par un autre joueur est annoncé dans le tchat (MythicFound).
-- Deux ouvertures demandées à la fois : la deuxième attend la fin de la première.
-- Le joueur frappe le coffre CINQ FOIS (TAPS). N'importe quel coffre peut donner un légendaire : c'est pendant ces appuis
-- qu'on le découvre.
-- - RARETÉ : la lumière part du vert et monte d'une couleur (bleu, violet, or, rouge) sur certains appuis, tirés au hasard, jusqu'à
--   celle de l'objet (Shared/Util/ChestClimb). Quand elle dépasse le coffre acheté, il éclate et devient le coffre de cette rareté.
--   Violet → or : le soleil se lève derrière lui, une colonne de lumière tombe, il renaît sous une pluie de plumes.
--   Or → mythique : la lune passe devant ce soleil, tout s'éteint, puis l'or explose et le coffre noir apparaît.
--   Au cinquième appui il s'ouvre, d'autant plus fort que l'objet est rare. À partir d'épique, tout s'éteint juste avant.
-- - CATÉGORIE : la façon dont la carte sort (EXITS). Traînée : elle file d'un bord à l'autre ; aura : elle s'élève dans
--   sa lumière ; figure : double salto ; emote : elle rebondit.
-- Ensuite un appui pose la carte, le suivant ferme. Appuyer vite marche : les appuis en avance attendent leur tour.
-- Tout est calculé à partir du temps (draw(t)) et de l'heure des appuis, sans Tween : passer une étape = avancer l'horloge.
-- Sons (Config.Sounds.Chest) : notés à l'avance avec leur heure (cue), joués quand l'horloge y arrive.
-- Textes (« TAP ! », rareté, nom de l'objet) : ils brillent et ondulent, plus fort avec la rareté (SHINES, ShinyText).
-- Images : art/coffres (coffres.py puis images.py). Lumiere_* est blanche, teintée ici à la couleur du moment.

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TextChatService = game:GetService("TextChatService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Cartoon = require(script.Parent.Cartoon)
local Catalog = require(ReplicatedStorage.Shared.Catalog)
local ChestClimb = require(ReplicatedStorage.Shared.Util.ChestClimb)
local Freeze = require(script.Parent.Freeze)
local Images = require(script.Parent.Images)
local ItemFilms = require(script.Parent.ItemFilms)
local Net = require(ReplicatedStorage.Shared.Net)
local ShinyText = require(script.Parent.ShinyText)
local Shop = require(script.Parent.Shop)
local Sounds = require(script.Parent.Sounds)
local Texts = require(ReplicatedStorage.Shared.Texts)

local ChestOpening = {
	Place = "Hub",
	-- Le coffre au sommet du parcours (Controllers/SkyChest) s'ouvre dans le décor : vrai s'il prend l'ouverture reçue.
	takeOver = nil :: ((Opening) -> boolean)?,
}

export type Sold = "Common" | "Rare" | "Epic" | "Legendary" -- les coffres qu'on peut acheter
export type Opening = { chest: Sold, item: Catalog.Item, done: (() -> ())?, opened: boolean? } -- opened : déjà ouvert ailleurs, la carte jaillit tout de suite
type Look = { chest: string, light: string, size: number, base: number }

-- Images d'art/coffres, publiées au nom du groupe.
-- size : largeur de l'image, en parts de la scène ; base : hauteur du pied du coffre dans l'image.
local LOOKS: { Look } = {
	{
		chest = "rbxassetid://81484431768313",
		light = "rbxassetid://71625019290706",
		size = 0.72,
		base = 0.93,
	},
	{
		chest = "rbxassetid://107616201784237",
		light = "rbxassetid://134567926849434",
		size = 0.74,
		base = 0.93,
	},
	{
		chest = "rbxassetid://125955150527235",
		light = "rbxassetid://120443925894764",
		size = 0.85,
		base = 0.935,
	},
	{
		chest = "rbxassetid://91444296234781",
		light = "rbxassetid://84039757429623",
		size = 1,
		base = 0.885,
	},
	{ -- mythique : il flotte, son pied est la pointe de sa quille
		chest = "rbxassetid://132778033774006",
		light = "rbxassetid://95428653525297",
		size = 1.08,
		base = 0.8,
	},
}
local LONGEST_WAIT = 10 -- s : au-delà, l'ouverture part quand même (Controllers/Images redemande ce qui manque)
local CORONA = "rbxassetid://140319658232366" -- couronne du soleil, blanche, teintée ici
local CELL = 512 -- quatre poses par image : fermé, entrouvert, à moitié, ouvert
local GLOW = "rbxasset://textures/particles/explosion01_implosion_main.dds" -- tache de lumière douce
local STAR = "rbxasset://textures/particles/sparkles_main.dds"
local WHITE = Color3.new(1, 1, 1)
local BLACK = Color3.fromHex("05020a")
local IVORY = Color3.fromHex("fff3d6")
local DUST = Color3.fromHex("8f86b8") -- avant le premier appui, et la poussière de l'atterrissage
local SUNLIGHT = Color3.fromHex("ffe08a")
local LIGHTS = {
	Color3.fromHex("6dff62"),
	Color3.fromHex("45b4ff"),
	Color3.fromHex("bb5cff"),
	Color3.fromHex("ffbe32"),
	Color3.fromHex("ff3034"),
}
-- Couleurs qui coulent dans les textes, vague et tremblement des lettres : un par rang.
local SHINES: { ShinyText.Look } = {
	{ colors = { LIGHTS[1], Color3.fromHex("d4ff7d"), Color3.fromHex("3fe6a4") }, wave = 0.03, shake = 0 },
	{ colors = { LIGHTS[2], Color3.fromHex("c8fbff"), Color3.fromHex("8fb0ff") }, wave = 0.05, shake = 0 },
	{ colors = { LIGHTS[3], Color3.fromHex("ffa8f0"), Color3.fromHex("b0a8ff") }, wave = 0.07, shake = 0 },
	{ colors = { LIGHTS[4], Color3.fromHex("fff4b0"), Color3.fromHex("ff9326") }, wave = 0.09, shake = 0 },
	{
		colors = { Color3.fromHex("ff5c4a"), Color3.fromHex("ffe6d6"), Color3.fromHex("ff4d7c") },
		wave = 0.05,
		shake = 5,
	},
}

-- Réglages, un par rang (commun → mythique). Durées en secondes, tailles en parts de la scène (carré au centre).
local TAPS = ChestClimb.TAPS -- appuis pour ouvrir
local LAND = 0.45 -- le coffre touche le sol
local SQUEEZE = 0.16 -- le coffre se tasse juste avant de changer
-- Attente avant l'échange des coffres, selon celui qui arrive : bref, sauf l'or (lever du soleil) et l'éclipse.
local SWAP = { 0, SQUEEZE, SQUEEZE, 1.05, 2.5 }
local AFTER = { 0.38, 0.5, 0.5, 0.6, 1.1 } -- temps laissé au nouveau coffre quand le cinquième appui l'a fait venir
local HOLD = { 0.1, 0.2, 0.35, 0.65, 0.75 } -- souffle retenu avant l'ouverture
local FLASH = { 0.1, 0.2, 0.32, 0.5, 0.5 } -- force de l'éclair d'ouverture (un seul, jamais de clignotement)
local BURST = { 10, 16, 24, 32, 36 } -- étincelles de l'ouverture
local BEAMS = { 3, 5, 7, 9, 11 } -- rayons qui montent du coffre
local OPENS: { Sounds.Name } = { "ChestOpen1", "ChestOpen2", "ChestOpen3", "ChestOpen4", "ChestOpen5" }
local SCALE = { 0, 2, 4, 7, 9, 12, 14, 16, 19 } -- note de l'appui, en demi-tons : monte avec les appuis et la rareté
local HUSH = 0.7 -- durée du son du souffle retenu, qui finit pile à l'ouverture
local NEVER = 1e6 -- moment pas encore connu (il dépend du cinquième appui)
local SHARDS = { -- éclats de l'ancien coffre quand il se transforme
	{ Color3.fromHex("9a6233"), Color3.fromHex("5c3a1c"), Color3.fromHex("5a616c") },
	{ Color3.fromHex("1f5fb0"), Color3.fromHex("c3ccda"), Color3.fromHex("14407e") },
	{ Color3.fromHex("4b2a92"), Color3.fromHex("8a80b0"), Color3.fromHex("a653f5") },
	{ Color3.fromHex("f2a92b"), Color3.fromHex("fff0c8"), Color3.fromHex("b8690f") },
}
local RING = Vector2.new(0.05, 0.06) -- de la place du soleil au centre de l'anneau du coffre mythique
-- Sol, bouche du coffre, place de la carte, place du soleil.
local GROUND, MOUTH, HOME, SUN = 0.88, Vector2.new(0.5, 0.6), Vector2.new(0.5, 0.42), Vector2.new(0.5, 0.46)

ChestOpening.LIGHTS, ChestOpening.SHINES = LIGHTS, SHINES -- pour Controllers/SkyChest

local function part(t: number, from: number, to: number): number
	return math.clamp((t - from) / (to - from), 0, 1)
end

local function ease(u: number, style: Enum.EasingStyle, direction: Enum.EasingDirection?): number
	return TweenService:GetValue(u, style, direction or Enum.EasingDirection.Out)
end

-- Rebond amorti : 0 au départ, écrase puis étire, s'éteint en une demi-seconde.
local function spring(age: number): number
	return if age < 0 then 0 else math.exp(-age * 8) * math.sin(age * 26)
end

-- Sortie de la carte selon la catégorie : u de 0 à 1 → position, taille, rotation (degrés), écrasement.
local BOUNCES = { MOUTH, Vector2.new(0.2, 0.52), Vector2.new(0.8, 0.48), HOME } -- rebonds d'une emote
type Exit = { time: number, path: (u: number) -> (Vector2, number, number, number) }
local EXITS: { [Catalog.Category]: Exit } = {
	Trails = { -- file à gauche, traverse l'écran, revient se poser
		time = 0.95,
		path = function(u: number): (Vector2, number, number, number)
			local left, right = Vector2.new(-0.25, 0.3), Vector2.new(1.25, 0.24)
			if u < 0.28 then
				return MOUTH:Lerp(left, ease(u / 0.28, Enum.EasingStyle.Quad)), 0.2 + u, -24, 0
			elseif u < 0.6 then
				return left:Lerp(right, ease(part(u, 0.28, 0.6), Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)),
					0.6,
					14,
					-0.12
			end
			local v = ease(part(u, 0.6, 1), Enum.EasingStyle.Back)
			return right:Lerp(HOME, v), 0.6 + 0.4 * v, 14 * (1 - v), 0
		end,
	},
	Auras = { -- s'élève lentement dans sa lumière
		time = 1.2,
		path = function(u: number): (Vector2, number, number, number)
			local v = ease(u, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
			return MOUTH:Lerp(HOME, v), 0.15 + 0.85 * v, math.sin(u * 9) * 5 * (1 - u), 0
		end,
	},
	Figures = { -- double salto
		time = 0.95,
		path = function(u: number): (Vector2, number, number, number)
			local p = MOUTH:Lerp(HOME, u) - Vector2.new(0, 1.1 * u * (1 - u))
			return p, 0.2 + 0.8 * u, 720 * ease(u, Enum.EasingStyle.Sine), 0
		end,
	},
	Emotes = { -- trois rebonds joyeux
		time = 1.3,
		path = function(u: number): (Vector2, number, number, number)
			local hop = math.min(math.floor(u * 3), 2)
			local v = u * 3 - hop
			local p = BOUNCES[hop + 1]:Lerp(BOUNCES[hop + 2], v) - Vector2.new(0, 0.9 * v * (1 - v))
			return p,
				0.2 + 0.8 * math.min(u * 1.6, 1),
				(if hop == 1 then 16 else -16) * math.sin(v * math.pi),
				0.1 * math.cos(v * math.pi * 2) * (1 - u)
		end,
	},
}

local function box(parent: Instance, name: string, z: number): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.BackgroundTransparency = 1
	f.BorderSizePixel = 0
	f.ZIndex = z
	f.Parent = parent
	return f
end

local function picture(parent: Instance, name: string, image: string, z: number): ImageLabel
	local i = Instance.new("ImageLabel")
	i.Name = name
	i.Image = image
	i.AnchorPoint = Vector2.new(0.5, 0.5)
	i.BackgroundTransparency = 1
	i.ZIndex = z
	i.Parent = parent
	return i
end

-- Rayon qui part du centre d'un bras et s'efface vers son bout : tourner le bras le fait tourner autour de ce point.
local function beam(parent: Instance, width: number, z: number): (Frame, Frame)
	local arm = box(parent, "Beam", z)
	local light = box(arm, "Light", z)
	light.AnchorPoint = Vector2.new(0.5, 0)
	light.Position = UDim2.fromScale(0.5, 0)
	light.Size = UDim2.fromScale(width, 0.5)
	light.BackgroundTransparency = 0
	local fade = Instance.new("UIGradient")
	fade.Rotation = 90
	fade.Transparency = NumberSequence.new(1, 0.35)
	fade.Parent = light
	return arm, light
end

-- Carte de l'objet, comme dans la boutique mais sans prix.
local function itemCard(parent: Instance, item: Catalog.Item, pair: Cartoon.Pair): (Frame, UIScale, TextLabel)
	local card = box(parent, "Card", 12)
	card.BackgroundTransparency = 0
	Cartoon.paint(card, pair, true)
	Cartoon.corner(card, UDim.new(0.08, 0))
	Cartoon.outline(card, 5)
	local art = box(card, "Art", 1)
	art.BackgroundTransparency = 0
	art.Position, art.Size = UDim2.fromScale(0.5, 0.38), UDim2.fromScale(0.88, 0.62)
	Cartoon.paint(art, Cartoon.WINDOW)
	Cartoon.corner(art, UDim.new(0.07, 0))
	Cartoon.outline(art, 3)
	local ring = box(art, "Ring", 1)
	ring.SizeConstraint = Enum.SizeConstraint.RelativeYY
	ring.Position, ring.Size = UDim2.fromScale(0.5, 0.5), UDim2.fromScale(0.5, 0.5)
	Cartoon.corner(ring, UDim.new(0.5, 0))
	Cartoon.outline(ring, 4, pair[1])
	local film = ItemFilms.show(art, item.id, UDim.new(0.07, 0))
	if film then -- par-dessus l'anneau, qui ne se voit que tant qu'il n'est pas chargé
		film.ZIndex = 2
	end
	local name = Cartoon.label(card, "Name", Cartoon.upper(item.name), 40, nil, 3)
	name.Position, name.Size = UDim2.fromScale(0.06, 0.74), UDim2.fromScale(0.88, 0.16)
	local scale = Instance.new("UIScale")
	scale.Parent = card
	return card, scale, name
end

local current: ScreenGui? = nil -- ouverture à l'écran
local line: { Opening } = {} -- celles qui attendent

type Cue = { at: number, name: Sounds.Name, speed: number }

function ChestOpening.play(opening: Opening): (((number) -> ())?, ((number) -> number)?, { Cue }?)
	if current and current.Parent then
		table.insert(line, opening)
		return nil, nil, nil
	end
	local player = game:GetService("Players").LocalPlayer
	local item = opening.item
	local rank = table.find(Catalog.rarities, item.rarity) or 1
	local bought = table.find(Catalog.rarities, opening.chest :: Catalog.Rarity) or 1
	local exit = EXITS[item.category] or EXITS["Auras" :: Catalog.Category] -- nouvelle catégorie pas encore prévue ici
	local rng = Random.new()
	local levels = ChestClimb.levels(rank, function()
		return rng:NextNumber()
	end)
	local taps: { number } = {} -- heure de chaque appui
	-- Fixés au cinquième appui : souffle retenu, ouverture, carte qui jaillit, carte posée, plus rien à attendre.
	local hold, openAt, cardAt, setAt, rest = NEVER, NEVER, NEVER, NEVER, NEVER
	local cues: { Cue } = {} -- sons à venir
	local function cue(at: number, name: Sounds.Name, speed: number?)
		table.insert(cues, { at = at, name = name, speed = speed or 1 })
	end
	cue(LAND, "ChestLand")
	local dawn, dusk = NEVER, NEVER -- appui qui fait lever le soleil (or), appui qui l'éclipse (mythique)
	local function skinAt(tap: number): number -- rang du coffre après cet appui : jamais moins que celui acheté
		return math.max(bought, levels[tap] or 0)
	end

	local gui = Instance.new("ScreenGui")
	gui.Name = "ChestOpening"
	gui.IgnoreGuiInset = true
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 40 -- au-dessus de la boutique
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

	local veil = Instance.new("TextButton") -- assombrit le jeu et prend tous les touchers
	veil.Name = "Veil"
	veil.Text = ""
	veil.AutoButtonColor = false
	veil.Modal = true
	veil.BorderSizePixel = 0
	veil.BackgroundTransparency = 1
	veil.Size = UDim2.fromScale(1, 1)
	-- Manette : la croix ne quitte pas le voile, sans cadre de sélection autour de l'écran.
	veil.NextSelectionUp, veil.NextSelectionDown, veil.NextSelectionLeft, veil.NextSelectionRight =
		veil, veil, veil, veil
	veil.SelectionImageObject = box(veil, "NoFrame", 1)
	veil.Parent = gui

	local stage = box(gui, "Stage", 2)
	stage.Size = UDim2.fromScale(1, 1)
	Instance.new("UIAspectRatioConstraint").Parent = stage

	-- Derrière : halo et grande roue de rayons (à partir de rare).
	local halo = picture(stage, "Halo", GLOW, 1)
	local wheel = box(stage, "Wheel", 2)
	for i = 1, if rank > 1 then 6 + rank * 2 else 0 do
		local arm, light = beam(wheel, if i % 2 == 0 then 0.05 else 0.09, 2)
		arm.Size, arm.Position = UDim2.fromScale(1, 1), UDim2.fromScale(0.5, 0.5)
		arm.Rotation = i * 360 / (6 + rank * 2)
		light.BackgroundColor3 = LIGHTS[rank]:Lerp(WHITE, 0.25)
	end

	-- Le soleil de l'or et la lune qui l'éclipse, derrière le coffre ; la colonne de lumière qui tombe sur lui.
	local corona = picture(stage, "Corona", CORONA, 2)
	local sun, moon = box(stage, "Sun", 2), box(stage, "Moon", 2)
	for _, disc in { sun, moon } do
		disc.BackgroundTransparency = 0
		Cartoon.corner(disc, UDim.new(0.5, 0))
	end
	moon.BackgroundColor3 = BLACK
	local pillars: { Frame } = {}
	for i = 1, if rank >= 4 then 2 else 0 do
		local arm, ray = beam(stage, 1, 3)
		ray.BackgroundColor3 = if i == 1 then LIGHTS[4] else IVORY
		local fade = ray:FindFirstChildOfClass("UIGradient") :: UIGradient
		fade.Transparency = NumberSequence.new({ -- pleine depuis le ciel, fondue au sol
			NumberSequenceKeypoint.new(0, 0.5),
			NumberSequenceKeypoint.new(0.75, 0.4),
			NumberSequenceKeypoint.new(1, 1),
		})
		pillars[i] = arm
	end

	-- Le coffre acheté et ceux qu'il peut devenir. Chacun : deux images superposées (coffre, lumière) sur la même pose.
	type Skin = { holder: Frame, body: ImageLabel, light: ImageLabel, look: Look }
	local skins: { [number]: Skin } = {}
	for level = bought, math.max(bought, rank) do
		local look = LOOKS[level]
		local holder = box(stage, "Chest", 4)
		holder.AnchorPoint = Vector2.new(0.5, look.base)
		local skin = {
			holder = holder,
			body = picture(holder, "Body", look.chest, 1),
			light = picture(holder, "Light", look.light, 2),
			look = look,
		}
		for _, image in { skin.body, skin.light } do
			image.Position, image.Size = UDim2.fromScale(0.5, 0.5), UDim2.fromScale(1, 1)
			image.ImageRectSize = Vector2.new(CELL, CELL)
		end
		skins[level] = skin
	end

	-- Rayons qui montent de la bouche du coffre, devant le couvercle ouvert ; une tache claire cache leur départ.
	local fan: { Frame } = {}
	for i = 1, BEAMS[rank] do
		local arm, ray = beam(stage, 1, 5)
		arm.Rotation = (i - (BEAMS[rank] + 1) / 2) * 62 / BEAMS[rank]
		ray.BackgroundColor3 = LIGHTS[rank]:Lerp(WHITE, if i % 2 == 0 then 0.55 else 0.15)
		fan[i] = arm
	end
	local core = picture(stage, "Core", GLOW, 6)

	-- Ondes : une par appui, puis celles de l'ouverture et de la carte qui se pose.
	type Wave = { frame: Frame, stroke: UIStroke, birth: number, reach: number }
	local waves: { Wave } = {}
	local function wave(birth: number, color: Color3, reach: number, thickness: number, at: Vector2)
		local frame = box(stage, "Wave", 3)
		frame.Position = UDim2.fromScale(at.X, at.Y)
		Cartoon.corner(frame, UDim.new(0.5, 0))
		table.insert(
			waves,
			{ frame = frame, stroke = Cartoon.outline(frame, thickness, color), birth = birth, reach = reach }
		)
	end

	-- Grains de lumière. Chaque lot a sa façon de bouger : move(grain, âge de 0 à 1) → position, taille.
	type Grain = { image: ImageLabel, a: number, b: number, c: number }
	type Swarm = {
		grains: { Grain },
		birth: number,
		life: number,
		loop: boolean,
		move: (Grain, number) -> (Vector2, number),
	}
	local swarms: { Swarm } = {}
	local function swarm(
		count: number,
		image: string,
		z: number,
		colors: { Color3 },
		birth: number,
		life: number,
		loop: boolean,
		move: (Grain, number) -> (Vector2, number)
	)
		local grains = {}
		for i = 1, count do
			local grain = picture(stage, "Grain", image, z)
			grain.ImageColor3 = colors[(i - 1) % #colors + 1]
			if image == "" then -- éclat du coffre : un morceau de couleur pleine
				grain.BackgroundColor3, grain.BackgroundTransparency = grain.ImageColor3, 0
			end
			grain.Visible = false
			grains[i] =
				{ image = grain, a = (i - rng:NextNumber()) / count, b = rng:NextNumber(), c = rng:NextNumber() }
		end
		table.insert(swarms, { grains = grains, birth = birth, life = life, loop = loop, move = move })
	end
	-- Gerbe qui jaillit d'un point vers le haut puis retombe.
	local function spray(reach: number, size: number): (Grain, number) -> (Vector2, number)
		return function(g, u)
			local angle = math.rad(-90 + (g.a - 0.5) * 210)
			local out = reach * (0.45 + 0.55 * g.b) * ease(u, Enum.EasingStyle.Quart)
			return MOUTH + Vector2.new(math.cos(angle) * out, math.sin(angle) * out + 0.35 * u * u),
				size * (0.5 + g.c) * (1 - u * u)
		end
	end

	local floor = Vector2.new(0.5, GROUND)
	swarm(8, GLOW, 3, { DUST }, LAND, 0.55, false, function(g, u) -- poussière de l'atterrissage
		return floor + Vector2.new((g.a - 0.5) * (0.5 + 0.7 * ease(u, Enum.EasingStyle.Quart)), -0.05 * g.b * u),
			0.2 * (1 - 0.6 * u)
	end)
	-- Le nom de la rareté, lettre par lettre.
	local rarity = Texts.ShopRarities[item.rarity]
	local title = ShinyText.word(stage, "Title", rarity .. Texts.TitleMark, 14)
	title.frame.Position, title.frame.Rotation = UDim2.fromScale(0.5, 0.1), -3
	local titleSize = (0.5 + 0.09 * rank) * math.min(0.17, 1 / ShinyText.ratio(title)) -- hauteur des lettres, en part de la scène
	-- Effets de l'ouverture, connus au cinquième appui.
	local function burst()
		local color = LIGHTS[rank]
		cue(openAt, OPENS[rank])
		cue(setAt, "ChestCard")
		if rank >= 3 then -- la lumière est aspirée dans le coffre avant d'exploser
			cue(openAt - HUSH, "ChestHush")
			swarm(14, GLOW, 7, { color, WHITE }, hold - 0.1, HOLD[rank] + 0.1, false, function(g, u)
				local angle, far =
					g.a * math.pi * 2, 0.85 * (1 - ease(u, Enum.EasingStyle.Quad, Enum.EasingDirection.In))
				return MOUTH + Vector2.new(math.cos(angle), math.sin(angle)) * far, 0.05 + 0.05 * g.b
			end)
		end
		for i = 1, math.max(1, rank - 1) do
			wave(openAt + (i - 1) * 0.12, if i == 2 then WHITE else color, 0.9 + 0.3 * rank, 6 + 2 * rank, MOUTH)
		end
		local sparks = { color, WHITE, color:Lerp(WHITE, 0.5) }
		swarm(
			BURST[rank],
			STAR,
			11,
			sparks,
			openAt,
			0.8 + 0.12 * rank,
			false,
			spray(0.5 + 0.13 * rank, 0.06 + 0.012 * rank)
		)
		wave(setAt, color, 0.9 + 0.1 * rank, 6, HOME)
		if item.category == "Auras" then -- l'aura brûle autour de la carte, dès sa sortie
			swarm(16, GLOW, 11, { color, color:Lerp(WHITE, 0.45) }, cardAt, 1, true, function(g, u)
				local side = (if g.a > 0.5 then 1 else -1) * (0.12 + 0.13 * g.b)
				return HOME + Vector2.new(side * (1 - 0.3 * u), 0.26 - 0.62 * u), 0.34 * (1 - 0.7 * u)
			end)
		end
		if rank >= 2 then -- la carte posée scintille
			swarm(2 + rank * 2, STAR, 13, { WHITE, color }, setAt, 1.6, true, function(g, u)
				local angle = g.a * math.pi * 2
				return HOME + Vector2.new(math.cos(angle) * 0.25, math.sin(angle) * 0.29),
					0.07 * (0.5 + g.b) * math.sin(u * math.pi)
			end)
		end
		if rank >= 3 then -- des étoiles s'allument sur les lettres de la rareté
			local wide = titleSize * ShinyText.ratio(title)
			swarm(2 * rank, STAR, 15, { WHITE, SHINES[rank].colors[2] }, setAt + 0.7, 1.3, true, function(g, u)
				return Vector2.new(0.5 + (g.a - 0.5) * wide, 0.1 - (g.a - 0.5) * wide * 0.05 + (g.b - 0.5) * 0.13),
					(0.05 + 0.05 * g.c) * math.sin(u * math.pi)
			end)
		end
		if rank == 4 then -- pluie d'or
			swarm(26, STAR, 9, { color, Color3.fromHex("fff0b0") }, openAt + 0.25, 2.6, true, function(g, u)
				return Vector2.new(-0.45 + 1.9 * g.a + 0.04 * math.sin(u * 9 + g.b * 6), -0.1 + 1.25 * u),
					0.055 + 0.05 * g.c
			end)
		end
	end

	-- Un appui, à l'heure « at ». Renvoie le temps à laisser avant le suivant.
	local function hit(at: number): number
		local k = #taps + 1
		taps[k] = at
		local level, changed = levels[k], skinAt(k) > skinAt(k - 1)
		local swap = if changed then SWAP[level] else 0
		local from, scene = at + swap, changed and level >= 4
		cue(at, "ChestKnock")
		if scene then
			if level == 4 then
				dawn = at
				cue(at, "ChestDawn")
			else
				dusk = at
				cue(at, "ChestEclipse")
			end
		else
			cue(at, "ChestNote", 2 ^ (SCALE[k + level - 1] / 12))
			if changed then
				cue(at, "ChestEvolve")
			end
		end
		wave(from, LIGHTS[level], 0.5 + 0.06 * k + 0.2 * level, 4 + 2 * level, MOUTH)
		local sparks = spray(0.28 + 0.07 * level, 0.05 + 0.008 * level)
		swarm(4 + k + 2 * level, STAR, 7, { LIGHTS[level], WHITE }, from, 0.6, false, sparks)
		if changed then
			wave(from + 0.08, WHITE, 0.7 + 0.2 * level, 6, MOUTH)
			swarm(if scene then 26 else 16, "", 7, SHARDS[skinAt(k - 1)], from, 0.8, false, spray(0.7, 0.075))
		end
		if level == 4 and scene then -- pluie de plumes d'or et d'ivoire
			swarm(16, "", 7, { LIGHTS[4], IVORY }, from, 2.8, false, function(g, u)
				return Vector2.new(-0.25 + 1.5 * g.a + 0.07 * math.sin(u * 8 + g.b * 6), -0.5 * g.c - 0.05 + 1.5 * u),
					0.05 + 0.03 * g.b
			end)
			for _, g in swarms[#swarms].grains do
				Cartoon.corner(g.image, UDim.new(0.5, 0))
			end
		elseif level == 5 and scene then
			-- Le joueur croit que l'or va s'ouvrir ; puis, au noir complet, un éclat perle au bord de la lune.
			wave(at, LIGHTS[4], 1.3, 10, MOUTH)
			swarm(14, STAR, 7, { LIGHTS[4], WHITE }, at, 0.6, false, spray(0.5, 0.08))
			swarm(1, STAR, 3, { WHITE }, at + 1.55, 0.7, false, function(_, u)
				return SUN + Vector2.new(0.21, -0.21), 0.5 * math.sin(u * math.pi) ^ 2
			end)
			wave(from + 0.16, LIGHTS[5], 2.4, 14, MOUTH)
			swarm(30, STAR, 9, { LIGHTS[5], Color3.fromHex("ff9a4a") }, from, 2.4, true, function(g, u) -- braises
				return Vector2.new(-0.4 + 1.8 * g.a + 0.05 * math.sin(u * 7 + g.b * 6), 1.1 - 1.25 * u),
					(0.04 + 0.05 * g.c) * (1 - 0.6 * u)
			end)
		end
		if k == TAPS then
			hold = from + AFTER[if changed then level else 1]
			openAt = hold + HOLD[rank]
			cardAt = openAt + 0.14
			setAt = cardAt + exit.time
			rest = setAt + 0.5
			burst()
		end
		return if changed then swap + 0.4 else 0.2
	end

	-- La carte, ses images rémanentes (traînées), le nom de la rareté.
	local ghosts: { Frame } = {}
	for i = 1, if item.category == "Trails" then 6 else 0 do
		local ghost = box(stage, "Ghost", 11 - i // 4)
		ghost.BackgroundColor3 = LIGHTS[rank]:Lerp(WHITE, 0.6 - i * 0.1)
		Cartoon.corner(ghost, UDim.new(0.08, 0))
		ghosts[i] = ghost
	end
	local card, cardScale, itemName = itemCard(stage, item, Shop.RARITY[item.rarity])
	-- Roblox ne prépare pas une image cachée. Chacune est donc aussi affichée en un point, sous le voile, pendant toute
	-- l'ouverture : le coffre ne tombe que lorsque toutes sont prêtes (celui acheté, ceux qu'il devient, la couronne, l'objet).
	local warm: { ImageLabel } = {}
	local function keepReady(image: string)
		local dot = picture(gui, "Ready", image, 0)
		dot.AnchorPoint, dot.Size = Vector2.zero, UDim2.fromOffset(1, 1)
		table.insert(warm, dot)
	end
	for _, skin in skins do
		keepReady(skin.look.chest)
		keepReady(skin.look.light)
	end
	if rank >= 4 then
		keepReady(CORONA)
	end
	local poster = card:FindFirstChild("Poster", true)
	if poster and poster:IsA("ImageLabel") and poster.Image ~= "" then
		keepReady(poster.Image)
	end
	local function loaded(): boolean
		for _, dot in warm do
			if not dot.IsLoaded then
				return false
			end
		end
		return true
	end
	local itemBand = ShinyText.gleam(itemName)
	local titleGlow = picture(stage, "TitleGlow", GLOW, 13)
	titleGlow.Position = title.frame.Position
	titleGlow.ImageColor3 = if rank == 5 then BLACK else LIGHTS[rank] -- sur la couronne rouge, une ombre le détache mieux
	local tapWord = ShinyText.word(stage, "Tap", Texts.ChestTap, 14)
	tapWord.frame.Position = UDim2.fromScale(0.5, 0.1)
	local hint = Cartoon.label(stage, "Hint", Texts.ChestContinue, 100, Cartoon.MUTED, 4)
	hint.AnchorPoint, hint.ZIndex = Vector2.new(0.5, 1), 14
	hint.Position, hint.Size = UDim2.fromScale(0.5, 0.99), UDim2.fromScale(0.43, 0.036)
	local hintBand = ShinyText.gleam(hint)
	-- Cinq pastilles sous le coffre : chacune prend la couleur de son appui.
	local pips: { Frame } = {}
	for i = 1, TAPS do
		local pip = box(stage, "Pip", 14)
		pip.BackgroundTransparency = 0
		pip.Position = UDim2.fromScale(0.5 + (i - (TAPS + 1) / 2) * 0.065, 0.93)
		Cartoon.corner(pip, UDim.new(0.5, 0))
		Cartoon.outline(pip, 3)
		pips[i] = pip
	end

	local flash = box(gui, "Flash", 20)
	flash.Position, flash.Size = UDim2.fromScale(0.5, 0.5), UDim2.fromScale(1, 1)

	local function draw(t: number)
		-- Dernier appui, lumière du moment, coffre montré.
		local tap = 0
		for k, at in taps do
			if t >= at then
				tap = k
			end
		end
		local level, age = levels[tap] or 0, if tap > 0 then t - taps[tap] else 0
		local changed = tap > 0 and skinAt(tap) > skinAt(tap - 1)
		local swap = if changed then SWAP[skinAt(tap)] else 0
		local since = age - swap -- depuis le choc, ou depuis l'échange des coffres
		local scene = if changed and level >= 4 then level else 0 -- 4 : lever du soleil, 5 : éclipse
		local earlier = LIGHTS[levels[tap - 1] or 0] or DUST
		local shift = if scene > 0 then -0.55 else 0 -- dans une scène, la lumière change avant le coffre
		local color = if tap > 0 then earlier:Lerp(LIGHTS[level], part(since, shift, shift + 0.12)) else earlier
		local shown = skinAt(if changed and since < 0 then tap - 1 else tap)
		-- Nuit de l'éclipse : tombe avec la lune, se lève d'un coup quand l'or explose.
		local night = part(t, dusk + 0.5, dusk + 1.5) * (1 - part(t, dusk + SWAP[5], dusk + SWAP[5] + 0.12))
		local opened, sinceOpen = t >= openAt, t - openAt
		local hush = if rank >= 3 then part(t, hold, hold + 0.2) * (if opened then 0 else 1) else 0 -- tout s'éteint
		local away = ease(part(t, cardAt, cardAt + 0.45), Enum.EasingStyle.Quad) -- le coffre laisse la place à la carte

		veil.BackgroundColor3 = (if shown == 5 then BLACK else Cartoon.INK)
			:Lerp(color, math.min(0.05 * level, 0.2) * (1 - hush))
			:Lerp(BLACK, night)
		veil.BackgroundTransparency = 1 - part(t, 0, 0.2) * math.max(0.82 + 0.14 * hush, 0.97 * night)

		-- Coffre : chute, impatience, appuis (ou transformation), souffle retenu, ouverture.
		local fall = ease(part(t, 0, LAND), Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		local x, y, turn, squash = 0, -1.4 * (1 - fall), 0, spring(t - LAND) * 0.16
		local frame, quake = 0, 0.012 * math.max(0, 1 - (t - LAND) / 0.25) * (if t > LAND then 1 else 0)
		local cover = 0 -- lumière qui cache l'échange des deux coffres
		if opened then
			frame = if sinceOpen < 0.05 then 1 elseif sinceOpen < 0.11 then 2 else 3
			squash = -math.exp(-sinceOpen * 7) * math.cos(sinceOpen * 22) * 0.2
			quake = 0.007 * rank * math.exp(-sinceOpen * 5)
		elseif tap == 0 then -- il gigote pour qu'on le touche
			turn = math.sin(t * 40)
				* 3
				* math.max(0, math.sin((t - LAND) * 4.5) - 0.5)
				* (if t > LAND + 0.3 then 1 else 0)
		else
			local leap = if changed then 0.36 else 0.28 -- durée du bond
			local hop = part(since, 0, leap)
			if changed then
				cover = if since < 0 then part(since, -SQUEEZE, 0) else 1 - part(since, 0, 0.35)
				squash += if since < 0 then 0.5 * cover ^ 2 else -math.exp(-since * 8) * math.cos(since * 24) * 0.28
			end
			if scene > 0 and since < 0 then -- il s'élève en tremblant, de plus en plus fort
				local climbing = part(age, if scene == 5 then 0.9 else 0.1, swap - SQUEEZE)
				y -= 0.12 * ease(climbing, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut) * (1 - cover)
				turn = math.sin(t * 58) * 2.2 * climbing
				quake = math.max(quake, 0.005 * climbing)
				if scene == 5 then -- d'abord un appui comme les autres
					local fake = part(age, 0, 0.3)
					y -= 0.45 * fake * (1 - fake)
					frame = if fake < 0.65 or since > -0.6 then 1 else 0 -- à la fin, une lumière rouge fuit du coffre
				end
			end
			y -= (if changed then 0.45 + 0.1 * level else 0.06 + 0.07 * tap) * hop * (1 - hop)
			squash += spring(since - leap) * (0.07 + 0.02 * level + (if changed then 0.05 else 0))
			if since >= 0 then
				frame = if hop < 0.65 then 1 else 0 -- le couvercle claque : on aperçoit la lumière
			end
			quake = math.max(
				quake,
				(0.002 * tap + 0.004 * level) * (1 - part(since, leap, leap + 0.22)) * (if hop == 1 then 1 else 0)
			)
			-- Entre deux appuis il tremble, de plus en plus.
			local restless = part(since, 0.5, 1) * math.max(0, math.sin(t * 3.4)) ^ 2 * (if t < hold then 1 else 0)
			turn += math.sin(t * 58) * (0.4 * tap + 0.4 * level) * restless
			x = math.sin(t * 47) * 0.0015 * tap * restless
			squash += 0.1 * ease(part(t, hold, openAt), Enum.EasingStyle.Quad)
		end
		if shown == 5 then -- il ne touche jamais le sol
			y -= 0.05 + 0.012 * math.sin(t * 2.2)
			if since < 0.5 and not opened then
				quake = math.max(quake, 0.022 * (1 - part(since, 0, 0.5)))
			end
		end
		for rankOf, skin in skins do
			skin.holder.Visible = rankOf == shown and not opening.opened
		end
		local chest, body, light = skins[shown].holder, skins[shown].body, skins[shown].light
		local size = skins[shown].look.size * (1 - 0.3 * away)
		chest.Position = UDim2.fromScale(0.5 + x, GROUND + y + 0.1 * away)
		chest.Size = UDim2.fromScale(size * (1 + squash * 0.6), size * (1 - squash))
		chest.Rotation = turn
		local rect = Vector2.new(frame % 2 * CELL, frame // 2 * CELL)
		body.ImageRectOffset, light.ImageRectOffset = rect, rect
		body.ImageColor3 = WHITE:Lerp(Cartoon.INK, 0.7 * hush):Lerp(BLACK, 0.94 * night)
		light.ImageColor3 = color:Lerp(WHITE, 0.12)
		light.ImageTransparency = math.max(0.04 + 0.06 * math.sin(t * 17), night * (1 - part(since, -0.6, 0)))
		stage.Position = UDim2.fromScale(0.5 + quake * math.sin(t * 71), 0.5 + quake * math.cos(t * 83))

		-- Lumières.
		local mouth = UDim2.fromScale(MOUTH.X, MOUTH.Y + 0.17 * away)
		local power = if opened
			then 1.25 + 0.15 * rank + math.exp(-sinceOpen * 4)
			else (0.6 + 0.07 * tap + 0.2 * level + 0.5 * cover) * (1 - 0.85 * hush) * (1 - night)
		halo.Position = UDim2.fromScale(0.5, MOUTH.Y + (HOME.Y - MOUTH.Y) * away)
		halo.Size = UDim2.fromScale(power * (1 + 0.04 * math.sin(t * 6)), power * (1 + 0.04 * math.sin(t * 6)))
		halo.ImageColor3 = color
		halo.ImageTransparency = if tap == 0 then 1 else 0.25
		local spread = ease(part(t, openAt, openAt + 0.4), Enum.EasingStyle.Back)
		wheel.Visible = opened
		wheel.Position, wheel.Rotation = halo.Position, t * 14
		wheel.Size = UDim2.fromScale(spread * (1 + 0.28 * rank), spread * (1 + 0.28 * rank))
		for i, arm in fan do
			local reach = spread * (1.5 + 0.15 * rank) * (1 - 0.45 * away)
			arm.Visible = opened
			arm.Position = mouth
			arm.Size = UDim2.fromScale((0.05 + 0.035 * (i % 3)) * (1 + 0.25 * math.sin(t * 3 + i * 2)), reach)
		end
		core.Visible = opened or (frame > 0 or cover > 0) and night < 0.5
		core.Position = mouth
		local heart = if opened then 0.55 - 0.2 * away + 0.5 * math.exp(-sinceOpen * 6) else 0.3 + 0.9 * cover
		core.Size = UDim2.fromScale(heart * 1.3, heart * (0.6 + 0.7 * cover))
		core.ImageColor3 = color:Lerp(WHITE, 0.6 + 0.3 * cover)

		-- Soleil, lune et colonne de lumière.
		local rise = ease(part(t, dawn + 0.1, dawn + 1), Enum.EasingStyle.Quad)
		local slide = ease(part(t, dusk + 0.3, dusk + 1.5), Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
		local gone = if rank == 5 then 0 else part(sinceOpen, 0, 0.3) -- à l'ouverture, la roue de rayons prend le relais
		local born = part(t, dusk + SWAP[5], dusk + SWAP[5] + 0.4) -- le coffre mythique est là
		local disc = 0.5 + 0.12 * ease(born, Enum.EasingStyle.Back) + 0.14 * away
		local place = SUN
			+ Vector2.new(0, 0.5 * (1 - rise))
			+ (HOME - SUN) * away
			+ RING * ease(born, Enum.EasingStyle.Quad) * (1 - away)
		sun.Visible = rise > 0 and slide < 1 and gone < 1
		sun.Position, sun.Size = UDim2.fromScale(place.X, place.Y), UDim2.fromScale(0.5 * rise, 0.5 * rise)
		sun.BackgroundColor3 = SUNLIGHT:Lerp(Cartoon.INK, 0.8 * hush)
		sun.BackgroundTransparency = math.max(1 - part(rise, 0, 0.4), gone)
		moon.Visible = slide > 0
		moon.Position = UDim2.fromScale(place.X + 0.95 * (1 - slide), place.Y - 0.3 * (1 - slide))
		moon.Size = UDim2.fromScale(disc * 1.02, disc * 1.02)
		moon.BackgroundTransparency = 1 - part(slide, 0, 0.15)
		local flare = disc * (2.05 + 0.05 * math.sin(t * 5)) * rise * (1 - (if level == 5 then 0.3 else 0.08) * hush)
			+ 0.5 * math.exp(-8 * born) * born
		corona.Visible = sun.Visible or moon.Visible
		corona.Position, corona.Size, corona.Rotation = sun.Position, UDim2.fromScale(flare, flare), t * 7
		corona.ImageColor3 = (if tap > 0 and level == 5 then color else LIGHTS[4])
			:Lerp(WHITE, 0.15)
			:Lerp(Cartoon.INK, 0.6 * hush)
		corona.ImageTransparency =
			math.max(1 - part(rise, 0.2, 0.8), gone, 0.75 * night * (1 - part(t, dusk + 1.5, dusk + 1.7)))
		for i, arm in pillars do
			local fallen = part(t, dawn + 0.3, dawn + 0.75)
			local thin = (0.42 - 0.24 * (i - 1))
				* ease(fallen, Enum.EasingStyle.Quad)
				* (1 - part(t, dawn + SWAP[4], dawn + SWAP[4] + 0.35))
			arm.Visible = thin > 0
			arm.Position, arm.Size = UDim2.fromScale(0.5, GROUND), UDim2.fromScale(thin, 2.4)
		end

		local struck = if scene > 0 and since >= 0 then 0.4 * (1 - part(since, 0, 0.3)) else 0 -- éclair de l'échange
		flash.BackgroundColor3 = WHITE:Lerp(color, if level == 5 then 0.75 else 0.25)
		flash.BackgroundTransparency = if opened
			then 1 - FLASH[rank] * (1 - part(sinceOpen, 0, 0.15 + 0.06 * rank))
			else 1 - struck

		for _, w in waves do
			local u = part(t, w.birth, w.birth + 0.6)
			local wide = 0.15 + w.reach * ease(u, Enum.EasingStyle.Quart)
			w.frame.Visible = u > 0 and u < 1
			w.frame.Size = UDim2.fromScale(wide, wide)
			w.stroke.Transparency = u
		end
		for _, s in swarms do
			for _, g in s.grains do
				local u = (t - s.birth) / s.life
				if s.loop and u > 0 then
					u -= g.c -- les grains d'un lot en boucle partent chacun à leur tour
					u = if u > 0 then u % 1 else -1
				end
				g.image.Visible = u > 0 and u < 1
				if g.image.Visible then
					local p, wide = s.move(g, u)
					g.image.Position, g.image.Size = UDim2.fromScale(p.X, p.Y), UDim2.fromScale(wide, wide)
					g.image.ImageTransparency = math.max(0, u * 2.5 - 1.5)
					if g.image.Image == "" then
						g.image.Rotation = u * (g.b - 0.5) * 1100
						g.image.Size = UDim2.fromScale(wide, wide * (0.2 + 0.3 * g.b)) -- une écharde
						g.image.BackgroundTransparency = math.max(g.image.ImageTransparency, night)
					end
				end
			end
		end

		-- Carte.
		local u = part(t, cardAt, setAt)
		local p, scale, spin, press = exit.path(u)
		local landed = spring(t - setAt) * 0.12
		card.Visible = t >= cardAt and scale > 0
		card.Position = UDim2.fromScale(p.X, p.Y + 0.008 * math.sin((t - setAt) * 2.4) * part(t, setAt, setAt + 1))
		card.Rotation = spin
		card.Size = UDim2.fromScale(0.4 * (1 + press + landed), 0.46 * (1 - press - landed))
		cardScale.Scale = math.max(scale, 0.01)
		for i, ghost in ghosts do
			local late = part(t - i * 0.028, cardAt, setAt)
			local gp, gs, gr = exit.path(late)
			ghost.Visible = u < 1 and late > 0
			ghost.Position, ghost.Rotation = UDim2.fromScale(gp.X, gp.Y), gr
			ghost.Size = UDim2.fromScale(0.4 * gs, 0.46 * gs)
			ghost.BackgroundTransparency = 0.35 + i * 0.09
		end
		-- Textes.
		local px = stage.AbsoluteSize.X
		itemName.TextColor3 = WHITE:Lerp(ShinyText.tint(SHINES[rank].colors, t * 0.35), 0.45)
		ShinyText.sweep(itemBand, t - setAt - 0.5)
		ShinyText.draw(title, t, setAt + 0.1, SHINES[rank], titleSize * px)
		local lit = part(t, setAt + 0.1, setAt + 0.5)
		titleGlow.Visible = lit > 0 and rank >= 2
		titleGlow.ImageTransparency = 1 - lit * (0.5 + 0.12 * math.sin(t * 3.2))
		titleGlow.Size = UDim2.fromScale(titleSize * ShinyText.ratio(title) * 1.25, titleSize * 2.6)
		local waiting = tap < TAPS and t > LAND and (scene == 0 or since > 0.2)
		local struckAt = if tap > 0 then age else 10
		ShinyText.draw(
			tapWord,
			t,
			if not waiting then NEVER elseif scene > 0 then taps[tap] + swap + 0.2 else LAND,
			SHINES[math.max(level, 1)],
			(0.1 + 0.008 * math.sin(t * 7)) * px,
			function(i) -- à chaque appui, les lettres sautent l'une après l'autre
				return 0.4 * math.max(0, spring(struckAt - i * 0.035))
			end
		)
		hint.Visible = t >= rest
		hint.TextColor3 = Cartoon.MUTED:Lerp(ShinyText.tint(SHINES[rank].colors, t * 0.35), 0.5)
		ShinyText.sweep(hintBand, t - rest - 0.4)
		for i, pip in pips do
			local on = if i <= tap then t - taps[i] else -1
			pip.Visible = t > LAND and t < hold and t < dusk + 0.5
			pip.BackgroundColor3 = if i == tap then color elseif on >= 0 then LIGHTS[levels[i]] else Cartoon.ROW[2]
			local wideness = 0.036 + (if on >= 0 then 0.03 * math.exp(-on * 9) else 0)
			pip.Size = UDim2.fromScale(wideness, wideness)
		end
	end

	local clock, closing = 0, -1
	local queued, ready = 0, LAND + 0.05 -- appuis en attente, heure à partir de laquelle le prochain compte
	local function advance() -- toucher, clic, ou B à la manette
		if #taps < TAPS then
			if clock > ready - 0.45 then -- pendant une scène, on regarde
				queued = math.min(queued + 1, TAPS - #taps)
			end
		elseif clock >= rest then
			closing = math.max(closing, 0)
		elseif clock >= openAt then
			clock = rest
		end
	end
	veil.Activated:Connect(advance)
	if opening.opened then
		for _ = 1, TAPS do
			hit(0)
		end
		clock = openAt + 0.02
		for i = #cues, 1, -1 do
			if cues[i].at < clock then
				table.remove(cues, i)
			end
		end
	end
	local first = clock
	draw(clock)
	gui.Parent = player:WaitForChild("PlayerGui")
	current = gui
	-- Manette : A va au bouton sélectionné, même caché derrière. Sans ça, il rachèterait un coffre dans la boutique.
	local before = GuiService.SelectedObject
	if before or UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
		GuiService.SelectedObject = veil
	end
	local release = Freeze.hold("ChestOpening", advance)
	local loop: RBXScriptConnection
	local function close()
		loop:Disconnect()
		release()
		if GuiService.SelectedObject == veil then
			GuiService.SelectedObject = if before and before:IsDescendantOf(player) then before else nil
		end
		gui:Destroy()
		if opening.done then
			task.spawn(opening.done) -- à part : une erreur chez l'appelant ne bloque pas l'ouverture suivante
		end
		local following = table.remove(line, 1)
		if following then
			ChestOpening.play(following)
		end
	end
	local waited = 0
	local dots = Cartoon.label(stage, "Loading", "", 60, nil, 4) -- réseau lent : on voit que ça arrive
	dots.AnchorPoint, dots.ZIndex = Vector2.new(0.5, 0.5), 14
	dots.Position, dots.Size = UDim2.fromScale(0.5, 0.5), UDim2.fromScale(0.3, 0.1)
	loop = RunService.RenderStepped:Connect(function(dt)
		if clock == first and waited < LONGEST_WAIT and not loaded() then -- le coffre ne tombe pas sans ses images
			waited += dt
			dots.Text = if waited > 0.4 then string.rep(".", 1 + math.floor(waited * 3) % 3) else ""
			return
		end
		dots.Visible = false
		clock += math.min(dt, 1 / 15) -- une saccade ne saute pas un moment
		if queued > 0 and clock >= ready then
			queued -= 1
			ready = clock + hit(clock)
		end
		draw(clock)
		for i = #cues, 1, -1 do
			if clock >= cues[i].at then
				Sounds.play(cues[i].name, cues[i].speed)
				table.remove(cues, i)
			end
		end
		if closing >= 0 then -- la carte file dans l'inventaire, le voile se lève
			closing += dt
			local u = part(closing, 0, 0.28)
			stage.Position = UDim2.fromScale(0.5, 0.5 + 0.9 * ease(u, Enum.EasingStyle.Back, Enum.EasingDirection.In))
			veil.BackgroundTransparency = 0.18 + 0.82 * u
			if u >= 1 then
				close()
			end
		end
	end)
	return draw, hit, cues -- pour contrôler l'animation image par image, et ses sons
end

function ChestOpening.start()
	task.spawn(function() -- dès l'arrivée au hub : prêtes bien avant le premier achat
		local images = { CORONA }
		for _, look in LOOKS do
			table.insert(images, look.chest)
			table.insert(images, look.light)
		end
		Images.load(images)
	end)
	Net.onClient("ChestOpened", function(id: string, rarity: Catalog.Rarity, itemId: string, coins: number)
		local chest = Catalog.chestById[id]
		if chest then
			local refund: Catalog.Item =
				{ id = "", name = Texts.ChestRefund:format(coins), category = "Auras", rarity = rarity, price = 0 }
			local opening = { chest = chest.rarity :: any, item = Catalog.byId[itemId] or refund }
			if not (ChestOpening.takeOver and ChestOpening.takeOver(opening)) then
				ChestOpening.play(opening)
			end
		end
	end)
	Net.onClient("MythicFound", function(name: string, itemId: string)
		local item = Catalog.byId[itemId]
		local channels = TextChatService:FindFirstChild("TextChannels")
		local general = channels and channels:FindFirstChild("RBXGeneral")
		if item and general and general:IsA("TextChannel") then
			general:DisplaySystemMessage(
				`<font color="#ff4a45">{Texts.ChestMythicFound:format(name, item.name)}</font>`
			)
		end
	end)
end

return ChestOpening
