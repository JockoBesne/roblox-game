"""Dessins des traînées de dash (#160), en plus de l'encre (encre.py) et des images des auras.
Planches 4 x 4 jouées une fois ; « le haut » = l'avant du dash pour ce qui se couche le long du trajet.
  VentSpirale1   Wind Rush     tire-bouchon de vent, blanc à teinter
  FissureSol1    Hero Landing  sol fissuré vu de dessus (une seule case)
  OndeChoc1      les ondes au sol, anneau qui se déchire, blanc à teinter
  CristalBrise1  Ice Breaker   couronne de cristaux qui jaillit puis se brise, en couleurs
  FoudreDieu1    Thunder God   grand éclair qui frappe, tremble, puis se casse, blanc à teinter
  EclipseSoleil1 Eclipse       soleil noir et couronne rouge, en couleurs
  Croissant1     Eclipse       lame en croissant noire à bord rouge, en couleurs
Usage : python art/trainees/dessins.py [nom ...]   (PIL seulement ; un processus par image)"""
import math
import os
import random
import sys
from concurrent.futures import ProcessPoolExecutor

from PIL import Image, ImageChops, ImageDraw, ImageFilter

ICI = os.path.dirname(os.path.abspath(__file__))
C, S = 512, 1024  # côté d'une case, et côté du dessin avant réduction
TAU = 2 * math.pi


def lisse(a, b, v):
    q = min(1, max(0, (v - a) / (b - a)))
    return q * q * (3 - 2 * q)


def bruit1(graine, n=64):
    """bruit doux 0..1 le long d'une ligne, qui boucle tous les n motifs"""
    v = [random.Random(f"{graine}-{i}").random() for i in range(n)]

    def f(t):
        i = math.floor(t)
        q = t - i
        q = q * q * (3 - 2 * q)
        return v[i % n] * (1 - q) + v[(i + 1) % n] * q
    return f


def px(p):
    return ((p[0] + 1) / 2 * S, (1 - p[1]) / 2 * S)


def masque():
    return Image.new("L", (S, S), 0)


def ruban(im, points, largeurs, forces):
    """trait à largeur et force variables (demi-largeurs en unités -1..1) ; le plus fort gagne aux croisements"""
    calque = masque()
    d = ImageDraw.Draw(calque)
    P = [px(p) for p in points]
    n = len(P)
    bords = []
    for i in range(n):
        a, b = P[max(0, i - 1)], P[min(n - 1, i + 1)]
        dx, dy = b[0] - a[0], b[1] - a[1]
        l = math.hypot(dx, dy) or 1
        w = largeurs[i] * S / 2
        bords.append(((P[i][0] - dy / l * w, P[i][1] + dx / l * w), (P[i][0] + dy / l * w, P[i][1] - dx / l * w)))
    for i in range(n - 1):
        f = int(255 * min(1, max(0, (forces[i] + forces[i + 1]) / 2)))
        if f and max(largeurs[i], largeurs[i + 1]) > 0.0006:
            d.polygon([bords[i][0], bords[i + 1][0], bords[i + 1][1], bords[i][1]], fill=f)
            r = largeurs[i] * S / 2
            if r > 1:
                d.ellipse([P[i][0] - r, P[i][1] - r, P[i][0] + r, P[i][1] + r], fill=f)
    im.paste(ImageChops.lighter(im, calque))


def flou(im, r):
    return im.filter(ImageFilter.GaussianBlur(r * S / 2))


def fois(im, k):
    return im.point(lambda v: min(255, int(v * k)))


def teinte(alpha, couleur):
    im = Image.new("RGBA", (S, S), couleur + (0,))
    im.putalpha(alpha)
    return im


def pile(*calques):
    im = calques[0]
    for c in calques[1:]:
        im = Image.alpha_composite(im, c)
    return im


BLANC = (255, 255, 255)


# --- Wind Rush : trois rubans de vent enroulés autour du trajet, chacun fait de filets ; devant = net, derrière = pâle.
def vent_spirale(k):
    t0, im, fond = k / 15, masque(), masque()
    for r in range(3):
        for f in range(5):
            g = random.Random(f"vent{r}{f}")
            debut, long = g.uniform(-0.05, 0.25), g.uniform(0.6, 1)
            trou, ecart, gros = bruit1(f"trou{r}{f}"), (f - 2) * 0.034 + g.uniform(-0.01, 0.01), g.uniform(0.5, 1) * (1 if f == 2 else 0.8)
            for devant in (False, True):
                pts, lar, fo = [], [], []
                for i in range(181):
                    s = i / 180  # 0 en tête, 1 en queue
                    ang = r * TAU / 3 + s * TAU * 1.35 + 1.5 * t0
                    ray = (0.07 + 0.25 * s ** 0.8) * (1 + 0.35 * t0)
                    z = math.cos(ang)
                    visible = lisse(debut + 0.6 * t0 - 0.12, debut + 0.6 * t0 + 0.12, s) * lisse(debut + long * min(1, 0.45 + 2.4 * t0) + 0.02, debut + long * min(1, 0.45 + 2.4 * t0) - 0.2, s)
                    visible *= lisse(0, 0.25, trou(s * 6) - 0.95 * t0 ** 1.5 + 0.22)
                    pts.append((ray * math.sin(ang) + ecart * (0.6 + 0.6 * s), 0.86 - 1.72 * s + ecart * 1.5))
                    lar.append((0.021 if f != 2 else 0.036) * gros * visible * (1 - 0.6 * t0) * (0.55 + 0.45 * abs(z)) * math.sin(math.pi * min(1, max(0, s * 0.96 + 0.02))) ** 0.4)
                    fo.append(visible * (1 if devant else 0.5) * ((z > -0.05) == devant))
                ruban(im if devant else fond, pts, lar, fo)
    net = ImageChops.lighter(im, fois(fond, 0.8))
    return teinte(ImageChops.lighter(net, fois(flou(im, 0.022), 0.75)), BLANC)


# --- Hero Landing : fissures brun-noir en étoile autour des pieds, arête claire d'un côté (relief), dalle écrasée au milieu.
def fissure(_):
    g, im = random.Random(5), masque()
    dalles = Image.new("RGBA", (S, S))
    d = ImageDraw.Draw(dalles)
    n, rayons = 13, (0.07, 0.2, 0.36, 0.54, 0.74)
    angles = [(i + g.uniform(-0.32, 0.32)) * TAU / n for i in range(n)]
    noeuds = []  # une fissure = une ligne brisée du centre vers le bord ; les plaques sont entre deux fissures
    for i, a in enumerate(angles):
        ligne = []
        for r in rayons:
            a += g.uniform(-0.13, 0.13)
            e = r * g.uniform(0.86, 1.14)
            ligne.append((e * math.cos(a), e * math.sin(a)))
        noeuds.append(ligne)
    for i in range(n):
        A, B = noeuds[i], noeuds[(i + 1) % n]
        for j in range(len(rayons) - 1):
            if j < 3 and g.random() > 0.2 * j:  # plaques penchées : claires ou sombres, moins nombreuses vers le bord
                t = g.choice(((255, 238, 208), (20, 12, 10), (20, 12, 10)))
                d.polygon([px(p) for p in (A[j], A[j + 1], B[j + 1], B[j])], fill=t + (int(g.uniform(40, 95) * (1 - 0.17 * j)),))
            if j < 2 or (j == 2 and g.random() < 0.4):
                milieu = tuple((A[j + 1][c] + B[j + 1][c]) / 2 * g.uniform(0.93, 1.07) for c in (0, 1))
                ruban(im, [A[j + 1], milieu, B[j + 1]], [0.009 - 0.0014 * j, 0.0045, 0.008 - 0.0014 * j], [1] * 3)
    for ligne in noeuds:
        long = g.uniform(0.75, 1.24)
        fin = [ligne[0]]
        for p, q in zip(ligne, ligne[1:]):  # chaque segment casse encore deux fois
            for t in (0.33, 0.68, 1):
                e = g.uniform(-0.022, 0.022) * (t < 1)
                fin.append((p[0] + (q[0] - p[0]) * t - (q[1] - p[1]) * e * 6, p[1] + (q[1] - p[1]) * t + (q[0] - p[0]) * e * 6))
        fin = [fin[0]] + [(x * min(1.22, long), y * min(1.22, long)) if k > 9 else (x, y) for k, (x, y) in enumerate(fin)][1:]
        m = len(fin) - 1
        ruban(im, fin, [0.02 * (1 - k / m) ** 0.8 * g.uniform(0.75, 1.25) for k in range(m + 1)], [1] * (m + 1))
        for k in (5, 8):  # petites fourches
            a = math.atan2(fin[k][1], fin[k][0]) + g.choice((-1, 1)) * g.uniform(0.5, 0.9)
            x, y = fin[k]
            f = [(x, y)]
            for _ in range(3):
                a += g.uniform(-0.4, 0.4)
                x, y = x + 0.055 * math.cos(a), y + 0.055 * math.sin(a)
                f.append((x, y))
            ruban(im, f, [0.007, 0.005, 0.003, 0], [1] * 4)
    clair = ImageChops.subtract(ImageChops.offset(im, 4, 5), im)
    return pile(dalles, teinte(fois(clair, 0.8), (255, 240, 214)), teinte(im, (20, 12, 10)))


# --- Onde au sol : bord d'attaque net, voiles qui filent vers l'extérieur, puis l'anneau se troue et s'effile.
def onde(k):
    t0, im = k / 15, masque()
    larg, trou = bruit1("ondeL", 14), bruit1("ondeT", 22)
    pts, lar, fo = [], [], []
    for i in range(361):
        a = i / 360
        pts.append((0.66 * math.cos(a * TAU), 0.66 * math.sin(a * TAU)))
        lar.append((0.05 * (1 - t0) ** 1.3 + 0.004) * (0.35 + 0.9 * larg(a * 14)))
        fo.append(lisse(0, 0.12, trou(a * 22) - 1.25 * t0 + 0.32))
    ruban(im, pts, lar, fo)
    for f in range(70):
        g = random.Random(f"onde{f}")
        a0, l, r0, gros = g.uniform(0, TAU), g.uniform(0.15, 0.75), 0.6 + 0.32 * g.random() ** 1.5, g.uniform(0.3, 1)
        vie = lisse(0, 0.2, g.uniform(0.35, 1.1) - t0)
        if vie:
            n = 26
            pts = [((r0 + 0.05 * t0 + 0.07 * i / n) * math.cos(a0 + l * i / n), (r0 + 0.05 * t0 + 0.07 * i / n) * math.sin(a0 + l * i / n)) for i in range(n + 1)]
            pts = [(x / max(1, math.hypot(x, y) / 0.97), y / max(1, math.hypot(x, y) / 0.97)) for x, y in pts]
            ruban(im, pts, [0.011 * gros * vie * math.sin(math.pi * i / n) for i in range(n + 1)], [(0.85 - 0.5 * (r0 - 0.6) / 0.32) * vie] * (n + 1))
    return teinte(ImageChops.lighter(im, fois(flou(im, 0.03), 0.8 * (1 - t0))), BLANC)


# --- Ice Breaker : couronne de cristaux à facettes, basse au milieu (le joueur) et haute sur les côtés, qui éclate en morceaux.
def cristal(k):
    im = Image.new("RGBA", (S, S))
    sol, SOLEIL = -0.62, (216, 244, 255)
    facettes = ((SOLEIL, 0.0, 0.34), ((120, 194, 240), 0.34, 0.72), ((58, 122, 206), 0.72, 1.0))
    grandir = (0.3, 0.74, 1.07, 1.0)[k] if k < 4 else 1
    casse = max(0, k - 6) / 9  # 0 tant que c'est entier, 1 à la fin
    d = ImageDraw.Draw(im)
    lots = []
    for i in range(8):
        g = random.Random(f"cristal{i}-1")
        u = (i - 3.5) / 3.5
        lots.append((abs(u), u * 0.44 + g.uniform(-0.05, 0.05), (0.5, 0.98, 0.72, 0.34, 0.46, 0.86, 1.04, 0.56)[i], (0.075, 0.115, 0.09, 0.075, 0.07, 0.1, 0.12, 0.08)[i], (0.78, 0.42, 0.2, 0.16, -0.12, -0.14, -0.4, -0.82)[i], g))
    for _, x0, haut, w, pente, g in sorted(lots, key=lambda c: -c[2]):  # les grands derrière
        ax, ay = -math.sin(pente), math.cos(pente)
        haut *= grandir

        def coin(s, v):  # s : le long (0 au sol, 1 à la pointe), v : en travers (0..1)
            e = w * (0.72 + 0.5 * min(s, 0.72)) if s < 0.72 else w * 1.08 * (1 - s) / 0.28
            c = (v - 0.5) * 2 * e
            return x0 + ax * haut * s + ay * c, sol + ay * haut * s - ax * c
        coupes = [(0, 0)] + [(max(0.08, b + g.uniform(-0.07, 0.07)), g.uniform(-0.16, 0.16)) for b in ((0.36, 0.7) if haut > 0.6 else (0.5,))] + [(1, 0)]
        for couleur, v0, v1 in facettes:
            bouts = coupes if casse else ((0, 0), (0.72, 0), (1, 0))
            for (s0, p0), (s1, p1) in zip(bouts, bouts[1:]):
                poly = [coin(s0 + p0 * v0, v0), coin(s0 + p0 * v1, v1), coin(s1 + p1 * v1, v1), coin(s1 + p1 * v0, v0)]
                teint = tuple(int(c * (0.86 + 0.14 * (s0 > 0.5)) * g.uniform(0.95, 1)) for c in couleur)
                a = 245
                if casse:
                    cx, cy = sum(p[0] for p in poly) / 4, sum(p[1] for p in poly) / 4
                    vx, vy, tourne = cx * 0.35 + g.uniform(-0.28, 0.28), 0.28 + 0.75 * s0 * g.uniform(0.5, 1), g.uniform(-4, 4) * casse
                    nx, ny = cx + vx * casse, cy + vy * casse - 1.0 * casse ** 2
                    nx, ny = max(-0.88, min(0.88, nx)), max(ny, sol + 0.02)
                    r = (1 - 0.6 * casse) * g.uniform(0.7, 1)
                    poly = [(nx + r * ((p[0] - cx) * math.cos(tourne) - (p[1] - cy) * math.sin(tourne)), ny + r * ((p[0] - cx) * math.sin(tourne) + (p[1] - cy) * math.cos(tourne))) for p in poly]
                    a = int(245 * lisse(1.08, 0.7, casse + 0.12 * g.random()))
                d.polygon([px(p) for p in poly], fill=teint + (a,))
        if not casse:  # arêtes gravées
            for v in (0.34, 0.72):
                d.line([px(coin(0, v)), px(coin(0.72, v)), px(coin(1, 0.5))], fill=(240, 252, 255, 235), width=4)
            d.line([px(coin(0, 0)), px(coin(0.72, 0)), px(coin(1, 0.5)), px(coin(0.72, 1)), px(coin(0, 1))], fill=(18, 48, 104, 255), width=5)
    lueur = teinte(fois(flou(im.getchannel("A"), 0.03), 0.55 * (1 - casse)), (96, 190, 255))
    return pile(lueur, im)


# --- Thunder God : un grand éclair vertical ; il descend (0), frappe (1-3), change de forme (4-9), puis se casse.
def foudre(k):
    net, forme = masque(), 0 if k < 4 else 1 if k < 7 else 2 if k < 10 else 3
    g = random.Random(f"foudre{forme}-3")

    def ligne(a, b, ecart, n=6):
        pts = [a, b]
        for _ in range(n):
            suite = [pts[0]]
            for p, q in zip(pts, pts[1:]):
                l = math.hypot(q[0] - p[0], q[1] - p[1])
                e = g.uniform(-1, 1) * ecart
                m = g.uniform(0.35, 0.65)
                suite += [(p[0] * (1 - m) + q[0] * m - (q[1] - p[1]) / (l or 1) * e, p[1] * (1 - m) + q[1] * m + (q[0] - p[0]) / (l or 1) * e), q]
            pts, ecart = suite, ecart * 0.52
        return pts
    force = (0.5, 1, 1.25, 1, 0.95, 0.8, 0.7, 0.75, 0.6, 0.5, 0.45, 0.4, 0.34, 0.28, 0.22, 0.16)[k]
    trou = bruit1(f"casse{forme}")
    casse = max(0, k - 8) / 7

    def pose(pts, large, graine):
        n = len(pts) - 1
        fo = [lisse(0, 0.1, trou(graine + 9 * i / n) - 1.02 * casse + 0.1) if casse else 1 for i in range(n + 1)]
        if k == 0:
            fo = [f * (i / n < 0.62) for i, f in enumerate(fo)]
        ruban(net, pts, [large * force * f * (1 - 0.35 * i / n) for i, f in enumerate(fo)], fo)
    tronc = ligne((g.uniform(-0.05, 0.05), 0.9), (g.uniform(-0.04, 0.04), -0.88), 0.2)
    pose(tronc, 0.034, 0)
    for b in range(7):
        i = int(len(tronc) * g.uniform(0.08, 0.86))
        a, cote = tronc[i], g.choice((-1, 1))
        l = g.uniform(0.18, 0.42)
        bout = (max(-0.6, min(0.6, a[0] + cote * l * g.uniform(0.5, 0.9))), max(-0.86, a[1] - l))
        pose([(x, y) for x, y in ligne(a, bout, 0.06, 4)], 0.014, 3 * b)
    lueur = ImageChops.lighter(fois(flou(net, 0.012), 0.9), fois(flou(net, 0.034), 1))
    return teinte(ImageChops.lighter(net, lueur), BLANC)


# --- Eclipse : la couronne s'embrase autour du disque noir, tourne, puis le disque se réduit à un mince anneau qui s'effile.
def eclipse(k):
    t0 = k / 15
    R = 0.4 * (lisse(-0.15, 0.2, t0) * (1 - 0.55 * lisse(0.6, 1, t0)))
    feu, vif = masque(), masque()
    vigueur = lisse(-0.08, 0.18, t0) * (1 - lisse(0.55, 1.02, t0))
    for i in range(64):
        g = random.Random(f"couronne{i}")
        a0 = (i + g.uniform(-0.5, 0.5)) * TAU / 64 + 0.55 * t0
        long = (0.1 + 0.34 * g.random() ** 2.4) * (0.75 + 0.4 * math.sin(7 * t0 + g.uniform(0, TAU))) * (0.35 + 0.65 * vigueur) + (0.1 * t0 if g.random() < 0.4 else 0)
        courbe, n = g.uniform(0.3, 0.75), 14
        recul = R - 0.03 + 0.26 * lisse(0.6, 1, t0) * g.random()
        pts = [((recul + long * j / n) * math.cos(a0 + courbe * (j / n) ** 1.6), (recul + long * j / n) * math.sin(a0 + courbe * (j / n) ** 1.6)) for j in range(n + 1)]
        w = g.uniform(0.022, 0.045) * (0.25 + 0.75 * vigueur)
        ruban(feu, pts, [w * (1 - j / n) ** 0.8 for j in range(n + 1)], [lisse(0, 0.2, vigueur + 0.05)] * (n + 1))
        ruban(vif, pts[:9], [0.42 * w * (1 - j / 8) for j in range(9)], [lisse(0, 0.2, vigueur)] * 9)
    disque, bord = masque(), masque()
    r = R * S / 2
    if r > 3:
        ImageDraw.Draw(disque).ellipse([S / 2 - r, S / 2 - r, S / 2 + r, S / 2 + r], fill=int(255 * lisse(1.05, 0.8, t0)))
    pts = [(R * math.cos(j * TAU / 180), R * math.sin(j * TAU / 180)) for j in range(181)]
    fin = [0.004 + 0.016 * max(0, math.cos(j * TAU / 180 - 0.9)) ** 3 for j in range(181)]  # plus vif d'un côté : la « bague de diamant »
    ruban(bord, pts, [f * lisse(1.02, 0.75, t0) for f in fin], [lisse(1, 0.8, t0)] * 181)
    halo = fois(flou(feu, 0.06), 0.85)
    return pile(teinte(halo, (150, 6, 18)), teinte(feu, (206, 14, 26)), teinte(vif, (255, 116, 66)), teinte(disque, (6, 2, 8)), teinte(fois(flou(bord, 0.012), 0.9), (255, 70, 50)), teinte(bord, (255, 232, 214)))


# --- Eclipse, le long du trajet : croissant très allongé, corps noir, tranchant rouge vif, qui s'use depuis la queue.
def croissant(k):
    t0 = k / 15
    corps, tranchant, meches = masque(), masque(), masque()
    pose, use = lisse(-0.1, 0.25, t0), lisse(0.35, 1.05, t0)
    trou = bruit1("croissant")
    n = 120
    pts, lar, fo, arete = [], [], [], []
    for i in range(n + 1):
        s = i / n  # 0 en tête, 1 en queue
        a = math.pi * s
        vis = lisse(0, 0.1, pose * 1.1 - s) * lisse(0, 0.16, 1.12 - s - 0.95 * use * (0.7 + 0.5 * trou(s * 9)))
        e = math.sin(a) ** 0.85 * vis
        pts.append((-0.1 + 0.3 * math.sin(a), 0.9 - 1.8 * s))
        lar.append(0.085 * e * (1 - 0.5 * use))
        fo.append(vis)
        arete.append((pts[-1][0] + 0.085 * e * (1 - 0.5 * use), pts[-1][1]))
    ruban(corps, pts, lar, fo)
    ruban(tranchant, arete, [0.017 * f * math.sin(math.pi * i / n) ** 0.6 for i, f in enumerate(fo)], fo)
    for f in range(9):  # mèches déchirées à l'intérieur du croissant
        g = random.Random(f"meche{f}")
        s0, l, ec = g.uniform(0.15, 0.55), g.uniform(0.2, 0.42), g.uniform(0.09, 0.26)
        m = [(-0.1 + 0.3 * math.sin(math.pi * (s0 + l * j / 20)) - ec * (0.5 + 0.7 * j / 20), 0.9 - 1.8 * (s0 + l * j / 20)) for j in range(21)]
        v = lisse(0, 0.2, pose - s0 + 0.1) * lisse(0, 0.25, g.uniform(0.6, 1.1) - t0)
        ruban(meches if f % 3 else tranchant, m, [g.uniform(0.006, 0.016) * v * math.sin(math.pi * j / 20) for j in range(21)], [v] * 21)
    noir = ImageChops.lighter(corps, meches)
    return pile(teinte(fois(flou(ImageChops.lighter(noir, tranchant), 0.028), 0.95), (190, 8, 24)), teinte(noir, (10, 2, 8)), teinte(fois(flou(tranchant, 0.008), 1), (232, 22, 30)), teinte(fois(tranchant, 0.95), (255, 92, 60)))


DESSINS = {"VentSpirale1": (vent_spirale, 4, 2048), "FissureSol1": (fissure, 1, 512), "OndeChoc1": (onde, 4, 1024), "CristalBrise1": (cristal, 4, 2048),
           "FoudreDieu1": (foudre, 4, 2048), "EclipseSoleil1": (eclipse, 4, 1024), "Croissant1": (croissant, 4, 1024)}


def dessiner(nom):
    f, grille, taille = DESSINS[nom]
    planche = Image.new("RGBA", (grille * C, grille * C))
    for k in range(grille * grille):
        case = f(k).resize((C, C), Image.LANCZOS)
        a = case.getchannel("A")
        bord = max(a.crop(z).getextrema()[1] for z in ((0, 0, C, 2), (0, C - 2, C, C), (0, 0, 2, C), (C - 2, 0, C, C)))
        if bord > 12:
            print(f"ATTENTION {nom} case {k} : le dessin touche le bord ({bord})")
        planche.paste(case, (k % grille * C, k // grille * C))
    planche.resize((taille, taille), Image.LANCZOS).save(f"{ICI}/{nom}.png", optimize=True)
    return nom


if __name__ == "__main__":
    with ProcessPoolExecutor() as p:
        for nom in p.map(dessiner, sys.argv[1:] or DESSINS):
            print(nom)
