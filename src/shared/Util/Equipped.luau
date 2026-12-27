--!strict
-- Lecture de l'attribut Equipped d'un joueur (JSON, catégorie → id, écrit par Systems/PlayerData), règle pure
-- utilisée par Controllers/Cosmetics (#160). Ne garde que les objets du catalogue rangés dans la bonne catégorie :
-- une valeur abîmée ou un id retiré du catalogue n'affiche rien, sans erreur. Testé dans tests/Cases/Equipped_Test.

local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Catalog = require(ReplicatedStorage.Shared.Catalog)
local Config = require(ReplicatedStorage.Shared.Config)

local Equipped = {}

function Equipped.decode(raw: unknown): { [string]: string }
	local result: { [string]: string } = {}
	if typeof(raw) ~= "string" then
		return result
	end
	local ok, data = pcall(HttpService.JSONDecode, HttpService, raw :: string)
	if not ok or typeof(data) ~= "table" then
		return result
	end
	for category, id in data do
		local item = if typeof(id) == "string" then Catalog.byId[id] else nil
		if item and item.category == category then
			result[category] = id
		end
	end
	return result
end

-- L'emote que joue la touche « Emote » : celle qui est équipée, sinon celle de l'aura (les grandes auras ont la leur, à
-- leur nom dans Config.Emotes).
function Equipped.emote(equipped: { [string]: string }): string?
	local aura = equipped.Auras
	return equipped.Emotes or (if aura and Config.Emotes[aura] then aura else nil)
end

return Equipped
