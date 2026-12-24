--!strict
-- Arène libre (#224) : bouton S'ENTRAÎNER / ARRÊTER, XP gagnée, et l'haltère à remplir : une jauge en forme de barre
-- chargée, puis les haltères voisins, chacun avec sa progression. Le serveur compte (Systems/Exercise, attributs Exercise* du Player) ; ici, on joue la boucle du mouvement et on
-- avance le compteur d'un cran à chaque répétition vue (repère « Rep » de l'animation), recalé sur le serveur.
-- Le petit jeu des orbes et le mode furie : Controllers/ExerciseGame.
-- Bouger ou sauter arrête l'exercice. Le personnage se tourne vers la caméra, qui reste au joueur.
-- Roblox déconnecte après 20 min sans rien toucher : message à Config.Training.Free.IdleWarning.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Animations = require(script.Parent.Animations)
local Cartoon = require(script.Parent.Cartoon)
local Config = require(ReplicatedStorage.Shared.Config)
local ExerciseAd = require(script.Parent.ExerciseAd)
local ExerciseFx = require(script.Parent.ExerciseFx)
local ExerciseGame = require(script.Parent.ExerciseGame)
local ExerciseGear = require(script.Parent.ExerciseGear)
local Net = require(ReplicatedStorage.Shared.Net)
local Reps = require(ReplicatedStorage.Shared.Util.Reps)
local Texts = require(ReplicatedStorage.Shared.Texts)
local XPBar = require(script.Parent.XPBar)

local T = Texts.Training
local FREE = Config.Training.Free
local ZOOM = 12 -- studs : pendant l'exercice, la caméra peut venir plus près que d'habitude
local SIDE = math.rad(17) -- de trois quarts, pas tout à fait de face
local GRACE = 0.4 -- s après le départ : la touche encore enfoncée n'arrête pas l'exercice
local LOAD = 10 -- s : au-delà, l'exercice continue sans attendre l'animation
local RESYNC = 16 -- répétitions d'écart avec le serveur avant de recaler le compteur (la furie est comptée d'avance)
local POP = TweenInfo.new(0.18, Enum.EasingStyle.Back, Enum.EasingDirection.Out)

local CARDS = 5 -- haltères montrés sous la jauge, celui en cours au milieu
local PLATES = { 64, 52, 38 } -- hauteur des disques au bout de la jauge, du plus grand au plus petit

local FILL = TweenInfo.new(0.5, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)

local ExerciseView = { Place = "Match" } -- partie seulement (Shared/Bootstrap)

local player = Players.LocalPlayer
local active: AnimationTrack? = nil -- boucle en cours
local run = 0 -- numéro de l'exercice : la boucle est la même d'une fois à l'autre, ce qui attendait s'arrête s'il a changé
local links: { RBXScriptConnection } = {}
local startedAt = 0
local shown = 0 -- répétitions affichées
local tier = 0
local fury = false
local boosted = 0 -- répétitions des pubs déjà montrées
local refresh: () -> () = function() end
local pop: () -> () = function() end

local function number(name: string): number
	local value = player:GetAttribute(name)
	return if typeof(value) == "number" then value else 0
end

local function theme(): string
	return Config.Arena.Order[ReplicatedStorage:GetAttribute("Arena") :: number]
end

-- Compte du serveur, exercice en cours compris.
local function counted(): number
	local since = player:GetAttribute("ExerciseSince")
	if typeof(since) ~= "number" or player:GetAttribute("ExerciseLimit") == true then
		return number("ExerciseReps")
	end
	return Reps.live(number("ExerciseReps"), since, workspace:GetServerTimeNow())
end

-- Vitesse de la boucle : celle de l'haltère, doublée en furie.
local function pace()
	if active then
		active:AdjustSpeed(FREE.RepSeconds / Reps.seconds(shown) * (if fury then FREE.FurySpeed else 1))
	end
end

-- Le compteur avance ; s'il franchit un palier, nouvel haltère.
local function advance(character: Model, reps: number)
	shown += reps
	local real = counted()
	if player:GetAttribute("ExerciseLimit") == true or math.abs(shown - real) > RESYNC then
		shown = real
	end
	if Reps.tier(shown) > tier then
		tier = Reps.tier(shown)
		pace()
		ExerciseFx.grow(character, tier)
		ExerciseFx.hold(character, theme(), tier)
		ExerciseFx.glow(character, tier, fury)
		ExerciseFx.party(character, tier)
		ExerciseGame.reveal(tier)
	end
	refresh()
	pop()
end

local function onRep()
	local character = player.Character
	if not (active and character) then
		return
	end
	advance(character, 1)
	ExerciseFx.rep(character, shown, tier, fury)
end

local function onHit(perfect: boolean, reps: number)
	local character = player.Character
	if active and character then
		Net.fireServer("ExerciseHit", perfect)
		ExerciseFx.charge(character, tier)
		advance(character, reps)
	end
end

-- Une pub vue jusqu'au bout : le serveur vient d'ajouter ses répétitions.
local function onBoost()
	local character = player.Character
	local total = number("ExerciseBoost")
	local reps = total - boosted
	boosted = total
	if active and character then
		ExerciseFx.charge(character, tier)
		advance(character, reps)
	end
end

-- Mode furie : la boucle accélère et tout s'embrase, jusqu'à l'heure donnée par le serveur.
local function setFury(on: boolean)
	local character = player.Character
	if on == fury or not character then
		return
	end
	fury = on
	if active then
		pace()
		ExerciseFx.glow(character, tier, on)
	end
	ExerciseGame.setFury(on)
	refresh()
end

local function onFury()
	local left = number("ExerciseFury") - workspace:GetServerTimeNow()
	if active and left > 0 and not fury then
		setFury(true)
		local mine = run
		task.delay(left, function()
			if run == mine then
				setFury(false)
			end
		end)
	end
end

-- Le personnage se tourne vers la caméra, un peu de côté : on le voit de face sans toucher à la vue du joueur (sur
-- téléphone, Roblox remet aussitôt sa propre orientation). Il est figé par le serveur : ici, affichage seulement.
local function frame(root: BasePart)
	local toCamera = -workspace.CurrentCamera.CFrame.LookVector * Vector3.new(1, 0, 1)
	if toCamera.Magnitude > 0.01 then
		root.CFrame = CFrame.lookAlong(root.Position, toCamera.Unit) * CFrame.Angles(0, SIDE, 0)
	end
	-- Le zoom appartient aux scripts de caméra de Roblox : on le force un instant par ses bornes.
	local far = player.CameraMaxZoomDistance
	local zoom = ZOOM * ExerciseGear.size(tier)
	player.CameraMinZoomDistance = zoom
	player.CameraMaxZoomDistance = zoom
	task.delay(0.1, function()
		player.CameraMaxZoomDistance = far
	end)
end

local function begin()
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local name = FREE.Arenas[theme()]
	if active or not (character and root and root:IsA("BasePart") and name) then
		return
	end
	startedAt = os.clock()
	shown = counted()
	tier = Reps.tier(shown)
	local track = Animations.loop(name :: any)
	if not track then
		return -- animation absente : le compteur du serveur tourne quand même
	end
	frame(root)
	active = track
	run += 1
	local mine = run
	pace()
	table.insert(links, track:GetMarkerReachedSignal("Rep"):Connect(onRep))
	-- Un autre geste l'a coupée : on arrête l'exercice.
	table.insert(
		links,
		track.Stopped:Once(function()
			if run == mine then
				Net.fireServer("StopExercise")
			end
		end)
	)
	task.spawn(function()
		-- La première fois, l'animation se télécharge : sans elle, les bras sont baissés et la barre serait à la taille.
		local limit = os.clock() + LOAD
		while track.Length == 0 and run == mine and os.clock() < limit do
			task.wait()
		end
		task.wait(0.35) -- les bras sont en place
		if run == mine and player.Character == character then
			shown = counted() -- le serveur a compté pendant l'attente
			tier = Reps.tier(shown)
			refresh()
			ExerciseFx.grow(character, tier)
			ExerciseFx.plant(character)
			ExerciseFx.hold(character, theme(), tier)
			ExerciseFx.glow(character, tier, false)
			ExerciseGame.setTier(tier)
			ExerciseGame.start(onHit)
			ExerciseAd.start()
		end
	end)
end

local function finish()
	local track = active
	active = nil
	run += 1
	for _, link in links do
		link:Disconnect()
	end
	table.clear(links)
	if track then
		track:Stop(0.25)
	end
	fury = false
	ExerciseGame.stop()
	ExerciseAd.stop()
	ExerciseFx.stop()
	player.CameraMinZoomDistance = Config.Camera.MinZoom
	shown = counted()
end

local function onSince()
	if player:GetAttribute("ExerciseSince") ~= nil then
		begin()
	else
		finish()
	end
	refresh()
end

local function interrupt()
	if player:GetAttribute("ExerciseSince") ~= nil and os.clock() - startedAt > GRACE then
		Net.fireServer("StopExercise")
	end
end

local function watch(character: Model)
	local humanoid = character:WaitForChild("Humanoid", 10)
	if humanoid and humanoid:IsA("Humanoid") then
		humanoid:GetPropertyChangedSignal("MoveDirection"):Connect(function()
			if humanoid.MoveDirection.Magnitude > 0.1 then
				interrupt()
			end
		end)
	end
end

local function build(): ScreenGui
	local gui = Instance.new("ScreenGui")
	gui.Name = "Exercise"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 8
	gui.IgnoreGuiInset = true -- jauges tout en haut : sur téléphone, elles cacheraient sa tête
	gui.Parent = player:WaitForChild("PlayerGui")
	local scale = Instance.new("UIScale")
	scale.Scale = if workspace.CurrentCamera.ViewportSize.Y < 500 then 0.62 else 1
	scale.Parent = gui

	local top = Instance.new("Frame")
	top.Name = "Gear"
	top.AnchorPoint = Vector2.new(0.5, 0)
	top.Position = UDim2.new(0.5, 0, 0, 8)
	top.Size = UDim2.fromOffset(660, 200)
	top.BackgroundTransparency = 1
	top.Parent = gui
	local bounce = Instance.new("UIScale")
	bounce.Parent = top
	local name = Cartoon.label(top, "Name", "", 40, nil, 4)
	name.Size = UDim2.new(1, 0, 0, 44)

	-- La jauge est une barre d'haltère : la progression entre les disques.
	local bar = Instance.new("Frame")
	bar.Name = "Bar"
	bar.AnchorPoint = Vector2.new(0.5, 0.5)
	bar.Position = UDim2.new(0.5, 0, 0, 80)
	bar.Size = UDim2.fromOffset(440, 34)
	bar.ZIndex = 3
	bar.Parent = top
	Cartoon.paint(bar, Cartoon.WINDOW)
	Cartoon.corner(bar, UDim.new(0.5, 0))
	Cartoon.outline(bar, 4)
	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.Size = UDim2.fromScale(0, 1)
	fill.ZIndex = 4
	fill.Parent = bar
	Cartoon.corner(fill, UDim.new(0.5, 0))
	local tip = ExerciseGear.sprite(fill, ExerciseGear.GLOW, UDim2.fromOffset(90, 90), Color3.new(1, 1, 1), 0.2, 5)
	tip.Position = UDim2.new(1, -8, 0.5, 0)
	local goal = Cartoon.label(bar, "Goal", "", 22, nil, 3)
	goal.Size = UDim2.fromScale(1, 1)
	goal.ZIndex = 6
	local tinted: { Frame } = { fill }
	for _, way in { -1, 1 } do
		for i, height in PLATES do
			local plate = Instance.new("Frame")
			plate.Name = "Plate"
			plate.AnchorPoint = Vector2.new(0.5, 0.5)
			plate.Position = UDim2.new(0.5, way * (212 + i * 19), 0.5, 0)
			plate.Size = UDim2.fromOffset(17, height)
			plate.ZIndex = 6 - i
			plate.Parent = bar
			Cartoon.corner(plate, UDim.new(0, 7))
			Cartoon.outline(plate, 3)
			table.insert(tinted, plate)
		end
	end

	local owned = Cartoon.label(top, "Owned", "", 20, Cartoon.MUTED, 2)
	owned.Position = UDim2.fromOffset(0, 128)
	owned.Size = UDim2.fromOffset(112, 50)
	local count = Cartoon.label(top, "Reps", "", 20, Cartoon.MUTED, 2)
	count.Position = UDim2.new(1, -112, 0, 128)
	count.Size = UDim2.fromOffset(112, 50)

	-- Haltères voisins : le vrai modèle, en ombre tant qu'il n'est pas gagné, et sa progression dessous.
	local cards = Instance.new("Frame")
	cards.Name = "Cards"
	cards.AnchorPoint = Vector2.new(0.5, 0)
	cards.Position = UDim2.new(0.5, 0, 0, 122)
	cards.Size = UDim2.fromOffset(CARDS * 86, 70)
	cards.BackgroundTransparency = 1
	cards.Parent = top
	local current: Frame? = nil -- progression de la carte de l'haltère en cours
	local drawn = -1
	local function draw(at: number)
		drawn = at
		cards:ClearAllChildren()
		local first = math.clamp(at - CARDS // 2, 0, #FREE.Tiers + 1 - CARDS)
		for i = 0, CARDS - 1 do
			local tierShown = first + i
			local pair = ExerciseGear.colors(tierShown)
			local card = Instance.new("Frame")
			card.Name = "Card" .. tierShown
			card.Position = UDim2.fromOffset(i * 86 + 4, 0)
			card.Size = UDim2.fromOffset(78, 50)
			card.Parent = cards
			Cartoon.paint(card, Cartoon.ROW)
			Cartoon.corner(card, UDim.new(0, 12))
			Cartoon.outline(card, 3, if tierShown == at then pair[1] else nil)
			local model = ExerciseGear.build(tierShown)
			local view = Instance.new("ViewportFrame")
			view.Size = UDim2.fromScale(1, 1)
			view.BackgroundTransparency = 1
			view.Ambient = Color3.fromRGB(190, 190, 200)
			view.LightColor = Color3.new(1, 1, 1)
			view.ImageColor3 = if tierShown <= at then Color3.new(1, 1, 1) else Color3.fromRGB(26, 18, 52)
			view.ZIndex = 2
			view.Parent = card
			local camera = Instance.new("Camera")
			camera.FieldOfView = 30
			local width = (model.PrimaryPart :: BasePart).Size.X
			camera.CFrame = CFrame.lookAt(Vector3.new(0.45, 0.3, 1).Unit * width * 1.25, Vector3.zero)
			camera.Parent = view
			view.CurrentCamera = camera
			model.Parent = view
			local track = Instance.new("Frame")
			track.Name = "Track"
			track.Position = UDim2.fromOffset(i * 86 + 8, 58)
			track.Size = UDim2.fromOffset(70, 9)
			track.BackgroundColor3 = Cartoon.INK
			track.Parent = cards
			Cartoon.corner(track, UDim.new(0.5, 0))
			local done = Instance.new("Frame")
			done.Name = "Fill"
			done.Size = UDim2.fromScale(if tierShown < at then 1 else 0, 1)
			done.Parent = track
			Cartoon.corner(done, UDim.new(0.5, 0))
			Cartoon.paint(done, pair, true)
			if tierShown == at then
				current = done
			end
		end
	end

	local xp = Cartoon.label(gui, "XP", "", 30, Cartoon.GREEN[1], 3)
	xp.AnchorPoint = Vector2.new(0.5, 1)
	xp.Position = UDim2.new(0.5, 0, 1, -136)
	xp.Size = UDim2.fromOffset(620, 34)

	-- Jauge de furie : un cran par orbe touché.
	local gauge = Instance.new("Frame")
	gauge.Name = "Energy"
	gauge.AnchorPoint = Vector2.new(0.5, 1)
	gauge.Position = UDim2.new(0.5, 0, 1, -102)
	gauge.Size = UDim2.fromOffset(330, 26)
	gauge.Parent = gui
	Cartoon.paint(gauge, Cartoon.WINDOW)
	Cartoon.corner(gauge, UDim.new(0.5, 0))
	Cartoon.outline(gauge, 4)
	local charge = Instance.new("Frame")
	charge.Name = "Fill"
	charge.Size = UDim2.fromScale(0, 1)
	charge.Parent = gauge
	Cartoon.corner(charge, UDim.new(0.5, 0))
	Cartoon.paint(charge, { Color3.fromHex("ffb52e"), Color3.fromHex("e0262e") }, true)
	Cartoon.label(gauge, "Label", T.Energy, 18, nil, 2).ZIndex = 3

	local button = Cartoon.button(gui, "Train", T.Start, Cartoon.GREEN, 34)
	button.AnchorPoint = Vector2.new(0.5, 1)
	button.Position = UDim2.new(0.5, 0, 1, -24)
	button.Size = UDim2.fromOffset(270, 66)
	button.Activated:Connect(function()
		Net.fireServer(if player:GetAttribute("ExerciseSince") ~= nil then "StopExercise" else "StartExercise")
	end)

	local idle = Cartoon.label(gui, "Idle", T.Idle, 34, Cartoon.YELLOW[1], 3)
	idle.AnchorPoint = Vector2.new(0.5, 0.5)
	idle.Position = UDim2.fromScale(0.5, 0.36)
	idle.Size = UDim2.fromOffset(760, 84)
	idle.Visible = false
	player.Idled:Connect(function(seconds: number)
		idle.Visible = seconds >= FREE.IdleWarning
	end)
	UserInputService.InputBegan:Connect(function()
		idle.Visible = false
	end)

	ExerciseAd.build(gui)

	function pop()
		bounce.Scale = 1.04
		TweenService:Create(bounce, POP, { Scale = 1 }):Play()
	end
	function refresh()
		local loaded = player:GetAttribute("ExerciseReps") ~= nil
		gui.Enabled = ReplicatedStorage:GetAttribute("Phase") == "Free" and loaded
		if not gui.Enabled then
			return
		end
		local training = player:GetAttribute("ExerciseSince") ~= nil
		Cartoon.setText(button, if training then T.Stop else T.Start)
		Cartoon.paint(button, if training then Cartoon.RED else Cartoon.GREEN, true)
		gauge.Visible = training
		local energy = if fury then 1 else number("ExerciseEnergy") / FREE.FuryHits
		TweenService:Create(charge, POP, { Size = UDim2.fromScale(energy, 1) }):Play()
		local reps = if active then shown else counted()
		local now = Reps.tier(reps)
		local nextAt = Reps.nextAt(reps)
		local before = FREE.Tiers[now] or 0
		local done = if nextAt then (reps - before) / (nextAt - before) else 1
		if now ~= drawn then
			draw(now)
			local pair = ExerciseGear.colors(now)
			for _, piece in tinted do
				Cartoon.paint(piece, pair, true)
			end
			name.Text = T.Gear[now + 1]
			name.TextColor3 = pair[1]
			owned.Text = string.format(T.GearCount, now + 1, #T.Gear)
			fill.Size = UDim2.fromScale(0, 1)
		end
		goal.Text = if nextAt
			then string.format(T.GearReps, XPBar.spaced(reps - before), XPBar.spaced(nextAt - before))
			else T.GearMax
		count.Text = string.format(T.TotalReps, XPBar.spaced(reps))
		TweenService:Create(fill, FILL, { Size = UDim2.fromScale(done, 1) }):Play()
		if current then
			current.Size = UDim2.fromScale(done, 1)
		end
		local gained = number("ExerciseXP")
		if player:GetAttribute("ExerciseLimit") == true then
			xp.Text = T.FreeLimit
		else
			xp.Text = if gained > 0 then string.format(T.XP, XPBar.spaced(gained)) else ""
		end
	end
	return gui
end

function ExerciseView.start()
	build()
	for _, name in { "ExerciseReps", "ExerciseXP", "ExerciseLimit", "ExerciseEnergy" } do
		player:GetAttributeChangedSignal(name):Connect(function()
			refresh()
		end)
	end
	player:GetAttributeChangedSignal("ExerciseSince"):Connect(onSince)
	player:GetAttributeChangedSignal("ExerciseFury"):Connect(onFury)
	player:GetAttributeChangedSignal("ExerciseBoost"):Connect(onBoost)
	ReplicatedStorage:GetAttributeChangedSignal("Phase"):Connect(function()
		refresh()
	end)
	UserInputService.JumpRequest:Connect(interrupt)
	player.CharacterAdded:Connect(watch)
	if player.Character then
		task.spawn(watch, player.Character)
	end
	refresh()
end

return ExerciseView
