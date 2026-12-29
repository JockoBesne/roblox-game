--!strict
-- Hub : fenêtre « Mes succès » en style cartoon (maquette Figma « Mes succès », badges animés de Controllers/Badge).
-- Familles à gauche avec leur avancement, médaillons de la famille au milieu, succès choisi en grand à droite :
-- condition, avancée (barre), titre qu'il donne et bouton pour le porter. Données : Controllers/Achievements.
-- Second onglet, ARÈNES : les 5 arènes, ce que leur entraînement rapporte et le niveau du joueur (Controllers/Arenas).
-- Pastille rouge sur le bouton et sur la famille : succès obtenus pas encore regardés (Achievements.isNew).
-- Ouverture : bouton SUCCÈS du menu de gauche (Controllers/HubButtons), ou AchievementsMenu.open(). Menu ouvert : le joueur ne bouge plus (Freeze).

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local AchievementList = require(ReplicatedStorage.Shared.Achievements)
local Achievements = require(script.Parent.Achievements)
local Arenas = require(script.Parent.Arenas)
local Badge = require(script.Parent.Badge)
local Cartoon = require(script.Parent.Cartoon)
local Config = require(ReplicatedStorage.Shared.Config)
local Freeze = require(script.Parent.Freeze)
local HubButtons = require(script.Parent.HubButtons)
local Juice = require(script.Parent.Juice)
local PassArt = require(script.Parent.PassArt)
local Sparkles = require(script.Parent.Sparkles)
local Texts = require(ReplicatedStorage.Shared.Texts)

local T = Texts.Achievements
local FILL = TweenInfo.new(0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.Out) -- barre d'avancée

-- Dessin de chaque onglet : celui d'un succès de la famille.
local FAMILY_ICONS: { [AchievementList.Family]: string } = {
	Waves = "LockedIn",
	Combo = "Unstoppable",
	Wins = "MainCharacter",
	Cups = "Veteran",
	Figures = "FirstFigure",
	Flawless = "Flawless",
	Arenas = "IntoTheWoods",
	Survival = "FullHouse",
	Balls = "JumpRope",
	Cards = "Jackpot",
	Levels = "Level50",
	Loyalty = "Day7",
	Social = "SquadUp",
	Hidden = "Lock",
}

local AchievementsMenu = {
	Place = "Hub", -- hub seulement (Shared/Bootstrap)
	open = function() end, -- remplacée par start(), une fois la fenêtre construite
}

local function box(parent: Instance, name: string): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.BackgroundTransparency = 1
	f.BorderSizePixel = 0
	f.Parent = parent
	return f
end

local function place(gui: GuiObject, x: number, y: number, w: number, h: number)
	gui.Position = UDim2.fromScale(x, y)
	gui.Size = UDim2.fromScale(w, h)
end

local function scroller(parent: Instance, name: string): ScrollingFrame
	local s = Instance.new("ScrollingFrame")
	s.Name = name
	s.BackgroundTransparency = 1
	s.BorderSizePixel = 0
	s.AutomaticCanvasSize = Enum.AutomaticSize.Y
	s.CanvasSize = UDim2.new()
	s.ScrollBarThickness = 6
	s.ScrollBarImageColor3 = Cartoon.YELLOW[1]
	s.ScrollingDirection = Enum.ScrollingDirection.Y
	s.Parent = parent
	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, 6)
	pad.PaddingLeft = UDim.new(0, 6)
	pad.PaddingRight = UDim.new(0, 14)
	pad.PaddingBottom = UDim.new(0, 10)
	pad.Parent = s
	return s
end

function AchievementsMenu.start()
	local player = Players.LocalPlayer
	while workspace.CurrentCamera.ViewportSize.Y <= 1 do
		task.wait()
	end
	-- ponytail: mise en page choisie une fois (téléphone en paysage ou non), comme la boutique.
	local compact = workspace.CurrentCamera.ViewportSize.Y < 500
	local columns = if compact then 3 else 4

	local gui = Instance.new("ScreenGui")
	gui.Name = "AchievementsMenu"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 12 -- comme la boutique : au-dessus du HUD du hub
	gui.Parent = player:WaitForChild("PlayerGui")

	local openButton = HubButtons.new(gui, "Achievements", T.Open, Cartoon.VIOLET, compact)
	local setNew = PassArt.badge(openButton)
	local function countNew()
		local count = 0
		for _, entry in Achievements.entries() do
			count += if Achievements.isNew(entry.achievement.id) then 1 else 0
		end
		setNew(count)
	end
	countNew()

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

	local radius = if compact then 14 else 24
	local window = Instance.new("Frame")
	window.Name = "Window"
	window.Active = true
	window.AnchorPoint = Vector2.new(0.5, 0.5)
	window.Position = UDim2.fromScale(0.5, 0.5)
	window.Size = if compact then UDim2.fromScale(0.94, 0.92) else UDim2.fromScale(0.9, 0.86)
	window.BorderSizePixel = 0
	window.Visible = false
	window.Parent = gui
	Cartoon.paint(window, Cartoon.WINDOW)
	Cartoon.corner(window, UDim.new(0, radius))
	Cartoon.outline(window, if compact then 3 else 5)
	if not compact then
		local ratio = Instance.new("UIAspectRatioConstraint")
		ratio.AspectRatio = 1180 / 650
		ratio.Parent = window
		local limit = Instance.new("UISizeConstraint")
		limit.MaxSize = Vector2.new(1300, 716)
		limit.Parent = window
	end
	local windowScale = Instance.new("UIScale")
	windowScale.Parent = window
	local animate = Juice.window(window, backdrop)
	local opened = false -- pendant la fermeture, window.Visible reste vrai

	-- Bandeau jaune : titre, total obtenu ; le bouton fermer rouge dépasse du coin.
	local headerH = if compact then 0.15 else 0.13
	local header = Cartoon.header(window, headerH, radius)
	local title = HubButtons.title(header, "Achievements", T.Title .. Texts.TitleMark, if compact then 0.31 else 0.385)
	local tabs: { [string]: TextButton } = {}
	for i, tab in { { id = "Badges", text = T.Open }, { id = "Arenas", text = Texts.Arenas.Tab } } do
		local b = Cartoon.button(header, tab.id, tab.text, Cartoon.ROW, 24)
		Juice.sound(b, "UiTab")
		Cartoon.withIcon(
			b,
			if tab.id == "Arenas" then Badge.icon(b, "Gladiator") else HubButtons.icon(b, "Achievements")
		)
		b.AnchorPoint = Vector2.new(0, 0.5)
		place(b, (if compact then 0.327 else 0.398) + (i - 1) * 0.156, 0.5, 0.14, 0.56)
		tabs[tab.id] = b
	end
	local total = Instance.new("Frame")
	total.Name = "Total"
	total.AnchorPoint = Vector2.new(1, 0.5)
	total.BorderSizePixel = 0
	place(total, 0.93, 0.5, if compact then 0.2 else 0.14, 0.56)
	total.Parent = header
	Cartoon.paint(total, Cartoon.ROW, true)
	Cartoon.corner(total, UDim.new(0.3, 0))
	Cartoon.outline(total, 3)
	local totalText = Cartoon.label(total, "Text", "", 26, Cartoon.YELLOW[1])
	place(totalText, 0.08, 0.16, 0.84, 0.6)
	local close = Cartoon.button(window, "Close", "X", Cartoon.RED, 30)
	close.AnchorPoint = Vector2.new(0.5, 0.5)
	close.SizeConstraint = Enum.SizeConstraint.RelativeYY
	close.Position = UDim2.new(1, -6, 0, 6)
	close.Size = UDim2.fromScale(headerH * 0.62, headerH * 0.62)
	close.Modal = true -- libère la souris tant que la fenêtre est ouverte

	-- Une page par onglet, de la taille de la fenêtre.
	local badgesPage = box(window, "BadgesPage")
	place(badgesPage, 0, 0, 1, 1)
	local arenasPage = box(window, "ArenasPage")
	place(arenasPage, 0, 0, 1, 1)
	arenasPage.Visible = false

	-- Corps : familles à gauche, médaillons au milieu, succès choisi à droite.
	local bodyY = headerH + 0.03
	local bodyH = 0.965 - bodyY
	local famW = if compact then 0.24 else 0.2
	local families = scroller(badgesPage, "Families")
	place(families, 0.015, bodyY, famW, bodyH)
	local famLayout = Instance.new("UIListLayout")
	famLayout.Padding = UDim.new(0, 8)
	famLayout.SortOrder = Enum.SortOrder.LayoutOrder
	famLayout.Parent = families

	local gridX = 0.015 + famW + 0.015
	local gridW = if compact then 0.4 else 0.45
	local grid = scroller(badgesPage, "Badges")
	place(grid, gridX, bodyY, gridW, bodyH)
	local gridLayout = Instance.new("UIGridLayout")
	gridLayout.SortOrder = Enum.SortOrder.LayoutOrder
	gridLayout.Parent = grid
	local function sizeCells()
		-- Taille sans le petit « pop » d'ouverture (UIScale), et jamais négative avant la première mise en page.
		local width = grid.AbsoluteSize.X / math.max(windowScale.Scale, 0.1) - 28
		local cell = math.max(math.floor((width - 12 * (columns - 1)) / columns), 1)
		gridLayout.CellPadding = UDim2.fromOffset(12, 14)
		gridLayout.CellSize = UDim2.fromOffset(cell, math.floor(cell * 1.3))
	end
	sizeCells()
	grid:GetPropertyChangedSignal("AbsoluteSize"):Connect(sizeCells)

	local detailX = gridX + gridW + 0.015
	local detail = Instance.new("Frame")
	detail.Name = "Detail"
	detail.BorderSizePixel = 0
	place(detail, detailX, bodyY, 0.985 - detailX, bodyH)
	detail.Parent = badgesPage
	Cartoon.paint(detail, Cartoon.ROW)
	Cartoon.corner(detail, UDim.new(0, if compact then 10 else 18))
	Cartoon.outline(detail, 3)
	local bigHolder = box(detail, "BigBadge")
	bigHolder.AnchorPoint = Vector2.new(0.5, 0)
	place(bigHolder, 0.5, 0.07, 0.62, 0.36)
	local bigRatio = Instance.new("UIAspectRatioConstraint")
	bigRatio.Parent = bigHolder
	local name = Cartoon.label(detail, "Name", "", 32, nil, 2.5)
	place(name, 0.05, 0.47, 0.9, 0.08)
	local tierTag = Instance.new("Frame")
	tierTag.Name = "Tier"
	tierTag.AnchorPoint = Vector2.new(0.5, 0)
	tierTag.BorderSizePixel = 0
	place(tierTag, 0.5, 0.56, 0.42, 0.055)
	tierTag.Parent = detail
	Cartoon.corner(tierTag, UDim.new(0.3, 0))
	Cartoon.outline(tierTag, 2)
	local tierText = Cartoon.label(tierTag, "Text", "", 16, nil, 1.5)
	place(tierText, 0.06, 0.12, 0.88, 0.74)
	local description = Cartoon.label(detail, "Description", "", 18, Cartoon.MUTED, 0)
	description.TextWrapped = true
	place(description, 0.06, 0.63, 0.88, 0.09)
	-- Barre d'avancée.
	local bar = Instance.new("Frame")
	bar.Name = "Progress"
	bar.BorderSizePixel = 0
	bar.BackgroundColor3 = Cartoon.WINDOW[2]
	place(bar, 0.08, 0.74, 0.84, 0.05)
	bar.Parent = detail
	Cartoon.corner(bar, UDim.new(0.5, 0))
	Cartoon.outline(bar, 2)
	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.BorderSizePixel = 0
	fill.Size = UDim2.fromScale(0, 1)
	fill.Parent = bar
	Cartoon.paint(fill, Cartoon.GREEN)
	Cartoon.corner(fill, UDim.new(0.5, 0))
	local barText = Cartoon.label(bar, "Text", "", 16, nil, 1.5)
	place(barText, 0, 0.1, 1, 0.8)
	local action = Cartoon.button(detail, "Action", "", Cartoon.GREEN, 24)
	Juice.sound(action, "UiEquip")
	place(action, 0.08, 0.84, 0.84, 0.11)

	local current: string = AchievementList.families[1].id
	local selected: string? = nil -- id du succès affiché à droite
	local recent: { [string]: boolean } = {} -- étiquette « nouveau » : tant qu'on reste sur la famille
	local shown: string? = nil -- le dernier dessiné à droite : un autre arrive avec une animation

	local function entryOf(id: string, entries: { Achievements.Entry }): Achievements.Entry?
		for _, entry in entries do
			if entry.achievement.id == id then
				return entry
			end
		end
		return nil
	end

	local function showDetail(entries: { Achievements.Entry })
		local entry = if selected then entryOf(selected, entries) else nil
		detail.Visible = entry ~= nil
		if not entry then
			return
		end
		local a = entry.achievement
		bigHolder:ClearAllChildren()
		local ratio = Instance.new("UIAspectRatioConstraint")
		ratio.Parent = bigHolder
		local big = Badge.new(bigHolder, a, entry.unlocked, entry.secret)
		big.Size = UDim2.fromScale(1, 1)
		name.Text = if entry.secret then T.Secret else Cartoon.upper(a.name)
		Cartoon.paint(tierTag, if entry.unlocked then Cartoon.YELLOW else Cartoon.GREY, true)
		tierText.Text = (T.Tiers :: any)[a.tier]
		description.Text = if entry.secret then T.SecretDescription else a.description
		bar.Visible = not entry.unlocked and not entry.secret
		local full = UDim2.fromScale(math.clamp(entry.progress, 0, 1), 1)
		if shown ~= a.id then
			shown = a.id
			Juice.cascade({ big, tierTag })
			fill.Size = UDim2.fromScale(0, 1)
			if entry.unlocked then
				local middle = bigHolder.AbsolutePosition + bigHolder.AbsoluteSize / 2 - detail.AbsolutePosition
				Sparkles.burst(detail, middle / detail.AbsoluteSize, Cartoon.YELLOW, 1)
			end
		end
		TweenService:Create(fill, FILL, { Size = full }):Play()
		fill.Visible = entry.progress > 0
		barText.Text = `{entry.value} / {a.goal}`

		local worn = player:GetAttribute("Title") == a.id
		action.Visible = true
		if not a.title then
			action.Visible = false
		elseif not entry.unlocked then
			Cartoon.paint(action, Cartoon.GREY, true)
			Cartoon.setText(action, T.Locked)
			Juice.enable(action, false)
		elseif worn then
			Cartoon.paint(action, Cartoon.BLUE, true)
			Cartoon.setText(action, T.Remove)
			Juice.enable(action, true)
		else
			Cartoon.paint(action, Cartoon.GREEN, true)
			Cartoon.setText(action, T.Wear)
			Juice.enable(action, true)
		end
	end

	local redraw: () -> ()
	redraw = function()
		if arenasPage.Visible then
			totalText.Text = `{Arenas.draw(arenasPage, compact)} / {#Config.Arena.Order}`
			return
		end
		local entries = Achievements.entries()
		local got = 0
		local perFamily: { [string]: { number } } = {}
		local news: { [string]: number } = {}
		local seen = {}
		for _, entry in entries do
			local a = entry.achievement
			if Achievements.isNew(a.id) then
				if a.family == current then
					recent[a.id] = true
					table.insert(seen, a.id)
				else
					news[a.family] = (news[a.family] or 0) + 1
				end
			end
		end
		if #seen > 0 then
			Achievements.see(seen)
			countNew()
		end
		for _, entry in entries do
			local f = perFamily[entry.achievement.family] or { 0, 0 }
			f[2] += 1
			if entry.unlocked then
				got += 1
				f[1] += 1
			end
			perFamily[entry.achievement.family] = f
		end
		totalText.Text = `{got} / {#entries}`

		for _, child in families:GetChildren() do
			if child:IsA("GuiButton") then
				child:Destroy()
			end
		end
		for order, family in AchievementList.families do
			local counts = perFamily[family.id] or { 0, 0 }
			local active = family.id == current
			local done = counts[1] == counts[2] and counts[2] > 0
			local b = Cartoon.button(
				families,
				family.id,
				"",
				if active then Cartoon.VIOLET elseif done then Cartoon.GREEN else Cartoon.ROW,
				18
			)
			b.LayoutOrder = order
			b.Size = UDim2.new(1, 0, 0, if compact then 40 else 52)
			local label = b:FindFirstChild("Label") :: TextLabel
			label.TextXAlignment = Enum.TextXAlignment.Left
			label.Text = family.name
			label.Position = UDim2.fromScale(0.48, 0.44)
			label.Size = UDim2.fromScale(0.5, 0.56)
			local icon = Badge.icon(b, FAMILY_ICONS[family.id])
			icon.Position = UDim2.fromScale(0.12, 0.45)
			icon.Size = UDim2.fromScale(0.78, 0.78)
			local count = Cartoon.label(b, "Count", `{counts[1]}/{counts[2]}`, 18, Cartoon.YELLOW[1], 1.5)
			count.AnchorPoint = Vector2.new(1, 0.5)
			count.Position = UDim2.fromScale(0.95, 0.44)
			count.Size = UDim2.fromScale(0.26, 0.5)
			count.TextXAlignment = Enum.TextXAlignment.Right
			PassArt.badge(b)(news[family.id] or 0)
			Juice.sound(b, "UiTab")
			b.Activated:Connect(function()
				current = family.id
				selected = nil
				table.clear(recent)
				grid.CanvasPosition = Vector2.zero
				local pad = GuiService.SelectedObject ~= nil
				redraw()
				Juice.cells(grid)
				if pad then -- manette : rester sur la famille choisie (le bouton a été refait)
					GuiService.SelectedObject = families:FindFirstChild(family.id) :: GuiObject?
				end
			end)
		end

		for _, child in grid:GetChildren() do
			if child:IsA("GuiButton") then
				child:Destroy()
			end
		end
		if selected == nil then
			for _, entry in entries do
				if entry.achievement.family == current then
					selected = entry.achievement.id
					break
				end
			end
		end
		local order = 0
		for _, entry in entries do
			local a = entry.achievement
			if a.family == current then
				order += 1
				local cell = Instance.new("TextButton")
				cell.Name = a.id
				cell.Text = ""
				cell.BackgroundTransparency = 1
				cell.LayoutOrder = order
				cell.Parent = grid
				local holder = box(cell, "Holder")
				holder.AnchorPoint = Vector2.new(0.5, 0)
				place(holder, 0.5, 0.04, 0.86, 0.66)
				local medal = Badge.new(holder, a, entry.unlocked, entry.secret)
				medal.AnchorPoint = Vector2.new(0.5, 0)
				medal.Position = UDim2.fromScale(0.5, 0)
				medal.Size = UDim2.fromScale(1, 1)
				local caption = Cartoon.label(
					cell,
					"Name",
					if entry.secret then T.Secret else Cartoon.upper(a.name),
					16,
					if entry.unlocked then nil else Cartoon.MUTED,
					1.5
				)
				place(caption, 0, 0.78, 1, 0.16)
				if recent[a.id] then
					local tag = PassArt.box(cell, "New", Cartoon.RED, true)
					tag.AnchorPoint = Vector2.new(0.5, 0.5)
					tag.Rotation = -8
					tag.ZIndex = 4
					place(tag, 0.3, 0.1, 0.56, 0.15)
					Cartoon.corner(tag, UDim.new(0.35, 0))
					Cartoon.outline(tag, 2.5)
					local text = Cartoon.label(tag, "Text", T.New, 18, nil, 1.5)
					text.ZIndex = 5
					place(text, 0.08, 0.12, 0.84, 0.7)
					Juice.alive(tag, "Beat", "Often")
				end
				Cartoon.corner(cell, UDim.new(0, 12))
				local ring = Instance.new("UIStroke") -- choisi : cadre blanc autour de la case
				ring.Name = "Chosen"
				ring.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
				ring.Color = Color3.new(1, 1, 1)
				ring.Thickness = 3
				ring.Enabled = selected == a.id
				ring.Parent = cell
				Juice.button(cell)
				Juice.sound(cell, "UiTab")
				cell.Activated:Connect(function()
					-- Seul le cadre change : les médaillons gardent leurs animations, la manette garde sa sélection.
					selected = a.id
					for _, other in grid:GetChildren() do
						local chosen = other:FindFirstChild("Chosen")
						if chosen and chosen:IsA("UIStroke") then
							chosen.Enabled = other == cell
						end
					end
					showDetail(Achievements.entries())
				end)
			end
		end
		showDetail(entries)
	end

	-- Médaillons détruits : leurs animations s'arrêtent tant qu'on ne les voit pas.
	local function clearBadges()
		for _, holder in { grid :: Instance, bigHolder } do
			for _, child in holder:GetChildren() do
				if child:IsA("GuiButton") or child:IsA("Frame") then
					child:Destroy()
				end
			end
		end
		shown = nil
	end

	local function showTab(id: string)
		arenasPage.Visible = id == "Arenas"
		badgesPage.Visible = not arenasPage.Visible
		title.Text = (if arenasPage.Visible then Texts.Arenas.Title else T.Title) .. Texts.TitleMark
		for tab, b in tabs do
			local on = tab == id
			local label = b:FindFirstChild("Label") :: TextLabel
			label.TextColor3 = if on then Color3.new(1, 1, 1) else Cartoon.MUTED
			Cartoon.paint(b, if on then Cartoon.VIOLET else Cartoon.ROW, true)
		end
		clearBadges()
		redraw()
		Juice.cells(grid)
	end
	for id, b in tabs do
		b.Activated:Connect(function()
			showTab(id)
		end)
	end

	action.Activated:Connect(function()
		local entry = if selected then entryOf(selected, Achievements.entries()) else nil
		if not entry or not entry.unlocked or not entry.achievement.title then
			return
		end
		Achievements.equipTitle(
			if player:GetAttribute("Title") == entry.achievement.id then "" else entry.achievement.id
		)
	end)

	local release: (() -> ())? = nil
	local function setOpen(visible: boolean)
		if opened == visible then
			return
		end
		opened = visible
		if visible then
			window.Visible = true -- avant de dessiner : la taille des cases se mesure
		else
			animate(false, clearBadges)
		end
		gui.DisplayOrder = if visible then 14 else 12 -- ouverte, elle couvre les boutons des autres menus
		openButton.Visible = not visible
		if visible then
			release = Freeze.hold("AchievementsOpen", function()
				setOpen(false)
			end)
			table.clear(recent)
			for _, entry in Achievements.entries() do -- quelque chose de neuf : on ouvre dessus
				if Achievements.isNew(entry.achievement.id) then
					current, selected = entry.achievement.family, entry.achievement.id
					for order, family in AchievementList.families do
						if family.id == current then
							local step = if compact then 48 else 60 -- bouton et écart
							families.CanvasPosition = Vector2.new(0, math.max(order - 3, 0) * step)
						end
					end
					break
				end
			end
			showTab("Badges")
			animate(true)
		else
			local chosen = GuiService.SelectedObject
			if chosen and chosen:IsDescendantOf(window) then
				GuiService.SelectedObject = nil -- manette : ne pas rester sur un bouton invisible
			end
			if release then
				release()
				release = nil
			end
		end
	end
	openButton.Activated:Connect(function()
		setOpen(true)
	end)
	AchievementsMenu.open = function()
		setOpen(true)
	end
	close.Activated:Connect(function()
		setOpen(false)
	end)
	backdrop.Activated:Connect(function()
		setOpen(false)
	end)

	local queued = false
	local function later()
		if opened and not queued then
			queued = true
			task.defer(function()
				queued = false
				if opened then
					redraw()
				end
			end)
		end
	end
	Achievements.changed.connect(later)
	Achievements.changed.connect(countNew)
	player:GetAttributeChangedSignal("BestArena"):Connect(later)
	player:GetAttributeChangedSignal("XP"):Connect(later)
	player:GetAttributeChangedSignal("Title"):Connect(function()
		if opened and badgesPage.Visible then
			showDetail(Achievements.entries()) -- seul le bouton du titre change
		end
	end)
end

return AchievementsMenu
