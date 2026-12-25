"""Lune ivoire à demi mangée par l'ombre, de l'aura « Lune aux corbeaux » : cratères, mers grises, halo du côté éclairé. PNG 1024.
Usage (python de Blender, pour numpy) : python.exe image_lune.py sortie.png [graine]"""
import os
import sys
import numpy as np

N, RAYON = 1024, .76
g = np.random.default_rng(int(sys.argv[2]) if len(sys.argv) > 2 else 5)
v, u = np.meshgrid(np.linspace(1, -1, N), np.linspace(-1, 1, N), indexing="ij")
u, v = (u / RAYON).astype(np.float32), (v / RAYON).astype(np.float32)
r = np.hypot(u, v)
z = np.sqrt(np.clip(1 - r * r, 0, 1))
P = np.stack([u, v, z], -1)

def bruit(freq, n=26):  # somme d'ondes de sens au hasard : lisse, sans couture
    k = g.standard_normal((n, 3)).astype(np.float32)
    k *= freq * g.uniform(.6, 1.4, (n, 1)).astype(np.float32) / np.linalg.norm(k, axis=1, keepdims=True)
    s = sum(np.cos(P @ a + f) for a, f in zip(k, g.uniform(0, 6.28, n).astype(np.float32)))
    return s / np.sqrt(n / 2)

lisse = lambda a, b, x: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1))
mers = lisse(-.05, .62, bruit(2.7) + .30 * bruit(8) + .13 * bruit(24)) * (.80 + .20 * lisse(-1.2, 1.2, bruit(12)))
h = (.0016 * bruit(30, 60) + .0012 * bruit(75, 60) + .0008 * bruit(150, 60)) * (1 - .6 * mers)
clair = np.zeros_like(r)
for i in range(520):  # cratères : beaucoup de petits, peu de grands
    c = g.standard_normal(3)
    c[2] = abs(c[2]) + .05
    c = (c / np.linalg.norm(c)).astype(np.float32)
    a = min(.011 * (1 - g.random() * .985) ** -.60, .115)
    m = max(3 * a, .26 if i % 26 == 0 else 0)
    x0, x1 = (np.array([c[0] - m, c[0] + m]) * RAYON + 1) * N / 2
    y0, y1 = (1 - np.array([c[1] + m, c[1] - m]) * RAYON) * N / 2
    s = np.s_[max(0, int(y0)):max(0, int(y1) + 1), max(0, int(x0)):max(0, int(x1) + 1)]
    q = np.arccos(np.clip(P[s] @ c, -1, 1)) / a
    creux = a * .15 * (.45 if mers[min(N - 1, max(0, int((y0 + y1) / 2))), min(N - 1, max(0, int((x0 + x1) / 2)))] > .5 else 1)
    h[s] += creux * (np.where(q < 1, np.maximum(q * q - 1, -.72), 0) + .42 * np.exp(-((q - 1) / .20) ** 2))
    if i % 26 == 0:
        q = q * a / .035  # jeunes cratères : éclaboussures claires
        w = np.arctan2(P[s][..., 0] - c[0], P[s][..., 1] - c[1])
        clair[s] += np.clip(np.cos(w * g.integers(7, 12) + g.uniform(0, 6)), 0, 1) ** 1.5 * np.exp(-q * .75) * .5 + .8 * np.exp(-q * q)
hy, hx = np.gradient(h, 2 / N / RAYON)
n = P - np.stack([hx, -hy, np.zeros_like(h)], -1) * np.clip(z * 1.8 - .25, 0, 1)[..., None]
n /= np.linalg.norm(n, axis=-1, keepdims=True)
L = np.array([-.60, .52, .44]) / np.linalg.norm([-.60, .52, .44])
lum = np.clip(n @ L, 0, 1)
lum = .035 + 1.02 * lum ** .95
alb = (1 - .58 * mers) * (1 + .045 * bruit(45, 60)) + .30 * np.clip(clair, 0, 1)
e = np.clip(lum * alb, 0, 1.12)[..., None]
pts = [(0, (9, 9, 14)), (.12, (30, 28, 36)), (.32, (88, 82, 86)), (.58, (168, 160, 150)), (.82, (232, 224, 206)), (1, (255, 249, 230)), (1.12, (255, 255, 246))]
col = np.stack([np.interp(e[..., 0], [p[0] for p in pts], [p[1][c] for p in pts]) for c in range(3)], -1)
disque = np.clip((1 - r) * N / 2 * RAYON + .5, 0, 1)
d = np.clip(r - 1, 0, None)
cote = lisse(-.55, .75, (-.76 * u + .65 * v) / np.maximum(r, 1e-3))  # le halo suit la lumière
halo = (.12 + .88 * cote) * (.55 * np.exp(-d / .035) + .24 * np.exp(-d / .12)) * lisse(1.30, 1.06, r)  # s'éteint avant le bord
al = disque + (1 - disque) * halo
rgb = (col * disque[..., None] + np.array([238, 226, 198]) * (1 - disque[..., None]) * halo[..., None]) / np.maximum(al, 1e-3)[..., None]
im = np.round(np.concatenate([np.clip(rgb, 0, 255), al[..., None] * 255], -1)).astype(np.uint8)
im[im[..., 3] == 0] = (238, 226, 198, 0)
assert max(im[:2, :, 3].max(), im[:, :2, 3].max()) == 0, "le halo touche le bord"
src = open(os.path.dirname(os.path.abspath(__file__)) + "/image_brume.py", encoding="utf-8").read()
o = {"np": np, "zlib": __import__("zlib"), "struct": __import__("struct")}
exec(src[src.index("def png("):src.index("\nim = ")], o)
o["png"](sys.argv[1], im)
print(sys.argv[1], im.shape)
