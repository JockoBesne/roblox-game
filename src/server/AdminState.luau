--!strict
-- Pouvoirs admin en cours (Systems/Admin les écrit, les autres systèmes les lisent). Rien n'est gardé d'un serveur à
-- l'autre : un admin arrive toujours en joueur normal.
local AdminState = {
	god = {} :: { [Player]: true? }, -- aucune balle ne le touche (Systems/Lives)
	free = {} :: { [Player]: true? }, -- vole, court vite… : pas d'anti-triche (Systems/Movement)
	speed = {} :: { [Player]: number? }, -- multiple de la vitesse de marche (Systems/Bonuses)
	-- A utilisé un pouvoir sur ce serveur : ni pièces, ni couronne, ni succès, ni Coupe finie, même redevenu normal.
	used = {} :: { [Player]: true? },
	-- Étape passée ou canons arrêtés : cette Coupe n'entre dans les classements mondiaux pour personne.
	cupTouched = false,
	-- Vague choisie par un admin : cette Coupe ne compte pour personne (ni XP, ni victoire, ni arène, ni succès).
	jumped = false,
	cannonsStopped = false, -- Systems/Cannons
}

return AdminState
