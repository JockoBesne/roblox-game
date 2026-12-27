# Vagues infinies (lot 1) : plan de construction

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**But :** depuis le portail d'une arène débloquée, jouer seul des vagues sans fin dans cette arène et y gagner de l'XP.

**Architecture :** un mode « entraînement » du moteur de manche existant. Le hub écrit l'arène dans une MemoryStore sous
l'id du serveur réservé ; `Round` la lit avant de démarrer. L'XP passe par des règles pures et `PlayerData`.

**Outils :** Luau strict, Rojo, `Net`, ProfileStore, tests `rbx-unit-test`.

**Spec :** `docs/superpowers/specs/2026-12-23-arenes-entrainement-design.md`

## Contraintes
- XP/min en jeu : 200, 600, 1 000, 1 400, 1 800 ; AFK : 50, 150, 250, 350, 450 (ordre de `Config.Arena.Order`).
- 3 600 s payées par jour (UTC, `Daily.day`) et par activité ; versement toutes les 30 s.
- Seulement de l'XP : ni pièces, score, victoires, succès, défis, étoiles, statistiques, ni arène débloquée.
- Jamais le mode ou l'arène lus dans `TeleportData`. `--!strict`, textes dans `Texts.luau`, `init()` sans attente.
- Avant chaque commit : `.\check.ps1` affiche « Tout est OK ». Tests : Play dans Studio, `RunUnitTest` côté Server, zéro
  `[FAIL]` ni `[TIMEOUT]`.

## À surveiller
1. Minuit passe pendant la partie : le compteur repart de zéro, sans perdre le versement (tâche 1).
2. Vieille sauvegarde sans `Training`, ou abîmée : valeurs de départ, le reste intact (tâche 1).
3. Vague 100 et plus : cadence et vitesse restent finies et bornées (tâche 2).
4. Double clic sur VAGUES INFINIES, ou clic pendant la file de la Coupe : un seul départ (tâche 4).
5. MemoryStore en panne : le joueur reste au hub avec un message, jamais dans une Coupe surprise (tâche 4).

---

### Tâche 1 : XP d'entraînement et sauvegarde
**Fichiers :** créer `src/server/Systems/Training/TrainingRules.luau`, `tests/Cases/TrainingRules_Test.luau` ; modifier
`src/shared/Config.luau` (`Training`), `src/server/Systems/PlayerData/PlayerDataRules.luau`.

**Produit :**
- `Config.Training` : `XPPerMinute` rempli, `StepSeconds = 30`, `DailySeconds = 3600`.
- `TrainingRules.Data = { Day: number, Play: number, Afk: number, Best: { [string]: number } }` (secondes payées ; record
  par Theme).
- `TrainingRules.empty(): Data`, `TrainingRules.sanitize(raw: any)` (nettoie `raw.Training`).
- `TrainingRules.earn(data: { XP: number, Training: Data }, theme: string, kind: "Play" | "Afk", today: number): number` :
  un versement de `StepSeconds` ; renvoie l'XP ajoutée, 0 à la limite.
- `TrainingRules.record(training: Data, theme: string, wave: number): boolean` : vrai si le record est battu.
- Champ `Training` dans `PlayerDataRules.Data` et `template()`.

- [ ] Écrire les tests, avec ces attentes :
  - `earn(data, "Sport", "Play", 10)` = 100 et `Training.Play` = 30 ; `earn(data, "Inferno", "Afk", 10)` = 225 ;
  - 120 versements payés le même jour, le 121e renvoie 0 et `XP` ne bouge plus ; `Afk` garde sa propre limite ;
  - après la limite, `earn(..., 11)` = 100 et `Training.Play` = 30 ;
  - theme inconnu : 0 ; `record` 12 puis 8 puis 13 : vrai, faux, vrai ;
  - `sanitize` avec `Training` = "x", `Play` = NaN ou −5, `Best.Sport` = "a" : valeurs de départ, `XP` intact.
- [ ] Les voir échouer, écrire les fonctions, les voir réussir.
- [ ] Commit : « Entraînement : règles d'XP et sauvegarde ».

### Tâche 2 : difficulté sans fin
**Fichiers :** `src/shared/Util/Difficulty.luau`, `src/shared/Config.luau`, `tests/Cases/Difficulty_Test.luau`.

**Produit :** `Difficulty.forTraining(wave: number, arena: number): WaveDifficulty` ; `Config.Training.Endless =
{ FromWave = 25, IntervalFactor = 0.93, MinInterval = 0.3, SpeedStep = 2, MaxSpeed = 110 }`.

Types de balles et salves : ceux de `forWave(arena * WavesPerArena, 1)`. Cadence, vitesse et tir double : ceux de la
vague jouée. Bonus de cadence et de vitesse Inferno : dans l'Inferno seulement, quelle que soit la vague.

- [ ] Tests : (1, 1) = 1,8 s et 40 studs/s, roulante 0,3, rapide 0 ; (1, 5) a les types de la vague 25, 1,53 s et
  44 studs/s ; (25, 1) = 0,9 s et 53,5 ; (26, 1) = 0,837 s et 55,5 ; (1000, 5) = 0,3 s et 110 ; `forWave(26, 1)`
  inchangé.
- [ ] Les voir échouer, écrire la fonction, les voir réussir.
- [ ] Commit : « Entraînement : difficulté qui monte sans fin après la vague 25 ».

### Tâche 3 : la manche en mode entraînement
**Fichiers :** dans `src/server/Systems/` : `Round/RoundRules.luau`, `Round/init.luau`, `Cannons.luau`, `HubReturn.luau`,
`PlayerData/init.luau`, `Lives/init.luau`, `Achievements/init.luau`, `RunStats/init.luau` ; aussi `src/shared/Types.luau`,
`tests/Cases/RoundRules_Test.luau`. Créer `src/server/TrainingTicket.luau` et `src/server/Systems/Training/init.luau`.

**Utilise :** tâches 1 et 2.
**Produit :**
- `State.training: boolean?`, copié d'une phase à l'autre ; `RoundRules.initial(trainingArena: number?): State`.
- `RoundRules.restart(state: State, now: number): State` : de `End` en entraînement vers `Starting`, vague 0 ; sinon
  `state`.
- `Round.isTraining(): boolean`, `Round.restart()`.
- `TrainingTicket.write(serverId: string, arena: number): boolean` et `TrainingTicket.read(serverId: string): number?`
  (HashMap MemoryStore « TrainingServers », 10 min, 3 essais ; arène entière de 1 à 5, sinon nil).
- Attributs : `Training` (booléen, ReplicatedStorage) ; `TrainingRun` (JSON, Player)
  `{ Wave, Best, NewRecord, XP, Limit }`.

- [ ] Tests de `RoundRules` : en entraînement, la vague 5 finie mène à Pause puis Intro 6 dans la même arène ; la
  vague 25 à Pause, jamais End ; plus de vivant : End avec `won = false` ; plus personne : Lobby, même arène et même
  mode ; `restart` hors entraînement ne change rien. Les tests de la Coupe passent sans modification.
- [ ] Les voir échouer, écrire les règles, les voir réussir.
- [ ] `Round.start` lit le ticket avant sa boucle si `game.PrivateServerId ~= ""`, puis sort la bonne arène. En Studio,
  l'attribut `TrainingArena` de Workspace remplace le ticket.
- [ ] `Cannons.fireOnce` choisit `forTraining(state.wave, state.arena)` ou `forWave`.
- [ ] Couper les récompenses quand `Round.isTraining()` : `PlayerData.onPhaseChanged` et `PlayerData.addCoins` ne font
  rien ; `Lives` donne 0 pièce ; `Achievements.progress` ignore tout appel avec `apply` ; `RunStats` ne publie pas.
- [ ] `Training/init.luau` (`Place = "Match"`) : compte le temps des joueurs pour qui `Round.isPlaying` est vrai pendant
  `RoundRules.isRunning`, et appelle `earn` toutes les 30 s par `PlayerData.apply`. Enregistre le record à l'élimination
  **et** au départ du joueur en cours de partie. Publie `TrainingRun` à la fin.
- [ ] `HubReturn` : en entraînement, `Replay` appelle `Round.restart()` ; sans clic, retour au hub après `EndDuration`,
  annulé si la partie a été relancée.
- [ ] Play avec `TrainingArena = 5` : Inferno dès la vague 1 ; après une défaite, l'XP a monté, et pièces, `BestScore`,
  succès, `RoundsPlayed` et `BestArena` sont identiques à avant. Play sans l'attribut : la Coupe marche comme avant.
- [ ] Commit : « Entraînement : vagues infinies dans la partie, sans récompense de Coupe ».

### Tâche 4 : partir depuis le portail
**Fichiers :** créer `src/server/Systems/TrainingGate.luau` (`Place = "Hub"`) ; modifier `src/shared/Remotes.luau`,
`src/shared/Types.luau`, `src/shared/Util/Check.luau`, `tests/Cases/Net_Test.luau`, `src/server/Systems/Queue/init.luau`,
`src/client/Controllers/PortalCard.luau`, `src/shared/Texts.luau`.

**Utilise :** `TrainingTicket.write`.
**Produit :** remote `EnterTraining` (ToServer, arène) ;
`Check.integer(value: unknown, min: number, max: number): boolean` ; `Queue.isBusy(player: Player): boolean` (en file, en
inscription ou en partance) ; attribut `TrainingFailedAt` sur le Player.

- [ ] Tests de `Check.integer(v, 1, 5)` : vrai pour 1 et 5 ; faux pour 0, 6, 1.5, NaN, inf, "1", nil.
- [ ] Le serveur refuse si l'arène n'est pas débloquée (`BestArena`, la 1re toujours ouverte), si `Queue.isBusy` ou si un
  départ est déjà en cours. `Queue.join` refuse un joueur en partance vers l'entraînement.
- [ ] Il écrit le ticket, **puis** appelle `Travel.send` vers le serveur réservé. Ticket raté ou `Travel.onFailed` : joueur
  libéré et `TrainingFailedAt` écrit.
- [ ] Carte du portail : VAGUES INFINIES (vert, « DÉPART… » après le clic, réactivé avec un message si
  `TrainingFailedAt` change) et ARÈNE LIBRE (gris, « BIENTÔT »). Vérifier en simulateur de téléphone.
- [ ] Commit : « Portails : départ vers les vagues infinies ».

### Tâche 5 : écrans, documentation, relecture
**Fichiers :** créer `src/client/Controllers/TrainingRecap.luau` ; modifier `Replay.luau`, `RoundView.luau` et
`TribuneView.luau` (même dossier), `src/shared/Remotes.luau`, `src/shared/Texts.luau`,
`src/server/Systems/HubReturn.luau`, `docs/GAME.md` (section 4 : portails).

- [ ] `TrainingRecap` affiche `TrainingRun` : vague atteinte, record (« NOUVEAU RECORD » si battu), XP gagnée, « limite
  du jour atteinte » si `Limit`, et deux boutons : REJOUER (remote `Replay`) et HUB (nouveau remote `LeaveTraining`,
  ToServer, sans argument, accepté seulement en entraînement).
- [ ] En entraînement, cacher les pièces, la tribune et le bouton Rejouer du coin. Le REJOUER du récap doit remarcher
  après une relance (`sent` remis à faux).
- [ ] Vérifier dans Studio, ordinateur et téléphone : défaite, relance deux fois de suite, retour au hub.
- [ ] Relecture par l'agent `roblox-reviewer`, corrections, puis PR. Pas de `Closes` : #224 reste ouverte pour les lots 2
  et 3.
- [ ] Après la fusion et la publication par Paul : un vrai départ depuis chaque portail débloqué.
