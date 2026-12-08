# Passation : construire l'arène et la salle d'attente (issue #16)

> Document de passation pour une nouvelle conversation Claude. Il résume l'état des lieux et le travail à faire.
> À lire avec `CLAUDE.md` (règles du projet) et `docs/GAME.md` (concept, sections 2, 3 et 4).

## 1. Qui tu es, avec qui tu parles
- Compte GitHub de l'utilisateur : **`BBCypher`** → tu es le **Claude graphiste** (voir `CLAUDE.md`).
- Parle en français simple, sans jargon. Explique en une phrase ce que tu fais, demande avant toute action risquée.
- Début de session obligatoire : `git fetch`, `git switch main` + `git pull` (rien n'est en cours), puis `gh pr list` et
  `gh issue list`.

## 2. État de la machine (déjà fait, ne pas refaire)
- `setup.ps1` a été lancé : `gh` (connecté en BBCypher), `rokit`, `rojo`, `selene`, `stylua`, plugin Rojo pour Studio et
  Claude Code sont installés.
- **Blender 5.3.1** installé via `winget` (inutile pour l'arène : voir section 6).
- Dans une session déjà ouverte, `gh` n'est pas dans le PATH : l'appeler par `"$env:ProgramFiles\GitHub CLI\gh.exe"`
  (ou redémarrer le PC / rouvrir le terminal).
- Le serveur MCP `Roblox_Studio` est déclaré dans `.mcp.json` et fonctionne. Avant tout appel :
  `list_roblox_studios` (donne le `studio_id`), puis `list_roblox_skills` et charger le skill utile.
- Le plugin `roblox-dev` est disponible (skills `roblox-architecture`, `roblox-ui`, etc.).
- Rien n'est assigné à BBCypher pour l'instant. **Prends #16 toi-même** (voir section 3), puis lis les commentaires.

## 3. La tâche : issue #16 « Arène et salle d'attente en blocs gris (Studio) »
Étiquettes : `pour-associe`, `graphisme`. Pas de PR : tout vit dans la place Roblox, pas dans git.

Prise de la tâche (à faire avant de commencer) :
```
gh issue edit 16 --add-assignee @me
gh issue comment 16 --body "Je prends."
```
Fin de tâche : commenter l'issue avec des captures (vue de dessus et depuis la tribune), puis la fermer.

### ⚠️ Condition bloquante
L'issue dit : **bloqué tant que Paul n'a pas publié la place dans le groupe Roblox avec Team Create activé.**
Ne jamais construire dans une place non enregistrée : le travail serait perdu.
1. Vérifier avec l'utilisateur (ou en commentaire de l'issue #16 pour Paul) que la place est publiée et que Team Create
   est actif.
2. Ouvrir la place publiée dans Studio, `list_roblox_studios` doit la montrer (`persistedToCloud`, `placeId`).
3. **Ne jamais connecter Rojo à la session Team Create** (il pousserait le code de la branche chez tout le monde).
   Pour l'arène, Rojo n'est pas nécessaire du tout.
4. Chaque Claude ne touche que sa partie de la carte : ici `Workspace.Arena` et `Workspace.Lobby`.

## 4. Contrat à respecter exactement (le code de Paul retrouve les objets par leur NOM)
Tout est **ancré** (`Anchored = true`). Effets et décor : `CanCollide`, `CanTouch`, `CanQuery` désactivés sauf
indication contraire (le sol, le muret et les gradins restent solides pour que les joueurs marchent dessus).

```
Workspace
├── Arena (Model)
│   ├── Floor            cylindre plat, ~60 studs de diamètre
│   ├── Wall (Model)     muret circulaire ~4 studs de haut (plusieurs parts regroupées)
│   ├── Cannons (Folder)
│   │   └── Cannon1 … Cannon8 (Model)   réguliers sur le muret, tournés vers le centre
│   │        ├── PrimaryPart             (à définir sur le Model)
│   │        ├── Muzzle   (Part)         bouche du canon, à hauteur de poitrine d'un personnage
│   │        └── Light    (Part)         bien visible : le code la colore 0,5 s avant le tir
│   ├── SpawnPoints (Folder)   12 parts invisibles (Transparency = 1, CanCollide = false), bien espacées au sol
│   └── Tribune (Model)        gradins autour du muret, vue sur toute l'arène
│        └── TribuneSpawn      part invisible
└── Lobby (Model)        salle d'attente vide, à côté de l'arène
     └── LobbySpawn      (SpawnLocation)
```
- Supprimer la `Baseplate` et la `SpawnLocation` du modèle de départ.
- Les noms ci-dessus ne changent **jamais** sans l'accord de Paul (question en commentaire de l'issue).

### Repères chiffrés (GAME.md, sections 2 à 4)
- Arène : cercle plat, **60 studs de diamètre** (rayon 30). Le muret porte les 8 canons et fait disparaître les balles.
- Balles : sphères de **3 studs**, tirées **à hauteur de poitrine**, tout droit, sans gravité. `Muzzle` doit donc être à
  environ 2,5 à 3 studs au-dessus du sol (hauteur de poitrine d'un R15), et le muret assez haut (4 studs) pour les arrêter.
- 8 canons → un tous les 45° (0°, 45°, 90°…), posés sur le muret, face au centre.
- 12 joueurs max → 12 `SpawnPoints` espacés (ex. un anneau de rayon ~18-20 studs, un point tous les 30°) : personne
  ne doit apparaître collé au muret.
- Petit bond de ~3 studs et dash de ~12 studs : laisser le sol **plat et sans obstacle** (les piliers viennent en MAJ 2).
- Tribune : autour de l'arène, au-dessus du muret, pour voir toute l'arène. Elle accueille aussi les joueurs arrivés
  en cours de manche.
- Salle d'attente : lieu vide à côté de l'arène (assez loin pour ne pas se chevaucher), on peut y sauter et dasher.
  Le compte à rebours (15 s) est géré par le code.
- Style : **blocs gris**, formes simples, sans décor. L'ambiance définitive n'est pas choisie (issue #26 : à décider
  entre le Claude graphiste et le Claude marketing). Garder des gris neutres, faciles à recolorer plus tard.
- Mobile d'abord : peu de pièces. Éviter de multiplier les parts du gradin ou du muret.

## 5. Comment construire et vérifier
Construire à la main dans Studio, ou par MCP (`execute_luau` en mode édition, côté serveur).
Conseil : écrire un seul script Luau qui crée toute la structure (boucles pour les 8 canons, les 12 spawns, les
segments du muret) plutôt que de placer 100 parts à la main ; le relancer proprement (supprimer `Workspace.Arena`
avant de la recréer) si on ajuste.

Vérifications (à lancer par `execute_luau`, mode édition) :
```lua
local a = workspace.Arena
assert(#a.Cannons:GetChildren() == 8, "il faut 8 canons")
assert(#a.SpawnPoints:GetChildren() == 12, "il faut 12 points d'apparition")
for _, c in a.Cannons:GetChildren() do
	assert(c:FindFirstChild("Muzzle") and c:FindFirstChild("Light"), c.Name .. " : Muzzle ou Light manquant")
	assert(c.PrimaryPart, c.Name .. " : PrimaryPart manquante")
end
assert(a:FindFirstChild("Floor") and a:FindFirstChild("Wall") and a:FindFirstChild("Tribune"))
assert(a.Tribune:FindFirstChild("TribuneSpawn"))
assert(workspace.Lobby.LobbySpawn:IsA("SpawnLocation"))
for _, d in a:GetDescendants() do
	if d:IsA("BasePart") then assert(d.Anchored, d:GetFullName() .. " n'est pas ancrée") end
end
print("Arène OK")
```
Ensuite : captures d'écran (outil `screen_capture`) **vue de dessus** et **depuis la tribune**, jointes en commentaire de
l'issue #16. Puis : **Fichier › Publier sur Roblox** (et sauvegarder avant de construire).

## 6. À savoir sur les outils graphiques
- **Studio seul suffit pour #16** (blocs gris = parts simples). Blender n'est pas nécessaire ici.
- Blender servira plus tard pour des modèles sur mesure (cosmétiques, balles spéciales) : export FBX/glTF, import via le
  skill Roblox `rbx-import-asset`. Garder des modèles à peu de polygones pour le mobile.
- Les outils de génération du serveur Studio (`generate_mesh`, `generate_material`, `generate_texture`) existent, mais
  ne les utiliser que pour la phase « ambiance » (#26), pas pour les blocs gris.

## 7. Après l'arène : les autres issues graphiques libres
| Issue | Sujet | Remarque |
|---|---|---|
| #25 | Visuels des balles et de leur éclatement | Fichiers `assets/BallNormal.rbxm`, `BallRolling.rbxm`, `BallBurst.rbxm` ; balle 3×3×3 studs ; **30 particules max** au total ; passe par une PR (`.\check.ps1` doit afficher « Tout est OK »). Les balles se testent mieux une fois l'arène construite. |
| #26 | Proposer 2 ou 3 ambiances visuelles | Étiquettes `marketing` + `graphisme` ; un commentaire de Paul dit que le choix est délégué au Claude graphiste et au Claude marketing. |

## 8. Règles git rappelées (si une PR est nécessaire, par ex. pour #25)
- Jamais de commit ni de push sur `main`. Branche : `bbcypher/<sujet-court>` (le préfixe est le prénom/pseudo).
- Commits en français, petites PR, `Closes #N` dans la description, `.\check.ps1` avant de pousser.
- Ne jamais modifier `setup.ps1`, `check.ps1`, `.githooks/`, `.github/` ni `CLAUDE.md` sans que Paul le demande.
- Ce fichier (`claudeDesignArene.md`) est une note de passation, commitée sur la branche `features/design` : à supprimer
  une fois l'issue #16 terminée.
