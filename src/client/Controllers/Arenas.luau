--!strict
-- Hub : les 5 arènes à l'écran (#224), dans l'ordre de Config.Arena.Order : portail dessiné, gains de l'entraînement,
-- et la page ARÈNES du menu Succès (Controllers/AchievementsMenu). Sert aussi à la carte des portails
-- (Controllers/PortalCard) et aux portails du décor (Controllers/ArenaPortals). Pas de init/start : une boîte à outils.
-- Mesures en pixels de la maquette, converties en part de la fenêtre : tout suit la taille de l'écran.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Badge = require(script.Parent.Badge)
local Cartoon = require(script.Parent.Cartoon)
local Config = require(ReplicatedStorage.Shared.Config)
local Level = require(ReplicatedStorage.Shared.Util.Level)
local Pass = require(ReplicatedStorage.Shared.Pass)
local Texts = require(ReplicatedStorage.Shared.Texts)

local T = Texts.Arenas
local ORDER = Config.Arena.Order
local WHITE = Color3.new(1, 1, 1)
local DARK_ROW: Cartoon.Pair = { Color3.fromHex("30265c"), Color3.fromHex("241c47") } -- carte d'une arène fermée
local SHADE: Cartoon.Pair = { Color3.fromHex("2c2548"), Color3.fromHex("1a1330") } -- intérieur d'un portail fermé

-- Couleur du portail de chaque arène dans le décor (blender/hub.luau).
local COLORS: { [string]: Color3 } = {
	Sport = Color3.fromHex("4fcb70"),
	Forest = Color3.fromHex("8fd14a"),
	Neon = Color3.fromHex("00e5ff"),
	Gladiator = Color3.fromHex("e8be6e"),
	Inferno = Color3.fromHex("ff5a14"),
}

-- Dessin de chaque arène (art/arenes/<Thème>.png, 512 × 512), publié dans le groupe, comme les cartes bonus
-- (Shared/CardArt). Vide : le dégradé de la couleur de l'arène à la place.
local IMAGES: { [string]: string } = {
	Sport = "rbxassetid://138276898985650",
	Forest = "rbxassetid://76308931965477",
	Neon = "rbxassetid://78938151881732",
	Gladiator = "rbxassetid://74269125922238",
	Inferno = "rbxassetid://89703133149625",
}

local ART, ARCH_ART = 512, 365 -- pixels : côté du dessin, et largeur du milieu montrée dans un portail
local GROUND = 0.945 / 1.6 -- hauteur visible de l'intérieur d'un portail, le reste est sous le sol

local Arenas = {}

-- La 1re arène est celle du départ : toujours ouverte. Les autres : attribut BestArena (Systems/PlayerData).
function Arenas.reached(i: number): boolean
	local best = Players.LocalPlayer:GetAttribute("BestArena")
	return i == 1 or (typeof(best) == "number" and best >= i)
end

function Arenas.color(i: number): Color3
	return COLORS[ORDER[i]]
end

-- Première vague jouée dans cette arène pendant une Coupe.
function Arenas.firstWave(i: number): number
	return (i - 1) * Config.Round.WavesPerArena + 1
end

function Arenas.name(i: number): string
	return if Arenas.reached(i) then Cartoon.upper(Texts.ArenaNames[ORDER[i]]) else T.Unknown
end

-- Place des éléments mesurés en pixels dans un cadre de w × h.
function Arenas.placer(w: number, h: number): (GuiObject, number, number, number, number) -> ()
	return function(gui, x, y, gw, gh)
		gui.Position = UDim2.fromScale(x / w, y / h)
		gui.Size = UDim2.fromScale(gw / w, gh / h)
	end
end

function Arenas.panel(parent: Instance, name: string, fill: Cartoon.Pair | Color3, corner: UDim, line: number): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.BorderSizePixel = 0
	if typeof(fill) == "Color3" then
		f.BackgroundColor3 = fill
	else
		Cartoon.paint(f, fill)
	end
	Cartoon.corner(f, corner)
	if line > 0 then
		Cartoon.outline(f, line)
	end
	f.Parent = parent
	return f
end

local function clear(parent: Instance, name: string): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.BackgroundTransparency = 1
	f.BorderSizePixel = 0
	f.Parent = parent
	return f
end

local function square(gui: GuiObject)
	local ratio = Instance.new("UIAspectRatioConstraint")
	ratio.Parent = gui
end

-- Dessin de l'arène, qui remplit son cadre (recadré au centre) ; assombri si elle est fermée. nil s'il n'est pas publié.
function Arenas.image(parent: Instance, i: number): ImageLabel?
	local id = IMAGES[ORDER[i]]
	if id == "" then
		return nil
	end
	local image = Instance.new("ImageLabel")
	image.Name = "Image"
	image.BackgroundTransparency = 1
	image.BorderSizePixel = 0
	image.Image = id
	image.ImageColor3 = if Arenas.reached(i) then WHITE else Color3.fromHex("3a3050")
	image.ScaleType = Enum.ScaleType.Crop
	image.Size = UDim2.fromScale(1, 1)
	image.Parent = parent
	return image
end

-- Portail : une forme ronde plus haute que son cadre, coupée au ras du sol. Fermé : gris, « ? » et cadenas.
function Arenas.arch(parent: Instance, i: number, k: number): Frame
	local open = Arenas.reached(i)
	local holder = clear(parent, "Arch")
	holder.ClipsDescendants = true
	local wall = Arenas.panel(holder, "Wall", if open then Cartoon.WHITE else Cartoon.GREY, UDim.new(0.5, 0), 3)
	wall.Position = UDim2.fromOffset(3, 3)
	wall.Size = UDim2.new(1, -6, 1.6, 0)
	local color = COLORS[ORDER[i]]
	local inside = Arenas.panel(
		holder,
		"Inside",
		if open then { color:Lerp(WHITE, 0.35), color:Lerp(Cartoon.INK, 0.5) } else SHADE,
		UDim.new(0.5, 0),
		2.5
	)
	inside.Position = UDim2.new(0.055, 3, 0.055, 3)
	inside.Size = UDim2.new(0.89, -6, 1.6, 0)
	-- Le dessin en deux morceaux : entier et arrondi (en haut, mais aussi en bas), puis sa moitié basse, droite, par-dessus.
	-- Un CanvasGroup arrondirait d'un coup, mais il ignore la coupe du cadre et garde ses coins carrés.
	for part = 1, 2 do
		local image = Arenas.image(inside, i)
		if image then
			image.ScaleType = Enum.ScaleType.Stretch
			image.ImageRectOffset = Vector2.new((ART - ARCH_ART) / 2, (part - 1) * ART / 2)
			image.ImageRectSize = Vector2.new(ARCH_ART, ART / part)
			image.Position = UDim2.fromScale(0, (part - 1) * GROUND / 2)
			image.Size = UDim2.fromScale(1, GROUND / part)
			if part == 1 then
				Cartoon.corner(image, UDim.new(0.5, 0))
			end
		end
	end
	if not open then
		local mark = Cartoon.label(holder, "Unknown", "?", 200, Cartoon.MUTED, 3 * k)
		mark.Position = UDim2.fromScale(0, 0.12)
		mark.Size = UDim2.fromScale(1, 0.46)
		local lock = Badge.icon(holder, "Lock", "Touch")
		lock.Position = UDim2.fromScale(0.5, 0.77)
		lock.Size = UDim2.fromScale(0.26, 0.26)
	end
	return holder
end

-- Coureur : une tête et 7 traits arrondis { x1, y1, x2, y2 }, en part de la pastille.
local RUNNER = {
	{ 0.62, 0.31, 0.5, 0.55 },
	{ 0.37, 0.37, 0.57, 0.39 },
	{ 0.57, 0.39, 0.77, 0.28 },
	{ 0.5, 0.55, 0.68, 0.65 },
	{ 0.68, 0.65, 0.74, 0.83 },
	{ 0.5, 0.55, 0.35, 0.7 },
	{ 0.35, 0.7, 0.2, 0.68 },
}

local function dot(parent: Instance, x: number, y: number, w: number, h: number): Frame
	local f = Instance.new("Frame")
	f.BorderSizePixel = 0
	f.BackgroundColor3 = WHITE
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Position = UDim2.fromScale(x, y)
	f.Size = UDim2.fromScale(w, h)
	Cartoon.corner(f, UDim.new(0.5, 0))
	f.Parent = parent
	return f
end

-- Pastille carrée : coureur sur vert (en jeu) ou lune sur bleu (AFK).
function Arenas.icon(parent: Instance, afk: boolean): Frame
	local pair = if afk then Cartoon.BLUE else Cartoon.GREEN
	local tile = Arenas.panel(parent, "Icon", pair, UDim.new(0.25, 0), 2)
	Cartoon.paint(tile, pair, true)
	tile.AnchorPoint = Vector2.new(0.5, 0.5)
	if not afk then
		dot(tile, 0.69, 0.165, 0.19, 0.19)
		for _, l in RUNNER do
			local dx, dy = l[3] - l[1], l[4] - l[2]
			local limb = dot(tile, (l[1] + l[3]) / 2, (l[2] + l[4]) / 2, math.sqrt(dx * dx + dy * dy) + 0.1, 0.1)
			limb.Rotation = math.deg(math.atan2(dy, dx))
		end
	else
		dot(tile, 0.48, 0.45, 0.6, 0.6)
		-- Un second rond, exactement de la couleur du fond derrière lui, creuse la lune.
		local hole = dot(tile, 0.63, 0.365, 0.49, 0.49)
		Cartoon.paint(hole, { pair[1], pair[1]:Lerp(pair[2], 0.72) })
	end
	return tile
end

-- Passe Or : la ligne AFK montre l'XP doublée (Pass.perks.Afk), et change dès l'achat.
-- Ligne « +N XP/min » (AFK) ou « +N XP/vague » (en jeu) avec sa pastille ; label : écrit aussi EN JEU ou AFK (carte des portails).
function Arenas.gain(parent: Instance, afk: boolean, i: number, label: boolean, maxSize: number): Frame
	local row = Arenas.panel(parent, if afk then "Afk" else "Play", Cartoon.WINDOW[2], UDim.new(0.28, 0), 2)
	local slot = clear(row, "Slot")
	slot.Size = UDim2.fromScale(1, 1)
	slot.SizeConstraint = Enum.SizeConstraint.RelativeYY
	local icon = Arenas.icon(slot, afk)
	icon.Position = UDim2.fromScale(0.5, 0.5)
	icon.Size = UDim2.fromScale(0.74, 0.74)
	local player = Players.LocalPlayer
	local function rate(): string
		local perk = if player:GetAttribute("GoldPass") == true then Pass.perks.Afk else 1
		local gain = if afk
			then string.format(T.Rate, Config.Training.AfkPerMinute[ORDER[i]] * perk)
			else string.format(T.WaveRate, Config.Score.PerWave * Config.Level.ArenaMultiplier[i])
		return (gain:gsub(" ", "\u{A0}")) -- espace insécable : tout sur une ligne
	end
	local xp = Cartoon.label(
		row,
		"XP",
		rate(),
		maxSize,
		if label or Arenas.reached(i) then Cartoon.YELLOW[1] else Cartoon.MUTED
	)
	if afk then
		local link = player:GetAttributeChangedSignal("GoldPass"):Connect(function()
			xp.Text = rate()
		end)
		row.Destroying:Once(function()
			link:Disconnect()
		end)
	end
	xp.Position = UDim2.fromScale(if label then 0.5 else 0.24, 0.14)
	xp.Size = UDim2.fromScale(if label then 0.46 else 0.73, 0.72)
	if label then
		xp.TextXAlignment = Enum.TextXAlignment.Right
		local text = Cartoon.label(row, "Kind", if afk then T.Afk else T.Play, maxSize)
		text.TextXAlignment = Enum.TextXAlignment.Left
		text.Position = UDim2.fromScale(0.21, 0.14)
		text.Size = UDim2.fromScale(0.28, 0.72)
	end
	return row
end

-- Mesures de la page (maquette 4 et 5) : fenêtre, cartes, portail, textes. Ordinateur, puis téléphone.
local BIG = {
	window = Vector2.new(1180, 650),
	card = { x = 24, y = 104, w = 213, h = 422, step = 229.75, corner = 18 },
	arch = { y = 14, w = 150, h = 198 },
	name = { y = 219, h = 50, size = 22 },
	bars = { y = 276, k = 1 },
	pill = { y = 274, h = 34, size = 17 },
	row = { x = 12, y = 318, h = 40, step = 48, size = 21 },
	progress = { x = 24, y = 542, w = 1132, h = 85 },
	k = 1,
}
local SMALL: typeof(BIG) = {
	window = Vector2.new(764, 345),
	card = { x = 14, y = 63, w = 140, h = 228, step = 149, corner = 11 },
	arch = { y = 8, w = 84, h = 98 },
	name = { y = 109, h = 29, size = 14 },
	bars = { y = 141, k = 0.56 },
	pill = { y = 140, h = 19, size = 12 },
	row = { x = 7, y = 164, h = 25, step = 29, size = 14 },
	progress = { x = 14, y = 299, w = 736, h = 35 },
	k = 0.6,
}

local function drawCard(page: Instance, i: number, m: typeof(BIG))
	local open = Arenas.reached(i)
	local w, h = m.card.w, m.card.h
	local card = Arenas.panel(page, ORDER[i], if open then Cartoon.ROW else DARK_ROW, UDim.new(0, m.card.corner), 3)
	Arenas.placer(m.window.X, m.window.Y)(card, m.card.x + (i - 1) * m.card.step, m.card.y, w, h)
	local place = Arenas.placer(w, h)

	local arch = Arenas.arch(card, i, m.k)
	arch.AnchorPoint = Vector2.new(0.5, 0)
	place(arch, w / 2, m.arch.y, m.arch.w, m.arch.h)
	local ratio = Instance.new("UIAspectRatioConstraint") -- écran plus large que la maquette : le portail reste droit
	ratio.AspectRatio = m.arch.w / m.arch.h
	ratio.Parent = arch

	local name = Cartoon.label(card, "Name", Arenas.name(i), m.name.size, if open then nil else Cartoon.MUTED)
	name.TextWrapped = true
	place(name, 6, m.name.y, w - 12, m.name.h)

	if open then -- 5 barres qui montent : plus l'arène est loin, plus elle rapporte
		local k = m.bars.k
		for n = 1, #ORDER do
			local bar =
				Arenas.panel(card, "Bar", if n <= i then Cartoon.YELLOW else Cartoon.WINDOW[2], UDim.new(0.3, 0), 2 * k)
			local size = 5 + 5 * n
			place(bar, w / 2 + (n * 20 - 67) * k, m.bars.y + (30 - size) * k, 14 * k, size * k)
		end
	else -- la vague à atteindre ; en jaune pour la prochaine arène
		local nextOne = Arenas.reached(i - 1)
		local pill =
			Arenas.panel(card, "Where", if nextOne then Cartoon.YELLOW else Cartoon.GREY, UDim.new(0.32, 0), 2.5)
		place(pill, m.row.x, m.pill.y, w - 2 * m.row.x, m.pill.h)
		local text = Cartoon.label(pill, "Text", string.format(T.Where, Arenas.firstWave(i)), m.pill.size, nil, 1.5)
		text.Position = UDim2.fromScale(0.05, 0.12)
		text.Size = UDim2.fromScale(0.9, 0.76)
	end

	for n, afk in { false, true } do
		local row = Arenas.gain(card, afk, i, false, m.row.size)
		place(row, m.row.x, m.row.y + (n - 1) * m.row.step, w - 2 * m.row.x, m.row.h)
	end
end

-- Bas de la page : niveau, barre d'XP, et ce que veulent dire les deux pastilles.
local function drawProgress(page: Instance, m: typeof(BIG))
	local small = m == SMALL
	local p = m.progress
	local band = Arenas.panel(page, "Progress", Cartoon.ROW, UDim.new(0, if small then 10 else 18), 3)
	Arenas.placer(m.window.X, m.window.Y)(band, p.x, p.y, p.w, p.h)
	local place = Arenas.placer(p.w, p.h)

	local saved = Players.LocalPlayer:GetAttribute("XP")
	local xp = if typeof(saved) == "number" then saved else 0
	local level = Level.of(xp)
	local from, to = Level.xpAt(level), Level.xpAt(level + 1)
	local text =
		Cartoon.label(band, "Level", string.format(T.Level, level), if small then 16 else 29, Cartoon.YELLOW[1])
	text.TextXAlignment = Enum.TextXAlignment.Left
	place(text, if small then 12 else 22, p.h * 0.2, if small then 62 else 116, p.h * 0.6)
	local barH = if small then 16 else 28
	local bar = Arenas.panel(band, "Bar", Cartoon.WINDOW[2], UDim.new(0.5, 0), 2)
	place(bar, if small then 78 else 146, (p.h - barH) / 2, if small then 190 else 270, barH)
	local progress = Level.progress(xp)
	local fill = Arenas.panel(bar, "Fill", Cartoon.GREEN, UDim.new(0.5, 0), 0)
	fill.Size = UDim2.fromScale(progress, 1)
	fill.Visible = progress > 0
	local count = if level >= Config.Level.Max then T.Max else string.format(T.XP, math.floor(xp - from), to - from)
	local countText = Cartoon.label(bar, "Text", count, if small then 12 else 18, nil, 1.5)
	countText.Position = UDim2.fromScale(0, 0.08)
	countText.Size = UDim2.fromScale(1, 0.84)

	if not small then
		local rule = Cartoon.label(band, "Rule", T.Rule, 21)
		rule.TextWrapped = true
		place(rule, 446, p.h * 0.15, 330, p.h * 0.7)
	end
	local size = if small then 22 else 40
	for n, afk in { false, true } do
		local x = if small then 560 + (n - 1) * 96 else 812 + (n - 1) * 178
		local icon = Arenas.icon(band, afk)
		place(icon, x + size / 2, p.h / 2, size, size)
		square(icon)
		local label = Cartoon.label(band, "Kind", if afk then T.Afk else T.Play, if small then 14 else 21)
		label.TextXAlignment = Enum.TextXAlignment.Left
		place(label, x + size + (if small then 6 else 10), p.h * 0.2, if small then 62 else 110, p.h * 0.6)
	end
end

-- Redessine la page ARÈNES (consultation seule) et renvoie le nombre d'arènes ouvertes.
function Arenas.draw(page: Instance, compact: boolean): number
	page:ClearAllChildren()
	local m = if compact then SMALL else BIG
	local open = 0
	for i in ORDER do
		drawCard(page, i, m)
		if Arenas.reached(i) then
			open += 1
		end
	end
	drawProgress(page, m)
	return open
end

return Arenas
