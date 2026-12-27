"""Dessins des traînées de dash (#160), en plus de l'encre (encre.py) et des images des auras.
Planches 4 x 4 jouées une fois ; « le haut » = l'avant du dash pour ce qui se couche le long du trajet.
  VentSpirale1   Wind Rush     tire-bouchon de vent, blanc à teinter
  FissureSol1    Hero Landing  sol fissuré vu de dessus (une seule case)
  OndeChoc1      les ondes au sol, anneau qui se déchire, blanc à teinter
  CristalBrise1  Ice Breaker   couronne de cristaux qui jaillit puis se brise, en couleurs
  FoudreDieu1    Thunder God   grand éclair qui frappe, tremble, puis se casse, blanc à teinter
  AnneauFeu1     Eclipse       anneau de feu qui entoure le joueur, en couleurs
  AnneauDroit1   Eclipse       anneau très fin que le joueur traverse, moitié droite, en couleurs (AnneauGauche1 : l'autre moitié)
  RubanSoleil1   Eclipse       ruban debout qui file à travers les anneaux, dégradé du soleil à la nuit (bande 256 x 1024)
  SceauEclipse1  Eclipse       sceau gravé au sol (une seule case), en couleurs
Usage : python art/trainees/dessins.py [nom ...]   (PIL seulement ; un processus par image)"""
import math
import os
import random
import sys
from concurrent.futures import ProcessPoolExecutor
from functools import partial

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


# --- Eclipse, à l'arrivée : anneau de feu autour du joueur, qui prend la place de la lune. Il se trace depuis le « diamant »,
# la couronne s'ouvre, puis l'anneau se referme sur le diamant. Presque vide au milieu : on doit voir les balles à travers.
DIAMANT = 0.93  # angle du point le plus vif


def ecart(a):
    """0 au diamant, 1 à l'opposé"""
    return abs((a - DIAMANT + math.pi) % TAU - math.pi) / math.pi


def anneau_feu(k):
    t0, R = k / 15, 0.47
    trace, fin = lisse(-0.16, 0.2, t0), lisse(0.5, 0.97, t0)
    vu = lambda e: lisse(0, 0.12, trace * 1.15 - e) * lisse(0, 0.16, 1.16 - 1.16 * fin - e)
    noirs, rouges, vifs = masque(), masque(), masque()
    for i in range(150):
        g = random.Random(f"feu{i}")
        a0 = (i + g.uniform(-0.6, 0.6)) * TAU / 150 + 0.3 * t0
        e = ecart(a0)
        v = vu(min(1, e + 0.1 * g.random()))
        if v < 0.03:
            continue
        pousse = lisse(0, 0.3, t0 - 0.1 * e + 0.06)
        aile = 0.42 + 0.95 * abs(math.cos(a0 - DIAMANT - 0.75)) ** 3  # deux longues ailes opposées, comme une vraie couronne
        noir = i % 3 == 0
        long = (0.05 + 0.4 * g.random() ** 2.6) * aile * (0.25 + 0.75 * pousse) * (0.88 + 0.16 * math.sin(9 * t0 + g.uniform(0, TAU))) * (1.18 if noir else 1)
        r0 = R - 0.012 + 0.16 * fin * g.random()
        long = min(long, 0.95 - r0)
        courbe, n = g.uniform(0.12, 0.42), 14
        pts = [((r0 + long * j / n) * math.cos(a0 + courbe * (j / n) ** 1.7), (r0 + long * j / n) * math.sin(a0 + courbe * (j / n) ** 1.7)) for j in range(n + 1)]
        w = g.uniform(0.01, 0.026) * (0.4 + 0.6 * v) * (1.25 if noir else 1)
        ruban(noirs if noir else rouges, pts, [w * (1 - j / n) ** 0.75 for j in range(n + 1)], [v] * (n + 1))
        if not noir:
            ruban(vifs, pts[:8], [0.45 * w * (1 - j / 7) for j in range(8)], [v] * 8)
    fil, orbite = masque(), masque()
    tour = [j * TAU / 240 for j in range(241)]
    ruban(fil, [(R * math.cos(a), R * math.sin(a)) for a in tour], [(0.0055 + 0.017 * (1 - ecart(a)) ** 3) * vu(ecart(a)) for a in tour], [vu(ecart(a)) for a in tour])
    ruban(orbite, [((R - 0.05) * math.cos(a), (R - 0.05) * math.sin(a)) for a in tour], [0.0028] * 241, [0.8 * vu(ecart(a)) for a in tour])
    voile = masque()
    r = R * S / 2
    ImageDraw.Draw(voile).ellipse([S / 2 - r, S / 2 - r, S / 2 + r, S / 2 + r], fill=int(82 * lisse(0, 0.12, t0) * lisse(0.75, 0.35, t0)))
    eclat = masque()
    x, y = R * math.cos(DIAMANT), R * math.sin(DIAMANT)
    force = max(lisse(0.45, 0.1, t0), 0.45, lisse(0.7, 0.88, t0)) * lisse(1.04, 0.92, t0)
    for a, l in ((DIAMANT, 0.42), (DIAMANT + math.pi / 2, 0.3), (DIAMANT + math.pi / 4, 0.13), (DIAMANT - math.pi / 4, 0.13)):
        l = min(l * force, 0.44)
        ruban(eclat, [(x + l * u / 10 * math.cos(a), y + l * u / 10 * math.sin(a)) for u in range(-10, 11)], [0.017 * force * (1 - abs(u) / 10) ** 1.5 for u in range(-10, 11)], [1] * 21)
    feu = ImageChops.lighter(rouges, fil)
    return pile(teinte(voile, (8, 0, 6)), teinte(fois(flou(feu, 0.045), 0.75), (150, 6, 18)), teinte(noirs, (8, 1, 6)), teinte(rouges, (214, 14, 26)), teinte(vifs, (255, 116, 66)),
                teinte(orbite, (255, 70, 50)), teinte(fois(flou(ImageChops.lighter(fil, eclat), 0.014), 1), (255, 70, 46)), teinte(ImageChops.lighter(fil, eclat), (255, 238, 222)))


# --- Eclipse, le long du trajet : anneau très fin que le joueur traverse, plus vif d'un côté (croissant de soleil). Vide au milieu.
def anneau_fin(k):
    t0, R = k / 15, 0.78
    trace, fin = lisse(-0.2, 0.12, t0), lisse(0.35, 1.0, t0)
    vu = lambda e: lisse(0, 0.15, trace * 1.2 - e) * lisse(0, 0.2, 1.2 - 1.2 * fin - e)
    fil, croissant_, rouges = masque(), masque(), masque()
    tour = [j * TAU / 240 for j in range(241)]
    ruban(fil, [(R * math.cos(a), R * math.sin(a)) for a in tour], [0.011 * vu(ecart(a)) for a in tour], [vu(ecart(a)) for a in tour])
    epais = lambda a: 0.05 * math.cos(min(1, 1.7 * ecart(a)) * math.pi / 2) ** 1.5 * vu(ecart(a)) * (1 - 0.75 * fin)
    ruban(croissant_, [((R - epais(a)) * math.cos(a), (R - epais(a)) * math.sin(a)) for a in tour], [epais(a) for a in tour], [min(1, epais(a) * 200) for a in tour])
    for i in range(70):
        g = random.Random(f"fin{i}")
        a0 = (i + g.uniform(-0.6, 0.6)) * TAU / 70 + 0.25 * t0
        v = vu(min(1, ecart(a0) + 0.1 * g.random()))
        if v < 0.03:
            continue
        long, courbe = min(0.03 + 0.17 * g.random() ** 2.2, 0.95 - R) * (0.5 + 0.5 * lisse(0, 0.4, t0)), g.uniform(0.08, 0.22)
        pts = [((R + long * j / 10) * math.cos(a0 + courbe * (j / 10) ** 1.7), (R + long * j / 10) * math.sin(a0 + courbe * (j / 10) ** 1.7)) for j in range(11)]
        ruban(rouges, pts, [g.uniform(0.012, 0.024) * v * (1 - j / 10) ** 0.75 for j in range(11)], [v] * 11)
    vif = ImageChops.lighter(fil, croissant_)
    return pile(teinte(fois(flou(ImageChops.lighter(vif, rouges), 0.035), 0.9), (170, 8, 20)), teinte(rouges, (220, 18, 28)), teinte(fois(flou(vif, 0.012), 1), (255, 60, 42)),
                teinte(fil, (255, 128, 92)), teinte(croissant_, (255, 232, 214)))


# En deux moitiés posées de chaque côté du trajet : la plus proche de la caméra passe devant le ruban, l'autre derrière. Le quart de
# tour et l'agrandissement sont dans le dessin (Roblox tournerait chaque moitié sur elle-même). Le centre de l'anneau est à -0,5 ou +0,5.
def demi_anneau(k, cote):
    t0 = k / 15
    im = anneau_fin(k).rotate(115 * t0, Image.BICUBIC).transpose(Image.FLIP_LEFT_RIGHT)
    n = round(S * (0.72 + 0.28 * t0))
    im, case = im.resize((n, n), Image.LANCZOS), Image.new("RGBA", (S, S))
    centre = S // 2 - cote * S // 4
    case.paste(im, (centre - n // 2, (S - n) // 2))
    garde = Image.new("L", (S, S), 0)
    ImageDraw.Draw(garde).rectangle([centre - 6, 0, S, S] if cote > 0 else [0, 0, centre + 6, S], fill=255)  # 6 : pas de couture entre les deux
    case.putalpha(ImageChops.multiply(case.getchannel("A"), garde))
    return case


# --- Eclipse, le long du trajet : ruban debout (12 studs sur 2) qui passe dans les anneaux, du soleil côté joueur à la nuit côté départ.
# Vu de dos il est sur la tranche, donc invisible. Son milieu est un peu bas : les anneaux sont centrés à -0,4.
def ruban_soleil():
    W, H, M = 4096, 1024, 1024 * 0.68
    nuit, soie, clairs, sombres, etoiles = (Image.new("L", (W, H), 0) for _ in range(5))
    onde_, haut, bas = bruit1("onde"), bruit1("rhaut"), bruit1("rbas")
    milieu = lambda x: M + H * 0.05 * (onde_(x * 5) - 0.5) + H * 0.035 * math.sin(x * 11)
    demi = lambda x, b: H * 0.2 * lisse(0, 0.55, x) * (1 - 0.35 * lisse(0.6, 1, x)) * (1 + (0.4 * b(x * 14) - 0.2) * (1 - lisse(0.68, 0.85, x)))

    def langue(im, x0, dy, long, large, v=255, monte=0):
        """mèche qui suit le ruban vers l'arrière (long < 0 : vers l'avant)"""
        pts = [(x0 - long * u / 24) for u in range(25)]
        ys = [milieu(x) + dy * (demi(min(1, max(0, x)), haut) / max(1, demi(min(1, x0), haut))) ** 0.7 + monte * (u / 24) ** 1.6 for u, x in enumerate(pts)]
        ep = [large * math.sin(math.pi * (0.22 + 0.78 * u / 24)) for u in range(25)]
        ImageDraw.Draw(im).polygon([(x * W, y - e) for x, y, e in zip(pts, ys, ep)] + [(x * W, y + e) for x, y, e in reversed(list(zip(pts, ys, ep)))], fill=v)
    xs = [j / 500 for j in range(501) if 0.04 < j / 500 < 0.88]
    for im, g_ in ((nuit, 1.16), (soie, 1)):
        ImageDraw.Draw(im).polygon([(x * W, milieu(x) - g_ * demi(x, haut)) for x in xs] + [(x * W, milieu(x) + g_ * demi(x, bas)) for x in reversed(xs)], fill=255)
    for i in range(46):  # bords qui s'effilochent vers l'arrière, noirs puis de soie
        g = random.Random(f"ruban{i}")
        x, cote = 0.1 + 0.8 * (i // 2 + g.random()) / 23, 1 if i % 2 else -1
        dy, long, monte = cote * demi(x, bas if cote > 0 else haut) * g.uniform(0.75, 0.95), min(g.uniform(0.07, 0.2), x - 0.03), cote * H * g.uniform(0.02, 0.1)
        langue(nuit, x + 0.004, dy, long, H * g.uniform(0.02, 0.034), 255, monte)
        if i % 3:
            langue(soie, x, dy * 0.95, long * 0.85, H * g.uniform(0.01, 0.02), 255, monte * 0.85)
    for i in range(11):  # pointes vers le joueur
        g, y = random.Random(f"rtete{i}"), (i - 5) / 5
        long = -(0.125 - 0.05 * abs(y)) * (1 if i % 2 == 0 else 0.6) * g.uniform(0.8, 1)
        langue(nuit, 0.865, H * 0.13 * y, long, H * 0.028)
        langue(soie, 0.86, H * 0.125 * y, long * 0.9, H * 0.02)
    for i in range(44):  # mèches de soie, claires et sombres
        g = random.Random(f"meche{i}")
        x = g.uniform(0.3, 0.97)
        langue(clairs if i % 5 < 3 else sombres, x, demi(min(x, 0.88), haut) * g.uniform(-0.85, 0.85), min(g.uniform(0.12, 0.42), x - 0.04), H * g.uniform(0.003, 0.011), g.randint(120, 255))
    for i in range(60):  # étoiles, côté nuit
        g = random.Random(f"retoile{i}")
        x, r = 0.06 + 0.5 * g.random() ** 1.3, 4 + 10 * g.random() ** 4
        cx, cy = x * W, milieu(x) + demi(x, haut) * g.uniform(-0.75, 0.75)
        p = ImageDraw.Draw(etoiles)
        p.ellipse([cx - r * 0.7, cy - r, cx + r * 0.7, cy + r], fill=g.randint(150, 255))
        if r > 7:
            p.polygon([(cx - r * 3.4, cy), (cx, cy - 1.8), (cx + r * 3.4, cy), (cx, cy + 1.8)], fill=230)
            p.polygon([(cx, cy - r * 5), (cx - 1.4, cy), (cx, cy + r * 5), (cx + 1.4, cy)], fill=230)
    clairs, sombres, etoiles = (ImageChops.multiply(m, soie) for m in (clairs, sombres, etoiles))
    # du départ (nuit) au joueur (soleil)
    teintes = ((0, (30, 10, 74)), (0.2, (74, 14, 128)), (0.4, (176, 14, 92)), (0.58, (242, 26, 32)), (0.76, (255, 122, 26)), (0.9, (255, 206, 92)), (1, (255, 246, 216)))

    def couleur(x):
        for (a, u), (b, v) in zip(teintes, teintes[1:]):
            if x <= b:
                q = (x - a) / (b - a)
                return tuple(round(m * (1 - q) + n * q) for m, n in zip(u, v))
    grad = Image.new("RGB", (512, 1))
    grad.putdata([couleur(i / 511) for i in range(512)])
    grad = grad.resize((W, H))
    c = lambda alpha, rgb: (lambda im: (im.putalpha(alpha), im)[1])(rgb.convert("RGBA") if isinstance(rgb, Image.Image) else Image.new("RGBA", (W, H), rgb + (0,)))
    vif = Image.blend(grad, Image.new("RGB", (W, H), (255, 240, 226)), 0.55)
    lueur = nuit.filter(ImageFilter.GaussianBlur(26))
    return pile(c(fois(lueur, 0.8), grad), c(nuit, (9, 1, 16)), c(soie, grad), c(fois(sombres, 0.5), (40, 0, 30)), c(clairs, vif), c(etoiles, (255, 232, 226)))


# --- Eclipse, à l'arrivée, au sol : sceau gravé très fin (graduations, huit phases, rayons), sur un fond d'ombre.
def sceau(_):
    trait, plein, fond = masque(), masque(), masque()
    cercle = lambda r, w, im=trait: ruban(im, [(r * math.cos(j * TAU / 360), r * math.sin(j * TAU / 360)) for j in range(361)], [w] * 361, [1] * 361)
    rayon = lambda a, r1, r2, w1, w2, im=trait: ruban(im, [(r * math.cos(a), r * math.sin(a)) for r in (r1, (r1 + r2) / 2, r2)], [w1, (w1 + w2) / 2, w2], [1] * 3)
    for r, w in ((0.93, 0.0085), (0.9, 0.0035), (0.845, 0.0035), (0.62, 0.0065), (0.597, 0.003), (0.36, 0.0055), (0.34, 0.0025)):
        cercle(r, w)
    for i in range(120):
        rayon(i * TAU / 120, 0.9, 0.868 if i % 5 else 0.848, 0.0028, 0.0028)
    for i in range(48):  # couronne : longues pointes et courtes en alternance
        long = (0.225, 0.07, 0.13, 0.07)[i % 4]
        a, w = i * TAU / 48, 0.009 if i % 4 == 0 else 0.006
        rayon(a, 0.372, 0.372 + 0.2 * long, 0, w, plein)
        rayon(a, 0.372 + 0.2 * long, 0.372 + long, w, 0, plein)
    for i in range(8):  # les phases, de la lune neuve à l'éclipse totale puis retour
        a = i * TAU / 8 + TAU / 16
        x, y, q = 0.735 * math.cos(a), 0.735 * math.sin(a), 0.068
        ruban(trait, [(x + (q + 0.017) * math.cos(j * TAU / 60), y + (q + 0.017) * math.sin(j * TAU / 60)) for j in range(61)], [0.0028] * 61, [1] * 61)
        rond = lambda im, cx, cy, v: ImageDraw.Draw(im).ellipse([*px((cx - q, cy + q)), *px((cx + q, cy - q))], fill=v)
        lune = masque()
        rond(lune, x, y, 255)
        glisse = (0.3, 0.7, 1.15, 1.6, 9, -1.6, -1.15, -0.7)[i] * q
        rond(lune, x + glisse * math.cos(a + math.pi / 2), y + glisse * math.sin(a + math.pi / 2), 0)
        plein = ImageChops.lighter(plein, lune)
        for c in (-1, 1):  # petit losange entre deux phases
            m = a + TAU / 16
            rayon(m, 0.735, 0.735 + c * 0.05, 0.011, 0, plein)
        ruban(trait, [(0.735 * math.cos(a + 0.155 + 0.17 * j / 8), 0.735 * math.sin(a + 0.155 + 0.17 * j / 8)) for j in range(9)], [0.0022] * 9, [1] * 9)
        ruban(trait, [(0.735 * math.cos(a + 0.46 + 0.17 * j / 8), 0.735 * math.sin(a + 0.46 + 0.17 * j / 8)) for j in range(9)], [0.0022] * 9, [1] * 9)
    r = 0.93 * S / 2
    ImageDraw.Draw(fond).ellipse([S / 2 - r, S / 2 - r, S / 2 + r, S / 2 + r], fill=175)
    ImageDraw.Draw(fond).ellipse([S / 2 - 0.34 * S / 2, S / 2 - 0.34 * S / 2, S / 2 + 0.34 * S / 2, S / 2 + 0.34 * S / 2], fill=60)
    tout = ImageChops.lighter(trait, plein)
    return pile(teinte(flou(fond, 0.012), (10, 0, 6)), teinte(fois(flou(tout, 0.012), 1.4), (214, 14, 26)), teinte(tout, (255, 92, 66)), teinte(fois(plein, 0.75), (255, 226, 204)))


DESSINS = {"VentSpirale1": (vent_spirale, 4, 2048), "FissureSol1": (fissure, 1, 512), "OndeChoc1": (onde, 4, 1024), "CristalBrise1": (cristal, 4, 2048),
           "FoudreDieu1": (foudre, 4, 2048), "AnneauFeu1": (anneau_feu, 4, 2048), "AnneauDroit1": (partial(demi_anneau, cote=1), 4, 1024), "AnneauGauche1": (partial(demi_anneau, cote=-1), 4, 1024), "SceauEclipse1": (sceau, 1, 1024)}

BANDES = {"RubanSoleil1": ruban_soleil}


def dessiner(nom):
    global C, S
    if nom in BANDES:
        # un Trail étire l'image de haut (joueur) en bas (départ) ; bord vide, sinon le noir du haut bave sur la queue
        bande = Image.new("RGBA", (256, 1024), (7, 1, 12, 0))
        bande.paste(BANDES[nom]().resize((1016, 256), Image.LANCZOS).transpose(Image.ROTATE_90), (0, 4))
        bande.save(f"{ICI}/{nom}.png", optimize=True)
        return nom
    f, grille, taille = DESSINS[nom]
    C = max(512, taille // grille)
    S = 2 * C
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
        for nom in p.map(dessiner, sys.argv[1:] or [*DESSINS, *BANDES]):
            print(nom)
