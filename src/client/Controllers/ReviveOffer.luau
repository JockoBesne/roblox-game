--!strict
-- Partie : fenêtre « Seconde chance » au dernier cœur perdu (Systems/Revive, attribut ReviveUntil). Le grand cœur se
-- vide pendant le compte à rebours ; payé, il se remplit et éclate. Affichage seulement : le bouton demande, le serveur
-- ouvre l'achat Roblox et relève le joueur sur le reçu.

local GuiService = game:GetService("GuiService")
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Cartoon = require(script.Parent.Cartoon)
local Config = require(ReplicatedStorage.Shared.Config)
local Freeze = require(script.Parent.Freeze)
local Net = require(ReplicatedStorage.Shared.Net)
local Robux = require(ReplicatedStorage.Shared.Robux)
local ShinyText = require(script.Parent.ShinyText)
local Sounds = require(script.Parent.Sounds)
local Sparkles = require(script.Parent.Sparkles)
local Texts = require(ReplicatedStorage.Shared.Texts)
local XPBar = require(script.Parent.XPBar)

local T = Texts.Revive
local ROBUX = utf8.char(0xE002) -- symbole Robux des polices de Roblox
local DELAY = 0.45 -- on voit d'abord la touche
local GUARD = 0.35 -- appuis ignorés juste après l'apparition : le joueur sautait ou dashait encore
local SIZE = Vector2.new(560, 470) -- fenêtre et cœur, avant mise à l'échelle
local HEART = 190
local FULL: Cartoon.Pair = { Color3.fromHex("ff8a9c"), Color3.fromHex("ff1f4b") } -- comme les cœurs du HUD
local EMPTY: Cartoon.Pair = { Color3.fromHex("4b3f78"), Color3.fromHex("2c2350") }
local WHITE = Color3.new(1, 1, 1)
local OPEN = TweenInfo.new(0.4, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
local CLOSE = TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.In)

local ReviveOffer = { Place = "Match" } -- partie seulement (Shared/Bootstrap)

local player = Players.LocalPlayer
local price: number? = nil -- donné par Roblox, propre à chaque joueur

type View = { gui: ScreenGui, close: (revived: boolean) -> () }
local current: View? = nil

local function untilTime(): number
	local value = player:GetAttribute("ReviveUntil")
	return if typeof(value) == "number" then value else 0
end

local function tween(object: Instance, info: TweenInfo, goal: { [string]: any })
	TweenService:Create(object, info, goal):Play()
end

local function build(): View
	local gui = Instance.new("ScreenGui")
	gui.Name = "ReviveOffer"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 35 -- au-dessus des annonces (30)
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

	local veil = Instance.new("TextButton") -- arrête aussi les clics
	veil.Name = "Veil"
	veil.Text = ""
	veil.AutoButtonColor = false
	veil.Selectable = false
	veil.Modal = true -- libère la souris (caméra libre, première personne)
	veil.BackgroundColor3 = Cartoon.INK
	veil.BackgroundTransparency = 1
	veil.BorderSizePixel = 0
	veil.Size = UDim2.fromScale(1, 1)
	veil.Parent = gui
	tween(veil, TweenInfo.new(0.35), { BackgroundTransparency = 0.35 })

	local root = Instance.new("Frame")
	root.Name = "Root"
	root.AnchorPoint = Vector2.new(0.5, 0.5)
	root.BackgroundTransparency = 1
	root.Position = UDim2.fromScale(0.5, 0.5)
	root.Size = UDim2.fromOffset(SIZE.X, SIZE.Y)
	root.Parent = gui
	local fit = Instance.new("UIScale") -- à la taille de l'écran, téléphone compris
	fit.Parent = root
	local camera = workspace.CurrentCamera
	local view = if camera then camera.ViewportSize else Vector2.new(1280, 720)
	local full = math.min(view.X / (SIZE.X + 60), view.Y / (SIZE.Y + 50), 1.25)
	fit.Scale = full * 0.5
	tween(fit, OPEN, { Scale = full })

	-- Lumière derrière le cœur
	local heartAt = Vector2.new(SIZE.X / 2, HEART / 2)
	local glow = XPBar.picture(root, XPBar.GLOW, heartAt, HEART * 3.2, 1, FULL)
	glow.ImageTransparency = 0.45
	local rays = XPBar.picture(root, XPBar.RAYS, heartAt, HEART * 2.3, 1, { WHITE, FULL[1] })
	rays.ImageTransparency = 0.6

	local card = Instance.new("Frame")
	card.Name = "Card"
	card.BorderSizePixel = 0
	card.Position = UDim2.fromOffset(0, HEART * 0.55)
	card.Size = UDim2.new(1, 0, 1, -HEART * 0.55)
	card.ZIndex = 2
	Cartoon.paint(card, Cartoon.WINDOW)
	Cartoon.corner(card, UDim.new(0, 30))
	Cartoon.outline(card, 5)
	card.Parent = root
	local rim = Instance.new("Frame") -- filet rose à l'intérieur du contour
	rim.Name = "Rim"
	rim.BackgroundTransparency = 1
	rim.Position = UDim2.fromOffset(6, 6)
	rim.Size = UDim2.new(1, -12, 1, -12)
	Cartoon.corner(rim, UDim.new(0, 25))
	local shine = Instance.new("UIGradient")
	shine.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, FULL[2]),
		ColorSequenceKeypoint.new(0.5, Color3.fromHex("ffd0dc")),
		ColorSequenceKeypoint.new(1, FULL[2]),
	})
	shine.Parent = Cartoon.outline(rim, 3, WHITE)
	rim.Parent = card

	-- Le cœur : vide derrière, plein devant dans un cadre coupé par le haut.
	local heart = Instance.new("Frame")
	heart.Name = "Heart"
	heart.AnchorPoint = Vector2.new(0.5, 0.5)
	heart.BackgroundTransparency = 1
	heart.Position = UDim2.fromOffset(heartAt.X, heartAt.Y)
	heart.Size = UDim2.fromOffset(HEART, HEART)
	heart.ZIndex = 3
	heart.Parent = root
	local beat = Instance.new("UIScale")
	beat.Parent = heart
	local middle = Vector2.new(HEART / 2, HEART / 2)
	XPBar.picture(heart, XPBar.HEART, middle, HEART * 1.1, 1, { Cartoon.INK, Cartoon.INK })
	XPBar.picture(heart, XPBar.HEART, middle, HEART, 2, EMPTY)
	local level = Instance.new("Frame")
	level.Name = "Level"
	level.AnchorPoint = Vector2.new(0, 1)
	level.BackgroundTransparency = 1
	level.ClipsDescendants = true
	level.Position = UDim2.fromScale(0, 1)
	level.Size = UDim2.fromScale(1, 1)
	level.ZIndex = 3
	level.Parent = heart
	local red = XPBar.picture(level, XPBar.HEART, middle, HEART, 1, FULL)
	red.AnchorPoint = Vector2.new(0.5, 1)
	red.Position = UDim2.fromScale(0.5, 1)
	local seconds = Cartoon.label(heart, "Seconds", "", 76, WHITE, 4)
	seconds.AnchorPoint = Vector2.new(0.5, 0.5)
	seconds.Position = UDim2.fromScale(0.5, 0.47)
	seconds.Size = UDim2.fromScale(0.5, 0.42)
	seconds.ZIndex = 4

	local function line(name: string, text: string, y: number, height: number, size: number, color: Color3?): TextLabel
		local label = Cartoon.label(card, name, text, size, color, 3)
		label.AnchorPoint = Vector2.new(0.5, 0)
		label.Position = UDim2.new(0.5, 0, 0, y)
		label.Size = UDim2.new(0.88, 0, 0, height)
		return label
	end
	local title = line("Title", T.Title, 88, 58, 54)
	local gleam = ShinyText.gleam(title)
	local wave = ReplicatedStorage:GetAttribute("Wave")
	line("Body", string.format(T.Body, if typeof(wave) == "number" then wave else 1), 148, 30, 25, Cartoon.MUTED)

	local buy = Cartoon.button(card, "Buy", "", Cartoon.GREEN, 40)
	buy.AnchorPoint = Vector2.new(0.5, 0.5)
	buy.Position = UDim2.new(0.5, 0, 0, 230)
	buy.Size = UDim2.fromOffset(380, 82)
	local pulse = Instance.new("UIScale")
	pulse.Parent = buy
	local refuse = Cartoon.button(card, "Refuse", T.Refuse, Cartoon.GREY, 22)
	refuse.AnchorPoint = Vector2.new(0.5, 0.5)
	refuse.Position = UDim2.new(0.5, 0, 0, 305)
	refuse.Size = UDim2.fromOffset(200, 46)
	line("Once", T.Once, 332, 20, 16, Cartoon.MUTED)

	local openedAt = os.clock()
	local paying, ended = false, false
	local function send(pay: boolean)
		if paying or ended or os.clock() - openedAt < GUARD then
			return
		end
		if pay then
			paying = true
			refuse.Visible = false
			Cartoon.paint(buy, Cartoon.GREY, true)
			Cartoon.setText(buy, T.Waiting)
		else
			ended = true
		end
		Net.fireServer("Revive", pay)
	end
	buy.Activated:Connect(function()
		send(true)
	end)
	refuse.Activated:Connect(function()
		send(false)
	end)
	local release = Freeze.hold("ReviveOffer", function()
		send(false)
	end)

	local frame = RunService.RenderStepped:Connect(function()
		local t = os.clock() - openedAt
		rays.Rotation = t * 18 % 360
		shine.Rotation = t * 60 % 360
		ShinyText.sweep(gleam, t)
		if ended then
			return
		end
		-- Deux coups rapprochés, puis un silence : un vrai battement.
		local b = t % 1.1
		beat.Scale = 1 + 0.09 * math.exp(-((b - 0.1) / 0.07) ^ 2) + 0.05 * math.exp(-((b - 0.34) / 0.08) ^ 2)
		if paying then
			seconds.Text = ""
			return
		end
		pulse.Scale = 1 + 0.025 * math.sin(t * 5)
		Cartoon.setText(buy, if price then `{T.Buy}  {ROBUX} {price}` else T.Buy)
		local left = math.max(untilTime() - workspace:GetServerTimeNow(), 0)
		seconds.Text = tostring(math.ceil(left))
		level.Size = UDim2.fromScale(1, math.clamp(left / Config.Revive.OfferTime, 0, 1))
	end)

	gui.Parent = player:WaitForChild("PlayerGui")
	Sounds.loop("ReviveHeart", 1, 0.2)
	if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
		GuiService.SelectedObject = buy
	end

	return {
		gui = gui,
		close = function(revived: boolean)
			ended = true
			Sounds.loop("ReviveHeart", 0, 0.2)
			release()
			veil.Modal = false
			GuiService.SelectedObject = nil -- avant de les désactiver : sinon le bouton voisin prend le stick de la manette
			buy.Interactable, refuse.Interactable = false, false
			local wait = 0
			if revived then
				-- Le cœur se remplit et éclate, puis la fenêtre s'en va : il est déjà invincible.
				wait = 0.3
				Sounds.play("ReviveYes")
				seconds.Text = ""
				tween(level, TweenInfo.new(0.2, Enum.EasingStyle.Quad), { Size = UDim2.fromScale(1, 1) })
				tween(beat, OPEN, { Scale = 1.3 })
				Sparkles.burst(heart, Vector2.new(0.5, 0.5), FULL, 5, XPBar.HEART)
			end
			task.delay(wait, function()
				tween(veil, CLOSE, { BackgroundTransparency = 1 })
				tween(fit, CLOSE, { Scale = 0 })
				task.wait(CLOSE.Time)
				frame:Disconnect()
				gui:Destroy()
			end)
		end,
	}
end

local function onOffer()
	if untilTime() > workspace:GetServerTimeNow() then
		if current then
			return -- seulement prolongée (achat en cours)
		end
		task.delay(DELAY, function()
			if not current and untilTime() > workspace:GetServerTimeNow() then
				current = build()
			end
		end)
	elseif current then
		local view = current
		current = nil
		view.close(player:GetAttribute("Lives") ~= 0)
	end
end

function ReviveOffer.start()
	player:GetAttributeChangedSignal("ReviveUntil"):Connect(onOffer)
	for try = 1, 3 do
		local ok, info = pcall(function()
			return MarketplaceService:GetProductInfoAsync(Robux.revive.product, Enum.InfoType.Product)
		end)
		if ok then
			price = if typeof(info.PriceInRobux) == "number" then info.PriceInRobux else nil
			return
		end
		task.wait(3 * try)
	end
end

return ReviveOffer
