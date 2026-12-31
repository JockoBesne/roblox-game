--!strict
-- « Jouer avec un ami » : un ami Roblox sur le même serveur donne +10 % d'XP (Config.Level.FriendBonus).
-- Attribut FriendBoost, gardé jusqu'au départ du joueur, même si l'ami part avant lui.

local Players = game:GetService("Players")

local Friends = {}

local function check(player: Player)
	for _, other in Players:GetPlayers() do
		if other == player or (player:GetAttribute("FriendBoost") and other:GetAttribute("FriendBoost")) then
			continue
		end
		local ok, friends = pcall(player.IsFriendsWithAsync, player, other.UserId)
		if ok and friends then
			player:SetAttribute("FriendBoost", true)
			other:SetAttribute("FriendBoost", true)
		end
	end
end

function Friends.init()
	Players.PlayerAdded:Connect(check)
end

function Friends.start()
	for _, player in Players:GetPlayers() do
		task.spawn(check, player)
	end
end

return Friends
