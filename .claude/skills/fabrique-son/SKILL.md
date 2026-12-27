---
name: fabrique-son
description: Fabriquer les bruitages du jeu par calcul (Python), sans rien enregistrer ni emprunter — trouver l'idée, empiler les couches, caler sur une animation, contrôler, faire écouter plusieurs versions, retoucher, brancher dans le jeu. À charger dès qu'on veut un son, un bruitage, un jingle, une ambiance ou une boucle sonore, même sans dire « son » ni « skill » — « fais un bruit pour… », « il manque un son quand… », « plus grave », « ça sature », « ça fait cheap », « on ne l'entend pas sur téléphone », « trop agressif », « propose-moi trois versions ». Pour les réglages audio de Roblox (son placé dans le décor, voix, mixage), charger aussi roblox-audio.
---

# Fabriquer un son

Un son = une fonction Python qui empile des couches. L'outil la calcule en quelques secondes, la contrôle, la dessine et
prépare une page où la personne écoute et compare.

**Tu n'entends pas.** Tu peux mesurer un son et le voir, jamais dire qu'il est beau. C'est l'oreille de la personne qui décide :
propose des versions différentes, dis ce que tu as mesuré, et n'écris jamais « ça sonne bien ».

`K` = le dossier de ce skill dans la suite (dans le projet : `.claude/skills/fabrique-son`).
- `references/exemple.py` : cinq sons complets qui marchent. **Partir de lui.**
- `references/recettes.md` : quelle couche pour quel effet, et comment traduire une critique en réglage. **À lire avant d'écrire.**
- `scripts/sons.py` : la boîte à outils (matière, instruments, assemblage, contrôles, page d'écoute).

## Les étapes
1. **Cadrer.** Quand se déclenche-t-il, combien de fois par minute, qui l'entend, avec quels autres sons ? Chercher dans le code
   le moment exact (durée de l'animation, instant du choc) avant de demander.
   - Un son de la bibliothèque gratuite de Roblox suffit parfois : le « dash » et le « boing » du jeu ont été choisis ainsi, à
     l'essai en jeu. Fabriquer vaut le coup quand il faut coller à une animation, à une série ou à notre univers.
2. **Écrire trois versions vraiment différentes** (matière, taille ou humeur), pas trois réglages de la même. Fichier de travail hors
   de git (scratchpad), copié de `exemple.py`. Raconter chaque son en une phrase dans `dit` : c'est ce qui s'affiche sous le bouton.
3. **Fabriquer** :
   ```bash
   PYTHONIOENCODING=utf-8 "$PY" mes_sons.py --vers <dossier d'essais>     # tout, avec la page d'écoute
   PYTHONIOENCODING=utf-8 "$PY" mes_sons.py PorteB --vers <dossier>       # un seul
   ```
   `$PY` : un Python qui a numpy. Essayer `python`, puis celui de Blender
   (`C:/Program Files/Blender Foundation/Blender */*/python/bin/python.exe`). S'il n'y en a aucun, demander avant d'installer numpy.
   Sans ffmpeg, l'outil écrit des `.wav` : Roblox les accepte aussi, rien à installer.
4. **Lire le rapport.** Régler chaque ATTENTION ou savoir dire pourquoi elle est voulue.
5. **Regarder l'image** de chaque son avec Read : en haut le volume, en bas les hauteurs (graves en bas, pointillés à 100, 1 000 et
   10 000 Hz), un trait vertical toutes les 0,1 s (0,5 s si le son dure plus de 1,2 s). Se demander :
   - le choc tombe-t-il au bon moment ? le début est-il franc, ou y a-t-il un blanc ?
   - y a-t-il de la matière entre 200 et 2 000 Hz, ou seulement une bande collée en bas ?
   - la fin s'éteint-elle, ou est-elle coupée ? Une petite tache verticale isolée = un clic : une note arrêtée trop tôt.
   - une couche en écrase-t-elle une autre ?
   - les trois versions se ressemblent-elles sur l'image ? Alors elles se ressemblent à l'oreille : recommencer.
6. **Faire écouter** : donner `ecouter.html` (un seul fichier, à ouvrir dans le navigateur ou à envoyer à quelqu'un). Cocher « comme sur
   un téléphone » ; « 8 fois de suite » pour un son fréquent. Demander laquelle, et ce qui gêne, en mots simples.
7. **Retoucher.** Ne changer **que** ce qui est critiqué, en gardant l'ancienne version à côté pour comparer. Un son validé ne se
   touche plus. Les mots de la personne se traduisent en réglages avec le tableau de `recettes.md`.
8. **Validé** : ranger et brancher (plus bas). Noter ici ce qui a plu ou déplu, avec ses mots.

## Ce qui fait un bon son de jeu
- **Trois couches.** L'attaque (0 à 20 ms) dit la matière, le corps (jusqu'à 0,2 s) dit le poids, la queue dit le lieu. S'il fait
  « cheap », il en manque presque toujours une.
- **Le téléphone d'abord.** Un grave seul y disparaît : garder de la matière entre 200 et 2 000 Hz. Nos sons perdent de 0 à 11 dB
  (colonne « téléphone ») ; au-delà de 12, l'outil prévient.
- **Plus il est fréquent, plus il est court et discret** : moins de 0,5 s, peu d'aigu, volume bas, et une hauteur qui varie un peu à
  chaque fois (`Sounds.play(nom, 0.95 à 1.05)`). Un moment rare peut durer de 2 à 5 s.
- **Calé sur l'image.** Le moment du choc est une constante en haut du fichier, la même que dans l'animation, et passe dans `pic` :
  l'outil vérifie qu'il tombe juste. Un seul fichier pour toute la séquence vaut mieux que cinq sons lancés à la suite.
- **La même gamme** pour les sons qui se suivent ou se superposent. Coffres, emotes et figures partent du ré (`note(0)`) ; l'arène
  libre et sa musique sont en do.
- **Une série qui monte** (raretés, paliers) : même geste de départ, puis plus de couches, plus long, plus grave en bas et plus haut en
  haut. Modèle : l'ouverture des coffres, de 1,9 s à 4,8 s.
- **Rien d'emprunté** : pas de mélodie connue, pas de son d'un autre jeu imité à l'identique, pas d'extrait. C'est ce qui permet de publier.

## Mettre dans le jeu
Suivre CLAUDE.md (branche, `check.ps1`, relecture, PR). Pour un son que seul le joueur concerné entend :
1. Le script va dans `art/sons/<sujet>.py`, les sons dans `art/sons/<sujet>/` :
   `… art/sons/<sujet>.py --vers art/sons/<sujet> --sans-page`. Changer la ligne `SKILL` du script comme écrit dans `exemple.py`.
   Le même script redonne toujours le même son : Paul peut le refaire sans demander.
2. `src/shared/Config.luau`, dans `Sounds` : `Nom = { Id = "", Volume = 0.5, Speed = 1 }, -- quand il se joue`. Un `Id` vide ne joue rien et ne
   fait pas d'erreur : le code peut partir avant la publication. Volumes déjà utilisés : 0,25 (très fréquent) à 0,9 (rare).
3. `src/client/Controllers/Sounds.luau` : ajouter `| "Nom"` au type `Name` et `make(output, "Nom", Config.Sounds.Nom)` dans `init`.
4. À l'endroit voulu : `Sounds.play("Nom")`. Le réglage de volume du joueur est déjà pris en compte.
5. La PR dit à Paul quels fichiers publier au nom du groupe et où mettre les numéros. **Ne rien publier soi-même** : c'est définitif et contrôlé
   par Roblox. Limites : 20 Mo, 7 minutes, `.ogg` `.wav` `.mp3` `.flac`.

Un son que les autres doivent entendre, ou qui vient d'un endroit du décor : question à Paul en commentaire de l'issue, et skill `roblox-audio`.

**L'écouter dans le jeu avant publication** (sur ce PC seulement, sans toucher aux fichiers du projet) : copier le son dans le Studio **qui tourne**
(`(Get-Process RobloxStudioBeta).Path`, à côté : `content/sounds/essais-son/`), lancer Play, puis envoyer ceci à `execute_luau` (Client) :
```lua
local sortie = game:GetService("SoundService").JeuSons
local lecteur, fil = Instance.new("AudioPlayer"), Instance.new("Wire")
lecteur.Asset, lecteur.Volume, lecteur.Parent = "rbxasset://sounds/essais-son/PorteB.ogg", 0.5, sortie
fil.SourceInstance, fil.TargetInstance, fil.Parent = lecteur, sortie, lecteur
while not lecteur.IsReady do task.wait() end -- bloqué ici : mauvais dossier ou mauvais nom
lecteur:Play()
```
Le dossier change à chaque mise à jour de Studio : si le son ne vient plus, le recopier. Une adresse `rbxasset://` ne part jamais dans une PR.

## Nos sons déjà faits, à copier plutôt que réinventer
| Script | Ce qu'on y trouve |
|---|---|
| `art/sons/figures.py` | sept sons de moins de 0,5 s, un caractère chacun |
| `art/sons/emotes.py` | séquences de 3 à 12 s calées sur un geste, boucles, petit morceau rythmé |
| `art/sons/coffres.py` (PR 297) | série par rareté, choeurs, cuivres ; validés par BBCypher |
| `art/sons/trou_noir.py` (PR 324) | grondement qui monte, plongée, écran qui se rouvre |
| `art/sons/pouf.py`, `pouf2.py` | le double saut, et sa montée vers l'aigu |
| `art/haltere/sons.py` | la musique en deux couches de l'arène libre (Paul) |

`figures.py`, `emotes.py` et `trou_noir.py` utilisent les mêmes noms que `sons.py` : leurs couches se copient telles quelles.
Mesurer un son existant pour s'y comparer : `"$PY" K/scripts/sons.py fichier.ogg`.

## Faire grandir ce skill
Nouvelle leçon (refus, piège, recette qui a plu) : l'ajouter ici ou dans `recettes.md`, en une ligne, et enlever ce qui est devenu faux.
