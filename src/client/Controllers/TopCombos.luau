--!strict
-- Classement des combos en direct, en haut à droite pendant la manche (façon agar.io) : les 3 plus gros combos en
-- cours parmi les joueurs encore en jeu, puis ma ligne verte avec mon rang si je suis plus loin.
-- Le vert, c'est moi : dans le top 3, une flèche verte pointe ma plaque et son contour vert bat.
-- Style cartoon (Controllers/Cartoon), comme les classements du hub (LeaderboardScreen) : plaques or, argent et bronze
-- avec le visage du joueur dans sa bordure (Controllers/AvatarFrame), couronne, reflet et flammes sur le combo, à la couleur de son palier (Controllers/Combo).
-- Un combo à 0 n'a pas de médaille : la plaque s'allume à la première esquive. Quand je suis premier devant d'autres
-- joueurs, le titre et le contour du panneau le disent ; une gerbe d'étoiles à chaque place gagnée dans le top 3.
-- Lit les attributs Combo et Alive écrits par le serveur ; affichage seulement. Tri : Shared/Util/Leaderboard.live.
-- La liste des joueurs de Roblox s'affiche au même endroit : elle est cachée tant que ce classement est là.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local TweenService = game:GetService("TweenService")

local AvatarFrame = require(script.Parent.AvatarFrame)
local Cartoon = require(script.Parent.Cartoon)
local Combo = require(script.Parent.Combo)
local Leaderboard = require(ReplicatedStorage.Shared.Util.Leaderboard)
local Level = require(ReplicatedStorage.Shared.Util.Level)
local Sparkles = require(script.Parent.Sparkles)
local Texts = require(ReplicatedStorage.Shared.Texts)
local XPBar = require(script.Parent.XPBar)

local TopCombos = { Place = "Match" } -- partie seulement (Shared/Bootstrap)

-- Réglages visuels (le graphiste peut les ajuster ici). Tailles en pixels, sur ordinateur.
local TOP = 3 -- avec ma ligne, s'arrête sur téléphone au-dessus des boutons de saut, de dash et de figure
local REFRESH = 0.25 -- secondes entre deux mises à jour
local WIDTH = 216
local FIRST = 33 -- hauteur de la première ligne, la plus grande
local ROW = 25 -- les autres
local SPACE = 3 -- entre deux plaques, pris sur la hauteur des lignes
local HEAD = 28 -- haut de la première ligne, sous le titre
local GAP = 6 -- espace avant ma ligne quand je suis hors du top
local MARGIN = 8
local PLATE = WIDTH - 2 * MARGIN
local SCORE = 58 -- largeur du combo
local PHONE_SCALE = 0.75
local UNDER_REPLAY = 64 -- éliminé ou spectateur : sous le bouton « Rejouer » (Controllers/Replay)
local UNDER_HUB = 84 -- entraînement : sous le bouton « HUB », plus gros
local STARS = 5 -- sur la plaque du premier
local HOT = 20 -- 2e et 3e : flammes à partir de ce combo (le premier en a toujours)
local WHITE = Color3.new(1, 1, 1)
local GLEAM = Color3.fromHex("fff6b8") -- éclat de l'or
local BOUNCE = TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out)

local function pair(light: string, dark: string): Cartoon.Pair
	return { Color3.fromHex(light), Color3.fromHex(dark) }
end
local METALS = { pair("ffe97a", "ffa51f"), pair("f4f6ff", "9fa9c9"), pair("ffc08a", "c4703a") } -- or, argent, bronze

local RUNNING = { Starting = true, Intro = true, Wave = true, Pause = true } -- comme le HUD (Controllers/RoundView)

type Row = {
	frame: Frame,
	scale: UIScale,
	outline: UIStroke,
	rank: TextLabel,
	avatar: Frame,
	name: TextLabel,
	crown: ImageLabel,
	arrow: TextLabel?, -- sur ma ligne
	stars: Frame?, -- étoiles qui scintillent sur la plaque du premier
	shine: UIGradient,
	score: Frame,
	combo: TextLabel,
	comboScale: UIScale,
	paint: UIGradient,
	fire: ImageLabel,
	fireTint: UIGradient,
	mine: boolean,
	y: number,
	place: number, -- rang habillé ; 0 = pas encore
	medal: number, -- 1 à 3, 0 sans médaille
	value: number,
}
type Panel = {
	gui: ScreenGui,
	frame: Frame,
	scale: UIScale,
	outline: UIStroke,
	title: TextLabel,
	titleScale: UIScale,
	first: boolean, -- je suis premier
}

local me = Players.LocalPlayer
local rows: { [number]: Row } = {} -- par UserId

local function put(gui: GuiObject, x: number, y: number, w: number, h: number)
	gui.Position = UDim2.fromOffset(x, y)
	gui.Size = UDim2.fromOffset(w, h)
end

local function box(parent: Instance, name: string, zindex: number): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.BorderSizePixel = 0
	f.ZIndex = zindex
	f.Parent = parent
	return f
end

local function scaleOf(parent: Instance): UIScale
	local scale = Instance.new("UIScale")
	scale.Parent = parent
	return scale
end

local function pop(scale: UIScale, from: number)
	scale.Scale = from
	TweenService:Create(scale, BOUNCE, { Scale = 1 }):Play()
end

local function build(): Panel
	local gui = Instance.new("ScreenGui")
	gui.Name = "TopCombos"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 5 -- sous le HUD, les cartes bonus et le récap
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Enabled = false

	local frame = box(gui, "Panel", 1)
	frame.AnchorPoint = Vector2.new(1, 0)
	frame.BackgroundTransparency = 0.12
	Cartoon.paint(frame, Cartoon.WINDOW)
	Cartoon.corner(frame, UDim.new(0, 14))

	local header = box(frame, "Header", 2)
	put(header, MARGIN, 4, PLATE, HEAD - 8)
	Cartoon.paint(header, Cartoon.YELLOW, true)
	Cartoon.corner(header, UDim.new(0, 8))
	Cartoon.outline(header, 2)
	-- À gauche : le « +N » des pièces (Controllers/HUD) passe un instant sur la droite du titre.
	local title = Cartoon.label(header, "Title", Texts.TopCombos, 17, WHITE, 2)
	put(title, 9, 0, 150, 17)
	title.TextXAlignment = Enum.TextXAlignment.Left
	return {
		gui = gui,
		frame = frame,
		scale = scaleOf(frame),
		outline = Cartoon.outline(frame, 3),
		title = title,
		titleScale = scaleOf(title),
		first = false,
	}
end

local function makeRow(panel: Frame, player: Player, y: number): Row
	local mine = player == me
	local frame = box(panel, player.Name, if mine then 4 else 3) -- ma ligne passe devant celle qu'elle double
	frame.AnchorPoint = Vector2.new(0.5, 0)
	frame.Position = UDim2.fromOffset(WIDTH / 2, y)
	Cartoon.corner(frame, UDim.new(0, 8))

	local gloss = box(frame, "Shine", 2)
	gloss.Size = UDim2.fromScale(1, 1)
	gloss.BackgroundColor3 = WHITE
	Cartoon.corner(gloss, UDim.new(0, 8))
	local shine = Instance.new("UIGradient")
	shine.Rotation = 20
	shine.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.42, 1),
		NumberSequenceKeypoint.new(0.5, 0.3),
		NumberSequenceKeypoint.new(0.58, 1),
		NumberSequenceKeypoint.new(1, 1),
	})
	shine.Parent = gloss

	local rank = Cartoon.label(frame, "Rank", "", 22, WHITE, 2)
	rank.ZIndex = 3
	local avatar = box(frame, "Avatar", 3)
	avatar.BackgroundTransparency = 1

	local name = Cartoon.label(frame, "PlayerName", player.DisplayName, 16, WHITE, 1.5)
	name.TextScaled = false
	name.TextXAlignment = Enum.TextXAlignment.Left
	name.TextTruncate = Enum.TextTruncate.AtEnd
	name.ZIndex = 3

	-- Écran sombre : les flammes et la couleur du palier y ressortent.
	local score = box(frame, "Score", 3)
	score.BackgroundColor3 = Cartoon.INK
	Cartoon.corner(score, UDim.new(0, 6))
	local fire = XPBar.fire(score, Cartoon.YELLOW)
	fire.AnchorPoint = Vector2.new(0.5, 1)
	fire.Position = UDim2.fromScale(0.5, 1)
	Cartoon.corner(fire, UDim.new(0, 6)) -- suit les coins de l'écran
	local combo = Cartoon.label(score, "Combo", "", 24, WHITE, 2)
	combo.AnchorPoint = Vector2.new(0.5, 0.5)
	combo.Position = UDim2.fromScale(0.5, 0.5)
	combo.Size = UDim2.new(1, -6, 1, 0)
	combo.ZIndex = 2
	local paint = Instance.new("UIGradient")
	paint.Rotation = 90
	paint.Parent = combo

	-- Flèche à cheval sur le bord gauche du panneau : elle montre ma ligne sans rien cacher.
	local arrow: TextLabel? = nil
	if mine then
		local a = Cartoon.label(frame, "Me", "▶", 20, Cartoon.GREEN[1], 2.5)
		a.AnchorPoint = Vector2.new(0.5, 0.5)
		a.Size = UDim2.fromOffset(20, 20)
		a.ZIndex = 6
		arrow = a
	end
	return {
		frame = frame,
		scale = scaleOf(frame),
		outline = Cartoon.outline(frame, 2),
		rank = rank,
		avatar = avatar,
		name = name,
		crown = XPBar.picture(frame, XPBar.CROWN, Vector2.zero, 0, 5, Cartoon.YELLOW),
		arrow = arrow,
		shine = shine,
		score = score,
		combo = combo,
		comboScale = scaleOf(combo),
		paint = paint,
		fire = fire,
		fireTint = fire:FindFirstChildOfClass("UIGradient") :: UIGradient,
		mine = mine,
		y = y,
		place = 0,
		medal = 0,
		value = -1,
	}
end

-- Taille et couleurs de la ligne pour ce rang. `medal` : 1 à 3, 0 sans médaille.
local function dress(row: Row, rank: number, medal: number)
	row.place, row.medal = rank, medal
	local bright = medal > 0 or row.mine
	local h = (if rank == 1 then FIRST else ROW) - SPACE
	local face = h - 7
	row.frame.Size = UDim2.fromOffset(PLATE, h)
	Cartoon.paint(row.frame, METALS[medal] or (if row.mine then Cartoon.GREEN else Cartoon.ROW), bright)
	row.rank.Text = tostring(rank)
	row.rank.TextColor3 = if bright then WHITE else Cartoon.MUTED
	put(row.rank, 3, 1, 20, h - 5)
	put(row.avatar, 26, 2, face, face)
	put(row.crown, 26 + face / 2, 4, face * 0.6, face * 0.6)
	row.crown.Visible = medal == 1
	if row.stars then
		row.stars:Destroy()
		row.stars = nil
	end
	if medal == 1 then
		local stars = box(row.frame, "Stars", 2)
		stars.BackgroundTransparency = 1
		stars.Size = UDim2.fromScale(1, 1)
		Sparkles.twinkle(stars, STARS, { WHITE, GLEAM }, 1)
		row.stars = stars
	end
	row.name.TextSize = if rank == 1 then 16 else 14
	put(row.name, 32 + face, 0, PLATE - SCORE - face - 38, h - 3)
	put(row.score, PLATE - SCORE - 3, 2, SCORE, h - 6)
	row.outline.Color = Cartoon.INK
	if row.arrow then
		row.arrow.Visible = rank <= TOP -- plus loin, ma ligne est à part : elle se voit déjà
	end
	row.shine.Offset = Vector2.new(-1, 0)
end

local function refresh(panel: Panel)
	local phase = ReplicatedStorage:GetAttribute("Phase")
	local visible = typeof(phase) == "string" and RUNNING[phase] == true
	if panel.gui.Enabled ~= visible then
		panel.gui.Enabled = visible
		StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, not visible)
	end
	if not visible then
		return
	end
	-- Téléphone : même seuil que Controllers/HUD. Relu à chaque fois : au démarrage, la caméra n'a pas encore sa taille.
	local phone = workspace.CurrentCamera.ViewportSize.Y < 500
	panel.scale.Scale = if phone then PHONE_SCALE else 1
	local training = ReplicatedStorage:GetAttribute("Training") == true
	local top = if training then UNDER_HUB elseif me:GetAttribute("Alive") == true then MARGIN else UNDER_REPLAY
	panel.frame.Position = UDim2.new(1, -MARGIN, 0, top)

	local combos: { [number]: number } = {}
	local players: { [number]: Player } = {}
	local count = 0
	for _, player in Players:GetPlayers() do
		if player:GetAttribute("Alive") == true then
			local combo = player:GetAttribute("Combo")
			combos[player.UserId] = if typeof(combo) == "number" then combo else 0
			players[player.UserId] = player
			count += 1
		end
	end

	local shown: { [number]: true } = {}
	local bottom, first = HEAD, false
	for i, entry in Leaderboard.live(combos, me.UserId, TOP) do
		local userId, rank = entry.userId, entry.rank
		local value = combos[userId]
		shown[userId] = true
		local y = bottom + (if i > TOP then GAP else 0)
		bottom = y + (if rank == 1 then FIRST else ROW)
		local row = rows[userId]
		if not row then
			row = makeRow(panel.frame, players[userId], y)
			rows[userId] = row
		elseif row.y ~= y then
			row.y = y
			TweenService:Create(row.frame, BOUNCE, { Position = UDim2.fromOffset(WIDTH / 2, y) }):Play()
		end
		local level = players[userId]:GetAttribute("Level")
		local border =
			Level.border(players[userId]:GetAttribute("AvatarBorder"), if typeof(level) == "number" then level else 1)
		AvatarFrame.mini(row.avatar, userId, border, true)
		local medal = if value > 0 and METALS[rank] then rank else 0
		if row.place ~= rank or row.medal ~= medal then
			local gained = medal > 0 and (row.medal == 0 or medal < row.medal)
			dress(row, rank, medal)
			if gained then
				pop(row.scale, 1.12)
				if row.mine and count > 1 then -- pas de fête quand je joue seul
					Sparkles.burst(row.frame, Vector2.new(0.2, 0.5), Cartoon.YELLOW, 6)
				end
			end
		end
		if row.value ~= value then
			if value > row.value and medal > 0 then
				pop(row.comboScale, 1.3)
			end
			row.value = value
			row.combo.Text = string.format(Texts.ComboMultiplier, value)
			local text, flames = Combo.colors(value)
			row.paint.Color = text
			row.fireTint.Color = flames
		end
		row.fire.Visible = medal == 1 or (medal > 0 and value >= HOT)
		first = first or (row.mine and medal == 1 and count > 1)
	end
	for userId, row in rows do -- éliminé, parti ou sorti du top
		if not shown[userId] then
			row.frame:Destroy()
			rows[userId] = nil
		end
	end
	panel.frame.Visible = next(shown) ~= nil
	panel.frame.Size = UDim2.fromOffset(WIDTH, bottom + MARGIN)
	if panel.first ~= first then
		panel.first = first
		panel.title.Text = if first then Texts.TopCombosFirst else Texts.TopCombos
		pop(panel.titleScale, 1.25)
		panel.outline.Color = Cartoon.INK -- premier : or qui bat (animate)
	end
end

-- Le reflet bouge à chaque image, le reste à la cadence des flammes.
local shownStep = -1
local function animate(panel: Panel)
	if not panel.gui.Enabled then
		return
	end
	local now = os.clock()
	local step = math.floor(now * XPBar.FIRE_RATE)
	local tick = step ~= shownStep
	shownStep = step
	local beat = 0.5 + 0.5 * math.sin(now * 4)
	for _, row in rows do
		if row.arrow then
			row.arrow.Position = UDim2.new(0, -8 + 3 * beat, 0.5, 0)
		end
		if row.medal == 0 then
			continue
		end
		-- Le reflet descend de ligne en ligne.
		row.shine.Offset = Vector2.new(-1 + 2 * math.min(1, (now - row.medal * 0.25) % 4 / 0.9), 0)
		if not tick then
			continue
		end
		if row.fire.Visible then
			XPBar.fireStep(row.fire, step + row.medal * 5)
			-- Les flammes grandissent avec le combo.
			row.fire.Size = UDim2.fromScale(1, 1.05 + 0.5 * math.min(row.value / 100, 1))
		end
		if row.medal == 1 then
			row.crown.Rotation = -14 + 6 * math.sin(now * 2.2)
		end
		if row.mine then
			row.outline.Color = Cartoon.GREEN[1]:Lerp(WHITE, 0.6 * beat)
		end
	end
	if tick and panel.first then
		panel.outline.Color = Cartoon.YELLOW[2]:Lerp(GLEAM, beat)
	end
end

function TopCombos.start()
	local panel = build()
	panel.gui.Parent = me:WaitForChild("PlayerGui")
	RunService.Heartbeat:Connect(function()
		animate(panel)
	end)
	while true do
		refresh(panel)
		task.wait(REFRESH)
	end
end

return TopCombos
