--!strict
-- Flèches du tuto (#352) : au sol du joueur jusqu'au portail PLAY NOW, et une grande qui rebondit au-dessus du portail.
-- Pas de init/start : une boîte à outils pour Controllers/Tutorial.
-- Contrat pour le graphiste : ReplicatedStorage.Assets.Tutorial.GroundArrow (Part plate de 6 × 0,1 × 6 studs, pointe
-- vers -Z) remplace les flèches au sol si elle existe.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Cartoon = require(script.Parent.Cartoon)

local TutorialArrows = {}

local GAP = 6 -- studs entre deux flèches au sol
local MAX = 16
local SIZE = 6 -- studs
local NEAR = 5 -- studs laissés libres devant le joueur

-- Barre arrondie, tournée, dans un cadre carré (tailles en part du cadre).
local function bar(
	parent: GuiObject,
	x: number,
	y: number,
	w: number,
	h: number,
	angle: number,
	color: Color3,
	z: number
)
	local b = Instance.new("Frame")
	b.AnchorPoint = Vector2.new(0.5, 0.5)
	b.Position = UDim2.fromScale(x, y)
	b.Size = UDim2.fromScale(w, h)
	b.Rotation = angle
	b.BorderSizePixel = 0
	b.BackgroundColor3 = color
	b.ZIndex = z
	b.Parent = parent
	Cartoon.corner(b, UDim.new(0.3, 0))
end

-- Flèche vers le bas, dessinée dans un carré : jaune à contour foncé, avec ou sans tige.
function TutorialArrows.draw(parent: Instance, shaft: boolean): Frame
	local square = Instance.new("Frame")
	square.Name = "Arrow"
	square.BackgroundTransparency = 1
	square.AnchorPoint = Vector2.new(0.5, 0.5)
	square.Position = UDim2.fromScale(0.5, 0.5)
	square.Size = UDim2.fromScale(1, 1)
	square.SizeConstraint = Enum.SizeConstraint.RelativeYY
	square.Parent = parent
	local y = if shaft then 0.66 else 0.5
	for layer, color in { Cartoon.INK, Cartoon.YELLOW[2], Cartoon.YELLOW[1] } do
		local grow = if layer == 1 then 0.09 else 0
		local up = if layer == 3 then -0.035 else 0 -- relief : bande orange sous le jaune
		if shaft then
			bar(square, 0.5, 0.4 + up, 0.24 + grow, 0.66 + grow, 0, color, layer)
		end
		bar(square, 0.33, y + up, 0.56 + grow, 0.22 + grow, 45, color, layer)
		bar(square, 0.67, y + up, 0.56 + grow, 0.22 + grow, -45, color, layer)
	end
	return square
end

local function groundArrow(): BasePart
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local folder = assets and assets:FindFirstChild("Tutorial")
	local template = folder and folder:FindFirstChild("GroundArrow")
	local part: BasePart
	if template and template:IsA("BasePart") then
		part = template:Clone()
	else
		part = Instance.new("Part")
		part.Transparency = 1
		part.Size = Vector3.new(SIZE, 0.1, SIZE)
		local face = Instance.new("SurfaceGui")
		face.Face = Enum.NormalId.Top
		face.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		face.PixelsPerStud = 40
		face.LightInfluence = 0
		face.Brightness = 1.6
		face.Parent = part
		TutorialArrows.draw(face, false).Rotation = 180 -- le haut de la face est vers -Z
	end
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.CastShadow = false
	return part
end

-- Montre le chemin vers `zone`, avec `text` au-dessus (à `height` studs). Renvoie la fonction qui retire tout.
function TutorialArrows.guide(zone: BasePart, text: string, height: number?): () -> ()
	local folder = Instance.new("Folder")
	folder.Name = "TutorialArrows"
	folder.Parent = workspace

	local anchor = Instance.new("Attachment")
	anchor.Parent = workspace.Terrain
	anchor.WorldPosition = zone.Position + Vector3.new(0, height or 24, 0)
	local sign = Instance.new("BillboardGui")
	sign.Size = UDim2.fromScale(30, 15)
	sign.LightInfluence = 0
	sign.AlwaysOnTop = true
	sign.Adornee = anchor
	sign.Parent = folder
	local title = Cartoon.label(sign, "Title", text, 100, nil, 4)
	title.Size = UDim2.fromScale(1, 0.32)
	local big = Instance.new("Frame")
	big.BackgroundTransparency = 1
	big.AnchorPoint = Vector2.new(0.5, 0)
	big.Size = UDim2.fromScale(1, 0.52)
	big.Parent = sign
	TutorialArrows.draw(big, true)

	local arrows: { BasePart } = {}
	local params = RaycastParams.new()
	params.RespectCanCollide = true
	local clock = 0
	local link = RunService.Heartbeat:Connect(function(dt)
		clock += dt
		-- Rebond : tombe vite, remonte en ralentissant, et s'écrase un peu en bas.
		local hop = math.abs(math.sin(clock * 3.4))
		big.Position = UDim2.fromScale(0.5, 0.47 - 0.12 * hop)
		big.Size = UDim2.fromScale(1, 0.46 + 0.06 * math.min(hop * 3, 1))

		local character = Players.LocalPlayer.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local shown = 0
		if character and root and root:IsA("BasePart") then
			params.FilterDescendantsInstances = { character, folder }
			local target = zone.Position
			local flat = Vector3.new(root.Position.X - target.X, 0, root.Position.Z - target.Z)
			shown = math.clamp((flat.Magnitude - NEAR) // GAP, 0, MAX)
			for i = 1, shown do
				local arrow = arrows[i] or groundArrow()
				if not arrow.Parent then
					arrow.Parent = folder
					arrows[i] = arrow
				end
				-- Repérées depuis le portail : elles ne glissent pas quand le joueur avance.
				local at = target + flat.Unit * (i * GAP)
				local hit = workspace:Raycast(Vector3.new(at.X, root.Position.Y + 4, at.Z), Vector3.yAxis * -20, params)
				local floor = if hit then hit.Position.Y else root.Position.Y - 3
				local wave = math.max(math.sin(clock * 6 + i * 0.8), 0) -- court vers le portail
				local size = SIZE * (0.78 + 0.3 * wave)
				arrow.Size = Vector3.new(size, 0.1, size)
				arrow.CFrame = CFrame.lookAlong(Vector3.new(at.X, floor + 0.15 + 0.5 * wave, at.Z), -flat)
			end
		end
		for i = #arrows, shown + 1, -1 do
			arrows[i]:Destroy()
			table.remove(arrows, i)
		end
	end)
	return function()
		link:Disconnect()
		anchor:Destroy()
		folder:Destroy()
	end
end

return TutorialArrows
