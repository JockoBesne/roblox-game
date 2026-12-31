--!strict
-- Liste unique des RemoteEvents du jeu, avec leur sens.
-- Ajouter un remote = une ligne ici + le type de son message dans Types.luau. Seul le chef technique y touche.
-- Ce qui doit toujours être connu (phase de la manche, vies, pièces) passe par des attributs, pas par un remote :
-- voir Types.luau.

export type Name =
	"BallFired"
	| "BallPopped"
	| "BonusOffer"
	| "CannonWarning"
	| "Admin"
	| "AdminShow"
	| "Dash"
	| "Figure"
	| "ChooseBonus"
	| "LeaveQueue"
	| "Replay"
	| "EnterTraining"
	| "LeaveMatch"
	| "ExerciseHit"
	| "FindTreasure"
	| "WatchAd"
	| "DrawBall"
	| "ThrowBall"
	| "Predict"
	| "TribuneThrown"
	| "Buy"
	| "Equip"
	| "Unequip"
	| "SetEmote"
	| "BuyEmoteSlot"
	| "PlayAgain"
	| "SaveSettings"
	| "EquipTitle"
	| "SetShowcase"
	| "SetBorder"
	| "ClaimGift"
	| "ClaimChallenge"
	| "BuyPass"
	| "ClaimPass"
	| "ClaimPassAll"
	| "OpenChest"
	| "ChestOpened"
	| "MythicFound"
	| "Tutorial"
	| "Revive"
export type Direction = "ToClient" | "ToServer"

local directions: { [Name]: Direction } = {
	BallFired = "ToClient", -- une balle part, à tous
	BallPopped = "ToClient", -- une balle a touché un joueur et éclate, à tous (id, position)
	BonusOffer = "ToClient", -- les 3 cartes proposées, au joueur concerné
	CannonWarning = "ToClient", -- bonus Œil de lynx : un canon te vise, à toi seul (muzzle, couleur)
	Admin = "ToServer", -- menu admin (Systems/Admin) : pouvoir et valeur, refusé à tout autre compte que Testers
	AdminShow = "ToClient", -- effet ou message lancé par un admin, à tous (sorte, valeur)
	Dash = "ToServer", -- le joueur dashe
	Figure = "ToServer", -- le joueur lance une figure au sol (clic gauche ou E)
	ChooseBonus = "ToServer", -- le joueur choisit une carte
	LeaveQueue = "ToServer", -- hub : le joueur quitte la file d'attente (bouton « Quitter »)
	DrawBall = "ToServer", -- partie : en tribune, tirer sa balle au sort (une fois par arène)
	ThrowBall = "ToServer", -- partie : en tribune, lancer la balle en main vers un point de l'arène
	Predict = "ToServer", -- partie : en tribune, pronostic du gagnant
	TribuneThrown = "ToClient", -- une balle de tribune part, à tous
	Replay = "ToServer", -- partie : un éliminé ou un spectateur repart au hub, dans la file (bouton « Rejouer »)
	EnterTraining = "ToServer", -- hub : partir s'entraîner dans une arène débloquée, vagues infinies ou arène libre (carte du portail)
	LeaveMatch = "ToServer", -- partie : repartir au hub sans la file : entraînement, éliminé ou spectateur (bouton HUB)
	ExerciseHit = "ToServer", -- arène libre : un orbe cliqué (parfait ou non)
	FindTreasure = "ToServer", -- arène libre : l'objet caché de l'arène touché (trophée Treasure Hunter)
	WatchAd = "ToServer", -- arène libre : voir la pub proposée (carte « +15 % »)
	Buy = "ToServer", -- hub : acheter un objet de la boutique en pièces
	Equip = "ToServer", -- hub : équiper un objet possédé
	Unequip = "ToServer", -- hub : retirer l'objet équipé d'une catégorie (ou d'un emplacement d'emote)
	SetEmote = "ToServer", -- hub : mettre une emote possédée dans un emplacement de la roue
	BuyEmoteSlot = "ToServer", -- hub : acheter l'emplacement d'emote suivant, en pièces
	PlayAgain = "ToServer", -- hub : bouton « PLAY AGAIN » du récap, entrer dans la file d'attente
	SaveSettings = "ToServer", -- hub et partie : le joueur ferme le menu Réglages (JSON : touches, volume, affichage)
	EquipTitle = "ToServer", -- hub : porter le titre d'un succès débloqué
	SetShowcase = "ToServer", -- hub : mettre un succès débloqué en vitrine sur sa carte
	SetBorder = "ToServer", -- hub : choisir la bordure de sa carte ou de sa barre d'XP
	ClaimGift = "ToServer", -- hub : récupérer le cadeau de connexion du jour
	ClaimChallenge = "ToServer", -- hub : récupérer la récompense d'un défi du jour réussi
	BuyPass = "ToServer", -- hub : acheter la voie Or du passe de saison, en pièces
	ClaimPass = "ToServer", -- hub : récupérer une case du passe (palier, voie Or ou non)
	ClaimPassAll = "ToServer", -- hub : récupérer toutes les cases prêtes du passe
	OpenChest = "ToServer", -- hub : acheter et ouvrir un coffre en pièces
	ChestOpened = "ToClient", -- ce que contenait le coffre, au joueur concerné
	Tutorial = "ToServer", -- hub : étape du tuto passée (Shared/Tutorial.steps)
	Revive = "ToServer", -- partie : seconde chance, payer (true) ou refuser (false)
	MythicFound = "ToClient", -- un autre joueur a gagné un mythique dans un coffre
}

return directions
