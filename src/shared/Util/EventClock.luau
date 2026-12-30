--!strict
-- Panneau d'infos du hub (#175) : où en est l'évènement réglé en direct (Systems/LiveEvent). Logique pure, testée dans
-- tests/Cases/EventClock_Test.luau. Heures en secondes Unix.

local EventClock = {}

export type State = "None" | "Soon" | "Live"

-- État de l'évènement, et secondes avant son début (0 s'il n'est pas à venir). Attribut absent ou faux : "None".
function EventClock.state(name: unknown, start: unknown, stop: unknown, now: number): (State, number)
	if type(name) ~= "string" or name == "" or type(start) ~= "number" or type(stop) ~= "number" then
		return "None", 0
	end
	if now >= stop then
		return "None", 0
	elseif now >= start then
		return "Live", 0
	end
	return "Soon", start - now
end

-- Jours, heures et minutes restants. Minute entamée = minute comptée : jamais « 0 min » avant le début.
function EventClock.split(seconds: number): (number, number, number)
	local minutes = math.ceil(seconds / 60)
	return minutes // 1440, minutes // 60 % 24, minutes % 60
end

return EventClock
