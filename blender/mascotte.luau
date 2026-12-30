-- Mascotte du Stade : pose le footballeur importé (File › Import 3D de mascotte_stade.fbx, sans rien changer aux
-- options) sur son estrade, en face du panneau de score, avec ses projecteurs.
-- À coller dans la barre de commande de Studio (View › Command Bar). Relançable : refait tout Decor.Mascotte sauf le
-- personnage. Le code qui s'en sert (noms à ne pas changer) : src/client/Controllers/Mascot.luau.
local SCALE = 1.4 -- environ 15 studs de haut
local FEET = Vector3.new(78, 32, 0) -- où il retombe ; il court depuis le bord de l'estrade
local FACING = CFrame.Angles(0, math.pi / 2, 0) -- vers le centre du terrain

local arenas = game:GetService("ServerStorage"):FindFirstChild("Arenas")
local arena = arenas and arenas:FindFirstChild("Sport")
if not arena then
	arena = workspace:FindFirstChild("Arena") or workspace:FindFirstChild("Sport")
end
assert(arena and arena:GetAttribute("Theme") == "Sport", "Stade introuvable")
local center = arena.Floor.Position + Vector3.new(0, 0.5, 0)
local decor = arena.Decor

local old = decor:FindFirstChild("Mascotte")
local body = workspace:FindFirstChild("mascotte_stade")
	or (old and old:FindFirstChild("Robaldo"))
	or workspace:FindFirstChild("Robaldo", true)
assert(body, "importer d'abord mascotte_stade.fbx")
local root = Instance.new("Model")
root.Name = "Mascotte"
root.ModelStreamingMode = Enum.ModelStreamingMode.Persistent -- le code a besoin de tout le modèle

local function at(x: number, y: number, z: number): Vector3
	return center + Vector3.new(x, y, z)
end

local function part(parent: Instance, name: string, size: Vector3, cf: CFrame, color: string, material: Enum.Material)
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = Color3.fromHex(color)
	p.Material = material
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

-- Personnage
for _, name in { "InitialPoses", "AnimSaves" } do -- restes de l'import
	local extra = body:FindFirstChild(name)
	if extra then
		extra:Destroy()
	end
end
for _, p in body:GetDescendants() do
	if p:IsA("BasePart") then
		p.Anchored = p.Name == "RootPart"
		p.CanCollide = false
		p.CanTouch = false
		p.CanQuery = false
		p.Massless = true
		p.CastShadow = false -- 180 000 triangles d'ombres en jeu sinon ; un disque la remplace (Ombre)
	end
end
body.RootPart.Transparency = 1
body.Name = "Robaldo"
body:ScaleTo(SCALE)
body:PivotTo(CFrame.new(center + FEET) * FACING)
local controller = body.AnimationController
if not controller:FindFirstChildOfClass("Animator") then
	Instance.new("Animator").Parent = controller
end

-- Estrade
local M = Enum.Material
local stage = Instance.new("Model")
stage.Name = "Estrade"
stage.Parent = root
part(stage, "Gazon", Vector3.new(21, 0.4, 16), CFrame.new(at(71.5, 31.8, 0)), "3F8F3A", M.Grass)
part(stage, "Socle", Vector3.new(21.6, 1.6, 16.6), CFrame.new(at(71.5, 30.8, 0)), "F2F2F2", M.SmoothPlastic)
part(stage, "BordAvant", Vector3.new(0.4, 0.6, 16.8), CFrame.new(at(60.6, 31, 0)), "C8102E", M.SmoothPlastic)
part(stage, "Rampe", Vector3.new(0.3, 0.25, 16.8), CFrame.new(at(60.45, 31.6, 0)), "FFD27A", M.Neon)
for _, side in { -1, 1 } do
	part(
		stage,
		"BordCote",
		Vector3.new(21.8, 0.6, 0.4),
		CFrame.new(at(71.5, 31, side * 8.4)),
		"C8102E",
		M.SmoothPlastic
	)
	local low, high = at(76.5, 20, side * 7), at(66, 30, side * 7)
	part(
		stage,
		"Jambe",
		Vector3.new(0.8, 0.8, (high - low).Magnitude),
		CFrame.lookAt((low + high) / 2, high),
		"5A6068",
		M.Metal
	)
end

local shade = part(
	root,
	"Ombre",
	Vector3.new(0.06, 7, 7),
	CFrame.new(at(FEET.X, 32.03, 0)) * CFrame.Angles(0, 0, math.pi / 2),
	"000000",
	M.SmoothPlastic
)
shade.Shape = Enum.PartType.Cylinder
shade.Transparency = 0.6

-- Projecteurs. Brightness = force pendant la célébration ; au repos, le code la baisse.
local chest = at(FEET.X, 40, 0)
local aim = part(root, "Cible", Vector3.one, CFrame.new(chest), "FFFFFF", M.SmoothPlastic)
aim.Transparency = 1
local aimPoint = Instance.new("Attachment")
aimPoint.Parent = aim

local function spot(parent: BasePart, color: string, brightness: number, range: number, angle: number)
	local light = Instance.new("SpotLight")
	light.Face = Enum.NormalId.Front
	light.Color = Color3.fromHex(color)
	light.Brightness = brightness
	light.Range = range
	light.Angle = angle
	light.Shadows = false
	light.Parent = parent
end

for _, side in { -1, 1 } do
	-- Lumière principale, blanche, de face : elle suit la mascotte.
	local from = at(48, 50, side * 20)
	local follow = part(root, "Poursuite", Vector3.one, CFrame.lookAt(from, chest), "FFFFFF", M.SmoothPlastic)
	follow.Transparency = 1
	spot(follow, "FFF6E6", 6, 60, 38)
	-- Lampe dorée au coin de l'estrade, tournée vers le haut.
	local foot = at(62.2, 32.7, side * 7.2)
	local lamp = part(root, "Lampe", Vector3.new(1.4, 1.2, 1), CFrame.lookAt(foot, at(76, 41, 0)), "2B2D33", M.Metal)
	local lens =
		part(root, "Verre", Vector3.new(1.1, 0.9, 0.1), lamp.CFrame * CFrame.new(0, 0, -0.52), "FFE2A0", M.Neon)
	lens.Parent = lamp
	spot(lamp, "FFC55A", 5, 32, 70)
end

-- Grands faisceaux, depuis deux pylônes du stade.
local source = part(root, "Phares", Vector3.one, CFrame.new(at(0, 69, 0)), "FFFFFF", M.SmoothPlastic)
source.Transparency = 1
for _, name in { "Floodlight1", "Floodlight4" } do
	local start = Instance.new("Attachment")
	start.Name = name
	start.Parent = source
	start.WorldPosition = decor.Floodlights[name]:GetBoundingBox().Position
	local beam = Instance.new("Beam")
	beam.Attachment0 = start
	beam.Attachment1 = aimPoint
	beam.FaceCamera = true
	beam.Width0 = 4
	beam.Width1 = 17
	beam.Segments = 1
	beam.LightEmission = 1
	beam.LightInfluence = 0
	beam.Brightness = 1.2
	beam.Color = ColorSequence.new(Color3.fromHex("FFF3D6"))
	beam.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.72),
		NumberSequenceKeypoint.new(0.75, 0.86),
		NumberSequenceKeypoint.new(1, 1),
	})
	beam.Parent = source
end
body.Parent = root
if old then
	old:Destroy() -- à la fin : une erreur avant n'efface rien
end
root.Parent = decor
game:GetService("ChangeHistoryService"):SetWaypoint("Mascotte du Stade")
print("Mascotte posée dans " .. decor:GetFullName())
