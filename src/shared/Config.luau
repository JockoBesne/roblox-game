--!strict
-- Valeurs partagées entre serveur et client. Une table par sujet : chacun ne modifie que la sienne.
return {
	GameName = "Aura Dodge",
	-- Groupe de collision des personnages : ils se traversent (Systems/Collisions). Un rayon vers le sol le prend aussi,
	-- pour ne pas s'arrêter sur un joueur.
	PlayersGroup = "Players",

	-- Déroulé d'une manche (GAME.md, section 4). Durées en secondes.
	Round = {
		LobbyDuration = 15, -- attente maximale du groupe venu du hub (dans l'arène), dès qu'il y a 1 joueur
		-- Survol de l'arène au moins ce temps après le 1er joueur prêt ; qui arrive ensuite est un retardataire. Le joueur en
		-- voit moins : dans Studio, l'image s'affiche ~4 s après que Roblox le dit prêt (Player.Presence).
		ArrivalDuration = 7,
		StartingDuration = 3, -- « Prêt… Partez ! »
		IntroDuration = 2, -- annonce « Vague N »
		WaveDuration = 30,
		PauseDuration = 10, -- choix du bonus (et de la carte joker à remplacer)
		PauseAfterChoice = 1.5, -- tout le monde a choisi : la vague suivante arrive après ce délai
		EndDuration = 8, -- récap de fin de manche
		VictoryEndDuration = 11, -- vague 25 survécue : la scène contre le vampire, puis le temps de lire le récap
		RecapDelay = 2.5, -- le récap attend : on voit d'abord l'élimination
		RecapGuard = 0.8, -- « Rejouer » du récap ignore les appuis juste après son apparition (doigts encore sur l'écran)
		VictoryRecapDelay = 5.2, -- vague 25 survécue : la scène contre le vampire d'abord (Controllers/Mogged)
		EliminationDelay = 1.8, -- secondes figé sur place (animation d'élimination) avant la tribune
		FinalWave = 25,
		WavesPerArena = 5, -- vagues dans une arène avant le trou noir vers la suivante (5 arènes × 5 = FinalWave)
		TransitionDuration = 3, -- trou noir qui aspire les joueurs, puis écran noir
		-- Découverte de la nouvelle arène : survol (Controllers/Cinematic), pas de tirs. Plus long pour certaines
		-- arènes : voir Arena.RevealDuration.
		RevealDuration = 5,
	},

	-- Lancers depuis la tribune (issue #248) : un tirage par arène. Deux hasards indépendants : la balle (son effet)
	-- et la rareté (le nombre de lancers). Chances en %.
	Tribune = {
		Order = { "Slow", "Ice", "Frag", "Fire" }, -- de la plus fréquente à la moins fréquente
		Balls = {
			Slow = { Chance = 40, Color = Color3.fromRGB(80, 190, 255) },
			Ice = { Chance = 30, Color = Color3.fromRGB(150, 245, 255) },
			Frag = { Chance = 20, Color = Color3.fromRGB(190, 110, 255) },
			Fire = { Chance = 10, Color = Color3.fromRGB(255, 130, 40) },
		},
		RarityOrder = { "Common", "Rare", "Epic", "Legendary", "Mythic" }, -- paliers montés un par un au tirage
		Rarities = {
			Common = { Chance = 50, Throws = 2 },
			Rare = { Chance = 28, Throws = 3 },
			Epic = { Chance = 14, Throws = 4 },
			Legendary = { Chance = 7, Throws = 5 },
			Mythic = { Chance = 1, Throws = 6 },
		},
		DrawTime = 6.2, -- secondes de tirage à l'écran pour une commune : pas de lancer avant
		ClimbTime = 0.6, -- secondes en plus par palier de rareté monté (TribuneRules.drawTime)
		Cooldown = 1, -- secondes entre deux lancers
		FlightTime = 1, -- secondes de vol, de la tribune au point visé
		ArcHeight = 14, -- hauteur de la courbe au milieu du vol, en studs
		ZoneRadius = 8,
		ZoneGap = 10, -- studs libres entre les bords de deux zones
		MaxZones = 3,
		ZoneTime = 6, -- secondes d'une zone après l'arrivée
		SlowFactor = 0.6,
		IceGrip = 1.5, -- plus petit : ça glisse plus
		FireIgnite = 1.5, -- le feu s'allume : on a le temps de sortir
		FragWarn = 0.8, -- avertissement avant l'éclatement
		FragCount = 8,
		FragSpeed = 35,
	},

	-- Vies (GAME.md, section 5).
	Lives = {
		Start = 3, -- cœurs au début de la Coupe
		Max = 5, -- plafond avec le bonus Vie en plus
		InvincibleTime = 1.5, -- secondes d'invincibilité après une touche
		ReflexesTime = 0.3, -- bonus Réflexes : secondes d'invincibilité en plus, par carte
		PhoenixInvincibleTime = 3, -- bonus Phénix : invincibilité à la renaissance
		RecoveryTime = 20, -- bonus Récupération : secondes sans perdre de cœur avant qu'un cœur revienne
		EternalShieldTime = 20, -- bonus Bouclier éternel : secondes avant que la bulle revienne après une balle bloquée
	},

	-- Seconde chance en Robux au dernier cœur perdu (Systems/Revive), une fois par Coupe. Secondes.
	Revive = {
		OfferTime = 8, -- pour se décider
		PayTime = 30, -- fenêtre d'achat de Roblox ouverte : les autres peuvent attendre, donc pas plus
		ReceiptTime = 15, -- achat confirmé, reçu en route
	},

	Jump = {
		Height = 6.5, -- saut depuis le sol, en studs (Roblox : 7,2 ; avant : 5). Voir Movement.MaxHeight
		AirJumps = 1, -- bonds en l'air pour tout le monde (double saut, #68)
		DoubleJumpHeight = 8.5, -- double saut : 2e bond 2 studs plus haut que le 1er ; voir Movement.MaxHeight
		AirMomentum = 1, -- après un dash, on garde jusqu'à cette fraction de la vitesse de marche (élan, saut + dash fluides)
	},

	-- Combos de style et frôlements (GAME.md, sections 5 et 7). Utilisé par Server.Systems.Combo.
	-- Esquive = une balle passe tout près sans toucher, au sol, en sautant ou en dashant : +1 au combo (#107).
	-- En l'air ou en dash (« figure »), la zone compte plus large : sauter et dasher aident à enchaîner.
	Combo = {
		NearMargin = 5, -- « tout près » au sol : la balle passe à moins de ça de la zone de touche
		FigureMargin = 7, -- « tout près » en sautant : la balle passe à moins de cette distance de la zone de touche
		FarMargin = 10, -- « tout près » en dash ou pendant une figure (clic gauche ou E) : on se sent fort, même assez loin
		TrickPoints = 2, -- une esquive pendant une figure (clic gauche ou E) compte double
		ArtistPoints = 3, -- la même avec la carte Artiste
		AirAbove = 1, -- en l'air = HumanoidRootPart au moins à ça au-dessus de sa hauteur debout (le saut monte à 6,5)
		MaxAirTime = 1.6, -- plus longtemps en l'air (plus qu'un saut + double saut) = plus une figure (anti-triche)
		Time = 8, -- le combo retombe à zéro après ces secondes sans figure
		LongBreathTime = 2, -- bonus Souffle long : secondes en plus, par carte
		Milestones = { [5] = 5, [10] = 10, [15] = 15 } :: { [number]: number }, -- palier → pièces
		MilestoneCap = 50, -- pièces de paliers au plus, par Coupe
		GrazeCap = 30, -- bonus Frôleur : pièces au plus, par Coupe
	},

	Bonuses = {
		LegendaryFromWave = 8, -- les légendaires ne sortent qu'à partir de cette vague
		CloverWeight = 1.5, -- Trèfle : chances des épiques et légendaires × ça, par carte
		MagnetMargin = 1, -- Aimant à frissons : studs en plus autour du joueur pour compter une esquive, par carte
		MomentumSpeed = 0.15, -- Élan : vitesse en plus, par carte…
		MomentumTime = 2, -- …pendant ces secondes après une esquive en figure
		FlawlessCoins = 10, -- Sans-faute : pièces par carte, pour une vague sans être touché
		ShockwaveRadius = 18, -- Onde de choc : les balles à moins de ces studs éclatent
		AdrenalineSpeed = 0.2, -- Dos au mur : vitesse en plus à 1 cœur
		AdrenalineCooldown = 1, -- Dos au mur : secondes de recharge du dash en moins à 1 cœur
		AuraBubbleEvery = 10, -- Bulle d'aura : une bulle tous les N points de combo (1 par vague)
		AuraStormEvery = 15, -- Tempête d'aura : tous les N points de combo (1 par vague)
	},

	-- Dash (GAME.md, section 2).
	Dash = {
		Distance = 12, -- studs
		Duration = 0.25, -- secondes
		Cooldown = 3, -- recharge de base ; le bonus Dash rapide la réduit (attribut DashCooldown du joueur)
		Tolerance = 0.2, -- le serveur accepte un dash jusqu'à 0,2 s en avance (délai réseau)
		MaxCharges = 2, -- bonus Double dash (Shared/Util/DashCharge)
		-- Recharge minimale (bonus Dash rapide) : jamais sous 1 / limite du remote Dash (2/s), sinon des dashs seraient coupés.
		MinCooldown = 0.5,
		-- Dash en l'air (après un ou deux sauts) : un bond, comme si l'air comprimé sous les pieds le propulsait. Il
		-- remonte de Pop studs, puis flotte (gravité × Gravity) pendant Hang s.
		-- Hauteur max ≈ 18 + Pop (saut, double saut, dash en l'air, dans n'importe quel ordre : le double saut et les
		-- figures retirent le flottement), sous Movement.MaxHeight.
		Air = {
			Pop = 1.5,
			Gravity = 0.4,
			Hang = 0.7,
		},
	},

	-- Places du jeu (Shared/Place). Hub : id de la place du hub (#129), créée le 13/12/2026 dans Aura Dodge Prototype.
	-- Déroulé (#130) : on arrive au hub → portail PLAY NOW → partie réservée au groupe → retour au hub.
	Places = { Hub = 123021958633919, Match = 128935465385843 }, -- hub = place d'arrivée du jeu

	-- File d'attente du hub (#130, GAME.md section 4) : départ au bout de Duration s, ou tout de suite à MaxPlayers.
	-- FirstDuration : première Coupe d'un nouveau joueur, presque sans attente (Systems/Queue).
	-- FriendDuration : file ouverte par un joueur dont un ami est sur le serveur, pour que l'ami ait le temps d'entrer.
	Queue = { Duration = 6, FirstDuration = 3, FriendDuration = 12, MaxPlayers = 12 },

	-- Caméra du joueur (Controllers/Camera) : zoom jusqu'à la première personne, champ de vision qui suit la vitesse.
	Camera = {
		MinZoom = 0.5, -- studs : zoom au plus près = première personne (le jeu démarre dézoomé au maximum)
		Fov = 70, -- champ de vision au repos (degrés)
		FigureKick = 5, -- degrés en plus pour une figure vers l'avant
		FigureRoll = 4, -- degrés de penché du côté d'une roue (pas en première personne)
		MaxKick = 14, -- impulsions cumulées au plus
		KickFade = 0.6, -- s : un effet est presque retombé au bout de ce temps
	},

	-- Sons (Controllers/Sounds), entendus par le joueur seulement. Bibliothèque Pro Sound Effects de Roblox :
	-- libre d'usage dans toutes les expériences. Speed : vitesse de lecture (plus haut = plus aigu).
	Sounds = {
		Ui = { -- menus (Controllers/Juice et Reward) : sons maison (art/sons/interface.py), un par action
			UiPress = { Id = "rbxassetid://126637752842446", Volume = 0.35, Speed = 1 }, -- bouton
			UiTab = { Id = "rbxassetid://94586460390834", Volume = 0.25, Speed = 1 }, -- onglet, case d'une liste
			UiOpen = { Id = "rbxassetid://93611978336975", Volume = 0.4, Speed = 1 }, -- une fenêtre s'ouvre
			UiClose = { Id = "rbxassetid://133587165534157", Volume = 0.35, Speed = 1 },
			UiNope = { Id = "rbxassetid://90405060467301", Volume = 0.35, Speed = 1 }, -- bouton indisponible, pas assez de pièces
			UiEquip = { Id = "rbxassetid://120155925155087", Volume = 0.45, Speed = 1 }, -- plus grave pour retirer
			UiBuy = { Id = "rbxassetid://129847540038681", Volume = 0.45, Speed = 1 },
			UiReward = { Id = "rbxassetid://130186644483905", Volume = 0.45, Speed = 1 }, -- la récompense surgit
			UiCoins = { Id = "rbxassetid://126974054976518", Volume = 0.38, Speed = 1 }, -- les pièces arrivent au compteur
			UiStars = { Id = "rbxassetid://133337793724814", Volume = 0.4, Speed = 1 }, -- les étoiles du passe arrivent
		},
		-- Sons maison validés par Paul le 30/12/2026 (art/sons/ambiance). Id vide : pas encore publié, il ne joue rien.
		-- Numéros et volumes écrits par art/sons/brancher.py, ici et pour les sons déjà en jeu qu'ils remplacent.
		Round = {
			CannonFire = { Id = "rbxassetid://125870157586137", Volume = 0.13, Speed = 1 }, -- un canon tire (Controllers/Balls)
			CannonFast = { Id = "rbxassetid://82782796949689", Volume = 0.16, Speed = 1 }, -- balle rapide
			CannonBig = { Id = "rbxassetid://94456719382495", Volume = 0.24, Speed = 1 }, -- grosse balle
			BallBounce = { Id = "rbxassetid://96590897469177", Volume = 0.12, Speed = 1 }, -- une roulante touche le sol
			BallPop = { Id = "rbxassetid://92402396866831", Volume = 0.29, Speed = 1 }, -- une balle éclate sur un joueur
			BallsClear = { Id = "rbxassetid://101562861173406", Volume = 0.18, Speed = 1 }, -- fin de vague, elles éclatent toutes
			CountTick3 = { Id = "rbxassetid://117567489326727", Volume = 0.27, Speed = 1 }, -- départ : 3 (Controllers/RoundView)
			CountTick2 = { Id = "rbxassetid://120314256954951", Volume = 0.27, Speed = 1 }, -- 2
			CountTick1 = { Id = "rbxassetid://108200327742571", Volume = 0.32, Speed = 1 }, -- 1
			CountGo = { Id = "rbxassetid://136027483832146", Volume = 0.32, Speed = 1 }, -- partez !
			WaveStart = { Id = "rbxassetid://85656441585481", Volume = 0.32, Speed = 1 }, -- « Vague N »
			WaveClear = { Id = "rbxassetid://95284383221638", Volume = 0.3, Speed = 1 }, -- vague survécue
			Coins = { Id = "rbxassetid://71617072309318", Volume = 0.22, Speed = 1 }, -- pièces de la vague
			HeartUp = { Id = "rbxassetid://73964592355615", Volume = 0.26, Speed = 1 }, -- un cœur revient
			ShieldBlock = { Id = "rbxassetid://91209618989651", Volume = 0.43, Speed = 1 }, -- la bulle simple arrête une balle
			CardsDeal = { Id = "rbxassetid://95957329524126", Volume = 0.3, Speed = 1 }, -- les trois cartes arrivent (Controllers/BonusCards)
			CardPick = { Id = "rbxassetid://104950844022829", Volume = 0.3, Speed = 1 }, -- carte choisie
			LastOne = { Id = "rbxassetid://115644394610613", Volume = 0.42, Speed = 1 }, -- dernier survivant (Controllers/Crown)
			Victory = { Id = "rbxassetid://108569235774083", Volume = 0.42, Speed = 1 }, -- récap d'une Coupe gagnée
			Defeat = { Id = "rbxassetid://129016244672218", Volume = 0.31, Speed = 1 }, -- récap d'une Coupe perdue
			LevelUp = { Id = "rbxassetid://96481462940157", Volume = 0.38, Speed = 1 }, -- niveau gagné (Controllers/XPBar)
			ReviveHeart = { Id = "rbxassetid://93814049821612", Volume = 0.31, Speed = 1 }, -- seconde chance : le cœur bat, en boucle
			ReviveYes = { Id = "rbxassetid://100740229740882", Volume = 0.42, Speed = 1 }, -- relevé
			ArriveSport = { Id = "rbxassetid://94234577298359", Volume = 0.4, Speed = 1 }, -- son nom apparaît (Controllers/Transition)
			ArriveForest = { Id = "rbxassetid://109606421328488", Volume = 0.33, Speed = 1 },
			ArriveNeon = { Id = "rbxassetid://81282850692781", Volume = 0.4, Speed = 1 },
			ArriveGladiator = { Id = "rbxassetid://111069355767425", Volume = 0.52, Speed = 1 },
			ArriveInferno = { Id = "rbxassetid://112461000911771", Volume = 0.46, Speed = 1 },
			MatchFound = { Id = "rbxassetid://119878677052187", Volume = 0.38, Speed = 1 }, -- hub : la file part (Controllers/QueueView)
			PortalEnter = { Id = "rbxassetid://123143513103389", Volume = 0.31, Speed = 1 }, -- hub : on passe un portail
		} :: { [string]: { Id: string, Volume: number, Speed: number } },
		-- Tribune : tirage (Controllers/TribuneDraw), lancer et zone (Controllers/TribuneThrow).
		Tribune = {
			TribuneTick = { Id = "rbxassetid://101295646786739", Volume = 0.21, Speed = 1 }, -- roulette et charge
			TribuneUp1 = { Id = "rbxassetid://83690677657954", Volume = 0.43, Speed = 1 }, -- la rareté monte : rare
			TribuneUp2 = { Id = "rbxassetid://131071504324402", Volume = 0.49, Speed = 1 }, -- la rareté monte : épique
			TribuneUp3 = { Id = "rbxassetid://137609510536607", Volume = 0.58, Speed = 1 }, -- la rareté monte : légendaire
			TribuneUp4 = { Id = "rbxassetid://80734961551623", Volume = 0.69, Speed = 1 }, -- la rareté monte : mythique
			TribuneThrowSlow = { Id = "rbxassetid://72325701879336", Volume = 0.47, Speed = 1 }, -- lancer, un son par balle
			TribuneThrowIce = { Id = "rbxassetid://108134719967939", Volume = 0.41, Speed = 1 },
			TribuneThrowFrag = { Id = "rbxassetid://118320706605677", Volume = 0.42, Speed = 1 },
			TribuneThrowFire = { Id = "rbxassetid://86705275599145", Volume = 0.6, Speed = 1 },
			ZoneSlow = { Id = "rbxassetid://87535509900229", Volume = 0.38, Speed = 1 }, -- elle touche le sol
			ZoneIce = { Id = "rbxassetid://97656692691321", Volume = 0.29, Speed = 1 },
			ZoneFrag = { Id = "rbxassetid://96778919527023", Volume = 0.36, Speed = 1 }, -- tic-tac de FragWarn, puis elle éclate
			ZoneFire = { Id = "rbxassetid://133374496845252", Volume = 0.36, Speed = 1 }, -- quand le feu prend
		} :: { [string]: { Id: string, Volume: number, Speed: number } },
		-- Fond sonore en boucle (Controllers/Music) : une musique et un bruit de lieu, chargés seulement quand ils servent.
		Background = {
			MusiqueHub = { Id = "rbxassetid://133284532516047", Volume = 0.32, Speed = 1 },
			MusiqueStade = { Id = "rbxassetid://96263369389623", Volume = 0.32, Speed = 1 },
			MusiqueForet = { Id = "rbxassetid://88370043577447", Volume = 0.32, Speed = 1 },
			MusiqueNeon = { Id = "rbxassetid://72499058724703", Volume = 0.32, Speed = 1 },
			MusiqueColisee = { Id = "rbxassetid://115040016600720", Volume = 0.32, Speed = 1 },
			MusiqueInferno = { Id = "rbxassetid://87074754896539", Volume = 0.32, Speed = 1 },
			AmbianceHub = { Id = "rbxassetid://101307920373783", Volume = 0.03, Speed = 1 },
			AmbianceStade = { Id = "rbxassetid://78329812446402", Volume = 0.09, Speed = 1 },
			AmbianceForet = { Id = "rbxassetid://133951905483030", Volume = 0.03, Speed = 1 },
			AmbianceNeon = { Id = "rbxassetid://122368600271477", Volume = 0.08, Speed = 1 },
			AmbianceColisee = { Id = "rbxassetid://126846646216679", Volume = 0.092, Speed = 1 },
			AmbianceInferno = { Id = "rbxassetid://134717458847318", Volume = 0.1, Speed = 1 },
		} :: { [string]: { Id: string, Volume: number, Speed: number } },
		Themes = { Sport = "Stade", Forest = "Foret", Neon = "Neon", Gladiator = "Colisee", Inferno = "Inferno" } :: { [string]: string },
		-- Combos (#362, Controllers/Combo et ComboEnd) : sons maison (art/sons/combos.py), famille « Rond » choisie par Gwendal.
		-- Le numéro est le rang (ComboSteps.rank) : une ambiance par effet du compteur.
		Combo = {
			ComboHit1 = { Id = "rbxassetid://108579970924695", Volume = 0.45, Speed = 1 }, -- esquive, de plus en plus haut (ComboSteps.pitch)
			ComboHit2 = { Id = "rbxassetid://80925206543486", Volume = 0.46, Speed = 1 }, -- la même, plus lourde, dès x10
			ComboHit3 = { Id = "rbxassetid://90176452443352", Volume = 0.47, Speed = 1 }, -- dès x20 : givre
			ComboHit4 = { Id = "rbxassetid://85546464921731", Volume = 0.48, Speed = 1 }, -- x50 : cristal
			ComboHit5 = { Id = "rbxassetid://101149472427832", Volume = 0.49, Speed = 1 }, -- x100 : or
			ComboHit6 = { Id = "rbxassetid://127605731333701", Volume = 0.5, Speed = 1 }, -- x150 : supernova
			ComboHit7 = { Id = "rbxassetid://136974959058035", Volume = 0.51, Speed = 1 }, -- x200 : ruban
			ComboHit8 = { Id = "rbxassetid://127373316901737", Volume = 0.52, Speed = 1 }, -- x250 : électricité
			ComboHit9 = { Id = "rbxassetid://81175979101443", Volume = 0.53, Speed = 1 }, -- x300 : cloche sombre
			ComboHit10 = { Id = "rbxassetid://131480790824405", Volume = 0.54, Speed = 1 }, -- x350 : étoiles
			ComboHit11 = { Id = "rbxassetid://81301269214737", Volume = 0.55, Speed = 1 }, -- x400 : console qui déraille
			ComboHit12 = { Id = "rbxassetid://87456728178894", Volume = 0.55, Speed = 1 }, -- x450 : anges
			ComboHit13 = { Id = "rbxassetid://102944319535008", Volume = 0.55, Speed = 1 }, -- x500 : trou noir
			ComboTrick = { Id = "rbxassetid://97956337578408", Volume = 0.55, Speed = 1 }, -- esquive en figure, avant x20
			ComboStep1 = { Id = "rbxassetid://103698524991580", Volume = 0.48, Speed = 1 }, -- palier x5
			ComboStep2 = { Id = "rbxassetid://98897756336525", Volume = 0.5, Speed = 1 }, -- x10
			ComboStep3 = { Id = "rbxassetid://126255288049627", Volume = 0.51, Speed = 1 }, -- x20, x35
			ComboStep4 = { Id = "rbxassetid://83967708493645", Volume = 0.53, Speed = 1 }, -- x50, x75
			ComboStep5 = { Id = "rbxassetid://116132654297485", Volume = 0.54, Speed = 1 }, -- x100
			ComboStep6 = { Id = "rbxassetid://104186298285896", Volume = 0.56, Speed = 1 }, -- x150
			ComboStep7 = { Id = "rbxassetid://109110425164006", Volume = 0.58, Speed = 1 }, -- x200
			ComboStep8 = { Id = "rbxassetid://80033209823663", Volume = 0.59, Speed = 1 }, -- x250
			ComboStep9 = { Id = "rbxassetid://124967211194228", Volume = 0.61, Speed = 1 }, -- x300
			ComboStep10 = { Id = "rbxassetid://102028652242799", Volume = 0.62, Speed = 1 }, -- x350
			ComboStep11 = { Id = "rbxassetid://100961693575256", Volume = 0.64, Speed = 1 }, -- x400
			ComboStep12 = { Id = "rbxassetid://90136775877468", Volume = 0.66, Speed = 1 }, -- x450
			ComboStep13 = { Id = "rbxassetid://133643330696697", Volume = 0.67, Speed = 1 }, -- x500 et plus
			ComboBreak = { Id = "rbxassetid://88899473434178", Volume = 0.6, Speed = 1 }, -- une balle casse le combo
			ComboEnd = { Id = "rbxassetid://117589869963215", Volume = 0.7, Speed = 1 }, -- le total défile, puis le mot claque
		} :: { [string]: { Id: string, Volume: number, Speed: number } },
		-- Esquive en figure avec un style rare ou plus : son propre son (art/sons/figures.py), sinon Combo.ComboTrick.
		FigureStyles = {
			MartialSpirit = { Id = "rbxassetid://103131201786323", Volume = 0.8, Speed = 1 },
			PrimaDonna = { Id = "rbxassetid://76898937260596", Volume = 0.8, Speed = 1 },
			ZeroGravity = { Id = "rbxassetid://140041167544895", Volume = 0.8, Speed = 1 },
			Showstopper = { Id = "rbxassetid://88074837562338", Volume = 0.24, Speed = 1 },
			SkySurfer = { Id = "rbxassetid://128869008470135", Volume = 0.8, Speed = 1 },
			TigerInstinct = { Id = "rbxassetid://90769109958196", Volume = 0.8, Speed = 1 },
			TotalEclipse = { Id = "rbxassetid://83582096453096", Volume = 0.8, Speed = 1 },
		} :: { [string]: { Id: string, Volume: number, Speed: number } },
		Milestone = { Id = "rbxassetid://9126072453", Volume = 0.8, Speed = 1 }, -- boules de la tribune
		Hit = { Id = "rbxassetid://128978307739660", Volume = 0.42, Speed = 1 }, -- touché
		Eliminated = { Id = "rbxassetid://126735722992076", Volume = 0.412, Speed = 1 }, -- éliminé
		-- Gestes (Controllers/MoveFx, Jump et Footsteps), famille « Impact » choisie par Gwendal le 27/12 : sons maison
		-- (art/sons/gestes), publiés au nom du groupe. Entendus par le seul joueur qui fait le geste.
		Moves = {
			Jump = { Id = "rbxassetid://95854532148511", Volume = 0.4, Speed = 1 }, -- saut depuis le sol
			Salto = { Id = "rbxassetid://139220394446708", Volume = 0.45, Speed = 1 }, -- double saut
			AirDash = { Id = "rbxassetid://89150086950345", Volume = 0.6, Speed = 1 }, -- dash en l'air
			Dash = { Id = "rbxassetid://139139248361265", Volume = 0.23, Speed = 1 }, -- dash au sol, dérapage compris
			Roll = { Id = "rbxassetid://119780597720786", Volume = 0.3, Speed = 1 }, -- roulade après une grande chute
			Land = { Id = "rbxassetid://100235354673274", Volume = 0.158, Speed = 1 }, -- réception (légère après un saut normal)
			Step = { Id = "rbxassetid://77286777293786", Volume = 0.014, Speed = 1 }, -- chaque pas de course
			Dive = { Id = "rbxassetid://120225637335694", Volume = 0.23, Speed = 1 }, -- plongeon
			DiveLand = { Id = "rbxassetid://90701395142162", Volume = 0.08, Speed = 1 }, -- mains, dos puis pieds au sol
			Wheel = { Id = "rbxassetid://77923126600454", Volume = 0.5, Speed = 1 }, -- roue
			WheelLand = { Id = "rbxassetid://132766386706817", Volume = 0.14, Speed = 1 }, -- un pied puis l'autre
		} :: { [string]: { Id: string, Volume: number, Speed: number } },
		-- Carte Ressort (Controllers/SpringFx), « boing » publié par Roblox, choisi par Gwendal à l'essai en jeu.
		-- Start : on saute le blanc du début, pour que le pic tombe sur la vague du sol.
		Spring = { Id = "rbxassetid://99469235666380", Volume = 0.31, Speed = 1, Start = 0 },
		-- Fin de l'Inferno (Controllers/Mogged) : grognement du vampire, explosion de l'aura, « pouêt » de ses boules de feu
		-- qui s'éteignent, glouglou quand il coule.
		Growl = { Id = "rbxassetid://71665236356074", Volume = 0.69, Speed = 1 },
		AuraBoom = { Id = "rbxassetid://110636679516408", Volume = 0.431, Speed = 1 },
		MoggedTitle = { Id = "rbxassetid://73414401497562", Volume = 0.65, Speed = 1 }, -- « MOGGED » tombe à l'écran
		Flop = { Id = "rbxassetid://114953113427787", Volume = 0.27, Speed = 1 },
		Glug = { Id = "rbxassetid://85557986349539", Volume = 0.319, Speed = 1 },
		-- Trou noir entre deux arènes (Controllers/BlackHole, Controllers/Transition) : sons maison, art/sons/trou_noir.py.
		-- Publiés au nom du groupe.
		HoleRumble = { Id = "rbxassetid://102470919576395", Volume = 0.45, Speed = 1 }, -- grondement qui monte, pendant toute l'aspiration
		HoleWhoosh = { Id = "rbxassetid://71761080318953", Volume = 0.8, Speed = 1 }, -- souffle de la plongée, au plus fort quand l'écran devient noir
		HoleBoom = { Id = "rbxassetid://78356072455158", Volume = 0.55, Speed = 1 }, -- coup sourd quand l'écran se rouvre
		-- Arène libre (Sounds.exercise) : sons maison (art/sons/arene-libre), publiés au nom du groupe. Nom suivi de la
		-- force, de 1 à 3 : fonte, puis cristal en plus, puis synthé et grosses basses, à mesure des haltères.
		Exercise = {
			Orb1 = { Id = "rbxassetid://135319509034293", Volume = 0.24, Speed = 1 }, -- clic « Bien »
			Orb2 = { Id = "rbxassetid://118696403021149", Volume = 0.31, Speed = 1 },
			Orb3 = { Id = "rbxassetid://84379158969293", Volume = 0.34, Speed = 1 },
			Perfect1 = { Id = "rbxassetid://70561159462220", Volume = 0.35, Speed = 1 }, -- clic « Parfait », une note plus haut à chaque fois
			Perfect2 = { Id = "rbxassetid://90932895167548", Volume = 0.46, Speed = 1 },
			Perfect3 = { Id = "rbxassetid://74541946411289", Volume = 0.417, Speed = 1 },
			Fury1 = { Id = "rbxassetid://138885771330318", Volume = 0.55, Speed = 1 },
			Fury2 = { Id = "rbxassetid://85418515679265", Volume = 0.464, Speed = 1 },
			Fury3 = { Id = "rbxassetid://134620161543466", Volume = 0.443, Speed = 1 },
			-- Style dessin animé (art/haltere, sources sons.py) : une seule force, publiés au nom du groupe.
			Lift = { Id = "rbxassetid://117238660397774", Volume = 0.45, Speed = 1.122 }, -- chaque squat
			Pop = { Id = "rbxassetid://74665635499903", Volume = 0.18, Speed = 1 }, -- le bouton surgit
			Blast = { Id = "rbxassetid://120105375786271", Volume = 0.307, Speed = 1 }, -- bouton touché
			Level = { Id = "rbxassetid://123572574960786", Volume = 0.424, Speed = 1 }, -- nouvel haltère
			Music = { Id = "rbxassetid://71839331356754", Volume = 0.32, Speed = 1 }, -- en boucle
			MusicHot = { Id = "rbxassetid://75561226739514", Volume = 0.32, Speed = 1 }, -- en plus, en bonus
		} :: { [string]: { Id: string, Volume: number, Speed: number } },
		-- Musique de l'arène libre propre à chaque arène (nom : Themes), en deux couches comme Exercise.Music et MusicHot, qui
		-- jouent tant que les deux Id sont vides. 0,6 s par temps (Training.Free.Beat). Source : art/sons/afk.py.
		Afk = {
			AfkStade = { Id = "rbxassetid://113163111251992", Volume = 0.32, Speed = 1 },
			AfkStadeHot = { Id = "rbxassetid://84167711274396", Volume = 0.32, Speed = 1 },
			AfkForet = { Id = "rbxassetid://130413318986989", Volume = 0.32, Speed = 1 },
			AfkForetHot = { Id = "rbxassetid://89433887728023", Volume = 0.32, Speed = 1 },
			AfkNeon = { Id = "rbxassetid://104961288981607", Volume = 0.32, Speed = 1 },
			AfkNeonHot = { Id = "rbxassetid://119731891869098", Volume = 0.32, Speed = 1 },
			AfkColisee = { Id = "rbxassetid://116519491509853", Volume = 0.32, Speed = 1 },
			AfkColiseeHot = { Id = "rbxassetid://106360552130669", Volume = 0.32, Speed = 1 },
			AfkInferno = { Id = "rbxassetid://127645418037733", Volume = 0.32, Speed = 1 },
			AfkInfernoHot = { Id = "rbxassetid://139703540181414", Volume = 0.32, Speed = 1 },
		} :: { [string]: { Id: string, Volume: number, Speed: number } },
		-- Show des « Parfait » d'affilée (Controllers/PerfectParty). Source : art/sons/show.py.
		Show = {
			ShowStart1 = { Id = "rbxassetid://122787597752370", Volume = 0.32, Speed = 1 }, -- x10 à x40 : l'arène s'éteint
			ShowStart2 = { Id = "rbxassetid://95842784668925", Volume = 0.355, Speed = 1 }, -- x50 à x90
			ShowStart3 = { Id = "rbxassetid://133307111256531", Volume = 0.506, Speed = 1 }, -- x100 : la géante tombe à 0,65 s
			ShowPop = { Id = "rbxassetid://99104385722902", Volume = 0.21, Speed = 1 }, -- chaque mascotte
			ShowMiddle = { Id = "rbxassetid://108396045881475", Volume = 0.398, Speed = 1 }, -- celle du milieu, de x30 à x90
			ShowConfetti = { Id = "rbxassetid://114535633591020", Volume = 0.195, Speed = 1 }, -- dès x30
			ShowFountain = { Id = "rbxassetid://135653347358813", Volume = 0.084, Speed = 1 }, -- dès x60
			ShowEnd = { Id = "rbxassetid://111398130503612", Volume = 0.179, Speed = 1 }, -- les lumières reviennent
			ShowCheerStade = { Id = "rbxassetid://78679704061694", Volume = 0.304, Speed = 1 }, -- l'arène réagit (nom : Themes)
			ShowCheerForet = { Id = "rbxassetid://137215365349059", Volume = 0.229, Speed = 1 },
			ShowCheerNeon = { Id = "rbxassetid://100358225535026", Volume = 0.228, Speed = 1 },
			ShowCheerColisee = { Id = "rbxassetid://97112619124847", Volume = 0.263, Speed = 1 },
			ShowCheerInferno = { Id = "rbxassetid://137529417950102", Volume = 0.346, Speed = 1 },
		} :: { [string]: { Id: string, Volume: number, Speed: number } },
		-- Cartes bonus légendaires (Sounds.moment) : sons maison, sources art/sons/legendaires.py. Entendus par tout le
		-- serveur, moins fort chez les autres joueurs (Others : leur part du volume). Publiés au nom du groupe.
		Legendary = {
			Phoenix = { Id = "rbxassetid://92487303201086", Volume = 0.472, Speed = 1, Others = 0.45 }, -- renaissance
			EternalShield = { Id = "rbxassetid://122465110259389", Volume = 0.47, Speed = 1, Others = 0.2 }, -- la bulle arrive ou revient
			EternalBreak = { Id = "rbxassetid://76650967570025", Volume = 0.55, Speed = 1, Others = 0.2 }, -- elle bloque une balle
			ArenaKing = { Id = "rbxassetid://91406877062088", Volume = 0.55, Speed = 1, Others = 0.3 }, -- carte prise : la couronne descend
			AuraStorm = { Id = "rbxassetid://109074313666001", Volume = 0.46, Speed = 1, Others = 0.35 }, -- toutes les balles éclatent
		} :: { [string]: { Id: string, Volume: number, Speed: number, Others: number } },
		-- Ouverture d'un coffre (#172, Controllers/ChestOpening) : sons maison, sources art/sons/coffres.py.
		-- Sons d'art/sons/coffres, publiés au nom du groupe.
		Chest = {
			ChestLand = { Id = "rbxassetid://113545764126998", Volume = 0.51, Speed = 1 }, -- il touche le sol
			ChestKnock = { Id = "rbxassetid://140199245068899", Volume = 0.41, Speed = 1 }, -- chaque appui
			ChestNote = { Id = "rbxassetid://100137272160428", Volume = 0.14, Speed = 1 }, -- la note de l'appui, plus haute à chaque fois et avec la rareté
			ChestEvolve = { Id = "rbxassetid://131032718424274", Volume = 0.42, Speed = 1 }, -- il devient bleu ou violet
			ChestDawn = { Id = "rbxassetid://111367366153727", Volume = 0.85, Speed = 1 }, -- violet → or
			ChestEclipse = { Id = "rbxassetid://101774070414967", Volume = 0.62, Speed = 1 }, -- or → mythique
			ChestHush = { Id = "rbxassetid://135250719737746", Volume = 0.31, Speed = 1 }, -- souffle retenu, à partir d'épique
			ChestOpen1 = { Id = "rbxassetid://75592737062428", Volume = 0.65, Speed = 1 }, -- ouverture, du commun au mythique
			ChestOpen2 = { Id = "rbxassetid://119768623062348", Volume = 0.35, Speed = 1 },
			ChestOpen3 = { Id = "rbxassetid://112149040876716", Volume = 0.54, Speed = 1 },
			ChestOpen4 = { Id = "rbxassetid://140046638302298", Volume = 1.0, Speed = 1 },
			ChestOpen5 = { Id = "rbxassetid://88059825163888", Volume = 0.5, Speed = 1 },
			ChestCard = { Id = "rbxassetid://94199412128084", Volume = 0.42, Speed = 1 }, -- la carte se pose
		} :: { [string]: { Id: string, Volume: number, Speed: number } },
	},

	-- Animations des personnages (issue #62), jouées par Controllers/Animations. Speed : 2 = deux fois plus vite.
	-- Les animations doivent appartenir au groupe propriétaire du jeu, sinon Roblox refuse de les jouer en ligne.
	-- Hit, Eliminated, Victory : faites à la main (art/animations/Reactions.rbxm).
	Animations = {
		-- Gestes de Gwendal (27/12), publiés au nom du groupe.
		Run = { Id = "rbxassetid://114577946929226", Speed = 1 }, -- course, en boucle, calée sur 20 studs/s ; Speed non utilisé : Animate la règle
		Dash = { Id = "rbxassetid://86952165279728", Speed = 1 }, -- dash au sol et son dérapage
		-- Gestes en l'air : la pose de chute est tenue jusqu'au sol (Controllers/Jump les y arrête).
		Jump = { Id = "rbxassetid://100770774608293", Speed = 1 }, -- saut depuis le sol…
		JumpLeft = { Id = "rbxassetid://127836539752710", Speed = 1 }, -- …et le même de l'autre côté, un saut sur deux
		SaltoAvant = { Id = "rbxassetid://114622395706843", Speed = 1 }, -- double saut
		PasDAir = { Id = "rbxassetid://89256542494697", Speed = 1 }, -- dash en l'air
		Fall = { Id = "rbxassetid://110817497849777", Speed = 1 }, -- tombé d'un bord sans sauter
		Roll = { Id = "rbxassetid://134111211179389", Speed = 1 }, -- grande chute en courant (0,44 s)
		ReceptionSalto = { Id = "rbxassetid://87835470141872", Speed = 1 }, -- grande chute sans bouger
		Hit = { Id = "rbxassetid://130510878444368", Speed = 1 },
		Squat = { Id = "rbxassetid://104184615078406", Speed = 1 }, -- arène libre, en boucle (2 s, repère Rep)
		Curl = { Id = "rbxassetid://91097615742113", Speed = 1 }, -- arène libre du Néon, pareil (art/animations/Curl.json)
		Deadlift = { Id = "rbxassetid://110740552392089", Speed = 1 }, -- arène libre d'Inferno (art/animations/Deadlift.json)
		PushUp = { Id = "rbxassetid://109872141823331", Speed = 1 }, -- arène libre de la Forest (art/animations/PushUp.json)
		PullUp = { Id = "rbxassetid://86119122650622", Speed = 1 }, -- arène libre du Gladiateur (art/animations/PullUp.json)
		Eliminated = { Id = "rbxassetid://96383208339286", Speed = 1 }, -- dure ~1,9 s : couvre Round.EliminationDelay
		Victory = { Id = "rbxassetid://93632835484841", Speed = 1 },
		-- Figures de style (Gwendal, #91), en plus du dash, sur leur propre touche (Controllers/Figures).
		-- Au sol, la vitesse est recalculée pour finir à la réception du saut ; Speed sert si la durée est inconnue.
		JumpOverCourt = { Id = "rbxassetid://134146909079840", Speed = 1 }, -- vers l'avant
		RoueSautee = { Id = "rbxassetid://78761696027518", Speed = 1 }, -- sur le côté
	},
	-- Célébration de la mascotte du Stade (Controllers/Mascot), publiée au nom du groupe. Vide : elle ne bouge pas.
	MascotAnimation = "rbxassetid://79177233469691",
	-- Danse de César dans sa loge (Controllers/ScubaDance), publiée au nom du groupe. Vide : il reste debout.
	CesarAnimation = "rbxassetid://106035137075540",

	-- Coffre gratuit au bout du parcours du ciel, une seule fois (Systems/SkyTrial). Coins : pour celui qui a déjà
	-- tout ce qu'il contient. Provisoire, à valider avec Gwendal.
	SkyTrial = { Chest = "LegendaryChest", Coins = 1500 },

	-- Roue d'emotes : Free emplacements offerts, puis un prix en pièces par emplacement en plus (5 en tout au plus,
	-- Util/Equipped.EMOTE_SLOTS). Prix provisoires, à fixer avec Gwendal.
	EmoteSlots = { Free = 3, Prices = { 2000, 6000 } },

	-- Emotes de la boutique (#160), jouées par Controllers/Emotes : Intro une fois, puis Loop tant que le joueur ne bouge pas.
	-- Faites par art/emotes/exporter.py, publiées par le groupe.
	Emotes = {
		PeaceSign = { Loop = "rbxassetid://80995982838727" },
		Clap = { Loop = "rbxassetid://114705536164542" },
		LetsGo = { Loop = "rbxassetid://138351466543234" },
		StadiumWave = { Loop = "rbxassetid://109669608798173" },
		Facepalm = { Intro = "rbxassetid://77465615555434", Loop = "rbxassetid://94557328050495" },
		Jawline = { Loop = "rbxassetid://83140791734058" },
		DustOff = { Loop = "rbxassetid://96001046958501" },
		TooCool = { Intro = "rbxassetid://72882985379016", Loop = "rbxassetid://85112324991833" },
		HypeHorn = { Loop = "rbxassetid://132815175564266" },
		VillainArc = { Intro = "rbxassetid://78360787411888", Loop = "rbxassetid://90764201263628" },
		AboveYou = { Intro = "rbxassetid://75571950734544", Loop = "rbxassetid://80876082171599" },
		AuraFarmer = { Loop = "rbxassetid://122685491856689" },
		PowerUp = { Intro = "rbxassetid://116250195965548", Loop = "rbxassetid://95554514597204" },
		DontLookBack = { Intro = "rbxassetid://112977073453434", Loop = "rbxassetid://73137685000702" },
		Untouchable = { Intro = "rbxassetid://139180132261326", Loop = "rbxassetid://75805092869962" },
		Checkmate = { Intro = "rbxassetid://73205043946973", Loop = "rbxassetid://119639588643478" },
		CleanCut = { Intro = "rbxassetid://102120555390719", Loop = "rbxassetid://86550421847801" },
		-- Celles des grandes auras, à leur nom : données avec l'aura (Shared/Util/Equipped), faites par art/auras/emotes.py.
		KingsAura = { Loop = "rbxassetid://119189832356532" },
		JadeDragon = { Loop = "rbxassetid://73832662233198" },
		Puppeteer = { Loop = "rbxassetid://117830516978804" },
		EclipseAura = { Loop = "rbxassetid://133634668256053" },
		Unbreakable = { Loop = "rbxassetid://121163792704031" },
	} :: { [string]: { Intro: string?, Loop: string } },

	-- Styles de figures de la boutique (#160) : les 2 mêmes figures, avec une autre animation (art/figures).
	-- Mêmes durées et mêmes repères que les figures de base : Figures.Airborne et le serveur ne changent pas.
	-- Id vide = pas encore publiée : la figure de base est jouée.
	FigureStyles = {
		Shinobi = { JumpOverCourt = "rbxassetid://136398673711614", RoueSautee = "rbxassetid://128197593770063" },
		FreeRunner = { JumpOverCourt = "rbxassetid://120444244310768", RoueSautee = "rbxassetid://132771225150777" },
		BBoy = { JumpOverCourt = "rbxassetid://138216572761075", RoueSautee = "rbxassetid://133924723155691" },
		PerfectTen = { JumpOverCourt = "rbxassetid://137741845945662", RoueSautee = "rbxassetid://113111739206047" },
		CrashDummy = { JumpOverCourt = "rbxassetid://107313201650447", RoueSautee = "rbxassetid://127973877860730" },
		MartialSpirit = { JumpOverCourt = "rbxassetid://89171832970420", RoueSautee = "rbxassetid://127816655783945" },
		PrimaDonna = { JumpOverCourt = "rbxassetid://133491709772440", RoueSautee = "rbxassetid://119315277358216" },
		ZeroGravity = { JumpOverCourt = "rbxassetid://118729911248712", RoueSautee = "rbxassetid://111013558844056" },
		Showstopper = { JumpOverCourt = "rbxassetid://127396004358781", RoueSautee = "rbxassetid://74573805004025" },
		SkySurfer = { JumpOverCourt = "rbxassetid://112566702383737", RoueSautee = "rbxassetid://135723106458763" },
		TigerInstinct = { JumpOverCourt = "rbxassetid://122931069960956", RoueSautee = "rbxassetid://80376344673429" },
		TotalEclipse = { JumpOverCourt = "", RoueSautee = "" }, -- gestes refaits le 26/12 : à publier de nouveau
		Valkyrie = { JumpOverCourt = "rbxassetid://76599315021810", RoueSautee = "rbxassetid://96368748642174" },
		Matador = { JumpOverCourt = "rbxassetid://96439294883271", RoueSautee = "rbxassetid://125756817756103" },
	} :: { [string]: { [string]: string } },

	-- Figures (#91) : clic gauche ou E au clavier, Y à la manette, bouton rond sur mobile, au sol seulement : un bond qui porte loin
	-- (Controllers/Figures). En l'air, la touche ne fait rien : le pas d'air est l'animation du dash en l'air (GAME.md).
	Figures = {
		Cooldown = 1, -- secondes entre deux figures
		-- Bond de figure : gravité réduite (fraction de la normale) et élan horizontal, à la hauteur d'un saut.
		-- 0,74 et 30 : ~0,6 s en l'air, ~18 studs (plus réactif que 0,35 et 22 : 0,87 s pour la même arrivée).
		-- Garder Speed au plus à la marche × 1,5 (Movement.SpeedTolerance : 20 × 1,5 = 30), sinon le contrôle des
		-- déplacements prendrait une suite de figures pour de la triche.
		Gravity = 0.74,
		Speed = 30, -- studs/s
		RecoverySpeed = 2, -- vitesse de l'animation une fois au sol (Impact → fin) : on se relève vite
		-- Serveur (Systems/Figures) : la figure dure Window s après Figure() (bond ~0,6 s + délai réseau). Pendant ce
		-- temps, le joueur en l'air est touché sur le corps de l'animation, membre par membre (Shared/FigurePoses).
		Window = 0.8, -- toujours plus court que Cooldown × 0,9 (sinon un tricheur la garderait active sans trou)
		-- Partie en l'air de chaque figure (repères Saut et Impact de l'animation, en s) : elle est jouée pendant le
		-- bond, à la vitesse qui la fait durer exactement le temps en l'air (~1,35).
		Airborne = {
			JumpOverCourt = { Takeoff = 0.2, Impact = 1 },
			RoueSautee = { Takeoff = 0.73, Impact = 1.57 },
		},
	},

	-- Contrôle des déplacements par le serveur (Systems/Movement). Généreux : le lag fait des positions en à-coups.
	Movement = {
		SampleInterval = 0.5, -- secondes entre deux vérifications
		SpeedTolerance = 1.5, -- vitesse de marche × 1,5
		Margin = 6, -- studs en plus, à chaque vérification et au bord de l'arène
		-- studs au-dessus du sol : HumanoidRootPart debout ~3, + saut 6,5, + double saut 8,5, + dash en l'air 1,5
		-- = ~19,5, + marge (décor, grands avatars)
		MaxHeight = 22,
		MinHeight = 0, -- debout, la HumanoidRootPart est ~3 au-dessus du sol : en dessous de 0, on est sous le sol
		-- Secondes de marche qu'un joueur figé par le lag peut rattraper d'un coup.
		-- ponytail: un joueur immobile peut donc faire un bond unique de ~51 studs (20 × 1,5 × 1,5 + 6 ≈ 51) ; sa vitesse
		-- moyenne reste bornée. Pour aller plus loin : comparer aux positions intermédiaires envoyées par le client.
		CatchUpTime = 1.5,
		GraceTime = 1, -- secondes sans contrôle après une réapparition ou une téléportation par le serveur
		StrikesBeforeLock = 3, -- fautes d'affilée avant de reprendre la main sur le personnage…
		LockTime = 2, -- …pendant ce temps (le serveur le fige)
	},

	-- Pièces gagnées pendant une Coupe (GAME.md, section 7), sauvegardées par Systems/PlayerData.
	Coins = {
		PerWave = 10, -- par vague survécue
		Milestones = { [5] = 25, [10] = 50, [15] = 100, [20] = 175, [25] = 400 }, -- en plus, à ces vagues
		-- Bonus de pièces : ils s'additionnent (jamais multipliés entre eux), et le total s'arrête à MaxMultiplier.
		PiggyBank = 0.2, -- par carte Tirelire
		ArenaKing = 1, -- Roi de l'arène
		Pass = 1, -- game pass « Pièces x2 » (Shared/Robux)
		Group = 0.1, -- membre du groupe Roblox du jeu
		MaxMultiplier = 2.5,
	},

	-- Récap de fin de Coupe (Controllers/RunSummary) : paliers de chaque ligne de statistique, du plus facile au plus dur
	-- { Bronze, Argent, Or, Aura, Mythique }. Une ligne qui atteint un palier s'anime, de plus en plus fort.
	-- Une Coupe complète = 25 vagues (5 arènes × 5). Hits : moins c'est mieux (au plus ce nombre de touches), noté
	-- seulement pour une Coupe gagnée. Score : aussi en direct pendant la partie (Controllers/HUD). Arena : rang de l'arène atteinte (1 à 5), 6 = Coupe gagnée.
	Recap = {
		Tiers = {
			Time = { 120, 300, 600, 900, 1100 }, -- secondes
			Wave = { 5, 10, 15, 20, 25 },
			Arena = { 2, 3, 4, 5, 6 },
			Score = { 10000, 25000, 50000, 100000, 200000 }, -- Mythique : près du record du jeu (216 000 le 30/12/2026)
			XP = { 5000, 15000, 40000, 80000, 150000 },
			Coins = { 75, 175, 325, 500, 1000 },
			BestCombo = { 20, 50, 90, 130, 175 },
			Grazes = { 20, 50, 100, 175, 250 },
			Figures = { 5, 15, 30, 50, 80 },
			Dashes = { 10, 30, 60, 100, 150 },
			Jumps = { 20, 50, 100, 175, 250 },
			Hits = { 6, 4, 2, 1, 0 },
			Cards = { 3, 6, 10, 15, 20 },
		} :: { [string]: { number } },
	},

	-- Score d'une Coupe (GAME.md, section 7), calculé par Server.Systems.Score.
	Score = {
		PerWave = 1000, -- par vague survécue
		PerFigureCombo = 10, -- figure validée (esquive en figure) : ça × le combo en cours
		PerHeartAtEnd = 500, -- vague finale survécue : par cœur restant
		-- Combo compté au plus pour une figure : un tricheur qui colle aux balles ne fait pas exploser le classement
		-- mondial du meilleur score (Systems/Leaderboards).
		MaxFigureCombo = 50,
	},

	-- Classements mondiaux du hub (GAME.md, sections 4 et 7), Server.Systems.Leaderboards et Controllers/Leaderboards.
	Leaderboards = {
		RefreshSeconds = 60, -- hub : relecture des classements Roblox, partagée par tout le serveur
		WaveSeconds = 30, -- vagues infinies : une arène relue à chaque fois (Roblox limite les lectures par minute)
		SwapSeconds = 10, -- panneau : alterne semaine / tous les temps
		Shown = 10, -- lignes affichées sur un panneau
		Ranked = 100, -- au-delà, « pas encore dans le top 100 »
	},

	-- Niveau du joueur (GAME.md, section 7) : XP sauvegardée par Server.Systems.PlayerData, courbe dans Util/Level.
	Level = {
		-- XP d'une Coupe = son score × ce nombre, selon l'arène où elle s'arrête (rang dans Arena.Order).
		ArenaMultiplier = { 1, 2, 3, 4, 5 },
		WinMultiplier = 6, -- Coupe gagnée
		FriendBonus = 0.1, -- un ami Roblox sur le même serveur : +10 % d'XP (Systems/Friends)
		First = 5000, -- XP du niveau 1 au niveau 2…
		Step = 500, -- …puis ça de plus à chaque niveau (2 → 3 : 5 500 ; 499 → 500 : 254 000)
		Max = 500,
		Team = 150, -- niveau de départ des comptes de l'équipe en mode joueur (Server.Testers) ; en mode admin : Max
		-- Au niveau Max : vitesse, saut, longueur et recharge du dash, chances d'épique et légendaire améliorées de 15 %.
		-- En ligne droite : +0,03 % par niveau (Util/Level.boost, appliqué par Systems/Bonuses).
		MaxBoost = 0.15,
		-- Combo : +1 point par esquive tous les ComboEvery niveaux, soit +5 au niveau Max (Util/Level.combo).
		ComboEvery = 100,
		-- Paquet de pièces tous les Every niveaux : First au premier, Step de plus à chaque fois, Max au plus.
		Coins = { Every = 5, First = 200, Step = 100, Max = 1000 },
	},

	-- Entraînement dans les arènes (#224), Server.Systems.Training. Seulement de l'XP, jamais de pièces ni de succès.
	Training = {
		-- AFK FARM (arène libre) : XP par minute, chiffres de Paul (30/12/2026).
		AfkPerMinute = { Sport = 1000, Forest = 2000, Neon = 3000, Gladiator = 4000, Inferno = 5000 } :: { [string]: number },
		-- Vagues infinies : même XP qu'une Coupe (score × Level.ArenaMultiplier de l'arène). Au-delà de Endless.FromWave,
		-- ce multiplicateur monte de EndlessBonus (comme ×5 → ×6 pour une Coupe gagnée en Inferno).
		EndlessBonus = 1,
		EndDuration = 20, -- après une défaite, sans clic sur REJOUER : retour au hub
		StepSeconds = 30, -- l'XP AFK est versée, et le temps de jeu compté, toutes les 30 s
		DailySeconds = 3600, -- payées par jour et par activité ; ensuite on peut continuer, sans XP
		-- Vagues infinies : après FromWave, chaque vague tire plus souvent et plus vite, jusqu'aux plafonds.
		-- Arène libre : une répétition toutes les RepSeconds s avec le premier haltère, de plus en plus
		-- vite jusqu'à RepFastest s avec le dernier ; le matériel change à chaque palier (Util/Reps).
		-- Arenas : arènes dont l'exercice est prêt (son animation est dans Animations) ; les autres disent « BIENTÔT ».
		Free = {
			Arenas = { Sport = "Squat", Forest = "PushUp", Neon = "Curl", Gladiator = "PullUp", Inferno = "Deadlift" } :: { [string]: string },
			-- Objets hauts (ou charges pendues bas) : recul de caméra en plus, par stud entre la prise et leur centre.
			CameraRise = { Forest = 1.4, Neon = 1.4, Gladiator = 1.3, Inferno = 1 } :: { [string]: number },
			-- Recul maximum, en studs, pour rester dans l'arène avec un objet plus large qu'elle (l'île du dernier palier).
			CameraMax = { Inferno = 60 } :: { [string]: number },
			-- Objet plus grand que l'arène : dès ce Tier (0 = premier), le joueur s'entraîne sur un rocher de Height studs, et
			-- son objet passe au-dessus des tribunes. Le géant et ce qui vole (Hide : début de leur nom) disparaissent, chez lui seulement.
			Giant = {
				Inferno = { Tier = 59, Height = 16, Hide = { "Inferno_Vampire", "Inferno_Bat" } },
			} :: { [string]: { Tier: number, Height: number, Hide: { string } } },
			RepSeconds = 2,
			RepFastest = 1,
			-- Poids affichés, sans effet sur la progression : { numéro de l'objet, kilos } pour quelques repères de chaque
			-- arène, les autres sont calculés entre les deux (Util/Reps.weight). Un objet change de rang : revoir ses repères.
			Weights = {
				Sport = { { 1, 40 }, { 42, 1200 }, { 60, 5000 } }, -- des haltères, du bois à l'aura suprême
				-- gland géant, rocher, dolmen, cercle de pierres, grande cascade, montagne, la forêt entière
				Forest = {
					{ 1, 40 },
					{ 22, 6000 },
					{ 25, 40000 },
					{ 43, 1e6 },
					{ 49, 5e7 },
					{ 52, 5e9 },
					{ 60, 1e11 },
				},
				-- kettlebell, moteur, piano, food truck, métro, grande roue, gratte-ciel, pyramide, planète
				Neon = {
					{ 1, 24 },
					{ 10, 200 },
					{ 30, 500 },
					{ 32, 3500 },
					{ 37, 40000 },
					{ 46, 2.1e6 },
					{ 53, 3.7e8 },
					{ 56, 6e9 },
					{ 60, 1e11 },
				},
				-- amphore pleine, éléphant, colonne Trajane, Colisée, Rome
				Gladiator = { { 1, 50 }, { 28, 6000 }, { 44, 1.1e6 }, { 58, 2.4e8 }, { 60, 1e11 } },
				-- chaudron, moto, monster truck, train, tour de l'horloge, cathédrale, les Enfers
				Inferno = {
					{ 1, 60 },
					{ 18, 250 },
					{ 32, 5500 },
					{ 36, 100000 },
					{ 49, 8.7e6 },
					{ 56, 2e8 },
					{ 60, 1e11 },
				},
			} :: { [string]: { { number } } },
			-- À l'écran, les squats suivent la musique (art/haltere/sons.py) : un tous les SquatBeats temps de Beat s, et
			-- deux fois plus vite en bonus. Elle accélère avec les haltères, jusqu'à TempoMax.
			Beat = 0.6,
			SquatBeats = 2,
			TempoMax = 1.2,
			-- Heures pour tout débloquer sans cliquer (Gwendal, 27/12/2026), environ moitié moins en touchant tout.
			Hours = { Sport = 4, Forest = 6, Neon = 8, Gladiator = 10, Inferno = 12 } :: { [string]: number },
			-- Courbe des répétitions à atteindre pour chaque nouvel haltère (le premier est donné), de plus en plus longs.
			-- Util/Reps.tiers la réduit pour tenir dans Hours : lire les paliers d'une arène là-bas, jamais ici.
			-- Ne jamais allonger une arène déjà en ligne : des joueurs reperdraient des objets. Haltères :
			-- Controllers/ExerciseGear et Texts.Training.Gear.
			-- stylua: ignore
			Tiers = {
				10, 25, 45, 70, 100, 135, 175, 220, 270, 325, 385, 450,
				520, 595, 675, 760, 850, 945, 1050, 1200, 1400, 1650, 1950, 2300,
				2700, 3150, 3650, 4200, 4800, 5450, 6150, 6900, 7700, 8550, 9450, 10400,
				11400, 12500, 13700, 15000, 16400, 17900, 19500, 21200, 23000, 24900, 26900, 29000,
				31200, 33500, 35900, 38400, 41000, 43700, 46500, 49400, 52400, 55500, 58700,
			},
			-- Orbes à cliquer (Controllers/ExerciseGame), rares pour rester AFK : HitReps répétitions en plus par orbe ;
			-- tous les FuryHits, le mode furie : FurySeconds s à FurySpeed fois la vitesse,
			-- chaque levée comptant FuryGain fois. L'XP ne change pas.
			HitEvery = { 10, 15 }, -- secondes entre deux orbes, au hasard
			HitReps = 3,
			StreakMax = 5, -- « Parfait » d'affilée : une répétition de plus à chaque fois, jusqu'à 5 de plus
			FuryHits = 5,
			FurySeconds = 10,
			FurySpeed = 2,
			FuryGain = 2,
			-- Pub facultative contre une part (Share) de l'haltère en cours (Systems/ExerciseAd). Product : id du produit
			-- à créer sur le Creator Hub ; 0 = pas de pub. Secondes : avant la 1re proposition, entre deux, à l'écran.
			Ad = { Product = 0, Share = 0.15, First = 180, Every = 420, Stay = 30 },
			IdleWarning = 900, -- s sans toucher à rien : message (Roblox déconnecte à 1 200)
		},
		Endless = { FromWave = 25, IntervalFactor = 0.93, MinInterval = 0.3, SpeedStep = 2, MaxSpeed = 110 },
	},

	-- Arène (GAME.md, section 2). Le centre vient de Workspace.Arena.Floor s'il existe.
	Arena = {
		Radius = 30, -- studs, seulement sans carte : sinon le rayon est lu sur Workspace.Arena.Floor (sol rond)
		-- Ordre des arènes (#72), une toutes les 5 vagues. Chacune est un Model de ServerStorage.Arenas nommé par son Theme.
		Order = { "Sport", "Forest", "Neon", "Gladiator", "Inferno" },
		-- Découvertes plus longues, le temps de passer devant les personnages du décor (Controllers/Cinematic). Par Theme.
		RevealDuration = { Forest = 7, Neon = 9, Gladiator = 11, Inferno = 10.5 } :: { [string]: number },
		BlackHoleHeight = 45, -- trou noir de la transition, au-dessus du centre du sol
		-- Canons actifs si Workspace.Arena n'a pas d'attribut CannonCount (chaque arène a le sien).
		-- Sert aussi pour les canons provisoires en cercle tant que la carte n'a pas Arena.Cannons.
		CannonCount = 4,
	},

	-- Canons et balles (GAME.md, section 3). Distances en studs.
	Balls = {
		Radius = 1.5, -- balle de 3 studs : doit correspondre au modèle Assets.BallNormal
		ChestHeight = 3, -- départ des balles normales (bouche du canon), et hauteur visée au minimum
		-- Balles en l'air : partent de la bouche et montent jusqu'à cette hauteur au-dessus du joueur (tête à ~5) :
		-- elles touchent celui qui saute.
		HighHeight = 7.5,
		HighChance = 0.3, -- part des balles normales tirées en l'air
		RollingDrop = 6, -- la roulante tombe de la bouche du canon et touche le sol à cette distance
		WarningTime = 0.5, -- le canon s'allume avant de tirer
		LynxTime = 0.2, -- bonus Œil de lynx : le canon s'allume d'abord pour sa cible seule, ce temps-là en plus
		MaxInAir = 20, -- plafond pour rester fluide sur mobile
		-- Corps du joueur vu par le serveur : un segment vertical autour de la HumanoidRootPart.
		BodyRadius = 1,
		BodyBelow = 3, -- des pieds…
		BodyAbove = 2, -- …jusqu'à la tête
		-- Zone de touche de la balle réduite d'autant (rayon 1,5 affiché, 0,6 compté) : décalage réseau, et un jeu
		-- d'esquive indulgent pour de jeunes joueurs (décision de Paul, 29/12/2026 : 0,7 → 0,9). Toujours moins que le
		-- plus petit Radius de Kinds (1), sinon la rapide ne touche plus.
		HitTolerance = 0.9,
		-- Balles qui diffèrent de la normale : Radius = rayon compté (et celui du modèle), Speed = multiple de la vitesse
		-- de la vague, ViewScale = agrandissement à l'écran seulement (la zone de touche ne change pas).
		Kinds = {
			Fast = { Radius = 1, Speed = 1.3, ViewScale = 1.25 }, -- 2,5 studs à l'écran : à 2, on la voyait mal
			Big = { Radius = 2, Speed = 0.6 }, -- lente, se saute (plus grosse, des enfants n'y arrivent pas)
		} :: { [string]: { Radius: number, Speed: number, ViewScale: number? } },
		SalvoAngle = 15, -- degrés entre deux balles d'une salve
		-- Couleurs par défaut, tant que le modèle Assets.Ball<Type> n'existe pas.
		Colors = {
			Normal = Color3.fromRGB(255, 85, 85),
			Rolling = Color3.fromRGB(255, 200, 40),
			Fast = Color3.fromRGB(80, 230, 255),
			Big = Color3.fromRGB(170, 80, 255),
			Bounce = Color3.fromRGB(90, 230, 90),
		},
	},

	-- Difficulté des vagues (GAME.md, section 6). Utilisé par Shared.Util.Difficulty.
	Difficulty = {
		StartInterval = 1.8, -- secondes entre deux tirs en vague 1 (1 joueur)
		IntervalStep = 0.1, -- tirs plus rapprochés à chaque vague
		CapWave = 10, -- après cette vague, cadence et vitesse ne bougent plus
		StartSpeed = 40, -- vitesse des balles en vague 1, en studs/s
		SpeedStep = 1.5, -- vitesse en plus à chaque vague
		ExtraShotsPerPlayer = 0.25, -- +25 % de tirs par joueur vivant en plus
		RollingFromWave = 3,
		RollingChance = 0.3,
		DoubleShotFromWave = 5,
		DoubleShotChance = 0.2,
		DoubleShotStepAfterCap = 0.02, -- par vague au-delà de CapWave
		DoubleShotMaxChance = 0.5,
		-- Une nouveauté par arène (public dès 6 ans) : rapide en arène 2, grosse en 3, rebond en 4, salve en 5.
		FastFromWave = 6,
		FastChance = 0.2,
		BigFromWave = 11,
		BigChance = 0.15,
		BounceFromWave = 16,
		BounceChance = 0.15,
		-- Inferno : la seule arène vraiment dure.
		InfernoFromWave = 21,
		SalvoChance = 0.2, -- salve de 3 balles en éventail (remplace un tir simple)
		InfernoInterval = 0.85, -- temps entre deux tirs × ça
		InfernoSpeed = 4, -- studs/s en plus
	},
}
