--!strict
-- Vagues infinies de l'entraînement (#224), dans la partie : XP des vagues survécues et record de l'arène (TrainingRules).
-- Rien d'autre n'est gagné : les récompenses de Coupe sont coupées par Round.isTraining().
-- - XP comme en Coupe (TrainingRules.waveXP) : les points de Systems/Score, versés à chaque vague survécue, donc rien de
--   perdu si le joueur quitte. À la défaite, les figures de la dernière vague comptent aussi. Rien si le joueur tombe
--   dès la vague 1, sinon mourir exprès paierait.
-- - Limite du jour : le temps joué (pauses comprises) est compté toutes les Config.Training.StepSeconds secondes.
-- - Record : la vague atteinte est sauvegardée au début de chaque vague, pour la même raison.
-- - Classement des vagues (Systems/Leaderboards) : le record est envoyé à la fin de la partie, ou au départ du joueur.
-- - Fin de partie : attribut TrainingRun sur le Player (JSON, type Run), lu par Controllers/TrainingRecap.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AdminState = require(script.Parent.Parent.AdminState)
local Config = require(ReplicatedStorage.Shared.Config)
local Daily = require(ReplicatedStorage.Shared.Daily)
local Level = require(ReplicatedStorage.Shared.Util.Level)
local Leaderboards = require(script.Parent.Leaderboards)
local PassRules = require(script.Parent.Pass.PassRules)
local PlayerData = require(script.Parent.PlayerData)
local Round = require(script.Parent.Round)
local RoundRules = require(script.Parent.Round.RoundRules)
local Testers = require(script.Parent.Parent.Testers)
local PlayerDataRules = require(script.Parent.PlayerData.PlayerDataRules)
local TrainingRules = require(script.TrainingRules)

local TICK = 0.5 -- secondes

type Run = {
	Arena: number, -- rang dans Config.Arena.Order
	Wave: number, -- vague atteinte
	Best: number, -- record de l'arène, cette partie comprise
	NewRecord: boolean,
	XP: number, -- XP gagnée pendant la partie
	Limit: boolean, -- limite du jour atteinte
	Paid: number, -- points du score déjà changés en XP
}

local Training = { Place = "Match" } -- partie seulement (Shared/Bootstrap)

local runs: { [Player]: Run } = {}
local unpaid: { [Player]: number } = {} -- secondes jouées pas encore comptées ; gardées d'une partie à l'autre

-- Fin de la partie d'un joueur. Best = 0 : parti avant la première vague, ou sauvegarde pas encore chargée.
local function finish(player: Player)
	local run = runs[player]
	runs[player] = nil
	if not run or AdminState.used[player] then
		return -- mode admin : partie annulée
	end
	local best = if Testers[player.UserId] then run.Wave else run.Best -- ancien record de l'équipe : voir Testers
	if best >= 1 then
		Leaderboards.submitWave(player.UserId, Config.Arena.Order[run.Arena], best)
	end
end

-- Change en XP les points marqués depuis le dernier versement.
local function pay(player: Player, run: Run, wave: number)
	if AdminState.used[player] then
		return
	end
	PlayerData.apply(player, function(data)
		local score = player:GetAttribute("Score")
		local points = (if typeof(score) == "number" then score else 0) - run.Paid
		run.Paid += points
		run.Limit = TrainingRules.limited(data.Training, "Play", Daily.day(os.time()))
		local xp = if run.Limit then 0 else TrainingRules.waveXP(run.Arena, wave, points)
		xp = PlayerDataRules.withBonus(xp, player:GetAttribute("FriendBoost") == true, PassRules.gold(data))
		run.XP += xp
		Level.gain(data, xp)
		return xp > 0
	end)
end

local function onPhaseChanged(_previous: RoundRules.State, state: RoundRules.State)
	if not state.training then
		return
	end
	if state.phase == "Starting" then
		for _, player in Players:GetPlayers() do
			player:SetAttribute("TrainingRun", nil)
			runs[player] =
				{ Arena = state.arena, Wave = 0, Best = 0, NewRecord = false, XP = 0, Limit = false, Paid = 0 }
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
	elseif state.phase == "Pause" then
		-- Systems/Score a déjà ajouté les points de la vague : son init passe avant celui-ci (Shared/Bootstrap).
		for player, run in runs do
			if Round.isPlaying(player) then
				pay(player, run, state.wave)
			end
		end
	elseif state.phase == "End" then
		for player, run in runs do
			if state.wave > 1 then
				pay(player, run, state.wave)
			end
			player:SetAttribute("TrainingRun", HttpService:JSONEncode(run))
			finish(player)
		end
	end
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
			for player in runs do
				if Round.isPlaying(player) then
					local seconds = (unpaid[player] or 0) + dt
					-- Sauvegarde pas encore chargée (XP absente) : les secondes s'accumulent, rien n'est perdu.
					if seconds >= Config.Training.StepSeconds and player:GetAttribute("XP") ~= nil then
						seconds -= Config.Training.StepSeconds
						if not AdminState.used[player] then
							PlayerData.apply(player, function(data)
								TrainingRules.spend(data.Training, "Play", Daily.day(os.time()))
								return false
							end)
						end
					end
					unpaid[player] = seconds
				end
			end
		end
	end
end

return Training
