--!strict
-- Petit signal entre modules : `signal.connect(fonction)`, puis `signal.fire(...)` appelle chaque abonné dans son
-- propre thread (task.spawn) : une erreur chez un abonné ne casse pas le système qui prévient.
-- Exemple : `local Dash = { dashed = Signal.new() :: Signal.Signal<Player> }`, puis `Dash.dashed.fire(player)`.

export type Signal<T...> = {
	connect: (listener: (T...) -> ()) -> (),
	fire: (T...) -> (),
}

local Signal = {}

function Signal.new<T...>(): Signal<T...>
	local listeners: { (T...) -> () } = {}
	return {
		connect = function(listener: (T...) -> ())
			table.insert(listeners, listener)
		end,
		fire = function(...: T...)
			for _, listener in listeners do
				task.spawn(listener :: any, ...)
			end
		end,
	}
end

return Signal
