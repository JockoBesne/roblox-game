# Images de l'effet Tempête d'aura (Controllers/AuraStormFx), dans la même main que les trois autres légendaires : or en
# dégradé, coeur ivoire, fin liseré brun. Le trait vient de phenix.py (tout ce qui est écrit avant l'aile), en or.
#   blender -b --factory-startup --python .claude/skills/roblox-vfx-animation/scripts/blender_job.py -- \
#     art/cartes-bonus/effets/tempete.py art/cartes-bonus/effets/tempete
# aura : 16 images de 256 (4 x 4), l'aura électrique autour du joueur. cercle : le bord de l'aura, au sol, il s'agrandit.
# vent : les bras de la tempête, au sol. eclair : de l'aura à une balle ; le bas continue le haut. choc : 4 images de 256
# (2 x 2), l'électricité sur la balle touchée.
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


def zigzag(depart, fin, coudes, ampleur, hasard):  # ligne brisée, coudes en alternance, pointue au bout
    a, b = np.array(depart, float), np.array(fin, float)
    cote = np.array([-(b - a)[1], (b - a)[0]])
    s = hasard.choice([-1, 1])
    pts = [a]
    for i in range(1, coudes + 1):
        u = (i + hasard.uniform(-0.25, 0.25)) / (coudes + 1)
        pts.append(a + (b - a) * u + cote * s * ampleur * hasard.uniform(0.6, 1.2))
        s = -s
    return np.array(pts + [b])


def foudre(c, chemin, gros, lisere, fin=0.15):  # un éclair : brun, or, coeur ivoire
    z = c.zone(chemin, gros + lisere)
    champ, s, _ = trait(c.x[z], c.y[z], chemin, lambda s: gros * (1 - (1 - fin) * s**1.5))
    c.poser(z, champ + lisere, np.array(OMBRE, np.float32), 0.92)
    c.poser(z, champ, degrade(np.clip(0.35 + 0.45 * s, 0, 1)))
    c.poser(z, champ - gros * 0.45, IVOIRE)


def aura(t):  # des langues d'or qui montent autour du joueur, l'intérieur reste vide ; t de 0 à 1 puis ça recommence
    c = Toile(256, 256, 0.06, lambda x, y: souffle(x, y, t, 0.12, 130))
    r = np.random.default_rng(5)
    langues = []
    for rang, (n, long0, long1, gros, clair) in enumerate(((20, 0.6, 1.0, 0.062, 0.0), (18, 0.3, 0.55, 0.042, 0.7))):
        for i in range(n):
            a = -np.pi / 2 + 2 * np.pi * (i + 0.5 + r.uniform(-0.3, 0.3)) / n
            haut = (1 + np.sin(a)) / 2  # 0 aux pieds, 1 au-dessus de la tête
            bat = 1 + 0.16 * np.sin(2 * np.pi * (t * r.integers(1, 3) + r.random()))
            langues.append((rang, haut, a, r.uniform(long0, long1) * (0.4 + 0.6 * haut) * bat, gros * (0.75 + 0.35 * haut), clair))
    for rang, haut, a, lon, gros, clair in sorted(langues, key=lambda l: (l[0], l[1])):  # celles du haut devant
        x, y = 0.34 * np.cos(a), -0.36 + 0.5 * np.sin(a)
        dehors = 0.3 * lon * np.cos(a)
        lon = min(lon, 0.9 - y)
        c.feu(courbe([(x, y), (x + dehors, y + 0.3 * lon), (x + 0.95 * dehors, y + 0.65 * lon), (x + 0.35 * dehors, y + lon)], 16), plume(gros, 0.35), gros, lisere=0.012, clair=clair, graine=110)
    bord = np.hypot(c.x / 0.34, (c.y + 0.36) / 0.5)
    c.poser(TOUT, 0.012 - np.abs(bord - 1) * 0.38, IVOIRE)
    e = np.random.default_rng(40 + int(round(t * 16)))
    for _ in range(3):  # l'électricité saute hors de l'aura, ailleurs à chaque image
        a = e.uniform(-0.3, np.pi + 0.3)
        p = np.array([0.42 * np.cos(a), -0.28 + 0.55 * np.sin(a)])
        foudre(c, zigzag(p, p + e.uniform(0.34, 0.46) * np.array([np.cos(a), np.sin(a) * 0.7 + 0.2]), 3, 0.2, e), 0.02, 0.012)
    return c.rendu()


def cercle():  # le bord de l'aura : un anneau d'or d'où sortent des éclairs, comme les pointes du Roi et les langues du Phénix
    c = Toile(1024, 1024)
    e = np.random.default_rng(3)
    rr = np.hypot(c.x, c.y)
    c.poser(TOUT, np.ones_like(rr), degrade(np.full(rr.shape, 0.55)), 0.34 * np.clip((rr - 0.42) / 0.34, 0, 1) ** 2.2 * (rr < 0.76))
    n = 26
    for i in range(n):
        a = 2 * np.pi * (i + e.uniform(-0.2, 0.2)) / n
        lon = e.uniform(0.13, 0.21) if i % 2 else e.uniform(0.06, 0.1)
        b = a + 0.5 * lon
        foudre(c, zigzag((0.75 * np.cos(a), 0.75 * np.sin(a)), ((0.77 + lon) * np.cos(b), (0.77 + lon) * np.sin(b)), 3 if i % 2 else 1, 0.17, e), 0.0125 if i % 2 else 0.01, 0.005)
    anneau = lambda r0, gros: gros - np.abs(rr - r0)
    c.poser(TOUT, np.maximum(anneau(0.75, 0.019), anneau(0.695, 0.0065)), np.array(OMBRE, np.float32), 0.92)
    c.poser(TOUT, anneau(0.75, 0.0145), degrade(np.clip(0.55 - 0.4 * (c.y + c.x) / 2, 0, 1)))
    c.poser(TOUT, anneau(0.75, 0.005), IVOIRE)
    c.poser(TOUT, anneau(0.695, 0.0032), np.array((255, 206, 76), np.float32))
    return c.rendu()


def vent():  # trois bras de rubans d'or qui s'enroulent
    c = Toile(1024, 1024)
    r, a = np.hypot(c.x, c.y), np.arctan2(c.y, c.x)
    enroule = 1.55
    phase = a + enroule * np.log(np.maximum(r, 0.02))
    e = np.random.default_rng(9)
    for bras in range(3):
        for i in range(6):
            place = 2 * np.pi * bras / 3 + 0.27 * i + e.uniform(-0.06, 0.06)
            r0, r1 = e.uniform(0.18, 0.36), e.uniform(0.74, 0.99)
            gros = e.uniform(0.006, 0.011) if i % 2 else e.uniform(0.016, 0.026)
            s = np.clip((r - r0) / (r1 - r0), 0, 1)
            w = gros * 1.5 * (1 - s) ** 1.3 * s**0.7 * 1.8
            d = np.abs((phase - place + np.pi) % (2 * np.pi) - np.pi) * r / np.hypot(1, enroule)
            dedans = np.where((s > 0) & (s < 1), w - d, -1)
            c.poser(TOUT, dedans + 0.004 * np.clip(w / 0.004, 0, 1), np.array(OMBRE, np.float32), 0.8)
            c.poser(TOUT, dedans, degrade(np.clip(0.8 - 0.55 * s + 0.25 * d / np.maximum(w, 1e-4), 0, 1)))
            c.poser(TOUT, dedans - 0.62 * gros, IVOIRE)
    return c.rendu()


def eclair():  # 256 x 512, le bas continue le haut ; un Beam déroule l'image de haut en bas dans sa longueur
    c = Toile(256, 512)
    e = np.random.default_rng(21)
    ys = np.sort(np.linspace(-2, 2, 12)[:-1] + e.uniform(-0.1, 0.1, 11))
    xs = np.array([0.0, 0.2, -0.16, 0.1, -0.24, 0.06, 0.24, -0.08, 0.16, -0.22, 0.12])
    tour = np.stack([xs, ys], 1)
    ligne = np.concatenate([tour + [0, k] for k in (-4, 0, 4)])
    branches = [zigzag(tour[i], tour[i] + [cote * e.uniform(0.42, 0.55), 0.5], 2, 0.2, e) for i, cote in ((1, 1), (4, -1), (6, 1), (9, -1))]
    couches = ((0.088, OMBRE, 0.92), (0.06, (255, 178, 40), 1), (0.043, (255, 226, 110), 1), (0.024, IVOIRE, 1))
    champ0, _, _ = trait(c.x, c.y, ligne, lambda s: 0 * s)
    c.poser(TOUT, np.ones_like(champ0), np.array((255, 170, 40), np.float32), 0.5 * np.exp(-((champ0 / 0.2) ** 2)))
    fins = [trait(c.x, c.y, b, lambda s: 0 * s)[:2] for b in branches]
    for gros, couleur, force in couches:
        champ = champ0 + gros
        for f, s in fins:
            champ = np.maximum(champ, f + gros * 0.62 * (1 - 0.8 * s))
        c.poser(TOUT, champ, np.array(couleur, np.float32), force)
    return c.rendu()


def choc(k):  # l'électricité court autour de la balle touchée
    c = Toile(256, 256)
    e = np.random.default_rng(60 + k)
    n = 6
    for i in range(n):
        a = 2 * np.pi * (i + e.uniform(-0.2, 0.2)) / n
        b = a + e.uniform(0.7, 1.0)
        r1 = e.uniform(0.55, 0.62)
        foudre(c, zigzag((0.56 * np.cos(a), 0.56 * np.sin(a)), (r1 * np.cos(b), r1 * np.sin(b)), 3, 0.2, e), 0.034, 0.02, 0.3)
        q = a + 0.4
        foudre(c, zigzag((0.6 * np.cos(q), 0.6 * np.sin(q)), (0.95 * np.cos(q + 0.2), 0.95 * np.sin(q + 0.2)), 2, 0.26, e), 0.03, 0.018)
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
    autres = [equipe.submit(f) for f in (cercle, vent, eclair)]
    aures = list(equipe.map(lambda k: aura(k / 16), range(16)))
    chocs = list(equipe.map(choc, range(4)))
ecrire("aura.flipbook", planche(aures, 4))
ecrire("choc.flipbook", planche(chocs, 2))
for nom, travail in zip(("cercle", "vent", "eclair"), autres):
    ecrire(nom, travail.result())
