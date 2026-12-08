--!strict
-- Écran du choix de bonus (GAME.md, section 5) : 3 cartes pendant la pause, un clic ou un doigt envoie ChooseBonus.
-- Le serveur décide : sans choix à temps, il prend une carte au hasard. L'écran se ferme au choix ou à la fin de
-- la pause. Version fonctionnelle simple : le style (couleurs de rareté, icônes, manette) vient avec l'issue #17.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BonusData = require(ReplicatedStorage.Shared.BonusData)
local Net = require(ReplicatedStorage.Shared.Net)
local Types = require(ReplicatedStorage.Shared.Types)

local BonusCards = {}

local gui: ScreenGui? = nil

local function close()
	if gui then
		gui:Destroy()
		gui = nil
	end
end

local function open(offer: Types.BonusOffer)
	close()
	local screen = Instance.new("ScreenGui")
	screen.Name = "BonusCards"
	screen.ResetOnSpawn = false
	gui = screen

	local row = Instance.new("Frame")
	row.AnchorPoint = Vector2.new(0.5, 0.5)
	row.Position = UDim2.fromScale(0.5, 0.5)
	row.Size = UDim2.fromScale(0.8, 0.4)
	row.BackgroundTransparency = 1
	row.Parent = screen
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.Padding = UDim.new(0.02, 0)
	layout.Parent = row

	for _, id in offer.ids do
		local bonus = BonusData.byId[id]
		if bonus then
			local card = Instance.new("TextButton")
			card.Name = id
			card.Size = UDim2.fromScale(0.3, 1)
			card.BackgroundColor3 = Color3.fromRGB(30, 30, 40)
			card.TextColor3 = Color3.new(1, 1, 1)
			card.TextScaled = true
			card.Font = Enum.Font.GothamBold
			card.Text = `{bonus.name}\n\n{bonus.description}`
			card.Parent = row
			Instance.new("UICorner").Parent = card
			card.Activated:Connect(function()
				Net.fireServer("ChooseBonus", id)
				close()
			end)
		end
	end
	screen.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
end

function BonusCards.start()
	Net.onClient("BonusOffer", open)
	ReplicatedStorage:GetAttributeChangedSignal("Phase"):Connect(function()
		if ReplicatedStorage:GetAttribute("Phase") ~= "Pause" then
			close()
		end
	end)
end

return BonusCards
