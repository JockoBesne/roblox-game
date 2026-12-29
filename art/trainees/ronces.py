"""Dessins de Thorns (traînée épique) : des ronces poussent de chaque côté du joueur, leurs roses s'ouvrent puis fanent d'un coup.
  RonceDroite1 / RonceGauche1   la tige sort, s'arque vers l'extérieur, la rose s'ouvre, tout sèche et tombe (4 x 4, une fois, en couleurs)
  EpinesSol1                    couronne d'épines qui perce le sol, basse au milieu (le joueur) (4 x 4, une fois, en couleurs)
  RonceSol1                     lianes épineuses vues de dessus (une seule case)
Usage : python art/trainees/ronces.py [nom ...]"""
import math
import random
import sys

from PIL import Image, ImageDraw

import dessins as D
from dessins import ICI, S, lisse, px
from vague import miroir

ENCRE, TIGE, CLAIR, FEUILLE = (16, 14, 26), (18, 66, 52), (70, 158, 104), (30, 104, 66)
BOIS, PRUNE, POINTE = (58, 18, 44), (118, 34, 66), (255, 214, 190)  # grandes épines
SANG, VIF, ROSE, OMBRE = (176, 14, 34), (226, 30, 50), (255, 104, 112), (92, 4, 24)
SEC, SEC2 = (92, 66, 50), (150, 116, 84)
BORD = 0.016  # épaisseur du contour d'encre


def mele(a, b, q):
    return tuple(round(u * (1 - q) + v * q) for u, v in zip(a, b))


def poly(d, pts, c, contour=True):
    p = [px(q) for q in pts]
    if contour:
        d.line(p + p[:2], fill=ENCRE + (255,), width=round(BORD * S), joint="curve")
    d.polygon(p, fill=c + (255,))


def bande(d, pts, largeurs, c):
    """trait plein à largeur variable, sans contour"""
    G, R = [], []
    for i in range(len(pts)):
        a, b = pts[max(0, i - 1)], pts[min(len(pts) - 1, i + 1)]
        dx, dy = b[0] - a[0], b[1] - a[1]
        l = math.hypot(dx, dy) or 1
        w = largeurs[i]
        G.append(px((pts[i][0] - dy / l * w, pts[i][1] + dx / l * w)))
        R.append(px((pts[i][0] + dy / l * w, pts[i][1] - dx / l * w)))
    for i in range(len(pts) - 1):
        d.polygon([G[i], G[i + 1], R[i + 1], R[i]], fill=c + (255,))
        r = largeurs[i] * S / 2
        x, y = px(pts[i])
        d.ellipse([x - r, y - r, x + r, y + r], fill=c + (255,))


def courbe(x, y, a, long, tour, onde, n=50):
    pts = []
    for i in range(n + 1):
        s = i / n
        b = a - tour * s ** 1.3 + onde * math.sin(s * 9)
        pts.append((x, y, b))
        x, y = x + long / n * math.cos(b), y + long / n * math.sin(b)
    return pts


def tige(d, C, pousse, w0, sec, graine, pas=5):
    """tige épineuse poussée jusqu'à `pousse` (0..1) ; épines crochues des deux côtés"""
    n = max(2, int((len(C) - 1) * pousse) + 1)
    P = [(x, y) for x, y, _ in C[:n]]
    w = [w0 * (1 - 0.62 * i / (len(C) - 1)) * min(1, (n - i) / 7 + 0.12) * (1 - 0.45 * sec) for i in range(n)]
    g = random.Random(graine)
    vert, clair = mele(TIGE, SEC, sec), mele(CLAIR, SEC2, sec)
    for i in range(3, n - 2, pas):  # épines : dessous, puis la tige par-dessus
        cote = 1 if (i // pas) % 2 else -1
        x, y, a = C[i]
        q = min(1, (n - i) / 12) * g.uniform(0.75, 1.15) * (1 - 0.4 * sec)
        b, l, e = a + cote * 1.25, w0 * 2.7 * q, w0 * 0.95 * q
        nx, ny = x + math.cos(b) * l, y + math.sin(b) * l
        poly(d, [(x - math.cos(a) * e, y - math.sin(a) * e), (nx - math.cos(a) * l * 0.12, ny - math.sin(a) * l * 0.12), (x + math.cos(a) * e, y + math.sin(a) * e)], mele(VIF, SEC2, sec))
    bande(d, P, [v + BORD for v in w], ENCRE)
    bande(d, P, w, vert)
    k = [(x - math.sin(a) * v * 0.4, y + math.cos(a) * v * 0.4) for (x, y, a), v in zip(C, w)]
    bande(d, k, [v * 0.26 for v in w], clair)


def feuille(d, x, y, a, l, sec):
    if l < 0.03:
        return
    dessus, dessous = [], []
    for i in range(9):  # bord en dents de scie
        s = i / 8
        e = l * 0.32 * math.sin(math.pi * s ** 0.8) * (1 if i % 2 else 0.8)
        for lst, c in ((dessus, 1), (dessous, -1)):
            lst.append((x + math.cos(a) * l * s - math.sin(a) * e * c, y + math.sin(a) * l * s + math.cos(a) * e * c))
    poly(d, dessus + dessous[::-1], mele(FEUILLE, SEC, sec))
    d.polygon([px(p) for p in dessus], fill=mele(CLAIR, SEC2, sec) + (255,))
    d.line([px((x, y)), px((x + math.cos(a) * l * 0.9, y + math.sin(a) * l * 0.9))], fill=ENCRE + (255,), width=5)


def rose(d, x, y, r, ouvre, fane, a=0.0):
    """rose vue de trois quarts : grands pétales autour, coeur en spirale ; `fane` la brunit et la ferme"""
    if r < 0.02:
        return
    c = lambda t: mele(t, SEC, 0.8 * fane)
    k = r * (0.45 + 0.55 * ouvre) * (1 - 0.4 * fane)

    def petale(b, loin, gros, teinte, clair):
        cx, cy = x + math.cos(b) * loin * k, y + math.sin(b) * loin * k
        pts, reb = [], []
        for i in range(13):  # éventail, avec une petite pointe au bout
            u = (i - 6) / 6
            ray = gros * k * (1 + 0.14 * max(0, 1 - 4 * abs(u)) - 0.1 * u * u)
            pts.append((cx + math.cos(b + 1.75 * u) * ray, cy + math.sin(b + 1.75 * u) * ray))
            if abs(u) <= 0.7:
                reb.append(pts[-1])
        poly(d, pts, c(teinte))
        inter = [(cx + (p - cx) * 0.8, cy + (q - cy) * 0.8) for p, q in reb]
        d.polygon([px(p) for p in reb + inter[::-1]], fill=c(clair) + (255,))
    for i in range(5):
        petale(a + i * D.TAU / 5, 0.42 * ouvre, 0.6, SANG, VIF)
    for i in range(4):
        petale(a + 0.6 + i * D.TAU / 4, 0.22 * ouvre, 0.5, VIF, ROSE)
    for i in range(3):
        petale(a + 1.2 + i * D.TAU / 3, 0.08, 0.38, SANG, ROSE)
    sp = [(x + 0.3 * k * (1 - i / 26) * math.cos(a + i * 0.45), y + 0.3 * k * (1 - i / 26) * math.sin(a + i * 0.45)) for i in range(25)]
    d.line([px(p) for p in sp], fill=c(OMBRE) + (255,), width=max(4, round(0.09 * k * S / 2)), joint="curve")


def chute(d, x, y, t, debut, n, graine, large=0.5):
    """pétales qui se détachent et tombent en se balançant"""
    for j in range(n):
        g = random.Random(f"{graine}{j}")
        u = (t - debut - 0.12 * g.random()) / (1.02 - debut)
        if 0 < u < 1:
            cx = x + g.uniform(-1, 1) * large * u + 0.06 * math.sin(7 * u + j)
            cy = y + 0.12 * math.sin(math.pi * min(1, 2 * u)) * g.random() - (y + 0.78) * u ** 1.4
            a, l = g.uniform(0, 6) + 5 * u, g.uniform(0.045, 0.075) * (1 - 0.5 * u ** 3)
            pts = [(cx + l * math.cos(b) * math.cos(a) - 0.55 * l * math.sin(b) * math.sin(a), cy + l * math.cos(b) * math.sin(a) + 0.55 * l * math.sin(b) * math.cos(a)) for b in (i * D.TAU / 10 for i in range(10))]
            poly(d, [(max(-0.92, min(0.92, p)), max(-0.92, q)) for p, q in pts], g.choice((SANG, VIF, VIF)))


def efface(im, t, debut=0.86):
    f = lisse(1.03, debut, t)
    im.putalpha(im.getchannel("A").point(lambda v: int(v * f)))
    return im


def ronce(k):
    t = k / 15
    im = Image.new("RGBA", (S, S))
    d = ImageDraw.Draw(im)
    pousse, sec, tombe = lisse(-0.16, 0.25, t), lisse(0.55, 0.82, t), lisse(0.66, 1.05, t)
    h = 1 - 0.55 * tombe
    # (pied, angle, longueur, enroulement, épaisseur, retard, taille de la rose)
    for n, (x, a, l, tour, w, tard, taille) in enumerate(((-0.3, 1.75, 1.15, 1.5, 0.05, 0.06, 0.18), (-0.18, 1.0, 1.0, 1.75, 0.046, 0.03, 0.17), (-0.42, 1.7, 1.75, 2.75, 0.075, 0, 0.29))):
        p = lisse(tard, 1, pousse) if tard else pousse
        if p < 0.05:
            continue
        C = courbe(x, -0.84, a - 0.25 * tombe, l * h, tour + 0.5 * tombe, 0.16)
        for i, cote in ((14, 1), (24, -1), (34, 1)):
            q = lisse(i / 50, i / 50 + 0.25, p)
            feuille(d, C[i][0], C[i][1], C[i][2] + cote * (0.95 - 0.5 * sec), 0.25 * q * (1 - 0.45 * sec), sec)
        tige(d, C, p, w, sec, f"tige{n}")
        x1, y1, a1 = C[max(1, int(50 * p) - 1)]
        ouvre = lisse(0.14 + tard, 0.32 + tard, t)
        rose(d, x1, y1, taille * lisse(0.06 + tard, 0.26 + tard, t), ouvre, lisse(0.6, 0.85, t), a1 + 0.4 * n)
        chute(d, x1, y1, t, 0.58, 6 if n == 2 else 3, f"p{n}")
    return efface(im, t)


def epines(k):
    """grandes épines courbes en éventail : courtes au milieu, hautes et ouvertes sur les côtés ; elles rentrent dans le sol"""
    t = k / 15
    im = Image.new("RGBA", (S, S))
    d = ImageDraw.Draw(im)
    lots = []
    for j in range(9):
        g, u = random.Random(f"epine{j}"), (j - 4) / 4
        haut = (0.3 + 0.95 * abs(u) ** 0.9 * (1.3 - 0.62 * abs(u))) * (1.08 if j % 2 else 0.86)
        lots.append((haut, u, g))
    for haut, u, g in sorted(lots, key=lambda e: -e[0]):
        r = 0.06 * abs(u)
        sort = lisse(-0.12 + r, 0.14 + r, t) * (1 + 0.12 * math.sin(math.pi * lisse(0.1, 0.35, t))) * (1 - lisse(0.6 + r, 1.02, t))
        l = haut * sort
        if l < 0.04:
            continue
        x, a, tour, w = 0.46 * u, math.pi / 2 - 0.22 * u, (0.25 + 0.4 * abs(u)) * (1 if u > 0 else -1), 0.06 + 0.075 * haut
        axe = courbe(x, -0.84, a, l, tour, 0, 16)
        G = [(p - math.sin(b) * w * (1 - i / 16) ** 0.8, q + math.cos(b) * w * (1 - i / 16) ** 0.8) for i, (p, q, b) in enumerate(axe)]
        R = [(p + math.sin(b) * w * (1 - i / 16) ** 0.8, q - math.cos(b) * w * (1 - i / 16) ** 0.8) for i, (p, q, b) in enumerate(axe)]
        poly(d, G + R[::-1], BOIS)
        d.polygon([px(p) for p in G + [(p, q) for p, q, _ in axe][::-1]], fill=PRUNE + (255,))
        for i in range(11, 16):  # pointe pâle
            d.polygon([px(p) for p in (G[i], G[i + 1], R[i + 1], R[i])], fill=mele(VIF, POINTE, (i - 11) / 4) + (255,))
        if haut > 0.75:  # petite épine de côté
            p, q, b = axe[6]
            c = b + (1.1 if u > 0 else -1.1)
            poly(d, [(p - math.cos(b) * w * 0.7, q - math.sin(b) * w * 0.7), (p + math.cos(c) * w * 2.6, q + math.sin(c) * w * 2.6), (p + math.cos(b) * w * 0.7, q + math.sin(b) * w * 0.7)], VIF)
    return efface(im, t, 0.92)


def sol(_):
    """lianes enroulées vues de dessus, épines dehors, une petite rose"""
    im = Image.new("RGBA", (S, S))
    d = ImageDraw.Draw(im)
    for n in range(7):
        g = random.Random(f"liane{n}-2")
        a = n * D.TAU / 7 + g.uniform(-0.3, 0.3)
        C = courbe(0.12 * math.cos(a), 0.12 * math.sin(a), a + 0.9, g.uniform(0.85, 1.0), g.uniform(2.2, 3), 0.3)
        for i in (18, 32):
            feuille(d, C[i][0], C[i][1], C[i][2] + g.choice((-1, 1)), 0.2, 0)
        tige(d, C, 1, 0.045, 0, f"sol{n}", 6)
    rose(d, 0.4, 0.3, 0.17, 1, 0, 0.6)  # une seule : le milieu du trajet reste calme
    return im


D.DESSINS = {"RonceDroite1": (ronce, 4, 1024), "EpinesSol1": (epines, 4, 1024), "RonceSol1": (sol, 1, 512)}

if __name__ == "__main__":
    for nom in sys.argv[1:] or D.DESSINS:
        D.dessiner(nom)
        if nom == "RonceDroite1":
            miroir(nom, "RonceGauche1")
