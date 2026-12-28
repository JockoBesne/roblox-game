# Images de l'effet Tempête d'aura (Controllers/AuraStormFx), dessinées par calcul, au trait des cartes.
#   blender -b --factory-startup --python .claude/skills/roblox-vfx-animation/scripts/blender_job.py -- \
#     art/cartes-bonus/effets/tempete.py art/cartes-bonus/effets/tempete
# aura : 16 images de 256 (4 x 4), autour du joueur. impact : la balle qui éclate au ciel. rafale : au sol, à la fin.
# tourbillon : aux pieds, tant que la tempête est prête. Le cyclone : tempete_cyclone.py.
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


def aura(t):  # grandes langues d'énergie qui montent le long du joueur ; t de 0 à 1, puis ça recommence
    c = Toile(256)
    champ = 0.42 * (1 - np.hypot(c.x / 0.42, (c.y + 0.34) / 0.5))
    n = 6
    for cote in (-1, 1):
        for i in range(-1, n + 1):
            u = (i + t + (0.5 if cote > 0 else 0)) / n  # chaque langue avance d'une place, puis la suivante la remplace
            if not 0 <= u <= 1:
                continue
            f = np.pi * (u - 0.42)
            force = np.sin(np.pi * np.clip(u, 0, 1)) ** 0.7
            x, y = 0.4 * np.cos(f), -0.34 + 0.46 * np.sin(f)
            long = (0.36 + 0.42 * u + 0.08 * np.sin(9 * u)) * force
            points = [(cote * (x - 0.1), y - 0.08), (cote * (x + 0.09 * force), y + 0.16 * long), (cote * (x * 0.86 + 0.08), y + 0.6 * long), (cote * (x * 0.62 + 0.03), y + 1.05 * long)]
            champ = np.maximum(champ, trait(c, points, lambda v: 0.17 * force * (1 - v) ** 0.8 + 0.001))
    bat = 0.05 * np.sin(2 * np.pi * t)
    champ = np.maximum(champ, trait(c, [(0, -0.1), (0.05 * np.cos(2 * np.pi * t), 0.4), (-0.05 * np.cos(2 * np.pi * t), 0.86 + bat)], lambda v: 0.24 * (1 - v) ** 0.8 + 0.001))
    corps = np.clip((np.hypot(c.x / 0.3, (c.y + 0.32) / 0.5) - 0.8) / 0.3, 0.0, 1)  # à peu près vide là où est le joueur
    for retrait, couleur in ((-0.03, SOMBRE), (0.0, (240, 134, 20)), (0.035, OR), (0.075, CLAIR), (0.125, BLANC)):
        c.poser(champ - retrait, couleur)
    c.a = c.a * (0.1 + 0.9 * corps)
    return c.rendu()


def souffle(taille, n, gros, tours, bords):  # des virgules de vent qui tournent en rond ; bords : rayon au départ et à la pointe
    c = Toile(taille, 2)
    r, a = np.hypot(c.x, c.y), np.arctan2(c.y, c.x)
    pas = 2 * np.pi / n
    a = (a + pas / 2) % pas - pas / 2  # un secteur, les autres sont pareils
    x, y = r * np.cos(a), r * np.sin(a)
    chemin = [(rayon, angle) for rayon, angle in zip(np.linspace(*bords, 15), np.linspace(0, tours * 2 * np.pi, 15))]
    champ = np.full(r.shape, -9.0, np.float32)
    for j in range(-int(tours * n) - 2, 2):
        points = [(q * np.cos(b + j * pas), q * np.sin(b + j * pas)) for q, b in chemin]
        for i, ((ax, ay), (bx, by)) in enumerate(zip(points, points[1:])):
            dx, dy = bx - ax, by - ay
            u = np.clip(((x - ax) * dx + (y - ay) * dy) / (dx * dx + dy * dy), 0, 1)
            part = (i + u) / 14
            champ = np.maximum(champ, gros * np.sin(np.pi * np.clip(part, 0.001, 0.999) ** 1.6) ** 0.8 - np.hypot(x - ax - u * dx, y - ay - u * dy))
    for retrait, couleur in ((-0.2, SOMBRE), (0.0, (244, 150, 26)), (0.3, OR), (0.62, BLANC)):
        c.poser(champ - retrait * gros, couleur)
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


TOUT = [lambda k=k: aura(k / 16) for k in range(16)]
TOUT += [eclat, lambda: souffle(1024, 11, 0.032, 0.16, (0.72, 0.95)), lambda: souffle(256, 4, 0.085, 0.3, (0.45, 0.86))]
with ThreadPoolExecutor(6) as equipe:
    faits = list(equipe.map(lambda f: f(), TOUT))
ecrire("aura.flipbook", planche(faits[:16], 4))
for nom, im in zip(("impact", "rafale", "tourbillon"), faits[16:]):
    ecrire(nom, im)
