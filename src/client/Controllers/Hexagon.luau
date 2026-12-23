--!strict
-- Hexagone de statistiques (onglet STATS de Controllers/Profile) : une pointe par statistique, qui pousse à l'ouverture.
-- Dessiné avec des Path2D (traits vectoriels, aucune image). Un Path2D ne se remplit pas : le remplissage est fait
-- d'hexagones de plus en plus petits, assez épais pour se toucher, du plus foncé (bord) au plus clair (centre).
-- Pas de init/start : une boîte à outils pour les écrans.

local TweenService = game:GetService("TweenService")

local Cartoon = require(script.Parent.Cartoon)

local Hexagon = {}

-- share : longueur de la pointe, de 0 à 1.
export type Axis = { name: string, value: string, share: number, colors: Cartoon.Pair }

local RADIUS = 0.33 -- part du cadre (carré)
local FILLS = 9 -- hexagones du remplissage
local SMALLEST = 0.16 -- pointe d'une statistique à 0 : l'hexagone reste visible au niveau 1
local GROW = TweenInfo.new(0.8, Enum.EasingStyle.Back, Enum.EasingDirection.Out, 0, false, 0.15)

local function corner(i: number, distance: number): Vector2
	local angle = math.rad(60 * (i - 1) - 90) -- la 1re pointe en haut, puis dans le sens des aiguilles
	return Vector2.new(math.cos(angle), math.sin(angle)) * distance
end

local function spot(offset: Vector2): UDim2
	return UDim2.fromScale(0.5 + offset.X, 0.5 + offset.Y)
end

-- `parent` doit être carré.
function Hexagon.new(parent: GuiObject, axes: { Axis }, colors: Cartoon.Pair)
	local paths: { { path: Path2D, thickness: number } } = {} -- thickness : part du cadre
	local function path(color: Color3, thickness: number, zindex: number): Path2D
		local p = Instance.new("Path2D")
		p.Color3 = color
		p.Closed = true
		p.ZIndex = zindex
		p.Parent = parent
		table.insert(paths, { path = p, thickness = thickness })
		return p
	end
	local function draw(p: Path2D, distances: { number }, factor: number)
		local points = {}
		for i, distance in distances do
			points[i] = Path2DControlPoint.new(spot(corner(i, distance * factor * RADIUS)))
		end
		p:SetControlPoints(points)
	end
	-- Remplit l'hexagone : du bord vers le centre.
	local step = RADIUS / FILLS
	local function fill(edge: Color3, center: Color3, zindex: number): ({ number }) -> ()
		local layers = {}
		for i = 1, FILLS do
			layers[i] = path(edge:Lerp(center, (i - 1) / (FILLS - 1)), step * 1.25, zindex)
		end
		return function(distances)
			for i, layer in layers do
				draw(layer, distances, 1 - (i - 0.5) / FILLS)
			end
		end
	end

	-- Fond, grille et rayons.
	local full = table.create(#axes, 1)
	fill(Cartoon.WINDOW[2], Cartoon.ROW[1], 2)(full)
	draw(path(Cartoon.INK, 0.016, 5), full, 1)
	for _, ring in { 0.25, 0.5, 0.75 } do
		draw(path(Cartoon.ROW[1]:Lerp(Cartoon.MUTED, 0.25), 0.005, 3), full, ring)
	end
	draw(path(Cartoon.MUTED, 0.006, 6), full, 1)

	-- Forme du joueur.
	local shape = fill(colors[2], colors[1]:Lerp(Color3.new(1, 1, 1), 0.25), 7)
	local border = path(Cartoon.INK, 0.026, 6)
	local rim = path(colors[1]:Lerp(Color3.new(1, 1, 1), 0.5), 0.011, 8)
	local dots = {}
	for i, axis in axes do
		local dot = Instance.new("Frame")
		dot.Name = "Dot"
		dot.AnchorPoint = Vector2.new(0.5, 0.5)
		dot.Size = UDim2.fromScale(0.04, 0.04)
		dot.BorderSizePixel = 0
		dot.ZIndex = 9
		dot.Parent = parent
		Cartoon.paint(dot, axis.colors)
		Cartoon.corner(dot, UDim.new(0.5, 0))
		Cartoon.outline(dot, 2)
		dots[i] = dot

		-- Étiquette au-delà de la pointe : nom, et valeur dans la couleur de la statistique.
		local tag = Instance.new("Frame")
		tag.Name = axis.name
		tag.BackgroundTransparency = 1
		tag.AnchorPoint = Vector2.new(0.5, 0.5)
		local away = corner(i, RADIUS)
		tag.Position = spot(Vector2.new(away.X * 1.32, away.Y * 1.28))
		tag.Size = UDim2.fromScale(0.26, 0.12)
		tag.ZIndex = 10
		tag.Parent = parent
		local name = Cartoon.label(tag, "Name", axis.name, 18, nil, 2)
		name.Size = UDim2.fromScale(1, 0.46)
		name.ZIndex = 10
		local value = Cartoon.label(tag, "Value", axis.value, 24, axis.colors[1], 2)
		value.Position = UDim2.fromScale(0, 0.46)
		value.Size = UDim2.fromScale(1, 0.54)
		value.ZIndex = 10
	end

	local function show(progress: number)
		local distances = {}
		for i, axis in axes do
			distances[i] = math.max(SMALLEST + (1 - SMALLEST) * math.clamp(axis.share, 0, 1) * progress, 0)
			dots[i].Position = spot(corner(i, distances[i] * RADIUS))
		end
		shape(distances)
		draw(border, distances, 1)
		draw(rim, distances, 1)
	end
	local function thicken()
		for _, entry in paths do
			entry.path.Thickness = math.max(entry.thickness * parent.AbsoluteSize.X, 1)
		end
	end
	thicken()
	parent:GetPropertyChangedSignal("AbsoluteSize"):Connect(thicken)
	show(0)

	local grow = Instance.new("NumberValue")
	grow.Parent = parent
	grow.Changed:Connect(show)
	local tween = TweenService:Create(grow, GROW, { Value = 1 })
	parent.Destroying:Connect(function()
		tween:Cancel()
	end)
	tween:Play()
end

return Hexagon
