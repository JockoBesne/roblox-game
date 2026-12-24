# Planche des portails du hub (Controllers/PortalWindow) : 1024 x 1024, 4 cases de 512, blanc + transparence (teinté en jeu).
# Haut gauche : tourbillon de bord (centre vide). Haut droite : spirale pleine. Bas gauche : anneau d'énergie de
# l'ouverture. Bas droite : éclat (rayons). Lancer : python art/portails/portails.py
import os
import numpy as np
from PIL import Image

N = 512
S = 2  # suréchantillonnage
M = N * S
y, x = np.mgrid[0:M, 0:M]
x = (x + 0.5) / M * 2 - 1
y = (y + 0.5) / M * 2 - 1
r = np.hypot(x, y)
a = np.arctan2(y, x)


def step(e0, e1, v):
    t = np.clip((v - e0) / (e1 - e0), 0, 1)
    return t * t * (3 - 2 * t)


def arms(n, twist, phase, width, head, tail, sharp=0.05):
    """n virgules en spirale : pointues au centre (head), épaisses vers le bord, effilées à la fin (tail)."""
    t = np.clip((r - head) / (tail - head), 0, 1)
    w = width * np.sin(np.pi * t ** 1.4) ** 0.8  # demi-largeur, en part de l'écart entre deux bras
    p = (a + twist * np.log(np.maximum(r, 1e-3)) + phase) * n / (2 * np.pi)
    d = np.abs(p - np.round(p))
    inside = (r > head) & (r < tail)
    return step(sharp, 0, d - w) * inside * (w > 0.004)


def cell(light, alpha):
    return np.stack([light, np.clip(alpha, 0, 1)], -1)


# Trois tons nets (style cartoon) : fond doux, bras, liseré clair
soft = arms(5, 2.4, 0.0, 0.36, 0.40, 0.98, 0.10)
mid = arms(5, 2.4, 0.10, 0.22, 0.48, 0.96)
thin = arms(5, 2.4, 0.62, 0.07, 0.42, 0.90)
halo = step(0.45, 0.95, r) * step(1.0, 0.93, r)
edge = cell(0.62 + 0.18 * soft + 0.20 * np.maximum(mid, thin), np.maximum.reduce([0.35 * halo, 0.55 * soft, 0.95 * mid, 0.9 * thin]))

soft = arms(4, 2.9, 0.0, 0.38, 0.03, 0.99, 0.10)
mid = arms(4, 2.9, 0.12, 0.21, 0.05, 0.95)
thin = arms(4, 2.9, 0.85, 0.06, 0.10, 0.88)
wisp = arms(9, 3.6, 0.3, 0.05, 0.30, 0.97)
full = cell(0.58 + 0.17 * soft + 0.25 * np.maximum(mid, thin), np.maximum.reduce([0.45 * soft, 0.9 * mid, 0.95 * thin, 0.5 * wisp]))

rng = np.random.default_rng(7)
wave = sum(rng.uniform(0.4, 1) / k ** 0.7 * np.sin(k * a + rng.uniform(0, 6.28)) for k in range(3, 15))
wave = wave / np.abs(wave).max()
R = 0.80 + 0.045 * wave
d = r - R
body = step(0.075, 0.045, np.abs(d))
core = step(0.035, 0.015, np.abs(d + 0.012))
fade = step(0.45, 0.80, r) * (d < 0) * 0.45
ring = cell(0.62 + 0.38 * core, np.maximum.reduce([body, core, fade]) * step(1.0, 0.97, r))

p = a * 14 / (2 * np.pi)
odd = np.round(p).astype(int) % 2
long = np.where(odd == 0, 0.97, 0.68)
ray = step(0.02, 0, np.abs(p - np.round(p)) - 0.30 * np.clip(1 - r / long, 0, 1))
glow = np.clip(1 - r / 0.75, 0, 1) ** 2
flash = cell(0.75 + 0.25 * step(0.5, 0.1, r), np.maximum(0.9 * ray * step(0.98, 0.5, r), glow))

sheet = np.vstack([np.hstack([edge, full]), np.hstack([ring, flash])])
h, w, _ = sheet.shape
pre = np.stack([sheet[..., 0] * sheet[..., 1], sheet[..., 1]], -1).reshape(h // S, S, w // S, S, 2).mean((1, 3))
al = pre[..., 1]
l = np.where(al > 1e-3, pre[..., 0] / np.maximum(al, 1e-3), 0.8)  # couleur gardée sous les bords : pas de liseré sombre
L = (np.clip(l, 0, 1) * 255).astype(np.uint8)
Image.fromarray(np.dstack([L, L, L, (al * 255).astype(np.uint8)]), "RGBA").save(os.path.join(os.path.dirname(os.path.abspath(__file__)), "Portails.png"), optimize=True)
