# Le jeu : Aura Dodge

> Tenu par le côté marketing. C'est la référence des deux Claude pour le concept et le game design.
> Chaque fonctionnalité porte une étiquette : **Prototype** (à coder en premier), **Sortie** (version publiée)
> ou **MAJ** (mise à jour après la sortie). Les décisions de Paul et les points encore ouverts sont en section 11.
> Tous les chiffres de réglage (vitesses, délais, prix, pièces) vont dans `src/shared/Config.luau`.

## Sommaire
1. [Le concept](#1-le-concept)
2. [Arène, caméra et contrôles](#2-arène-caméra-et-contrôles)
3. [Canons et balles](#3-canons-et-balles)
4. [Déroulé d'une Coupe](#4-déroulé-dune-coupe)
5. [Vies, bonus et combos](#5-vies-bonus-et-combos)
6. [Difficulté](#6-difficulté)
7. [Progression](#7-progression)
8. [Ce qui est sauvegardé](#8-ce-qui-est-sauvegardé)
9. [Monétisation](#9-monétisation)
10. [Feuille de route](#10-feuille-de-route)
11. [Décisions de Paul et points ouverts](#11-décisions-de-paul-et-points-ouverts)

---

## 1. Le concept

### En une phrase
Un jeu de survie à vagues dans une arène ronde : des canons tirent, on esquive avec style, et on choisit des bonus
entre les vagues pour tenir le plus longtemps possible.

### L'histoire du projet
Le jeu est né du mélange de deux idées : un jeu de sport façon balle aux prisonniers (Gweny) et un roguelike à
vagues (Paul). On a gardé l'arène et les balles du premier, les vagues et les bonus du second.

### Le principe
- 4 à 10 canons (selon l'arène) sur le muret tirent des balles sur les joueurs. On esquive en courant, en sautant
  et avec un dash.
- Chaque joueur a 3 vies. À 0, il passe en tribune comme spectateur.
- Les vagues durent 30 s et deviennent de plus en plus difficiles : balles plus rapides, nouveaux types de balles,
  tirs multiples.
- Entre deux vagues, chacun choisit 1 bonus parmi 3 cartes, façon roguelike. Les bonus disparaissent en fin de Coupe.
- Toutes les ~3 vagues, un **événement de sol** change la partie : lave qui clignote avant d'apparaître, sol en
  glace, arène qui rétrécit.
- But : être le dernier survivant, ou tenir jusqu'à la vague 25 pour vaincre l'arène.
- Quand il ne reste qu'un joueur, il gagne la Coupe et continue pour aller le plus loin possible.
- De 2 à 12 joueurs, chacun pour soi. Jouable aussi en solo.

### La boucle de jeu
- **Pendant 30 secondes** : je regarde quel canon s'allume, j'esquive, je tente une figure quand une balle passe
  tout près pour faire monter mon combo.
- **Pendant une Coupe (jusqu'à ~17 min)** : je survis vague après vague en traversant les 5 arènes, je construis
  ma combinaison de bonus, j'essaie d'être le dernier debout.
- **Sur plusieurs jours** : je gagne des pièces et de l'XP, je débloque des cosmétiques, des niveaux, des succès et
  des titres, je grimpe dans les classements, je reviens pour le cadeau de connexion et les défis du jour.

### Ce qui rend le jeu différent
- **Facile à comprendre, dur à maîtriser** : courir, sauter et dasher suffisent pour jouer ; le bouton des figures
  et les combos récompensent les bons joueurs.
- **Chaque Coupe est différente** grâce au tirage des bonus.
- **On s'amuse même éliminé** : en tribune, on lance des emotes, on vote pour le prochain événement de sol et on
  fait un pronostic sur le gagnant.
- **Le style se voit** : combo au-dessus de la tête, traînées de dash, figures. C'est ce qui donne envie d'acheter
  des cosmétiques.
- **Un vrai hub** avant et après chaque Coupe : boutique, portail PLAY NOW, galerie des arènes, classements.
- **Du contenu neuf toutes les 3-4 semaines** : nouvelles balles, obstacles, nouvelles figures, puis un 2e mode de
  jeu (balle aux prisonniers).

### Le modèle économique
Presque tout est cosmétique : rien ne s'achète pour gagner, sauf la seconde chance à 19 R, une fois par Coupe.
Revenus prévus : packs de pièces, seconde chance, game passes (Pièces x2, VIP, emotes), cosmétiques en Robux,
revenu d'engagement Roblox, pubs récompensées. Détails en section 9.

### Public visé
Joueurs Roblox qui aiment les parties courtes et nerveuses, sur mobile comme sur PC.

### Nom et page du jeu *(Sortie)*
**Nom : Aura Dodge** (choisi le 2026-12-09, remplace le nom de travail « Dodge Arena »).
- « Dodge » est le mot que tapent les joueurs de ce genre de jeu dans la recherche Roblox.
- « Aura » est un mot très à la mode chez les jeunes et colle aux figures, aux combos et au style.
- Court : lisible en entier sous une vignette sur mobile, facile à dire à un ami.
- Vérifié dans la recherche Roblox le 2026-12-09 : aucun jeu actif ne porte ce nom. « Dodge or Die » était pris
  (jeu actif d'environ 1 000 joueurs), « Arena Dodge » et « Survive the Cannons » libres mais moins distinctifs.

**Titre affiché sur Roblox** : le nom + un emoji + un mot-clé entre crochets, qui change sans toucher au nom.

| Période | Titre |
|---|---|
| 1re semaine après la sortie | Aura Dodge ⚡ [RELEASE] |
| Ensuite, jusqu'à la 1re MAJ | Aura Dodge 🔥 [5 ARENAS] |
| À chaque mise à jour | Aura Dodge 🔥 [UPDATE N] |

**Description** (en anglais ; les 2 premières lignes sont les seules visibles sur mobile sans « voir plus ») :

```
🔥 Dodge every ball. Build your aura. Be the last one standing!

Up to 8 cannons. 25 waves. 3 lives. How long can you survive?

⚡ DASH past cannonballs and pull off flips for huge combos
🃏 PICK 1 of 3 power-ups between waves: every round is different
🏟️ SURVIVE 5 arenas: Sport, Forest, Neon, Gladiator and Inferno
👑 Be the LAST SURVIVOR and win the crown
🎨 Unlock dash trails, auras and emotes to show off your style

📱 Mobile, PC and console. Solo or up to 12 players!

👍 Like and ⭐ favorite: new content every 3-4 weeks!
🔔 Join our group for news and updates!
```

### Ambiance et style visuel
**5 arènes, une par ambiance** (décidé entre Gweny, BBCypher et Paul, issue #26) :

| Arène | Nom affiché dans le jeu | Ambiance |
|---|---|---|
| Sport | The Stadium | Stade, terrain de sport |
| Forêt | Enchanted Forest | Forêt fantaisie |
| Néon | Neon City | Néo-futuriste, lumières néon |
| Gladiateur | The Colosseum | Arène antique |
| Inferno | Inferno | Lave, flammes, roche sombre |

**Le jeu est écrit en anglais, puis traduit** (#320) : il suit la langue du joueur, qui peut la changer dans les réglages.
11 langues au 28/12/2026 : anglais, français, espagnol, portugais du Brésil, allemand, italien, russe, chinois simplifié,
coréen, japonais et arabe. Restent en anglais partout : les cris de combo, les noms des arènes et ceux des objets de la
boutique.

Les 5 arènes ont la même forme et les mêmes règles, seul le décor et le nombre de canons changent (détail en
section 2). Les arènes s'enchaînent dans un ordre fixe, 5 vagues chacune, avec un trou noir pour passer de l'une à
l'autre (section 4, issues #72 et #136). Une **Coupe** = les vagues 1 à 25, de Sport jusqu'à l'Inferno.

### Références
**À compléter** : jeux Roblox qui marchent et dont on s'inspire pour les mécaniques (pas de copie).
Déjà retenu : le principe des annonces de série de League of Legends, avec nos propres phrases (section 4).

---

## 2. Arène, caméra et contrôles

### L'arène
| Élément | Détail | Quand |
|---|---|---|
| Forme | Cercle plat d'environ 60 studs de diamètre | Prototype |
| Muret | Tout autour, porte de 4 à 10 canons selon l'arène, fait disparaître les balles. On passe à travers les canons (impossible de grimper dessus) | Prototype |
| Tribune | Autour de l'arène, accueille les éliminés | Prototype (simple), Sortie (emotes, votes, pronostics) |
| Décor | Arène vide au prototype, décor complet ensuite | Sortie |
| Ambiances | 5 arènes (Sport, Forêt, Néon, Gladiateur, Inferno) : ordre fixe, une arène toutes les 5 vagues : Sport (vagues 1-5) → Forêt (6-10) → Néon (11-15) → Gladiateur (16-20) → Inferno (21-25, la victoire), #136. Même forme et même taille, mais de plus en plus de canons (4, 6, 7, 8, 10), et des pièges au sol dans Gladiateur et Inferno : chaque arène est plus dure que la précédente (issues #72, #127) | Prototype |
| Obstacles (piliers qui sortent du sol) | Pour varier les esquives | MAJ 2 |

### Caméra *(Prototype)*
- 3e personne, un peu plus reculée et plus haute que celle de Roblox par défaut, rotation libre.
- **Au départ, la caméra est en dézoom complet** (30 studs, le maximum). Dans une arène ronde, les balles viennent de
  partout : de loin, on les voit arriver sans tourner la caméra sans arrêt. Le joueur peut rezoomer s'il le veut.
- Vue à la première personne **bloquée** (zoom minimum).
- Pourquoi : voir les balles arriver de tous les côtés et voir ses propres cosmétiques et figures.

### Contrôles
| Action | PC | Mobile | Manette |
|---|---|---|---|
| Courir | ZQSD / flèches | Joystick à l'écran | Stick gauche |
| Saut | Espace | Bouton saut | A |
| Dash | Shift | Gros bouton rond | B |
| Figure | Clic gauche ou E | Bouton rond | Y |
| Emote (si équipée, aussi en manche) | G | Bouton rond | Croix vers le bas |

Le verrouillage de caméra de Roblox (Shift lock) est **désactivé** : Shift sert uniquement au dash.

### Le dash
- Glisse d'environ 12 studs en 0,25 s dans la direction de la course.
- Recharge de 3 s, affichée par une jauge circulaire.
- Pas d'invincibilité pendant le dash (seul le bonus épique Fantôme fait exception).
- Le dash part tout de suite sur l'écran du joueur (pour que ce soit réactif), puis le serveur vérifie la recharge
  et la distance.
- Simple glissement : les figures ont leur propre touche (voir « Les figures » ci-dessous).

Vitesse de course : 20.

### Le saut
- Saut de 6,5 studs (passé de 5 à 6,5 dans l'issue #91 : le saut de 5 paraissait trop petit).
- Sert à passer les balles qui roulent au sol (à partir de la vague ~3), pas celles qui arrivent à hauteur de poitrine.
- Les balles en l'air passent au-dessus du joueur qui reste au sol : elles ne touchent que celui qui saute.
- On peut sauter pendant un dash, et après un dash on garde sa vitesse de marche. *Prototype.*
- Double saut : seulement avec la carte Double saut (section 5). Même animation que le saut, 2e bond de 8,5 studs
  (#124). *Prototype.*

### Les figures *(Prototype)*
- Une touche à part, en plus du dash (décision de l'issue #91) : le dash reste un glissement rapide, les figures
  gardent toute leur durée et restent spectaculaires.
- 2 figures, au sol seulement. La figure fait un bond (hauteur d'un saut, ~18 studs devant, #120) en ~0,6 s
  (#123) et change selon la direction, par rapport à la caméra : vers l'avant, en reculant ou à l'arrêt = saut
  roulé (saut qui finit en roulade), sur les côtés = roue sautée. En l'air, la touche ne fait rien.
- Salto arrière retiré (#116) : le personnage regarde toujours où il va, l'animation rendait mal.
- Une figure par seconde au plus. Un nouveau geste coupe celui en cours.
- **Esquive plus facile pendant une figure** (#125, #133) : la balle touche le vrai corps de l'animation, membre
  par membre. Replié en boule ou vertical dans la roue, le joueur est plus petit pour les balles : celles qui
  frôlent passent à côté ou dessous (en roue tête en bas, une balle peut passer sous lui). Pas d'invincibilité.
- Elle aide au combo : zone « tout près » la plus large, et chaque esquive compte double (section 5).
- Animations faites par Gwendal, publiées au nom du groupe.

### Animations et effets *(Prototype)*
- Dash « ninja » avec fumée et traînées. Dash en l'air = pas d'air qui flotte 0,7 s (Gwendal,
  #91, #123).
- Étincelles quand on est touché, explosion à l'élimination, animation de victoire.

### Ce qu'on a volontairement retiré
- Pas de collision entre joueurs (Paul, #318) : ils se traversent, en partie comme au hub. En partie, un joueur tout près
  de moi devient translucide, et ses effets (aura, traînée, bulle) s'effacent un peu plus tôt : je vois toujours les
  balles. De loin, rien ne change.
- Pas d'armes, pas de renvoi de balle (le mode balle aux prisonniers viendra en MAJ 5).
- Pas d'équipes : chacun pour soi.
- Course sur les murs façon parkour : plus tard, en MAJ 4.

---

## 3. Canons et balles

### Les canons *(Prototype)*
- 4 à 10 canons selon l'arène, répartis à égale distance sur le muret :

  | Arène | Sport | Forêt | Néon | Gladiateur | Inferno |
  |---|---|---|---|---|---|
  | Canons | 4 | 6 | 7 | 8 | 10 |
- À chaque tir, un canon au hasard vise un joueur vivant au hasard, à l'endroit où il se trouve au moment du tir
  (pas de visée qui anticipe).
- Avertissement 0,5 s avant le tir : le canon s'allume (de la couleur du type de balle), pivote vers sa cible et
  fait un son.
- Rythme : 1 tir toutes les 1,5 s au début, de plus en plus rapide avec les vagues (chiffres en section 6).

### Les balles
- Sphère colorée d'environ 3 studs, tirée tout droit, sans gravité.
- Les balles normales visent le joueur là où il est au moment du tir, au sol comme en l'air : sauter ne met pas à
  l'abri. Elles ne changent pas de direction en vol. Les roulantes restent au sol.
- 30 % des balles normales passent en l'air (à 7,5 studs) : elles ne touchent que le joueur qui saute.
- Toutes les balles (normales, en l'air, roulantes) partent de la bouche du canon, puis montent ou descendent vers
  leur hauteur. Souhait de design (issue #59), la façon de le coder reste à décider par Paul.
- Vitesse de départ : environ 40 studs/s.
- Disparaît en touchant le muret ou le premier joueur touché (une balle ne touche jamais deux joueurs).
- Éclate avec un effet visuel et un son.
- La détection des touches se fait côté serveur (le serveur décide, pas l'ordinateur du joueur, pour éviter la
  triche). Le serveur calcule la trajectoire de chaque balle et vérifie à chaque image la distance entre chaque
  balle et chaque joueur. L'écran du joueur reçoit seulement « balle tirée d'ici, dans cette direction, à cette
  vitesse » et l'affiche : peu de réseau, pas de triche possible.
- La zone de touche est nettement plus petite que la balle affichée, pour compenser le petit retard du réseau et
  rester indulgent avec les jeunes joueurs (#133). Une balle normale de 3 studs ne touche que sur 1,2 stud, contre 1,6
  avant (décision de Paul, 29/12/2026) : elle peut sembler frôler le joueur sans le toucher, jamais l'inverse.
- Maximum ~20 balles en l'air en même temps, pour que le jeu reste fluide sur mobile.
- **Ombre au sol sous chaque balle** *(Prototype, issue #146)* : un disque sombre et flou, de la taille de la
  balle, qui la suit au sol. Sur téléphone, Roblox coupe souvent les vraies ombres : sans elle, on juge mal où
  passe une balle en l'air par rapport à soi.
- Chaque arène a ses propres balles, dans son ambiance *(Sortie)*. Ce qui ne change jamais : la taille (3 studs),
  et chaque type de balle se reconnaît à autre chose que sa couleur (forme, traînée ou son), pour rester lisible
  dans toutes les arènes et pour les joueurs daltoniens.

### Les types de balles
Chaque type a sa couleur et son son. Une fenêtre « Nouvelle balle ! » de 2 s le présente pendant la pause qui
précède son arrivée.

| Balle | Apparaît à la vague | Comportement | Quand |
|---|---|---|---|
| Normale | 1 | Tout droit, vise le joueur (au sol ou en l'air) | Prototype |
| Roulante | 3 | Roule au sol, se passe en sautant | Prototype |
| Rapide | 6 | Plus petite (2,5 studs à l'écran), 30 % plus rapide | Sortie |
| Grosse | 11 | Lente, 4 studs, se saute | Sortie |
| Rebond | 16 | Rebondit une fois sur le muret | Sortie |

### Les tirs multiples
| Tir | Dès la vague | Quand |
|---|---|---|
| Tir double (2 canons face à face en même temps) | 5 | Prototype |
| Salve de 3 balles en éventail | 21 (Inferno) | Sortie |

Public dès 6 ans (Paul) : une seule nouveauté par arène, et seul l'Inferno est vraiment dur (salve, tirs 15 % plus
rapprochés, balles 4 studs/s plus rapides).

### Pour les mises à jour
Les nouvelles balles sont le contenu le plus facile à ajouter : une nouvelle balle est prévue dès la MAJ 1.

---

## 4. Déroulé d'une Coupe

Une **Coupe** = les vagues 1 à 25, une arène toutes les 5 vagues (section 2). Elle dure ~17 min au plus. Il n'y a
plus de « manches » ni de nouvelle Coupe sur le même serveur : à la fin, tout le monde retourne au hub (#136, #140,
#142). La salle d'attente d'avant est remplacée par le hub.

### Le hub *(Prototype : file et départ codés, #130 #140 #142 ; Sortie : boutique, galerie, classements, issue #85)*
Proposition de Paul, choix côté marketing validés par Gweny, décor proposé par BBCypher (réponses du 12/12/2026).

- **Le parcours** : hub (24 joueurs max) → file d'attente → groupe de 12 max téléporté dans un serveur de partie
  privé → la Coupe complète (Sport → Inferno) → retour au hub.
- **Portail « PLAY NOW »** dans le décor plutôt qu'un bouton : le joueur choisit quand il part, on ne le téléporte
  jamais contre son gré.
- **File d'attente de 6 s** (décision de Paul, 02/01/2027 ; 20 s avant), et **3 s pour la toute première Coupe** d'un
  nouveau joueur, sauf si une file est déjà ouverte. **12 s quand un ami est sur le même serveur**, pour partir
  ensemble. On continue de se balader, avec « Finding players… 7/12 » et le compte à rebours à l'écran, et un bouton pour quitter la file. Départ immédiat si le groupe est plein (12). Le compte à rebours ne
  repart pas à zéro quand quelqu'un rejoint. Réglage ajustable après les tests. Le groupe part dans une **partie
  réservée** : personne d'autre ne peut la rejoindre en cours de route. À l'écran (30/12/2026) : un
  tourbillon à l'entrée, puis un panneau avec les 12 places, le compte à rebours et des infos qui changent (prochain but,
  cartes bonus, défi du jour, conseils, champion de la semaine), et un écran de départ qui montre la première arène.
- **Menu de gauche** (choisi par Paul, 27/12/2026) : PASS, MA CARTE, SHOP et SUCCÈS l'un sous l'autre, chacun avec son
  pictogramme, puis deux petites tuiles. **AIDE** ouvre « Comment jouer ? » (règles, touches, bonus, combos).
  **TON AVIS** ouvre la fenêtre d'avis de Roblox : on lit les réponses dans le Creator Hub, Audience › Feedback.
- **Boutique des skins** : le catalogue de la section 9, en pièces. **Pas d'essai gratuit** : chaque objet a un
  **aperçu animé** dans la boutique, sur l'avatar du joueur. Deux portes d'entrée vers la même interface :
  - **Un stand dans le hub** : un vendeur et 4 ou 5 mannequins, un par type d'objet, qui portent **nos plus beaux
    objets, les plus chers** (légendaire, ou épique si la catégorie n'en a pas). Pas tout le catalogue, pour ne pas
    surcharger le décor. **Parler au vendeur ouvre la boutique.**
  - **Un bouton « Shop » toujours visible à l'écran**, pour ouvrir la boutique de n'importe où.
  - Les mannequins sont des **personnages animés** : l'aura tourne en permanence, l'emote et la figure se jouent en
    boucle, la traînée se montre par un dash aller-retour sur une petite estrade. Téléphone : ils ne s'animent que
    quand un joueur est proche.
  - **L'interface** : un onglet par type (traînées, auras, figures, emotes), et dans chaque onglet les
    objets rangés du commun au légendaire.
  - Pas de skins de personnage : le joueur garde son avatar Roblox, on ne vend que des effets.
- **Galerie des 5 arènes = 5 portails** autour du portail « PLAY NOW », un peu en retrait. Arène jamais atteinte :
  portail éteint, aperçu flouté et « ? » (celui de l'Inferno est enchaîné). Arène atteinte (sauvegardé) : le portail
  s'allume aux couleurs de l'arène, avec son nom ; celui de l'Inferno descend de sa colonne jusqu'au sol. On ne
  choisit pas l'arène de départ d'une Coupe : elle se joue toujours en entier. Entrer dans un portail allumé ouvre une carte qui mène à **l'entraînement dans cette arène**
  (issue #224) :
  - **Vagues infinies**, seul : les balles de l'arène dès la vague 1, de plus en plus dur sans fin après la vague 25.
    XP **comme en Coupe** : score × arène (×1 en Sport … ×5 en Inferno), versée à chaque vague survécue, soit 1 000 par
    vague en Sport et 5 000 en Inferno, plus les figures. Après la vague 25, le multiplicateur gagne +1 (×6 en Inferno).
    Rien si on tombe dès la vague 1. 60 min payées par jour. Rien d'autre : ni pièces, ni score, ni succès, ni défis, ni arène débloquée. Seule
    exception : les succès de niveau (50 et 100), puisque l'XP gagnée ici compte pour le niveau.
  - **Arène libre** (bouton « AFK FARM »), seul, sans vagues ni balles : le personnage fait son exercice tout seul dès l'arrivée, sans bouton ; HUB pour sortir (squats en Sport, pompes en
    Forest, curls en Neon, tractions en Gladiator, soulevé de terre en Inferno). XP versée toutes les 30 s, par
    minute : 1 000 en Sport, 2 000 en Forest, 3 000 en Neon, 4 000 en Gladiator, 5 000 en Inferno (Paul, 30/12/2026),
    60 min payées par jour. Passe Or : XP ×2, même limite.
    - **60 haltères** à débloquer avec les répétitions, du bois au dernier. Une répétition dure 2 s
      avec le premier, 1 s avec le dernier ; l'écran les montre en **kilos soulevés** (le poids de l'objet, en tonnes pour les plus gros), avec des squats calés sur la musique, et le personnage grandit jusqu'à +30 %. Tout débloquer demande,
      sans cliquer, **4 h au Stade, 6 h en Forest, 8 h en Neon, 10 h en Gladiator et 12 h en Inferno** (Gwendal,
      27/12/2026), environ moitié moins en touchant tous les disques. Les répétitions comptent sans limite par jour : seule l'XP s'arrête
      à 60 min.
    - **Disques dorés** : un toutes les 10 à 15 s, à toucher (facultatif) : 3 répétitions, jusqu'à 8 en enchaînant les
      « Parfait ». Le 5e lance la **furie** : 10 s à double vitesse, chaque levée compte double. Ils ne donnent ni XP ni pièces.
    - **Le show** (Paul, 30/12/2026) : tous les 10 « Parfait » d'affilée, l'arène s'éteint et les mascottes surgissent sous les projecteurs.
      Une à 10, cinq à 50, une géante à 100 ; confettis dès 30, fontaines d'étincelles dès 60. Affichage seulement, aucun gain en plus.
    - **Pub facultative** *(pas encore active)* : +15 % de l'haltère en cours, proposée de temps en temps.
  - **Classement des vagues par arène** : à côté de la carte du portail, le top 100 des records de vagues infinies de cette
    arène (tous les temps), avec la place et le record du joueur.
- **Retour d'une Coupe** : un écran de récap (arène et vague atteintes, pièces, barre de niveau, nouveautés :
  arène débloquée, titre, record), qu'on peut fermer, avec un bouton **« PLAY AGAIN »** qui relance la file.
- **Classements dans le décor** : 2 panneaux, un de chaque côté du portail « PLAY NOW » : « Meilleur score » à
  gauche, « Victoires » à droite. Chacun alterne entre semaine et tous les temps toutes les quelques secondes. Il
  montre le **top 10 en gros** et, en bas, **le rang du joueur qui regarde** (« You: #57 »), ou « Not in top 100
  yet » au-delà du 100e. Pas de défilement. *À confirmer par Paul* : le rang exact entre 11 et 100.
- **Podium du top 3 de la semaine** *(Sortie, #261 ; remplace les deux statues de #146)* : trois îles volantes à gauche
  des classements, avec le titre **« TOP 3 THIS WEEK »** au-dessus. Il montre les meilleurs scores de la semaine et
  repart à zéro chaque lundi.
  - Sur chaque île : la statue de l'avatar du joueur (or, argent ou bronze) et sa carte, telle qu'il l'a personnalisée.
  - **Place libre** : carte « ??? » avec « This could be you! », et un socle vide, sans statue.
- **Panneau d'infos** *(Sortie, #175)* : un seul écran près de l'arrivée, avec deux pages qui alternent.
  - **Les nouvelles**. À la sortie : « AURA DODGE IS OUT! 5 arenas. 25 waves. 1 crown. », puis « NEW STUFF EVERY 3-4
    WEEKS. Join our group so you don't miss it! ». Textes changés à chaque mise à jour.
  - **Le prochain évènement**, avec un compte à rebours (« Starts in 2h 15m »), puis « LIVE NOW! ». Sans évènement
    prévu, la page ne s'affiche pas.
- **Tuto des nouveaux joueurs** *(Sortie, #352)* : on apprend en faisant, presque sans texte.
  1. **Première arrivée** : des flèches au sol mènent au portail PLAY NOW (« START HERE! »). Les boutons du hub sont
     cachés, sauf les réglages, et le cadeau du jour ne s'ouvre pas encore. Le joueur part seul, sans attendre la file.
  2. **Le voyage des 5 arènes, environ 75 s** : un geste par arène, pour retenir leur nombre et leur ordre sans rien
     lire. Stade : regarder autour et esquiver ; Forêt : sauter ; Néon : double saut ; Colisée : dasher ; Inferno :
     figure. Entre deux arènes, une vague de couleur part du joueur et repeint le stade, les décors surgissent derrière
     les gradins, et les balles et la musique changent. En haut, les 5 emblèmes s'allument un par un.
     - Un **fantôme** du joueur montre le geste devant lui, au même rythme que l'appareil dessiné en bas : clavier et
       souris, manette ou téléphone, avec la touche choisie par le joueur.
     - Sous l'ordre, une phrase courte donne une seule règle : les cœurs, le combo, la balle qui roule, la recharge du
       dash, le bonus des figures.
     - On ne peut pas perdre, et « Skip » est toujours visible (Retour arrière au clavier, X ou carré à la manette).
     - **Défi final, 15 s** : les 5 arènes défilent, et chaque geste utilisé s'allume. Note : **S** sans être touché et
       avec les 4 gestes, **A** (1 touche au plus, 3 gestes), **B** (3 touches au plus, 2 gestes), sinon **C**. On peut
       recommencer tout de suite. Pas de récompense.
     - **Première mission** : le chemin des 5 arènes avec leurs vagues, « atteins la vague 6 et découvre la Forêt ».
     - **Regarder autour**. À la souris : clic droit, la caméra suit la souris ; nouveau clic droit, le curseur revient. À la
       manette : stick droit pour tourner, puis clic du stick droit (R3) pour le curseur qui clique sur les boutons, et R3
       pour le ranger. Au téléphone : glisser un doigt. Rien au bout de 20 s, on passe à la suite.
  3. **Retour au hub, « c'est ici ! »** : l'écran s'assombrit sauf un bouton entouré d'un halo, avec une bulle. D'abord les
     **réglages** (changer ses touches, ou placer ses boutons au téléphone), puis la **boutique** et l'**aide**. Rien ne
     s'ouvre. Un clic passe au suivant, sinon il vient tout seul après 5,5 s. Ensuite le cadeau du jour s'ouvre et les
     flèches ramènent au portail pour une première partie avec les autres.
  4. **Après cette première partie** : la caméra s'élève au-dessus des portails, puis descend vers celui du Stade. Deux
     cartes expliquent **Vagues infinies** et **AFK FARM** (gagner de l'XP même sans jouer). Des flèches mènent au
     portail et montrent le bouton AFK FARM. « Skip » reste visible, et le cadeau du jour passe après.
  5. **Premier passage à l'AFK FARM** : une bulle explique en faisant. Le personnage s'entraîne seul, on tape le disque
     doré, les premiers XP tombent, puis elle montre le bouton HUB. Les vagues infinies sont expliquées, pas jouées.

### Le changement d'arène *(Prototype)*
Après la pause des vagues 5, 10, 15 et 20, on passe à l'arène suivante (ordre en section 2), en **gardant ses
vies, ses cartes et son combo** (#136) :
1. **Trou noir (3 s)** : il s'ouvre au-dessus de l'arène et aspire les joueurs, puis l'écran passe au noir.
2. Pendant le noir, l'arène change.
3. **Découverte (7 à 11 s)** : l'écran se rallume, le nom de la nouvelle arène s'affiche en grand. La caméra passe
   devant les personnages du décor, puis descend derrière le joueur. Pas de tirs. Chaque arène a la sienne :
   - **La Forêt (7 s)** : la caméra s'approche du grand cerf lumineux, puis recule au-dessus du terrain ;
   - **Néon City (9 s)** : gros plan sur l'androïde DJ, vol au-dessus des gradins, gros plan sur sa partenaire en face ;
   - **Le Colisée (11 s)** : la caméra arrive de l'extérieur, passe sous une arcade dont la porte s'ouvre, débouche sur
     le terrain et monte jusqu'à César, qui danse dans sa loge ;
   - **L'Inferno (10,5 s)** : la caméra part du pied du volcan, en contre-plongée, frôle un crâne de démon colossal qui vomit la lave, passe entre deux griffes d'obsidienne géantes, puis découvre le vampire géant, qui fait son « 6-7 ».
4. La vague suivante démarre dans la nouvelle arène.

Le visuel est celui de BBCypher : la caméra se place au bord de l'arène et regarde le trou, le ciel devient l'espace,
chacun est aspiré en spirale (son propre personnage s'étire), le disque de lumière prend la couleur de la prochaine
arène, la caméra plonge dans la boule, puis l'écran se rouvre en rond.

Le nom de l'arène se joue par-dessus la cinématique d'arrivée, dans toutes les arènes, Le Stade compris au début de la
Coupe : il apparaît au début du survol (au Stade, dans ses 5 dernières secondes) et s'efface quand la caméra redescend
vers le joueur. Il se place sous les personnages, pour ne pas les cacher (en haut de l'écran au Stade). Chaque arène a
son écriture et son animation : au Stade, les lettres rebondissent comme des ballons et font la ola sous les confettis ; dans la
Forêt, elles poussent au-dessus d'un rinceau entre les lucioles, puis le vent les emporte ; à Néon City, une enseigne
s'allume, grésille et s'éteint ; au Colisée, des lettres d'or s'abattent dans la poussière entre deux lauriers, puis
s'effondrent ; dans l'Inferno, elles sortent de la lave, s'embrasent et finissent en cendres.

**Le son** : un grondement grave qui monte pendant l'aspiration (comme un vent aspiré), un « whoosh » au passage au
noir, un « boom » sourd quand l'écran se rallume, puis l'annonce « Welcome to… Neon City! ». Pas de musique de
transition (3 s, c'est trop court). *Prototype* : l'annonce est écrite ; *Sortie* : dite par la voix d'annonceur.
Plus tard, chaque arène pourra avoir sa propre musique de fond, lancée à l'arrivée.

**Arrivée dans l'Inferno : le screamer doux du vampire** *(Prototype, issue #73)*. Pendant les 10,5 s de découverte de
l'Inferno, le vampire géant rit (son court), ses yeux rouges clignotent plus fort pendant 1 à 2 s et les bords de
l'écran rougissent un instant. Une fois par Coupe (à l'arrivée dans l'Inferno, vague 21), jamais pendant les
tirs. Pas d'image plein écran ni de son très fort : le jeu vise aussi les jeunes joueurs.

### Le début de la Coupe
1. Téléportation de chaque joueur à une place espacée dans l'arène.
2. **Survol de l'arène** *(Prototype)* : au Stade, la caméra longe le public, passe devant la grande coupe, puis
   recule au-dessus du terrain, pendant qu'on attend que tout le groupe ait **fini de charger** : 7 s au moins, 15 s au plus. **Pas de cinématique pour les retardataires**
   (prêts après ces 7 s) : ils arrivent derrière leur personnage et la partie part aussitôt.
3. « Prêt… Partez ! » en 3 s : la caméra descend derrière le joueur.

### Une vague
1. Annonce « Vague N » pendant 2 s.
2. 30 s de tirs, avec minuteur visible. La vague 1 sert d'échauffement.
3. Fin de vague : les canons s'arrêtent, les balles en l'air éclatent.
4. Pièces versées pour la vague survécue (montants en section 7).

### La pause entre deux vagues (10 s)
- Choix d'un bonus parmi 3 cartes (détails en section 5).
- Annonce d'une nouvelle balle (« Nouvelle balle ! ») ou d'un événement de sol à venir.
- **Petite fête de fin de vague** *(Sortie, issue #146)* : au début de la pause, une fois les balles éclatées,
  2 ou 3 petites gerbes partent du muret, aux couleurs de l'arène : confettis (Sport), pétales lumineux (Forêt),
  étincelles (Néon), pétales de rose (Gladiateur), braises (Inferno). Discrète : peu de particules, la fin de
  vague est déjà chargée.

### Les événements de sol *(Sortie)*
Toutes les ~3 vagues, annoncés pendant la pause. Les spectateurs votent pour le prochain.
- Lave : des zones clignotent avant de devenir dangereuses.
- Glace : le sol devient glissant.
- Arène qui rétrécit.

### Les éliminés
À 0 vie, le joueur peut acheter une seconde chance pour se relever tout de suite, une fois par Coupe (section 9).
Sinon, il reste figé 1,8 s dans l'arène (animation d'élimination), puis passe en tribune, sans retour en jeu.
Il garde les pièces déjà gagnées. Trois choix (#130, #142, #387) :
- **Rester en tribune** jusqu'à la fin de la Coupe (sans rien faire, c'est le choix par défaut). Le récap le dit : « Throw balls
  from the stands! », avec les 4 balles.
- **Bouton « Rejouer »**, dans le récap et en haut à droite : retour au hub, directement dans la file d'attente.
- **Bouton « HUB »**, dans le récap : retour au hub, sans la file.

Dans tous les cas, la Coupe compte dans ses statistiques.

### La tribune *(Sortie)*
- Emotes et réactions visibles depuis l'arène (gratuites + packs payants).
- Vote pour le prochain événement de sol.
- Pronostic gratuit du gagnant : quelques pièces si c'est juste. **Jamais de mise de pièces.**
- Lancers depuis la tribune : voir juste après. En dehors de ça, les spectateurs ne tirent pas sur les joueurs.
- Mini-jeux en tribune : en MAJ, si l'attente s'avère trop longue.

### Les lancers depuis la tribune *(issue #127, Gwendal 13/12/2026)*
Pour que les éliminés ne s'ennuient pas et restent jusqu'à la fin de la Coupe. Dans **toutes les arènes**.

- **Un lancer par vague** pour chaque éliminé. Il ne se perd pas : s'il n'est pas utilisé, il attend.
- **Balle tirée au sort** à chaque lancer, parmi 4 :

  | Balle | Ce qu'elle fait au sol |
  |---|---|
  | Ralentissement | Une zone qui ralentit les joueurs dedans |
  | Feu | Une zone de feu qui **s'allume progressivement** (~1,5 s, à régler), puis enlève une vie : on a le temps de sortir |
  | Glace | Une zone où le sol glisse |
  | Fragmentation | La balle éclate en plusieurs petites balles, comme un tir multiple |

- **Visée façon grenade, en 3e personne** : on maintient le clic (ou le doigt), le personnage arme le bras en arrière
  et une **courbe** montre la trajectoire et le point d'arrivée. On lâche : la balle part vers ce point. Le point est
  toujours dans l'arène (la courbe s'arrête au bord). On vise un endroit, pas un joueur.
- **Garde-fous** pour ne jamais enfermer le dernier survivant :
  - **3 zones de tribune au plus** en même temps dans l'arène. Au-delà, la courbe devient grise avec « Wait… » et le
    lancer est gardé.
  - **10 studs d'écart** au moins entre deux zones (pièges des arènes compris).
- **Pas de pièces** pour celui qui lance : on gagne des **succès** (famille « Tribune et amis », section 7).
- À vérifier par Paul : la caméra en 3e personne en tribune (en jeu, la vue est en 1re personne).

### Le dernier survivant *(multijoueur)*
- Quand il ne reste qu'1 joueur vivant : annonce « Dernier survivant ! », il **gagne** la Coupe (couronne).
- Il finit la Coupe à la **difficulté normale**. Pas de mort subite (retirée par Paul, 20/12/2026).
- **Projecteur** *(Sortie, issue #146)* : à ce moment, la lumière de l'arène baisse un peu et un projecteur suit
  le survivant. Un peu seulement : les balles doivent rester bien visibles.
- La Coupe ne se **termine** que quand il perd sa dernière vie (ou survit à la vague 25). Le ralenti et
  « [Pseudo] gagne ! » arrivent à ce moment-là.

### La vague 25 : vague finale
- Pour tout le monde, solo compris. Si on la survit : « Arène vaincue ! », grosse récompense en pièces + titre.
- Une Coupe dure donc au maximum ~17 min.
- *Prototype* = la vague 25 met fin à la Coupe. *Sortie* = récompense et titre.
- **Grand final dans l'Inferno : le joueur « mog » le vampire** *(Prototype, issues #73 et #253)*. Quand un joueur
  survit à la vague 25, une scène de 5 s, drôle plutôt qu'effrayante, avant le récap :
  1. face-à-face : le joueur, tout petit, vu de dos devant le vampire qui grogne, les yeux de plus en plus brillants ;
  2. il lui tourne le dos et croise les bras, menton levé ; son aura dorée explose. Compteurs : « AURA +999 999 »
     pour lui, « AURA -999 999 » pour le vampire ;
  3. le vampire rate son « 6-7 », ses boules de feu s'éteignent en étincelles, il s'enfonce derrière les gradins, ses
     yeux clignotent de plus en plus vite puis s'éteignent ;
  4. l'écran passe du rouge au doré : « MOGGED », et « Arène vaincue ! » dessous.

  Chaque survivant se voit en héros ; un joueur éliminé voit un des survivants. Réglage « effets de caméra » à 0 : la
  caméra ne bouge pas, la scène se passe autour du vrai personnage. Toujours pas d'image plein écran ni de son très
  fort. *Sortie* = le titre « Final Boss » gagné.

### La fin de la Coupe
Elle arrive quand le dernier joueur vivant perd sa dernière vie (ou survit à la vague 25). Le récap s'appelle
« Fin de la Coupe » (#142).

| Moment | Détail | Quand |
|---|---|---|
| Touche finale | Ralenti de 2 s | Sortie |
| Annonce | « [Pseudo] gagne ! » pour tout le serveur (pas en solo) | Sortie |
| Récap (8 s, 11 s après une victoire) | Vague atteinte, pièces gagnées. Arrive 2,5 s après la fin, pour qu'on voie d'abord l'élimination ; 5,2 s après la vague 25 survécue (scène contre le vampire) | Prototype |
| Récap complet | + score, meilleur combo, « Nouveau record ! » | Sortie |
| Classement | Ordre d'élimination, podium mis à jour, pronostics payés | Sortie |
| Couronne | Le gagnant la porte dans le hub | Sortie |
| Retour | Automatique au hub pour tout le monde, après le récap | Prototype |

En solo : pas de « gagne », juste le récap et le record perso.

### Les annonces
- *Prototype* : annonces **écrites** à l'écran seulement.
- *Sortie* : une **voix d'annonceur** sur les moments forts : « Prêt… Partez ! », « Vague 10 ! »,
  « Nouvelle balle ! », « Dernier survivant ! », « Combo x10 ! », « Victoire ! », « Arène vaincue ! ».
  La voix ne peut pas dire le pseudo du gagnant : elle dit « Victoire ! » et le pseudo reste écrit à l'écran.
- *Sortie* : des **annonces de série**, sur le principe de League of Legends mais avec nos propres phrases.
  Chez nous les séries viennent du combo et de la survie, pas des éliminations. Exemples (à finaliser avec Paul) :

| Moment | Exemple d'annonce |
|---|---|
| Combo x5 | « X is on fire! » ✅ écrit |
| Combo x10 | « X is untouchable! » ✅ écrit |
| Combo x15 | « X is unstoppable! » ✅ écrit |
| Combo x20 | « X is LEGENDARY! » : texte doré plus gros que les autres, entendu par tout le serveur (pas codé) |
| Un combo de 5 ou plus est cassé | « Combo broken! » ✅ écrit |
| Vague 10 sans perdre de vie | « Sans une égratignure ! » |
| Un joueur tire un bonus légendaire | « Un roi est né ! » (Roi de l'arène), « Le phénix s'éveille ! » |
| Phénix utilisé | « Il renaît de ses cendres ! » |
| Plus que 3 joueurs | « Plus que trois ! » |
| Dernier survivant | « Dernier survivant ! » |

- Les annonces de série d'un joueur sont entendues par **tout le serveur**.
- Pas plus d'une annonce toutes les ~2 s, sinon c'est la cacophonie à 12 joueurs.
- *MAJ* : voix d'annonceur alternatives vendues en boutique.
- Langue : la voix est en **anglais**. Les annonces écrites sont traduites avec les textes du jeu, sauf les cris de combo.
- Voix : **à choisir avec Paul** (section 11).

---

## 5. Vies, bonus et combos

### Les vies *(Prototype)*
- 3 vies par Coupe, affichées en cœurs en haut de l'écran.
- Après une touche : 1,5 s d'invincibilité, le personnage clignote.
- Pas de régénération. Seuls les bonus « Vie en plus » et « Récupération » rendent des cœurs (maximum 5).

### Le choix des bonus
- Pendant la pause de 10 s entre deux vagues, 3 cartes tirées au hasard, on en prend une (clic, doigt ou manette).
- Chacun choisit pour soi. Pas de choix au bout de 10 s = carte au hasard (jamais une qui en remplacerait une autre). Quand tout le monde a choisi, la vague
  suivante arrive 1,5 s plus tard (#132).
- Bouton **Passer** sous les cartes : on ne prend rien et on garde ses bonus tels quels (BBCypher, 28/12/2026).
- Les bonus durent toute la Coupe (on les garde en changeant d'arène), se cumulent, et disparaissent à la fin.
- Rien ne s'achète : pas de relance de cartes payante.
- *Prototype* = 3 cartes, 8 s, choix auto, 13 bonus (✅ dans la liste). *Sortie* = rareté par couleur, icônes des bonus au-dessus de
  la tête.

**Chances par carte** : commune 60 %, rare 28 %, épique 10 %, légendaire 2 %.

### La liste des bonus
**Cartes joker** (épiques et légendaires, Paul) : **2 cases**. Quand les deux sont pleines et qu'on prend une 3e carte
joker, on choisit laquelle remplacer, ou on **jette** la nouvelle (on ne prend alors rien).

| Bonus | Rareté | Effet | Prototype |
|---|---|---|---|
| Pieds légers | Commune (×3 max) | +10 % de vitesse | ✅ |
| Dash rapide | Commune (×3 max) | Recharge du dash −0,5 s | ✅ |
| Dash long | Commune (×3 max) | Dash +3 studs | |
| Tirelire | Commune (×3 max) | +20 % de pièces | ✅ |
| Ressort | Commune (×3 max) | Bond +2 studs | |
| Souffle long | Commune (×3 max) | Le combo tient 2 s de plus par carte | ✅ |
| Réflexes | Commune (×3 max) | +0,3 s d'invincibilité après une touche | ✅ |
| Frôleur | Commune (×3 max) | +1 pièce par carte quand une balle frôle, 30 pièces au plus par Coupe | ✅ |
| Vie en plus | Rare | +1 cœur, jusqu'à 5, peut être repris | ✅ |
| Bouclier bulle | Rare | Bloque 1 balle ; le reprendre le recharge | ✅ |
| Double dash | Rare | 2 dashs avant la recharge | |
| Œil de lynx | Rare (1 max) | Le canon qui te vise s'allume 0,2 s plus tôt, pour toi seul | ✅ |
| Double saut | Rare (1 max) | Un 2e saut de 6,5 studs en plein saut | ✅ |
| Récupération | Épique | Un cœur perdu revient après 20 s sans être touché (jauge visible, repart à zéro si touché, jamais au-dessus du maximum) | |
| Fantôme | Épique | Les balles te traversent pendant le dash | ✅ |
| Phénix | Légendaire | Renaît une fois avec 1 cœur | ✅ |
| Bouclier éternel | Légendaire | Bulle rechargée toutes les 20 s | |
| Roi de l'arène | Légendaire | Pièces ×2 (s'additionne avec Tirelire, maximum ×2,5 : section 7) + aura dorée | ✅ (aura dorée : Sortie) |
| Trèfle | Commune (×2 max) | Épiques et légendaires 1,5× plus fréquentes | ✅ |
| Aimant à frissons | Commune (×2 max) | Les esquives comptent 1 stud plus loin | ✅ |
| Élan | Commune (×2 max) | +15 % de vitesse pendant 2 s après une esquive en figure | ✅ |
| Sans-faute | Commune (×2 max) | +10 pièces si la vague se finit sans être touché | ✅ |
| Onde de choc | Rare (1 max) | Un cœur perdu fait éclater les balles proches | ✅ |
| Filet de sécurité | Rare (1 max) | Touché, on ne perd que la moitié du combo | ✅ |
| Dos au mur | Rare (1 max) | À 1 cœur : +20 % de vitesse, dash rechargé 1 s plus vite | ✅ |
| Artiste | Rare (1 max) | Une esquive en figure donne 1 point de combo de plus | ✅ |
| Bulle d'aura | Épique | Une bulle tous les 10 points de combo, 1 fois par vague | ✅ |
| Pacte du vampire | Épique | 1 cœur perdu tout de suite, dash rechargé 2× plus vite ; jamais proposé à 1 cœur | ✅ |
| Tempête d'aura | Légendaire | Toutes les balles éclatent tous les 15 points de combo, 1 fois par vague | ✅ |

**Règles des légendaires** : à partir de la vague 8, 1 maximum par joueur et par Coupe, annonce à tout le serveur
+ effet doré.

**Exceptions voulues** : Récupération est la seule exception à « pas de régénération », Fantôme la seule exception à
« pas d'invincibilité pendant le dash ». C'est ce qui les rend épiques.

### Les effets et les sons des cartes *(#92)*
Presque toutes les cartes ont un effet simple, mais une seule a son propre son (Ressort). On les rend plus belles, un lot
après l'autre, sans retarder la sortie :
1. **Légendaires** : un grand moment vu par tout le serveur, avec son propre son. À la renaissance, un phénix de flammes
   jaillit vers le ciel ; Bouclier éternel a sa bulle dorée avec des runes.
2. **Épiques** : un effet bien visible et un son.
3. **Rares et communes** : un petit son et une retouche, là où ça manque.

Plus la carte est rare, plus l'effet est fort. Il ne cache jamais les balles, ne bloque jamais le personnage et ne copie
pas un objet de la boutique.

### Les combos de style
**Déjà en jeu** *(Prototype)* :
- Une **esquive de style** = une balle passe tout près sans te toucher. « Tout près » dépend de ce qu'on fait
  (#133), large exprès pour qu'un enfant se sente fort et enchaîne des combos :

  | Ce qu'on fait | Distance « tout près » | Points de combo |
  |---|---|---|
  | Au sol | 5 studs | +1 |
  | En sautant | 7 studs | +1 |
  | En dash | 10 studs | +1 |
  | Pendant une figure (clic gauche ou E) | 10 studs | **+2** |

  Le niveau du joueur ajoute **+1 point par esquive tous les 100 niveaux** (décision de Paul, 27/12/2026) : +4 au
  niveau 403, +5 au plus, au niveau 500. Le bonus s'ajoute aussi aux figures (+7 au lieu de +2) et s'affiche « +4/5 »
  à côté de COMBO dans « Mes stats ».

  Sauter une balle roulante au dernier moment compte aussi. Un saut de palier (4 → 6) paie quand même le palier 5.
- « Combo xN » au-dessus de la tête, nouvelle couleur à chaque palier, annonce à tout le serveur à x5, x10 et x15
  (voir « Les annonces », section 4).
- Une animation tous les 50, chacune avec son geste : x150 SUPERNOVA (explosion), x200 LIMITLESS (ruban en « ∞ »),
  x250 HIGH VOLTAGE (foudre), x300 MACHIAVELLIAN (flammes noires), x350 AURA OVERLOAD (arc-en-ciel et étoiles en orbite),
  x400 GOD MODE (texte qui « bugge »), x450 ASCENDED (ailes, auréole, plumes), x500 TRANSCENDENT (trou noir), rejouée
  ensuite tous les 50. Ordre choisi par BBCypher, noms validés par Gwendal (#209).
- Retour à zéro si on est touché, ou après 8 s sans esquive de style. Hors vague (choix des cartes, annonce,
  changement d'arène), le combo est en pause et le délai repart à la reprise (#116).
- Pièces aux paliers : 5 (x5), 10 (x10), 15 (x15), 50 au plus par Coupe (section 7).
- Rester plus de 1,5 s en l'air ne compte pas (anti-triche).

**Pour la sortie** *(Sortie)* :
- Les 2 figures sont en jeu dès le prototype, sur leur propre touche (section 2, « Les figures »).
- La variété est récompensée : enchaîner des figures différentes rapporte plus que répéter la même.
- Son de plus en plus aigu à chaque figure.
- Le combo compte dans le score.

**Dans les deux cas** :
- Détection côté serveur, avec le même calcul que pour les touches : le serveur sait quand le joueur dashe et à
  quelle distance passe chaque balle, c'est lui qui valide la figure.
- Animations des figures = cosmétiques vendables (section 9).
- Autres figures : en mise à jour (MAJ 3).

---

## 6. Difficulté

> Chiffres **validés par Paul comme valeurs de départ**. Ils sont rangés dans `src/shared/Config.luau` et seront
> réglés pendant les tests du prototype.

### La courbe de base (1 joueur) *(Prototype)*
À chaque vague : le canon tire **0,1 s plus tôt** et les balles vont **2 studs/s plus vite**, jusqu'à la vague 10.

| Vague | Temps entre deux tirs | Vitesse des balles | Ce qui arrive |
|---|---|---|---|
| 1 | 1,5 s | 40 studs/s | Échauffement |
| 2 | 1,4 s | 42 | |
| 3 | 1,3 s | 44 | Balle roulante |
| 4 | 1,2 s | 46 | |
| 5 | 1,1 s | 48 | Tirs doubles |
| 6 | 1,0 s | 50 | Balle rapide |
| 7 | 0,9 s | 52 | |
| 8 | 0,8 s | 54 | Grosse balle, légendaires possibles |
| 9 | 0,7 s | 56 | |
| 10 | 0,6 s | 58 | Salves de 3 |
| 11 à 25 | 0,6 s | 58 (plafond) | Balle rebond en v12 |

**Après la vague 10**, la cadence et la vitesse ne bougent plus : la difficulté monte par les types de balles et
les tirs multiples, qui reviennent de plus en plus souvent :
- balles roulantes : 30 % des tirs dès la vague 3 ;
- tirs doubles : 20 % des tirs dès la vague 5, puis +2 points par vague au-delà de la vague 10, maximum 50 %.

### D'une arène à l'autre *(Prototype)*
En plus des vagues, la difficulté monte avec l'arène : 4 canons dans Sport, puis 6, 7, 8 et 10 dans l'Inferno
(section 2). L'Inferno garde ses 10 canons (décision de Paul, 29/12/2026) ; à revoir quand ses pièges (#127) arriveront,
si elle paraît trop dure au test.

**Pièges au sol** *(issue #127, Gwendal 13/12/2026)* : en plus des canons, les deux dernières arènes ont leur
piège, dès leur première vague. Comme toutes les zones, il prévient **1,5 s** avant de faire mal.

| Arène | Piège | Ce qu'on voit | Effet | Rythme |
|---|---|---|---|---|
| Gladiateur (vagues 16-20) | Piques | Une grille au sol clignote, puis des piques sortent | Enlève une vie | Un toutes les ~8 s, 1 à la fois |
| Inferno (vagues 21-25) | Geyser de lave | Le sol rougit et fume, puis un jet de lave jaillit | Enlève une vie | Un toutes les ~8 s, 2 à la fois |

- Seulement pendant les vagues, jamais pendant les pauses. Ils marchent aussi en solo.
- Ils ne comptent pas dans la limite des 3 zones de la tribune (section 4), mais gardent **10 studs d'écart** avec
  toute autre zone : le dernier survivant n'est jamais encerclé.
- Visuels à faire par le graphiste : les piques et le geyser. Rythme : une arène toutes les 5 vagues (~3 min 30), donc ~14 min pour atteindre l'Inferno et ~17 min
pour une Coupe complète (#136). À discuter après le Team Test (#51).

### Adaptation au nombre de joueurs *(Prototype)*
- Chaque joueur vivant en plus = **+25 % de tirs**.
- Exemples : 4 joueurs = ×1,75 ; 8 joueurs = ×2,75 ; 12 joueurs = ×3,75.
- Recalculé à chaque élimination : moins il reste de joueurs, moins il y a de tirs.
- La vitesse des balles, elle, ne change pas avec le nombre de joueurs.
- Plafond : **~20 balles en l'air** en même temps (fluidité sur mobile).

---

## 7. Progression

### Les pièces
Une seule monnaie, gagnée en jouant (et aussi achetable, voir section 9). Versées à chaque vague : rien n'est perdu
si on quitte ou si le jeu plante.

| Source | Pièces |
|---|---|
| Vague survécue | 10 |
| Bonus des vagues 5 / 10 / 15 / 20 / 25 | +25 / +50 / +100 / +175 / +400 |
| Paliers de combo | 5 à 15, plafonné à 50 par Coupe |
| Bonus Frôleur | 1 par frôlement, plafonné à 30 par Coupe |
| Pronostic juste (en tribune) | +10 |

**Bonus de pièces** : Tirelire (+20 % par carte), Roi de l'arène (+100 %), Pièces x2 (+100 %) et groupe Roblox (+10 %)
**s'additionnent**, avec un maximum de **×2,5**. Multipliés entre eux, ils pouvaient dépasser ×6. Ils comptent seulement
sur les pièces gagnées en Coupe.

**Repère** : un joueur moyen (vague 8) gagne ~1 000 pièces par heure, un très bon (qui gagne ses Coupes) ~3 000. Avec
les cadeaux, les défis et le passe gratuit, à 1 h par jour : ~1 630 et ~4 130 pièces par jour. Chiffres calculés, à
vérifier avec de vrais joueurs.

### Le niveau du joueur *(Sortie)*
- XP gagnée seulement en jouant : **score de la Coupe × arène atteinte** (×1 Sport … ×5 Inferno, ×6 si elle est
  gagnée), même éliminé, après au moins une vague survécue.
- Niveau affiché à côté du pseudo (hub, classements).
- Niveaux 1 à **500** : 5 000 XP pour le niveau 2, puis 500 XP de plus à chaque niveau (le dernier coûte 254 000 XP).
- La bordure du niveau et de la barre d'XP du hub change tous les 10 niveaux jusqu'à 100, puis tous les 50.
  Dans « Ma carte », le joueur peut garder une bordure déjà débloquée, séparément pour sa carte et pour sa barre.
- Tous les 5 niveaux : un paquet de pièces. 200 au niveau 5, puis +100 à chaque fois, 1 000 au maximum (dès le niveau
  45).
- Tous les 10 niveaux : un cosmétique exclusif, impossible à acheter.
- Petit avantage (décision de Paul, 22/12/2026) : +0,03 % par niveau, **+15 % au niveau 500**, sur la vitesse, le saut,
  la longueur et la recharge du dash, et les chances de cartes épiques et légendaires. Et +1 point de combo par esquive
  tous les 100 niveaux (section 5).

### Le score et les records
**Score d'une Coupe** (sans plafond, affiché en direct sous la vague avec la barre vers le palier suivant, puis au
récap ; paliers : Bronze 10 000, Argent 25 000, Or 50 000, Aura 100 000, Mythique 200 000) :
- 1 000 points par vague survécue
- chaque figure validée = 10 × le combo en cours
- à la vague 25 : 500 points par cœur restant
- égalité parfaite : le premier arrivé passe devant

| Classement | Contenu | Quand |
|---|---|---|
| Records perso | Meilleur score, plus gros combo, victoires, Coupes jouées | Sortie |
| Serveur | Podium top 3 dans le hub + liste Roblox en haut à droite (Niveau, Victoires) | Sortie |
| Mondial | Panneaux dans le hub : top 10 affiché + rang du joueur jusqu'au 100e (section 4), « Meilleur score » et « Victoires », chacun en version semaine (remise à zéro le lundi) et tous les temps | Sortie |
| Récompense | Top 10 de la semaine = étoile à côté du pseudo la semaine suivante | Sortie |

*Prototype* = récap de fin de Coupe seulement. Le classement mondial utilise un classement Roblox
(OrderedDataStore) par tableau. Version semaine = un classement par numéro de semaine, donc la remise à zéro du
lundi se fait toute seule.

### Succès et titres *(Sortie)*
- ~15 succès au lancement, chacun = un badge Roblox visible sur le profil. 2-3 nouveaux à chaque mise à jour.
- Certains succès donnent un **titre** : un texte sous le pseudo, un seul porté à la fois, choisi dans le
  hub. **Jamais vendu.**
- Liste : 1re vague, vague 5, 1re figure ; vagues 10, 15, 20 ; vague 25 ; 1, 10 et 100 victoires ; combo x10,
  x20, toutes les figures en une Coupe ; vague 10 sans perdre de vie ; renaître avec Phénix ; niveaux 50, 100, 250 et 500.
- **14 succès donnent un titre**. Les autres donnent seulement le badge.
- Titres en **anglais** (comme la page du jeu), dans l'argot à la mode chez les jeunes. Ils font briller le joueur :
  de l'humour, jamais de moquerie (sauf « NPC », le titre de départ, fait pour donner envie d'en changer).
  On évite les mots à double sens que Roblox filtrerait. Renommables en mise à jour quand une expression passe
  de mode.

| Succès | Titre | Sens |
|---|---|---|
| 1re vague | NPC | Le personnage sans importance : on démarre en bas de l'échelle |
| Vague 10 | Locked In | Concentré à fond |
| Vague 20 | Built Different | D'un autre niveau |
| Vague 25 | Final Boss | Celui qui a fini le jeu devient le boss |
| 1 victoire | Main Character | Le personnage principal, le contraire de NPC |
| 100 victoires | The GOAT | Le meilleur de tous les temps |
| Niveau 500 | Infinite Aura | Le niveau maximum, l'aura sans fin |
| Combo x200 | Limitless | Le ruban « ∞ » |
| Combo x500 | Transcendent | Le plus gros combo du jeu |
| Combo x20 | Aura Farmer | Il enchaîne les figures pour faire monter son aura |
| Toutes les figures en une Coupe | Freestyle King | Le roi du style |
| Vague 10 sans perdre de vie | Unbothered | Les boulets passent, il reste tranquille |
| Renaître avec Phénix | Plot Armor | Le héros qui ne peut pas mourir parce que l'histoire a besoin de lui |

Sans titre : vague 5, 1re figure, vague 15, 10 victoires, combo x10, niveaux 50, 100 et 250.

**Planche d'icônes de BBCypher** : la liste ci-dessus a grandi en **47 succès en 13 familles, plus 16 trophées
cachés**. La couleur du cadre donne la difficulté (bronze facile, argent moyen, or rare, aura légendaire, violet
sombre caché), le pictogramme donne la famille, une pastille donne le chiffre. La planche fait foi pour la liste
complète. Changements décidés le 13/12/2026 (issue #127), à reporter sur la planche :

- **3 succès de plus** dans la famille « Tribune et amis » (lancers depuis la tribune, section 4). « Gêner » = un
  joueur est pris dans la zone, quelle que soit la balle.

  | Pastille | Cadre | Nom | Condition |
  |---|---|---|---|
  | 1 | Bronze | Incoming! | Gêner un joueur avec un lancer depuis la tribune |
  | 10 | Argent | Sharpshooter | Gêner 10 joueurs depuis la tribune |
  | 50 | Or | Chaos Agent (titre) | Gêner 50 joueurs depuis la tribune |

- **Manche → vague ou Coupe** (la manche n'existe plus, section 4). La famille « Manches » devient « Coupes ».

  | Succès | Avant | Maintenant |
  |---|---|---|
  | NPC | 1re manche | 1re vague |
  | Veteran | 100 manches jouées | 100 Coupes jouées |
  | 10 victoires | Gagner 10 manches | Gagner 10 Coupes |
  | Squad Up | Une manche avec un ami | Une Coupe avec un ami |
  | Hat Trick (caché) | Gagner 3 des 5 manches dans le Stadium | 3 vagues de suite sans perdre de vie dans le Stadium |
  | Glitch (caché) | Gagner une manche dans Neon City sans perdre de vie | Traverser les 5 vagues de Neon City sans perdre de vie |
  | Thumbs Up (caché) | Gagner une manche dans le Colosseum sans perdre de vie | Traverser les 5 vagues du Colosseum sans perdre de vie |
  | Last Gladiator (caché) | Dernier survivant d'une manche à 12 dans le Colosseum | Dernier survivant d'une Coupe à 12, dans le Colosseum |

- **Conditions redéfinies par Gwendal** (23/12/2026, #209) :

  | Succès | Condition |
  |---|---|
  | Grand Slam | Combo x50 dans chacune des 5 arènes, en une seule Coupe |
  | Clean Sheet (caché) | Traverser les 5 vagues du Stadium sans perdre de vie |
  | Light as a Leaf (caché) | Traverser les 5 vagues de la forêt sans perdre de vie |
  | Fireproof (caché) | Combo x50 dans l'Inferno |
  | Marathon (caché) | 5 Coupes jouées jusqu'au bout le même jour (jour UTC, comme les défis) |
  | Triple Digits | Niveau 100 (sans titre) |
  | Big Leagues | Niveau 250 (sans titre) |
  | Infinite Aura | Niveau 500, avec le titre |
  | Full House | 4 cœurs en même temps (27/12/2026) |
  | Overtime | 3 vagues survécues en dernier survivant dans la même Coupe, jamais en solo (27/12/2026) |
  | Bloodless (caché) | Traverser les 5 vagues de l'Inferno sans perdre de vie |
  | Treasure Hunter (caché) | Retiré de la liste jusqu'à une mise à jour après la sortie (27/12/2026) |

- **13 succès de combo de plus** (BBCypher et Paul, 22/12/2026 ; noms revus par Gwendal le 23/12), soit 80 succès en
  tout avec les deux niveaux ci-dessus, sans Treasure Hunter.

  | Combo | Cadre | Nom |
  |---|---|---|
  | x35 | Or | Super Combo |
  | x50 | Or | Mega Combo |
  | x75 | Aura | Legendary |
  | x80 | Aura | Ultra Combo |
  | x100 | Aura | Divine |
  | x150 | Aura | Supernova |
  | x200 | Aura | Limitless (titre) |
  | x250 | Aura | High Voltage |
  | x300 | Aura | Machiavellian |
  | x350 | Aura | Aura Overload |
  | x400 | Aura | God Mode |
  | x450 | Aura | Ascended |
  | x500 | Caché | Transcendent (titre) |

### Les raisons de revenir *(Sortie)*
| Système | Détail |
|---|---|
| Cadeau de connexion (7 jours) | 100 / 150 / 200 / 250 / 300 / 400 pièces, jour 7 = cosmétique exclusif ou 1 000 pièces. Un jour raté = on reprend où on en était. Le cycle recommence ensuite |
| 3 défis du jour | Renouvelés à minuit : facile 100, moyen 200, difficile 400 pièces + XP. Donnent aussi 20 / 30 / 50 étoiles du passe |
| Passe de saison | 30 paliers de 100 étoiles (défis du jour, et 1 étoile par vague survécue). Voie gratuite : un palier sur deux et tous les grands paliers (5, 10, 15…). Voie Or : tous les paliers. **Avantages du passe Or** (Paul, 02/01/2027) : +20 % d'XP en Coupe et en vagues infinies, et XP ×2 à l'AFK FARM, jusqu'à la saison suivante ; rien de plus pendant la manche. **Passe Or, saison 1 : 10 000 pièces** (27/12/2026, avant : 5 000). Petites cases 100, grands paliers 250 (voie gratuite) ou 400 (voie Or). Auras de la saison 1 : gratuit 15 Spirit Glow et 30 Soul Fire ; Or 10 Lucky Spark, 20 Overcharged et 30 **King's Aura**, introuvable ailleurs. La voie Or rend 3 600 pièces en plus. Aura déjà possédée : le joueur reçoit les pièces des autres grands paliers à la place (`Shared/Pass`) |
| Groupe Roblox du studio | Le rejoindre = +10 % de pièces gagnées en Coupe, à vie (sert aussi à envoyer nos annonces) |
| Jouer avec un ami Roblox | Sur le même serveur = +10 % d'XP (s'ajoute aux +20 % du passe Or) |

*MAJ* : défis de la semaine, événements de saison.

---

## 8. Ce qui est sauvegardé

> Méthode choisie par Paul : **ProfileStore** (un seul serveur à la fois écrit la sauvegarde d'un joueur, donc ni
> perte ni duplication). Cette section dit **quoi** garder d'une session à l'autre.

### Ce qu'on garde
| Donnée | Détail |
|---|---|
| Pièces | Versées à chaque vague survécue |
| Niveau et XP | |
| Cosmétiques | Ceux possédés + ceux équipés, par catégorie (traînée, figures, aura, emotes, voix d'annonceur plus tard) |
| Titre porté | Un seul |
| Succès obtenus | On garde la liste dans la sauvegarde (les titres en dépendent), et le badge Roblox est attribué en plus |
| Records perso | Meilleur score, plus gros combo, victoires, Coupes jouées |
| Cadeau de connexion | Jour du cycle + date de la dernière récupération |
| Défis du jour | Défis tirés, avancement, récupérés ou non |
| Achats Robux | Offre de bienvenue déjà prise ou non, date de la 1re partie (pour la limite de 7 jours) |
| Réglages | Volume du son et de la musique |

### Ce qu'on ne garde jamais
Bonus, vies, combo en cours, position dans l'arène : tout repart de zéro à chaque Coupe.

### Règles importantes
- **Rien de perdu** si on quitte ou si le jeu plante : les pièces sont versées vague par vague.
- **Quitter en cours de Coupe** = pas d'XP de fin de Coupe ni de score.
- La sauvegarde doit **accepter de nouveaux champs** sans casser celles des anciens joueurs (les mises à jour en
  ajouteront). Avec ProfileStore, les nouveaux champs s'ajoutent automatiquement aux anciennes sauvegardes.
- *Prototype* : rien n'est sauvegardé. *Sortie* : tout.

---

## 9. Monétisation

Toute la monétisation est prévue pour la **Sortie** : le prototype n'a ni boutique ni achat. Le code des achats est
réservé à Paul. Chaque achat n'est crédité qu'une seule fois, même si le jeu plante.

### Les règles de base
- **Rien qui aide à gagner**, sauf la seconde chance ci-dessous. Tout le reste est cosmétique ou accélère les gains de pièces.
- **Jamais vendus** (ni en pièces ni en Robux) : titres, cosmétiques de niveau, badges.
- Deux types d'achats Robux : **game passes** (achetés une fois, gardés pour toujours) et **produits de
  développeur** (rachetables, comme les packs de pièces).
- **Hasard payant encadré** : les coffres arrivent dès la sortie (Gwendal, 28/12/2026), avec toutes leurs protections.
- **Une seule monnaie**, les pièces : elles se gagnent en jouant et s'achètent aussi en Robux.
- **Repère prix** : 1 Robux coûte ~1 à 1,25 centime au joueur ; on touche ~0,24 centime net par Robux dépensé
  (70 % × taux DevEx).

### La boutique en pièces
Catégories : traînées de dash (vedette), styles de figures, auras, emotes (+ skins de projectiles à la MAJ 1). Il n'y
aura pas de cosmétique « compteur de combo » (décision de Paul, 30/12/2026).

**Objet tout juste reçu** (boutique, coffre, pass, Robux) : une pastille rouge guide le joueur de MA CARTE au VESTIAIRE,
puis à la bonne catégorie, où l'objet est en premier avec l'étiquette « NOUVEAU ! ». La pastille part quand il l'a vu.

| Rareté | Prix | Joueur moyen, 1 h de jeu par jour | Très bon joueur, 1 h par jour |
|---|---|---|---|
| Commun | 500 | Dès le 1er jour | Dès le 1er jour |
| Rare | 2 000 | ~1 jour | Dès le 1er jour |
| Épique | 6 000 | ~4 jours | ~1 à 2 jours |
| Légendaire (Tiger Instinct seulement) | 40 000 | ~24 jours | ~10 jours |

- Temps calculés avec les cadeaux, les défis et le passe gratuit, sans autre achat. À vérifier avec de vrais joueurs.
- **Une seule légendaire en pièces** : elles doivent rester difficiles à obtenir en jouant. Tiger Instinct (figure) est
  le grand but visible de ceux qui ne paient pas. Les autres sont vendues en Robux ou sortent des coffres.
- **Emplacements d'emote** : 3 gratuits, les deux suivants à 2 000 et 6 000 pièces.

#### Catalogue de lancement (issues #54 et #160)
Style visuel : effets d'énergie inspirés des codes de l'anime (lignes de vitesse, images rémanentes, foudre,
« réveil » de puissance), sans reprendre le nom ni l'effet d'une série existante. Noms en anglais, comme les titres.

**81 objets, en pyramide** (compte du 01/01/2027) : beaucoup de communs (achat facile dès la 1re demi-heure), très peu
de légendaires (elles ne valent que si elles sont rares).

| Catégorie | Commun | Rare | Épique | Légendaire | Mythique | Total |
|---|---|---|---|---|---|---|
| Traînées | 5 | 3 | 4 | 2 | 0 | 14 |
| Auras | 15 | 10 | 7 | 3 | 1 | 36 |
| Figures | 5 | 3 | 4 | 1 | 1 | 14 |
| Emotes | 7 | 5 | 4 | 1 | 0 | 17 |
| **Total** | **32** | **21** | **19** | **7** | **2** | **81** |

| Où les obtenir | Nombre |
|---|---|
| Boutique en pièces | 69 : 32 communs, 20 rares, 16 épiques, Tiger Instinct |
| Achat direct en Robux | 8 : 3 épiques, 4 légendaires, l'aura mythique Eclipse |
| Offre de bienvenue | 1 : Frost Aura |
| Passe Or, palier 30 | 1 : King's Aura |
| Coffre violet seulement | 2 : la figure mythique Total Eclipse, la traînée légendaire Boneyard (Léviathan d'os) |

Les tableaux ci-dessous datent du premier catalogue de 30 objets et gardent les règles et les descriptions. La liste
complète et à jour est dans `Shared/Catalog`.

**Traînées de dash** (catégorie vedette, 14 objets). Un dash se joue en 4 moments, et chaque rareté en ajoute un :

| Rareté | Moments couverts |
|---|---|
| Commun | Le trajet |
| Rare | Le trajet + l'arrivée |
| Épique | Le départ + le trajet + l'arrivée |
| Légendaire | Tout, + un effet quand une balle frôle le joueur pendant son dash (esquive de justesse) |

| Nom | Rareté | Prix | Le visuel |
|---|---|---|---|
| Ink Stroke | Commun | 500 | Un coup de pinceau d'encre noire, comme dans un manga, qui sèche puis disparaît |
| Petal Storm | Commun | 500 | Une rafale de pétales de cerisier qui tourbillonnent derrière le joueur |
| Static | Commun | 500 | Des arcs électriques bleus qui crépitent le long du trajet |
| Flame Streak | Commun | 500 | Un trait de flammes orange qui s'éteint en petites braises |
| Wind Rush | Commun | 500 | Des courants d'air blancs en spirale, comme autour d'un personnage qui court trop vite |
| Phantom Step | Rare | 2 000 | Trois copies transparentes du joueur restent sur son trajet, puis se rejoignent en lui à l'arrivée |
| Hero Landing | Rare | 2 000 | Des lignes de vitesse blanches, puis à l'arrivée une onde de choc ronde au sol et un nuage de poussière, comme un héros qui atterrit |
| Ice Breaker | Rare | 2 000 | Une traînée de givre au sol, puis à l'arrivée des cristaux de glace jaillissent du sol et se brisent |
| Thunder God | Épique | 6 000 | La foudre tombe au départ, le joueur devient un trait d'éclair, un anneau de tonnerre frappe le sol à l'arrivée |
| Blackout (ancien nom : Eclipse) | Légendaire | 699 R | Traînée d'énergie rouge et noire, onde de choc à l'arrivée. Sur une esquive de justesse : une fraction de seconde en noir et blanc, la balle détourée en rouge, comme une case de manga |

- **Blackout** : renommée le 27/12/2026, pour ne pas la confondre avec l'aura mythique Eclipse.
- Mobile : Thunder God et Blackout sont les plus lourdes, à vérifier sur téléphone (graphiste).
- *À confirmer avec Paul* : l'effet noir et blanc de Blackout s'affiche seulement sur l'écran de celui qui dashe.

**Auras** (6 objets). Une aura est toujours là autour du joueur ; la rareté se voit à la façon dont elle réagit au jeu :

| Rareté | Réactions |
|---|---|
| Commun | Effet permanent, discret |
| Rare | + s'embrase à chaque dash |
| Épique | + grossit avec le combo |
| Légendaire | + se transforme quand le joueur devient le dernier survivant |

| Nom | Rareté | Prix | Le visuel |
|---|---|---|---|
| Spirit Glow | Commun | 500 | Une lueur bleu pâle qui ondule autour du corps, comme l'air au-dessus d'une route en plein été |
| Ember Drift | Commun | 500 | Quelques braises orange flottent autour du joueur et montent doucement, comme au-dessus d'un feu de camp |
| Battle Aura | Rare | 2 000 | Des flammes d'énergie violettes montent du sol autour des pieds et flambent d'un coup à chaque dash |
| Frost Aura | Rare | Offre de bienvenue | Une brume glacée aux pieds avec de petits cristaux de givre ; à chaque dash, un éclat de givre jaillit autour du joueur |
| Crimson Rage | Épique | retirée (#303) | Une vapeur d'énergie rouge s'échappe du corps et les yeux brillent, comme un guerrier en colère. Plus le combo monte, plus la vapeur est épaisse et rapide |
| Divine Wrath | Légendaire | retirée (#303) | Toujours : halo blanc parcouru d'éclairs dorés, sol fissuré sous les pieds, morceaux de roche qui flottent autour des chevilles. Au dash : mur du son au départ (anneau d'air blanc et « boum »), sol arraché sur le trajet. Avec le combo : plus de roches et d'éclairs. Dernier survivant : la foudre tombe du ciel sur le joueur, le sol éclate en cratère, des ailes d'éclairs s'ouvrent dans son dos |

- Ensembles assortis : Flame Streak + Ember Drift (feu), Ice Breaker + Frost Aura (glace).
- Une aura ne doit jamais faire paraître le joueur plus gros qu'il n'est (sinon les touches semblent injustes) :
  collée au corps, transparente, et ne cache jamais les balles. Les roches de Divine Wrath restent au ras du sol, ses
  ailes n'apparaissent qu'au moment du dernier survivant.

**Styles de figures** (4 objets). Un style change d'un coup les 2 figures (saut roulé, roue sautée,
section 2) :

| Rareté | Ce que le style apporte |
|---|---|
| Commun | De nouvelles animations |
| Rare | + un son d'anime à chaque figure validée |
| Épique | + une pose de héros à combo x10, visible par tout le serveur |

| Nom | Rareté | Prix | Le visuel et le son |
|---|---|---|---|
| Shinobi | Commun | 500 | Figures rapides et basses façon ninja : saut roulé en vrille basse avec réception accroupie une main au sol, roue sans les mains |
| Free Runner | Commun | 500 | Figures façon parkour : saut roulé avec roulade de réception parkour, roue en appui sur une main |
| Martial Spirit | Rare | 2 000 | Figures d'arts martiaux : la roue finit en coup de pied retourné, le saut roulé en coup de pied sauté puis garde de combat. Son d'anime à chaque figure validée (coup dans le vide, sifflement de lame, téléportation éclair) |
| Showstopper | Épique | 6 000 | Acrobaties exagérées : saut roulé en triple vrille, roue en vrille. Sons d'anime, et à combo x10 une pose de héros avec flash, lignes de vitesse et son de montée de puissance |

- Les animations ne changent jamais la durée de la figure ni la zone de touche du joueur : aucune ne doit donner
  l'impression de passer sous une balle qui touche (sinon ce serait un avantage payant).
- Sons : créés pour nous ou pris dans la bibliothèque libre de Roblox, jamais copiés d'un anime. Moins d'une
  demi-seconde, surtout audibles près du joueur, et toujours moins forts que le son des balles.
- Travail à prévoir : 8 animations (2 figures × 4 styles).

**Emotes** (7 objets). Utilisables partout : hub, tribune, podium, et pendant le jeu dans l'arène
(décision de Paul, 29/12/2026). En manche, effets et sons compris : c'est un risque
assumé, le joueur immobile se met en danger et ses effets gênent aussi les autres.
Les éliminés en tribune deviennent des supporters (point « l'éliminé s'ennuie-t-il », section 4).

| Rareté | Ce que l'emote apporte |
|---|---|
| Commun | Un geste |
| Rare | + un son |
| Épique | + un effet visuel autour du joueur |
| Légendaire | + un effet sur le décor, visible par tous |

| Nom | Rareté | Prix | Le geste |
|---|---|---|---|
| Peace Sign | Commun | 500 | Le V près de l'œil avec un clin d'œil, la pose photo des personnages d'anime |
| Clap | Commun | 500 | Applaudit au-dessus de sa tête, pour encourager un joueur encore en vie |
| Let's Go! | Commun | 500 | Poing serré qui monte et descend, comme un supporter qui pousse son équipe |
| Stadium Wave | Commun | 500 | Les deux bras en l'air qui se balancent de gauche à droite, comme dans un stade |
| Facepalm | Commun | 500 | La main sur le visage quand un joueur se fait toucher de justesse, pour rire sans se moquer |
| Too Cool | Rare | 2 000 | Bras croisés, il tourne le dos et regarde par-dessus l'épaule avec un petit « hmph », comme le rival trop sûr de lui |
| Hype Horn | Rare | 2 000 | Souffle dans une corne de supporter imaginaire, avec le son d'une trompette de stade |

#### Réservés aux mises à jour
Chaque catégorie aura sa légendaire, mais sorties une par une : chaque mise à jour a ainsi son objet phare.

| Quand | Objet | Catégorie | Rareté | Le visuel |
|---|---|---|---|---|
| Déjà fait | Clean Cut | Emote | Légendaire | Range lentement un sabre invisible dans son fourreau ; au « clic », une entaille lumineuse s'ouvre dans l'air derrière lui et éclate en pluie de pétales |
| Déjà fait | Tiger Instinct | Figures | Légendaire | |
| Plus tard | Spirit Dragon | Traînée | Épique | Un dragon d'énergie bleu-vert jaillit au départ, suit le trajet et s'enroule autour du joueur à l'arrivée (lourd : à optimiser pour mobile) |
| Déjà fait | Power Up | Emote | Épique | Poings serrés, penché en avant, l'énergie monte autour de lui, ses vêtements flottent, le sol tremble légèrement, son de puissance qui monte |

#### Skins de projectiles *(MAJ 1, issue #100)*
Nouvelle catégorie « Projectiles », gardée pour la MAJ 1 : une catégorie entière est une meilleure annonce de mise à
jour qu'un seul objet, et le lancement est déjà chargé. Démo existante chez Paul (Fireball et Kunai).

**Qui voit le skin : seulement l'acheteur, sur son écran.** Les types de balles servent déjà de code de lecture
(section 3) : si les autres voyaient des balles différentes, ils les prendraient pour des balles spéciales. Sur
l'écran de l'acheteur, **toutes** les balles prennent son skin, pas seulement celles qui le visent.

**Le skin garde le type de chaque balle lisible :**
- **Il prend la couleur du type de balle.** Avec Fireball par exemple, les normales restent des boules de feu de la
  couleur des normales, les roulantes de la couleur des roulantes, etc. Le joueur reconnaît le type d'un coup d'œil.
- Le son du type et sa taille (rapide plus petite, grosse plus grosse) ne changent pas : le type se reconnaît aussi
  sans la couleur (joueurs daltoniens).
- Toujours un halo de la taille de la zone de touche (3 studs), pas de fumée qui traîne : même pour l'acheteur, un
  skin ne rend jamais une balle plus dure à voir.

| Rareté | Ce que le skin change |
|---|---|
| Commun | Le projectile en vol |
| Rare | + un effet quand il touche ou éclate |
| Épique | + les roulantes changent aussi (modèle qui roule) |

| Nom | Rareté | Prix | Le visuel |
|---|---|---|---|
| Spirit Orb | Commun | 500 | Sphère d'énergie lumineuse avec une petite traînée, comme une boule de ki |
| Snowball | Commun | 500 | Boule de neige qui laisse quelques flocons, à sortir avec une MAJ d'hiver |
| Kunai | Rare | 2 000 | Lame en losange à arête lumineuse, toujours pointée dans le sens du tir. En touchant : étincelles d'acier et petit anneau de choc. Les roulantes restent des balles |
| Fireball | Épique | 6 000 | Boule de feu avec traînée et braises. En touchant : éclair, flammes projetées, braises. Les roulantes deviennent aussi des boules de feu |

- **Prix en pièces**, même grille que le reste de la boutique.
- **Aperçu animé, sans essai gratuit** : dans le stand boutique du hub (#85), un petit canon de démo tire le
  projectile vers le mannequin, qui l'esquive. Comme personne d'autre ne voit le skin en partie, cette vitrine est
  le seul endroit où on le montre.
- Téléphone : jusqu'à 20 tirs en l'air, peu de particules, chaque skin vérifié à l'analyse de scène (graphiste).

### Les packs de pièces *(produits de développeur)*
Même monnaie que les pièces gagnées. Onglet « Pièces » de la boutique. Quand il manque des pièces pour un objet,
le Passe Or ou une case d'emote, une petite fenêtre propose les trois packs, par-dessus l'objet voulu (#399).
Jamais depuis les coffres, ni juste après leur ouverture.

| Prix | Pièces | De quoi s'offrir | Quand |
|---|---|---|---|
| 49 R | 1 000 | 2 communs | Sortie |
| 199 R | 5 000 | 2 rares et 2 communs | Sortie |
| 499 R | 15 000 | 2 épiques, 1 rare et 2 communs | Sortie |
| 999 R et 1 499 R | à fixer | | Plus tard, après les premières mesures |

### Les game passes
| Pass | Prix | Contenu |
|---|---|---|
| Pièces x2 | 299 R | Double les pièces gagnées en Coupe, pour toujours. Pas les cadeaux, les défis, le passe de saison, les paquets de niveau ni les pièces achetées. Compte dans le maximum de ×2,5 (section 7) |
| Serveur privé | 100 R / mois | Pas un game pass : option Roblox activée, rangée ici pour avoir tous les achats au même endroit |
| VIP *(après la sortie)* | à fixer (repère : 299 R) | Contenu à définir, jamais d'avantage en jeu |

- **Pas de game pass « XP x2 », volontairement** (l'XP en plus du passe Or se paie en pièces) : ça dévaloriserait les cosmétiques de niveau.
- **Positionnement** : prix fixés d'après les jeux concurrents (relevé du 27/12/2026 : cosmétique à l'unité 299 à
  599 R, VIP 240 à 300 R, pièces x2 195 à 240 R). Un seul changement de prix à la fois, testé sur une semaine.
- Les prix affichés viennent toujours de Roblox, jamais écrits en dur : ils changent selon le pays et l'abonnement.

### Les objets vendus en Robux
Des objets déjà créés, qu'on ne peut pas acheter en pièces. Achat direct : le joueur choisit, sans hasard.

| Objet | Rareté | Prix | Autre façon de l'avoir |
|---|---|---|---|
| Nine Tails, Raven Moon, Timekeeper (auras) | Épique | 299 R l'une, 699 R les trois | Aucune |
| Jade Dragon (aura + emote) | Légendaire | 699 R | Coffre légendaire |
| Puppeteer (aura + emote) | Légendaire | 699 R | Coffre légendaire, coffres en pièces |
| Blackout (traînée) | Légendaire | 699 R | Coffre légendaire, coffres en pièces |
| Clean Cut (emote) | Légendaire | 699 R | Coffre légendaire, coffres en pièces |
| Eclipse (aura + emote) | Mythique | 1 699 R | Coffre violet, par chance |

- Le lot des trois épiques n'est plus proposé à un joueur qui en possède déjà une.
- Essai au miroir avant achat (avec un dash d'essai pour les traînées). Différents, jamais meilleurs.

### Les coffres *(Sortie, #172)*
Un objet au hasard. Le joueur tape 5 fois sur le coffre, qui se transforme en route si l'objet est rare : en or pour
une légendaire, en noir et rouge pour un mythique. L'objet est tiré avant le premier appui.

| Coffre | Prix | Commun | Rare | Épique | Légendaire | Mythique |
|---|---|---|---|---|---|---|
| Vert | 300 pièces | 85 % | 13,9 % | 1 % | 0,1 % | 0 |
| Bleu | 1 200 pièces | 0 | 90 % | 9,5 % | 0,5 % | 0 |
| Violet | 4 500 pièces | 0 | 0 | 97 % | 2,7 % | 0,3 % |
| Violet, 15e sans légendaire ni mythique | 4 500 pièces | 0 | 0 | 0 | 90 % | 10 % |
| Légendaire | 499 R | 0 | 0 | 0 | 100 % | 0 |

- **Garantie du violet** : le compteur est affiché et sauvegardé. Il repart à zéro après une légendaire ou un mythique.
- **Contenu des coffres en pièces** : les objets de la boutique en pièces, sauf Tiger Instinct. Légendaires :
  Puppeteer, Blackout, Clean Cut, et Boneyard dans le violet seulement. Mythiques du violet : l'aura Eclipse et la figure Total Eclipse, qui ne s'obtient
  que là.
- **Contenu du coffre légendaire** : Jade Dragon, Puppeteer, Blackout ou Clean Cut, sans doublon, donc 4 coffres au
  maximum.
- **Jamais dans les coffres en pièces** : Jade Dragon, King's Aura, Tiger Instinct, Frost Aura et les 3 épiques vendues
  en Robux.
- **Pas de coffre mythique à vendre** : il apparaît seulement par chance. Le coffre violet l'annonce clairement, et
  tout le serveur est prévenu quand quelqu'un en obtient un.

**Doublons**
- On tire d'abord la rareté, puis un objet que le joueur n'a pas.
- S'il a déjà tous ceux de cette rareté, on lui rend des pièces : 100 (vert), 400 (bleu), 1 500 (violet).
- Violet : quand il a les 3 légendaires, leur part passe aux mythiques, et inversement. S'il a tout, le coffre n'est
  plus en vente pour lui. Un premier mythique demande donc 60 coffres au pire.
- Vert et bleu : quand il a les 3 légendaires, leur part passe aux épiques.

**Protections**
- Nos pièces s'achètent en Robux : pour Roblox, ces coffres sont du
  [hasard payant](https://create.roblox.com/docs/production/monetization/paid-random-items). Toutes les chances et la
  garantie sont affichées avant l'achat, objet par objet, et suivent ce que le joueur possède déjà.
- 5 coffres en pièces par jour et par joueur.
- Là où le hasard payant est interdit, tous les coffres sont cachés. L'achat direct reste possible.

### L'offre de bienvenue
- **149 R** = 5 000 pièces + l'aura rare **Frost Aura**, introuvable ailleurs. Elle va avec la traînée Ice Breaker
  (2 000 pièces).
- Une fois par compte, dans les **7 jours** suivant la 1re partie. Limite affichée honnêtement, sans compte à
  rebours qui clignote.
- Montrée **une seule fois** au récap de la 1re Coupe, ensuite seulement une icône en boutique.

### La seconde chance *(idée de Gwendal, validée le 29/12/2026, #397)*
- Au dernier cœur perdu, une fenêtre propose de se relever sur place avec **1 cœur**, pour **19 R** (repère : DOORS,
  30 à 40 R, une fois par partie). 3 s d'invincibilité, envol du phénix.
- **Une fois par Coupe**, en Coupe seulement. 8 s pour se décider ; bouton « Non merci » toujours visible.
- Relevé pendant la pause : il choisit ses cartes, mais la vague manquée n'est pas payée.
- La carte Phénix passe d'abord. Payé trop tard pour se relever : 570 pièces à la place.
- La Coupe compte dans les classements, comme les autres.

### Les revenus sans achat
| Source | Fonctionnement |
|---|---|
| Creator Rewards (Roblox) | Roblox récompense les jeux où jouent chaque jour des joueurs qui dépensent (≥ 9,99 $). **Priorité business : faire revenir les joueurs chaque jour.** (Remplace l'ancien « revenu Premium », supprimé en juillet 2025) |
| Pubs vidéo récompensées *(à revoir)* | L'idée « pièces de la Coupe x2 » ne passe pas : Roblox veut une récompense aussi vendue en Robux dans le jeu, jamais au hasard. Piste : un petit pack de pièces. Jamais forcées. Possibles seulement si jeu public, > 2 000 visiteurs/mois, questionnaire de maturité rempli, propriétaire 13+ vérifié par pièce d'identité, format natif Roblox |
| Panneaux de pub dans le hub | MAJ, discrets |

### Plus tard (détail en section 10)
VIP, gros packs de pièces, boutique du jour, passe de saison payant à partir de la saison 2 (~399 R, voie gratuite + voie
payante, rien à acheter palier par palier), objets de saison, voix d'annonceur alternatives.

- **Variantes de couleurs** d'auras déjà possédées, 5 000 à 10 000 pièces : un but pour ceux qui ont tout, sans créer
  de nouvel effet.
- **Cadeaux et échanges entre joueurs** : non au lancement (arnaques, comptes secondaires).

---

## 10. Feuille de route

### Étape 1 : le prototype
Objectif : vérifier que **esquiver est amusant**, avant tout le reste.

- Arène vide (cercle, muret, tribune simple), caméra réglée, vue à la 1re personne bloquée
- Course, saut, dash simple, et les 2 figures sur leur propre touche (ajoutées en cours de route, issue #91)
- 4 à 10 canons selon l'arène avec avertissement 0,5 s, courbe de difficulté complète, adaptation au nombre de
  joueurs, plafond de 20 balles
- Balles : normale (dont 30 % en l'air), roulante ; tirs doubles
- 3 vies, invincibilité 1,5 s, passage en tribune
- Hub + portail PLAY NOW + file de 6 s (départ immédiat à 12) + partie réservée au groupe (#130, #140, #142)
- Vagues de 30 s, « Prêt… Partez ! », « Vague N », pauses de 8 s
- 3 cartes de bonus, choix auto, 13 bonus (liste en section 5)
- Première version des combos (figure = frôlement pendant un dash ou un saut, paliers x5 / x10 / x15)
- Animations et effets des personnages (dash, salto, touché, élimination, victoire)
- Pièces par vague (affichées, pas sauvegardées), vague 25 finale
- Fin de la Coupe + récap simple (vague + pièces) + retour au hub ; bouton « Rejouer » en tribune
- Annonces écrites seulement

**Tests à faire sur le prototype** : régler la courbe de difficulté et le +25 % par joueur, vérifier la fluidité sur
mobile, regarder si les joueurs comprennent sans explication.

**Point à surveiller** : en multijoueur, un joueur éliminé tôt peut attendre jusqu'à ~15 min en tribune. Les
mini-jeux de tribune sont prévus en MAJ ; le test dira s'il faut les avancer.

**Découpage en tâches** (jalon « Prototype » sur GitHub) :
- Gweny (`pour-associe`), dans l'ordre conseillé : #12 difficulté des vagues, #13 caméra, Shift lock et petit bond,
  #17 données des 5 bonus et écran des cartes, #14 interface de jeu, #15 textes et récap, #16 arène et salle
  d'attente en blocs gris.
- Paul : #11 réseau, #18 déroulé de manche, #19 vies et pièces, #20 canons et balles, #21 dash, #22 bonus.

### Étape 2 : la version de sortie
Tout le reste du document : figures et combos, 17 bonus avec raretés et icônes, autres balles et salves, événements
de sol, tribune complète, hub complet, voix d'annonceur, sauvegarde, niveau, records et
classements, succès et titres, raisons de revenir, boutique, coffres et monétisation.

### Étape 3 : les mises à jour (toutes les 3-4 semaines)
Chaque mise à jour = **1 nouveauté de jeu + 1 nouveauté boutique**.

| MAJ | Nouveauté de jeu | Nouveauté boutique |
|---|---|---|
| MAJ 1 (~1 mois) | Nouvelle balle + nouvel événement de sol | Les skins de projectiles (section 9, #100) |
| MAJ 2 | Obstacles (piliers qui sortent du sol) | Variantes de couleurs d'auras + boutique du jour (4 objets qui tournent) |
| MAJ 3 | PNJ rouleau (en ligne droite) + nouvelle figure | Objets Robux |
| MAJ 4 | Course sur les murs | Nouvelle saison du passe (~6 semaines) |
| MAJ 5 | Mode balle aux prisonniers (2e mode) | Objets du nouveau mode |

- À chaque MAJ aussi : nouveaux cosmétiques, dont parfois un objet vendu en Robux, et 2-3 nouveaux succès.
- Selon les besoins : mini-jeux en tribune (si l'attente est trop longue), défis de la semaine, voix d'annonceur
  alternatives, panneaux de pub.
- Fêtes : arène décorée + objets de saison limités.
- **Admin abuse** (idée de Gwendal, à confirmer par Paul, #175) : à une heure annoncée sur le panneau du hub, l'équipe se
  connecte et déclenche des effets fous pour tout le monde (pluie de balles, pièces x2, gravité réduite…).
- **L'ordre est ajustable** selon les chiffres après la sortie.

---

## 11. Décisions de Paul et points ouverts

Réponses de Paul sur l'issue #10.

### Chiffres de réglage ✅ validés comme valeurs de départ
Tous rangés dans `src/shared/Config.luau` et réglés pendant les tests du prototype.

| Point | Décision | Section |
|---|---|---|
| Courbe de difficulté | −0,1 s entre deux tirs et +2 studs/s par vague, plafond à la vague 10 (0,6 s / 58 studs/s) | 6 |
| Adaptation au nombre de joueurs | +25 % de tirs par joueur vivant en plus, plafond de 20 balles | 6 |
| Après la vague 10 | Roulantes 30 % des tirs dès la v3 ; tirs doubles 20 % dès la v5, puis +2 points par vague après la v10, max 50 % | 6 |
| Bonus Récupération | 20 s sans être touché pour récupérer un cœur | 5 |

### Choix techniques ✅ tranchés par Paul
| Point | Décision | Section |
|---|---|---|
| Détection des touches | Le serveur calcule la trajectoire des balles et vérifie la distance à chaque image ; zone de touche un peu plus petite que la balle | 3 |
| Figures | Même calcul : le serveur valide la figure | 5 |
| Dash | Lancé tout de suite chez le joueur, vérifié par le serveur (recharge, distance) | 2 |
| Shift lock | Désactivé, Shift = dash | 2 |
| Dash à la manette | B | 2 |
| Sauvegarde | ProfileStore, nouveaux champs ajoutés automatiquement aux anciennes sauvegardes | 8 |
| Classement mondial | Un classement Roblox (OrderedDataStore) par tableau ; un par numéro de semaine pour la version semaine | 7 |
| Badges | Liste gardée dans la sauvegarde + badge Roblox attribué en plus | 8 |
| Achats | Codés par Paul à la Sortie, chaque achat crédité une seule fois | 9 |

### Décidé ensemble ✅
| Point | Décision | Section |
|---|---|---|
| Ambiance et style visuel | 5 arènes (Sport, Forêt, Néon, Gladiateur, Inferno) (issue #26) | 1, 2 |
| Cycle des arènes | Ordre fixe, une arène toutes les 5 vagues (une Coupe = vagues 1 à 25), trou noir entre deux arènes, hub avant et après la Coupe ; remplace le vote (issues #72, #136) | 2, 4 |
| Balles par arène | Modèles rangés par ambiance, taille fixe de 3 studs, type reconnaissable sans la couleur (contrat de Paul dans #26) | 3 |
| Nom du jeu | « Aura Dodge » (remplace le nom de travail « Dodge Arena »), arène Enfer renommée Inferno | 1 |
| Canons, saut et balles en l'air | 4 à 10 canons selon l'arène (4, 6, 7, 8, 10), saut de 6,5 (issue #91), vitesse 20, 30 % de balles en l'air à 7,5 studs (issue #57) | 2, 3 |
| Titres des joueurs | 14 titres en anglais, de « NPC » à « Infinite Aura » (liste complète en section 7) | 7 |
| Langue du jeu | Écrit en anglais, puis traduit (11 langues, #320) ; cris de combo, arènes et objets de la boutique restent en anglais | 1, 4 |
| Noms des arènes | The Stadium, Enchanted Forest, Neon City, The Colosseum, Inferno | 1 |
| Son du trou noir | Grondement, whoosh, boom, puis « Welcome to… [arène] ! », pas de musique de transition | 4 |
| Combo x20 | « X is LEGENDARY! », texte doré plus gros, tout le serveur | 4 |
| Caméra | Départ en dézoom complet (30 studs) ; on garde l'arène ronde | 2 |
| Hub (côté marketing, issue #85) | File de 6 s, aperçu animé des skins sans essai gratuit, récap + « PLAY AGAIN », stand boutique avec vendeur + bouton « Shop », classements top 10 + rang du joueur, portails d'arènes pour montrer la progression | 4 |
| Fin de la mort subite | Le dernier survivant finit la Coupe à la difficulté normale (Paul, 20/12/2026) | 4 |
| Collisions entre joueurs | Aucune : ils se traversent, et deviennent translucides tout près de nous (Paul, #318) | 2 |
| Podium du hub | Top 3 des scores de la semaine, à la place des deux statues dorées (#261) | 4 |
| Coffres | Dès la sortie, plus à la première mise à jour (Gwendal, 28/12/2026, #172) | 9 |
| Screamer du vampire (issue #73) | Version douce à l'arrivée dans l'Inferno (découverte, une fois par Coupe, Prototype) + grand final « le joueur mog le vampire » à la victoire de la vague 25 de l'Inferno (Prototype, #253) ; jamais pendant les tirs | 4 |

### Encore à choisir
| Point | Qui | Section |
|---|---|---|
| Annonces vocales : la voix (langue : anglais ✅) | Gweny + Paul | 4 |
| Jeux de référence (rubrique « Références ») | Gweny + Paul | 1 |
