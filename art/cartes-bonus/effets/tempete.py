# Images de l'effet Tempête d'aura (Controllers/AuraStormFx), dessinées par calcul, au trait des cartes.
#   blender -b --factory-startup --python .claude/skills/roblox-vfx-animation/scripts/blender_job.py -- \
#     art/cartes-bonus/effets/tempete.py art/cartes-bonus/effets/tempete
# eclair : bande qui se répète dans la longueur, du joueur à la balle. symbole : l'éclair de la carte. impact : la balle touchée.
# vague : au sol. etincelle : autour des mains.
import os
from concurrent.futures import ThreadPoolExecutor

import numpy as np

SOMBRE = (52, 26, 10)
OR, CLAIR, BLANC = (255, 190, 44), (255, 232, 130), (255, 252, 228)


class Toile:  # x et y de -1 à 1, y vers le haut ; calculée k fois plus grande, puis réduite : bords lisses
    def __init__(self, n, k=4):
        self.n, self.k, self.px = n, k, 2 / (n * k)
        a = ((np.arange(n * k) + 0.5) * self.px - 1).astype(np.float32)
        self.x, self.y = np.meshgrid(a, -a)
        self.rgb, self.a = np.zeros(self.x.shape + (3,), np.float32), np.zeros(self.x.shape, np.float32)

    def poser(self, champ, couleur, force=1.0):  # champ > 0 : dedans
        a = np.clip(champ / self.px + 0.5, 0, 1) * force
        neuf = a + self.a * (1 - a)
        self.rgb = (np.asarray(couleur, np.float32) * a[..., None] + self.rgb * (self.a * (1 - a))[..., None]) / np.maximum(neuf, 1e-6)[..., None]
        self.a = neuf

    def rendu(self, fond=(230, 160, 40)):  # fond : teinte sous le transparent, pas de bord noir
        pre = np.dstack([self.rgb * self.a[..., None], self.a]).reshape(self.n, self.k, self.n, self.k, 4).mean((1, 3))
        a = pre[..., 3]
        rgb = np.where(a[..., None] > 0.004, pre[..., :3] / np.maximum(a, 1e-4)[..., None], np.array(fond, np.float32))
        return np.dstack([rgb / 255, a])


def melange(u, *couleurs):  # u de 0 à 1 le long des couleurs
    p = np.linspace(0, 1, len(couleurs))
    return np.stack([np.interp(u, p, [c[k] for c in couleurs]) for k in range(3)], -1)


def trait(c, points, gros):  # ligne brisée : gros(part du chemin) donne la demi-épaisseur ; > 0 dedans
    champ = np.full(c.x.shape, -9.0, np.float32)
    n = len(points) - 1
    for i, ((ax, ay), (bx, by)) in enumerate(zip(points, points[1:])):
        dx, dy = bx - ax, by - ay
        u = np.clip(((c.x - ax) * dx + (c.y - ay) * dy) / (dx * dx + dy * dy), 0, 1)
        champ = np.maximum(champ, gros((i + u) / n) - np.hypot(c.x - ax - u * dx, c.y - ay - u * dy))
    return champ


def polygone(c, points):  # distance signée au bord ; > 0 dedans
    loin, dedans = np.full(c.x.shape, 9.0, np.float32), np.zeros(c.x.shape, bool)
    for (ax, ay), (bx, by) in zip(points, points[1:] + points[:1]):
        dx, dy = bx - ax, by - ay
        u = np.clip(((c.x - ax) * dx + (c.y - ay) * dy) / (dx * dx + dy * dy), 0, 1)
        loin = np.minimum(loin, np.hypot(c.x - ax - u * dx, c.y - ay - u * dy))
        if dy:
            dedans ^= ((ay > c.y) != (by > c.y)) & (c.x < (c.y - ay) * dx / dy + ax)
    return np.where(dedans, loin, -loin)


def eclair():  # 128 x 512 : le bas continue le haut
    c = Toile(512)
    ys = [0.0, 0.13, -0.09, 0.05, -0.15, 0.1, -0.04, 0.15, -0.12]
    xs = [-1, -0.8, -0.66, -0.4, -0.24, 0.02, 0.2, 0.46, 0.68]
    tour = list(zip(xs, ys))
    ligne = [(x - 2, y) for x, y in tour] + tour + [(x + 2, y) for x, y in tour]
    branches = [[(-0.66, -0.09), (-0.52, -0.17), (-0.44, -0.12), (-0.33, -0.21)], [(0.02, 0.1), (0.12, 0.18), (0.2, 0.13), (0.32, 0.21)]]
    couches = ((0.05, SOMBRE), (0.034, OR), (0.022, CLAIR), (0.011, BLANC))
    for gros, couleur in couches:
        champ = trait(c, ligne, lambda u: gros)
        for b in branches:
            champ = np.maximum(champ, trait(c, b, lambda u: gros * (1 - 0.85 * u) * 0.8))
        c.poser(champ, couleur)
    return np.rot90(c.rendu()[192:320])  # un Beam déroule le haut de l'image vers le bas dans sa longueur


ECLAIR = [(0.12, 0.86), (-0.46, -0.06), (-0.06, -0.06), (-0.22, -0.86), (0.46, 0.2), (0.06, 0.2), (0.34, 0.86)]  # celui de la carte


def symbole():
    c = Toile(256)
    r = np.hypot(c.x, c.y)
    c.poser(np.ones_like(r), (255, 206, 90), 0.55 * np.clip(1 - r, 0, 1) ** 1.6)
    d = polygone(c, ECLAIR)
    c.poser(d + 0.075, SOMBRE)
    c.poser(d, melange((c.y + 1) / 2, (255, 158, 24), OR, CLAIR))
    c.poser(np.minimum(d - 0.05, (c.x - 0.45 * c.y + 0.02) * -1), (255, 246, 190), 0.75)
    return c.rendu()


def etoile(rayon, creux, n, tourne=0.0):
    return [((rayon if i % 2 == 0 else creux) * np.sin(np.pi * i / n + tourne), (rayon if i % 2 == 0 else creux) * np.cos(np.pi * i / n + tourne))
            for i in range(2 * n)]


def eclat():  # l'étoile à neuf pointes de la carte, vide au centre : la balle vient d'y disparaître
    c = Toile(256)
    dehors, dedans = polygone(c, etoile(0.88, 0.52, 9)), polygone(c, etoile(0.42, 0.24, 9, np.pi / 9))
    c.poser(np.minimum(dehors + 0.07, 0.05 - dedans), SOMBRE)
    r = np.hypot(c.x, c.y)
    c.poser(np.minimum(dehors, -dedans), melange(np.clip((r - 0.25) / 0.6, 0, 1), BLANC, CLAIR, OR, (255, 140, 24)))
    return c.rendu()


def vague():  # un cercle franc, et devant lui des éclairs qui courent
    c = Toile(1024, 2)
    r, a = np.hypot(c.x, c.y), np.arctan2(c.y, c.x)
    n = 60
    u = (a / (2 * np.pi) * n) % 1
    rang = np.floor(a / (2 * np.pi) * n).astype(int) % n
    pointes = np.random.default_rng(4).uniform(0.45, 1.0, n)[rang]
    dent = 0.925 + 0.05 * pointes * np.where(u < 0.62, u / 0.62, (1 - u) / 0.38)  # dents de scie : elles tournent dans un sens
    corps = np.minimum(dent - r, r - 0.908)
    c.poser(corps + 0.004, SOMBRE, 0.8)
    c.poser(corps, melange(np.clip((r - 0.908) / 0.065, 0, 1), CLAIR, OR, (255, 160, 30)))
    c.poser(0.004 - np.abs(r - 0.917), BLANC)
    c.poser(np.ones_like(r), (255, 206, 90), 0.3 * np.clip((r - 0.7) / 0.208, 0, 1) ** 3 * (r < 0.908))
    return c.rendu()


def etincelle():  # petit arc
    c = Toile(128)
    points = [(-0.75, -0.3), (-0.3, 0.28), (-0.08, -0.16), (0.34, 0.34), (0.75, -0.08)]
    for gros, couleur in ((0.17, SOMBRE), (0.115, OR), (0.06, BLANC)):
        c.poser(trait(c, points, lambda u: gros * (1 - 1.3 * np.abs(u - 0.5))), couleur)
    return c.rendu()


def ecrire(nom, rgba):
    h, w = rgba.shape[:2]
    img = bpy.data.images.new(nom, w, h, alpha=True)
    img.alpha_mode = "STRAIGHT"
    img.colorspace_settings.name = "Non-Color"
    img.pixels = np.clip(rgba, 0, 1)[::-1].astype(np.float32).ravel()
    img.filepath_raw, img.file_format = os.path.join(OUTPUT_DIR, nom + ".png"), "PNG"
    img.save()


TOUT = {"eclair": eclair, "symbole": symbole, "impact": eclat, "vague": vague, "etincelle": etincelle}
with ThreadPoolExecutor(5) as equipe:
    faits = list(equipe.map(lambda f: f(), TOUT.values()))
for nom, im in zip(TOUT, faits):
    ecrire(nom, im)
