--!strict
-- Arène libre (#224) : bouton S'ENTRAÎNER / ARRÊTER, XP gagnée, et une grosse barre en bas : l'haltère en cours à remplir,
-- le suivant au bout. Le serveur compte des répétitions (Systems/Exercise, attributs Exercise* du Player) ; ici, les squats
-- suivent la musique : chacun (repère « Rep » de l'animation) vaut Reps.perSquat, affiché en kilos, recalé sur le serveur.
-- Le petit jeu des boutons et le mode furie : Controllers/ExerciseGame.
-- Bouger ou sauter arrête l'exercice (au doigt, seulement ARRÊTER : Controllers/Freeze). On le voit de dos au départ ;
-- la caméra reste au joueur, qui tourne autour.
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
local Sounds = require(script.Parent.Sounds)
local Texts = require(ReplicatedStorage.Shared.Texts)
local XPBar = require(script.Parent.XPBar)

local T = Texts.Training
local FREE = Config.Training.Free
local ZOOM = 13 -- studs : pendant l'exercice, la caméra peut venir plus près que d'habitude
local ROOM = 10 -- studs entre la caméra et le bout d'un grand haltère : elle tourne autour sans jamais entrer dedans
local RECEDE = TweenInfo.new(0.9, Enum.EasingStyle.Quint, Enum.EasingDirection.Out) -- recul à un nouvel haltère
local GRACE = 0.4 -- s après le départ : la touche encore enfoncée n'arrête pas l'exercice
local LOAD = 10 -- s : au-delà, l'exercice continue sans attendre l'animation
local RESYNC = 40 -- répétitions d'écart avec le serveur avant de recaler le compteur (la furie en compte jusqu'à 30 d'avance)
local POP = TweenInfo.new(0.18, Enum.EasingStyle.Back, Enum.EasingDirection.Out)

local BOOST = 2.5 -- s : durée d'un bonus, à double vitesse ; les répétitions gagnées s'y versent levée par levée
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
local boost = 0 -- numéro du bonus en cours, 0 : aucun
local boosts = 0
local pending, share = 0, 0 -- répétitions gagnées pas encore montrées, et part versée à chaque levée
local boosted = 0 -- répétitions des pubs déjà montrées
local far: number? = nil -- zoom le plus loin du joueur, à lui rendre après l'exercice
local receding: Tween? = nil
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
	if typeof(since) ~= "number" then
		return number("ExerciseReps")
	end
	return Reps.live(theme(), number("ExerciseReps"), since, workspace:GetServerTimeNow())
end

-- Temps de musique par squat : deux fois moins en bonus et en furie.
local function beats(): number
	return FREE.SquatBeats / (if fury or boost > 0 then FREE.FurySpeed else 1)
end

-- Vitesse de la boucle, qui dure un squat ; `factor` la rapproche de la musique (Reps.catchUp).
local function pace(factor: number?)
	if active and active.Length > 0 then
		active:AdjustSpeed(active.Length / (beats() * FREE.Beat) * Reps.tempo(tier) * (factor or 1))
	end
end

local function zoom(): number
	local reach, rise = ExerciseFx.reach(theme(), tier)
	local back = math.max(ZOOM * ExerciseGear.size(tier), reach / 2 + ROOM + rise * (FREE.CameraRise[theme()] or 0))
	return math.min(back, FREE.CameraMax[theme()] or back)
end

-- La caméra recule jusqu'à voir le nouvel haltère ; déjà plus loin, elle ne bouge pas.
local function recede()
	local goal = zoom()
	player.CameraMaxZoomDistance = math.max(far or goal, goal)
	local tween = TweenService:Create(player, RECEDE, { CameraMinZoomDistance = goal })
	tween:Play()
	receding = tween
end

-- Le compteur avance ; s'il franchit un palier, nouvel haltère.
local function advance(character: Model, reps: number)
	shown += reps
	local gap = counted() - shown - pending
	if math.abs(gap) > RESYNC then
		shown = math.max(0, shown + gap)
	elseif not fury and boost == 0 then
		shown += math.clamp(gap * 0.1, -reps / 2, reps / 2) -- petit écart : rattrapé en douceur, squat après squat
	end
	if Reps.tier(theme(), shown) > tier then
		tier = Reps.tier(theme(), shown)
		Sounds.setTempo(Reps.tempo(tier))
		pace()
		ExerciseFx.grow(character, tier)
		ExerciseFx.hold(character, theme(), tier)
		recede()
		ExerciseFx.party(character)
		ExerciseGame.reveal(tier, T.Gear[theme()][tier + 1])
	end
	refresh()
	pop()
end

-- Haut d'un squat. En bonus, la boucle va deux fois plus vite : il compte pour moitié, plus sa part du gain. En furie, il
-- compte FuryGain fois ; la part du gain, elle, ne double pas.
local function onRep()
	local character = player.Character
	if not (active and character) then
		return
	end
	local beat = Sounds.beat()
	if beat then
		pace(Reps.catchUp(beat, beats()))
	end
	local gain = Reps.perSquat(theme(), shown) * (if fury then FREE.FuryGain else 1)
	if boost > 0 then
		local extra = math.min(pending, share)
		pending -= extra
		gain = (if fury then gain else gain / FREE.FurySpeed) + extra
	end
	local hot = fury or boost > 0
	ExerciseGame.kilos(gain * Reps.kilos(theme(), tier), hot)
	ExerciseFx.rep(character, tier, hot)
	advance(character, gain)
end

local function endBoost()
	local character = player.Character
	boost = 0
	if active and character then
		pace()
		if not fury then
			ExerciseFx.calm()
			Sounds.heat(false)
		end
		local rest = pending
		pending = 0
		if rest > 0 then
			advance(character, rest)
		end
		refresh()
	end
end

-- Des répétitions gagnées d'un coup (bouton touché, pub) : quelques secondes de bonus pour les lever.
local function startBoost(character: Model, reps: number)
	boosts += 1
	boost = boosts
	pending += reps
	pace()
	share = pending / math.max(1, math.floor(BOOST * Reps.tempo(tier) / (beats() * FREE.Beat)))
	if not fury then
		ExerciseFx.blaze(character, false, 1)
		Sounds.heat(true)
	end
	refresh()
	local mine = boost
	task.delay(BOOST, function()
		if boost == mine then
			endBoost()
		end
	end)
end

local function onHit(perfect: boolean, reps: number)
	local character = player.Character
	if active and character then
		Net.fireServer("ExerciseHit", perfect)
		startBoost(character, reps)
	end
end

-- Une pub vue jusqu'au bout : le serveur vient d'ajouter ses répétitions.
local function onBoost()
	local character = player.Character
	local total = number("ExerciseBoost")
	local reps = total - boosted
	boosted = total
	if active and character then
		startBoost(character, reps)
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
		if on then
			ExerciseFx.blaze(character, true, 1.5)
			Sounds.heat(true)
		elseif boost == 0 then
			ExerciseFx.calm()
			Sounds.heat(false)
		end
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

-- Le personnage tourne le dos à la caméra : l'haltère dépasse des deux côtés, sans toucher à la vue du joueur (sur
-- téléphone, Roblox remet aussitôt sa propre orientation). Il est figé par le serveur : ici, affichage seulement.
local function frame(root: BasePart)
	local ahead = workspace.CurrentCamera.CFrame.LookVector * Vector3.new(1, 0, 1)
	if ahead.Magnitude > 0.01 then
		root.CFrame = CFrame.lookAlong(root.Position, ahead.Unit)
	end
	-- Le zoom appartient aux scripts de caméra de Roblox : on le force un instant par ses bornes.
	local widest, near = far or player.CameraMaxZoomDistance, zoom()
	far = widest
	player.CameraMaxZoomDistance = near
	player.CameraMinZoomDistance = near
	task.delay(0.1, function()
		if far then
			player.CameraMaxZoomDistance = math.max(widest, near)
		end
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
	tier = Reps.tier(theme(), shown)
	local track = Animations.loop(name :: any)
	if not track then
		return -- animation absente : le compteur du serveur tourne quand même
	end
	frame(root)
	active = track
	run += 1
	local mine = run
	Sounds.setTempo(Reps.tempo(tier))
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
		-- La première fois, l'animation se télécharge : sans elle, les mains ne sont pas en place.
		-- Pendu ou en pompes, on l'attend toujours : tout se place d'après elle.
		local measured = ExerciseFx.measured(theme(), tier)
		local limit = os.clock() + LOAD
		while track.Length == 0 and run == mine and (measured or os.clock() < limit) do
			task.wait()
		end
		task.wait(0.35) -- les bras sont en place
		if run == mine and player.Character == character then
			shown = counted() -- le serveur a compté pendant l'attente
			tier = Reps.tier(theme(), shown)
			Sounds.setTempo(Reps.tempo(tier))
			pace()
			refresh()
			ExerciseFx.grow(character, tier)
			if measured then
				ExerciseFx.measure(character, theme(), track)
				if run ~= mine then
					return
				end
				pace()
			else
				ExerciseFx.plant(character)
			end
			ExerciseFx.hold(character, theme(), tier)
			recede() -- un palier a pu être franchi pendant l'attente
			ExerciseGame.setTier(tier)
			ExerciseGame.open(onHit)
			ExerciseAd.open()
			Sounds.music(true)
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
	boost, pending = 0, 0
	ExerciseGame.close()
	ExerciseAd.close()
	Sounds.music(false)
	ExerciseFx.stop()
	if receding then
		receding:Cancel()
		receding = nil
	end
	player.CameraMinZoomDistance = Config.Camera.MinZoom
	if far then
		player.CameraMaxZoomDistance = far
		far = nil
	end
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

	-- La barre : icône à gauche, nom et kilos dessus, prochain haltère au bout, compteur de furie à côté.
	local bar = Instance.new("Frame")
	bar.Name = "Gear"
	bar.AnchorPoint = Vector2.new(0.5, 1)
	bar.Position = UDim2.new(0.5, 0, 1, -22)
	bar.Size = UDim2.fromOffset(620, 46)
	bar.Parent = gui
	Cartoon.paint(bar, Cartoon.WINDOW)
	Cartoon.corner(bar, UDim.new(0.35, 0))
	Cartoon.outline(bar, 5)
	local bounce = Instance.new("UIScale")
	bounce.Parent = bar
	local clip = Instance.new("CanvasGroup") -- garde les coins ronds du remplissage, même presque vide
	clip.Name = "Clip"
	clip.Size = UDim2.fromScale(1, 1)
	clip.BackgroundTransparency = 1
	clip.Parent = bar
	Cartoon.corner(clip, UDim.new(0.35, 0))
	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.Size = UDim2.fromScale(0, 1)
	fill.BorderSizePixel = 0
	fill.Parent = clip
	Cartoon.paint(fill, Cartoon.BLUE)
	local shine = Instance.new("Frame")
	shine.Name = "Shine"
	shine.Position = UDim2.fromScale(0, 0.1)
	shine.Size = UDim2.fromScale(1, 0.28)
	shine.BorderSizePixel = 0
	shine.BackgroundColor3 = Color3.new(1, 1, 1)
	shine.BackgroundTransparency = 0.62
	shine.Parent = fill
	local flash = Instance.new("Frame") -- éclair blanc d'un nouvel haltère
	flash.Size = UDim2.fromScale(1, 1)
	flash.BorderSizePixel = 0
	flash.BackgroundColor3 = Color3.new(1, 1, 1)
	flash.BackgroundTransparency = 1
	flash.ZIndex = 2
	flash.Parent = clip
	local name = Cartoon.label(bar, "Name", "", 25, nil, 3)
	name.Position = UDim2.new(0, 48, 0.12, 0)
	name.Size = UDim2.new(0.44, -48, 0.76, 0)
	name.TextXAlignment = Enum.TextXAlignment.Left
	name.ZIndex = 3
	local goal = Cartoon.label(bar, "Goal", "", 23, nil, 3)
	goal.Position = UDim2.fromScale(0.44, 0.14)
	goal.Size = UDim2.new(0.56, -52, 0.72, 0)
	goal.TextXAlignment = Enum.TextXAlignment.Right
	goal.ZIndex = 3
	local icon = ExerciseGear.sprite(bar, ExerciseGear.WEIGHT, UDim2.fromOffset(84, 84), Cartoon.BLUE[1], 0, 4)
	icon.Position = UDim2.new(0, 2, 0.5, -4)

	-- Le prochain haltère, en ombre.
	local coming = Instance.new("Frame")
	coming.Name = "Next"
	coming.AnchorPoint = Vector2.new(0.5, 0.5)
	coming.Position = UDim2.fromScale(1, 0.5)
	coming.Size = UDim2.fromOffset(78, 78)
	coming.BackgroundTransparency = 1
	coming.ZIndex = 4
	coming.Parent = bar
	ExerciseGear.badge(coming, Cartoon.WHITE)
	local view = Instance.new("ViewportFrame")
	view.AnchorPoint = Vector2.new(0.5, 0.5)
	view.Position = UDim2.fromScale(0.5, 0.5)
	view.Size = UDim2.fromScale(0.74, 0.74)
	view.BackgroundTransparency = 1
	view.Ambient = Color3.fromRGB(190, 190, 200)
	view.LightColor = Color3.new(1, 1, 1)
	view.ZIndex = 6
	view.Parent = coming
	local eye = Instance.new("Camera")
	eye.FieldOfView = 30
	eye.Parent = view
	view.CurrentCamera = eye
	local drawn = -1
	local function draw(at: number)
		drawn = at
		local old = view:FindFirstChildOfClass("Model")
		if old then
			old:Destroy()
		end
		local last = at >= #FREE.Tiers
		local model = ExerciseFx.build(theme(), if last then at else at + 1)
		model = ExerciseFx.load(model) or model -- les chaînes de la barre montent trop haut pour la vignette
		model:PivotTo(CFrame.identity)
		local box, size = model:GetBoundingBox()
		local back = Vector3.new(0.45, 0.3, 1).Unit * math.max(size.X, size.Y) * 1.9
		eye.CFrame = CFrame.lookAt(box.Position + back, box.Position)
		view.ImageColor3 = if last then Color3.new(1, 1, 1) else Color3.fromRGB(26, 18, 52)
		model.Parent = view
	end

	local gauge = Instance.new("Frame")
	gauge.Name = "Fury"
	gauge.AnchorPoint = Vector2.new(0, 0.5)
	gauge.Position = UDim2.new(1, 48, 0.5, 0)
	gauge.Size = UDim2.fromOffset(62, 62)
	gauge.BackgroundTransparency = 1
	gauge.Parent = bar
	local heart = ExerciseGear.badge(gauge, Cartoon.VIOLET)
	local count = Cartoon.label(gauge, "Count", "", 24, nil, 3)
	count.Position = UDim2.fromScale(0.15, 0.25)
	count.Size = UDim2.fromScale(0.7, 0.5)
	count.ZIndex = 6

	local xp = Cartoon.label(gui, "XP", "", 24, Cartoon.GREEN[1], 3)
	xp.AnchorPoint = Vector2.new(0.5, 1)
	xp.Position = UDim2.new(0.5, 0, 1, -146)
	xp.Size = UDim2.fromOffset(620, 28)

	local button = Cartoon.button(gui, "Train", T.Start, Cartoon.GREEN, 28)
	button.AnchorPoint = Vector2.new(0.5, 1)
	button.Position = UDim2.new(0.5, 0, 1, -84)
	button.Size = UDim2.fromOffset(210, 54)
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
		bounce.Scale = 1.025
		TweenService:Create(bounce, POP, { Scale = 1 }):Play()
	end
	function refresh()
		local loaded = player:GetAttribute("ExerciseReps") ~= nil
		gui.Enabled = ReplicatedStorage:GetAttribute("Phase") == "Free" and loaded
		button.Modal = gui.Enabled -- libère la souris (caméra libre, première personne) : ici, tout se joue en cliquant
		if not gui.Enabled then
			return
		end
		local training = player:GetAttribute("ExerciseSince") ~= nil
		Cartoon.setText(button, if training then T.Stop else T.Start)
		Cartoon.paint(button, if training then Cartoon.RED else Cartoon.GREEN, true)
		gauge.Visible = training
		local pair = if fury then Cartoon.YELLOW elseif boost > 0 then Cartoon.VIOLET else Cartoon.BLUE
		Cartoon.paint(fill, pair)
		icon.ImageColor3 = pair[1]
		Cartoon.paint(heart, if fury then Cartoon.YELLOW else Cartoon.VIOLET)
		count.Text = if fury then "x2" else string.format(T.FuryCount, number("ExerciseEnergy"), FREE.FuryHits)
		local reps = if active then shown else counted()
		local now = Reps.tier(theme(), reps)
		local nextAt = Reps.nextAt(theme(), reps)
		local before = Reps.tiers(theme())[now] or 0
		if now ~= drawn then
			if drawn >= 0 and now > drawn then
				flash.BackgroundTransparency = 0
				TweenService:Create(flash, TweenInfo.new(0.9), { BackgroundTransparency = 1 }):Play()
				fill.Size = UDim2.fromScale(0, 1)
			end
			draw(now)
			name.Text = string.format(T.GearName, now + 1, T.Gear[theme()][now + 1])
		end
		local kilos = Reps.kilos(theme(), now)
		goal.Text = if nextAt
			then `{ExerciseGame.weight((reps - before) * kilos)} / {ExerciseGame.weight((nextAt - before) * kilos)}`
			else T.GearMax
		local done = if nextAt then (reps - before) / (nextAt - before) else 1
		TweenService:Create(fill, FILL, { Size = UDim2.fromScale(done, 1) }):Play()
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
