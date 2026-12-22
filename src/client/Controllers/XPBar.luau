--!strict
-- Hub : niveau et barre d'XP, en bas au centre de l'écran (sous le personnage), style cartoon.
-- Attribut XP du joueur (Systems/PlayerData), courbe dans Util/Level. La bordure du niveau et de la barre change de
-- rang tous les 10 niveaux jusqu'à 100, puis tous les 50 jusqu'à 500 (Level.rank) : nouvelle couleur à chaque rang,
-- et de plus en plus d'ornements (gemmes, reflet, pointes, étincelles, couronne, pointes qui tournent, arc-en-ciel).
-- XPBar.build(parent, level) fabrique la barre d'un niveau ; ses animations s'arrêtent quand elle est détruite.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Cartoon = require(script.Parent.Cartoon)
local Level = require(ReplicatedStorage.Shared.Util.Level)
local Texts = require(ReplicatedStorage.Shared.Texts)

local XPBar = { Place = "Hub" } -- hub seulement (Shared/Bootstrap)

local function pair(light: string, dark: string): Cartoon.Pair
	return { Color3.fromHex(light), Color3.fromHex(dark) }
end

-- Bordure de chaque rang, dans l'ordre (rang 0 en premier).
local RIMS: { Cartoon.Pair } = {
	pair("a9a3c9", "6b6490"), -- niveaux 1 à 9 : pierre
	pair("f0a868", "a8572a"), -- 10 : bronze
	pair("ffffff", "9aa3b8"), -- 20 : argent
	pair("ffe14d", "ffa51f"), -- 30 : or
	pair("7dffa8", "14a35a"), -- 40 : émeraude
	pair("7cc4ff", "2156e0"), -- 50 : saphir
	pair("d49bff", "7a2fe0"), -- 60 : améthyste
	pair("ff8a8a", "d3142f"), -- 70 : rubis
	pair("b8fff6", "17b6c4"), -- 80 : diamant
	pair("ffb3e6", "f03c9c"), -- 90 : quartz rose
	pair("fff7c2", "ff8a00"), -- 100 : or royal
	pair("eafcff", "5aa9ff"), -- 150 : glace
	pair("e4ff5c", "4fb800"), -- 200 : toxique
	pair("ffd23d", "ff3b14"), -- 250 : flamme
	pair("7df9ff", "8a2cff"), -- 300 : foudre
	pair("ff7ad9", "3a5bff"), -- 350 : néon
	pair("ffd86b", "3a2408"), -- 400 : or noir
	pair("d08bff", "1c0640"), -- 450 : cosmos
	pair("ffffff", "ffffff"), -- 500 : arc-en-ciel (RAINBOW)
}
local MAX_RANK = #RIMS - 1

local RAINBOW = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromHex("ff5a5a")),
	ColorSequenceKeypoint.new(0.2, Color3.fromHex("ffe14d")),
	ColorSequenceKeypoint.new(0.4, Color3.fromHex("5ee35a")),
	ColorSequenceKeypoint.new(0.6, Color3.fromHex("4fc3ff")),
	ColorSequenceKeypoint.new(0.8, Color3.fromHex("b77bff")),
	ColorSequenceKeypoint.new(1, Color3.fromHex("ff5a5a")),
})

local HEIGHT = 56 -- px : côté du médaillon
local BAR = 28 -- px : hauteur de la barre, bordure comprise

local function frame(parent: Instance, name: string, position: UDim2, size: UDim2, zindex: number): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Position = position
	f.Size = size
	f.ZIndex = zindex
	f.BorderSizePixel = 0
	f.BackgroundColor3 = Color3.new(1, 1, 1)
	f.Parent = parent
	return f
end

-- 12500 → « 12 500 ».
local function spaced(value: number): string
	local text = tostring(math.floor(value)):reverse():gsub("(%d%d%d)", "%1 "):reverse()
	return (text:gsub("^ ", ""))
end

function XPBar.build(parent: Instance, level: number): Frame
	local rank = Level.rank(level)
	local rim = RIMS[rank + 1]
	local rainbow = rank == MAX_RANK
	local tweens: { Tween } = {}
	local function loop(target: Instance, seconds: number, goal: { [string]: any }, reverses: boolean, delay: number?)
		local style = if reverses then Enum.EasingStyle.Sine else Enum.EasingStyle.Linear
		local info = TweenInfo.new(seconds, style, Enum.EasingDirection.InOut, -1, reverses, delay or 0)
		local tween = TweenService:Create(target, info, goal)
		tween:Play()
		table.insert(tweens, tween)
	end
	local function paintRim(f: GuiObject)
		local paint = Cartoon.paint(f, rim, true)
		if rainbow and f.Name ~= "Border" then
			paint.Color = RAINBOW
			loop(paint, 3, { Rotation = 450 }, false)
		end
	end

	local holder = Instance.new("Frame")
	holder.Name = "Bar"
	holder.AnchorPoint = Vector2.new(0.5, 1)
	holder.Position = UDim2.new(0.5, 0, 1, -16)
	holder.Size = UDim2.new(0.36, 0, 0, HEIGHT)
	holder.BackgroundTransparency = 1
	holder.Parent = parent
	local limit = Instance.new("UISizeConstraint")
	limit.MinSize = Vector2.new(240, HEIGHT)
	limit.MaxSize = Vector2.new(480, HEIGHT)
	limit.Parent = holder

	-- Barre : bordure du rang (plus épaisse avec le rang), fond sombre, remplissage jaune.
	local border = frame(
		holder,
		"Border",
		UDim2.new(0.5, HEIGHT / 4, 0.5, 0),
		UDim2.new(1, -HEIGHT / 2, 0, BAR + math.min(rank, 10) * 0.6),
		2
	)
	Cartoon.corner(border, UDim.new(0.4, 0))
	Cartoon.outline(border, 3)
	paintRim(border)
	if rainbow then -- barre très large : l'arc-en-ciel reste couché et glisse (en tournant, il serait presque tout rouge)
		local paint = Cartoon.paint(border, rim)
		paint.Color = RAINBOW
		paint.Rotation = 0
		paint.Offset = Vector2.new(-0.25, 0)
		loop(paint, 2, { Offset = Vector2.new(0.25, 0) }, true)
	end
	local track =
		frame(border, "Track", UDim2.fromScale(0.5, 0.5), UDim2.new(1, -10, 1, -10 - math.min(rank, 10) * 0.6), 3)
	track.ClipsDescendants = true
	Cartoon.corner(track, UDim.new(0.4, 0))
	Cartoon.outline(track, 2)
	Cartoon.paint(track, Cartoon.WINDOW)
	local fill = frame(track, "Fill", UDim2.fromScale(0, 0.5), UDim2.fromScale(0, 1), 3)
	fill.AnchorPoint = Vector2.new(0, 0.5)
	Cartoon.corner(fill, UDim.new(0.4, 0))
	Cartoon.paint(fill, Cartoon.YELLOW, true)
	local text = Cartoon.label(track, "XP", "", 15, nil, 2)
	text.AnchorPoint = Vector2.new(0.5, 0.5)
	text.Position = UDim2.new(0.5, HEIGHT / 6, 0.5, 0)
	text.Size = UDim2.fromScale(0.8, 0.95)
	text.ZIndex = 5

	-- Reflet qui traverse la barre (dès l'argent), plus rapide avec le rang.
	if rank >= 2 then
		local shine = frame(track, "Shine", UDim2.fromScale(0.5, 0.5), UDim2.fromScale(1, 1), 4)
		local band = Instance.new("UIGradient")
		band.Rotation = 20
		band.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.45, 1),
			NumberSequenceKeypoint.new(0.5, 0.45),
			NumberSequenceKeypoint.new(0.55, 1),
			NumberSequenceKeypoint.new(1, 1),
		})
		band.Offset = Vector2.new(-1, 0)
		band.Parent = shine
		loop(band, 3 - rank * 0.08, { Offset = Vector2.new(1, 0) }, false, 1)
	end

	-- Gemmes posées sur le bord du bas de la barre : une de plus tous les deux rangs.
	local gems = math.min(math.ceil(rank / 2), 7)
	for i = 1, gems do
		local gem = frame(border, "Gem", UDim2.fromScale(0.12 + 0.8 * i / (gems + 1), 1), UDim2.fromOffset(9, 9), 6)
		gem.Rotation = 45
		Cartoon.outline(gem, 2)
		paintRim(gem)
	end

	-- Médaillon du niveau, à gauche, posé sur la barre. Derrière : des carrés tournés font une étoile à 4, 8 puis 12
	-- pointes ; elle tourne à partir du niveau 200.
	local medal =
		frame(holder, "Medal", UDim2.new(0, HEIGHT / 2, 0.5, 0), UDim2.fromOffset(HEIGHT - 10, HEIGHT - 10), 8)
	medal.BackgroundTransparency = 1
	local squares = if rank >= 10 then 3 elseif rank >= 6 then 2 elseif rank >= 3 then 1 else 0
	if squares > 0 then
		local star = frame(medal, "Star", UDim2.fromScale(0.5, 0.5), UDim2.fromScale(0.92, 0.92), 8)
		star.BackgroundTransparency = 1
		for i = 1, squares do
			local square = frame(star, "Square", UDim2.fromScale(0.5, 0.5), UDim2.fromScale(1, 1), 8)
			square.Rotation = 45 + (i - 1) * 90 / squares
			Cartoon.corner(square, UDim.new(0.12, 0))
			Cartoon.outline(square, 2.5)
			paintRim(square)
		end
		if rank >= 12 then
			loop(star, 12 - (rank - 12), { Rotation = 360 }, false)
		end
	end
	local ring = frame(medal, "Ring", UDim2.fromScale(0.5, 0.5), UDim2.fromScale(1, 1), 9)
	Cartoon.corner(ring, UDim.new(0.5, 0))
	Cartoon.outline(ring, 3)
	paintRim(ring)
	local core = frame(ring, "Core", UDim2.fromScale(0.5, 0.5), UDim2.fromScale(0.76, 0.76), 10)
	Cartoon.corner(core, UDim.new(0.5, 0))
	Cartoon.outline(core, 2)
	Cartoon.paint(core, Cartoon.ROW)
	local number = Cartoon.label(core, "Level", tostring(level), 24, nil, 2)
	number.AnchorPoint = Vector2.new(0.5, 0.5)
	number.Position = UDim2.fromScale(0.5, 0.5)
	number.Size = UDim2.fromScale(0.9, 0.7)
	number.ZIndex = 11

	-- Étincelles autour du médaillon et au bout de la barre (dès le niveau 50).
	local spots = {
		UDim2.fromOffset(2, 6),
		UDim2.new(1, -4, 0, 8),
		UDim2.fromOffset(HEIGHT, 4),
		UDim2.new(1, -30, 1, -6),
		UDim2.new(0, 4, 1, -4),
	}
	for i = 1, math.clamp((rank - 3) // 2, 0, #spots) do
		local spark = Cartoon.label(holder, "Spark", "✦", 20, rim[1], 0)
		spark.AnchorPoint = Vector2.new(0.5, 0.5)
		spark.Position = spots[i]
		spark.Size = UDim2.fromOffset(16, 16)
		spark.TextTransparency = 1
		spark.ZIndex = 12
		loop(spark, 0.7, { TextTransparency = 0, Rotation = 45 }, true, 0.3 * i)
	end

	-- Niveau 100 et plus : couronne.
	if rank >= 10 then
		local crown = Cartoon.label(holder, "Crown", "👑", 26, nil, 0)
		crown.AnchorPoint = Vector2.new(0.5, 1)
		crown.Position = UDim2.fromOffset(HEIGHT / 2, 8)
		crown.Size = UDim2.fromOffset(24, 24)
		crown.ZIndex = 13
		loop(crown, 0.9, { Position = UDim2.fromOffset(HEIGHT / 2, 5) }, true)
	end

	holder.Destroying:Connect(function()
		for _, tween in tweens do
			tween:Cancel()
		end
	end)
	return holder
end

function XPBar.start()
	local player = Players.LocalPlayer
	local gui = Instance.new("ScreenGui")
	gui.Name = "XPBar"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 5 -- sous les menus et les récaps
	gui.Parent = player:WaitForChild("PlayerGui")

	local bar: Frame? = nil
	local shown = 0 -- niveau affiché
	local function refresh()
		local xp = player:GetAttribute("XP")
		if typeof(xp) ~= "number" then
			return -- sauvegarde pas encore chargée
		end
		local level = Level.of(xp)
		if not bar or level ~= shown then
			local climbed = shown > 0 and level > shown
			if bar then
				bar:Destroy()
			end
			local built = XPBar.build(gui, level)
			bar, shown = built, level
			if climbed then
				local scale = Instance.new("UIScale")
				scale.Scale = 1.25
				scale.Parent = built
				TweenService
					:Create(scale, TweenInfo.new(0.5, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 })
					:Play()
			end
		end
		local track = (bar :: Frame):FindFirstChild("Track", true) :: Instance
		local from = Level.xpAt(level)
		local text = track:FindFirstChild("XP") :: TextLabel
		text.Text = if Level.progress(xp) >= 1
			then Texts.LevelMax
			else string.format(Texts.LevelXP, spaced(xp - from), spaced(Level.xpAt(level + 1) - from))
		TweenService:Create(
			track:FindFirstChild("Fill") :: Frame,
			TweenInfo.new(0.8, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{ Size = UDim2.fromScale(Level.progress(xp), 1) }
		):Play()
	end
	player:GetAttributeChangedSignal("XP"):Connect(refresh)
	refresh()
end

return XPBar
