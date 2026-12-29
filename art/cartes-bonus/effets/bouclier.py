# Images de l'effet Bouclier éternel (Controllers/EternalShieldFx), d'après la carte : dessinées par calcul, rien d'emprunté.
#   blender -b --factory-startup --python .claude/skills/roblox-vfx-animation/scripts/blender_job.py -- \
#     art/cartes-bonus/effets/bouclier.py art/cartes-bonus/effets/bouclier
# runes : 16 cases de 128 (4 x 4), les huit runes éteintes puis les huit allumées. bulle, sol : cercle de rayon 0,82.
# eclat : 4 morceaux de verre (2 x 2). etoile : la petite étoile de la carte.
import os
from concurrent.futures import ThreadPoolExecutor

import numpy as np

SOMBRE = (52, 26, 10)
RAYON = 0.82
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


def trait(x, y, a, b, gros):
    d = np.subtract(b, a)
    k = np.clip(((x - a[0]) * d[0] + (y - a[1]) * d[1]) / (d @ d + 1e-9), 0, 1)
    return gros - np.hypot(x - a[0] - k * d[0], y - a[1] - k * d[1])


def polygone(x, y, pts):  # convexe, dans le sens inverse des aiguilles
    f = np.full(x.shape, 9.0, np.float32)
    for a, b in zip(pts, pts[1:] + pts[:1]):
        d = np.subtract(b, a)
        d = d / np.linalg.norm(d)
        f = np.minimum(f, d[0] * (y - a[1]) - d[1] * (x - a[0]))
    return f


GLYPHES = (  # traits (x0, y0, x1, y1) au centre du losange. Signes simples exprès : aucune vraie rune ni croix, certaines ont un sens politique
    [(0, 0.2, 0, -0.28), (-0.2, 0.2, 0.2, 0.2)],
    [(-0.22, 0, 0.22, 0), (0, 0.22, 0, -0.22)],
    [(-0.12, 0.24, 0.16, 0), (0.16, 0, -0.12, -0.24)],
    [(-0.24, -0.12, 0, 0.14), (0, 0.14, 0.24, -0.12)],
    [(0, 0.28, 0, -0.2), (-0.2, -0.2, 0.2, -0.2)],
    [(-0.16, 0.2, 0.16, -0.2), (0.16, 0.2, -0.16, -0.2)],
    [(0.12, 0.24, -0.16, 0), (-0.16, 0, 0.12, -0.24)],
    [(-0.24, 0.12, 0, -0.14), (0, -0.14, 0.24, 0.12)],
)


def rune(glyphe, allumee):
    c = Toile(128)
    x, y = c.x, c.y
    losange = lambda r: (r - np.abs(x) - np.abs(y)) / 1.414
    if allumee:  # halo court : la rune brille sans baver sur le jeu
        c.poser(np.ones_like(x), (255, 196, 70), 0.55 * np.clip(1 - (np.abs(x) + np.abs(y) - 0.7) / 0.28, 0, 1) ** 2)
    c.poser(losange(0.84), SOMBRE)
    haut = (y + 0.35 * -x) > 0  # facettes : lumière en haut à gauche
    cote = np.where(np.abs(x) > 0, np.sign(x), 1)
    jour = np.where(y > 0, np.where(cote < 0, 1.0, 0.7), np.where(cote < 0, 0.5, 0.2)) + 0.05 * haut
    if allumee:
        c.poser(losange(0.7), melange(jour, (222, 120, 20), (255, 184, 48), (255, 240, 160)))
        c.poser(losange(0.52), melange((y + 0.5), (255, 158, 40), (255, 214, 104)))
    else:
        c.poser(losange(0.7), melange(jour, (92, 66, 48), (134, 100, 72), (184, 146, 108)))
        c.poser(losange(0.52), melange((y + 0.5), (96, 70, 52), (124, 94, 70)))
    for x0, y0, x1, y1 in glyphe:
        c.poser(trait(x, y, (x0, y0), (x1, y1), 0.085 if allumee else 0.06), (150, 62, 8) if allumee else (58, 38, 28))
    if allumee:
        for x0, y0, x1, y1 in glyphe:
            c.poser(trait(x, y, (x0, y0), (x1, y1), 0.045), (255, 252, 226))
    return c.rendu()


def bulle():
    c = Toile(512)
    r, a = np.hypot(c.x, c.y), np.degrees(np.arctan2(c.y, c.x))
    c.poser(RAYON - r, (255, 206, 84), 0.4 * np.clip((r / RAYON - 0.72) / 0.28, 0, 1) ** 2)  # le verre : seulement près du bord
    c.poser(0.031 - np.abs(r - RAYON), SOMBRE)
    jour = 0.5 + 0.5 * np.cos(np.radians(a - 125))
    c.poser(0.021 - np.abs(r - RAYON), melange(jour, (226, 128, 22), (255, 190, 50), (255, 232, 130)))
    c.poser(0.006 - np.abs(r - RAYON - 0.006), (255, 250, 214), 0.9)
    for a0, a1, gros in ((122, 158, 0.021), (110, 111, 0.021), (-52, -34, 0.012)):  # reflets
        arc = np.radians(np.clip(a, a0, a1))
        c.poser(gros - np.hypot(c.x - 0.7 * np.cos(arc), c.y - 0.7 * np.sin(arc)), (255, 255, 250), 0.92)
    return c.rendu()


def sol():
    c = Toile(512)
    r, a = np.hypot(c.x, c.y), np.arctan2(c.y, c.x)
    for rayon, gros in ((RAYON, 0.016), (RAYON - 0.075, 0.008)):
        c.poser(gros + 0.012 - np.abs(r - rayon), SOMBRE, 0.75)
        c.poser(gros - np.abs(r - rayon), (240, 176, 70))
    ecart = np.abs((a / (np.pi / 4) - 0.5) % 1 - 0.5) * np.pi / 4 * r  # un petit trait entre deux runes
    c.poser(np.minimum(0.014 - ecart, 0.04 - np.abs(r - RAYON + 0.037)), (255, 214, 120))
    return c.rendu()


def eclat(k):
    formes = (
        [(-0.55, -0.7), (0.5, -0.25), (0.1, 0.8)],
        [(-0.3, -0.8), (0.55, -0.1), (0.2, 0.7), (-0.35, 0.3)],
        [(-0.7, -0.15), (0.75, -0.4), (0.05, 0.45)],
        [(-0.2, -0.85), (0.3, -0.3), (0.12, 0.85), (-0.32, 0.1)],
    )
    c = Toile(128)
    f = polygone(c.x, c.y, formes[k])
    c.poser(f + 0.07, SOMBRE, 0.9)
    c.poser(f, melange((c.y - c.x) * 0.5 + 0.5, (240, 142, 26), (255, 206, 84), (255, 244, 186)))
    c.poser(np.minimum(f - 0.07, 0.07 - np.abs(c.x * 0.8 - c.y * 0.6 + 0.12)), (255, 255, 244), 0.85)
    c.poser(np.minimum(f, 0.045 - f), (255, 246, 200))
    return c.rendu()


def etoile():
    c = Toile(128)
    f = 0.92 - (np.sqrt(np.abs(c.x)) + np.sqrt(np.abs(c.y))) ** 2
    c.poser(f + 0.0, (255, 200, 80))
    c.poser(f - 0.28, (255, 252, 228))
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


TOUT = [lambda g=g, on=on: rune(g, on) for on in (False, True) for g in GLYPHES] + [lambda k=k: eclat(k) for k in range(4)] + [bulle, sol, etoile]
with ThreadPoolExecutor(8) as equipe:
    faits = list(equipe.map(lambda f: f(), TOUT))
IMAGES = {"runes": planche(faits[:16], 4), "eclat": planche(faits[16:20], 2), "bulle": faits[20], "sol": faits[21], "etoile": faits[22]}
for nom, image in IMAGES.items():
    ecrire(nom, image)
