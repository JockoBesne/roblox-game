--!strict
-- Montée de la lumière pendant l'ouverture d'un coffre (Controllers/ChestOpening, #172).

local ChestClimb = {}

ChestClimb.TAPS = 5 -- appuis pour ouvrir

-- Rang de la lumière après chaque appui : 1 au premier, celui de l'objet au dernier, une montée d'un rang à la fois. Les
-- appuis qui font monter sont tirés au hasard (roll : de 0 à 1, sans 1) : l'espoir dure jusqu'au dernier.
-- rank : de 1 à TAPS.
function ChestClimb.levels(rank: number, roll: () -> number): { number }
	local levels, level = { 1 }, 1
	for tap = 2, ChestClimb.TAPS do
		if roll() * (ChestClimb.TAPS - tap + 1) < rank - level then
			level += 1
		end
		levels[tap] = level
	end
	return levels
end

return ChestClimb
