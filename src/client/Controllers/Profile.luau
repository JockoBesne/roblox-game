--!strict
-- Hub : fenêtre « Ma carte », ouverte par le bouton MA CARTE à gauche, au-dessus du SHOP. Trois onglets :
-- - CARTE : la carte du joueur (Controllers/ProfileCard) et, à droite, ses succès à mettre en vitrine, ses titres,
--   le cadre de sa carte, la bordure de sa barre d'XP et celle de son portrait en partie.
-- - STATS : l'hexagone (Controllers/Hexagon), la barre de niveau et les chiffres de sa carrière, en quatre familles.
-- - VESTIAIRE : les cosmétiques possédés ; toucher équipe ou retire, vu tout de suite sur le vrai personnage. Emotes :
--   les emplacements de la roue (Controllers/EmoteWheel) sont au-dessus de la grille.
-- Pastille rouge sur MA CARTE, VESTIAIRE et la catégorie : objets pas encore regardés (Controllers/NewItems).
-- Profile.visit(joueur) : la même fenêtre sur la carte d'un autre joueur du hub et tous ses succès, sans rien pouvoir
-- changer (Controllers/PlayerCards l'ouvre).
-- Données : attributs du joueur (Types.luau). Le client demande (SetShowcase, SetBorder, EquipTitle, Equip…), le serveur
-- décide : l'écran ne change que quand les attributs changent.
-- Une page est construite quand on l'ouvre et détruite quand on la quitte : fermée, la fenêtre ne coûte rien.

local GuiService = game:GetService("GuiService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local AchievementList = require(ReplicatedStorage.Shared.Achievements)
local Achievements = require(script.Parent.Achievements)
local AchievementsMenu = require(script.Parent.AchievementsMenu)
local AvatarFrame = require(script.Parent.AvatarFrame)
local Badge = require(script.Parent.Badge)
local CardFrame = require(script.Parent.CardFrame)
local Cartoon = require(script.Parent.Cartoon)
local Catalog = require(ReplicatedStorage.Shared.Catalog)
local CharacterStage = require(script.Parent.CharacterStage)
local CoinOffer = require(script.Parent.CoinOffer)
local Config = require(ReplicatedStorage.Shared.Config)
local Equipped = require(ReplicatedStorage.Shared.Util.Equipped)
local Freeze = require(script.Parent.Freeze)
local HubButtons = require(script.Parent.HubButtons)
local Hexagon = require(script.Parent.Hexagon)
local ItemFilms = require(script.Parent.ItemFilms)
local Juice = require(script.Parent.Juice)
local Level = require(ReplicatedStorage.Shared.Util.Level)
local Net = require(ReplicatedStorage.Shared.Net)
local NewItems = require(script.Parent.NewItems)
local PassArt = require(script.Parent.PassArt)
local ProfileCard = require(script.Parent.ProfileCard)
local Shop = require(script.Parent.Shop)
local Sparkles = require(script.Parent.Sparkles)
local Texts = require(ReplicatedStorage.Shared.Texts)
local XPBar = require(script.Parent.XPBar)

local T = Texts.Profile

local Profile = {
	Place = "Hub", -- hub seulement (Shared/Bootstrap)
	visit = function(_target: Player) end, -- remplacée par start(), une fois la fenêtre construite
}

type TabId = string -- "Card", "Stats" ou "Wardrobe"
type View = {
	compact: boolean, -- téléphone en paysage
	bodyY: number, -- corps de la fenêtre, sous le bandeau (parts de la fenêtre)
	bodyH: number,
	scale: UIScale, -- petit « pop » d'ouverture de la fenêtre
}

local LAST_WAVE = Config.Round.WavesPerArena * #Config.Arena.Order
local BEST_COMBO = 500 -- pointe COMBO pleine : dernier palier de combo (Texts.ComboStreaks)
-- Du plus dur au plus facile : les plus beaux médaillons d'abord.
local TIER_ORDER = { Aura = 1, Hidden = 2, Gold = 3, Silver = 4, Bronze = 5 } :: { [AchievementList.Tier]: number }

local player = Players.LocalPlayer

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

local function panel(parent: Instance, name: string, view: View): Frame
	local p = box(parent, name)
	p.BackgroundTransparency = 0
	Cartoon.paint(p, Cartoon.ROW)
	Cartoon.corner(p, UDim.new(0, if view.compact then 10 else 18))
	Cartoon.outline(p, 3)
	return p
end

-- Range `holder` en cases sur la largeur de la liste `s` ; `ratio` : hauteur / largeur d'une case.
local function cellsOf(holder: Instance, s: ScrollingFrame, view: View, columns: number, ratio: number)
	local layout = Instance.new("UIGridLayout")
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.CellPadding = UDim2.fromOffset(12, 12)
	layout.Parent = holder
	local function size()
		-- Sans le « pop » d'ouverture, et jamais négatif avant la première mise en page.
		local width = s.AbsoluteSize.X / math.max(view.scale.Scale, 0.1) - 30
		local cell = math.max(math.floor((width - 12 * (columns - 1)) / columns), 1)
		layout.CellSize = UDim2.fromOffset(cell, math.max(math.floor(cell * ratio), 1))
	end
	size()
	s:GetPropertyChangedSignal("AbsoluteSize"):Connect(size)
end

local function scroller(parent: Instance): ScrollingFrame
	local s = Instance.new("ScrollingFrame")
	s.Name = "Grid"
	s.BackgroundTransparency = 1
	s.BorderSizePixel = 0
	s.AutomaticCanvasSize = Enum.AutomaticSize.Y
	s.CanvasSize = UDim2.new()
	s.ScrollBarThickness = 6
	s.ScrollBarImageColor3 = Cartoon.YELLOW[1]
	s.ScrollingDirection = Enum.ScrollingDirection.Y
	s.Parent = parent
	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, 8)
	pad.PaddingLeft = UDim.new(0, 8)
	pad.PaddingRight = UDim.new(0, 14)
	pad.PaddingBottom = UDim.new(0, 10)
	pad.Parent = s
	return s
end

-- Liste défilante en grille.
local function gridOf(parent: Instance, view: View, columns: number, ratio: number): ScrollingFrame
	local s = scroller(parent)
	cellsOf(s, s, view, columns, ratio)
	return s
end

local function decode(name: string): any
	local raw = player:GetAttribute(name)
	local ok, data = pcall(HttpService.JSONDecode, HttpService, if typeof(raw) == "string" then raw else "{}")
	return if ok and typeof(data) == "table" then data else {}
end

local function number(name: string): number
	local value = player:GetAttribute(name)
	return if typeof(value) == "number" and value == value then value else 0
end

-- Onglet choisi : violet ; les autres : discrets.
local function paintTab(b: TextButton, on: boolean)
	local label = b:FindFirstChild("Label") :: TextLabel
	label.TextColor3 = if on then Color3.new(1, 1, 1) else Cartoon.MUTED
	Cartoon.paint(b, if on then Cartoon.VIOLET else Cartoon.ROW, true)
end

-- CARTE ------------------------------------------------------------------------------------------------------------

local FRONT = 15 -- au-dessus d'une barre d'XP (Controllers/XPBar va jusqu'à 14)

-- Choisi : pastille verte dans le coin ; `size` en part de la hauteur de la case.
local function mark(parent: Instance, size: number): Frame
	local check = PassArt.mark(parent, "Check", "✓", Cartoon.GREEN)
	place(check, 0.93, size / 2 - 0.02, size, size)
	check.ZIndex = FRONT + 2
	local sign = check:FindFirstChild("Sign") :: TextLabel
	sign.ZIndex = FRONT + 2
	return check
end

-- Case choisie : contour blanc épais.
local function frameChosen(cell: Instance, on: boolean)
	local stroke = cell:FindFirstChildOfClass("UIStroke")
	if stroke then
		stroke.Color = if on then Color3.new(1, 1, 1) else Cartoon.INK
		stroke.Thickness = if on then 5 else 3
	end
end

-- Case du cadre de la carte : la carte du joueur en petit dans ce cadre, et le niveau qui le débloque.
local function cardSample(cell: TextButton, view: View, level: number, text: string, owned: boolean)
	local rim, accent, rainbow = XPBar.colors(level)
	Cartoon.paint(cell, Cartoon.WINDOW)
	local stage = box(cell, "Stage")
	stage.AnchorPoint = Vector2.new(0.5, 0.5)
	stage.SizeConstraint = Enum.SizeConstraint.RelativeYY
	place(stage, 0.5, 0.51, 0.62 * ProfileCard.RATIO, 0.62)
	local body = CardFrame.build(stage, level, if owned then "Lite" else "Still", true)
	local function part(parent: Instance, name: string, pair: Cartoon.Pair, round: number): Frame
		local f = PassArt.box(parent, name, pair)
		Cartoon.corner(f, UDim.new(round, 0))
		Cartoon.outline(f, 1.5)
		return f
	end
	local inner = part(body, "Inner", { accent[2]:Lerp(Cartoon.WINDOW[1], 0.35), Cartoon.WINDOW[2] }, 0.08)
	place(inner, 0.07, 0.05, 0.86, 0.9)
	local art = part(inner, "Art", accent, 0.1)
	place(art, 0.08, 0.06, 0.84, 0.5)
	local rays = PassArt.sprite(art, "Rays", { Color3.new(1, 1, 1), accent[1] }, 0.5, 0.5, 1)
	rays.ImageTransparency = 0.45
	local portrait = Instance.new("ImageLabel")
	portrait.Name = "Portrait"
	portrait.BackgroundTransparency = 1
	portrait.AnchorPoint = Vector2.new(0.5, 1)
	portrait.SizeConstraint = Enum.SizeConstraint.RelativeYY
	place(portrait, 0.5, 1, 0.96, 0.96)
	portrait.Image = `rbxthumb://type=AvatarBust&id={player.UserId}&w=150&h=150`
	portrait.Parent = art
	place(part(inner, "Ribbon", Cartoon.YELLOW, 0.35), 0.17, 0.5, 0.66, 0.11)
	for i = 1, 3 do -- la vitrine : trois petites médailles
		local dot = part(inner, "Medal", if rainbow then accent else rim, 0.5)
		dot.AnchorPoint = Vector2.new(0.5, 0.5)
		dot.SizeConstraint = Enum.SizeConstraint.RelativeYY
		place(dot, 0.2 + (i - 1) * 0.3, 0.72, 0.13, 0.13)
	end
	local plate = part(cell, "Level", accent, 0.4)
	plate.ZIndex = FRONT
	place(plate, 0.2, 0.845, 0.6, 0.12)
	local label = Cartoon.label(plate, "Text", text, 18)
	label.ZIndex = FRONT
	place(label, 0.06, 0.12, 0.88, 0.74)
	if view.compact then
		rays:Destroy() -- téléphone : cases trop petites pour le voir
	end
end

-- Largeur d'une case, sans ce que l'ouverture et le clic lui ajoutent.
local function cellWidth(cell: TextButton): number
	local layout = (cell.Parent :: Instance):FindFirstChildOfClass("UIGridLayout") :: UIGridLayout
	return layout.CellSize.X.Offset
end

-- Case de la barre d'XP : la vraie barre, en petit et sans animation.
local function barSample(cell: TextButton, level: number)
	Cartoon.paint(cell, Cartoon.WINDOW)
	local bar = XPBar.build(cell, level, true, true)
	bar.Position = UDim2.fromScale(0.5, 1)
	local fit = Instance.new("UIScale")
	fit.Parent = bar
	local function size()
		fit.Scale = cellWidth(cell) / (bar.Size.X.Offset + 60)
	end
	size()
	cell:GetPropertyChangedSignal("AbsoluteSize"):Connect(size)
end

-- Case de la bordure du portrait : le vrai portrait, animé si le joueur peut le porter.
local function avatarSample(cell: TextButton, level: number, owned: boolean, text: string?)
	Cartoon.paint(cell, Cartoon.WINDOW)
	local avatar = AvatarFrame.build(cell, level, level, if owned then "Lite" else "Still")
	avatar.Position = UDim2.fromScale(0.5, if text then 0.46 else 0.53)
	local fit = Instance.new("UIScale")
	fit.Parent = avatar
	local function size()
		fit.Scale = cellWidth(cell) / (AvatarFrame.SIZE + 40)
	end
	size()
	cell:GetPropertyChangedSignal("AbsoluteSize"):Connect(size)
	if text then
		local auto = Cartoon.label(cell, "Auto", text, 16)
		auto.ZIndex = FRONT
		place(auto, 0.05, 0.84, 0.9, 0.14)
	end
end

-- Choix d'une bordure (`field` : attribut CardBorder, BarBorder ou AvatarBorder). La première case suit le niveau ; celles des niveaux
-- pas encore atteints sont grisées. Renvoie la fonction qui remet le ✓ à jour.
local function borderCells(grid: ScrollingFrame, view: View, field: string): () -> ()
	local level = Level.of(number("XP"))
	local radius = UDim.new(0, if view.compact then 8 else 12)
	local marks: { [number]: GuiObject } = {}
	local nextFound = false -- le premier verrouillé dit combien de niveaux il manque
	local choices = table.clone(Level.borders)
	table.insert(choices, 1, 0)
	for i, choice in choices do
		local shown = if choice == 0 then level else choice
		local cell = Instance.new("TextButton")
		cell.Name = `Border{choice}`
		cell.Text = ""
		cell.BorderSizePixel = 0
		cell.AutoButtonColor = false -- verrouillée : aucune réaction
		cell.LayoutOrder = i
		cell.Parent = grid
		Cartoon.corner(cell, radius)
		Cartoon.outline(cell, 3)
		if field == "CardBorder" then
			cardSample(
				cell,
				view,
				shown,
				if choice == 0 then T.BorderAuto else string.format(T.Level, choice),
				choice <= level
			)
		elseif field == "AvatarBorder" then
			avatarSample(cell, shown, choice <= level, if choice == 0 then T.BorderAuto else nil)
		else
			barSample(cell, shown)
			if choice == 0 then
				local auto = Cartoon.label(cell, "Auto", T.BorderAuto, 16)
				auto.ZIndex = FRONT
				auto.TextXAlignment = Enum.TextXAlignment.Left
				place(auto, 0.04, 0.04, 0.6, 0.18)
			end
		end
		if choice <= level then
			marks[choice] = mark(cell, if field == "BarBorder" then 0.36 else 0.24)
			Juice.button(cell)
			cell.Activated:Connect(function()
				Net.fireServer("SetBorder", field, choice)
				Juice.say("UiEquip")
			end)
		else
			local own = cell:FindFirstChild("Level")
			if own then
				own:Destroy() -- le cadenas donne déjà le niveau
			end
			local veil = box(cell, "Locked")
			veil.BackgroundTransparency = 0.35
			veil.BackgroundColor3 = Cartoon.INK
			veil.Size = UDim2.fromScale(1, 1)
			veil.ZIndex = FRONT
			Cartoon.corner(veil, radius)
			local lock = Badge.icon(veil, "Lock", if nextFound then "Touch" else "Often")
			lock.ZIndex = FRONT + 1
			local wide = field == "BarBorder"
			place(lock, if wide then 0.2 else 0.5, if wide then 0.5 else 0.36, 0.42, 0.42)
			local text = string.format(T.Level, choice)
			if not nextFound then
				nextFound = true
				veil.BackgroundTransparency = 0.55
				Cartoon.outline(veil, 3, Cartoon.YELLOW[1])
				text ..= "\n" .. string.format(T.LevelsToGo, choice - level)
			end
			if not wide then -- plaque : le texte ne se mélange pas à l'aperçu dessous
				local plate = PassArt.box(veil, "Plate", Cartoon.WINDOW)
				plate.ZIndex = FRONT + 1
				Cartoon.corner(plate, UDim.new(0.2, 0))
				place(plate, 0.06, 0.61, 0.88, 0.33)
			end
			local need = Cartoon.label(veil, "Need", text, 20, Cartoon.YELLOW[1], 2)
			need.TextWrapped = true
			need.ZIndex = FRONT + 2
			place(
				need,
				if wide then 0.36 else 0.09,
				if wide then 0.2 else 0.63,
				if wide then 0.6 else 0.82,
				if wide then 0.6 else 0.29
			)
		end
	end
	return function()
		local worn = number(field)
		for choice, check in marks do
			check.Visible = choice == worn
			frameChosen(check.Parent :: Instance, choice == worn)
		end
	end
end

type Picker = string -- "Badges", "Titles", "CardBorder", "BarBorder" ou "AvatarBorder"

local function cardPage(page: Frame, view: View, openTrophies: () -> ()): () -> ()
	local holder = box(page, "CardHolder")
	place(holder, 0.02, view.bodyY, 0.36, view.bodyH)
	local card: ProfileCard.Card? = nil
	local cardBorder: unknown = nil -- cadre de la carte affichée

	local right = panel(page, "Picker", view)
	place(right, 0.4, view.bodyY, 0.58, view.bodyH)
	local pickers: { { id: Picker, text: string, icon: string } } = {
		{ id = "Badges", text = T.Badges, icon = "Medal" },
		{ id = "Titles", text = T.Ranks, icon = "Ribbon" },
		{ id = "CardBorder", text = T.Borders.CardBorder, icon = "Frame" },
		{ id = "BarBorder", text = T.Borders.BarBorder, icon = "Bar" },
		{ id = "AvatarBorder", text = T.Borders.AvatarBorder, icon = "Portrait" },
	}
	local tabs: { [Picker]: TextButton } = {}
	for i, picker in pickers do
		local b = Cartoon.button(right, picker.id, picker.text, Cartoon.ROW, 22)
		Juice.sound(b, "UiTab")
		Cartoon.withIcon(b, Badge.icon(b, picker.icon))
		place(b, 0.025 + (i - 1) * 0.191, 0.03, 0.183, 0.1)
		tabs[picker.id] = b
	end
	local hint = Cartoon.label(right, "Hint", "", 18, Cartoon.MUTED, 0)
	hint.TextXAlignment = Enum.TextXAlignment.Left
	place(hint, 0.03, 0.145, 0.94, 0.055)

	local badges = gridOf(right, view, if view.compact then 4 else 5, 1.25)
	local titles = gridOf(right, view, 2, if view.compact then 0.46 else 0.4)
	local grids: { [Picker]: ScrollingFrame } = {
		Badges = badges,
		Titles = titles,
		CardBorder = gridOf(right, view, if view.compact then 3 else 4, 1.12),
		BarBorder = gridOf(right, view, 2, 0.4),
		AvatarBorder = gridOf(right, view, if view.compact then 3 else 4, 1),
	}
	for _, grid in grids do
		place(grid, 0.015, 0.21, 0.97, 0.77)
	end
	local noBadges = box(right, "NoBadges")
	place(noBadges, 0.1, 0.24, 0.8, 0.5)
	Badge.empty(noBadges, "Medal", T.NoBadges)
	local see = Cartoon.button(right, "See", Texts.Achievements.Title, Cartoon.YELLOW, 24)
	place(see, 0.3, 0.8, 0.4, 0.13)
	see.Activated:Connect(openTrophies)
	local borderMarks: { [Picker]: () -> () } = {} -- cases construites la première fois qu'on ouvre l'onglet

	local slot = 1 -- emplacement que le prochain succès remplira
	local showing: Picker = "Badges"
	local marks: { [string]: GuiObject } = {} -- ✓ des succès en vitrine
	local unlocked = -1 -- succès obtenus affichés

	local function drawBadges()
		local list: { AchievementList.Achievement } = {}
		for _, entry in Achievements.entries() do
			if entry.unlocked then
				table.insert(list, entry.achievement)
			end
		end
		if #list == unlocked then
			return -- rien de nouveau : seuls les ✓ changent
		end
		unlocked = #list
		Juice.clear(badges)
		table.clear(marks)
		local order: { [string]: number } = {}
		for i, achievement in list do
			order[achievement.id] = TIER_ORDER[achievement.tier] * 1000 + i
		end
		for _, achievement in list do
			local cell = Instance.new("TextButton")
			cell.Name = achievement.id
			cell.Text = ""
			cell.BackgroundTransparency = 1
			cell.LayoutOrder = order[achievement.id]
			cell.Parent = badges
			local medal = Badge.new(cell, achievement, true, false, true) -- sans animation : jusqu'à 79 médaillons
			medal.AnchorPoint = Vector2.new(0.5, 0)
			place(medal, 0.5, 0.02, 0.8, 0.72)
			local name = Cartoon.label(cell, "Name", Cartoon.upper(achievement.name), 15, nil, 1.5)
			place(name, 0, 0.82, 1, 0.17)
			marks[achievement.id] = mark(cell, 0.24)
			Juice.button(cell)
			cell.Activated:Connect(function()
				local current = table.find(Achievements.showcase(player), achievement.id)
				if current then
					slot = current
					Net.fireServer("SetShowcase", current, "")
				else
					Net.fireServer("SetShowcase", slot, achievement.id)
				end
				Juice.say("UiEquip", if current then 0.85 else 1)
			end)
		end
	end

	-- Un titre par case : sa médaille, son ruban, la condition ; pas encore gagné, son avancée.
	local function drawTitles()
		Juice.clear(titles)
		local worn = player:GetAttribute("Title")
		local got, all = 0, 0
		for i, entry in Achievements.entries() do
			local achievement = entry.achievement
			if not achievement.title or entry.secret then
				continue
			end
			all += 1
			got += if entry.unlocked then 1 else 0
			local on = worn == achievement.id
			local cell = Instance.new("TextButton")
			cell.Name = achievement.id
			cell.Text = ""
			cell.BorderSizePixel = 0
			cell.AutoButtonColor = false
			-- Gagnés d'abord, les plus rares en tête ; puis ceux dont on est le plus près.
			cell.LayoutOrder = if entry.unlocked
				then TIER_ORDER[achievement.tier] * 100 + i
				else 10000 + math.floor((1 - entry.progress) * 1000) * 100 + i
			cell.Parent = titles
			local ring = Badge.LOOKS[achievement.tier].ring
			Cartoon.paint(
				cell,
				if entry.unlocked then { ring[2]:Lerp(Cartoon.WINDOW[1], 0.5), Cartoon.WINDOW[2] } else Cartoon.WINDOW
			)
			Cartoon.corner(cell, UDim.new(0, if view.compact then 10 else 16))
			Cartoon.outline(cell, 3)
			frameChosen(cell, on)
			local medal = Badge.new(cell, achievement, entry.unlocked, false, not on) -- seule celle qu'on porte s'anime
			medal.AnchorPoint = Vector2.new(0.5, 0.5)
			place(medal, 0.155, 0.5, 0.29, 0.8)
			local ribbon = ProfileCard.ribbon(cell, achievement, entry.unlocked)
			place(ribbon, 0.31, 0.13, 0.65, 0.38)
			local detail = Cartoon.label(cell, "Condition", achievement.description, 16, Cartoon.MUTED, 0)
			detail.TextXAlignment = Enum.TextXAlignment.Left
			detail.TextWrapped = true
			place(detail, 0.32, 0.56, 0.64, if entry.unlocked then 0.34 else 0.2)
			if not entry.unlocked then
				local bar = PassArt.box(cell, "Progress", Cartoon.ROW)
				place(bar, 0.32, 0.79, 0.62, 0.13)
				Cartoon.corner(bar, UDim.new(0.5, 0))
				Cartoon.outline(bar, 2)
				if entry.progress > 0 then
					local fill = PassArt.box(bar, "Fill", Cartoon.GREEN)
					fill.Size = UDim2.fromScale(math.clamp(entry.progress, 0.05, 1), 1)
					Cartoon.corner(fill, UDim.new(0.5, 0))
				end
				local count = `{XPBar.spaced(entry.value)} / {XPBar.spaced(achievement.goal)}`
				place(Cartoon.label(bar, "Count", count, 15, nil, 1.5), 0, -0.1, 1, 1.2)
			end
			if on then
				mark(cell, 0.34)
			end
			if entry.unlocked then
				Juice.button(cell)
				cell.Activated:Connect(function()
					Achievements.equipTitle(
						if player:GetAttribute("Title") == achievement.id then "" else achievement.id
					)
					Juice.say("UiEquip", if worn == achievement.id then 0.85 else 1)
				end)
			end
		end
		hint.Text = `{T.TitlesHint}  ·  {got} / {all}`
	end

	local refresh: () -> ()
	-- La carte affichée, refaite si le joueur vient de changer son cadre.
	local function currentCard(): ProfileCard.Card
		local border = player:GetAttribute("CardBorder")
		if card and border == cardBorder then
			return card
		end
		if card then
			card.frame:Destroy()
		end
		local new = ProfileCard.new(holder, player)
		new.pressed.connect(function(chosen)
			slot = chosen
			showing = "Badges"
			refresh()
			new.select(chosen) -- même déjà rempli : le prochain succès le remplace
			slot = chosen
		end)
		card, cardBorder = new, border
		return new
	end

	function refresh()
		local now = currentCard()
		now.refresh()
		local showcase = Achievements.showcase(player)
		if showcase[slot] ~= "" then
			slot = table.find(showcase, "") or slot -- rempli : on passe au prochain vide
		end
		now.select(if showing == "Badges" then slot else 0)
		for id, grid in grids do
			grid.Visible = id == showing
			paintTab(tabs[id], id == showing)
		end
		noBadges.Visible, see.Visible = false, false
		for _, id in { "AvatarBorder", "CardBorder" } do
			if showing ~= id and borderMarks[id] then
				Juice.clear(grids[id]) -- cadres animés : ils ne tournent pas derrière un autre onglet
				local cells: { [string]: any } = borderMarks :: any
				cells[id] = nil
			end
		end
		if showing == "Titles" then
			drawTitles()
		elseif (T.BorderHints :: { [string]: string })[showing] then
			hint.Text = (T.BorderHints :: { [string]: string })[showing]
			local update = borderMarks[showing] or borderCells(grids[showing], view, showing)
			borderMarks[showing] = update
			update()
		else
			drawBadges()
			hint.Text = if unlocked == 0 then "" else T.BadgesHint
			noBadges.Visible, see.Visible = unlocked == 0, unlocked == 0
			for id, check in marks do
				check.Visible = table.find(showcase, id) ~= nil
			end
		end
	end
	for id, b in tabs do
		b.Activated:Connect(function()
			showing = id
			grids[id].CanvasPosition = Vector2.zero
			refresh()
			Juice.cells(grids[id])
		end)
	end
	refresh()
	Juice.cells(badges)
	return refresh
end

-- Carte d'un autre joueur : la sienne à gauche, tous ses succès à droite. Une photo de l'instant : rien à redessiner.
local function visitPage(page: Frame, view: View, target: Player)
	local holder = box(page, "CardHolder")
	place(holder, 0.02, view.bodyY, 0.36, view.bodyH)
	ProfileCard.new(holder, target)

	local right = panel(page, "Trophies", view)
	place(right, 0.4, view.bodyY, 0.58, view.bodyH)
	local grid = gridOf(right, view, if view.compact then 4 else 5, 1.25)
	place(grid, 0.015, 0.14, 0.97, 0.84)

	local theirs = Achievements.unlockedBy(target)
	local count = 0
	for i, entry in Achievements.entries() do
		local achievement = entry.achievement
		if not theirs[achievement.id] then
			continue
		end
		count += 1
		local cell = box(grid, achievement.id)
		cell.LayoutOrder = TIER_ORDER[achievement.tier] * 1000 + i
		-- Trophée caché que je n'ai pas : il reste un secret ici, sauf si le joueur l'affiche lui-même sur sa carte.
		local medal = Badge.new(cell, achievement, not entry.secret, entry.secret, true)
		medal.AnchorPoint = Vector2.new(0.5, 0)
		place(medal, 0.5, 0.02, 0.8, 0.72)
		local text = if entry.secret then Texts.Achievements.Secret else Cartoon.upper(achievement.name)
		place(Cartoon.label(cell, "Name", text, 15, nil, 1.5), 0, 0.82, 1, 0.17)
	end
	local heading = Cartoon.label(right, "Heading", `{T.Badges}  {count} / {#AchievementList.list}`, 26)
	place(heading, 0.03, 0.03, 0.94, 0.09)
	if count == 0 then
		local empty = box(right, "Empty")
		place(empty, 0.1, 0.25, 0.8, 0.5)
		Badge.empty(empty, "Medal", T.NoTrophies)
	end
end

-- STATS ------------------------------------------------------------------------------------------------------------

-- 3.2 (une décimale).
local function percent(share: number): string
	return string.format("%.1f", share * 100)
end

local function duration(seconds: number): string
	local minutes = math.floor(seconds / 60)
	return if minutes < 60 then `{minutes}m` else `{minutes // 60}h {string.format("%02d", minutes % 60)}m`
end

type Stat = {
	id: string,
	icon: string, -- dessin de Controllers/Badge
	colors: Cartoon.Pair,
	value: number,
	format: ((number) -> string)?,
	max: number?, -- total possible : petite barre d'avancée
}
type Section = { id: string, icon: string, colors: Cartoon.Pair, stats: { Stat } }

local function career(): { Section }
	local value = Achievements.value
	local totals = decode("Totals")
	local function total(name: string): number
		local n = totals[name]
		return if typeof(n) == "number" then n else 0
	end
	local ranks = decode("Ranks")
	local best = if typeof(ranks.BestScore) == "table" then ranks.BestScore.All else nil
	local rank = if typeof(best) == "number" then best else 0
	local got = 0
	for _, entry in Achievements.entries() do
		if entry.unlocked then
			got += 1
		end
	end
	local cups, wins = value("Cups"), value("Wins")
	local function combo(n: number): string
		return `x{XPBar.spaced(n)}`
	end
	local gold, red, blue, green, violet = Cartoon.YELLOW, Cartoon.RED, Cartoon.BLUE, Cartoon.GREEN, Cartoon.VIOLET
	-- Possédés et encore au catalogue. Un objet réservé (Catalog.reserved) n'entre dans le total que si on l'a.
	local cosmetics, available = 0, #Catalog.items
	for _, id in decode("Owned") do
		local item = Catalog.byId[id]
		cosmetics += if item then 1 else 0
		available += if item and table.find(Catalog.reserved, item) then 1 else 0
	end
	local function outOf(max: number): (number) -> string
		return function(n)
			return `{math.round(n)} / {max}`
		end
	end
	return {
		{
			id = "Records",
			icon = "MainCharacter",
			colors = gold,
			stats = {
				{ id = "BestScore", icon = "TripleDigits", colors = gold, value = number("BestScore") },
				{ id = "BestCombo", icon = "Unstoppable", colors = red, value = value("BestCombo"), format = combo },
				{ id = "BestWave", icon = "LockedIn", colors = blue, value = value("Wave") },
				{
					id = "WorldRank",
					icon = "Globe",
					colors = green,
					value = rank,
					format = function(n)
						return if n >= 1 then `#{math.round(n)}` else "—"
					end,
				},
				{ id = "BestStreak", icon = "Dynasty", colors = gold, value = value("BestStreak") },
				{ id = "NoHitWave", icon = "Flawless", colors = violet, value = value("NoHitWave") },
			},
		},
		{
			id = "Cups",
			icon = "Veteran",
			colors = blue,
			stats = {
				{ id = "Wins", icon = "Wins10", colors = gold, value = wins },
				{ id = "Cups", icon = "OldSchool", colors = blue, value = cups },
				{
					id = "WinRate",
					icon = "Pie",
					colors = green,
					value = if cups > 0 then wins / cups * 100 else 0,
					format = function(n)
						return `{math.round(n)}%`
					end,
					max = 100,
				},
				{ id = "Time", icon = "Overtime", colors = blue, value = total("Time"), format = duration },
				{ id = "Hits", icon = "Impact", colors = red, value = total("Hits") },
				{ id = "Phoenix", icon = "Phoenix", colors = red, value = value("PhoenixRebirths") },
			},
		},
		{
			id = "Moves",
			icon = "FirstFigure",
			colors = green,
			stats = {
				{ id = "Grazes", icon = "CloseShave", colors = blue, value = value("Grazes") },
				{ id = "Figures", icon = "FirstFigure", colors = green, value = value("Figures") },
				{ id = "Dashes", icon = "FastStart", colors = red, value = total("Dashes") },
				{ id = "Jumps", icon = "TripleJump", colors = green, value = total("Jumps") },
				{ id = "RollingJumps", icon = "JumpRope", colors = violet, value = value("RollingJumps") },
				{ id = "TribuneHits", icon = "Incoming", colors = violet, value = value("TribuneHits") },
			},
		},
		{
			id = "Collection",
			icon = "Collector",
			colors = violet,
			stats = {
				{
					id = "Achievements",
					icon = "Medal",
					colors = gold,
					value = got,
					format = outOf(#AchievementList.list),
					max = #AchievementList.list,
				},
				{
					id = "Owned",
					icon = "FirstDrip",
					colors = green,
					value = cosmetics,
					format = outOf(available),
					max = available,
				},
				{ id = "XP", icon = "Level50", colors = violet, value = number("XP") },
				{ id = "Cards", icon = "MaxedOut", colors = blue, value = total("Cards") },
				{ id = "LegendaryCards", icon = "Jackpot", colors = gold, value = value("LegendaryCards") },
				{ id = "Predictions", icon = "Oracle", colors = violet, value = value("Predictions") },
			},
		},
	}
end

-- Une statistique : son dessin sur une pastille ronde, le chiffre, le nom ; les records brillent.
local function statTile(parent: Instance, stat: Stat, record: boolean): TextLabel
	local tile = PassArt.box(parent, stat.id)
	tile.BackgroundTransparency = 0
	Cartoon.corner(tile, UDim.new(0, 14))
	Cartoon.outline(tile, 2.5)
	if record then
		Cartoon.glass(tile)
	end
	Cartoon.paint(tile, { stat.colors[2]:Lerp(Cartoon.WINDOW[1], if record then 0.35 else 0.6), Cartoon.WINDOW[2] })
	local disc = PassArt.box(tile, "Disc", { stat.colors[1]:Lerp(Color3.new(1, 1, 1), 0.35), stat.colors[2] })
	disc.AnchorPoint = Vector2.new(0.5, 0.5)
	disc.SizeConstraint = Enum.SizeConstraint.RelativeYY
	place(disc, 0.2, 0.5, 0.72, 0.72)
	Cartoon.corner(disc, UDim.new(0.5, 0))
	Cartoon.outline(disc, 2.5)
	place(Badge.icon(disc, stat.icon), 0.5, 0.48, 0.9, 0.9)
	local value = Cartoon.label(tile, "Value", "", 30, stat.colors[1], 2.5)
	value.TextXAlignment = Enum.TextXAlignment.Left
	place(value, 0.4, 0.1, 0.57, 0.42)
	local name = Cartoon.label(tile, "Name", (T.Stats :: { [string]: string })[stat.id], 15, Cartoon.MUTED, 0)
	name.TextXAlignment = Enum.TextXAlignment.Left
	name.TextWrapped = true
	place(name, 0.4, 0.53, 0.57, if stat.max then 0.22 else 0.36)
	if stat.max then
		local bar = PassArt.box(tile, "Progress", Cartoon.WINDOW)
		place(bar, 0.4, 0.79, 0.54, 0.1)
		Cartoon.corner(bar, UDim.new(0.5, 0))
		Cartoon.outline(bar, 1.5)
		local share = math.clamp(stat.value / math.max(stat.max, 1), 0, 1)
		if share > 0 then
			local fill = PassArt.box(bar, "Fill", stat.colors)
			fill.Size = UDim2.fromScale(0, 1)
			Cartoon.corner(fill, UDim.new(0.5, 0))
			local info = TweenInfo.new(0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
			TweenService:Create(fill, info, { Size = UDim2.fromScale(math.max(share, 0.08), 1) }):Play()
		end
	end
	return value
end

local function statsPage(page: Frame, view: View): () -> ()
	local left = panel(page, "Hexagon", view)
	place(left, 0.02, view.bodyY, 0.42, view.bodyH)
	local right = panel(page, "Career", view)
	place(right, 0.46, view.bodyY, 0.52, view.bodyH)

	local xp = number("XP")
	local level = Level.of(xp)
	local boost = Level.boost(level)
	local share = boost / Config.Level.MaxBoost
	local boostText = string.format(T.Boost, percent(boost))
	local combo, wave = Achievements.value("BestCombo"), Achievements.value("Wave")
	local rim, accent = XPBar.colors(level)

	local hex = box(left, "Hex")
	hex.AnchorPoint = Vector2.new(0.5, 0)
	place(hex, 0.5, 0.01, 1, 0.68)
	Instance.new("UIAspectRatioConstraint").Parent = hex
	Hexagon.new(hex, {
		{ name = T.Axes.Speed, value = boostText, share = share, colors = Cartoon.BLUE },
		{
			name = T.Axes.Combo,
			value = string.format(T.ComboBoost, XPBar.spaced(combo), Level.combo(level), Level.maxCombo),
			share = math.sqrt(math.min(combo / BEST_COMBO, 1)), -- racine : les premiers paliers se voient aussi
			colors = Cartoon.RED,
		},
		{ name = T.Axes.Jump, value = boostText, share = share, colors = Cartoon.GREEN },
		{ name = T.Axes.Dash, value = boostText, share = share, colors = Cartoon.YELLOW },
		{
			name = T.Axes.Survival,
			value = string.format(T.WaveShort, wave),
			share = wave / LAST_WAVE,
			colors = Cartoon.VIOLET,
		},
		{ name = T.Axes.Luck, value = boostText, share = share, colors = Cartoon.YELLOW },
	}, accent)
	Sparkles.twinkle(left, if view.compact then 5 else 10, { Color3.new(1, 1, 1), rim[1] }, 1)

	local hint = Cartoon.label(
		left,
		"Hint",
		string.format(T.HexHint, Config.Level.MaxBoost * 100, Config.Level.Max),
		16,
		Cartoon.MUTED,
		0
	)
	place(hint, 0.05, 0.695, 0.9, 0.045)
	local bar = box(left, "XPBar")
	place(bar, 0.03, 0.75, 0.94, 0.23)
	XPBar.gain(bar, Level.xpAt(level), xp, 0.3, view.scale)

	-- Quatre familles, chacune son titre et ses six cases.
	local list = scroller(right)
	place(list, 0.01, 0.015, 0.98, 0.97)
	local stack = Instance.new("UIListLayout")
	stack.SortOrder = Enum.SortOrder.LayoutOrder
	stack.Padding = UDim.new(0, 10)
	stack.Parent = list
	local stats: { { stat: Stat, label: TextLabel } } = {}
	local tiles: { GuiObject } = {}
	for i, section in career() do
		local head = box(list, section.id)
		head.LayoutOrder = i * 2
		head.Size = UDim2.new(1, 0, 0, if view.compact then 28 else 38)
		place(Badge.icon(head, section.icon), 0.045, 0.5, 1.05, 1.05)
		local text = (T.Sections :: { [string]: string })[section.id]
		local heading = Cartoon.label(head, "Text", text, 28, section.colors[1], 2.5)
		heading.TextXAlignment = Enum.TextXAlignment.Left
		place(heading, 0.1, 0.1, 0.88, 0.8)
		local holder = box(list, section.id .. "Stats")
		holder.LayoutOrder = i * 2 + 1
		holder.AutomaticSize = Enum.AutomaticSize.Y
		holder.Size = UDim2.fromScale(1, 0)
		cellsOf(holder, list, view, if view.compact then 2 else 3, if view.compact then 0.4 else 0.46)
		for order, stat in section.stats do
			local label = statTile(holder, stat, section.id == "Records")
			local tile = label.Parent :: Frame
			tile.LayoutOrder = order
			table.insert(tiles, tile)
			table.insert(stats, { stat = stat, label = label })
		end
	end
	Juice.cascade(tiles)

	-- Tous les nombres montent ensemble à l'ouverture.
	local function show(progress: number)
		for _, entry in stats do
			local n = entry.stat.value * progress
			entry.label.Text = if entry.stat.format then entry.stat.format(n) else XPBar.spaced(n)
		end
	end
	show(0)
	local count = Instance.new("NumberValue")
	count.Parent = page
	count.Changed:Connect(show)
	local tween =
		TweenService:Create(count, TweenInfo.new(0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Value = 1 })
	page.Destroying:Connect(function()
		tween:Cancel()
	end)
	tween:Play()
	return function() end -- au hub, ces chiffres ne changent pas pendant qu'on les lit
end

-- VESTIAIRE --------------------------------------------------------------------------------------------------------

local function wardrobePage(
	page: Frame,
	view: View,
	radius: number,
	openShop: (Catalog.Category) -> ()
): (() -> (), () -> ())
	local compact = view.compact
	local tabs = box(page, "Categories")
	place(tabs, 0.02, view.bodyY, if compact then 0.17 else 0.15, view.bodyH)
	local tabLayout = Instance.new("UIListLayout")
	tabLayout.Padding = UDim.new(0.025, 0)
	tabLayout.SortOrder = Enum.SortOrder.LayoutOrder
	tabLayout.Parent = tabs

	local gridX = if compact then 0.21 else 0.19
	local middle = panel(page, "Items", view)
	place(middle, gridX, view.bodyY, 0.65 - gridX, view.bodyH)
	local grid = gridOf(middle, view, if compact then 2 else 3, 1.12)
	local slotRow = box(middle, "Slots")
	place(slotRow, 0.03, 0.03, 0.94, 0.2)
	local empty = box(middle, "Empty")
	place(empty, 0.1, 0.25, 0.8, 0.68)
	Badge.empty(empty, "EmptyBox", T.Empty).Size = UDim2.fromScale(1, 0.7)
	local toShop = Cartoon.button(empty, "Shop", T.GoShop, Cartoon.YELLOW, 24)
	toShop.AnchorPoint = Vector2.new(0.5, 0)
	place(toShop, 0.5, 0.76, 0.76, 0.2)
	Cartoon.withIcon(toShop, HubButtons.icon(toShop, "Shop"), 1.2)

	-- Aperçu : trou de la fenêtre où l'on voit le vrai personnage.
	local x, w = 0.67, 0.31
	local stageH = view.bodyH * 0.76
	local stage = Instance.new("TextButton")
	stage.Name = "Stage"
	stage.Text = ""
	stage.AutoButtonColor = false
	stage.Selectable = false
	stage.BackgroundTransparency = 1
	stage.BorderSizePixel = 0
	place(stage, x, view.bodyY, w, stageH)
	stage.Parent = page
	Cartoon.outline(stage, 4)
	CharacterStage.surround(page, Rect.new(x, view.bodyY, x + w, view.bodyY + stageH), radius)
	local character = CharacterStage.new(stage)
	character.start()
	local plate = panel(page, "Plate", view)
	place(plate, x, view.bodyY + stageH + 0.02, w, view.bodyH - stageH - 0.02)
	local plateName = Cartoon.label(plate, "Name", "", 28, nil, 2.5)
	place(plateName, 0.05, 0.12, 0.9, 0.4)
	local plateTag = box(plate, "Tag")
	plateTag.AnchorPoint = Vector2.new(0.5, 0)
	place(plateTag, 0.5, 0.6, 0.4, 0.28)

	local category: Catalog.Category = Catalog.categories[1]
	local worn: string? = nil -- équipé affiché dans cette catégorie, pour fêter un changement
	local buttons: { [string]: TextButton } = {}
	local setNew: { [string]: (number) -> () } = {} -- pastille de chaque catégorie
	local recent: { [string]: boolean } = {} -- étiquette « NOUVEAU » : reste jusqu'à ce qu'on change de catégorie
	local slot = 1 -- emplacement d'emote montré
	local slotTouched = false -- choisi par le joueur : la prochaine emote va là ; sinon, au premier emplacement libre
	local confirmUntil = 0 -- 2e appui attendu pour acheter l'emplacement suivant (os.clock)
	local refresh: () -> ()

	local function keyShown(): string
		return if category == "Emotes" then Equipped.EMOTE_SLOTS[slot] else category
	end

	local function emoteSlots(): number
		local open = player:GetAttribute("EmoteSlots")
		return if typeof(open) == "number" then open else Config.EmoteSlots.Free
	end

	local function wear(id: string, all: { [string]: string })
		if category ~= "Emotes" then
			Net.fireServer("Equip", id)
			return
		end
		if not slotTouched then
			for i = 1, emoteSlots() do
				if not all[Equipped.EMOTE_SLOTS[i]] then
					slot = i
					Net.fireServer("Equip", id) -- le serveur prend le premier libre : deux appuis rapides ne s'écrasent pas
					return
				end
			end
		end
		slotTouched = false
		Net.fireServer("SetEmote", slot, id)
	end

	local function drawSlots(all: { [string]: string })
		slotRow.Visible = category == "Emotes"
		place(grid, 0.01, if slotRow.Visible then 0.25 else 0.015, 0.98, if slotRow.Visible then 0.735 else 0.97)
		Juice.clear(slotRow)
		if not slotRow.Visible then
			return
		end
		local open = emoteSlots()
		for i, key in Equipped.EMOTE_SLOTS do
			local item = if all[key] then Catalog.byId[all[key]] else nil
			local price = Config.EmoteSlots.Prices[i - Config.EmoteSlots.Free]
			local locked = i > open
			local nextOne = i == open + 1
			local rich = nextOne and Shop.wallet(player) >= price
			local asking = nextOne and os.clock() < confirmUntil
			local colors = Cartoon.WINDOW
			if locked then
				colors = if asking and rich
					then Cartoon.YELLOW
					elseif rich then Cartoon.GREEN
					elseif nextOne and CoinOffer.ready() then Cartoon.YELLOW
					else Cartoon.GREY
			elseif item then
				colors = Shop.RARITY[item.rarity]
			end
			local text = if item then Cartoon.upper(item.name) else "+"
			if locked then
				text = tostring(price)
				if asking then
					text = if rich then Texts.ShopConfirm else Texts.ShopNotEnough
				end
			end
			local cell = Cartoon.button(slotRow, key, text, colors, if item or asking then 16 else 24)
			place(cell, (i - 1) * 0.204, 0, 0.184, 1)
			local label = cell:FindFirstChild("Label") :: TextLabel
			label.TextWrapped = not (asking and rich) -- « CONFIRMER ? » sur une ligne
			local stroke = cell:FindFirstChildOfClass("UIStroke") :: UIStroke
			if i == slot then
				stroke.Color, stroke.Thickness = Color3.new(1, 1, 1), 5
			end
			if locked and not asking then -- la pièce au-dessus du prix
				label.Position, label.Size = UDim2.fromScale(0.5, 0.63), UDim2.fromScale(0.86, 0.32)
				local coin = Cartoon.coin(cell, cell.ZIndex + 1)
				place(coin, 0.5, 0.29, 0.42, 0.42)
			end
			cell.Activated:Connect(function()
				if (locked and not nextOne) or (asking and not rich) then
					Juice.say("UiNope")
				end
				if not locked then
					slot, slotTouched = i, true
					worn = all[key]
				elseif not nextOne then
					return
				elseif not rich and CoinOffer.ready() then
					confirmUntil = 0
					CoinOffer.open(Texts.CoinOffer.EmoteSlot, price, function()
						return slotRow:FindFirstChild(key) :: GuiObject? -- la case est refaite à chaque dessin
					end)
				elseif asking and rich then
					confirmUntil = 0
					Net.fireServer("BuyEmoteSlot", i)
					Juice.say("UiBuy")
				else
					confirmUntil = os.clock() + 3
					task.delay(3.05, function()
						if page.Parent then
							refresh()
						end
					end)
				end
				refresh()
			end)
		end
	end

	function refresh()
		local ownedIds = decode("Owned")
		local all = Equipped.decode(player:GetAttribute("Equipped"))
		local equipped = all[keyShown()]
		drawSlots(all)
		Juice.clear(grid)
		local count = 0
		local seen = {}
		for i, item in Catalog.all do
			if item.category ~= category or not table.find(ownedIds, item.id) then
				continue
			end
			count += 1
			if NewItems.isNew(item.id) then
				recent[item.id] = true
				table.insert(seen, item.id)
			end
			local wornKey = Equipped.keyOf(all, item.id)
			local on = wornKey ~= nil
			local colors = Shop.RARITY[item.rarity]
			local cell = Instance.new("TextButton")
			cell.Name = item.id
			cell.Text = ""
			cell.BorderSizePixel = 0
			cell.LayoutOrder = -(table.find(Catalog.rarities, item.rarity) :: number) * 100 + i -- plus rares d'abord
			if recent[item.id] then
				cell.LayoutOrder -= 1000 -- les nouveaux avant tout le reste
			end
			cell.Parent = grid
			Cartoon.paint(cell, colors, true)
			Cartoon.corner(cell, UDim.new(0, if compact then 10 else 16))
			Cartoon.outline(cell, if on then 5 else 3, if on then Color3.new(1, 1, 1) else nil)
			local art = box(cell, "Art")
			art.BackgroundTransparency = 0
			place(art, 0.07, 0.06, 0.86, 0.62)
			Cartoon.paint(art, Cartoon.WINDOW)
			Cartoon.corner(art, UDim.new(0, if compact then 6 else 12))
			Cartoon.outline(art, 2.5)
			if not ItemFilms.show(art, item.id, UDim.new(0, if compact then 6 else 12)) then
				local star = XPBar.picture(art, XPBar.STAR, Vector2.zero, 0, 1, colors)
				star.Position = UDim2.fromScale(0.5, 0.5)
				star.SizeConstraint = Enum.SizeConstraint.RelativeYY
				star.Size = UDim2.fromScale(0.6, 0.6)
			end
			local name = Cartoon.label(cell, "Name", Cartoon.upper(item.name), 20)
			place(name, 0.05, 0.73, 0.9, 0.15)
			if on then
				local tag = box(cell, "Equipped")
				tag.BackgroundTransparency = 0
				place(tag, 0.2, 0.55, 0.6, 0.14)
				Cartoon.paint(tag, Cartoon.GREEN, true)
				Cartoon.corner(tag, UDim.new(0.3, 0))
				Cartoon.outline(tag, 2)
				place(Cartoon.label(tag, "Text", T.Equipped, 16, nil, 1.5), 0.06, 0.12, 0.88, 0.7)
			end
			if recent[item.id] then
				local tag = box(cell, "New")
				tag.BackgroundTransparency = 0
				place(tag, 0.02, 0.02, 0.5, 0.15)
				Cartoon.paint(tag, Cartoon.RED, true)
				Cartoon.corner(tag, UDim.new(0.3, 0))
				Cartoon.outline(tag, 2)
				place(Cartoon.label(tag, "Text", Texts.Achievements.New, 16, nil, 1.5), 0.06, 0.12, 0.88, 0.7)
			end
			Juice.button(cell)
			cell.Activated:Connect(function()
				if wornKey then
					Net.fireServer("Unequip", wornKey)
				else
					wear(item.id, all)
				end
				Juice.say("UiEquip", if wornKey then 0.85 else 1)
			end)
		end
		empty.Visible = count == 0
		if #seen > 0 then
			NewItems.see(seen)
		end
		for id, b in buttons do
			paintTab(b, id == category)
			setNew[id](NewItems.count(id :: Catalog.Category))
		end

		local item = if equipped then Catalog.byId[equipped] else nil
		plateName.Text = if item then Cartoon.upper(item.name) else T.Nothing
		plateTag:ClearAllChildren()
		if item then
			Shop.rarityTag(plateTag, item.rarity).Size = UDim2.fromScale(1, 1)
			if equipped ~= worn then
				Sparkles.burst(stage, Vector2.new(0.5, 0.5), Shop.RARITY[item.rarity], 4)
			end
		end
		worn = equipped
		character.show(category, equipped)
	end

	for order, id in Catalog.categories do
		local b = Cartoon.button(tabs, id, Texts.ShopCategories[id] or id, Cartoon.ROW, 22)
		Juice.sound(b, "UiTab")
		Cartoon.withIcon(b, Badge.icon(b, Badge.CATEGORIES[id]))
		b.LayoutOrder = order
		b.Size = UDim2.fromScale(1, if compact then 0.15 else 0.12)
		b.Activated:Connect(function()
			category = id :: Catalog.Category
			table.clear(recent)
			slot, slotTouched, confirmUntil = 1, false, 0
			worn = Equipped.decode(player:GetAttribute("Equipped"))[keyShown()]
			grid.CanvasPosition = Vector2.zero
			refresh()
			Juice.cells(grid)
		end)
		buttons[id] = b
		setNew[id] = PassArt.badge(b)
	end
	toShop.Activated:Connect(function()
		openShop(category) -- la boutique s'ouvre sur la catégorie vide
	end)
	worn = Equipped.decode(player:GetAttribute("Equipped"))[category]
	refresh()
	Juice.cells(grid)
	return refresh, character.stop
end

-- Fenêtre ----------------------------------------------------------------------------------------------------------

function Profile.start()
	while workspace.CurrentCamera.ViewportSize.Y <= 1 do -- les premières images, la taille vaut 1 × 1
		task.wait()
	end
	-- ponytail: mise en page choisie une fois (téléphone en paysage ou non), comme la boutique.
	local compact = workspace.CurrentCamera.ViewportSize.Y < 500

	local gui = Instance.new("ScreenGui")
	gui.Name = "Profile"
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Global -- voulu par CharacterStage : voile (-1), fond (0), le reste
	gui.DisplayOrder = 12 -- comme la boutique
	gui.Parent = player:WaitForChild("PlayerGui")

	local openButton = HubButtons.new(gui, "Profile", T.Open, Cartoon.BLUE, compact)
	if player:GetAttribute("XP") == nil then -- sauvegarde pas encore chargée : la carte serait vide
		openButton.Visible = false
		player:GetAttributeChangedSignal("XP"):Once(function()
			openButton.Visible = true
		end)
	end

	-- Capte les clics à côté de la fenêtre ; le sombre vient de « Dim » (ou de CharacterStage au vestiaire).
	local backdrop = Instance.new("TextButton")
	backdrop.Name = "Backdrop"
	backdrop.Text = ""
	backdrop.AutoButtonColor = false
	backdrop.Selectable = false
	backdrop.BackgroundColor3 = Color3.fromHex("0b0820")
	backdrop.Size = UDim2.new(1, 0, 1, 60)
	backdrop.Position = UDim2.fromOffset(0, -60) -- remonte sous la barre de Roblox
	backdrop.ZIndex = -1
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
	window.ZIndex = 0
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

	local headerH = if compact then 0.15 else 0.13
	local pageHolder = box(window, "Pages") -- avant le bandeau : il passe par-dessus le fond du vestiaire
	pageHolder.Size = UDim2.fromScale(1, 1)
	pageHolder.ZIndex = 0
	local header = Cartoon.header(window, headerH, radius)
	local title = HubButtons.title(header, "Profile", "", if compact then 0.34 else 0.4)
	local close = Cartoon.button(window, "Close", "X", Cartoon.RED, 30)
	close.AnchorPoint = Vector2.new(0.5, 0.5)
	close.SizeConstraint = Enum.SizeConstraint.RelativeYY
	close.Position = UDim2.new(1, -6, 0, 6)
	close.Size = UDim2.fromScale(headerH * 0.62, headerH * 0.62)
	close.Modal = true -- libère la souris tant que la fenêtre est ouverte

	local bodyY = headerH + 0.03
	local view: View = { compact = compact, bodyY = bodyY, bodyH = 0.965 - bodyY, scale = windowScale }
	local page: Frame? = nil
	local refresh: () -> () = function() end
	local leave: (() -> ())? = nil -- rend la caméra en quittant le vestiaire
	local tabs: { [TabId]: TextButton } = {}
	local setOpen: (boolean, Player?) -> ()

	local function closePage()
		if leave then
			leave() -- tout de suite : sur page.Destroying, il pourrait passer après l'ouverture de la boutique
			leave = nil
		end
		if page then
			page:Destroy()
			page = nil
		end
		refresh = function() end
	end

	local function showTab(id: TabId, visited: Player?)
		closePage()
		for tab, b in tabs do
			b.Visible = visited == nil
			paintTab(b, tab == id)
		end
		title.Text = (if visited then T.PlayerCard else T.Titles[id]) .. Texts.TitleMark
		-- Au vestiaire, la fenêtre est trouée : son fond et le voile sont faits par CharacterStage.
		local hole = id == "Wardrobe"
		window.BackgroundTransparency = if hole then 1 else 0
		backdrop.BackgroundTransparency = if hole then 1 else 0.45
		local new = box(pageHolder, id)
		new.Size = UDim2.fromScale(1, 1)
		new.ZIndex = 0
		page = new
		if visited then
			visitPage(new, view, visited)
		elseif id == "Card" then
			refresh = cardPage(new, view, function()
				setOpen(false)
				AchievementsMenu.open()
			end)
		elseif id == "Stats" then
			refresh = statsPage(new, view)
		else
			refresh, leave = wardrobePage(new, view, radius, function(category)
				setOpen(false)
				Shop.open(category)
			end)
		end
	end
	local order = { "Card", "Stats", "Wardrobe" }
	for i, id in order do
		local b = Cartoon.button(header, id, T.Tabs[id], Cartoon.ROW, 24)
		Juice.sound(b, "UiTab")
		Cartoon.withIcon(
			b,
			if id == "Card"
				then HubButtons.icon(b, "Profile")
				else Badge.icon(b, if id == "Stats" then "Graph" else "FirstDrip")
		)
		b.AnchorPoint = Vector2.new(0, 0.5)
		place(b, (if compact then 0.36 else 0.42) + (i - 1) * 0.176, 0.5, 0.16, 0.56)
		b.Activated:Connect(function()
			showTab(id)
		end)
		tabs[id] = b
	end

	local setOpenNew, setTabNew = PassArt.badge(openButton), PassArt.badge(tabs.Wardrobe)
	local function countNew()
		local count = NewItems.count()
		setOpenNew(count)
		setTabNew(count)
	end
	NewItems.changed.connect(countNew)
	countNew()

	local release: (() -> ())? = nil
	local removing: RBXScriptConnection? = nil
	function setOpen(visible: boolean, visited: Player?)
		if opened == visible then
			return
		end
		opened = visible
		if visible then
			window.Visible = true -- avant de dessiner : la taille des cases se mesure
		else
			CoinOffer.close()
			animate(false, closePage)
		end
		gui.DisplayOrder = if visible then 14 else 12 -- ouverte, elle couvre les boutons des autres menus
		openButton.Visible = not visible
		if visible then
			release = Freeze.hold("ProfileOpen", function()
				setOpen(false)
			end, window)
			removing = player.CharacterRemoving:Connect(function()
				setOpen(false) -- sinon la caméra du vestiaire resterait sur l'ancien personnage
			end)
			showTab("Card", visited)
			animate(true)
		else
			if leave then -- d'abord : quitter le plein écran du vestiaire choisit un bouton de la page
				leave()
				leave = nil
			end
			local chosen = GuiService.SelectedObject
			if chosen and (chosen:IsDescendantOf(window) or not chosen:IsDescendantOf(game)) then
				GuiService.SelectedObject = nil -- manette : ne pas rester sur un bouton invisible ou détruit
			end
			if removing then
				removing:Disconnect()
				removing = nil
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
	Profile.visit = function(target: Player)
		if player:GetAttribute("XP") ~= nil then -- sinon, refermer montrerait MA CARTE avant la fin du chargement
			setOpen(true, target)
		end
	end
	close.Activated:Connect(function()
		setOpen(false)
	end)
	backdrop.Activated:Connect(function()
		setOpen(false)
	end)

	local queued = false
	local function later()
		if page and not queued then
			queued = true
			task.defer(function()
				queued = false
				if page then
					refresh()
				end
			end)
		end
	end
	Achievements.changed.connect(later)
	for _, name in
		{ "Showcase", "Title", "Owned", "Equipped", "EmoteSlots", "Wallet", "CardBorder", "BarBorder", "AvatarBorder" }
	do
		player:GetAttributeChangedSignal(name):Connect(later)
	end
end

return Profile
