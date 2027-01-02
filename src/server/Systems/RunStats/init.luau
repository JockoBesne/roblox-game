--!strict
-- Statistiques de la Coupe de chaque joueur, pour le récap de fin (partie : Controllers/Recap ; hub : LastRun).
-- Le serveur compte seul, d'après les signaux des autres systèmes : esquives et meilleur combo (Combo.grazed),
-- envols (Combo.tookOff), figures validées (Score.figureScored), dashs (Dash.dashed), touches (Lives.hitTaken),
-- cartes (Bonuses.cardTaken). Compteurs remis à zéro au début de la Coupe (Starting).
-- Attribut RunStats sur le Player (JSON, même forme que PlayerDataRules.Run) : écrit une fois quand sa Coupe finit,
-- à l'élimination ou à la fin de Coupe (pas à chaque esquive : pas de trafic inutile). Systems/PlayerData le relit
-- pour la sauvegarde (LastRun).

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")

local AdminState = require(script.Parent.Parent.AdminState)
local Bonuses = require(script.Parent.Bonuses)
local Combo = require(script.Parent.Combo)
local Dash = require(script.Parent.Dash)
local Lives = require(script.Parent.Lives)
local PlayerData = require(script.Parent.PlayerData)
local PlayerDataRules = require(script.Parent.PlayerData.PlayerDataRules)
local Round = require(script.Parent.Round)
local RoundRules = require(script.Parent.Round.RoundRules)
local Score = require(script.Parent.Score)
local RunStatsRules = require(script.RunStatsRules)

local RunStats = { Place = "Match" } -- partie seulement (Shared/Bootstrap)

local counts: { [Player]: RunStatsRules.Counts } = {} -- joueurs de la Coupe en cours (éliminés compris)
local startedAt: number? = nil -- début de la 1re vague (temps serveur)

local function number(player: Player, name: string): number
	local value = player:GetAttribute(name)
	return if typeof(value) == "number" and value == value then value else 0
end

-- Compteurs d'un joueur qui joue encore la Coupe (nil pour un éliminé ou un spectateur).
local function playing(player: Player): RunStatsRules.Counts?
	return if Round.isPlaying(player) then counts[player] else nil
end

-- Sa Coupe est finie : on publie le récap. Score et pièces sont définitifs (éliminé : plus rien ne change ; fin de
-- Coupe : la dernière vague est déjà comptée, voir RunStats.start). BestScore pas encore mis à jour : PlayerData
-- le fait après (finishCup différé, ou au départ du joueur).
local function publish(player: Player, won: boolean)
	local mine = counts[player]
	if not mine or Round.isTraining() then
		return -- entraînement : son propre récap (Systems/Training)
	end
	local state = Round.getState()
	mine.Time = if startedAt then math.max(0, math.floor(workspace:GetServerTimeNow() - startedAt)) else 0
	local score = number(player, "Score")
	local admin = AdminState.used[player] == true or AdminState.jumped -- pouvoir admin utilisé : rien n'est gagné
	-- Sauvegarde pas encore chargée (encore verrouillée par l'ancien serveur) : record et arène inconnus, pas de mention.
	local loaded = player:GetAttribute("BestScore") ~= nil
	player:SetAttribute(
		"RunStats",
		HttpService:JSONEncode({
			Wave = state.wave,
			Arena = state.arena,
			Won = won,
			Score = score,
			Coins = number(player, "Coins"),
			XP = if admin
				then 0
				else PlayerDataRules.cupXP(
					state.wave,
					won,
					score,
					player:GetAttribute("FriendBoost") == true,
					player:GetAttribute("GoldPass") == true
				),
			XPBefore = if loaded then number(player, "XP") else nil, -- XP d'avant cette Coupe (barre du récap)
			NewRecord = loaded and not admin and score > number(player, "BestScore"),
			NewArena = loaded and PlayerData.reachedNewArena(player),
			Stats = mine,
		})
	)
end

local function onPhaseChanged(previous: RoundRules.State, state: RoundRules.State)
	if state.phase == "Starting" then
		table.clear(counts)
		startedAt = nil
		for _, player in Players:GetPlayers() do
			player:SetAttribute("RunStats", nil)
			if Round.isPlaying(player) then
				counts[player] = RunStatsRules.empty()
			end
		end
	elseif state.phase == "Wave" and previous.phase ~= "Wave" and startedAt == nil then
		startedAt = workspace:GetServerTimeNow()
	elseif state.phase == "End" then
		for _, player in Players:GetPlayers() do
			if Round.isPlaying(player) then
				publish(player, state.won)
			end
		end
	end
end

function RunStats.init()
	Players.PlayerRemoving:Connect(function(player)
		counts[player] = nil
	end)
	Combo.grazed.connect(function(player, combo)
		local mine = playing(player)
		if mine then
			RunStatsRules.graze(mine, combo)
		end
	end)
	Combo.tookOff.connect(function(player)
		local mine = playing(player)
		if mine then
			mine.Jumps += 1
		end
	end)
	Score.figureScored.connect(function(player)
		local mine = playing(player)
		if mine then
			mine.Figures += 1
		end
	end)
	Dash.dashed.connect(function(player)
		local mine = playing(player)
		if mine then
			mine.Dashes += 1
		end
	end)
	Bonuses.cardTaken.connect(function(player)
		local mine = playing(player)
		if mine then
			mine.Cards += 1
		end
	end)
	-- Prévenu après la touche : si c'était la dernière, le joueur est déjà éliminé (Round.eliminate), sa Coupe est
	-- finie. (Un éliminé ne peut plus être touché : Lives.hit vérifie Round.isPlaying.)
	-- À terre : récap déjà écrit, pour qui ferme le jeu pendant l'offre. Montré seulement s'il est éliminé (RoundView).
	Lives.downed.connect(function(player)
		publish(player, false)
	end)
	Lives.hitTaken.connect(function(player)
		local mine = counts[player]
		if mine then
			mine.Hits += 1
			if player:GetAttribute("Alive") == false then
				publish(player, false)
			end
		end
	end)
end

function RunStats.start()
	-- Branché dans start() et pas dans init() : prévenu après Score, Lives et PlayerData (branchés dans leur init),
	-- donc à la fin de Coupe le score et les pièces de la dernière vague sont déjà comptés, et l'attribut est écrit
	-- avant la sauvegarde (finishCup différé de PlayerData). Règle à garder : un système qui change le score ou les
	-- pièces à la fin de Coupe se branche sur Round.onPhaseChanged dans son init().
	Round.onPhaseChanged(onPhaseChanged)
end

return RunStats
