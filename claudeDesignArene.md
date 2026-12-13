# Passation : arènes et interface (côté graphiste)

> Note de passation pour une nouvelle conversation Claude. Elle résume ce qui est fait et ce qui reste.
> À lire avec `CLAUDE.md` (règles du projet) et `docs/GAME.md` (concept ; section 1 pour les 5 arènes).
> Mise à jour le 13 décembre 2026 (hub prêt, en attente de l'échange des places #144).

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
| Place du groupe (Team Create) | Jeu « Aura Dodge Prototype » du groupe, place **`12112026_1`** (placeId `123021958633919`, place d'arrivée) : les 5 arènes, le bar et l'éclairage (détail section 5). Remplace l'ancienne place perso `133692927792565`. |
| Place Hub provisoire | `83450826270046` (`Config.Places.Hub`) : à supprimer une fois l'échange #144 fait (section 7) |
| Copie locale du hub | `hub-test.rbxl` à la racine (ignoré par git) : on y teste `blender/hub.luau` |
| Copie locale arène grise | `src/arenes/Arene.rbxl` (ignoré par git) |
| Copies locales des 5 arènes | `src/arenes/Sportif.rbxl`, `Foret.rbxl`, `Neon.rbxl`, `Gladiateur.rbxl`, `Inferno.rbxl` (ignorées par git) : pour se promener dedans, ServerStorage ne s'affiche pas dans la vue 3D |
| Décors Blender | `blender/<arène>.py` → `.fbx` (File › Import 3D dans Studio), puis `blender/<arène>.luau` pour tout placer |
| Maquette de l'interface | Figma « Interface du jeu (HUD) » : https://www.figma.com/design/alBKZxOeYazpIrXRYCPQpA |
| Discussions | #26 (ambiances), #129 (contrat du hub), #144 (échange des places), #85 (hub et recherche de partie) |

**Jamais Rojo sur une place du groupe** : il y pousserait le code de ta branche chez tout le monde.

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
- **Les 5 arènes sont faites et dans la place du groupe `12112026_1`** :
  - `Workspace.Arena` = arène **Sport** (Theme `Sport`, CannonCount 4) : celle qui est en jeu aujourd'hui.
  - `ServerStorage.Arenas.Forest` (6 canons), `.Neon` (7), `.Gladiator` (8), `.Inferno` (10) : invisibles en jeu,
    même structure que `Arena`, attributs `Theme` et `CannonCount`. Paul les branche pour #72 (enchaînement).
  - Chaque arène porte un dossier **`Ambiance`** : son ciel, sa brume et ses effets (copies de Lighting) et ses
    réglages de lumière en attributs (ClockTime, Brightness, FogColor…). Le Lighting de la place a reçu celui de
    l'arène Sport ; quand le jeu change d'arène, le code doit appliquer son `Ambiance` à Lighting.
  - Les dossiers `Workspace.Forest`, `.Neon`… (BallNormal, BallRolling, BallBurst) sont les **balles** par arène,
    pas les arènes.
- Méthode qui marche : une copie locale par arène, habillage par scripts relançables (`blender/*.luau`), puis
  copie dans la place du groupe : clic droit › Copy sur `Arena` dans la copie, clic droit › Paste Into sur
  `ServerStorage.Arenas` dans la place du groupe (Studio ne copie pas d'une fenêtre à l'autre par MCP).
- Modifier une arène : le faire dans sa copie locale, puis la recopier dans la place du groupe (une seule version
  de travail par arène, sinon elles divergent).
- Fait depuis le 9 décembre : canons Blender, un style par arène (#102) ; objets de décor des 5 arènes (#104) ;
  rebord arrondi du muret et bandes de tonte au stade (#145) ; César qui danse le « scuba » dans la loge du
  Gladiateur (#101) ; cartes bonus dessinées (#53, #105).

## 6. L'interface (style « retransmission sportive », commun aux 5 arènes)
- Maquette Figma (lien ci-dessus) : composants Tableau de vague (Normal/Urgent), Cœur (Plein/Vide), Compteur de
  pièces, Jauge dash (Recharge/Prêt), Touche ; planche de style avec les couleurs et les polices.
- Code : `src/client/Controllers/HUD.luau`, restylé sur la branche `design/interface-sportive` (vu avec Paul).
  Police Montserrat (chiffres Heavy Italic), panneaux « verre sombre », badge de vague orange, barre du temps,
  pièce dorée et « +N » qui s'envole, anneau du dash bleu avec halo quand il est prêt, touche SHIFT sur PC.
- Reste à faire : ombres portées et anneau dégradé de la maquette (il faut des images), test au simulateur de téléphone.

## 7. Le hub (#129 contrat, #147 fait, #144 en attente)
- On arrive dans le hub, on entre dans le portail PLAY NOW, puis on part dans une partie. Il remplace la salle
  d'attente commune (#81, #85).
- `blender/hub.luau` construit tout `Workspace.Hub` selon le contrat #129 : `Spawn`, `PlayNow.Zone`,
  `Shop.Seller`, `Mannequins`, `Leaderboards`, `ArenaPortals` (et `ArenaPortals.Inferno.Chains`). Relançable :
  à coller dans la barre de commande de Studio. Testé dans `hub-test.rbxl` (~40 appels de dessin, ~50 000 triangles).
- **Pas encore dans une place du groupe** : l'échange des places hub / partie (#144) est en pause, et les arènes
  sont toujours dans `12112026_1`. Le 13 décembre, question posée à Paul sur #144 : dans quelle place lancer le
  script, et quand ? En attendant, retoucher le hub **dans le script** (pas à la main dans Studio) et le tester
  dans `hub-test.rbxl`.
- Quand Paul donne son accord : lancer le script dans la bonne place, supprimer toute autre SpawnLocation, puis
  retirer la zone provisoire de `Queue`.

## 8. Prochaines tâches graphiques
| Issue | Sujet |
|---|---|
| #144 | Attendre la réponse de Paul, puis poser le hub dans la bonne place (section 7) |
| #26 | (à moi) ambiances visuelles pour la sortie ; Gwendal demande aussi une maquette Figma de l'interface dans l'ambiance choisie |
| #146 | Idées : ombre sous les balles, dernier survivant, fête de fin de vague, statue du champion (libre) |
| #92 | Effets visuels de chaque carte bonus (libre) |

**Scripts d'habillage Forêt, Néon et Gladiateur** (PR #61) :
- `blender/decor.py` → `blender/decor.fbx` (Forêt, Néon) et `blender/gladiator.fbx` (Colisée du Gladiateur).
- `blender/decor.luau` habille l'arène choisie (`THEME`), relançable. L'import FBX agrandit les objets (×17) : le
  script les ramène à leur hauteur Blender (`fit`).
- Le résultat est déjà dans `ServerStorage.Arenas` de la place du groupe (voir section 5).

## 9. Règles git rappelées
- Jamais de commit sur `main` ; branches `design/<sujet>` ; commits en français ; `Closes #N` dans la PR.
- `.\check.ps1` doit afficher « Tout est OK » avant de pousser ; relecture par l'agent `roblox-reviewer` avant la PR.
- Ne jamais modifier `setup.ps1`, `check.ps1`, `.githooks/`, `.github/` ni `CLAUDE.md` sans que Paul le demande.
- Supprimer ce fichier quand les 5 arènes et l'interface seront terminées.
