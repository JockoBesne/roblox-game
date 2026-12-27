--!strict
-- Partie : petit bouton « Rejouer » en haut à droite, discret (décision de Paul, #130), pour les éliminés et les
-- spectateurs. Un clic : retour au hub, directement dans la file (Systems/HubReturn). Sans clic : on reste en
-- tribune jusqu'à la fin de la Coupe, puis tout le monde repart au hub. Visible aussi en fin de Coupe : si le retour
-- automatique rate, le joueur peut réessayer.
-- Entraînement (#224) : le même bouton dit « HUB » et sert à quitter pendant la partie (remote LeaveTraining) ; une fois la
-- partie finie, les boutons sont dans le récap (Controllers/TrainingRecap).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Cartoon = require(script.Parent.Cartoon)
local Net = require(ReplicatedStorage.Shared.Net)
local Texts = require(ReplicatedStorage.Shared.Texts)

local Replay = { Place = "Match" } -- partie seulement (Shared/Bootstrap)

local sent = false

local function training(): boolean
	return ReplicatedStorage:GetAttribute("Training") == true
end
local corner: TextButton? = nil -- le bouton en haut à droite

-- Retour au hub, dans la file (sauf entraînement) : bouton du coin, ou « Rejouer » du récap (Controllers/Recap).
function Replay.go()
	if sent then
		return -- un seul départ ; le serveur refuse de toute façon un deuxième
	end
	sent = true
	if corner then
		corner.Visible = false
	end
	Net.fireServer(if training() then "LeaveTraining" else "Replay")
end

function Replay.start()
	local player = Players.LocalPlayer
	local gui = Instance.new("ScreenGui")
	gui.Name = "Replay"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 15
	gui.Parent = player:WaitForChild("PlayerGui")

	-- Un peu sous les pièces (Controllers/HUD) : petit, pour ne pas gêner la vue.
	local button = Cartoon.button(gui, "Replay", Cartoon.upper(Texts.Replay), Cartoon.GREEN, 22)
	button.AnchorPoint = Vector2.new(1, 0)
	button.Position = UDim2.new(1, -12, 0, 12)
	button.Size = UDim2.fromOffset(132, 44)
	button.Rotation = -2
	button.Visible = false

	corner = button
	local refresh: () -> ()
	button.Activated:Connect(Replay.go)
	-- Départ raté (ou Studio, qui ne téléporte pas) : le serveur le signale, le bouton revient.
	player:GetAttributeChangedSignal("ReplayFailedAt"):Connect(function()
		sent = false
		refresh()
	end)

	function refresh()
		local phase = ReplicatedStorage:GetAttribute("Phase")
		local out = phase ~= nil and phase ~= "Lobby" and player:GetAttribute("Alive") ~= true
		if training() then
			Cartoon.setText(button, Texts.Training.Hub)
			button.Visible = not sent and phase ~= "End"
			return
		end
		button.Visible = not sent and (phase == "End" or out)
	end
	player:GetAttributeChangedSignal("Alive"):Connect(refresh)
	ReplicatedStorage:GetAttributeChangedSignal("EndsAt"):Connect(refresh)
	refresh()
end

return Replay
