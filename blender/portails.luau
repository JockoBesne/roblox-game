-- Hub : effets d'entrée des portails d'arène (#224). À lancer dans la place du hub, après blender/objets_hub.luau
-- (barre de commande de Studio). Relançable : il refait tout ce qu'il pose. Animé par Controllers/PortalFx.
-- Gladiator : une herse de fer à piques, qui sort du sol comme les machines du Colisée, devant un couloir d'arches
-- ouvert sur le soleil de l'arène. Pose dans ArenaPortals.Gladiator :
--   Gate {Iron, Rivets} : la herse, fermée (le code la descend de l'attribut Depth) ;
--   Lit {Tunnel, GroundNear, GroundFar} : la lumière, allumée par Controllers/ArenaPortals si l'arène est atteinte ;
--   Fx {Dust, Grit, Sparks} et Slot : poussière, gravier, étincelles, et la fente du sol.
-- Repère : `top`, milieu du dessus du socle ; devant = -Z. Ouverture : 6 de large, 6 de haut plus un demi-cercle de 3.
local portal = workspace.Hub.ArenaPortals.Gladiator
local top = portal.Base.CFrame * CFrame.new(0, portal.Base.Size.Y / 2, 0)
local GATE_Z = -0.5 -- devant le voile (Glow), dans l'épaisseur de l'arche
local IRON, BRONZE = Color3.fromHex("3A3533"), Color3.fromHex("B07A35")
local SUN, SAND = Color3.fromHex("FFD27A"), Color3.fromHex("D9B77E")
local SOFT = "rbxasset://textures/particles/explosion01_implosion_main.dds"

for _, name in { "Gate", "Lit", "Fx", "Slot" } do
	local old = portal:FindFirstChild(name)
	if old then
		old:Destroy()
	end
end

local function part(class: string, size: Vector3, cf: CFrame): BasePart
	local p = Instance.new(class) :: BasePart
	p.Size, p.CFrame, p.Anchored = size, cf, true
	p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = false, false, false, false
	return p
end

local function pane(name: string, size: Vector3, cf: CFrame, parent: Instance): BasePart
	local p = part("Part", size, cf)
	p.Name, p.Transparency, p.Parent = name, 1, parent
	return p
end

local function union(
	name: string,
	pieces: { BasePart },
	color: Color3,
	material: Enum.Material,
	parent: Instance
): BasePart
	for _, p in pieces do
		p.Parent = workspace
	end
	local first = table.remove(pieces, 1) :: any
	local ok, u = pcall(first.UnionAsync, first, pieces, Enum.CollisionFidelity.Box, Enum.RenderFidelity.Automatic)
	first:Destroy()
	for _, p in pieces do
		p:Destroy()
	end
	assert(ok, u)
	u.Name, u.UsePartColor, u.Color, u.Material = name, true, color, material
	u.CFrame = top * CFrame.new(0, 0, GATE_Z) * u.CFrame
	u.Anchored, u.CanTouch, u.CanQuery, u.CanCollide = true, false, false, false
	u.Parent = parent
	return u
end

-- Herse
local gate = Instance.new("Model")
gate.Name = "Gate"
local iron, rivets = {}, {}
local ROWS = { 0.9, 2.4, 3.9, 5.4, 6.9 }
for _, x in { -2.4, -1.2, 0, 1.2, 2.4 } do
	local tip = 6 + math.sqrt(9 - x * x) - 0.15 -- la pique frôle l'arc
	table.insert(iron, part("Part", Vector3.new(0.32, tip - 0.7, 0.3), CFrame.new(x, (tip - 0.7) / 2, 0)))
	for _, s in { -1, 1 } do -- fer de lance : deux coins dos à dos
		local cf = CFrame.new(x + s * 0.13, tip - 0.375, 0) * CFrame.Angles(0, -s * math.pi / 2, 0)
		table.insert(iron, part("WedgePart", Vector3.new(0.3, 0.75, 0.26), cf))
	end
	for _, y in ROWS do
		local cf = CFrame.new(x, y, 0) * CFrame.Angles(0, 0, math.pi / 4)
		table.insert(rivets, part("Part", Vector3.new(0.42, 0.42, 0.46), cf))
	end
end
for _, y in ROWS do
	table.insert(iron, part("Part", Vector3.new(if y > 6 then 5.4 else 5.96, 0.3, 0.24), CFrame.new(0, y, 0)))
end
union("Iron", iron, IRON, Enum.Material.CorrodedMetal, gate).CanCollide = true -- fermée, on s'y cogne
union("Rivets", rivets, BRONZE, Enum.Material.Metal, gate)
gate.WorldPivot = top * CFrame.new(0, 0, GATE_Z)
gate:SetAttribute("Depth", 8.9) -- descente complète : la plus haute pique passe juste sous le socle
gate.Parent = portal

local slot = part("Part", Vector3.new(6.1, 0.04, 0.56), top * CFrame.new(0, 0.01, GATE_Z))
slot.Name, slot.Color, slot.Material, slot.Parent =
	"Slot", Color3.fromHex("17120E"), Enum.Material.SmoothPlastic, portal

-- Couloir d'arches en perspective, de plus en plus clair (SurfaceGui : aucune image à publier). Les coins du panneau
-- sont cachés dans la maçonnerie.
local lit = Instance.new("Model")
lit.Name = "Lit"
lit.Parent = portal
local tunnel = pane("Tunnel", Vector3.new(6, 9, 0.02), top * CFrame.new(0, 4.5, -0.18), lit)
local function gui(p: BasePart): SurfaceGui
	local g = Instance.new("SurfaceGui")
	g.Face = Enum.NormalId.Front
	g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	g.PixelsPerStud = 40
	g.LightInfluence = 0
	g.Parent = p
	return g
end
local g = gui(tunnel)
g.Brightness = 0.7
local W, H, HORIZON = 240, 360, 260 -- pixels ; horizon à hauteur des yeux
local ARCHES = {
	{ 1, "5E3F22", "8A6236" },
	{ 0.8, "7A5430", "B98545" },
	{ 0.63, "A8763C", "DDAA5C" },
	{ 0.48, "D9A24E", "F6CF85" },
	{ 0.35, "FFE09A", "FFF6DC" },
}
for i, a in ARCHES do
	local k: number = a[1]
	local y0, y1 = HORIZON * (1 - k), HORIZON + (H - HORIZON) * k
	local clip = Instance.new("Frame") -- coupe le bas de l'arrondi : il reste une arche posée au sol
	clip.Name = "Arch" .. i
	clip.BackgroundTransparency, clip.ClipsDescendants, clip.ZIndex = 1, true, i
	clip.Position, clip.Size = UDim2.fromOffset(W * (1 - k) / 2, y0), UDim2.fromOffset(W * k, y1 - y0)
	local f = Instance.new("Frame")
	f.BorderSizePixel, f.BackgroundColor3, f.ZIndex = 0, Color3.new(1, 1, 1), i
	f.Size = UDim2.new(1, 0, 1, W * k)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, W * k / 2)
	corner.Parent = f
	local grad = Instance.new("UIGradient") -- sombre à la voûte, clair au sol
	grad.Rotation = 90
	grad.Color = ColorSequence.new(Color3.fromHex(a[2]), Color3.fromHex(a[3]))
	grad.Parent = f
	f.Parent = clip
	clip.Parent = g
end
local light = Instance.new("SpotLight")
light.Face, light.Angle, light.Range, light.Brightness = Enum.NormalId.Front, 110, 18, 0.5
light.Color, light.Shadows, light.Parent = SUN, false, tunnel

-- Soleil versé sur le sol devant l'arche : un sur le socle, un plus bas sur la place. Invisible tant que c'est fermé.
for _, spec in { { "GroundNear", -0.2, -2, 0.03, 0.25, 0.4 }, { "GroundFar", -2.3, -9, -0.56, 0.4, 1 } } do
	local z0: number, z1: number = spec[2], spec[3]
	local cf = top
		* CFrame.new(0, spec[4], (z0 + z1) / 2)
		* CFrame.fromMatrix(Vector3.zero, Vector3.xAxis, Vector3.zAxis)
	local p = pane(spec[1], Vector3.new(5.8, z0 - z1, 0.02), cf, lit)
	local f = Instance.new("Frame")
	f.Name, f.BorderSizePixel, f.BackgroundColor3 = "Sun", 0, SUN
	f.Size, f.BackgroundTransparency = UDim2.fromScale(1, 1), 1
	local grad = Instance.new("UIGradient")
	grad.Rotation = 90
	grad.Transparency = NumberSequence.new(spec[5], spec[6])
	grad.Parent = f
	f.Parent = gui(p)
end

local function emitter(name: string, parent: Instance, props: { [string]: any })
	local e = Instance.new("ParticleEmitter")
	e.Name = name
	for k, v in props do
		(e :: any)[k] = v
	end
	e.Parent = parent
end
local function ramp(...: number): NumberSequence
	local v = { ... }
	local keys = {}
	for i = 1, #v, 2 do
		table.insert(keys, NumberSequenceKeypoint.new(v[i], v[i + 1]))
	end
	return NumberSequence.new(keys)
end

-- Grains de poussière dans la lumière
emitter("Motes", tunnel, {
	Texture = SOFT,
	Color = ColorSequence.new(SUN),
	LightEmission = 1,
	LightInfluence = 0,
	Size = ramp(0, 0, 0.3, 0.16, 1, 0),
	Transparency = ramp(0, 0.2, 1, 0.2),
	Lifetime = NumberRange.new(2, 3.5),
	Rate = 6,
	Speed = NumberRange.new(0.4, 1),
	EmissionDirection = Enum.NormalId.Front,
	SpreadAngle = Vector2.new(25, 25),
	Acceleration = Vector3.new(0, 0.15, 0),
})

-- Poussière et gravier au ras de la fente, étincelles quand les piques frappent l'arc
local fx = pane("Fx", Vector3.new(6, 0.2, 0.8), top * CFrame.new(0, 0.15, GATE_Z), portal)
emitter("Dust", fx, {
	Texture = "rbxasset://textures/particles/smoke_main.dds",
	Color = ColorSequence.new(SAND, Color3.fromHex("B8935A")),
	LightEmission = 0,
	LightInfluence = 0.6,
	Size = ramp(0, 0.8, 0.3, 2, 1, 3.4),
	Transparency = ramp(0, 0.75, 0.15, 0.5, 1, 1),
	Lifetime = NumberRange.new(0.8, 1.5),
	Rate = 40,
	Speed = NumberRange.new(2.5, 7),
	Drag = 3,
	SpreadAngle = Vector2.new(75, 75),
	EmissionDirection = Enum.NormalId.Top,
	Rotation = NumberRange.new(0, 360),
	RotSpeed = NumberRange.new(-40, 40),
	Enabled = false,
})
emitter("Grit", fx, {
	Texture = SOFT,
	Color = ColorSequence.new(Color3.fromHex("6B4A2A")),
	LightEmission = 0,
	LightInfluence = 1,
	Size = ramp(0, 0.3, 1, 0.18),
	Lifetime = NumberRange.new(0.5, 0.9),
	Rate = 24,
	Speed = NumberRange.new(9, 18),
	SpreadAngle = Vector2.new(40, 40),
	EmissionDirection = Enum.NormalId.Top,
	Acceleration = Vector3.new(0, -45, 0),
	Enabled = false,
})
local arc = Instance.new("Attachment")
arc.Name, arc.Position, arc.Parent = "Arc", Vector3.new(0, 8.2, 0), fx
emitter("Sparks", arc, {
	Texture = SOFT,
	Color = ColorSequence.new(Color3.fromHex("FFF1C9"), Color3.fromHex("FF8A2A")),
	LightEmission = 1,
	LightInfluence = 0,
	Brightness = 4,
	Size = ramp(0, 0.3, 1, 0),
	Squash = ramp(0, 2.2, 1, 0.5),
	Orientation = Enum.ParticleOrientation.VelocityParallel,
	Lifetime = NumberRange.new(0.25, 0.5),
	Rate = 0,
	Speed = NumberRange.new(14, 30),
	Drag = 3,
	SpreadAngle = Vector2.new(180, 180),
	Acceleration = Vector3.new(0, -40, 0),
	Enabled = false,
})
