--!strict
-- Écran du choix de bonus (GAME.md, section 5) : 3 cartes pendant la pause, un clic, un doigt ou la manette envoie
-- ChooseBonus. Le serveur décide : sans choix à temps, il prend une carte au hasard. L'écran se ferme au choix ou à
-- la fin de la pause. Affichage seulement : couleur de rareté, compte à rebours, cumul déjà pris, petite animation.
-- Les icônes des bonus viendront avec le graphiste (place prévue au-dessus du nom).

local GuiService = game:GetService("GuiService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local BonusData = require(ReplicatedStorage.Shared.BonusData)
local Net = require(ReplicatedStorage.Shared.Net)
local Texts = require(ReplicatedStorage.Shared.Texts)
local Types = require(ReplicatedStorage.Shared.Types)

local APPEAR = TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
local FOCUS = TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local APPEAR_GAP = 0.08 -- les cartes arrivent l'une après l'autre
local FOCUS_SCALE = 1.08 -- carte survolée ou sélectionnée à la manette

local CARD_COLOR = Color3.fromRGB(20, 24, 40)
local DARK_TEXT = Color3.fromRGB(20, 24, 40)
local WHITE = Color3.new(1, 1, 1)

local BonusCards = {}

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

local function makeLabel(parent: Instance, name: string, order: number, height: number, maxSize: number): TextLabel
	local label = Instance.new("TextLabel")
	label.Name = name
	label.LayoutOrder = order
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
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

local function makeCard(bonus: BonusData.Bonus, order: number, owned: number): (TextButton, UIScale)
	local color = BonusData.rarityColors[bonus.rarity]

	local card = Instance.new("TextButton")
	card.Name = bonus.id
	card.LayoutOrder = order
	card.Text = ""
	card.AutoButtonColor = false
	card.BackgroundColor3 = CARD_COLOR
	card.Size = UDim2.fromScale(0.3, 1)
	card.ClipsDescendants = true
	Instance.new("UICorner").Parent = card

	local ratio = Instance.new("UIAspectRatioConstraint")
	ratio.AspectRatio = 0.75 -- carte en hauteur, grande assez pour un doigt
	ratio.Parent = card

	local border = Instance.new("UIStroke")
	border.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	border.Color = color
	border.Thickness = 4
	border.Parent = card

	local scale = Instance.new("UIScale")
	scale.Scale = 0
	scale.Parent = card

	local layout = Instance.new("UIListLayout")
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.Padding = UDim.new(0.03, 0)
	layout.Parent = card

	-- Bandeau de rareté en haut, couleur pleine.
	local band = makeLabel(card, "Rarity", 1, 0.16, 28)
	band.Size = UDim2.fromScale(1, 0.16)
	band.BackgroundTransparency = 0
	band.BackgroundColor3 = color
	band.TextColor3 = if bonus.rarity == "Common" or bonus.rarity == "Legendary" then DARK_TEXT else WHITE
	band.Text = Texts.Rarity[bonus.rarity]
	Instance.new("UICorner").Parent = band -- suit l'arrondi de la carte

	-- Place réservée à l'icône (graphiste, plus tard) : garde le nom au même endroit sur toutes les cartes.
	local iconSlot = Instance.new("Frame")
	iconSlot.Name = "IconSlot"
	iconSlot.LayoutOrder = 2
	iconSlot.BackgroundTransparency = 1
	iconSlot.Size = UDim2.fromScale(1, 0.12)
	iconSlot.Parent = card

	local name = makeLabel(card, "BonusName", 3, 0.2, 40)
	name.Text = bonus.name

	local description = makeLabel(card, "Description", 4, 0.3, 26)
	description.Font = Enum.Font.Gotham
	description.Text = bonus.description

	local max = bonus.max
	if max and owned > 0 then
		local stacks = makeLabel(card, "Owned", 5, 0.1, 20)
		stacks.TextColor3 = color
		stacks.Text = string.format(Texts.BonusOwned, owned, max)
	end

	return card, scale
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
	gui = screen

	local root = Instance.new("Frame")
	root.Name = "Root"
	root.AnchorPoint = Vector2.new(0.5, 0.5)
	root.Position = UDim2.fromScale(0.5, 0.55)
	-- Petit écran (téléphone) : l'écran prend plus de place pour que les cartes restent lisibles.
	local smallScreen = workspace.CurrentCamera.ViewportSize.Y < 500
	root.Size = if smallScreen then UDim2.fromScale(0.9, 0.78) else UDim2.fromScale(0.9, 0.62)
	root.BackgroundTransparency = 1
	root.Parent = screen

	-- Titre et secondes restantes sur une seule ligne : « Choisis un bonus (7 s) ».
	local title = makeLabel(root, "Title", 0, 0.14, 48)
	title.AnchorPoint = Vector2.new(0.5, 0)
	title.Position = UDim2.fromScale(0.5, 0)
	title.TextStrokeTransparency = 0.4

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

	for index, bonus in bonuses do
		local card, scale = makeCard(bonus, index, owned[bonus.id] or 0)
		card.Parent = row
		table.insert(cards, card)

		local appear =
			TweenInfo.new(APPEAR.Time, APPEAR.EasingStyle, APPEAR.EasingDirection, 0, false, index * APPEAR_GAP)
		local live = TweenService:Create(scale, appear, { Scale = 1 })
		live:Play()
		local function focus(target: number)
			live:Cancel()
			live = TweenService:Create(scale, FOCUS, { Scale = target })
			live:Play()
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
		card.Activated:Connect(function()
			if chosen then
				return
			end
			chosen = true
			Net.fireServer("ChooseBonus", bonus.id)
			close()
		end)
	end

	screen.Parent = playerGui

	-- Manette : la carte du milieu est présélectionnée, le stick passe d'une carte à l'autre, A valide.
	-- Le stick reste sur les cartes (pas de saut vers les boutons du reste de l'écran).
	for index, card in cards do
		card.NextSelectionLeft = cards[index - 1] or card
		card.NextSelectionRight = cards[index + 1] or card
		card.NextSelectionUp = card
		card.NextSelectionDown = card
	end
	if UserInputService.GamepadEnabled then
		GuiService.SelectedObject = cards[math.ceil(#cards / 2)]
	end

	task.spawn(function()
		while gui == screen do
			local remaining = offer.endsAt - workspace:GetServerTimeNow()
			if remaining < -1 then
				close() -- offre arrivée en retard ou pause déjà finie : on ne laisse pas « 0 s » affiché
				break
			end
			title.Text = string.format(Texts.BonusTitle, math.max(0, math.ceil(remaining)))
			task.wait(0.2)
		end
	end)
end

function BonusCards.start()
	Net.onClient("BonusOffer", open)
	ReplicatedStorage:GetAttributeChangedSignal("Phase"):Connect(function()
		if ReplicatedStorage:GetAttribute("Phase") ~= "Pause" then
			close()
		end
	end)
end

return BonusCards
