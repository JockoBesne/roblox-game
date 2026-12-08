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
}
