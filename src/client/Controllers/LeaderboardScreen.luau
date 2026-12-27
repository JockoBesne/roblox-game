--!strict
-- Dessin d'un panneau de classement du hub, style « Grand show » : ampoules tout autour, rayons et confettis DERRIÈRE
-- les lignes, trois grandes lignes or, argent et bronze (noms en flammes, scores géants), puis les places 4 à 10.
-- Ni titre ni succès : ils sont sur les cartes du podium du hub (#261).
-- Les données viennent de Controllers/Leaderboards. Pas de init/start : une boîte à outils.
-- Toute l'animation est calculée depuis l'heure dans `update` : loin ou hors de l'écran, on ne l'appelle pas.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local AvatarFrame = require(script.Parent.AvatarFrame)
local Cartoon = require(script.Parent.Cartoon)
local Config = require(ReplicatedStorage.Shared.Config)
local Leaderboard = require(ReplicatedStorage.Shared.Util.Leaderboard)
local Texts = require(ReplicatedStorage.Shared.Texts)
local XPBar = require(script.Parent.XPBar)

local LeaderboardScreen = {}

local W, H = 640, 720 -- dessin à cette taille, étiré sur l'écran de la carte (16 × 18 studs)
local BAND = 26 -- bord aux ampoules
local COUNT_TIME = 1.4 -- le score défile, puis « claque »
local ENCORE = 4 -- secondes entre deux éclats du score
local WHITE = Color3.new(1, 1, 1)
local BULB_ON, BULB_OFF = Cartoon.YELLOW[1]:Lerp(WHITE, 0.7), Color3.fromHex("a8611a")
LeaderboardScreen.FAR = 200 -- studs : plus loin, le panneau n'est ni affiché ni animé
local CONFETTI = { Cartoon.YELLOW[1], Cartoon.BLUE[1], Cartoon.GREEN[1], Cartoon.RED[1], Cartoon.VIOLET[1] }

local function pair(light: string, dark: string): Cartoon.Pair
	return { Color3.fromHex(light), Color3.fromHex(dark) }
end

-- plate : la ligne ; fire : flammes du nom et du score ; score : couleur des chiffres. Tailles en px du dessin.
type Look = {
	y: number,
	h: number,
	plate: Cartoon.Pair,
	fire: Cartoon.Pair,
	score: Color3,
	name: number,
	digits: number,
	stars: number,
}
local LEFT, WIDE = 44, 552 -- toutes les lignes
local PODIUM: { Look } = {
	{
		y = 128,
		h = 88,
		plate = pair("ffe97a", "ffa51f"),
		fire = pair("ff4d1f", "ffd23d"),
		score = Color3.fromHex("ffd83d"),
		name = 38,
		digits = 66,
		stars = 10,
	},
	{
		y = 224,
		h = 76,
		plate = pair("f4f6ff", "9fa9c9"),
		fire = pair("2a6dff", "8ff0ff"),
		score = Color3.fromHex("bfe9ff"),
		name = 32,
		digits = 54,
		stars = 7,
	},
	{
		y = 308,
		h = 68,
		plate = pair("ffc08a", "c4703a"),
		fire = pair("e0245e", "ff9a5a"),
		score = Color3.fromHex("ffb27a"),
		name = 29,
		digits = 47,
		stars = 6,
	},
}

-- border : niveau de la bordure du portrait (podium seulement ; nil = pas encore lue).
export type Entry = { name: string, userId: number?, value: number, border: number? }
type Star = { image: ImageLabel, angle: number, reach: number, size: number }
type Score = {
	holder: Frame,
	scale: UIScale,
	digits: { TextLabel },
	glow: ImageLabel,
	stars: { Star },
	shown: string,
	width: number,
	height: number,
}
type Row = {
	root: Frame,
	scale: UIScale?,
	name: TextLabel,
	value: TextLabel?, -- places 4 à 10
	-- Podium seulement
	look: Look?,
	content: Frame?, -- caché quand la place est libre
	free: TextLabel?,
	avatar: Frame?,
	crown: ImageLabel?,
	fire: ImageLabel?, -- sur le nom
	shine: UIGradient?,
	score: Score?,
	entry: Entry?,
}
type Flake = { frame: Frame, x: number, speed: number, phase: number, spin: number }
export type Screen = {
	lite: boolean,
	gui: SurfaceGui,
	rays: ImageLabel,
	flakes: { Flake },
	bulbs: { ImageLabel },
	shine: UIGradient,
	period: TextLabel,
	rows: { Row },
	you: TextLabel,
	since: number, -- début de l'entrée en scène
	step: number, -- dernière image des flammes et des ampoules
}

local function place(gui: GuiObject, x: number, y: number, w: number, h: number)
	gui.Position = UDim2.fromOffset(x, y)
	gui.Size = UDim2.fromOffset(w, h)
end

local function box(parent: Instance, name: string, x: number, y: number, w: number, h: number): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.BorderSizePixel = 0
	place(f, x, y, w, h)
	f.Parent = parent
	return f
end

-- Dessin de la planche de la barre d'XP, d'une seule couleur : sans dégradé, les dessins se regroupent mieux au rendu.
local function sprite(parent: Instance, which: any, x: number, y: number, size: number, z: number, color: Color3)
	local image, tint = XPBar.picture(parent, which, Vector2.new(x, y), size, z, { WHITE, WHITE })
	tint:Destroy()
	image.ImageColor3 = color
	return image
end

local function text(parent: Instance, name: string, max: number, stroke: number, x: number, y: number, w: number)
	local l = Cartoon.label(parent, name, "", max, WHITE, stroke)
	place(l, x, y, w, max)
	l.TextXAlignment = Enum.TextXAlignment.Left
	return l
end

-- Reflet blanc qui traverse `parent` : voir `sweep`.
local function glossOver(parent: GuiObject, corner: number): UIGradient
	local gloss = Instance.new("Frame")
	gloss.Name = "Shine"
	gloss.BorderSizePixel = 0
	gloss.Size = UDim2.fromScale(1, 1)
	gloss.ZIndex = 6
	gloss.Parent = parent
	Cartoon.corner(gloss, UDim.new(0, corner))
	local shine = Instance.new("UIGradient")
	shine.Rotation = 20
	shine.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.42, 1),
		NumberSequenceKeypoint.new(0.5, 0.4),
		NumberSequenceKeypoint.new(0.58, 1),
		NumberSequenceKeypoint.new(1, 1),
	})
	shine.Offset = Vector2.new(-1, 0)
	shine.Parent = gloss
	return shine
end

local function sweep(shine: UIGradient, now: number)
	shine.Offset = Vector2.new(-1 + 2 * math.min(1, now % 5 / 1.1), 0)
end

local function buildScore(parent: Frame, look: Look, x: number, y: number, w: number, lite: boolean): Score
	local h = look.digits
	local holder = box(parent, "Score", x + w / 2, y + h / 2, w, h)
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	holder.BackgroundTransparency = 1
	holder.ZIndex = 4
	local scale = Instance.new("UIScale")
	scale.Parent = holder
	local glow = sprite(holder, XPBar.GLOW, w / 2, h / 2, h, 1, look.fire[1])
	glow.Size = UDim2.fromOffset(w * 1.05, h * 1.7)
	local stars = {}
	for i = 1, if lite then look.stars // 2 else look.stars do
		stars[i] = {
			image = sprite(holder, XPBar.STAR, w / 2, h / 2, 1, 3, WHITE),
			angle = i * 2.4, -- angle d'or : réparties sans motif visible
			reach = 0.7 + 0.3 * math.random(),
			size = h * (0.3 + 0.2 * math.random()),
		}
	end
	return { holder = holder, scale = scale, digits = {}, glow = glow, stars = stars, shown = "", width = w, height = h }
end

local function buildPodium(parent: Frame, rank: number, lite: boolean): Row
	local look = PODIUM[rank]
	local h = look.h
	local root = box(parent, `Rank{rank}`, LEFT + WIDE / 2, look.y + h / 2, WIDE, h)
	root.AnchorPoint = Vector2.new(0.5, 0.5)
	root.ZIndex = 3
	Cartoon.paint(root, look.plate, true)
	Cartoon.corner(root, UDim.new(0, 18))
	Cartoon.outline(root, 5)
	local scale = Instance.new("UIScale")
	scale.Parent = root

	local free = Cartoon.label(root, "Free", Texts.LeaderboardFree, look.name, WHITE, 3)
	free.ZIndex = 4

	local content = box(root, "Content", 0, 0, WIDE, h)
	content.BackgroundTransparency = 1
	local number = Cartoon.label(content, "Rank", tostring(rank), h * 0.62, WHITE, 4)
	place(number, 6, h * 0.13, 44, h * 0.62)
	local a = h - 26
	-- Portrait et bordure incrustés au début de l'écran sombre : rien ne passe sur le numéro, le nom ni la ligne voisine.
	local left, start = 54 + a + 12, 50
	local tall = h - 22
	local ring = tall * 0.8
	local middle = (start + left) / 2 + 2
	local photo = box(content, "Avatar", middle - ring / 2, 9 + (tall - ring) / 2, ring, ring)
	photo.BackgroundTransparency = 1
	photo.ZIndex = 2
	local crown: ImageLabel? = nil
	if rank == 1 then
		crown = sprite(content, XPBar.CROWN, middle, 14, a * 0.5, 4, Cartoon.YELLOW[1])
	end

	-- Écran sombre dans la ligne : les flammes et les chiffres y ressortent.
	local inner = WIDE - left - 9
	local screen = box(content, "Dark", start, 7, WIDE - start - 9, tall)
	Cartoon.paint(screen, { look.fire[1]:Lerp(Cartoon.INK, 0.6), Cartoon.INK }) -- teinté par le rang
	Cartoon.corner(screen, UDim.new(0, 12))
	Cartoon.outline(screen, 3)
	local dark = box(content, "Texts", left, 7, inner, tall) -- nom et score, après le portrait
	dark.BackgroundTransparency = 1
	dark.ZIndex = 3
	local names = inner * 0.42
	local top = (tall - look.name) / 2 + 3
	local name = text(dark, "Name", look.name, 3.5, 12, top, names - 12)
	name.ZIndex = 3
	-- Flammèches qui dépassent à peine des lettres, effacées vers le bas : pas de bande carrée sous le nom.
	local fire = XPBar.fire(dark, look.fire)
	fire.AnchorPoint = Vector2.new(0, 1)
	fire.Position = UDim2.fromOffset(4, top + look.name * 0.95)
	fire.Size = UDim2.fromOffset(0, look.name * 1.35)
	fire.ZIndex = 2
	local tint = fire:FindFirstChildOfClass("UIGradient")
	if tint then
		tint.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(0.5, 0.1),
			NumberSequenceKeypoint.new(0.85, 1),
			NumberSequenceKeypoint.new(1, 1),
		})
	end
	local score = buildScore(dark, look, names + 4, (tall - look.digits) / 2, inner - names - 12, lite)
	return {
		root = root,
		scale = scale,
		name = name,
		look = look,
		content = content,
		free = free,
		avatar = photo,
		crown = crown,
		fire = fire,
		shine = glossOver(root, 18),
		score = score,
	}
end

-- Dans une image fixe (CanvasGroup) : contours et arrondis n'y coûtent rien de plus.
local function buildSmall(parent: Instance, rank: number): Row
	local root = box(parent, `Rank{rank}`, 4, (rank - 4) * 37 + 3, WIDE - 8, 31)
	Cartoon.paint(root, if rank % 2 == 0 then pair("5a48b8", "44358f") else pair("4b3ba0", "38297a"))
	Cartoon.corner(root, UDim.new(0, 10))
	Cartoon.outline(root, 3)
	local badge = box(root, "Badge", 5, 4, 40, 23)
	badge.BackgroundColor3 = Cartoon.INK
	Cartoon.corner(badge, UDim.new(0.5, 0))
	local number = Cartoon.label(badge, "Rank", tostring(rank), 20, WHITE, 0)
	number.TextColor3 = Cartoon.YELLOW[1]
	local value = text(root, "Value", 26, 3, 350, 2, 182)
	value.TextXAlignment = Enum.TextXAlignment.Right
	value.TextColor3 = Cartoon.YELLOW[1]
	return { root = root, name = text(root, "Name", 23, 3, 56, 4, 290), value = value }
end

function LeaderboardScreen.new(board: Leaderboard.Board, parent: Instance): Screen
	local lite = UserInputService.TouchEnabled -- téléphone : image plus petite, moitié moins de confettis et d'étoiles
	local red = board == "Wins"
	local ratio = if lite then 0.7 else 1
	local gui = Instance.new("SurfaceGui")
	gui.Name = `Leaderboard{board}`
	gui.ResetOnSpawn = false
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	gui.CanvasSize = Vector2.new(W, H) * ratio
	gui.LightInfluence = 0
	gui.MaxDistance = LeaderboardScreen.FAR
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = parent
	local canvas = box(gui, "Canvas", 0, 0, W, H)
	canvas.BackgroundColor3 = Cartoon.INK
	local zoom = Instance.new("UIScale")
	zoom.Scale = ratio
	zoom.Parent = canvas

	-- Fond : un CanvasGroup coupe ce qui tourne et dépasse (ClipsDescendants ne le fait pas).
	local back = Instance.new("CanvasGroup")
	back.Name = "Back"
	back.BorderSizePixel = 0
	back.ZIndex = 1
	place(back, BAND, BAND, W - 2 * BAND, H - 2 * BAND)
	back.Parent = canvas
	local paint = box(back, "Paint", 0, 0, W, H)
	Cartoon.paint(paint, if red then pair("6a2358", "1f1238") else pair("4a3aa8", "1b1438"))
	local rays = sprite(back, XPBar.RAYS, W / 2 - BAND, 190, 1150, 2, if red then Cartoon.RED[1] else Cartoon.YELLOW[1])
	rays.ImageTransparency = 0.6
	local flakes = {}
	for i = 1, if lite then 14 else 30 do
		local flake = box(back, "Confetti", 0, -20, 11, 11)
		flake.BackgroundColor3 = CONFETTI[i % #CONFETTI + 1]
		flake.ZIndex = 3
		flakes[i] = {
			frame = flake,
			x = math.random(0, W - 2 * BAND),
			speed = 45 + 50 * math.random(),
			phase = 10 * math.random(),
			spin = math.random(-120, 120),
		}
	end

	-- Ampoules, dans l'ordre du tour pour que la lumière coure.
	local bulbs = {}
	local function bulb(x: number, y: number)
		table.insert(bulbs, sprite(canvas, XPBar.GLOW, x, y, 36, 2, Cartoon.YELLOW[1]))
	end
	local across, down = 14, 16
	local near = BAND / 2
	for i = 0, across - 1 do
		bulb(near + i * (W - BAND) / across, near)
	end
	for i = 0, down - 1 do
		bulb(W - near, near + i * (H - BAND) / down)
	end
	for i = 0, across - 1 do
		bulb(W - near - i * (W - BAND) / across, H - near)
	end
	for i = 0, down - 1 do
		bulb(near, H - near - i * (H - BAND) / down)
	end

	local header = box(canvas, "Header", 56, 30, 528, 64)
	header.ZIndex = 3
	Cartoon.paint(header, if red then Cartoon.RED else Cartoon.YELLOW, true)
	Cartoon.corner(header, UDim.new(0, 18))
	Cartoon.outline(header, 5)
	local titled = Cartoon.label(header, "Title", Cartoon.upper(Texts.LeaderboardTitles[board]), 48, WHITE, 5)
	place(titled, 20, 5, 488, 48)
	titled.ZIndex = 2
	local shine = glossOver(header, 18)

	local pill = box(canvas, "Period", 210, 88, 220, 30)
	pill.Rotation = -2
	pill.ZIndex = 5
	Cartoon.paint(pill, Cartoon.WHITE)
	Cartoon.corner(pill, UDim.new(0.5, 0))
	Cartoon.outline(pill, 4)
	local period = Cartoon.label(pill, "Label", "", 20, Color3.fromHex("3d2a75"), 0)

	local rows = {}
	-- Lignes immobiles : dessinées une fois pour toutes dans une seule image.
	local list = Instance.new("CanvasGroup")
	list.Name = "Others"
	list.BackgroundTransparency = 1
	place(list, LEFT, 381, WIDE, 37 * 7 + 2)
	list.Parent = canvas
	list.ZIndex = 3
	for rank = 1, Config.Leaderboards.Shown do
		rows[rank] = if rank <= #PODIUM then buildPodium(canvas, rank, lite) else buildSmall(list, rank)
	end

	local footer = box(canvas, "You", 150, 647, 340, 42)
	footer.ZIndex = 4
	Cartoon.paint(footer, Cartoon.GREEN, true)
	Cartoon.corner(footer, UDim.new(0, 14))
	Cartoon.outline(footer, 5)
	local you = Cartoon.label(footer, "Label", "", 28, WHITE, 3)
	place(you, 10, 3, 320, 32)

	return {
		lite = lite,
		gui = gui,
		rays = rays,
		flakes = flakes,
		bulbs = bulbs,
		shine = shine,
		period = period,
		rows = rows,
		you = you,
		since = 0,
		step = -1,
	}
end

-- Un chiffre par case : ils sautent l'un après l'autre. Largeur recalculée quand le nombre de cases change.
local function showDigits(score: Score, value: string)
	if value == score.shown then
		return
	end
	local resize = #value ~= #score.shown
	score.shown = value
	for i = #score.digits + 1, #value do
		local digit = Cartoon.label(score.holder, "Digit", "", 100, WHITE, math.max(3, score.height / 14))
		digit.AnchorPoint = Vector2.new(0.5, 0.5)
		digit.ZIndex = 2
		score.digits[i] = digit
	end
	local units = 0
	for i = 1, #value do
		units += if value:sub(i, i) == Texts.ThousandsSeparator then 0.3 else 0.6
	end
	local size = math.min(score.height, score.width * 0.96 / math.max(units, 1))
	local x = score.width / 2 - units * size / 2
	for i, digit in score.digits do
		local char = value:sub(i, i)
		digit.Text = char
		local wide = if char == Texts.ThousandsSeparator then 0.3 else 0.6
		if resize and char ~= "" then
			digit.Size = UDim2.fromOffset(size, size)
		end
		digit:SetAttribute("X", x + wide * size / 2)
		x += wide * size
	end
end

-- entries : nil = classement indisponible. replay : rejoue l'entrée en scène (changement de période).
function LeaderboardScreen.show(screen: Screen, period: string, entries: { Entry }?, you: string, replay: boolean)
	screen.period.Text = Cartoon.upper(period)
	screen.you.Text = Cartoon.upper(you)
	if replay then
		screen.since = os.clock()
	end
	for rank, row in screen.rows do
		local entry = entries and entries[rank]
		row.entry = entry
		local nobody = if entries then Texts.LeaderboardFree else Texts.LeaderboardEmpty
		row.name.Text = if entry then entry.name else nobody
		row.name.TextColor3 = if entry then WHITE else Cartoon.MUTED
		if row.value then
			row.value.Text = if entry then XPBar.spaced(entry.value) else ""
		end
		local look = row.look
		if look and row.content and row.free and row.avatar then
			row.content.Visible = entry ~= nil
			row.free.Visible = entry == nil
			row.free.Text = nobody
			Cartoon.paint(row.root, if entry then look.plate else Cartoon.ROW, true)
			if entry and entry.userId then
				AvatarFrame.mini(row.avatar, entry.userId, entry.border or 1)
			end
		end
	end
end

-- Score d'un joueur du podium, `t` secondes après l'arrivée de sa plaque.
local function animateScore(score: Score, look: Look, value: number, t: number)
	local grow = math.clamp(t / COUNT_TIME, 0, 1)
	showDigits(score, XPBar.spaced(value * (1 - (1 - grow) ^ 3) + 0.5))
	local w, h = score.width, score.height
	-- Après le défilement : un grand coup, puis un petit toutes les ENCORE secondes.
	local after = t - COUNT_TIME
	local beat = after % ENCORE
	local hit = if after < 0 then 0 else math.exp(-beat * 6) * (if after < ENCORE then 1 else 0.45)
	score.scale.Scale = 1 + 0.55 * hit
	score.holder.Rotation = if after < 0 then math.sin(t * 55) * 2.5 * grow else math.sin(beat * 30) * 6 * hit
	score.glow.ImageTransparency = 0.3 - 0.3 * hit + 0.12 * math.sin(t * 4)
	for i, digit in score.digits do
		local jump = math.max(0, math.sin(t * 3.4 - i * 0.55)) ^ 6
		digit.Position = UDim2.fromOffset(digit:GetAttribute("X") :: number, h / 2 - jump * h * 0.2)
		local flash = math.max(0, 1 - math.abs((t * 9 - i) % 16 - 1)) -- un éclat blanc court d'un chiffre à l'autre
		digit.TextColor3 = look.score:Lerp(WHITE, math.max(flash, hit))
	end
	for i, star in score.stars do
		local reach, size
		if after >= 0 and beat < 0.8 then -- gerbe
			reach = star.reach * (1 - (1 - beat / 0.8) ^ 3)
			size = star.size * (1 - beat / 0.8) * 1.6
		else -- scintillement
			reach = star.reach
			size = if after < 0 then 0 else star.size * math.max(0, math.sin(t * 2.2 + i * 1.7)) ^ 3
		end
		star.image.Position = UDim2.fromOffset(
			w / 2 + math.cos(star.angle) * reach * w * 0.5,
			h / 2 + math.sin(star.angle) * reach * h * 0.62
		)
		star.image.Size = UDim2.fromOffset(size, size)
		star.image.Rotation = t * 50 + i * 30
	end
end

function LeaderboardScreen.update(screen: Screen)
	local now = os.clock()
	local t = now - screen.since
	sweep(screen.shine, now)
	local step = math.floor(now * XPBar.FIRE_RATE)
	local tick = step ~= screen.step
	if tick then
		screen.step = step
		for i, bulb in screen.bulbs do
			local on = (i - step // 3) % 4 < 2
			bulb.ImageColor3 = if on then BULB_ON else BULB_OFF
		end
	end
	if tick or not screen.lite then -- fond : redessiné en entier à chaque changement, donc moins souvent sur téléphone
		screen.rays.Rotation = now * 9 % 360
		local tall = H - 2 * BAND + 40
		for _, flake in screen.flakes do
			flake.frame.Position = UDim2.fromOffset(
				flake.x + math.sin(now * 1.6 + flake.phase) * 22,
				(now * flake.speed + flake.phase * 97) % tall - 20
			)
			flake.frame.Rotation = now * flake.spin % 360
			flake.frame.Size = UDim2.fromOffset(11, 3 + 9 * math.abs(math.cos(now * 3 + flake.phase)))
		end
	end

	local zoom = screen.gui.CanvasSize.X / W
	for rank, row in screen.rows do
		local own = t - (rank - 1) * 0.09
		if not row.look then -- places 4 à 10 : elles glissent depuis la gauche
			local p = (1 - math.clamp(own / 0.45, 0, 1)) ^ 3
			row.root.Position = UDim2.fromOffset(4 - p * W, row.root.Position.Y.Offset)
			continue
		end
		if row.scale then -- plaques : elles surgissent en dépassant un peu leur taille
			local p = math.clamp(own / 0.5, 0, 1) - 1
			row.scale.Scale = math.max(0.01, 1 + 2.7 * p ^ 3 + 1.7 * p ^ 2)
		end
		if row.shine then
			sweep(row.shine, now - rank * 0.25) -- le reflet descend de ligne en ligne
		end
		if row.entry and row.score then
			animateScore(row.score, row.look, row.entry.value, math.max(0, own - 0.3))
			if row.crown then
				row.crown.Rotation = -8 + 6 * math.sin(now * 2.2)
			end
			if tick and row.fire then
				local wide = math.min(row.name.Size.X.Offset, row.name.TextBounds.X / zoom) + 12
				XPBar.fireStep(row.fire, step + rank * 5)
				row.fire.Size = UDim2.fromOffset(wide, row.fire.Size.Y.Offset)
			end
		end
	end
end

return LeaderboardScreen
