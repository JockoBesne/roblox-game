--!strict
-- Charges du dash (GAME.md, section 2), règle pure partagée : le serveur décide (Systems/Dash), le joueur prédit son
-- dash et dessine la jauge (Controllers/Dash, Controllers/RoundView) avec la même règle.
-- - Sans bonus, 1 charge. Avec Double dash, 2 charges qui se rechargent L'UNE APRÈS L'AUTRE : la 1re (bleue), puis
--   la 2e (violette). Chaque charge prend `cooldown` secondes.
-- - Un dash relance toujours la recharge à zéro : dasher pendant que la 2e charge se recharge fait repartir la
--   recharge de la 1re (décision de Paul).
-- État publié en attributs sur le Player : DashStored (charges pleines à DashSince), DashSince (temps serveur où la
-- recharge en cours a commencé). Testé dans tests/Cases/DashCharge_Test.luau.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)

export type State = { stored: number, since: number }

local DashCharge = {}

-- Nombre de charges entier, borné à [1, Config.Dash.MaxCharges] : une valeur abîmée ne donne jamais de dash illimité.
function DashCharge.limit(charges: number): number
	if charges ~= charges then
		return 1
	end
	return math.clamp(math.floor(charges), 1, Config.Dash.MaxCharges)
end

-- État à `now` : les recharges finies entre-temps sont comptées.
function DashCharge.settle(state: State, now: number, cooldown: number, charges: number): State
	local max = DashCharge.limit(charges)
	local stored = math.clamp(state.stored, 0, max)
	if stored >= max or cooldown <= 0 then
		return { stored = max, since = now }
	end
	local gained = math.floor(math.max(0, now - state.since) / cooldown)
	if stored + gained >= max then
		return { stored = max, since = now }
	end
	return { stored = stored + gained, since = state.since + gained * cooldown }
end

-- Vrai si un dash demandé à `now` est accepté. La tolérance absorbe le délai réseau (le joueur mesure la recharge
-- avec l'horloge du serveur, à quelques centièmes près).
function DashCharge.canDash(state: State, now: number, cooldown: number, charges: number): boolean
	return DashCharge.settle(state, now + Config.Dash.Tolerance, cooldown, charges).stored >= 1
end

-- État après un dash accepté à `now` : une charge de moins, recharge relancée à zéro.
function DashCharge.use(state: State, now: number, cooldown: number, charges: number): State
	local settled = DashCharge.settle(state, now + Config.Dash.Tolerance, cooldown, charges)
	return { stored = math.max(0, settled.stored - 1), since = now }
end

-- Pour la jauge : charges pleines, et avancement (0 à 1) de la charge en train de se remplir (1 si tout est plein).
function DashCharge.progress(state: State, now: number, cooldown: number, charges: number): (number, number)
	local settled = DashCharge.settle(state, now, cooldown, charges)
	if settled.stored >= DashCharge.limit(charges) then
		return settled.stored, 1
	end
	return settled.stored, math.clamp((now - settled.since) / cooldown, 0, 1)
end

-- Heure où la prochaine charge sera pleine (nil : tout est déjà plein).
function DashCharge.nextAt(state: State, now: number, cooldown: number, charges: number): number?
	local settled = DashCharge.settle(state, now, cooldown, charges)
	if settled.stored >= DashCharge.limit(charges) then
		return nil
	end
	return settled.since + cooldown
end

return DashCharge
