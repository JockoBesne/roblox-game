--!strict
-- Fin de Coupe (GAME.md section 4) : le dernier survivant d'une Coupe à plusieurs, et la couronne du gagnant.
-- - ReplicatedStorage LastSurvivor (userId, 0 = personne) : le client braque le projecteur dessus.
-- - Player Crown (boolean) : couronne sur la tête, donnée au dernier survivant, ou à ceux encore en jeu après la
--   vague finale. PlayerData la sauvegarde à la fin de la Coupe : le gagnant la porte aussi au hub.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AdminState = require(script.Parent.Parent.AdminState)
local Round = require(script.Parent.Round)

local Crown = { Place = "Match" }

local cupSize = 0 -- joueurs au départ de la Coupe

local function playing(): { Player }
	local alive = {}
	for _, player in Players:GetPlayers() do
		if Round.isPlaying(player) and not AdminState.used[player] then
			table.insert(alive, player)
		end
	end
	return alive
end

local function check()
	local phase = Round.getState().phase
	if cupSize < 2 or phase == "Lobby" or phase == "Starting" or phase == "End" then
		return
	end
	local alive = playing()
	if #alive == 1 then
		alive[1]:SetAttribute("Crown", true)
		ReplicatedStorage:SetAttribute("LastSurvivor", alive[1].UserId)
	end
end

local function watch(player: Player)
	player:GetAttributeChangedSignal("Alive"):Connect(check)
end

function Crown.init()
	Players.PlayerAdded:Connect(watch)
	for _, player in Players:GetPlayers() do
		watch(player)
	end
	Players.PlayerRemoving:Connect(function()
		task.defer(check) -- l'avant-dernier peut partir au lieu d'être éliminé
	end)
	Round.onPhaseChanged(function(_, state)
		if state.phase == "Starting" then
			cupSize = #playing()
			ReplicatedStorage:SetAttribute("LastSurvivor", 0)
			for _, player in Players:GetPlayers() do
				player:SetAttribute("Crown", false)
			end
		elseif state.phase == "End" then
			ReplicatedStorage:SetAttribute("LastSurvivor", 0)
			if state.won then
				for _, player in playing() do
					player:SetAttribute("Crown", true)
				end
			end
		end
	end)
end

return Crown
