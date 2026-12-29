--!strict
-- Interface vivante : boutons qui s'enfoncent, rebondissent et brillent, fenêtres qui s'ouvrent et se ferment en douceur.
--   Juice.button(b) : clic, survol (souris) ou choix à la manette, et son. Déjà fait par Cartoon.button.
--   Juice.enable(b, on) : bouton indisponible ; il ne fait plus que dire non.
--   Juice.sound(b, nom) : son du clic, si ce n'est pas celui de base (onglet, équiper).
--   Juice.say(nom) : son de ce qui vient de se passer ; il remplace celui du clic.
--   Juice.shine(b, on) : un reflet le traverse de temps en temps. Seulement les boutons importants.
--   local animate = Juice.window(window, backdrop) ; animate(visible) à chaque ouverture et fermeture.
--   Juice.cascade(liste) : des éléments surgissent l'un après l'autre (à l'ouverture d'un onglet) ; Juice.cells(grille) : ses cases.
--   Juice.close(gui, done) : même fermeture, pour une fenêtre détruite ensuite.
-- Pendant une vague, un bouton ne fait que s'enfoncer : rien ne doit distraire des balles.
-- Pas de init/start : une boîte à outils, comme Cartoon.

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Sounds = require(script.Parent.Sounds)

local Juice = {}

local PRESSED, HOVER, POP = 0.92, 1.04, 1.07 -- tailles du bouton : enfoncé, survolé, sommet du rebond
local DOWN = TweenInfo.new(0.05, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local UP = TweenInfo.new(0.09, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local SETTLE = TweenInfo.new(0.16, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
local EASE = TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local SINK = Vector2.new(0, 0.1) -- enfoncé : la bande foncée du relief (Cartoon.paint) s'amincit
local LIGHT, SHADE, FLASH = 0.92, 0.84, 0.6 -- transparence du voile : blanc (survol), foncé (enfoncé), blanc (clic, dans une liste)
local INK = Color3.fromHex("1b1030") -- Cartoon.INK (Cartoon se sert de ce module)

local EVERY, STAGGER = 4, 0.15 -- s entre deux passages du reflet, puis d'un bouton au suivant
local SWEEP = TweenInfo.new(0.7, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)

local OPEN = TweenInfo.new(0.28, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
local CLOSE = TweenInfo.new(0.1, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
local SMALL, LEAVING = 0.82, 0.85 -- tailles de la fenêtre au début de l'ouverture et à la fin de la fermeture

local spoke = 0 -- dernier son lancé par Juice.say (os.clock)
-- Cascade : attente entre deux éléments ; au-delà de MOST, plus d'attente en plus : ils ne se voient pas sans faire défiler.
local RISE, STEP, MOST = 0.26, 0.04, 9
local rising: { [GuiObject]: { tween: Tween, goal: number } } = {}
local shiny: { [GuiButton]: boolean } = {}
local sweeping = false -- boucle du reflet lancée
-- Dernier bouton cliqué : certains menus reconstruisent leurs boutons au clic, le remplaçant finit alors le rebond.
local last: { parent: Instance?, name: string, at: number } = { parent = nil, name = "", at = 0 }

local function wave(): boolean
	return ReplicatedStorage:GetAttribute("Phase") == "Wave"
end

local function play(object: Instance, info: TweenInfo, goal: { [string]: any }): Tween
	local tween = TweenService:Create(object, info, goal)
	tween:Play()
	return tween
end

local function scaleOf(gui: GuiObject): UIScale
	local scale = gui:FindFirstChildOfClass("UIScale")
	if not scale then
		local created = Instance.new("UIScale")
		created.Parent = gui
		return created
	end
	return scale
end

-- Grandit et rétrécit autour de son milieu, sans bouger. Dans une liste, c'est elle qui place.
local function center(b: GuiObject)
	local parent = b.Parent
	if
		b.SizeConstraint ~= Enum.SizeConstraint.RelativeXY
		or b:FindFirstChildWhichIsA("UIConstraint")
		or (parent and parent:FindFirstChildWhichIsA("UIGridStyleLayout"))
	then
		return
	end
	local x, y = 0.5 - b.AnchorPoint.X, 0.5 - b.AnchorPoint.Y
	local size = b.Size
	b.Position += UDim2.new(size.X.Scale * x, size.X.Offset * x, size.Y.Scale * y, size.Y.Offset * y)
	b.AnchorPoint = Vector2.new(0.5, 0.5)
end

-- Dans une liste, un bouton qui change de taille pousse ses voisins : il s'enfonce et s'éclaire, sans grandir.
local function inList(b: GuiObject): boolean
	return b.Parent ~= nil and b.Parent:FindFirstChildOfClass("UIListLayout") ~= nil
end

-- Cadre par-dessus tout le bouton, de la même forme.
local function layer(b: GuiButton, name: string): Frame
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.BorderSizePixel = 0
	frame.Size = UDim2.fromScale(1, 1)
	frame.ZIndex = math.max(b.ZIndex, 5)
	local corner = b:FindFirstChildOfClass("UICorner")
	if corner then
		corner:Clone().Parent = frame
	end
	frame.Parent = b
	return frame
end

function Juice.say(name: Sounds.Name, speed: number?)
	if wave() then
		return
	end
	spoke = os.clock()
	Sounds.stop("UiPress")
	Sounds.play(name, speed)
end

function Juice.sound(b: GuiButton, name: Sounds.Name)
	b:SetAttribute("Sound", name)
end

-- Le clic attend la fin de l'image : une fenêtre ouverte ou un achat dit déjà ce qui se passe, il se tait.
local function click(b: GuiButton)
	local own: any = b:GetAttribute("Sound")
	local name: Sounds.Name = own or if b.Name == "Close" then "UiClose" else "UiPress"
	local before = spoke
	task.defer(function()
		if spoke == before then
			Sounds.play(name, 0.97 + math.random() * 0.06)
		end
	end)
end

-- Non : le bouton secoue la tête.
local function refuse(b: GuiButton)
	Juice.say("UiNope")
	if b:GetAttribute("Shaking") then
		return
	end
	b:SetAttribute("Shaking", true)
	local straight = b.Rotation
	task.spawn(function()
		for _, turn in { -2.5, 2.5, -1.5, 0 } do
			play(b, DOWN, { Rotation = straight + turn }).Completed:Wait()
		end
		b:SetAttribute("Shaking", nil)
	end)
end

function Juice.enable(b: GuiButton, on: boolean)
	b:SetAttribute("Off", if on then nil else true)
end

function Juice.button(b: GuiButton)
	b.AutoButtonColor = false -- c'est nous qui éclairons et fonçons
	local down = false
	local popping = 0 -- numéro du rebond en cours, 0 : aucun
	local pops = 0
	local ready = false -- déjà touché. Centré à la première interaction : à la création, sa place n'est pas encore donnée
	local veil: Frame? = nil

	local function hovered(): boolean
		if b:GetAttribute("Off") or wave() then
			return false
		end
		return GuiService.SelectedObject == b
			or (
				b.GuiState == Enum.GuiState.Hover
				and UserInputService.PreferredInput == Enum.PreferredInput.KeyboardAndMouse
			)
	end

	local function size(value: number, info: TweenInfo): Tween
		if not ready then
			ready = true
			center(b)
		end
		return play(scaleOf(b), info, { Scale = value })
	end

	local function look()
		local over = hovered()
		if b.BackgroundTransparency < 1 and (veil or down or over) then
			local cover = veil or layer(b, "Veil")
			if not veil then
				cover.BackgroundTransparency = 1
				veil = cover
			end
			if down or over then
				cover.BackgroundColor3 = if down then INK else Color3.new(1, 1, 1)
			end
			play(cover, EASE, { BackgroundTransparency = if down then SHADE elseif over then LIGHT else 1 })
		end
		local paint = b:FindFirstChild("Paint")
		if paint then
			play(paint, if down then DOWN else UP, { Offset = if down then SINK else Vector2.zero })
		end
	end

	local function update()
		local now = b.GuiState == Enum.GuiState.Press and not b:GetAttribute("Off")
		local over = hovered()
		if not (ready or now or over) then
			return
		end
		down = now
		look()
		if inList(b) then
			ready = true
			return
		end
		if down then
			popping = 0
			size(PRESSED, DOWN)
		elseif popping == 0 then
			size(if over then HOVER else 1, EASE)
		end
	end

	local function pop()
		pops += 1
		local mine = pops
		popping = mine
		down = false
		if inList(b) then
			popping = 0
			if b.BackgroundTransparency < 1 then
				local cover = veil or layer(b, "Veil")
				veil = cover
				cover.BackgroundColor3 = Color3.new(1, 1, 1)
				cover.BackgroundTransparency = FLASH
			end
			look()
			return
		end
		look()
		size(POP, UP).Completed:Once(function()
			if popping == mine then
				size(if hovered() then HOVER else 1, SETTLE).Completed:Once(function()
					if popping == mine then
						popping = 0
						update()
					end
				end)
			end
		end)
	end

	b:GetPropertyChangedSignal("GuiState"):Connect(update)
	b:GetAttributeChangedSignal("Off"):Connect(update)
	b.SelectionGained:Connect(update)
	b.SelectionLost:Connect(update)
	b.Activated:Connect(function()
		if wave() then
			return
		elseif b:GetAttribute("Off") then
			refuse(b)
			return
		end
		last = { parent = b.Parent, name = b.Name, at = os.clock() }
		click(b)
		pop()
	end)
	if b.Parent and b.Parent == last.parent and b.Name == last.name and os.clock() - last.at < 0.3 then
		task.defer(function() -- une fois placé
			if b.Parent then
				pop()
			end
		end)
	end
	if b.Name == "Replay" and not (b.Parent and b.Parent:IsA("LayerCollector")) then
		Juice.shine(b, true) -- « Rejouer » des récaps ; celui du coin (Controllers/Replay) reste discret pendant la partie
	end
end

-- Affiché pour de bon : lui et tout ce qui le contient.
local function onScreen(b: GuiButton): boolean
	local at: Instance? = b
	while at do
		if at:IsA("LayerCollector") then
			return at.Enabled
		elseif at:IsA("GuiObject") and not at.Visible then
			return false
		end
		at = at.Parent
	end
	return false
end

local BAND = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 1),
	NumberSequenceKeypoint.new(0.38, 1),
	NumberSequenceKeypoint.new(0.5, 0.35),
	NumberSequenceKeypoint.new(0.62, 1),
	NumberSequenceKeypoint.new(1, 1),
})

local function sweep(b: GuiButton)
	if not (shiny[b] and onScreen(b)) or wave() then
		return
	end
	local frame = layer(b, "Shine")
	frame.BackgroundColor3 = Color3.new(1, 1, 1)
	local band = Instance.new("UIGradient")
	band.Transparency = BAND
	band.Rotation = 20
	band.Offset = Vector2.new(-0.8, 0)
	band.Parent = frame
	play(band, SWEEP, { Offset = Vector2.new(0.8, 0) }).Completed:Once(function()
		frame:Destroy()
	end)
end

function Juice.shine(b: GuiButton, on: boolean)
	if not on then
		if shiny[b] then
			shiny[b] = false
		end
		return
	end
	if shiny[b] == nil then
		b.Destroying:Once(function()
			shiny[b] = nil
		end)
	end
	shiny[b] = true
	if sweeping then
		return
	end
	sweeping = true
	task.spawn(function()
		while true do
			task.wait(EVERY)
			local i = 0
			for button, active in shiny do
				if active and onScreen(button) then
					task.delay(i * STAGGER, sweep, button)
					i += 1
				end
			end
		end
	end)
end

function Juice.cascade(list: { GuiObject })
	if wave() then
		return
	end
	local i = 0
	for _, gui in list do
		if not gui.Visible or inList(gui) then
			continue
		end
		center(gui)
		local scale, before = scaleOf(gui), rising[gui]
		local goal = if before then before.goal elseif gui:IsA("GuiButton") then 1 else scale.Scale
		scale.Scale = 0
		local wait = math.min(i, MOST) * STEP
		local tween = play(
			scale,
			TweenInfo.new(RISE, Enum.EasingStyle.Back, Enum.EasingDirection.Out, 0, false, wait),
			{ Scale = goal }
		)
		rising[gui] = { tween = tween, goal = goal }
		tween.Completed:Once(function()
			local now = rising[gui]
			if now and now.tween == tween then
				rising[gui] = nil
			end
		end)
		i += 1
	end
end

-- Pareil pour les cases d'une grille, dans leur ordre d'affichage.
function Juice.cells(grid: Instance)
	local list: { GuiObject } = {}
	for _, child in grid:GetChildren() do
		if child:IsA("GuiObject") then
			table.insert(list, child)
		end
	end
	table.sort(list, function(a, b)
		return a.LayoutOrder < b.LayoutOrder
	end)
	Juice.cascade(list)
end

-- Ce que toutes les fenêtres ont en commun : titre, onglets et compteur du bandeau, puis les boutons posés dessus.
local function headline(window: GuiObject): { GuiObject }
	local list: { GuiObject } = {}
	local header = window:FindFirstChild("Header")
	for _, holder in { header or window, window } do
		for _, child in holder:GetChildren() do
			local button = child:IsA("GuiButton") and child.BackgroundTransparency < 1
			local fixed = child.Name == "Square" or child.Name == "Line" -- morceaux du bandeau (Cartoon.header)
			if
				(button or (holder == header and not fixed and child:IsA("GuiObject"))) and not table.find(list, child)
			then
				table.insert(list, child :: GuiObject)
			end
		end
	end
	return list
end

function Juice.close(gui: GuiObject, done: () -> ())
	Juice.say("UiClose")
	play(scaleOf(gui), CLOSE, { Scale = LEAVING }).Completed:Once(done)
end

-- `backdrop` : le voile derrière la fenêtre. À l'ouverture, appeler animate(true) en dernier : ce qui se mesure d'après la
-- taille de la fenêtre se mesure en grand. Le menu retient lui-même s'il est ouvert : pendant la fermeture, elle se voit encore.
function Juice.window(window: GuiObject, backdrop: GuiObject): (boolean) -> ()
	local scale = scaleOf(window)
	local dim = backdrop.BackgroundTransparency
	local fade: Tween? = nil
	local turn = 0
	return function(visible: boolean)
		turn += 1
		local mine = turn
		-- MA CARTE change la transparence du voile selon la page : on la relit, sauf au milieu d'un fondu
		if fade and fade.PlaybackState == Enum.PlaybackState.Playing then
			fade:Cancel()
			backdrop.BackgroundTransparency = dim
		else
			dim = backdrop.BackgroundTransparency
		end
		backdrop.Visible = visible -- à la fermeture, tout de suite : le jeu derrière redevient cliquable
		if visible then
			window.Visible = true
			scale.Scale = SMALL
			backdrop.BackgroundTransparency = 1
			play(scale, OPEN, { Scale = 1 })
			fade = play(backdrop, EASE, { BackgroundTransparency = dim })
			Juice.cascade(headline(window))
			Juice.say("UiOpen")
			return
		end
		Juice.close(window, function()
			if turn == mine then -- pas rouverte entre-temps
				window.Visible = false
				scale.Scale = 1
			end
		end)
	end
end

return Juice
