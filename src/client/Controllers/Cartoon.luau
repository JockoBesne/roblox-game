--!strict
-- Style « cartoon » de l'interface (maquette Figma « Direction artistique » du 20/12/2026) : couleurs vives, contour
-- foncé épais, relief en bas des boutons (bande plus sombre du dégradé), police Fredoka One avec contour.
-- Pas de init/start : une boîte à outils pour les écrans (Shop, SettingsMenu).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Juice = require(script.Parent.Juice)
local Texts = require(ReplicatedStorage.Shared.Texts)

local Cartoon = {}

Cartoon.INK = Color3.fromHex("1b1030") -- contours et ombres
-- Fredoka n'a que nos lettres : les autres écritures (russe, chinois, arabe…) y seraient très fines, à côté de chiffres
-- épais. Pour elles, Nunito en gras, ronde aussi. `text` : un texte écrit dans la langue à afficher.
function Cartoon.fontFor(text: string): Font
	if utf8.codepoint(text) >= 0x400 then
		return Font.new("rbxasset://fonts/families/Nunito.json", Enum.FontWeight.Heavy)
	end
	return Font.fromEnum(Enum.Font.FredokaOne)
end
Cartoon.FONT = Cartoon.fontFor(Texts.Close)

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
-- Couleur de chaque rareté (cartes, filtres, étiquettes).
Cartoon.RARITY = {
	Common = Cartoon.GREEN,
	Rare = Cartoon.BLUE,
	Epic = Cartoon.VIOLET,
	Legendary = { Color3.fromHex("ffc23d"), Color3.fromHex("ff7a1f") },
	Mythic = { Color3.fromHex("ff4a45"), Color3.fromHex("7d0a1c") }, -- comme le coffre mythique (ChestOpening)
} :: { [string]: Pair }
-- Couleurs plus vives sous une vitre (Cartoon.glass). Les couleurs absentes d'ici ne changent pas.
local VIVID: { [Pair]: Pair } = {
	[Cartoon.GREEN] = { Color3.fromHex("a4ff3d"), Color3.fromHex("1fd81f") },
	[Cartoon.RED] = { Color3.fromHex("ff6b6b"), Color3.fromHex("ee1230") },
	[Cartoon.BLUE] = { Color3.fromHex("5fe0ff"), Color3.fromHex("1f7bff") },
	[Cartoon.VIOLET] = { Color3.fromHex("d08bff"), Color3.fromHex("7a2bff") },
	[Cartoon.YELLOW] = { Color3.fromHex("fff04a"), Color3.fromHex("ff9d0a") },
}
local DULL: { [Pair]: boolean } = { [Cartoon.GREY] = true, [Cartoon.ROW] = true } -- éteint : pas de reflet
-- Reflets en diagonale : une bande large, une fine.
local STREAKS = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 1),
	NumberSequenceKeypoint.new(0.2, 1),
	NumberSequenceKeypoint.new(0.201, 0.58),
	NumberSequenceKeypoint.new(0.38, 0.7),
	NumberSequenceKeypoint.new(0.381, 1),
	NumberSequenceKeypoint.new(0.43, 1),
	NumberSequenceKeypoint.new(0.431, 0.62),
	NumberSequenceKeypoint.new(0.48, 0.7),
	NumberSequenceKeypoint.new(0.481, 1),
	NumberSequenceKeypoint.new(1, 1),
})
local RIM = NumberSequence.new({ -- liseré, plus clair en haut
	NumberSequenceKeypoint.new(0, 0.1),
	NumberSequenceKeypoint.new(0.6, 0.45),
	NumberSequenceKeypoint.new(1, 0.7),
})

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
	local glass = gui:FindFirstChild("Glass")
	if glass then
		glass:SetAttribute("Dull", DULL[pair] == true)
		pair = VIVID[pair] or pair
	end
	local light, dark = pair[1], pair[2]
	local paint = g :: UIGradient
	if relief then
		local lip = dark:Lerp(Color3.new(), 0.25)
		paint.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, light:Lerp(Color3.new(1, 1, 1), 0.3)),
			ColorSequenceKeypoint.new(0.12, light),
			ColorSequenceKeypoint.new(if glass then 0.83 else 0.8, dark),
			ColorSequenceKeypoint.new(if glass then 0.84 else 0.81, lip),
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

-- La pièce du jeu, la même partout : carrée, centrée sur sa position, taille en part de la hauteur du parent.
local COIN = "rbxassetid://136172010091584" -- art/monnaie/piece.png
function Cartoon.coin(parent: Instance, zindex: number?): ImageLabel
	local coin = Instance.new("ImageLabel")
	coin.Name = "Coin"
	coin.AnchorPoint = Vector2.new(0.5, 0.5)
	coin.BackgroundTransparency = 1
	coin.Image = COIN
	coin.SizeConstraint = Enum.SizeConstraint.RelativeYY
	coin.ZIndex = zindex or 1
	coin.Parent = parent
	return coin
end

-- Vitre posée sur un bouton ou une pastille de prix : liseré clair, reflets en diagonale qui glissent de temps en temps
-- (Juice.glass), couleurs plus vives. À appeler après Cartoon.corner, avant Cartoon.paint et les textes.
function Cartoon.glass(gui: GuiObject)
	local glass = Instance.new("Frame")
	glass.Name = "Glass"
	glass.BackgroundColor3 = Color3.new(1, 1, 1)
	glass.BorderSizePixel = 0
	glass.Position = UDim2.fromOffset(2, 2)
	glass.Size = UDim2.new(1, -4, 1, -4)
	local corner = gui:FindFirstChildOfClass("UICorner")
	if corner then
		corner:Clone().Parent = glass
	end
	local streaks = Instance.new("UIGradient")
	streaks.Name = "Streaks"
	streaks.Rotation = 22
	streaks.Transparency = STREAKS
	streaks.Parent = glass
	local rim = Cartoon.outline(glass, 1.6, Color3.new(1, 1, 1))
	local fade = Instance.new("UIGradient")
	fade.Rotation = 90
	fade.Transparency = RIM
	fade.Parent = rim
	glass:GetAttributeChangedSignal("Dull"):Connect(function()
		local dull = glass:GetAttribute("Dull") == true
		glass.BackgroundTransparency = if dull then 1 else 0
		rim.Transparency = if dull then 0.65 else 0
	end)
	glass.Parent = gui
	Juice.glass(gui, streaks)
end

-- Bouton cartoon : dégradé avec relief et vitre, coins arrondis, contour, texte contouré dans un enfant « Label »
-- (un UIStroke ne peut pas entourer à la fois le cadre et le texte d'un même bouton).
function Cartoon.button(parent: Instance, name: string, value: string, pair: Pair, maxSize: number?): TextButton
	local b = Instance.new("TextButton")
	b.Name = name
	b.SelectionOrder = if name == "Close" then 1 else 0 -- manette : la croix n'est pas le premier choix
	b.Text = ""
	b.BorderSizePixel = 0
	b.Parent = parent
	Cartoon.corner(b, UDim.new(0.25, 0))
	Cartoon.outline(b, 3)
	Cartoon.glass(b)
	Cartoon.paint(b, pair, true)
	local l = Cartoon.label(b, "Label", value, (maxSize or 22) * 1.25)
	local stroke = l:FindFirstChildOfClass("UIStroke")
	if stroke then -- contour épais, en part de la taille des lettres
		stroke.StrokeSizingMode = Enum.StrokeSizingMode.ScaledSize
		stroke.Thickness = 0.12
	end
	l.AnchorPoint = Vector2.new(0.5, 0.5)
	l.Position = UDim2.fromScale(0.5, 0.44) -- un peu haut : la bande du relief est en bas
	l.Size = UDim2.fromScale(0.86, 0.56)
	Juice.button(b) -- s'enfonce, rebondit, s'éclaire
	if value == "X" then -- croix d'une fenêtre : assez grande pour un doigt, même sur le plus petit téléphone
		local limit = Instance.new("UISizeConstraint")
		limit.MinSize = Vector2.new(40, 40)
		limit.Parent = b
	end
	return b
end

-- Pose une icône à gauche du texte d'un bouton (Cartoon.button), quelles que soient ses proportions.
-- `size` : hauteur de l'icône en part de celle du bouton ; elle dépasse un peu, comme un autocollant.
function Cartoon.withIcon(b: TextButton, icon: ImageLabel, size: number?)
	local height = size or 1
	local label = b:FindFirstChild("Label") :: TextLabel
	label.Parent = nil
	icon.Parent = b
	label.Parent = b -- après l'icône : le texte passe dessus
	icon.ZIndex = b.ZIndex
	icon.SizeConstraint = Enum.SizeConstraint.RelativeYY
	local fitted = 0
	local function fit()
		local pixels = b.AbsoluteSize
		local shape = pixels.Y / math.max(pixels.X, 1)
		if pixels.Y < 12 or math.abs(shape - fitted) < fitted * 0.1 then
			return -- pas encore à l'écran, ou seulement en train de grossir
		end
		fitted = shape
		local width = math.min(height * shape, 0.4) -- part de la largeur
		icon.Size = UDim2.fromScale(width / shape, width / shape)
		icon.Position = UDim2.fromScale(0.02 + width / 2, 0.45)
		label.Position = UDim2.fromScale((0.03 + width + 0.95) / 2, 0.44)
		label.Size = UDim2.fromScale(0.92 - width, label.Size.Y.Scale)
	end
	fit()
	b:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
end

-- Texte du Label d'un bouton fait par Cartoon.button.
function Cartoon.setText(b: GuiObject, value: string)
	local l = b:FindFirstChild("Label")
	if l and l:IsA("TextLabel") then
		l.Text = value
	end
end

-- Majuscules, accents et cyrillique compris (string.upper ne touche qu'aux lettres sans accent : « DERNIèRE »).
function Cartoon.upper(value: string): string
	-- En UTF-8, de « à » à « þ », la majuscule est 32 plus bas (sauf ÷, qui n'est pas une lettre).
	local text = string.gsub(value:upper():gsub("ß", "SS"), "\195([\160-\182\184-\190])", function(letter)
		return "\195" .. string.char(letter:byte() - 32)
	end)
	-- Russe : а-п, puis р-я (rangées dans le bloc d'octets suivant), puis ё.
	text = string.gsub(text, "\208([\176-\191])", function(letter)
		return "\208" .. string.char(letter:byte() - 32)
	end)
	text = string.gsub(text, "\209([\128-\143])", function(letter)
		return "\208" .. string.char(letter:byte() + 32)
	end)
	return (string.gsub(text, "\209\145", "\208\129"))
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

-- Titre du bandeau : un peu penché, il remplit la hauteur. `width` en part du bandeau.
function Cartoon.title(header: Instance, value: string, x: number, width: number): TextLabel
	local title = Cartoon.label(header, "Title", value, 52, nil, 3.5)
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.Position = UDim2.fromScale(x, 0.08)
	title.Size = UDim2.fromScale(width, 0.8)
	title.Rotation = -2
	return title
end

return Cartoon
