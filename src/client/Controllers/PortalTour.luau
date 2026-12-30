--!strict
-- Suite du tuto (GAME.md, section 6) : la visite des portails, au premier retour au hub après une vraie partie
-- (attribut Tutorial = 2). Elle attend que le récap et les menus soient fermés, et le cadeau du jour passe après.
-- 1. La caméra s'élève au-dessus des portails, qui s'allument l'un après l'autre aux couleurs de leur arène.
-- 2. Elle plonge vers celui du Stade : deux cartes expliquent VAGUES INFINIES et AFK FARM.
-- 3. Des flèches mènent au portail du Stade ; dans sa carte (Controllers/PortalCard), le bouton AFK FARM est montré.
--    La suite se joue là-bas (Controllers/AfkCoach).
-- Finie pour de bon après un passage à l'AFK FARM (PlayerDataRules), ou par « Portals » : bouton Passer, départ en
-- vagues infinies ou dans la file. Réglage « Effets de caméra » à 0 : les mêmes textes, sans survol.
-- La caméra de Roblox tourne toujours en dessous et on écrit par-dessus, comme dans Controllers/Cinematic.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Arenas = require(script.Parent.Arenas)
local Cartoon = require(script.Parent.Cartoon)
local Config = require(ReplicatedStorage.Shared.Config)
local Freeze = require(script.Parent.Freeze)
local Net = require(ReplicatedStorage.Shared.Net)
local Settings = require(script.Parent.Settings)
local Sounds = require(script.Parent.Sounds)
local Sparkles = require(script.Parent.Sparkles)
local Texts = require(ReplicatedStorage.Shared.Texts)
local Tutorial = require(script.Parent.Tutorial)
local TutorialArrows = require(script.Parent.TutorialArrows)
local TutorialView = require(script.Parent.TutorialView)
local WaveParty = require(script.Parent.WaveParty)

local PortalTour = { Place = "Hub" } -- hub seulement (Shared/Bootstrap)

local T = Texts.Tutorial
local ORDER = Config.Arena.Order
local FIRST = ORDER[1] -- son portail est toujours ouvert
local STEP = "PortalTour"
local WHITE = Color3.new(1, 1, 1)

-- Vue d'ensemble : au-dessus de PLAY NOW, dont l'enseigne passe sous le regard.
local ABOVE = CFrame.lookAt(Vector3.new(0, 46, 8), Vector3.new(0, 6, -46))
local CLOSE = CFrame.new(8, 3, -25) -- depuis le portail (il regarde vers -Z) : place de la caméra devant lui
local BAR = 0.09 -- bandes noires, en part de la hauteur
local WIDE = 1.4 -- leur largeur : elles passent aussi derrière l'encoche des téléphones

local POP = TweenInfo.new(0.45, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
local SLIDE = TweenInfo.new(0.5, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
local FLY = TweenInfo.new(2, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
local DRIFT = TweenInfo.new(14, Enum.EasingStyle.Sine, Enum.EasingDirection.Out)
local BACK = 1 -- s pour rendre la caméra au joueur
local FILL = TweenInfo.new(1.6, Enum.EasingStyle.Quad, Enum.EasingDirection.InOut, -1, false, 0.3)

local player = Players.LocalPlayer

type Card = { afk: boolean, name: string, line: string, colors: Cartoon.Pair }
local CARDS: { Card } = {
	{ afk = false, name = Texts.Arenas.Endless, line = T.EndlessLine, colors = Cartoon.GREEN },
	{ afk = true, name = Texts.Arenas.Free, line = T.AfkLine, colors = Cartoon.BLUE },
}

-- Carte d'une activité : pastille, nom, explication, gain. Celle de l'AFK FARM a une barre de niveau qui se remplit.
local function makeCard(parent: Instance, card: Card, y: number): (Frame, UIScale)
	local frame = Arenas.panel(parent, if card.afk then "Afk" else "Endless", Cartoon.WINDOW, UDim.new(0.1, 0), 5)
	frame.AnchorPoint = Vector2.new(0, 0.5)
	frame.Position = UDim2.fromScale(1.3, y) -- hors de l'écran : elle entre en glissant
	frame.Size = UDim2.fromScale(1, 0.47)
	frame.Rotation = 6
	local scale = Instance.new("UIScale")
	scale.Parent = frame

	local slot = Instance.new("Frame")
	slot.Name = "Slot"
	slot.BackgroundTransparency = 1
	slot.Position = UDim2.fromScale(0.035, 0.1)
	slot.Size = UDim2.fromScale(0.5, 0.5)
	slot.SizeConstraint = Enum.SizeConstraint.RelativeYY
	slot.Parent = frame
	local icon = Arenas.icon(slot, card.afk)
	icon.Position = UDim2.fromScale(0.5, 0.5)
	icon.Size = UDim2.fromScale(1, 1)
	TweenService
		:Create(icon, TweenInfo.new(0.8, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { Rotation = 8 })
		:Play()

	local name = Cartoon.label(frame, "Name", card.name, 40, card.colors[1], 3)
	name.Position = UDim2.fromScale(0.28, 0.08)
	name.Size = UDim2.fromScale(0.68, 0.24)
	name.TextXAlignment = Enum.TextXAlignment.Left
	local line = Cartoon.label(frame, "Line", card.line, 24, WHITE, 2)
	line.Position = UDim2.fromScale(0.28, 0.32)
	line.Size = UDim2.fromScale(0.7, 0.36)
	line.TextWrapped = true
	line.TextXAlignment = Enum.TextXAlignment.Left

	local gain = Arenas.gain(frame, card.afk, 1, false, 26)
	gain.Position = UDim2.fromScale(0.035, 0.7)
	gain.Size = UDim2.fromScale(0.44, 0.22)
	if card.afk then
		local bar = Arenas.panel(frame, "Level", Cartoon.WINDOW[2], UDim.new(0.5, 0), 2)
		bar.Position = UDim2.fromScale(0.52, 0.74)
		bar.Size = UDim2.fromScale(0.445, 0.14)
		local fill = Instance.new("Frame")
		fill.Name = "Fill"
		fill.BorderSizePixel = 0
		fill.Size = UDim2.fromScale(0.12, 1)
		fill.Parent = bar
		Cartoon.paint(fill, Cartoon.YELLOW)
		Cartoon.corner(fill, UDim.new(0.5, 0))
		TweenService:Create(fill, FILL, { Size = UDim2.fromScale(1, 1) }):Play()
		Sparkles.twinkle(frame, 7, Cartoon.YELLOW, 6)
	end
	return frame, scale
end

local function bars(gui: ScreenGui): (boolean) -> ()
	local list: { Frame } = {}
	for i = 0, 1 do
		local bar = Instance.new("Frame")
		bar.Name = "Bar"
		bar.AnchorPoint = Vector2.new(0.5, i)
		bar.Position = UDim2.fromScale(0.5, i)
		bar.Size = UDim2.fromScale(WIDE, 0)
		bar.BorderSizePixel = 0
		bar.BackgroundColor3 = Cartoon.INK
		bar.Parent = gui
		list[i + 1] = bar
	end
	return function(shown)
		for _, bar in list do
			TweenService:Create(bar, SLIDE, { Size = UDim2.fromScale(WIDE, if shown then BAR else 0) }):Play()
		end
	end
end

-- Portail (pièce « Glow ») : gerbe à ses couleurs, juste devant.
local function lightUp(theme: string, glow: BasePart)
	WaveParty.spray(theme, glow.CFrame * CFrame.new(0, 2, -3) * CFrame.Angles(math.rad(20), 0, 0))
end

-- La visite, jusqu'au départ. Renvoie vrai si elle est finie pour de bon sans passer par l'AFK FARM.
local function tour(portals: Instance, base: BasePart, sport: BasePart, undo: { () -> () }): boolean
	local gui = Instance.new("ScreenGui")
	gui.Name = "PortalTour"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.ClipToDeviceSafeArea = false -- bandes noires jusqu'au bord
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = 10 -- au-dessus de la carte du portail, sous les réglages
	gui.Parent = player:WaitForChild("PlayerGui")
	table.insert(undo, function()
		Freeze.freeStick(gui) -- « Passer » pendant que le bouton « Essayer » est sélectionné
		gui:Destroy()
	end)
	local skipped = false
	table.insert(
		undo,
		TutorialView.skipButton(gui, function()
			skipped = true
		end)
	)
	local skip = gui:FindFirstChild("Skip")
	if skip and skip:IsA("GuiObject") then
		skip.Position = UDim2.new(1, -16, 0.07, 30) -- sous la bande noire et le bouton des réglages
	end
	-- Faux s'il faut s'arrêter : Passer, ou départ en partie confirmé tard (la visite sera pour le prochain retour).
	local function pause(seconds: number): boolean
		local stop = os.clock() + seconds
		local function leaving(): boolean
			return skipped or player:GetAttribute("InQueue") == true
		end
		while os.clock() < stop and not leaving() do
			task.wait()
		end
		return not leaving()
	end

	-- 1. Survol. `eye` : place de la caméra ; `back` : part déjà rendue au joueur.
	local release = Freeze.hold("PortalTour")
	table.insert(undo, release)
	local restore = Tutorial.hide(Tutorial.ALL)
	table.insert(undo, restore)
	local eye = Instance.new("CFrameValue")
	eye.Value = workspace.CurrentCamera.CFrame
	local back = Instance.new("NumberValue")
	local moving = Settings.get().CameraFx > 0
	local function land()
		RunService:UnbindFromRenderStep(STEP)
	end
	table.insert(undo, land)
	if moving then
		RunService:BindToRenderStep(STEP, Enum.RenderPriority.Camera.Value + 2, function() -- après Controllers/Camera
			local camera = workspace.CurrentCamera
			camera.CFrame = eye.Value:Lerp(camera.CFrame, back.Value)
		end)
	end
	local function fly(to: CFrame, info: TweenInfo)
		TweenService:Create(eye, info, { Value = to }):Play()
	end

	local showBars = bars(gui)
	showBars(true)
	local title, setTitle = TutorialView.headline(gui, 90)
	title.Position = UDim2.fromScale(0.5, 0.2)
	title.Size = UDim2.fromScale(0.62, 0.14)
	title.ZIndex = 5
	local line = Cartoon.label(gui, "Line", "", 34, WHITE, 3)
	line.AnchorPoint = Vector2.new(0.5, 0.5)
	line.Position = UDim2.fromScale(0.5, 0.31)
	line.Size = UDim2.fromScale(0.62, 0.065)
	line.ZIndex = 5

	Sounds.play("HoleWhoosh", 1.2)
	fly(ABOVE, FLY)
	if not pause(FLY.Time - 0.3) then
		return skipped
	end
	setTitle(T.PortalsTitle, Cartoon.VIOLET)
	Sparkles.burst(title, Vector2.new(0.5, 0.5), Cartoon.VIOLET, 6)
	Sounds.play("Level")
	line.Text = T.PortalsLine
	fly(ABOVE * CFrame.new(0, 0, -4), DRIFT)
	for i, theme in ORDER do
		local portal = portals:FindFirstChild(theme)
		local glow = portal and portal:FindFirstChild("Glow")
		if glow and glow:IsA("BasePart") then
			lightUp(theme, glow)
		end
		Sounds.play("Pop", 0.8 + 0.12 * i) -- de plus en plus aigu
		if not pause(0.45) then
			return skipped
		end
	end
	if not pause(1.8) then
		return skipped
	end

	-- 2. Devant le portail du Stade : les deux cartes, puis le bouton. Personne n'est pressé : on attend le clic.
	line.Text = ""
	setTitle("", Cartoon.VIOLET)
	Sounds.play("HoleWhoosh", 1.5)
	local place = (sport.CFrame * CLOSE).Position
	-- Regard décalé vers la droite du portail : il reste à gauche de l'écran, les cartes à droite.
	local front = CFrame.lookAt(place, (sport.CFrame * CFrame.new(-8, 2, 0)).Position)
	fly(front, FLY)
	if not pause(FLY.Time - 0.4) then
		return skipped
	end
	local holder = Instance.new("Frame")
	holder.Name = "Cards"
	holder.BackgroundTransparency = 1
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	holder.Position = UDim2.fromScale(0.63, 0.45)
	holder.Size = UDim2.fromScale(0.5, 0.56)
	holder.Parent = gui
	local ratio = Instance.new("UIAspectRatioConstraint")
	ratio.AspectRatio = 1.25
	ratio.Parent = holder
	local pulse: UIScale? = nil
	for i, card in CARDS do
		local frame, scale = makeCard(holder, card, if i == 1 then 0.24 else 0.76)
		TweenService:Create(frame, POP, { Position = UDim2.fromScale(0, frame.Position.Y.Scale), Rotation = 0 }):Play()
		Sounds.play("Blast", 1.3)
		if not pause(0.4) then
			return skipped
		end
		Sparkles.burst(frame, Vector2.new(0.14, 0.35), card.colors, 8)
		Sounds.play("Pop", 1 + 0.2 * i)
		pulse = scale
		if not pause(1.5) then
			return skipped
		end
	end
	lightUp(FIRST, sport)
	if pulse then -- l'AFK FARM est la suite : sa carte respire
		TweenService:Create(
			pulse,
			TweenInfo.new(0.6, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
			{ Scale = 1.04 }
		):Play()
	end
	local ready = false
	local button = Cartoon.button(gui, "Try", T.TryAfk, Cartoon.GREEN, 40)
	button.AnchorPoint = Vector2.new(0.5, 0.5)
	button.Position = UDim2.fromScale(0.63, 0.83)
	button.Size = UDim2.new()
	button.ZIndex = 6
	button.Modal = true -- libère la souris (caméra libre, première personne)
	button.Activated:Connect(function()
		ready = true
	end)
	TweenService:Create(button, POP, { Size = UDim2.fromScale(0.28, 0.115) }):Play()
	Sparkles.twinkle(button, 6, Cartoon.WHITE, 7)
	if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
		GuiService.SelectedObject = button
	end
	while not ready do
		if not pause(0) then
			return skipped
		end
		task.wait()
	end

	-- 3. À lui de jouer : caméra et déplacement rendus, menus toujours cachés.
	Sounds.play("Level")
	GuiService.SelectedObject = nil
	holder:Destroy()
	button:Destroy()
	line:Destroy()
	showBars(false)
	TweenService:Create(back, TweenInfo.new(BACK, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), { Value = 1 })
		:Play()
	pause(if moving then BACK else 0)
	land()
	release()
	setTitle(T.GoAfk, Cartoon.BLUE)
	TweenService:Create(title, SLIDE, { Position = UDim2.fromScale(0.5, 0.14) }):Play()
	table.insert(undo, TutorialArrows.guide(base, Texts.Arenas.Free, 18))

	local playerGui = gui.Parent :: Instance
	local function find(id: string): TextButton?
		local cards = playerGui:FindFirstChild("PortalCard")
		local card = cards and cards:FindFirstChild("Card")
		local found = card and card:FindFirstChild(id)
		return if found and found:IsA("TextButton") then found else nil
	end
	TutorialView.pointer(gui, function()
		return find("Free")
	end)
	local shown: TextButton? = nil -- bouton AFK FARM de la carte ouverte
	local elsewhere = false -- parti faire autre chose, après avoir tout vu
	while not skipped and not elsewhere do
		local free = find("Free")
		if free ~= shown then
			shown = free
			title.Visible = free == nil -- la carte dit déjà tout
			if free then
				lightUp(FIRST, sport)
				Sounds.play("Milestone")
				Sparkles.burst(free, Vector2.new(0.5, 0.5), Cartoon.YELLOW, 8)
				Sparkles.twinkle(free, 6, Cartoon.WHITE, 7)
				local beat = Instance.new("UIScale")
				beat.Parent = free
				TweenService:Create(
					beat,
					TweenInfo.new(0.45, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
					{ Scale = 1.08 }
				):Play()
				local endless = find("Endless")
				if endless then
					endless.Activated:Once(function()
						elsewhere = true
					end)
				end
			end
		end
		elsewhere = elsewhere or player:GetAttribute("InQueue") == true
		task.wait(0.1)
	end
	return true
end

-- Rien d'autre à l'écran, deux regards de suite : après PLAY AGAIN, le récap est déjà fermé mais InQueue pas encore écrit.
local function waitQuiet(): boolean
	local playerGui = player:WaitForChild("PlayerGui")
	local free = 0
	while free < 2 do
		task.wait(0.8)
		if player:GetAttribute("InQueue") == true then
			return false -- il repart en partie : la visite sera pour le prochain retour
		end
		local character = player.Character
		local busy = Freeze.held()
			or Tutorial.playing() -- rejoué depuis l'aide
			or playerGui:FindFirstChild("HubRecap")
			or not (character and character.PrimaryPart)
		free = if busy then 0 else free + 1
	end
	return true
end

function PortalTour.start()
	while player:GetAttribute("Tutorial") == nil do -- sauvegarde pas encore chargée
		player:GetAttributeChangedSignal("Tutorial"):Wait()
	end
	if player:GetAttribute("Tutorial") ~= 2 then
		return -- lu à l'arrivée seulement : le 2 écrit au départ de la première partie ne compte pas
	end
	player:SetAttribute("InTutorial", true) -- le cadeau du jour attend (Controllers/GiftMenu)
	local undo: { () -> () } = {}
	local done = false
	local ok, problem = pcall(function(): any
		local hub = workspace:WaitForChild("Hub", 60)
		local portals = hub and hub:WaitForChild("ArenaPortals", 30)
		local portal = portals and portals:WaitForChild(FIRST, 10)
		local base = portal and portal:WaitForChild("Base", 10)
		local glow = portal and portal:WaitForChild("Glow", 10)
		if portals and base and base:IsA("BasePart") and glow and glow:IsA("BasePart") and waitQuiet() then
			player:SetAttribute("InTutorial", true) -- effacé si le tuto a été rejoué entre-temps
			done = tour(portals, base, glow, undo)
		end
		return nil
	end)
	if not ok then
		warn("[PortalTour]", problem)
	end
	-- Une erreur ne doit jamais laisser le joueur figé ou sans menus.
	for i = #undo, 1, -1 do
		undo[i]()
	end
	if done then
		Net.fireServer("Tutorial", "Portals")
	end
	player:SetAttribute("InTutorial", nil)
end

return PortalTour
