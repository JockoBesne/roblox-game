--!strict
-- Compteur de pièces cartoon, le même au hub (Controllers/Wallet) et en partie (Controllers/HUD) : grosse pièce d'or
-- qui dépasse d'une plaque violette, nombre en Fredoka. Tient dans la barre des boutons de Roblox.
-- Pas de init/start : une boîte à outils.

local Cartoon = require(script.Parent.Cartoon)
local XPBar = require(script.Parent.XPBar)

local CoinPill = {}

CoinPill.HEIGHT = 38 -- px
local COIN = 46

export type Pill = { panel: Frame, coin: ImageLabel, amount: TextLabel, scale: UIScale }

-- Panneau nommé « Coins » : la roue dentée s'y colle (Controllers/SettingsMenu).
function CoinPill.build(parent: Instance): Pill
	local panel = Instance.new("Frame")
	panel.Name = "Coins"
	panel.AnchorPoint = Vector2.new(1, 0.5)
	panel.Size = UDim2.fromOffset(0, CoinPill.HEIGHT)
	panel.AutomaticSize = Enum.AutomaticSize.X
	panel.BorderSizePixel = 0
	panel.Parent = parent
	Cartoon.paint(panel, Cartoon.ROW, true)
	Cartoon.corner(panel, UDim.new(0.45, 0))
	Cartoon.outline(panel, 3)

	local coin = XPBar.picture(panel, XPBar.COIN, Vector2.new(20, CoinPill.HEIGHT / 2 - 1), COIN, 3, {
		Color3.fromHex("fff3a0"),
		Color3.fromHex("ffa51f"),
	})
	coin.Name = "Coin"

	local amount = Cartoon.label(panel, "Amount", "0", 24, Color3.fromHex("fff6cf"), 2.5)
	amount.TextScaled = false
	amount.TextSize = 24
	amount.AutomaticSize = Enum.AutomaticSize.X
	amount.Position = UDim2.fromOffset(46, 0)
	amount.Size = UDim2.new(0, 34, 1, -5) -- au moins deux chiffres ; la bande du relief est en bas
	amount.TextXAlignment = Enum.TextXAlignment.Left
	amount.ZIndex = 2
	local space = Instance.new("UIPadding") -- à droite du nombre, dans sa largeur
	space.PaddingRight = UDim.new(0, 14)
	space.Parent = amount
	local scale = Instance.new("UIScale")
	scale.Parent = coin
	return { panel = panel, coin = coin, amount = amount, scale = scale }
end

return CoinPill
