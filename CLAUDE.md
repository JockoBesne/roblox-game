# Projet Roblox — règles pour Claude

Deux personnes codent en parallèle sur ce dépôt, chacune avec son propre Claude :
- **Paul** : le technicien, il relit et fusionne les Pull Requests.
- **Son associé** : pas développeur. Avec lui, parle en français simple, explique ce que tu fais
  en une phrase, sans jargon, et demande avant toute action risquée.

## Stack
- Jeu Roblox en **Luau**, synchronisé avec Roblox Studio par **Rojo** (`default.project.json`).
- `src/server` → ServerScriptService, `src/client` → StarterPlayerScripts, `src/shared` → ReplicatedStorage.
- `*.server.luau` = Script, `*.client.luau` = LocalScript, `*.luau` = ModuleScript. Mettre `--!strict` en tête.
- Le serveur fait autorité : ne jamais faire confiance au client. Toute donnée reçue via RemoteEvent/RemoteFunction
  est validée côté serveur (type, bornes, cooldown).
- Tester : `rojo serve`, puis Studio > Plugins > Rojo > Connect, puis Play.

## Workflow git (obligatoire)
1. Avant de commencer : `git switch main`, `git pull`, puis `git switch -c <prenom>/<sujet-court>`.
2. Jamais de commit sur `main`. Jamais de push sur `main`. Jamais de `--force`, de `--no-verify`, de `git reset --hard`
   ni de rebase sur une branche déjà poussée.
3. Petits commits clairs, en français. Petites Pull Requests (un sujet = une PR) pour limiter les conflits.
4. Avant de pousser, tout doit passer :
   `stylua src` (formate), `selene src` (lint), `rojo build -o build.rbxl` (compile).
5. Pousser la branche puis `gh pr create` avec un résumé simple de ce qui change et comment le tester.
6. **Ne jamais fusionner une PR** (`gh pr merge` interdit) : c'est Paul qui relit et fusionne.
7. Si `main` a avancé : `git fetch` puis `git merge origin/main` dans la branche, résoudre les conflits, repousser.
8. Ne jamais modifier `setup.ps1`, `.githooks/`, `.github/` ni ce fichier sans que Paul le demande.
