--!strict
-- Hub : porte-monnaie sauvegardé (attribut Wallet, écrit par Systems/PlayerData), en haut à droite, au bord de
-- l'écran, sur la ligne des boutons de Roblox.
-- En partie, c'est le HUD qui affiche les pièces de la Coupe. Masquable dans le menu Réglages (Settings.shown("Coins")).

local Players = game:GetService("Players")

local CoinPill = require(script.Parent.CoinPill)
local Settings = require(script.Parent.Settings)
local XPBar = require(script.Parent.XPBar)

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

	local pill = CoinPill.build(gui)
	pill.panel.Position = UDim2.new(1, -8, 0.5, 0)

	local function refresh()
		local value = player:GetAttribute("Wallet")
		pill.amount.Text = if typeof(value) == "number" then XPBar.spaced(value) else "…" -- « … » : sauvegarde en chargement
	end
	player:GetAttributeChangedSignal("Wallet"):Connect(refresh)
	refresh()
end

return Wallet
