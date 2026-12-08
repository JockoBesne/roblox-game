--!strict
-- Valeurs partagées entre serveur et client. Une table par sujet : chacun ne modifie que la sienne.
return {
	GameName = "Notre Jeu",

	-- Déroulé d'une manche (GAME.md, section 4). Durées en secondes.
	Round = {
		LobbyDuration = 15, -- compte à rebours de la salle d'attente, dès qu'il y a 1 joueur
		StartingDuration = 3, -- « Prêt… Partez ! »
		IntroDuration = 2, -- annonce « Vague N »
		WaveDuration = 30,
		PauseDuration = 10, -- choix du bonus
		EndDuration = 8, -- récap de fin de manche
		FinalWave = 25,
	},

	-- Vies (GAME.md, section 5).
	Lives = {
		Start = 3, -- cœurs au début de chaque manche
		Max = 5, -- plafond avec le bonus Vie en plus
		InvincibleTime = 1.5, -- secondes d'invincibilité après une touche
	},

	-- Pièces gagnées pendant une manche (GAME.md, section 7). Prototype : rien n'est sauvegardé.
	Coins = {
		PerWave = 10, -- par vague survécue
		Milestones = { [5] = 25, [10] = 50, [15] = 75, [20] = 100, [25] = 500 }, -- en plus, à ces vagues
	},
}
