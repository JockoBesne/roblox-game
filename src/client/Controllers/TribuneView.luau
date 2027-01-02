--!strict
-- Partie : boutons des Tribunes (issue #248) en bas de l'écran, pour qui ne joue plus : tirer sa balle, la lancer
-- (Controllers/TribuneThrow), pronostiquer le gagnant. Le serveur (Systems/Tribune) décide de tout.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Cartoon = require(script.Parent.Cartoon)
local Config = require(ReplicatedStorage.Shared.Config)
local Freeze = require(script.Parent.Freeze)
local Net = require(ReplicatedStorage.Shared.Net)
local Recap = require(script.Parent.Recap)
local Texts = require(ReplicatedStorage.Shared.Texts)
local TribuneBalls = require(script.Parent.TribuneBalls)
local TribuneDraw = require(script.Parent.TribuneDraw)
local TribuneRules = require(ReplicatedStorage.Shared.Util.TribuneRules)
local TribuneThrow = require(script.Parent.TribuneThrow)

local TribuneView = { Place = "Match" } -- partie seulement (Shared/Bootstrap)

local player = Players.LocalPlayer

local function place(gui: GuiObject, x: number, y: number, width: number, height: number)
	gui.AnchorPoint = Vector2.new(0.5, 1)
	gui.Position = UDim2.new(0.5, x, 1, y)
	gui.Size = UDim2.fromOffset(width, height)
end

function TribuneView.start()
	local gui = Instance.new("ScreenGui")
	gui.Name = "Tribune"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 14
	gui.Parent = player:WaitForChild("PlayerGui")

	local draw = Cartoon.button(gui, "Draw", Cartoon.upper(Texts.TribuneDraw), Cartoon.VIOLET, 28)
	place(draw, 0, -90, 250, 64)
	local throw = Cartoon.button(gui, "Throw", "", Cartoon.YELLOW, 26)
	place(throw, 0, -112, 250, 62)
	-- La balle en main, dans une pastille qui déborde à gauche du bouton.
	local badge = Instance.new("Frame")
	badge.Name = "Ball"
	badge.AnchorPoint = Vector2.new(0.5, 0.5)
	badge.Position = UDim2.new(0, -34, 0.5, -2)
	badge.Size = UDim2.fromOffset(78, 78)
	badge.ZIndex = 3
	badge.Parent = throw
	Cartoon.paint(badge, Cartoon.ROW)
	Cartoon.corner(badge, UDim.new(0.5, 0))
	Cartoon.outline(badge, 4)
	local badgeKind = ""
	local help = Cartoon.label(gui, "Help", Texts.TribuneHelp, 18)
	place(help, 0, -90, 300, 20)
	local empty = Cartoon.label(gui, "Empty", Texts.TribuneEmpty, 20)
	place(empty, 0, -100, 420, 26)
	local predict = Cartoon.button(gui, "Predict", Cartoon.upper(Texts.TribunePredict), Cartoon.BLUE, 20)
	place(predict, 0, -186, 210, 42)
	local predicted = Cartoon.label(gui, "Predicted", "", 20)
	place(predicted, 0, -186, 320, 26)

	local list = Instance.new("Frame")
	list.Name = "Players"
	list.BackgroundTransparency = 1
	list.Parent = gui
	place(list, 0, -232, 460, 170)
	list.Visible = false
	local grid = Instance.new("UIGridLayout")
	grid.CellSize = UDim2.fromOffset(148, 32)
	grid.CellPadding = UDim2.fromOffset(6, 6)
	grid.HorizontalAlignment = Enum.HorizontalAlignment.Center
	grid.VerticalAlignment = Enum.VerticalAlignment.Bottom
	grid.Parent = list

	local drawing = false
	local listed = "" -- noms affichés : on ne reconstruit la liste que s'ils changent

	local function refresh()
		local phase = ReplicatedStorage:GetAttribute("Phase")
		local out = player:GetAttribute("Alive") == false and phase ~= nil and phase ~= "Lobby" and phase ~= "End"
		out = out and ReplicatedStorage:GetAttribute("Training") ~= true -- entraînement : seul, pas de tribune
		out = out and not Recap.isOpen() -- d'abord le choix : rejouer ou rester
		local wave = out and phase == "Wave" and not drawing
		local held = player:GetAttribute("HeldBall")
		local kind = if typeof(held) == "string" then held else ""
		local drawn = player:GetAttribute("Drawn") == true

		draw.Visible = wave and not drawn
		throw.Visible = wave and kind ~= ""
		help.Visible = throw.Visible
		local key = if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then "R2 : " else ""
		help.Text = key .. Texts.TribuneHelp
		Cartoon.setText(draw, key .. Cartoon.upper(Texts.TribuneDraw))
		empty.Visible = wave and drawn and kind == ""
		if kind ~= "" then
			local rarity = tostring(player:GetAttribute("BallRarity"))
			if badgeKind ~= kind .. rarity then
				badgeKind = kind .. rarity
				Cartoon.paint(badge, TribuneDraw.pair(rarity)) -- fond à la couleur de la rareté
				local old = badge:FindFirstChild("Ball")
				if old then
					old:Destroy()
				end
				TribuneBalls.view(badge, kind, 3)
			end
			local left = player:GetAttribute("ThrowsLeft")
			local name = (Texts.TribuneBalls :: any)[kind]
			Cartoon.setText(throw, `{Cartoon.upper(Texts.TribuneThrow)} {Cartoon.upper(name)} x{left}`)
			Cartoon.paint(throw, {
				(Config.Tribune.Balls :: any)[kind].Color,
				Cartoon.INK:Lerp((Config.Tribune.Balls :: any)[kind].Color, 0.6),
			}, true)
		end

		local alive: { Player } = {}
		for _, other in Players:GetPlayers() do
			if other:GetAttribute("Alive") == true then
				table.insert(alive, other)
			end
		end
		local chosen = player:GetAttribute("Prediction")
		local choice = if typeof(chosen) == "number" and chosen ~= 0 then Players:GetPlayerByUserId(chosen) else nil
		predicted.Visible = out and choice ~= nil and not drawing
		if choice then
			predicted.Text = string.format(Texts.TribunePredicted, choice.DisplayName)
		end
		predict.Visible = out and chosen == 0 and #alive >= 2 and not drawing
		if not predict.Visible then
			list.Visible = false
		end

		local names = ""
		for _, other in alive do
			names ..= other.UserId .. ","
		end
		if list.Visible and names ~= listed then
			listed = names
			for _, child in list:GetChildren() do
				if child:IsA("GuiButton") then
					child:Destroy()
				end
			end
			for _, other in alive do
				local button = Cartoon.button(list, other.Name, other.DisplayName, Cartoon.ROW, 18)
				button.Activated:Connect(function()
					Net.fireServer("Predict", other.UserId)
					list.Visible = false
				end)
			end
		end
	end

	local function drawBall()
		draw.Visible = false
		Net.fireServer("DrawBall")
	end
	draw.Activated:Connect(drawBall)
	UserInputService.InputBegan:Connect(function(input)
		local free = draw.Visible and not Freeze.held() and not GuiService.MenuIsOpen
		if input.KeyCode == Enum.KeyCode.ButtonR2 and free then
			drawBall()
		end
	end)
	predict.Activated:Connect(function()
		list.Visible = not list.Visible
		listed = ""
		refresh()
	end)
	TribuneThrow.wire(throw)
	player:GetAttributeChangedSignal("HeldBall"):Connect(function()
		local kind = player:GetAttribute("HeldBall")
		-- Une balle arrive en main : la roulette, et les boutons attendent la fin.
		if typeof(kind) == "string" and kind ~= "" and player:GetAttribute("Alive") == false then
			drawing = true
			refresh()
			local rarity = tostring(player:GetAttribute("BallRarity"))
			task.spawn(TribuneDraw.play, gui, kind, rarity)
			task.delay(TribuneRules.drawTime(rarity), function()
				drawing = false
				refresh()
			end)
		end
	end)
	-- Les joueurs en vie, la phase et les lancers changent : relu quelques fois par seconde.
	while true do
		refresh()
		task.wait(0.2)
	end
end

return TribuneView
