--!strict
-- Textes affichés du jeu, rangés par clé, en anglais : la langue source de la traduction (#320, Util/Localization).
-- Succès, cartes bonus et défis du jour : Shared/Achievements, BonusData et Daily.
-- Les textes avec %d attendent un nombre entier : string.format(Texts.Wave, 3) donne « Wave 3 ».
return {
	-- Début de manche (GAME.md, section 4)
	Ready = "Ready…",
	Go = "Go!",

	-- Vagues et pauses
	Wave = "Wave %d",
	Joker = "JOKER", -- case vide d'une carte joker
	ScoreTag = "SCORE", -- en haut de l'écran, sous la vague
	WaveTag = "WAVE", -- en haut de l'écran, à côté du numéro
	ThousandsSeparator = ",", -- 12,500 : un seul caractère, sans accent
	DecimalSeparator = ".", -- 4.9 : un seul caractère
	TitleMark = "!", -- après le titre des fenêtres

	-- Salle d'attente
	NextRoundIn = "Starting in %d s",
	WaitingForPlayers = "Waiting for players",

	-- Éliminés
	Eliminated = "Eliminated!",
	Spectating = "You're watching from the stands",

	-- Seconde chance au dernier cœur perdu (Controllers/ReviveOffer). Body attend le numéro de la vague.
	Revive = {
		Title = "SECOND CHANCE",
		Body = "Get back up with 1 heart in wave %d",
		Buy = "REVIVE",
		Waiting = "One moment…",
		Refuse = "No thanks",
		Once = "Once per Cup",
	},

	-- Changement d'arène (issue #72) : nom affiché en grand à la découverte, par Theme (Config.Arena.Order)
	ArenaNames = {
		Sport = "The Stadium",
		Forest = "Enchanted Forest",
		Neon = "Neon City",
		Gladiator = "The Colosseum",
		Inferno = "Inferno",
	},

	-- Hub : file d'attente (#130)
	QueueStartsIn = "Starting in %d s",
	QueueLeave = "Leave",
	TravelFailed = "Couldn't start, try again",
	-- Entrée dans le portail, panneau de recherche et départ (Controllers/QueuePortal et QueuePanel)
	Queue = {
		Enter = "THE CUP AWAITS!",
		Searching = "FINDING PLAYERS",
		Ready = "GET READY!", -- 3 dernières secondes
		Go = "LET'S GO!",
		First = "First stop: %s", -- nom de l'arène (ArenaNames)
		Goal = "YOUR NEXT GOAL",
		Card = "BONUS CARD",
		Challenge = "DAILY CHALLENGE",
		Tip = "TIP",
		Champion = "CHAMPION OF THE WEEK",
	},

	-- Partie : bouton discret des éliminés et des spectateurs, retour au hub dans la file
	Replay = "Play again",
	Stay = "Stay", -- récap d'un éliminé : rester en tribune

	-- Vagues infinies de l'entraînement (Controllers/TrainingRecap). Hub : le bouton HUB de Controllers/Replay
	Training = {
		Hub = "HUB",
		Wave = "WAVE %d",
		Best = "Your best here: wave %d",
		NewRecord = "NEW RECORD!",
		XP = "+%s XP",
		Limit = "Daily XP limit reached: come back tomorrow, or play for the record",
		-- Arène libre
		NewGear = "UNLOCKED!",
		GearName = "%d. %s", -- numéro et nom de l'haltère
		Weights = { "%s KG", "%s T", "%sM T", "%sB T" }, -- kilos, tonnes, millions et milliards de tonnes
		FuryCount = "%d/%d", -- orbes touchés avant la furie
		-- Par arène ouverte (Config.Training.Free.Arenas) : un nom par palier de Free.Tiers, plus le premier.
		-- Modèles : assets/Training/<Theme>.rbxm.
		-- stylua: ignore
		Gear = {
			Sport = {
				"WOOD", "STONE", "RUSTY IRON", "CAST IRON", "STEEL", "COPPER", "BRONZE", "CHROME",
				"SILVER", "GOLD", "MARBLE", "NEON", "CANDY", "EMERALD", "SAPPHIRE", "AMETHYST",
				"RUBY", "TOPAZ", "DIAMOND", "ROSE QUARTZ", "FROST", "GLACIER", "OCEAN", "ABYSS",
				"TOXIC", "RADIOACTIVE", "EMBER", "LAVA", "MAGMA", "VOLCANO", "LIGHTNING", "STORM",
				"HURRICANE", "PLASMA", "SAMURAI", "GHOST", "SPECTER", "CURSED", "DEMON", "INFERNO",
				"DRAGON", "GOLDEN DRAGON", "PHOENIX", "TITAN", "ANGEL", "DIVINE", "MOON", "MARS",
				"SATURN", "COMET", "SUN", "ECLIPSE", "SUPERNOVA", "NEBULA", "GALAXY", "BLACK HOLE",
				"WHITE HOLE", "BIG BANG", "INFINITY", "SUPREME AURA",
			},
			Forest = {
				"ACORN", "PINE CONE", "GLOWING MUSHROOMS", "SNAIL",
				"NEST", "FAIRY LANTERN", "PUMPKIN", "LOG AND AXE",
				"BEEHIVE", "CARVED STONE", "HORNED OWL", "MUSHROOM BASKET",
				"ARCHER'S QUIVER", "SWORD IN THE STONE", "WOODLAND HARP", "HEDGEHOG",
				"SHAMAN'S DRUM", "FOX", "LOG CART", "WISHING WELL",
				"BARK CANOE", "MUSHROOM ROCK", "STUMP HOUSE", "WILD BOAR",
				"DOLMEN", "CARAVAN", "THORNY ROSE", "BEAR",
				"THRONE OF ROOTS", "MUSHROOM HOUSE", "PUMPKIN CARRIAGE", "RUNE ROCK",
				"MOSSY BRIDGE", "GREAT STAG", "WATER MILL", "ELVEN GREENHOUSE",
				"HOT-AIR BALLOON", "WEEPING WILLOW", "TREEHOUSE", "FAIRY PORTAL",
				"HILLSIDE BURROW", "CRYSTAL ROCK", "STONE CIRCLE", "HOWLING WOLF",
				"WATCHTOWER", "OBSERVATORY", "FORGOTTEN TEMPLE", "GIANT CHERRY TREE",
				"GREAT WATERFALL", "MOSS DRAGON", "TREETOP VILLAGE", "GREEN MOUNTAIN",
				"ELVEN PALACE", "FOREST GALLEON", "WORLD TURTLE", "CASTLE OF ROOTS",
				"SKY WHALE", "ELVEN CITY", "WORLD TREE", "HEART OF THE FOREST",
			},
			Neon = {
				"KETTLEBELL", "RACING WHEEL", "TOXIC BARREL", "MECHA FIST",
				"IMPULSE HAMMER", "JETPACK", "SCARAB", "COBRA",
				"SCORPION", "V8 ENGINE", "BOOMBOX", "VINYL RECORDS",
				"BIKER HELMET", "KATANAS", "ROBO-DOG", "SYNTHESIZERS",
				"RETRO TV", "DRUM KIT", "HONEYCOMB", "VENDING MACHINE",
				"JUKEBOX", "PINBALL MACHINE", "ARCADE CABINET", "TRAFFIC LIGHT",
				"CLAW MACHINE", "PHONE BOOTH", "DRONE", "PALM TREE",
				"MOTORCYCLE", "GRAND PIANO", "NOODLE STAND", "FOOD TRUCK",
				"MILKSHAKE", "FLYING TAXI", "HELICOPTER", "HOLOGRAM SHARK",
				"SKY TRAIN", "CHARGING STATION", "AIRSHIP", "LUCKY CAT",
				"DINER", "MOVIE THEATER", "HOUSE", "BOWLING ALLEY",
				"MECHA", "FERRIS WHEEL", "RADIO TOWER", "PAGODA",
				"ROLLER COASTER", "CONCERT STAGE", "NEON DRAGON", "STARFIGHTER",
				"SKYSCRAPER", "ROCKET", "DOMED CITY", "MEGAPYRAMID",
				"SHIP CITY", "SPACE STATION", "UPPER CITY", "NEON PLANET",
			},
			Gladiator = {
				"AMPHORA", "NERO'S LYRE", "SHIELD AND SWORDS", "GLADIATOR HELMET",
				"OLIVE OIL BARREL", "CENTURION ARMOR", "GRAIN MILL", "WAR HORN",
				"LOOT CHEST", "GALLEY ANCHOR", "ORACLE'S TRIPOD", "TRAINING DUMMY",
				"CAESAR'S THRONE", "LEGION STANDARD", "BANQUET TABLE", "ROWERS' DRUM",
				"BALLISTA", "LION CAGE", "CHAMPION STATUE", "WHEAT CART",
				"CATAPULT", "BRONZE BULL", "RACING CHARIOT", "GENERAL'S TENT",
				"NEPTUNE'S TRIDENT", "SUNDIAL", "BREAD OVEN", "WAR ELEPHANT",
				"WATER WHEEL", "BUILDERS' CRANE", "ARENA GATE", "BATTERING RAM",
				"OBELISK", "DOLPHIN FOUNTAIN", "SIEGE TOWER", "ARENA RHINO",
				"PYRAMID OF CESTIUS", "ROMAN MARKET", "WAR GALLEY", "GRAPE HILL",
				"TROJAN HORSE", "ROMAN APARTMENTS", "AQUEDUCT", "TRAJAN'S COLUMN",
				"TEMPLE OF MARS", "LIGHTHOUSE OF ALEXANDRIA", "ANCIENT THEATER", "TRIUMPHAL ARCH",
				"LEGION CAMP", "ROMAN BATHS", "COLOSSUS OF NERO", "CIRCUS MAXIMUS",
				"PANTHEON", "PORT OF OSTIA", "CAESAR'S PALACE", "ROMAN FORUM",
				"HANGING GARDENS", "COLOSSEUM", "MOUNT OLYMPUS", "ETERNAL ROME",
			},
			Inferno = {
				"WITCH'S CAULDRON", "CRYSTAL BALL", "FORBIDDEN GRIMOIRE", "DEVIL'S ANVIL",
				"DRAGON EGG", "HAUNTED GRAMOPHONE", "HOURGLASS OF FATE", "DEVIL'S BARBECUE",
				"CURSED SWORD", "COUNT'S COFFIN", "LAVA CANNON", "SCALES OF SOULS",
				"CURSED MIRROR", "SOUL CAGE", "MAN-EATING PLANT", "UNDERWORLD THRONE",
				"DRAGON SKULL", "INFERNO BIKE", "CURSED BELL", "VAMPIRE'S BED",
				"INFERNAL FORGE", "FIRE SCORPION", "LAVA FOUNTAIN", "CERBERUS' KENNEL",
				"FERRYMAN'S BOAT", "GIANT SPIDER", "HEARSE", "GRAND ORGAN",
				"MAD SCIENTIST'S LAB", "DEVIL'S HAND", "POISON MUSHROOMS", "MONSTER TRUCK",
				"MAUSOLEUM", "CURSED TREE", "HAUNTED CAROUSEL", "INFERNAL TRAIN",
				"LAVA KRAKEN", "HAUNTED WINDMILL", "GRAVEYARD", "ABYSS DRILL",
				"WITCHES' CIRCLE", "SHIPWRECK LIGHTHOUSE", "CURSED CIRCUS", "GHOST SHIP",
				"LAVA WORM", "HAUNTED MANOR", "DEVIL'S BRIDGE", "ONI PAGODA",
				"CLOCK TOWER", "UNDERWORLD GATE", "GHOST AIRSHIP", "INFERNAL FERRIS WHEEL",
				"LAVA FACTORY", "NECROMANCER'S TOWER", "BONE DRAGON", "CURSED CATHEDRAL",
				"CURSED MINE", "VAMPIRE'S CASTLE", "VOLCANO", "THE WHOLE UNDERWORLD",
			},
		} :: { [string]: { string } },
		GearMax = "MAXED OUT!",
		Fury = "FURY MODE!",
		Perfect = "PERFECT!",
		Nice = "NICE!",
		Streak = "PERFECT x%d!",
		AdBonus = "+%d%%",
		AdWatch = "Watch an ad to train faster",
		FreeLimit = "Daily XP maxed out: keep lifting!",
		Idle = "Still there? Tap the screen to stay",
	},

	-- Tribune (issue #248)
	TribuneDraw = "Get my ball",
	TribuneDrawTitle = "Lucky draw",
	TribuneEffects = {
		Slow = "A sticky puddle that slows players down",
		Ice = "A sheet of ice that makes players slip",
		Frag = "Bursts into 8 balls",
		Fire = "A blaze that takes one life",
	},
	TribuneThrow = "Throw",
	TribuneHelp = "Hold, aim, release",
	TribuneHint = "Throw balls from the stands!", -- récap d'un éliminé, au-dessus de « Stay »
	TribuneWait = "Wait…",
	TribuneEmpty = "No throws left: more in the next arena",
	TribunePredict = "Who will win?",
	TribunePredicted = "Your pick: %s",
	TribuneBalls = { Slow = "Sticky", Ice = "Ice", Frag = "Frag", Fire = "Fire" },
	TribuneRarities = {
		Common = "COMMON",
		Rare = "RARE",
		Epic = "EPIC",
		Legendary = "LEGENDARY",
		Mythic = "MYTHIC",
	},

	-- Fin de manche
	ArenaDefeated = "Arena defeated!",
	Mogged = "MOGGED", -- fin de l'Inferno (Controllers/Mogged), en anglais comme les combos
	MoggedAura = "AURA", -- au-dessus des compteurs du joueur et du vampire
	LastSurvivor = "Last one standing!",
	RecapTitle = "Cup complete!",
	RecapTiers = { "BRONZE", "SILVER", "GOLD", "AURA", "MYTHIC" }, -- pastille d'une ligne (Util/RecapTiers)
	RecapWave = "Wave reached: %d",
	RecapCoins = "Coins earned: %d",
	-- Récap complet (partie : Controllers/Recap à l'élimination ou à la fin ; hub : HubRecap), Controllers/RunSummary
	RecapOver = "Your Cup is over", -- titre à l'élimination (RecapTitle quand l'arène finale est vaincue)
	RecapTime = "Time: %s", -- minutes:secondes
	RecapBestCombo = "Best combo: x%d",
	RecapGrazes = "Dodges: %d",
	RecapFigures = "Tricks: %d",
	RecapDashes = "Dashes: %d",
	RecapJumps = "Jumps: %d",
	RecapHits = "Hits taken: %d",
	RecapCards = "Bonus cards: %d",

	-- Hub : récap de la dernière Coupe au retour (#163, Controllers/HubRecap) et niveau (GAME.md, section 7)
	HubRecapTitle = "Your last Cup",
	HubRecapArena = "Arena reached: %s", -- nom de l'arène (ArenaNames)
	HubRecapScore = "Score: %d",
	HubRecapXP = "+%d XP",
	-- Barre d'XP du hub (Controllers/XPBar) : XP dans le niveau, puis XP pour le suivant.
	LevelXP = "%s / %s XP",
	LevelMax = "MAX LEVEL",
	HubRecapLevelUp = "Level up!",
	HubRecapNewRecord = "New record!",
	HubRecapNewArena = "New arena unlocked!",
	PlayAgain = "PLAY AGAIN",
	Close = "Close",
	LeaderstatLevel = "Level", -- colonne du classement Roblox, à côté du pseudo

	-- Hub : boutique en pièces (#159, Controllers/Shop), en anglais. Noms des onglets et des raretés : ceux du catalogue.
	-- Style repris de la maquette Figma « Cosmic Store ».
	ShopTitle = "SHOP", -- bouton du hub, vendeur et titre de la fenêtre (« SHOP ! »)
	ShopAll = "ALL",
	ShopEmpty = "COMING SOON", -- onglet sans objet pour l'instant
	ShopDrag = "DRAG TO TURN", -- aperçu : glisser fait tourner le personnage
	StageView = "FULL VIEW", -- aperçu : cache le menu et montre l'objet en plein écran
	StageBack = "BACK",
	ShopBuy = "BUY",
	ShopConfirm = "CONFIRM?", -- 2e appui sur BUY : l'achat part
	ShopNotEnough = "NOT ENOUGH COINS",
	ShopEquip = "EQUIP",
	ShopUnequip = "UNEQUIP",
	ShopStateOwned = "Owned",
	ShopStateEquipped = "Equipped",
	ShopCategories = {
		Trails = "TRAILS",
		Auras = "AURAS",
		Figures = "TRICKS",
		Emotes = "EMOTES",
		Chests = "CHESTS", -- coffres (#172)
		Offers = "OFFERS", -- offres en Robux, dernier onglet
	},
	ShopRarities = { Common = "COMMON", Rare = "RARE", Epic = "EPIC", Legendary = "LEGENDARY", Mythic = "MYTHIC" },
	-- Onglet des coffres (#172) et rubrique des chances, obligatoire avant tout achat au hasard (règles Roblox).
	ShopChests = {
		CommonChest = "Common Chest",
		RareChest = "Rare Chest",
		EpicChest = "Epic Chest",
		LegendaryChest = "Legendary Chest",
	},
	ShopOdds = "DROP RATES",
	ShopOddsDetails = "DETAILS", -- la chance de chaque objet
	ShopOddsBack = "BACK",
	ShopOddsEach = "Each item: %s%%",
	ShopOddsRefund = "You own them all: %d coins back", -- tout possédé dans cette rareté
	ShopOddsPity = "Chest no. %d in a row without a legendary or mythic is guaranteed:",
	ShopOddsStreak = "Guaranteed legendary or mythic: %d/%d", -- coffres violets d'affilée sans gros lot, sur le coffre garanti
	ShopChestLimit = "COME BACK TOMORROW", -- limite de coffres du jour atteinte
	ShopOddsRounded = "Rates are rounded: the total may not be exactly 100%.",
	ShopDescriptions = {
		Trails = "A trail that follows every dash you make.",
		Auras = "An aura that surrounds your character, in the hub and in the arena.",
		Figures = "A new style for your tricks.",
		Emotes = "An emote to show off anywhere, even in the middle of a round.",
	},
	-- Ouverture d'un coffre (#172, Controllers/ChestOpening)
	ChestTap = "TAP!",
	SkyChestOpen = "OPEN", -- coffre au sommet du parcours du ciel
	SkyChestClimb = "Climb the whole path first", -- refus du serveur
	ChestRefund = "+%d COINS", -- il avait déjà tout de cette rareté
	ChestMythicFound = "%s found a mythic item: %s!", -- à tout le serveur (pseudo, objet)
	ChestContinue = "TAP TO CONTINUE",

	-- Offres en Robux (Shared/Robux) ; un objet vendu seul garde les textes du catalogue.
	ShopGetCoins = "GET COINS", -- pas assez de pièces : ouvre la petite fenêtre des paquets
	-- Petite fenêtre « pas assez de pièces » (Controllers/CoinOffer). %s : un nombre de pièces.
	CoinOffer = {
		Need = "YOU NEED %s MORE COINS",
		Still = "With the biggest pack, you will still need %s coins.", -- aucun paquet ne suffit
		Note = "You only get coins here. You then buy your item yourself.",
		Done = "YOU HAVE ENOUGH COINS!", -- pièces reçues, juste avant que la fenêtre se ferme
		EmoteSlot = "EMOTE SLOT", -- ce que le joueur veut acheter, quand ce n'est pas un objet
	},
	ShopOffers = {
		Welcome = {
			Name = "Welcome Pack",
			Text = "Frost Aura and 5,000 coins. Only during your first 7 days!",
		},
		EpicPack = {
			Name = "Epic Trio",
			Text = "Three epic auras: Nine Tails, Raven Moon and Timekeeper.",
		},
		CoinPass = {
			Name = "Coins x2",
			Text = "Doubles the coins you earn in the Cup, forever. With your bonus cards, x2.5 at most.",
		},
		Coins1000 = {
			Name = "1,000 coins",
			Text = "Coins to spend in the shop.",
		},
		Coins5000 = {
			Name = "5,000 coins",
			Text = "Coins to spend in the shop.",
		},
		Coins15000 = {
			Name = "15,000 coins",
			Text = "Coins to spend in the shop.",
		},
	},

	-- Hub : classements mondiaux (#162, Controllers/Leaderboards), un titre par panneau (Systems/Leaderboards)
	LeaderboardTitles = { BestScore = "Best score", Wins = "Wins" },
	LeaderboardPeriods = { Week = "This week", All = "All time" },
	LeaderboardFree = "Up for grabs!", -- ligne sans joueur
	PodiumTitle = "Top 3 this week", -- podium du hub : titre au-dessus du n°1, affiché en majuscules
	PodiumFree = "This could be you!", -- podium du hub : carte d'une place libre (Controllers/Podium)
	LeaderboardYou = "You: #%d",
	LeaderboardNotRanked = "Not in the top %d yet",
	LeaderboardEmpty = "—", -- classement indisponible (Studio sans accès aux API)

	-- Sauvegarde (message affiché quand le serveur renvoie le joueur)
	DataLoadFailed = "Your save couldn't be loaded. Please rejoin in a moment!",

	-- Choix des bonus (GAME.md, section 5)
	BonusTitle = "Pick a bonus (%d s)",
	BonusOwned = "Owned: %d/%d",
	BonusFull = "Jokers full", -- carte joker (épique, légendaire) quand les deux cases sont prises
	BonusReplaceTitle = "%s: replace which card? (%d s)", -- nom de la nouvelle carte, secondes
	BonusSkip = "SKIP", -- ne prendre aucune des 3 cartes
	BonusDiscard = "DISCARD NEW CARD",

	-- Combos (GAME.md, section 4 « Les annonces »)
	ComboMultiplier = "x%d",
	ComboFigure = "TRICK +%d!", -- remplace « COMBO » un instant après une esquive en figure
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
	ComboBroken = "Combo broken!",
	TopCombos = "TOP COMBOS", -- classement en direct, à droite de l'écran (Controllers/TopCombos)
	TopCombosFirst = "YOU'RE #1!", -- à la place du titre quand je suis premier
	Rarity = { Common = "Common", Rare = "Rare", Epic = "Epic", Legendary = "Legendary" },

	-- Rappel des touches, à droite de l'écran (Controllers/ControlsHint), clavier et souris seulement.
	Controls = {
		Move = "Move",
		Jump = "Jump",
		DoubleJump = "Double jump",
		Dash = "Dash",
		Figure = "Trick",
		Emote = "Emote",
		Shop = "Shop",
		Menu = "Settings",
		Stick = "L Stick",
		Cursor = "Cursor",
		Space = "SPACE",
		Shift = "SHIFT",
		Click = "CLICK",
		RightClick = "R-CLICK",
		MiddleClick = "MIDDLE CLICK",
		Ctrl = "CTRL",
		PadUp = "D-PAD UP",
		PadDown = "D-PAD DOWN",
		PadLeft = "D-PAD LEFT",
		PadRight = "D-PAD RIGHT",
	},
	-- Menu Réglages (Controllers/SettingsMenu)
	Settings = {
		Title = "SETTINGS",
		Tabs = { Controls = "CONTROLS", Display = "DISPLAY", Sound = "SOUND" },
		Mouse = "Mouse sensitivity",
		Keyboard = "Keyboard",
		Gamepad = "Gamepad",
		Actions = {
			Forward = "Forward",
			Back = "Back",
			Left = "Left",
			Right = "Right",
			Jump = "Jump",
			Dash = "Dash",
			Figure = "Trick",
			Emote = "Emote",
			Interact = "Talk (shop)",
			Menu = "Open settings",
		},
		Shows = {
			Controls = "Key hints",
			Combo = "Combo counter",
			Coins = "Coins (hub)",
		},
		Effects = "Effects", -- particules, lumières (Controllers/Quality)
		EffectsModes = { auto = "AUTO", high = "HIGH", low = "LOW" },
		CameraFx = "Camera effects",
		Volume = "Master volume",
		MixGroups = { -- onglet SON, Shared/Util/Settings.mixes
			Mood = "MOOD",
			Match = "IN THE ARENA",
			Hub = "HUB AND TRAINING",
		},
		Mixes = {
			Music = "Music",
			Ambience = "Place sounds",
			Character = "Character",
			Combo = "Combos",
			Balls = "Cannons and balls",
			Hits = "Hits taken",
			Rounds = "Countdown and waves",
			Cards = "Bonus cards",
			Tribune = "Stands",
			Scenes = "Black hole and finale",
			Menus = "Menus",
			Chests = "Chests",
			Training = "Training",
		},
		On = "ON",
		Off = "OFF",
		Press = "Press a key or click (Backspace: cancel)",
		PressPad = "Press a button (same one: cancel)",
		Forbidden = "Key not allowed",
		NoMove = "Move and jump use the default Roblox keys here",
		MoveButtons = "ADJUST MY BUTTONS",
		DragButtons = "Drag your buttons. Use - and + to resize",
		Done = "DONE",
		Reset = "RESET",
		Language = "Language",
		LanguageAuto = "AUTO", -- langue du compte Roblox ; les autres sont écrites dans leur langue (Util/Settings)
		LanguageNote = "The game restarts in the language you pick", -- au hub
		LanguageNoteMatch = "The language changes when you're back in the hub", -- en partie
	},
	Achievements = {
		Open = "TROPHIES", -- bouton du hub
		Title = "MY TROPHIES",
		Secret = "???",
		SecretDescription = "Hidden trophy: unlock it to find out",
		Locked = "NOT UNLOCKED YET",
		Unlocked = "TROPHY UNLOCKED!", -- bandeau quand un succès tombe
		New = "NEW!", -- pas encore regardé
		Wear = "WEAR TITLE",
		Remove = "REMOVE TITLE",
		Tiers = { Bronze = "BRONZE", Silver = "SILVER", Gold = "GOLD", Aura = "LEGENDARY", Hidden = "HIDDEN" },
	},

	-- Hub : fenêtre d'aide (Controllers/HelpMenu). icon : nom dans Controllers/HubButtons.
	Help = {
		Open = "HELP", -- tuiles du hub
		Feedback = "FEEDBACK",
		Title = "HOW TO PLAY",
		Tabs = { Rules = "RULES", Keys = "KEYS", Bonuses = "BONUSES", Combos = "COMBOS" },
		Ask = "Got an idea? Found a bug? Tell us!",
		Send = "SEND FEEDBACK",
		Rules = {
			{ icon = "Ball", name = "DODGE THE BALLS", text = "Run, jump and dash so you don't get hit." },
			{ icon = "Heart", name = "YOU HAVE 3 LIVES", text = "At zero, you watch from the stands." },
			{ icon = "Cards", name = "PICK A BONUS", text = "One card out of 3 between waves." },
			{ icon = "Flame", name = "BUILD YOUR COMBO", text = "Let the balls fly right past you." },
			{ icon = "Achievements", name = "BE THE LAST ONE STANDING", text = "Or survive until wave 25!" },
		},
		Combos = {
			{
				icon = "Ball",
				name = "GET CLOSE",
				text = "A ball flies right past without hitting you: your combo goes up.",
			},
			{
				icon = "Keys",
				name = "JUMP AND DASH",
				text = "While jumping or dashing, balls count from further away.",
			},
			{
				icon = "Star",
				name = "DO TRICKS",
				text = "Dodge a ball during a trick for 1 extra point.",
			},
			{
				icon = "Achievements",
				name = "LEVEL UP",
				text = "+1 point per dodge every 100 levels, up to +5.",
			},
			{
				icon = "Heart",
				name = "DON'T LOSE IT",
				text = "Get hit, or go 8 seconds without a dodge: back to zero.",
			},
		},
		BonusTitle = "ONE CARD OUT OF 3",
		BonusText = "Between waves. You keep your bonuses until the end of the Cup.",
		Touch = { -- téléphone : les boutons à l'écran
			{ "JOYSTICK", "Move" },
			{ "JUMP BUTTON", "Jump" },
			{ "JUMP BUTTON ×2", "Double jump" },
			{ "DASH BUTTON", "Dash" },
			{ "TRICK BUTTON", "Trick" },
		},
	},

	-- Hub : carte du joueur (Controllers/Profile)
	Profile = {
		Open = "MY CARD", -- bouton du hub
		View = "VIEW CARD", -- près d'un autre joueur du hub
		PlayerCard = "PLAYER CARD", -- titre de la fenêtre sur la carte d'un autre joueur
		NoTrophies = "No trophies yet",
		Tabs = { Card = "CARD", Stats = "STATS", Wardrobe = "LOCKER" },
		Titles = { Card = "MY CARD", Stats = "MY STATS", Wardrobe = "MY LOCKER" },
		Badges = "TROPHIES",
		Ranks = "TITLES",
		Borders = { CardBorder = "FRAME", BarBorder = "XP BAR", AvatarBorder = "AVATAR" },
		BorderHints = {
			CardBorder = "Pick your card frame from the ones you've unlocked",
			BarBorder = "Pick your XP bar style from the ones you've unlocked",
			AvatarBorder = "Pick your portrait border: it shows next to your hearts in a match",
		},
		BorderAuto = "MY LEVEL", -- la bordure change toute seule avec le niveau
		BadgesHint = "Pick 3 trophies: everyone sees them if you make the hub podium!",
		TitlesHint = "Wear a title under your name",
		NoBadges = "Play a Cup to earn your first trophies!",
		NoTitle = "NO TITLE",
		LevelsToGo = "%d levels to go", -- prochaine bordure
		Level = "LVL %d",
		-- Hexagone : 4 pointes montent avec le niveau, 2 avec les records
		Axes = {
			Speed = "SPEED",
			Jump = "JUMP",
			Dash = "DASH",
			Luck = "LUCK",
			Combo = "COMBO",
			Survival = "WAVES",
		},
		Boost = "+%s%%",
		ComboBoost = "x%s  +%d/%d", -- meilleur combo, puis points en plus par esquive (un tous les 100 niveaux)
		WaveShort = "Wave %d",
		HexHint = "Level up to make it grow: +%d%% at level %d",
		Sections = { Records = "RECORDS", Cups = "CUPS", Moves = "MOVES", Collection = "COLLECTION" }, -- familles de chiffres
		Stats = {
			Cups = "Cups played",
			Wins = "Wins",
			WinRate = "Win rate",
			BestScore = "Best score",
			WorldRank = "World rank",
			BestWave = "Best wave",
			BestCombo = "Best combo",
			BestStreak = "Best win streak",
			NoHitWave = "Best no-hit wave",
			Grazes = "Balls dodged",
			Figures = "Tricks landed",
			Dashes = "Dashes",
			Jumps = "Jumps",
			RollingJumps = "Rolling balls jumped",
			Cards = "Bonus cards picked",
			LegendaryCards = "Legendary cards",
			Phoenix = "Phoenix revives",
			Hits = "Hits taken",
			TribuneHits = "Players hit from the stands",
			Predictions = "Correct picks",
			Time = "Play time",
			Achievements = "Trophies earned",
			Owned = "Cosmetics",
			XP = "Total XP",
		},
		-- Vestiaire
		Equipped = "EQUIPPED",
		Nothing = "NOTHING EQUIPPED",
		Empty = "Nothing here yet.",
		GoShop = "VISIT SHOP",
	},

	-- Hub : passe de saison et défis du jour (Controllers/PassMenu et DailyTab)
	Pass = {
		Open = "PASS",
		Title = "SEASON PASS",
		Season = "SEASON %d",
		Tabs = { Track = "PASS", Daily = "DAILY" },
		DaysLeft = "Ends in %dd",
		HoursLeft = "Ends in %dh",
		Ended = "Season over",
		Tier = "TIER %d",
		Stars = "%d / %d", -- étoiles dans le palier, puis étoiles du palier entier
		Max = "PASS COMPLETE!",
		Free = "FREE",
		Gold = "GOLD",
		GoldPass = "GOLD PASS",
		GoldOwned = "GOLD PASS ACTIVE",
		PerkAfk = "AFK FARM: XP x%d", -- avantage du passe Or, à côté de « +20% XP » (Invite.Bonus)
		Confirm = "CONFIRM?", -- 2e appui : l'achat part
		NotEnough = "NOT ENOUGH COINS",
		Claim = "CLAIM",
		ClaimAll = "CLAIM ALL (%d)",
	},
	Daily = {
		Title = "DAILY CHALLENGES",
		Reset = "New challenges in %dh %02dm",
		Difficulties = { Easy = "EASY", Medium = "MEDIUM", Hard = "HARD" },
		XP = "+%d XP",
		Claim = "CLAIM",
		Running = "IN PROGRESS",
		Done = "CLAIMED",
		Hint = "Every wave you survive also gives %d star for your pass!",
		Weekly = "WEEKLY CHALLENGE",
		WeeklyReset = "%dd %02dh left",
	},

	-- Hub : cadeau de connexion (Controllers/GiftMenu)
	-- Tuto des nouveaux joueurs (#352, Controllers/Tutorial)
	Tutorial = {
		Start = "START HERE!",
		Together = "PLAY WITH OTHERS!",
		Move = "MOVE!",
		Jump = "JUMP!",
		Dash = "DASH!",
		Trick = "TRICK!",
		Nice = "NICE!",
		Again = "TRY AGAIN!",
		Ready = "YOU'RE READY!",
		-- Phrase courte sous l'ordre : une idée par étape
		Look = "LOOK AROUND!",
		LookMouse = "Right-click: the camera follows your mouse",
		LookTurn = "Move your mouse to look around",
		LookBack = "Right-click again to get your cursor back",
		LookStick = "Turn the camera with the right stick",
		CursorOn = "Press the right stick: a cursor to click buttons",
		CursorOff = "Press it again to put the cursor away",
		LookTouch = "Slide a finger on the screen to turn the camera",
		MoveLine = "Every hit costs you a heart",
		ComboLine = "The ball flew right past you: your combo goes up!",
		JumpLine = "Rolling balls stay low: hop over them",
		Double = "DOUBLE JUMP!",
		DoubleLine = "Press jump again in the air",
		DashLine = "A quick burst, ready again in a few seconds",
		TrickLine = "Dodge during a trick for bonus combo",
		ReadyLine = "Pick a bonus card between waves and be the last one standing!",
		-- Défi final, note et première mission (Controllers/TutorialFinal)
		FinalLine = "15 seconds, 5 arenas. Use every move and don't get hit!",
		NoHit = "NO HITS!",
		Hits = "HITS: %d",
		Moves = "MOVES: %d/%d",
		Best = "BEST: %s", -- la meilleure note
		NextGrade = "Every move and no hits: that's an S!",
		Perfect = "PERFECT! You were born to dodge!",
		Continue = "CONTINUE",
		Mission = "YOUR FIRST MISSION",
		MissionLine = "Reach wave %d and discover: %s", -- nom de l'arène (ArenaNames)
		Go = "LET'S GO!",
		SpotKeys = "Want other keys? Change them here! Shortcut: %s", -- la touche des réglages
		SpotButtons = "Move your buttons wherever you want, right here",
		SpotShop = "Spend your coins here to get a new look",
		SpotHelp = "Lost? The rules, the keys and this tutorial are here",
		Skip = "SKIP",
		Replay = "REPLAY THE TUTORIAL",
		-- Visite des portails (Controllers/PortalTour), puis premier passage à l'AFK FARM (Controllers/AfkCoach)
		PortalsTitle = "THE PORTALS!",
		PortalsLine = "Every new arena you reach opens its portal",
		EndlessLine = "Waves that never stop. How far can you go?",
		AfkLine = "Your character trains on its own and earns XP. The easy way to level up!",
		TryAfk = "LET'S TRY IT!",
		GoAfk = "GO TO THE AFK FARM!",
		CoachAuto = "YOU TRAIN ON YOUR OWN!",
		CoachAutoLine = "Nothing to press: every rep improves your gear",
		CoachHit = "HIT THE GOLD PLATE!",
		CoachHitLine = "Wait for the green ring to be perfect",
		CoachNiceLine = "Every plate gives you bonus reps",
		CoachXP = "YOUR XP IS COMING!",
		CoachXPLine = "It drops every %d s, even if you do nothing",
		CoachGain = "+%s XP!",
		CoachGainLine = "That's how you level up!",
		CoachHub = "STAY AS LONG AS YOU LIKE!",
		CoachHubLine = "XP for %d min a day. This button takes you back to the hub",
	},

	Gift = {
		Title = "DAILY GIFT",
		Day = "DAY %d",
		Claim = "CLAIM",
		Next = "Next gift in %dh %02dm",
		Code = "GIFT CODE",
		CodeOk = "+%d COINS!",
		CodeUsed = "ALREADY USED",
		CodeUnknown = "UNKNOWN CODE",
		CodeRetry = "TRY AGAIN LATER",
	},

	-- Hub : bouton pour rejoindre le groupe Roblox (Controllers/GroupButton)
	Group = { Join = "JOIN THE GROUP", Bonus = "+%d%% COINS" },
	Almost = {
		Record = "SO CLOSE! Waves to your record: %d",
		Arena = "SO CLOSE! Waves to the next arena: %d",
		Next = "Next goal: wave %d",
	},
	Invite = { Button = "INVITE FRIENDS", Bonus = "+%d%% XP" },

	-- Hub : panneau d'infos (#175, Controllers/InfoPanel). Le nom de l'évènement, réglé en direct, n'est pas traduit.
	InfoPanel = {
		Out = "AURA DODGE IS OUT!",
		OutLine = "5 arenas. 25 waves. 1 crown.",
		New = "NEW STUFF EVERY 3-4 WEEKS",
		NewLine = "Join our group so you don't miss it!",
		Next = "NEXT EVENT",
		InDays = "Starts in %dd %dh",
		InHours = "Starts in %dh %02dm",
		InMinutes = "Starts in %dm",
		Live = "LIVE NOW!",
	},

	-- Hub : fenêtre ouverte devant le panneau d'infos (Controllers/WhatsNewMenu). Son contenu : Shared/WhatsNew.
	WhatsNew = {
		Title = "WHAT'S NEW", -- aussi sur l'invite du panneau
		Tabs = { News = "NEWS", Updates = "UPDATES", Items = "NEW ITEMS", Events = "EVENTS" },
		Kinds = { New = "NEW", Better = "BETTER", Fixed = "FIXED" },
		ItemCount = "%d NEW ITEMS",
		SeeShop = "SEE IN SHOP",
		Soon = "COMING SOON",
		Days = "DAYS",
		Hours = "HOURS",
		Minutes = "MIN",
		NoEvent = "No event planned yet",
	},

	-- Hub : onglet ARÈNES du menu Succès et carte des portails (#224), Controllers/Arenas et Controllers/PortalCard
	Arenas = {
		Tab = "ARENAS",
		Title = "MY ARENAS",
		Unknown = "???", -- arène jamais atteinte
		Where = "WAVE %d IN A CUP", -- arène fermée, dans le menu
		Reach = "Reach wave %d in a Cup", -- arène fermée, devant son portail
		Rate = "+%d XP/min", -- AFK FARM
		WaveRate = "+%d XP/wave", -- vagues infinies, sans compter les figures
		Play = "ACTIVE",
		Afk = "AFK",
		Rule = "The further the arena, the bigger the reward!",
		Level = "LVL %d",
		XP = "%d / %d XP", -- XP gagnée dans ce niveau, puis XP du niveau entier
		Max = "MAX LEVEL",
		Train = "Train and earn XP", -- arène ouverte, devant son portail
		Closed = "LOCKED",
		Endless = "ENDLESS WAVES",
		Free = "AFK FARM",
		FreeSoon = "AFK FARM\nCOMING SOON",
		Leaving = "STARTING…",
		Failed = "Couldn't start, try again",
		Top = "TOP WAVES", -- classement des vagues infinies (Controllers/WaveBoard)
		TopRank = "YOU: #%d · WAVE %d",
		TopBest = "YOUR BEST: WAVE %d",
		TopOut = "WAVE %d · NOT IN TOP %d",
		TopNone = "PLAY TO MAKE THE TOP!",
	},
}
