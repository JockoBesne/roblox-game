--!strict
-- Tout ce que la traduction couvre (#320) : début des clés → textes. Lu par le client (Localize) et pour remplir la
-- table de traduction (Localization.rows). Une nouvelle liste de textes affichés s'ajoute ici.
-- Un début de clé ne change jamais, sinon ses traductions sont perdues.
local Achievements = require(script.Parent.Achievements)
local BonusData = require(script.Parent.BonusData)
local Catalog = require(script.Parent.Catalog)
local Daily = require(script.Parent.Daily)
local Texts = require(script.Parent.Texts)

return {
	[""] = Texts,
	Trophies = Achievements.list,
	TrophyFamilies = Achievements.families,
	BonusCards = BonusData.list,
	DailyChallenges = Daily.challenges,
	Chests = Catalog.chests,
} :: { [string]: { [any]: any } }
