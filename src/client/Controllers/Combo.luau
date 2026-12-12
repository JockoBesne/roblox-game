--!strict
-- Affichage des combos (GAME.md, section 5 ; issue #107) : compteur façon casino au-dessus de la tête de chaque joueur.
-- - « COMBO » + « xN » en grand, dégradé qui brille ; il grossit un tout petit peu à chaque figure et saute à chaque
--   point gagné (plus fort aux paliers x5, x10, x15, x20).
-- - x5 : feu orange derrière le compteur. x10 : feu bleu. Les flammes montent avec le combo.
-- - Barre de temps sous le compteur : le combo retombe quand elle est vide (Config.Combo.Time, sans nouvelle figure) ;
--   elle clignote sur la fin, pour donner envie de ne pas le perdre.
-- - Annonces à tout le serveur aux paliers x5, x10 et x15 ; « Combo brisé ! » quand une balle casse mon gros combo.
-- Lit les attributs Combo et ComboUntil écrits par le serveur (Systems/Combo). Affichage seulement.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Announcer = require(script.Parent.Announcer)
local Sounds = require(script.Parent.Sounds)
local Config = require(ReplicatedStorage.Shared.Config)
local Texts = require(ReplicatedStorage.Shared.Texts)

local Combo = { Place = "Match" } -- partie seulement (Shared/Bootstrap)

-- Réglages visuels (le graphiste peut les ajuster ici).
local BIG = 5 -- à partir de là : feu, et perdre son combo sur une touche est annoncé
local BLUE = 10 -- feu bleu à partir de là
local SIZE = Vector2.new(4.5, 2.4) -- studs, au combo 1
local GROW = 0.04 -- taille en plus par point de combo…
local GROW_CAP = 25 -- …jusqu'à ce combo
local WARN = 2 -- secondes restantes où la barre clignote
local MILESTONES = { [5] = true, [10] = true, [15] = true, [20] = true }
local FIRE = "rbxasset://textures/particles/fire_main.dds"
local FIGURE_SHOWN = 1 -- secondes où « FIGURE ×2 ! » remplace « COMBO »

type Tier = { top: Color3, middle: Color3, bottom: Color3 }
local COOL: Tier = {
	top = Color3.fromRGB(255, 255, 255),
	middle = Color3.fromRGB(150, 230, 255),
	bottom = Color3.fromRGB(60, 170, 255),
}
local FLAME: Tier = {
	top = Color3.fromRGB(255, 245, 150),
	middle = Color3.fromRGB(255, 150, 20),
	bottom = Color3.fromRGB(230, 40, 0),
}
local BLUE_FLAME: Tier = {
	top = Color3.fromRGB(235, 250, 255),
	middle = Color3.fromRGB(80, 200, 255),
	bottom = Color3.fromRGB(30, 70, 255),
}

type View = {
	gui: BillboardGui,
	pop: Frame,
	gradients: { UIGradient },
	fill: Frame,
	flames: ParticleEmitter,
	startAt: number,
	endsAt: number,
}

local views: { [Player]: View } = {}

local function tierOf(combo: number): Tier
	return if combo >= BLUE then BLUE_FLAME elseif combo >= BIG then FLAME else COOL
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

local function textLabel(parent: Instance, name: string, y: number, height: number, gradients: { UIGradient })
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
	stroke.Color = Color3.fromRGB(25, 10, 30)
	stroke.Parent = text
	local gradient = Instance.new("UIGradient")
	gradient.Rotation = 90
	gradient.Parent = text
	table.insert(gradients, gradient)
	text.Parent = parent
	return text
end

-- Compteur et flammes, créés une fois par tête (refaits à la réapparition).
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

	local gradients: { UIGradient } = {}
	textLabel(pop, "Label", 0, 0.28, gradients).Text = Texts.ComboLabel
	textLabel(pop, "Count", 0.22, 0.66, gradients)

	local bar = Instance.new("Frame")
	bar.Name = "Bar"
	bar.AnchorPoint = Vector2.new(0.5, 1)
	bar.Position = UDim2.fromScale(0.5, 1)
	bar.Size = UDim2.fromScale(0.7, 0.07)
	bar.BackgroundColor3 = Color3.fromRGB(25, 10, 30)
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
	local anchor = head:FindFirstChild("ComboFlames")
	if not (anchor and anchor:IsA("Attachment")) then
		local made = Instance.new("Attachment")
		made.Name = "ComboFlames"
		made.Position = Vector3.new(0, 2.4, 0)
		made.Parent = head
		anchor = made
	end
	local flames = Instance.new("ParticleEmitter")
	flames.Texture = FIRE
	flames.LightEmission = 1
	flames.Brightness = 2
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

	-- Réapparition : le délai continue (ancien affichage), sinon on le relit sur le joueur.
	local old = views[player]
	local endsAt = if old then old.endsAt else number(player, "ComboUntil")
	local made: View = {
		gui = gui,
		pop = pop,
		gradients = gradients,
		fill = fill,
		flames = flames,
		startAt = if old then old.startAt else workspace:GetServerTimeNow(),
		endsAt = endsAt,
	}
	views[player] = made
	return made
end

local figureShownAt: { [Player]: number } = {}

-- « FIGURE ×2 ! » à la place de « COMBO » un court instant.
local function flashFigure(player: Player, view: View)
	local label = view.pop:FindFirstChild("Label")
	if not (label and label:IsA("TextLabel")) then
		return
	end
	local shownAt = os.clock()
	figureShownAt[player] = shownAt
	label.Text = Texts.ComboFigure
	task.delay(FIGURE_SHOWN, function()
		if figureShownAt[player] == shownAt then
			label.Text = Texts.ComboLabel
		end
	end)
end

-- `step` : points gagnés d'un coup (0 = simple remise à jour, sans saut). `trick` : esquive en figure (×2).
local function show(player: Player, step: number, previous: number, trick: boolean?)
	local combo = number(player, "Combo")
	local view = if combo > 0 then viewOf(player) else views[player]
	if not view then
		return
	end
	view.gui.Enabled = combo > 0
	if combo <= 0 then
		view.flames.Rate = 0
		return
	end
	local count = view.pop:FindFirstChild("Count")
	if count and count:IsA("TextLabel") then
		count.Text = string.format(Texts.ComboMultiplier, combo)
	end
	local tier = tierOf(combo)
	for _, gradient in view.gradients do
		gradient.Color = sequence(tier)
	end
	local scale = 1 + GROW * math.min(combo, GROW_CAP)
	view.gui.Size = UDim2.fromScale(SIZE.X * scale, SIZE.Y * scale)

	-- Flammes : rien avant x5, puis de plus en plus hautes et denses.
	local heat = math.clamp(combo - BIG + 1, 0, GROW_CAP)
	view.flames.Rate = if combo >= BIG then 14 + 2 * heat else 0
	view.flames.Color = sequence(tier)
	view.flames.Lifetime = NumberRange.new(0.35 + 0.015 * heat, 0.6 + 0.025 * heat)
	view.flames.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1.2 + 0.05 * heat),
		NumberSequenceKeypoint.new(0.4, 1.6 + 0.06 * heat),
		NumberSequenceKeypoint.new(1, 0.3),
	})

	if step > 0 then
		local milestone = false
		for m in MILESTONES do
			if previous < m and combo >= m then
				milestone = true
			end
		end
		local kick = if milestone then 1.9 else 1.35
		view.pop.Size = UDim2.fromScale(kick, kick)
		view.pop.Rotation = (if math.random() < 0.5 then -1 else 1) * (if milestone then 14 else 7)
		TweenService:Create(
			view.pop,
			TweenInfo.new(if milestone then 0.6 else 0.35, Enum.EasingStyle.Elastic, Enum.EasingDirection.Out),
			{ Size = UDim2.fromScale(1, 1), Rotation = 0 }
		):Play()
		if milestone and combo >= BIG then
			view.flames:Emit(25)
		end
		if trick then
			flashFigure(player, view)
		end
		if player == Players.LocalPlayer then
			if milestone then
				Sounds.play("Milestone")
			elseif trick then
				Sounds.play("Figure")
			else
				Sounds.play("Graze", 1 + Config.Sounds.GrazeRise * math.min(combo, Config.Sounds.GrazeRiseCap))
			end
		end
	end
end

-- Chaque image : barre de temps, clignotement sur la fin, reflet qui glisse sur le dégradé.
local function tick()
	local now = workspace:GetServerTimeNow()
	local shine = (os.clock() * 0.8) % 2 - 1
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
		local blink = not paused and left < WARN and math.floor(os.clock() * 8) % 2 == 0
		view.fill.BackgroundTransparency = if blink then 0.7 else 0
		for _, gradient in view.gradients do
			gradient.Offset = Vector2.new(0, shine * 0.15)
		end
	end
end

local announced: { [Player]: number } = {} -- plus haut palier déjà annoncé par joueur dans la manche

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
			-- Plus haut palier franchi (deux figures dans la même image peuvent sauter le palier exact).
			for milestone, streak in Texts.ComboStreaks do
				if milestone > (announced[player] or 0) and milestone > previous and milestone <= combo then
					announced[player] = milestone
					Announcer.show(string.format(streak, player.DisplayName))
				end
			end
		elseif combo == 0 and previous >= BIG and player == Players.LocalPlayer then
			-- Remis à zéro bien avant la fin du délai, en pleine vague : c'est une touche (pas le temps
			-- écoulé, ni le retour à la salle d'attente).
			if ReplicatedStorage:GetAttribute("Phase") == "Wave" and workspace:GetServerTimeNow() < endsAt - 0.3 then
				Announcer.show(Texts.ComboBroken)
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

function Combo.start()
	ReplicatedStorage:GetAttributeChangedSignal("Phase"):Connect(function()
		if ReplicatedStorage:GetAttribute("Phase") == "Starting" then
			table.clear(announced)
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		announced[player] = nil
		views[player] = nil
		figureShownAt[player] = nil
	end)
	Players.PlayerAdded:Connect(watch)
	for _, player in Players:GetPlayers() do
		watch(player)
	end
	RunService.Heartbeat:Connect(tick)
end

return Combo
