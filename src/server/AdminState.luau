--!strict
-- Pouvoirs admin en cours (Systems/Admin les écrit, les autres systèmes les lisent). Seul le mode est gardé d'un serveur
-- à l'autre (sauvegarde, AdminMode) : choisi au hub, il vaut pour la partie qui suit.
local AdminState = {
	admin = {} :: { [Player]: true? }, -- en mode admin ; sinon un joueur comme les autres, sans aucun pouvoir
	god = {} :: { [Player]: true? }, -- aucune balle ne le touche (Systems/Lives)
	free = {} :: { [Player]: true? }, -- vole, court vite… : pas d'anti-triche (Systems/Movement)
	speed = {} :: { [Player]: number? }, -- multiple de la vitesse de marche (Systems/Bonuses)
	-- Sa partie est annulée : ni pièces, ni XP, ni couronne, ni succès, ni Coupe finie. Vrai en mode admin, puis jusqu'à
	-- la partie suivante quand il redevient joueur (AdminRules.cancelled).
	used = {} :: { [Player]: true? },
	-- Étape passée ou canons arrêtés : cette Coupe n'entre dans les classements mondiaux pour personne.
	cupTouched = false,
	-- Vague choisie par un admin : cette Coupe ne compte pour personne (ni XP, ni victoire, ni arène, ni succès).
	jumped = false,
	cannonsStopped = false, -- Systems/Cannons
}

return AdminState
