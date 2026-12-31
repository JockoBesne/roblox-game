--!strict
-- Carte Roi de l'arène (appelé par Controllers/CharacterFx), vu par tous. Affichage seulement.
--   Carte prise : des rayons s'ouvrent dans le ciel, une couronne géante descend en tournant et s'arrête net au-dessus de la
--   tête (LAND) : une onde en forme de couronne court au sol, des pièces jaillissent. Puis elle se défait en paillettes.
--   Ensuite : trois petites pièces tournent autour du roi, et chez lui une pluie d'or le rejoint quand il gagne des pièces.
-- Pas de couronne qui reste sur la tête : c'est le signe du dernier survivant (Controllers/Crown) et de King's Aura.
-- Images : art/cartes-bonus/effets/roi.py et roi_couronne.py ; l'étoile vient de bouclier.py.

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Ballistics = require(ReplicatedStorage.Shared.Util.Ballistics)
local Images = require(script.Parent.Images)
local Quality = require(script.Parent.Quality)
local Sounds = require(script.Parent.Sounds)

local ArenaKingFx = { Place = "Match" } -- partie seulement (Shared/Bootstrap)

-- Images d'art/cartes-bonus/effets, publiées au nom du groupe. Vide : rien ne s'affiche à cet endroit.
local IMAGES = {
	crown = "rbxassetid://134708107480463", -- couronne.flipbook.png : 4 x 4 cases de 256, un tiers de tour
	coin = "rbxassetid://73214796278806", -- piece.flipbook.png : 4 x 4 cases de 128, un demi-tour
	rays = "rbxassetid://116784763359505", -- rayons.png
	wave = "rbxassetid://124480010888746", -- onde.png
	star = "rbxassetid://92733641440728", -- etoile.png (la même que Bouclier éternel)
}

-- Réglages visuels.
local WAIT = 0.4 -- secondes : chez celui qui l'a prise, l'écran des cartes finit de se fermer (CardReveal.PICK)
local LAND = 0.8 -- secondes : la couronne s'arrête (le son tombe dessus)
local LEAVE, DURATION = 2, 2.5 -- elle commence à s'effacer, elle a disparu
local TOP = 34 -- studs au-dessus du sol : départ
-- Côté de l'image (la couronne en prend les trois quarts) selon la distance de la caméra : géante chez les autres, plus petite
-- chez soi, pour rester sous le compteur de vague et laisser voir le fond de l'arène.
local SIZE_BY_DISTANCE, SMALL, BIG = 0.18, 3, 6.5 -- studs par stud, studs, studs (plus grosse, elle gênait la vue : essai du 28/12)
local HEAD, ABOVE = 5.7, 0.47 -- arrêt : hauteur de la tête (studs), plus cette part de sa taille
local RAYS = 1.9 -- fois la taille de la couronne
local WAVE, WAVE_TIME = 26, 0.6 -- studs, secondes : l'onde au sol
local COINS = 3 -- pièces autour du roi
local ORBIT, ORBIT_HEIGHT, ORBIT_TIME = 2.7, 0.3, 3.2 -- studs du corps, studs au-dessus de son milieu, secondes par tour
local COIN = 0.95 -- studs
local GAIN_EVERY = 0.25 -- secondes entre deux pluies d'or

local me = Players.LocalPlayer
local SHOWN: { [any]: boolean } = { Wave = true, Pause = true, Intro = true } -- phases où les pièces tournent

type King = { target: Player, folder: Folder, coins: { { part: Part, label: ImageLabel } }, seen: number }
local kings: { [Player]: King } = {}
local link: RBXScriptConnection? = nil
local lastGain = 0

local function holder(size: Vector3): Part
	local part = Instance.new("Part")
	part.Name = "ArenaKingFx"
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.CastShadow = false
	part.Transparency = 1
	part.Size = size
	return part
end

local function picture(part: Part, face: Enum.NormalId, image: string, cell: number?): ImageLabel
	local gui = Instance.new("SurfaceGui")
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	gui.CanvasSize = Vector2.new(512, 512)
	gui.LightInfluence = 0
	gui.Brightness = 1.7
	local label = Instance.new("ImageLabel")
	label.BackgroundTransparency = 1
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.Position = UDim2.fromScale(0.5, 0.5)
	label.Size = UDim2.fromScale(1, 1)
	label.Image = image
	if cell then
		label.ImageRectSize = Vector2.new(cell, cell)
	end
	label.Parent = gui
	gui.Parent = part
	return label
end

-- Case d'une planche 4 x 4 ; `u` : 0 à 1 fait le tour des seize images.
local function show(label: ImageLabel, cell: number, u: number)
	local i = math.floor(u % 1 * 16)
	label.ImageRectOffset = Vector2.new(i % 4, i // 4) * cell
end

local function rootOf(target: Player): BasePart?
	local character = target.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

local function particles(parent: Instance, props: { [string]: any }): ParticleEmitter
	local emitter = Instance.new("ParticleEmitter")
	emitter.Enabled = false
	emitter.LightInfluence = 0
	emitter.Brightness = 1.7
	for key, value in props do
		(emitter :: any)[key] = value
	end
	emitter.Parent = parent
	return emitter
end

local SPINNING = {
	Texture = IMAGES.coin,
	FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4,
	FlipbookMode = Enum.ParticleFlipbookMode.Loop,
	FlipbookFramerate = NumberRange.new(24, 30),
	FlipbookStartRandom = true,
}

type Crown = { folder: Folder, crown: Part, rays: Part, crownLabel: ImageLabel, raysLabel: ImageLabel }

local function newCrown(size: number): Crown
	local folder = Instance.new("Folder")
	folder.Name = "ArenaKing"
	local rays, crown = holder(Vector3.new(RAYS * size, RAYS * size, 0.05)), holder(Vector3.one)
	local raysLabel = picture(rays, Enum.NormalId.Front, IMAGES.rays)
	local crownLabel = picture(crown, Enum.NormalId.Front, IMAGES.crown, 256)
	rays.Parent, crown.Parent = folder, folder
	return { folder = folder, crown = crown, rays = rays, crownLabel = crownLabel, raysLabel = raysLabel }
end

-- Pose la couronne telle qu'elle est à la seconde `t`. Ne dépend que de `t` : on peut la figer pour la regarder.
local function pose(it: Crown, t: number, ground: Vector3, eye: Vector3, full: number)
	local fall = math.clamp(t / LAND, 0, 1)
	local after = math.max(t - LAND, 0)
	local leave = math.clamp((t - LEAVE) / (DURATION - LEAVE), 0, 1)
	local bounce = math.exp(-9 * after) * math.sin(22 * after) -- elle s'écrase un peu en s'arrêtant, puis se détend
	local height = TOP
		+ (HEAD + ABOVE * full - TOP) * (1 - (1 - fall) ^ 1.6)
		- (if after > 0 then 0.09 * full * bounce else 0)
		+ 1.5 * leave * leave
	local center = ground + Vector3.new(0, height, 0)
	local size = full * (0.75 + 0.25 * fall) * (1 + 0.18 * leave)
	local squash = if after > 0 then 0.16 * bounce else 0
	it.crown.Size = Vector3.new(size * (1 + squash), size * (1 - squash), 0.05)
	it.crown.CFrame = CFrame.lookAt(center, eye)
	it.rays.CFrame = CFrame.lookAt(center, eye) * CFrame.new(0, 0, 1) -- derrière elle
	-- Elle tourne vite en tombant, puis lentement : tiers de tour parcourus.
	local turned = 2.6 * (1 - (1 - fall) ^ 2) + 0.55 * after
	show(it.crownLabel, 256, turned)
	it.crownLabel.ImageTransparency = 1 - math.min(t / 0.15, 1) * (1 - leave)
	it.raysLabel.Rotation = 24 * t
	local open = math.min(t / 0.35, 1) * (1 - leave)
	local flash = math.exp(-7 * after) * (if after > 0 then 1 else 0)
	it.raysLabel.Size = UDim2.fromScale(0.55 + 0.35 * fall + 0.1 * flash, 0.55 + 0.35 * fall + 0.1 * flash)
	it.raysLabel.ImageTransparency = 1 - (0.5 + 0.4 * flash) * open
end

local function wave(ground: Vector3)
	local plate = holder(Vector3.new(WAVE, 0.05, WAVE))
	plate.Position = ground
	local label = picture(plate, Enum.NormalId.Top, IMAGES.wave)
	local start = os.clock()
	local function step()
		local u = math.min((os.clock() - start) / WAVE_TIME, 1)
		local size = 0.1 + 0.9 * (1 - (1 - u) ^ 3)
		label.Size = UDim2.fromScale(size, size)
		label.Rotation = 30 * u
		label.ImageTransparency = math.max(0, u - 0.3) / 0.7
	end
	step()
	plate.Parent = workspace
	local running = RunService.PreRender:Connect(step)
	task.delay(WAVE_TIME, function()
		running:Disconnect()
		plate:Destroy()
	end)
end

local function play(target: Player)
	local mine = target == me
	if mine then
		task.wait(WAIT)
	end
	local root = rootOf(target)
	if not root or target:GetAttribute("ArenaKing") ~= true then
		return
	end
	Sounds.moment("ArenaKing", mine)
	local distance = (root.Position - workspace.CurrentCamera.CFrame.Position).Magnitude
	local full = math.clamp(distance * SIZE_BY_DISTANCE, SMALL, BIG)
	local it = newCrown(full)
	local fountain = particles(it.crown, SPINNING)
	fountain.Shape = Enum.ParticleEmitterShape.Sphere
	fountain.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.65),
		NumberSequenceKeypoint.new(0.85, 0.65),
		NumberSequenceKeypoint.new(1, 0),
	})
	fountain.Lifetime = NumberRange.new(0.9, 1.4)
	fountain.Speed = NumberRange.new(9, 17)
	fountain.EmissionDirection = Enum.NormalId.Top
	fountain.SpreadAngle = Vector2.new(75, 75)
	fountain.Acceleration = Vector3.new(0, -32, 0)
	fountain.Drag = 0.6
	local stars = particles(it.crown, {
		Texture = IMAGES.star,
		Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(0.25, 1),
			NumberSequenceKeypoint.new(1, 0),
		}),
		Lifetime = NumberRange.new(0.4, 0.8),
		Speed = NumberRange.new(2, 7),
		SpreadAngle = Vector2.new(180, 180),
		Drag = 2,
	})
	local floor = Ballistics.arena().Y + 0.27
	local at = Vector3.new(root.Position.X, floor, root.Position.Z)
	local start, landed, left = os.clock(), false, false
	local function step()
		local t = os.clock() - start
		local now = rootOf(target)
		if now then
			at = Vector3.new(now.Position.X, floor, now.Position.Z) -- elle suit le roi
		end
		if t < DURATION then
			pose(it, t, at, workspace.CurrentCamera.CFrame.Position, full)
		end
		if t >= LAND and not landed then
			landed = true
			wave(at)
			fountain:Emit(if mine then 22 else Quality.count(14))
			stars:Emit(if mine then 8 else Quality.count(8))
		end
		if t >= LEAVE + 0.15 and not left then
			left = true
			stars:Emit(if mine then 16 else Quality.count(16))
		end
	end
	step()
	it.folder.Parent = workspace
	local running = RunService.PreRender:Connect(step)
	task.delay(DURATION + 0.8, function()
		running:Disconnect()
		it.folder:Destroy()
	end)
end

local function step(dt: number)
	local now, eye = os.clock(), workspace.CurrentCamera.CFrame.Position
	local phase = SHOWN[ReplicatedStorage:GetAttribute("Phase") :: any] == true
	for target, king in kings do
		local root = rootOf(target)
		local on = target:GetAttribute("ArenaKing") == true
		local wanted = if on and phase and root and target:GetAttribute("Alive") == true then 1 else 0
		king.seen += math.clamp(wanted - king.seen, -4 * dt, 2 * dt)
		if root then
			local back = Vector3.new(root.Position.X - eye.X, 0, root.Position.Z - eye.Z)
			back = if back.Magnitude > 0.1 then back.Unit else Vector3.zAxis
			-- Le corps d'un autre joueur s'efface quand il me colle (Controllers/NearFade) : ses pièces aussi.
			local close = if target == me then 1 else math.clamp(((root.Position - eye).Magnitude - 10) / 8, 0, 1)
			for i, coin in king.coins do
				local angle = 2 * math.pi * (now / ORBIT_TIME + i / COINS)
				local out = Vector3.new(math.cos(angle), 0, math.sin(angle))
				local bob = 0.25 * math.sin(2.2 * now + i * 2)
				coin.part.CFrame = CFrame.new(root.Position + out * ORBIT + Vector3.new(0, ORBIT_HEIGHT + bob, 0))
				show(coin.label, 128, now * 0.9 + i / 3)
				local front = math.clamp(-out:Dot(back) * 1.6 - 0.3, 0, 1) -- presque effacée quand elle passe devant lui
				coin.label.ImageTransparency = 1 - (0.95 - 0.7 * front) * king.seen * close
			end
		end
		if not on and king.seen <= 0 then
			king.folder:Destroy()
			kings[target] = nil
		end
	end
	if not next(kings) and link then
		link:Disconnect()
		link = nil
	end
end

local function crownKing(target: Player)
	local folder = Instance.new("Folder")
	folder.Name = "ArenaKingCoins"
	local coins = {}
	for i = 1, COINS do
		local part = holder(Vector3.one * 0.1)
		local gui = Instance.new("BillboardGui")
		gui.Size = UDim2.fromScale(COIN, COIN)
		gui.LightInfluence = 0
		gui.Brightness = 1.7
		gui.MaxDistance = 150
		local label = Instance.new("ImageLabel")
		label.BackgroundTransparency = 1
		label.Size = UDim2.fromScale(1, 1)
		label.Image = IMAGES.coin
		label.ImageRectSize = Vector2.new(128, 128)
		label.ImageTransparency = 1
		label.Parent = gui
		gui.Parent = part
		part.Parent = folder
		coins[i] = { part = part, label = label }
	end
	folder.Parent = workspace
	kings[target] = { target = target, folder = folder, coins = coins, seen = 0 }
	if not link then
		link = RunService.PreRender:Connect(step)
	end
end

-- Pièces gagnées : elles arrivent de tout autour et rentrent dans le roi. Chez lui seulement.
local function gain()
	local root = rootOf(me)
	if not root or os.clock() - lastGain < GAIN_EVERY then
		return
	end
	lastGain = os.clock()
	local ball = holder(Vector3.new(11, 7, 11))
	ball.CFrame = CFrame.new(root.Position + Vector3.new(0, 2, 0))
	ball.Anchored = false
	ball.Massless = true
	local weld = Instance.new("WeldConstraint")
	weld.Part0, weld.Part1 = root, ball
	weld.Parent = ball
	local rain = particles(ball, SPINNING)
	rain.Shape = Enum.ParticleEmitterShape.Sphere
	rain.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
	rain.ShapeInOut = Enum.ParticleEmitterShapeInOut.Inward
	rain.LockedToPart = true
	rain.Lifetime = NumberRange.new(0.45, 0.55)
	rain.Speed = NumberRange.new(9, 10)
	rain.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.25, 0.6),
		NumberSequenceKeypoint.new(1, 0.2),
	})
	ball.Parent = workspace
	rain:Emit(9)
	Debris:AddItem(ball, 0.8)
end

-- L'attribut ArenaKing de ce joueur a changé. `quiet` : il l'était déjà quand on arrive, sans la grande couronne.
function ArenaKingFx.update(target: Player, quiet: boolean)
	if target:GetAttribute("ArenaKing") ~= true then
		return -- les pièces s'effacent toutes seules (step)
	end
	if not kings[target] then
		crownKing(target)
	end
	if not quiet and target:GetAttribute("Alive") == true then
		task.spawn(play, target)
	end
end

function ArenaKingFx.forget(target: Player)
	local king = kings[target]
	if king then
		king.folder:Destroy()
		kings[target] = nil
	end
end

function ArenaKingFx.start()
	local coins = me:GetAttribute("Coins")
	me:GetAttributeChangedSignal("Coins"):Connect(function()
		local now = me:GetAttribute("Coins")
		local more = typeof(now) == "number" and typeof(coins) == "number" and now > coins
		coins = now
		if more and me:GetAttribute("ArenaKing") == true and me:GetAttribute("Alive") == true then
			gain()
		end
	end)
	-- La couronne tombe à l'instant où la carte est prise : images chargées d'avance.
	local list = {}
	for _, id in IMAGES do
		if id ~= "" then
			table.insert(list, id)
		end
	end
	task.spawn(function()
		Images.load(list)
	end)
end

ArenaKingFx.newCrown, ArenaKingFx.pose = newCrown, pose -- essais dans Studio : figer la couronne à un instant donné

return ArenaKingFx
