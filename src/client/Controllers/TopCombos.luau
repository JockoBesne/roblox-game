--!strict
-- Classement des combos en direct, en haut à droite pendant la manche (façon agar.io) : les plus gros combos en
-- cours parmi les joueurs encore en jeu, puis ma ligne avec mon rang si je suis plus loin. Ma ligne est surlignée, le
-- combo prend la couleur de son palier (Controllers/Combo) et les lignes glissent quand un joueur en double un autre.
-- Lit les attributs Combo et Alive écrits par le serveur ; affichage seulement. Tri : Shared/Util/Leaderboard.live.
-- La liste des joueurs de Roblox s'affiche au même endroit : elle est cachée tant que ce classement est là.
-- Maquette : FigCraft « classement » (22/12/2026), même verre sombre que Controllers/HUD.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local TweenService = game:GetService("TweenService")

local Combo = require(script.Parent.Combo)
local Leaderboard = require(ReplicatedStorage.Shared.Util.Leaderboard)
local Texts = require(ReplicatedStorage.Shared.Texts)

local TopCombos = { Place = "Match" } -- partie seulement (Shared/Bootstrap)

-- Réglages visuels (le graphiste peut les ajuster ici). Tailles en pixels, sur ordinateur.
local TOP = 5
local PHONE_TOP = 3 -- petit écran : avec ma ligne, s'arrête au-dessus des boutons de saut, de dash et de figure
local REFRESH = 0.25 -- secondes entre deux mises à jour
local WIDTH = 216
local ROW = 25
local HEAD = 36 -- haut de la première ligne, sous le titre
local GAP = 6 -- espace avant ma ligne quand je suis hors du top
local MARGIN = 8
local PHONE_SCALE = 0.75
local UNDER_REPLAY = 64 -- éliminé, spectateur ou entraînement : sous le bouton « Rejouer » ou « HUB » (Controllers/Replay)
local FONT = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.Heavy)
local GLASS = ColorSequence.new(Color3.fromRGB(38, 48, 86), Color3.fromRGB(9, 12, 26))
local WHITE = Color3.new(1, 1, 1)
local MINE = Color3.fromRGB(255, 216, 77)
local MINE_NAME = Color3.fromRGB(255, 230, 138)
local MEDALS = { Color3.fromRGB(255, 216, 77), Color3.fromRGB(217, 226, 242), Color3.fromRGB(232, 160, 106) }
local OTHER_RANK = Color3.fromRGB(154, 165, 200)
local SLIDE = TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

local RUNNING = { Starting = true, Intro = true, Wave = true, Pause = true } -- comme le HUD (Controllers/RoundView)

type Row = { frame: Frame, rank: TextLabel, combo: TextLabel, paint: UIGradient, y: number }

local me = Players.LocalPlayer
local rows: { [number]: Row } = {} -- par UserId

local function corner(parent: Instance, radius: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius)
	c.Parent = parent
end

local function label(parent: Instance, name: string, x: number, width: number, height: number, size: number): TextLabel
	local l = Instance.new("TextLabel")
	l.Name = name
	l.BackgroundTransparency = 1
	l.Position = UDim2.fromOffset(x, 0)
	l.Size = UDim2.fromOffset(width, height)
	l.FontFace = FONT
	l.TextSize = size
	l.TextColor3 = WHITE
	l.Parent = parent
	return l
end

local function build(): (ScreenGui, Frame, UIScale)
	local gui = Instance.new("ScreenGui")
	gui.Name = "TopCombos"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 5 -- sous le HUD, les cartes bonus et le récap
	gui.Enabled = false

	local panel = Instance.new("Frame")
	panel.Name = "Panel"
	panel.AnchorPoint = Vector2.new(1, 0)
	panel.BackgroundColor3 = WHITE
	panel.BackgroundTransparency = 0.18
	panel.Parent = gui
	corner(panel, 14)
	local glass = Instance.new("UIGradient")
	glass.Color = GLASS
	glass.Rotation = 90
	glass.Parent = panel
	local rim = Instance.new("UIStroke")
	rim.Color = WHITE
	rim.Thickness = 1.5
	rim.Transparency = 0.82
	rim.Parent = panel
	local scale = Instance.new("UIScale")
	scale.Parent = panel

	-- À gauche : le « +N » des pièces (Controllers/HUD) passe un instant sur la droite du titre.
	local title = label(panel, "Title", 0, WIDTH, 24, 15)
	title.Position = UDim2.fromOffset(14, MARGIN)
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.Text = Texts.TopCombos
	return gui, panel, scale
end

local function makeRow(panel: Frame, player: Player, y: number): Row
	local mine = player == me
	local frame = Instance.new("Frame")
	frame.Name = player.Name
	frame.Position = UDim2.fromOffset(MARGIN, y)
	frame.Size = UDim2.fromOffset(WIDTH - 2 * MARGIN, ROW)
	frame.BackgroundColor3 = MINE
	frame.BackgroundTransparency = if mine then 0.78 else 1
	frame.ZIndex = if mine then 2 else 1 -- ma ligne passe devant celle qu'elle double
	frame.Parent = panel
	corner(frame, 7)

	local rank = label(frame, "Rank", 4, 22, ROW, 15)
	local name = label(frame, "PlayerName", 32, 108, ROW, 15)
	name.Text = player.DisplayName
	name.TextColor3 = if mine then MINE_NAME else WHITE
	name.TextXAlignment = Enum.TextXAlignment.Left
	name.TextTruncate = Enum.TextTruncate.AtEnd
	local combo = label(frame, "Combo", 140, 54, ROW, 16)
	combo.Text = ""
	combo.TextXAlignment = Enum.TextXAlignment.Right
	local paint = Instance.new("UIGradient")
	paint.Rotation = 90
	paint.Parent = combo
	return { frame = frame, rank = rank, combo = combo, paint = paint, y = y }
end

local function refresh(gui: ScreenGui, panel: Frame, scale: UIScale)
	local phase = ReplicatedStorage:GetAttribute("Phase")
	local visible = typeof(phase) == "string" and RUNNING[phase] == true
	if gui.Enabled ~= visible then
		gui.Enabled = visible
		StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, not visible)
	end
	if not visible then
		return
	end
	-- Téléphone : même seuil que Controllers/HUD. Relu à chaque fois : au démarrage, la caméra n'a pas encore sa taille.
	local phone = workspace.CurrentCamera.ViewportSize.Y < 500
	local top = if phone then PHONE_TOP else TOP
	scale.Scale = if phone then PHONE_SCALE else 1
	local inCorner = me:GetAttribute("Alive") == true and ReplicatedStorage:GetAttribute("Training") ~= true
	local y0 = if inCorner then MARGIN else UNDER_REPLAY
	panel.Position = UDim2.new(1, -MARGIN, 0, y0)

	local combos: { [number]: number } = {}
	local players: { [number]: Player } = {}
	for _, player in Players:GetPlayers() do
		if player:GetAttribute("Alive") == true then
			local combo = player:GetAttribute("Combo")
			combos[player.UserId] = if typeof(combo) == "number" then combo else 0
			players[player.UserId] = player
		end
	end

	local shown: { [number]: true } = {}
	local bottom = HEAD
	for i, entry in Leaderboard.live(combos, me.UserId, top) do
		local userId = entry.userId
		shown[userId] = true
		local y = HEAD + (i - 1) * ROW + (if i > top then GAP else 0)
		bottom = y + ROW
		local row = rows[userId]
		if not row then
			row = makeRow(panel, players[userId], y)
			rows[userId] = row
		elseif row.y ~= y then
			row.y = y
			TweenService:Create(row.frame, SLIDE, { Position = UDim2.fromOffset(MARGIN, y) }):Play()
		end
		row.rank.Text = tostring(entry.rank)
		row.rank.TextColor3 = MEDALS[entry.rank] or OTHER_RANK
		local text = string.format(Texts.ComboMultiplier, combos[userId])
		if row.combo.Text ~= text then
			row.combo.Text = text
			row.paint.Color = Combo.colors(combos[userId])
		end
	end
	for userId, row in rows do -- éliminé, parti ou sorti du top
		if not shown[userId] then
			row.frame:Destroy()
			rows[userId] = nil
		end
	end
	panel.Visible = next(shown) ~= nil
	panel.Size = UDim2.fromOffset(WIDTH, bottom + MARGIN)
end

function TopCombos.start()
	local gui, panel, scale = build()
	gui.Parent = me:WaitForChild("PlayerGui")
	while true do
		refresh(gui, panel, scale)
		task.wait(REFRESH)
	end
end

return TopCombos
