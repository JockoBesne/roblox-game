--!strict
-- Succès (GAME.md section 7, liste dans Shared/Achievements) : le serveur compte, débloque et publie ; le client affiche.
-- - Compteurs dans la sauvegarde (Progress, AchievementRules), alimentés en partie par les signaux des autres
--   systèmes : vague et arène atteintes (Round), esquives et combo (Combo.grazed), figures (Score.figureScored),
--   cartes légendaires (Bonuses.cardTaken). Victoires, Coupes, niveau et cosmétiques viennent de la sauvegarde.
-- - Vérifié à chaque changement de compteur et de sauvegarde (PlayerData.changed) : un succès se débloque tout de
--   suite, y compris à l'arrivée pour ce que la sauvegarde contenait déjà.
-- - Attributs sur le Player (hub et partie) :
--   Achievements (JSON : id → date du déblocage, os.time ; "[]" si aucun) : l'interface repère les nouveaux pour
--   l'annonce « Succès débloqué ! » ;
--   AchievementProgress (JSON : compteur → valeur, pour les barres d'avancée) : à l'arrivée, à chaque déblocage et,
--   au hub, à chaque changement de la sauvegarde ;
--   Title (string : id du succès dont le titre est porté, "" = aucun), lu par tous les clients.
-- - EquipTitle(id) : hub seulement, porter le titre d'un succès débloqué ("" = aucun).
-- Ajouter un succès : une ligne dans Shared/Achievements ; un nouveau compteur : l'alimenter ici avec
-- AchievementRules.add ou record.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AchievementList = require(ReplicatedStorage.Shared.Achievements)
local BonusData = require(ReplicatedStorage.Shared.BonusData)
local Check = require(ReplicatedStorage.Shared.Util.Check)
local Net = require(ReplicatedStorage.Shared.Net)
local Place = require(ReplicatedStorage.Shared.Place)
local Bonuses = require(script.Parent.Bonuses)
local Combo = require(script.Parent.Combo)
local PlayerData = require(script.Parent.PlayerData)
local PlayerDataRules = require(script.Parent.PlayerData.PlayerDataRules)
local Round = require(script.Parent.Round)
local RoundRules = require(script.Parent.Round.RoundRules)
local Score = require(script.Parent.Score)
local AchievementRules = require(script.AchievementRules)

local MAX_ID = 40 -- octets : plus long que tous les ids de la liste
-- Meilleur combo par arène (rang dans Config.Arena.Order) : seules celles d'un trophée caché sont comptées.
local COMBO_IN_ARENA: { [number]: AchievementList.Stat } = { "ComboSport", "ComboForest", "ComboNeon" }

local Achievements = {}

local published: { [Player]: true } = {} -- joueurs dont les attributs ont été publiés une première fois

local function publish(player: Player, data: PlayerDataRules.Data)
	if player.Parent ~= Players then
		return -- parti (sa Coupe se compte à son départ) : rien à montrer, et rien à garder dans `published`
	end
	published[player] = true
	player:SetAttribute("Achievements", HttpService:JSONEncode(data.Achievements))
	player:SetAttribute("AchievementProgress", HttpService:JSONEncode(AchievementRules.progress(data)))
	player:SetAttribute("Title", data.Title)
end

-- Change des compteurs (`apply`, facultatif), débloque ce qui est atteint, et publie si besoin (`refresh` : publier
-- l'avancée même sans déblocage).
local function progress(player: Player, apply: ((PlayerDataRules.Data) -> ())?, refresh: boolean?)
	PlayerData.update(player, function(data)
		if apply then
			apply(data)
		end
		local unlocked = AchievementRules.unlock(data, os.time())
		if #unlocked > 0 or refresh or not published[player] then
			publish(player, data)
		end
	end)
end

-- Compteurs d'un joueur qui joue la Coupe en cours (pas un éliminé ni un spectateur).
local function whilePlaying(player: Player, apply: (PlayerDataRules.Data) -> ())
	if Round.isPlaying(player) then
		progress(player, apply)
	end
end

local function onPhaseChanged(previous: RoundRules.State, state: RoundRules.State)
	if state.phase == "Starting" then
		for _, player in Players:GetPlayers() do
			whilePlaying(player, AchievementRules.startCup)
		end
		return
	end
	if state.phase ~= "Wave" or previous.phase == "Wave" then
		return
	end
	for _, player in Players:GetPlayers() do
		whilePlaying(player, function(data)
			AchievementRules.record(data, "Wave", state.wave)
			AchievementRules.record(data, "Arena", state.arena)
		end)
	end
end

local function validTitle(id: unknown): boolean
	return Check.string(id, MAX_ID)
end

function Achievements.init()
	Players.PlayerRemoving:Connect(function(player)
		published[player] = nil
	end)
	-- Au hub, l'avancée suit la sauvegarde (achats de cosmétiques…) ; en partie, seuls les déblocages comptent.
	PlayerData.changed.connect(function(player)
		progress(player, nil, Place == "Hub")
	end)

	if Place == "Hub" then
		Net.on("EquipTitle", validTitle, function(player, id: string)
			PlayerData.apply(player, function(data)
				if not AchievementRules.equipTitle(data, id) then
					return false
				end
				player:SetAttribute("Title", data.Title)
				return true
			end)
		end, { rate = 4, burst = 6 })
		return
	end

	Round.onPhaseChanged(onPhaseChanged)
	Combo.grazed.connect(function(player, combo)
		local arena = Round.getState().arena
		local wave = Round.getState().wave
		whilePlaying(player, function(data)
			AchievementRules.add(data, "Grazes", 1)
			AchievementRules.record(data, "BestCombo", combo)
			local arenaStat: AchievementList.Stat? = COMBO_IN_ARENA[arena]
			if arenaStat then
				AchievementRules.record(data, arenaStat, combo)
			end
			if wave == 1 then
				AchievementRules.record(data, "ComboWave1", combo)
			end
		end)
	end)
	Score.figureScored.connect(function(player)
		whilePlaying(player, function(data)
			AchievementRules.add(data, "Figures", 1)
		end)
	end)
	Bonuses.cardTaken.connect(function(player, id)
		local bonus = BonusData.byId[id]
		if bonus and bonus.rarity == "Legendary" then
			whilePlaying(player, function(data)
				AchievementRules.add(data, "LegendaryCards", 1)
			end)
		end
	end)
end

return Achievements
