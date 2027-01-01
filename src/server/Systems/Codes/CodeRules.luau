--!strict
-- Règles pures des codes cadeaux (Systems/Codes), testées dans tests/Cases/CodeRules_Test.luau.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Catalog = require(ReplicatedStorage.Shared.Catalog)

-- Owned : objet déjà possédé, le code n'est pas consommé. Retry : Roblox n'a pas répondu (Systems/Codes).
export type Status = "Ok" | "Used" | "Unknown" | "Owned" | "Retry"
-- Ce que donne un code : des pièces ou un objet du catalogue. uses : joueurs qui peuvent s'en servir, nil = tout le monde.
export type Prize = { coins: number, item: string?, uses: number? }
type Data = { Coins: number, Owned: { [string]: boolean }, Codes: { [string]: boolean } }

local MAX_COINS = 100000 -- garde-fou contre une faute de frappe dans la place

local CodeRules = {}

-- Ce que le joueur a tapé : majuscules, sans espaces.
function CodeRules.normalize(text: string): string
	return string.upper((string.gsub(text, "%s", "")))
end

-- Lit un code rangé dans la place. `value` : pièces (nombre) ou id du catalogue (texte). `uses` : attribut Uses ;
-- absent = un seul joueur pour un objet, tout le monde pour des pièces ; 0 = tout le monde. nil : code mal rempli.
function CodeRules.prize(value: unknown, uses: unknown): Prize?
	local coins, item = 0, nil :: string?
	if typeof(value) == "number" and value >= 1 then
		coins = math.floor(math.min(value, MAX_COINS))
	elseif typeof(value) == "string" and Catalog.byId[value] and value ~= Catalog.gift then
		item = value
	else
		return nil
	end
	if uses == nil then
		return { coins = coins, item = item, uses = if item then 1 else nil }
	elseif typeof(uses) ~= "number" or not (uses >= 0) or uses % 1 ~= 0 then
		return nil
	end
	return { coins = coins, item = item, uses = if uses > 0 then uses else nil }
end

-- Ce que répondrait le code à ce joueur, sans rien changer. Un code sert une fois par joueur.
function CodeRules.check(data: Data, code: string, prize: Prize?): Status
	if not prize then
		return "Unknown"
	elseif data.Codes[code] then
		return "Used"
	elseif prize.item and data.Owned[prize.item] then
		return "Owned"
	end
	return "Ok"
end

function CodeRules.redeem(data: Data, code: string, prize: Prize?): Status
	local status: Status = CodeRules.check(data, code, prize)
	if status == "Ok" and prize then
		data.Codes[code] = true
		data.Coins += prize.coins
		if prize.item then
			data.Owned[prize.item] = true
		end
	end
	return status
end

-- Code limité : `claimed` = joueurs déjà servis. Renvoie la liste avec `userId`, ou nil s'il ne reste plus de place.
-- Déjà dedans : accepté, sinon un serveur qui s'arrête avant la sauvegarde lui ferait perdre son cadeau.
function CodeRules.claim(claimed: { number }, userId: number, uses: number): { number }?
	if table.find(claimed, userId) then
		return claimed
	elseif #claimed >= uses then
		return nil
	end
	local list = table.clone(claimed)
	table.insert(list, userId)
	return list
end

function CodeRules.sanitize(raw: any)
	local clean: { [string]: boolean } = {}
	if typeof(raw.Codes) == "table" then
		for code, used in raw.Codes do
			if typeof(code) == "string" and used == true then
				clean[code] = true
			end
		end
	end
	raw.Codes = clean
end

return CodeRules
