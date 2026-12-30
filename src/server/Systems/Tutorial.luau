--!strict
-- Tuto des nouveaux joueurs (#352), côté serveur. Tout se joue chez le joueur (Controllers/Tutorial), sans changer de
-- place : ici on note qu'il est fait (sauvegarde, attribut Tutorial) et on compte les étapes (Analytics).
-- Rejoué depuis l'aide, il n'annonce plus rien.
-- La visite des portails (Controllers/PortalTour) finit par « Portals », ou par un passage à l'AFK FARM (PlayerDataRules).

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Analytics = require(script.Parent.Parent.Analytics)
local Check = require(ReplicatedStorage.Shared.Util.Check)
local Net = require(ReplicatedStorage.Shared.Net)
local PlayerData = require(script.Parent.PlayerData)
local Rules = require(ReplicatedStorage.Shared.Tutorial)
local Testers = require(script.Parent.Parent.Testers)

local Tutorial = { Place = "Hub" } -- hub seulement (Shared/Bootstrap)

type Progress = { done: number, session: string }
local progress: { [Player]: Progress } = {}

function Tutorial.init()
	Net.on("Tutorial", function(step)
		return Check.string(step, 8)
	end, function(player, step: string)
		if step == "Portals" then -- visite des portails passée, ou quittée autrement que par l'AFK FARM
			PlayerData.apply(player, function(data)
				local touring = data.Tutorial == 2
				if touring then
					data.Tutorial = 3
				end
				return touring
			end)
			return
		end
		if player:GetAttribute("Tutorial") ~= 0 then
			return -- déjà fait, ou sauvegarde pas encore chargée
		end
		local state: Progress = progress[player] or { done = 0, session = HttpService:GenerateGUID(false) }
		local done = Rules.advance(state.done, step)
		if not done then
			return
		end
		local counted = not Testers[player.UserId] -- essais de l'équipe : pas dans les statistiques
		if counted and step == "Skip" then
			Analytics.tutorialSkipped(player, state.done - 1)
		elseif counted then
			Analytics.tutorial(player, state.session, done, step)
		end
		state.done = done
		progress[player] = state
		if done == #Rules.steps then
			progress[player] = nil -- le menu admin peut le remettre à faire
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
