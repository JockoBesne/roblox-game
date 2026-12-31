--!strict
-- Tuto des nouveaux joueurs (#352) : étapes, dans l'ordre. Le joueur (Controllers/Tutorial) les annonce, le serveur
-- (Systems/Tutorial) les compte. Aucune récompense : tricher ne donne rien.
local Tutorial = {
	steps = { "Start", "Look", "Move", "Jump", "Double", "Dash", "Trick", "Done" },
}

-- Nombre d'étapes faites après l'annonce de `step`, quand `done` l'étaient déjà. nil : refusée (pas dans l'ordre).
-- "Skip" passe la suite, à tout moment.
function Tutorial.advance(done: number, step: string): number?
	if step == "Skip" then
		return if done >= 1 then #Tutorial.steps else nil
	end
	return if Tutorial.steps[done + 1] == step then done + 1 else nil
end

return Tutorial
