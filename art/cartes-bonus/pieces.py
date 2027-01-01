# Pose la pièce du jeu (art/monnaie/piece.png) sur les cartes dont le dessin d'origine n'est plus dans git, exactement
# par-dessus l'ancienne pièce. Le bord fondu de la carte (transparence) ne change pas. Peut être relancé : même résultat.
# Flawless a son dessin dans dessins.py.
# Usage : python art/cartes-bonus/pieces.py   (il faut Pillow)
import os
from PIL import Image

ICI = os.path.dirname(os.path.abspath(__file__))
PIECE = Image.open(os.path.join(ICI, "..", "monnaie", "piece.png")).convert("RGBA").convert("RGBa")
RAYON = 45.3 / 100 * 248  # rayon de la pièce dans piece.png, contour compris
FIN = 4  # suréchantillonnage

# x, y du centre ; demi-largeur et demi-hauteur, contour compris ; angle vers la droite, en degrés
PIECES = {
    "ArenaKing": [(54.3, 75.2, 18.6, 28.4, 21), (545.6, 59.5, 33.4, 33.4, 12), (66.5, 227.3, 44, 44, -12), (533.5, 235.1, 30, 40, 15),
                  (102.7, 336.5, 26, 26, 8), (501.3, 340.5, 18.2, 27.8, 11)],
    "PiggyBank": [(287.9, 73.2, 59.6, 59.6, 0), (112.8, 116.1, 33.6, 33.6, -14), (491.2, 127.8, 36, 36, 14)],
    "Pact": [(77.5, 86.8, 23, 30.4, -22), (299, 51.7, 41.4, 41.4, 6), (524.5, 94.6, 36, 36, 14), (234.6, 348.3, 36, 36, -12),
             (371.5, 348.4, 25.2, 31.6, 15)],
    "Grazer": [(477.2, 252.7, 56.4, 56.4, 8)],
}

for nom, liste in PIECES.items():
    fichier = os.path.join(ICI, nom + ".png")
    carte = Image.open(fichier).convert("RGBA")
    dessin = Image.merge("RGB", carte.split()[:3])
    for x, y, rx, ry, angle in liste:
        petite = PIECE.resize((round(256 * rx / RAYON * FIN), round(256 * ry / RAYON * FIN)), Image.LANCZOS)
        case = Image.new("RGBa", (dessin.width * FIN, dessin.height * FIN))
        petite = petite.rotate(-angle, Image.BICUBIC, expand=True)
        case.paste(petite, (round(x * FIN - petite.width / 2), round(y * FIN - petite.height / 2)))
        case = case.resize(dessin.size, Image.BOX).convert("RGBA")
        dessin.paste(case, (0, 0), case)
    Image.merge("RGBA", (*dessin.split(), carte.getchannel("A"))).save(fichier, optimize=True)
    print(nom, len(liste), "pièces")
