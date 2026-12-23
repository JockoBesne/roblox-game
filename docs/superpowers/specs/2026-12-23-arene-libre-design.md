# Arène libre : s'entraîner en AFK (#224, lot 2)

Complète [la conception des arènes d'entraînement](2026-12-23-arenes-entrainement-design.md). Le lot 1 (vagues infinies)
est fusionné (#271). **En attente de l'accord de Paul.**

## But
Un endroit calme où le personnage s'entraîne tout seul pendant qu'on regarde. Ce qui fait réussir le lot, c'est la
boucle d'animation : belle au point qu'on reste devant. L'XP est faible exprès (50/min en Sport).

## Ce que voit le joueur
1. Portail d'une arène débloquée → bouton **ARÈNE LIBRE** (à la place de « BIENTÔT »).
2. Il arrive dans l'arène, sans canons, sans vagues, sans cœurs, avec jusqu'à 11 autres joueurs. Il se promène.
3. Bouton **S'ENTRAÎNER** : il prend la place libre la plus proche parmi 12, en cercle, tournées vers le centre. Le
   matériel apparaît et le mouvement commence. La caméra se cale une fois devant lui, puis ne bouge plus toute seule.
4. À l'écran : répétitions, barre vers le prochain matériel, XP gagnée. Rien d'autre.
5. Bouger, sauter ou toucher **ARRÊTER** le libère. **HUB** ramène au hub.

```
   [HUB]                                1 284 répétitions
                                        ▓▓▓▓▓▓░░░░  2 000 : nouvelle barre
                  \o/                   +75 XP
                 --|--
                  / \            [ ARRÊTER ]
```

## La boucle hypnotique
- **2 s par répétition**, sans raccord visible : descente lente (1,1 s), court arrêt en bas (0,15 s), remontée vive
  (0,45 s), respiration en haut (0,3 s).
- **Tout le monde en rythme** : la boucle est calée sur l'heure du serveur. Douze joueurs font le mouvement ensemble.
- À chaque remontée : souffle de poussière au sol, éclat discret sur le matériel, note douce. Quatre notes qui se
  suivent, puis on recommence.
- Toutes les 10 répétitions, un anneau de lumière au sol. À chaque palier, une fête de 2 s et le nouveau matériel.
- Peu de particules : 12 joueurs doivent rester fluides sur téléphone.

## Exercices et matériel
| Arène | Exercice prévu | Avis de Chêne | Matériel qui évolue |
|---|---|---|---|
| Sport | Squats (Paul) | pareil | Barre et disques |
| Forest | Tractions (Paul) | **Pompes** | Branche ornée, ou tronc moussu sur le dos |
| Neon | Haltères | pareil | Haltères lumineux |
| Gladiator | Pompes | **Tractions** | Pierre sur le dos, ou barre entre deux colonnes |
| Inferno | Soulevé de terre | pareil | Barre enchaînée, puis en lave |

**À trancher par Paul** : l'échange de Chêne, pour que l'effort monte avec les arènes. Conseillé. Ne bloque pas Sport.

Six aspects par exercice : départ, puis 100, 500, 2 000, 5 000 et 15 000 répétitions (Gwendal n'a pas encore répondu sur
ces paliers). Atteints après 3 min, 17 min, 1 h 07, 2 h 47 et 8 h 20 d'exercice : le dernier demande 9 jours à une heure
par jour. Gardés d'une visite à l'autre, par exercice.

## Règles
- XP « AFK » toutes les 30 s d'exercice, 60 min par jour (déjà dans `Config.Training`). Se promener ne rapporte rien.
- Les répétitions s'arrêtent de compter à la même limite. L'animation continue, avec « Reviens demain ».
- Roblox déconnecte après 20 min sans toucher à rien. À 15 min, un message le dit ; toucher l'écran suffit à repartir.
  On ne contourne pas cette limite. Une heure demande donc trois petits gestes.
- Ni pièces, ni succès (sauf ceux de niveau), ni défis, ni arène débloquée.

## Façons de faire l'animation
1. **Animations publiées, comme nos figures (conseillé)** : Roblox les montre tout seul aux autres joueurs, Gwendal peut
   les retoucher dans l'éditeur, et nos outils existent (`Controllers/Animations`). Contrepartie : les publier au nom du
   groupe est définitif, donc avec l'accord de Paul à chaque fois. On les règle avant, en brouillon dans Studio.
2. Personnage bougé par le code à chaque image : rien à publier, mais personne ne peut retoucher à la main, et c'est
   lourd avec 12 joueurs sur téléphone. Écarté.
3. Animation générée par l'IA de Roblox : rapide, mais la boucle et la prise de la barre restent à refaire à la main.
   Seulement comme brouillon.

Gwendal s'est réservé les animations de personnages (#91) : le chef technique fait un premier squat en brouillon pour
prouver l'effet, et Gwendal choisit de le retoucher ou de prendre les quatre suivants.

## Règles techniques
- **Mode** : le ticket MemoryStore porte l'arène et le mode (vagues ou libre). `RoundRules` reçoit une phase `Free`, sans
  fin ni minuteur : les canons, les vies et les bonus ne démarrent pas.
- **Salle partagée** : une salle ouverte par arène, dans la MemoryStore. La salle y écrit son id et son nombre de joueurs
  toutes les 20 s ; le hub y envoie le joueur si elle est récente et a moins de 12 joueurs, sinon il en ouvre une.
  Deux arrivées en même temps peuvent dépasser 12 : le 13e se promène en attendant une place.
- **Remotes**, sans argument : `StartExercise` et `StopExercise`. Le serveur choisit la place, y pose le joueur et compte.
- **Répétitions** : temps d'exercice mesuré par le serveur, divisé par 2 s. Le client ne compte jamais.
- **Attributs du joueur** : `ExerciseSince` (heure du serveur, absent à l'arrêt) et `ExerciseReps` (total à ce moment).
  L'écran calcule le reste, sans message à chaque répétition.
- **Sauvegarde** : `Training.Reps[Theme]`, nettoyée comme `Training.Best`. Écrite avec l'XP et à l'arrêt.
- **Places** : calculées en cercle autour de `Arena.Floor`. Rien à ajouter aux cartes.
- Le code ne cherche pas de `Motor6D` : Roblox les remplace dans tous les jeux R15 le 18/02/2027.

## Contrat du matériel (pour Chêne, après accord)
- `assets/Training/<Theme>.rbxm` : un Folder avec six Models, `T0` à `T5`.
- Chaque Model a un `PrimaryPart` nommé `Grip`, au point où le matériel tient au corps : milieu de la barre (squats,
  soulevé de terre), poignée (haltères, copiés dans chaque main), dessous de la charge (pompes), milieu de la barre fixe
  (tractions). Axe X = longueur de la barre.
- Tailles : barre de 7 studs au plus, disques de 3 studs, charge de pompes 3 × 2 × 3. Même taille à tous les paliers à
  20 % près ; la différence se fait par la matière, la couleur et les effets.
- 1 500 triangles et 1 `ParticleEmitter` au plus par Model. Sans collision, contact ni requête ; non ancré ; tout soudé
  à `Grip`.

## Découpage
1. **2a, Sport complet** (Paul) : salle partagée, places, compteur, squats, matériel provisoire. On regarde si la boucle
   donne envie de rester **avant** de continuer.
2. **2b, le matériel des cinq arènes** (Chêne) : dès que le contrat est validé.
3. **2c, les quatre autres exercices** (Gwendal ou Paul).

## Vérifier
- Tests : répétitions, paliers, limite du jour, sauvegarde abîmée, choix de la salle (récente, pleine, morte), places.
- Studio : 1 puis 4 joueurs, départ d'un voisin, chute, arrêt en bougeant, téléphone, boucle regardée image par image.
- Seulement une fois publié : deux joueurs de deux hubs dans la même salle, et la déconnexion à 20 min.

## Hors de ce lot
Classement par arène (lot 3), exercices actifs, matériel choisi à la main, échanges entre joueurs.
