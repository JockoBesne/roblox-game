# Images de l'effet Tempête d'aura (Controllers/AuraStormFx), dans la même main que les trois autres légendaires : or en
# dégradé, coeur ivoire, fin liseré brun. La toile et le trait viennent de phenix.py (tout ce qui est écrit avant l'aile).
#   blender -b --factory-startup --python .claude/skills/roblox-vfx-animation/scripts/blender_job.py -- \
#     art/cartes-bonus/effets/tempete.py art/cartes-bonus/effets/tempete
# aura : 16 images de 256 (4 x 4), la flamme électrique autour du joueur, en boucle.
# cercle et sol : un QUART de disque (centre en haut à gauche), posé quatre fois : deux fois plus net pour la même taille.
#   cercle : le bord de l'aura ; sol : les éclairs et le vent qui tournent à l'intérieur.
# eclair1 et eclair2 : de l'aura à une balle, d'un bout à l'autre. choc : 16 images de 256 (4 x 4), la balle foudroyée :
#   l'électricité court dessus (0 à 5), éclat (6), les morceaux partent (7 à 15). La balle fait 0,3 de la case.
import os
from concurrent.futures import ThreadPoolExecutor

import numpy as np

with open(os.path.join("art", "cartes-bonus", "effets", "phenix.py"), encoding="utf-8") as f:
    exec(f.read().split("def aile(")[0])
OMBRE = (58, 28, 8)
OR = [(0.0, (255, 252, 226)), (0.25, (255, 232, 134)), (0.55, (255, 190, 52)), (0.85, (240, 138, 24)), (1.0, (196, 88, 12))]
IVOIRE = np.array((255, 251, 224), np.float32)
degrade.__defaults__ = (OR,)
TOUT = (slice(None), slice(None))


def brise(a, b, hasard, plis=4, force=0.2):  # la foudre : chaque morceau se casse en deux, encore et encore
    pts = [np.array(a, float), np.array(b, float)]
    for _ in range(plis):
        neuf = [pts[0]]
        for p, q in zip(pts[:-1], pts[1:]):
            d = q - p
            ecart = hasard.choice([-1, 1]) * hasard.uniform(0.35, 1.0) * force
            neuf += [p + d * hasard.uniform(0.35, 0.65) + np.array([-d[1], d[0]]) * ecart, q]
        pts = neuf
    return np.array(pts)


def branches(chemin, hasard, combien, longueur, force=0.24):  # des bras qui partent dans le sens de l'éclair
    out = []
    n = len(chemin)
    for i in np.linspace(0.12, 0.8, combien) * (n - 1) if combien else ():
        i = int(np.clip(i + hasard.integers(-1, 2), 1, n - 2))
        d = chemin[min(i + 2, n - 1)] - chemin[i - 1]
        a = np.arctan2(d[1], d[0]) + hasard.choice([-1, 1]) * hasard.uniform(0.45, 0.9)
        lon = longueur * hasard.uniform(0.6, 1.15)
        out.append(brise(chemin[i], chemin[i] + lon * np.array([np.cos(a), np.sin(a)]), hasard, 3, force))
    return out


def foudre(c, tronc, bras, gros, lisere, fin=0.3, force=1.0, halo=0.0, naissance=0.0):
    # naissance : part du chemin où il s'épaissit, à partir d'une pointe.
    # Tronc et bras fondus en une seule forme (un seul liseré), de l'or au bord à l'ivoire au coeur.
    tout = np.concatenate([tronc, *bras])
    z = c.zone(tout, gros + lisere + 3 * halo)
    x, y = c.x[z], c.y[z]
    champ, _, _ = trait(x, y, tronc, lambda s: gros * (1 - (1 - fin) * s) * (np.clip(0.12 + s / naissance, 0, 1) if naissance else 1))
    for b in bras:
        champ = np.maximum(champ, trait(x, y, b, lambda s: gros * 0.55 * (1 - 0.85 * s))[0])
    if halo:
        c.poser(z, np.ones_like(champ), np.array((255, 160, 36), np.float32), 0.55 * force * np.exp(-((np.minimum(champ, 0) / halo) ** 2)))
    c.poser(z, champ + lisere, np.array(OMBRE, np.float32), 0.92 * force)
    c.poser(z, champ, degrade(np.clip(0.8 - 1.1 * np.clip(champ / gros, 0, 1), 0, 1)), force)
    c.poser(z, champ - gros * 0.42, IVOIRE, force)


def aura(t):  # une seule grande flamme : elle se nourrit de langues qui montent le long du corps ; l'intérieur est vide
    c = Toile(256, 256, 0.05, lambda x, y: souffle(x, y, t, 0.1, 130))
    x, y = c.x, c.y
    demi = lambda v: 0.5 * np.sqrt(np.clip((v + 0.93) / 0.4, 0, 1)) * np.clip((0.5 - v) / 0.8, 0, 1) ** 0.6
    champs = [(demi(y) - np.abs(x)) * 0.75 - 0.03]
    r = np.random.default_rng(12)
    n = 8
    for cote in (-1, 1):
        for i in range(n):
            q = (t + (i + (0.5 if cote > 0 else 0)) / n) % 1  # sa vie : elle naît aux pieds, meurt au-dessus de la tête
            v = -0.8 + 1.12 * q
            vie = np.sin(np.pi * q**0.85) ** 0.55
            lon, gros = r.uniform(0.62, 0.92) * vie * (0.75 + 0.35 * q), r.uniform(0.11, 0.15) * vie
            if lon < 0.1:
                continue
            px, sort = cote * demi(v) * 0.8, cote * 0.34 * (1 - 0.95 * q)
            lon = min(lon, 0.94 - v)
            pts = [(px, v), (px + sort * 0.75, v + 0.3 * lon), (px + sort, v + 0.62 * lon), (px + 0.72 * sort - cote * 0.05, v + lon)]
            large = lambda s, g=gros: g * np.sin(np.pi * (0.22 + 0.78 * s)) ** 0.9 * (1 - 0.35 * s) + 0.004 * (1 - s)
            champs.append(trait(x, y, courbe(pts, 16), large)[0])
    for i in range(7):  # et celles du sommet, au-dessus de la tête
        q = (t + i / 7) % 1
        vie = np.sin(np.pi * q**0.8) ** 0.6
        px, lon, gros = 0.3 * np.sin(2.4 * i + 0.5), r.uniform(0.6, 0.85) * vie, r.uniform(0.09, 0.13) * vie
        if lon < 0.1:
            continue
        v = 0.05 + 0.3 * q - 0.35 * abs(px)
        lon = min(lon, 0.95 - v)
        pts = [(px, v), (px * 1.15 + 0.05 * np.sin(i), v + 0.35 * lon), (px * 0.9 - 0.05 * np.sin(i), v + 0.7 * lon), (px * 0.55, v + lon)]
        champs.append(trait(x, y, courbe(pts, 16), lambda s, g=gros: g * np.sin(np.pi * (0.25 + 0.75 * s)) ** 0.9 + 0.003 * (1 - s))[0])
    k = 0.014
    haut = np.max(champs, 0)
    champ = haut + k * np.log(sum(np.exp((f - haut) / k) for f in champs)) - 0.006
    c.poser(TOUT, champ + 0.013, np.array(OMBRE, np.float32), 0.92)
    fond = np.clip(champ / 0.1, 0, 1)
    dedans = np.hypot(x / 0.44, (y + 0.36) / 0.66)  # autour du corps : on voit le joueur
    vide = np.clip((1.1 - dedans) / 0.45, 0, 1)
    c.a *= 1 - np.clip(champ / 0.02, 0, 1)  # pas de brun derrière la partie transparente
    grain = 0.35 * (bruit(x, y, 2.4, 110, t, 3) - 0.5)
    c.poser(TOUT, champ, degrade(np.clip(0.98 - 0.85 * fond + grain - 0.25 * vide, 0, 1)), 1 - vide * (2 - vide))
    e = np.random.default_rng(40 + int(round(t * 16)))
    for _ in range(3):  # l'électricité court sur la flamme, ailleurs à chaque image
        a = e.uniform(-0.6, np.pi + 0.6)
        p = np.array([0.5 * np.cos(a), -0.3 + 0.6 * np.sin(a)])
        b = a + e.choice([-1, 1]) * e.uniform(0.5, 0.9)
        l = brise(p, (0.66 * np.cos(b), -0.28 + 0.74 * np.sin(b)), e, 3, 0.26)
        foudre(c, l, branches(l, e, 1, 0.2), 0.022, 0.012)
    return c.rendu()


def quart(dessin):  # un quart de disque ; ce qui dépasse d'un quart revient dans le suivant
    c = Toile(1024, 1024)
    c.x, c.y = (c.x + 1) / 2, (1 - c.y) / 2  # le centre du disque : le coin en haut à gauche
    c.px /= 2
    c.zone = lambda points, marge: TOUT if len(points) == 0 else cadre(c, points, marge)
    dessin(c)
    return c.rendu()


def cadre(c, points, marge):
    marge += 0.01
    (x0, y0), (x1, y1) = np.min(points, 0) - marge, np.max(points, 0) + marge
    n = c.x.shape[0]
    i = lambda v: int(np.clip(v * n, 0, n))
    return slice(i(y0), i(y1) + 1), slice(i(x0), i(x1) + 1)


def tours(chemin):  # la forme et ses deux voisines, un quart de tour plus loin
    for q in (-1, 0, 1):
        co, si = np.cos(q * np.pi / 2), np.sin(q * np.pi / 2)
        yield chemin @ np.array([[co, si], [-si, co]])


def polaire(r, a):
    return np.stack([r * np.cos(a), r * np.sin(a)], -1)


def cercle():  # le bord de l'aura : un cordon de foudre tressé sur un anneau d'or, des éclairs vers l'extérieur
    def dessin(c):
        e = np.random.default_rng(3)
        rr = np.hypot(c.x, c.y)
        c.poser(TOUT, np.ones_like(rr), degrade(np.clip(0.95 - 2.2 * (rr - 0.5), 0.3, 1)), 0.62 * np.clip((rr - 0.5) / 0.26, 0, 1) ** 2.6 * (rr < 0.765))
        n = 7
        for i in range(n):
            a = np.pi / 2 * (i + e.uniform(-0.25, 0.25)) / n
            lon = e.uniform(0.15, 0.22) if i % 2 else e.uniform(0.07, 0.11)
            l = brise((0.0, 0.0), (lon, lon * e.uniform(-0.6, 0.6)), e, 3, 0.2)
            bras = branches(l, e, 2 if i % 2 else 1, 0.07)
            pose = lambda p: polaire(0.765 + p[:, 0], a + p[:, 1] / 0.8)
            for formes in zip(*(tours(pose(p)) for p in (l, *bras))):
                foudre(c, formes[0], list(formes[1:]), 0.0085 if i % 2 else 0.0065, 0.0035)
        c.poser(TOUT, 0.0165 - np.abs(rr - 0.765), np.array(OMBRE, np.float32), 0.92)
        c.poser(TOUT, 0.0125 - np.abs(rr - 0.765), degrade(np.clip(np.abs(rr - 0.765) / 0.0125, 0, 1) * 0.9))
        for graine, m in ((5, 5), (6, 7)):  # deux fils de foudre qui se croisent sur l'anneau
            f = np.random.default_rng(graine)
            angles = (np.arange(m) + f.uniform(-0.25, 0.25, m)) / m
            noeuds = np.stack([angles, f.uniform(-0.02, 0.02, m)], 1)
            noeuds = np.concatenate([noeuds, noeuds[:1] + [1, 0]])
            fil = []
            for p, q in zip(noeuds[:-1], noeuds[1:]):
                fil += list(brise(p * [1.2, 1], q * [1.2, 1], f, 3, 0.2)[:-1] / [1.2, 1])
            fil = np.array(fil)
            tout = np.concatenate([polaire(0.765 + fil[:, 1], (fil[:, 0] + q) * np.pi / 2) for q in (-1, 0, 1)])
            foudre(c, tout, [], 0.0075 if m == 5 else 0.005, 0.0035, fin=1.0)
        c.poser(TOUT, 0.0034 - np.abs(rr - 0.7), np.array((255, 206, 76), np.float32), 0.9)

    return quart(dessin)


def sol():  # à l'intérieur : la foudre court au sol en spirale, portée par trois coups de vent
    def dessin(c):
        e = np.random.default_rng(17)
        r, a = np.hypot(c.x, c.y), np.arctan2(c.y, c.x)
        vrille = lambda rayon: 1.05 * np.log(np.maximum(rayon, 0.02) / 0.75)
        for place, r0, r1, gros, force in ((0.2, 0.16, 1.0, 0.17, 0.85), (0.95, 0.3, 0.95, 0.1, 0.7), (0.62, 0.45, 1.0, 0.05, 0.8)):
            s = np.clip((r - r0) / (r1 - r0), 0, 1)
            tour = (a - vrille(r) - place + np.pi / 4) % (np.pi / 2) - np.pi / 4
            d = tour * r / 1.45  # écart au bord du coup de vent : net d'un côté, il s'éteint de l'autre
            large = gros * np.sin(np.pi * s**0.75)
            flou = np.clip(1 - d / np.maximum(large, 1e-4), 0, 1) ** 1.6 * (d > 0) * np.sin(np.pi * s) ** 1.1
            c.poser(TOUT, np.where(large > 0.004, d, -1), degrade(np.clip(0.5 + 1.2 * d / np.maximum(large, 1e-4), 0, 1)), force * flou)
        for i, (place, r1) in enumerate(((0.12, 0.97), (0.55, 0.8), (0.98, 0.93), (1.33, 0.7))):
            u = np.linspace(0, 1, 9)
            rayons = 0.1 + (r1 - 0.1) * u
            base = np.stack([rayons, np.zeros(9)], 1)
            rayons[0] = 0.06
            base[1:-1] += e.uniform(-0.022, 0.022, (7, 2))
            fil = [base[0]]
            for p, q in zip(base[:-1], base[1:]):
                fil += list(brise(p, q, e, 2, 0.22)[1:])
            fil = np.array(fil)
            pose = lambda p: polaire(p[:, 0], place + vrille(p[:, 0]) - vrille(np.array([0.5]))[0] + p[:, 1] / np.maximum(p[:, 0], 0.12))
            bras = branches(fil, e, 4, 0.16)
            for formes in zip(*(tours(pose(p)) for p in (fil, *bras))):
                foudre(c, formes[0], list(formes[1:]), 0.0085 if i % 2 == 0 else 0.0065, 0.0035, fin=0.35, naissance=0.35)

    return quart(dessin)


def eclair(graine):  # 256 x 1024, un éclair entier : il part du haut et touche la balle en bas, pile au milieu
    c = Toile(256, 1024)
    e = np.random.default_rng(graine)
    noeuds = np.stack([np.r_[0, e.uniform(0.12, 0.3, 5) * np.where(np.arange(5) % 2, 1, -1) * e.choice([-1, 1]), 0], np.linspace(4, -4, 7)], 1)
    noeuds[1:-1, 1] += e.uniform(-0.3, 0.3, 5)
    ligne = [noeuds[0]]
    for p, q in zip(noeuds[:-1], noeuds[1:]):
        ligne += list(brise(p, q, e, 3, 0.17)[1:])
    ligne = np.array(ligne)
    foudre(c, ligne, [np.clip(b, (-0.93, -3.9), (0.93, 3.9)) for b in branches(ligne, e, 8, 0.75)], 0.085, 0.032, fin=0.7, halo=0.16)
    return c.rendu()


def etoile(c, angle, r0, r1, pointes, creux, couleur_bord=True):  # éclat à longues pointes
    r, a = np.hypot(c.x, c.y), np.arctan2(c.y, c.x) - angle
    pli = np.abs(((a * pointes / (2 * np.pi)) % 1) - 0.5) * 2
    longue = 0.72 + 0.28 * (np.floor(a * pointes / (2 * np.pi)) % 2)
    champ = (r0 + (r1 * longue - r0) * pli**creux - r) * 0.45
    c.poser(TOUT, champ + 0.016, np.array(OMBRE, np.float32), 0.9)
    c.poser(TOUT, champ, degrade(np.clip(0.9 - champ / 0.09, 0, 1)))


def choc(k):
    c = Toile(256, 256)
    e = np.random.default_rng(60 + k)
    if k == 15:  # vide : la fin est propre
        return c.rendu()
    if k < 6:  # l'électricité court sur la balle et la serre
        for i in range(4):
            a = 2 * np.pi * (i + e.uniform(-0.3, 0.3)) / 4 + 0.7 * k
            l = brise((0.0, 0.0), (e.uniform(1.0, 1.7), 0.0), e, 4, 0.2)
            l = polaire(0.33 + 0.5 * l[:, 1], a + l[:, 0])
            foudre(c, l, branches(l, e, 2, 0.26 + 0.03 * k), 0.028, 0.014, fin=0.5)
    else:
        q = (k - 6) / 9  # 0 : l'éclat, 1 : tout est parti
        g = np.random.default_rng(77)
        if k < 10:
            taille = (0.98, 0.8, 0.5, 0.24)[k - 6]
            etoile(c, 0.25 + 0.05 * k, (0.36, 0.26, 0.13, 0.06)[k - 6], taille, 10, (2.6, 3.2, 3.6, 4)[k - 6])
        if k > 6:
            r = 0.4 + 0.42 * q**0.5
            rr = np.hypot(c.x, c.y)
            coupe = np.sin(5 * np.arctan2(c.y, c.x) + 1.3) + 1.15 - 2.1 * q  # l'onde se casse en croissants, puis disparaît
            onde = 0.055 * np.clip(coupe, -0.2, 1) * (1 - q) ** 0.6 - np.abs(rr - r)
            c.poser(TOUT, np.where(coupe > 0.12, onde + 0.013, -1), np.array(OMBRE, np.float32), 0.9)
            c.poser(TOUT, np.where(coupe > 0.12, onde, -1), degrade(np.clip(0.75 - onde / 0.045, 0, 1)))
            for i in range(9):
                a = 2 * np.pi * (i + g.uniform(-0.3, 0.3)) / 9
                loin = g.uniform(0.75, 0.97)
                tete = 0.3 + (loin - 0.3) * q**0.5
                pied = 0.12 + (loin - 0.12) * q**1.15
                if tete - pied < 0.03:
                    continue
                l = brise(polaire(np.array(pied), np.array(a)), polaire(np.array(tete), np.array(a + g.uniform(-0.12, 0.12))), e, 3, 0.2)
                foudre(c, l, branches(l, e, 2, 0.14 * (1 - q) + 0.04), 0.026 * (1 - q) ** 0.6 + 0.004, 0.012)
    return c.rendu()


def planche(images, colonnes):
    return np.concatenate([np.concatenate(images[i : i + colonnes], 1) for i in range(0, len(images), colonnes)], 0)


def ecrire(nom, rgba):
    h, w = rgba.shape[:2]
    img = bpy.data.images.new(nom, w, h, alpha=True)
    img.alpha_mode = "STRAIGHT"
    img.colorspace_settings.name = "Non-Color"
    img.pixels = np.clip(rgba, 0, 1)[::-1].astype(np.float32).ravel()
    img.filepath_raw, img.file_format = os.path.join(OUTPUT_DIR, nom + ".png"), "PNG"
    img.save()


for graine, octaves in ((130, 2), (131, 2), (110, 3)):
    bruit(np.zeros((1, 1)), np.zeros((1, 1)), 1, graine, 0, octaves)  # calculés une fois, avant les calculs en parallèle
with ThreadPoolExecutor(6) as equipe:
    seules = {"cercle": equipe.submit(cercle), "sol": equipe.submit(sol), "eclair1": equipe.submit(eclair, 21), "eclair2": equipe.submit(eclair, 34)}
    chocs = list(equipe.map(choc, range(16)))
    auras = list(equipe.map(lambda k: aura(k / 16), range(16)))
ecrire("aura.flipbook", planche(auras, 4))
ecrire("choc.flipbook", planche(chocs, 4))
for nom, travail in seules.items():
    ecrire(nom, travail.result())
