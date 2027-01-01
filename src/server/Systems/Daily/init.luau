--!strict
-- Cadeau de connexion et défis du jour (GAME.md section 7, règles dans DailyRules, données dans Shared/Daily).
-- - Attributs sur le Player (hub et partie), mis à jour à chaque changement de la sauvegarde :
--   DailyGift (JSON : { Streak, Last }, voir DailyRules.Gift ; prêt si Last ~= Daily.day(maintenant)) ;
--   Challenges (JSON : { Day, Ids, Progress, Claimed }, voir DailyRules.Challenges ; tirés à l'arrivée du jour).
-- - Les défis avancent à la fin de chaque Coupe (PlayerDataRules.finishCup) ; à minuit, nouveaux défis pour tous.
-- - Hub seulement : ClaimGift() récupère le cadeau du jour, ClaimChallenge(slot) la récompense d'un défi réussi.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Daily = require(ReplicatedStorage.Shared.Daily)
local Check = require(ReplicatedStorage.Shared.Util.Check)
local Net = require(ReplicatedStorage.Shared.Net)
local Place = require(ReplicatedStorage.Shared.Place)
local PlayerData = require(script.Parent.PlayerData)
local DailyRules = require(script.DailyRules)

local DailySystem = {}

local rng = Random.new()

local function today(): number
	return Daily.day(os.time())
end

local function validSlot(slot: unknown): boolean
	-- Le dernier numéro (après les défis du jour) est le défi de la semaine.
	return typeof(slot) == "number" and slot == math.floor(slot) and slot >= 1 and slot <= #Daily.difficulties + 1
end

function DailySystem.init()
	-- À chaque changement de la sauvegarde (et à l'arrivée) : défis du jour tirés s'il le faut, puis publiés.
	PlayerData.changed.connect(function(player)
		-- Nouveau jour : `apply` republie tout (pièces et XP des défis de la veille), puis on repasse ici.
		local fresh = false
		PlayerData.apply(player, function(data)
			local day = today()
			local daily = DailyRules.refresh(data, day, rng)
			fresh = DailyRules.refreshWeek(data, day) or daily
			return fresh
		end)
		if fresh then
			return
		end
		PlayerData.update(player, function(data)
			player:SetAttribute("DailyGift", HttpService:JSONEncode(data.Gift))
			player:SetAttribute("Challenges", HttpService:JSONEncode(data.Challenges))
			player:SetAttribute("Weekly", HttpService:JSONEncode(data.Weekly))
		end)
	end)

	if Place ~= "Hub" then
		return
	end
	Net.on("ClaimGift", Check.none, function(player)
		PlayerData.apply(player, function(data)
			return DailyRules.claimGift(data, today()) > 0
		end)
	end, { rate = 1, burst = 3 })
	Net.on("ClaimChallenge", validSlot, function(player, slot: number)
		PlayerData.apply(player, function(data)
			local day = today()
			local fresh = DailyRules.refresh(data, day, rng) -- minuit passé : défis d'hier payés, nouveaux tirés
			local week = DailyRules.refreshWeek(data, day)
			local claimed = if slot > #Daily.difficulties
				then DailyRules.claimWeekly(data, day)
				else DailyRules.claimChallenge(data, slot, day)
			return claimed or fresh or week
		end)
	end, { rate = 2, burst = 4 })
end

-- À minuit UTC, les joueurs présents reçoivent les défis du jour (et ceux d'hier réussis sont payés).
function DailySystem.start()
	while true do
		task.wait(Daily.day(os.time()) * 86400 + 86400 - os.time() + 1)
		for _, player in Players:GetPlayers() do
			PlayerData.apply(player, function(data)
				local day = today()
				local daily = DailyRules.refresh(data, day, rng)
				return DailyRules.refreshWeek(data, day) or daily
			end)
		end
	end
end

return DailySystem
