--!strict
-- Style « cartoon » de l'interface (maquette Figma « Direction artistique » du 20/12/2026) : couleurs vives, contour
-- foncé épais, relief en bas des boutons (bande plus sombre du dégradé), police Fredoka One avec contour.
-- Pas de init/start : une boîte à outils pour les écrans (Shop, SettingsMenu).

local Cartoon = {}

Cartoon.INK = Color3.fromHex("1b1030") -- contours et ombres
Cartoon.FONT = Font.fromEnum(Enum.Font.FredokaOne)

-- Couleurs : { clair, foncé } d'un dégradé de haut en bas.
export type Pair = { Color3 }
Cartoon.GREEN = { Color3.fromHex("5ee35a"), Color3.fromHex("22a52b") } :: Pair -- acheter, valider
Cartoon.RED = { Color3.fromHex("ff5a5a"), Color3.fromHex("d62a3a") } :: Pair -- fermer
Cartoon.BLUE = { Color3.fromHex("4fc3ff"), Color3.fromHex("2a7de0") } :: Pair -- onglets, équiper
Cartoon.VIOLET = { Color3.fromHex("b77bff"), Color3.fromHex("7a3fe0") } :: Pair -- rare, touche en attente
Cartoon.YELLOW = { Color3.fromHex("ffe14d"), Color3.fromHex("ffa51f") } :: Pair -- bandeau de titre, pièces
Cartoon.WHITE = { Color3.fromHex("ffffff"), Color3.fromHex("d9d4f0") } :: Pair -- capsule de touche, équipé
Cartoon.GREY = { Color3.fromHex("8a86a3"), Color3.fromHex("5e5a78") } :: Pair -- indisponible
Cartoon.WINDOW = { Color3.fromHex("2b2152"), Color3.fromHex("1b1438") } :: Pair -- fond de fenêtre
Cartoon.ROW = { Color3.fromHex("3d3170"), Color3.fromHex("30265c") } :: Pair -- lignes et panneaux
Cartoon.MUTED = Color3.fromHex("c9c0f2") -- petits textes sur fond violet

-- Dégradé vertical ; relief = bande foncée en bas et reflet clair en haut, comme un bouton qu'on a envie d'appuyer.
function Cartoon.paint(gui: GuiObject, pair: Pair, relief: boolean?): UIGradient
	gui.BackgroundColor3 = Color3.new(1, 1, 1)
	local g = gui:FindFirstChild("Paint") :: UIGradient?
	if not g then
		local created = Instance.new("UIGradient")
		created.Name = "Paint"
		created.Rotation = 90
		created.Parent = gui
		g = created
	end
	local light, dark = pair[1], pair[2]
	local paint = g :: UIGradient
	if relief then
		local lip = dark:Lerp(Color3.new(), 0.25)
		paint.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, light:Lerp(Color3.new(1, 1, 1), 0.3)),
			ColorSequenceKeypoint.new(0.12, light),
			ColorSequenceKeypoint.new(0.8, dark),
			ColorSequenceKeypoint.new(0.81, lip),
			ColorSequenceKeypoint.new(1, lip),
		})
	else
		paint.Color = ColorSequence.new(light, dark)
	end
	return paint
end

function Cartoon.corner(gui: GuiObject, radius: UDim)
	local c = Instance.new("UICorner")
	c.CornerRadius = radius
	c.Parent = gui
end

-- Contour foncé autour d'un cadre (pas de son texte).
function Cartoon.outline(gui: GuiObject, thickness: number, color: Color3?): UIStroke
	local s = Instance.new("UIStroke")
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Color = color or Cartoon.INK
	s.Thickness = thickness
	s.Parent = gui
	return s
end

-- Texte Fredoka qui remplit son cadre (au plus maxSize px), avec contour foncé si stroke > 0.
function Cartoon.label(
	parent: Instance,
	name: string,
	value: string,
	maxSize: number,
	color: Color3?,
	stroke: number?
): TextLabel
	local l = Instance.new("TextLabel")
	l.Name = name
	l.BackgroundTransparency = 1
	l.FontFace = Cartoon.FONT
	l.Text = value
	l.TextColor3 = color or Color3.new(1, 1, 1)
	l.TextScaled = true
	l.Size = UDim2.fromScale(1, 1)
	l.Parent = parent
	local limit = Instance.new("UITextSizeConstraint")
	limit.MaxTextSize = maxSize
	limit.Parent = l
	local thickness = if stroke == nil then 2 else stroke
	if thickness > 0 then
		local s = Instance.new("UIStroke")
		s.Color = Cartoon.INK
		s.Thickness = thickness
		s.Parent = l
	end
	return l
end

-- Bouton cartoon : dégradé avec relief, coins arrondis, contour, texte contouré dans un enfant « Label »
-- (un UIStroke ne peut pas entourer à la fois le cadre et le texte d'un même bouton).
function Cartoon.button(parent: Instance, name: string, value: string, pair: Pair, maxSize: number?): TextButton
	local b = Instance.new("TextButton")
	b.Name = name
	b.Text = ""
	b.AutoButtonColor = true
	b.BorderSizePixel = 0
	b.Parent = parent
	Cartoon.paint(b, pair, true)
	Cartoon.corner(b, UDim.new(0.25, 0))
	Cartoon.outline(b, 3)
	local l = Cartoon.label(b, "Label", value, maxSize or 22)
	l.AnchorPoint = Vector2.new(0.5, 0.5)
	l.Position = UDim2.fromScale(0.5, 0.44) -- un peu haut : la bande du relief est en bas
	l.Size = UDim2.fromScale(0.86, 0.56)
	return b
end

-- Texte du Label d'un bouton fait par Cartoon.button.
function Cartoon.setText(b: GuiObject, value: string)
	local l = b:FindFirstChild("Label")
	if l and l:IsA("TextLabel") then
		l.Text = value
	end
end

-- Majuscules, accents compris (string.upper ne touche qu'aux lettres sans accent : « DERNIèRE »).
local ACCENTS = {
	["é"] = "É",
	["è"] = "È",
	["ê"] = "Ê",
	["ë"] = "Ë",
	["à"] = "À",
	["â"] = "Â",
	["ç"] = "Ç",
	["î"] = "Î",
	["ï"] = "Ï",
	["ô"] = "Ô",
	["ù"] = "Ù",
	["û"] = "Û",
}
function Cartoon.upper(value: string): string
	return (string.gsub(value:upper(), "\195[\160-\191]", ACCENTS))
end

-- Pièce dorée (petite, à côté des prix et du solde).
function Cartoon.coin(parent: Instance): Frame
	local c = Instance.new("Frame")
	c.Name = "Coin"
	c.BorderSizePixel = 0
	c.SizeConstraint = Enum.SizeConstraint.RelativeYY
	c.Parent = parent
	Cartoon.paint(c, Cartoon.YELLOW)
	Cartoon.corner(c, UDim.new(0.5, 0))
	Cartoon.outline(c, 2)
	return c
end

-- Bandeau jaune du haut d'une fenêtre (hauteur en part de la fenêtre), coins du bas droits et trait foncé dessous.
function Cartoon.header(window: GuiObject, height: number, radius: number): Frame
	-- Frame.Active n'arrête pas un clic vers un bouton placé derrière (le voile, qui ferme la fenêtre) : un bouton, si.
	local shield = Instance.new("TextButton")
	shield.Name = "ClickShield"
	shield.Text = ""
	shield.AutoButtonColor = false
	shield.Selectable = false
	shield.BackgroundTransparency = 1
	shield.Size = UDim2.fromScale(1, 1)
	shield.ZIndex = window.ZIndex -- premier enfant : au-dessus du voile, sous le reste de la fenêtre
	shield.Parent = window

	local function part(parent: Instance, name: string, y: number, h: number): Frame
		local f = Instance.new("Frame")
		f.Name = name
		f.BorderSizePixel = 0
		f.Position = UDim2.fromScale(0, y)
		f.Size = UDim2.fromScale(1, h)
		f.Parent = parent
		return f
	end
	local yellow = Cartoon.YELLOW
	local header = part(window, "Header", 0, height)
	Cartoon.paint(header, yellow)
	Cartoon.corner(header, UDim.new(0, radius))
	-- Moitié basse sans coins arrondis (mêmes couleurs que la moitié basse du dégradé).
	Cartoon.paint(part(header, "Square", 0.5, 0.5), { yellow[1]:Lerp(yellow[2], 0.5), yellow[2] })
	local line = part(header, "Line", 1, 0)
	line.BackgroundColor3 = Cartoon.INK
	line.AnchorPoint = Vector2.new(0, 1)
	line.Size = UDim2.new(1, 0, 0, 3)
	return header
end

return Cartoon
