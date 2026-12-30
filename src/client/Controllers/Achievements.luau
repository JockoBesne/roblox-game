--!strict
-- Succès, côté client : lit ce que publie Systems/Achievements (attributs Achievements, AchievementProgress et Title
-- du joueur) et le prépare pour l'interface. Aucun affichage ici : la fenêtre du hub et l'annonce s'y branchent.
-- - Achievements.entries() : tous les succès, dans l'ordre de la planche (Shared/Achievements), avec leur état.
-- - Achievements.changed : un succès débloqué ou une avancée a changé (redessiner la fenêtre).
-- - Achievements.unlocked(achievement) : un succès vient d'être débloqué (annonce « Succès débloqué ! »). Pas pour
--   ceux déjà obtenus à l'arrivée.
-- - Achievements.isNew(id) : obtenu mais pas encore regardé (pastilles) ; see(ids) : le joueur vient de les voir. Gardé d'une
--   place à l'autre (partie, puis hub), oublié quand il quitte le jeu.
-- - Achievements.equipTitle(id) : porter un titre ("" = aucun) ; hub seulement, le serveur vérifie.
-- - Achievements.showcase(player) : succès en vitrine sur la carte d'un joueur ; value(stat, player?) : un compteur.
-- - Achievements.unlockedBy(player) : succès obtenus par n'importe quel joueur (id → date).
-- - Achievements.titleOf(player) : nom du titre porté par n'importe quel joueur, nil sans titre.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TeleportService = game:GetService("TeleportService")

local AchievementList = require(ReplicatedStorage.Shared.Achievements)
local Net = require(ReplicatedStorage.Shared.Net)
local Signal = require(ReplicatedStorage.Shared.Util.Signal)

export type Entry = {
	achievement: AchievementList.Achievement,
	unlocked: boolean,
	unlockedAt: number?, -- os.time du déblocage
	value: number, -- compteur actuel, plafonné à l'objectif
	progress: number, -- de 0 à 1
	secret: boolean, -- trophée caché pas encore obtenu : montrer « ? » au lieu du nom et de la condition
}

local Achievements = {
	changed = Signal.new() :: Signal.Signal<>,
	unlocked = Signal.new() :: Signal.Signal<AchievementList.Achievement>,
}

local unlockedAt: { [string]: number } = {}
local values: { [string]: number } = {}
local NEW = "NewTrophies" -- réglage de téléportation : ids séparés par des virgules
local fresh: { [string]: boolean } = {}
local loaded = false -- première liste reçue : ce qu'elle contient était déjà obtenu

-- Table JSON publiée par le serveur, ou une table vide si elle est absente ou illisible.
local function decode(raw: unknown): { [string]: number }
	if typeof(raw) ~= "string" then
		return {}
	end
	local ok, result = pcall(HttpService.JSONDecode, HttpService, raw)
	return if ok and typeof(result) == "table" then result else {}
end

local function rememberNew()
	local ids = {}
	for id in fresh do
		table.insert(ids, id)
	end
	TeleportService:SetTeleportSetting(NEW, table.concat(ids, ","))
end

local function readUnlocked(player: Player)
	local raw = player:GetAttribute("Achievements")
	if raw == nil then
		return -- pas encore publié (sauvegarde en cours de chargement)
	end
	local previous = unlockedAt
	unlockedAt = decode(raw)
	if loaded then
		for _, achievement in AchievementList.list do
			if unlockedAt[achievement.id] and not previous[achievement.id] then
				fresh[achievement.id] = true
				Achievements.unlocked.fire(achievement)
			end
		end
		rememberNew()
	end
	loaded = true
	Achievements.changed.fire()
end

function Achievements.entries(): { Entry }
	local entries = {}
	for _, achievement in AchievementList.list do
		local at = unlockedAt[achievement.id]
		local value = if at then achievement.goal else math.min(values[achievement.stat] or 0, achievement.goal)
		table.insert(entries, {
			achievement = achievement,
			unlocked = at ~= nil,
			unlockedAt = at,
			value = value,
			progress = value / achievement.goal,
			secret = at == nil and achievement.tier == "Hidden",
		})
	end
	return entries
end

-- Compteur d'un succès, sans plafond (statistiques de carrière) ; `who` : un autre joueur.
function Achievements.value(stat: AchievementList.Stat, who: Player?): number
	local from = if who and who ~= Players.LocalPlayer then decode(who:GetAttribute("AchievementProgress")) else values
	return from[stat] or 0
end

function Achievements.unlockedBy(who: Player): { [string]: number }
	return decode(who:GetAttribute("Achievements"))
end

-- Succès en vitrine sur la carte de ce joueur : un id par emplacement, "" = vide.
function Achievements.showcase(player: Player): { string }
	local slots: { any } = decode(player:GetAttribute("Showcase")) :: any
	local result = {}
	for slot = 1, 3 do -- AchievementRules.SHOWCASE
		local id = slots[slot]
		result[slot] = if typeof(id) == "string" and AchievementList.byId[id] then id else ""
	end
	return result
end

function Achievements.isNew(id: string): boolean
	return fresh[id] == true and unlockedAt[id] ~= nil
end

function Achievements.see(ids: { string })
	for _, id in ids do
		fresh[id] = nil
	end
	rememberNew()
end

function Achievements.equipTitle(id: string)
	Net.fireServer("EquipTitle", id)
end

function Achievements.titleOf(player: Player): string?
	local id = player:GetAttribute("Title")
	local achievement = if typeof(id) == "string" then AchievementList.byId[id] else nil
	return if achievement and achievement.title then achievement.name else nil
end

function Achievements.start()
	local player = Players.LocalPlayer
	local kept = TeleportService:GetTeleportSetting(NEW)
	if typeof(kept) == "string" then
		for _, id in kept:split(",") do
			if AchievementList.byId[id] then
				fresh[id] = true
			end
		end
	end
	player:GetAttributeChangedSignal("Achievements"):Connect(function()
		readUnlocked(player)
	end)
	player:GetAttributeChangedSignal("AchievementProgress"):Connect(function()
		values = decode(player:GetAttribute("AchievementProgress"))
		Achievements.changed.fire()
	end)
	values = decode(player:GetAttribute("AchievementProgress"))
	readUnlocked(player)
end

return Achievements
