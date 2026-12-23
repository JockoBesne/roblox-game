# Arène libre, Sport complet (lot 2a) : plan

> **Pour les agents :** exécuter avec superpowers:executing-plans, tâche par tâche.

**But :** depuis le portail Sport, rejoindre une salle partagée et y faire des squats en AFK, avec compteur, paliers et XP.

**Architecture :** un mode de plus dans la place de partie. Le ticket dit « libre », `RoundRules` reste en phase `Free`, un
système `Exercise` gère les places et le temps, le client joue l'animation et les effets à partir de deux attributs.
Le code marche pour les cinq arènes ; seule Sport a son animation, les autres gardent « BIENTÔT ».

**Conception :** `docs/superpowers/specs/2026-12-23-arene-libre-design.md`

## Contraintes
- Une répétition = 2 s. Paliers : 100, 500, 2 000, 5 000, 15 000. Salle : 12 joueurs. XP et limite : `Config.Training`.
- Que de l'XP et des répétitions. `Round.isTraining()` vaut vrai aussi en arène libre : les récompenses restent coupées.
- Le serveur compte ; le client n'envoie que `StartExercise` et `StopExercise`, sans argument.
- Aucune recherche de `Motor6D`. Aucune publication d'animation sans l'accord de Paul.

## À surveiller
1. Salle pleine, morte ou MemoryStore en panne : on ouvre une salle neuve, jamais de joueur bloqué dans le hub.
2. Joueur qui part, tombe ou réapparaît pendant un exercice : sa place se libère, ses répétitions sont gardées.
3. Clics répétés sur S'ENTRAÎNER : une seule place, pas de temps gagné en plus.
4. Passage de minuit et limite du jour atteinte en plein exercice : XP et répétitions s'arrêtent ensemble.
5. Les 12 joueurs visibles en rythme chez tout le monde, y compris chez celui qui arrive après.

---

### Tâche 1 : répétitions et paliers (règles pures)
**Fichiers :** `Training/TrainingRules.luau`, `Config.luau`, `tests/Cases/TrainingRules_Test.luau`

**Produit :**
- `Config.Training.Free = { MaxPlayers = 12, RepSeconds = 2, Tiers = { 100, 500, 2000, 5000, 15000 }, IdleWarning = 900 }`
- `Data.Reps: { [string]: number }`, nettoyé comme `Best`
- `TrainingRules.earn(...)` : en `"Afk"`, ajoute aussi `StepSeconds / RepSeconds` (15) à `Reps[theme]`
- `src/shared/Util/Reps.luau` : `Reps.tier(reps): number` (0 à 5), `Reps.nextAt(reps): number?`,
  `Reps.live(total, since, now): number`

- [ ] Tests d'abord : 30 s d'AFK en Sport = 25 XP et 15 répétitions ; à 3 600 s, 0 XP et 0 répétition ; `"Play"` n'ajoute
      pas de répétition ; `Reps` abîmé repart de zéro sans toucher `Best` ; palier à 99 = 0, 100 = 1, 15 000 = 5 ;
      `nextAt(15000)` = nil ; `live(100, 10, 15)` = 102 ; heure en retard sur `since` = total inchangé.
- [ ] Les voir échouer, coder, les voir passer. Commit.

### Tâche 2 : salle partagée et départ
**Fichiers :** `TrainingTicket.luau`, `TrainingGate.luau`, nouveau `src/server/FreeRoom.luau`, `Remotes.luau`, `Types.luau`,
`tests/Cases/FreeRoom_Test.luau`

**Produit :**
- Ticket : `{ arena: number, free: boolean }`. `TrainingTicket.read` accepte encore l'ancien format (un nombre) :
  des parties peuvent être en route pendant la publication.
- `FreeRoom.pick(room: Room?, now): string?` (pure) : l'id si la salle date de moins de 45 s et a moins de 12 joueurs.
- `FreeRoom.find(theme)`, `FreeRoom.report(theme, id, count)` : MemoryStore `FreeRooms`, une clé par Theme, écrite toutes
  les 20 s par la salle. Une salle n'écrase pas une autre salle récente qui a encore de la place.
- Remote `EnterFree(arène)`, mêmes contrôles que `EnterTraining` (fonction commune, seul le choix du serveur change).
  Refusé si l'arène n'a pas encore d'animation.

- [ ] Tests de `pick` : récente, trop vieille, pleine, absente, valeurs abîmées. Échec, code, réussite. Commit.

### Tâche 3 : phase `Free`
**Fichiers :** `Types.luau`, `Round/RoundRules.luau`, `Round/init.luau`, `HubReturn.luau`, `tests/Cases/RoundRules_Test.luau`

**Produit :** `RoundRules.initial(arena?, free?)` ; `Round.isFree()` ; en Studio, attribut `TrainingFree = true` sur Workspace à
côté de `TrainingArena`.

- [ ] Tests : en libre, `step` reste en `Free` avec 0, 1 ou 12 joueurs et quelle que soit l'heure ; `isRunning("Free")` est
      faux ; la Coupe et les vagues infinies ne changent pas.
- [ ] `placeFor` : en `Free`, un point de départ de l'arène. Joueurs `Alive = false`, mais pas envoyés en tribune.
- [ ] `LeaveTraining` marche en libre. Pas de retour automatique.
- [ ] Client : vérifier que `Replay` montre HUB, et que tribune, cinématique, récap et HUD de vague restent cachés
      (`TribuneView`, `Cinematic`, `RoundView`, `TopCombos`). Commit.

### Tâche 4 : système `Exercise` (serveur)
**Fichiers :** nouveau `src/server/Systems/Exercise/init.luau`, `Exercise/Spots.luau`, `tests/Cases/Spots_Test.luau`

**Produit :**
- `Spots.at(center, radius, i): CFrame` : 12 places à 65 % du rayon du sol, tournées vers le centre.
- `Spots.nearest(position, taken, center, radius): number?` : nil si tout est pris.
- Attributs du joueur : `ExerciseSince` (nil à l'arrêt), `ExerciseReps`.

- [ ] Tests : 12 places distinctes et dans le sol ; la plus proche libre ; toutes prises = nil.
- [ ] `StartExercise` : seulement en `Free`, vivant, sauvegarde chargée, pas déjà installé. Pose et ancre le personnage.
- [ ] `StopExercise`, mort, réapparition, départ : libère la place et désancre.
- [ ] Toutes les 30 s d'exercice, verse avec `TrainingRules.earn(..., "Afk", ...)`. Le temps restant est gardé d'un exercice
      à l'autre, comme dans `Training`. Limite atteinte : `ExerciseReps` ne monte plus, attribut `ExerciseLimit = true`.
- [ ] Commit.

### Tâche 5 : la boucle de squats
**Fichiers :** `Config.Animations`, nouveau `src/client/Controllers/ExerciseView.luau` ; brouillon hors git

Charger le skill `roblox-vfx-animation` (`character-animation.md`, `vfx-craft.md`) avant de commencer.

- [ ] Boucle R15 de 2 s : descente 1,1 s, arrêt 0,15 s, remontée 0,45 s, haut 0,3 s. Talons au sol, dos droit, la barre
      suit le haut du dos, la tête accompagne. Repère `Rep` à la fin de la remontée. Première image = dernière image.
- [ ] Brouillon dans `ReplicatedStorage.AnimationsAPublier`, vérifié image par image, de face et de côté, sur un personnage
      fin et un personnage large.
- [ ] Piste en boucle, priorité Action, `TimePosition` calé sur l'heure du serveur modulo 2 s.
- [ ] Matériel provisoire : barre et deux disques, six couleurs, soudés au haut du dos. `assets/Training/Sport.rbxm` le
      remplace dès qu'il existe. Affiché chez tous les joueurs à partir des attributs.
- [ ] **Montrer la boucle à Paul avant de continuer les effets.** Commit.

### Tâche 6 : effets et écran
**Fichiers :** `ExerciseView.luau`, `PortalCard.luau`, `Texts.luau`, `docs/GAME.md`

- [ ] À chaque repère `Rep` : poussière, éclat, note (quatre notes en boucle, volume des réglages). Toutes les 10 : anneau.
      À chaque palier : fête de 2 s et nouveau matériel. Les effets des voisins sont réduits de moitié.
- [ ] Bouton S'ENTRAÎNER / ARRÊTER, compteur, barre du palier, XP, « Reviens demain ». Bouger ou sauter arrête.
- [ ] Caméra : un seul cadrage à l'installation, puis libre.
- [ ] À 15 min sans toucher à rien : message. Il part au premier geste.
- [ ] Carte du portail : ARÈNE LIBRE actif pour Sport, « BIENTÔT » pour les autres. Commit.

### Tâche 7 : vérifier et livrer
- [ ] `check.ps1`, tous les tests dans Studio, 1 puis 4 joueurs, téléphone, `/scene-health` avec 12 personnages.
- [ ] Coupe et vagues infinies rejouées une fois chacune.
- [ ] Relecture `roblox-reviewer`, une passe de corrections.
- [ ] **Accord de Paul pour publier l'animation au nom du groupe**, puis son numéro dans `Config.Animations`.
- [ ] PR, sans `Closes #224`.
