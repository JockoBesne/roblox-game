--!strict
-- Effets des paliers de combo (Controllers/Combo) : un geste par palier, tous les 50 à partir de x150 (x300,
-- MACHIAVELLIAN, a le sien dans Combo), et quatre plus discrets avant, autour de mon compteur seulement (#362) :
-- - Fire (x5) : langues de feu sous le chiffre, hautes sur les côtés. Frost (x20) : deux gerbes de glace, un reflet y court.
-- - Hell (x300) : le même feu, rouge sang.
-- - Gems (x50) : cristaux qui tournent autour, de la couleur du palier. Sun (x100) : couronne de rayons d'or.
-- - Nova (x150, SUPERNOVA) : l'étoile explose à plat derrière le chiffre, son onde s'ouvre, des braises filent.
-- - Infinity (x200, LIMITLESS) : ruban d'énergie torsadé en « ∞ », rose et or ; deux comètes y courent.
-- - Storm (x250, HIGH VOLTAGE) : grands éclairs francs qui traversent le chiffre ou jaillissent de ses bords, jamais au
--   même rythme ; à l'arrivée, la foudre tombe du ciel sur le joueur.
-- - Cosmic (x350, AURA OVERLOAD) : texte arc-en-ciel qui défile, étoiles en orbite devant et derrière.
-- - Glitch (x400, GOD MODE) : copies cyan et magenta du texte qui se décalent, sursauts de parasites, pixels qui s'échappent.
-- - Wings (x450, ASCENDED) : deux ailes qui se déploient puis battent, auréole, plumes qui tombent, lumière qui monte.
-- - Void (x500, TRANSCENDENT) : trou noir dessiné, à plat derrière le chiffre, dont la lumière coule et ondule ; des
--   filaments s'étirent en tombant dedans (spaghettification). Presque rien au-dessus ni en dessous : on y voit les balles.
-- ComboFx.set(frame, style) pose ces calques sur un cadre qui contient des TextLabel (le compteur au-dessus de la tête,
-- le grand titre à l'écran) ; nil les retire. ComboFx.step(clock), une fois par image, les anime. Ils suivent la
-- transparence du premier texte du cadre : ils s'effacent avec lui.
-- ComboFx.power(frame, 0 à 1) : l'effet grandit à mesure qu'on approche du palier suivant.
-- ComboFx.entrance(style, head) : anneaux au sol, au moment où le palier est atteint. Au ras du sol, ils ne cachent
-- pas les balles.
-- Une boîte à outils, comme Badge ; start() charge seulement les images. Images : planches dessinées dans art/combos, sinon taches et étoiles fournies par Roblox.

local ContentProvider = game:GetService("ContentProvider")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Ballistics = require(ReplicatedStorage.Shared.Util.Ballistics)
local CharacterFx = require(script.Parent.CharacterFx)

local ComboFx = { Place = "Match" } -- partie seulement (Shared/Bootstrap), comme Combo

export type Style =
	"Fire"
	| "Frost"
	| "Gems"
	| "Sun"
	| "Hell"
	| "Nova"
	| "Infinity"
	| "Storm"
	| "Cosmic"
	| "Glitch"
	| "Wings"
	| "Void"
type Animate = (clock: number, fade: number) -> () -- fade : 0 = visible, 1 = effacé
type Mood = { power: number, color: Color3 } -- force de l'effet (ComboFx.power) et couleur du palier
type Layers = { style: Style, box: Frame, text: TextLabel, mood: Mood, animate: Animate, restore: () -> () }

-- Réglages visuels (le graphiste peut les ajuster ici). Tailles en hauteurs du cadre.
local STAR = "rbxasset://textures/particles/sparkles_main.dds"
local GLOW = "rbxasset://textures/particles/explosion01_implosion_main.dds" -- tache de lumière douce
local CYAN = Color3.fromRGB(0, 255, 240)
local MAGENTA = Color3.fromRGB(255, 0, 165)
local WHITE = Color3.new(1, 1, 1)
local PULL = { Color3.fromRGB(255, 50, 195), Color3.fromRGB(140, 40, 255), Color3.fromRGB(20, 140, 255) } -- trou noir
local HOT = Color3.fromRGB(255, 225, 255) -- lumière juste avant d'être avalée
-- Planches animées, faites par art/combos/paliers.py et trou_noir.py (mêmes découpages là-bas) : une case = une image.
type Sheet = { image: string, cell: Vector2, columns: number }
local SHEETS: { [string]: Sheet } = {
	-- Faites par art/combos/premiers.py.
	Fire = { image = "rbxassetid://114902335876693", cell = Vector2.new(512, 146), columns = 2 }, -- Flammes.png
	Frost = { image = "rbxassetid://87047414417591", cell = Vector2.new(512, 146), columns = 2 }, -- Givre.png
	Gems = { image = "rbxassetid://138043784709940", cell = Vector2.new(128, 128), columns = 4 }, -- Cristal.png
	Sun = { image = "rbxassetid://126451174031316", cell = Vector2.new(512, 146), columns = 2 }, -- Soleil.png
	Gauge = { image = "rbxassetid://127777189081429", cell = Vector2.new(64, 256), columns = 1 }, -- Jauge.png
	-- Publiées dans le groupe.
	Nova = { image = "rbxassetid://71156054185732", cell = Vector2.new(512, 146), columns = 2 },
	Infinity = {
		image = "rbxassetid://70569835190872",
		cell = Vector2.new(512, 146),
		columns = 2,
	},
	Storm = { image = "rbxassetid://110563949630684", cell = Vector2.new(512, 128), columns = 2 },
	Wings = { image = "rbxassetid://115933294105842", cell = Vector2.new(256, 256), columns = 4 },
	Void = { image = "rbxassetid://90786448047712", cell = Vector2.new(512, 146), columns = 2 },
}
local LOOP, FPS = 14, 14 -- images par boucle (Fire, Frost, Sun, Nova, Infinity, Void), et par seconde
local VORTEX_WIDTH = 4.8 -- largeur du trou noir et de ses bras : la boule en fait 13 %
-- Particules d'interface, de plus en plus nombreuses (en plus des étincelles de Controllers/Combo).
local GEMS = 8 -- cristaux en orbite au plus ; la moitié au début du palier
local GEM_FACES = 8 -- images d'un cristal qui tourne sur lui-même
local NOODLES = 8 -- filaments étirés par le trou noir
local PIXELS = 12 -- pixels qui s'échappent du texte
local ORBITING = 14 -- étoiles en orbite
local EMBERS = 10 -- braises projetées par la supernova
local GLINTS = 8 -- éclats semés par les deux comètes du « ∞ »
local STRIKES = 8 -- éclairs différents sur la planche : la frappe, puis ce qu'il en reste
local BLAST, AFTER = 0.07, 0.16 -- durée de ces deux images
local SMALL_BOLTS = 4 -- éclairs qui jaillissent des bords, en plus du grand
local THUNDER = 30 -- hauteur de la foudre qui tombe à l'arrivée, en studs
local SPARKS = 7 -- étincelles qui retombent après le grand éclair
local FLAP = 13 -- poses de l'aile sur la planche ; puis l'auréole (13) et deux plumes (14 et 15)
local FEATHERS, RISING = 6, 8 -- plumes qui tombent, lumières qui montent
local ROSE, GOLD = Color3.fromRGB(255, 70, 160), Color3.fromRGB(255, 200, 60) -- comètes
local VOLT = { Color3.fromRGB(255, 225, 40), Color3.fromRGB(40, 130, 255) } -- foudre
local BURN = { Color3.fromRGB(255, 245, 190), Color3.fromRGB(255, 110, 40), Color3.fromRGB(200, 0, 130) } -- braise : départ, milieu, fin
local ICE = Color3.fromRGB(120, 205, 255)
local SATURATION = 0.8 -- couleurs de l'arc-en-ciel (0 : blanc, 1 : pur)
local GLITCH_RATE = 15 -- changements par seconde des parasites
local GLITCH_LASTS = 0.2 -- durée d'un sursaut de parasites

-- Pour laisser voir les balles, tout ce qui dépasse du texte est réduit à cette part dès que ComboFx.power est appelé
-- (compteurs, grands titres et fin du combo) : 1 = taille du dessin d'origine.
local NEAR = 0.55
local NEARS: { [string]: number } = { Void = 0.72, Storm = 0.75, Cosmic = 0.8, Hell = 0.75, Fire = 0.75, Wings = 0.62 } -- plus fins : réduits autant, ils disparaîtraient derrière le chiffre
-- Effets qui grandissent en entier avec ComboFx.power ; les autres le font eux-mêmes, ou suivent le texte de près.
local GROWS: { [string]: boolean } = { Nova = true, Infinity = true, Storm = true, Wings = true, Void = true }

local active: { [Frame]: Layers } = {}

local function star(parent: Instance): ImageLabel
	local image = Instance.new("ImageLabel")
	image.BackgroundTransparency = 1
	image.Image = STAR
	image.AnchorPoint = Vector2.new(0.5, 0.5)
	image.ZIndex = 0
	image.Parent = parent
	return image
end

-- Carré centré, de côté = hauteur du cadre : dedans, une échelle de 1 vaut une hauteur dans les deux sens.
local function square(box: Frame): Frame
	local frame = Instance.new("Frame")
	frame.Name = "Square"
	frame.BackgroundTransparency = 1
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Position = UDim2.fromScale(0.5, 0.5)
	frame.Size = UDim2.fromScale(1, 1)
	frame.SizeConstraint = Enum.SizeConstraint.RelativeYY
	frame.Parent = box
	return frame
end

-- Demi-largeur du texte affiché, en hauteurs du cadre.
local function reach(text: TextLabel, area: Frame): number
	return math.clamp(text.TextBounds.X / 2 / math.max(area.AbsoluteSize.Y, 1), 0.6, 3.5 / NEAR)
end

-- Tache de lumière douce, étirée par sa taille.
local function glow(area: Frame): ImageLabel
	local image = star(area)
	image.Image = GLOW
	return image
end

local function picture(area: Instance, sheet: Sheet): ImageLabel
	local image = star(area)
	image.Image = sheet.image
	image.ImageRectSize = sheet.cell
	return image
end

-- Montre une case de la planche ; `mirror` la retourne de gauche à droite.
local function show(image: ImageLabel, sheet: Sheet, index: number, mirror: boolean?)
	local cell = sheet.cell
	local corner = cell * Vector2.new(index % sheet.columns, index // sheet.columns)
	image.ImageRectOffset = if mirror then corner + Vector2.new(cell.X, 0) else corner
	image.ImageRectSize = if mirror then Vector2.new(-cell.X, cell.Y) else cell
end

-- Feu, givre et soleil : une planche en boucle derrière le texte. `out` : de combien elle dépasse de chaque côté, au début puis
-- à la fin du palier ; `y` : hauteur de son milieu.
local function backdrop(sheet: Sheet, out: Vector2, y: number, tint: Color3?): (Frame, TextLabel, Mood) -> Animate
	return function(box, text, mood)
		local area = square(box)
		local image = picture(area, sheet)
		image.Position = UDim2.fromScale(0.5, y)
		image.ZIndex = -1
		image.ImageColor3 = tint or WHITE
		local shown = 0 -- grandit en douceur, avec un sursaut à l'arrivée
		return function(clock, fade)
			shown += (1 + mood.power - shown) * 0.15
			local width = 2 * (reach(text, area) + out.X + (out.Y - out.X) * (shown - 1))
			show(image, sheet, math.floor(clock * FPS) % LOOP)
			image.Size = UDim2.fromScale(width, width * sheet.cell.Y / sheet.cell.X)
			image.ImageTransparency = fade
		end
	end
end
local fire = backdrop(SHEETS.Fire, Vector2.new(0.35, 0.85), 0.62)
local hell = backdrop(SHEETS.Fire, Vector2.new(0.65, 1.05), 0.55, Color3.fromRGB(125, 12, 50))
local frost = backdrop(SHEETS.Frost, Vector2.new(0.65, 1.15), 0.55)
local sun = backdrop(SHEETS.Sun, Vector2.new(0.8, 1.3), 0.55)

local function gems(box: Frame, text: TextLabel, mood: Mood): Animate
	local area = square(box)
	local stones = {}
	for _ = 1, GEMS do
		table.insert(stones, picture(area, SHEETS.Gems))
	end
	return function(clock, fade)
		local count = math.floor(GEMS / 2 * (1 + mood.power) + 0.5)
		local wide = reach(text, area) + 0.35 + 0.2 * mood.power
		local tint = mood.color:Lerp(WHITE, 0.25)
		for i, stone in stones do
			stone.Visible = i <= count
			local angle = clock * (1.5 + 0.8 * mood.power) + i * 2 * math.pi / count
			local side, depth = math.cos(angle), math.sin(angle) -- depth : 1 = devant, -1 = derrière
			local size = 0.42 + 0.1 * depth + 0.08 * mood.power
			stone.Position = UDim2.fromScale(0.5 + side * wide, 0.55 + 0.34 * depth)
			stone.Size = UDim2.fromScale(size, size)
			stone.Rotation = 22 * side
			stone.ZIndex = if depth > 0 then 2 else -1
			stone.ImageColor3 = tint
			show(stone, SHEETS.Gems, math.floor(clock * 12 + i) % GEM_FACES)
			-- Devant le chiffre, le cristal s'efface : on doit toujours pouvoir le lire.
			local over = if depth > 0 then math.clamp(1.2 - math.abs(side) * 1.8, 0, 0.75) else 0
			stone.ImageTransparency = math.max(fade, over)
		end
	end
end

local function nova(box: Frame, text: TextLabel): Animate
	local area = square(box)
	local blast = picture(area, SHEETS.Nova)
	blast.Position = UDim2.fromScale(0.5, 0.5)
	blast.ZIndex = -1
	local embers = {}
	for _ = 1, EMBERS do
		table.insert(embers, glow(area))
	end
	return function(clock, fade)
		local half = reach(text, area)
		local loop = clock * FPS / LOOP
		local width = 2 * (half + 1.5)
		show(blast, SHEETS.Nova, math.floor(clock * FPS) % LOOP)
		blast.Size = UDim2.fromScale(width, width * 0.285)
		blast.ImageTransparency = fade
		for i, ember in embers do
			-- Toutes partent avec l'explosion, chacune à sa vitesse, dans une autre direction à chaque fois.
			local trip = math.min(loop % 1 * (1.1 + 0.5 * (i % 3) / 2), 1)
			local out = 1 - (1 - trip) * (1 - trip) -- part vite, puis ralentit
			local angle = i * 2 * math.pi / EMBERS + 0.7 * math.floor(loop)
			local x, y = math.cos(angle) * (half + 1.3), math.sin(angle) * 0.8 -- plat : on voit les balles
			local far = 0.3 + 0.7 * out
			ember.Position = UDim2.fromScale(0.5 + x * far, 0.5 + y * far)
			ember.Rotation = math.deg(math.atan2(y, x))
			ember.Size = UDim2.fromScale(0.75 * (1 - 0.6 * trip), 0.15 * (1 - 0.5 * trip))
			ember.ImageColor3 = if trip < 0.4
				then BURN[1]:Lerp(BURN[2], trip / 0.4)
				else BURN[2]:Lerp(BURN[3], (trip - 0.4) / 0.6)
			ember.ImageTransparency = math.max(fade, trip * trip)
		end
	end
end

local function infinity(box: Frame, text: TextLabel): Animate
	local area = square(box)
	local ribbon = picture(area, SHEETS.Infinity)
	ribbon.Position = UDim2.fromScale(0.5, 0.5)
	ribbon.ZIndex = -1
	local heads = { star(area), star(area) }
	local glints = {}
	for i = 1, GLINTS do
		local glint = star(area)
		glint.ImageColor3 = if i % 2 == 0 then ROSE else GOLD
		table.insert(glints, glint)
	end
	return function(clock, fade)
		local wide = reach(text, area) + 0.8 -- les deux boucles dépassent du texte
		local tall = 0.3 + 0.12 * wide
		show(ribbon, SHEETS.Infinity, math.floor(clock * FPS) % LOOP)
		ribbon.Size = UDim2.fromScale(2 * wide * 256 / 208, 2 * tall * 73 / 47) -- 208 et 47 : A et B dans paliers.py
		ribbon.ImageTransparency = fade
		-- Même course que les comètes de la planche : un demi-tour par boucle.
		local function at(moment: number, which: number): (number, number)
			local angle = math.pi * (moment * FPS - 0.5) / LOOP + which * math.pi
			return wide * math.cos(angle), tall * math.sin(2 * angle)
		end
		for i, head in heads do
			local x, y = at(clock, i)
			local size = 0.5 + 0.12 * math.sin(clock * 17 + i)
			head.Position = UDim2.fromScale(0.5 + x, 0.5 + y)
			head.Size = UDim2.fromScale(size, size)
			head.Rotation = clock * 160 % 360
			head.ImageTransparency = fade
		end
		for i, glint in glints do
			local trip = (clock * 1.1 + i / GLINTS) % 1 -- 0 : semé par la comète, 1 : éteint
			local x, y = at(clock - trip / 1.1, i)
			glint.Position = UDim2.fromScale(0.5 + x * (1 + 0.12 * trip), 0.5 + y * (1 + 0.6 * trip))
			local size = 0.3 * (1 - trip)
			glint.Size = UDim2.fromScale(size, size)
			glint.ImageTransparency = math.max(fade, trip * trip)
		end
	end
end

type Bolt = { image: ImageLabel, strike: number, mirror: boolean, at: number, next: number }

local function storm(box: Frame, text: TextLabel): Animate
	local area = square(box)
	local flare = glow(area) -- lueur derrière le texte à chaque grand éclair
	flare.Position = UDim2.fromScale(0.5, 0.5)
	flare.ZIndex = -2
	local bolts: { Bolt } = {}
	for i = 1, 1 + SMALL_BOLTS do
		local image = picture(area, SHEETS.Storm)
		image.ZIndex = if i == 1 then -1 else 0
		table.insert(bolts, { image = image, strike = 0, mirror = false, at = 0, next = 0 })
	end
	local sparks = {}
	for i = 1, SPARKS do
		local spark = star(area)
		spark.ImageColor3 = VOLT[i % 2 + 1]:Lerp(WHITE, 0.4)
		table.insert(sparks, { image = spark, x = 0, speed = 0, jump = 0 })
	end

	local function strike(bolt: Bolt, big: boolean, clock: number, half: number)
		bolt.at = clock
		bolt.strike = math.random(0, STRIKES - 1)
		bolt.mirror = math.random() < 0.5
		if big then -- traverse le chiffre d'un bord à l'autre ; deux fois et demie par seconde au plus : pas de clignotement
			bolt.next = clock + 0.4 + 0.35 * math.random()
			local width = 2 * (half + 1.1)
			bolt.image.Position = UDim2.fromScale(0.5, 0.5 + 0.35 * (math.random() - 0.5))
			bolt.image.Rotation = 16 * (math.random() - 0.5)
			bolt.image.Size = UDim2.fromScale(width, width * 0.27)
			flare.ImageColor3 = VOLT[bolt.strike % 2 + 1]
			for _, spark in sparks do
				spark.x = (half + 0.7) * (2 * math.random() - 1)
				spark.speed = 1.6 * (math.random() - 0.5)
				spark.jump = 0.8 + 1.2 * math.random()
			end
		else -- jaillit du bord du texte, surtout sur les côtés
			bolt.next = clock + BLAST + AFTER + 0.04 + 0.25 * math.random()
			local around = 2 * math.pi * math.random()
			local x, y = math.cos(around), math.sin(around)
			local heading = math.atan2(0.7 * y, x) + 0.7 * (math.random() - 0.5)
			local long = 1.35 - 0.45 * math.abs(y)
			bolt.image.Position = UDim2.fromScale(
				0.5 + half * 0.9 * x + long / 2 * math.cos(heading),
				0.5 + 0.38 * y + long / 2 * math.sin(heading)
			)
			-- Le pied de l'éclair est à gauche du dessin : retourné, il faut un demi-tour de plus.
			bolt.image.Rotation = math.deg(heading) + (if bolt.mirror then 180 else 0)
			bolt.image.Size = UDim2.fromScale(long, long / 3.4)
		end
	end

	return function(clock, fade)
		local half = reach(text, area)
		for i, bolt in bolts do
			if clock >= bolt.next then
				strike(bolt, i == 1, clock, half)
			end
			local age = clock - bolt.at
			show(bolt.image, SHEETS.Storm, 2 * bolt.strike + (if age < BLAST then 0 else 1), bolt.mirror)
			bolt.image.ImageTransparency = if age < BLAST + AFTER then fade else 1 -- net, puis coupé
		end
		local since = clock - bolts[1].at
		flare.Size = UDim2.fromScale(2.8 * half, 1.6)
		flare.ImageTransparency = math.max(fade, math.min(0.35 + 2.4 * since, 1))
		for _, spark in sparks do
			spark.image.Position = UDim2.fromScale(
				0.5 + spark.x + spark.speed * since,
				0.5 - spark.jump * since + 2.6 * since * since -- saute, puis retombe
			)
			local size = 0.2 * math.max(1 - since / 0.6, 0)
			spark.image.Size = UDim2.fromScale(size, size)
			spark.image.ImageTransparency = fade
		end
	end
end

local function wings(box: Frame, text: TextLabel): Animate
	local area = square(box)
	local pair = { picture(area, SHEETS.Wings), picture(area, SHEETS.Wings) }
	local ring = picture(area, SHEETS.Wings) -- auréole
	show(ring, SHEETS.Wings, FLAP)
	ring.ZIndex = 2
	local glint = star(area) -- éclat qui court sur l'auréole
	glint.ZIndex = 2
	local feathers = {}
	for i = 1, FEATHERS do
		local feather = picture(area, SHEETS.Wings)
		show(feather, SHEETS.Wings, FLAP + 1 + i % 2)
		table.insert(feathers, feather)
	end
	local rising = {}
	for i = 1, RISING do
		local light = if i % 2 == 0 then glow(area) else star(area)
		light.ImageColor3 = if i % 3 == 0 then GOLD:Lerp(WHITE, 0.4) else ICE:Lerp(WHITE, 0.4)
		light.ZIndex = -1
		table.insert(rising, light)
	end
	local born: number? = nil
	return function(clock, fade)
		local start = born or clock
		born = start
		local half = reach(text, area)
		-- À l'arrivée, les ailes s'ouvrent d'un coup et dépassent un peu avant de se poser.
		local open = math.min((clock - start) / 0.5, 1)
		local size = 1.85 * (1 + 2.7 * (open - 1) ^ 3 + 1.7 * (open - 1) ^ 2)
		local float = 0.05 * math.sin(clock * 2.8 - 0.8) -- tout flotte avec le battement
		local pose = math.floor((0.5 - 0.5 * math.cos(clock * 2.8)) * (FLAP - 1) + 0.5)
		for i, wing in pair do
			local side = if i == 1 then 1 else -1
			show(wing, SHEETS.Wings, pose, side < 0)
			-- L'épaule (6 % du bord, 66 % de la hauteur du dessin) sort de derrière le texte.
			wing.Position = UDim2.fromScale(0.5 + side * (half * 0.72 + 0.44 * size), 0.6 + float - 0.16 * size)
			wing.Size = UDim2.fromScale(size, size)
			wing.ImageTransparency = fade
		end

		local across = 0.75 + 0.65 * half
		local top = 0.5 - box.Position.Y.Scale / box.Size.Y.Scale -- haut du cadre : l'auréole reste au-dessus du titre
		local high = top - 0.16 - 0.06 * across + 1.4 * float
		ring.Position = UDim2.fromScale(0.5, high)
		ring.Size = UDim2.fromScale(across, across)
		ring.Rotation = 4 * math.sin(clock * 1.7)
		ring.ImageTransparency = fade
		local turn = clock * 2.2
		local front = math.sin(turn) -- 1 : devant, -1 : derrière
		glint.Position = UDim2.fromScale(0.5 + 0.4 * across * math.cos(turn), high + 0.1 * across * front)
		glint.Size = UDim2.fromScale(0.3 + 0.14 * front, 0.3 + 0.14 * front)
		glint.ImageTransparency = math.max(fade, 0.4 - 0.4 * front)

		for i, feather in feathers do
			local trip = (clock * 0.32 + i / FEATHERS) % 1 -- 0 : se détache de l'aile, 1 : en bas et disparue
			local side = if i % 2 == 0 then 1 else -1
			local sway = trip * 8 + i
			feather.Position = UDim2.fromScale(
				0.5 + side * (half * 0.8 + 0.3 + 0.75 * (i * 0.37 % 1)) + 0.16 * math.sin(sway),
				0.35 + 0.95 * trip
			)
			feather.Rotation = 30 * math.cos(sway) + 60 * side
			feather.Size = UDim2.fromScale(0.46, 0.46)
			feather.ImageTransparency = math.max(fade, 1 - trip * 6, trip * 4 - 3)
		end
		for i, light in rising do
			local trip = (clock * 0.55 + i * 0.618) % 1 -- 0 : part du bas, 1 : en haut et éteinte
			local streak = i % 2 == 0
			light.Position = UDim2.fromScale(0.5 + (half + 0.5) * (i / RISING * 2 - 1.1), 1.05 - 1.5 * trip)
			light.Size = if streak then UDim2.fromScale(0.11, 0.8) else UDim2.fromScale(0.26, 0.26)
			light.ImageTransparency = math.max(fade, 0.2 + 0.8 * math.abs(2 * trip - 1))
		end
	end
end

local function void(box: Frame): Animate
	local area = square(box)
	local vortex = picture(area, SHEETS.Void)
	vortex.Position = UDim2.fromScale(0.5, 0.5)
	vortex.Size = UDim2.fromScale(VORTEX_WIDTH, VORTEX_WIDTH * SHEETS.Void.cell.Y / SHEETS.Void.cell.X)
	vortex.ZIndex = -1 -- derrière les filaments
	local noodles = {}
	for _ = 1, NOODLES do
		table.insert(noodles, glow(area))
	end
	return function(clock, fade)
		show(vortex, SHEETS.Void, math.floor(clock * FPS) % LOOP)
		vortex.ImageTransparency = fade
		for i, noodle in noodles do
			local fall = (clock * 0.55 + i / NOODLES) % 1 -- 0 : au loin, 1 : avalé
			local angle = i * 2.4 + 1.2 * fall
			local x, y = math.cos(angle), math.sin(angle) * 0.3
			local long = 0.12 + 1.1 * fall * fall -- il s'allonge et s'amincit en tombant
			local far = 2.1 - 1.5 * fall * fall - 0.3 * fall
			noodle.ImageColor3 = PULL[i % #PULL + 1]:Lerp(HOT, fall * fall)
			noodle.Position = UDim2.fromScale(0.5 + x * far, 0.5 + y * far)
			noodle.Size = UDim2.fromScale(long * 1.5, 0.24 - 0.13 * fall)
			noodle.Rotation = math.deg(math.atan2(y, x)) -- pointé vers la boule
			noodle.ImageTransparency = math.max(fade, 1 - fall * 5, 1 - (1 - fall) * 6)
		end
	end
end

local NOISE = { "#", "0", "/", "%", "1", "X" }

local function scramble(text: string): string
	return (
		string.gsub(text, "%w", function(letter: string)
			return if math.random() < 0.35 then NOISE[math.random(#NOISE)] else letter
		end)
	)
end

local function glitch(frame: Frame, box: Frame, text: TextLabel): Animate
	local copies = {}
	for _, from in frame:GetChildren() do
		if not from:IsA("TextLabel") then
			continue
		end
		for side = -1, 1, 2 do
			local copy = from:Clone()
			for _, child in copy:GetChildren() do
				if not child:IsA("UITextSizeConstraint") then
					child:Destroy() -- ni contour ni dégradé : une couleur franche
				end
			end
			copy.TextColor3 = if side < 0 then CYAN else MAGENTA
			copy.ZIndex = 0
			copy.Parent = box
			table.insert(copies, { from = from, label = copy, side = side })
		end
	end
	local area = square(box)
	local bars: { Frame } = {}
	for i = 1, 3 do
		local bar = Instance.new("Frame")
		bar.AnchorPoint = Vector2.new(0.5, 0.5)
		bar.BorderSizePixel = 0
		bar.BackgroundColor3 = ({ CYAN, MAGENTA, WHITE })[i]
		bar.ZIndex = 2 -- devant le texte
		bar.Visible = false
		bar.Parent = area
		table.insert(bars, bar)
	end
	local pixels: { Frame } = {}
	for i = 1, PIXELS do
		local pixel = bars[1]:Clone()
		pixel.BackgroundColor3 = if i % 2 == 0 then CYAN else MAGENTA
		pixel.ZIndex = 0
		pixel.Visible = true
		pixel.Parent = area
		table.insert(pixels, pixel)
	end
	local lastBeat, nextBurst, burstUntil = -1, 0, 0
	return function(clock, fade)
		for _, copy in copies do
			copy.label.TextTransparency = math.max(fade, copy.from.TextTransparency, 0.1) -- l'ancien nombre qui roule s'efface aussi
		end
		for _, bar in bars do
			bar.BackgroundTransparency = math.max(fade, 0.15)
		end
		local beat = math.floor(clock * GLITCH_RATE)
		if beat == lastBeat then
			return
		end
		lastBeat = beat
		if clock >= nextBurst then
			burstUntil = clock + GLITCH_LASTS
			nextBurst = clock + 0.9 + 1.1 * math.random()
		end
		local wild = clock < burstUntil
		local height = area.AbsoluteSize.Y
		for _, copy in copies do
			-- 3 pixels de plus que le contour du texte, sinon il cacherait la copie.
			local shift = 3 + height * (if wild then 0.05 + 0.12 * math.random() else 0.03)
			local drop = if wild then height * 0.08 * (math.random() - 0.5) else 0
			copy.label.Position = copy.from.Position + UDim2.fromOffset(copy.side * shift, drop)
			copy.label.Text = if wild then scramble(copy.from.Text) else copy.from.Text
			copy.label.Visible = copy.from.Visible
		end
		local half = reach(text, area)
		for _, bar in bars do
			bar.Visible = wild
			bar.Position = UDim2.fromScale(0.5 + half * (math.random() - 0.5), math.random())
			bar.Size = UDim2.fromScale(half * (0.4 + math.random()), 0.03 + 0.04 * math.random())
		end
		for i, pixel in pixels do
			local trip = clock * 0.8 + i / PIXELS
			local away = trip % 1 -- 0 : sort du texte, 1 : loin et disparu
			local angle = i * 2.4 + 1.7 * math.floor(trip) -- une autre direction à chaque départ
			pixel.Position = UDim2.fromScale(
				0.5 + math.cos(angle) * half * (0.7 + 0.6 * away),
				0.5 + math.sin(angle) * (0.35 + 0.45 * away)
			)
			pixel.Size = UDim2.fromScale(0.11 * (1 - away), 0.11 * (1 - away))
			pixel.BackgroundTransparency = math.max(fade, away * away)
		end
	end
end

-- Arc-en-ciel ; `shift` le fait défiler. 60 crans par tour, fabriqués une seule fois.
local rainbows: { [number]: ColorSequence } = {}
local function rainbow(shift: number): ColorSequence
	local step = math.floor(shift % 1 * 60)
	local made = rainbows[step]
	if made then
		return made
	end
	local points = {}
	for i = 0, 6 do
		table.insert(points, ColorSequenceKeypoint.new(i / 6, Color3.fromHSV((i / 7 + step / 60) % 1, SATURATION, 1)))
	end
	local colors = ColorSequence.new(points)
	rainbows[step] = colors
	return colors
end

local function cosmic(frame: Frame, box: Frame, text: TextLabel): (Animate, () -> ())
	local gradients: { [UIGradient]: number } = {} -- dégradés du cadre → leur angle d'avant
	local glows: { ImageLabel } = {} -- rayons derrière le texte
	for _, item in frame:GetDescendants() do
		if item:FindFirstAncestor("Gauge") then
			continue -- la jauge garde la couleur du palier suivant
		end
		if item:IsA("UIGradient") then
			gradients[item] = item.Rotation
			item.Rotation = 0
		elseif item:IsA("ImageLabel") then
			table.insert(glows, item)
		end
	end
	local area = square(box)
	local stars = {}
	for _ = 1, ORBITING do
		table.insert(stars, star(area))
	end
	local function animate(clock: number, fade: number)
		local colors = rainbow(-clock * 0.35)
		for gradient in gradients do
			gradient.Color = colors
		end
		for _, halo in glows do
			halo.ImageColor3 = Color3.fromHSV(clock * 0.2 % 1, SATURATION, 1)
		end
		local width = reach(text, area) + 0.2
		for i, image in stars do
			local angle = clock * 2.4 + i * 2 * math.pi / ORBITING
			local side, depth = math.cos(angle), math.sin(angle) -- depth : 1 = devant, -1 = derrière
			image.Position = UDim2.fromScale(0.5 + side * width, 0.5 + 0.3 * depth + 0.18 * side) -- orbite penchée
			local size = 0.34 + 0.12 * depth
			image.Size = UDim2.fromScale(size, size)
			image.ZIndex = if depth > 0 then 2 else 0
			image.Rotation = clock * 90 % 360
			image.ImageColor3 = Color3.fromHSV((i / ORBITING + clock * 0.1) % 1, SATURATION, 1)
			image.ImageTransparency = math.max(fade, 0.25 - 0.25 * depth)
		end
	end
	return animate, function()
		for gradient, rotation in gradients do
			gradient.Rotation = rotation
		end
	end
end

ComboFx.rainbow = rainbow -- aussi pour les étincelles de Controllers/Combo

-- Pose les calques d'un style sur le cadre (rien à faire s'il les a déjà), nil les retire.
function ComboFx.set(frame: Frame, style: Style?, color: Color3?)
	local current = active[frame]
	if current and color then
		current.mood.color = color
	end
	if (if current then current.style else nil) == style then
		return
	end
	if current then
		current.restore()
		current.box:Destroy()
		active[frame] = nil
	end
	local text = frame:FindFirstChildWhichIsA("TextLabel")
	if not (style and text) then
		return
	end
	local box = Instance.new("Frame")
	box.Name = "ComboFx"
	box.BackgroundTransparency = 1
	box.AnchorPoint = Vector2.new(0.5, 0.5)
	box.Position = UDim2.fromScale(0.5, 0.5)
	box.Size = UDim2.fromScale(1, 1)
	box.Parent = frame
	local animate: Animate
	local restore = function() end
	local mood: Mood = { power = 0, color = color or WHITE }
	if style == "Fire" then
		animate = fire(box, text, mood)
	elseif style == "Hell" then
		animate = hell(box, text, mood)
	elseif style == "Frost" then
		animate = frost(box, text, mood)
	elseif style == "Sun" then
		animate = sun(box, text, mood)
	elseif style == "Gems" then
		animate = gems(box, text, mood)
	elseif style == "Infinity" then
		animate = infinity(box, text)
	elseif style == "Storm" then
		animate = storm(box, text)
	elseif style == "Nova" then
		animate = nova(box, text)
	elseif style == "Wings" then
		animate = wings(box, text)
	elseif style == "Void" then
		animate = void(box)
	elseif style == "Glitch" then
		animate = glitch(frame, box, text)
	else
		animate, restore = cosmic(frame, box, text)
	end
	active[frame] = { style = style, box = box, text = text, mood = mood, animate = animate, restore = restore }
end

-- Force de l'effet, de 0 (palier à peine atteint) à 1 (juste avant le suivant).
function ComboFx.power(frame: Frame, power: number)
	local layers = active[frame]
	if not layers then
		return
	end
	layers.mood.power = power
	if layers.style == "Glitch" then
		return -- ses copies du texte doivent garder la taille du texte
	end
	local size = (NEARS[layers.style] or NEAR) * (if GROWS[layers.style] then 1 + 0.2 * power else 1)
	layers.box.Position = UDim2.fromScale(0.5, 0.55) -- milieu du chiffre
	layers.box.Size = UDim2.fromScale(size, size)
end

-- Jauge du palier suivant : une parenthèse de chaque côté du chiffre, qui se remplit de bas en haut.
export type Gauge = { sides: { Frame }, fills: { ImageLabel }, gradients: { UIGradient }, shown: number }
function ComboFx.gauge(parent: Frame): Gauge
	local gauge: Gauge = { sides = {}, fills = {}, gradients = {}, shown = -1 }
	for side = 1, 2 do
		local holder = Instance.new("Frame")
		holder.Name = "Gauge"
		holder.BackgroundTransparency = 1
		holder.AnchorPoint = Vector2.new(if side == 1 then 1 else 0, 0.5)
		holder.Size = UDim2.fromScale(0.88 / 4, 0.88)
		holder.SizeConstraint = Enum.SizeConstraint.RelativeYY
		holder.Parent = parent
		for layer = 1, 2 do
			local image = picture(holder, SHEETS.Gauge)
			show(image, SHEETS.Gauge, 0, side == 2)
			image.Position = UDim2.fromScale(0.5, 0.5)
			image.Size = UDim2.fromScale(1, 1)
			image.ZIndex = layer
			if layer == 1 then -- le creux de la jauge
				image.ImageColor3 = Color3.new(0, 0, 0)
				image.ImageTransparency = 0.25
			else
				local gradient = Instance.new("UIGradient")
				gradient.Rotation = 90
				gradient.Parent = image
				table.insert(gauge.gradients, gradient)
				table.insert(gauge.fills, image)
			end
		end
		table.insert(gauge.sides, holder)
	end
	return gauge
end

-- `half` : demi-largeur du chiffre en pixels ; `level` : 0 à 1.
function ComboFx.fillGauge(gauge: Gauge, half: number, level: number, color: Color3)
	for i, holder in gauge.sides do
		holder.Position = UDim2.new(0.5, (if i == 1 then -1 else 1) * (half + 3), 0.55, 0)
	end
	for _, fill in gauge.fills do
		fill.ImageColor3 = color
	end
	gauge.shown = if level < gauge.shown or gauge.shown < 0 then level else gauge.shown + (level - gauge.shown) * 0.25
	local edge = math.clamp(1 - gauge.shown, 0.002, 0.997)
	local cut = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(edge, 1),
		NumberSequenceKeypoint.new(edge + 0.002, if gauge.shown > 0.004 then 0 else 1),
		NumberSequenceKeypoint.new(1, if gauge.shown > 0.004 then 0 else 1),
	})
	for _, gradient in gauge.gradients do
		gradient.Transparency = cut
	end
end

function ComboFx.step(clock: number)
	for frame, layers in active do
		if not frame:IsDescendantOf(game) then
			ComboFx.set(frame, nil) -- tête retirée : départ du joueur, réapparition
		elseif frame.Visible then
			layers.animate(clock, layers.text.TextTransparency)
		end
	end
end

-- La foudre tombe du ciel sur le joueur : deux images, puis plus rien.
local function thunder(at: Vector3)
	local spot = Instance.new("Attachment")
	spot.WorldPosition = at + Vector3.new(0, THUNDER / 2, 0)
	spot.Parent = workspace.Terrain
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromScale(THUNDER / 4, THUNDER)
	gui.LightInfluence = 0
	gui.Adornee = spot
	gui.Parent = spot
	local bolt = picture(gui, SHEETS.Storm)
	bolt.Position = UDim2.fromScale(0.5, 0.5)
	bolt.Size = UDim2.fromScale(4, 0.25) -- couché sur la planche, donc redressé
	bolt.Rotation = 90
	local strike = 2 * math.random(0, STRIKES - 1)
	show(bolt, SHEETS.Storm, strike)
	task.delay(0.12, show, bolt, SHEETS.Storm, strike + 1)
	task.delay(0.28, spot.Destroy, spot)
end

-- Entrée en scène d'un palier : `head`, position de la tête du joueur.
function ComboFx.entrance(style: Style, head: Vector3)
	local at = Vector3.new(head.X, Ballistics.arena().Y + 0.1, head.Z) -- au sol, même franchi en plein saut
	if style == "Infinity" then
		CharacterFx.ring(at, ColorSequence.new(ROSE, GOLD), 18, 0.6)
		task.delay(0.15, CharacterFx.ring, at + Vector3.new(0, 0.03, 0), ColorSequence.new(GOLD, ROSE), 12, 0.6)
	elseif style == "Storm" then
		-- La foudre, puis trois coups secs au sol.
		thunder(at)
		for i = 0, 2 do
			local color = ColorSequence.new(WHITE, VOLT[i % 2 + 1])
			task.delay(0.1 * i, CharacterFx.ring, at + Vector3.new(0, 0.03 * i, 0), color, 14 + 5 * i, 0.3)
		end
	elseif style == "Nova" then
		-- L'étoile s'effondre, puis explose en deux ondes.
		CharacterFx.ring(at, ColorSequence.new(BURN[2]), 16, 0.25, true)
		task.delay(0.25, CharacterFx.ring, at, ColorSequence.new(BURN[1], BURN[2]), 32, 0.7)
		task.delay(0.37, CharacterFx.ring, at + Vector3.new(0, 0.03, 0), ColorSequence.new(BURN[2], BURN[3]), 24, 0.8)
	elseif style == "Wings" then
		for i = 0, 2 do
			local color = ColorSequence.new(WHITE, ICE)
			task.delay(0.15 * i, CharacterFx.ring, at + Vector3.new(0, 0.03 * i, 0), color, 32 - 6 * i, 0.9)
		end
	elseif style == "Void" then
		-- Tout est aspiré, puis relâché.
		local colors = ColorSequence.new(PULL[1], PULL[3])
		CharacterFx.ring(at, colors, 28, 0.35, true)
		local above = at + Vector3.new(0, 0.03, 0) -- deux anneaux à la même hauteur scintilleraient
		task.delay(0.12, CharacterFx.ring, above, colors, 20, 0.25, true)
		task.delay(0.37, CharacterFx.ring, at, colors, 30, 0.7)
		task.delay(0.5, CharacterFx.ring, above, ColorSequence.new(PULL[2]), 24, 0.7)
	elseif style == "Glitch" then
		for i, color in { CYAN, MAGENTA, WHITE } do
			local jump = Vector3.new(math.random() - 0.5, 0.02 * i, math.random() - 0.5) * 3
			task.delay(0.09 * (i - 1), CharacterFx.ring, at + jump, ColorSequence.new(color), 22, 0.45)
		end
	else
		for i = 0, 2 do
			task.delay(0.18 * i, CharacterFx.ring, at + Vector3.new(0, 0.05 * i, 0), rainbow(i / 3), 24 + 6 * i, 0.9)
		end
	end
end

function ComboFx.start()
	local images = {}
	for _, sheet in SHEETS do
		if sheet.image ~= "" then
			table.insert(images, sheet.image)
		end
	end
	task.spawn(ContentProvider.PreloadAsync, ContentProvider, images) -- prêtes dès le premier x150
end

return ComboFx
