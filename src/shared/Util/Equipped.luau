--!strict
-- Lecture de l'attribut Equipped d'un joueur (JSON, catégorie → id, écrit par Systems/PlayerData), règle pure
-- utilisée par Controllers/Cosmetics (#160). Ne garde que les objets du catalogue rangés dans la bonne catégorie :
-- une valeur abîmée ou un id retiré du catalogue n'affiche rien, sans erreur. Testé dans tests/Cases/Equipped_Test.

local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Catalog = require(ReplicatedStorage.Shared.Catalog)
local Config = require(ReplicatedStorage.Shared.Config)

local Equipped = {}

-- Emplacements de la roue d'emotes : autant de clés dans Equipped. La 1re est celle d'avant la roue (anciennes sauvegardes).
Equipped.EMOTE_SLOTS = { "Emotes", "Emotes2", "Emotes3", "Emotes4", "Emotes5" }

-- Catégorie du catalogue d'une clé de Equipped.
function Equipped.category(key: string): string
	return if table.find(Equipped.EMOTE_SLOTS, key) then "Emotes" else key
end

function Equipped.decode(raw: unknown): { [string]: string }
	local result: { [string]: string } = {}
	if typeof(raw) ~= "string" then
		return result
	end
	local ok, data = pcall(HttpService.JSONDecode, HttpService, raw :: string)
	if not ok or typeof(data) ~= "table" then
		return result
	end
	for key, id in data do
		local item = if typeof(id) == "string" then Catalog.byId[id] else nil
		if item and typeof(key) == "string" and item.category == Equipped.category(key) then
			result[key] = id
		end
	end
	return result
end

-- Clé où l'objet `id` est équipé, ou nil.
function Equipped.keyOf(equipped: { [string]: string }, id: string): string?
	for key, value in equipped do
		if value == id then
			return key
		end
	end
	return nil
end

-- Emotes de la roue, dans l'ordre des emplacements, puis celle de l'aura (les grandes auras ont la leur, à leur nom dans
-- Config.Emotes).
function Equipped.wheel(equipped: { [string]: string }): { string }
	local list = {}
	for _, key in Equipped.EMOTE_SLOTS do
		if equipped[key] then
			table.insert(list, equipped[key])
		end
	end
	local aura = equipped.Auras
	if aura and Config.Emotes[aura] then
		table.insert(list, aura)
	end
	return list
end

-- Part de la roue visée dans la direction (x, y), y vers le bas comme à l'écran : la 1re en haut, puis dans le sens des
-- aiguilles d'une montre.
function Equipped.sector(x: number, y: number, count: number): number
	return math.round(math.atan2(x, -y) / (2 * math.pi) * count) % count + 1
end

return Equipped
