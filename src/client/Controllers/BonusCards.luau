--!strict
-- Écran du choix de bonus (GAME.md, section 5) : 3 cartes pendant la pause, un clic, un doigt ou la manette envoie
-- ChooseBonus ; le bouton « Passer » n'en prend aucune. Carte joker avec les deux cases pleines : on montre les deux
-- cartes tenues (toucher = la remplacer) et un bouton pour jeter la nouvelle. Le serveur décide : sans choix à temps,
-- il prend une carte au hasard. L'écran se ferme au choix ou à la fin de la pause. Affichage seulement. Style cartoon :
-- cartes dessinées par Controllers/CardFace, animées par Controllers/CardReveal.

local ContentProvider = game:GetService("ContentProvider")
local GamepadService = game:GetService("GamepadService")
local GuiService = game:GetService("GuiService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local BonusData = require(ReplicatedStorage.Shared.BonusData)
local CardArt = require(ReplicatedStorage.Shared.CardArt)
local CardFace = require(script.Parent.CardFace)
local CardReveal = require(script.Parent.CardReveal)
local Cartoon = require(script.Parent.Cartoon)
local Flipbook = require(script.Parent.Flipbook)
local Sounds = require(script.Parent.Sounds)
local Net = require(ReplicatedStorage.Shared.Net)
local Texts = require(ReplicatedStorage.Shared.Texts)
local Types = require(ReplicatedStorage.Shared.Types)
local XPBar = require(script.Parent.XPBar)

local APPEAR_GAP = 0.15 -- les cartes arrivent l'une après l'autre (apparition selon la rareté : CardReveal)
local DOUBLE_TAP = 0.4 -- secondes : le même appui ne choisit pas aussi la carte à remplacer
local LOW_TIME = 3 -- secondes : titre et barre passent en rouge
local VEIL_TRANSPARENCY = 0.45 -- assombrit l'arène derrière les cartes

local BonusCards = { Place = "Match" } -- partie seulement (Shared/Bootstrap)

local gui: ScreenGui? = nil

-- Manette : rend le stick au personnage. À faire avant de désactiver ou de détruire un bouton sélectionné : sinon Roblox
-- sélectionne le bouton voisin (Réglages) et le stick navigue dans l'écran au lieu de faire courir.
local function freeStick()
	GuiService.SelectedObject = nil
	GamepadService:DisableGamepadCursor() -- curseur (R3) qui a servi à cliquer sur la carte
end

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

-- Ligne du bas de la carte : déjà prise, ou jokers pleins.
local function noteOf(bonus: BonusData.Bonus, owned: number): string?
	if BonusData.isJoker(bonus) and owned == 0 and not table.find(BonusData.heldJokers(Players.LocalPlayer), "") then
		return Texts.BonusFull
	elseif bonus.max and owned > 0 then
		return string.format(Texts.BonusOwned, owned, bonus.max)
	end
	return nil
end

-- Une carte = un emplacement (rangé par la liste, effets d'apparition autour) > un pivot (survol) > la carte.
local function makeCard(bonus: BonusData.Bonus, order: number, note: string?, lite: boolean): (Frame, CardFace.Face)
	local slot = Instance.new("Frame")
	slot.Name = bonus.id
	slot.LayoutOrder = order
	slot.BackgroundTransparency = 1
	slot.Size = UDim2.fromScale(0.3, 1)
	local ratio = Instance.new("UIAspectRatioConstraint")
	ratio.AspectRatio = CardFace.RATIO -- carte en hauteur, grande assez pour un doigt
	ratio.Parent = slot

	local pivot = Instance.new("Frame")
	pivot.Name = "Pivot"
	pivot.AnchorPoint = Vector2.new(0.5, 0.5)
	pivot.Position = UDim2.fromScale(0.5, 0.5)
	pivot.BackgroundTransparency = 1
	pivot.Size = UDim2.fromScale(1, 1)
	pivot.ZIndex = 2 -- entre les effets de derrière (1) et ceux de devant (3)
	pivot.Parent = slot
	local zoom = Instance.new("UIScale")
	zoom.Parent = pivot

	local face = CardFace.new(bonus, note, lite)
	local card = face.card
	card.Parent = pivot
	local function focus(on: boolean): () -> ()
		return function()
			CardReveal.focus(pivot, zoom, on)
		end
	end
	card.MouseEnter:Connect(focus(true))
	card.MouseLeave:Connect(focus(false))
	card.SelectionGained:Connect(focus(true))
	card.SelectionLost:Connect(focus(false))
	return slot, face
end

-- Trèfle : il tourne dans le coin des cartes épiques et légendaires, celles qu'il fait sortir plus souvent.
local function addClover(front: Frame)
	local clover = Instance.new("TextLabel")
	clover.Name = "Clover"
	clover.AnchorPoint = Vector2.new(0.5, 0.5)
	clover.Position = UDim2.fromScale(0.86, 0.13) -- sous l'étiquette de rareté
	clover.Size = UDim2.fromScale(0.16, 0.16)
	clover.SizeConstraint = Enum.SizeConstraint.RelativeXX
	clover.BackgroundTransparency = 1
	clover.Text = "🍀"
	clover.TextScaled = true
	clover.ZIndex = 5
	clover.Parent = front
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

-- Bouton sous les cartes : « Passer » ou « jeter ».
local function bottomButton(root: Frame, name: string, text: string, colors: Cartoon.Pair): TextButton
	local button = Cartoon.button(root, name, text, colors, 30)
	button.AnchorPoint = Vector2.new(0.5, 1)
	button.Position = UDim2.fromScale(0.5, 1)
	button.Size = UDim2.fromScale(0.34, 0.11)
	button.Modal = true
	return button
end

-- Manette : bas depuis une carte = le bouton du dessous, haut = retour aux cartes.
local function chainBottom(cards: { GuiButton }, button: GuiButton)
	for _, card in cards do
		card.NextSelectionDown = button
	end
	button.NextSelectionUp = cards[math.ceil(#cards / 2)]
	button.NextSelectionLeft, button.NextSelectionRight, button.NextSelectionDown = button, button, button
end

-- Les deux cases sont pleines : les cartes tenues remplacent les trois proposées. `pick(case)` : 1 ou 2 pour
-- remplacer, 0 pour jeter.
local function showReplace(
	root: Frame,
	row: Frame,
	held: { string },
	lite: boolean,
	pick: (number, { CardFace.Face }) -> ()
)
	for _, child in row:GetChildren() do
		if child:IsA("Frame") then
			child:Destroy()
		end
	end

	local buttons: { GuiButton } = {}
	local faces: { CardFace.Face } = {}
	for index, id in held do
		local bonus = BonusData.byId[id]
		if bonus then
			local slot, face = makeCard(bonus, index, nil, lite)
			slot.Parent = row
			CardReveal.idle(face, slot, lite)
			face.card.Activated:Connect(function()
				pick(index, faces)
			end)
			table.insert(faces, face)
			table.insert(buttons, face.card)
		end
	end

	local discard = bottomButton(root, "Discard", Texts.BonusDiscard, Cartoon.RED)
	discard.Activated:Connect(function()
		pick(0, faces)
	end)

	chain(buttons)
	chainBottom(buttons, discard)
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
	veil.BackgroundColor3 = Cartoon.WINDOW[2]
	veil.BackgroundTransparency = VEIL_TRANSPARENCY
	veil.BorderSizePixel = 0
	veil.Parent = screen

	local root = Instance.new("Frame")
	root.Name = "Root"
	root.AnchorPoint = Vector2.new(0.5, 0.5)
	-- Petit écran (téléphone) : l'écran prend plus de place pour que les cartes restent lisibles.
	local smallScreen = workspace.CurrentCamera.ViewportSize.Y < 500
	root.Position = UDim2.fromScale(0.5, if smallScreen then 0.5 else 0.57)
	root.Size = if smallScreen then UDim2.fromScale(0.96, 0.94) else UDim2.fromScale(0.9, 0.8)
	root.BackgroundTransparency = 1
	root.ZIndex = 2 -- au-dessus du voile
	root.Parent = screen

	-- Titre et secondes restantes sur un bandeau : « Choisis un bonus (7 s) ».
	local banner = Instance.new("Frame")
	banner.Name = "Title"
	banner.AnchorPoint = Vector2.new(0.5, 0)
	banner.Position = UDim2.fromScale(0.5, 0)
	banner.Size = UDim2.fromScale(0.36, 0.095)
	banner.Rotation = -1
	banner.ZIndex = 3 -- au-dessus des rayons des cartes rares
	banner.Parent = root
	Cartoon.paint(banner, Cartoon.YELLOW, true)
	Cartoon.corner(banner, UDim.new(0.3, 0))
	Cartoon.outline(banner, if smallScreen then 2 else 4)
	local title = Cartoon.label(banner, "Text", "", 44, nil, if smallScreen then 1.5 else 3)
	title.AnchorPoint = Vector2.new(0.5, 0.5)
	title.Position = UDim2.fromScale(0.5, 0.42)
	title.Size = UDim2.fromScale(0.92, 0.7)
	local pop = Instance.new("UIScale")
	pop.Scale = 0
	pop.Parent = banner
	TweenService:Create(pop, TweenInfo.new(0.35, Enum.EasingStyle.Back), { Scale = 1 }):Play()

	-- Barre du temps restant, sous le bandeau.
	local track = Instance.new("Frame")
	track.Name = "TimeBar"
	track.AnchorPoint = Vector2.new(0.5, 0)
	track.Position = UDim2.fromScale(0.5, 0.122)
	track.Size = UDim2.fromScale(0.27, 0.022)
	track.BackgroundColor3 = Cartoon.INK
	track.BorderSizePixel = 0
	track.ZIndex = 3
	track.Parent = root
	Cartoon.corner(track, UDim.new(0.5, 0))
	Cartoon.outline(track, if smallScreen then 1.5 else 3)
	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.Size = UDim2.fromScale(1, 1)
	fill.BorderSizePixel = 0
	fill.Parent = track
	Cartoon.corner(fill, UDim.new(0.5, 0))
	Cartoon.paint(fill, Cartoon.YELLOW)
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
	row.Position = UDim2.fromScale(0.5, 0.87) -- place pour le bouton du dessous
	row.Size = UDim2.fromScale(1, 0.6)
	row.BackgroundTransparency = 1
	row.Parent = root

	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0.08, 0) -- place des ornements
	layout.Parent = row

	local owned = ownedCounts()
	local chosen = false
	local cards: { TextButton } = {}
	local faces: { CardFace.Face } = {}
	local shown = 0 -- secondes avant que toutes les cartes soient retournées
	local newName: string? = nil -- nom de la carte joker en attente d'une case

	local function titleAt(remaining: number): string
		local seconds = math.max(0, math.ceil(remaining))
		return if newName
			then string.format(Texts.BonusReplaceTitle, newName, seconds)
			else string.format(Texts.BonusTitle, seconds)
	end

	-- Le choix part tout de suite ; l'écran se ferme après une courte animation.
	local function send(id: string, slot: number, group: { CardFace.Face }, chosenFace: CardFace.Face?)
		Net.fireServer("ChooseBonus", id, slot)
		freeStick()
		if id ~= "" then
			Sounds.play("CardPick")
		end
		CardReveal.pick(group, chosenFace, smallScreen)
		task.delay(CardReveal.PICK, function()
			if gui == screen then
				close()
			end
		end)
	end

	local skip = bottomButton(root, "Skip", Texts.BonusSkip, Cartoon.BLUE)
	skip.Interactable = false -- comme les cartes : un appui en fin de vague ne doit pas passer le choix sans les voir
	skip.Activated:Connect(function()
		if chosen then
			return
		end
		chosen = true
		freeStick()
		skip:Destroy()
		send("", 0, faces, nil) -- id vide : le serveur ne donne rien
	end)

	for index, bonus in bonuses do
		local slot, face = makeCard(bonus, index, noteOf(bonus, owned[bonus.id] or 0), smallScreen)
		slot.Parent = row
		table.insert(cards, face.card)
		table.insert(faces, face)
		if (owned.Clover or 0) > 0 and BonusData.isJoker(bonus) then
			addClover(face.front)
		end

		local delay = (index - 1) * APPEAR_GAP
		shown = math.max(shown, delay + CardReveal.time(bonus.rarity))
		CardReveal.play(
			bonus.rarity,
			{ root = root, veil = veil, slot = slot, face = face, home = root.Position, lite = smallScreen },
			delay
		)
		face.card.Activated:Connect(function()
			if chosen then
				return
			end
			chosen = true
			freeStick()
			skip:Destroy()
			local held = BonusData.heldJokers(Players.LocalPlayer)
			if not BonusData.isJoker(bonus) or table.find(held, "") then
				send(bonus.id, 0, faces, face)
				return
			end
			newName = bonus.name
			title.Text = titleAt(offer.endsAt - workspace:GetServerTimeNow())
			local replaced = false
			local openedAt = os.clock()
			TweenService:Create(veil, TweenInfo.new(0.3), { BackgroundTransparency = VEIL_TRANSPARENCY }):Play()
			showReplace(root, row, held, smallScreen, function(place: number, group: { CardFace.Face })
				if replaced or os.clock() - openedAt < DOUBLE_TAP then
					return
				end
				replaced = true
				send(if place == 0 then "" else bonus.id, place, group, nil)
			end)
		end)
	end

	screen.Parent = playerGui
	Sounds.play("CardsDeal")

	-- Manette : la carte du milieu est présélectionnée, le stick passe d'une carte à l'autre, A valide.
	-- Le stick reste sur les cartes (pas de saut vers les boutons du reste de l'écran).
	chain(cards :: { any })
	chainBottom(cards :: { any }, skip)
	-- Sélection une fois toutes les cartes retournées.
	task.delay(shown, function()
		if gui ~= screen or chosen then
			return
		end
		skip.Interactable = true
		if UserInputService.GamepadEnabled and GuiService.SelectedObject == nil then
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
			local colors = if remaining <= LOW_TIME then Cartoon.RED else Cartoon.YELLOW
			Cartoon.paint(banner, colors, true)
			Cartoon.paint(fill, colors)
			task.wait(0.2)
		end
	end)
end

function BonusCards.start()
	-- Dessins chargés d'avance : ils sont là dès la première apparition des cartes.
	local images = { table.unpack(XPBar.IMAGES) }
	for _, image in Flipbook.IMAGES do
		table.insert(images, image)
	end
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
