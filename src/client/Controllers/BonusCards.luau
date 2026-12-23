--!strict
-- Écran du choix de bonus (GAME.md, section 5) : 3 cartes pendant la pause, un clic, un doigt ou la manette envoie
-- ChooseBonus. Carte joker avec les deux cases pleines : on montre les deux cartes tenues (toucher = la remplacer)
-- et un bouton pour jeter la nouvelle. Le serveur décide : sans choix à temps, il prend une carte au hasard. L'écran se ferme au choix ou à
-- la fin de la pause. Affichage seulement : couleur de rareté, compte à rebours, cumul déjà pris, petite animation.
-- Chaque carte montre son dessin au-dessus du nom (Shared/CardArt ; sans dessin, la place reste vide).
-- Style « retransmission sportive » du HUD : Montserrat, panneaux « verre sombre », barre du temps orange.

local ContentProvider = game:GetService("ContentProvider")
local GuiService = game:GetService("GuiService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local BonusData = require(ReplicatedStorage.Shared.BonusData)
local CardArt = require(ReplicatedStorage.Shared.CardArt)
local CardReveal = require(script.Parent.CardReveal)
local Net = require(ReplicatedStorage.Shared.Net)
local Texts = require(ReplicatedStorage.Shared.Texts)
local Types = require(ReplicatedStorage.Shared.Types)

local FOCUS = TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local APPEAR_GAP = 0.15 -- les cartes arrivent l'une après l'autre (apparition selon la rareté : CardReveal)
local FOCUS_SCALE = 1.08 -- carte survolée ou sélectionnée à la manette

local LOW_TIME = 3 -- secondes : titre et barre passent en rouge

local MONTSERRAT = "rbxasset://fonts/families/Montserrat.json"
local TITLE_FONT = Font.new(MONTSERRAT, Enum.FontWeight.Heavy, Enum.FontStyle.Italic) -- titre, nom du bonus
local TAG_FONT = Font.new(MONTSERRAT, Enum.FontWeight.ExtraBold) -- rareté, cumul
local TEXT_FONT = Font.new(MONTSERRAT, Enum.FontWeight.Medium) -- description

-- Mêmes couleurs que le HUD (maquette Figma « Interface du jeu (HUD) »).
local WHITE = Color3.new(1, 1, 1)
local INK = Color3.fromRGB(10, 12, 20) -- contour des textes, texte sur bandeau clair
local PANEL = Color3.fromRGB(11, 16, 32) -- « verre sombre »
local SOFT_TEXT = Color3.fromRGB(205, 212, 228) -- description, un cran sous le nom
local TRACK = Color3.fromRGB(60, 64, 88)
local DANGER = Color3.fromRGB(255, 59, 78)
local ACCENT = ColorSequence.new(Color3.fromRGB(255, 201, 60), Color3.fromRGB(255, 122, 26))
local VEIL_TRANSPARENCY = 0.5 -- assombrit l'arène derrière les cartes

local BonusCards = { Place = "Match" } -- partie seulement (Shared/Bootstrap)

local gui: ScreenGui? = nil

local function close()
	local screen = gui
	if not screen then
		return
	end
	gui = nil
	local selected = GuiService.SelectedObject
	if selected and selected:IsDescendantOf(screen) then
		GuiService.SelectedObject = nil
	end
	screen:Destroy()
end

-- Combien de fois le joueur a déjà pris chaque bonus pendant la manche (attribut publié par le serveur).
local function ownedCounts(): { [string]: number }
	local raw = Players.LocalPlayer:GetAttribute("Bonuses")
	if typeof(raw) ~= "string" then
		return {}
	end
	local ok, decoded = pcall(HttpService.JSONDecode, HttpService, raw)
	local counts: { [string]: number } = {}
	if ok and typeof(decoded) == "table" then
		for id, value in decoded do -- on ne garde que les entrées propres : l'écran ne doit jamais planter
			if typeof(id) == "string" and typeof(value) == "number" and value == value and value >= 0 then
				counts[id] = math.floor(value)
			end
		end
	end
	return counts
end

-- Contour sombre des textes : lisibles sur n'importe quelle arène.
local function outline(label: TextLabel)
	local stroke = Instance.new("UIStroke")
	stroke.Color = INK
	stroke.Thickness = 1.5
	stroke.Transparency = 0.35
	stroke.Parent = label
end

local function makeLabel(
	parent: Instance,
	name: string,
	order: number,
	height: number,
	maxSize: number,
	font: Font
): TextLabel
	local label = Instance.new("TextLabel")
	label.Name = name
	label.LayoutOrder = order
	label.BackgroundTransparency = 1
	label.FontFace = font
	label.TextColor3 = WHITE
	label.TextScaled = true
	label.TextWrapped = true
	label.Size = UDim2.fromScale(0.9, height)
	label.Parent = parent
	local limit = Instance.new("UITextSizeConstraint")
	limit.MaxTextSize = maxSize
	limit.Parent = label
	return label
end

-- Une carte = un emplacement (rangé par la liste, effets d'apparition autour, sans découpage) > un pivot
-- (zoom au survol) > la carte (découpée, animée par CardReveal).
local function makeCard(bonus: BonusData.Bonus, order: number, owned: number): (Frame, TextButton, UIScale, ImageLabel)
	local color = BonusData.rarityColors[bonus.rarity]

	local slot = Instance.new("Frame")
	slot.Name = bonus.id
	slot.LayoutOrder = order
	slot.BackgroundTransparency = 1
	slot.Size = UDim2.fromScale(0.3, 1)
	local ratio = Instance.new("UIAspectRatioConstraint")
	ratio.AspectRatio = 0.75 -- carte en hauteur, grande assez pour un doigt
	ratio.Parent = slot

	local pivot = Instance.new("Frame")
	pivot.Name = "Pivot"
	pivot.BackgroundTransparency = 1
	pivot.Size = UDim2.fromScale(1, 1)
	pivot.ZIndex = 2 -- entre les effets de derrière (1) et ceux de devant (3)
	pivot.Parent = slot
	local focus = Instance.new("UIScale")
	focus.Parent = pivot

	local card = Instance.new("TextButton")
	card.Name = "Card"
	card.AnchorPoint = Vector2.new(0.5, 0.5)
	card.Position = UDim2.fromScale(0.5, 0.5)
	card.Size = UDim2.fromScale(1, 1)
	card.Text = ""
	card.Modal = true -- libère la souris tant que les cartes sont là (caméra libre au clic droit, première personne)
	card.AutoButtonColor = false
	card.BackgroundColor3 = WHITE -- teinté par le dégradé : verre sombre qui prend la couleur de rareté en bas
	card.BackgroundTransparency = 0.08
	card.ClipsDescendants = true
	Instance.new("UICorner").Parent = card

	local glass = Instance.new("UIGradient")
	glass.Color = ColorSequence.new(PANEL, PANEL:Lerp(color, 0.3))
	glass.Rotation = 90
	glass.Parent = card

	local border = Instance.new("UIStroke")
	border.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	border.Color = color
	border.Thickness = 3
	border.Parent = card

	Instance.new("UIScale").Parent = card -- réservé à l'apparition (CardReveal)

	-- Contenu rangé à part : les reflets et éclairs posés sur la carte ne doivent pas entrer dans la liste.
	local content = Instance.new("Frame")
	content.Name = "Content"
	content.BackgroundTransparency = 1
	content.Size = UDim2.fromScale(1, 1)
	content.Parent = card

	local layout = Instance.new("UIListLayout")
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.Padding = UDim.new(0.02, 0)
	layout.Parent = content

	-- Bandeau de rareté en haut, couleur pleine éclaircie vers le haut. Le dégradé est sur le fond seul : posé sur
	-- le texte, il le teindrait de la couleur du bandeau (texte blanc invisible sur Rare et Épique).
	local band = Instance.new("Frame")
	band.Name = "RarityBand"
	band.LayoutOrder = 1
	band.Size = UDim2.fromScale(1, 0.16)
	band.BackgroundColor3 = WHITE
	band.BorderSizePixel = 0
	band.Parent = content
	Instance.new("UICorner").Parent = band -- suit l'arrondi de la carte
	local shine = Instance.new("UIGradient")
	shine.Color = ColorSequence.new(color:Lerp(WHITE, 0.3), color)
	shine.Rotation = 90
	shine.Parent = band
	local tag = makeLabel(band, "Rarity", 1, 1, 28, TAG_FONT)
	tag.AnchorPoint = Vector2.new(0.5, 0.5)
	tag.Position = UDim2.fromScale(0.5, 0.5)
	tag.Size = UDim2.fromScale(0.9, 0.7)
	tag.TextColor3 = if bonus.rarity == "Common" or bonus.rarity == "Legendary" then INK else WHITE
	tag.Text = Texts.Rarity[bonus.rarity]

	-- Dessin du bonus : même place sur toutes les cartes, pour garder le nom au même endroit.
	-- Le cadre tient la place dans la liste ; le dessin, dedans, peut flotter (CardReveal).
	local artFrame = Instance.new("Frame")
	artFrame.Name = "ArtFrame"
	artFrame.LayoutOrder = 2
	artFrame.BackgroundTransparency = 1
	artFrame.Size = UDim2.fromScale(1, 0.34)
	artFrame.Parent = content
	local art = Instance.new("ImageLabel")
	art.Name = "Art"
	art.AnchorPoint = Vector2.new(0.5, 0.5)
	art.Position = UDim2.fromScale(0.5, 0.5)
	art.BackgroundTransparency = 1
	art.Image = CardArt[bonus.id] or ""
	art.ScaleType = Enum.ScaleType.Fit
	art.Size = UDim2.fromScale(1, 1)
	art.Parent = artFrame

	local name = makeLabel(content, "BonusName", 3, 0.13, 40, TITLE_FONT)
	name.Text = bonus.name
	outline(name)

	local description = makeLabel(content, "Description", 4, 0.2, 26, TEXT_FONT)
	description.TextColor3 = SOFT_TEXT
	description.Text = bonus.description

	local max = bonus.max
	if BonusData.isJoker(bonus) and owned == 0 and not table.find(BonusData.heldJokers(Players.LocalPlayer), "") then
		local full = makeLabel(content, "Owned", 5, 0.08, 20, TAG_FONT)
		full.TextColor3 = color
		full.Text = Texts.BonusFull
	elseif max and owned > 0 then
		local stacks = makeLabel(content, "Owned", 5, 0.08, 20, TAG_FONT)
		stacks.TextColor3 = color
		stacks.Text = string.format(Texts.BonusOwned, owned, max)
	end

	card.Parent = pivot
	return slot, card, focus, art
end

-- Trèfle : il tourne dans le coin des cartes épiques et légendaires, celles qu'il fait sortir plus souvent.
local function addClover(card: TextButton)
	local clover = Instance.new("TextLabel")
	clover.Name = "Clover"
	clover.AnchorPoint = Vector2.new(0.5, 0.5)
	clover.Position = UDim2.fromScale(0.88, 0.24) -- sous le bandeau : il cacherait la fin de la rareté sur téléphone
	clover.Size = UDim2.fromScale(0.16, 0.16)
	clover.SizeConstraint = Enum.SizeConstraint.RelativeXX
	clover.BackgroundTransparency = 1
	clover.Text = "🍀"
	clover.TextScaled = true
	clover.ZIndex = 3
	clover.Parent = card
	local spin = TweenService:Create(
		clover,
		TweenInfo.new(1.2, Enum.EasingStyle.Back, Enum.EasingDirection.InOut, -1, false, 0.6),
		{ Rotation = 360 }
	)
	clover.Destroying:Once(function()
		spin:Cancel()
	end)
	spin:Play()
end

-- Manette : le stick passe d'un bouton à l'autre et reste dessus (pas de saut vers le reste de l'écran).
local function chain(buttons: { GuiButton })
	for index, button in buttons do
		button.NextSelectionLeft = buttons[index - 1] or button
		button.NextSelectionRight = buttons[index + 1] or button
		button.NextSelectionUp = button
		button.NextSelectionDown = button
	end
end

-- Zoom au survol ou à la sélection.
local function zoomOnFocus(card: TextButton, scale: UIScale)
	local live: Tween? = nil
	local function focus(target: number)
		if live then
			live:Cancel()
		end
		local zoom = TweenService:Create(scale, FOCUS, { Scale = target })
		zoom:Play()
		live = zoom
	end
	card.MouseEnter:Connect(function()
		focus(FOCUS_SCALE)
	end)
	card.MouseLeave:Connect(function()
		focus(1)
	end)
	card.SelectionGained:Connect(function()
		focus(FOCUS_SCALE)
	end)
	card.SelectionLost:Connect(function()
		focus(1)
	end)
end

-- Les deux cases sont pleines : les cartes tenues remplacent les trois proposées. `pick(case)` : 1 ou 2 pour
-- remplacer, 0 pour jeter.
local function showReplace(root: Frame, row: Frame, held: { string }, pick: (number) -> ())
	for _, child in row:GetChildren() do
		if child:IsA("Frame") then
			child:Destroy()
		end
	end
	row.Size = UDim2.fromScale(1, 0.66) -- place pour le bouton « jeter » en dessous
	row.Position = UDim2.fromScale(0.5, 0.84)

	local buttons: { GuiButton } = {}
	for index, id in held do
		local bonus = BonusData.byId[id]
		if bonus then
			local slot, card, scale = makeCard(bonus, index, 0)
			local full = card:FindFirstChild("Owned", true)
			if full then
				full:Destroy()
			end
			slot.Parent = row
			zoomOnFocus(card, scale)
			card.Activated:Connect(function()
				pick(index)
			end)
			table.insert(buttons, card)
		end
	end

	local discard = Instance.new("TextButton")
	discard.Name = "Discard"
	discard.AnchorPoint = Vector2.new(0.5, 1)
	discard.Position = UDim2.fromScale(0.5, 1)
	discard.Size = UDim2.fromScale(0.34, 0.13)
	discard.BackgroundColor3 = DANGER
	discard.FontFace = TITLE_FONT
	discard.TextColor3 = WHITE
	discard.TextScaled = true
	discard.Text = Texts.BonusDiscard
	discard.Modal = true
	Instance.new("UICorner").Parent = discard
	local margin = Instance.new("UIPadding")
	margin.PaddingTop = UDim.new(0.15, 0)
	margin.PaddingBottom = UDim.new(0.15, 0)
	margin.Parent = discard
	discard.Parent = root
	discard.Activated:Connect(function()
		pick(0)
	end)

	chain(buttons)
	for _, button in buttons do
		button.NextSelectionDown = discard
	end
	discard.NextSelectionUp = buttons[1]
	discard.NextSelectionLeft, discard.NextSelectionRight, discard.NextSelectionDown = discard, discard, discard
	if UserInputService.GamepadEnabled then
		GuiService.SelectedObject = discard -- jamais présélectionner une carte à remplacer
	end
end

local function open(offer: Types.BonusOffer)
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui") -- attendre avant de créer quoi que ce soit
	close()

	local bonuses: { BonusData.Bonus } = {}
	for _, id in offer.ids do
		local bonus = BonusData.byId[id]
		if bonus then -- un id inconnu est ignoré
			table.insert(bonuses, bonus)
		end
	end
	if #bonuses == 0 then
		return
	end

	local screen = Instance.new("ScreenGui")
	screen.Name = "BonusCards"
	screen.ResetOnSpawn = false
	screen.DisplayOrder = 15 -- au-dessus du HUD, sous le récap et les annonces
	screen.ZIndexBehavior = Enum.ZIndexBehavior.Sibling -- les effets d'apparition restent derrière / devant leur carte
	gui = screen

	-- Le voile remonte sous la barre Roblox ; les cartes, elles, restent en dessous.
	local inset = GuiService:GetGuiInset().Y
	local veil = Instance.new("Frame")
	veil.Name = "Veil"
	veil.Position = UDim2.fromOffset(0, -inset)
	veil.Size = UDim2.new(1, 0, 1, inset)
	veil.BackgroundColor3 = PANEL
	veil.BackgroundTransparency = VEIL_TRANSPARENCY
	veil.BorderSizePixel = 0
	veil.Parent = screen

	local root = Instance.new("Frame")
	root.Name = "Root"
	root.AnchorPoint = Vector2.new(0.5, 0.5)
	root.Position = UDim2.fromScale(0.5, 0.55)
	-- Petit écran (téléphone) : l'écran prend plus de place pour que les cartes restent lisibles.
	local smallScreen = workspace.CurrentCamera.ViewportSize.Y < 500
	root.Size = if smallScreen then UDim2.fromScale(0.9, 0.78) else UDim2.fromScale(0.9, 0.62)
	root.BackgroundTransparency = 1
	root.ZIndex = 2 -- au-dessus du voile
	root.Parent = screen

	-- Titre et secondes restantes sur une seule ligne : « Choisis un bonus (7 s) ».
	local title = makeLabel(root, "Title", 0, 0.12, 48, TITLE_FONT)
	title.AnchorPoint = Vector2.new(0.5, 0)
	title.Position = UDim2.fromScale(0.5, 0)
	title.ZIndex = 3 -- au-dessus des rayons des cartes rares
	outline(title)

	-- Barre du temps restant sous le titre, comme celle du minuteur du HUD.
	local track = Instance.new("Frame")
	track.Name = "TimeBar"
	track.AnchorPoint = Vector2.new(0.5, 0)
	track.Position = UDim2.fromScale(0.5, 0.135)
	track.Size = UDim2.fromScale(0.36, 0.022)
	track.BackgroundColor3 = TRACK
	track.BorderSizePixel = 0
	track.ZIndex = 3
	track.Parent = root
	local trackCorner = Instance.new("UICorner")
	trackCorner.CornerRadius = UDim.new(0.5, 0)
	trackCorner.Parent = track
	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.Size = UDim2.fromScale(1, 1)
	fill.BackgroundColor3 = WHITE
	fill.BorderSizePixel = 0
	fill.Parent = track
	trackCorner:Clone().Parent = fill
	local fillColor = Instance.new("UIGradient")
	fillColor.Color = ACCENT
	fillColor.Parent = fill
	local total = offer.endsAt - workspace:GetServerTimeNow()
	if total > 0 then -- la barre se vide jusqu'à la fin de la pause
		TweenService:Create(fill, TweenInfo.new(total, Enum.EasingStyle.Linear), { Size = UDim2.fromScale(0, 1) })
			:Play()
	else
		fill.Size = UDim2.fromScale(0, 1)
	end

	local row = Instance.new("Frame")
	row.Name = "Cards"
	row.AnchorPoint = Vector2.new(0.5, 1)
	row.Position = UDim2.fromScale(0.5, 1)
	row.Size = UDim2.fromScale(1, 0.82)
	row.BackgroundTransparency = 1
	row.Parent = root

	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0.03, 0)
	layout.Parent = row

	local owned = ownedCounts()
	local chosen = false
	local cards: { TextButton } = {}
	local newName: string? = nil -- nom de la carte joker en attente d'une case

	local function titleAt(remaining: number): string
		local seconds = math.max(0, math.ceil(remaining))
		return if newName
			then string.format(Texts.BonusReplaceTitle, newName, seconds)
			else string.format(Texts.BonusTitle, seconds)
	end

	local function send(id: string, slot: number)
		Net.fireServer("ChooseBonus", id, slot)
		close()
	end

	for index, bonus in bonuses do
		local slot, card, scale, art = makeCard(bonus, index, owned[bonus.id] or 0)
		slot.Parent = row
		table.insert(cards, card)
		if (owned.Clover or 0) > 0 and BonusData.isJoker(bonus) then
			addClover(card)
		end

		CardReveal.play(
			bonus.rarity,
			{ screen = screen, root = root, veil = veil, slot = slot, card = card, art = art, home = root.Position },
			(index - 1) * APPEAR_GAP
		)
		zoomOnFocus(card, scale)
		card.Activated:Connect(function()
			if chosen then
				return
			end
			chosen = true
			local held = BonusData.heldJokers(Players.LocalPlayer)
			if not BonusData.isJoker(bonus) or table.find(held, "") then
				send(bonus.id, 0)
				return
			end
			newName = bonus.name
			title.Text = titleAt(offer.endsAt - workspace:GetServerTimeNow())
			showReplace(root, row, held, function(place: number)
				send(if place == 0 then "" else bonus.id, place)
			end)
		end)
	end

	screen.Parent = playerGui

	-- Manette : la carte du milieu est présélectionnée, le stick passe d'une carte à l'autre, A valide.
	-- Le stick reste sur les cartes (pas de saut vers les boutons du reste de l'écran).
	chain(cards :: { any })
	-- Sélection une fois les cartes posées : une légendaire est cachée au début de son apparition.
	task.delay(1.2, function()
		if gui == screen and not chosen and UserInputService.GamepadEnabled and GuiService.SelectedObject == nil then
			GuiService.SelectedObject = cards[math.ceil(#cards / 2)]
		end
	end)

	task.spawn(function()
		while gui == screen do
			local remaining = offer.endsAt - workspace:GetServerTimeNow()
			if remaining < -1 then
				close() -- offre arrivée en retard ou pause déjà finie : on ne laisse pas « 0 s » affiché
				break
			end
			title.Text = titleAt(remaining)
			local urgent = remaining <= LOW_TIME
			title.TextColor3 = if urgent then DANGER else WHITE
			fillColor.Enabled = not urgent
			fill.BackgroundColor3 = if urgent then DANGER else WHITE
			task.wait(0.2)
		end
	end)
end

function BonusCards.start()
	-- Dessins chargés d'avance : ils sont là dès la première apparition des cartes.
	local images = {}
	for id, image in CardArt do
		if BonusData.byId[id] then -- seulement les cartes du jeu
			table.insert(images, image)
		end
	end
	task.spawn(ContentProvider.PreloadAsync, ContentProvider, images)
	Net.onClient("BonusOffer", open)
	ReplicatedStorage:GetAttributeChangedSignal("Phase"):Connect(function()
		if ReplicatedStorage:GetAttribute("Phase") ~= "Pause" then
			close()
		end
	end)
end

return BonusCards
