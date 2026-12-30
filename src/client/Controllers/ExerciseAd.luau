--!strict
-- Arène libre (#224) : de temps en temps pendant l'exercice, une carte propose de regarder une pub contre une part de
-- l'haltère en cours (Config.Training.Free.Ad). Jamais imposée : sans réponse, la carte s'en va. Elle ne sort que si
-- Roblox a une pub pour ce joueur. La récompense vient du serveur (Systems/ExerciseAd).
-- Appelé par Controllers/ExerciseView : start au début de l'exercice, stop à la fin.

local AdService = game:GetService("AdService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Cartoon = require(script.Parent.Cartoon)
local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)
local Reps = require(ReplicatedStorage.Shared.Util.Reps)
local Texts = require(ReplicatedStorage.Shared.Texts)

local AD = Config.Training.Free.Ad
local T = Texts.Training
local HIDDEN, SHOWN = UDim2.new(0, -215, 0.4, 0), UDim2.new(0, 145, 0.4, 0) -- milieu de la carte
local SLIDE = TweenInfo.new(0.45, Enum.EasingStyle.Back, Enum.EasingDirection.Out)

local ExerciseAd = {}

local player = Players.LocalPlayer
local card: TextButton? = nil
local waiting: thread? = nil
local nextAt = 0 -- os.clock de la prochaine proposition : arrêter puis reprendre ne la rapproche pas

local function available(): boolean
	local reps = player:GetAttribute("ExerciseReps")
	local theme = Config.Arena.Order[ReplicatedStorage:GetAttribute("Arena") :: number]
	if typeof(reps) ~= "number" or Reps.adBonus(theme, reps) == 0 then
		return false
	end
	local ok, result = pcall(function()
		return AdService:GetAdAvailabilityNowAsync(Enum.AdFormat.RewardedVideo)
	end)
	return ok and (result :: any).AdAvailabilityResult == Enum.AdAvailabilityResult.IsAvailable
end

local function slide(at: UDim2)
	if card then
		TweenService:Create(card, SLIDE, { Position = at }):Play()
	end
end

-- La carte, dans l'écran de l'exercice, hors du bord tant qu'il n'y a rien à proposer.
function ExerciseAd.build(gui: ScreenGui)
	local button = Cartoon.button(gui, "Ad", "", Cartoon.VIOLET)
	button.AnchorPoint = Vector2.new(0.5, 0.5)
	button.Position = HIDDEN
	button.Size = UDim2.fromOffset(250, 104)
	local percent = Cartoon.label(button, "Bonus", string.format(T.AdBonus, AD.Share * 100), 40, Cartoon.YELLOW[1], 3)
	percent.Position = UDim2.fromOffset(0, 6)
	percent.Size = UDim2.new(1, 0, 0, 44)
	local label = Cartoon.label(button, "Why", T.AdWatch, 19, nil, 2)
	label.Position = UDim2.fromOffset(10, 50)
	label.Size = UDim2.new(1, -20, 0, 42)
	label.TextWrapped = true
	button.Activated:Connect(function()
		slide(HIDDEN)
		Net.fireServer("WatchAd")
	end)
	card = button
end

function ExerciseAd.close()
	slide(HIDDEN)
	if waiting then
		task.cancel(waiting)
		waiting = nil
	end
end

function ExerciseAd.open()
	ExerciseAd.close()
	if AD.Product == 0 then
		return
	end
	nextAt = math.max(nextAt, os.clock() + AD.First)
	waiting = task.spawn(function()
		while true do
			task.wait(math.max(1, nextAt - os.clock()))
			nextAt = os.clock() + AD.Every
			if available() then
				slide(SHOWN)
				task.wait(AD.Stay)
				slide(HIDDEN)
			end
		end
	end)
end

return ExerciseAd
