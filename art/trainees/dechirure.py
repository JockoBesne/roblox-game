"""Dessins de Rift (traînée épique) : l'espace se déchire de chaque côté du joueur, puis se referme comme une fermeture éclair.
  FailleDroite1 / FailleGauche1   fente dentelée penchée vers l'extérieur, ciel étoilé dedans ; se referme de bas en haut (4 x 4, une fois)
  GriffeEspace1                   coup de griffe : trois entailles en biais (4 x 4, une fois)
  CassureSol1                     l'espace fêlé vu de dessus, vide au milieu (une seule case)
  EclatEspace1                    quatre éclats d'espace (2 x 2, une case au hasard)
Tout est en couleurs.   Usage : python art/trainees/dechirure.py [nom ...]"""
import math
import random
import sys

from PIL import Image, ImageChops, ImageDraw, ImageFilter

import dessins as D
from dessins import S, flou, fois, lisse, masque, pile, px, teinte
from vague import miroir, poly, rond

BLANC, MAGENTA, PRUNE = (255, 240, 252), (255, 38, 170), (52, 4, 58)
NUIT, VIOLET, CYAN = (30, 12, 84), (128, 40, 220), (140, 232, 255)


def elargit(im, r):
    """la forme élargie de r (unités)"""
    n = round(r * S / 2)
    while n > 0:
        p = min(n, 7)
        im, n = im.filter(ImageFilter.MaxFilter(2 * p + 1)), n - p
    return im


def ciel(dedans, graine):
    """ce qu'on voit par la fente : nuit violette, voile de nébuleuse, étoiles"""
    voile, etoiles, g = masque(), masque(), random.Random(graine)
    for _ in range(12):
        rond(voile, g.uniform(-0.9, 0.9), g.uniform(-0.9, 0.9), g.uniform(0.1, 0.24), g.randint(110, 230))
    for _ in range(130):
        x, y, r = g.uniform(-0.95, 0.95), g.uniform(-0.95, 0.95), 0.006 + 0.016 * g.random() ** 3
        rond(etoiles, x, y, r)
        if r > 0.013:
            for a in (0, math.pi / 2):
                D.ruban(etoiles, [(x + 4 * r * u * math.cos(a), y + 4 * r * u * math.sin(a)) for u in (-1, 0, 1)], [0, r * 0.35, 0], [1] * 3)
    garde = lambda m: ImageChops.multiply(m, dedans)
    return pile(teinte(fois(dedans, 0.86), NUIT), teinte(garde(fois(flou(voile, 0.06), 0.9)), VIOLET), teinte(garde(etoiles), CYAN))


def lumiere(dedans, fils, graine, force=1.0):
    """bords : blanc brûlant, magenta, puis prune pour rester lisible sur un sol clair ; `fils` = traits lumineux sans intérieur"""
    vif = ImageChops.lighter(ImageChops.subtract(elargit(dedans, 0.02), dedans), fils)
    rose = ImageChops.lighter(elargit(dedans, 0.038), elargit(fils, 0.014))
    im = pile(teinte(fois(flou(rose, 0.05), 0.8), MAGENTA), teinte(elargit(rose, 0.012), PRUNE), teinte(rose, MAGENTA), ciel(dedans, graine), teinte(vif, BLANC))
    im.putalpha(im.getchannel("A").point(lambda v: int(v * force)))
    return im


def fente(dedans, fils, axe, largeur, dents, graine):
    """déchirure le long de `axe` (points) : lèvres en dents irrégulières ; où elle est fermée, il reste une couture lumineuse"""
    n = len(axe) - 1
    G, R = [], []
    for i, (x, y) in enumerate(axe):
        a, b = axe[max(0, i - 1)], axe[min(n, i + 1)]
        l = math.hypot(b[0] - a[0], b[1] - a[1]) or 1
        nx, ny, w = -(b[1] - a[1]) / l, (b[0] - a[0]) / l, largeur(i / n)
        for lst, c in ((G, 1), (R, -1)):
            e = w * (1 + dents * (1 if (i + (c > 0)) % 2 else -1) * random.Random(f"{graine}{c}{i}").uniform(0.35, 1))
            lst.append((x + c * nx * e, y + c * ny * e))
    for i in range(n):
        if largeur(i / n) > 0.004 or largeur((i + 1) / n) > 0.004:
            poly(dedans, [G[i], G[i + 1], R[i + 1], R[i]])


def arc(s):
    """axe des grandes fentes : part du sol, monte et se penche vers l'extérieur"""
    return (-0.42 + 0.9 * s ** 1.7, -0.86 + 1.6 * s)


def levres(dedans, profil, n=90):
    """deux lèvres arrachées : grandes dents de tailles inégales, qui ne se répondent pas d'un côté à l'autre"""
    bords = []
    for cote in (1, -1):
        g, dents, s = random.Random(f"levre{cote}-4"), [(0, 1)], 0
        while s < 1:  # chaque dent : montée longue, retour brusque
            pas = g.uniform(0.09, 0.2)
            dents += [(s + pas * 0.78, g.uniform(1.15, 1.7)), (s + pas, g.uniform(0.4, 0.75))]
            s += pas
        bord = []
        for i in range(n + 1):
            u = i / n
            (a, v), (b, w) = next((p, q) for p, q in zip(dents, dents[1:]) if p[0] <= u <= q[0])
            e = profil(u) * (v + (w - v) * (u - a) / (b - a))
            x, y = arc(u)
            bord.append((x + cote * e, y - cote * e * 0.35))
        bords.append(bord)
    G, R = bords
    for i in range(n):
        if profil(i / n) > 0.004 or profil((i + 1) / n) > 0.004:
            poly(dedans, [G[i], G[i + 1], R[i + 1], R[i]])


def faille(k):
    t = k / 15
    dedans, fils = masque(), masque()
    ouvre, ferme = lisse(-0.1, 0.22, t), lisse(0.42, 1.0, t) * 1.04
    haut = lisse(-0.2, 0.12, t)  # la fente se propage du sol vers le haut
    profil = lambda s: 0.25 * math.sin(math.pi * min(1, s / haut) ** 0.85) ** 0.8 * ouvre * lisse(ferme - 0.02, ferme + 0.2, s) if 0 < s < haut else 0
    levres(dedans, profil)
    if ferme > 0.03:  # couture déjà refermée : fil qui s'éteint par le bas, avec ses points
        q = lambda s: lisse(ferme - 0.24, ferme - 0.04, s)
        C = [arc(min(ferme, 1) * i / 24) for i in range(25)]
        D.ruban(fils, C, [0.007 * q(min(ferme, 1) * i / 24) for i in range(25)], [1] * 25)
        for i in range(2, 24, 3):
            s = min(ferme, 1) * i / 24
            D.ruban(fils, [(C[i][0] - 0.04 * q(s), C[i][1] + 0.02), (C[i][0] + 0.04 * q(s), C[i][1] - 0.02)], [0.006 * q(s)] * 2, [1] * 2)
        x, y = arc(min(ferme, 1))  # le curseur : une étoile qui monte
        e = 0.12 * lisse(0.42, 0.55, t) * lisse(0.95, 0.75, t)
        for a, l in ((0.3, 1), (0.3 + math.pi / 2, 1), (0.3 + math.pi / 4, 0.45), (0.3 - math.pi / 4, 0.45)):
            D.ruban(fils, [(x + e * l * u / 4 * math.cos(a), y + e * l * u / 4 * math.sin(a)) for u in range(-4, 5)], [0.16 * e * (1 - abs(u) / 4) for u in range(-4, 5)], [1] * 9)
    for j in range(9):  # fêlures qui partent des lèvres
        g = random.Random(f"felure{j}")
        s, cote = 0.14 + 0.72 * j / 8, 1 if j % 2 else -1
        vu = lisse(s * 0.5, s * 0.5 + 0.15, haut - 0.2) * lisse(ferme + 0.02, ferme + 0.2, s) * ouvre
        if vu > 0.05:
            x, y = arc(s)
            x, a, l, pts = x + cote * profil(s) * 0.9, (0 if cote > 0 else math.pi) + g.uniform(-0.7, 0.7), g.uniform(0.12, 0.25) * vu, []
            for i in range(5):
                pts.append((x, y))
                a += g.uniform(-0.8, 0.8)
                x, y = x + l / 4 * math.cos(a), y + l / 4 * math.sin(a)
            D.ruban(fils, pts, [0.014 * (1 - i / 4) for i in range(5)], [1] * 5)
    return lumiere(dedans, fils, "ciel1", 1 - lisse(0.84, 1.02, t))


def griffe(k):
    t = k / 15
    dedans, fils = masque(), masque()
    for n, (dx, long, tard) in enumerate(((-0.36, 0.86, 0), (0.0, 1.0, 0.05), (0.36, 0.86, 0.1))):
        u = t - tard
        trace, ferme = lisse(-0.12, 0.16, u), lisse(0.32, 0.88, u)
        profil = lambda s: 0.105 * math.sin(math.pi * min(1, s / trace)) ** 0.7 * (1 - ferme) * (s < trace) if trace > 0.02 else 0
        axe = [(dx + long * (0.42 - 0.84 * i / 18) + 0.1 * math.sin(math.pi * i / 18), long * (0.8 - 1.6 * i / 18)) for i in range(19)]
        fente(dedans, fils, axe, profil, 0.3, f"griffe{n}")
        f = [0.011 * lisse(0.4, 0.6, u) * lisse(1.02, 0.75, t) * math.sin(math.pi * i / 18) * (i / 18 < trace) for i in range(19)]
        D.ruban(fils, axe, f, [1] * 19)
    return lumiere(dedans, fils, "ciel2", 1 - lisse(0.92, 1.08, t))


def cassure(_):
    """verre d'espace fêlé : rayons brisés et cordes entre eux, plaques à peine teintées"""
    g, fils, plaques = random.Random(8), masque(), masque()
    n, rayons = 11, (0.2, 0.38, 0.58, 0.82)
    noeuds = []
    for i in range(n):
        a, ligne = (i + g.uniform(-0.3, 0.3)) * D.TAU / n, []
        for r in rayons:
            a += g.uniform(-0.15, 0.15)
            r *= g.uniform(0.86, 1.1)
            ligne.append((r * math.cos(a), r * math.sin(a)))
        noeuds.append(ligne)
    for i in range(n):
        A, B, fin = noeuds[i], noeuds[(i + 1) % n], 3 if g.random() < 0.6 else 2
        D.ruban(fils, A[:fin + 1], [0.003, 0.011, 0.007, 0][-fin - 1:], [1] * (fin + 1))
        for j in range(3):
            if g.random() < (0.9, 0.7, 0.25)[j]:
                D.ruban(fils, [A[j], B[j]], [0.006 - 0.0015 * j, 0.003], [1] * 2)
            if j < 2 and g.random() < 0.5:
                poly(plaques, [A[j], A[j + 1], B[j + 1], B[j]], g.randint(60, 150))
    rose = elargit(fils, 0.009)
    return pile(teinte(fois(flou(rose, 0.045), 1), MAGENTA), teinte(plaques, VIOLET), teinte(rose, MAGENTA), teinte(fils, BLANC))


def eclat(k):
    g, dedans = random.Random(f"eclat{k}-1"), masque()
    m = 3 + k % 2
    a0 = g.uniform(0, 6)
    poly(dedans, [((0.62 if i % 2 else 0.8) * g.uniform(0.75, 1) * math.cos(a0 + i * D.TAU / m) * 0.6, (0.62 if i % 2 else 0.8) * math.sin(a0 + i * D.TAU / m)) for i in range(m)])
    fils = masque()
    return lumiere(dedans, fils, f"e{k}")


D.DESSINS = {"FailleDroite1": (faille, 4, 1024), "GriffeEspace1": (griffe, 4, 1024), "CassureSol1": (cassure, 1, 512), "EclatEspace1": (eclat, 2, 256)}

if __name__ == "__main__":
    for nom in sys.argv[1:] or D.DESSINS:
        D.dessiner(nom)
        if nom == "FailleDroite1":
            miroir(nom, "FailleGauche1")
