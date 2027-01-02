--!strict
-- Contenu des messages et de l'état partagé entre serveur et clients.
-- Les heures (`endsAt`, `firedAt`) sont en temps serveur : workspace:GetServerTimeNow().

-- Lobby → Starting (« Prêt… Partez ! ») → Intro (« Vague N ») → Wave → Pause → Intro … (Transition → Reveal toutes les
-- 5 vagues) → End (récap, puis retour au hub)
export type Phase = "Lobby" | "Starting" | "Intro" | "Wave" | "Pause" | "End" | "Transition" | "Reveal" | "Free"
export type BallKind = "Normal" | "Rolling" | "Fast" | "Big" | "Bounce"

-- État durable : des attributs écrits par le serveur seul, qui arrivent d'eux-mêmes chez tous les joueurs,
-- y compris ceux qui rejoignent en cours de manche. Côté client : GetAttribute + GetAttributeChangedSignal.
--   Manche, sur ReplicatedStorage : Phase (Phase), Wave (number), Won (boolean : vague finale survécue, en End),
--     LastSurvivor (number : userId du dernier survivant, 0 = personne) et Player Crown (boolean) : Systems/Crown,
--                                    Arena (number : rang de l'arène en cours dans Config.Arena.Order),
--                                    FlyoverEndsAt (number, temps serveur, en Lobby seulement : qui arrive après est
--                                    un retardataire, sans cinématique),
--                                    EndsAt (number ; math.huge = salle d'attente sans joueur, pas de compte à
--                                    rebours). EndsAt est écrit en dernier et change à chaque étape : écouter
--                                    EndsAt suffit, les autres attributs sont déjà à jour.
--   Joueur, sur chaque Player :      Lives (number), MaxLives (number), Coins (number), Alive (boolean : joue la
--                                    manche en cours sans être éliminé ; écrit par Round seul, les vies appellent
--                                    Round.eliminate), InvincibleUntil (number, temps serveur : fin de
--                                    l'invincibilité après une touche ; le client fait clignoter le personnage),
--                                    ReviveUntil (number, temps serveur : à terre, seconde chance proposée
--                                    jusque-là ; 0 = non),
--                                    Shield (boolean : Bouclier bulle prêt), CoinMultiplier (number : Tirelire),
--                                    GroupMember (boolean : dans le groupe Roblox du jeu, +10 % de pièces),
--                                    DashCooldown, DashStored, DashSince, DashingUntil (voir Systems/Dash),
--                                    FigureUntil (number, temps serveur : fin de la figure ; voir Systems/Figures),
--                                    LastTrickAt (number, temps serveur : dernière esquive en figure, Systems/Combo),
--                                    Bonuses (string : JSON id → cumul des bonus pris pendant la manche),
--                                    Combo (number), ComboUntil (number, temps serveur ; voir Systems/Combo),
--                                    effets des bonus (InvincibleBonus, Ghost, Phoenix, ArenaKing,
--                                    LongBreath, Grazer, Lynx, DashDistance, JumpBonus, DashCharges, LevelBoost (0 à 0,15, niveau),
--                                    Recovery, EternalShield, StyleMagnet, SafetyNet, Artist, AuraBubble,
--                                    Pact, AuraStorm ; voir Systems/Bonuses), MomentumUntil, ShockwaveAt, FlawlessAt,
--                                    AuraStormAt (number, temps serveur : fin de l'Élan, dernier effet de ces
--                                    cartes ; voir Systems/CardReactions), RecoveryAt et ShieldAt
--                                    (number, temps serveur : retour d'un cœur du bonus Récupération, de la bulle
--                                    du Bouclier éternel ; 0 = rien en cours ; Systems/Lives),
--                                    Joker et Joker2 (string : ids des épiques ou légendaires tenues, "" = case vide)
--   Hub, sur chaque Player :         InQueue (boolean : dans la file), QueueCount (number : joueurs de son groupe),
--                                    QueueEndsAt (number, temps serveur : départ de son groupe ; les deux ne valent que
--                                    si InQueue), TravelFailedAt (number, temps serveur : un départ a raté). Voir Systems/Queue.
--   Hub, sur ReplicatedStorage :     Panneau d'infos (#175), EventName (string, "" = pas d'évènement),
--                                    EventStart et EventEnd (number, heure Unix en secondes, 0 = pas d'évènement ; comparer
--                                    avec workspace:GetServerTimeNow()). Restent en place après la fin. Une date peut changer sans le
--                                    nom : relire les trois à chaque seconde. Réglés sur le Creator Hub : Systems/LiveEvent.
--   Partie, sur chaque Player :      ReplayFailedAt (number, temps serveur : le retour au hub a raté, le bouton
--                                    « Rejouer » revient ; voir Systems/HubReturn).
--   Entraînement (#224) :             Training (boolean, ReplicatedStorage : ce serveur sert aux vagues infinies) ;
--                                    TrainingRun (string, Player : JSON du récap, type Run de Systems/Training, écrit
--                                    à la fin, absent pendant la partie) ; au hub, TrainingFailedAt (number, Player,
--                                    temps serveur : le départ a raté ; Systems/TrainingGate).
--   Arène libre (phase Free), Player : ExerciseReps (number : répétitions sauvegardées dans cette arène), ExerciseSince
--                                    (number, temps serveur d'où compter les suivantes ; absent à l'arrêt),
--                                    ExerciseXP (number : XP gagnée ici depuis l'arrivée), ExerciseLimit (boolean :
--                                    limite d'XP du jour atteinte), ExerciseEnergy (number : orbes dans la jauge),
--                                    ExerciseFury (number, temps serveur : fin du mode furie) ; Systems/Exercise.
--                                    ExerciseBoost (number : répétitions données par des pubs) ; Systems/ExerciseAd.
--   Hub et partie, sur chaque Player : CoinPass (boolean : a le game pass « Pièces x2 », Systems/Purchases),
--                                    FriendBoost (boolean : un ami sur le serveur, +10 % d'XP, Systems/Friends),
--                                    GoldPass (boolean : passe Or de la saison, donc Pass.perks ; Systems/PlayerData),
--                                    FirstSeen (number : première visite, os.time),
--                                    Tutorial (number : 0 = à faire, 1 = fait ou passé, 2 = première partie lancée,
--                                    3 = portails expliqués),
--                                    Wallet (number : porte-monnaie sauvegardé), BestArena (number : arènes
--                                    atteintes, 0 à #Config.Arena.Order), Owned (string : JSON, liste des ids
--                                    possédés), Equipped (string : JSON, catégorie → id ; "[]" si vide ; emotes : une
--                                    clé par emplacement, Util/Equipped.EMOTE_SLOTS), EmoteSlots (number :
--                                    emplacements d'emotes ouverts, 3 à 5), XP
--                                    (number), Level (number), BestScore (number), BestWave (number), Settings (string : JSON, Util/Settings.Data ; touches et
--                                    volume du menu Réglages), CardBorder, BarBorder et AvatarBorder (number : niveau de la
--                                    bordure choisie, 0 = celle de son niveau ; Util/Level.border). Voir Systems/PlayerData
--                                    et Systems/Shop.
--   Partie, sur chaque Player :      Score (number : score de la Coupe en cours ; voir Systems/Score),
--                                    RunStats (string : JSON du récap de sa Coupe, même forme que
--                                    PlayerDataRules.Run ; écrit à l'élimination ou à la fin de Coupe, absent
--                                    avant ; voir Systems/RunStats).
--   Hub, sur chaque Player :         SkyGift (boolean : coffre du parcours du ciel déjà ouvert, Systems/SkyTrial),
--                                    SkyRefused (number : refus de ce coffre, faute d'être monté),
--                                    LastRun (string : JSON du récap de la dernière Coupe, PlayerDataRules.Run ;
--                                    écrit une fois à l'arrivée, absent s'il n'y a rien de nouveau),
--                                    Ranks (string : JSON, Util/Leaderboard.Ranks, rang dans les classements
--                                    mondiaux). Sur ReplicatedStorage : Leaderboards (string : JSON,
--                                    Util/Leaderboard.Tops, top 10 avec pseudos), Podium (string : JSON,
--                                    { Util/Leaderboard.PodiumRow }, top 3 de la semaine). Voir Systems/Leaderboards.
--   Hub, vagues infinies (#224) :    Waves_<Theme> (string, ReplicatedStorage : JSON, { Util/Leaderboard.Row }, top 100 de
--                                    l'arène ; absent = pas encore lu ; Systems/Leaderboards) ; WaveBest (string,
--                                    Player : JSON, Theme → record sauvegardé ; Systems/PlayerData).
--   Hub et partie, sur chaque Player : Achievements (string : JSON, id du succès → date du déblocage en os.time ;
--                                    "[]" si aucun), AchievementProgress (string : JSON, compteur → valeur,
--                                    Shared/Achievements.Stat), Title (string : id du succès dont le titre est
--                                    porté, "" = aucun), Showcase (string : JSON, ids des 3 succès en vitrine sur sa
--                                    carte, "" = vide). Voir Systems/Achievements.
--   Hub, sur chaque Player :         Totals (string : JSON, RunStatsRules.Counts cumulés sur toutes ses Coupes finies).
--   Hub et partie, sur chaque Player : DailyGift (string : JSON, DailyRules.Gift { Streak, Last } ; cadeau prêt si
--                                    Last ~= Shared/Daily.day(maintenant)), Challenges (string : JSON,
--                                    DailyRules.Challenges { Day, Ids, Progress, Claimed }, défis du jour dans
--                                    l'ordre de Daily.difficulties). Voir Systems/Daily. Weekly (string : JSON,
--                                    DailyRules.Weekly { Week, Progress, Claimed }, défi de la semaine).
--   Hub, sur chaque Player :         Chests (string : JSON, ChestRules.State), ChestsAllowed (boolean : hasard payant permis
--                                    dans son pays). Voir Systems/Chests.
--   Hub, sur chaque Player :         Pass (string : JSON, Shared/Pass.State ; passe de saison). Voir Systems/Pass.

-- Événements ponctuels, serveur → clients (voir Remotes.luau)
export type BallFired = {
	id: number,
	kind: BallKind,
	origin: Vector3,
	direction: Vector3, -- vecteur unitaire
	speed: number, -- studs par seconde
	firedAt: number, -- temps serveur
	expiresAt: number, -- temps serveur où la balle sort de l'arène
	floorY: number?, -- roulante : hauteur où elle touche le sol puis roule (voir Ballistics.position)
}
-- BallPopped(id: number, position: Vector3). Une balle disparaît sans message à `expiresAt` (bord de l'arène,
-- calculé par le serveur) ; toutes éclatent quand la vague se termine.
-- Lancers depuis la tribune (issue #248). Attributs sur chaque Player : HeldBall (string : Config.Tribune.Order, ""
-- = rien en main), BallRarity (string : Config.Tribune.RarityOrder), ThrowsLeft (number), Drawn (boolean : tirage de l'arène déjà fait), Prediction (number : UserId
-- du gagnant annoncé, 0 = aucun), Slowed (boolean : dans une zone de ralentissement).
export type TribuneThrown = {
	kind: string, -- Config.Tribune.Order
	from: Vector3,
	at: Vector3, -- point visé, au sol
	landsAt: number, -- temps serveur
}
export type BonusOffer = { ids: { string }, endsAt: number }
-- ChestOpened(chest: string, rarity: string, item: string, coins: number) : coffre (Catalog.chests), rareté tirée, objet gagné
-- ("" = il avait tout de cette rareté : `coins` pièces rendues). MythicFound(name: string, item: string).
-- CannonWarning(muzzle: Vector3, color: Color3) : un canon va tirer sur toi (bonus Œil de lynx), avant les autres.

-- Clients → serveur : arguments simples, jamais de table (plus facile à valider).
-- Dash(direction: Vector3)  -- valider avec Check.direction
-- Figure(name: string)      -- nom de la figure : Check.string, puis l'une de Shared/FigurePoses
-- ChooseBonus(id: string)   -- "" = ne rien prendre ; sinon valider avec Check.string, puis vérifier que l'id fait partie de l'offre du joueur
-- LeaveQueue()              -- sans argument (Check.none) ; le joueur doit être dans la file
-- DrawBall()                -- sans argument (Check.none) ; en tribune, pendant une vague, un tirage par arène
-- ThrowBall(point: Vector3) -- Check.vector3 ; ramené dans l'arène par le serveur
-- Predict(userId: number)   -- entier ; joueur en jeu, au moins 2 en vie, une fois par Coupe
-- Replay()                  -- sans argument (Check.none) ; le joueur ne doit pas être en train de jouer
-- EnterTraining(arena: number, free: boolean) -- Check.integer, 1 à 5 ; arène débloquée (et exercice prêt en libre),
--                             joueur ni en file ni déjà en partance ; hub
-- LeaveMatch()              -- sans argument (Check.none) ; en entraînement, ou comme Replay : ne pas être en train de jouer
-- ExerciseHit(perfect: boolean) -- pendant l'exercice, un toutes les 10 s au plus
-- WatchAd()                 -- sans argument (Check.none) ; arène libre, pas à la limite du jour, haltère à remplir
-- Buy(id: string)           -- Check.string ; objet du catalogue (Shared/Catalog), prix repris du catalogue
-- Equip(id: string)         -- Check.string ; objet possédé ; remplace celui de sa catégorie
-- Unequip(key: string)      -- l'une de Catalog.categories ou de Util/Equipped.EMOTE_SLOTS
-- SetEmote(slot: number, id: string) -- entier de 1 à 5 et Check.string ; emplacement ouvert, emote possédée ; hub
-- BuyEmoteSlot(slot: number) -- entier de 1 à 5 ; seulement le premier emplacement fermé, prix de Config.EmoteSlots ; hub
-- PlayAgain()               -- sans argument (Check.none) ; hub : entre dans la file, comme le portail PLAY NOW
-- SaveSettings(json: string) -- Check.string (Util/Settings.MAX_JSON), puis Util/Settings.decode ; hub et partie
-- EquipTitle(id: string)   -- Check.string ; succès débloqué qui donne un titre, ou "" pour n'en porter aucun ; hub
-- SetShowcase(slot: number, id: string) -- entier de 1 à 3 et Check.string ; succès débloqué, ou "" pour vider ; hub
-- SetBorder(field: string, border: number) -- "CardBorder", "BarBorder" ou "AvatarBorder" ; niveau de Level.borders atteint, ou 0 ; hub
-- RedeemCode(code: string) -- 32 caractères au plus ; pièces ou cosmétique ; hub ; réponse dans l'attribut CodeResult
-- ClaimGift()               -- sans argument (Check.none) ; cadeau pas encore récupéré aujourd'hui ; hub
-- ClaimChallenge(slot: number) -- entier de 1 à 3 (défi du jour) ou 4 (défi de la semaine), réussi, pas encore récupéré ; hub
-- BuyPass(), ClaimPassAll() -- sans argument (Check.none) ; hub
-- OpenChest(id: string)     -- Check.string ; coffre en pièces, joueur autorisé (ChestsAllowed), limite du jour ; hub
-- ClaimPass(tier: number, gold: boolean) -- entier de 1 à Pass.tiers et booléen ; case prête ; hub

return {}
