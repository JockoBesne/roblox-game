--!strict
-- Tuto des nouveaux joueurs (#352, GAME.md section 6). Attribut Tutorial du joueur (serveur) : 0 = à faire, 1 = fait ou
-- passé, 2 = première partie lancée, 3 = portails expliqués (la suite du tuto : Controllers/PortalTour).
-- 1. Hub, premier passage : flèches vers PLAY NOW, menus cachés. Le portail lance le tuto.
-- 2. Le tuto se joue SANS changer de place : le stade Sport (Assets.Tutorial.Stadium, copié de la place Partie) est posé
--    loin du hub, chez ce joueur seulement. Quatre gestes : esquiver, sauter, dasher, faire une figure. Sauf pour
--    l'esquive, la balle s'arrête presque devant le joueur et attend le bon geste : impossible d'être trop tard.
--    Touché = la même balle revient. Aucune vie, aucune récompense : le serveur (Systems/Tutorial) note seulement les
--    étapes.
-- 3. Retour au hub : menus, cadeau du jour (Controllers/GiftMenu), flèches jusqu'au premier départ.
-- Tutorial.play() le rejoue depuis l'aide (Controllers/HelpMenu). L'écran est dans Controllers/TutorialView.

local ContentProvider = game:GetService("ContentProvider")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Animations = require(script.Parent.Animations)
local Ballistics = require(ReplicatedStorage.Shared.Util.Ballistics)
local Balls = require(script.Parent.Balls)
local Cartoon = require(script.Parent.Cartoon)
local Config = require(ReplicatedStorage.Shared.Config)
local Dash = require(script.Parent.Dash)
local Figures = require(script.Parent.Figures)
local Freeze = require(script.Parent.Freeze)
local Net = require(ReplicatedStorage.Shared.Net)
local Settings = require(script.Parent.Settings)
local Sounds = require(script.Parent.Sounds)
local Texts = require(ReplicatedStorage.Shared.Texts)
local TutorialArrows = require(script.Parent.TutorialArrows)
local TutorialView = require(script.Parent.TutorialView)
local Types = require(ReplicatedStorage.Shared.Types)
local WaveParty = require(script.Parent.WaveParty)

local T = Texts.Tutorial

-- action : touche des Réglages. hold : distance (studs) où la balle attend le geste. side : elle vise à côté du joueur,
-- à cette distance. combo : compteur affiché une fois réussi.
type Step = {
	name: string,
	action: string?,
	kind: Types.BallKind,
	speed: number,
	hold: number?,
	side: number,
	combo: number,
	colors: Cartoon.Pair,
}
local STEPS: { Step } = {
	{ name = "Move", kind = "Normal", speed = 24, side = 0, combo = 1, colors = Cartoon.YELLOW },
	{
		name = "Jump",
		action = "Jump",
		kind = "Rolling",
		speed = 42,
		hold = 10,
		side = 0,
		combo = 2,
		colors = Cartoon.GREEN,
	},
	{
		name = "Dash",
		action = "Dash",
		kind = "Normal",
		speed = 48,
		hold = 14,
		side = 5,
		combo = 3,
		colors = Cartoon.BLUE,
	},
	{
		name = "Trick",
		action = "Figure",
		kind = "Normal",
		speed = 48,
		hold = 16,
		side = 5.5,
		combo = 5,
		colors = Cartoon.VIOLET,
	},
}
local JUMP_TOP = 0.26 -- s entre l'appui et le haut du saut : la balle passe dessous à ce moment-là
local FAR = Vector3.new(4000, 0, 0) -- loin du hub ; chacun sa place, pour ne pas croiser un autre nouveau joueur
local SLOTS, SLOT_GAP = 40, 600

-- Écrans cachés avant et pendant le tuto. Il reste les Réglages.
local MENUS = { "Shop", "PassMenu", "GiftMenu", "HelpMenu", "Profile", "AchievementsMenu", "GroupButton" }
local ALL = { "XPBar", "Wallet", "ControlsHint", "QueueView", table.unpack(MENUS) } -- pendant le tuto

local Tutorial = { Place = "Hub", MENUS = MENUS, ALL = ALL } -- hub seulement (Shared/Bootstrap)

local player = Players.LocalPlayer
local running = false
local stopped = false -- bouton Passer

local function rootPart(): BasePart?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

-- Attend `seconds`. Faux si le joueur a passé le tuto.
local function pause(seconds: number): boolean
	local stop = os.clock() + seconds
	while os.clock() < stop and not stopped do
		task.wait()
	end
	return not stopped
end

-- Cache des écrans, y compris ceux créés plus tard. Renvoie la fonction qui les remet comme ils étaient.
function Tutorial.hide(names: { string }): () -> ()
	local playerGui = player:WaitForChild("PlayerGui")
	local before: { [ScreenGui]: boolean } = {}
	local function apply(gui: Instance)
		if gui:IsA("ScreenGui") and table.find(names, gui.Name) and before[gui] == nil then
			before[gui] = gui.Enabled
			gui.Enabled = false
		end
	end
	local added = playerGui.ChildAdded:Connect(apply)
	for _, gui in playerGui:GetChildren() do
		apply(gui)
	end
	-- Le vendeur (touche F) ouvrirait la boutique cachée. Freeze remet les invites en fermant les Réglages.
	local function noPrompt()
		if ProximityPromptService.Enabled then
			ProximityPromptService.Enabled = false
		end
	end
	local prompts = ProximityPromptService:GetPropertyChangedSignal("Enabled"):Connect(noPrompt)
	noPrompt()
	return function()
		added:Disconnect()
		prompts:Disconnect()
		ProximityPromptService.Enabled = not Freeze.held()
		for gui, enabled in before do
			-- Les Réglages restent ouverts à tous pendant le tuto : ils ont pu changer l'affichage des pièces.
			gui.Enabled = if gui.Name == "Wallet" then Settings.shown("Coins") else enabled
		end
	end
end

-- Le stade -------------------------------------------------------------------------------------------------------

local function template(): Model?
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local folder = assets and assets:FindFirstChild("Tutorial")
	local stadium = folder and folder:FindFirstChild("Stadium")
	return if stadium and stadium:IsA("Model") then stadium else nil
end

-- Posé sous le nom attendu par Ballistics et BallAssets (Workspace.Arena), chez ce joueur seulement.
local function buildStadium(source: Model): Model
	local stadium = source:Clone()
	stadium.Name = "Arena"
	stadium:SetAttribute("Theme", "Sport")
	local floor = stadium:FindFirstChild("Floor") :: BasePart
	local at = FAR + Vector3.new(player.UserId % SLOTS * SLOT_GAP, 0, 0)
	stadium:PivotTo(stadium:GetPivot() + (at - floor.Position))
	stadium.Parent = workspace
	return stadium
end

-- Debout au centre, face au but, caméra derrière.
local function enterStadium()
	local character, root = player.Character, rootPart()
	if not (character and root) then
		return
	end
	local at = Ballistics.arena() + Vector3.new(0, 3.5, 0)
	root.AssemblyLinearVelocity = Vector3.zero
	character:PivotTo(CFrame.lookAlong(at, Vector3.xAxis))
	workspace.CurrentCamera.CFrame = CFrame.lookAt(at + Vector3.new(-18, 9, 0), at + Vector3.new(6, 1, 0))
end

local function backToHub()
	local character, root = player.Character, rootPart()
	local hub = workspace:FindFirstChild("Hub")
	local spawn = (hub and hub:FindFirstChild("Spawn")) or workspace:FindFirstChildWhichIsA("SpawnLocation", true)
	if not (character and root and spawn and spawn:IsA("BasePart")) then
		return
	end
	root.AssemblyLinearVelocity = Vector3.zero
	character:PivotTo(spawn.CFrame + Vector3.new(0, 4, 0))
	local portal = hub and hub:FindFirstChild("PlayNow")
	local zone = portal and portal:FindFirstChild("Zone")
	if zone and zone:IsA("BasePart") then -- face au portail
		local away = flat(spawn.Position - zone.Position).Unit
		workspace.CurrentCamera.CFrame =
			CFrame.lookAt(spawn.Position + away * 18 + Vector3.new(0, 12, 0), zone.Position)
	end
end

-- Canon devant la caméra, un peu de côté : le joueur voit la balle partir, et son personnage ne la cache pas.
local function pickCannon(stadium: Model): (Vector3, BasePart?)
	local look = flat(workspace.CurrentCamera.CFrame.LookVector)
	local root = rootPart()
	local from = if root then root.Position else Ballistics.arena()
	local best, bestScore, light = Vector3.zero, -math.huge, nil
	local cannons = stadium:FindFirstChild("Cannons") :: Instance
	for _, cannon in cannons:GetChildren() do
		local muzzle = cannon:FindFirstChild("Muzzle") :: BasePart
		local offset = flat(muzzle.Position - from)
		if offset.Magnitude > 25 then -- trop près, on n'aurait pas le temps de la voir venir
			local score = -math.abs(offset.Unit:Dot(look) - 0.88) -- vers 28 degrés
			if score > bestScore then
				best, bestScore, light = muzzle.Position, score, cannon:FindFirstChild("Light") :: BasePart?
			end
		end
	end
	return best, light
end

-- Une balle ------------------------------------------------------------------------------------------------------

local nextId = -1 -- négatifs : jamais ceux du serveur

-- Tire la balle du geste demandé. Vrai si elle est passée sans toucher (faux aussi si le joueur passe le tuto).
-- `focus(vrai)` : elle attend le geste.
local function shoot(stadium: Model, step: Step, focus: (boolean) -> ()): boolean
	local center, radius = Ballistics.arena()
	local muzzle, light = pickCannon(stadium)
	if light then
		local rest = light.Color
		light.Color = Config.Balls.Colors[step.kind]
		Sounds.play("Pop", 0.8)
		pause(0.6)
		light.Color = rest
	end
	local start = rootPart()
	if stopped or not start then
		return false
	end

	local ground = center.Y + Config.Balls.Radius
	local height = if step.kind == "Rolling" then ground else center.Y + Config.Balls.ChestHeight
	local position = Vector3.new(muzzle.X, center.Y + Config.Balls.ChestHeight, muzzle.Z)
	local approach = flat(start.Position - position).Unit
	local aside = Vector3.new(-approach.Z, 0, approach.X) * step.side
	local id = nextId
	nextId -= 1
	local now = workspace:GetServerTimeNow()
	local data: Types.BallFired = {
		id = id,
		kind = step.kind,
		origin = position,
		direction = approach,
		speed = step.speed,
		firedAt = now,
		expiresAt = now + 1000,
		floorY = if step.kind == "Rolling" then ground else nil,
	}
	-- Repart de l'endroit où elle est, dans une nouvelle direction : Controllers/Balls relit `data` à chaque image.
	local function steer(direction: Vector3, speed: number)
		data.origin, data.direction, data.speed, data.firedAt = position, direction, speed, workspace:GetServerTimeNow()
	end
	Balls.show(data)
	Sounds.play("Blast", 1.2)

	-- Saut : l'état du personnage le dit une seule fois par saut. Dash et figure : tant qu'ils durent.
	local jumped = false
	local humanoid = start.Parent and start.Parent:FindFirstChildOfClass("Humanoid")
	local jumping = humanoid
		and humanoid.StateChanged:Connect(function(_, new)
			jumped = jumped or new == Enum.HumanoidStateType.Jumping
		end)
	local function acted(): boolean
		if step.name == "Jump" then
			return jumped
		elseif step.name == "Dash" then
			return Dash.active()
		end
		return Figures.leaping()
	end

	local held = false
	local released = step.hold == nil
	local result = false
	while not stopped do
		RunService.Heartbeat:Wait()
		local root = rootPart()
		if not root or root ~= start or not root:IsDescendantOf(workspace) then -- mort, réapparu : on recommence
			Balls.remove(id, nil)
			break
		end
		local last = position
		position = Ballistics.position(
			data.origin,
			data.direction,
			data.speed,
			data.firedAt,
			workspace:GetServerTimeNow(),
			data.floorY
		)
		if Ballistics.hits(last, position, root.Position) then
			Balls.remove(id, position)
			Sounds.play("Hit")
			Animations.play("Hit")
			break
		end
		if released then
			local passed = flat(position - root.Position):Dot(flat(data.direction)) > 3
			if passed or flat(position - center).Magnitude > radius then
				result = true
				data.expiresAt = data.firedAt
					+ Ballistics.exitDistance(data.origin, data.direction, center, radius) / data.speed
				break
			end
			continue
		end

		-- Avant le geste : la balle suit le joueur, puis l'attend presque à l'arrêt.
		local toward = flat(root.Position + aside - position)
		local distance = toward.Magnitude
		local hold = step.hold :: number
		local direction = if distance > 1e-3 then toward.Unit else approach
		if position.Y > height + 0.01 then
			direction = (direction * 6 + Vector3.new(0, height - position.Y, 0)).Unit -- la roulante tombe vite au sol
		end
		if distance > hold then
			jumped = false -- un saut trop tôt ne compte pas
			steer(direction, step.speed)
		elseif acted() then
			released = true
			focus(false)
			local speed = step.speed
			if step.name == "Jump" then
				-- Sous les pieds quand il est au plus haut, qu'il avance ou recule.
				speed = math.max(distance / JUMP_TOP + root.AssemblyLinearVelocity:Dot(direction), 20)
			end
			steer(direction, speed)
		else
			if not held then
				held = true
				jumped = false
				focus(true)
			end
			steer(direction, if distance > hold * 0.8 then 1.5 else 0)
		end
	end
	if jumping then
		jumping:Disconnect()
	end
	focus(false)
	if stopped then
		Balls.remove(id, nil)
	end
	return result and not stopped
end

-- Le tuto --------------------------------------------------------------------------------------------------------

-- Les quatre gestes, puis la fête.
local function lesson(stadium: Model, view: TutorialView.View, focus: (boolean) -> ())
	for index, step in STEPS do
		local order = (T :: any)[step.name]
		view.progress(index - 1)
		view.title(order, step.colors)
		view.prompt(step.action or "Move")
		while not shoot(stadium, step, focus) do
			if stopped then
				return
			end
			view.title(T.Again, Cartoon.RED)
			if not pause(0.9) then
				return
			end
			view.title(order, step.colors)
		end
		view.prompt(nil)
		view.progress(index)
		view.title(T.Nice, Cartoon.GREEN)
		-- Le compteur de combo du jeu (Controllers/Combo) ; ces attributs ne quittent pas l'écran du joueur.
		player:SetAttribute("ComboUntil", workspace:GetServerTimeNow() + 30)
		player:SetAttribute("Combo", step.combo)
		Net.fireServer("Tutorial", step.name)
		if not pause(1) then
			return
		end
	end
	view.title(T.Ready, Cartoon.YELLOW)
	Sounds.play("Level")
	task.spawn(WaveParty.play)
	Animations.play("Victory")
	pause(2.4)
end

function Tutorial.play()
	local source = template()
	if running or not source or not rootPart() or player:GetAttribute("InQueue") == true then
		return
	end
	running, stopped = true, false
	player:SetAttribute("InTutorial", true)
	Net.fireServer("Tutorial", "Start")
	local view = TutorialView.new(function()
		stopped = true
	end)
	-- Tout ce qui est à défaire à la fin. Une erreur ne doit jamais laisser un nouveau joueur coincé dans le stade.
	local undo: { () -> () } = {}
	local ok, problem = pcall(function(): any
		view.cover()
		table.insert(undo, Tutorial.hide(ALL))
		-- Entré dans la file pendant le rideau : son bouton Quitter est caché, il partirait en plein tuto.
		local function leaveQueue()
			if player:GetAttribute("InQueue") == true then
				Net.fireServer("LeaveQueue")
			end
		end
		local queue = player:GetAttributeChangedSignal("InQueue"):Connect(leaveQueue)
		table.insert(undo, function()
			queue:Disconnect()
		end)
		leaveQueue()

		local stadium = buildStadium(source)
		table.insert(undo, function()
			stadium:Destroy()
		end)
		enterStadium()
		-- Sorti du stade (réapparition, chute) : ramené au centre.
		local guard = RunService.Heartbeat:Connect(function()
			local root = rootPart()
			local center, radius = Ballistics.arena()
			if root and (flat(root.Position - center).Magnitude > radius + 4 or root.Position.Y < center.Y - 5) then
				enterStadium()
			end
		end)
		table.insert(undo, function()
			guard:Disconnect()
			backToHub()
		end)
		-- Pendant l'attente du geste, le monde pâlit : la touche et la balle ressortent.
		local mood = Instance.new("ColorCorrectionEffect")
		mood.Parent = Lighting
		table.insert(undo, function()
			mood:Destroy()
		end)
		local function focus(on: boolean)
			TweenService:Create(mood, TweenInfo.new(0.25), {
				Saturation = if on then -0.45 else 0,
				Contrast = if on then 0.12 else 0,
				TintColor = if on then Color3.fromRGB(214, 204, 255) else Color3.new(1, 1, 1),
			}):Play()
		end
		view.progress(0)
		view.uncover()
		lesson(stadium, view, focus)
		return nil
	end)
	if not ok then
		warn("[Tutorial]", problem)
	end

	view.prompt(nil)
	view.cover()
	Animations.stop("Victory")
	player:SetAttribute("Combo", nil)
	player:SetAttribute("ComboUntil", nil)
	for i = #undo, 1, -1 do
		undo[i]()
	end
	Net.fireServer("Tutorial", if ok and not stopped then "Done" else "Skip")
	view.uncover()
	view.destroy()
	player:SetAttribute("InTutorial", nil)
	running = false
end

-- Tuto impossible à montrer : compté comme passé, sinon le portail (Systems/Queue) refuserait ce joueur pour toujours.
local function giveUp(why: string)
	warn("[Tutorial] abandonné :", why)
	if player:GetAttribute("Tutorial") == 0 then
		Net.fireServer("Tutorial", "Start")
		Net.fireServer("Tutorial", "Skip")
	end
end

-- Le tuto se joue en ce moment (première arrivée, ou rejoué depuis l'aide).
function Tutorial.playing(): boolean
	return running
end

function Tutorial.start()
	while player:GetAttribute("Tutorial") == nil do -- sauvegarde pas encore chargée
		player:GetAttributeChangedSignal("Tutorial"):Wait()
	end
	if player:GetAttribute("Tutorial") :: number >= 2 then
		return
	end
	local hub = workspace:WaitForChild("Hub", 60)
	local portal = hub and hub:WaitForChild("PlayNow", 30)
	local zone = portal and portal:WaitForChild("Zone", 30)
	if not (zone and zone:IsA("BasePart")) then
		giveUp("portail introuvable")
		return
	end
	local source = template()
	if not source then
		giveUp("stade introuvable")
	elseif player:GetAttribute("Tutorial") == 0 then
		task.spawn(ContentProvider.PreloadAsync, ContentProvider, { source }) -- prêt quand il arrive au portail
	end

	local showMenus: (() -> ())? = nil
	local removeArrows: (() -> ())? = nil
	local text = ""
	while true do
		local state = player:GetAttribute("Tutorial")
		if state == 0 and source and not showMenus and not Freeze.held() then -- menu ouvert avant la sauvegarde : attendre sa fermeture
			showMenus = Tutorial.hide(MENUS)
		elseif state ~= 0 and showMenus then
			showMenus()
			showMenus = nil
		end
		local wanted = ""
		if not running and state ~= 2 and player:GetAttribute("InQueue") ~= true then
			wanted = if state == 0 then T.Start else T.Together
		end
		if wanted ~= text then
			text = wanted
			if removeArrows then
				removeArrows()
			end
			removeArrows = if wanted ~= "" then TutorialArrows.guide(zone, wanted) else nil
		end
		if state == 2 then
			return
		end
		local root = rootPart()
		if state == 0 and not running and root then
			local inside = zone.CFrame:PointToObjectSpace(root.Position):Abs() - zone.Size / 2
			if math.max(inside.X, inside.Y, inside.Z) < 1.5 then
				task.spawn(Tutorial.play)
			end
		end
		task.wait(0.1)
	end
end

return Tutorial
