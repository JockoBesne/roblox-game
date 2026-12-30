--!strict
-- Hub : panneau d'infos près de l'arrivée (#175), sur la face avant de Workspace.Hub.InfoPanel.Screen (6,2 x 4,2 studs).
-- Deux pages qui alternent : les nouvelles (Texts.InfoPanel), puis le prochain évènement avec son compte à rebours.
-- L'évènement se règle en direct (attributs EventName, EventStart et EventEnd, écrits par Systems/LiveEvent) ; sans lui,
-- les nouvelles restent. Panneau absent de la carte : rien ne s'affiche.
-- S'en approcher propose d'ouvrir la fenêtre « What's new » (Controllers/WhatsNewMenu).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Cartoon = require(script.Parent.Cartoon)
local Settings = require(script.Parent.Settings)
local Texts = require(ReplicatedStorage.Shared.Texts)
local WhatsNewMenu = require(script.Parent.WhatsNewMenu)
local XPBar = require(script.Parent.XPBar)

local T = Texts.InfoPanel

local InfoPanel = { Place = "Hub" } -- hub seulement (Shared/Bootstrap)

local W, H = 620, 420 -- petit exprès, sans UIScale : Roblox plafonne les lettres à 100 px, agrandissement compris
local SWAP = 8 -- secondes par page
local FAR = 150 -- studs : plus loin, rien n'est dessiné
local NEAR = 12 -- studs : l'invite apparaît
local PROMPT = "WhatsNew"
local WHITE = Color3.new(1, 1, 1)

local function place(gui: GuiObject, x: number, y: number, w: number, h: number)
	gui.Position = UDim2.fromOffset(x, y)
	gui.Size = UDim2.fromOffset(w, h)
end

-- Cadre cartoon avec son texte (enfant « Label »).
local function plate(parent: Instance, name: string, value: string, pair: Cartoon.Pair, y: number, h: number): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.BorderSizePixel = 0
	place(f, 24, y, W - 48, h)
	f.Parent = parent
	Cartoon.paint(f, pair, true)
	Cartoon.corner(f, UDim.new(0, 22))
	Cartoon.outline(f, 5)
	local l = Cartoon.label(f, "Label", value, 84, WHITE, 4)
	l.AnchorPoint = Vector2.new(0.5, 0.5)
	l.Position = UDim2.fromScale(0.5, 0.45) -- un peu haut : la bande du relief est en bas
	l.Size = UDim2.fromScale(0.94, 0.76)
	return f
end

local function text(parent: Instance, name: string, value: string, max: number, color: Color3, y: number, h: number)
	local l = Cartoon.label(parent, name, value, max, color, 4)
	place(l, 34, y, W - 68, h)
	return l
end

local function newPage(parent: Instance, name: string): Frame
	local page = Instance.new("Frame")
	page.Name = name
	page.BackgroundTransparency = 1
	page.AnchorPoint = Vector2.new(0.5, 0.5)
	page.Position = UDim2.fromScale(0.5, 0.5)
	page.Size = UDim2.fromScale(1, 1)
	page.Visible = false
	page.Parent = parent
	Instance.new("UIScale").Parent = page
	return page
end

-- Montre une page avec un petit rebond.
local function reveal(page: Frame)
	page.Visible = true
	local scale = page:FindFirstChildOfClass("UIScale") :: UIScale
	scale.Scale = 0.85
	TweenService:Create(scale, TweenInfo.new(0.35, Enum.EasingStyle.Back), { Scale = 1 }):Play()
end

-- Invite devant l'écran : touche « parler » des Réglages, X à la manette, appui au doigt.
local function setKeys(prompt: ProximityPrompt)
	local interact = Settings.inputs("Interact")
	prompt.KeyboardKeyCode = interact[1]
	prompt.GamepadKeyCode = interact[#interact]
end

local function invite(screen: BasePart)
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = PROMPT
	prompt.ActionText = Texts.WhatsNew.Title
	prompt.ObjectText = ""
	prompt.MaxActivationDistance = NEAR
	prompt.RequiresLineOfSight = false
	setKeys(prompt)
	prompt.Triggered:Connect(function()
		WhatsNewMenu.open()
	end)
	prompt.Parent = screen
end

function InfoPanel.start()
	local gui = Instance.new("SurfaceGui")
	gui.Name = "InfoPanel"
	gui.ResetOnSpawn = false
	gui.Active = false -- jamais de clic : le clic gauche peut être la touche d'une figure
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	gui.CanvasSize = Vector2.new(W, H)
	gui.ClipsDescendants = true
	gui.LightInfluence = 0
	gui.MaxDistance = FAR
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

	local back = Instance.new("Frame")
	back.Name = "Back"
	back.BorderSizePixel = 0
	back.Size = UDim2.fromScale(1, 1)
	back.Parent = gui
	Cartoon.paint(back, { Color3.fromHex("5a45c8"), Color3.fromHex("1f1645") })
	local rays = XPBar.picture(back, XPBar.RAYS, Vector2.new(W, H) / 2, 900, 1, { WHITE, WHITE })
	rays.ImageTransparency = 0.88

	local news = newPage(back, "News")
	news.ZIndex = 2
	plate(news, "Title", T.Out, Cartoon.YELLOW, 20, 104)
	text(news, "Line", T.OutLine, 52, WHITE, 132, 58)
	local card = Instance.new("Frame")
	card.Name = "Card"
	card.BorderSizePixel = 0
	place(card, 24, 200, W - 48, 200)
	card.Parent = news
	Cartoon.paint(card, Cartoon.ROW)
	Cartoon.corner(card, UDim.new(0, 22))
	Cartoon.outline(card, 5)
	text(news, "New", T.New, 60, Cartoon.YELLOW[1], 206, 118)
	text(news, "NewLine", T.NewLine, 48, WHITE, 326, 66)

	local event = newPage(back, "Event")
	event.ZIndex = 2
	local banner = plate(event, "Title", T.Next, Cartoon.VIOLET, 22, 92)
	local name = text(event, "EventName", "", 96, Cartoon.YELLOW[1], 126, 150)
	local timer = plate(event, "Timer", "", Cartoon.BLUE, 290, 106)

	Settings.changed.connect(function()
		local prompt = gui.Adornee and gui.Adornee:FindFirstChild(PROMPT)
		if prompt then
			setKeys(prompt :: ProximityPrompt)
		end
	end)

	local shown: Frame? = nil
	local since = 0
	while true do
		-- Retrouvé à chaque fois : le panneau peut arriver tard, sortir puis revenir (streaming) ou manquer.
		local hub = Workspace:FindFirstChild("Hub")
		local holder = hub and hub:FindFirstChild("InfoPanel")
		local screen = holder and holder:FindFirstChild("Screen")
		gui.Adornee = if screen and screen:IsA("BasePart") then screen else nil
		if screen and screen:IsA("BasePart") and not screen:FindFirstChild(PROMPT) then
			invite(screen)
		end

		-- Relu à chaque seconde : une heure peut changer sans que le nom change.
		local state, left, value = WhatsNewMenu.event()
		if state ~= "None" then
			if name.Text ~= value then
				name.FontFace = Cartoon.fontFor(value) -- jamais traduit : son écriture peut différer de celle du jeu
				name.Text = value
			end
			-- En direct : le bandeau du haut l'annonce, en rouge, et le nom prend la place du compte à rebours.
			local live = state == "Live"
			Cartoon.setText(banner, if live then T.Live else T.Next)
			Cartoon.paint(banner, if live then Cartoon.RED else Cartoon.VIOLET, true)
			name.Size = UDim2.fromOffset(W - 68, if live then 260 else 150)
			timer.Visible = not live
			if not live then
				Cartoon.setText(timer, WhatsNewMenu.countdown(left))
			end
		end

		local wanted = shown or news
		if state == "None" then
			wanted = news
		elseif os.clock() - since >= SWAP then
			wanted = if shown == news then event else news
		end
		if wanted ~= shown then
			if shown then
				shown.Visible = false
			end
			reveal(wanted)
			shown, since = wanted, os.clock()
		end
		task.wait(1)
	end
end

return InfoPanel
