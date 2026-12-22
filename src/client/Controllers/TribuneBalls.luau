--!strict
-- Partie : les 4 balles des Tribunes en 3D (issue #248), sculptées par le code, sans modèle importé. Le même modèle
-- sert partout : ombres et gagnante de la roulette (TribuneDraw), icône du bouton (TribuneView), vol (TribuneThrow).
--   Slow : gelée bleue qui goutte ; Ice : cristal taillé hérissé de pointes ; Frag : sphère en 8 morceaux autour d'un
--   cœur lumineux ; Fire : roche noire fissurée de lave, couronnée de flammes.
-- TribuneBalls.build(balle) : un modèle ancré d'environ 3 studs, centré sur son pivot.
-- TribuneBalls.view(parent, balle, ombre?) : la même balle à l'écran, avec contour épais (ou en silhouette).
-- Les formes creusées (GeometryService) sont faites une fois au départ ; avant, ou si l'appareil échoue, une boule simple.

local GeometryService = game:GetService("GeometryService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Cartoon = require(script.Parent.Cartoon)
local Config = require(ReplicatedStorage.Shared.Config)

local TribuneBalls = { Place = "Match" } -- partie seulement (Shared/Bootstrap)

local WHITE = Color3.new(1, 1, 1)
local SMOOTH = Enum.Material.SmoothPlastic
local NEON = Enum.Material.Neon
local CSG = { SplitApart = false, CollisionFidelity = Enum.CollisionFidelity.Box } -- décor : pas de collision fine

local templates: { [string]: Model } = {}
local spikeShape: BasePart? = nil -- pyramide d'un stud, pointe vers le haut : cristaux et flammes

export type View = { frame: Frame, models: { Model } }

local function part(shape: Enum.PartType, size: Vector3, color: Color3, material: Enum.Material): Part
	local p = Instance.new("Part")
	p.Shape = shape
	p.Size = size
	p.Color = color
	p.Material = material
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	return p
end

local function ball(size: number, color: Color3, material: Enum.Material?): Part
	return part(Enum.PartType.Ball, Vector3.one * size, color, material or SMOOTH)
end

-- Boule étirée (goutte).
local function egg(size: Vector3, color: Color3, at: CFrame): Part
	local p = part(Enum.PartType.Block, size, color, SMOOTH)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = p
	p.CFrame = at
	return p
end

local function settle(p: BasePart)
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = false
end

local function first(results: { any }): BasePart
	return results[1] :: BasePart
end

-- Pyramide `size` posée en `at`, pointe vers le haut de `at`.
function TribuneBalls.spike(size: Vector3, color: Color3, material: Enum.Material, at: CFrame): BasePart
	local p: BasePart
	if spikeShape then
		p = spikeShape:Clone()
	else
		p = part(Enum.PartType.Block, Vector3.one, color, material)
	end
	p.Size = size
	p.Color = color
	p.Material = material
	p.CFrame = at * CFrame.new(0, size.Y / 2, 0)
	settle(p)
	return p
end

local function sculptSpike(): BasePart
	local corners: { BasePart } = {}
	for i = 0, 3 do
		local c = Instance.new("CornerWedgePart")
		c.Size = Vector3.new(0.5, 1, 0.5)
		-- Le sommet d'un CornerWedge est au coin (+X, -Z) : les quatre sommets se rejoignent au centre.
		c.CFrame = CFrame.Angles(0, i * math.pi / 2, 0) * CFrame.new(-0.25, 0, 0.25)
		table.insert(corners, c)
	end
	local base = table.remove(corners, 1) :: BasePart
	local shape = first(GeometryService:UnionAsync(base, corners, CSG));
	(shape :: any).UsePartColor = true
	return shape
end

-- Directions réparties sur une sphère (spirale d'or).
local function around(count: number, i: number): Vector3
	local y = 1 - (i - 0.5) * 2 / count
	local angle = i * 2.39996
	local r = math.sqrt(1 - y * y)
	return Vector3.new(math.cos(angle) * r, y, math.sin(angle) * r)
end

-- Repère dont le haut suit `up`, à `distance` du centre.
local function outward(up: Vector3, distance: number): CFrame
	local side = if math.abs(up.Y) > 0.95 then Vector3.xAxis else Vector3.yAxis
	local right = up:Cross(side).Unit
	return CFrame.fromMatrix(up * distance, right, up)
end

local sculpt: { [string]: (Model, Color3) -> () } = {}

function sculpt.Slow(model, color)
	local deep = color:Lerp(Color3.fromRGB(10, 50, 200), 0.55)
	local pale = color:Lerp(WHITE, 0.55)
	ball(2.5, color).Parent = model
	-- La gelée claire qui coule par-dessus, puis les gouttes tout autour.
	egg(Vector3.new(2.62, 1.9, 2.62), pale, CFrame.new(0, 0.42, 0)).Parent = model
	for i = 1, 7 do
		local angle = i / 7 * math.pi * 2
		local long = 1.05 + (i * 3 % 4) * 0.3
		local at = CFrame.Angles(0, angle, 0) * CFrame.new(0, 0.5 - long / 2, -1.1) * CFrame.Angles(0.04, 0, 0)
		egg(Vector3.new(0.78, long, 0.5), pale, at).Parent = model
	end
	egg(Vector3.new(2.2, 0.9, 2.2), deep, CFrame.new(0, -0.86, 0)).Parent = model
	-- Bulles.
	for i = 1, 6 do
		local bubble = ball(0.34 + (i % 3) * 0.12, WHITE:Lerp(color, 0.15), NEON)
		bubble.Position = around(6, i) * 1.25 + Vector3.new(0, 0.2, 0)
		bubble.Parent = model
	end
end

function sculpt.Ice(model, color)
	local cuts: { BasePart } = {}
	for i, angles in { { 45, 0, 0 }, { 0, 45, 0 }, { 0, 0, 45 }, { 35, 45, 0 } } do
		local cut = part(Enum.PartType.Block, Vector3.one * (1.8 + i * 0.03), color, SMOOTH)
		cut.CFrame = CFrame.Angles(math.rad(angles[1]), math.rad(angles[2]), math.rad(angles[3]))
		table.insert(cuts, cut)
	end
	local base = table.remove(cuts, 1) :: BasePart
	local gem = first(GeometryService:IntersectAsync(base, cuts, CSG));
	(gem :: any).UsePartColor = true
	gem.Color = color:Lerp(Color3.fromRGB(40, 140, 255), 0.45)
	gem.Parent = model
	for i = 1, 14 do
		local long = 0.95 + (i % 2) * 0.2
		local tint = if i % 2 == 0 then color else color:Lerp(WHITE, 0.7)
		local width = 0.74
		TribuneBalls.spike(Vector3.new(width, long, width), tint, SMOOTH, outward(around(14, i), 0.72)).Parent = model
	end
end

function sculpt.Frag(model, color)
	ball(2, Color3.fromRGB(255, 170, 255), NEON).Parent = model
	for x = -1, 1, 2 do
		for y = -1, 1, 2 do
			for z = -1, 1, 2 do
				local block = part(Enum.PartType.Block, Vector3.one * 1.5, color, SMOOTH)
				block.Position = Vector3.new(x, y, z) * 0.86
				local piece = first(GeometryService:IntersectAsync(ball(2.9, color), { block }, CSG));
				(piece :: any).UsePartColor = true
				piece.Name = "Piece" -- TribuneThrow les écarte avant l'éclatement
				piece.Color = if x * y * z > 0 then color else color:Lerp(Color3.fromRGB(70, 20, 170), 0.5)
				piece.Position += Vector3.new(x, y, z) * 0.09
				piece.Parent = model
			end
		end
	end
end

function sculpt.Fire(model, color)
	local yellow = Color3.fromRGB(255, 215, 50)
	local lava = Color3.fromRGB(235, 72, 10) -- le Neon éclaircit : on part plus foncé
	ball(2.2, lava, NEON).Parent = model
	local cracks: { BasePart } = {}
	local random = Random.new(7) -- toujours les mêmes fissures
	for i = 1, 5 do
		local crack = part(Enum.PartType.Block, Vector3.new(0.17, 4, 4), color, SMOOTH)
		crack.CFrame = outward(around(5, i), random:NextNumber(0.05, 0.75)) * CFrame.Angles(0, 0, math.pi / 2)
		table.insert(cracks, crack)
	end
	local crust = first(GeometryService:SubtractAsync(ball(2.5, color), cracks, CSG));
	(crust :: any).UsePartColor = true
	crust.Color = Color3.fromRGB(62, 26, 34)
	crust.Parent = model
	-- Couronne de flammes : une grande au milieu, puis deux rangs, jaune dedans et orange dehors.
	TribuneBalls.spike(Vector3.new(1, 1.6, 1), yellow, SMOOTH, CFrame.new(0, 0.9, 0)).Parent = model
	for i = 1, 6 do
		local turn = CFrame.Angles(0, i / 6 * math.pi * 2, 0)
		local tall = if i % 2 == 0 then 1.25 else 0.95
		local at = turn * CFrame.new(0, 0.72, -0.62) * CFrame.Angles(-0.3, 0, 0)
		TribuneBalls.spike(Vector3.new(0.85, tall, 0.7), color, SMOOTH, at).Parent = model
	end
end

local function finish(model: Model)
	for _, p in model:GetChildren() do
		if p:IsA("BasePart") then
			settle(p)
		end
	end
	model.WorldPivot = CFrame.new(0, if model.Name == "Fire" then 0.35 else 0, 0) -- la couronne monte : recentré
	model:PivotTo(CFrame.identity)
end

function TribuneBalls.build(kind: string): Model
	local template = templates[kind]
	if template then
		return template:Clone()
	end
	local simple = Instance.new("Model")
	ball(2.8, (Config.Tribune.Balls :: any)[kind].Color).Parent = simple
	finish(simple)
	return simple
end

-- La même balle d'une seule couleur pleine : silhouettes et contours.
local function flat(kind: string): Model
	local model = TribuneBalls.build(kind)
	for _, p in model:GetChildren() do
		if p:IsA("BasePart") then
			p.Color = WHITE
			p.Material = NEON
		end
	end
	return model
end

local function viewport(parent: Instance, model: Model, scale: number, z: number): ViewportFrame
	local v = Instance.new("ViewportFrame")
	v.BackgroundTransparency = 1
	v.AnchorPoint = Vector2.new(0.5, 0.5)
	v.Position = UDim2.fromScale(0.5, 0.5)
	v.Size = UDim2.fromScale(scale, scale)
	v.ZIndex = z
	v.Ambient = Color3.fromRGB(165, 160, 185)
	v.LightColor = Color3.fromRGB(255, 250, 240)
	v.LightDirection = Vector3.new(0.7, -1, -0.8)
	local camera = Instance.new("Camera")
	camera.FieldOfView = 20
	camera.CFrame = CFrame.lookAt(Vector3.new(0, 3.5, 12), Vector3.zero)
	camera.Parent = v
	v.CurrentCamera = camera
	model.Parent = v
	v.Parent = parent
	return v
end

-- Balle à l'écran, dans un carré qui remplit `parent`. `shadow` : silhouette de cette couleur au lieu de la balle.
-- `bare` : sans contour (petites icônes). Une ombre n'en a pas non plus : une vue de moins à dessiner par carte.
-- Pour la faire tourner : TribuneBalls.turn(vue, angle).
function TribuneBalls.view(parent: Instance, kind: string, z: number, shadow: Color3?, bare: boolean?): View
	local frame = Instance.new("Frame")
	frame.Name = "Ball"
	frame.BackgroundTransparency = 1
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Position = UDim2.fromScale(0.5, 0.5)
	frame.Size = UDim2.fromScale(1, 1)
	frame.ZIndex = z
	frame.Parent = parent
	local square = Instance.new("UIAspectRatioConstraint")
	square.Parent = frame
	local model = if shadow then flat(kind) else TribuneBalls.build(kind)
	local models = { model }
	if not (shadow or bare) then
		local rim = flat(kind)
		table.insert(models, rim)
		viewport(frame, rim, 1.09, z).ImageColor3 = Cartoon.INK
	end
	local front = viewport(frame, model, 1, z + 1)
	if shadow then
		front.ImageColor3 = shadow
	end
	return { frame = frame, models = models }
end

function TribuneBalls.turn(view: View, angle: number)
	local at = CFrame.Angles(0, angle, 0)
	for _, model in view.models do
		model:PivotTo(at)
	end
end

function TribuneBalls.start()
	local ok, shape = pcall(sculptSpike)
	if ok then
		spikeShape = shape
	else
		warn(`TribuneBalls : pas de pointes ({shape})`)
	end
	for _, kind in Config.Tribune.Order do
		local model = Instance.new("Model")
		model.Name = kind
		local made, problem = pcall(function()
			sculpt[kind](model, (Config.Tribune.Balls :: any)[kind].Color)
			return true
		end)
		if made then
			finish(model)
			templates[kind] = model
		else
			warn(`TribuneBalls : {kind} reste une boule simple ({problem})`)
		end
	end
end

return TribuneBalls
