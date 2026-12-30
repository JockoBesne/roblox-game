--!strict
-- Demandes du menu admin (AdminMenu), sans rien toucher au jeu. Testé dans tests/Cases/AdminRules_Test.luau.
-- Qui a le droit : Testers. Ici, seulement la forme de la demande : un nom de pouvoir connu et sa valeur.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BonusData = require(ReplicatedStorage.Shared.BonusData)
local Check = require(ReplicatedStorage.Shared.Util.Check)
local Config = require(ReplicatedStorage.Shared.Config)

local AdminRules = {}

AdminRules.sizes = { 0.4, 1, 2, 4 } -- minuscule, normal, grand, géant
AdminRules.kinds = { "Normal", "Rolling", "Fast", "Big", "Bounce" }
AdminRules.maxMessage = 120 -- octets
AdminRules.maxCoins = 1000 -- par joueur et par envoi (demande de Paul : pas de fausse manip)
AdminRules.coinsDelay = 30 -- secondes entre deux envois sur un serveur

export type Action = {
	value: "toggle" | "none" | "size" | "ball" | "text" | "player" | "coins" | "wave" | "card" | "stage",
	use: boolean?, -- compte comme un pouvoir utilisé : plus de gains sur ce serveur
	match: boolean?, -- seulement dans une partie : pas de canons ni de vies au hub
	hub: boolean?, -- seulement au hub
}

AdminRules.actions = {
	normal = { value = "none" },
	god = { value = "toggle", use = true },
	fly = { value = "toggle", use = true },
	speed = { value = "toggle", use = true },
	size = { value = "size", use = true },
	hide = { value = "toggle", use = true },
	rain = { value = "none", use = true, match = true },
	ball = { value = "ball", use = true, match = true },
	storm = { value = "none", use = true, match = true },
	phoenix = { value = "none", use = true, match = true },
	party = { value = "none" },
	gravity = { value = "toggle", use = true },
	giants = { value = "toggle", use = true },
	message = { value = "text" },
	skip = { value = "none", use = true, match = true },
	cannons = { value = "toggle", use = true, match = true },
	clear = { value = "none", use = true, match = true },
	life = { value = "player", use = true, match = true },
	join = { value = "player", use = true },
	bring = { value = "player" },
	mute = { value = "player" },
	kick = { value = "player" },
	ban = { value = "player" },
	coins = { value = "coins" },
	tutorial = { value = "stage", hub = true },
	daily = { value = "none", hub = true },
	hit = { value = "none", use = true, match = true },
	card = { value = "card", use = true, match = true },
	nocards = { value = "none", use = true, match = true },
	jump = { value = "wave", use = true, match = true },
} :: { [string]: Action }

function AdminRules.valid(...: unknown): boolean
	local name, value = ...
	if select("#", ...) > 2 or type(name) ~= "string" then
		return false
	end
	local action = AdminRules.actions[name]
	if not action then
		return false
	elseif action.value == "none" then
		return value == nil
	elseif action.value == "toggle" then
		return type(value) == "boolean"
	elseif action.value == "size" then
		return Check.integer(value, 1, #AdminRules.sizes)
	elseif action.value == "ball" then
		return type(value) == "string" and table.find(AdminRules.kinds, value) ~= nil
	elseif action.value == "text" then
		return type(value) == "string" and value ~= "" and #value <= AdminRules.maxMessage and utf8.len(value) ~= nil
	elseif action.value == "coins" then
		return Check.integer(value, 1, AdminRules.maxCoins)
	elseif action.value == "wave" then
		return Check.integer(value, 1, Config.Round.FinalWave)
	elseif action.value == "card" then
		return type(value) == "string" and BonusData.byId[value] ~= nil
	elseif action.value == "stage" then
		return value == 0 or value == 2 -- tuto à faire, ou visite des portails à faire (sauvegarde, champ Tutorial)
	end
	-- Joueur visé, par UserId (négatif pour les faux joueurs de Studio).
	return Check.integer(value, -2 ^ 53, 2 ^ 53)
end

return AdminRules
