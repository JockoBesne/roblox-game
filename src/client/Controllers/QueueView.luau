--!strict
-- Hub : bandeau de la file d'attente (#130), en haut au centre, tant que le joueur est dans la file
-- (attribut InQueue) : « Recherche de joueurs… 7/12 », « Départ dans 12 s » et un bouton « Quitter ».
-- Un départ raté (attribut TravelFailedAt) s'y affiche quelques secondes.
-- La file elle-même est au serveur (Systems/Queue).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Cartoon = require(script.Parent.Cartoon)
local Config = require(ReplicatedStorage.Shared.Config)
local Juice = require(script.Parent.Juice)
local Sounds = require(script.Parent.Sounds)
local Net = require(ReplicatedStorage.Shared.Net)
local Texts = require(ReplicatedStorage.Shared.Texts)

local TICK = 0.2 -- secondes entre deux mises à jour du compte à rebours
local FAILED_SHOWN = 5 -- secondes
local CALL = 2 -- secondes avant le départ : l'appel « la Coupe est prête »
local WIDTH = 340 -- pixels
local RIGHT = 205 -- pixels gardés à droite de la barre : pièces et roue dentée (Controllers/Wallet, SettingsMenu)

local QueueView = { Place = "Hub" } -- hub seulement (Shared/Bootstrap)

local function label(parent: Instance, name: string, y: number, height: number): TextLabel
	local text = Instance.new("TextLabel")
	text.Name = name
	text.BackgroundTransparency = 1
	text.FontFace = Cartoon.FONT
	text.TextColor3 = Color3.new(1, 1, 1)
	text.TextScaled = true
	text.Position = UDim2.fromScale(0.04, y)
	text.Size = UDim2.fromScale(0.62, height)
	text.TextXAlignment = Enum.TextXAlignment.Left
	text.Parent = parent
	return text
end

function QueueView.start()
	local player = Players.LocalPlayer
	local gui = Instance.new("ScreenGui")
	gui.Name = "QueueView"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 15
	-- Dans la barre de Roblox, à droite de ses icônes : le bandeau ne recouvre pas les menus ouverts.
	gui.ScreenInsets = Enum.ScreenInsets.TopbarSafeInsets
	gui.Parent = player:WaitForChild("PlayerGui")

	local panel = Instance.new("Frame")
	panel.AnchorPoint = Vector2.new(0.5, 0)
	panel.Active = true -- un appui à côté de « Quitter » ne traverse pas jusqu'au menu ouvert
	panel.BackgroundColor3 = Color3.fromRGB(20, 24, 40)
	panel.BackgroundTransparency = 0.15
	panel.Visible = false
	panel.Parent = gui
	-- Au centre de la barre ; sur un petit écran, décalé à gauche (et réduit s'il le faut) pour laisser les pièces.
	local function fit()
		local bar = gui.AbsoluteSize.X
		local width = math.min(WIDTH, bar - RIGHT)
		panel.Size = UDim2.new(0, width, 1, 0)
		panel.Position = UDim2.new(0.5, math.min(0, bar / 2 - RIGHT - width / 2), 0, 0)
	end
	fit()
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 14)
	corner.Parent = panel

	local searching = label(panel, "Searching", 0.1, 0.46)
	local startsIn = label(panel, "StartsIn", 0.56, 0.34)
	startsIn.TextColor3 = Color3.fromRGB(255, 210, 70)

	local leave = Instance.new("TextButton")
	leave.Name = "Leave"
	leave.AnchorPoint = Vector2.new(1, 0.5)
	leave.Position = UDim2.fromScale(0.96, 0.5)
	leave.Size = UDim2.fromScale(0.28, 0.62)
	leave.BackgroundColor3 = Color3.fromRGB(200, 60, 70)
	leave.FontFace = Cartoon.FONT
	leave.TextColor3 = Color3.new(1, 1, 1)
	leave.TextScaled = true
	leave.Text = Texts.QueueLeave
	leave.Parent = panel
	local leaveCorner = Instance.new("UICorner")
	leaveCorner.CornerRadius = UDim.new(0, 10)
	leaveCorner.Parent = leave
	Juice.button(leave)
	leave.Activated:Connect(function()
		Net.fireServer("LeaveQueue")
	end)

	local failedAt: unknown, failedUntil = nil, 0
	local wasQueued, called = player:GetAttribute("InQueue") == true, false
	while true do
		local inQueue = player:GetAttribute("InQueue") == true
		-- Lu en boucle : l'attribut peut être posé avant que ce contrôleur démarre (retour d'une partie).
		local latest = player:GetAttribute("TravelFailedAt")
		if latest ~= failedAt then
			failedAt, failedUntil = latest, os.clock() + FAILED_SHOWN
		end
		local failed = not inQueue and os.clock() < failedUntil
		panel.Visible = inQueue or failed
		if inQueue and not wasQueued then
			Sounds.play("PortalEnter")
			called = false
		end
		wasQueued = inQueue
		startsIn.Visible = inQueue
		leave.Visible = inQueue
		if failed then
			searching.Text = Texts.TravelFailed
		end
		if inQueue then
			local count = ReplicatedStorage:GetAttribute("QueueCount")
			local endsAt = ReplicatedStorage:GetAttribute("QueueEndsAt")
			searching.Text = string.format(
				Texts.QueueSearching,
				if typeof(count) == "number" then count else 1,
				Config.Queue.MaxPlayers
			)
			local left = if typeof(endsAt) == "number" then endsAt - workspace:GetServerTimeNow() else 0
			if typeof(endsAt) == "number" and endsAt > 0 and left <= CALL and not called then
				called = true
				Sounds.play("MatchFound")
			end
			startsIn.Text = string.format(Texts.QueueStartsIn, math.max(0, math.ceil(left)))
		end
		task.wait(TICK)
	end
end

return QueueView
