--!strict
-- Hub : petite carte qui s'ouvre quand le joueur entre dans un portail d'arène (#224, GAME.md, section 4), et se ferme
-- quand il en sort. Arène ouverte : son nom, ce que l'entraînement y rapporte, et le départ vers les vagues infinies ou
-- l'arène libre (remote EnterTraining, Systems/TrainingGate). Fermée : la vague à atteindre.
-- À côté (ou par-dessus, sur petit écran) : le classement des vagues infinies de l'arène (Controllers/WaveBoard).
-- Le joueur reste libre de ses mouvements. Fermée avec X : elle ne revient qu'à la prochaine entrée dans le portail.
-- Arène libre pas encore prête ici (Config.Training.Free.Arenas) : « BIENTÔT ».
-- ponytail: la zone d'entrée est mesurée autour du socle du portail (Base), à remplacer par celle du contrat (#224).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Arenas = require(script.Parent.Arenas)
local Cartoon = require(script.Parent.Cartoon)
local Freeze = require(script.Parent.Freeze)
local Config = require(ReplicatedStorage.Shared.Config)
local Juice = require(script.Parent.Juice)
local Net = require(ReplicatedStorage.Shared.Net)
local Texts = require(ReplicatedStorage.Shared.Texts)
local WaveBoard = require(script.Parent.WaveBoard)

local T = Texts.Arenas
local TICK = 0.15 -- secondes entre deux regards sur la position du joueur
local HALF, HEIGHT = 4, 12 -- studs : zone autour du centre du socle (portail de 9 de large, 10,5 de haut)
local POP = TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out)

local SIDE = 1000 -- largeur d'écran à partir de laquelle le classement tient à côté de la carte

local PortalCard = { Place = "Hub" } -- hub seulement (Shared/Bootstrap)

-- Mesures de la carte (maquette 1 et 2). Ordinateur, puis téléphone.
local BIG = {
	w = 356,
	h = 523,
	pad = 16,
	corner = 18,
	image = 170,
	name = { y = 196, h = 44, size = 34 },
	sub = { y = 240, h = 26, size = 17 },
	row = { y = 278, h = 62, step = 72, size = 23 },
	button = { h = 66, size = 32 },
	close = 50,
}
local SMALL: typeof(BIG) = {
	w = 232,
	h = 271,
	pad = 9,
	corner = 11,
	image = 60,
	name = { y = 74, h = 26, size = 20 },
	sub = { y = 100, h = 16, size = 13 },
	row = { y = 122, h = 36, step = 43, size = 15 },
	button = { h = 42, size = 21 },
	close = 34,
}

-- Classement des vagues, à la taille de la carte.
local BIG_BOARD: WaveBoard.Size = {
	w = BIG.w,
	h = BIG.h,
	corner = BIG.corner,
	head = { y = 8, h = 48, size = 30 },
	podium = { { y = 66, h = 66 }, { y = 138, h = 58 }, { y = 202, h = 54 } },
	list = { y = 264, h = 196, row = 29 },
	you = { y = 468, h = 40, size = 20 },
	text = 20,
	band = 15,
}
local SMALL_BOARD: WaveBoard.Size = {
	w = SMALL.w,
	h = SMALL.h,
	corner = SMALL.corner,
	head = { y = 4, h = 28, size = 17 },
	podium = { { y = 37, h = 36 }, { y = 77, h = 32 }, { y = 113, h = 30 } },
	list = { y = 148, h = 88, row = 19 },
	you = { y = 239, h = 25, size = 13 },
	text = 14,
	band = 10,
}

-- Portail où se trouve ce point (numéro d'arène), ou nil.
local function portalAt(portals: Instance, position: Vector3): number?
	for i, theme in Config.Arena.Order do
		local portal = portals:FindFirstChild(theme)
		local base = portal and portal:FindFirstChild("Base")
		if base and base:IsA("BasePart") then
			local at = base.CFrame:PointToObjectSpace(position)
			if math.abs(at.X) < HALF and math.abs(at.Z) < HALF and at.Y > 0 and at.Y < HEIGHT then
				return i
			end
		end
	end
	return nil
end

local function build(gui: ScreenGui, i: number, onClose: () -> ())
	local m = if gui.AbsoluteSize.Y < 500 then SMALL else BIG -- téléphone en paysage : comme le menu Succès
	local open = Arenas.reached(i)
	local width = m.w - 2 * m.pad
	local place = Arenas.placer(m.w, m.h)

	local card = Arenas.panel(gui, "Card", Cartoon.ROW, UDim.new(0, m.corner), 3)
	card.AnchorPoint = Vector2.new(1, 0.5)
	card.Position = UDim2.new(1, -212, 0.5, 0) -- à gauche du rappel des touches et du bouton de saut
	card.Size = UDim2.fromScale(0.45, 0.726)
	local ratio = Instance.new("UIAspectRatioConstraint")
	ratio.AspectRatio = m.w / m.h
	ratio.Parent = card
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(m.w, m.h) * 1.1
	limit.Parent = card

	local picture = Arenas.panel(card, "Picture", Cartoon.WINDOW, UDim.new(0, m.corner * 0.75), 3)
	place(picture, m.pad, m.pad, width, m.image)
	local image = Arenas.image(picture, i)
	if image then
		Cartoon.corner(image, UDim.new(0, m.corner * 0.75))
	end
	if not (open and image) then -- fermée, ou dessin pas encore publié : le portail
		local arch = Arenas.arch(picture, i, m.image / 200)
		arch.AnchorPoint = Vector2.new(0.5, 1)
		arch.Position = UDim2.fromScale(0.5, 1)
		arch.Size = UDim2.fromScale(0.72, 0.92) -- en part de la hauteur : portail aussi droit que dans le décor
		arch.SizeConstraint = Enum.SizeConstraint.RelativeYY
	end

	local name = Cartoon.label(card, "Name", Arenas.name(i), m.name.size, nil, 2.5)
	place(name, m.pad, m.name.y, width, m.name.h)
	local hint = if open then T.Train else string.format(T.Reach, Arenas.firstWave(i))
	local sub = Cartoon.label(card, "Hint", hint, m.sub.size, Cartoon.MUTED, 0)
	place(sub, m.pad, m.sub.y, width, m.sub.h)
	for n, afk in { false, true } do
		local row = Arenas.gain(card, afk, i, true, m.row.size)
		place(row, m.pad, m.row.y + (n - 1) * m.row.step, width, m.row.h)
	end
	-- Ouverte : VAGUES INFINIES et ARÈNE LIBRE côte à côte. Fermée : un seul bouton gris.
	local gap = m.pad / 2
	local half = (width - gap) / 2
	local y = m.h - m.pad - m.button.h
	local function idle(value: string, x: number, w: number)
		local off = Cartoon.button(card, "Off", value, Cartoon.GREY, m.button.size)
		Juice.enable(off, false)
		off.Selectable = false
		place(off, x, y, w, m.button.h)
	end
	if not open then
		idle(T.Closed, m.pad, width)
	else
		local sent: (() -> ())? = nil -- départ demandé : la fonction qui rend son texte au bouton
		local function depart(id: string, value: string, colors: Cartoon.Pair, x: number, free: boolean)
			local button = Cartoon.button(card, id, value, colors, m.button.size)
			place(button, x, y, half, m.button.h)
			Juice.shine(button, true)
			button.Activated:Connect(function()
				if not sent then
					sent = function()
						Cartoon.setText(button, value)
					end
					Cartoon.setText(button, T.Leaving)
					Net.fireServer("EnterTraining", i, free)
					Juice.say("PortalEnter")
				end
			end)
		end
		depart("Endless", T.Endless, Cartoon.GREEN, m.pad, false)
		if Config.Training.Free.Arenas[Config.Arena.Order[i]] then
			depart("Free", T.Free, Cartoon.BLUE, m.pad + half + gap, true)
		else
			idle(T.FreeSoon, m.pad + half + gap, half)
		end
		local connection = Players.LocalPlayer:GetAttributeChangedSignal("TrainingFailedAt"):Connect(function()
			if sent then
				sent()
				sent = nil
				sub.Text = T.Failed
				sub.TextColor3 = Cartoon.YELLOW[1]
			end
		end)
		card.Destroying:Once(function()
			connection:Disconnect()
		end)
	end

	-- Classement : à gauche de la carte si l'écran est assez large, sinon par-dessus, avec un bouton sur le dessin.
	local board = WaveBoard.build(card, i, if m == SMALL then SMALL_BOARD else BIG_BOARD)
	board.Size = UDim2.fromScale(1, 1)
	board.ZIndex = 5
	board.Active = true -- par-dessus la carte : un appui ne doit pas traverser jusqu'aux boutons de départ
	if m == BIG and gui.AbsoluteSize.X >= SIDE then
		board.AnchorPoint = Vector2.new(1, 0)
		board.Position = UDim2.fromScale(-0.05, 0)
	else
		board.Visible = false
		local top = Cartoon.button(picture, "Top", T.Top, Cartoon.YELLOW, m.sub.size * 1.2)
		top.ZIndex = 3
		top.AnchorPoint = Vector2.new(0.5, 1)
		top.Position = UDim2.fromScale(0.5, 0.95)
		top.Size = UDim2.new(0.7, 0, 0, m.close)
		top.Activated:Connect(function()
			board.Visible = true
		end)
		local back = Cartoon.button(board, "Return", "<", Cartoon.BLUE, 30)
		back.AnchorPoint = Vector2.new(0.5, 0.5)
		back.ZIndex = 6
		place(back, m.close * 0.12, m.close * 0.12, m.close, m.close)
		back.Activated:Connect(function()
			board.Visible = false
		end)
	end

	local close = Cartoon.button(card, "Close", "X", Cartoon.RED, 30)
	close.AnchorPoint = Vector2.new(0.5, 0.5)
	close.ZIndex = 10
	close.Modal = true -- libère la souris tant que la carte est ouverte (caméra libre, première personne)
	place(close, m.w - m.close * 0.12, m.close * 0.12, m.close, m.close)
	close.Activated:Connect(onClose)

	local scale = Instance.new("UIScale")
	scale.Scale = 0.85
	scale.Parent = card
	TweenService:Create(scale, POP, { Scale = 1 }):Play()
end

function PortalCard.start()
	local player = Players.LocalPlayer
	local hub = Workspace:WaitForChild("Hub", 30)
	local portals = hub and hub:WaitForChild("ArenaPortals", 30)
	if not portals then
		return -- carte du hub sans portails (copie locale incomplète)
	end
	local gui = Instance.new("ScreenGui")
	gui.Name = "PortalCard"
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = 9 -- sous les menus (réglages 11, boutique et succès 12)
	gui.Parent = player:WaitForChild("PlayerGui")

	local current: number? = nil -- portail où se trouve le joueur
	local function hide()
		local card = gui:FindFirstChild("Card")
		if card and card:IsA("GuiObject") then
			card.Name = "Closing"
			Freeze.freeStick(card)
			Juice.close(card, function()
				card:Destroy()
			end)
		end
	end
	local function show(i: number?)
		if i then
			if not gui:FindFirstChild("Card") then
				Juice.say("UiOpen")
			end
			gui:ClearAllChildren()
			build(gui, i, hide)
		else
			hide()
		end
	end
	-- Sauvegarde arrivée pendant que la carte est ouverte : une arène fermée peut devenir ouverte.
	player:GetAttributeChangedSignal("BestArena"):Connect(function()
		if gui:FindFirstChild("Card") then
			show(current)
		end
	end)
	while true do
		local root = player.Character and player.Character.PrimaryPart
		local i = if root then portalAt(portals, root.Position) else nil
		if i ~= current then
			current = i
			show(i)
		end
		task.wait(TICK)
	end
end

return PortalCard
