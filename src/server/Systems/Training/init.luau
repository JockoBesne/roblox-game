--!strict
-- Vagues infinies de l'entraînement (#224), dans la partie : XP du temps joué et record de l'arène (TrainingRules).
-- Rien d'autre n'est gagné : les récompenses de Coupe sont coupées par Round.isTraining().
-- - Toutes les Config.Training.StepSeconds secondes jouées (pauses comprises), l'XP de l'arène est versée, dans la
--   limite du jour. Versée au fur et à mesure : rien de perdu si le joueur quitte.
-- - Record : la vague atteinte est sauvegardée au début de chaque vague, pour la même raison.
-- - Classement des vagues (Systems/Leaderboards) : le record est envoyé à la fin de la partie, ou au départ du joueur.
-- - Fin de partie : attribut TrainingRun sur le Player (JSON, type Run), lu par Controllers/TrainingRecap.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AdminState = require(script.Parent.Parent.AdminState)
local Config = require(ReplicatedStorage.Shared.Config)
local Daily = require(ReplicatedStorage.Shared.Daily)
local Leaderboards = require(script.Parent.Leaderboards)
local PlayerData = require(script.Parent.PlayerData)
local Round = require(script.Parent.Round)
local RoundRules = require(script.Parent.Round.RoundRules)
local TrainingRules = require(script.TrainingRules)

local TICK = 0.5 -- secondes

type Run = {
	Arena: number, -- rang dans Config.Arena.Order
	Wave: number, -- vague atteinte
	Best: number, -- record de l'arène, cette partie comprise
	NewRecord: boolean,
	XP: number, -- XP gagnée pendant la partie
	Limit: boolean, -- limite du jour atteinte
}

local Training = { Place = "Match" } -- partie seulement (Shared/Bootstrap)

local runs: { [Player]: Run } = {}
local unpaid: { [Player]: number } = {} -- secondes jouées pas encore payées ; gardées d'une partie à l'autre

-- Fin de la partie d'un joueur. Best = 0 : parti avant la première vague, ou sauvegarde pas encore chargée.
local function finish(player: Player)
	local run = runs[player]
	runs[player] = nil
	if run and run.Best >= 1 then
		Leaderboards.submitWave(player.UserId, Config.Arena.Order[run.Arena], run.Best)
	end
end

local function onPhaseChanged(_previous: RoundRules.State, state: RoundRules.State)
	if not state.training then
		return
	end
	if state.phase == "Starting" then
		for _, player in Players:GetPlayers() do
			player:SetAttribute("TrainingRun", nil)
			runs[player] = { Arena = state.arena, Wave = 0, Best = 0, NewRecord = false, XP = 0, Limit = false }
		end
	elseif state.phase == "Wave" then
		for player, run in runs do
			if Round.isPlaying(player) and not AdminState.used[player] then
				run.Wave = state.wave
				local theme = Config.Arena.Order[run.Arena]
				PlayerData.update(player, function(data)
					run.NewRecord = TrainingRules.record(data.Training, theme, state.wave) or run.NewRecord
					run.Best = data.Training.Best[theme] or state.wave
				end)
			end
		end
	elseif state.phase == "End" then
		for player, run in runs do
			player:SetAttribute("TrainingRun", HttpService:JSONEncode(run))
			finish(player)
		end
	end
end

local function pay(player: Player, run: Run)
	if AdminState.used[player] then
		return
	end
	PlayerData.apply(player, function(data)
		local theme = Config.Arena.Order[run.Arena]
		local xp = TrainingRules.earn(data, theme, "Play", Daily.day(os.time()))
		run.XP += xp
		run.Limit = xp == 0
		return xp > 0
	end)
end

function Training.init()
	Round.onPhaseChanged(onPhaseChanged)
	Players.PlayerRemoving:Connect(function(player)
		finish(player)
		unpaid[player] = nil
	end)
end

function Training.start()
	while true do
		local dt = task.wait(TICK)
		if Round.isTraining() and RoundRules.isRunning(Round.getState().phase) then
			for player, run in runs do
				if Round.isPlaying(player) then
					local seconds = (unpaid[player] or 0) + dt
					-- Sauvegarde pas encore chargée (XP absente) : les secondes s'accumulent, rien n'est perdu.
					if seconds >= Config.Training.StepSeconds and player:GetAttribute("XP") ~= nil then
						seconds -= Config.Training.StepSeconds
						pay(player, run)
					end
					unpaid[player] = seconds
				end
			end
		end
	end
end

return Training
