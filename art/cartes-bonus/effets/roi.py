# Images de l'effet Roi de l'arène (Controllers/ArenaKingFx), avec la couronne de roi_couronne.py : dessinées par calcul.
#   blender -b --factory-startup --python .claude/skills/roblox-vfx-animation/scripts/blender_job.py -- \
#     art/cartes-bonus/effets/roi.py art/cartes-bonus/effets/roi
# piece : 16 images de 128 (4 x 4), un demi-tour, les deux faces sont pareilles. rayons : derrière la couronne. onde : au sol.
import os
from concurrent.futures import ThreadPoolExecutor

import numpy as np

SOMBRE = (52, 26, 10)
K = 4  # calculé quatre fois plus grand, puis réduit : bords lisses


class Toile:  # x et y de -1 à 1, y vers le haut
    def __init__(self, n):
        self.n, self.px = n, 2 / (n * K)
        a = ((np.arange(n * K) + 0.5) * self.px - 1).astype(np.float32)
        self.x, self.y = np.meshgrid(a, -a)
        self.rgb, self.a = np.zeros(self.x.shape + (3,), np.float32), np.zeros(self.x.shape, np.float32)

    def poser(self, champ, couleur, force=1.0):  # champ > 0 : dedans
        a = np.clip(champ / self.px + 0.5, 0, 1) * force
        neuf = a + self.a * (1 - a)
        self.rgb = (np.asarray(couleur, np.float32) * a[..., None] + self.rgb * (self.a * (1 - a))[..., None]) / np.maximum(neuf, 1e-6)[..., None]
        self.a = neuf

    def rendu(self, fond=(230, 160, 40)):  # fond : teinte sous le transparent, pas de bord noir
        pre = np.dstack([self.rgb * self.a[..., None], self.a]).reshape(self.n, K, self.n, K, 4).mean((1, 3))
        a = pre[..., 3]
        rgb = np.where(a[..., None] > 0.004, pre[..., :3] / np.maximum(a, 1e-4)[..., None], np.array(fond, np.float32))
        return np.dstack([rgb / 255, a])


def melange(u, *couleurs):  # u de 0 à 1 le long des couleurs
    p = np.linspace(0, 1, len(couleurs))
    return np.stack([np.interp(u, p, [c[k] for c in couleurs]) for k in range(3)], -1)


def piece(t):  # la pièce des cartes, vue de face à t = 0, de côté à t = 0,5
    c = Toile(128)
    large, tranche = max(abs(np.cos(np.pi * t)), 0.02), 0.2 * np.sin(np.pi * t)
    sens = 1 if t < 0.5 else -1

    def disque(r, dx=0.0, marge=0.0):  # à peu près la distance au bord de l'ellipse
        rx, ry = r * large + marge, r + marge
        x, y = c.x - dx, c.y
        q = np.sqrt((x / rx) ** 2 + (y / ry) ** 2) + 1e-6
        return (1 - q) * np.hypot(x, y) / q

    for dx in np.linspace(-tranche / 2, tranche / 2, 9):
        c.poser(disque(0.78, dx, 0.09), SOMBRE)
    for dx in np.linspace(-tranche / 2, tranche / 2, 9):
        c.poser(disque(0.78, dx), melange((c.y + 1) / 2, (176, 84, 14), (236, 150, 34)))
    face = sens * tranche / 2
    c.poser(disque(0.78, face), melange((c.y - c.x + 1) / 2, (246, 160, 34), (255, 208, 78), (255, 240, 164)))
    c.poser(disque(0.6, face), (222, 134, 28))
    c.poser(disque(0.52, face), melange((c.y - c.x + 1) / 2, (250, 176, 48), (255, 214, 92)))
    x, y, encre = (c.x - face) / large, c.y, -9.0  # le A d'Aura, comme la pièce des menus (art/monnaie)
    for ax, ay, bx, by in ((-0.23, -0.29, 0, 0.29), (0.23, -0.29, 0, 0.29), (-0.14, -0.1, 0.14, -0.1)):
        k = np.clip(((x - ax) * (bx - ax) + (y - ay) * (by - ay)) / ((bx - ax) ** 2 + (by - ay) ** 2), 0, 1)
        encre = np.maximum(encre, 0.085 - np.hypot(x - ax - k * (bx - ax), y - ay - k * (by - ay)))
    c.poser(encre * large, (255, 250, 218))
    return c.rendu()


def rayons():
    c = Toile(512)
    r, a = np.hypot(c.x, c.y), np.arctan2(c.y, c.x)
    for n, ouverture, loin, force, decale in ((8, 0.2, 0.96, 0.75, 0.0), (8, 0.1, 0.74, 0.6, np.pi / 8)):
        ecart = np.abs((a - decale + np.pi / n) % (2 * np.pi / n) - np.pi / n)
        bord = np.clip((ouverture - ecart) * r / 0.02, 0, 1)
        c.poser(np.ones_like(r), (255, 224, 128), bord * force * np.clip((loin - r) / loin, 0, 1) ** 0.8 * np.clip((r - 0.12) / 0.2, 0, 1))
    c.poser(np.ones_like(r), (255, 244, 200), 0.6 * np.clip(1 - r / 0.5, 0, 1) ** 2)
    return c.rendu((255, 224, 128))


def onde():  # une couronne vue de haut : un cercle, seize pointes et leurs perles
    c = Toile(512)
    r, a = np.hypot(c.x, c.y), np.arctan2(c.y, c.x)
    pas = 2 * np.pi / 16
    ecart = np.abs((a + pas / 2) % pas - pas / 2) * r
    pointe = np.minimum((0.88 - r) * 0.42 - ecart, r - 0.62)
    perle = lambda gros: gros - np.hypot(ecart, r - 0.9)
    cercle = lambda gros: gros - np.abs(r - 0.62)
    for marge in (0.014,):
        c.poser(np.maximum(np.maximum(pointe, perle(0.034)), cercle(0.03)) + marge, SOMBRE, 0.85)
    c.poser(pointe, melange(np.clip((r - 0.62) / 0.26, 0, 1), (255, 184, 48), (255, 240, 164)))
    c.poser(cercle(0.03), (255, 206, 76))
    c.poser(cercle(0.01), (255, 250, 220))
    c.poser(perle(0.034), (255, 250, 220))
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


TOUT = [lambda k=k: piece(k / 16) for k in range(16)] + [rayons, onde]
with ThreadPoolExecutor(8) as equipe:
    faits = list(equipe.map(lambda f: f(), TOUT))
ecrire("piece.flipbook", planche(faits[:16], 4))
ecrire("rayons", faits[16])
ecrire("onde", faits[17])
