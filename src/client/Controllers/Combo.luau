--!strict
-- Affichage des combos (GAME.md, section 5 ; issue #107) : compteur façon casino au-dessus de la tête de chaque joueur.
-- - Titre + « xN » en grand, dégradé qui brille ; il grossit un tout petit peu à chaque figure et saute à chaque
--   point gagné (plus fort aux paliers).
-- - Couleur et titre par palier : orange jusqu'à x19, bleu (SUPER), violet (MÉGA), émeraude (ULTRA), puis à x100
--   aura DIVINE (or, rayons qui tournent) et à x300 aura MACHIAVÉLIQUE (flammes noires, braises rouges, texte qui
--   tremble). Feu derrière le compteur dès x5, étincelles dès x20 ; entrée en scène dès x50 (avec onde de choc dès x100).
-- - Une animation tous les 50 : un geste par palier (Controllers/ComboFx), sur le compteur et sur le grand titre :
--   x150 SUPERNOVA (explosion), x200 LIMITLESS (ruban en « ∞ »), x250 HIGH VOLTAGE (foudre), x350 AURA OVERLOAD
--   (arc-en-ciel et étoiles en orbite), x400 GOD MODE (texte qui « bugge »), x450 ASCENDED (ailes, auréole, plumes),
--   x500 TRANSCENDENT (trou noir). Au-delà de x500, l'entrée en scène de TRANSCENDENT revient tous les 50.
-- - Barre de temps sous le compteur : le combo retombe quand elle est vide (Config.Combo.Time, sans nouvelle figure) ;
--   elle clignote sur la fin, pour donner envie de ne pas le perdre.
-- - Mon compteur (issue #362) est plus gros, surtout sur petit écran, et claque à chaque esquive ; à la fin du combo, le total
--   défile et le mot du palier claque (Controllers/ComboEnd). Le chiffre roule comme une machine à sous ; deux parenthèses se
--   remplissent jusqu'au palier suivant, et le compteur tremble quand il n'en manque plus que HOT ; au palier, il devient
--   blanc un instant puis éclate dans sa nouvelle couleur, pile sur le gros coup du jingle. Effet autour dès x5 (`aura`).
-- - Grand titre à l'écran à x5, 10, 20, 35, 75 et tous les 50 (Texts.ComboStreaks), dans la couleur du combo,
--   avec une arrivée de plus en plus spectaculaire selon le rang (rayons, flash, tremblement). Jamais ceux des
--   autres joueurs (décision de Paul : le panneau Top combos suffit). « Combo brisé ! » quand une balle casse mon gros combo. Perdre son combo puis remonter rejoue tout (couleurs, entrée divine, annonces).
-- Lit les attributs Combo et ComboUntil écrits par le serveur (Systems/Combo). Affichage seulement.

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Announcer = require(script.Parent.Announcer)
local CharacterFx = require(script.Parent.CharacterFx)
local ComboEnd = require(script.Parent.ComboEnd)
local ComboFx = require(script.Parent.ComboFx)
local Quality = require(script.Parent.Quality)
local Settings = require(script.Parent.Settings)
local Sounds = require(script.Parent.Sounds)
local ComboSteps = require(ReplicatedStorage.Shared.Util.ComboSteps)
local Level = require(ReplicatedStorage.Shared.Util.Level)
local Config = require(ReplicatedStorage.Shared.Config)
local Texts = require(ReplicatedStorage.Shared.Texts)

local Combo = {} -- partie, et hub pour le tuto (Controllers/Tutorial)

-- Réglages visuels (le graphiste peut les ajuster ici).
local BIG = 5 -- à partir de là : feu, et perdre son combo sur une touche est annoncé
local SIZE = Vector2.new(4.5, 2.4) -- studs, au combo 1
local GROW = 0.02 -- taille en plus par point de combo…
local GROW_CAP = 25 -- …jusqu'à ce combo
local OTHERS = 0.6 -- compteur des autres joueurs plus petit que le mien : lisible à 12 sans gêner
local MINE = 1.15 -- mon compteur, sur un grand écran…
local MINE_PHONE = 1.75 -- …et au plus, sur un petit
local MINE_HEIGHT = 700 -- pixels : sous MINE_HEIGHT / MINE de haut, il grossit pour rester lisible
local MINE_MAX = 2.1 -- taille au plus, combo compris : plus gros, il cacherait les balles
local MINE_BOTTOM = 1.7 -- studs au-dessus de la tête : le bas du compteur, qui ne grandit que vers le haut
local HOT = 3 -- points avant le palier suivant où mon compteur se met à trembler
local FREEZE = 0.09 -- secondes où il reste blanc et figé, avant le gros coup d'un palier
local TOTAL_FROM = 10 -- à partir de là, le total défile à la fin du combo
local WARN = 2 -- secondes restantes où la barre clignote et où la mienne tremble
-- Paliers du grand titre, dans l'ordre. Sert aussi au saut du compteur.
local STREAKS = ComboSteps.sorted(Texts.ComboStreaks)
local LAST = STREAKS[#STREAKS]
local FIRE = "rbxasset://textures/particles/fire_main.dds"
local SPARK = "rbxasset://textures/particles/sparkles_main.dds"
local GLOW = "rbxasset://textures/particles/explosion01_implosion_main.dds" -- tache de lumière douce
local FIGURE_SHOWN = 1 -- secondes où « FIGURE +2 ! » remplace le titre
local DARK = Color3.fromRGB(25, 10, 30) -- contour du texte
local SHAKE = 2 -- pixels : tremblement du texte machiavélique

-- Paliers de couleur, du plus haut au plus bas. `glow` : flammes lumineuses (1) ou sombres (0) ; entre les deux, couleurs plus vives.
-- `sparks` : étincelles par seconde autour du compteur. `halo` : rayons derrière, vitesse en degrés par seconde.
-- `entrance` : grosse entrée en scène quand on l'atteint. `shake` : le texte tremble. `flash` : flash sombre du grand
-- titre, à la place du flash clair. `style` : geste propre au palier (Controllers/ComboFx) ; `aura` : pareil, plus discret, pour
-- mon compteur seulement.
type Tier = {
	from: number,
	top: Color3,
	middle: Color3,
	bottom: Color3,
	stroke: Color3,
	glow: number,
	sparks: number,
	halo: number?,
	entrance: boolean?,
	shake: boolean?,
	flash: Color3?,
	style: ComboFx.Style?,
	aura: ComboFx.Style?,
}
local TIERS: { Tier } = {
	{ -- transcendant : texte presque blanc sur un petit trou noir qui étire la lumière (ComboFx)
		from = 500,
		top = Color3.fromRGB(255, 255, 255),
		middle = Color3.fromRGB(190, 135, 255),
		bottom = Color3.fromRGB(110, 25, 255),
		stroke = Color3.fromRGB(12, 0, 30),
		glow = 0.3,
		sparks = 20,
		entrance = true,
		flash = Color3.fromRGB(10, 0, 25),
		style = "Void",
	},
	{ -- élevé : blanc glacé, entre deux ailes et sous une auréole (ComboFx)
		from = 450,
		top = Color3.fromRGB(255, 255, 255),
		middle = Color3.fromRGB(205, 238, 255),
		bottom = Color3.fromRGB(110, 190, 255),
		stroke = Color3.fromRGB(20, 50, 120),
		glow = 0.6,
		sparks = 16,
		entrance = true,
		style = "Wings",
	},
	{ -- mode dieu : blanc, cyan, magenta
		from = 400,
		top = Color3.fromRGB(255, 255, 255),
		middle = Color3.fromRGB(50, 255, 245),
		bottom = Color3.fromRGB(255, 10, 165),
		stroke = Color3.fromRGB(8, 8, 30),
		glow = 0.6,
		sparks = 14,
		entrance = true,
		style = "Glitch",
	},
	{ -- sans limites : le texte passe à l'arc-en-ciel (ComboFx), ces couleurs restent pour les flammes et la barre
		from = 350,
		top = Color3.fromRGB(255, 255, 255),
		middle = Color3.fromRGB(255, 80, 240),
		bottom = Color3.fromRGB(85, 45, 255),
		stroke = Color3.fromRGB(30, 10, 70),
		glow = 0.6,
		sparks = 13,
		halo = 60,
		entrance = true,
		style = "Cosmic",
	},
	{ -- machiavélique
		from = 300,
		top = Color3.fromRGB(255, 90, 80),
		middle = Color3.fromRGB(210, 0, 30),
		bottom = Color3.fromRGB(90, 0, 12),
		stroke = Color3.fromRGB(15, 0, 4),
		glow = 0,
		sparks = 12,
		halo = -90,
		entrance = true,
		shake = true,
		flash = Color3.fromRGB(60, 0, 8),
		aura = "Hell",
	},
	{ -- haute tension : blanc, jaune, bleu électrique (ComboFx)
		from = 250,
		top = Color3.fromRGB(255, 255, 255),
		middle = Color3.fromRGB(255, 225, 40),
		bottom = Color3.fromRGB(40, 130, 255),
		stroke = Color3.fromRGB(5, 12, 55),
		glow = 0.6,
		sparks = 11,
		entrance = true,
		style = "Storm",
	},
	{ -- aura infinie : rose, sur un ruban d'énergie en « ∞ » (ComboFx)
		from = 200,
		top = Color3.fromRGB(255, 255, 255),
		middle = Color3.fromRGB(255, 130, 190),
		bottom = Color3.fromRGB(255, 45, 125),
		stroke = Color3.fromRGB(80, 0, 45),
		glow = 0.6,
		sparks = 10,
		entrance = true,
		style = "Infinity",
	},
	{ -- supernova : blanc chaud, ambre, corail, au cœur de l'explosion (ComboFx)
		from = 150,
		top = Color3.fromRGB(255, 252, 225),
		middle = Color3.fromRGB(255, 185, 75),
		bottom = Color3.fromRGB(255, 60, 60),
		stroke = Color3.fromRGB(45, 0, 35),
		glow = 0.6,
		sparks = 10,
		entrance = true,
		style = "Nova",
	},
	{ -- divin
		from = 100,
		top = Color3.fromRGB(255, 255, 255),
		middle = Color3.fromRGB(255, 232, 150),
		bottom = Color3.fromRGB(255, 176, 30),
		stroke = Color3.fromRGB(120, 70, 0),
		glow = 1,
		sparks = 10,
		halo = 35,
		entrance = true,
		aura = "Sun",
	},
	{ -- ultra : émeraude
		from = 80,
		top = Color3.fromRGB(230, 255, 240),
		middle = Color3.fromRGB(60, 235, 140),
		bottom = Color3.fromRGB(0, 140, 80),
		stroke = DARK,
		glow = 1,
		sparks = 7,
		aura = "Gems",
	},
	{ -- méga : violet
		from = 50,
		top = Color3.fromRGB(250, 228, 255),
		middle = Color3.fromRGB(195, 95, 255),
		bottom = Color3.fromRGB(105, 20, 215),
		stroke = DARK,
		glow = 1,
		sparks = 5,
		entrance = true,
		aura = "Gems",
	},
	{ -- super : bleu
		from = 20,
		top = Color3.fromRGB(235, 250, 255),
		middle = Color3.fromRGB(80, 200, 255),
		bottom = Color3.fromRGB(30, 70, 255),
		stroke = DARK,
		glow = 1,
		sparks = 3,
		aura = "Frost",
	},
	{ -- orange (le feu attend x5)
		from = 0,
		top = Color3.fromRGB(255, 245, 150),
		middle = Color3.fromRGB(255, 150, 20),
		bottom = Color3.fromRGB(230, 40, 0),
		stroke = DARK,
		glow = 1,
		sparks = 2,
		aura = "Fire",
	},
}

type View = {
	gui: BillboardGui,
	pop: Frame,
	gradients: { UIGradient },
	strokes: { UIStroke },
	halo: ImageLabel,
	bar: Frame,
	fill: Frame,
	flames: ParticleEmitter,
	sparks: ParticleEmitter,
	count: TextLabel,
	rolling: TextLabel?, -- mon compteur : l'ancien nombre, qui s'en va
	gauge: ComboFx.Gauge?, -- mon compteur : chemin jusqu'au palier suivant
	tier: Tier,
	startAt: number,
	endsAt: number,
}

local views: { [Player]: View } = {}
local hits, hitsRank = 0, 1 -- mes esquives depuis le début de cette ambiance (ComboSteps.rank) : elles suivent sa mélodie

local function tierOf(combo: number): Tier
	for _, tier in TIERS do
		if combo >= tier.from then
			return tier
		end
	end
	return TIERS[#TIERS]
end

-- Chemin fait dans ce palier de couleur, de 0 à 1 : l'effet autour du chiffre grandit avec.
local function powerOf(combo: number, tier: Tier): number
	local place = table.find(TIERS, tier) or 1
	local upper = if place > 1 then TIERS[place - 1].from else tier.from + 250
	return math.clamp((combo - tier.from) / (upper - tier.from), 0, 1)
end

-- Titre du plus haut palier atteint (Texts.ComboTitles).
local function titleOf(combo: number): string
	local best, title = -1, ""
	for from, text in Texts.ComboTitles do
		if combo >= from and from > best then
			best, title = from, text
		end
	end
	return title
end

local function sequence(t: Tier): ColorSequence
	return ColorSequence.new({
		ColorSequenceKeypoint.new(0, t.top),
		ColorSequenceKeypoint.new(0.5, t.middle),
		ColorSequenceKeypoint.new(1, t.bottom),
	})
end

local function number(player: Player, name: string): number
	local value = player:GetAttribute(name)
	return if typeof(value) == "number" then value else 0
end

local function textLabel(
	parent: Instance,
	name: string,
	y: number,
	height: number,
	gradients: { UIGradient },
	strokes: { UIStroke }
)
	local text = Instance.new("TextLabel")
	text.Name = name
	text.BackgroundTransparency = 1
	text.AnchorPoint = Vector2.new(0.5, 0)
	text.Position = UDim2.fromScale(0.5, y)
	text.Size = UDim2.fromScale(1, height)
	text.Font = Enum.Font.GothamBlack
	text.TextScaled = true
	text.TextColor3 = Color3.new(1, 1, 1)
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 3
	stroke.Color = DARK
	stroke.Parent = text
	table.insert(strokes, stroke)
	local gradient = Instance.new("UIGradient")
	gradient.Rotation = 90
	gradient.Parent = text
	table.insert(gradients, gradient)
	text.Parent = parent
	return text
end

-- Compteur, flammes et étincelles, créés une fois par tête (refaits à la réapparition).
local function viewOf(player: Player): View?
	local character = player.Character
	local head = character and character:FindFirstChild("Head")
	if not (head and head:IsA("BasePart")) then
		return nil
	end
	local view = views[player]
	if view and view.gui.Parent == head then
		return view
	end
	local gui = Instance.new("BillboardGui")
	gui.Name = "ComboGui"
	gui.Size = UDim2.fromScale(SIZE.X, SIZE.Y)
	gui.StudsOffset = Vector3.new(0, 3, 0)
	gui.AlwaysOnTop = true
	gui.MaxDistance = 120
	gui.Enabled = false

	local pop = Instance.new("Frame")
	pop.Name = "Pop"
	pop.BackgroundTransparency = 1
	pop.AnchorPoint = Vector2.new(0.5, 0.5)
	pop.Position = UDim2.fromScale(0.5, 0.5)
	pop.Size = UDim2.fromScale(1, 1)
	pop.Parent = gui

	-- Rayons qui tournent derrière le compteur, aux paliers divin, machiavélique et sans limites.
	local halo = Instance.new("ImageLabel")
	halo.Name = "Halo"
	halo.BackgroundTransparency = 1
	halo.Image = SPARK
	halo.AnchorPoint = Vector2.new(0.5, 0.5)
	halo.Position = UDim2.fromScale(0.5, 0.55)
	halo.Size = UDim2.fromScale(1.8, 1.8)
	halo.SizeConstraint = Enum.SizeConstraint.RelativeYY
	halo.ZIndex = 0
	halo.Visible = false
	halo.Parent = pop

	local gradients: { UIGradient } = {}
	local strokes: { UIStroke } = {}
	textLabel(pop, "Label", 0, 0.28, gradients, strokes).Text = Texts.ComboTitles[0]
	local count = textLabel(pop, "Count", 0.22, 0.66, gradients, strokes)
	local rolling: TextLabel? = nil
	local gauge: ComboFx.Gauge? = nil
	if player == Players.LocalPlayer then
		local ghost = textLabel(pop, "Rolling", 0.22, 0.66, gradients, strokes)
		ghost.Visible = false
		rolling = ghost
		gauge = ComboFx.gauge(pop)
	end

	local bar = Instance.new("Frame")
	bar.Name = "Bar"
	bar.AnchorPoint = Vector2.new(0.5, 1)
	bar.Position = UDim2.fromScale(0.5, 1)
	bar.Size = UDim2.fromScale(0.7, 0.07)
	bar.BackgroundColor3 = DARK
	bar.BorderSizePixel = 0
	Instance.new("UICorner").Parent = bar
	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.Size = UDim2.fromScale(1, 1)
	fill.BackgroundColor3 = Color3.new(1, 1, 1)
	fill.BorderSizePixel = 0
	Instance.new("UICorner").Parent = fill
	local fillGradient = Instance.new("UIGradient")
	fillGradient.Parent = fill
	table.insert(gradients, fillGradient)
	fill.Parent = bar
	bar.Parent = pop
	gui.Parent = head

	-- Flammes derrière le compteur (dans le monde : le BillboardGui ne peut pas porter de particules).
	local stale = head:FindFirstChild("ComboFlames")
	if stale then
		stale:Destroy() -- émetteurs d'un ancien compteur sur la même tête
	end
	local anchor = Instance.new("Attachment")
	anchor.Name = "ComboFlames"
	anchor.Position = Vector3.new(0, 2.4, 0)
	anchor.Parent = head
	local flames = Instance.new("ParticleEmitter")
	flames.Texture = FIRE
	flames.LightEmission = 1
	flames.Brightness = 1 -- plus fort, l'or et le blanc deviennent une colonne blanche qui cache tout
	flames.Rate = 0
	flames.EmissionDirection = Enum.NormalId.Top
	flames.SpreadAngle = Vector2.new(35, 10)
	flames.Speed = NumberRange.new(2.5, 4.5)
	flames.Acceleration = Vector3.new(0, 3, 0)
	flames.Drag = 1.5
	flames.Rotation = NumberRange.new(-25, 25)
	flames.RotSpeed = NumberRange.new(-40, 40)
	flames.Squash = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.3),
		NumberSequenceKeypoint.new(1, 1.2),
	})
	flames.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.15, 0.1),
		NumberSequenceKeypoint.new(0.75, 0.45),
		NumberSequenceKeypoint.new(1, 1),
	})
	flames.Parent = anchor

	-- Étincelles qui montent doucement autour du compteur (dès x20).
	local sparks = Instance.new("ParticleEmitter")
	sparks.Texture = SPARK
	sparks.LightEmission = 1
	sparks.Brightness = 2
	sparks.Rate = 0
	sparks.Shape = Enum.ParticleEmitterShape.Sphere
	sparks.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
	sparks.Speed = NumberRange.new(0.5, 1.5)
	sparks.Acceleration = Vector3.new(0, 2, 0)
	sparks.Lifetime = NumberRange.new(0.7, 1.2)
	sparks.Rotation = NumberRange.new(0, 360)
	sparks.RotSpeed = NumberRange.new(-90, 90)
	sparks.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.3, 0.5),
		NumberSequenceKeypoint.new(1, 0),
	})
	sparks.Parent = anchor

	-- Réapparition : le délai continue (ancien affichage), sinon on le relit sur le joueur.
	local old = views[player]
	local endsAt = if old then old.endsAt else number(player, "ComboUntil")
	local made: View = {
		gui = gui,
		pop = pop,
		gradients = gradients,
		strokes = strokes,
		halo = halo,
		bar = bar,
		fill = fill,
		flames = flames,
		sparks = sparks,
		count = count,
		rolling = rolling,
		gauge = gauge,
		tier = if old then old.tier else TIERS[#TIERS], -- sinon l'entrée divine rejouerait après réapparition
		startAt = if old then old.startAt else workspace:GetServerTimeNow(),
		endsAt = endsAt,
	}
	views[player] = made
	return made
end

-- Filet de sécurité : touché, le compteur se fissure au lieu de casser (on garde la moitié du combo).
local CRACK = { Vector2.new(0.34, 0.24), Vector2.new(0.47, 0.45), Vector2.new(0.42, 0.62), Vector2.new(0.6, 0.9) }
local function crack(view: View)
	view.sparks:Emit(20)
	view.pop.Size = UDim2.fromScale(0.6, 0.6)
	view.pop.Rotation = 16
	TweenService:Create(
		view.pop,
		TweenInfo.new(0.6, Enum.EasingStyle.Bounce, Enum.EasingDirection.Out),
		{ Size = UDim2.fromScale(1, 1), Rotation = 0 }
	):Play()
	local wide = SIZE.X / SIZE.Y -- le cadre n'est pas carré : angles et longueurs se calculent en hauteurs
	for i = 1, #CRACK - 1 do
		local from, to = CRACK[i], CRACK[i + 1]
		local across, down = (to.X - from.X) * wide, to.Y - from.Y
		local line = Instance.new("Frame")
		line.Name = "Crack"
		line.AnchorPoint = Vector2.new(0.5, 0.5)
		line.Position = UDim2.fromScale((from.X + to.X) / 2, (from.Y + to.Y) / 2)
		line.Size = UDim2.fromScale(math.sqrt(across * across + down * down) / wide, 0.04)
		line.Rotation = math.deg(math.atan2(down, across))
		line.BackgroundColor3 = DARK
		line.BorderSizePixel = 0
		line.ZIndex = 3
		line.Parent = view.pop
		TweenService
			:Create(
				line,
				TweenInfo.new(1, Enum.EasingStyle.Quart, Enum.EasingDirection.In),
				{ BackgroundTransparency = 1 }
			)
			:Play()
		Debris:AddItem(line, 1.1)
	end
end

local figureShownAt: { [Player]: number } = {}

-- Mon compteur est agrandi, surtout sur petit écran (il se mesure en studs : sur un téléphone, il serait minuscule).
local function boost(): number
	local camera = workspace.CurrentCamera
	local height = if camera then camera.ViewportSize.Y else 1080
	return math.clamp(MINE_HEIGHT / math.max(height, 1), MINE, MINE_PHONE)
end

-- Le compteur claque : il arrive à `size` fois sa taille et y revient en rebondissant.
local function kick(view: View, size: number, tilt: number, seconds: number)
	view.pop.Size = UDim2.fromScale(size, size)
	view.pop.Rotation = (if math.random() < 0.5 then -1 else 1) * tilt
	TweenService:Create(
		view.pop,
		TweenInfo.new(seconds, Enum.EasingStyle.Elastic, Enum.EasingDirection.Out),
		{ Size = UDim2.fromScale(1, 1), Rotation = 0 }
	):Play()
end

-- Couleurs du palier sur les textes, la barre et l'effet autour.
local function dress(player: Player, view: View, combo: number)
	local tier = view.tier
	local colors = sequence(tier)
	for _, gradient in view.gradients do
		gradient.Color = colors
	end
	for _, stroke in view.strokes do
		stroke.Color = tier.stroke
	end
	local style: ComboFx.Style? = tier.style
	if not style and player == Players.LocalPlayer and combo >= BIG then
		style = tier.aura
	end
	ComboFx.set(view.pop, if view.gui.Enabled then style else nil, tier.middle)
	ComboFx.power(view.pop, powerOf(combo, tier))
end

-- Le nombre roule, comme sur une machine à sous : l'ancien part vers le haut, le nouveau monte et se bloque.
local function roll(view: View, old: string)
	local ghost = view.rolling
	if not ghost then
		return
	end
	local out = TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	local into = TweenInfo.new(0.16, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
	ghost.Text = old
	ghost.Visible = true
	for label, move in { [ghost] = Vector2.new(0.22, -0.25), [view.count] = Vector2.new(0.62, 0.22) } do
		local leaving = label == ghost
		label.Position = UDim2.fromScale(0.5, move.X)
		label.TextTransparency = if leaving then 0.2 else 0.6
		TweenService:Create(label, if leaving then out else into, {
			Position = UDim2.fromScale(0.5, move.Y),
			TextTransparency = if leaving then 1 else 0,
		}):Play()
		local stroke = label:FindFirstChildOfClass("UIStroke")
		if stroke then
			stroke.Transparency = if leaving then 0.4 else 0.6
			TweenService:Create(stroke, if leaving then out else into, { Transparency = if leaving then 1 else 0 })
				:Play()
		end
	end
end

-- Mon palier, calé sur son jingle : des petits coups, le compteur se fige tout blanc, puis éclate (`burst`) dans sa couleur.
local function milestoneKick(view: View, combo: number, rank: number, burst: () -> ())
	local small, slam = ComboSteps.slamAt(rank)
	local function shown(): boolean
		return views[Players.LocalPlayer] == view and view.gui.Enabled
	end
	-- Touché juste après le palier (filet de sécurité) : plus rien à fêter.
	local function alive(): boolean
		return shown() and number(Players.LocalPlayer, "Combo") >= combo
	end
	for beat = 1, small do
		task.delay((beat - 1) * ComboSteps.BEAT, function()
			if alive() then
				kick(view, 1.2 + 0.08 * beat, 4, 0.2)
			end
		end)
	end
	task.delay(slam - FREEZE, function()
		if not alive() then
			return
		end
		for _, gradient in view.gradients do
			gradient.Color = ColorSequence.new(Color3.new(1, 1, 1))
		end
		for _, stroke in view.strokes do
			stroke.Color = view.tier.middle
		end
		TweenService:Create(view.pop, TweenInfo.new(0.03), { Size = UDim2.fromScale(1.35, 1.35), Rotation = 0 }):Play()
	end)
	task.delay(slam, function()
		if not shown() then
			return
		end
		dress(Players.LocalPlayer, view, number(Players.LocalPlayer, "Combo")) -- toujours : sinon il resterait blanc
		if not alive() then
			return
		end
		burst()
		local flash = Instance.new("ImageLabel") -- la lumière s'ouvre derrière le chiffre
		flash.Name = "Shock"
		flash.BackgroundTransparency = 1
		flash.Image = GLOW
		flash.ImageColor3 = view.tier.middle:Lerp(Color3.new(1, 1, 1), 0.35)
		flash.AnchorPoint = Vector2.new(0.5, 0.5)
		flash.Position = UDim2.fromScale(0.5, 0.55)
		flash.Size = UDim2.fromScale(1.5, 0.8)
		flash.SizeConstraint = Enum.SizeConstraint.RelativeYY
		flash.ZIndex = -2
		flash.Parent = view.pop
		TweenService:Create(
			flash,
			TweenInfo.new(0.35, Enum.EasingStyle.Quart, Enum.EasingDirection.Out),
			{ Size = UDim2.fromScale(3.6, 1.7), ImageTransparency = 1 }
		):Play()
		Debris:AddItem(flash, 0.4)
	end)
end

-- « FIGURE +2 ! » : points gagnés (+3 avec la carte Artiste), bonus du niveau compris.
local function figureText(player: Player): string
	local points = if player:GetAttribute("Artist") == true then Config.Combo.ArtistPoints else Config.Combo.TrickPoints
	-- LevelBoost à 0 : premier niveau, ou compte de l'équipe (niveau offert, sans avantage : Systems/Combo)
	local level = if player:GetAttribute("LevelBoost") == 0 then 1 else number(player, "Level")
	return string.format(Texts.ComboFigure, points + Level.combo(level))
end

-- Ce texte à la place du titre un court instant.
local function flashFigure(player: Player, view: View)
	local label = view.pop:FindFirstChild("Label")
	if not (label and label:IsA("TextLabel")) then
		return
	end
	local shownAt = os.clock()
	figureShownAt[player] = shownAt
	label.Text = figureText(player)
	task.delay(FIGURE_SHOWN, function()
		if figureShownAt[player] == shownAt then
			label.Text = titleOf(number(player, "Combo"))
		end
	end)
end

-- Entrée en scène de x50, x100, x150… : gros saut, étincelles, rayons qui s'ouvrent, onde de choc dès x100.
local function entrance(player: Player, view: View, tier: Tier)
	local jump = if tier.style == "Void" then 1.8 else 2.6 -- le trou noir grossit avec : trop, il cacherait le jeu
	if player == Players.LocalPlayer then
		jump = 1.6 -- mon compteur est déjà agrandi, et l'effet autour saute avec lui : plus gros, il cacherait les balles
	end
	view.pop.Size = UDim2.fromScale(jump, jump)
	view.pop.Rotation = 0
	TweenService:Create(
		view.pop,
		TweenInfo.new(1, Enum.EasingStyle.Elastic, Enum.EasingDirection.Out),
		{ Size = UDim2.fromScale(1, 1) }
	):Play()
	view.halo.Size = UDim2.fromScale(3, 3)
	TweenService:Create(
		view.halo,
		TweenInfo.new(0.8, Enum.EasingStyle.Quart, Enum.EasingDirection.Out),
		{ Size = UDim2.fromScale(1.8, 1.8) }
	):Play()
	view.flames:Emit(30)
	view.sparks:Emit(if tier.from > 100 then 30 + tier.sparks else 30) -- de plus en plus au-delà de DIVINE
	local head = view.gui.Parent
	if head and head:IsA("BasePart") then
		if tier.from >= 100 then -- à x50, bien plus fréquent, la sphère cacherait les balles
			CharacterFx.shockwave(head.Position, tier.middle, 9, 0.6)
		end
		CharacterFx.sparks(head.Position + Vector3.new(0, 2.4, 0), 24, if tier.style then tier.middle else tier.top)
		if tier.style then
			ComboFx.entrance(tier.style, head.Position)
		end
	end
end

-- `step` : points gagnés d'un coup (0 = simple remise à jour, sans saut). `trick` : esquive en figure (×2).
local function show(player: Player, step: number, previous: number, trick: boolean?)
	local combo = number(player, "Combo")
	local view = if combo > 0 then viewOf(player) else views[player]
	if not view then
		return
	end
	local waiting = player == Players.LocalPlayer and ComboEnd.playing()
	view.gui.Enabled = combo > 0 and not waiting and Settings.shown("Combo") -- masquable dans le menu Réglages
	view.flames.Enabled, view.sparks.Enabled = view.gui.Enabled, view.gui.Enabled
	if combo <= 0 then
		Quality.setRate(view.flames, 0)
		Quality.setRate(view.sparks, 0)
		view.tier = TIERS[#TIERS]
		ComboFx.set(view.pop, nil)
		return
	end
	local mine = player == Players.LocalPlayer
	local before = view.count.Text
	view.count.Text = string.format(Texts.ComboMultiplier, combo)
	if step > 0 and previous > 0 then
		roll(view, before)
	end
	local tier = tierOf(combo)
	local climbed = previous < tier.from
	view.tier = tier
	local colors = sequence(tier)
	local reached = if step > 0 then ComboSteps.crossed(STREAKS, previous, combo) else 0
	if reached == 0 or not mine then -- sinon les couleurs changent sur le gros coup (milestoneKick)
		dress(player, view, combo)
	end
	local label = view.pop:FindFirstChild("Label")
	if label and label:IsA("TextLabel") and label.Text ~= figureText(player) then
		label.Text = titleOf(combo)
	end
	view.halo.Visible = tier.halo ~= nil
	if not tier.shake then
		view.pop.Position = UDim2.fromScale(0.5, 0.5)
	end
	view.halo.ImageColor3 = tier.middle
	Quality.setRate(view.sparks, tier.sparks)
	if tier.style then
		-- Couleurs franches, projetées tout autour : du simple point de départ, elles resteraient derrière le texte.
		view.sparks.Color = if tier.style == "Cosmic"
			then ComboFx.rainbow(0)
			else ColorSequence.new(tier.middle, tier.bottom)
		view.sparks.SpreadAngle = Vector2.new(180, 180)
		view.sparks.Speed = NumberRange.new(3, 6)
	else
		view.sparks.Color = ColorSequence.new(tier.top, tier.middle)
		view.sparks.SpreadAngle = Vector2.zero
		view.sparks.Speed = NumberRange.new(0.5, 1.5)
	end
	view.sparks.LightEmission = tier.glow
	local scale = (1 + GROW * math.min(combo, GROW_CAP)) * (if mine then boost() else OTHERS)
	if mine then
		scale = math.min(scale, MINE_MAX)
		view.gui.StudsOffset = Vector3.new(0, MINE_BOTTOM + SIZE.Y * scale / 2, 0)
	end
	view.gui.Size = UDim2.fromScale(SIZE.X * scale, SIZE.Y * scale)

	-- Flammes : rien avant x5, puis de plus en plus hautes et denses ; noires au palier machiavélique,
	-- aucune au trou noir après son arrivée : tout y est à plat, pour laisser voir les balles.
	local heat = math.clamp(combo - BIG + 1, 0, GROW_CAP)
	view.flames.Color = colors
	view.flames.LightEmission = tier.glow
	local tall = math.min(heat, 12) -- au-delà, les flammes ne grandissent plus : elles cacheraient le jeu
	view.flames.Lifetime = NumberRange.new(0.35 + 0.01 * tall, 0.6 + 0.015 * tall)
	-- 24/s au plus : léger sur téléphone
	Quality.setRate(view.flames, if combo >= BIG and tier.style ~= "Void" then 12 + heat // 2 else 0)
	view.flames.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1.2 + 0.05 * tall),
		NumberSequenceKeypoint.new(0.4, 1.6 + 0.06 * tall),
		NumberSequenceKeypoint.new(1, 0.3),
	})

	if step > 0 then
		-- Compteur masqué (Réglages) : le son seulement, Emit() marcherait même sur des particules éteintes.
		local rank = ComboSteps.rank(combo)
		local grand = (climbed and tier.entrance or reached > LAST) and view.gui.Enabled
		if grand and mine then
			milestoneKick(view, combo, rank, function()
				entrance(player, view, tier)
			end)
		elseif grand then
			entrance(player, view, tier)
		else
			local milestone = reached > 0
			if milestone and mine then
				milestoneKick(view, combo, rank, function()
					kick(view, 1.9, 14, 0.6)
				end)
			elseif milestone then
				kick(view, 1.9, 14, 0.6)
			elseif mine then
				kick(view, if trick then 1.8 else 1.5, if trick then 12 else 7, 0.35)
			else
				kick(view, 1.35, 7, 0.35)
			end
			if milestone and combo >= BIG and view.gui.Enabled then
				view.flames:Emit(25)
				view.sparks:Emit(15)
			end
		end
		if mine then
			hits = if rank == hitsRank then hits + 1 else 1 -- nouvelle ambiance : sa mélodie part du début
			hitsRank = rank
			if reached > 0 then
				Sounds.play(`ComboStep{rank}` :: any)
			elseif trick then
				Sounds.figure(ComboSteps.pitch(hits, rank), rank)
			else
				Sounds.play(`ComboHit{rank}` :: any, ComboSteps.pitch(hits, rank))
			end
		end
		if trick then
			flashFigure(player, view)
		end
	elseif step < 0 and view.gui.Enabled and player:GetAttribute("SafetyNet") == true then
		crack(view)
	end
end

-- Chaque image : barre de temps, clignotement sur la fin, reflet qui glisse sur le dégradé, rayons qui tournent.
local function tick()
	local now = workspace:GetServerTimeNow()
	local clock = os.clock()
	local shine = (clock * 0.8) % 2 - 1
	ComboFx.step(clock)
	local paused = ReplicatedStorage:GetAttribute("Phase") ~= "Wave" -- hors vague, le combo attend : barre pleine
	for player, view in views do
		if not player.Parent then
			views[player] = nil
			continue
		end
		if not view.gui.Enabled then
			continue
		end
		local total = math.max(view.endsAt - view.startAt, 0.01)
		local left = if paused then total else math.max(view.endsAt - now, 0)
		view.fill.Size = UDim2.fromScale(left / total, 1)
		local blink = not paused and left < WARN and math.floor(clock * 8) % 2 == 0
		view.fill.BackgroundTransparency = if blink then 0.7 else 0
		if player == Players.LocalPlayer then
			local nervous = not paused and left < WARN
			local beat = math.floor(clock * 20)
			view.bar.Position = if nervous
				then UDim2.new(0.5, beat * 7 % (2 * SHAKE + 1) - SHAKE, 1, beat * 13 % (2 * SHAKE + 1) - SHAKE)
				else UDim2.fromScale(0.5, 1)
			local combo = number(player, "Combo")
			local level, missing = ComboSteps.progress(STREAKS, combo)
			local heat = if missing <= HOT and not paused then HOT + 1 - missing else 0
			if view.gauge then
				local color = tierOf(combo + missing).middle -- couleur du palier qui arrive
				local pulse = if heat > 0 then 0.5 + 0.5 * math.sin(clock * (10 + 6 * heat)) else 0
				ComboFx.fillGauge(
					view.gauge,
					view.count.TextBounds.X / 2,
					level,
					color:Lerp(Color3.new(1, 1, 1), 0.7 * pulse)
				)
			end
			if not view.tier.shake then
				-- De plus en plus fort à l'approche du palier.
				view.pop.Position = if heat > 0
					then UDim2.new(0.5, beat * 7 % (2 * heat + 1) - heat, 0.5, beat * 13 % (2 * heat + 1) - heat)
					else UDim2.fromScale(0.5, 0.5)
			end
		end
		for _, gradient in view.gradients do
			gradient.Offset = Vector2.new(0, shine * 0.15)
		end
		local spin = view.tier.halo
		if spin then
			view.halo.Rotation = (clock * spin) % 360
			view.halo.ImageTransparency = 0.15 + 0.15 * math.sin(clock * 3)
		end
		if view.tier.shake then
			-- Tremblement 20 fois par seconde (pas à chaque image : trop nerveux à 120 Hz).
			local beat = math.floor(clock * 20)
			view.pop.Position =
				UDim2.new(0.5, beat * 7 % (2 * SHAKE + 1) - SHAKE, 0.5, beat * 13 % (2 * SHAKE + 1) - SHAKE)
		end
	end
end

-- Grand titre à l'écran : un seul à la fois, le nouveau remplace l'ancien (les combos montent vite).
type Title = {
	holder: Frame,
	scale: UIScale,
	label: TextLabel,
	stroke: UIStroke,
	gradient: UIGradient,
	rays: ImageLabel,
	flash: Frame,
}
local title: Title? = nil
local titleToken = 0
local titleUntil = 0 -- le titre est à l'écran jusque-là

local function titleGui(): Title
	if title then
		return title
	end
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	if title then -- créé par un autre appel pendant l'attente
		return title
	end
	local gui = Instance.new("ScreenGui")
	gui.Name = "ComboTitle"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 25 -- sous les annonces (30)
	gui.Parent = playerGui
	local function visible()
		gui.Enabled = Settings.shown("Combo")
	end
	visible()
	Settings.changed.connect(visible)

	-- Flash plein écran des grands rangs : très court et léger, pour ne pas gêner l'esquive.
	local flash = Instance.new("Frame")
	flash.Name = "Flash"
	flash.Size = UDim2.fromScale(1, 1)
	flash.BorderSizePixel = 0
	flash.BackgroundTransparency = 1
	flash.Parent = gui

	-- Au quart haut de l'écran, plus petit que les annonces : on voit encore le jeu.
	local holder = Instance.new("Frame")
	holder.Name = "Holder"
	holder.BackgroundTransparency = 1
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	holder.Position = UDim2.fromScale(0.5, 0.22)
	holder.Size = UDim2.fromScale(0.6, 0.09)
	holder.Visible = false
	holder.Parent = gui
	local scale = Instance.new("UIScale")
	scale.Parent = holder

	local rays = Instance.new("ImageLabel")
	rays.Name = "Rays"
	rays.BackgroundTransparency = 1
	rays.Image = SPARK
	rays.AnchorPoint = Vector2.new(0.5, 0.5)
	rays.Position = UDim2.fromScale(0.5, 0.5)
	rays.SizeConstraint = Enum.SizeConstraint.RelativeYY
	rays.ZIndex = 0
	rays.Parent = holder

	local label = Instance.new("TextLabel")
	label.Name = "Title"
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Font = Enum.Font.GothamBlack
	label.TextScaled = true
	label.TextColor3 = Color3.new(1, 1, 1)
	label.Parent = holder
	local limit = Instance.new("UITextSizeConstraint")
	limit.MaxTextSize = 64
	limit.Parent = label
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 3
	stroke.Parent = label
	local gradient = Instance.new("UIGradient")
	gradient.Rotation = 90
	gradient.Parent = label

	local made: Title = {
		holder = holder,
		scale = scale,
		label = label,
		stroke = stroke,
		gradient = gradient,
		rays = rays,
		flash = flash,
	}
	title = made
	return made
end

-- Rang 1 (x5) à 9 (x200), puis un de plus tous les 100 (12 à x500). Rang 1 : simple saut. Plus le rang monte : saut plus fort, reflet, rayons de plus en plus grands, flash
-- (rang 7+ : x100 et plus), tremblement au machiavélique, geste du palier dès x150 (ComboFx). Durée qui s'allonge un peu avec le rang.
local function showTitle(milestone: number)
	if not Settings.shown("Combo") then
		return -- combos masqués dans les Réglages : rien à animer
	end
	local rank = if milestone > 200
		then 9 + (math.min(milestone, LAST) - 200) / 100
		else table.find(STREAKS, milestone) or 1
	local tier = tierOf(milestone)
	local t = titleGui()
	titleToken += 1
	local token = titleToken
	local duration = 1.1 + 0.12 * rank
	titleUntil = os.clock() + duration

	-- Des tweens (et pas des affectations) : ils remplacent le fondu du titre précédent s'il tourne encore.
	local snap = TweenInfo.new(0.05)
	t.label.Text = Texts.ComboStreaks[milestone] or `{Texts.ComboStreaks[LAST]} x{milestone}`
	t.gradient.Color = sequence(tier)
	t.stroke.Color = tier.stroke
	ComboFx.set(t.holder, nil) -- même palier que le titre précédent : l'effet repart du début (ailes qui s'ouvrent)
	ComboFx.set(t.holder, tier.style)
	ComboFx.power(t.holder, 0)
	TweenService:Create(t.label, snap, { TextTransparency = 0 }):Play()
	TweenService:Create(t.stroke, snap, { Transparency = 0 }):Play()
	t.holder.Position = UDim2.fromScale(0.5, 0.22)
	t.holder.Rotation = if rank >= 4 then (if math.random() < 0.5 then -6 else 6) else 0
	t.holder.Visible = true
	t.scale.Scale = math.min(0.3 + 0.25 * rank, 1.8) -- les grands rangs arrivent de plus près (de plus gros), sans remplir l'écran
	TweenService
		:Create(
			t.scale,
			TweenInfo.new(0.35 + 0.05 * rank, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
			{ Scale = 1 }
		)
		:Play()
	TweenService:Create(t.holder, TweenInfo.new(0.4, Enum.EasingStyle.Back), { Rotation = 0 }):Play()

	-- Reflet qui traverse le texte (dès x20).
	t.gradient.Offset = Vector2.new(0, if rank >= 3 then -1 else 0)
	TweenService:Create(t.gradient, TweenInfo.new(if rank >= 3 then 0.6 else 0.05, Enum.EasingStyle.Quad), {
		Offset = Vector2.zero,
	}):Play()

	-- Rayons qui tournent derrière (dès x20), plus grands et plus visibles avec le rang.
	t.rays.Visible = rank >= 3
	t.rays.ImageColor3 = tier.middle
	TweenService:Create(t.rays, snap, { ImageTransparency = math.max(0.65 - 0.07 * rank, 0.05) }):Play()
	t.rays.Rotation = 0
	t.rays.Size = UDim2.fromScale(0.5, 0.5)
	local raySize = 1.5 + 0.45 * rank
	TweenService:Create(
		t.rays,
		TweenInfo.new(0.5, Enum.EasingStyle.Quart, Enum.EasingDirection.Out),
		{ Size = UDim2.fromScale(raySize, raySize) }
	):Play()
	TweenService:Create(
		t.rays,
		TweenInfo.new(duration, Enum.EasingStyle.Linear),
		{ Rotation = (if tier.shake then -1 else 1) * 40 * rank }
	):Play()

	-- Flash léger de la couleur du palier (x100 et plus).
	if rank >= 7 then
		t.flash.BackgroundColor3 = tier.flash or tier.top
		t.flash.BackgroundTransparency = if tier.flash then 0.45 else 0.6
		TweenService:Create(t.flash, TweenInfo.new(0.45, Enum.EasingStyle.Quad), { BackgroundTransparency = 1 }):Play()
	end

	-- Tremblement du titre machiavélique.
	if tier.shake then
		task.spawn(function()
			local stop = os.clock() + duration
			while titleToken == token and os.clock() < stop do
				t.holder.Position = UDim2.new(0.5, math.random(-4, 4), 0.22, math.random(-4, 4))
				task.wait(0.05)
			end
		end)
	end

	task.delay(duration, function()
		if titleToken ~= token then
			return
		end
		local fade = TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		TweenService:Create(t.label, fade, { TextTransparency = 1 }):Play()
		TweenService:Create(t.stroke, fade, { Transparency = 1 }):Play()
		TweenService:Create(t.rays, fade, { ImageTransparency = 1 }):Play()
		TweenService:Create(t.scale, fade, { Scale = 1.15 }):Play()
		task.wait(0.25)
		if titleToken == token then
			t.holder.Visible = false
			ComboFx.set(t.holder, nil)
		end
	end)
end

-- Mon combo retombe : mon titre s'en va tout de suite (il ne chevauche pas « Combo brisé ! »).
local function hideTitle()
	if title and os.clock() < titleUntil then
		titleToken += 1
		titleUntil = 0
		title.holder.Visible = false
		ComboFx.set(title.holder, nil)
	end
end

-- Couleurs d'un combo, pour Controllers/ComboEnd.
local function paint(combo: number): (ColorSequence, Color3, Color3, ComboFx.Style?)
	local tier = tierOf(combo)
	local style: ComboFx.Style? = if tier.style then tier.style else tier.aura
	return sequence(tier), tier.stroke, tier.middle, style
end

-- Mon combo est fini en pleine vague : il se brise s'il a été touché, puis son total défile s'il en vaut la peine.
local function finish(combo: number, broken: boolean)
	local view = views[Players.LocalPlayer]
	local head = view and view.gui.Parent
	local visible = Settings.shown("Combo") and Players.LocalPlayer:GetAttribute("Alive") ~= false -- dernier cœur : l'élimination prend toute la place
	local total = combo >= TOTAL_FROM and visible
	if broken and not total then
		Announcer.show(Texts.ComboBroken) -- sinon le total le dit déjà, au même endroit de l'écran
	end
	if (broken or total) and visible and head and head:IsA("BasePart") then
		ComboEnd.play(head, combo, view.gui.Size, view.gui.StudsOffset, broken, total, paint, function()
			show(Players.LocalPlayer, 0, 0) -- le compteur du combo suivant, s'il a déjà commencé
		end)
		view.gui.Enabled, view.flames.Enabled, view.sparks.Enabled = false, false, false
	end
end

local function watch(player: Player)
	local previous = number(player, "Combo")
	local lastTrick = number(player, "LastTrickAt")
	player.CharacterAdded:Connect(function(character)
		character:WaitForChild("Head", 5)
		show(player, 0, previous) -- réapparition : le compteur revient sur la nouvelle tête
	end)
	-- Le délai repart à plein à la reprise d'une vague, sans que Combo change.
	player:GetAttributeChangedSignal("ComboUntil"):Connect(function()
		local view = views[player]
		local endsAt = number(player, "ComboUntil")
		if view and endsAt > view.endsAt then
			view.startAt = workspace:GetServerTimeNow()
			view.endsAt = endsAt
		end
	end)
	player:GetAttributeChangedSignal("Combo"):Connect(function()
		local combo = number(player, "Combo")
		local current = views[player]
		local endsAt = if current then current.endsAt else 0
		if combo > previous then
			endsAt = number(player, "ComboUntil")
			local view = viewOf(player)
			if view then
				view.startAt = workspace:GetServerTimeNow()
				view.endsAt = endsAt
			end
			if player == Players.LocalPlayer then
				if combo >= BIG then
					ComboEnd.stop()
				end
			end
			-- Rejoué si le joueur perd son combo et remonte.
			local best = ComboSteps.crossed(STREAKS, previous, combo)
			if best > 0 and player == Players.LocalPlayer then
				showTitle(best)
			end
		elseif combo == 0 and player == Players.LocalPlayer then
			hideTitle()
		end
		if combo == 0 and player == Players.LocalPlayer then
			hits = 0
			if previous >= BIG and ReplicatedStorage:GetAttribute("Phase") == "Wave" then
				-- Remis à zéro bien avant la fin du délai, en pleine vague : c'est une touche (pas le temps écoulé, ni le
				-- retour à la salle d'attente).
				local broken = workspace:GetServerTimeNow() < endsAt - 0.3
				task.defer(finish, previous, broken) -- après Alive, écrit juste ensuite par le serveur
			end
		end
		-- Esquive en figure : le serveur publie LastTrickAt juste avant Combo.
		local trickAt = number(player, "LastTrickAt")
		local trick = combo > previous and trickAt > lastTrick
		lastTrick = trickAt
		show(player, combo - previous, previous, trick)
		previous = combo
	end)
end

-- Couleurs du palier de ce combo (Controllers/TopCombos) : le texte, puis ses flammes.
function Combo.colors(combo: number): (ColorSequence, ColorSequence)
	local tier = tierOf(combo)
	return ColorSequence.new(tier.top, tier.middle), ColorSequence.new(tier.middle, tier.bottom)
end

-- Aussi pour les « Parfait » d'affilée de l'arène libre (Controllers/PerfectParty).
Combo.paint = paint

function Combo.start()
	Players.PlayerRemoving:Connect(function(player)
		views[player] = nil
		figureShownAt[player] = nil
	end)
	Players.PlayerAdded:Connect(watch)
	for _, player in Players:GetPlayers() do
		watch(player)
	end
	Settings.changed.connect(function()
		if not Settings.shown("Combo") then
			ComboEnd.stop()
		end
		for player in views do
			show(player, 0, 0) -- masquer ou remettre les compteurs tout de suite
		end
	end)
	RunService.Heartbeat:Connect(tick)
end

return Combo
