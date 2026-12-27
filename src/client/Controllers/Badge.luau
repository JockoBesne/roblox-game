--!strict
-- Médaillon de succès animé, style cartoon (aperçu apercu-badges du 20/12/2026). Plus le succès est dur, plus il bouge :
-- - Bronze : reflet lent. Argent : reflet plus rapide. Or : reflet et étincelles.
-- - Aura (les plus durs) : anneau arc-en-ciel qui tourne, rayons, étincelles, médaillon qui flotte.
-- - Caché : sombre, « ? » tant qu'il n'est pas obtenu, reflet violet.
-- - Pas encore obtenu : gris, sans animation, cadenas.
-- Badge.new(parent, achievement, unlocked, secret, still?) : un cadre carré (taille au choix de l'appelant) ; ses
-- animations s'arrêtent quand il est détruit ; still : aucune animation (longues listes). Pas de init/start : une boîte à outils pour les écrans (AchievementsMenu).
-- Pictogrammes : emoji provisoires, à remplacer par les icônes de la planche (#155).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local AchievementList = require(ReplicatedStorage.Shared.Achievements)
local Cartoon = require(script.Parent.Cartoon)

local Badge = {}

type Look = { ring: Cartoon.Pair, core: Cartoon.Pair, shine: number?, sparks: number?, mythic: boolean? }

local LOOKS: { [AchievementList.Tier]: Look } = {
	Bronze = {
		ring = { Color3.fromHex("f0a868"), Color3.fromHex("a8572a") },
		core = { Color3.fromHex("c97a45"), Color3.fromHex("7a3d1c") },
		shine = 4,
	},
	Silver = {
		ring = { Color3.fromHex("ffffff"), Color3.fromHex("9aa3b8") },
		core = { Color3.fromHex("cfd6e6"), Color3.fromHex("6f7891") },
		shine = 3,
	},
	Gold = {
		ring = { Color3.fromHex("fff38a"), Color3.fromHex("ffa51f") },
		core = { Color3.fromHex("ffd23d"), Color3.fromHex("d97a0f") },
		shine = 2.4,
		sparks = 3,
	},
	Aura = {
		ring = Cartoon.VIOLET,
		core = { Color3.fromHex("3d3170"), Color3.fromHex("140c2c") },
		shine = 1.8,
		sparks = 4,
		mythic = true,
	},
	Hidden = {
		ring = { Color3.fromHex("5e5a78"), Color3.fromHex("2a2444") },
		core = { Color3.fromHex("2a2444"), Color3.fromHex("120d24") },
		shine = 3.5,
	},
}
local LOCKED: Look = { ring = Cartoon.GREY, core = { Color3.fromHex("4a4470"), Color3.fromHex("2b2550") } }

Badge.LOOKS = LOOKS

Badge.TIERS = {
	Bronze = "BRONZE",
	Silver = "SILVER",
	Gold = "GOLD",
	Aura = "LEGENDARY",
	Hidden = "HIDDEN",
} :: { [AchievementList.Tier]: string }

local ICONS: { [AchievementList.Family]: string } = {
	Waves = "🌊",
	Combo = "🔥",
	Wins = "🏆",
	Cups = "🥇",
	Figures = "🤸",
	Flawless = "💎",
	Arenas = "🏟️",
	Survival = "❤️",
	Balls = "⚽",
	Cards = "🃏",
	Levels = "⭐",
	Loyalty = "🎁",
	Social = "👥",
	Hidden = "👻",
}

Badge.RAINBOW = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromHex("ff5a5a")),
	ColorSequenceKeypoint.new(0.17, Color3.fromHex("ffa51f")),
	ColorSequenceKeypoint.new(0.33, Color3.fromHex("ffe14d")),
	ColorSequenceKeypoint.new(0.5, Color3.fromHex("5ee35a")),
	ColorSequenceKeypoint.new(0.67, Color3.fromHex("4fc3ff")),
	ColorSequenceKeypoint.new(0.83, Color3.fromHex("b77bff")),
	ColorSequenceKeypoint.new(1, Color3.fromHex("ff5a5a")),
})

local function circle(parent: Instance, name: string, size: number): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Position = UDim2.fromScale(0.5, 0.5)
	f.Size = UDim2.fromScale(size, size)
	f.BorderSizePixel = 0
	f.Parent = parent
	Cartoon.corner(f, UDim.new(0.5, 0))
	return f
end

function Badge.new(
	parent: Instance,
	achievement: AchievementList.Achievement,
	unlocked: boolean,
	secret: boolean,
	still: boolean?
): Frame
	-- Trophée caché pas encore obtenu : son propre style sombre avec « ? » (pas le gris des verrouillés).
	local look = if unlocked or secret then LOOKS[achievement.tier] else LOCKED
	local tweens: { Tween } = {}
	local function loop(target: Instance, seconds: number, goal: { [string]: any }, reverses: boolean?, delay: number?)
		if still then
			return
		end
		local style = if reverses then Enum.EasingStyle.Sine else Enum.EasingStyle.Linear
		local tween = TweenService:Create(
			target,
			TweenInfo.new(seconds, style, Enum.EasingDirection.InOut, -1, reverses or false, delay or 0),
			goal
		)
		tween:Play()
		table.insert(tweens, tween)
	end

	local holder = Instance.new("Frame")
	holder.Name = achievement.id
	holder.BackgroundTransparency = 1
	holder.Parent = parent
	local ratio = Instance.new("UIAspectRatioConstraint")
	ratio.Parent = holder
	-- Corps : ce qui flotte (médaillon et pastille) ; le cadre extérieur reste placé par l'appelant.
	local body = Instance.new("Frame")
	body.Name = "Body"
	body.BackgroundTransparency = 1
	body.Size = UDim2.fromScale(1, 1)
	body.Parent = holder

	if look.mythic then
		-- Rayons derrière le médaillon : barres fines dans un cadre qui tourne.
		local rays = circle(body, "Rays", 1.45)
		rays.BackgroundTransparency = 1
		for i = 0, 8 do
			local bar = Instance.new("Frame")
			bar.AnchorPoint = Vector2.new(0.5, 0.5)
			bar.Position = UDim2.fromScale(0.5, 0.5)
			bar.Size = UDim2.fromScale(0.07, 1)
			bar.Rotation = i * 20
			bar.BorderSizePixel = 0
			bar.BackgroundColor3 = Color3.new(1, 1, 1)
			bar.Parent = rays
			local fade = Instance.new("UIGradient") -- opaque au centre, transparent aux bouts
			fade.Rotation = 90
			fade.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1),
				NumberSequenceKeypoint.new(0.3, 0.55),
				NumberSequenceKeypoint.new(0.5, 0.4),
				NumberSequenceKeypoint.new(0.7, 0.55),
				NumberSequenceKeypoint.new(1, 1),
			})
			fade.Parent = bar
		end
		loop(rays, 6, { Rotation = -360 })
	end

	local ring = circle(body, "Ring", 1)
	Cartoon.outline(ring, 4)
	if look.mythic then
		ring.BackgroundColor3 = Color3.new(1, 1, 1)
		local rainbow = Instance.new("UIGradient")
		rainbow.Color = Badge.RAINBOW
		rainbow.Parent = ring
		loop(rainbow, 2.5, { Rotation = 360 })
	else
		Cartoon.paint(ring, look.ring, true)
	end

	local core = circle(body, "Core", 0.74)
	Cartoon.paint(core, look.core)
	Cartoon.outline(core, 3)

	local icon = Cartoon.label(
		core,
		"Icon",
		if secret then "?" else ICONS[achievement.family],
		60,
		if secret then Cartoon.VIOLET[1] else nil,
		if secret then 2 else 0
	)
	icon.AnchorPoint = Vector2.new(0.5, 0.5)
	icon.Position = UDim2.fromScale(0.5, 0.5)
	icon.Size = UDim2.fromScale(0.62, 0.62)
	icon.TextTransparency = if unlocked or secret then 0 else 0.5

	-- Reflet : bande claire qui traverse le cœur (disque du même rayon, seul son dégradé bouge).
	if look.shine and not still then
		local shine = circle(core, "Shine", 1)
		shine.BackgroundColor3 = if achievement.tier == "Hidden" then Cartoon.VIOLET[1] else Color3.new(1, 1, 1)
		local band = Instance.new("UIGradient")
		band.Rotation = 25
		band.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.42, 1),
			NumberSequenceKeypoint.new(0.5, 0.35),
			NumberSequenceKeypoint.new(0.58, 1),
			NumberSequenceKeypoint.new(1, 1),
		})
		band.Offset = Vector2.new(-1, 0)
		band.Parent = shine
		loop(band, look.shine, { Offset = Vector2.new(1, 0) }, false, 0.8)
	end

	if achievement.badge then
		local pill = Instance.new("Frame")
		pill.Name = "Pill"
		pill.AnchorPoint = Vector2.new(0.5, 0.5)
		pill.Position = UDim2.fromScale(0.5, 0.94)
		pill.Size = UDim2.fromScale(0.44, 0.22)
		pill.BorderSizePixel = 0
		pill.Parent = body
		Cartoon.corner(pill, UDim.new(0.5, 0))
		Cartoon.outline(pill, 2.5)
		if look.mythic then
			pill.BackgroundColor3 = Color3.new(1, 1, 1)
			local slide = Instance.new("UIGradient")
			slide.Color = Badge.RAINBOW
			slide.Parent = pill
			loop(slide, 2.5, { Rotation = 360 }) -- comme l'anneau : un Offset répéterait la couleur du bord
		else
			Cartoon.paint(pill, Cartoon.WHITE)
		end
		local text = Cartoon.label(
			pill,
			"Text",
			achievement.badge,
			28,
			if look.mythic then nil else Cartoon.WINDOW[1],
			if look.mythic then 1.5 else 0
		)
		text.AnchorPoint = Vector2.new(0.5, 0.5)
		text.Position = UDim2.fromScale(0.5, 0.5)
		text.Size = UDim2.fromScale(0.8, 0.78)
	end

	-- Étincelles qui apparaissent tour à tour autour du médaillon.
	local spots = { Vector2.new(0.85, 0.1), Vector2.new(0.05, 0.3), Vector2.new(0.95, 0.7), Vector2.new(0.15, 0.85) }
	for i = 1, if still then 0 else look.sparks or 0 do
		local spark = Cartoon.label(body, "Spark", "✦", 40, if i % 2 == 0 then Cartoon.YELLOW[1] else nil, 0)
		spark.AnchorPoint = Vector2.new(0.5, 0.5)
		spark.Position = UDim2.fromScale(spots[i].X, spots[i].Y)
		spark.Size = UDim2.fromScale(0.2, 0.2)
		spark.TextTransparency = 1
		loop(spark, 0.7, { TextTransparency = 0, Rotation = 45 }, true, 0.35 * i)
	end

	if look.mythic then
		body.Position = UDim2.fromScale(0, 0.02)
		loop(body, 1.1, { Position = UDim2.fromScale(0, -0.03) }, true)
	end
	if not unlocked and not secret then
		local lock = Cartoon.label(body, "Lock", "🔒", 40, nil, 0)
		lock.AnchorPoint = Vector2.new(0.5, 0.5)
		lock.Position = UDim2.fromScale(0.86, 0.14)
		lock.Size = UDim2.fromScale(0.3, 0.3)
	end

	holder.Destroying:Connect(function()
		for _, tween in tweens do
			tween:Cancel()
		end
	end)
	return holder
end

return Badge
