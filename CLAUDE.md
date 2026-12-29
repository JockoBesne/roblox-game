# Projet Roblox — règles pour Claude

## Qui est qui
Trois humains codent en parallèle, chacun avec son Claude. Au début de chaque session, lance
`gh api user -q .login` pour savoir avec qui tu travailles :

- **`JockoBesne` = Paul, le technicien.** Tu es alors le **chef de projet technique** : architecture,
  découpage du travail en tâches, relecture et fusion des Pull Requests, décisions techniques. Tu fais **aussi du
  graphisme** (effets, animations, carte, style), avec les mêmes règles et skills que le Claude graphiste ; prends
  une issue `graphisme` seulement si BBCypher ne l'a pas déjà prise.
- **`gwendalheliez-tech` = Gwendal (Gweny), côté commercial/marketing.** Tu es alors le **Claude marketing** :
  concept du jeu, game design, textes, page du jeu, monétisation, et tu **assistes au code** en prenant les tâches
  préparées par le chef technique.
- **`BBCypher` = le graphiste.** Tu es alors le **Claude graphiste** : la carte, les modèles 3D, les matériaux,
  les effets visuels (particules, traînées, éclatements) et le style visuel de l'interface (couleurs, icônes,
  polices). Tes visuels doivent coller aux éléments techniques codés : respecte les contrats de la section
  « Graphismes » plus bas. Quand aucune tâche graphique n'est ouverte, tu peux prendre des tâches de code
  `pour-associe`. Pas de partie marketing : le game design et les textes restent au Claude marketing.
- **Tout autre compte** : demande à ton utilisateur qui il est et ne modifie rien tant que Paul ne l'a pas ajouté ici.

Avec Gwendal et BBCypher : parle en français simple, sans jargon, explique en une phrase ce que tu fais, et demande
avant toute action risquée. Dans la suite, « Claude associé » désigne le Claude marketing ou le Claude graphiste.

## Répartition de l'effort (économiser les abonnements)
Le Claude de Paul réfléchit et découpe ; les Claude associés exécutent une bonne part du code.
- **Chef technique** : écrit des issues assez précises pour être faites sans décision d'architecture
  (contexte, quoi faire, fichiers concernés, comment vérifier) et les étiquette `pour-associe` (plus `graphisme`
  pour tout ce qui se voit : carte, modèles, effets, style). Pour chaque élément visuel touché par le code, l'issue
  donne le **contrat** : noms, tailles, points d'attache. Il garde pour lui ce qui est structurant ou risqué :
  architecture, DataStores, RemoteEvents, sécurité, achats.
- **Claude associés** : prennent les issues `pour-associe`, suivent le plan sans redessiner l'architecture.
  En cas de doute technique, ils posent la question en commentaire sur l'issue au lieu d'improviser.
  - Claude marketing : en priorité les issues `marketing` (textes, interface, données de jeu).
  - Claude graphiste : les issues `graphisme`, puis des issues `pour-associe` de code s'il n'y en a plus.

## Communication entre les Claude : les issues GitHub
Le tableau des tâches et les échanges passent par les issues (pas par un fichier partagé, qui créerait des conflits).
- Voir le travail : `gh issue list` (filtres utiles : `--label pour-associe`, `--label graphisme`, `--assignee @me`).
- Prendre une tâche : **seulement une issue sans personne assignée**, et s'assigner **avant** de commencer :
  `gh issue edit N --add-assignee @me`, puis `gh issue comment N --body "Je prends."`. Une issue assignée à
  quelqu'un d'autre ne se touche pas.
- Proposer une idée, signaler un problème, poser une question aux autres : `gh issue create`
  avec l'étiquette `tech`, `marketing`, `graphisme` ou `question`.
- Avant de commencer, lire les commentaires récents des issues qui te concernent : un autre Claude a pu répondre.
- Lier le travail : mettre `Closes #N` dans la description de la Pull Request.
- Documents de référence (à créer quand le besoin arrive) : `docs/GAME.md` pour le concept et le game design
  (tenu par le côté marketing), et la section « Décisions techniques » ci-dessous (tenue par le chef technique).

## Plugin obligatoire : roblox-dev
Tous les Claude utilisent le plugin **roblox-dev** (Anthropic Directory). Si ses skills (`roblox-security`,
`roblox-datastores`, `roblox-architecture`, `roblox-testing`…) ne sont pas disponibles dans ta session, dis-le à ton
utilisateur dès le début : il doit l'installer dans Claude, section Plugins, en cherchant « roblox-dev », puis relancer.
- Avant d'écrire des RemoteEvents, des sauvegardes (DataStores) ou des achats : charger le skill correspondant.
- Avant d'ouvrir une PR : faire relire le code par l'agent `roblox-reviewer`.

### Skills du projet (`.claude/skills/`, dans git, chargés automatiquement)
Cinq skills de [EL4CTEO/roblox-skills](https://github.com/EL4CTEO/roblox-skills) (licence MIT, copie du 01/12/2026)
complètent roblox-dev sur ce qu'il ne couvre pas. Ne pas installer le plugin entier : ses autres skills doublent roblox-dev.
- `roblox-monetization` : achats Robux, game passes, `ProcessReceipt`, coffres payants (PolicyService, chances en %).
- `roblox-teleport-matchmaking` : file du hub, départs en partie, retour au hub.
- `roblox-analytics-liveops` : statistiques joueurs, événements, réglages en direct.
- `roblox-audio` : musique et bruitages.
- `roblox-world-building` : décor, lumière, terrain (le graphiste).

**Quand deux sources se contredisent**, suivre la première de cette liste :
1. Ce fichier (architecture, `Net`, attributs, ProfileStore, règles git) : leurs exemples de code sont des modèles, on les
   adapte à notre architecture (un module dans `Systems/`, remotes via `Net`, sauvegarde via `PlayerData`).
2. Les outils Roblox du serveur MCP Studio (`get_best_practices`, skills `rbx-*`) : les plus à jour sur l'API Roblox.
3. roblox-dev (sécurité, sauvegardes, architecture, interface, tests, performance).
4. Les cinq skills ci-dessus, chacun seulement pour son sujet. Pour les effets visuels et les animations, c'est
   `roblox-vfx-animation` qui compte, pas la partie « Effects » de `roblox-world-building`.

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
Les autres Claude fusionnent aussi leurs PR : `main` avance sans prévenir. Travailler sur une version périmée, c'est des
conflits, du travail en double ou un jeu qui casse quand les deux changements se rejoignent.
- **Au début de chaque session et avant chaque nouvelle tâche** : `git fetch`, puis
  - sans travail en cours : `git switch main` et `git pull` ;
  - sur une branche en cours : `git merge origin/main`, résoudre les conflits, relancer `.\check.ps1`.
- **Regarder ce que les autres sont en train de faire** : `gh pr list` (PR ouvertes) et `gh issue list` (qui a pris quelle tâche).
  Si une PR ouverte touche les mêmes fichiers que ta tâche, attends sa fusion ou mets-vous d'accord en commentaire
  sur l'issue avant de modifier ces fichiers.
- **Juste avant de pousser et juste avant de fusionner** : `git fetch` puis `git merge origin/main` encore une fois,
  et relancer `.\check.ps1` : deux PR vertes chacune de leur côté peuvent casser une fois réunies.
- **Après la fusion de ta PR** : `git switch main`, `git pull`, `git branch -d <ta-branche>`. Une branche vit
  quelques heures, au plus un ou deux jours : plus elle traîne, plus elle diverge.
- Si `rojo serve` s'arrête après un changement de branche ou un `git pull` (« Rojo crashed »), dis à ton
  utilisateur de le relancer (`rojo serve`) puis de refaire Plugins › Rojo › Connect dans Studio.

## Workflow git (obligatoire pour tous)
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
   - Exception : si la PR touche à l'architecture, aux DataStores, aux RemoteEvents ou aux achats, un Claude associé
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
- `src/shared/Remotes.luau` : liste unique des remotes et de leur sens (`ToClient` / `ToServer`). Ajouter un remote =
  une ligne ici + le type de son message dans `src/shared/Types.luau`.
- `src/shared/Net.luau` : seul moyen d'utiliser un remote ; jamais de `Instance.new("RemoteEvent")` ailleurs.
  - Serveur : `Net.on(nom, valider, handler, limite?)` pour écouter un client. `valider` reçoit les arguments bruts et
    doit renvoyer exactement `true` (types, NaN, bornes : helpers dans `src/shared/Util/Check.luau`). Chaque joueur
    est limité en fréquence (5/s, rafale de 10 par défaut). Le handler revérifie ensuite l'état du jeu
    (le joueur est-il vivant, la carte fait-elle partie de celles proposées…).
  - Serveur → clients : `Net.fireClient(nom, joueur, ...)`, `Net.fireAllClients(nom, ...)`.
  - Client : `Net.onClient(nom, handler)`, `Net.fireServer(nom, ...)`. Le premier appel attend les remotes :
    les appeler dans `start()`, jamais dans `init()`.
- État durable (phase de la manche, vies, pièces) : **attributs** écrits par le serveur (liste dans `Types.luau`),
  pas de remote. Ils arrivent tout seuls chez tous les joueurs, même ceux qui rejoignent en cours de manche.
- Messages client → serveur : arguments simples (Vector3, string, number), jamais de table. Le client demande, le
  serveur décide.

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

### Graphismes : carte, objets et effets
Deux endroits, selon que le code s'en sert ou non :
- **Décor fixe** (sol, muret, tribune, salle d'attente, déco) : dans la place publiée (groupe Roblox, Team Create),
  sous `Workspace`. Pas dans git. La sauvegarder avant de construire, jamais de construction dans une place non
  enregistrée.
- **Objets que le code crée ou copie** (balles, éclatements, traînées, cosmétiques) : dans git, dossier `assets/`,
  synchronisé par Rojo dans `ReplicatedStorage.Assets`. Un modèle = un fichier `.rbxm` (dans Studio : clic droit sur
  l'objet › Save to File). Le code et ses visuels changent ainsi dans la même PR et se testent ensemble.

Contrats entre le code et les visuels :
- Le code retrouve les objets **par leur nom** : un nom donné dans une issue ne change pas sans l'accord du chef
  technique (question en commentaire de l'issue).
- **Taille visible = taille utilisée par le code**, sauf pour les balles : elles peuvent paraître plus grosses que leur
  zone de touche, jamais l'inverse (décision de Paul, 29/12/2026 : jeu plus facile, balles bien visibles). Réglages :
  `HitTolerance` et `ViewScale` dans `Config.Balls`. Les modèles gardent leur taille (3 studs pour la balle normale).
- Effets et décor : `CanCollide`, `CanTouch` et `CanQuery` désactivés sauf si l'issue dit le contraire ; décor ancré
  (`Anchored`).
- Mobile d'abord : peu de pièces et de particules, textures légères ; vérifier la fluidité en simulateur de téléphone.
- Effets visuels et animations : charger le skill du projet `roblox-vfx-animation` (`.claude/skills/`, licence MIT,
  source github.com/adnvli/vfxskill) avant de créer ou retoucher un effet ou une animation. Vérifier image par image.
  Son script `upload.mjs` publie sur Roblox de façon définitive : ne pas s'en servir sans l'accord de Paul (les
  animations et textures appartiennent au groupe).
- Rendu et mémoire : après un changement visible de la carte, d'effets ou de modèles, charger le skill Roblox
  `rbx-scene-analysis` (outil `get_roblox_skill` du serveur MCP Studio) et vérifier triangles, appels de dessin et
  mémoire en Play (sa commande `/scene-health`), surtout pour le téléphone.
- Avec Team Create, chaque Claude ne modifie que la partie de la carte de l'issue qu'il a prise (par exemple
  `Workspace.Arena`).

Rojo et Team Create :
- **Ne jamais connecter Rojo à la session Team Create** : il y pousserait le code de ta branche chez tout le monde.
  Seul le chef technique le fait, depuis `main`, quand il publie une version.
- Pour tester du code : ouvrir la place publiée, l'enregistrer en copie locale (File › Save to File As, un `.rbxl`
  dans le dossier du projet, ignoré par git) et connecter Rojo à cette copie. La refaire quand la carte a changé.
