--!strict
-- Hub : panneau de recherche de partie, en haut de l'écran (Controllers/QueueView décide quand le montrer).
-- - À gauche, un petit portail : son vortex tourne, son anneau se vide, les secondes au milieu. Il s'emballe à la fin.
-- - Les places de la Coupe : la tête des joueurs qui attendent dans ce hub, « ? » pour ceux des autres serveurs, et une
--   lumière qui parcourt les places vides.
-- - Dessous, de quoi patienter (change toutes les FACT secondes, ou d'un appui) : prochain but, carte bonus, défi du jour,
--   conseil, champion de la semaine.
--   local panel = QueuePanel.new(gui, onLeave)
--   panel.show(visible) ; panel.update(joueurs dans la file, secondes restantes) souvent ; panel.reset() à l'entrée dans la file.
-- Pas de init/start : une boîte à outils.

local GuiService = game:GetService("GuiService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Arenas = require(script.Parent.Arenas)
local AvatarFrame = require(script.Parent.AvatarFrame)
local BonusData = require(ReplicatedStorage.Shared.BonusData)
local CardArt = require(ReplicatedStorage.Shared.CardArt)
local Cartoon = require(script.Parent.Cartoon)
local Config = require(ReplicatedStorage.Shared.Config)
local DailyTab = require(script.Parent.DailyTab)
local HubButtons = require(script.Parent.HubButtons)
local Images = require(script.Parent.Images)
local Juice = require(script.Parent.Juice)
local Level = require(ReplicatedStorage.Shared.Util.Level)
local PortalWindow = require(script.Parent.PortalWindow)
local Sounds = require(script.Parent.Sounds)
local Sparkles = require(script.Parent.Sparkles)
local Texts = require(ReplicatedStorage.Shared.Texts)

local QueuePanel = {}

local T = Texts.Queue
local WHITE = Color3.new(1, 1, 1)
local VIOLET, LIGHT, DEEP = Color3.fromHex("8b4dff"), Color3.fromHex("d9c2ff"), Color3.fromHex("2a1263")
local W, H = 640, 190 -- mesures du panneau (px, avant mise à l'échelle)
-- Bord droit du menu de gauche sur téléphone : px, plus une part de la hauteur de l'écran.
local MENU, MENU_WIDTH = 24, 0.763
local LEFT = 168 -- début de la colonne de droite
local WIDTH = W - LEFT - 18
local MEDAL = 164 -- diamètre du petit portail
local PLACE = 33 -- côté d'une place
local FACT = 4.5 -- secondes par information
local SOON = 3 -- secondes : la file est gelée (Queue/Ticket.FREEZE), le départ est sûr
local POP = TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
local SLIDE = TweenInfo.new(0.32, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)

export type Panel = {
	show: (visible: boolean) -> (),
	update: (count: number, left: number) -> (),
	reset: () -> (),
}
type Fact = { title: string, text: string, color: Color3, tile: (GuiObject) -> () }

local put = Arenas.placer(W, H)

local function pop(gui: GuiObject, from: number)
	local scale = gui:FindFirstChildOfClass("UIScale") or Instance.new("UIScale")
	scale.Parent = gui
	scale.Scale = from
	TweenService:Create(scale, POP, { Scale = 1 }):Play()
end

-- Anneau qui se vide : deux moitiés, chacune coupée par un dégradé qui tourne. Renvoie sa mise à jour (0 à 1).
local function ring(parent: Instance, thickness: number): (share: number) -> ()
	local halves = {}
	for side = 0, 1 do
		local clip = Instance.new("Frame")
		clip.BackgroundTransparency = 1
		clip.ClipsDescendants = true
		clip.Position = UDim2.new(0.5 * side, if side == 0 then -thickness else 0, 0, -thickness)
		clip.Size = UDim2.new(0.5, thickness, 1, 2 * thickness)
		clip.ZIndex = 6
		local circle = Instance.new("Frame")
		circle.BackgroundTransparency = 1
		circle.Position = UDim2.fromOffset(if side == 0 then thickness else -MEDAL / 2, thickness)
		circle.Size = UDim2.fromOffset(MEDAL, MEDAL)
		Cartoon.corner(circle, UDim.new(0.5, 0))
		local stroke = Cartoon.outline(circle, thickness, Cartoon.YELLOW[1])
		local cut = Instance.new("UIGradient")
		cut.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(0.499, 0),
			NumberSequenceKeypoint.new(0.5, 1),
			NumberSequenceKeypoint.new(1, 1),
		})
		cut.Parent = stroke
		circle.Parent = clip
		clip.Parent = parent
		halves[side] = cut
	end
	return function(share)
		local turn = 360 * math.clamp(share, 0, 1)
		-- La partie allumée part du haut, dans le sens d'une montre : la moitié droite, puis la gauche.
		halves[1].Rotation = math.min(turn, 180)
		halves[0].Rotation = math.max(turn, 180)
	end
end

local function champion(): (number?, string?)
	local raw = ReplicatedStorage:GetAttribute("Podium")
	local ok, rows = pcall(HttpService.JSONDecode, HttpService, if typeof(raw) == "string" then raw else "[]")
	local first = ok and typeof(rows) == "table" and rows[1]
	if first and typeof(first.u) == "number" and typeof(first.n) == "string" then
		return first.u, first.n
	end
	return nil, nil
end

local function icon(name: string): (GuiObject) -> ()
	return function(tile)
		local image = HubButtons.icon(tile, name)
		image.Position = UDim2.fromScale(0.5, 0.5)
		image.Size = UDim2.fromScale(0.86, 0.86)
	end
end

-- Ce qu'on montre pendant l'attente. Refait à chaque entrée dans la file : les cartes et le conseil changent.
local function facts(): { Fact }
	local list: { Fact } = {}
	local goal: number? = nil
	for i in Config.Arena.Order do
		if not goal and not Arenas.reached(i) then
			goal = i
		end
	end
	local target = goal
	if target then
		table.insert(list, {
			title = T.Goal,
			text = string.format(Texts.Arenas.Reach, Arenas.firstWave(target)),
			color = Arenas.color(target):Lerp(WHITE, 0.35),
			tile = function(tile)
				local image = Arenas.image(tile, target)
				if image then
					Cartoon.corner(image, UDim.new(0.2, 0))
				end
				local mark = Cartoon.label(tile, "Unknown", "?", 34, WHITE, 2.5)
				mark.ZIndex = 2
			end,
		})
	end

	local first = math.random(#BonusData.list)
	local arts = {}
	for n = 0, 1 do
		local bonus = BonusData.list[(first + n * 7) % #BonusData.list + 1]
		table.insert(arts, CardArt[bonus.id])
		table.insert(list, {
			title = `{T.Card} · {bonus.name}`,
			text = bonus.description,
			color = BonusData.rarityColors[bonus.rarity]:Lerp(WHITE, 0.3),
			tile = function(tile)
				local art = Instance.new("ImageLabel")
				art.BackgroundTransparency = 1
				art.Image = CardArt[bonus.id] or ""
				art.ScaleType = Enum.ScaleType.Crop
				art.Size = UDim2.fromScale(1, 1)
				Cartoon.corner(art, UDim.new(0.2, 0))
				art.Parent = tile
			end,
		})
	end

	task.spawn(Images.load, arts) -- prêts avant leur tour

	for _, slot in DailyTab.read() do
		if not slot.claimed and slot.progress < slot.challenge.goal then
			table.insert(list, 3, { -- entre les deux cartes
				title = `{T.Challenge} · {slot.progress}/{slot.challenge.goal}`,
				text = slot.challenge.description,
				color = Cartoon.GREEN[1],
				tile = icon("Star"),
			})
			break
		end
	end

	local tip = Texts.Help.Combos[math.random(#Texts.Help.Combos)]
	table.insert(list, { title = T.Tip, text = tip.text, color = Cartoon.BLUE[1], tile = icon(tip.icon) })

	local id, name = champion()
	if id and name then
		table.insert(list, {
			title = T.Champion,
			text = name,
			color = Cartoon.YELLOW[1],
			tile = function(tile)
				local head = Instance.new("Frame")
				head.BackgroundTransparency = 1
				head.AnchorPoint = Vector2.new(0.5, 0.5)
				head.Position = UDim2.fromScale(0.5, 0.5)
				head.Size = UDim2.fromScale(0.86, 0.86)
				head.Parent = tile
				AvatarFrame.mini(head, id, 1, true)
			end,
		})
	end
	return list
end

local function borderOf(player: Player): number
	local level = player:GetAttribute("Level")
	return Level.border(player:GetAttribute("AvatarBorder"), if typeof(level) == "number" then level else 1)
end

function QueuePanel.new(gui: ScreenGui, onLeave: () -> ()): Panel
	local panel = Arenas.panel(gui, "Panel", Cartoon.WINDOW, UDim.new(0, 24), 4)
	panel.AnchorPoint = Vector2.new(0.5, 0)
	panel.Size = UDim2.fromOffset(W, H)
	panel.Active = true
	panel.Visible = false
	local zoom = Instance.new("UIScale")
	zoom.Parent = panel
	local function fit(): number
		local screen = gui.AbsoluteSize
		return math.clamp(math.min(screen.X / 1250, screen.Y / 760), 0.62, 1.25)
	end
	-- Au centre ; sur téléphone, à droite du menu de gauche et de son bouton de groupe (Controllers/GroupButton).
	local function center()
		local screen = gui.AbsoluteSize
		local half = W * fit() / 2
		local x = screen.X / 2
		if workspace.CurrentCamera.ViewportSize.Y < 500 then
			x = math.max(x, math.min(MENU + screen.Y * MENU_WIDTH + half, screen.X - half - 6))
		end
		panel.Position = UDim2.fromOffset(x, 10)
	end
	center()
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		zoom.Scale = fit()
		center()
	end)

	-- Filet de lumière qui fait le tour, comme celui des portails.
	local edge = Instance.new("Frame")
	edge.BackgroundTransparency = 1
	edge.Position = UDim2.fromOffset(3, 3)
	edge.Size = UDim2.new(1, -6, 1, -6)
	Cartoon.corner(edge, UDim.new(0, 21))
	local gleam = Instance.new("UIGradient")
	gleam.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, VIOLET),
		ColorSequenceKeypoint.new(0.42, VIOLET),
		ColorSequenceKeypoint.new(0.5, WHITE),
		ColorSequenceKeypoint.new(0.58, VIOLET),
		ColorSequenceKeypoint.new(1, VIOLET),
	})
	gleam.Parent = Cartoon.outline(edge, 3, WHITE)
	edge.Parent = panel

	-- Le petit portail, plus haut que le panneau.
	local medal = Instance.new("Frame")
	medal.Name = "Portal"
	medal.AnchorPoint = Vector2.new(0.5, 0.5)
	medal.BackgroundColor3 = DEEP
	medal.Position = UDim2.fromOffset(72, H / 2)
	medal.Size = UDim2.fromOffset(MEDAL, MEDAL)
	medal.ZIndex = 5
	Cartoon.corner(medal, UDim.new(0.5, 0))
	Cartoon.outline(medal, 13)
	medal.Parent = panel
	local function swirl(which: Vector2, size: number, color: Color3, clear: number, z: number): ImageLabel
		local image = PortalWindow.cell(medal, "Swirl", which, MEDAL * size, color, z)
		image.Position = UDim2.fromScale(0.5, 0.5)
		image.ImageTransparency = clear
		return image
	end
	-- Les dessins sont ronds : ils tiennent dans le médaillon sans masque.
	local deep = swirl(PortalWindow.FULL, 0.99, VIOLET, 0, 1)
	local light = swirl(PortalWindow.EDGE, 1, LIGHT, 0.1, 2)
	local setRing = ring(medal, 8)
	local seconds = Cartoon.label(medal, "Seconds", "", 88, WHITE, 5)
	seconds.AnchorPoint = Vector2.new(0.5, 0.5)
	seconds.Position = UDim2.fromScale(0.5, 0.5)
	seconds.Size = UDim2.fromScale(0.7, 0.56)
	seconds.ZIndex = 7

	local title = Cartoon.label(panel, "Title", T.Searching, 30, WHITE, 2.5)
	title.TextXAlignment = Enum.TextXAlignment.Left
	put(title, LEFT, 15, 250, 34)
	local pill = Arenas.panel(panel, "Count", Cartoon.YELLOW, UDim.new(0.5, 0), 2.5)
	put(pill, LEFT + 260, 16, 74, 32)
	local total = Cartoon.label(pill, "Value", "", 24, WHITE, 2)
	total.Position = UDim2.fromScale(0.08, 0.08)
	total.Size = UDim2.fromScale(0.84, 0.84)
	local leave = Cartoon.button(panel, "Leave", Texts.QueueLeave, Cartoon.RED, 20)
	put(leave, W - 18 - 104, 13, 104, 38)
	leave.Activated:Connect(onLeave)

	-- Les places
	type Place = { frame: Frame, look: string }
	local places: { Place } = {}
	local step = (WIDTH - PLACE) / (Config.Queue.MaxPlayers - 1)
	for i = 1, Config.Queue.MaxPlayers do
		local frame = Instance.new("Frame")
		frame.Name = "Place"
		frame.AnchorPoint = Vector2.new(0.5, 0.5)
		frame.BackgroundColor3 = Cartoon.INK
		frame.BorderSizePixel = 0
		frame.Position = UDim2.fromOffset(LEFT + (i - 1) * step + PLACE / 2, 79)
		frame.Size = UDim2.fromOffset(PLACE, PLACE)
		Cartoon.corner(frame, UDim.new(0.5, 0))
		Cartoon.outline(frame, 2, Color3.fromHex("5a4a96"))
		frame.Parent = panel
		places[i] = { frame = frame, look = "" }
	end
	local function fill(place: Place, look: string, player: Player?)
		if place.look == look then
			return false
		end
		place.look = look
		local old = place.frame:FindFirstChild("Who")
		if old then
			old:Destroy()
		end
		if look == "" then
			return false
		end
		local who = Instance.new("Frame")
		who.Name = "Who"
		who.AnchorPoint = Vector2.new(0.5, 0.5)
		who.Position = UDim2.fromScale(0.5, 0.5)
		who.Size = UDim2.fromScale(1.12, 1.12)
		who.BackgroundTransparency = 1
		who.Parent = place.frame
		if player then
			AvatarFrame.mini(who, player.UserId, borderOf(player), true)
		else
			who.BackgroundTransparency = 0
			Cartoon.paint(who, Cartoon.VIOLET)
			Cartoon.corner(who, UDim.new(0.5, 0))
			Cartoon.label(who, "Unknown", "?", 24, WHITE, 2)
		end
		pop(place.frame, 0.3)
		return true
	end

	-- Informations : l'ancienne sort à gauche, la suivante entre à droite.
	local strip = Arenas.panel(panel, "Facts", Cartoon.ROW, UDim.new(0, 14), 2.5)
	put(strip, LEFT, 108, WIDTH, 66)
	strip.ClipsDescendants = true
	local list: { Fact } = {}
	local at, since = 0, 0
	local shown: Frame? = nil
	local dots: { Frame } = {}
	local function nextFact()
		since = os.clock()
		if #list == 0 then
			return
		end
		at = at % #list + 1
		local fact = list[at]
		local old = shown
		if old then
			local out = TweenService:Create(old, SLIDE, { Position = UDim2.fromScale(-1.05, 0) })
			out.Completed:Once(function()
				old:Destroy()
			end)
			out:Play()
		end
		local page = Instance.new("Frame")
		page.BackgroundTransparency = 1
		page.Position = UDim2.fromScale(1.05, 0)
		page.Size = UDim2.fromScale(1, 1)
		page.Parent = strip
		local tile = Arenas.panel(page, "Tile", fact.color:Lerp(Cartoon.INK, 0.45), UDim.new(0.2, 0), 2)
		tile.Position = UDim2.fromOffset(8, 7)
		tile.Size = UDim2.fromOffset(52, 52)
		fact.tile(tile)
		local head = Cartoon.label(page, "Head", fact.title, 16, fact.color, 1.5)
		head.TextXAlignment = Enum.TextXAlignment.Left
		head.Position = UDim2.fromOffset(72, 7)
		head.Size = UDim2.new(1, -150, 0, 18)
		local text = Cartoon.label(page, "Text", fact.text, 19, WHITE, 0)
		text.TextXAlignment = Enum.TextXAlignment.Left
		text.TextWrapped = true
		text.Position = UDim2.fromOffset(72, 26)
		text.Size = UDim2.new(1, -86, 0, 34)
		TweenService:Create(page, SLIDE, { Position = UDim2.new() }):Play()
		shown = page
		for i, dot in dots do
			dot.BackgroundTransparency = if i == at then 0 else 0.7
		end
	end
	local tap = Instance.new("TextButton")
	tap.Name = "Next"
	tap.BackgroundTransparency = 1
	tap.Text = ""
	tap.Size = UDim2.fromScale(1, 1)
	tap.ZIndex = 4
	tap.Parent = strip
	tap.Activated:Connect(function()
		Juice.say("UiTab")
		nextFact()
	end)

	local queue: { Player } = {} -- joueurs de ce hub dans la file, dans leur ordre d'arrivée ; moi d'abord
	local me = Players.LocalPlayer
	local lastSecond, ready = -1, false
	local full = 0 -- secondes restantes à l'entrée : l'anneau part plein, quelle que soit la durée de la file
	local wanted = false

	-- Vortex, filet et places vides : à chaque image, seulement quand le panneau se voit.
	local angle = 0
	RunService.RenderStepped:Connect(function(dt: number)
		if not panel.Visible or GuiService.ReducedMotionEnabled then
			return
		end
		angle += dt * (if ready then 4 else 1)
		deep.Rotation = -angle * 45 % 360
		light.Rotation = -angle * 80 % 360
		gleam.Rotation = angle * 60 % 360
		local wave = angle * 0.55 % 1.35 * #places -- la lumière cherche, de gauche à droite
		for i, place in places do
			local near = if place.look == "" then math.exp(-((i - wave) / 1.3) ^ 2) else 0
			place.frame.BackgroundColor3 = Cartoon.INK:Lerp(VIOLET, near)
		end
	end)

	local self = {}
	function self.show(visible: boolean)
		if visible == wanted then
			return
		end
		wanted = visible
		if visible then
			panel.Visible = true
			zoom.Scale = fit() * 0.6
			TweenService:Create(zoom, POP, { Scale = fit() }):Play()
		else
			local close = TweenService:Create(zoom, TweenInfo.new(0.12), { Scale = fit() * 0.8 })
			close.Completed:Once(function()
				panel.Visible = wanted
			end)
			close:Play()
		end
	end

	function self.reset()
		table.clear(queue)
		for _, place in places do
			fill(place, "")
		end
		ready, lastSecond, full = false, -1, 0
		title.Text = T.Searching
		title.TextColor3 = WHITE
		list, at = facts(), 0
		for _, dot in dots do
			dot:Destroy()
		end
		table.clear(dots)
		for i = 1, #list do
			local dot = Instance.new("Frame")
			dot.BorderSizePixel = 0
			dot.BackgroundColor3 = WHITE
			dot.Position = UDim2.new(1, -12 - (#list - i) * 11, 0, 9)
			dot.Size = UDim2.fromOffset(6, 6)
			dot.ZIndex = 3
			Cartoon.corner(dot, UDim.new(0.5, 0))
			dot.Parent = strip
			dots[i] = dot
		end
		nextFact()
	end

	-- Dans le même groupe que moi : même heure de départ.
	local function together(player: Player): boolean
		return player:GetAttribute("InQueue") == true
			and player:GetAttribute("QueueEndsAt") == me:GetAttribute("QueueEndsAt")
	end

	function self.update(count: number, left: number)
		for i = #queue, 1, -1 do
			if queue[i].Parent ~= Players or not together(queue[i]) then
				table.remove(queue, i)
			end
		end
		for _, player in Players:GetPlayers() do
			if together(player) and not table.find(queue, player) then
				table.insert(queue, if player == me then 1 else #queue + 1, player)
			end
		end
		local all = math.clamp(math.max(count, #queue), 0, #places)
		local arrived = false
		for i, place in places do
			local player = queue[i]
			local look = if player then `{player.UserId} {borderOf(player)}` elseif i <= all then "?" else ""
			arrived = fill(place, look, player) or arrived
		end
		if arrived and all > 1 then
			Sounds.play("Pop", 1 + all * 0.04) -- de plus en plus aigu : la salle se remplit
			pop(pill, 1.35)
		end
		total.Text = `{all}/{#places}`

		local second = math.max(0, math.ceil(left))
		local soon = left <= SOON
		full = math.max(full, left, 0.1)
		setRing(left / full)
		if second ~= lastSecond then
			lastSecond = second
			seconds.Text = tostring(second)
			seconds.TextColor3 = if soon then Cartoon.YELLOW[1] else WHITE
			pop(seconds, if soon then 1.7 else 1.15)
		end
		if soon and not ready then
			ready = true
			title.Text = T.Ready
			title.TextColor3 = Cartoon.YELLOW[1]
			pop(title, 1.3)
			Sparkles.burst(panel, Vector2.new(72 / W, 0.5), Cartoon.YELLOW, 8)
		end
		if os.clock() - since >= FACT then
			nextFact()
		end
	end
	return self
end

return QueuePanel
