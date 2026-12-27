--!strict
-- Dessins du passe, des défis et du cadeau du jour (Controllers/PassMenu, DailyTab, GiftMenu), par-dessus Cartoon.
-- Pas de init/start : une boîte à outils. Tout est en proportions du cadre parent.

local TweenService = game:GetService("TweenService")

local Cartoon = require(script.Parent.Cartoon)

local PassArt = {}

PassArt.GOLD = { Color3.fromHex("ffd84a"), Color3.fromHex("f08a12") } :: Cartoon.Pair

-- Dessins gris de la planche de la barre d'XP (Controllers/XPBar), teintés ici : x, y, côté en px.
local SHEET = "rbxassetid://135422422446130"
export type Sprite = "Rays" | "Glow" | "Star" | "Crown"
local SPRITES: { [Sprite]: { number } } = {
	Crown = { 512, 512, 256 },
	Rays = { 0, 768, 256 },
	Glow = { 256, 768, 256 },
	Star = { 512, 768, 256 },
}

function PassArt.place(gui: GuiObject, x: number, y: number, w: number, h: number)
	gui.Position = UDim2.fromScale(x, y)
	gui.Size = UDim2.fromScale(w, h)
end

function PassArt.box(parent: Instance, name: string, pair: Cartoon.Pair?, relief: boolean?): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.BorderSizePixel = 0
	f.BackgroundTransparency = if pair then 0 else 1
	f.Parent = parent
	if pair then
		Cartoon.paint(f, pair, relief)
	end
	return f
end

-- Dessin carré centré en (x, y), de côté `size` × la hauteur du parent.
function PassArt.sprite(
	parent: Instance,
	which: Sprite,
	pair: Cartoon.Pair,
	x: number,
	y: number,
	size: number
): ImageLabel
	local s = SPRITES[which]
	local image = Instance.new("ImageLabel")
	image.Name = which
	image.AnchorPoint = Vector2.new(0.5, 0.5)
	image.BackgroundTransparency = 1
	image.Image = SHEET
	image.ImageRectOffset = Vector2.new(s[1], s[2])
	image.ImageRectSize = Vector2.new(s[3], s[3])
	image.SizeConstraint = Enum.SizeConstraint.RelativeYY
	PassArt.place(image, x, y, size, size)
	image.Parent = parent
	local tint = Instance.new("UIGradient")
	tint.Rotation = 90
	tint.Color = ColorSequence.new(pair[1], pair[2])
	tint.Parent = image
	return image
end

-- Pièce d'or : tranche, cœur gravé d'une étoile, reflet.
function PassArt.coin(parent: Instance, x: number, y: number, size: number): Frame
	local rim = PassArt.box(parent, "Coin", Cartoon.YELLOW, true)
	rim.AnchorPoint = Vector2.new(0.5, 0.5)
	rim.SizeConstraint = Enum.SizeConstraint.RelativeYY
	PassArt.place(rim, x, y, size, size)
	Cartoon.corner(rim, UDim.new(0.5, 0))
	Cartoon.outline(rim, 2.5)
	local core = PassArt.box(rim, "Core", { Color3.fromHex("ffb52b"), Color3.fromHex("ef8310") })
	core.AnchorPoint = Vector2.new(0.5, 0.5)
	PassArt.place(core, 0.5, 0.47, 0.7, 0.7)
	Cartoon.corner(core, UDim.new(0.5, 0))
	PassArt.sprite(core, "Star", { Color3.fromHex("fffbd6"), Color3.fromHex("ffe14d") }, 0.5, 0.5, 0.92)
	local glint = PassArt.box(rim, "Glint")
	glint.BackgroundColor3 = Color3.new(1, 1, 1)
	glint.BackgroundTransparency = 0.25
	glint.Rotation = -40
	PassArt.place(glint, 0.1, 0.17, 0.26, 0.11)
	Cartoon.corner(glint, UDim.new(0.5, 0))
	return rim
end

-- Dessin d'une récompense en pièces : une pièce, ou une pile de trois pour les grands paliers.
function PassArt.coins(parent: Instance, big: boolean)
	if big then
		PassArt.coin(parent, 0.27, 0.6, 0.56).Rotation = -14
		PassArt.coin(parent, 0.73, 0.6, 0.56).Rotation = 14
		PassArt.coin(parent, 0.5, 0.48, 0.76)
	else
		PassArt.coin(parent, 0.5, 0.5, 0.78)
	end
end

-- Pastille ronde avec un signe (cadenas, coche) dans un coin.
function PassArt.mark(parent: Instance, name: string, sign: string, pair: Cartoon.Pair): Frame
	local disc = PassArt.box(parent, name, pair, true)
	disc.AnchorPoint = Vector2.new(0.5, 0.5)
	disc.SizeConstraint = Enum.SizeConstraint.RelativeYY
	Cartoon.corner(disc, UDim.new(0.5, 0))
	Cartoon.outline(disc, 2.5)
	local text = Cartoon.label(disc, "Sign", sign, 40, nil, 0)
	PassArt.place(text, 0.18, 0.14, 0.64, 0.64)
	if sign == "✓" then -- trait fin dans la police : épaissi de sa propre couleur
		local bold = Instance.new("UIStroke")
		bold.Color = Color3.new(1, 1, 1)
		bold.Thickness = 2
		bold.Parent = text
	end
	return disc
end

-- Pastille rouge de notification, en haut à droite d'un bouton. Rend la fonction qui règle le nombre (0 = cachée).
function PassArt.badge(parent: GuiObject): (number) -> ()
	local dot = PassArt.box(parent, "Badge", Cartoon.RED)
	dot.AnchorPoint = Vector2.new(0.5, 0.5)
	dot.SizeConstraint = Enum.SizeConstraint.RelativeYY
	PassArt.place(dot, 0.97, 0.06, 0.6, 0.6)
	dot.ZIndex = 5
	Cartoon.corner(dot, UDim.new(0.5, 0))
	Cartoon.outline(dot, 2)
	local text = Cartoon.label(dot, "Count", "", 20, nil, 1.5)
	PassArt.place(text, 0.1, 0.12, 0.8, 0.76)
	return function(count: number)
		dot.Visible = count > 0
		text.Text = tostring(count)
	end
end

-- Gerbe de récompenses dans `layer` (qui couvre toute la fenêtre), depuis `from` : les pièces vont vers `purse`, les
-- étoiles vers le haut.
function PassArt.fly(layer: GuiObject, from: GuiObject, purse: GuiObject, coins: number, stars: number)
	local origin = layer.AbsolutePosition
	local start = from.AbsolutePosition + from.AbsoluteSize / 2 - origin
	local target = purse.AbsolutePosition + purse.AbsoluteSize / 2 - origin
	local size = layer.AbsoluteSize.Y * 0.055
	for i = 1, coins + stars do
		local angle = i / (coins + stars) * 2 * math.pi
		local spread = start + Vector2.new(math.cos(angle), math.sin(angle)) * size * 1.7
		local piece = PassArt.box(layer, "Piece")
		piece.AnchorPoint = Vector2.new(0.5, 0.5)
		piece.Position = UDim2.fromOffset(start.X, start.Y)
		piece.Size = UDim2.fromOffset(size, size)
		local isCoin = i <= coins
		if isCoin then
			PassArt.coin(piece, 0.5, 0.5, 1)
		else
			PassArt.sprite(piece, "Star", Cartoon.YELLOW, 0.5, 0.5, 1.3)
		end
		local out = TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		TweenService:Create(piece, out, { Position = UDim2.fromOffset(spread.X, spread.Y) }):Play()
		task.delay(0.25 + i * 0.03, function()
			local goal = if isCoin then target else spread - Vector2.new(0, size * 2.5)
			local tween = TweenService:Create(
				piece,
				TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
				{ Position = UDim2.fromOffset(goal.X, goal.Y), Size = UDim2.fromOffset(size * 0.4, size * 0.4) }
			)
			tween.Completed:Once(function()
				piece:Destroy()
			end)
			tween:Play()
		end)
	end
end

return PassArt
