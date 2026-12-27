# Recettes

## Quelle couche pour quel effet
Durées en secondes, hauteurs en Hz. `(moment, son)` : une couche de `mix`.

| On veut | Couches |
|---|---|
| Coup sourd | `glide(0.4, 150, 45, 0.1)` + `noise(0.05, 900, 5000) * np.exp(-time(0.05) / 0.008)` pour l'attaque |
| Explosion | `boum(1.6, 1.2)`, précédée d'un court silence ou d'un souffle qui monte |
| Bois, porte, caisse | `wood(1)` ; `wood(0.6)` gros, `wood(2)` petit |
| Serrure, clic de métal | `latch(1)` ; deux clics à 0,08 s d'écart font « clic-clac » |
| Lame, épée | `ring(1, [3120, 4470, 6230, 8050], [0.7, 0.5, 0.3, 0.2], [0.4, 0.32, 0.22, 0.12])` + `swish` juste avant |
| Verre, cristal, magie | `bell(note(s), 1.2, 0.4, 0.3)` sur plusieurs notes, à 0,05 s d'écart, d'un côté à l'autre |
| Air fendu, coup esquivé | `swish(0.16, 1500, 6000)` |
| Vent, plongée, aspiration | `vent(d, lambda t: 260 * 2 ** (4 * (t / d) ** 1.8))` : monte ; signe moins : descend |
| Grondement, machine | sinus de 40 à 120 Hz dans `np.tanh(3 * …)`, qui bat à 5 à 11 Hz, plus un souffle au-dessus de 400 Hz |
| Électricité, feu, braises | `crepite(d, 30 à 90)` ; feu : ajouter `noise(d, 60, 700)` |
| Triomphe | `saw(note(s), …)` sur un accord (−12, 0, 4, 7), puis `choir((0, 4, 7, 12), 2)` |
| Mystère, menace | `nappe(3, (-24, -17, -11))` : l'écart de 6 ou 11 demi-tons met mal à l'aise |
| Récompense | trois à cinq `bell` qui montent (12, 16, 19, 24) |
| Échec, éteint | un ton qui descend : `glide(0.5, 420, 160, 0.2, 0.2)` |
| Asiatique | `corde(s)` sur les notes 0, 2, 5, 7, 9 |

Accords : majeur (joyeux) 0, 4, 7 ; mineur (sombre) 0, 3, 7 ; ouvert (épique, neutre) 0, 7, 12.

## Traduire une critique
| On entend | Changer |
|---|---|
| « Pas assez puissant » | pas le volume : une attaque plus nette, un grave qui descend (`glide`), 0,05 à 0,1 s de vide juste avant |
| « Trop agressif », « ça pique » | baisser ce qui est au-dessus de 4 000 Hz (`noise(d, lo, 4000)`), attaque un peu plus lente |
| « Étouffé », « mou » | plus d'attaque entre 2 000 et 6 000 Hz, moins de `salle` |
| « Trop grave » / « trop aigu » | multiplier toutes les hauteurs (× 1,3 ou × 0,75) ; pour un essai rapide, `Speed` dans Config |
| « Cheap », « bip d'ordinateur » | un ton pur est resté seul : ajouter une attaque en bruit, deux voix légèrement désaccordées, une `salle` |
| « Brouillon » | trop de couches au même moment ou à la même hauteur : en retirer, décaler de 0,03 à 0,1 s |
| « Ça sature » | baisser la couche grave avant de baisser le reste |
| « Trop long » | raccourcir la queue (`decay`, `salle`), garder l'attaque |
| « Fatigant » | plus court, moins fort, hauteur qui varie à chaque lecture |
| « On ne l'entend pas » en jeu | essayer d'abord « comme sur un téléphone » ; sinon une autre bande que la musique, pas plus de volume |
| « En retard » | blanc au début du fichier, ou lancé après l'image : regarder l'image du son et `pic` |

## Pièges connus
- Un son s'arrête d'un coup → un clic. Les notes et la fin du fichier s'éteignent toutes seules ; pour une couche faite à la main ou
  coupée exprès au milieu, la fondre sur 0,01 s avec `forme`.
- Une boucle claque à chaque tour → `fermer()`, et `boucle=True` dans la liste. Une boucle d'ambiance se joue bas : régler son `Volume`, pas le fichier.
- Un souffle très large (stéréo) s'affaiblit sur le haut-parleur unique d'un téléphone : l'outil le signale (« s'efface en mono »).
- Tous les sons sortent au même niveau maximum : l'équilibre entre eux se fait avec `Volume` dans Config, à l'essai en jeu.
- Une séquence longue calée sur une animation : si l'animation change, le son est faux. Reprendre la même constante des deux côtés.
- Un écho trop présent sur un son fréquent fait un brouillard : pas de `salle`, ou 0,3 s à 0,15.

## Repères mesurés sur nos sons (décembre 2026)
| Son | Durée | Force | Téléphone |
|---|---|---|---|
| Figures (à chaque esquive) | 0,45 à 0,5 s | −10 à −14 dB | 0 à −5 dB |
| Double saut | 0,4 s | −12 dB | −11 dB |
| Appui sur un coffre | 0,45 s | −12 dB | −7 dB |
| Ouverture d'un coffre | 1,9 à 4,8 s | −9 à −11 dB | −1 à −2 dB |
| Emotes | 3 à 12 s | −4 à −12 dB | −1 à −9 dB |
| Boucles d'emote | 4 s | −26 dB (fichier volontairement bas) | −1 à −4 dB |
| Trou noir | 1,8 à 3 s | −8 à −13 dB | 0 à −11 dB |
