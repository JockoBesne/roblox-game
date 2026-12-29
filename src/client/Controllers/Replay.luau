--!strict
-- Partie : petit bouton « Rejouer » en haut à droite, discret (décision de Paul, #130), pour les éliminés et les
-- spectateurs. Un clic : retour au hub, directement dans la file (Systems/HubReturn). Sans clic : on reste en
-- tribune jusqu'à la fin de la Coupe, puis tout le monde repart au hub. Visible aussi en fin de Coupe : si le retour
-- automatique rate, le joueur peut réessayer.
-- Entraînement (#224) : à sa place, un gros bouton HUB bleu avec une maison (#387), pour quitter pendant la partie ; une
-- fois la partie finie, les boutons sont dans le récap (Controllers/TrainingRecap).
-- Replay.hubButton(parent, maxSize) : ce même bouton HUB, à placer ; les récaps s'en servent aussi.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Cartoon = require(script.Parent.Cartoon)
local Net = require(ReplicatedStorage.Shared.Net)
local Texts = require(ReplicatedStorage.Shared.Texts)

local Replay = { Place = "Match" } -- partie seulement (Shared/Bootstrap)

local HOUSE = "rbxassetid://78146955240667" -- art/menu-hub/maison.png

local sent = false
local refresh: () -> () = function() end -- remplie par start()

local function training(): boolean
	return ReplicatedStorage:GetAttribute("Training") == true
end

-- Un seul départ ; le serveur refuse de toute façon un deuxième.
local function leave(remote: "Replay" | "LeaveMatch")
	if sent then
		return
	end
	sent = true
	refresh()
	Net.fireServer(remote)
end

-- Retour au hub, directement dans la file : bouton du coin, ou « Rejouer » du récap (Controllers/Recap).
function Replay.go()
	leave("Replay")
end

-- Retour au hub, sans file.
function Replay.hub()
	leave("LeaveMatch")
end

function Replay.hubButton(parent: Instance, maxSize: number): TextButton
	local button = Cartoon.button(parent, "Hub", Texts.Training.Hub, Cartoon.BLUE, maxSize)
	-- Maison et texte côte à côte, dans un cadre de forme fixe : ils restent groupés si le bouton est large.
	local row = Instance.new("Frame")
	row.Name = "Row"
	row.BackgroundTransparency = 1
	row.AnchorPoint = Vector2.new(0.5, 0.5)
	row.Position = UDim2.fromScale(0.5, 0.44)
	row.Size = UDim2.fromScale(0.9, 0.72)
	row.Parent = button
	local ratio = Instance.new("UIAspectRatioConstraint")
	ratio.AspectRatio = 2.8
	ratio.Parent = row
	local house = Instance.new("ImageLabel")
	house.Name = "House"
	house.BackgroundTransparency = 1
	house.Image = HOUSE
	house.ScaleType = Enum.ScaleType.Fit
	house.Size = UDim2.fromScale(0.36, 1)
	house.Parent = row
	local label = button:FindFirstChild("Label") :: TextLabel
	label.AnchorPoint = Vector2.new(1, 0.5)
	label.Position = UDim2.fromScale(1, 0.5)
	label.Size = UDim2.fromScale(0.6, 0.8)
	label.Parent = row
	return button
end

function Replay.start()
	local player = Players.LocalPlayer
	local gui = Instance.new("ScreenGui")
	gui.Name = "Replay"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 15
	gui.Parent = player:WaitForChild("PlayerGui")

	-- Un peu sous les pièces (Controllers/HUD) : petit, pour ne pas gêner la vue.
	local again = Cartoon.button(gui, "Replay", Cartoon.upper(Texts.Replay), Cartoon.GREEN, 22)
	again.Size = UDim2.fromOffset(132, 44)
	again.Activated:Connect(Replay.go)
	-- Plus gros : on doit trouver tout de suite comment quitter l'entraînement. Controllers/TopCombos se place dessous.
	local hub = Replay.hubButton(gui, 34)
	hub.Size = UDim2.fromOffset(170, 60)
	hub.Activated:Connect(Replay.hub)
	for _, button in { again, hub } do
		button.AnchorPoint = Vector2.new(1, 0)
		button.Position = UDim2.new(1, -12, 0, 12)
		button.Rotation = -2
	end

	function refresh()
		local phase = ReplicatedStorage:GetAttribute("Phase")
		local out = phase ~= nil and phase ~= "Lobby" and player:GetAttribute("Alive") ~= true
		again.Visible = not sent and not training() and (phase == "End" or out)
		hub.Visible = not sent and training() and phase ~= "End"
	end
	-- Départ raté (ou Studio, qui ne téléporte pas) : le serveur le signale, le bouton revient.
	player:GetAttributeChangedSignal("ReplayFailedAt"):Connect(function()
		sent = false
		refresh()
	end)
	player:GetAttributeChangedSignal("Alive"):Connect(refresh)
	ReplicatedStorage:GetAttributeChangedSignal("EndsAt"):Connect(refresh)
	refresh()
end

return Replay
