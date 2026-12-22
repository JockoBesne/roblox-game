# Tribunes : lancers, tirage au sort et pronostic

## Pourquoi
Un éliminé ne doit pas s'ennuyer jusqu'à la fin de la Coupe. Il lance des balles sur les joueurs en vie, tirées au
sort avec une animation très satisfaisante, et il parie (sans mise) sur le gagnant.

## Dans le périmètre
- Lancers depuis la tribune, tirage au sort en roulette, pronostic du gagnant.
- Les succès existants `TribuneHits` et `Predictions` comptent enfin.

## Hors périmètre
- Vote et événements de sol (plus tard), emotes, mini-jeux.
- Pièces : le pronostic ne rapporte rien tant que l'économie n'est pas réglée avec Gwendal.
- Visuels définitifs : Paul donnera des références après le code.

## Règles
- Qui : tout joueur en tribune (éliminé ou arrivé en cours), pendant les vagues seulement.
- **Un tirage par arène** : deux hasards indépendants, la balle (son effet) et la rareté (2 à 6 lancers). Au changement
  d'arène, la balle et les lancers restants sont perdus et on peut tirer à nouveau.
  (Remplace « 1 lancer par vague, gardé » de GAME.md : à signaler à Gwendal.)
- Deux gestes : **Tirer** (roulette → la balle en main), puis **viser et lancer**, autant de fois qu'il reste de
  lancers. Ce qui n'est pas lancé à la fin d'une vague reste en main.
- Balles (valeurs dans `Config.Tribune`, à régler en jouant) :

| Balle | Chance | Au sol |
|---|---|---|
| Ralentissement | 40 % | zone de 6 s, vitesse −40 % |
| Glace | 30 % | zone de 6 s, le sol glisse |
| Fragmentation | 20 % | après 0,8 s d'avertissement, éclate en 8 balles |
| Feu | 10 % | s'allume en 1,5 s puis enlève une vie, dure 6 s |

| Rareté | Chance | Lancers |
|---|---|---|
| Commune | 50 % | 2 |
| Rare | 28 % | 3 |
| Épique | 14 % | 4 |
| Légendaire | 7 % | 5 |
| Mythique | 1 % | 6 |

- Zone : rayon 8 studs, 3 zones au plus, bords séparés d'au moins 10 studs. Refus : courbe grise « Wait… », la
  balle reste en main. Les zones disparaissent à la fin de la vague.
- Visée : on maintient le clic ou le doigt, une courbe montre la trajectoire et le point d'arrivée, toujours dans
  l'arène ; on lâche pour lancer.
- « Gêner » : un joueur en jeu pris dans la zone, ou touché par un éclat. Compté une fois par joueur et par lancer.
- Pronostic : un par Coupe, définitif, tant qu'il reste au moins 2 joueurs en vie. Juste si le joueur choisi est
  parmi les gagnants à la fin de la Coupe.

## Le tirage (roulette)
Une bande d'ombres noires de balles défile au milieu de l'écran, ralentit avec un « tic » à chaque case et un léger
dépassement, puis la balle surgit en 3D. Elle commence commune et se charge : à chaque palier de rareté monté, tout
explose à la nouvelle couleur et elle gagne un lancer. Plus elle est rare, plus la finale est forte.
De 6,2 s (commune) à 8,6 s (mythique). Style `Controllers/Cartoon`, formes d'interface sans texture importée, comme `CardReveal`.
Les silhouettes et couleurs suivent l'arène en cours.

## Approches envisagées (résolution des lancers)
1. **Le serveur décide du point d'arrivée et de l'heure** (retenue) : le client n'envoie qu'un point, le serveur le
   vérifie et le vol n'est qu'un dessin. Simple, sûr, même résultat pour tous.
2. Balle physique Roblox : joli mais imprévisible et à surveiller contre la triche.
3. Passer par le système des balles de canon : il ne fait que des lignes droites, pas de courbe ni de zones.

## Technique
- `shared/Util/TribuneRules.luau` (pur, testé) : tirage pondéré, lancers par rareté, placement d'une zone, pronostic.
- `server/Systems/Tribune` : état, remotes, zones, dégâts, succès.
- `client/Controllers` : `TribuneView` (boutons, pronostic), `TribuneDraw` (roulette), `TribuneThrow` (visée, vol,
  zones, glissade).
- Remotes (`Net`) : `DrawBall`, `ThrowBall(point)`, `Predict(userId)` vers le serveur ; `TribuneThrown` vers les clients.
- Attributs du joueur : `ThrowsLeft`, `HeldBall`, `Prediction`.
- Ralentissement : appliqué là où le serveur calcule déjà la vitesse (`Systems/Bonuses`), pour que l'anti-triche
  suive. Glissade : faite par le client (il contrôle sa physique), donc contournable par un tricheur.
- Fragmentation : réutilise les balles de `Systems/Cannons`.

## Vérification
Tests unitaires de `TribuneRules`, puis essai dans Studio à deux joueurs (un éliminé, un en jeu), y compris au format
téléphone.
