--!strict
-- Tuto des nouveaux joueurs (#352), côté serveur. Tout se joue chez le joueur (Controllers/Tutorial), sans changer de
-- place : ici on note qu'il est fait (sauvegarde, attribut Tutorial) et on compte les étapes (Analytics).
-- Rejoué depuis l'aide, il n'annonce plus rien.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Analytics = require(script.Parent.Parent.Analytics)
local Check = require(ReplicatedStorage.Shared.Util.Check)
local Net = require(ReplicatedStorage.Shared.Net)
local PlayerData = require(script.Parent.PlayerData)
local Rules = require(ReplicatedStorage.Shared.Tutorial)

local Tutorial = { Place = "Hub" } -- hub seulement (Shared/Bootstrap)

type Progress = { done: number, session: string }
local progress: { [Player]: Progress } = {}

function Tutorial.init()
	Net.on("Tutorial", function(step)
		return Check.string(step, 8)
	end, function(player, step: string)
		if player:GetAttribute("Tutorial") ~= 0 then
			return -- déjà fait, ou sauvegarde pas encore chargée
		end
		local state: Progress = progress[player] or { done = 0, session = HttpService:GenerateGUID(false) }
		local done = Rules.advance(state.done, step)
		if not done then
			return
		end
		if step == "Skip" then
			Analytics.tutorialSkipped(player, state.done - 1)
		else
			Analytics.tutorial(player, state.session, done, step)
		end
		state.done = done
		progress[player] = state
		if done == #Rules.steps then
			PlayerData.apply(player, function(data)
				data.Tutorial = 1
				return true
			end)
		end
	end, { rate = 2, burst = 6 })
	Players.PlayerRemoving:Connect(function(player)
		progress[player] = nil
	end)
end

return Tutorial
