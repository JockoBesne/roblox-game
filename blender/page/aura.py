"""Aura de flammes qui monte de la silhouette du héros. Lancé par composer.py avec le Python de Blender (numpy).
aura.py masque.raw largeur hauteur sortie.raw teinte longueur graine"""
import sys

import numpy as np

m, W, H, sortie, teinte, long, graine = sys.argv[1:8]
W, H, long, R = int(W), int(H), float(long), np.random.default_rng(int(graine))
M = np.fromfile(m, np.uint8).reshape(H, W).astype(np.float32) / 255


def flou(a, r):
    for axe in (0, 1):
        for _ in range(2):
            n = 2 * r + 1
            b = np.concatenate([np.repeat(np.take(a, [0], axe), r + 1, axe), a, np.repeat(np.take(a, [-1], axe), r, axe)], axe)
            c = np.cumsum(b, axe)
            a = (np.take(c, range(n, c.shape[axe]), axe) - np.take(c, range(0, c.shape[axe] - n), axe)) / n
    return a


def bruit(pas):
    """Bruit doux, périodique en hauteur pour pouvoir le faire défiler."""
    h, w = max(2, H // pas), W // pas + 2
    g = R.random((h, w)).astype(np.float32)
    y, x = np.arange(H) * h / H, np.arange(W) * (w - 1) / W
    i, j = y.astype(int), x.astype(int)
    u, v = y - i, x - j
    u, v = (u * u * (3 - 2 * u))[:, None], (v * v * (3 - 2 * v))[None]
    k = (i + 1) % h
    return (g[i][:, j] * (1 - v) + g[i][:, j + 1] * v) * (1 - u) + (g[k][:, j] * (1 - v) + g[k][:, j + 1] * v) * u


Y, X = np.mgrid[0:H, 0:W].astype(np.float32)
n1, n2, n3 = bruit(H // 9), bruit(H // 16), bruit(H // 7)
base = np.clip(flou(M, max(2, H // 90)) * 2.2, 0, 1)
f, pas = base.copy(), H / 150
N = 46
for t in range(N):
    d = int(t * pas * 0.8)
    vx = (np.roll(n1, -d, 0) - 0.5) * 3.4 * pas + (np.roll(n2, -2 * d, 0) - 0.5) * 2.2 * pas
    vy = pas * (0.55 + 1.5 * np.roll(n3, -d, 0)) * long
    x, y = np.clip(X - vx, 0, W - 1.01), np.clip(Y + vy, 0, H - 1.01)
    i, j = y.astype(int), x.astype(int)
    u, v = y - i, x - j
    g = (f[i, j] * (1 - v) + f[i, j + 1] * v) * (1 - u) + (f[i + 1, j] * (1 - v) + f[i + 1, j + 1] * v) * u
    f = np.maximum(base, g * (0.925 + 0.06 * np.roll(n2, -d, 0)))
TEINTES = {"or": ("ff6a10", "ffb21e", "fff0a8"), "bleu": ("2a5cff", "3fc4ff", "e0fbff"), "violet": ("7a2cff", "d05cff", "ffe2ff"), "rouge": ("d81a10", "ff6a1a", "ffe07a")}
C = [np.array([int(c[i : i + 2], 16) for i in (0, 2, 4)], np.float32) for c in TEINTES[teinte]]
s = lambda a, b: np.clip((f - a) / (b - a), 0, 1)[..., None]
k1, k2, k3 = s(0.20, 0.26), s(0.40, 0.47), s(0.70, 0.78)
coul = C[0] * (1 - k2) + C[1] * k2
coul = coul * (1 - k3) + C[2] * k3
alpha = k1 * (0.84 + 0.12 * k2 + 0.04 * k3)
halo = np.clip(flou(f, H // 14) * 1.1, 0, 1)[..., None]
out = np.concatenate([np.where(alpha > 0.004, coul, C[0]), np.maximum(alpha, halo * float(sys.argv[8])) * 255], 2)
out.clip(0, 255).astype(np.uint8).tofile(sortie)
