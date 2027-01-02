--!strict
-- Récap d'une Coupe en style cartoon, partagé par Controllers/Recap (partie, attribut RunStats) et Controllers/HubRecap
-- (hub, attribut LastRun) : même forme de JSON, PlayerDataRules.Run (Systems/RunStats). Une bibliothèque : ni init ni start.
-- - RunSummary.window(gui, title, pair) : fenêtre cartoon (bandeau de titre de la couleur `pair`) ; rend le panneau,
--   la zone de contenu (UIListLayout) et l'UIScale du « pop » d'ouverture.
-- - RunSummary.grid(parent, run, order, height) : lignes de statistiques en 2 colonnes. Chaque ligne qui atteint un
--   palier (Config.Recap.Tiers) porte son étiquette BRONZE, ARGENT, OR, AURA ou MYTHIQUE et s'anime de plus en plus
--   fort ; les lignes apparaissent l'une après l'autre.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Cartoon = require(script.Parent.Cartoon)
local Almost = require(game:GetService("ReplicatedStorage").Shared.Util.Almost)
local Config = require(ReplicatedStorage.Shared.Config)
local RecapTiers = require(ReplicatedStorage.Shared.Util.RecapTiers)
local Texts = require(ReplicatedStorage.Shared.Texts)

local RunSummary = {}

-- Nombre entier positif ou nul lu dans le JSON (0 si absent ou absurde).
function RunSummary.count(value: any): number
	if typeof(value) ~= "number" or value ~= value or value < 0 or value > 1e12 then
		return 0
	end
	return math.floor(value)
end

local count = RunSummary.count

-- Couleurs des paliers (comme les médaillons de succès) ; le Mythique est arc-en-ciel. Aussi pour le score en direct (HUD).
RunSummary.TIER_PAIRS = {
	{ Color3.fromHex("f0a868"), Color3.fromHex("a8572a") },
	{ Color3.fromHex("ffffff"), Color3.fromHex("9aa3b8") },
	{ Color3.fromHex("fff38a"), Color3.fromHex("ffa51f") },
	Cartoon.VIOLET,
	Cartoon.WHITE,
} :: { Cartoon.Pair }
RunSummary.RAINBOW = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromHex("ff5a5a")),
	ColorSequenceKeypoint.new(0.17, Color3.fromHex("ffa51f")),
	ColorSequenceKeypoint.new(0.33, Color3.fromHex("ffe14d")),
	ColorSequenceKeypoint.new(0.5, Color3.fromHex("5ee35a")),
	ColorSequenceKeypoint.new(0.67, Color3.fromHex("4fc3ff")),
	ColorSequenceKeypoint.new(0.83, Color3.fromHex("b77bff")),
	ColorSequenceKeypoint.new(1, Color3.fromHex("ff5a5a")),
})

type Cell = { text: string, stat: string, value: number, lower: boolean?, rated: boolean? }

-- Lignes, dans l'ordre d'affichage, avec la statistique qui sert à leur palier.
local function cells(run: any): { Cell }
	local stats = if typeof(run.Stats) == "table" then run.Stats else {}
	local time = count(stats.Time)
	local arena = count(run.Arena)
	local theme = Config.Arena.Order[arena]
	local wave = count(run.Wave)
	return {
		{
			text = string.format(Texts.RecapTime, string.format("%d:%02d", time // 60, time % 60)),
			stat = "Time",
			value = time,
		},
		{ text = string.format(Texts.RecapWave, wave), stat = "Wave", value = wave },
		{
			text = string.format(Texts.HubRecapArena, theme and Texts.ArenaNames[theme] or "?"),
			stat = "Arena",
			value = arena + (if run.Won == true then 1 else 0), -- 6 = Coupe gagnée
		},
		{ text = string.format(Texts.HubRecapScore, count(run.Score)), stat = "Score", value = count(run.Score) },
		{ text = string.format(Texts.HubRecapXP, count(run.XP)), stat = "XP", value = count(run.XP) },
		{ text = string.format(Texts.RecapCoins, count(run.Coins)), stat = "Coins", value = count(run.Coins) },
		{
			text = string.format(Texts.RecapBestCombo, count(stats.BestCombo)),
			stat = "BestCombo",
			value = count(stats.BestCombo),
		},
		{ text = string.format(Texts.RecapGrazes, count(stats.Grazes)), stat = "Grazes", value = count(stats.Grazes) },
		{
			text = string.format(Texts.RecapFigures, count(stats.Figures)),
			stat = "Figures",
			value = count(stats.Figures),
		},
		{ text = string.format(Texts.RecapDashes, count(stats.Dashes)), stat = "Dashes", value = count(stats.Dashes) },
		{ text = string.format(Texts.RecapJumps, count(stats.Jumps)), stat = "Jumps", value = count(stats.Jumps) },
		{
			text = string.format(Texts.RecapHits, count(stats.Hits)),
			stat = "Hits",
			value = count(stats.Hits),
			lower = true,
			rated = run.Won == true, -- éliminé = au moins 3 touches : pas de médaille pour être mort vite
		},
		{ text = string.format(Texts.RecapCards, count(stats.Cards)), stat = "Cards", value = count(stats.Cards) },
	}
end

-- Fenêtre cartoon : bandeau de titre en haut, contenu en liste dessous.
function RunSummary.window(gui: ScreenGui, title: string, pair: Cartoon.Pair): (Frame, Frame, UIScale)
	local panel = Instance.new("Frame")
	panel.Name = "Panel"
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.5)
	-- Téléphone couché : peu de hauteur mais beaucoup de largeur, la fenêtre s'élargit pour garder les lignes lisibles.
	local compact = workspace.CurrentCamera.ViewportSize.Y < 500
	panel.Size = if compact then UDim2.fromScale(0.9, 0.94) else UDim2.fromScale(0.72, 0.9)
	panel.BorderSizePixel = 0
	panel.Parent = gui
	Cartoon.paint(panel, Cartoon.WINDOW)
	Cartoon.corner(panel, UDim.new(0.05, 0))
	Cartoon.outline(panel, 4)
	local ratio = Instance.new("UIAspectRatioConstraint")
	ratio.AspectRatio = if compact then 1.75 else 1.35 -- dans la taille du panneau : tient toujours dans l'écran
	ratio.Parent = panel
	local scale = Instance.new("UIScale")
	scale.Scale = 0.5
	scale.Parent = panel

	local header = Instance.new("Frame")
	header.Name = "Header"
	header.BorderSizePixel = 0
	header.Size = UDim2.fromScale(1, 0.13)
	header.Parent = panel
	Cartoon.paint(header, pair)
	Cartoon.corner(header, UDim.new(0.35, 0))
	local square = Instance.new("Frame") -- bas du bandeau droit, contre le contenu
	square.BorderSizePixel = 0
	square.Position = UDim2.fromScale(0, 0.5)
	square.Size = UDim2.fromScale(1, 0.5)
	square.Parent = header
	Cartoon.paint(square, { pair[1]:Lerp(pair[2], 0.5), pair[2] })
	local edge = Instance.new("Frame")
	edge.BorderSizePixel = 0
	edge.BackgroundColor3 = Cartoon.INK
	edge.AnchorPoint = Vector2.new(0, 1)
	edge.Position = UDim2.fromScale(0, 1)
	edge.Size = UDim2.new(1, 0, 0, 3)
	edge.Parent = header
	local titleLabel = Cartoon.label(header, "Title", Cartoon.upper(title), 46, nil, 3)
	titleLabel.AnchorPoint = Vector2.new(0.5, 0.5)
	titleLabel.Position = UDim2.fromScale(0.5, 0.48)
	titleLabel.Size = UDim2.fromScale(0.9, 0.7)
	titleLabel.Rotation = -2

	local content = Instance.new("Frame")
	content.Name = "Content"
	content.BackgroundTransparency = 1
	content.Position = UDim2.fromScale(0, 0.15)
	content.Size = UDim2.fromScale(1, 0.83)
	content.Parent = panel
	local layout = Instance.new("UIListLayout")
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0.012, 0)
	layout.Parent = content
	return panel, content, scale
end

-- Nouveautés de la Coupe (record, arène), en gros texte jaune, rangées `order` et suivantes du contenu.
-- `left` : écrites à gauche, quand la droite est prise (bulle des Tribunes, Controllers/Recap).
function RunSummary.news(content: Instance, run: any, order: number, left: boolean?): number
	local lines = {}
	if run.NewRecord == true then
		table.insert(lines, Texts.HubRecapNewRecord)
	end
	if run.NewArena == true then
		table.insert(lines, Texts.HubRecapNewArena)
	end
	local best = game:GetService("Players").LocalPlayer:GetAttribute("BestWave")
	local wave, won = run.Wave, run.Won == true
	local goal: TextLabel? = nil
	if typeof(wave) == "number" then
		local kind, gap = Almost.goal(wave, won, if typeof(best) == "number" and run.NewRecord ~= true then best else 0)
		if kind then
			local text = string.format((Texts.Almost :: any)[kind], gap)
			local l = Cartoon.label(content, "Goal", Cartoon.upper(text), 26, Cartoon.GREEN[1], 2.5)
			l.LayoutOrder = order + #lines
			l.Size = UDim2.fromScale(0.9, 0.045)
			goal = l
		end
	end
	if goal then
		if left then -- la bulle des Tribunes occupe la moitié droite
			goal.TextXAlignment = Enum.TextXAlignment.Left
			local padding = Instance.new("UIPadding")
			padding.PaddingRight = UDim.new(0.45, 0)
			padding.Parent = goal
		end
		-- Bat doucement : c'est la raison de rejouer.
		local scale = Instance.new("UIScale")
		scale.Parent = goal
		local beat = TweenInfo.new(0.7, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true)
		local tween = game:GetService("TweenService"):Create(scale, beat, { Scale = 1.06 })
		tween:Play()
		goal.Destroying:Connect(function()
			tween:Cancel()
		end)
	end
	for index, line in lines do
		local l = Cartoon.label(content, "News", Cartoon.upper(line), 30, Cartoon.YELLOW[1], 2.5)
		l.LayoutOrder = order + index - 1
		l.Size = UDim2.fromScale(0.9, 0.05)
		if left then
			l.TextXAlignment = Enum.TextXAlignment.Left
		end
	end
	return #lines + (if goal then 1 else 0)
end

-- Bande claire qui traverse la ligne (même forme arrondie, seul son dégradé bouge).
local function shine(row: Frame, seconds: number, loop: (Instance, number, { [string]: any }, boolean?, number?) -> ())
	local band = Instance.new("Frame")
	band.Name = "Shine"
	band.BackgroundColor3 = Color3.new(1, 1, 1)
	band.BorderSizePixel = 0
	band.Size = UDim2.fromScale(1, 1)
	band.Parent = row
	Cartoon.corner(band, UDim.new(0.3, 0))
	local g = Instance.new("UIGradient")
	g.Rotation = 20
	g.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.44, 1),
		NumberSequenceKeypoint.new(0.5, 0.55),
		NumberSequenceKeypoint.new(0.56, 1),
		NumberSequenceKeypoint.new(1, 1),
	})
	g.Offset = Vector2.new(-1, 0)
	g.Parent = band
	loop(g, seconds, { Offset = Vector2.new(1, 0) }, false, 1.2)
end

-- Grille posée dans `parent` (rangée `order` d'un UIListLayout), hauteur `height` en part du parent.
function RunSummary.grid(parent: Instance, run: any, order: number, height: number): Frame
	local frame = Instance.new("Frame")
	frame.Name = "Stats"
	frame.LayoutOrder = order
	frame.BackgroundTransparency = 1
	frame.Size = UDim2.fromScale(0.94, height)
	frame.Parent = parent

	local thin = if workspace.CurrentCamera.ViewportSize.Y < 500 then 0.5 else 1 -- téléphone : lignes serrées
	local list = cells(run)
	local rows = math.ceil(#list / 2)
	local layout = Instance.new("UIGridLayout")
	-- Écart assez grand pour que les contours épais et les étiquettes penchées ne se chevauchent pas.
	layout.CellPadding = UDim2.fromScale(0.03, 0.24 / rows)
	layout.CellSize = UDim2.fromScale(0.485, 0.76 / rows)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = frame

	local tweens: { Tween } = {}
	local function play(target: Instance, info: TweenInfo, goal: { [string]: any })
		local tween = TweenService:Create(target, info, goal)
		tween:Play()
		table.insert(tweens, tween)
	end
	local function loop(target: Instance, seconds: number, goal: { [string]: any }, reverses: boolean?, delay: number?)
		local style = if reverses then Enum.EasingStyle.Sine else Enum.EasingStyle.Linear
		play(target, TweenInfo.new(seconds, style, Enum.EasingDirection.InOut, -1, reverses or false, delay or 0), goal)
	end

	for index, cell in list do
		local tier = if cell.rated == false
			then 0
			else RecapTiers.of(Config.Recap.Tiers[cell.stat], cell.value, cell.lower)
		local row = Instance.new("Frame")
		row.Name = cell.stat
		row.LayoutOrder = index
		row.BorderSizePixel = 0
		row.Parent = frame
		Cartoon.paint(row, if tier == 4 then { Color3.fromHex("5a2fa8"), Color3.fromHex("3a1d78") } else Cartoon.ROW)
		Cartoon.corner(row, UDim.new(0.3, 0))
		local stroke = Cartoon.outline(
			row,
			(if tier > 0 then 3 else 2) * thin,
			if tier > 0 then RunSummary.TIER_PAIRS[tier][2] else nil
		)
		local text = Cartoon.label(row, "Text", cell.text, 24, nil, 1.5)
		text.TextXAlignment = Enum.TextXAlignment.Left
		text.Position = UDim2.fromScale(0.05, 0.18)
		text.Size = UDim2.fromScale(if tier > 0 then 0.6 else 0.9, 0.64)
		text.ZIndex = 2 -- au-dessus du reflet

		-- Apparition l'une après l'autre.
		local pop = Instance.new("UIScale")
		pop.Scale = 0
		pop.Parent = row
		local start = 0.25 + index * 0.07
		play(pop, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out, 0, false, start), { Scale = 1 })

		if tier > 0 then
			local chip = Instance.new("Frame")
			chip.Name = "Tier"
			chip.AnchorPoint = Vector2.new(1, 0.5)
			chip.Position = UDim2.fromScale(0.97, 0.5)
			chip.Size = UDim2.fromScale(0.32, 0.62)
			chip.Rotation = -4
			chip.BorderSizePixel = 0
			chip.ZIndex = 3
			chip.Parent = row
			Cartoon.corner(chip, UDim.new(0.4, 0))
			Cartoon.outline(chip, 2 * thin)
			local name = Cartoon.label(chip, "Text", Texts.RecapTiers[tier], 18, nil, 1.5)
			name.AnchorPoint = Vector2.new(0.5, 0.5)
			name.Position = UDim2.fromScale(0.5, 0.5)
			name.Size = UDim2.fromScale(0.86, 0.7)
			name.ZIndex = 4
			if tier == 5 then
				chip.BackgroundColor3 = Color3.new(1, 1, 1)
				local rainbow = Instance.new("UIGradient")
				rainbow.Color = RunSummary.RAINBOW
				rainbow.Parent = chip
				loop(rainbow, 2.5, { Rotation = 360 })
				local ring = Instance.new("UIGradient") -- contour arc-en-ciel qui tourne
				ring.Color = RunSummary.RAINBOW
				ring.Parent = stroke
				stroke.Color = Color3.new(1, 1, 1)
				stroke.Thickness = 4 * thin
				loop(ring, 2.5, { Rotation = 360 })
			else
				Cartoon.paint(chip, RunSummary.TIER_PAIRS[tier], true)
				if tier <= 2 then
					name.TextColor3 = Cartoon.WINDOW[1]
					local s = name:FindFirstChildOfClass("UIStroke")
					if s then
						s.Enabled = false
					end
				end
			end
			-- L'étiquette tombe après la ligne, avec plus de rebond pour les paliers hauts.
			local chipPop = Instance.new("UIScale")
			chipPop.Scale = 0
			chipPop.Parent = chip
			play(
				chipPop,
				TweenInfo.new(
					0.35,
					Enum.EasingStyle.Back,
					Enum.EasingDirection.Out,
					0,
					false,
					start + 0.5 + tier * 0.05
				),
				{ Scale = 1 }
			)
			shine(row, ({ 4, 3, 2.2, 1.8, 1.4 })[tier], loop)
			-- Or et plus : l'étiquette bat doucement ; Aura : le contour pulse. Lancés après l'apparition (un délai
			-- dans le TweenInfo se rejouerait à chaque tour).
			task.delay(start + 0.9, function()
				if frame.Parent == nil then
					return -- récap déjà fermé
				end
				if tier >= 3 then
					loop(chip, 0.6, { Rotation = 4 }, true)
				end
				if tier == 4 then
					loop(stroke, 0.7, { Thickness = 5 * thin }, true)
				end
			end)
		end
	end

	frame.Destroying:Connect(function()
		for _, tween in tweens do
			tween:Cancel()
		end
	end)
	return frame
end

return RunSummary
