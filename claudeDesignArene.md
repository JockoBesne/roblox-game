# Passation : arènes et interface (côté graphiste)

> Note de passation pour une nouvelle conversation Claude. Elle résume ce qui est fait et ce qui reste.
> À lire avec `CLAUDE.md` (règles du projet) et `docs/GAME.md` (concept ; section 1 pour les 5 arènes).
> Mise à jour le 14 décembre 2026 (hub construit dans la place d'arrivée, décor Blender #149 ; budget du hub
> et justification des 77 sortes en section 7).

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
| Place d'arrivée = hub (Team Create) | Jeu « Aura Dodge Prototype » du groupe, place **`12112026_1`** (placeId `123021958633919`, « CENTRE » dans Studio) : `Workspace.Hub` (section 7). |
| Place « Partie » (Team Create) | placeId **`128935465385843`** : les 5 arènes, le bar et l'éclairage (section 5). Échange des places fait le 13/12 (#144, #150). |
| Place Hub provisoire | `83450826270046` : retirée par Paul, n'y rien construire |
| Copie locale du hub | `hub-test.rbxl` à la racine (ignoré par git) : ancienne copie de test ; le hub se construit maintenant directement dans la place d'arrivée |
| Copie locale arène grise | `src/arenes/Arene.rbxl` (ignoré par git) |
| Copies locales des 5 arènes | `src/arenes/Sportif.rbxl`, `Foret.rbxl`, `Neon.rbxl`, `Gladiateur.rbxl`, `Inferno.rbxl` (ignorées par git) : pour se promener dedans, ServerStorage ne s'affiche pas dans la vue 3D ; à refaire depuis la place Partie |
| Décors Blender | `blender/<arène>.py` → `.fbx` (File › Import 3D dans Studio), puis `blender/<arène>.luau` pour tout placer ; hub : `blender/objets.py --only Hub` puis `blender/objets_hub.luau` |
| Maquette de l'interface | Figma « Interface du jeu (HUD) » : https://www.figma.com/design/alBKZxOeYazpIrXRYCPQpA |
| Discussions | #26 (ambiances), #129 (contrat du hub), #144 (échange des places), #85 (hub et recherche de partie), #173 (qui fait quoi cette semaine), #175 (écran du panneau d'infos) |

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
- **Les 5 arènes sont faites et dans la place Partie `128935465385843`** :
  - `Workspace.Arena` = arène **Sport** (Theme `Sport`, CannonCount 4) : celle qui est en jeu aujourd'hui.
  - `ServerStorage.Arenas.Forest` (6 canons), `.Neon` (7), `.Gladiator` (8), `.Inferno` (10) : invisibles en jeu,
    même structure que `Arena`, attributs `Theme` et `CannonCount`. Paul les branche pour #72 (enchaînement).
  - Chaque arène porte un dossier **`Ambiance`** : son ciel, sa brume et ses effets (copies de Lighting) et ses
    réglages de lumière en attributs (ClockTime, Brightness, FogColor…). Le Lighting de la place a reçu celui de
    l'arène Sport ; quand le jeu change d'arène, le code doit appliquer son `Ambiance` à Lighting.
  - Les dossiers `Workspace.Forest`, `.Neon`… (BallNormal, BallRolling, BallBurst) sont les **balles** par arène,
    pas les arènes.
- Méthode qui marche : une copie locale par arène, habillage par scripts relançables (`blender/*.luau`), puis
  copie dans la place Partie : clic droit › Copy sur `Arena` dans la copie, clic droit › Paste Into sur
  `ServerStorage.Arenas` dans la place Partie (Studio ne copie pas d'une fenêtre à l'autre par MCP).
- Modifier une arène : le faire dans sa copie locale, puis la recopier dans la place Partie (une seule version
  de travail par arène, sinon elles divergent).
- Fait depuis le 9 décembre : canons Blender, un style par arène (#102) ; objets de décor des 5 arènes (#104) ;
  rebord arrondi du muret et bandes de tonte au stade (#145) ; César qui danse le « scuba » dans la loge du
  Gladiateur (#101 ; grand César et loge agrandie : `blender/cesar_scuba.luau`) ; cartes bonus dessinées (#53, #105).

## 6. L'interface (style « retransmission sportive », commun aux 5 arènes)
- Maquette Figma (lien ci-dessus) : composants Tableau de vague (Normal/Urgent), Cœur (Plein/Vide), Compteur de
  pièces, Jauge dash (Recharge/Prêt), Touche ; planche de style avec les couleurs et les polices.
- Code : `src/client/Controllers/HUD.luau`, restylé sur la branche `design/interface-sportive` (vu avec Paul).
  Police Montserrat (chiffres Heavy Italic), panneaux « verre sombre », badge de vague orange, barre du temps,
  pièce dorée et « +N » qui s'envole, anneau du dash bleu avec halo quand il est prêt, touche SHIFT sur PC.
- Reste à faire : ombres portées et anneau dégradé de la maquette (il faut des images), test au simulateur de téléphone.

## 7. Le hub (#129 contrat, #149 décor Blender)
- On arrive dans le hub, on entre dans le portail PLAY NOW, puis on part dans une partie. Il remplace la salle
  d'attente commune (#81, #85).
- **Il est construit dans la place d'arrivée `12112026_1`** (« CENTRE » dans Studio, Team Create) depuis le
  13 décembre. Seule `SpawnLocation` de la place : `Workspace.Hub.Spawn`.
- Deux scripts relançables, à coller dans la barre de commande de Studio (mode Edit), jamais par Rojo :
  1. `blender/hub.luau` construit `Workspace.Hub` selon le contrat #129 : sol, boutique en maison avec les
     5 mannequins en vitrine, classements, portails.
  2. `blender/objets_hub.luau` pose les objets Blender (`blender/objets.py --only Hub` → `objets_Hub.fbx`, importé
     par File › Import 3D) : une arche par arène avec son accessoire, chaînes et cadenas de l'Inferno, maison,
     fontaine, lampadaires, bancs, bannières, braseros, guirlandes, jardinières, panneau d'infos, îles, îlots,
     cristaux, brume. Il range les maillages importés dans `ServerStorage.DecorSources`.
- Noms du contrat #129 : `Spawn`, `PlayNow.Zone`, `Shop.Seller`, `Mannequins.{Trails, Counters, MannequinGolden,
  MannequinFire, MannequinElectric}` (#161), `Leaderboards.{BestScore, Wins}.Screen`, `ArenaPortals.<Arène>.Glow`, `ArenaPortals.Inferno.Chains`.
  Nouveau : `InfoPanel.Screen`, écran vide pour les nouvelles (question posée à Paul et Gwendal sur #175).
- Le code de `Queue` garde une zone provisoire au cas où `PlayNow.Zone` manquerait : c'est à Paul de la retirer.

### Budget téléphone du hub (mesure du 14 décembre)
| | Repère | Aujourd'hui |
|---|---|---|
| Pièces de décor visibles | 200 au plus | 170 |
| Sortes de maillage+matière | 60 (indicatif) | **77** |
| Triangles, pire point de vue (partie lancée) | 300 000 au plus | 161 000 |
| Appels de dessin, pire point de vue | 150 au plus | 116 |
| Émetteurs de particules / lumières | 2 / 1 | 2 / 1 |

Mesure par point de vue (`mesure.luau` du skill `verif-decor`, ombres exclues), en triangles / appels de dessin :
arrivée 155k / 116, nord 128k / 106, est 100k / 61, ouest 43k / 49, sud 18k / 18, vue large 161k / 116.

**Pourquoi on accepte 77 sortes au lieu de 60 :**
- Le repère de 60 sortes sert seulement à prévoir les appels de dessin avant de lancer une partie : chaque sorte
  coûte à peu près un appel. C'est la mesure en partie qui décide : 116 appels au pire, sous les 150, avec 34 de
  marge.
- Les sortes ne sont jamais toutes à l'écran en même temps : les portails font le tour de la place, et chaque point
  de vue n'en montre qu'une partie (18 appels vers le sud, 49 vers l'ouest).
- Le dépassement vient de ce qui a été demandé : un style par arène pour les portails (31 sortes pour les 6 arches,
  plus 4 pour les chaînes de l'Inferno) et la boutique en maison (10 sortes).
- Les objets répétés n'ajoutent pas de sortes : 6 lampadaires, 4 îlots, 4 groupes de cristaux, 4 jardinières,
  3 guirlandes et 3 couches de brume coûtent autant qu'un seul de chaque.
- Détail des 77 : arches Forêt 8, Gladiateur 6, Sport 5, Inferno 5, Néon 4, PLAY NOW 3, chaînes 4 ; maison 10 ;
  fontaine, lampadaires, bancs, bannières, classements, jardinières et îlots 3 chacun ; braseros, cristaux, île,
  guirlande et panneau d'infos 2 chacun ; brume 1.

**Garde-fous :**
- Relancer `mesure.luau` après chaque ajout au hub. La vraie limite reste 150 appels de dessin et 300 000 triangles
  depuis n'importe quel point de vue.
- Pas encore vérifié au simulateur de téléphone : à faire si le hub saccade.
- Pour alléger si besoin : retirer la brume, les îlots 3 et 4 ou les jardinières, ou donner les mêmes couleurs de
  pierre et de métal à plusieurs arches.

## 8. Prochaines tâches graphiques
| Issue | Sujet |
|---|---|
| #160 | Effets des cosmétiques en partie (traînées, auras) : le contrat est en commentaire de l'issue |
| #161 | Mannequins animés de la boutique du hub |
| #175 | Écran du panneau d'infos du hub : attendre la réponse de Paul et Gwendal |
| #155 | Planche des succès : 3 icônes de lancer et « manche » à remplacer |
| #146 | Idées : ombre sous les balles, dernier survivant, fête de fin de vague, statue du champion (libre) |
| #92 | Effets visuels de chaque carte bonus (libre) |
| #26 | (à moi) ambiances visuelles pour la sortie ; Gwendal demande aussi une maquette Figma de l'interface dans l'ambiance choisie |

**Scripts d'habillage Forêt, Néon et Gladiateur** (PR #61) :
- `blender/decor.py` → `blender/decor.fbx` (Forêt, Néon) et `blender/gladiator.fbx` (Colisée du Gladiateur).
- `blender/decor.luau` habille l'arène choisie (`THEME`), relançable. L'import FBX agrandit les objets (×17) : le
  script les ramène à leur hauteur Blender (`fit`).
- Le résultat est déjà dans `ServerStorage.Arenas` de la place Partie (voir section 5).

## 9. Règles git rappelées
- Jamais de commit sur `main` ; branches `bbcypher/<sujet>` ; commits en français ; `Closes #N` dans la PR.
- Chacun fusionne sa PR quand la CI est verte : `gh pr checks N --watch` puis `gh pr merge N --squash`.
- `.\check.ps1` doit afficher « Tout est OK » avant de pousser ; relecture par l'agent `roblox-reviewer` avant la PR.
- Ne jamais modifier `setup.ps1`, `check.ps1`, `.githooks/`, `.github/` ni `CLAUDE.md` sans que Paul le demande.
- Supprimer ce fichier quand les 5 arènes et l'interface seront terminées.
