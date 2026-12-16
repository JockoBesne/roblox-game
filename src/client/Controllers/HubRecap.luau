--!strict
-- Hub : récap de la dernière Coupe au retour (GAME.md, section 4, « Le hub », #163). Le serveur publie l'attribut
-- LastRun (JSON, Systems/PlayerData) une seule fois, depuis la sauvegarde ; on l'affiche quand il arrive.
-- Arène et vague atteintes, pièces, score, nouveautés (record, arène), XP gagnée et barre de niveau (attribut XP).
-- « PLAY AGAIN » entre dans la file (remote PlayAgain), « Fermer » cache le panneau.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local Level = require(ReplicatedStorage.Shared.Util.Level)
local Net = require(ReplicatedStorage.Shared.Net)
local Texts = require(ReplicatedStorage.Shared.Texts)

local HubRecap = { Place = "Hub" } -- hub seulement (Shared/Bootstrap)

local GOLD = Color3.fromRGB(255, 210, 70)
local DARK = Color3.fromRGB(20, 24, 40)

local function corner(parent: Instance, radius: UDim)
	local c = Instance.new("UICorner")
	c.CornerRadius = radius
	c.Parent = parent
end

local function label(parent: Instance, order: number, height: number, text: string, color: Color3?): TextLabel
	local l = Instance.new("TextLabel")
	l.LayoutOrder = order
	l.BackgroundTransparency = 1
	l.Size = UDim2.fromScale(0.9, height)
	l.Font = Enum.Font.FredokaOne
	l.TextScaled = true
	l.TextColor3 = color or Color3.new(1, 1, 1)
	l.Text = text
	l.Parent = parent
	return l
end

local function button(parent: Instance, text: string, color: Color3, onClick: () -> ()): TextButton
	local b = Instance.new("TextButton")
	b.Size = UDim2.fromScale(0.46, 1)
	b.BackgroundColor3 = color
	b.Font = Enum.Font.FredokaOne
	b.TextScaled = true
	b.TextColor3 = DARK
	b.Text = text
	b.Parent = parent
	corner(b, UDim.new(0.3, 0))
	b.Activated:Connect(onClick)
	return b
end

-- Nombre entier positif ou nul lu dans le JSON (0 si absent ou absurde).
local function count(value: any): number
	if typeof(value) ~= "number" or value ~= value or value < 0 or value > 1e12 then
		return 0
	end
	return math.floor(value)
end

local function show(run: any)
	local player = Players.LocalPlayer
	local playerGui = player:WaitForChild("PlayerGui")
	local old = playerGui:FindFirstChild("HubRecap")
	if old then
		old:Destroy()
	end
	local gui = Instance.new("ScreenGui")
	gui.Name = "HubRecap"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 20 -- au-dessus du porte-monnaie et de la file
	gui.Parent = playerGui

	-- Panneau au centre : les coins bas restent libres (joystick et boutons sur téléphone).
	local panel = Instance.new("Frame")
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.5)
	panel.Size = UDim2.fromScale(0.5, 0.7)
	panel.BackgroundColor3 = DARK
	panel.BackgroundTransparency = 0.1
	panel.Parent = gui
	corner(panel, UDim.new(0.06, 0))
	local ratio = Instance.new("UIAspectRatioConstraint")
	ratio.AspectRatio = 1.1
	ratio.Parent = panel
	local layout = Instance.new("UIListLayout")
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0.015, 0)
	layout.Parent = panel
	local scale = Instance.new("UIScale")
	scale.Scale = 0.5
	scale.Parent = panel

	local theme = Config.Arena.Order[count(run.Arena)]
	local arenaName = theme and Texts.ArenaNames[theme] or "?"
	label(panel, 1, 0.12, Texts.HubRecapTitle, GOLD)
	label(panel, 2, 0.065, string.format(Texts.HubRecapArena, arenaName))
	label(panel, 3, 0.065, string.format(Texts.RecapWave, count(run.Wave)))
	label(panel, 4, 0.065, string.format(Texts.RecapCoins, count(run.Coins)))
	label(panel, 5, 0.065, string.format(Texts.HubRecapScore, count(run.Score)))
	if run.NewRecord == true then
		label(panel, 6, 0.065, Texts.HubRecapNewRecord, GOLD)
	end
	if run.NewArena == true then
		label(panel, 7, 0.065, Texts.HubRecapNewArena, GOLD)
	end

	-- Niveau : XP actuelle (sauvegarde) ; « Niveau supérieur ! » si cette Coupe a fait monter d'un niveau.
	local xp = count(player:GetAttribute("XP"))
	local gained = count(run.XP)
	local levelUp = Level.of(xp - gained) < Level.of(xp)
	label(
		panel,
		8,
		0.065,
		`{string.format(Texts.HubRecapLevel, Level.of(xp))}   {string.format(Texts.HubRecapXP, gained)}`
	)
	if levelUp then
		label(panel, 9, 0.065, Texts.HubRecapLevelUp, GOLD)
	end
	local bar = Instance.new("Frame")
	bar.LayoutOrder = 10
	bar.Size = UDim2.fromScale(0.8, 0.045)
	bar.BackgroundColor3 = Color3.fromRGB(60, 66, 90)
	bar.Parent = panel
	corner(bar, UDim.new(0.5, 0))
	local fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(0, 1)
	fill.BackgroundColor3 = GOLD
	fill.Parent = bar
	corner(fill, UDim.new(0.5, 0))

	local row = Instance.new("Frame")
	row.LayoutOrder = 11
	row.BackgroundTransparency = 1
	row.Size = UDim2.fromScale(0.9, 0.11)
	row.Parent = panel
	local rowLayout = Instance.new("UIListLayout")
	rowLayout.FillDirection = Enum.FillDirection.Horizontal
	rowLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	rowLayout.Padding = UDim.new(0.04, 0)
	rowLayout.Parent = row

	local function close()
		local tween = TweenService:Create(scale, TweenInfo.new(0.15), { Scale = 0 })
		tween.Completed:Connect(function()
			gui:Destroy()
		end)
		tween:Play()
	end
	button(row, Texts.PlayAgain, Color3.fromRGB(90, 255, 140), function()
		Net.fireServer("PlayAgain")
		close()
	end)
	button(row, Texts.Close, Color3.fromRGB(200, 205, 220), close)

	TweenService:Create(scale, TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 })
		:Play()
	TweenService
		:Create(fill, TweenInfo.new(0.8, Enum.EasingStyle.Quad), { Size = UDim2.fromScale(Level.progress(xp), 1) })
		:Play()
end

function HubRecap.start()
	local player = Players.LocalPlayer
	local function onLastRun()
		local raw = player:GetAttribute("LastRun")
		if typeof(raw) ~= "string" then
			return
		end
		local ok, run = pcall(HttpService.JSONDecode, HttpService, raw)
		if ok and typeof(run) == "table" then
			show(run)
		end
	end
	player:GetAttributeChangedSignal("LastRun"):Connect(onLastRun)
	onLastRun()
end

return HubRecap
