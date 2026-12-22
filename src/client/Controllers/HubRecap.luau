--!strict
-- Hub : récap de la dernière Coupe au retour (GAME.md, section 4, « Le hub », #163). Le serveur publie l'attribut
-- LastRun (JSON, Systems/PlayerData) une seule fois, depuis la sauvegarde ; on l'affiche quand il arrive.
-- Statistiques de la Coupe (grille de Controllers/RunSummary : temps, vague, arène, score, XP, pièces, combo,
-- esquives…), nouveautés (record, arène) et barre de niveau (attribut XP).
-- « PLAY AGAIN » entre dans la file (remote PlayAgain), « Fermer » cache le panneau.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Cartoon = require(script.Parent.Cartoon)
local Level = require(ReplicatedStorage.Shared.Util.Level)
local Net = require(ReplicatedStorage.Shared.Net)
local Texts = require(ReplicatedStorage.Shared.Texts)
local RunSummary = require(script.Parent.RunSummary)
local XPBar = require(script.Parent.XPBar)

local HubRecap = { Place = "Hub" } -- hub seulement (Shared/Bootstrap)

local count = RunSummary.count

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

	-- Fenêtre au centre : les coins bas restent libres (joystick et boutons sur téléphone).
	local _, content, scale = RunSummary.window(gui, Texts.HubRecapTitle, Cartoon.YELLOW)
	RunSummary.grid(content, run, 1, 0.64)
	RunSummary.news(content, run, 2)

	-- Niveau : XP actuelle (sauvegarde) ; « Niveau supérieur ! » si cette Coupe a fait monter d'un niveau.
	local xp = count(player:GetAttribute("XP"))
	local gained = count(run.XP)
	local levelUp = Level.of(xp - gained) < Level.of(xp)
	local levelText = Cartoon.upper(string.format(Texts.HubRecapLevel, Level.of(xp)))
	if levelUp then
		levelText ..= "  ·  " .. Cartoon.upper(Texts.HubRecapLevelUp)
	end
	local level = Cartoon.label(content, "Level", levelText, 26, if levelUp then Cartoon.YELLOW[1] else nil, 2)
	level.LayoutOrder = 5
	level.Size = UDim2.fromScale(0.9, 0.05)
	local bar = Instance.new("Frame")
	bar.Name = "LevelBar"
	bar.LayoutOrder = 6
	bar.BorderSizePixel = 0
	bar.Size = UDim2.fromScale(0.8, 0.035)
	bar.BackgroundColor3 = Cartoon.WINDOW[2]
	bar.Parent = content
	Cartoon.corner(bar, UDim.new(0.5, 0))
	Cartoon.outline(bar, 2)
	local fill = Instance.new("Frame")
	fill.BorderSizePixel = 0
	fill.Size = UDim2.fromScale(0, 1)
	fill.Parent = bar
	Cartoon.paint(fill, Cartoon.YELLOW)
	Cartoon.corner(fill, UDim.new(0.5, 0))

	local row = Instance.new("Frame")
	row.Name = "Buttons"
	row.LayoutOrder = 7
	row.BackgroundTransparency = 1
	row.Size = UDim2.fromScale(0.8, 0.1)
	row.Parent = content
	local rowLayout = Instance.new("UIListLayout")
	rowLayout.FillDirection = Enum.FillDirection.Horizontal
	rowLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	rowLayout.Padding = UDim.new(0.04, 0)
	rowLayout.Parent = row

	local closed = false -- double clic : une seule fermeture, une seule entrée dans la file
	local function close()
		closed = true
		local tween = TweenService:Create(scale, TweenInfo.new(0.15), { Scale = 0 })
		tween.Completed:Connect(function()
			gui:Destroy()
			if levelUp then
				XPBar.celebrate()
			end
		end)
		tween:Play()
	end
	local again = Cartoon.button(row, "PlayAgain", Cartoon.upper(Texts.PlayAgain), Cartoon.GREEN, 30)
	again.Size = UDim2.fromScale(0.48, 1)
	again.Modal = true -- libère la souris (caméra libre, première personne) tant que le récap est là
	again.Activated:Connect(function()
		if closed then
			return
		end
		Net.fireServer("PlayAgain")
		close()
	end)
	local closeButton = Cartoon.button(row, "Close", Cartoon.upper(Texts.Close), Cartoon.BLUE, 30)
	closeButton.Size = UDim2.fromScale(0.38, 1)
	closeButton.Activated:Connect(function()
		if not closed then
			close()
		end
	end)

	TweenService:Create(scale, TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 })
		:Play()
	TweenService:Create(
		fill,
		TweenInfo.new(0.8, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, 0, false, 0.4),
		{ Size = UDim2.fromScale(Level.progress(xp), 1) }
	):Play()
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
