--!strict
-- Hub : cadeau de connexion (GAME.md section 7, Shared/Daily, Systems/Daily). Les 7 jours du cycle et le bouton pour
-- prendre celui du jour ; un cadeau déjà pris montre le temps restant avant le suivant (minuit UTC).
-- Ouverture : toute seule à l'arrivée si un cadeau attend (après la récap de la Coupe, jamais par-dessus un autre menu
-- ni dans la file), ou bouton à droite de PASS.
-- Le client demande (ClaimGift), le serveur décide : l'écran ne change qu'avec les attributs DailyGift et Wallet.

local GuiService = game:GetService("GuiService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Badge = require(script.Parent.Badge)
local Cartoon = require(script.Parent.Cartoon)
local Catalog = require(ReplicatedStorage.Shared.Catalog)
local Daily = require(ReplicatedStorage.Shared.Daily)
local Freeze = require(script.Parent.Freeze)
local HubButtons = require(script.Parent.HubButtons)
local Juice = require(script.Parent.Juice)
local Net = require(ReplicatedStorage.Shared.Net)
local PassArt = require(script.Parent.PassArt)
local Reward = require(script.Parent.Reward)
local Shop = require(script.Parent.Shop)
local TweenService = game:GetService("TweenService")
local Texts = require(ReplicatedStorage.Shared.Texts)
local XPBar = require(script.Parent.XPBar)

local T = Texts.Gift
local box, place = PassArt.box, PassArt.place

local PINK: Cartoon.Pair = { Color3.fromHex("ff9bcb"), Color3.fromHex("e0458c") }
local ARRIVAL_DELAY = 1 -- s entre deux vérifications ; il en faut deux avant d'ouvrir : le hub se montre d'abord

type Day = { frame: Frame, border: UIStroke, scale: UIScale, done: Frame, art: Frame }

local GiftMenu = { Place = "Hub" } -- hub seulement (Shared/Bootstrap)

-- Cadeau publié par le serveur ; nil tant que la sauvegarde n'est pas chargée.
local function read(player: Player): { Streak: number, Last: number }?
	local raw = player:GetAttribute("DailyGift")
	if typeof(raw) ~= "string" then
		return nil
	end
	local ok, data = pcall(HttpService.JSONDecode, HttpService, raw)
	return if ok and typeof(data) == "table" then data :: any else nil
end

function GiftMenu.start()
	local player = Players.LocalPlayer
	local playerGui = player:WaitForChild("PlayerGui")
	while workspace.CurrentCamera.ViewportSize.Y <= 1 do -- les premières images, la taille vaut 1 × 1
		task.wait()
	end
	-- ponytail: mise en page choisie une fois (téléphone en paysage ou non), comme la boutique.
	local compact = workspace.CurrentCamera.ViewportSize.Y < 500

	local gui = Instance.new("ScreenGui")
	gui.Name = "GiftMenu"
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = 12 -- comme les autres menus du hub
	gui.Parent = playerGui

	local openButton = HubButtons.new(gui, "Gift", "", PINK, compact)
	local setBadge = PassArt.badge(openButton)
	local present = Badge.icon(openButton, "Day7")
	place(present, 0.5, 0.45, 0.86, 0.86)

	local backdrop = Instance.new("TextButton")
	backdrop.Name = "Backdrop"
	backdrop.Text = ""
	backdrop.AutoButtonColor = false
	backdrop.Selectable = false
	backdrop.BackgroundColor3 = Color3.fromHex("0b0820")
	backdrop.BackgroundTransparency = 0.45
	backdrop.Size = UDim2.new(1, 0, 1, 60)
	backdrop.Position = UDim2.fromOffset(0, -60) -- remonte sous la barre de Roblox
	backdrop.Visible = false
	backdrop.Parent = gui

	local radius = if compact then 14 else 24
	local window = box(gui, "Window", Cartoon.WINDOW)
	window.Active = true
	window.AnchorPoint = Vector2.new(0.5, 0.5)
	place(window, 0.5, 0.5, 0.9, if compact then 0.92 else 0.8)
	window.Visible = false
	Cartoon.corner(window, UDim.new(0, radius))
	Cartoon.outline(window, if compact then 3 else 5)
	local ratio = Instance.new("UIAspectRatioConstraint")
	ratio.AspectRatio = 1.5
	ratio.Parent = window
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(900, 600)
	limit.Parent = window
	local animate = Juice.window(window, backdrop)
	local opened = false -- pendant la fermeture, window.Visible reste vrai

	local headerH = 0.15
	local header = Cartoon.header(window, headerH, radius)
	place(Badge.icon(header, "Day7"), 0.07, 0.5, 1.05, 1.05)
	Cartoon.title(header, T.Title, 0.14, 0.5)
	local purse = box(header, "Coins", Cartoon.ROW, true)
	purse.AnchorPoint = Vector2.new(1, 0.5)
	place(purse, 0.92, 0.5, 0.23, 0.6)
	Cartoon.corner(purse, UDim.new(0.3, 0))
	Cartoon.outline(purse, 3)
	PassArt.coin(purse, 0.18, 0.46, 0.72)
	local purseText = Cartoon.label(purse, "Amount", "", 26, Cartoon.YELLOW[1])
	place(purseText, 0.34, 0.16, 0.6, 0.6)
	local counter = Reward.purse(purse, purseText, function()
		local coins = player:GetAttribute("Wallet")
		return if typeof(coins) == "number" then coins else nil
	end)
	local close = Cartoon.button(window, "Close", "X", Cartoon.RED, 30)
	close.AnchorPoint = Vector2.new(0.5, 0.5)
	close.SizeConstraint = Enum.SizeConstraint.RelativeYY
	close.Position = UDim2.new(1, -6, 0, 6)
	close.Size = UDim2.fromScale(headerH * 0.62, headerH * 0.62)
	close.Modal = true -- libère la souris tant que la fenêtre est ouverte

	-- Jours 1 à 4 en haut ; 5, 6 et le grand jour 7 (deux cases) en bas.
	local days: { Day } = {}
	for i, coins in Daily.gift do
		local last = i == #Daily.gift
		local column, row = (i - 1) % 4, (i - 1) // 4
		local card = box(window, "Day" .. i, if last then PassArt.GOLD else Cartoon.ROW)
		card.AnchorPoint = Vector2.new(0.5, 0.5)
		local width = if last then 0.46 else 0.22
		place(card, 0.03 + column * 0.24 + width / 2, 0.335 + row * 0.315, width, 0.285)
		Cartoon.corner(card, UDim.new(0, if compact then 10 else 18))
		local border = Cartoon.outline(card, if compact then 2.5 else 4)
		local scale = Instance.new("UIScale")
		scale.Parent = card
		place(Cartoon.label(card, "Day", string.format(T.Day, i), 24), 0.08, 0.05, 0.84, 0.2)
		-- Dans un carré centré : la pile de PassArt.coins est faite pour une case carrée.
		local art = box(card, "Art")
		art.AnchorPoint = Vector2.new(0.5, 0.5)
		art.SizeConstraint = Enum.SizeConstraint.RelativeYY
		place(art, 0.5, 0.48, 0.5, 0.5)
		PassArt.coins(art, last)
		place(Cartoon.label(card, "Coins", XPBar.spaced(coins), 30, Cartoon.YELLOW[1]), 0.08, 0.72, 0.84, 0.23)
		local done = PassArt.mark(card, "Done", "✓", Cartoon.GREEN)
		place(done, 0.5, 0.48, 0.5, 0.5)
		done.ZIndex = 3
		days[i] = { frame = card, border = border, scale = scale, done = done, art = art }
	end

	local claim = Cartoon.button(window, "Claim", "", Cartoon.GREEN, 32)
	place(claim, 0.03, 0.835, 0.46, 0.13)

	-- Code cadeau, à côté : la case, puis OK. La réponse s'affiche dans la case.
	local field = box(window, "Code", Cartoon.ROW)
	place(field, 0.52, 0.835, 0.3, 0.13)
	Cartoon.corner(field, UDim.new(0.3, 0))
	Cartoon.outline(field, if compact then 2.5 else 4)
	local input = Instance.new("TextBox")
	input.Name = "Input"
	input.BackgroundTransparency = 1
	input.ClearTextOnFocus = false
	input.FontFace = (claim:FindFirstChild("Label") :: TextLabel).FontFace
	input.Text = ""
	input.PlaceholderText = T.Code
	input.PlaceholderColor3 = Cartoon.MUTED
	input.TextColor3 = Cartoon.WHITE[1]
	input.TextScaled = true
	place(input, 0.07, 0.24, 0.86, 0.52)
	input.Parent = field
	local send = Cartoon.button(window, "Send", "OK", Cartoon.BLUE, 32)
	place(send, 0.84, 0.835, 0.13, 0.13)

	local fx = box(window, "Fx")
	fx.Size = UDim2.fromScale(1, 1)
	fx.ZIndex = 20

	-- Redessine tout d'après les attributs et l'heure du serveur. Vrai si un cadeau attend.
	local taken: number? = nil -- jours déjà pris au dernier dessin
	local openedAt = 0 -- os.clock()
	local function redraw(): boolean
		local gift = read(player)
		if not gift then
			setBadge(0)
			return false
		end
		local now = workspace:GetServerTimeNow()
		local done, ready = Daily.giftState(gift.Streak, gift.Last, Daily.day(now))
		setBadge(if ready then 1 else 0)
		Juice.alive(present, if ready then "Shake" else "Swing", if ready then "Often" else nil)
		counter.sync(not opened)
		for i, day in days do
			local current = ready and i == done + 1
			day.done.Visible = i <= done
			Juice.alive(day.art, if current then "Hop" else nil, "Often")
			day.border.Color = if current then Cartoon.YELLOW[1] else Cartoon.INK
			if os.clock() - openedAt > 1 then -- pas pendant la cascade d'ouverture
				day.scale.Scale = if not current then 1 elseif i == #days then 1.02 else 1.05 -- jour 7, deux fois plus large
			end
			day.frame.ZIndex = if current then 2 else 1
		end
		Cartoon.paint(claim, if ready then Cartoon.GREEN else Cartoon.GREY, true)
		Juice.enable(claim, ready)
		Juice.shine(claim, ready)
		local minutes = math.max(math.ceil((Daily.day(now) * 86400 + 86400 - now) / 60), 0)
		Cartoon.setText(claim, if ready then T.Claim else string.format(T.Next, minutes // 60, minutes % 60))
		if opened and taken and done == taken + 1 and not ready then
			Reward.show(fx, days[done].frame, counter, { coins = Daily.gift[done] }) -- vient d'être pris
		end
		taken = done
		return ready
	end

	local release: (() -> ())? = nil
	local function setOpen(visible: boolean)
		if opened == visible then
			return
		end
		opened = visible
		if visible then
			window.Visible = true -- avant de dessiner : la taille des cases se mesure
		else
			animate(false)
		end
		gui.DisplayOrder = if visible then 14 else 12 -- ouverte, elle couvre les boutons des autres menus
		openButton.Visible = not visible
		if visible then
			release = Freeze.hold("GiftOpen", function()
				setOpen(false)
			end, window)
			redraw()
			local cells: { GuiObject } = {}
			for i, day in days do
				cells[i] = day.frame
			end
			Juice.cascade(cells)
			openedAt = os.clock()
			animate(true)
		else
			local chosen = GuiService.SelectedObject
			if chosen and chosen:IsDescendantOf(window) then
				GuiService.SelectedObject = nil -- manette : ne pas rester sur un bouton invisible
			end
			fx:ClearAllChildren()
			if release then
				release()
				release = nil
			end
		end
	end
	local function redeem()
		if input.Text ~= "" then
			Net.fireServer("RedeemCode", string.sub(input.Text, 1, 32))
		end
	end
	send.Activated:Connect(redeem)
	input.FocusLost:Connect(function(entered)
		if entered then
			redeem()
		end
	end)
	input.Focused:Connect(function()
		input.PlaceholderText = T.Code
		input.PlaceholderColor3 = Cartoon.MUTED
	end)
	player:GetAttributeChangedSignal("CodeResult"):Connect(function()
		local raw = player:GetAttribute("CodeResult")
		local ok, result = pcall(HttpService.JSONDecode, HttpService, if typeof(raw) == "string" then raw else "")
		if not ok or typeof(result) ~= "table" then
			return
		end
		local won = result.S == "Ok"
		local item = if won and result.I then Catalog.byId[result.I] else nil -- sinon, des pièces
		input.Text = ""
		input.PlaceholderText = if item
			then Cartoon.upper(item.name)
			elseif won then string.format(T.CodeOk, result.C)
			elseif result.S == "Used" then T.CodeUsed
			elseif result.S == "Owned" then Cartoon.upper(Texts.ShopStateOwned)
			elseif result.S == "Retry" then T.CodeRetry
			else T.CodeUnknown
		input.PlaceholderColor3 = if won then Cartoon.YELLOW[1] else Cartoon.RED[1]
		if won then
			Reward.show(fx, send, counter, {
				coins = result.C,
				item = if item
					then {
						name = item.name,
						sprite = if item.rarity == "Legendary" or item.rarity == "Mythic"
							then XPBar.CROWN
							else XPBar.STAR,
						colors = Shop.RARITY[item.rarity],
					}
					else nil,
			})
		else -- la case dit non
			field.Rotation = -3
			TweenService:Create(field, TweenInfo.new(0.45, Enum.EasingStyle.Elastic), { Rotation = 0 }):Play()
		end
	end)

	openButton.Activated:Connect(function()
		setOpen(true)
	end)
	close.Activated:Connect(function()
		setOpen(false)
	end)
	backdrop.Activated:Connect(function()
		setOpen(false)
	end)
	claim.Activated:Connect(function()
		if redraw() then
			Net.fireServer("ClaimGift")
		end
	end)
	for _, name in { "DailyGift", "Wallet" } do
		player:GetAttributeChangedSignal(name):Connect(redraw)
	end

	-- Arrivée : la fenêtre s'ouvre une seule fois, quand rien d'autre n'occupe l'écran. Libre deux fois de suite : après
	-- PLAY AGAIN, la récap est déjà fermée mais InQueue pas encore écrit.
	task.spawn(function()
		while not read(player) do
			task.wait(0.5)
		end
		local free = 0
		while free < 2 do
			task.wait(ARRIVAL_DELAY)
			if player:GetAttribute("Tutorial") == 0 or player:GetAttribute("InTutorial") then
				free = 0
				continue -- nouveau joueur : après le tuto (Controllers/Tutorial)
			end
			if not redraw() or player:GetAttribute("InQueue") == true then
				return -- déjà pris, ou le joueur part en partie : la pastille suffit
			end
			free = if Freeze.held() or playerGui:FindFirstChild("HubRecap") then 0 else free + 1
		end
		setOpen(true)
	end)

	while true do -- temps restant, et nouveau cadeau à minuit
		redraw()
		task.wait(5)
	end
end

return GiftMenu
