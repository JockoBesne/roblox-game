--!strict
-- Règle pure du dash (GAME.md, section 2) : un dash est accepté si la recharge est finie.
-- Testé dans tests/Cases/DashRules_Test.luau.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)

local DashRules = {}

-- Vrai si un dash demandé à `now` est accepté, le précédent ayant été accepté à `lastAt`.
-- La tolérance absorbe les variations de délai réseau : le client mesure la recharge avec sa propre horloge.
function DashRules.allowed(lastAt: number, now: number, cooldown: number): boolean
	return now - lastAt >= cooldown - Config.Dash.Tolerance
end

return DashRules
