--!strict
-- Fin d'une partie de vagues infinies (#224) : vague atteinte, record de l'arène, XP gagnée, puis REJOUER (relance sur
-- place, remote Replay) ou HUB (Controllers/Replay). Affichage seulement : tout vient de l'attribut TrainingRun
-- (Systems/Training), effacé par le serveur quand une nouvelle partie commence : le récap part à ce moment-là.
-- Sans clic, le serveur ramène au hub après Config.Training.EndDuration.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Cartoon = require(script.Parent.Cartoon)
local Freeze = require(script.Parent.Freeze)
local Music = require(script.Parent.Music)
local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)
local Replay = require(script.Parent.Replay)
local RunSummary = require(script.Parent.RunSummary)
local Sounds = require(script.Parent.Sounds)
local Texts = require(ReplicatedStorage.Shared.Texts)
local XPBar = require(script.Parent.XPBar)

local T = Texts.Training
local OPEN = TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out)

local TrainingRecap = { Place = "Match" } -- partie seulement (Shared/Bootstrap)

local player = Players.LocalPlayer
local current: ScreenGui? = nil
local shownCount = 0 -- annule un affichage en attente quand la partie est relancée

local function build(run: any): ScreenGui
	local gui = Instance.new("ScreenGui")
	gui.Name = "TrainingRecap"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 20 -- comme le récap de la Coupe
	gui.Parent = player:WaitForChild("PlayerGui")

	local theme = Config.Arena.Order[RunSummary.count(run.Arena)]
	local _, content, scale = RunSummary.window(gui, Texts.ArenaNames[theme] or "", Cartoon.VIOLET)
	local function line(name: string, order: number, height: number, text: string, size: number, color: Color3?)
		local label = Cartoon.label(content, name, text, size, color, 3)
		label.LayoutOrder = order
		label.Size = UDim2.fromScale(0.9, height)
	end
	line("Wave", 1, 0.24, string.format(T.Wave, RunSummary.count(run.Wave)), 90)
	if run.NewRecord == true then
		line("Record", 2, 0.11, T.NewRecord, 44, Cartoon.YELLOW[1])
	else
		line("Record", 2, 0.09, string.format(T.Best, RunSummary.count(run.Best)), 34)
	end
	local xp = RunSummary.count(run.XP)
	line("XP", 3, 0.11, string.format(T.XP, XPBar.spaced(xp)), 44, Cartoon.GREEN[1])
	if run.Limit == true then
		line("Limit", 4, 0.07, T.Limit, 26, Cartoon.YELLOW[1])
	end

	local box = Instance.new("Frame")
	box.Name = "XPBar"
	box.LayoutOrder = 5
	box.BackgroundTransparency = 1
	box.Size = UDim2.fromScale(0.6, 0.15)
	box.Parent = content
	local after = player:GetAttribute("XP") -- XP déjà versée pendant la partie
	if typeof(after) == "number" then
		XPBar.gain(box, math.max(after - xp, 0), after, 0.6, scale)
	end

	local bottom = Instance.new("Frame")
	bottom.Name = "Bottom"
	bottom.LayoutOrder = 6
	bottom.BackgroundTransparency = 1
	bottom.Size = UDim2.fromScale(0.94, 0.2)
	bottom.Parent = content
	local again = Cartoon.button(bottom, "Replay", Cartoon.upper(Texts.Replay), Cartoon.GREEN, 34)
	local hub = Replay.hubButton(bottom, 34)
	for button, x in { [again] = 0.3, [hub] = 0.7 } do
		button.AnchorPoint = Vector2.new(0.5, 0.5)
		button.Position = UDim2.fromScale(x, 0.5)
		button.Size = UDim2.fromScale(0.34, 0.72)
	end
	again.Modal = true -- libère la souris tant que le récap est là
	local shownAt = os.clock()
	again.Activated:Connect(function()
		if os.clock() - shownAt < Config.Round.RecapGuard then
			return
		end
		Net.fireServer("Replay")
	end)
	hub.Activated:Connect(function()
		if os.clock() - shownAt >= Config.Round.RecapGuard then
			Replay.hub()
		end
	end)

	-- Manette : pas plus tôt, un saut appuierait dessus.
	Freeze.select(bottom, Config.Round.RecapGuard, function()
		return current == gui and not Freeze.held()
	end)
	TweenService:Create(scale, OPEN, { Scale = 1 }):Play()
	Sounds.play("Defeat")
	Music.duck(4)
	return gui
end

local function onRun()
	shownCount += 1
	if current then
		Freeze.freeStick(current)
		current:Destroy()
		current = nil
	end
	local raw = player:GetAttribute("TrainingRun")
	if typeof(raw) ~= "string" then
		return
	end
	local ok, run = pcall(HttpService.JSONDecode, HttpService, raw)
	if not ok or typeof(run) ~= "table" then
		return
	end
	local mine = shownCount
	task.delay(Config.Round.RecapDelay, function() -- on voit d'abord l'élimination
		if shownCount == mine then
			current = build(run)
		end
	end)
end

function TrainingRecap.start()
	player:GetAttributeChangedSignal("TrainingRun"):Connect(onRun)
	onRun()
end

return TrainingRecap
