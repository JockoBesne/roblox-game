--!strict
-- Médaille de succès : la forme du cadre dit la difficulté, le dessin et la couleur du fond changent à chaque succès.
-- - Bronze : rond riveté. Argent : hexagone, reflet plus rapide. Or : laurier, étincelles.
-- - Aura (les plus durs) : cristal ailé, rayons, étincelles, la médaille flotte.
-- - Caché : octogone sombre, « ? » tant qu'il n'est pas obtenu.
-- - Pas encore obtenu : même forme en gris, dessin éteint, cadenas, sans animation.
-- Badge.new(parent, achievement, unlocked, secret, still?) : un cadre carré (taille au choix de l'appelant) ; ses
-- animations s'arrêtent quand il est détruit ; still : aucune animation (longues listes).
-- Badge.icon(parent, id) : le dessin seul (onglets, menus). Badge.empty(parent, id, texte) : liste vide, un dessin et une
-- phrase. Une boîte à outils pour les écrans ; start() ne fait que télécharger les planches.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local AchievementList = require(ReplicatedStorage.Shared.Achievements)
local Cartoon = require(script.Parent.Cartoon)
local Images = require(script.Parent.Images)
local Juice = require(script.Parent.Juice)
local PassArt = require(script.Parent.PassArt)

local Badge = {}

-- Images : art/succes/exporter.py, mêmes ordres de cases.
local FRAMES, FRAME_CELL = "rbxassetid://82447827455017", 256 -- cadres.png, 4 x 3
-- dessins.png, 8 x 8, puis caches.png, 8 x 4
local DRAWINGS, HIDDEN, CELL = "rbxassetid://103538549544335", "rbxassetid://99911862344307", 128

type Look = {
	ring: Cartoon.Pair,
	frame: number,
	core: number,
	size: number,
	shine: number,
	sparks: number?,
	mythic: boolean?,
}

-- ring : couleurs de la difficulté (aussi pour les cartes de joueur) ; frame et core : cases de cadres.png ;
-- size : taille de la médaille dans sa case (le cristal dépasse un peu : ailes).
local LOOKS: { [AchievementList.Tier]: Look } = {
	Bronze = {
		ring = { Color3.fromHex("f0a868"), Color3.fromHex("a8572a") },
		frame = 0,
		core = 9,
		size = 1.12,
		shine = 4,
	},
	Silver = {
		ring = { Color3.fromHex("ffffff"), Color3.fromHex("9aa3b8") },
		frame = 1,
		core = 10,
		size = 1.04,
		shine = 3,
	},
	Gold = {
		ring = { Color3.fromHex("fff38a"), Color3.fromHex("ffa51f") },
		frame = 2,
		core = 9,
		size = 1.04,
		shine = 2.4,
		sparks = 3,
	},
	Aura = { ring = Cartoon.VIOLET, frame = 3, core = 9, size = 1.2, shine = 1.8, sparks = 4, mythic = true },
	Hidden = {
		ring = { Color3.fromHex("5e5a78"), Color3.fromHex("2a2444") },
		frame = 8,
		core = 11,
		size = 1.08,
		shine = 3.5,
	},
}
local LOCKED_FRAMES = 4 -- décalage vers les cadres gris
local LOCKED_TINT = Color3.fromHex("6f68a0")
local ICON = 0.52 -- part de la médaille prise par le dessin
local LOCKED_CORE: Cartoon.Pair = { Color3.fromHex("5a5384"), Color3.fromHex("2b2550") }
local SECRET_CORE: Cartoon.Pair = { Color3.fromHex("5a4a96"), Color3.fromHex("1a1238") }

Badge.LOOKS = LOOKS
-- Dessin de chaque rayon de la boutique et du vestiaire (Texts.ShopCategories).
Badge.CATEGORIES = {
	Chests = "Chest",
	Trails = "Comet",
	Auras = "Combo350",
	Figures = "FirstFigure",
	Emotes = "Unbothered",
	Offers = "Day7",
} :: { [string]: string }

-- Succès dans l'ordre des dessins (64 dans dessins.png, la suite dans caches.png) : id, fond clair en haut,
-- foncé en bas, mouvement du dessin (Juice.alive).
local MEDALS = {
	{ "Wave5", "9fe8ff", "2165d8", "Swing" },
	{ "LockedIn", "9fe8ff", "2165d8", "Swing" },
	{ "Wave15", "b0ffe6", "199e96", "Swing" },
	{ "BuiltDifferent", "e6c8ff", "5d27bd", "Swing" },
	{ "FinalBoss", "ff8a8a", "80112d", "Beat" },
	{ "OnFire", "ffb36b", "b34b1a", "Flame" },
	{ "Combo10", "ffc06b", "c05c19", "Flame" },
	{ "Unstoppable", "ff9b6b", "c72736", "Flame" },
	{ "AuraFarmer", "ffe08a", "d8751f", "Flame" },
	{ "Combo35", "ffe9a0", "e06423", "Flame" },
	{ "Combo50", "ffd9a0", "d22624", "Flame" },
	{ "Combo75", "9fd8ff", "2139cb", "Flame" },
	{ "Combo80", "c0fbff", "1385bd", "Flame" },
	{ "Combo100", "fff6c0", "e69e1e", "Flame" },
	{ "Combo150", "8f7bff", "34179a", "Turn" },
	{ "Combo200", "6a5cb8", "2a1a73", "Beat" },
	{ "Combo250", "7fa0ff", "232aa6", "Shake" },
	{ "Combo300", "d0b0ff", "521c9e", "Swing" },
	{ "Combo350", "f3b0ff", "6d16cb", "Flame" },
	{ "Combo400", "9fe0ff", "3079eb", "Turn" },
	{ "Combo450", "8fc4ff", "2b4cd2", "Float" },
	{ "MainCharacter", "ffb0c0", "c71647", "Hop" },
	{ "Wins10", "ffb0c0", "c71647", "Hop" },
	{ "TheGOAT", "9fe0a0", "299a6b", "Swing" },
	{ "Dynasty", "d0a0ff", "6f26c5", "Beat" },
	{ "NPC", "b9c8ff", "3b4fbd", "Hop" },
	{ "Veteran", "ffd9a0", "cb611f", "Swing" },
	{ "FirstFigure", "ffe08a", "d8751f", "Turn" },
	{ "Mixtape", "9ff0ff", "2084c0", "Swing" },
	{ "FreestyleKing", "ffc0e8", "c534aa", "Hop" },
	{ "Unbothered", "8fdcff", "216ad8", "Swing" },
	{ "Flawless", "d9b0ff", "5d27bd", "Turn" },
	{ "OldSchool", "ffb0b0", "b32f53", "Swing" },
	{ "IntoTheWoods", "c4ff9f", "26a64f", "Swing" },
	{ "CityLights", "8f7bff", "2b1b85", "Beat" },
	{ "Gladiator", "ffb08a", "c03425", "Swing" },
	{ "IntoTheFire", "ffb05a", "a61b2c", "Flame" },
	{ "VampireSlayer", "ff9a8a", "8e0f28", "Shake" },
	{ "GrandSlam", "8f9bff", "3728b3", "Turn" },
	{ "Clutch", "ffc0d8", "d2327e", "Beat" },
	{ "FullHouse", "ffe0f0", "b337b3", "Beat" },
	{ "PlotArmor", "ffd08a", "c53425", "Beat" },
	{ "Overtime", "9fd0ff", "335acb", "Shake" },
	{ "JumpRope", "a8f0e0", "199e96", "Hop" },
	{ "GhostMode", "a090e8", "422c9e", "Float" },
	{ "CloseShave", "8fc8ff", "274fc0", "Turn" },
	{ "MaxedOut", "d8ffc0", "269a82", "Swing" },
	{ "Jackpot", "d9b0ff", "6b25d2", "Swing" },
	{ "Royalty", "ffe08a", "d8751f", "Swing" },
	{ "Level50", "8f9bff", "3728b3", "Hop" },
	{ "TripleDigits", "ff9ab0", "b32875", "Hop" },
	{ "BigLeagues", "b8d0ff", "394ccb", "Float" },
	{ "InfiniteAura", "6a5cb8", "2a1a73", "Turn" },
	{ "Day7", "ffd9a0", "d25f1f", "Shake" },
	{ "ChallengeAccepted", "b0f0ff", "2084c0", "Shake" },
	{ "FirstDrip", "ffc8e0", "d2397e", "Hop" },
	{ "Collector", "c8b8ff", "5a39cb", "Hop" },
	{ "CalledIt", "a8dcff", "2c68cb", "Beat" },
	{ "Oracle", "9ff0e8", "1b83a6", "Beat" },
	{ "SquadUp", "c4ff9f", "26a665", "Hop" },
	{ "CrowdPleaser", "9fc8ff", "344fc0", "Beat" },
	{ "Incoming", "d8ffb0", "39a64f", "Hop" },
	{ "Sharpshooter", "ffe08a", "cb611f", "Beat" },
	{ "ChaosAgent", "ffb05a", "b31a2a", "Shake" },
	{ "Combo500", "8a7ac8", "3c2b85", "Turn" },
	{ "HighlightReel", "ff9ab0", "b32860", "Hop" },
	{ "CleanSheet", "a0ffa8", "23a64f", "Turn" },
	{ "HatTrick", "ffb0b0", "b3284b", "Swing" },
	{ "LightAsALeaf", "fff0a0", "b39e22", "Swing" },
	{ "ForestFlow", "b0f0a0", "269a6b", "Hop" },
	{ "PowerSurge", "ff9af0", "8420c0", "Shake" },
	{ "Glitch", "ff9ad8", "9123a6", "Shake" },
	{ "ThumbsUp", "ffd27a", "d25f1f", "Swing" },
	{ "LastGladiator", "ff9a7a", "b32237", "Swing" },
	{ "Fireproof", "9fd8ff", "334ccb", "Beat" },
	{ "Bloodless", "ff7a8a", "8d1032", "Float" },
	{ "Marathon", "ffd08a", "e06823", "Hop" },
	{ "FastStart", "7f8fff", "271e92", "Dash" },
	{ "CloseCall", "5a8ad8", "253b9e", "Beat" },
	{ "TripleJump", "ffd9a0", "d2721f", "Hop" },
	-- Menus : pas des succès, seulement leur dessin (Badge.icon)
	{ "Lock", "ffffff", "ffffff", "Swing" },
	{ "Graph", "ffffff", "ffffff", "Hop" },
	{ "Globe", "ffffff", "ffffff", "Swing" },
	{ "Frame", "ffffff", "ffffff", "Swing" },
	{ "Bar", "ffffff", "ffffff", "Beat" },
	{ "Portrait", "ffffff", "ffffff", "Beat" },
	{ "Phoenix", "ffffff", "ffffff", "Float" },
	{ "Impact", "ffffff", "ffffff", "Beat" },
	{ "Ribbon", "ffffff", "ffffff", "Swing" },
	{ "Medal", "ffffff", "ffffff", "Swing" },
	{ "Chest", "ffffff", "ffffff", "Shake" },
	{ "Comet", "ffffff", "ffffff", "Dash" },
	{ "EmptyBox", "ffffff", "ffffff", "Hop" },
	{ "Pie", "ffffff", "ffffff", "Turn" },
	{ "Screen", "ffffff", "ffffff", "Hop" },
	{ "Speaker", "ffffff", "ffffff", "Beat" },
}
local FIRST_SHEET = 64
local drawings: { [string]: { index: number, colors: Cartoon.Pair, move: Juice.Move } } = {}
for i, medal in MEDALS do
	drawings[medal[1]] =
		{ index = i - 1, colors = { Color3.fromHex(medal[2]), Color3.fromHex(medal[3]) }, move = medal[4] :: any }
end

Badge.RAINBOW = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromHex("ff5a5a")),
	ColorSequenceKeypoint.new(0.17, Color3.fromHex("ffa51f")),
	ColorSequenceKeypoint.new(0.33, Color3.fromHex("ffe14d")),
	ColorSequenceKeypoint.new(0.5, Color3.fromHex("5ee35a")),
	ColorSequenceKeypoint.new(0.67, Color3.fromHex("4fc3ff")),
	ColorSequenceKeypoint.new(0.83, Color3.fromHex("b77bff")),
	ColorSequenceKeypoint.new(1, Color3.fromHex("ff5a5a")),
})

local function picture(parent: Instance, name: string, sheet: string, cell: number, columns: number, index: number)
	local image = Instance.new("ImageLabel")
	image.Name = name
	image.AnchorPoint = Vector2.new(0.5, 0.5)
	image.Position = UDim2.fromScale(0.5, 0.5)
	image.BackgroundTransparency = 1
	image.Image = sheet
	image.ImageRectOffset = Vector2.new(index % columns, index // columns) * cell
	image.ImageRectSize = Vector2.one * cell
	image.Parent = parent
	return image
end

-- Dessin d'un succès sans sa médaille ("Lock" : le cadenas). Carré ; taille et place au choix de l'appelant.
-- `pace` : rythme de son mouvement (Juice.alive), "Still" : aucun.
function Badge.icon(parent: Instance, id: string, pace: (Juice.Pace | "Still")?): ImageLabel
	local index = drawings[id].index
	local second = index >= FIRST_SHEET
	local sheet = if second then HIDDEN else DRAWINGS
	local image = picture(parent, "Icon", sheet, CELL, 8, if second then index - FIRST_SHEET else index)
	image.SizeConstraint = Enum.SizeConstraint.RelativeYY
	if pace ~= "Still" then
		Juice.alive(image, drawings[id].move, pace)
	end
	return image
end

-- Liste vide : le dessin qui flotte sur des rayons, la phrase dessous. Remplit `parent`.
function Badge.empty(parent: Instance, id: string, text: string): Frame
	local holder = PassArt.box(parent, "Empty")
	holder.Size = UDim2.fromScale(1, 1)
	local rays = PassArt.sprite(holder, "Rays", { Cartoon.WHITE[1], Cartoon.VIOLET[1] }, 0.5, 0.36, 1.1)
	rays.ImageTransparency = 0.75
	Juice.spin(rays, 30)
	local icon = Badge.icon(holder, id, "Often")
	PassArt.place(icon, 0.5, 0.36, 0.5, 0.5)
	local label = Cartoon.label(holder, "Text", text, 26, nil, 2)
	label.TextWrapped = true
	PassArt.place(label, 0.04, 0.72, 0.92, 0.26)
	return holder
end

function Badge.new(
	parent: Instance,
	achievement: AchievementList.Achievement,
	unlocked: boolean,
	secret: boolean,
	still: boolean?
): Frame
	local look = LOOKS[achievement.tier]
	local lit = unlocked or secret -- trophée caché pas encore obtenu : son propre style avec « ? », pas le gris des verrouillés
	local mythic = look.mythic and lit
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

	if mythic and not still then
		local rays = PassArt.sprite(body, "Rays", { Cartoon.WHITE[1], Cartoon.VIOLET[1] }, 0.5, 0.5, 1.75)
		rays.ImageTransparency = 0.25
		loop(rays, 9, { Rotation = -360 })
	end

	-- Cadre, fond coloré et dessin : trois images de deux planches, communes à toutes les médailles.
	local grey = if lit then 0 else LOCKED_FRAMES
	local ring = picture(body, "Ring", FRAMES, FRAME_CELL, 4, look.frame + grey)
	ring.Size = UDim2.fromScale(look.size, look.size)
	local core = picture(body, "Core", FRAMES, FRAME_CELL, 4, look.core)
	local coreSize = look.size * (if look.mythic then 0.8 else 1) -- le cristal est dessiné d'un peu plus loin
	core.Size = UDim2.fromScale(coreSize, coreSize)
	local drawing = drawings[achievement.id]
	local tint = Instance.new("UIGradient")
	local colors = if secret
		then SECRET_CORE
		elseif not unlocked then LOCKED_CORE
		elseif drawing then drawing.colors
		else look.ring
	tint.Color = ColorSequence.new(colors[1], colors[2])
	tint.Rotation = 90
	tint.Parent = core

	if secret or not drawing then
		local mark = Cartoon.label(body, "Icon", "?", 60, Cartoon.VIOLET[1], 3)
		mark.AnchorPoint = Vector2.new(0.5, 0.5)
		mark.Position = UDim2.fromScale(0.5, 0.5)
		mark.Size = UDim2.fromScale(0.44, 0.44)
		if not still then
			Juice.alive(mark, "Swing")
		end
	else
		local icon = Badge.icon(body, achievement.id, if still or not unlocked then "Still" else nil)
		icon.Position = UDim2.fromScale(0.5, if achievement.badge then 0.47 else 0.5)
		icon.Size = UDim2.fromScale(ICON * coreSize, ICON * coreSize)
		if not unlocked then
			icon.ImageColor3 = LOCKED_TINT
		end
	end

	-- Reflet : bande claire qui traverse le fond (même image, seul son dégradé bouge).
	if lit and not still then
		local shine = picture(body, "Shine", FRAMES, FRAME_CELL, 4, look.core)
		shine.Size = core.Size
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
		if mythic then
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
			if mythic then nil else Cartoon.WINDOW[1],
			if mythic then 1.5 else 0
		)
		text.AnchorPoint = Vector2.new(0.5, 0.5)
		text.Position = UDim2.fromScale(0.5, 0.5)
		text.Size = UDim2.fromScale(0.8, 0.78)
	end

	-- Étincelles qui apparaissent tour à tour autour du médaillon.
	local spots = { Vector2.new(0.85, 0.1), Vector2.new(0.05, 0.3), Vector2.new(0.95, 0.7), Vector2.new(0.15, 0.85) }
	for i = 1, if lit and not still then look.sparks or 0 else 0 do
		local pair = if i % 2 == 0 then Cartoon.YELLOW else Cartoon.WHITE
		local spark = PassArt.sprite(body, "Star", pair, spots[i].X, spots[i].Y, 0.3)
		spark.Name = "Spark"
		spark.ImageTransparency = 1
		loop(spark, 0.7, { ImageTransparency = 0, Rotation = 45 }, true, 0.35 * i)
	end

	if mythic then
		body.Position = UDim2.fromScale(0, 0.02)
		loop(body, 1.1, { Position = UDim2.fromScale(0, -0.03) }, true)
	end
	if not unlocked and not secret then
		local lock = Badge.icon(body, "Lock", if still then "Still" else "Touch")
		lock.Name = "Lock"
		lock.Position = UDim2.fromScale(0.86, 0.16)
		lock.Size = UDim2.fromScale(0.3, 0.3)
	end

	holder.Destroying:Connect(function()
		for _, tween in tweens do
			tween:Cancel()
		end
	end)
	return holder
end

function Badge.start() -- planches des succès : prêtes avant d'ouvrir le profil ou d'annoncer un succès
	Images.load({ FRAMES, DRAWINGS, HIDDEN })
end

return Badge
