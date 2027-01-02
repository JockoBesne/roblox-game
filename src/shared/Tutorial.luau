--!strict
-- Tuto des nouveaux joueurs (#352) : étapes, dans l'ordre. Le joueur (Controllers/Tutorial) les annonce, le serveur
-- (Systems/Tutorial) les compte. Aucune récompense : tricher ne donne rien.
local Tutorial = {
	steps = { "Start", "Look", "Move", "Jump", "Double", "Dash", "Trick", "Final", "Done" },
}

-- Nombre d'étapes faites après l'annonce de `step`, quand `done` l'étaient déjà. nil : refusée (pas dans l'ordre).
-- "Skip" passe la suite, à tout moment.
function Tutorial.advance(done: number, step: string): number?
	if step == "Skip" then
		return if done >= 1 then #Tutorial.steps else nil
	end
	return if Tutorial.steps[done + 1] == step then done + 1 else nil
end

-- Note du défi final, d'après les balles reçues et le nombre de gestes différents utilisés (saut, double saut, dash,
-- figure). S : tous les gestes, sans une seule touche.
function Tutorial.grade(hits: number, moves: number): string
	if hits == 0 and moves >= 4 then
		return "S"
	elseif hits <= 1 and moves >= 3 then
		return "A"
	elseif hits <= 3 and moves >= 2 then
		return "B"
	end
	return "C"
end

return Tutorial
