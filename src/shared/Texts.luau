--!strict
-- Tous les textes affichés du jeu, rangés par clé : pour traduire plus tard, on ne touche qu'à ce fichier.
-- Langue de sortie à décider avec Paul (issue #10) : français pour l'instant.
-- Les textes avec %d attendent un nombre entier : string.format(Texts.Wave, 3) donne « Vague 3 ».
return {
	-- Début de manche (GAME.md, section 4)
	Ready = "Prêt…",
	Go = "Partez !",

	-- Vagues et pauses
	Wave = "Vague %d",
	NewBall = "Nouvelle balle !",

	-- Salle d'attente
	NextRoundIn = "Manche dans %d s",
	WaitingForPlayers = "En attente de joueurs",

	-- Éliminés
	Eliminated = "Éliminé !",
	Spectating = "Tu regardes depuis la tribune",
	LastSurvivor = "Dernier survivant !",

	-- Changement d'arène (issue #72) : nom affiché en grand à la découverte, par Theme (Config.Arena.Order)
	ArenaNames = {
		Sport = "Le Stade",
		Forest = "La Forêt enchantée",
		Neon = "Néon City",
		Gladiator = "Le Colisée",
		Inferno = "L'Inferno",
	},

	-- Hub : file d'attente (#130). QueueSearching attend 2 nombres : joueurs dans la file, puis maximum.
	QueueSearching = "Recherche de joueurs… %d/%d",
	QueueStartsIn = "Départ dans %d s",
	QueueLeave = "Quitter",

	-- Partie : bouton discret des éliminés et des spectateurs, retour au hub dans la file
	Replay = "Rejouer",

	-- Fin de manche
	ArenaDefeated = "Arène vaincue !",
	RecapTitle = "Fin de manche",
	RecapWave = "Vague atteinte : %d",
	RecapCoins = "Pièces gagnées : %d",

	-- Sauvegarde (message affiché quand le serveur renvoie le joueur)
	DataLoadFailed = "Ta sauvegarde n'a pas pu être chargée. Reviens dans un instant !",

	-- Choix des bonus (GAME.md, section 5)
	BonusTitle = "Choisis un bonus (%d s)",
	LegendaryTaken = "%s obtient %s !", -- pseudo, nom du bonus légendaire (annoncé à tout le serveur)
	BonusOwned = "Déjà pris : %d/%d",
	BonusReplaces = "Remplace : %s", -- carte joker (épique, légendaire) qui prendrait la place de celle qu'on a

	-- Combos (GAME.md, section 4 « Les annonces »)
	ComboMultiplier = "x%d",
	ComboFigure = "FIGURE ×2 !", -- remplace « COMBO » un instant après une esquive en figure
	ComboStreaks = {
		[5] = "%s est en feu !",
		[10] = "%s est intouchable !",
		[15] = "%s est inarrêtable !",
		[20] = "%s : SUPER COMBO !",
		[50] = "%s : MÉGA COMBO !",
		[80] = "%s : ULTRA COMBO !",
		[100] = "%s devient DIVIN !",
		[200] = "%s est MACHIAVÉLIQUE !",
	},
	-- Titre au-dessus du compteur, par palier de couleur (Controllers/Combo) : à partir de ce combo.
	ComboTitles = {
		[0] = "COMBO",
		[20] = "SUPER COMBO",
		[50] = "MÉGA COMBO",
		[80] = "ULTRA COMBO",
		[100] = "DIVIN",
		[200] = "MACHIAVÉLIQUE",
	},
	ComboBroken = "Combo brisé !",
	Rarity = { Common = "Commune", Rare = "Rare", Epic = "Épique", Legendary = "Légendaire" },
}
