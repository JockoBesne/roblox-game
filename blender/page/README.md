# Images de la page Roblox (icône et vignettes)

Résultat : `art/page-du-jeu/` (icône 512 × 512, vignettes 1920 × 1080, moins de 3 Mo). Les arènes et les balles sont celles
du jeu, relevées dans Studio ; le personnage est celui des cartes bonus. À refaire quand une arène change ou pour une mise à jour.

`D` = un dossier de travail hors du dépôt (chemin Windows, `C:/...`). Depuis la racine du projet, dans Git Bash :

1. Studio, en édition, place avec `Workspace.Arena` et `ServerStorage.Arenas` : lancer `relever.luau` (ne modifie rien), puis
   `python blender/page/lire_releve.py $D/arenes.json`.
2. `python blender/page/visages.py $D`
3. `bash blender/page/rendre.sh $D 1 48 stade icone roi cartes a_Sport a_Forest a_Neon a_Gladiator a_Inferno`
   (environ 5 minutes ; pour un essai rapide : `0.5 20` au lieu de `1 48`).
4. `python blender/page/composer.py stade $D sortie.jpg` ; de même pour `arenes`, `cartes`, `roi` et `icone` (en `.png`).

- `scenes.py` : poses, caméras, balles. `composer.py` : aura, traînées, cartes, titres. `heros.py` : le personnage.
- Ne montrer que ce qui existe dans le jeu (règle Roblox). Rien d'important en bas des vignettes : Roblox y affiche le nombre de joueurs.
- Le compte de Studio n'a pas le droit de lire certains maillages (« maillage illisible ») : compléter avec `completer.py`.
- Blender installé ailleurs : définir `BLENDER` (blender.exe, pour `rendre.sh`) et `BLENDER_PY` (son python.exe, pour `composer.py`).

## Propositions de janvier 2027

`art/page-du-jeu/propositions/` : brouillons à améliorer, pas encore validés. Scènes `esquive` (DODGE!), `frole` (TOO CLOSE!),
`survivre` (CAN YOU SURVIVE?), `ensemble` (UP TO 12 PLAYERS) et `icone_stade`. Pour en retoucher une : pose, caméra et balles dans
`scenes.py`, titre et effets dans `composer.py` (même nom de fonction), puis les étapes 3 et 4 avec ce nom.
