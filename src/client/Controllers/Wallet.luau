--!strict
-- Hub : porte-monnaie sauvegardé (attribut Wallet, écrit par Systems/PlayerData), en haut à droite, au bord de
-- l'écran, sur la ligne des boutons de Roblox.
-- En partie, c'est le HUD qui affiche les pièces de la Coupe. Masquable dans le menu Réglages (Settings.shown("Coins")).

local Players = game:GetService("Players")

local Settings = require(script.Parent.Settings)

local Wallet = { Place = "Hub" } -- hub seulement (Shared/Bootstrap)

function Wallet.start()
	local player = Players.LocalPlayer
	local gui = Instance.new("ScreenGui")
	gui.Name = "Wallet"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 10
	gui.ScreenInsets = Enum.ScreenInsets.TopbarSafeInsets -- la partie libre de la barre de Roblox
	gui.Parent = player:WaitForChild("PlayerGui")
	local function visible()
		gui.Enabled = Settings.shown("Coins")
	end
	visible()
	Settings.changed.connect(visible)

	local panel = Instance.new("Frame")
	panel.Name = "Coins" -- la roue dentée s'y colle (Controllers/SettingsMenu)
	panel.AnchorPoint = Vector2.new(1, 0.5)
	panel.Position = UDim2.new(1, -4, 0.5, 0)
	panel.Size = UDim2.fromOffset(150, 44)
	panel.BackgroundColor3 = Color3.fromRGB(20, 24, 40)
	panel.BackgroundTransparency = 0.15
	panel.Parent = gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 14)
	corner.Parent = panel

	local coin = Instance.new("Frame")
	coin.Name = "Coin"
	coin.AnchorPoint = Vector2.new(0, 0.5)
	coin.Position = UDim2.new(0, 8, 0.5, 0)
	coin.Size = UDim2.fromOffset(30, 30)
	coin.BackgroundColor3 = Color3.fromRGB(255, 196, 40)
	coin.Parent = panel
	local round = Instance.new("UICorner")
	round.CornerRadius = UDim.new(0.5, 0)
	round.Parent = coin
	local rim = Instance.new("UIStroke")
	rim.Color = Color3.fromRGB(200, 130, 20)
	rim.Thickness = 2
	rim.Parent = coin

	local amount = Instance.new("TextLabel")
	amount.Name = "Amount"
	amount.BackgroundTransparency = 1
	amount.Position = UDim2.fromOffset(46, 4)
	amount.Size = UDim2.new(1, -54, 1, -8)
	amount.Font = Enum.Font.FredokaOne
	amount.TextScaled = true
	amount.TextXAlignment = Enum.TextXAlignment.Left
	amount.TextColor3 = Color3.fromRGB(255, 244, 205)
	amount.Parent = panel

	local function refresh()
		local value = player:GetAttribute("Wallet")
		amount.Text = if typeof(value) == "number" then tostring(value) else "…" -- « … » : sauvegarde en chargement
	end
	player:GetAttributeChangedSignal("Wallet"):Connect(refresh)
	refresh()
end

return Wallet
