--!strict
-- Tuto : le voyage des 5 arènes. Le stade (Controllers/Tutorial) change de monde sans que le joueur s'arrête de jouer :
-- une vague de couleur part de ses pieds et repeint tout sur son passage, le soleil traverse le ciel, et les décors de
-- l'arène surgissent derrière les gradins, comme dans un livre animé. Couleurs et formes : les dessins des arènes.
--   local worlds = TutorialWorlds.new(stadium)
--   worlds.go(theme, quick?) : quick, plus vite et sans le nom de l'arène (défi final).
--   worlds.destroy() : remet le ciel du hub.
-- Tout est fait de pièces simples : rien à télécharger, un seul monde affiché à la fois. Chez ce joueur seulement.

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local ArenaTitle = require(script.Parent.ArenaTitle)
local Arenas = require(script.Parent.Arenas)
local Camera = require(script.Parent.Camera)
local Cartoon = require(script.Parent.Cartoon)
local CharacterFx = require(script.Parent.CharacterFx)
local Config = require(ReplicatedStorage.Shared.Config)
local Flipbook = require(script.Parent.Flipbook)
local Music = require(script.Parent.Music)
local Quality = require(script.Parent.Quality)
local Sounds = require(script.Parent.Sounds)
local Texts = require(ReplicatedStorage.Shared.Texts)
local WaveParty = require(script.Parent.WaveParty)

local TutorialWorlds = {}

export type Worlds = { go: (theme: string, quick: boolean?) -> (), destroy: () -> () }

-- Réglages visuels (le graphiste peut les ajuster ici).
local WAVE = 1.1 -- s pour que la vague traverse l'arène
local REACH = 150 -- studs : jusqu'au décor le plus lointain
local RISE = 0.75 -- s pour qu'un décor surgisse
local DEEP = 90 -- studs sous le sol, avant de surgir
local TITLE = 2.4 -- s du nom de l'arène
local BEHIND = 86 -- rayon des décors : juste derrière les gradins
local SPARK = "rbxasset://textures/particles/sparkles_main.dds"

local hex = Color3.fromHex

-- wall, seats : les pièces d'un même groupe alternent. rim : haut du muret, lumineux si glow.
type World = {
	floor: Color3,
	material: Enum.Material,
	wall: { Color3 },
	rim: Color3,
	glow: boolean,
	seats: { Color3 }, -- en bas et en haut des gradins
	clock: number, -- heure du ciel
	ambient: Color3,
	light: number,
	exposure: number, -- les mondes de nuit restent lisibles
	air: { Color3 }, -- brume : de près, au loin
	density: number,
	tint: Color3,
	motes: { Color3 }, -- ce qui vole dans l'air
	rise: number, -- vitesse à laquelle cela monte
	build: (Instance, Vector3) -> (), -- décors, autour du centre du sol
}

-- Pièces ----------------------------------------------------------------------------------------------------------

local BLOCK, TUBE = Enum.PartType.Block, Enum.PartType.Cylinder
local UPRIGHT = CFrame.Angles(0, 0, math.pi / 2) -- un cylindre de Roblox est couché
local FACING = CFrame.Angles(0, math.pi / 2, 0) -- disque tourné vers le joueur

local function dress(p: BasePart, size: Vector3, at: CFrame, color: Color3, neon: boolean?, parent: Instance)
	p.Size = size
	p.CFrame = at
	p.Color = color
	p.Material = if neon then Enum.Material.Neon else Enum.Material.SmoothPlastic
	p.Anchored = true
	p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = false, false, false, false
	p.Parent = parent
end

local function part(parent: Instance, shape: Enum.PartType, size: Vector3, at: CFrame, color: Color3, neon: boolean?)
	local p = Instance.new("Part")
	p.Shape = shape
	dress(p, size, at, color, neon, parent)
	return p
end

-- Boule écrasée ou étirée.
local function blob(parent: Instance, size: Vector3, at: CFrame, color: Color3, neon: boolean?)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = part(parent, BLOCK, size, at, color, neon)
end

-- Pyramide à base carrée, en quatre coins.
local function spire(parent: Instance, width: number, height: number, at: CFrame, color: Color3, dark: Color3)
	for i = 0, 3 do
		local corner = at * CFrame.Angles(0, i * math.pi / 2, 0) * CFrame.new(-width / 4, height / 2, width / 4)
		local size = Vector3.new(width / 2, height, width / 2)
		dress(Instance.new("CornerWedgePart"), size, corner, if i % 2 == 0 then color else dark, false, parent)
	end
end

-- Flammes au-dessus d'une pièce.
local function fire(from: BasePart, size: number, rate: number)
	local flames = Instance.new("ParticleEmitter")
	flames.Texture = Flipbook.FLAME
	flames.FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4
	flames.FlipbookMode = Enum.ParticleFlipbookMode.OneShot
	flames.Color = ColorSequence.new(hex("ffd24a"), hex("ff3d0a"))
	flames.LightEmission, flames.LightInfluence, flames.Brightness = 0.8, 0, 2.5
	flames.Size = NumberSequence.new(size * 0.7, size)
	flames.Lifetime = NumberRange.new(0.9, 1.5)
	flames.Speed = NumberRange.new(size * 0.5, size * 0.8)
	flames.SpreadAngle = Vector2.new(14, 14)
	flames.Rate = Quality.count(rate)
	flames.Parent = from
end

-- Décor posé à `angle` degrés (0 : devant le joueur au départ), à `far` studs, tourné vers le centre.
local function stand(parent: Instance, center: Vector3, angle: number, far: number): (Model, CFrame)
	local a = math.rad(angle)
	local at = CFrame.lookAt(center + Vector3.new(math.cos(a), 0, math.sin(a)) * far, center)
	local model = Instance.new("Model")
	model.WorldPivot = at
	model.Parent = parent
	return model, at
end

-- Décors ----------------------------------------------------------------------------------------------------------

local function mushroom(model: Model, at: CFrame, size: number, cap: Color3)
	part(model, TUBE, Vector3.new(1.1, 0.34, 0.34) * size, at * CFrame.new(0, size * 0.5, 0) * UPRIGHT, hex("fff3d6"))
	blob(model, Vector3.new(1.3, 0.95, 1.3) * size, at * CFrame.new(0, size * 1.1, 0), cap)
	blob(model, Vector3.new(1.16, 0.3, 1.16) * size, at * CFrame.new(0, size * 0.82, 0), hex("ffe2b8"))
	for _, d in
		{ { 0, 1.33, 0.5, 0.34 }, { -0.36, 1.12, 0.5, 0.22 }, { 0.37, 1.16, 0.49, 0.26 }, { 0.08, 1, 0.61, 0.15 } }
	do
		local spot = CFrame.new(d[1] * size, d[2] * size, -d[3] * size) * CFrame.Angles(0.45, 0, 0)
		blob(model, Vector3.new(d[4], d[4], 0.14) * size, at * spot, hex("fff3a8"), true)
	end
end

local function forest(parent: Instance, center: Vector3)
	local violet, pink = hex("9b5cf0"), hex("ff5f7f")
	-- Angle, taille, couleur : le grand violet du dessin devant le joueur, entouré de roses.
	for i, m in { { 12, 34 }, { 42, 18 }, { -22, 21 }, { 118, 24 }, { 190, 20 }, { 262, 26 } } do
		local model, at = stand(parent, center, m[1], BEHIND + (if i == 1 then 16 else 4))
		mushroom(model, at, m[2], if i == 1 or i == 4 or i == 6 then violet else pink)
	end
	for i = 1, 13 do
		local model, at = stand(parent, center, 27 + i * 27.7, BEHIND + 14 + i * 7 % 18)
		local size = 34 + i * 11 % 17
		for tier = 0, 2 do
			local base = at * CFrame.new(0, size * (0.3 + 0.33 * tier), 0)
			spire(model, size * (0.95 - 0.22 * tier), size * 0.55, base, hex("1f7a63"), hex("15594d"))
		end
	end
end

local function city(parent: Instance, center: Vector3)
	-- Soleil du couchant, coupé de bandes de plus en plus épaisses.
	local sun, low = stand(parent, center, 6, BEHIND + 52)
	part(sun, TUBE, Vector3.new(1, 84, 84), low * CFrame.new(0, 44, 2) * FACING, hex("ff8a3c"), true)
	for i = 0, 4 do
		part(sun, BLOCK, Vector3.new(86, 1.2 + i, 1.6), low * CFrame.new(0, 52 - i * 8, 1.2), hex("3a1470"))
	end
	for i = 0, 17 do
		local wide, tall = 15 + i * 7 % 8, 32 + i * 17 % 34
		local model, at = stand(parent, center, 28 + i * 18, BEHIND + 8 + i % 3 * 9)
		local edge = if i % 2 == 0 then hex("22e6ff") else hex("ff4fd8")
		part(model, BLOCK, Vector3.new(wide, tall, wide), at * CFrame.new(0, tall / 2, 0), hex("231258"))
		part(model, BLOCK, Vector3.new(wide + 1, 1, wide + 1), at * CFrame.new(0, tall, 0), edge, true)
		for side = -1, 1, 2 do
			part(
				model,
				BLOCK,
				Vector3.new(0.7, tall, 0.7),
				at * CFrame.new(side * wide / 2, tall / 2, -wide / 2),
				edge,
				true
			)
		end
		for w = 0, 5 do -- fenêtres allumées, en haut : les gradins cachent le bas
			if (i * 5 + w * 3) % 4 ~= 0 then
				local window = at * CFrame.new((w % 2 - 0.5) * wide * 0.42, tall - 5 - w // 2 * 6, -wide / 2)
				local light = if i % 3 == 0 then hex("ffe45c") else hex("bff3ff")
				part(model, BLOCK, Vector3.new(2.6, 3.2, 0.5), window, light, true)
			end
		end
	end
	local grid = stand(parent, center, 0, 0.01) -- quadrillage lumineux au sol
	for i = -5, 5 do
		local long = 2 * math.sqrt(59 ^ 2 - (i * 10) ^ 2)
		part(
			grid,
			BLOCK,
			Vector3.new(0.35, 0.1, long),
			CFrame.new(center + Vector3.new(i * 10, 0.04, 0)),
			hex("2bd9ff"),
			true
		)
		part(
			grid,
			BLOCK,
			Vector3.new(long, 0.1, 0.35),
			CFrame.new(center + Vector3.new(0, 0.03, i * 10)),
			hex("2bd9ff"),
			true
		)
	end
end

local function colosseum(parent: Instance, center: Vector3)
	local stone, pale, shade = hex("e2bd80"), hex("f6dfae"), hex("5b2b1c")
	for i = 0, 17 do -- étages d'arches, un de plus devant le joueur
		local model, at = stand(parent, center, i * 20 + 6, BEHIND + 4)
		for tier = 0, if i < 2 or i > 15 then 2 else 1 do
			local y = 15 + tier * 17
			part(model, BLOCK, Vector3.new(32, 17, 6), at * CFrame.new(0, y + 8.5, 0), stone)
			part(model, BLOCK, Vector3.new(32.4, 1.8, 7.4), at * CFrame.new(0, y + 16.4, 0), pale)
			for side = -1, 1, 2 do
				part(model, BLOCK, Vector3.new(7.5, 7.5, 6.4), at * CFrame.new(side * 8, y + 4.5, 0), shade)
				part(model, TUBE, Vector3.new(6.4, 7.5, 7.5), at * CFrame.new(side * 8, y + 8.2, 0) * FACING, shade)
			end
		end
	end
	for i = 0, 7 do -- étendards rouges sur le muret
		local model, at = stand(parent, center, i * 45 + 22.5, 59)
		part(model, BLOCK, Vector3.new(7, 10.5, 0.4), at * CFrame.new(0, 7.2, 0), hex("d62a3a"))
		part(model, BLOCK, Vector3.new(7, 1.2, 0.5), at * CFrame.new(0, 2.2, 0), hex("ffcf4d"))
		part(model, TUBE, Vector3.new(0.5, 3.6, 3.6), at * CFrame.new(0, 7.8, -0.1) * FACING, hex("ffcf4d"))
	end
end

local function inferno(parent: Instance, center: Vector3)
	local rock, dark, lava = hex("6b2c38"), hex("451a26"), hex("ff7a1a")
	local volcano, at = stand(parent, center, 10, BEHIND + 48)
	for i = 0, 7 do -- cône tronqué, en marches rondes
		local wide = 96 - i * 10
		local step = at * CFrame.new(0, 4 + i * 9.5, 0) * UPRIGHT
		part(volcano, TUBE, Vector3.new(11, wide, wide), step, if i % 2 == 0 then rock else dark)
	end
	local mouth = at * CFrame.new(0, 77, 0)
	part(volcano, TUBE, Vector3.new(1.6, 23, 23), mouth * UPRIGHT, hex("ffd24a"), true)
	for i, x in { -5, 7, -13 } do -- coulées sur la pente
		for s = 0, 6 do
			local slope = at * CFrame.new(x, 74 - s * 9.5, -14 - s * 5) * CFrame.Angles(0.48, 0, 0)
			local size = Vector3.new((7 - i) * (0.8 + s * 0.09), 11, 4)
			part(volcano, BLOCK, size, slope, if i == 1 then hex("ffc23d") else lava, true)
		end
	end
	fire(part(volcano, BLOCK, Vector3.new(14, 1, 14), mouth, lava, true), 30, 9)
	for i = 1, 14 do
		local model, place = stand(parent, center, 24 + i * 24, BEHIND + 2 + i * 7 % 16)
		spire(model, 17 + i * 5 % 9, 36 + i * 13 % 26, place, rock, dark)
	end
	for i = 0, 7 do -- braseros sur le muret
		local model, place = stand(parent, center, i * 45 + 22.5, 61)
		part(model, TUBE, Vector3.new(1.6, 4.4, 4.4), place * CFrame.new(0, 13.6, 0) * UPRIGHT, dark)
		fire(part(model, BLOCK, Vector3.new(2.6, 0.5, 2.6), place * CFrame.new(0, 14.4, 0), lava, true), 6, 4)
	end
end

local WORLDS: { [string]: World } = {
	Sport = { -- le vrai stade : ses couleurs d'origine, voir repaint
		floor = hex("589646"),
		material = Enum.Material.Grass,
		wall = {},
		rim = hex("f2f2f2"),
		glow = false,
		seats = {},
		clock = 14,
		ambient = hex("808080"),
		light = 2,
		exposure = 0,
		air = { hex("c7dcff"), hex("9cc8ff") },
		density = 0.15,
		tint = Color3.new(1, 1, 1),
		motes = { hex("ffe14d"), hex("4fc3ff") },
		rise = -3,
		build = function() end,
	},
	Forest = {
		floor = hex("52c466"),
		material = Enum.Material.LeafyGrass,
		wall = { hex("1c6b57"), hex("175c4c") },
		rim = hex("9dffb0"),
		glow = true,
		seats = { hex("124a44"), hex("2a8a68") },
		clock = 23.6,
		ambient = hex("b4ecd2"),
		light = 2,
		exposure = 0.6,
		air = { hex("4fb89a"), hex("0f4a4a") },
		density = 0.3,
		tint = hex("eafff2"),
		motes = { hex("f4ff8a"), hex("a8ffb0") },
		rise = 1.5,
		build = forest,
	},
	Neon = {
		floor = hex("21135e"),
		material = Enum.Material.SmoothPlastic,
		wall = { hex("2c1670"), hex("3b1b8a") },
		rim = hex("ff4fd8"),
		glow = true,
		seats = { hex("1c0f50"), hex("4a1f9e") },
		clock = 24,
		ambient = hex("a08cff"),
		light = 1.2,
		exposure = 0.15,
		air = { hex("8a3ff0"), hex("2a0f6e") },
		density = 0.32,
		tint = hex("f3e9ff"),
		motes = { hex("2bd9ff"), hex("ff4fd8") },
		rise = 5,
		build = city,
	},
	Gladiator = {
		floor = hex("eac47c"),
		material = Enum.Material.Sand,
		wall = { hex("d9ad68"), hex("cb9a55") },
		rim = hex("fbe6b8"),
		glow = false,
		seats = { hex("b98445"), hex("edcb8c") },
		clock = 16.2,
		ambient = hex("dcb07c"),
		light = 2.2,
		exposure = 0,
		air = { hex("ffc27a"), hex("ff8a3c") },
		density = 0.3,
		tint = hex("fff3df"),
		motes = { hex("ffe9b8"), hex("ffcf7a") },
		rise = 0.8,
		build = colosseum,
	},
	Inferno = {
		floor = hex("9a3b26"),
		material = Enum.Material.CrackedLava,
		wall = { hex("4a1a22"), hex("3b141c") },
		rim = hex("ff7a1a"),
		glow = true,
		seats = { hex("2b0f16"), hex("6e2422") },
		clock = 23.8,
		ambient = hex("f0a488"),
		light = 1.8,
		exposure = 0.5,
		air = { hex("ff5a22"), hex("5c0f12") },
		density = 0.36,
		tint = hex("ffe9de"),
		motes = { hex("ffb03d"), hex("ff4a14") },
		rise = 9,
		build = inferno,
	},
}

-- Le monde en place ------------------------------------------------------------------------------------------------

type Painted = { part: BasePart, color: Color3, material: Enum.Material, kind: string, height: number, even: boolean }
type Prop = { model: Model, home: CFrame, far: number, done: boolean } -- done : arrivé, on n'y touche plus

local SKY = { "ClockTime", "Ambient", "OutdoorAmbient", "Brightness", "ExposureCompensation" }

-- Pièces visibles du stade, et leur rôle.
local function survey(stadium: Model, ground: number): { Painted }
	local painted: { Painted } = {}
	for _, kind in { "Floor", "Wall", "Tribune", "Decor" } do
		local group = stadium:FindFirstChild(kind)
		local items: { Instance } = if group then group:GetDescendants() else {}
		if group then
			table.insert(items, group)
		end
		for _, item in items do
			if item:IsA("BasePart") and item.Transparency == 0 then
				table.insert(painted, {
					part = item,
					color = item.Color,
					material = item.Material,
					kind = if item:FindFirstAncestor("Rebord") then "Rim" else kind,
					height = math.clamp((item.Position.Y - ground - 5) / 10, 0, 1),
					even = (tonumber(item.Name:match("%d+$")) or 0) % 2 == 0,
				})
			end
		end
	end
	return painted
end

local function repaint(item: Painted, theme: string, world: World)
	local p = item.part
	local home = theme == "Sport"
	if item.kind == "Decor" then -- buts, panneaux, lignes du terrain
		p.Transparency = if home then 0 else 1
		return
	end
	local color, material = item.color, item.material
	if not home then
		if item.kind == "Floor" then
			color, material = world.floor, world.material
		elseif item.kind == "Wall" then
			color = world.wall[if item.even then 1 else 2]
		elseif item.kind == "Rim" then
			color, material = world.rim, if world.glow then Enum.Material.Neon else material
		else
			color = world.seats[1]:Lerp(world.seats[2], item.height)
			color = if item.even then color else color:Lerp(Cartoon.INK, 0.14)
		end
	end
	p.Color, p.Material = color, material
end

local function props(holder: Instance): { Prop }
	local list: { Prop } = {}
	for _, model in holder:GetChildren() do
		if model:IsA("Model") then
			table.insert(list, { model = model, home = model:GetPivot(), far = 0, done = false })
		end
	end
	return list
end

function TutorialWorlds.new(stadium: Model): Worlds
	local floor = stadium:FindFirstChild("Floor") :: BasePart
	local center = floor.Position + Vector3.new(0, math.min(floor.Size.X, floor.Size.Y, floor.Size.Z) / 2, 0)
	local painted = survey(stadium, center.Y)

	-- Ciel du hub, rangé jusqu'à la fin.
	local before: { [string]: any } = {}
	for _, field in SKY do
		before[field] = (Lighting :: any)[field]
	end
	local stored: { Instance } = {}
	for _, child in Lighting:GetChildren() do
		if child:IsA("Atmosphere") or child:IsA("Sky") then
			table.insert(stored, child)
			child.Parent = nil
		end
	end
	local folder = Instance.new("Folder")
	folder.Name = "TutorialWorld"
	folder.Parent = workspace
	local air = Instance.new("Atmosphere")
	air.Haze = 1.4
	air.Parent = Lighting
	local tint = Instance.new("ColorCorrectionEffect")
	tint.Parent = Lighting
	local sky = Instance.new("Sky") -- ciel de Roblox : il suit l'heure, lune et étoiles comprises
	sky.MoonAngularSize = 17
	sky.Parent = Lighting

	local cloud = part(folder, BLOCK, Vector3.new(90, 22, 90), CFrame.new(center + Vector3.new(0, 12, 0)), Cartoon.INK)
	cloud.Transparency = 1
	local motes = Instance.new("ParticleEmitter")
	motes.Texture = SPARK
	motes.LightEmission, motes.LightInfluence, motes.Brightness = 1, 0, 2
	motes.Shape = Enum.ParticleEmitterShape.Box
	motes.Lifetime = NumberRange.new(2.5, 5)
	motes.Speed = NumberRange.new(0.5, 2)
	motes.SpreadAngle = Vector2.new(180, 180)
	motes.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.3, 0.75, 0.3),
		NumberSequenceKeypoint.new(1, 0),
	})
	motes.Rate = Quality.count(34)
	motes.Parent = cloud

	-- Chaque décor est construit une fois, puis rangé : au défi, les 5 reviennent sans à-coup.
	local built: { [string]: { folder: Folder, props: { Prop } } } = {}
	local scene: Folder? = nil
	local moving: RBXScriptConnection? = nil
	local leaving: Folder? = nil -- ancien décor qui s'enfonce

	local function still()
		if moving then
			moving:Disconnect()
			moving = nil
		end
		if leaving then
			leaving.Parent = nil
			leaving = nil
		end
	end

	local function go(theme: string, quick: boolean?)
		local world = WORLDS[theme]
		local index = table.find(Config.Arena.Order, theme)
		if not world or not index then
			return
		end
		still()
		local character = Players.LocalPlayer.Character
		local root = character and character.PrimaryPart
		local from = if root then Vector3.new(root.Position.X, center.Y, root.Position.Z) else center

		-- Le nouveau décor attend sous terre ; l'ancien s'y enfonce.
		if not built[theme] then
			local made = Instance.new("Folder")
			made.Name = theme
			world.build(made, center)
			built[theme] = { folder = made, props = props(made) }
		end
		local new, up = built[theme].folder, built[theme].props
		local down: { Prop } = if scene and scene ~= new then built[scene.Name].props else {}
		for _, list in { up, down } do
			for _, prop in list do
				prop.far = (prop.home.Position - from).Magnitude
				prop.done = false
			end
		end
		for _, prop in up do
			prop.model:PivotTo(prop.home - Vector3.new(0, DEEP, 0))
		end
		new.Parent = folder
		leaving, scene = if scene ~= new then scene else nil, new

		stadium:SetAttribute("Theme", theme) -- balles de cette arène (Shared/Util/BallAssets)
		local distance: { [Painted]: number } = {}
		for _, item in painted do
			distance[item] = (item.part.Position - from).Magnitude
		end
		table.sort(painted, function(a, b)
			return distance[a] < distance[b]
		end)
		motes.Color = ColorSequence.new(world.motes[1], world.motes[2])
		motes.Acceleration = Vector3.new(0, world.rise * 0.6, 0)

		local white = Color3.new(1, 1, 1)
		CharacterFx.ring(from + Vector3.new(0, 0.15, 0), ColorSequence.new(white, Arenas.color(index)), REACH, 1)
		WaveParty.spray(theme, CFrame.new(from))
		Camera.kick(if quick then 7 else 12)
		Sounds.play("HoleBoom", if quick then 1.4 else 1.1)

		local began, pace, painting = os.clock(), if quick then 0.6 else 1, 1
		local clock0 = Lighting.ClockTime
		local hours = (world.clock - clock0) % 24 -- le soleil ne recule jamais
		local ambient0, light0, tint0 = Lighting.Ambient, Lighting.Brightness, tint.TintColor
		local exposure0 = Lighting.ExposureCompensation
		local air0, decay0, density0 = air.Color, air.Decay, air.Density
		moving = RunService.Heartbeat:Connect(function()
			local t = (os.clock() - began) / pace
			local front = REACH * (t / WAVE) ^ 1.3
			while painting <= #painted and distance[painted[painting]] <= front do
				repaint(painted[painting], theme, world)
				painting += 1
			end
			local k = TweenService:GetValue(
				math.clamp(t / (WAVE * 1.4), 0, 1),
				Enum.EasingStyle.Sine,
				Enum.EasingDirection.InOut
			)
			Lighting.ClockTime = (clock0 + hours * k) % 24
			Lighting.Ambient = ambient0:Lerp(world.ambient, k)
			Lighting.OutdoorAmbient = Lighting.Ambient
			Lighting.Brightness = math.lerp(light0, world.light, k)
			Lighting.ExposureCompensation = math.lerp(exposure0, world.exposure, k)
			air.Color, air.Decay = air0:Lerp(world.air[1], k), decay0:Lerp(world.air[2], k)
			air.Density = math.lerp(density0, world.density, k)
			tint.TintColor = tint0:Lerp(world.tint, k)
			tint.Brightness = 0.16 * math.max(0, 1 - t / 0.35)
			local busy = t < WAVE * 1.4 or painting <= #painted
			for _, prop in up do
				local x = math.clamp((t - WAVE * (prop.far / REACH) ^ (1 / 1.3)) / RISE, 0, 1)
				busy = busy or x < 1
				if x > 0 and not prop.done then
					prop.done = x == 1
					local lift = TweenService:GetValue(x, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
					prop.model:PivotTo(prop.home - Vector3.new(0, DEEP * (1 - lift), 0))
				end
			end
			for _, prop in down do
				local x = math.clamp(t * 2 - prop.far / REACH, 0, 1)
				if x > 0 and not prop.done then
					prop.done = x == 1
					prop.model:PivotTo(prop.home - Vector3.new(0, DEEP * x * x, 0))
				end
			end
			if not busy then
				still()
			end
		end)

		Music.visit(theme)
		if not quick then
			Sounds.play(`Arrive{theme}` :: any)
			Music.duck(TITLE)
			task.spawn(ArenaTitle.show, theme, (Texts.ArenaNames :: any)[theme], TITLE)
		end
	end

	return {
		go = go,
		destroy = function()
			still()
			ArenaTitle.hide()
			Music.visit(nil)
			for _, made in { folder, air, tint, sky } :: { Instance } do
				made:Destroy()
			end
			for _, place in built do
				place.folder:Destroy()
			end
			for field, value in before do
				(Lighting :: any)[field] = value
			end
			for _, child in stored do
				child.Parent = Lighting
			end
		end,
	}
end

return TutorialWorlds
