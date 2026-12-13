--!strict
-- Partie : petit bouton « Rejouer » en haut à droite, discret (décision de Paul, #130), pour les éliminés et les
-- spectateurs. Un clic : retour au hub, directement dans la file (Systems/HubReturn). Sans clic : on reste en
-- tribune jusqu'à la fin de la Coupe. Visible seulement si le hub est prêt (Config.Places.HubLive), et dans Studio
-- pour tester.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)
local Texts = require(ReplicatedStorage.Shared.Texts)

local Replay = { Place = "Match" } -- partie seulement (Shared/Bootstrap)

function Replay.start()
	if not (Config.Places.HubLive or RunService:IsStudio()) then
		return
	end
	local player = Players.LocalPlayer
	local gui = Instance.new("ScreenGui")
	gui.Name = "Replay"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 15
	gui.Parent = player:WaitForChild("PlayerGui")

	-- Sous la barre de Roblox et la liste des joueurs repliée : petit et transparent, pour ne pas gêner la vue.
	local button = Instance.new("TextButton")
	button.Name = "Replay"
	button.AnchorPoint = Vector2.new(1, 0)
	button.Position = UDim2.new(1, -12, 0, 56)
	button.Size = UDim2.fromOffset(104, 34)
	button.BackgroundColor3 = Color3.fromRGB(20, 24, 40)
	button.BackgroundTransparency = 0.45
	button.Font = Enum.Font.FredokaOne
	button.TextColor3 = Color3.new(1, 1, 1)
	button.TextScaled = true
	button.Text = Texts.Replay
	button.Visible = false
	button.Parent = gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 10)
	corner.Parent = button
	local padding = Instance.new("UIPadding")
	padding.PaddingTop = UDim.new(0, 5)
	padding.PaddingBottom = UDim.new(0, 5)
	padding.Parent = button

	local sent = false
	local refresh: () -> ()
	button.Activated:Connect(function()
		if not sent then
			sent = true -- un seul départ ; le serveur refuse de toute façon un deuxième
			button.Visible = false
			Net.fireServer("Replay")
		end
	end)
	-- Départ raté (ou Studio, qui ne téléporte pas) : le serveur le signale, le bouton revient.
	player:GetAttributeChangedSignal("ReplayFailedAt"):Connect(function()
		sent = false
		refresh()
	end)

	function refresh()
		local phase = ReplicatedStorage:GetAttribute("Phase")
		button.Visible = not sent and phase ~= nil and phase ~= "Lobby" and player:GetAttribute("Alive") ~= true
	end
	player:GetAttributeChangedSignal("Alive"):Connect(refresh)
	ReplicatedStorage:GetAttributeChangedSignal("EndsAt"):Connect(refresh)
	refresh()
end

return Replay
