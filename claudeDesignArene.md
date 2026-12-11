# Passation : arènes et interface (côté graphiste)

> Note de passation pour une nouvelle conversation Claude. Elle résume ce qui est fait et ce qui reste.
> À lire avec `CLAUDE.md` (règles du projet) et `docs/GAME.md` (concept ; section 1 pour les 5 arènes).
> Mise à jour le 9 décembre 2026 (5 arènes dans la place partagée).

## 1. Qui tu es, avec qui tu parles
- Compte GitHub : **`BBCypher`** → tu es le **Claude graphiste** (voir `CLAUDE.md`).
- Français simple, sans jargon ; une phrase pour dire ce que tu fais ; demander avant toute action risquée.
- **Ne pas lui envoyer de captures d'écran** : il regarde en direct dans Studio. Dire seulement ce qui a changé et où regarder.
- Début de session : `git fetch`, `git switch main`, `git pull`, puis `gh pr list` et `gh issue list`.

## 2. Outils déjà installés (ne pas refaire)
- `setup.ps1` lancé : `gh` (connecté en BBCypher), `rokit`, `rojo`, `selene`, `stylua`, plugin Rojo pour Studio.
- Blender 5.3.1 et **Figma** (appli de bureau) installés par `winget`.
- Figma relié à Claude (plugin `figma`, compte BBCypher, formule gratuite « Starter »).
- MCP `Roblox_Studio` : `list_roblox_studios` d'abord (l'`id` change à chaque ouverture de Studio).
- `rojo serve` se lance dans un onglet du terminal ; ne le connecter **que** sur une copie locale.

## 3. Où sont les choses
| Quoi | Où |
|---|---|
| Place partagée (Team Create) | Expérience « Sportif Team Create All in One », placeId `133692927792565`, sur le compte perso de BBCypher (gratuit, vu avec Paul ; le groupe viendra plus tard). Version 25 du 9 décembre 2026 : les 5 arènes, le bar et l'éclairage de l'arène Sport (détail section 5). |
| Copie locale arène grise | `src/arenes/Arene.rbxl` (ignoré par git) |
| Copies locales des 5 arènes | `src/arenes/Sportif.rbxl`, `Foret.rbxl`, `Neon.rbxl`, `Gladiateur.rbxl`, `Inferno.rbxl` (ignorées par git) : pour se promener dedans, ServerStorage ne s'affiche pas dans la vue 3D |
| Décors Blender | `blender/<arène>.py` → `.fbx` (File › Import 3D dans Studio), puis `blender/<arène>.luau` pour tout placer |
| Maquette de l'interface | Figma « Interface du jeu (HUD) » : https://www.figma.com/design/alBKZxOeYazpIrXRYCPQpA |
| Discussions | #16 (arène), #26 (ambiances, 5 arènes), #14 (interface), #25 (balles) |

**Jamais Rojo sur la place partagée** : il y pousserait le code de ta branche chez tout le monde.

## 4. L'arène (contrat de noms : le code de Paul retrouve les objets par leur nom)
```
Workspace
├── Arena (Model)
│   ├── Floor          cylindre, 120 studs de diamètre (rayon 60) ; le code lit son rayon ici (#38)
│   ├── Wall (Model)   24 segments, 12 studs de haut (plus haut qu'un saut)
│   ├── Cannons/Cannon1…8   un tous les 45°, collés au muret ; PrimaryPart = Base, Muzzle (invisible,
│   │                       3 studs du sol, LookVector vers le centre), Light (Neon, colorée avant le tir)
│   ├── SpawnPoints    12 parts invisibles, anneau de rayon 32, décalées de 15° par rapport aux canons
│   ├── FieldBarrier   24 murs invisibles au-dessus du muret (12 → 40 studs) : terrain ↔ tribune bloqué
│   ├── Tribune        5 rangées de gradins + Seats (564 sièges, sans collision) + TribuneBarrier
│   │                  (mur invisible extérieur, 45 studs) + TribuneSpawn (rangée 3)
│   └── Decor          lignes du terrain, 4 projecteurs, tableau d'affichage (police Oswald)
└── Lobby (Model)      bar des sports 90 × 70, plafond, comptoir, tabourets, écrans, fanions ; LobbySpawn
```
- Tout est ancré. Décor : `CanCollide`, `CanTouch`, `CanQuery` à false (sauf sol, muret, gradins, comptoir…).
- Murs invisibles : `Transparency` 1, `CanCollide` true, `CanQuery` false (la caméra et les balles les ignorent).
- Les écrans du bar affichent « EN DIRECT · VAGUE 7 » : texte provisoire (à brancher sur la manche, avec Paul).
- Mobile : environ 1 500 parts dans la place ; à vérifier au simulateur de téléphone.

## 5. Les 5 arènes (décidé au téléphone, noté sur #26 et dans GAME.md #44)
Sportif (fait), forêt fantaisie, néo-futuriste néon, gladiateur, enfer. Même forme pour toutes (sol, muret, canons,
tribune) ; seul l'habillage change. Chaque arène a ses propres balles (forme, couleurs), mais la **taille** et un
repère du type (forme, traînée ou son) restent communs.
- **Les 5 arènes sont faites et copiées dans la place partagée** (version 25) :
  - `Workspace.Arena` = arène **Sport** (Theme `Sport`, CannonCount 4) : celle qui est en jeu aujourd'hui.
  - `ServerStorage.Arenas.Forest` (6 canons), `.Neon` (7), `.Gladiator` (8), `.Inferno` (10) : invisibles en jeu,
    même structure que `Arena`, attributs `Theme` et `CannonCount`. Paul les branche pour #72 (enchaînement).
  - Chaque arène porte un dossier **`Ambiance`** : son ciel, sa brume et ses effets (copies de Lighting) et ses
    réglages de lumière en attributs (ClockTime, Brightness, FogColor…). Le Lighting de la place a reçu celui de
    l'arène Sport ; quand le jeu change d'arène, le code doit appliquer son `Ambiance` à Lighting.
  - Les dossiers `Workspace.Forest`, `.Neon`… (BallNormal, BallRolling, BallBurst) sont les **balles** par arène,
    pas les arènes.
- Méthode qui marche : une copie locale par arène, habillage par scripts relançables (`blender/*.luau`), puis
  copie dans la place partagée : clic droit › Copy sur `Arena` dans la copie, clic droit › Paste Into sur
  `ServerStorage.Arenas` dans la place partagée (Studio ne copie pas d'une fenêtre à l'autre par MCP).
- Modifier une arène : le faire dans sa copie locale, puis la recopier dans la place partagée (une seule version
  de travail par arène, sinon elles divergent).

## 6. L'interface (style « retransmission sportive », commun aux 5 arènes)
- Maquette Figma (lien ci-dessus) : composants Tableau de vague (Normal/Urgent), Cœur (Plein/Vide), Compteur de
  pièces, Jauge dash (Recharge/Prêt), Touche ; planche de style avec les couleurs et les polices.
- Code : `src/client/Controllers/HUD.luau`, restylé sur la branche `design/interface-sportive` (vu avec Paul).
  Police Montserrat (chiffres Heavy Italic), panneaux « verre sombre », badge de vague orange, barre du temps,
  pièce dorée et « +N » qui s'envole, anneau du dash bleu avec halo quand il est prêt, touche SHIFT sur PC.
- Reste à faire : ombres portées et anneau dégradé de la maquette (il faut des images), test au simulateur de téléphone.

## 7. Prochaines tâches graphiques
| Issue | Sujet |
|---|---|
| #26 | 5 arènes faites et dans la place partagée ; captures à poster sur l'issue, puis la fermer |
| #72 | (Paul) enchaînement des arènes : brancher `ServerStorage.Arenas` et les dossiers `Ambiance` |
| #25 | Balles et éclatement (`assets/BallNormal.rbxm`, `BallRolling.rbxm`, `BallBurst.rbxm`, 3 studs, 30 particules max) |
| #16 | À fermer une fois l'arène validée par Paul dans la place partagée |

**En cours (branche `bbcypher/decor-neon-foret`)** : arènes Forêt, Néon et Gladiateur.
- Fait : `blender/decor.py` → `blender/decor.fbx` (Forest_TreeTrunk/TreeCrown/MushroomStem/MushroomCap/Rock/Root,
  Neon_Ring, Neon_City + Neon_CityCyan + Neon_CityViolet). Les 3 maillages de la ville sont dans le même repère
  (toit de l'arène = z 0 Blender) : leurs centres sont affichés par le script, à reprendre pour les placer dans Studio.
- Néon : arène **au sommet d'un gratte-ciel** dans une ville futuriste de nuit (idée de BBCypher). Sol bleu nuit à
  lignes lumineuses, muret noir bordé de cyan, anneau flottant, brouillard bleuté.
- Forêt : sol mousse, muret en rondins, racines sur le muret, arbres autour de la tribune, champignons turquoise.
- Fait : copies locales `src/arenes/Neon.rbxl` (175 pièces de décor) et `src/arenes/Foret.rbxl` (213 pièces),
  habillées par `blender/decor.luau` (relançable ; `Foret.rbxl` est une copie de `Neon.rbxl`, les maillages sont
  déjà dans `ServerStorage.DecorSources`).
- Gladiateur : **Colisée** autour de l'arène, fin d'après-midi dorée. `blender/decor.py` → `blender/gladiator.fbx`
  (fichier à part pour n'importer que ce thème) : façade à 3 étages d'arcades + attique et mâts, gradins hauts,
  public (3 couleurs de toges + têtes), velarium crème/rouge, tous en secteurs de 60° posés 6 fois ; plus brasero,
  bouclier romain, colonne. Dans Studio : sable, muret de marbre à bandeau rouge, 2 portes, boucliers et braseros
  sur le muret, loge de l'empereur à l'opposé de la salle d'attente, 12 bannières SPQR, pétales de roses.
  Copie locale `src/arenes/Gladiateur.rbxl` (216 pièces, ~38 000 triangles de Colisée). L'import FBX agrandit les
  objets (×17) : `decor.luau` les ramène à leur hauteur Blender (`fit`).
- À faire : test au simulateur de téléphone ; copier les arènes dans la place partagée quand Paul aura dit comment ranger 5 arènes (#26).

## 8. Règles git rappelées
- Jamais de commit sur `main` ; branches `design/<sujet>` ; commits en français ; `Closes #N` dans la PR.
- `.\check.ps1` doit afficher « Tout est OK » avant de pousser ; relecture par l'agent `roblox-reviewer` avant la PR.
- Ne jamais modifier `setup.ps1`, `check.ps1`, `.githooks/`, `.github/` ni `CLAUDE.md` sans que Paul le demande.
- Supprimer ce fichier quand les 5 arènes et l'interface seront terminées.
