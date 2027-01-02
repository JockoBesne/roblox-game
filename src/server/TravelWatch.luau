--!strict
-- Joueurs en partance (server/Travel) : un départ se termine une seule fois, par un échec annoncé ou, si rien ne vient,
-- par `onStuck` au bout de `seconds`. Un nouvel essai garde le délai du départ en cours. Chaque départ a son jeton : un
-- reste d'un ancien départ (essai en attente) ne touche pas au suivant.
-- Testé dans tests/Cases/TravelWatch_Test.luau.

local TravelWatch = {}

export type Departure = { at: number }
export type Watch<K> = {
	start: (who: K) -> Departure, -- le départ en cours, ou un nouveau
	current: (who: K) -> Departure?,
	finish: (who: K) -> boolean, -- faux : ce départ était déjà terminé
}

function TravelWatch.new<K>(seconds: number, onStuck: (who: K) -> ()): Watch<K>
	local current: { [K]: Departure } = {}
	local watch = {}

	function watch.start(who: K): Departure
		local running = current[who]
		if running then
			return running
		end
		local departure: Departure = { at = os.clock() }
		current[who] = departure
		task.delay(seconds, function()
			if current[who] == departure then
				onStuck(who)
			end
		end)
		return departure
	end

	function watch.current(who: K): Departure?
		return current[who]
	end

	function watch.finish(who: K): boolean
		local was = current[who] ~= nil
		current[who] = nil
		return was
	end

	return watch
end

return TravelWatch
