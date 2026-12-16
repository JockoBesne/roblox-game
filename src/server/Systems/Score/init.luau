--!strict
-- Score de la Coupe (GAME.md, section 7) : attribut Score sur chaque Player, écrit par le serveur seul, remis à zéro
-- au début de la Coupe. Points : vague survécue (et cœurs restants à la vague finale), figures validées
-- (Score.figure, appelé par Systems/Combo). Systems/PlayerData garde le record (BestScore) à la fin de la Coupe.

local Players = game:GetService("Players")

local Round = require(script.Parent.Round)
local RoundRules = require(script.Parent.Round.RoundRules)
local ScoreRules = require(script.ScoreRules)

local Score = { Place = "Match" } -- partie seulement (Shared/Bootstrap)

local scoredFigure: { [Player]: number } = {} -- FigureUntil de la dernière figure comptée : une fois par figure

local function number(player: Player, name: string): number
	local value = player:GetAttribute(name)
	return if typeof(value) == "number" then value else 0
end

local function add(player: Player, points: number)
	player:SetAttribute("Score", number(player, "Score") + points)
end

-- Une balle vient d'être esquivée pendant une figure : la figure est validée (une seule fois par figure).
function Score.figure(player: Player, combo: number)
	local figure = number(player, "FigureUntil")
	if scoredFigure[player] ~= figure then
		scoredFigure[player] = figure
		add(player, ScoreRules.figure(combo))
	end
end

local function onPhaseChanged(previous: RoundRules.State, state: RoundRules.State)
	if state.phase == "Starting" then
		table.clear(scoredFigure)
		for _, player in Players:GetPlayers() do
			player:SetAttribute("Score", 0)
		end
	elseif previous.phase == "Wave" and (state.phase == "Pause" or (state.phase == "End" and state.won)) then
		for _, player in Players:GetPlayers() do
			if Round.isPlaying(player) then
				add(player, ScoreRules.waveSurvived(state.phase == "End", number(player, "Lives")))
			end
		end
	end
end

function Score.init()
	Players.PlayerAdded:Connect(function(player)
		player:SetAttribute("Score", 0)
	end)
	Players.PlayerRemoving:Connect(function(player)
		scoredFigure[player] = nil
	end)
	Round.onPhaseChanged(onPhaseChanged)
end

return Score
