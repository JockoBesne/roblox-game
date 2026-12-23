--!strict
-- Hub : podium du top 3 de la semaine (#261), trois îles volantes entre deux lampadaires, à gauche des classements.
-- Workspace.Hub.Podium.Rank1 à Rank3 (carte : blender/podium_hub.luau), avec dans chacun :
-- - Screen : la carte du joueur, sur la face avant ; - StatueSpot : les pieds de sa statue, tournée vers l'avant (-Z).
-- Ici : les îles montent du vide quand on les regarde pour la première fois, puis flottent ; carte telle que le joueur
-- l'a personnalisée (Controllers/ProfileCard), pourtour à la couleur de sa place ; statue de son avatar en or, argent ou
-- bronze ; rayons, lumière et étincelles, feu d'artifice pour le n°1. Nouveau joueur : la carte tourne et éclate.
-- Données : attribut Podium (ReplicatedStorage), écrit par Systems/Leaderboards. Podium absent de la carte : ignoré.
-- Tout le mouvement est calculé depuis l'heure, et sauté quand le podium est loin ou hors de l'écran.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Cartoon = require(script.Parent.Cartoon)
local Leaderboard = require(ReplicatedStorage.Shared.Util.Leaderboard)
local ProfileCard = require(script.Parent.ProfileCard)
local Texts = require(ReplicatedStorage.Shared.Texts)
local XPBar = require(script.Parent.XPBar)

local Podium = { Place = "Hub" } -- hub seulement (Shared/Bootstrap)

local FAR = 260 -- studs : plus loin, rien ne bouge
local ENTER = 130 -- studs : les îles montent si on les regarde de plus près que ça
local DEPTH = 75 -- studs : d'où elles montent
local RISE = 2.2 -- secondes
local FLIP = 1.1 -- secondes : la carte fait deux tours, le nouveau joueur apparaît au milieu
local FIREWORK = 4.5 -- secondes entre deux feux d'artifice du n°1
local CARD = Vector2.new(280, 400) -- la carte est dessinée petite (textes gros : on la lit de loin), puis agrandie
local POSE = "rbxassetid://507770677" -- le joueur fête sa place (animation Roblox « cheer »), figé
-- Ce qu'une statue de métal ne garde pas de l'avatar.
local STRIPPED = {
	"Shirt",
	"Pants",
	"ShirtGraphic",
	"BodyColors",
	"SurfaceAppearance",
	"ParticleEmitter",
	"PointLight",
	"SpotLight",
	"Sound",
	"Fire",
	"Sparkles",
	"Smoke",
	"Trail",
}
local WHITE = Color3.new(1, 1, 1)
local PARTY = { Cartoon.YELLOW[1], Cartoon.RED[1], Cartoon.BLUE[1], Cartoon.VIOLET[1], Cartoon.GREEN[1] }

type Look = { rim: Cartoon.Pair, metal: Color3, light: Color3, statue: number, sparks: number, wait: number }
local LOOKS: { Look } = {
	{
		rim = { Color3.fromHex("fff38a"), Color3.fromHex("ff9d1f") },
		metal = Color3.fromHex("ffc02e"),
		light = Color3.fromHex("ffcf4d"),
		statue = 8.5, -- studs : plus haute, elle toucherait le cadre de la carte
		sparks = 16,
		wait = 0.9,
	},
	{
		rim = { Color3.fromHex("ffffff"), Color3.fromHex("93a4c9") },
		metal = Color3.fromHex("cfd9ea"),
		light = Color3.fromHex("a9d4ff"),
		statue = 7,
		sparks = 7,
		wait = 0.45,
	},
	{
		rim = { Color3.fromHex("ffc894"), Color3.fromHex("b8622e") },
		metal = Color3.fromHex("b8703a"),
		light = Color3.fromHex("ffb980"),
		statue = 7,
		sparks = 7,
		wait = 0,
	},
}

type Moving = { part: BasePart, rel: CFrame }
type Island = {
	rank: number,
	look: Look,
	home: CFrame, -- StatueSpot au repos
	cardHome: CFrame, -- Screen au repos
	base: { Moving }, -- île, socle et statue
	card: { Moving }, -- écran, cadre, couronne, rayons
	holder: Frame, -- carte dessinée
	rays: { ImageLabel },
	burst: ParticleEmitter,
	model: Instance,
	statue: Model?,
	shown: string, -- dernière ligne affichée (JSON)
	userId: number?,
	token: number, -- statue demandée : une réponse en retard est jetée
	flip: number?, -- début du tour de carte
	pending: (() -> ())?, -- ce que la carte montre à mi-tour
}

local function ghost(name: string, size: Vector3, at: CFrame, parent: Instance): BasePart
	local p = Instance.new("Part")
	p.Name = name
	p.Transparency = 1
	p.Anchored = true
	p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = false, false, false, false
	p.Size = size
	p.CFrame = at
	p.Parent = parent
	return p
end

local function sparkles(parent: Instance, colors: ColorSequence, size: number): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	e.Color = colors
	e.LightEmission, e.LightInfluence = 0.8, 0
	e.Rotation = NumberRange.new(0, 360)
	e.RotSpeed = NumberRange.new(-90, 90)
	e.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.15, size, size * 0.4),
		NumberSequenceKeypoint.new(1, 0),
	})
	e.Rate = 0
	e.Parent = parent
	return e
end

local function explosion(parent: Instance, colors: ColorSequence, speed: number): ParticleEmitter
	local e = sparkles(parent, colors, 3.2)
	e.Speed = NumberRange.new(speed * 0.5, speed)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Drag = 2.5
	e.Acceleration = Vector3.new(0, -7, 0)
	e.Lifetime = NumberRange.new(1, 1.9)
	return e
end

-- Colonne de lumière derrière l'île, du vide jusqu'au ciel.
local function beam(parent: BasePart, height: number, width: number, color: Color3)
	local a, b = Instance.new("Attachment"), Instance.new("Attachment")
	a.Position, b.Position = Vector3.new(0, -14, 9), Vector3.new(0, height, 9)
	a.Parent, b.Parent = parent, parent
	local ray = Instance.new("Beam")
	ray.Attachment0, ray.Attachment1 = a, b
	ray.FaceCamera = true
	ray.Width0, ray.Width1 = width * 0.6, width
	ray.Color = ColorSequence.new(color)
	ray.LightEmission, ray.LightInfluence = 0.5, 0
	ray.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.25, 0.6),
		NumberSequenceKeypoint.new(1, 1),
	})
	ray.Parent = parent
end

local function surface(part: BasePart, size: Vector2, playerGui: Instance): SurfaceGui
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Podium"
	gui.ResetOnSpawn = false
	gui.Active = false -- jamais de clic : le clic gauche peut être la touche d'une figure
	gui.Adornee = part
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	gui.CanvasSize = size
	gui.LightInfluence = 0
	gui.MaxDistance = FAR
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = playerGui
	return gui
end

-- Rayons qui tournent derrière la carte.
local function halo(island: Instance, screen: BasePart, look: Look, playerGui: Instance): (BasePart, { ImageLabel })
	local side = screen.Size.Y * 2.1
	local part = ghost("Halo", Vector3.new(side, side, 0.1), screen.CFrame * CFrame.new(0, 0, 3.5), island)
	local gui = surface(part, Vector2.new(512, 512), playerGui)
	local middle = Vector2.new(256, 256)
	local glow = XPBar.picture(gui, XPBar.GLOW, middle, 500, 1, { look.light, look.light })
	glow.ImageTransparency = 0.25
	local rays = {}
	for i, size in { 512, 400 } do
		rays[i] =
			XPBar.picture(gui, XPBar.RAYS, middle, size, 1 + i, if i == 1 then look.rim else { WHITE, look.light })
		rays[i].ImageTransparency = 0.2 * i
	end
	return part, rays
end

-- Place libre : « ??? ».
local function drawEmpty(holder: Frame, look: Look)
	local back = Instance.new("Frame")
	back.Name = "Card"
	back.BorderSizePixel = 0
	back.Size = UDim2.fromScale(1, 1)
	back.Parent = holder
	Cartoon.paint(back, look.rim).Rotation = 60
	Cartoon.corner(back, UDim.new(0.07, 0))
	local inner = Instance.new("Frame")
	inner.BorderSizePixel = 0
	inner.Position, inner.Size = UDim2.fromScale(0.035, 0.0245), UDim2.fromScale(0.93, 0.951)
	inner.Parent = back
	Cartoon.paint(inner, Cartoon.WINDOW)
	Cartoon.corner(inner, UDim.new(0.055, 0))
	Cartoon.outline(inner, 2.5)
	local mark = Cartoon.label(inner, "Mark", "???", 100, look.rim[1], 6)
	mark.Position, mark.Size = UDim2.fromScale(0.1, 0.3), UDim2.fromScale(0.8, 0.2)
	local hint = Cartoon.label(inner, "Hint", Texts.PodiumFree, 38, WHITE, 3)
	hint.Position, hint.Size = UDim2.fromScale(0.08, 0.55), UDim2.fromScale(0.84, 0.09)
end

local function drawCard(island: Island, row: Leaderboard.PodiumRow?)
	island.holder:ClearAllChildren()
	if not row then
		drawEmpty(island.holder, island.look)
		return
	end
	local info: ProfileCard.Info = {
		userId = row.u,
		name = row.n,
		level = row.l,
		border = row.b,
		title = row.t,
		showcase = row.s,
		stats = row.k,
	}
	ProfileCard.draw(island.holder, function()
		return info
	end, island.look.rim)
end

-- L'avatar du joueur, avec ses accessoires, coulé dans un seul métal et figé. Attend le réseau ; nil si ça échoue.
local function sculpt(userId: number, look: Look): Model?
	local ok, model = pcall(function(): Model
		return Players:CreateHumanoidModelFromUserIdAsync(userId)
	end)
	if not ok then
		return nil
	end
	model.Name = "Statue"
	local root = model:FindFirstChild("HumanoidRootPart")
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if not root or not root:IsA("BasePart") or not humanoid then
		model:Destroy()
		return nil
	end
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.EvaluateStateMachine = false
	for _, d in model:GetDescendants() do
		if table.find(STRIPPED, d.ClassName) or d:IsA("LuaSourceContainer") then
			d:Destroy()
		elseif d:IsA("SpecialMesh") then
			d.TextureId = ""
			d.VertexColor = Vector3.new(look.metal.R, look.metal.G, look.metal.B)
		elseif d:IsA("BasePart") then
			if d:IsA("MeshPart") then
				d.TextureID = ""
			end
			d.Color = look.metal
			d.Material = Enum.Material.Metal
			d.CanCollide, d.CanTouch, d.CanQuery = false, false, false
			d.Anchored = d == root
		end
	end
	-- Posée très loin sous la carte le temps de prendre la pose.
	model:PivotTo(CFrame.new(0, -400, 0))
	model.Parent = Workspace
	local animator = humanoid:FindFirstChildOfClass("Animator") or Instance.new("Animator")
	animator.Parent = humanoid
	local pose = Instance.new("Animation")
	pose.AnimationId = POSE
	local loaded, track = pcall(animator.LoadAnimation, animator, pose)
	if loaded then
		track:Play(0)
		local limit = os.clock() + 5
		while track.Length == 0 and os.clock() < limit do
			task.wait()
		end
		track.TimePosition = track.Length * 0.5
		track:AdjustSpeed(0)
		task.wait(0.3)
	end
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
		end
	end
	return model
end

-- Pose la statue sur le socle, à la bonne taille, chapeau et bras levés compris.
local function install(island: Island, model: Model)
	local _, size = model:GetBoundingBox()
	model:ScaleTo(model:GetScale() * island.look.statue / size.Y)
	local box, grown = model:GetBoundingBox()
	local pivot = model:GetPivot()
	local turned = island.home * pivot.Rotation:Inverse() * pivot.Rotation
	-- Le milieu du personnage (pas de ses accessoires) au-dessus du socle ; le bas de la boîte sur le socle.
	local drop = pivot.Position.Y - (box.Position.Y - grown.Y / 2)
	model:PivotTo(turned * CFrame.new(0, drop, 0))
	model.Parent = island.model
	island.statue = model
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			table.insert(island.base, { part = d, rel = island.home:ToObjectSpace(d.CFrame) })
		end
	end
end

local function removeStatue(island: Island)
	local statue = island.statue
	if statue then
		for i = #island.base, 1, -1 do
			if island.base[i].part:IsDescendantOf(statue) then
				table.remove(island.base, i)
			end
		end
		statue:Destroy()
		island.statue = nil
	end
end

local since: number? = nil -- début de la montée des îles, nil = encore dans le vide

-- Met les îles à leur place de l'instant `now`.
local function move(islands: { Island }, now: number)
	local parts: { BasePart }, frames: { CFrame } = {}, {}
	for _, island in islands do
		local rise = -DEPTH
		if since then
			local p = math.clamp((now - since - island.look.wait) / RISE, 0, 1) - 1
			rise = -DEPTH * (1 - (1 + 2.2 * p ^ 3 + 1.2 * p ^ 2)) -- dépasse un peu sa place, puis y revient
		end
		local phase = island.rank * 2.1
		local float = CFrame.new(0, rise + 0.55 * math.sin(now * 0.8 + phase), 0)
		local base = float * island.home * CFrame.Angles(0, 0, 0.012 * math.sin(now * 0.55 + phase))
		for _, moving in island.base do
			table.insert(parts, moving.part)
			table.insert(frames, base * moving.rel)
		end
		-- La carte flotte à son propre rythme au-dessus de la statue, et se tourne doucement.
		local turn = 0.07 * math.sin(now * 0.6 + phase)
		local flip = island.flip
		if flip then
			local p = math.min((now - flip) / FLIP, 1)
			turn += 4 * math.pi * p * p * (3 - 2 * p)
			local pending = island.pending
			if p >= 0.5 and pending then
				island.pending = nil
				pending()
			end
			if p >= 1 then
				island.flip = nil
			end
		end
		local bob = 0.25 + 0.25 * math.sin(now * 1.3 + phase)
		local card = float * island.cardHome * CFrame.new(0, bob, 0) * CFrame.Angles(0, turn, 0)
		for _, moving in island.card do
			table.insert(parts, moving.part)
			table.insert(frames, card * moving.rel)
		end
		island.rays[1].Rotation = now * 10 % 360
		island.rays[2].Rotation = -now * 16 % 360
	end
	Workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
end

local function setPlayer(island: Island, row: Leaderboard.PodiumRow?, entered: boolean)
	local key = if row then HttpService:JSONEncode(row) else ""
	if key == island.shown then
		return
	end
	island.shown = key
	local userId = if row then row.u else nil
	local same = userId == island.userId
	if same or not entered then -- même joueur (carte modifiée), ou podium encore dans le vide : sans mise en scène
		island.pending = nil
		drawCard(island, row)
	else
		island.flip = os.clock()
		island.pending = function()
			drawCard(island, row)
			island.burst:Emit(70)
		end
	end
	if same then
		return
	end
	island.userId = userId
	island.token += 1
	local token = island.token
	removeStatue(island)
	if userId then
		task.spawn(function()
			local model = sculpt(userId, island.look)
			for try = 1, 2 do -- réseau : deux autres essais, tant que le joueur garde sa place
				if model or token ~= island.token then
					break
				end
				task.wait(5 * try)
				model = sculpt(userId, island.look)
			end
			if model and token == island.token then
				install(island, model)
				move({ island }, os.clock()) -- l'île est peut-être encore dans le vide
			elseif model then
				model:Destroy()
			end
		end)
	end
end

local function buildIsland(rank: number, model: Instance, playerGui: Instance, lite: boolean): Island?
	local screen, spot = model:FindFirstChild("Screen"), model:FindFirstChild("StatueSpot")
	if not (screen and screen:IsA("BasePart") and spot and spot:IsA("BasePart")) then
		return nil
	end
	local look = LOOKS[rank]
	local home, cardHome = spot.CFrame, screen.CFrame
	local base: { Moving }, card: { Moving } = {}, {}
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			local above = d == screen or d.Name:find("^Podium_Frame") ~= nil or d.Name:find("^Podium_Crown") ~= nil
			local list = if above then card else base
			table.insert(list, { part = d, rel = (if above then cardHome else home):ToObjectSpace(d.CFrame) })
		end
	end
	local haloPart, rays = halo(model, screen, look, playerGui)
	table.insert(card, { part = haloPart, rel = cardHome:ToObjectSpace(haloPart.CFrame) })

	local zoom = if lite then 1.5 else 2.4
	local gui = surface(screen, CARD * zoom, playerGui)
	local scaled = Instance.new("Frame")
	scaled.BackgroundTransparency = 1
	scaled.Size = UDim2.fromOffset(CARD.X, CARD.Y)
	scaled.Parent = gui
	local scale = Instance.new("UIScale")
	scale.Scale = zoom
	scale.Parent = scaled
	local holder = Instance.new("Frame") -- à part : vidé à chaque nouvelle carte
	holder.BackgroundTransparency = 1
	holder.Size = UDim2.fromScale(1, 1)
	holder.Parent = scaled

	-- Étincelles qui montent autour de la statue et de la carte.
	local tall = screen.Size.Y + look.statue
	local air = ghost("Air", Vector3.new(screen.Size.X * 1.5, tall, 8), home * CFrame.new(0, tall / 2, 0), model)
	table.insert(base, { part = air, rel = home:ToObjectSpace(air.CFrame) })
	local rising = sparkles(air, ColorSequence.new(WHITE, look.light), 1)
	rising.Speed = NumberRange.new(1, 3)
	rising.Lifetime = NumberRange.new(1.5, 3)
	rising.Rate = if lite then look.sparks / 2 else look.sparks
	local light = Instance.new("PointLight")
	light.Color = look.light
	light.Range = look.statue * 2.6
	light.Brightness = 0.8
	light.Parent = spot
	beam(spot, 70, screen.Size.X * (if rank == 1 then 1.5 else 0.9), look.light)

	return {
		rank = rank,
		look = look,
		home = home,
		cardHome = cardHome,
		base = base,
		card = card,
		holder = holder,
		rays = rays,
		burst = explosion(screen, ColorSequence.new(WHITE, look.light), 34),
		model = model,
		shown = "?",
		token = 0,
	}
end

local function firework(at: Vector3, color: Color3, lite: boolean)
	local part = ghost("Firework", Vector3.one, CFrame.new(at), Workspace)
	local light = Instance.new("PointLight")
	light.Color, light.Range, light.Brightness = color, 45, 1.5
	light.Parent = part
	local sparks = explosion(part, ColorSequence.new(WHITE, color), 36)
	sparks.LightEmission = 0.3 -- en plein jour, une couleur additive serait blanche sur le ciel
	task.delay(0.05, sparks.Emit, sparks, if lite then 35 else 90) -- émis à sa création, rien ne sortirait
	TweenService:Create(light, TweenInfo.new(0.7), { Brightness = 0 }):Play()
	task.delay(2.5, part.Destroy, part)
end

local function decode(): { Leaderboard.PodiumRow }
	local json = ReplicatedStorage:GetAttribute("Podium")
	local ok, rows = pcall(function()
		return HttpService:JSONDecode(json :: any)
	end)
	return if ok and typeof(rows) == "table" then rows else {}
end

function Podium.start()
	task.spawn(function()
		local hub = Workspace:WaitForChild("Hub", 30)
		local podium = hub and hub:WaitForChild("Podium", 30)
		if not podium then
			return -- pas encore posé sur la carte
		end
		local lite = UserInputService.TouchEnabled -- téléphone : moitié moins de particules, une image sur deux
		local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
		local islands: { Island } = {}
		for rank in LOOKS do
			local model = podium:WaitForChild(`Rank{rank}`, 10)
			local island = model and buildIsland(rank, model, playerGui, lite)
			if island then
				table.insert(islands, island)
			end
		end
		if #islands == 0 then
			return
		end

		local function entered(): boolean
			return since ~= nil and os.clock() - since > RISE + 1
		end
		local function refresh()
			local rows = decode()
			for _, island in islands do
				setPlayer(island, rows[island.rank], entered())
			end
		end
		refresh()
		ReplicatedStorage:GetAttributeChangedSignal("Podium"):Connect(refresh)

		local middle = islands[1].cardHome.Position
		local nextFirework = 0
		local frame = 0
		move(islands, os.clock())
		RunService.RenderStepped:Connect(function()
			local camera = Workspace.CurrentCamera
			local distance = (camera.CFrame.Position - middle).Magnitude
			if distance > FAR then
				return
			end
			local onScreen = false
			for _, island in islands do
				local _, high = camera:WorldToViewportPoint(island.cardHome.Position)
				local _, low = camera:WorldToViewportPoint(island.home.Position)
				onScreen = onScreen or high or low
			end
			local now = os.clock()
			if not since then
				if onScreen and distance < ENTER and not playerGui:FindFirstChild("HubRecap") then
					since = now
					nextFirework = now + RISE + 1
				end
				return
			end
			-- Pendant la montée ou un tour de carte, on continue même si le joueur se détourne.
			local busy = not entered()
			for _, island in islands do
				busy = busy or island.flip ~= nil
			end
			frame += 1
			if not (onScreen or busy) or (lite and frame % 2 == 0) then
				return
			end
			move(islands, now)
			if now > nextFirework and islands[1].userId then
				nextFirework = now + FIREWORK
				for _, side in { -1, 1 } do
					local at = islands[1].cardHome * Vector3.new(side * math.random(13, 24), math.random(8, 18), -3)
					task.delay(if side == 1 then 0.35 else 0, firework, at, PARTY[math.random(#PARTY)], lite)
				end
			end
		end)
	end)
end

return Podium
