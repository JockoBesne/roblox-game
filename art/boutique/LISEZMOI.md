# Mini-films des cases de la boutique

Un objet = une planche de 1024 px (24 images de 256 x 170), jouée par `src/client/Controllers/ItemFilms.luau`.

Ajouter un objet :
1. Construire une place de test `photo-studio.rbxl` avec le jeu, plus `Mannequin.server.luau` (ServerScriptService) et
   `PhotoStudio.client.luau` (StarterPlayerScripts). La lancer, fenêtre d'environ 1500 x 850.
2. Côté client : `workspace:SetAttribute("Film", "Id1 Id2")`, puis tout de suite `python -I film.py DOSSIER SECONDES`
   (créer d'abord `DOSSIER/brut`). Compter 8 s de départ, puis 4 à 7 s par objet.
3. `python -I monter.py DOSSIER ids.txt SORTIE` ; `ids.txt` : `numéro:Catégorie:Id`, numéro = rang dans `Catalog.all`.
4. Publier la planche au nom du groupe (accord de Paul) et mettre son numéro dans `ItemFilms.luau`.
5. Image fixe, visible pendant que le film se charge : `python -I affiches.py PLANCHES SORTIE` refait les deux planches
   (170 x 113 par case). Garder l'ordre de `POSTER_ORDER` dans `ItemFilms.luau` et ajouter le nouvel objet à la fin.
