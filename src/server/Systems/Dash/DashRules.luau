--!strict
-- Règle pure du dash (GAME.md, section 2) : un dash est accepté s'il reste une charge.
-- Sans bonus, 1 charge : il faut attendre la recharge. Avec Double dash, 2 charges qui se rechargent chacune de
-- leur côté : un dash est permis si le `charges`-ième dash précédent date d'au moins une recharge.
-- Testé dans tests/Cases/DashRules_Test.luau.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)

local DashRules = {}

-- Heure à partir de laquelle un dash est possible. `history` : heures des derniers dashs acceptés, du plus récent
-- au plus ancien (au moins `charges` éléments gardés).
function DashRules.readyAt(history: { number }, cooldown: number, charges: number): number
	local oldest = history[charges]
	return if oldest then oldest + cooldown else -math.huge
end

-- Vrai si un dash demandé à `now` est accepté.
-- La tolérance absorbe les variations de délai réseau : le client mesure la recharge avec sa propre horloge.
function DashRules.allowed(history: { number }, now: number, cooldown: number, charges: number): boolean
	return now >= DashRules.readyAt(history, cooldown, charges) - Config.Dash.Tolerance
end

return DashRules
