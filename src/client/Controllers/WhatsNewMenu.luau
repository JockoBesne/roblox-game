--!strict
-- Hub : fenêtre « What's new » (maquette FigCraft du 30/12/2026), ouverte devant le panneau d'infos (Controllers/InfoPanel).
-- Quatre onglets : la une, les mises à jour, les nouveaux objets, les évènements. Contenu : Shared/WhatsNew et l'évènement
-- réglé en direct (Systems/LiveEvent). Affichage seulement : rien n'est envoyé au serveur.
-- Pastille rouge sur un onglet : pas encore ouvert depuis l'arrivée dans le jeu.

local GroupService = game:GetService("GroupService")
local GuiService = game:GetService("GuiService")
local LocalizationService = game:GetService("LocalizationService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TeleportService = game:GetService("TeleportService")
local UserInputService = game:GetService("UserInputService")

local Arenas = require(script.Parent.Arenas)
local Cartoon = require(script.Parent.Cartoon)
local Catalog = require(ReplicatedStorage.Shared.Catalog)
local Config = require(ReplicatedStorage.Shared.Config)
local EventClock = require(ReplicatedStorage.Shared.Util.EventClock)
local Freeze = require(script.Parent.Freeze)
local HubButtons = require(script.Parent.HubButtons)
local ItemFilms = require(script.Parent.ItemFilms)
local Juice = require(script.Parent.Juice)
local PassArt = require(script.Parent.PassArt)
local Settings = require(script.Parent.Settings)
local Shop = require(script.Parent.Shop)
local Sparkles = require(script.Parent.Sparkles)
local Texts = require(ReplicatedStorage.Shared.Texts)
local WhatsNew = require(ReplicatedStorage.Shared.WhatsNew)
local XPBar = require(script.Parent.XPBar)

local T = Texts.WhatsNew
local INFO = Texts.InfoPanel
local GOLD = Cartoon.YELLOW[1]
local LEFT = Enum.TextXAlignment.Left

type Tab = "News" | "Updates" | "Items" | "Events"
local TABS: { { id: Tab, icon: string } } = {
	{ id = "News", icon = "Feedback" },
	{ id = "Updates", icon = "Ball" },
	{ id = "Items", icon = "Shop" },
	{ id = "Events", icon = "Flame" },
}
local KINDS: { [WhatsNew.Kind]: Cartoon.Pair } = { New = Cartoon.GREEN, Better = Cartoon.BLUE, Fixed = Cartoon.YELLOW }
local COLORS: { [string]: Cartoon.Pair } = { Blue = Cartoon.BLUE, Violet = Cartoon.VIOLET, Green = Cartoon.GREEN }

local W, H = 1144, 527 -- corps de la fenêtre sur la maquette, en pixels : tout y est placé, puis converti en parts
local GAP = 16
-- ponytail: oublié quand le joueur quitte le jeu ; à mettre dans la sauvegarde si les pastilles lassent
local SEEN = "WhatsNewSeen" -- réglage de téléportation : onglets déjà ouverts, séparés par des virgules

local WhatsNewMenu = {
	Place = "Hub", -- hub seulement (Shared/Bootstrap)
	-- Remplacées par start(), une fois la fenêtre construite.
	open = function() end,
	unread = function(): number -- choses pas encore vues, tous onglets compris
		return 0
	end,
}

-- L'évènement réglé en direct : son état, les secondes avant son début et son nom.
function WhatsNewMenu.event(): (EventClock.State, number, string)
	local name = ReplicatedStorage:GetAttribute("EventName")
	local state, left = EventClock.state(
		name,
		ReplicatedStorage:GetAttribute("EventStart"),
		ReplicatedStorage:GetAttribute("EventEnd"),
		workspace:GetServerTimeNow()
	)
	return state :: EventClock.State, left, tostring(name)
end

function WhatsNewMenu.countdown(seconds: number): string
	local days, hours, minutes = EventClock.split(seconds)
	if days > 0 then
		return string.format(INFO.InDays, days, hours)
	elseif hours > 0 then
		return string.format(INFO.InHours, hours, minutes)
	end
	return string.format(INFO.InMinutes, minutes)
end

-- Les dates veulent le code long : avec « fr » seul, Roblox répond en anglais.
local DATES: { [string]: string } = {
	en = "en-us",
	fr = "fr-fr",
	es = "es-es",
	pt = "pt-br",
	de = "de-de",
	it = "it-it",
	ru = "ru-ru",
	zh = "zh-cn",
	ko = "ko-kr",
	ja = "ja-jp",
	ar = "ar-001",
}

-- « January 9, 2027 » dans la langue choisie, sinon celle du compte ; vide si la date manque ou est mal écrite.
local function dayText(day: string?): string
	local date = if day then DateTime.fromIsoDate(day .. "T12:00:00Z") else nil
	return if date
		then date:FormatUniversalTime("LL", DATES[Settings.get().Language] or LocalizationService.RobloxLocaleId)
		else ""
end

function WhatsNewMenu.start()
	local player = Players.LocalPlayer
	while workspace.CurrentCamera.ViewportSize.Y <= 1 do
		task.wait()
	end
	local compact = workspace.CurrentCamera.ViewportSize.Y < 500 -- téléphone, comme les autres menus
	local short = workspace.CurrentCamera.ViewportSize.Y < 720 -- petit écran d'ordinateur : lignes plus serrées
	local radius = UDim.new(0, if compact then 10 else 18)
	local inner = UDim.new(0, if compact then 7 else 13)
	local stroke = if compact then 2 else 3
	local big = if compact then 0.62 else 1 -- taille des lettres

	local gui = Instance.new("ScreenGui")
	gui.Name = "WhatsNew"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 14 -- elle couvre les boutons des autres menus
	gui.Parent = player:WaitForChild("PlayerGui")

	local backdrop = Instance.new("TextButton")
	backdrop.Name = "Backdrop"
	backdrop.Text = ""
	backdrop.AutoButtonColor = false
	backdrop.Selectable = false
	backdrop.BackgroundColor3 = Color3.fromHex("0b0820")
	backdrop.BackgroundTransparency = 0.45
	backdrop.Size = UDim2.new(1, 0, 1, 60)
	backdrop.Position = UDim2.fromOffset(0, -60)
	backdrop.Visible = false
	backdrop.Parent = gui

	local window = Instance.new("Frame")
	window.Name = "Window"
	window.Active = true
	window.AnchorPoint = Vector2.new(0.5, 0.5)
	window.Position = UDim2.fromScale(0.5, 0.5)
	window.Size = if compact then UDim2.fromScale(0.94, 0.92) else UDim2.fromScale(0.9, 0.86)
	window.BorderSizePixel = 0
	window.Visible = false
	window.Parent = gui
	local corner = if compact then 14 else 24
	Cartoon.paint(window, Cartoon.WINDOW)
	Cartoon.corner(window, UDim.new(0, corner))
	Cartoon.outline(window, if compact then 3 else 5)
	if not compact then
		local ratio = Instance.new("UIAspectRatioConstraint")
		ratio.AspectRatio = 1180 / 650
		ratio.Parent = window
		local limit = Instance.new("UISizeConstraint")
		limit.MaxSize = Vector2.new(1300, 716)
		limit.Parent = window
	end
	local animate = Juice.window(window, backdrop)

	local headerH = if compact then 0.15 else 0.13
	local header = Cartoon.header(window, headerH, corner)
	HubButtons.title(header, "Star", T.Title, 0.305) -- la même étoile que sur la bulle du panneau
	local close = Cartoon.button(window, "Close", "X", Cartoon.RED, 30)
	close.AnchorPoint = Vector2.new(0.5, 0.5)
	close.SizeConstraint = Enum.SizeConstraint.RelativeYY
	close.Position = UDim2.new(1, -6, 0, 6)
	close.Size = UDim2.fromScale(headerH * 0.62, headerH * 0.62)
	close.Modal = true -- libère la souris tant que la fenêtre est ouverte

	local body = PassArt.box(window, "Body")
	PassArt.place(body, 18 / 1180, headerH + 0.028, W / 1180, 0.94 - headerH)

	-- Un cadre ou un bouton de la fenêtre, avec de quoi placer son contenu en pixels de maquette.
	type Place = (GuiObject, number, number, number, number) -> ()
	local function dress(card: GuiObject, name: string, pair: Cartoon.Pair)
		card.Name = name
		card.BorderSizePixel = 0
		Cartoon.paint(card, pair)
		Cartoon.corner(card, radius)
		Cartoon.outline(card, stroke)
	end
	local function panel(
		parent: Instance,
		name: string,
		pair: Cartoon.Pair,
		at: Place,
		x: number,
		y: number,
		w: number,
		h: number
	): (Frame, Place)
		local f = Instance.new("Frame")
		dress(f, name, pair)
		at(f, x, y, w, h)
		f.Parent = parent
		return f, Arenas.placer(w, h)
	end
	local function link(
		name: string,
		at: Place,
		x: number,
		y: number,
		w: number,
		h: number,
		go: () -> ()
	): (TextButton, Place)
		local b = Instance.new("TextButton")
		b.Text = ""
		dress(b, name, Cartoon.ROW)
		at(b, x, y, w, h)
		b.Parent = body
		Juice.button(b)
		Juice.sound(b, "UiTab")
		b.Activated:Connect(go)
		return b, Arenas.placer(w, h)
	end
	local function write(
		parent: Instance,
		name: string,
		value: string,
		size: number,
		color: Color3?,
		align: Enum.TextXAlignment?
	): TextLabel
		local l = Cartoon.label(parent, name, value, size * big, color, if size > 30 then stroke else stroke * 0.6)
		l.TextXAlignment = align or Enum.TextXAlignment.Center
		return l
	end
	local function plate(parent: Instance, name: string, value: string, size: number, pair: Cartoon.Pair): Frame
		local f = PassArt.box(parent, name, pair, true)
		Cartoon.corner(f, UDim.new(0.25, 0))
		Cartoon.outline(f, stroke)
		PassArt.place(write(f, "Label", value, size), 0.05, 0.08, 0.9, 0.7)
		return f
	end
	-- Case de couleur avec son dessin.
	local function tile(parent: Instance, pair: Cartoon.Pair, icon: string?): Frame
		local f = PassArt.box(parent, "Tile", pair)
		Cartoon.corner(f, inner)
		Cartoon.outline(f, stroke)
		if icon then
			local image = HubButtons.icon(f, icon)
			image.Position = UDim2.fromScale(0.5, 0.5)
			image.Size = UDim2.fromScale(0.82, 0.82)
		end
		return f
	end
	-- Fond vivant d'un cadre : un halo doux, coupé à ses bords, et des étoiles qui scintillent. À poser avant son contenu.
	local function shine(parent: Instance, x: number, y: number, size: number, fade: number)
		local sky = PassArt.box(parent, "Sky")
		sky.ClipsDescendants = true
		sky.Size = UDim2.fromScale(1, 1)
		PassArt.sprite(sky, "Glow", Cartoon.YELLOW, x, y, size).ImageTransparency = fade
		if not GuiService.ReducedMotionEnabled then
			Sparkles.twinkle(sky, if compact then 5 else 10, Cartoon.YELLOW, 1)
		end
	end
	local function scroller(parent: Instance, name: string, gap: number): ScrollingFrame
		local s = Instance.new("ScrollingFrame")
		s.Name = name
		s.BackgroundTransparency = 1
		s.BorderSizePixel = 0
		s.AutomaticCanvasSize = Enum.AutomaticSize.Y
		s.CanvasSize = UDim2.new()
		s.ScrollBarThickness = 6
		s.ScrollBarImageColor3 = GOLD
		s.ScrollingDirection = Enum.ScrollingDirection.Y
		s.Parent = parent
		local pad = Instance.new("UIPadding") -- les contours dépassent
		pad.PaddingTop, pad.PaddingBottom = UDim.new(0, 4), UDim.new(0, 6)
		pad.PaddingLeft, pad.PaddingRight = UDim.new(0, 4), UDim.new(0, 12)
		pad.Parent = s
		local list = Instance.new("UIListLayout")
		list.Padding = UDim.new(0, gap)
		list.SortOrder = Enum.SortOrder.LayoutOrder
		list.Parent = s
		return s
	end

	local opened = false
	local session = 0 -- compte les ouvertures : l'horloge d'une ouverture finie s'arrête
	local joined = false -- groupe rejoint, ou demande envoyée : ne plus proposer
	local version = 1
	local tick: () -> () = function() end -- remet l'évènement à l'heure, chaque seconde
	local showTab: (Tab) -> ()
	local setOpen: (boolean) -> ()
	local at = Arenas.placer(W, H)

	local function eventLine(): (string, string)
		local state, left, name = WhatsNewMenu.event()
		if state == "None" then
			return T.Tabs.Events, T.NoEvent
		end
		return name, if state == "Live" then INFO.Live else WhatsNewMenu.countdown(left)
	end

	-- Bouton du groupe, seulement pour qui peut le rejoindre ; `room` : fait de la place au bouton.
	local function groupButton(parent: Instance, room: (TextButton) -> ())
		if joined or game.CreatorType ~= Enum.CreatorType.Group then
			return -- copie locale : pas de groupe
		end
		local ok, member = pcall(player.IsInGroupAsync, player, game.CreatorId)
		if not ok or member or not parent.Parent then
			return
		end
		local join = Cartoon.button(parent, "Join", Texts.Group.Join, Cartoon.GREEN, 30 * big)
		room(join)
		local asking = false
		join.Activated:Connect(function()
			if asking then
				return
			end
			asking = true
			local answered, status = pcall(GroupService.PromptJoinAsync, GroupService, game.CreatorId)
			asking = false
			if answered and status ~= Enum.GroupMembershipStatus.None then
				joined = true
				join.Visible = false
			end
		end)
	end

	local function drawNews()
		local lw = 686
		local main, inMain = panel(body, "Main", Cartoon.ROW, at, 0, 0, lw, H)
		shine(main, 0.5, 0.7, 1.7, 0.72)
		local count = #Config.Arena.Order
		local step = (lw - 2 * GAP + 8) / count
		for i = 1, count do
			local strip = tile(main, Cartoon.WINDOW)
			inMain(strip, GAP + (i - 1) * step, GAP, step - 8, 290)
			local image = Arenas.image(strip, i)
			if image then
				image.ImageColor3 = Color3.new(1, 1, 1) -- la une : jamais assombrie, même pas encore atteinte
				Cartoon.corner(image, inner)
			end
		end
		inMain(write(main, "Out", INFO.Out, 60, GOLD), GAP, 318, lw - 2 * GAP, 74)
		inMain(write(main, "OutLine", INFO.OutLine, 34), GAP, 394, lw - 2 * GAP, 42)
		local news = write(main, "NewLine", INFO.NewLine, 26, Cartoon.MUTED)
		inMain(news, GAP, 446, lw - 2 * GAP, 62)
		task.spawn(groupButton, main, function(join)
			inMain(news, GAP, 446, 420, 62)
			inMain(join, 456, 446, 212, 62)
		end)

		local x, w, h = lw + GAP, W - lw - GAP, (H - 2 * GAP) / 3
		local function side(
			i: number,
			name: string,
			tab: Tab,
			title: string,
			line: string,
			pair: Cartoon.Pair,
			icon: string?
		)
			local b, inside = link(name, at, x, (i - 1) * (h + GAP), w, h, function()
				showTab(tab)
			end)
			local picture = tile(b, pair, icon)
			inside(picture, 12, 12, h - 24, h - 24)
			local head = write(b, "Title", title, 34, GOLD, LEFT)
			inside(head, h + 4, 24, w - h - 20, 48)
			local under = write(b, "Line", line, 24, nil, LEFT)
			inside(under, h + 4, 78, w - h - 20, 62)
			return picture, head, under
		end
		local update = WhatsNew.updates[1]
		side(1, "Update", "Updates", update.name, update.description, Cartoon.BLUE, "Ball")
		local first = Catalog.byId[WhatsNew.items[1]]
		local picture =
			side(2, "Items", "Items", string.format(T.ItemCount, #WhatsNew.items), first.name, Cartoon.WINDOW, nil)
		ItemFilms.show(picture, first.id, inner)
		local title, line = eventLine()
		local _, head, under = side(3, "Event", "Events", title, line, Cartoon.VIOLET, "Flame")
		tick = function()
			local name, value = eventLine()
			head.FontFace = Cartoon.fontFor(name) -- jamais traduit : son écriture peut différer de celle du jeu
			head.Text, under.Text = name, value
		end
	end

	local function drawUpdates()
		local alone = #WhatsNew.updates == 1 -- rien à choisir : la mise à jour prend toute la largeur
		local lw = if alone then -GAP else 286
		if not alone then
			local list = scroller(body, "Versions", if compact then 7 else 12)
			at(list, 0, 0, lw, H)
			for i, update in WhatsNew.updates do
				local b = Cartoon.button(
					list,
					update.id,
					update.name,
					if i == version then Cartoon.BLUE else Cartoon.ROW,
					26 * big
				)
				b.LayoutOrder = i
				b.Size = UDim2.new(1, 0, 0, if compact then 44 else 68)
				Juice.sound(b, "UiTab")
				b.Activated:Connect(function()
					version = i
					local pad = GuiService.SelectedObject ~= nil
					showTab("Updates")
					if pad then -- manette : rester sur la version choisie (le bouton a été refait)
						local again = body:FindFirstChild("Versions")
						GuiService.SelectedObject = again and again:FindFirstChild(update.id) :: GuiObject?
					end
				end)
			end
		end

		local update = WhatsNew.updates[version]
		local rw = W - lw - GAP
		local main, inMain = panel(body, "Main", Cartoon.ROW, at, lw + GAP, 0, rw, H)
		shine(main, 0.9, 0.1, 1.8, 0.75)
		local day = dayText(update.day)
		inMain(write(main, "Title", update.name, 48, GOLD, LEFT), 20, 10, rw * 0.58, 64)
		inMain(write(main, "Day", day, 24, Cartoon.MUTED, Enum.TextXAlignment.Right), rw * 0.62, 20, rw * 0.35, 44)
		local lines = scroller(main, "Lines", if compact then 5 else 8)
		inMain(lines, 10, 84, rw - 20, H - 96)
		for i, line in update.lines do
			local row = PassArt.box(lines, line.id)
			row.LayoutOrder = i
			row.Size = UDim2.new(1, 0, 0, if compact then 34 elseif short then 39 else 52)
			Cartoon.corner(row, UDim.new(0.2, 0))
			row.BackgroundColor3 = Color3.new(1, 1, 1)
			row.BackgroundTransparency = if i % 2 == 1 then 0.94 else 1
			PassArt.place(
				plate(row, "Kind", T.Kinds[line.kind], if compact then 17 else 22, KINDS[line.kind]),
				0.012,
				0.14,
				0.15,
				0.72
			)
			PassArt.place(
				write(row, "Text", line.description, if compact then 20 else 25, nil, LEFT),
				0.182,
				0.06,
				0.8,
				0.88
			)
		end
	end

	local function drawItems()
		local function shopLink(item: Catalog.Item): () -> ()
			return function()
				setOpen(false)
				Shop.open(item.category)
			end
		end
		local function price(
			parent: Instance,
			item: Catalog.Item,
			inside: Place,
			x: number,
			y: number,
			w: number,
			h: number
		)
			local holder = PassArt.box(parent, "Price")
			inside(holder, x, y, w, h)
			local label = write(holder, "Amount", XPBar.spaced(item.price), 26, GOLD, LEFT)
			PassArt.place(label, 0.44, 0, 0.56, 1)
			PassArt.place(Cartoon.coin(holder), 0.28, 0.5, 1.1, 1.1)
		end
		local function picture(parent: Instance, item: Catalog.Item): Frame
			local art = tile(parent, Shop.RARITY[item.rarity])
			ItemFilms.show(art, item.id, inner)
			return art
		end

		local lw = 372
		local first = Catalog.byId[WhatsNew.items[1]]
		local main, inMain = panel(body, "Main", Cartoon.ROW, at, 0, 0, lw, H)
		inMain(picture(main, first), 12, 12, lw - 24, 270)
		inMain(Shop.rarityTag(main, first.rarity), 22, 22, 124, 34)
		inMain(write(main, "Name", first.name, 46, GOLD), 14, 292, lw - 28, 62)
		inMain(write(main, "Category", Texts.ShopCategories[first.category], 24, nil, LEFT), 24, 362, 180, 40)
		price(main, first, inMain, 208, 362, 150, 40)
		local see = Cartoon.button(main, "See", T.SeeShop, Cartoon.GREEN, 32 * big)
		inMain(see, 18, 428, lw - 36, 76)
		see.Activated:Connect(shopLink(first))

		local w, h = (W - lw - 3 * GAP) / 3, (H - GAP) / 2
		for i = 2, math.min(#WhatsNew.items, 7) do
			local item = Catalog.byId[WhatsNew.items[i]]
			local column, line = (i - 2) % 3, (i - 2) // 3
			local x, y = lw + GAP + column * (w + GAP), line * (h + GAP)
			local b, inside = link(item.id, at, x, y, w, h, shopLink(item))
			inside(picture(b, item), 9, 9, w - 18, 156)
			inside(Shop.rarityTag(b, item.rarity), 15, 15, 104, 28)
			inside(write(b, "Name", item.name, 26), 8, 172, w - 16, 38)
			price(b, item, inside, (w - 130) / 2, 212, 130, 32)
		end
	end

	local function drawEvents()
		local lw = 709
		local main, inMain =
			panel(body, "Main", { Color3.fromHex("6a54dc"), Color3.fromHex("33246e") }, at, 0, 0, lw, H)
		-- Le joueur lui-même, sur des rayons, posé au bas du cadre.
		shine(main, 0.21, 0.62, 1.7, 0.45)
		local rays = PassArt.sprite(main, "Rays", Cartoon.YELLOW, 0.212, 0.6, 0.62) -- tout entiers dans le cadre
		rays.ImageTransparency = 0.4
		Juice.spin(rays, 40)
		local bust = Instance.new("ImageLabel")
		bust.Name = "Bust"
		bust.BackgroundTransparency = 1
		bust.Image = `rbxthumb://type=AvatarBust&id={player.UserId}&w=420&h=420`
		bust.ScaleType = Enum.ScaleType.Fit
		inMain(bust, 0, H - 300, 300, 300)
		bust.Parent = main

		local x, w = 290, lw - 290 - 22
		local banner = plate(main, "Banner", INFO.Next, 44, Cartoon.BLUE)
		inMain(banner, x, 22, w, 78)
		local name = write(main, "EventName", "", 96, GOLD)
		local limit = name:FindFirstChildOfClass("UITextSizeConstraint") :: UITextSizeConstraint
		-- Rien de prévu : l'invitation à rejoindre le groupe prend la place du compte à rebours.
		local calm = PassArt.box(main, "Calm")
		inMain(calm, x, 300, w, H - 300)
		local inCalm = Arenas.placer(w, H - 300)
		inCalm(write(calm, "NewLine", INFO.NewLine, 28, Cartoon.MUTED), 0, 0, w, 80)
		task.spawn(groupButton, calm, function(join)
			inCalm(join, w * 0.14, 100, w * 0.72, 76)
		end)
		local clock: { TextLabel } = {}
		local cells: { Frame } = {}
		local cw = (w - 2 * GAP) / 3
		for i, unit in { T.Days, T.Hours, T.Minutes } do
			local cell, inCell =
				panel(main, "Clock" .. i, Cartoon.WINDOW, inMain, x + (i - 1) * (cw + GAP), 342, cw, 160)
			local number = write(cell, "Number", "", 70)
			inCell(number, 6, 10, cw - 12, 96)
			inCell(write(cell, "Unit", unit, 24, Cartoon.MUTED), 6, 108, cw - 12, 40)
			table.insert(clock, number)
			table.insert(cells, cell)
		end
		tick = function()
			local state, left, title = WhatsNewMenu.event()
			local soon = state == "Soon"
			local live, none = state == "Live", state == "None"
			Cartoon.setText(banner, if live then INFO.Live elseif none then T.Tabs.Events else INFO.Next)
			Cartoon.paint(banner, if live then Cartoon.RED else Cartoon.BLUE, true) -- rouge : en direct, comme sur le panneau
			local value = if none then T.NoEvent else title
			name.FontFace = Cartoon.fontFor(value)
			name.Text = value
			name.TextColor3 = if none then Color3.new(1, 1, 1) else GOLD
			limit.MaxTextSize = (if none then 50 else 96) * big
			inMain(name, x, 112, w, if soon then 218 elseif none then 180 else 390)
			calm.Visible = none
			local days, hours, minutes = EventClock.split(left)
			for i, part in { days, hours, minutes } do
				clock[i].Text = if i == 1 then tostring(part) else string.format("%02d", part)
				cells[i].Visible = soon
			end
		end

		local rx, rw = lw + GAP, W - lw - GAP
		local side, inSide = panel(body, "Soon", Cartoon.ROW, at, rx, 0, rw, H)
		inSide(write(side, "Title", T.Soon, 38, GOLD), 14, 8, rw - 28, 56)
		local rowW, rowH = rw - 32, 134
		for i, entry in WhatsNew.soon do
			local row, inRow =
				panel(side, entry.id, Cartoon.WINDOW, inSide, GAP, 74 + (i - 1) * (rowH + 14), rowW, rowH)
			inRow(tile(row, COLORS[entry.color], entry.icon), 10, 10, rowH - 20, rowH - 20)
			inRow(write(row, "Name", entry.name, 28, nil, LEFT), rowH + 4, 20, rowW - rowH - 16, 44)
			inRow(write(row, "Line", entry.description, 22, Cartoon.MUTED, LEFT), rowH + 4, 66, rowW - rowH - 16, 52)
		end
	end

	local draw: { [Tab]: () -> () } = { News = drawNews, Updates = drawUpdates, Items = drawItems, Events = drawEvents }

	-- Onglets du bandeau, avec le nombre de choses pas encore vues.
	local seen: { [string]: boolean } = {}
	local kept = TeleportService:GetTeleportSetting(SEEN)
	if typeof(kept) == "string" then
		for _, id in kept:split(",") do
			seen[id] = true
		end
	end
	local fresh: { [string]: number } = { Updates = #WhatsNew.updates[1].lines, Items = #WhatsNew.items }
	local tabs: { [string]: { button: TextButton, badge: (number) -> () } } = {}
	for i, tab in TABS do
		local b = Cartoon.button(header, tab.id, T.Tabs[tab.id], Cartoon.ROW, 24)
		Juice.sound(b, "UiTab")
		if not compact then -- téléphone : le nom d'abord, en plus grand
			Cartoon.withIcon(b, HubButtons.icon(b, tab.icon))
		end
		b.AnchorPoint = Vector2.new(0, 0.5)
		PassArt.place(b, 0.315 + (i - 1) * 0.1585, 0.5, 0.148, 0.6)
		tabs[tab.id] = { button = b, badge = PassArt.badge(b) }
		b.Activated:Connect(function()
			version = 1
			showTab(tab.id)
		end)
	end

	function showTab(id: Tab)
		if not seen[id] then
			seen[id] = true
			local ids = {}
			for tab in seen do
				table.insert(ids, tab)
			end
			TeleportService:SetTeleportSetting(SEEN, table.concat(ids, ","))
		end
		for tab, entry in tabs do
			local on = tab == id
			local label = entry.button:FindFirstChild("Label") :: TextLabel
			label.TextColor3 = if on then Color3.new(1, 1, 1) else Cartoon.MUTED
			Cartoon.paint(entry.button, if on then Cartoon.BLUE else Cartoon.ROW, true)
			entry.badge(if seen[tab] then 0 else fresh[tab] or 0)
		end
		tick = function() end
		-- Manette : un bouton du corps va disparaître, la sélection revient sur l'onglet.
		local chosen = GuiService.SelectedObject
		if chosen and chosen:IsDescendantOf(body) then
			GuiService.SelectedObject = tabs[id].button
		end
		body:ClearAllChildren()
		draw[id]()
		tick()
		Juice.cells(body)
	end

	local release: (() -> ())? = nil
	function setOpen(visible: boolean)
		if opened == visible then
			return
		end
		opened = visible
		if visible then
			window.Visible = true
			release = Freeze.hold("WhatsNewOpen", function()
				setOpen(false)
			end)
			version = 1
			showTab("News")
			if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
				GuiService.SelectedObject = tabs.News.button
			end
			animate(true)
			session += 1
			local mine = session
			task.spawn(function()
				while opened and session == mine do
					task.wait(1)
					tick()
				end
			end)
			return
		end
		tick = function() end
		animate(false, function()
			body:ClearAllChildren() -- les mini-films s'arrêtent
		end)
		local chosen = GuiService.SelectedObject
		if chosen and chosen:IsDescendantOf(window) then
			GuiService.SelectedObject = nil -- manette : ne pas rester sur un bouton invisible
		end
		if release then
			release()
			release = nil
		end
	end
	close.Activated:Connect(function()
		setOpen(false)
	end)
	backdrop.Activated:Connect(function()
		setOpen(false)
	end)
	WhatsNewMenu.open = function()
		setOpen(true)
	end
	WhatsNewMenu.unread = function(): number
		local count = 0
		for tab, new in fresh do
			count += if seen[tab] then 0 else new
		end
		return count
	end
end

return WhatsNewMenu
