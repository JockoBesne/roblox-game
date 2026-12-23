# Arènes d'entraînement (#224)

Demandé par Paul le 23/12/2026. XP par minute et limites : tranchés par Gwendal sur l'issue.

## But
Donner une raison de revenir dans une arène débloquée : gagner de l'XP, battre son record de vagues, ou s'entraîner sans
rien faire devant une animation hypnotique. La Coupe reste le meilleur moyen de progresser.

## Ce que voit le joueur
Dans le hub, le portail d'une arène débloquée ouvre sa carte, avec deux boutons : **VAGUES INFINIES** et **ARÈNE LIBRE**.

### Vagues infinies (lot 1)
- **Seul** (choix de Paul), départ sans file d'attente. Toute la partie se passe dans l'arène choisie.
- Commence à la vague 1. Les types de balles sont ceux de l'arène dès le début ; cadence et vitesse montent avec les
  vagues. Vies et cartes bonus comme en Coupe.
- Après la vague 25, chaque vague tire plus souvent (× 0,93, 0,3 s au minimum) et plus vite (+2 studs/s, 110 au
  maximum). Valeurs de départ, à régler en jouant.
- XP « en jeu » versée toutes les 30 s survécues. Plus d'XP après 60 min dans la journée, mais on peut continuer.
- À la mort : vague atteinte, record de l'arène, XP gagnée ; REJOUER relance sur place, sinon retour au hub.

### Arène libre (lot 2)
- Partagée entre joueurs, sans canons ni vagues.
- **Un exercice par arène**, sur des places. Détail : [conception de l'arène libre](2026-12-23-arene-libre-design.md).

| Arène | Exercice | Matériel qui évolue |
|---|---|---|
| Sport | Squats | Barre et disques |
| Forest | Pompes | Tronc ou pierre moussue sur le dos |
| Neon | Haltères | Haltères lumineux |
| Gladiator | Tractions | Barre entre deux colonnes, de plus en plus ornée |
| Inferno | Soulevé de terre | Barre enchaînée, puis en lave |

- Le joueur s'installe, son personnage répète le mouvement tout seul ; bouger l'arrête.
- Le serveur compte les répétitions (une toutes les 2 s). Le matériel change à 100, 500, 2 000, 5 000 et 15 000
  répétitions (proposé), gardées d'une visite à l'autre, par exercice.
- XP « AFK » toutes les 30 s, 60 min par jour.
- Animation en boucle parfaite, avec un effet calé sur le mouvement (respiration, éclat à chaque répétition,
  fête à chaque palier). C'est la qualité de cette boucle qui fait réussir ou rater le lot.
- Roblox déconnecte après 20 min sans toucher à rien : message à 15 min. L'XP déjà versée est gardée.

### Classement par arène (lot 3)
Top 100 des vagues sur la carte du portail, avec la place du joueur. Au-delà du 100e, Roblox ne donne pas le rang
simplement : « pas encore dans le top 100 » et le record du joueur.

## XP par minute
| Arène | En jeu | AFK |
|---|---|---|
| Sport | 200 | 50 |
| Forest | 600 | 150 |
| Neon | 1 000 | 250 |
| Gladiator | 1 400 | 350 |
| Inferno | 1 800 | 450 |

## Ce qu'on ne fait pas
- Rien d'autre que de l'XP : ni pièces, ni score, ni victoires, ni succès, ni défis, ni étoiles du passe, ni
  statistiques de Coupe. S'entraîner ne débloque pas d'arène. Exception : les succès de niveau, l'XP étant commune.
- Pas de vagues infinies à plusieurs. Pas d'exercice « appuyer au bon moment » (idée de Chêne) : peut s'ajouter plus tard.

## Façons de faire
1. **Un mode de plus dans la place de partie (choisi)** : les 5 cartes, les canons, les vies et les bonus y sont déjà.
   Contrepartie : chaque système de récompense doit savoir qu'il n'est pas en Coupe.
2. Une place Roblox par arène : bien séparé, mais 5 copies des cartes à tenir à jour. Écarté.
3. Une zone dans le hub : pas de voyage, mais rien n'y est prévu, à part les portails (Paul). Écarté.

## Règles techniques
- Le hub vérifie que l'arène est débloquée, puis écrit le mode et l'arène dans une MemoryStore, sous l'id du serveur
  réservé. La partie les lit là, **jamais dans les données de téléportation**, que le joueur peut modifier.
- Écriture ratée : pas de départ, message au joueur. Rien de trouvé côté partie : c'est une Coupe normale.
- XP, limite du jour, records et répétitions : calculés et sauvegardés par le serveur. Le jour change à 0 h UTC, comme
  les défis.
- Arène libre : salles de 12 par arène, sur serveurs réservés partagés par tous les hubs, comme la file de la Coupe.
