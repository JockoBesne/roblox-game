--!strict
-- Roue d'emotes (hub, salle d'attente, tribune ; jamais pendant une manche) : les emotes des emplacements du vestiaire, et
-- celle de l'aura si elle en a une (Shared/Util/Equipped.wheel). Jouées par Controllers/Emotes.
-- - Garder la touche « Emote » (G, croix vers le bas), viser avec la souris ou le stick droit, relâcher : l'emote part.
-- - Téléphone : garder le bouton rond et glisser le doigt ; ou un simple appui, puis toucher une emote.
-- - Ordinateur : aussi un petit bouton en bas à droite, puis cliquer une emote.
-- - Appui bref sur la touche, sans viser : arrête l'emote en cours, sinon joue la première.

local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Cartoon = require(script.Parent.Cartoon)
local Catalog = require(ReplicatedStorage.Shared.Catalog)
local Emotes = require(script.Parent.Emotes)
local Equipped = require(ReplicatedStorage.Shared.Util.Equipped)
local Freeze = require(script.Parent.Freeze)
local Settings = require(script.Parent.Settings)
local Shop = require(script.Parent.Shop)
local Texts = require(ReplicatedStorage.Shared.Texts)
local TouchButtons = require(script.Parent.TouchButtons)

local ACTION = "Emote"
local STICK = "EmoteWheelStick"
local TAP = 0.25 -- secondes : plus court, c'est un appui bref
local MOVED = 14 -- px à parcourir avant que la souris ou le doigt vise
local DEAD = 0.3 -- centre de la roue qui ne vise rien, en part du rayon
local GROW = TweenInfo.new(0.12, Enum.EasingStyle.Back, Enum.EasingDirection.Out)

-- finger : doigt qui tient le bouton ; stick : direction du stick droit ; held : la touche est encore tenue.
type Wheel = {
	root: TextButton,
	center: Vector2,
	radius: number,
	discs: { { scale: UIScale, edge: UIStroke } },
	name: TextLabel,
	ids: { string },
	picked: number?,
	from: Vector2,
	finger: InputObject?,
	stick: Vector2?,
	held: boolean,
	openedAt: number,
}

local EmoteWheel = {}

local player = Players.LocalPlayer
local gui: ScreenGui
local button: TextButton
local wheel: Wheel? = nil
local ids: { string } = {} -- emotes de la roue ; vide : rien à jouer, ou manche en cours

local function close()
	local open = wheel
	wheel = nil
	if open then
		ContextActionService:UnbindAction(STICK)
		open.root:Destroy()
	end
end

local function choose(index: number)
	local id = ids[index]
	close()
	if id then
		Emotes.play(id)
	end
end

local function pick(open: Wheel, index: number?)
	if open.picked == index then
		return
	end
	open.picked = index
	for i, disc in open.discs do
		local on = i == index
		TweenService:Create(disc.scale, GROW, { Scale = if on then 1.2 else 1 }):Play()
		disc.edge.Color = if on then Color3.new(1, 1, 1) else Cartoon.INK
	end
	local item = index and Catalog.byId[open.ids[index]]
	open.name.Text = if item then Cartoon.upper(item.name) else Texts.ShopCategories.Emotes
end

local function round(parent: Instance, name: string, center: UDim2, size: number): TextButton
	local disc = Instance.new("TextButton")
	disc.Name = name
	disc.Text = ""
	disc.AutoButtonColor = false
	disc.Selectable = false
	disc.BorderSizePixel = 0
	disc.AnchorPoint = Vector2.new(0.5, 0.5)
	disc.Position = center
	disc.Size = UDim2.fromOffset(size, size)
	disc.Parent = parent
	Cartoon.corner(disc, UDim.new(0.5, 0))
	return disc
end

-- `at` : centre voulu (la souris) ; nil : le milieu de l'écran.
local function show(at: Vector2?, finger: InputObject?, held: boolean)
	close()
	local screen = gui.AbsoluteSize
	local radius = math.clamp(math.min(screen.X, screen.Y) * 0.32, 105, 210)
	local margin = Vector2.one * math.min(radius * 1.1, math.min(screen.X, screen.Y) / 2)
	local center = (at or screen / 2):Max(margin):Min(screen - margin)

	local root = Instance.new("TextButton") -- arrête les clics (figure) et libère la souris
	root.Name = "Wheel"
	root.Text = ""
	root.AutoButtonColor = false
	root.Selectable = false
	root.Modal = true
	root.BackgroundTransparency = 1
	root.Size = UDim2.fromScale(1, 1)
	root.Parent = gui
	root.Activated:Connect(close)

	local plate = round(root, "Plate", UDim2.fromOffset(center.X, center.Y), radius * 2)
	plate.Active = false
	plate.BackgroundTransparency = 0.25
	Cartoon.paint(plate, Cartoon.WINDOW)
	Cartoon.outline(plate, 4)
	plate.Activated:Connect(close)
	local pop = Instance.new("UIScale")
	pop.Scale = 0.8
	pop.Parent = plate
	TweenService:Create(pop, GROW, { Scale = 1 }):Play()
	local name = Cartoon.label(plate, "Name", Texts.ShopCategories.Emotes, 22, Cartoon.YELLOW[1], 2)
	name.AnchorPoint = Vector2.new(0.5, 0.5)
	name.Position = UDim2.fromScale(0.5, 0.5)
	name.Size = UDim2.fromScale(0.36, 0.16)

	local discs = {}
	for i, id in ids do
		local angle = (i - 1) / #ids * 2 * math.pi
		local center2 = UDim2.fromScale(0.5 + math.sin(angle) * 0.34, 0.5 - math.cos(angle) * 0.34)
		local disc = round(plate, id, center2, radius * 0.58)
		local item = Catalog.byId[id]
		Cartoon.paint(disc, Shop.RARITY[item.rarity], true)
		local edge = Cartoon.outline(disc, 3)
		local label = Cartoon.label(disc, "Label", Cartoon.upper(item.name), 18, nil, 2)
		label.TextWrapped = true
		label.AnchorPoint = Vector2.new(0.5, 0.5)
		label.Position = UDim2.fromScale(0.5, 0.46)
		label.Size = UDim2.fromScale(0.8, 0.5)
		local scale = Instance.new("UIScale")
		scale.Parent = disc
		disc.Activated:Connect(function()
			choose(i)
		end)
		discs[i] = { scale = scale, edge = edge }
	end

	wheel = {
		root = root,
		center = center,
		radius = radius,
		discs = discs,
		name = name,
		ids = ids,
		picked = nil,
		from = if finger
			then Vector2.new(finger.Position.X, finger.Position.Y)
			else UserInputService:GetMouseLocation(),
		finger = finger,
		stick = nil,
		held = held,
		openedAt = os.clock(),
	}
	-- Au-dessus de la caméra de Roblox, qui se sert aussi du stick droit.
	ContextActionService:BindActionAtPriority(STICK, function(_, _, input)
		if wheel then
			wheel.stick = Vector2.new(input.Position.X, -input.Position.Y)
		end
		return Enum.ContextActionResult.Sink
	end, false, Enum.ContextActionPriority.High.Value + 1, Enum.KeyCode.Thumbstick2)
end

local function aim()
	local open = wheel
	if not open then
		return
	elseif Freeze.held() then
		close() -- un menu vient de s'ouvrir
		return
	end
	local direction: Vector2
	if open.stick then
		if open.stick.Magnitude < 0.5 then
			return -- stick relâché avant le bouton : le choix reste
		end
		direction = open.stick
	elseif open.finger then
		if not open.held then
			return -- appui bref : le joueur touche une emote
		end
		direction = Vector2.new(open.finger.Position.X, open.finger.Position.Y) - open.from
		if direction.Magnitude < MOVED * 2 then
			pick(open, nil)
			return
		end
	else
		local mouse = UserInputService:GetMouseLocation()
		direction = mouse - open.center
		if direction.Magnitude < open.radius * DEAD or (mouse - open.from).Magnitude < MOVED then
			pick(open, nil)
			return
		end
	end
	pick(open, Equipped.sector(direction.X, direction.Y, #open.ids))
end

local function release()
	local open = wheel
	if not open or not open.held then
		return
	end
	aim() -- dernière position
	open.held = false
	if open.picked then
		choose(open.picked)
	elseif os.clock() - open.openedAt > TAP then
		close()
	elseif Emotes.playing() then
		close()
		Emotes.stop()
	elseif not open.finger then
		choose(1)
	end
end

local function onAction(_: string, state: Enum.UserInputState, input: InputObject): Enum.ContextActionResult
	-- Menu ouvert, ou bouton choisi avec la croix de la manette : la touche ne sert pas à l'emote.
	if not wheel and (Freeze.held() or GuiService.SelectedObject) then
		return Enum.ContextActionResult.Pass
	end
	local touch = input.UserInputType == Enum.UserInputType.Touch
	if state == Enum.UserInputState.Begin then
		if wheel then
			close() -- roue laissée ouverte par un appui bref
		elseif touch then
			show(nil, input, true)
			local watch: RBXScriptConnection
			watch = input:GetPropertyChangedSignal("UserInputState"):Connect(function() -- même hors du bouton
				if input.UserInputState == Enum.UserInputState.End then
					watch:Disconnect()
					release()
				elseif input.UserInputState == Enum.UserInputState.Cancel then
					watch:Disconnect()
					close()
				end
			end)
		else
			local gamepad = input.UserInputType.Name:sub(1, 7) == "Gamepad"
			show(if gamepad then nil else UserInputService:GetMouseLocation(), nil, true)
		end
	elseif not touch then
		if state == Enum.UserInputState.End then
			release()
		elseif state == Enum.UserInputState.Cancel then
			close()
		end
	end
	return Enum.ContextActionResult.Sink
end

-- Relie la touche et les boutons aux emotes de la roue ; rien pendant une manche ou sans emote.
local bound = ""
local function bind()
	ids = if player:GetAttribute("Alive") == true
		then {}
		else Equipped.wheel(Equipped.decode(player:GetAttribute("Equipped")))
	button.Visible = #ids > 0 and UserInputService.PreferredInput == Enum.PreferredInput.KeyboardAndMouse
	local settings = Settings.get()
	local wanted = if #ids > 0 then `{table.concat(ids, " ")} {settings.Keys.Emote} {settings.Pad.Emote}` else ""
	if wanted == bound then
		return
	end
	bound = wanted
	close()
	if #ids == 0 then
		ContextActionService:UnbindAction(ACTION)
		return
	end
	Emotes.preload(ids)
	ContextActionService:BindAction(ACTION, onAction, true, table.unpack(Settings.inputs("Emote")))
	ContextActionService:SetTitle(ACTION, "Emote")
	TouchButtons.place(ACTION, 0.3, -0.75, 0.6) -- au-dessus du saut, à droite de la figure
end

function EmoteWheel.start()
	gui = Instance.new("ScreenGui")
	gui.Name = "EmoteWheel"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true -- mêmes coordonnées que la souris
	gui.DisplayOrder = 9 -- sous les menus
	gui.Parent = player:WaitForChild("PlayerGui")
	button = Cartoon.button(gui, "Open", Texts.ShopCategories.Emotes, Cartoon.YELLOW, 18)
	button.AnchorPoint = Vector2.new(1, 1)
	button.Position = UDim2.new(1, -10, 1, -10)
	button.Size = UDim2.fromOffset(104, 40)
	button.Selectable = false
	button.Activated:Connect(function()
		show(nil, nil, false)
	end)

	RunService.RenderStepped:Connect(aim)
	bind()
	Settings.changed.connect(bind)
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(bind)
	player:GetAttributeChangedSignal("Equipped"):Connect(bind)
	player:GetAttributeChangedSignal("Alive"):Connect(bind)
end

return EmoteWheel
