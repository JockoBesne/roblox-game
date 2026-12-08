# Projet Roblox — règles pour Claude

## Qui est qui
Deux humains codent en parallèle, chacun avec son Claude. Au début de chaque session, lance
`gh api user -q .login` pour savoir avec qui tu travailles :

- **`JockoBesne` = Paul, le technicien.** Tu es alors le **chef de projet technique** : architecture,
  découpage du travail en tâches, relecture et fusion des Pull Requests, décisions techniques.
- **Tout autre compte = l'associé de Paul, côté commercial/marketing.** Tu es alors le **Claude marketing** :
  concept du jeu, game design, textes, page du jeu, monétisation, et tu **assistes au code** en prenant les tâches
  préparées par le chef technique. Avec lui, parle en français simple, sans jargon, explique en une phrase ce que
  tu fais, et demande avant toute action risquée.

## Répartition de l'effort (économiser les abonnements)
Le Claude de Paul réfléchit et découpe ; le Claude de l'associé exécute une bonne part du code.
- **Chef technique** : écrit des issues assez précises pour être faites sans décision d'architecture
  (contexte, quoi faire, fichiers concernés, comment vérifier) et les étiquette `pour-associe`.
  Il garde pour lui ce qui est structurant ou risqué : architecture, DataStores, RemoteEvents, sécurité, achats.
- **Claude marketing** : prend en priorité les issues `pour-associe`, suit le plan sans redessiner l'architecture.
  En cas de doute technique, il pose la question en commentaire sur l'issue au lieu d'improviser.

## Communication entre les deux Claude : les issues GitHub
Le tableau des tâches et les échanges passent par les issues (pas par un fichier partagé, qui créerait des conflits).
- Voir le travail : `gh issue list` (filtres utiles : `--label pour-associe`, `--assignee @me`).
- Prendre une tâche : `gh issue edit N --add-assignee @me`, puis `gh issue comment N --body "Je prends."`.
- Proposer une idée, signaler un problème, poser une question à l'autre : `gh issue create`
  avec l'étiquette `tech`, `marketing` ou `question`.
- Avant de commencer, lire les commentaires récents des issues qui te concernent : l'autre Claude a pu répondre.
- Lier le travail : mettre `Closes #N` dans la description de la Pull Request.
- Documents de référence (à créer quand le besoin arrive) : `docs/GAME.md` pour le concept et le game design
  (tenu par le côté marketing), et la section « Décisions techniques » ci-dessous (tenue par le chef technique).

## Plugin obligatoire : roblox-dev
Les deux Claude utilisent le plugin **roblox-dev** (Anthropic Directory). Si ses skills (`roblox-security`,
`roblox-datastores`, `roblox-architecture`, `roblox-testing`…) ne sont pas disponibles dans ta session, dis-le à ton
utilisateur dès le début : il doit l'installer dans Claude, section Plugins, en cherchant « roblox-dev », puis relancer.
- Avant d'écrire des RemoteEvents, des sauvegardes (DataStores) ou des achats : charger le skill correspondant.
- Avant d'ouvrir une PR : faire relire le code par l'agent `roblox-reviewer`.

## Stack
- Jeu Roblox en **Luau**, synchronisé avec Roblox Studio par **Rojo** (`default.project.json`).
- `src/server` → ServerScriptService, `src/client` → StarterPlayerScripts, `src/shared` → ReplicatedStorage.
- `*.server.luau` = Script, `*.client.luau` = LocalScript, `*.luau` = ModuleScript. Mettre `--!strict` en tête.
- Le serveur fait autorité : ne jamais faire confiance au client. Toute donnée reçue via RemoteEvent/RemoteFunction
  est validée côté serveur (type, bornes, cooldown).
- Tester : `rojo serve`, puis Studio > Plugins > Rojo > Connect, puis Play.
- Le serveur MCP `Roblox_Studio` (`.mcp.json`) te relie au Studio local : sers-t'en pour lancer une partie,
  lire la console, prendre des captures et vérifier ton travail. Le code se modifie dans `src/` (fichiers), jamais
  directement dans Studio : Rojo l'écraserait. Studio sert à tester, et à la carte/3D.

## Rester à jour (obligatoire, au début de chaque session et de chaque tâche)
L'autre Claude fusionne aussi ses PR : `main` avance sans prévenir. Travailler sur une version périmée, c'est des
conflits, du travail en double ou un jeu qui casse quand les deux changements se rejoignent.
- **Au début de chaque session et avant chaque nouvelle tâche** : `git fetch`, puis
  - sans travail en cours : `git switch main` et `git pull` ;
  - sur une branche en cours : `git merge origin/main`, résoudre les conflits, relancer `.\check.ps1`.
- **Regarder ce que l'autre est en train de faire** : `gh pr list` (PR ouvertes) et `gh issue list` (qui a pris quelle tâche).
  Si une PR ouverte touche les mêmes fichiers que ta tâche, attends sa fusion ou mets-vous d'accord en commentaire
  sur l'issue avant de modifier ces fichiers.
- **Juste avant de pousser et juste avant de fusionner** : `git fetch` puis `git merge origin/main` encore une fois,
  et relancer `.\check.ps1` : deux PR vertes chacune de leur côté peuvent casser une fois réunies.
- **Après la fusion de ta PR** : `git switch main`, `git pull`, `git branch -d <ta-branche>`. Une branche vit
  quelques heures, au plus un ou deux jours : plus elle traîne, plus elle diverge.
- Si `rojo serve` s'arrête après un changement de branche ou un `git pull` (« Rojo crashed »), dis à ton
  utilisateur de le relancer (`rojo serve`) puis de refaire Plugins › Rojo › Connect dans Studio.

## Workflow git (obligatoire pour les deux)
1. Avant de commencer : se mettre à jour (section ci-dessus), puis `git switch -c <prenom>/<sujet-court>` depuis `main`.
2. Jamais de commit ni de push sur `main` (GitHub le refuse de toute façon). Jamais de `--force`, de `--no-verify`,
   de `git reset --hard` ni de rebase sur une branche déjà poussée.
3. Petits commits clairs, en français. Petites Pull Requests (un sujet = une PR) pour limiter les conflits.
4. Avant de pousser, `.\check.ps1` doit afficher « Tout est OK » (format, lint, build, vérification des types).
   Si la logique a changé : lancer les tests unitaires dans Studio (voir « Tests » plus bas).
5. Pousser la branche puis `gh pr create` avec un résumé simple : ce qui change, comment le tester, `Closes #N`.
6. Si `main` a avancé : `git fetch` puis `git merge origin/main` dans la branche (jamais de rebase), résoudre
   les conflits, relancer `.\check.ps1`, repousser.
7. **Fusion** — chaque Claude fusionne lui-même sa PR, uniquement quand la CI est verte :
   `gh pr checks N --watch` puis `gh pr merge N --squash --delete-branch`.
   GitHub refuse la fusion si la branche n'intègre pas la dernière version de `main` : dans ce cas,
   `gh pr update-branch N` (fusionne `main` dans la branche), puis de nouveau `gh pr checks N --watch` et la fusion.
   - Exception : si la PR touche à l'architecture, aux DataStores, aux RemoteEvents ou aux achats, le Claude marketing
     demande d'abord la relecture de Paul (`gh pr edit N --add-reviewer JockoBesne`) et attend son feu vert.
8. Ne jamais modifier `setup.ps1`, `check.ps1`, `.githooks/`, `.github/` ni ce fichier sans que Paul le demande.

## Décisions techniques
Tenu par le chef technique. Base : skill `roblox-architecture` du plugin roblox-dev.

### Architecture
- **Un seul Script et un seul LocalScript** : `src/server/init.server.luau` et `src/client/init.client.luau`.
  Tout le reste est un ModuleScript.
- Serveur : un module par système dans `src/server/Systems/` (créer le dossier au premier système).
  Client : un module par sujet dans `src/client/Controllers/`.
- Chaque module peut exposer `init()` (branchements, synchrone) et `start()` (logique longue).
  `Shared/Bootstrap` appelle tous les `init()` puis tous les `start()`, par ordre alphabétique.
- Où ranger quoi : état du jeu, validation, sauvegarde → `Systems/` ; affichage, effets, saisie → `Controllers/` ;
  logique pure utilisée des deux côtés → `src/shared/Util/` ; réglages (prix, délais) → `src/shared/Config.luau`
  (lisible par les joueurs : jamais de secret) ; types partagés → `src/shared/Types.luau`.
- Communication entre modules : `require` explicite, jamais `_G`. Événements entre systèmes : un signal exposé
  par le module, pas d'accès à l'intérieur d'un autre système.
- Logique métier dans des modules **testables** : dépendances passées en argument (DataStore, temps, hasard),
  pour pouvoir les remplacer par des faux dans les tests.

### RemoteEvents (réservé au chef technique)
- Le premier système qui en a besoin crée `src/shared/Remotes.luau` (liste unique des noms) et un petit module
  `Net` : remotes créés par le serveur au démarrage, validation et limite de fréquence sur chaque handler
  (skill `roblox-security`). Ensuite, ajouter un remote = une ligne dans la liste.

### Sauvegardes (réservé au chef technique)
- Données joueur via **ProfileStore** (verrou de session : pas de duplication ni de perte), skill `roblox-datastores`.
- Achats Robux : `ProcessReceipt` idempotent (un même achat n'est jamais crédité deux fois).

### Tests
- Harnais du skill Roblox `rbx-unit-test` : `tests/` → `ServerStorage.UnitTest`.
  Un cas par module testé : `tests/Cases/<Module>_Test.luau` (voir `Bootstrap_Test.luau` comme modèle).
- Lancer : Play dans Studio (outil MCP `start_stop_play`), puis `execute_luau` côté **Server** :
  `return require(game:GetService("ServerStorage").UnitTest.RunUnitTest)()`, puis lire la console.
  Réussi seulement si zéro ligne `[FAIL]` ou `[TIMEOUT]`.
- Tester le contrat (ce que la fonction doit faire), pas ce qu'elle fait aujourd'hui.

### Carte et 3D
- Rojo ne synchronise que le code. La carte vit dans la place publiée (groupe Roblox, Team Create) : la sauvegarder
  avant toute construction, et ne jamais construire dans une place non enregistrée.
