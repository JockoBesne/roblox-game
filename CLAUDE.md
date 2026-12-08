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

## Workflow git (obligatoire pour les deux)
1. Avant de commencer : `git switch main`, `git pull`, puis `git switch -c <prenom>/<sujet-court>`.
2. Jamais de commit ni de push sur `main` (GitHub le refuse de toute façon). Jamais de `--force`, de `--no-verify`,
   de `git reset --hard` ni de rebase sur une branche déjà poussée.
3. Petits commits clairs, en français. Petites Pull Requests (un sujet = une PR) pour limiter les conflits.
4. Avant de pousser, tout doit passer : `stylua src` (formate), `selene src` (lint), `rojo build -o build.rbxl`.
5. Pousser la branche puis `gh pr create` avec un résumé simple : ce qui change, comment le tester, `Closes #N`.
6. Si `main` a avancé : `git fetch` puis `git merge origin/main` dans la branche, résoudre les conflits, repousser.
7. **Fusion** — seul le Claude de Paul fusionne, uniquement CI verte (`gh pr checks N --watch`) :
   - PR de l'associé : relire `gh pr diff N`, résumer à Paul, et après son accord
     `gh pr review N --approve` puis `gh pr merge N --squash`. Sinon `gh pr review N --request-changes --body "..."`.
   - PR de Paul : GitHub interdit de valider sa propre PR ; Paul est admin, donc quand il le demande
     (« pousse », « livre », « merge ») : `gh pr merge N --squash --admin`.
   - Le Claude marketing ne fusionne jamais (GitHub l'en empêche de toute façon).
8. Ne jamais modifier `setup.ps1`, `.githooks/`, `.github/` ni ce fichier sans que Paul le demande.

## Décisions techniques
(Vide pour l'instant. Le chef technique note ici l'architecture, les conventions et les choix importants.)
