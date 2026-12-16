--!strict
-- Hub : fenêtre de la boutique en pièces (#159, GAME.md section 9). Première version simple : parler au vendeur du
-- hub (Workspace.Hub.Shop.Seller) ouvre une fenêtre avec un onglet par catégorie ; chaque objet montre son nom, sa
-- rareté (couleur et mot), son prix et un bouton BUY / EQUIP / EQUIPPED. Fenêtre ouverte : le joueur ne bouge plus.
-- Le client demande (Buy, Equip, Unequip), le serveur décide (Systems/Shop) : l'écran se redessine seulement quand
-- les attributs Wallet, Owned et Equipped du joueur changent, jamais en supposant que la demande a marché.

local ContextActionService = game:GetService("ContextActionService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BonusData = require(ReplicatedStorage.Shared.BonusData)
local Catalog = require(ReplicatedStorage.Shared.Catalog)
local Equipped = require(ReplicatedStorage.Shared.Util.Equipped)
local Net = require(ReplicatedStorage.Shared.Net)
local Texts = require(ReplicatedStorage.Shared.Texts)

local PANEL = Color3.fromRGB(20, 24, 40)
local CARD = Color3.fromRGB(34, 40, 62)
local LIGHT = Color3.fromRGB(240, 244, 255)
local GREEN = Color3.fromRGB(70, 200, 110)
local BLUE = Color3.fromRGB(60, 140, 255)
local GREY = Color3.fromRGB(90, 96, 112)

local BLOCK = "ShopOpen"
-- Touches du dash (Controllers/Dash) et des figures (Controllers/Figures), clavier et manette. Pas le clic gauche :
-- il avalerait aussi les clics sur la fenêtre. Le voile plein écran (Backdrop) reçoit les clics hors de la fenêtre.
local BLOCKED: { Enum.KeyCode | Enum.UserInputType } = {
	Enum.KeyCode.LeftShift,
	Enum.KeyCode.RightShift,
	Enum.KeyCode.ButtonB,
	Enum.KeyCode.E,
	Enum.KeyCode.ButtonY,
}

local Shop = { Place = "Hub" } -- hub seulement (Shared/Bootstrap)

local function corner(parent: Instance, radius: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius)
	c.Parent = parent
end

local function label(parent: Instance, text: string, color: Color3): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Font = Enum.Font.FredokaOne
	l.TextScaled = true
	l.TextColor3 = color
	l.Text = text
	l.Parent = parent
	return l
end

local function button(parent: Instance, text: string, color: Color3): TextButton
	local b = Instance.new("TextButton")
	b.BackgroundColor3 = color
	b.Font = Enum.Font.FredokaOne
	b.TextScaled = true
	b.TextColor3 = LIGHT
	b.Text = text
	b.AutoButtonColor = true
	b.Parent = parent
	corner(b, 10)
	return b
end

-- Ids possédés (attribut Owned, JSON : liste d'ids). Une valeur abîmée compte comme « rien ».
local function owned(player: Player): { [string]: true }
	local result: { [string]: true } = {}
	local raw = player:GetAttribute("Owned")
	local ok, list = pcall(HttpService.JSONDecode, HttpService, if typeof(raw) == "string" then raw else "[]")
	if ok and typeof(list) == "table" then
		for _, id in list do
			if typeof(id) == "string" then
				result[id] = true
			end
		end
	end
	return result
end

function Shop.start()
	local player = Players.LocalPlayer
	local gui = Instance.new("ScreenGui")
	gui.Name = "Shop"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 12 -- au-dessus du porte-monnaie et du HUD du hub, sous les récaps
	gui.Parent = player:WaitForChild("PlayerGui")

	-- Voile plein écran derrière la fenêtre : un clic à côté ne lance pas de figure et ferme la boutique.
	local backdrop = Instance.new("TextButton")
	backdrop.Name = "Backdrop"
	backdrop.Text = ""
	backdrop.AutoButtonColor = false
	backdrop.BackgroundColor3 = Color3.new(0, 0, 0)
	backdrop.BackgroundTransparency = 0.6
	backdrop.Size = UDim2.new(1, 0, 1, 60)
	backdrop.Position = UDim2.fromOffset(0, -60) -- remonte sous la barre de Roblox
	backdrop.Visible = false
	backdrop.Parent = gui

	local window = Instance.new("Frame")
	window.Name = "Window"
	window.AnchorPoint = Vector2.new(0.5, 0.5)
	window.Position = UDim2.fromScale(0.5, 0.5)
	window.Size = UDim2.fromScale(0.8, 0.8)
	window.BackgroundColor3 = PANEL
	window.BackgroundTransparency = 0.05
	window.Visible = false
	window.Active = true -- les touchers sur la fenêtre ne passent pas aux boutons dessous (dash, figure)
	window.Parent = gui
	corner(window, 16)
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(900, 620)
	limit.Parent = window

	local title = label(window, Texts.ShopTitle, LIGHT)
	title.Position = UDim2.fromScale(0.03, 0.02)
	title.Size = UDim2.fromScale(0.4, 0.09)
	title.TextXAlignment = Enum.TextXAlignment.Left

	local close = button(window, "X", Color3.fromRGB(200, 70, 70))
	close.Name = "Close"
	close.AnchorPoint = Vector2.new(1, 0)
	close.Position = UDim2.fromScale(0.98, 0.02)
	close.Size = UDim2.fromScale(0.07, 0.09)
	close.Modal = true -- libère la souris tant que la boutique est ouverte (caméra libre, première personne)
	local square = Instance.new("UIAspectRatioConstraint")
	square.Parent = close

	local tabs = Instance.new("Frame")
	tabs.Name = "Tabs"
	tabs.BackgroundTransparency = 1
	tabs.Position = UDim2.fromScale(0.03, 0.13)
	tabs.Size = UDim2.fromScale(0.94, 0.08)
	tabs.Parent = window
	local tabLayout = Instance.new("UIListLayout")
	tabLayout.FillDirection = Enum.FillDirection.Horizontal
	tabLayout.Padding = UDim.new(0.01, 0)
	tabLayout.SortOrder = Enum.SortOrder.LayoutOrder -- ordre du catalogue, pas l'ordre alphabétique
	tabLayout.Parent = tabs

	local grid = Instance.new("ScrollingFrame")
	grid.Name = "Items"
	grid.BackgroundTransparency = 1
	grid.BorderSizePixel = 0
	grid.Position = UDim2.fromScale(0.03, 0.24)
	grid.Size = UDim2.fromScale(0.94, 0.73)
	grid.AutomaticCanvasSize = Enum.AutomaticSize.Y
	grid.CanvasSize = UDim2.new()
	grid.ScrollBarThickness = 6
	grid.Parent = window
	local gridLayout = Instance.new("UIGridLayout")
	gridLayout.CellSize = UDim2.new(0.31, 0, 0, 120)
	gridLayout.CellPadding = UDim2.new(0.02, 0, 0, 10)
	gridLayout.SortOrder = Enum.SortOrder.LayoutOrder
	gridLayout.Parent = grid

	local current = Catalog.categories[1]
	local tabButtons: { [string]: TextButton } = {}

	local function redraw()
		for name, tab in tabButtons do
			tab.BackgroundColor3 = if name == current then BLUE else GREY
		end
		for _, child in grid:GetChildren() do
			if child:IsA("Frame") then
				child:Destroy()
			end
		end
		local wallet = player:GetAttribute("Wallet")
		local coins = if typeof(wallet) == "number" then wallet else 0
		local mine = owned(player)
		local equipped = Equipped.decode(player:GetAttribute("Equipped"))
		for order, item in Catalog.items do
			if item.category ~= current then
				continue
			end
			local rarityColor = BonusData.rarityColors[item.rarity]
			local card = Instance.new("Frame")
			card.Name = item.id
			card.LayoutOrder = table.find(Catalog.rarities, item.rarity) :: number * 1000 + order -- commun → légendaire
			card.BackgroundColor3 = CARD
			card.Parent = grid
			corner(card, 12)
			local edge = Instance.new("UIStroke")
			edge.Color = rarityColor
			edge.Thickness = 2
			edge.Parent = card

			local name = label(card, item.name, LIGHT)
			name.Position = UDim2.fromScale(0.06, 0.06)
			name.Size = UDim2.fromScale(0.88, 0.28)
			local rarity = label(card, item.rarity, rarityColor)
			rarity.Position = UDim2.fromScale(0.06, 0.34)
			rarity.Size = UDim2.fromScale(0.88, 0.18)

			local action: TextButton
			if equipped[item.category] == item.id then
				action = button(card, Texts.ShopEquipped, GREEN)
				action.Activated:Connect(function()
					Net.fireServer("Unequip", item.category)
				end)
			elseif mine[item.id] then
				action = button(card, Texts.ShopEquip, BLUE)
				action.Activated:Connect(function()
					Net.fireServer("Equip", item.id)
				end)
			else
				local affordable = coins >= item.price
				action = button(card, `{Texts.ShopBuy}  {item.price}`, if affordable then GREEN else GREY)
				action.AutoButtonColor = affordable
				if affordable then
					action.Activated:Connect(function()
						Net.fireServer("Buy", item.id)
					end)
				end
			end
			action.Name = "Action"
			action.Position = UDim2.fromScale(0.06, 0.58)
			action.Size = UDim2.fromScale(0.88, 0.34)
		end
	end

	for order, category in Catalog.categories do
		local tab = button(tabs, category, GREY)
		tab.Name = category
		tab.LayoutOrder = order
		tab.Size = UDim2.fromScale(0.19, 1)
		tab.Activated:Connect(function()
			current = category
			grid.CanvasPosition = Vector2.zero -- chaque onglet s'ouvre en haut de sa liste
			redraw()
		end)
		tabButtons[category] = tab
	end

	-- Fenêtre ouverte : le joueur ne bouge plus, ne saute plus, ne fait ni dash ni figure.
	local controls = (require(player:WaitForChild("PlayerScripts"):WaitForChild("PlayerModule")) :: any):GetControls()
	local prompt: ProximityPrompt? = nil

	local function setOpen(visible: boolean)
		window.Visible = visible
		backdrop.Visible = visible
		if prompt then
			prompt.Enabled = not visible
		end
		if visible then
			controls:Disable()
			-- Au-dessus du dash (High) et des figures : avale leurs touches tant que la boutique est ouverte.
			ContextActionService:BindActionAtPriority(BLOCK, function()
				return Enum.ContextActionResult.Sink
			end, false, Enum.ContextActionPriority.High.Value + 1, table.unpack(BLOCKED))
			redraw()
		else
			ContextActionService:UnbindAction(BLOCK)
			controls:Enable()
		end
	end
	close.Activated:Connect(function()
		setOpen(false)
	end)
	backdrop.Activated:Connect(function()
		setOpen(false)
	end)
	for _, name in { "Wallet", "Owned", "Equipped" } do
		player:GetAttributeChangedSignal(name):Connect(function()
			if window.Visible then
				redraw()
			end
		end)
	end

	-- La boutique s'ouvre seulement en parlant au vendeur : il faut s'approcher du stand.
	local hub = workspace:WaitForChild("Hub", 10)
	local stand = hub and hub:WaitForChild("Shop", 10)
	local seller = stand and stand:WaitForChild("Seller", 10)
	local root = seller and seller:WaitForChild("HumanoidRootPart", 10)
	if not root then
		warn("[Shop] vendeur introuvable (Workspace.Hub.Shop.Seller.HumanoidRootPart) : boutique fermée")
		return
	end
	local talk = Instance.new("ProximityPrompt")
	talk.ActionText = Texts.ShopTitle
	talk.ObjectText = ""
	talk.MaxActivationDistance = 12
	talk.RequiresLineOfSight = false
	talk.KeyboardKeyCode = Enum.KeyCode.F -- E lance une figure (Controllers/Figures)
	talk.GamepadKeyCode = Enum.KeyCode.ButtonX -- Y lance une figure, B un dash
	talk.Triggered:Connect(function()
		setOpen(true)
	end)
	talk.Parent = root
	prompt = talk
end

return Shop
