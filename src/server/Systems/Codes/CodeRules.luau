--!strict
-- Règles pures des codes cadeaux (Systems/Codes), testées dans tests/Cases/CodeRules_Test.luau.

export type Status = "Ok" | "Used" | "Unknown"
type Data = { Coins: number, Codes: { [string]: boolean } }

local MAX_COINS = 100000 -- garde-fou contre une faute de frappe dans la place

local CodeRules = {}

-- Ce que le joueur a tapé : majuscules, sans espaces.
function CodeRules.normalize(text: string): string
	return string.upper((string.gsub(text, "%s", "")))
end

-- `coins` : ce que vaut le code, nil s'il n'existe pas. Un code sert une fois par joueur.
function CodeRules.redeem(data: Data, code: string, coins: unknown): (Status, number)
	if typeof(coins) ~= "number" or not (coins >= 1) then
		return "Unknown", 0
	end
	if data.Codes[code] then
		return "Used", 0
	end
	local gain = math.floor(math.min(coins, MAX_COINS))
	data.Codes[code] = true
	data.Coins += gain
	return "Ok", gain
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
