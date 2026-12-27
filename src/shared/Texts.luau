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

	-- Salle d'attente
	NextRoundIn = "Départ dans %d s",
	WaitingForPlayers = "En attente de joueurs",

	-- Éliminés
	Eliminated = "Éliminé !",
	Spectating = "Tu regardes depuis la tribune",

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
	TravelFailed = "Le départ a raté, réessaie",

	-- Partie : bouton discret des éliminés et des spectateurs, retour au hub dans la file
	Replay = "Rejouer",
	Stay = "Rester", -- récap d'un éliminé : rester en tribune

	-- Vagues infinies de l'entraînement (Controllers/TrainingRecap, et bouton HUB de Controllers/Replay)
	Training = {
		Hub = "HUB",
		Wave = "VAGUE %d",
		Best = "Ton record ici : vague %d",
		NewRecord = "NOUVEAU RECORD !",
		XP = "+%s XP",
		Limit = "Limite d'XP du jour atteinte : reviens demain, ou joue pour le record",
		-- Arène libre
		Start = "S'ENTRAÎNER",
		Stop = "ARRÊTER",
		NewGear = "NOUVEL HALTÈRE",
		GearName = "%d. %s", -- numéro et nom de l'haltère
		GearKilos = "%s / %s KG", -- kilos levés pour remplir cet haltère
		Kilos = "+%s KG", -- à chaque levée
		FuryCount = "%d/%d", -- orbes touchés avant la furie
		-- Par arène ouverte (Config.Training.Free.Arenas) : un nom par palier de Free.Tiers, plus le premier.
		-- Modèles : assets/Training/<Theme>.rbxm.
		-- stylua: ignore
		Gear = {
			Sport = {
				"BOIS", "PIERRE", "FER ROUILLÉ", "FONTE", "ACIER", "CUIVRE", "BRONZE", "CHROME",
				"ARGENT", "OR", "MARBRE", "NÉON", "BONBON", "ÉMERAUDE", "SAPHIR", "AMÉTHYSTE",
				"RUBIS", "TOPAZE", "DIAMANT", "QUARTZ ROSE", "GIVRE", "GLACIER", "OCÉAN", "ABYSSES",
				"TOXIQUE", "RADIOACTIF", "BRAISE", "LAVE", "MAGMA", "VOLCAN", "FOUDRE", "TEMPÊTE",
				"OURAGAN", "PLASMA", "SAMOURAÏ", "FANTÔME", "SPECTRE", "MAUDIT", "DÉMON", "ENFER",
				"DRAGON", "DRAGON D'OR", "PHÉNIX", "TITAN", "ANGE", "DIVIN", "LUNE", "MARS",
				"SATURNE", "COMÈTE", "SOLEIL", "ÉCLIPSE", "SUPERNOVA", "NÉBULEUSE", "GALAXIE", "TROU NOIR",
				"TROU BLANC", "BIG BANG", "INFINI", "AURA SUPRÊME",
			},
			Forest = {
				"CRAIE", "GRÈS", "ARGILE", "SCHISTE", "GRANIT", "GRANIT ROSE", "ARDOISE", "BASALTE",
				"JASPE", "JADE", "MOUSSE TENDRE", "MOUSSE ÉPAISSE", "LICHEN", "FOUGÈRE", "BRUYÈRE", "AUTOMNE",
				"FEUILLES ROUGES", "PÉTALES", "ROSÉE", "GIVRE", "BOLETS", "GIROLLES", "AMANITES", "PIEDS BLEUS",
				"MORILLES", "CORAIL", "ENCRE", "FEU FOLLET", "CLAIR DE LUNE", "BRAISE", "RUNES DE CRAIE", "RUNES D'OCRE",
				"RUNES D'EAU", "RUNES DE SÈVE", "RUNES D'AMBRE", "RUNES DE SANG", "RUNES DE BRUME", "RUNES D'ORAGE", "RUNES DE NUIT", "RUNES ANCIENNES",
				"QUARTZ", "CITRINE", "AMBRE", "GRENAT", "QUARTZ ROSE", "AMÉTHYSTE", "SAPHIR", "TURQUOISE",
				"ÉMERAUDE", "OPALE", "MONT VERT", "MONT D'AUTOMNE", "MONT CERISIER", "MONT DES NEIGES", "MONT DES BRUMES", "ARBRE D'ORAGE",
				"ARBRE D'OR", "ARBRE DE MINUIT", "ARBRE DE L'AURORE", "CŒUR DE LA FORÊT",
			},
			Neon = {
				"ÉTEINT", "VEILLE", "CYAN", "MAGENTA", "ACIDE", "ULTRAVIOLET", "ÉLECTRIQUE", "SODIUM",
				"DOUBLE TUBE", "CHROME", "45 TOURS", "33 TOURS", "HOUSE", "TECHNO", "ACID", "TRANCE",
				"SYNTHWAVE", "HARDSTYLE", "DISQUE D'ARGENT", "DISQUE D'OR", "GRAPPE", "ESSAIM", "ALVÉOLES", "RUCHE DORÉE",
				"JUKE-BOX", "DINER", "ROCK", "MILKSHAKE", "BORNE", "PIXEL", "HIGH SCORE", "BOSS FINAL",
				"NOUILLES", "SUSHI", "THÉ AUX PERLES", "CANTINE DE MINUIT", "COUPÉ", "TAXI", "PATROUILLE", "PROTOTYPE",
				"RÉCLAME", "DERNIÈRE HEURE", "CROISIÈRE", "ZEPPELIN D'OR", "PAVILLON", "MAISON BLEUE", "MAISON DE PLAGE", "MAISON HANTÉE",
				"VILLA", "PAGODE", "PAGODE DE JADE", "PAGODE DE GLACE", "PAGODE CÉLESTE", "PAGODE D'OR", "RUELLE", "MARCHÉ DE NUIT",
				"PORT SPATIAL", "CENTRE D'AFFAIRES", "VILLE HAUTE", "PLANÈTE NÉON",
			},
			Gladiator = {
				"AMPHORE", "LYRE DE NÉRON", "BOUCLIER ET GLAIVES", "CASQUE DE GLADIATEUR",
				"TONNEAU DE VIN", "CUIRASSE DE CENTURION", "MOULIN À GRAIN", "COR DE GUERRE",
				"COFFRE AU BUTIN", "ANCRE DE GALÈRE", "TRÉPIED DE L'ORACLE", "MANNEQUIN D'ENTRAÎNEMENT",
				"TRÔNE DE CÉSAR", "ENSEIGNE DE LA LÉGION", "TABLE DU BANQUET", "TAMBOUR DES RAMEURS",
				"BALISTE", "CAGE AU LION", "STATUE DU CHAMPION", "CHARIOT DE BLÉ",
				"CATAPULTE", "TAUREAU DE BRONZE", "CHAR DE COURSE", "TENTE DU GÉNÉRAL",
				"TRIDENT DE NEPTUNE", "CADRAN SOLAIRE", "FOUR À PAIN", "ÉLÉPHANT DE GUERRE",
				"ROUE À EAU", "GRUE DES BÂTISSEURS", "PORTE DE L'ARÈNE", "BÉLIER DE SIÈGE",
				"OBÉLISQUE", "FONTAINE AUX DAUPHINS", "TOUR DE SIÈGE", "RHINOCÉROS DE L'ARÈNE",
				"PYRAMIDE DE CESTIUS", "TAVERNE ROMAINE", "GALÈRE DE COMBAT", "COLLINE DE VIGNES",
				"CHEVAL DE TROIE", "IMMEUBLE ROMAIN", "AQUEDUC", "COLONNE TRAJANE",
				"TEMPLE DE MARS", "PHARE D'ALEXANDRIE", "THÉÂTRE ANTIQUE", "ARC DE TRIOMPHE",
				"CAMP DE LA LÉGION", "THERMES", "COLOSSE DE NÉRON", "CIRCUS MAXIMUS",
				"PANTHÉON", "PORT D'OSTIE", "PALAIS DE CÉSAR", "FORUM ROMAIN",
				"JARDINS SUSPENDUS", "COLISÉE", "MONT OLYMPE", "ROME ÉTERNELLE",
			},
			Inferno = {
				"CHAUDRON DE SORCIÈRE", "BOULE DE CRISTAL", "GRIMOIRE INTERDIT", "ENCLUME DU DIABLE",
				"ŒUF DE DRAGON", "GRAMOPHONE HANTÉ", "SABLIER DU DESTIN", "BARBECUE DU DIABLE",
				"ÉPÉE MAUDITE", "CERCUEIL DU COMTE", "CANON À LAVE", "BALANCE DES ÂMES",
				"MIROIR MAUDIT", "CAGE AUX ÂMES", "PLANTE CARNIVORE", "TRÔNE DES ENFERS",
				"CRÂNE DE DRAGON", "MOTO D'ENFER", "CLOCHE MAUDITE", "LIT DU VAMPIRE",
				"FORGE INFERNALE", "SCORPION DE FEU", "FONTAINE DE LAVE", "NICHE DE CERBÈRE",
				"BARQUE DU PASSEUR", "ARAIGNÉE GÉANTE", "CORBILLARD", "GRAND ORGUE",
				"LABO DU SAVANT FOU", "MAIN DU DIABLE", "CHAMPIGNONS VÉNÉNEUX", "MONSTER TRUCK",
				"MAUSOLÉE", "ARBRE MAUDIT", "CARROUSEL HANTÉ", "TRAIN INFERNAL",
				"KRAKEN DES LAVES", "MOULIN HANTÉ", "CIMETIÈRE", "FOREUSE DES ABYSSES",
				"CERCLE DES SORCIÈRES", "PHARE DES NAUFRAGÉS", "CHAPITEAU MAUDIT", "BATEAU FANTÔME",
				"VER DES LAVES", "MANOIR HANTÉ", "PONT DU DIABLE", "PAGODE DES ONIS",
				"TOUR DE L'HORLOGE", "PORTE DES ENFERS", "DIRIGEABLE FANTÔME", "GRANDE ROUE INFERNALE",
				"USINE À LAVE", "TOUR DU NÉCROMANCIEN", "DRAGON D'OS", "CATHÉDRALE MAUDITE",
				"MINE DES DAMNÉS", "CHÂTEAU DU VAMPIRE", "VOLCAN", "L'ENFER ENTIER",
			},
		} :: { [string]: { string } },
		GearMax = "AU MAXIMUM !",
		Fury = "MODE FURIE !",
		Perfect = "PARFAIT !",
		Nice = "BIEN !",
		Streak = "PARFAIT x%d !",
		AdBonus = "+%d %%",
		AdWatch = "Regarde une pub pour remplir ton haltère",
		FreeLimit = "XP du jour au maximum : l'haltère continue !",
		Idle = "Toujours là ? Touche l'écran pour rester",
	},

	-- Tribune (issue #248)
	TribuneDraw = "Tirer ma balle",
	TribuneDrawTitle = "Tirage au sort",
	TribuneEffects = {
		Slow = "Une flaque collante qui ralentit",
		Ice = "Une plaque de glace qui fait glisser",
		Frag = "Éclate en 8 balles",
		Fire = "Un brasier qui enlève une vie",
	},
	TribuneThrow = "Lancer",
	TribuneHelp = "Maintiens, vise, lâche",
	TribuneWait = "Attends…",
	TribuneEmpty = "Plus de lancers : reviens à la prochaine arène",
	TribunePredict = "Qui va gagner ?",
	TribunePredicted = "Ton pronostic : %s",
	TribuneBalls = { Slow = "Ralentissement", Ice = "Glace", Frag = "Fragmentation", Fire = "Feu" },
	TribuneRarities = {
		Common = "COMMUNE",
		Rare = "RARE",
		Epic = "ÉPIQUE",
		Legendary = "LÉGENDAIRE",
		Mythic = "MYTHIQUE",
	},

	-- Fin de manche
	ArenaDefeated = "Arène vaincue !",
	Mogged = "MOGGED", -- fin de l'Inferno (Controllers/Mogged), en anglais comme les combos
	MoggedAura = "AURA", -- au-dessus des compteurs du joueur et du vampire
	LastSurvivor = "Dernier survivant !",
	RecapTitle = "Fin de la Coupe",
	RecapWave = "Vague atteinte : %d",
	RecapCoins = "Pièces gagnées : %d",
	-- Récap complet (partie : Controllers/Recap à l'élimination ou à la fin ; hub : HubRecap), Controllers/RunSummary
	RecapOver = "Ta Coupe est finie", -- titre à l'élimination (RecapTitle quand l'arène finale est vaincue)
	RecapTime = "Temps : %s", -- minutes:secondes
	RecapBestCombo = "Meilleur combo : x%d",
	RecapGrazes = "Esquives : %d",
	RecapFigures = "Figures : %d",
	RecapDashes = "Dashs : %d",
	RecapJumps = "Sauts : %d",
	RecapHits = "Touches reçues : %d",
	RecapCards = "Cartes bonus : %d",

	-- Hub : récap de la dernière Coupe au retour (#163, Controllers/HubRecap) et niveau (GAME.md, section 7)
	HubRecapTitle = "Ta dernière Coupe",
	HubRecapArena = "Arène atteinte : %s", -- nom de l'arène (ArenaNames)
	HubRecapScore = "Score : %d",
	HubRecapXP = "+%d XP",
	-- Barre d'XP du hub (Controllers/XPBar) : XP dans le niveau, puis XP pour le suivant.
	LevelXP = "%s / %s XP",
	LevelMax = "NIVEAU MAX",
	HubRecapLevelUp = "Niveau supérieur !",
	HubRecapNewRecord = "Nouveau record !",
	HubRecapNewArena = "Nouvelle arène débloquée !",
	PlayAgain = "PLAY AGAIN",
	Close = "Fermer",
	LeaderstatLevel = "Niveau", -- colonne du classement Roblox, à côté du pseudo

	-- Hub : boutique en pièces (#159, Controllers/Shop), en anglais. Noms des onglets et des raretés : ceux du catalogue.
	-- Style repris de la maquette Figma « Cosmic Store ».
	ShopTitle = "SHOP", -- bouton du hub, vendeur et titre de la fenêtre (« SHOP ! »)
	ShopAll = "ALL",
	ShopEmpty = "COMING SOON", -- onglet sans objet pour l'instant
	ShopDrag = "DRAG TO TURN", -- aperçu : glisser fait tourner le personnage
	ShopBuy = "BUY",
	ShopConfirm = "CONFIRM?", -- 2e appui sur BUY : l'achat part
	ShopNotEnough = "NOT ENOUGH COINS",
	ShopEquip = "EQUIP",
	ShopUnequip = "UNEQUIP",
	ShopStateBuy = "Buy",
	ShopStateOwned = "Owned",
	ShopStateEquipped = "Equipped",
	ShopCategories = {
		Trails = "TRAILS",
		Auras = "AURAS",
		Figures = "FIGURES",
		Counters = "COUNTERS",
		Emotes = "EMOTES",
	},
	ShopRarities = { Common = "COMMON", Rare = "RARE", Epic = "EPIC", Legendary = "LEGENDARY" },
	ShopDescriptions = {
		Trails = "A trail that follows every dash you make.",
		Auras = "An aura that surrounds your character, in the hub and in the arena.",
		Figures = "A new style for your figures.",
		Counters = "A new look for your combo counter.",
		Emotes = "An emote to show off in the hub and between rounds.",
	},
	-- Ouverture d'un coffre (#172, Controllers/ChestOpening)
	ChestTap = "TAP !",
	ChestMythic = "MYTHIC", -- le coffre au-dessus du légendaire (nom provisoire)
	ChestContinue = "TAP TO CONTINUE",

	-- Hub : classements mondiaux (#162, Controllers/Leaderboards), un titre par panneau (Systems/Leaderboards)
	LeaderboardTitles = { BestScore = "Meilleur score", Wins = "Victoires" },
	LeaderboardPeriods = { Week = "Cette semaine", All = "Tous les temps" },
	LeaderboardFree = "Place à prendre !", -- ligne sans joueur
	PodiumFree = "This could be you!", -- podium du hub : carte d'une place libre (Controllers/Podium)
	LeaderboardYou = "Toi : n°%d",
	LeaderboardNotRanked = "Pas encore dans le top %d",
	LeaderboardEmpty = "—", -- classement indisponible (Studio sans accès aux API)

	-- Sauvegarde (message affiché quand le serveur renvoie le joueur)
	DataLoadFailed = "Ta sauvegarde n'a pas pu être chargée. Reviens dans un instant !",

	-- Choix des bonus (GAME.md, section 5)
	BonusTitle = "Choisis un bonus (%d s)",
	BonusOwned = "Déjà pris : %d/%d",
	BonusFull = "Jokers pleins", -- carte joker (épique, légendaire) quand les deux cases sont prises
	BonusReplaceTitle = "%s : à la place de laquelle ? (%d s)", -- nom de la nouvelle carte, secondes
	BonusDiscard = "JETER LA NOUVELLE",

	-- Combos (GAME.md, section 4 « Les annonces »)
	ComboMultiplier = "x%d",
	ComboFigure = "FIGURE +%d !", -- remplace « COMBO » un instant après une esquive en figure
	-- Grand titre à l'écran quand on atteint ce combo (Controllers/Combo), dans la couleur du combo. En anglais, dans
	-- l'argot des titres de Gwendal (GAME.md : « on fire », « untouchable », « Aura Farmer »…). Noms choisis par Gwendal (#209).
	ComboStreaks = {
		[5] = "ON FIRE!",
		[10] = "UNTOUCHABLE!",
		[20] = "AURA FARMER!",
		[35] = "COOKING!",
		[50] = "MEGA COMBO!",
		[75] = "LEGENDARY!",
		[100] = "DIVINE!",
		[150] = "SUPERNOVA!",
		[200] = "LIMITLESS!",
		[250] = "HIGH VOLTAGE!",
		[300] = "MACHIAVELLIAN!",
		[350] = "AURA OVERLOAD!",
		[400] = "GOD MODE!",
		[450] = "ASCENDED!",
		[500] = "TRANSCENDENT!",
	},
	-- Titre au-dessus du compteur, par palier de couleur (Controllers/Combo) : à partir de ce combo.
	ComboTitles = {
		[0] = "COMBO",
		[20] = "SUPER COMBO",
		[50] = "MEGA COMBO",
		[80] = "ULTRA COMBO",
		[100] = "DIVINE",
		[150] = "SUPERNOVA",
		[200] = "LIMITLESS",
		[250] = "HIGH VOLTAGE",
		[300] = "MACHIAVELLIAN",
		[350] = "AURA OVERLOAD",
		[400] = "GOD MODE",
		[450] = "ASCENDED",
		[500] = "TRANSCENDENT",
	},
	ComboBroken = "Combo brisé !",
	TopCombos = "TOP COMBOS", -- classement en direct, à droite de l'écran (Controllers/TopCombos)
	TopCombosFirst = "TU ES N°1 !", -- à la place du titre quand je suis premier
	Rarity = { Common = "Commune", Rare = "Rare", Epic = "Épique", Legendary = "Légendaire" },

	-- Rappel des touches, à droite de l'écran (Controllers/ControlsHint), clavier et souris seulement.
	Controls = {
		Move = "Se déplacer",
		Jump = "Sauter",
		DoubleJump = "Double saut",
		Dash = "Dash",
		Figure = "Figure",
		Emote = "Emote",
		Shop = "Boutique",
		Menu = "Réglages",
		Stick = "Stick G",
		Cursor = "Curseur",
		Space = "ESPACE",
		Shift = "SHIFT",
		Click = "CLIC",
		MiddleClick = "CLIC MOLETTE",
		Ctrl = "CTRL",
		PadUp = "CROIX HAUT",
		PadDown = "CROIX BAS",
		PadLeft = "CROIX GAUCHE",
		PadRight = "CROIX DROITE",
	},
	-- Menu Réglages (Controllers/SettingsMenu)
	Settings = {
		Title = "RÉGLAGES",
		Tabs = { Controls = "CONTRÔLES", Display = "AFFICHAGE", Sound = "SON" },
		Mouse = "Sensibilité de la souris",
		Keyboard = "Clavier",
		Gamepad = "Manette",
		Actions = {
			Forward = "Avancer",
			Back = "Reculer",
			Left = "Aller à gauche",
			Right = "Aller à droite",
			Jump = "Sauter",
			Dash = "Dash",
			Figure = "Figure",
			Emote = "Emote",
			Interact = "Parler (boutique)",
			Menu = "Ouvrir les réglages",
		},
		Shows = {
			Controls = "Rappel des touches",
			Combo = "Compteur de combo",
			Coins = "Pièces (hub)",
		},
		CameraFx = "Effets de caméra",
		Volume = "Volume des effets",
		On = "OUI",
		Off = "NON",
		Press = "Appuie sur une touche ou un clic (Retour arrière : annuler)",
		PressPad = "Appuie sur un bouton (le même : annuler)",
		Forbidden = "Touche interdite",
		NoMove = "Déplacement et saut : touches de Roblox dans cette place",
		MoveButtons = "DÉPLACER MES BOUTONS",
		DragButtons = "Fais glisser tes boutons où tu veux",
		Done = "TERMINÉ",
		Reset = "PAR DÉFAUT",
	},
	Achievements = {
		Open = "SUCCÈS", -- bouton du hub
		Title = "MES SUCCÈS",
		Secret = "???",
		SecretDescription = "Trophée caché : réussis-le pour le découvrir",
		Locked = "PAS ENCORE OBTENU",
		Wear = "PORTER LE TITRE",
		Remove = "RETIRER LE TITRE",
	},

	-- Hub : fenêtre d'aide (Controllers/HelpMenu). icon : nom dans Controllers/HubButtons.
	Help = {
		Open = "AIDE", -- tuiles du hub
		Feedback = "TON AVIS",
		Title = "COMMENT JOUER ?",
		Tabs = { Rules = "RÈGLES", Keys = "TOUCHES", Bonuses = "BONUS", Combos = "COMBOS" },
		Ask = "Une idée ? Un bug ? Dis-nous tout !",
		Send = "DONNER MON AVIS",
		Rules = {
			{ icon = "Ball", name = "ESQUIVE LES BALLES", text = "Cours, saute et dashe pour ne pas être touché." },
			{ icon = "Heart", name = "TU AS 3 VIES", text = "À zéro, tu passes en tribune comme spectateur." },
			{ icon = "Cards", name = "CHOISIS UN BONUS", text = "Une carte parmi 3 entre deux vagues." },
			{ icon = "Flame", name = "FAIS MONTER TON COMBO", text = "Laisse passer les balles tout près de toi." },
			{ icon = "Achievements", name = "SOIS LE DERNIER DEBOUT", text = "Ou tiens jusqu'à la vague 25 !" },
		},
		Combos = {
			{
				icon = "Ball",
				name = "FRÔLE LES BALLES",
				text = "Une balle passe tout près sans te toucher : ton combo monte.",
			},
			{
				icon = "Keys",
				name = "SAUTE ET DASHE",
				text = "En plein saut ou en dash, tu frôles les balles de plus loin.",
			},
			{
				icon = "Star",
				name = "FAIS DES FIGURES",
				text = "Une balle frôlée en pleine figure rapporte 1 point de plus.",
			},
			{
				icon = "Achievements",
				name = "MONTE DE NIVEAU",
				text = "+1 point par esquive tous les 100 niveaux, jusqu'à +5.",
			},
			{
				icon = "Heart",
				name = "NE LE PERDS PAS",
				text = "Touché, ou 8 secondes sans rien frôler : retour à zéro.",
			},
		},
		BonusTitle = "UNE CARTE PARMI 3",
		BonusText = "Entre deux vagues. Tes bonus restent jusqu'à la fin de la Coupe.",
		Touch = { -- téléphone : les boutons à l'écran
			{ "JOYSTICK", "Se déplacer" },
			{ "BOUTON SAUT", "Sauter" },
			{ "BOUTON SAUT ×2", "Double saut" },
			{ "BOUTON DASH", "Dash" },
			{ "BOUTON FIGURE", "Figure" },
		},
	},

	-- Hub : carte du joueur (Controllers/Profile)
	Profile = {
		Open = "MA CARTE", -- bouton du hub
		Tabs = { Card = "CARTE", Stats = "STATS", Wardrobe = "VESTIAIRE" },
		Titles = { Card = "MA CARTE", Stats = "MES STATS", Wardrobe = "MON VESTIAIRE" },
		Badges = "SUCCÈS",
		Ranks = "TITRES",
		Borders = { CardBorder = "CADRE", BarBorder = "BARRE XP", AvatarBorder = "AVATAR" },
		BorderHints = {
			CardBorder = "Choisis le cadre de ta carte parmi ceux que tu as débloqués",
			BarBorder = "Choisis l'ornement de ta barre d'XP parmi ceux que tu as débloqués",
			AvatarBorder = "Choisis la bordure de ton portrait : tu la vois à côté de tes cœurs en partie",
		},
		BorderAuto = "MON NIVEAU", -- la bordure change toute seule avec le niveau
		BadgesHint = "Choisis 3 succès : tout le monde les voit si tu montes sur le podium du hub !",
		TitlesHint = "Porte un titre sous ton pseudo",
		NoBadges = "Joue une Coupe pour gagner tes premiers succès !",
		NoTitle = "SANS TITRE",
		Level = "NIV. %d",
		-- Hexagone : 4 pointes montent avec le niveau, 2 avec les records
		Axes = {
			Speed = "VITESSE",
			Jump = "SAUT",
			Dash = "DASH",
			Luck = "CHANCE",
			Combo = "COMBO",
			Survival = "SURVIE",
		},
		Boost = "+%s %%",
		ComboBoost = "x%s  +%d/%d", -- meilleur combo, puis points en plus par esquive (un tous les 100 niveaux)
		WaveShort = "Vague %d",
		HexHint = "Monte de niveau pour l'agrandir : +%d %% au niveau %d",
		Stats = {
			Cups = "Coupes jouées",
			Wins = "Victoires",
			WinRate = "Taux de victoire",
			BestScore = "Meilleur score",
			WorldRank = "Rang mondial",
			BestWave = "Meilleure vague",
			BestCombo = "Meilleur combo",
			BestStreak = "Victoires d'affilée",
			NoHitWave = "Vague max sans être touché",
			Grazes = "Balles esquivées",
			Figures = "Figures réussies",
			Dashes = "Dashs",
			Jumps = "Sauts",
			RollingJumps = "Balles roulantes sautées",
			Cards = "Cartes bonus prises",
			LegendaryCards = "Cartes légendaires",
			Phoenix = "Renaissances du Phénix",
			Hits = "Touches reçues",
			TribuneHits = "Joueurs gênés en tribune",
			Predictions = "Pronostics justes",
			Time = "Temps de jeu",
			Achievements = "Succès obtenus",
			Owned = "Cosmétiques",
			XP = "XP totale",
		},
		-- Vestiaire
		Equipped = "ÉQUIPÉ",
		Nothing = "RIEN D'ÉQUIPÉ",
		Empty = "Tu n'as encore rien ici.",
		GoShop = "VOIR LE SHOP",
	},

	-- Hub : passe de saison et défis du jour (Controllers/PassMenu et DailyTab)
	Pass = {
		Open = "PASS",
		Title = "PASS DE SAISON",
		Season = "SAISON %d",
		Tabs = { Track = "PASS", Daily = "DÉFIS" },
		DaysLeft = "Fin dans %d j",
		HoursLeft = "Fin dans %d h",
		Ended = "Saison terminée",
		Tier = "PALIER %d",
		Stars = "%d / %d", -- étoiles dans le palier, puis étoiles du palier entier
		Max = "PASS TERMINÉ !",
		Free = "GRATUIT",
		Gold = "OR",
		GoldPass = "PASS OR",
		GoldOwned = "PASS OR ACTIF",
		Confirm = "CONFIRMER ?", -- 2e appui : l'achat part
		NotEnough = "PAS ASSEZ DE PIÈCES",
		Claim = "PRENDRE",
		ClaimAll = "TOUT PRENDRE (%d)",
	},
	Daily = {
		Title = "DÉFIS DU JOUR",
		Reset = "Nouveaux défis dans %d h %02d",
		Difficulties = { Easy = "FACILE", Medium = "MOYEN", Hard = "DIFFICILE" },
		XP = "+%d XP",
		Claim = "RÉCUPÉRER",
		Running = "EN COURS",
		Done = "RÉCUPÉRÉ",
		Hint = "Chaque vague survécue donne aussi %d étoile pour ton pass !",
	},

	-- Hub : onglet ARÈNES du menu Succès et carte des portails (#224), Controllers/Arenas et Controllers/PortalCard
	Arenas = {
		Tab = "ARÈNES",
		Title = "MES ARÈNES",
		Unknown = "???", -- arène jamais atteinte
		Where = "VAGUE %d EN COUPE", -- arène fermée, dans le menu
		Reach = "Atteins la vague %d en Coupe", -- arène fermée, devant son portail
		Rate = "+%d XP/min",
		RateUnknown = "+00 XP/min", -- tant que Config.Training vaut 0
		Play = "EN JEU",
		Afk = "AFK",
		Rule = "Plus l'arène est loin, plus elle rapporte !",
		Level = "NIV. %d",
		XP = "%d / %d XP", -- XP gagnée dans ce niveau, puis XP du niveau entier
		Max = "NIVEAU MAX",
		Train = "Entraîne-toi et gagne de l'XP", -- arène ouverte, devant son portail
		Closed = "FERMÉE",
		Endless = "VAGUES INFINIES",
		Free = "ARÈNE LIBRE",
		FreeSoon = "ARÈNE LIBRE\nBIENTÔT",
		Leaving = "DÉPART…",
		Failed = "Départ raté, réessaie",
		Top = "TOP VAGUES", -- classement des vagues infinies (Controllers/WaveBoard)
		TopRank = "TOI : N°%d · VAGUE %d",
		TopBest = "TON RECORD : VAGUE %d",
		TopOut = "VAGUE %d · HORS DU TOP %d",
		TopNone = "JOUE POUR ENTRER AU TOP !",
	},
}
