--!strict
-- Règles des succès, sans rien toucher au jeu : la sauvegarde d'un joueur donne ses compteurs, ses compteurs donnent
-- les succès débloqués. Testé dans tests/Cases/AchievementRules_Test.luau.
-- Sauvegarde (Systems/PlayerData) :
-- - Achievements : id → date du déblocage (os.time). Un succès débloqué ne se perd jamais, même retiré de la liste.
-- - Progress : compteurs des succès (Shared/Achievements.Stat), Streak (victoires de suite en cours), InCup
--   (1 = une Coupe commencée pas encore comptée : partir en cours de Coupe casse la série), CupDay et DayCups (jour,
--   Shared/Daily.day, de la dernière Coupe comptée, et Coupes comptées ce jour-là), Treasure<Theme> (1 = objet
--   caché de cette arène trouvé, Systems/Treasure).
-- - Title : id du succès dont le joueur porte le titre ("" = aucun).
-- - Showcase : les SHOWCASE succès mis en vitrine sur sa carte ("" = emplacement vide).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Achievements = require(ReplicatedStorage.Shared.Achievements)
local Config = require(ReplicatedStorage.Shared.Config)
local Level = require(ReplicatedStorage.Shared.Util.Level)

-- Ce que les succès lisent de la sauvegarde (PlayerDataRules.Data en a plus).
export type Data = {
	Achievements: { [string]: number },
	Progress: { [string]: number },
	Title: string,
	Showcase: { string },
	Wins: number,
	RoundsPlayed: number,
	BestWave: number,
	BestArena: number,
	XP: number,
	Owned: { [string]: boolean },
}

local MAX = 1e9 -- au-delà, c'est forcément une erreur

local AchievementRules = {
	SHOWCASE = 3, -- emplacements de la vitrine (Controllers/ProfileCard)
}

-- Clés acceptées dans Progress : les compteurs de la liste, la série de victoires en cours et les Coupes du jour.
local keys: { [string]: true } = { Streak = true, InCup = true, CupDay = true, DayCups = true }
for _, achievement in Achievements.list do
	keys[achievement.stat] = true
end
for _, theme in Config.Arena.Order do
	keys["Treasure" .. theme] = true
end

local function count(value: unknown): number
	if typeof(value) ~= "number" or value ~= value or value < 0 or value == math.huge then
		return 0
	end
	return math.min(math.floor(value :: number), MAX)
end

-- Objet caché de l'arène `theme` : déjà trouvé ? Et le trouver (vrai si ça change quelque chose).
function AchievementRules.hasTreasure(data: Data, theme: string): boolean
	return data.Progress["Treasure" .. theme] == 1
end

function AchievementRules.findTreasure(data: Data, theme: string): boolean
	if not table.find(Config.Arena.Order, theme) or AchievementRules.hasTreasure(data, theme) then
		return false
	end
	data.Progress["Treasure" .. theme] = 1
	return true
end

-- Valeur d'un compteur. Calculés d'après la sauvegarde : ce qu'elle garde déjà (les joueurs d'avant les succès les
-- débloquent à leur arrivée). Wave et Arena : aussi dans Progress, mis à jour pendant la Coupe pour débloquer tout
-- de suite (BestWave et BestArena ne bougent qu'à la fin).
function AchievementRules.stat(data: Data, stat: Achievements.Stat): number
	if stat == "Wins" then
		return data.Wins
	elseif stat == "Cups" then
		return data.RoundsPlayed
	elseif stat == "Level" then
		return Level.of(data.XP)
	elseif stat == "Owned" then
		local owned = 0
		for _ in data.Owned do
			owned += 1
		end
		return owned
	elseif stat == "TreasureHunter" then
		local found = 0
		for _, theme in Config.Arena.Order do
			found += if AchievementRules.hasTreasure(data, theme) then 1 else 0
		end
		return found
	end
	local saved = data.Progress[stat] or 0
	if stat == "Wave" then
		return math.max(saved, data.BestWave)
	elseif stat == "Arena" then
		return math.max(saved, data.BestArena)
	end
	return saved
end

-- Ajoute `amount` (entier positif) à un cumul (`stat` : un Shared/Achievements.Stat, un nom inconnu est ignoré).
function AchievementRules.add(data: Data, stat: string, amount: number)
	if keys[stat] then
		data.Progress[stat] = math.min((data.Progress[stat] or 0) + count(amount), MAX)
	end
end

-- Garde le meilleur de `value` et du record.
function AchievementRules.record(data: Data, stat: string, value: number)
	if keys[stat] then
		data.Progress[stat] = math.max(data.Progress[stat] or 0, count(value))
	end
end

-- Début d'une Coupe jouée. La précédente n'a pas été comptée (le joueur est parti en jouant encore) : la série de
-- victoires s'arrête, sinon quitter dès qu'une Coupe tourne mal la protégerait.
function AchievementRules.startCup(data: Data)
	if data.Progress.InCup == 1 then
		data.Progress.Streak = 0
	end
	data.Progress.InCup = 1
end

-- Fin de Coupe comptée (PlayerDataRules.finishCup) : série de victoires, et Coupes du jour `today` (Marathon ; nil : cette
-- Coupe n'y compte pas).
function AchievementRules.finishCup(data: Data, won: boolean, today: number?)
	data.Progress.InCup = 0
	local streak = if won then (data.Progress.Streak or 0) + 1 else 0
	data.Progress.Streak = streak
	AchievementRules.record(data, "BestStreak", streak)
	if not today then
		return
	end
	local dayCups = if data.Progress.CupDay == today then (data.Progress.DayCups or 0) + 1 else 1
	data.Progress.CupDay, data.Progress.DayCups = today, dayCups
	AchievementRules.record(data, "Marathon", dayCups)
end

-- Vrai si le joueur a déjà débloqué un succès qui donne un titre.
local function hasTitle(data: Data): boolean
	for id in data.Achievements do
		local achievement = Achievements.byId[id]
		if achievement and achievement.title then
			return true
		end
	end
	return false
end

-- Débloque les succès atteints. Renvoie leurs ids, dans l'ordre de la liste. Le tout premier titre débloqué est porté
-- d'office (NPC, le titre de départ, GAME.md) ; ensuite le joueur choisit, même de n'en porter aucun.
function AchievementRules.unlock(data: Data, now: number): { string }
	local autoTitle = data.Title == "" and not hasTitle(data)
	local unlocked = {}
	local values: { [string]: number } = {}
	for _, achievement in Achievements.list do
		if data.Achievements[achievement.id] then
			continue
		end
		local value = values[achievement.stat]
		if value == nil then
			value = AchievementRules.stat(data, achievement.stat)
			values[achievement.stat] = value
		end
		if value >= achievement.goal then
			data.Achievements[achievement.id] = now
			table.insert(unlocked, achievement.id)
			if achievement.title and autoTitle then
				data.Title = achievement.id
				autoTitle = false
			end
		end
	end
	return unlocked
end

-- Porter le titre d'un succès débloqué qui en donne un ; "" = n'en porter aucun. Vrai si ça change quelque chose.
function AchievementRules.equipTitle(data: Data, id: string): boolean
	if id ~= "" then
		local achievement = Achievements.byId[id]
		if not (achievement and achievement.title and data.Achievements[id]) then
			return false
		end
	end
	if data.Title == id then
		return false
	end
	data.Title = id
	return true
end

-- Met un succès débloqué dans l'emplacement `slot` de la vitrine ("" = le vider). Déjà dans un autre emplacement : les
-- deux s'échangent. Vrai si ça change quelque chose.
function AchievementRules.setShowcase(data: Data, slot: number, id: string): boolean
	local previous = data.Showcase[slot]
	if previous == nil or previous == id then
		return false
	end
	if id ~= "" then
		if not (Achievements.byId[id] and data.Achievements[id]) then
			return false
		end
		local other = table.find(data.Showcase, id)
		if other then
			data.Showcase[other] = previous
		end
	end
	data.Showcase[slot] = id
	return true
end

-- Compteurs de tous les succès, pour l'affichage (barres d'avancée du hub).
function AchievementRules.progress(data: Data): { [string]: number }
	local values = {}
	for _, achievement in Achievements.list do
		values[achievement.stat] = AchievementRules.stat(data, achievement.stat)
	end
	return values
end

-- Sauvegarde abîmée ou ancienne : seulement des clés connues et des nombres valides. Un succès retiré de la liste
-- reste gardé (on ne reprend rien) ; le titre porté doit être un titre débloqué.
function AchievementRules.sanitize(data: Data)
	for id, at in data.Achievements do
		-- Pas `count` : une date (os.time) dépasse MAX, tous les succès seraient effacés à chaque connexion.
		if typeof(id) ~= "string" or typeof(at) ~= "number" or not (at >= 0 and at < math.huge) then
			data.Achievements[id] = nil
		end
	end
	for key, value in data.Progress do
		if typeof(key) ~= "string" or not keys[key] or count(value) ~= value then
			data.Progress[key] = nil
		end
	end
	local title = Achievements.byId[data.Title]
	if not (title and title.title and data.Achievements[data.Title]) then
		data.Title = ""
	end
	-- Vitrine : toujours SHOWCASE emplacements, des succès débloqués et encore dans la liste, sans doublon.
	local showcase: { string } = {}
	for slot = 1, AchievementRules.SHOWCASE do
		local id: any = data.Showcase[slot]
		local ok = typeof(id) == "string" and Achievements.byId[id] and data.Achievements[id]
		showcase[slot] = if ok and not table.find(showcase, id) then id else ""
	end
	data.Showcase = showcase
end

-- Badges à donner : ceux des succès débloqués, pas encore tentés (`tried`, complété ici).
function AchievementRules.badges(
	unlocked: { [string]: number },
	badgeIds: { [string]: number },
	tried: { [number]: boolean }
): { number }
	local out = {}
	for id in unlocked do
		local badge = badgeIds[id]
		if badge and not tried[badge] then
			tried[badge] = true
			table.insert(out, badge)
		end
	end
	return out
end

return AchievementRules
