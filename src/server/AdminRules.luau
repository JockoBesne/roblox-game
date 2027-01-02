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
AdminRules.maxCoins = 10000 -- par joueur et par envoi (demande de Paul)
AdminRules.coinsDelay = 30 -- secondes entre deux envois sur un serveur

export type Action = {
	value: "toggle" | "none" | "size" | "ball" | "text" | "player" | "coins" | "level" | "wave" | "card" | "stage",
	match: boolean?, -- seulement dans une partie : pas de canons ni de vies au hub
	hub: boolean?, -- seulement au hub
}

AdminRules.actions = {
	mode = { value = "toggle" }, -- passer en mode admin, ou redevenir joueur normal
	god = { value = "toggle" },
	fly = { value = "toggle" },
	speed = { value = "toggle" },
	size = { value = "size" },
	hide = { value = "toggle" },
	rain = { value = "none", match = true },
	ball = { value = "ball", match = true },
	storm = { value = "none", match = true },
	phoenix = { value = "none", match = true },
	party = { value = "none" },
	gravity = { value = "toggle" },
	giants = { value = "toggle" },
	message = { value = "text" },
	skip = { value = "none", match = true },
	cannons = { value = "toggle", match = true },
	clear = { value = "none", match = true },
	life = { value = "player", match = true },
	join = { value = "player" },
	bring = { value = "player" },
	mute = { value = "player" },
	kick = { value = "player" },
	ban = { value = "player" },
	coins = { value = "coins" },
	level = { value = "level" }, -- son propre niveau, en mode joueur
	tutorial = { value = "stage", hub = true },
	daily = { value = "none", hub = true },
	hit = { value = "none", match = true },
	card = { value = "card", match = true },
	nocards = { value = "none", match = true },
	jump = { value = "wave", match = true },
} :: { [string]: Action }

-- Vrai si le serveur accepte la demande : un compte de Testers, au bon endroit, et en mode admin (sauf pour en changer).
function AdminRules.allowed(name: string, tester: boolean, admin: boolean, inMatch: boolean): boolean
	local action = AdminRules.actions[name]
	if not (tester and action) or (action.match and not inMatch) or (action.hub and inMatch) then
		return false
	end
	return admin or name == "mode"
end

-- Partie annulée (rien ne compte) : dès le passage en mode admin, et jusqu'à la suivante même redevenu joueur.
function AdminRules.cancelled(before: boolean, admin: boolean, running: boolean): boolean
	return admin or (before and running)
end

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
	elseif action.value == "level" then
		return Check.integer(value, 1, Config.Level.Max)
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
