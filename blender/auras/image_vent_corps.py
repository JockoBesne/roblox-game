"""VentRare2 (tourbillon rond) -> deux planches 4x4 où les rubans tournent le long de la silhouette du corps.
Usage : python image_vent_corps.py [VentCorps1 VentFeuille2 ...]   (tout par défaut ; lit et écrit dans images/)"""
import math
import sys
from PIL import Image

C = 512  # case de calcul, réduite à 256
TOUR = 110  # degrés parcourus pendant la vie de la particule
# contour en studs autour du centre du corps, y vers le haut : large aux épaules, étroit aux jambes, pointe au-dessus de la tête
CONTOUR = [(.7, 3.4), (1.7, 2.3), (2.9, 1.3), (2.7, -.4), (2.3, -1.6), (2.6, -2.8), (.8, -3.1),
           (-1.9, -3.0), (-2.2, -1.7), (-3.0, -.5), (-2.6, 1.2), (-1.5, 2.1), (-.5, 3.0)]

BAS, HAUT = -3.5, 3.95  # base et pointe de la feuille, en studs autour de son centre

def axe(y):  # nervure centrale, courbée vers la pointe
    return .8 * max(0, (y - BAS) / (HAUT - BAS)) ** 4

def largeur(y):  # demi-largeur : ventre aux épaules, pointe élancée
    h = min(1, max(0, (y - BAS) / (HAUT - BAS)))
    return 3.05 * (math.sin(math.pi / 2 * h / .4) ** .75 if h < .4 else math.cos(math.pi / 2 * (h - .4) / .6) ** 1.35)

def feuille_contour():
    ys = [BAS + (HAUT - BAS) * k / 90 for k in range(1, 90)]
    return [(axe(y) + c * largeur(y), y) for y in ys for c in (1, -1)] + [(axe(HAUT), HAUT), (0, BAS)]

def rayons(pts):  # rayon du contour pour chaque demi-degré, adouci
    a = sorted((math.degrees(math.atan2(-y, x)) % 360, math.hypot(x, y)) for x, y in pts)
    a = [(a[-1][0] - 360, a[-1][1])] + a + [(a[0][0] + 360, a[0][1])]
    r = []
    for k in range(720):
        d = k / 2
        i = next(i for i in range(len(a) - 1) if a[i][0] <= d <= a[i + 1][0])
        f = (d - a[i][0]) / (a[i + 1][0] - a[i][0])
        f = f * f * (3 - 2 * f)
        r.append(a[i][1] * (1 - f) + a[i + 1][1] * f)
    return r

src = Image.open("images/VentRare2.png").getchannel("A").resize((C, C), Image.LANCZOS)
px = src.load()

def planche(pts, depart, sortie, DEMI=3.7, feuille=False):  # DEMI : demi-case en studs
    R = rayons(pts)
    if feuille:  # pointe un peu arrondie, sinon les rubans y cassent net
        R = [sum(R[(k + d) % 720] * (5 - abs(d)) for d in range(-4, 5)) / 25 for k in range(720)]
    pol = []
    for j in range(C):
        for i in range(C):
            x, y = ((i + .5) / C * 2 - 1) * DEMI, ((j + .5) / C * 2 - 1) * DEMI
            t = math.atan2(y, x)
            k = math.degrees(t) * 2 % 720
            r = R[int(k) % 720] * (1 - k % 1) + R[(int(k) + 1) % 720] * (k % 1) if feuille else R[int(math.degrees(t) * 2) % 720]
            q = math.hypot(x, y) / r
            pol.append((i, j, q, t) if q < .995 else None)
    pol = [p for p in pol if p]
    feuille = Image.new("L", (1024, 1024))
    for n in range(16):
        phi = math.radians(depart + TOUR * n / 15)
        case = Image.new("L", (C, C))
        o = case.load()
        for i, j, q, t in pol:
            u, v = (q * math.cos(t - phi) + 1) * C / 2 - .5, (q * math.sin(t - phi) + 1) * C / 2 - .5
            a, b = max(0, min(C - 2, int(u))), max(0, min(C - 2, int(v)))
            f, g = u - a, v - b
            o[i, j] = int(max(0, min(255, (px[a, b] * (1 - f) + px[a + 1, b] * f) * (1 - g) + (px[a, b + 1] * (1 - f) + px[a + 1, b + 1] * f) * g)))
        case = case.resize((256, 256), Image.LANCZOS)
        assert max(case.crop(z).getextrema()[1] for z in [(0, 0, 256, 2), (0, 254, 256, 256), (0, 0, 2, 256), (254, 0, 256, 256)]) < 4
        feuille.paste(case, (n % 4 * 256, n // 4 * 256))
    im = Image.new("RGBA", feuille.size, (255, 255, 255, 0))
    im.putalpha(feuille)
    im.save(sortie)

MIROIR = [(-x, y) for x, y in CONTOUR]
FEUILLE = feuille_contour()
SORTIES = {
    "VentCorps1": (CONTOUR, 0), "VentCorps2": (MIROIR, 160),
    "VentFeuille1": (FEUILLE, 0, 4.3, True), "VentFeuille2": (FEUILLE, 160, 4.3, True),
}
for nom in sys.argv[1:] or SORTIES:
    pts, depart, *reste = SORTIES[nom]
    planche(pts, depart, f"images/{nom}.png", *reste)
