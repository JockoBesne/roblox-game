--!strict
-- Hub : classement des vagues infinies d'une arène (#224), à côté de la carte de son portail (Controllers/PortalCard).
-- Même style « Grand show » que les panneaux du hub (LeaderboardScreen) : ampoules, rayons, podium or, argent et bronze,
-- puis le reste du top 100 qui défile, et en bas la place du joueur.
-- Données : attribut Waves_<Theme> (ReplicatedStorage, Systems/Leaderboards) et WaveBest (Player, Systems/PlayerData).
-- Pas de init/start : une boîte à outils. Tout s'arrête quand le panneau est détruit.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Arenas = require(script.Parent.Arenas)
local AvatarFrame = require(script.Parent.AvatarFrame)
local Cartoon = require(script.Parent.Cartoon)
local Config = require(ReplicatedStorage.Shared.Config)
local Leaderboard = require(ReplicatedStorage.Shared.Util.Leaderboard)
local Texts = require(ReplicatedStorage.Shared.Texts)
local XPBar = require(script.Parent.XPBar)

local T = Texts.Arenas
local WHITE = Color3.new(1, 1, 1)
local BULB_ON, BULB_OFF = Cartoon.YELLOW[1]:Lerp(WHITE, 0.7), Color3.fromHex("a8611a")
local SHOWN = 10 -- lignes toujours dessinées, même libres
local INTRO = 0.45 -- secondes : arrivée d'une ligne du podium

local function pair(light: string, dark: string): Cartoon.Pair
	return { Color3.fromHex(light), Color3.fromHex(dark) }
end

-- Or, argent, bronze : la ligne, et les flammes derrière le nom (couleurs de LeaderboardScreen).
local PODIUM: { { plate: Cartoon.Pair, fire: Cartoon.Pair } } = {
	{ plate = pair("ffe97a", "ffa51f"), fire = pair("ff4d1f", "ffd23d") },
	{ plate = pair("f4f6ff", "9fa9c9"), fire = pair("2a6dff", "8ff0ff") },
	{ plate = pair("ffc08a", "c4703a"), fire = pair("e0245e", "ff9a5a") },
}

export type Size = {
	w: number,
	h: number,
	corner: number,
	head: { y: number, h: number, size: number },
	podium: { { y: number, h: number } },
	list: { y: number, h: number, row: number },
	you: { y: number, h: number, size: number },
	text: number, -- noms du podium
	band: number, -- bord aux ampoules
}

local WaveBoard = {}

local function decode(value: any): any
	if typeof(value) ~= "string" then
		return nil
	end
	local ok, result = pcall(HttpService.JSONDecode, HttpService, value)
	return if ok and typeof(result) == "table" then result else nil
end

-- Image de la planche de la barre d'XP, d'une seule couleur ; l'appelant la place.
local function sprite(parent: Instance, which: any, z: number, color: Color3): ImageLabel
	local image, tint = XPBar.picture(parent, which, Vector2.zero, 1, z, { WHITE, WHITE })
	tint:Destroy()
	image.ImageColor3 = color
	return image
end

-- Panneau de l'arène `i`, aux mesures `m`, posé dans `parent` (à placer par l'appelant).
function WaveBoard.build(parent: Instance, i: number, m: Size): Frame
	local player = Players.LocalPlayer
	local theme = Config.Arena.Order[i]
	local color = Arenas.color(i)
	local place = Arenas.placer(m.w, m.h)
	local wide = m.w - m.band * 2.8 -- largeur des lignes

	local board = Arenas.panel(parent, "WaveBoard", Cartoon.INK, UDim.new(0, m.corner), 3)

	-- Fond aux couleurs de l'arène : le CanvasGroup coupe les rayons qui tournent.
	local back = Instance.new("CanvasGroup")
	back.Name = "Back"
	back.BorderSizePixel = 0
	place(back, m.band, m.band, m.w - 2 * m.band, m.h - 2 * m.band)
	Cartoon.paint(back, { color:Lerp(Cartoon.INK, 0.45), Cartoon.WINDOW[2] })
	Cartoon.corner(back, UDim.new(0, m.corner * 0.6))
	back.Parent = board
	local rays = sprite(back, XPBar.RAYS, 1, color:Lerp(WHITE, 0.25))
	rays.ImageTransparency = 0.65
	rays.Position = UDim2.fromScale(0.5, 0.25)
	rays.Size = UDim2.fromScale(2, 2)
	rays.SizeConstraint = Enum.SizeConstraint.RelativeXX

	-- Ampoules, dans l'ordre du tour pour que la lumière coure.
	local bulbs: { ImageLabel } = {}
	local function bulb(x: number, y: number)
		local image = sprite(board, XPBar.GLOW, 2, BULB_ON)
		image.Position = UDim2.fromScale(x / m.w, y / m.h)
		image.Size = UDim2.fromScale(m.band * 1.5 / m.w, m.band * 1.5 / m.w)
		image.SizeConstraint = Enum.SizeConstraint.RelativeXX
		table.insert(bulbs, image)
	end
	local near, across, down = m.band / 2, 9, 13
	for n = 0, across - 1 do
		bulb(near + n * (m.w - m.band) / across, near)
	end
	for n = 0, down - 1 do
		bulb(m.w - near, near + n * (m.h - m.band) / down)
	end
	for n = 0, across - 1 do
		bulb(m.w - near - n * (m.w - m.band) / across, m.h - near)
	end
	for n = 0, down - 1 do
		bulb(near, m.h - near - n * (m.h - m.band) / down)
	end

	local head = Arenas.panel(board, "Header", Cartoon.YELLOW, UDim.new(0.3, 0), 3)
	Cartoon.paint(head, Cartoon.YELLOW, true)
	head.ZIndex = 4
	place(head, m.w * 0.16, m.head.y, m.w * 0.68, m.head.h)
	local title = Cartoon.label(head, "Title", T.Top, m.head.size, nil, 2.5)
	title.Position = UDim2.fromScale(0.05, 0.08)
	title.Size = UDim2.fromScale(0.9, 0.7)

	local holder = Instance.new("Frame") -- lignes, refaites quand le classement change
	holder.Name = "Rows"
	holder.BackgroundTransparency = 1
	holder.Size = UDim2.fromScale(1, 1)
	holder.ZIndex = 3
	holder.Parent = board

	local foot = Arenas.panel(board, "You", Cartoon.GREEN, UDim.new(0.3, 0), 3)
	Cartoon.paint(foot, Cartoon.GREEN, true)
	foot.ZIndex = 4
	place(foot, m.band * 1.4, m.you.y, wide, m.you.h)
	local you = Cartoon.label(foot, "Label", "", m.you.size, nil, 2)
	you.Position = UDim2.fromScale(0.03, 0.1)
	you.Size = UDim2.fromScale(0.94, 0.64)

	local scales: { UIScale } = {}
	local flames: { ImageLabel } = {}
	local crown: ImageLabel? = nil

	local function podium(rank: number, row: Leaderboard.Row?, nobody: string)
		local at, look = m.podium[rank], PODIUM[rank]
		local plate = if row then look.plate else Cartoon.ROW
		local root = Arenas.panel(holder, `Rank{rank}`, plate, UDim.new(0.22, 0), 3)
		Cartoon.paint(root, plate, true)
		root.AnchorPoint = Vector2.new(0.5, 0.5)
		place(root, m.w / 2, at.y + at.h / 2, wide, at.h)
		local scale = Instance.new("UIScale")
		scale.Parent = root
		scales[rank] = scale
		local inside = Arenas.placer(wide, at.h)
		local number = Cartoon.label(root, "Rank", tostring(rank), at.h * 0.6, nil, 2.5)
		inside(number, 4, at.h * 0.14, at.h * 0.5, at.h * 0.62)
		if not row then
			local free = Cartoon.label(root, "Free", nobody, m.text, Cartoon.MUTED, 1.5)
			inside(free, at.h * 0.7, at.h * 0.22, wide - at.h * 1.1, at.h * 0.5)
			return
		end
		local a = at.h * 0.72
		local photo = Instance.new("Frame")
		photo.Name = "Avatar"
		photo.BackgroundTransparency = 1
		photo.ZIndex = 3
		-- Portrait et bordure incrustés au début de l'écran sombre : rien ne passe sur le numéro ni sur le nom.
		local left, start = at.h * 0.6 + a + 6, at.h * 0.56
		local ring = a * 0.8
		local middle = (start + left) / 2 + 1
		inside(photo, middle - ring / 2, at.h * 0.12 + (a - ring) / 2, ring, ring)
		photo.Parent = root
		if row.u then
			AvatarFrame.mini(photo, row.u, row.b or 1)
		end
		if rank == 1 then
			local image = sprite(root, XPBar.CROWN, 5, Cartoon.YELLOW[1])
			inside(image, middle, at.h * 0.17, a * 0.5, a * 0.5)
			crown = image
		end
		-- Écran sombre dans la ligne : les flammes et le nombre y ressortent.
		local shade = { look.fire[1]:Lerp(Cartoon.INK, 0.6), Cartoon.INK }
		local screen = Arenas.panel(root, "Dark", shade, UDim.new(0.2, 0), 2)
		inside(screen, start, at.h * 0.1, wide - start - 7, at.h * 0.72)
		local dark = Instance.new("Frame") -- nom et nombre, après le portrait
		dark.Name = "Texts"
		dark.BackgroundTransparency = 1
		dark.ZIndex = 4
		inside(dark, left, at.h * 0.1, wide - left - 7, at.h * 0.72)
		dark.Parent = root
		local fire = XPBar.fire(dark, look.fire)
		fire.AnchorPoint = Vector2.new(0, 1)
		fire.Position = UDim2.fromScale(0.03, 0.86)
		fire.Size = UDim2.fromScale(0.6, 0.9)
		fire.ImageTransparency = 0.25
		local tint = fire:FindFirstChildOfClass("UIGradient")
		if tint then -- effacées vers le bas : pas de bande carrée sous le nom
			tint.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0),
				NumberSequenceKeypoint.new(0.5, 0.2),
				NumberSequenceKeypoint.new(0.9, 1),
				NumberSequenceKeypoint.new(1, 1),
			})
		end
		table.insert(flames, fire)
		local name = Cartoon.label(dark, "Name", row.n, m.text, nil, 2)
		name.TextXAlignment = Enum.TextXAlignment.Left
		name.ZIndex = 2
		name.Position = UDim2.fromScale(0.05, 0.2)
		name.Size = UDim2.fromScale(0.62, 0.6)
		local value = Cartoon.label(dark, "Value", XPBar.spaced(row.v), at.h, look.plate[1], 2.5)
		value.TextXAlignment = Enum.TextXAlignment.Right
		value.ZIndex = 2
		value.Position = UDim2.fromScale(0.68, 0.04)
		value.Size = UDim2.fromScale(0.28, 0.92)
	end

	local function small(list: ScrollingFrame, rank: number, row: Leaderboard.Row?, nobody: string)
		local h = m.list.row
		local fill = if rank % 2 == 0 then pair("5a48b8", "44358f") else pair("4b3ba0", "38297a")
		if row and row.u == player.UserId then
			fill = Cartoon.GREEN
		end
		local root = Arenas.panel(list, `Rank{rank}`, fill, UDim.new(0.3, 0), 0)
		root.LayoutOrder = rank
		-- Hauteur en part de la largeur : une part de la hauteur suivrait la longueur de la liste.
		root.Size = UDim2.fromScale(0.96, 1)
		local ratio = Instance.new("UIAspectRatioConstraint")
		ratio.AspectRatio = wide * 0.96 / h
		ratio.AspectType = Enum.AspectType.ScaleWithParentSize
		ratio.DominantAxis = Enum.DominantAxis.Width
		ratio.Parent = root
		local number = Cartoon.label(root, "Rank", tostring(rank), h * 0.7, Cartoon.YELLOW[1], 1.5)
		number.Position = UDim2.fromScale(0.02, 0.14)
		number.Size = UDim2.fromScale(0.12, 0.72)
		local color3 = if row then WHITE else Cartoon.MUTED
		local name = Cartoon.label(root, "Name", if row then row.n else nobody, h * 0.7, color3, 1.5)
		name.TextXAlignment = Enum.TextXAlignment.Left
		name.Position = UDim2.fromScale(0.17, 0.14)
		name.Size = UDim2.fromScale(0.58, 0.72)
		if row then
			local value = Cartoon.label(root, "Value", XPBar.spaced(row.v), h * 0.8, Cartoon.YELLOW[1], 1.5)
			value.TextXAlignment = Enum.TextXAlignment.Right
			value.Position = UDim2.fromScale(0.76, 0.1)
			value.Size = UDim2.fromScale(0.21, 0.8)
		end
	end

	local function render()
		local rows = decode(ReplicatedStorage:GetAttribute(`Waves_{theme}`)) :: { Leaderboard.Row }?
		local best = decode(player:GetAttribute("WaveBest"))
		local mine = best and best[theme]
		you.Text = Leaderboard.waveText(rows, player.UserId, if typeof(mine) == "number" then mine else 0)

		local old = holder:FindFirstChild("Others")
		local scrolled = if old and old:IsA("ScrollingFrame") then old.CanvasPosition else Vector2.zero
		holder:ClearAllChildren()
		table.clear(scales)
		table.clear(flames)
		crown = nil
		local nobody = if rows then Texts.LeaderboardFree else Texts.LeaderboardEmpty
		local known: { Leaderboard.Row } = rows or {}
		for rank = 1, #PODIUM do
			podium(rank, known[rank], nobody)
		end
		local list = Instance.new("ScrollingFrame")
		list.Name = "Others"
		list.BackgroundTransparency = 1
		list.BorderSizePixel = 0
		list.ScrollBarThickness = 4
		list.ScrollBarImageColor3 = Cartoon.YELLOW[1]
		list.ScrollingDirection = Enum.ScrollingDirection.Y
		list.CanvasSize = UDim2.new()
		list.AutomaticCanvasSize = Enum.AutomaticSize.Y
		place(list, m.band * 1.4, m.list.y, wide, m.list.h)
		list.Parent = holder
		local layout = Instance.new("UIListLayout")
		layout.SortOrder = Enum.SortOrder.LayoutOrder
		layout.Padding = UDim.new(0, 3)
		layout.Parent = list
		for rank = #PODIUM + 1, math.max(SHOWN, #known) do
			small(list, rank, known[rank], nobody)
		end
		task.defer(function() -- une fois la liste mesurée : on reste où le joueur lisait
			list.CanvasPosition = scrolled
		end)
	end
	render()

	local since = os.clock()
	local step = -1
	local links = {
		ReplicatedStorage:GetAttributeChangedSignal(`Waves_{theme}`):Connect(render),
		player:GetAttributeChangedSignal("WaveBest"):Connect(render),
		RunService.RenderStepped:Connect(function()
			local now = os.clock()
			if not board.Visible then
				since = now -- l'entrée en scène se rejoue à l'ouverture
				return
			end
			rays.Rotation = now * 9 % 360
			for rank, scale in scales do -- les lignes surgissent en dépassant un peu leur taille
				local p = math.clamp((now - since - rank * 0.1) / INTRO, 0, 1) - 1
				scale.Scale = math.max(0.01, 1 + 2.7 * p ^ 3 + 1.7 * p ^ 2)
			end
			if crown then
				crown.Rotation = -8 + 6 * math.sin(now * 2.2)
			end
			local tick = math.floor(now * XPBar.FIRE_RATE)
			if tick ~= step then
				step = tick
				for n, image in bulbs do
					image.ImageColor3 = if (n - tick // 3) % 4 < 2 then BULB_ON else BULB_OFF
				end
				for n, fire in flames do
					XPBar.fireStep(fire, tick + n * 5)
				end
			end
		end),
	}
	board.Destroying:Once(function()
		for _, link in links do
			link:Disconnect()
		end
	end)
	return board
end

return WaveBoard
