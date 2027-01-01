--!strict
-- Hub : petite fenêtre « pas assez de pièces » (#399, GAME.md section 9), par-dessus l'objet que le joueur veut acheter :
-- ce qui manque, et les paquets de pièces en Robux. Le plus petit qui suffit est mis en avant (Robux.pickCoins).
--   CoinOffer.ready() : il y a quelque chose à proposer (pièces du joueur chargées, un paquet en vente).
--   CoinOffer.open(nom, prix, retour) : seulement sur un appui du joueur, jamais depuis un coffre. `retour` donne le
--     bouton de l'objet, à resélectionner à la manette quand la fenêtre se ferme.
--   CoinOffer.close() : à appeler quand le menu du dessous se ferme.
-- Le compte y est (attribut Wallet) : elle se ferme, et le joueur achète lui-même son objet. Le serveur seul verse les
-- pièces (Systems/Purchases) ; ici on ouvre seulement la fenêtre d'achat de Roblox.

local GuiService = game:GetService("GuiService")
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Cartoon = require(script.Parent.Cartoon)
local Freeze = require(script.Parent.Freeze)
local Juice = require(script.Parent.Juice)
local PassArt = require(script.Parent.PassArt)
local Robux = require(ReplicatedStorage.Shared.Robux)
local RobuxOffers = require(script.Parent.RobuxOffers)
local Sparkles = require(script.Parent.Sparkles)
local Texts = require(ReplicatedStorage.Shared.Texts)
local XPBar = require(script.Parent.XPBar)

local T = Texts.CoinOffer
local box, place = PassArt.box, PassArt.place

local GUARD = 0.35 -- s : appuis ignorés juste après l'ouverture (double appui sur le bouton de l'objet)
local WAIT = 20 -- s : au plus, entre un paiement et l'arrivée des pièces
local DONE = 0.9 -- s : le compte y est, on le lit avant que la fenêtre se ferme
local CARD_Y, CARD_W, CARD_H = 0.605, 0.29, 0.385 -- parts de la fenêtre
local BIGGER = 1.07 -- paquet mis en avant

type Goal = { name: string, price: number, back: () -> GuiObject? }
type Card = { offer: Robux.Offer, button: TextButton, border: UIStroke, state: Frame, price: TextLabel }
type Payment = { product: number, coins: number, received: boolean, untilTime: number } -- untilTime : 0 tant que pas payé

local CoinOffer = { Place = "Hub" } -- hub seulement (Shared/Bootstrap)

local player = Players.LocalPlayer

local function wallet(): number?
	local value = player:GetAttribute("Wallet")
	return if typeof(value) == "number" then value else nil
end

function CoinOffer.ready(): boolean
	return wallet() ~= nil and #RobuxOffers.coinPacks() > 0
end

-- Remplies par start().
function CoinOffer.open(_name: string, _price: number, _back: () -> GuiObject?) end
function CoinOffer.close() end

function CoinOffer.start()
	while workspace.CurrentCamera.ViewportSize.Y <= 1 do -- les premières images, la taille vaut 1 × 1
		task.wait()
	end
	-- ponytail: mise en page choisie une fois (téléphone en paysage ou non), comme la boutique.
	local compact = workspace.CurrentCamera.ViewportSize.Y < 500

	local gui = Instance.new("ScreenGui")
	gui.Name = "CoinOffer"
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = 15 -- au-dessus des menus du hub ouverts (14), sous les récaps
	gui.Parent = player:WaitForChild("PlayerGui")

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
	place(window, 0.5, 0.5, 0.92, if compact then 0.92 else 0.7)
	window.Visible = false
	-- Manette : la sélection ne descend pas dans le menu du dessous.
	window.SelectionGroup = true
	window.SelectionBehaviorUp = Enum.SelectionBehavior.Stop
	window.SelectionBehaviorDown = Enum.SelectionBehavior.Stop
	window.SelectionBehaviorLeft = Enum.SelectionBehavior.Stop
	window.SelectionBehaviorRight = Enum.SelectionBehavior.Stop
	Cartoon.corner(window, UDim.new(0, radius))
	Cartoon.outline(window, if compact then 3 else 5)
	local ratio = Instance.new("UIAspectRatioConstraint")
	ratio.AspectRatio = if compact then 1.7 else 1.5
	ratio.Parent = window
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(720, 480)
	limit.Parent = window
	local animate = Juice.window(window, backdrop)

	local headerH = 0.16
	local header = Cartoon.header(window, headerH, radius)
	Juice.alive(PassArt.coin(header, 0.075, 0.48, 0.86), "Swing")
	Cartoon.title(header, Texts.ShopNotEnough, 0.15, 0.74)
	local close = Cartoon.button(window, "Close", "X", Cartoon.RED, 30)
	close.AnchorPoint = Vector2.new(0.5, 0.5)
	close.SizeConstraint = Enum.SizeConstraint.RelativeYY
	close.Position = UDim2.new(1, -6, 0, 6)
	close.Size = UDim2.fromScale(headerH * 0.75, headerH * 0.75)
	close.Modal = true -- libère la souris tant que la fenêtre est ouverte

	-- L'objet voulu, et ce qui manque.
	local plate = box(window, "Need", Cartoon.ROW)
	place(plate, 0.03, 0.19, 0.94, 0.19)
	Cartoon.corner(plate, UDim.new(0, if compact then 10 else 18))
	Cartoon.outline(plate, if compact then 2.5 else 3)
	local itemText = Cartoon.label(plate, "Item", "", 24)
	place(itemText, 0.04, 0.09, 0.92, 0.36)
	local needText = Cartoon.label(plate, "Missing", "", 32, Cartoon.YELLOW[1], 2.5)
	place(needText, 0.04, 0.47, 0.92, 0.45)

	-- Un paquet : même carte que dans l'onglet des offres de la boutique ; toute la carte s'achète.
	local cards: { Card } = {}
	for i, offer in Robux.coinPacks do
		local pair = Cartoon.RARITY[RobuxOffers.rarity(offer.id)]
		local button = Instance.new("TextButton")
		button.Name = offer.id
		button.Text = ""
		button.BorderSizePixel = 0
		button.AnchorPoint = Vector2.new(0.5, 0.5)
		button.Parent = window
		Cartoon.paint(button, pair, true)
		Cartoon.corner(button, UDim.new(0, if compact then 10 else 16))
		local border = Cartoon.outline(button, 3)
		local art = box(button, "Art", Cartoon.WINDOW)
		art.ClipsDescendants = true
		place(art, 0.06, 0.05, 0.88, 0.5)
		Cartoon.corner(art, UDim.new(0, if compact then 6 else 12))
		Cartoon.outline(art, 2.5)
		local rays = PassArt.sprite(art, "Rays", pair, 0.5, 0.5, 2)
		rays.ImageTransparency = 0.35
		Juice.spin(rays, 20)
		PassArt.sprite(art, "Glow", pair, 0.5, 0.5, 1.5).ImageTransparency = 0.35
		local picture = RobuxOffers.picture(art, offer.id)
		if picture then
			Juice.alive(picture, "Hop")
		end
		local name = Cartoon.label(button, "Name", Cartoon.upper((Texts.ShopOffers :: any)[offer.id].Name), 22)
		place(name, 0.05, 0.575, 0.9, 0.15)
		local state = box(button, "State")
		state.BackgroundTransparency = 0
		state.AnchorPoint = Vector2.new(0.5, 0.5)
		place(state, 0.5, 0.85, 0.86, 0.22)
		Cartoon.corner(state, UDim.new(0.3, 0))
		Cartoon.outline(state, 2.5)
		Cartoon.glass(state)
		local price = Cartoon.label(state, "Text", "", 30, nil, 2.5)
		place(price, 0.06, 0.07, 0.88, 0.72)
		Juice.button(button)
		cards[i] = { offer = offer, button = button, border = border, state = state, price = price }
	end

	local note = Cartoon.label(window, "Note", "", 18, Cartoon.MUTED, 0)
	note.TextWrapped = true
	place(note, 0.03, 0.835, 0.6, 0.13)
	local refuse = Cartoon.button(window, "Refuse", Texts.Revive.Refuse, Cartoon.GREY, 24)
	place(refuse, 0.66, 0.84, 0.31, 0.12)

	local goal: Goal? = nil -- fenêtre ouverte pour cet objet
	local turn = 0 -- numéro de l'ouverture en cours
	local openedAt = 0 -- os.clock()
	local done = false -- le compte y est, elle va se fermer
	local payment: Payment? = nil -- dernier achat demandé ici ; survit à la fermeture de la fenêtre
	local release: (() -> ())? = nil

	local function waiting(): boolean
		return payment ~= nil and not payment.received and os.clock() < payment.untilTime
	end

	-- Ouverture et fermeture ; sans mouvement si le joueur l'a demandé dans les réglages de Roblox.
	local function show(visible: boolean)
		if GuiService.ReducedMotionEnabled then
			window.Visible, backdrop.Visible = visible, visible
			Juice.say(if visible then "UiOpen" else "UiClose")
		else
			animate(visible)
		end
	end

	function CoinOffer.close()
		local wanted = goal
		if not wanted then
			return
		end
		goal = nil
		turn += 1
		show(false)
		local chosen = GuiService.SelectedObject
		if chosen and chosen:IsDescendantOf(window) then
			GuiService.SelectedObject = wanted.back()
		end
		if release then
			release()
			release = nil
		end
	end

	-- Redessine tout d'après les pièces du joueur. Rend le paquet mis en avant.
	local function redraw(): Card?
		local wanted, coins = goal, wallet()
		if not wanted or not coins or done then
			return nil
		end
		local packs = RobuxOffers.coinPacks()
		local missing = wanted.price - coins
		if #packs == 0 and missing > 0 then
			CoinOffer.close() -- plus rien en vente
			return nil
		end
		done = missing <= 0
		local paying = waiting()
		local best, left = Robux.pickCoins(packs, missing)
		itemText.Text = Cartoon.upper(wanted.name)
		needText.Text = if done then T.Done else string.format(T.Need, XPBar.spaced(missing))
		note.Text = if paying and not done
			then Texts.Revive.Waiting
			elseif left > 0 then string.format(T.Still, XPBar.spaced(left))
			else T.Note
		local chosen: Card? = nil
		for _, card in cards do
			local column = table.find(packs, card.offer)
			card.button.Visible = column ~= nil
			if not column then
				continue
			end
			local first = card.offer == best
			if first then
				chosen = card
			end
			local size = if first then BIGGER else 1
			place(card.button, 0.5 + (column - (#packs + 1) / 2) * 0.32, CARD_Y, CARD_W * size, CARD_H * size)
			card.border.Color = if first then Color3.new(1, 1, 1) else Cartoon.INK
			card.border.Thickness = if first then 5 else 3
			card.price.Text = RobuxOffers.label(card.offer.id)
			Cartoon.paint(card.state, if paying or done then Cartoon.GREY else Cartoon.GREEN, true)
			Juice.enable(card.button, not (paying or done))
		end
		if done then
			local mine = turn
			Juice.say("UiReward")
			if not GuiService.ReducedMotionEnabled then
				Sparkles.burst(plate, Vector2.new(0.5, 0.5), Cartoon.YELLOW, 5)
			end
			task.delay(DONE, function()
				if turn == mine then
					CoinOffer.close()
				end
			end)
		end
		return chosen
	end

	function CoinOffer.open(name: string, price: number, back: () -> GuiObject?)
		local coins = wallet()
		if goal or not CoinOffer.ready() or not coins or coins >= price then
			return
		end
		goal = { name = name, price = price, back = back }
		turn += 1
		done = false
		openedAt = os.clock()
		release = Freeze.hold("CoinOffer", CoinOffer.close)
		local best = redraw()
		show(true)
		if GuiService.SelectedObject and best then -- manette (pas son curseur) : sur le paquet mis en avant
			GuiService.SelectedObject = best.button
		end
	end

	for _, card in cards do
		card.button.Activated:Connect(function()
			if not goal or done or waiting() or os.clock() - openedAt < GUARD then
				return
			end
			-- Une seconde sans appui, le temps que la fenêtre de Roblox s'affiche : un autre paquet ferait perdre le premier.
			openedAt = os.clock() + 1 - GUARD
			local offer = card.offer
			payment = { product = offer.product, coins = offer.coins, received = false, untilTime = 0 }
			local ok, problem = pcall(function()
				MarketplaceService:PromptProductPurchase(player, offer.product)
			end)
			if not ok then
				payment = nil
				warn(`[CoinOffer] achat impossible : {problem}`)
				Juice.say("UiNope")
			end
		end)
	end
	-- Annulé ou refusé : rien ne change, la fenêtre reste. Payé : on attend les pièces, parfois déjà là.
	MarketplaceService.PromptProductPurchaseFinished:Connect(function(userId, product, bought)
		local current = payment
		if userId ~= player.UserId or not current or current.product ~= product then
			return
		end
		if not bought then
			payment = nil
			return
		end
		current.untilTime = os.clock() + WAIT
		redraw()
		task.delay(WAIT + 0.05, redraw) -- toujours rien reçu : les boutons reviennent
	end)

	local before = wallet()
	player:GetAttributeChangedSignal("Wallet"):Connect(function()
		local now = wallet()
		if payment and now and before and now - before >= payment.coins then
			payment.received = true
		end
		before = now
		redraw()
	end)
	RobuxOffers.changed.connect(function()
		redraw()
	end)

	close.Activated:Connect(function()
		CoinOffer.close()
	end)
	refuse.Activated:Connect(function()
		CoinOffer.close()
	end)
	backdrop.Activated:Connect(function()
		if os.clock() - openedAt >= GUARD then
			CoinOffer.close()
		end
	end)
end

return CoinOffer
