"""Cercle de la King's Aura, version 2 : une plaque d'onyx ciselée d'or, comme la couronne vue d'en haut ; laque rubis.
Coeur : six lames de la couronne et des lauriers. Bord : rinceau entre deux cordelettes, douze rubis, pointes de la couronne au dehors.
Usage : python cercle_royal.py masques coeur|bord dossier      (Pillow)
        <python de Blender> cercle_royal.py graver coeur|bord dossier images      (numpy, bpy)"""
import math
import os
import sys

def dessiner(nom, dossier):
    import cercles_epiques as c
    from cercles_epiques import P, anneau, arc, cercle, cos, d, dl, forme, fuseau, ligne, repere, rond, sin, C, R
    from PIL import Image
    def cordon(r, n, h=.0095):
        cercle(r, h * R / 2 + 3, 0, d), cercle(r, h * R / 2, 0, dl)
        for k in range(n):
            fuseau([P(r + h * (2 * t / 8 - 1), 360 / n * (k + .95 * t / 8)) for t in range(9)], 4.8, 255, d, .3)
    demi = lambda t: (1 - t) ** .8 * (.72 + .56 * math.sin(math.pi * min(1, t * 1.6 + .15)))
    def lame(a, r, h, l, bord=.011, fente=True):
        L = repere(r, a)
        tour = lambda e, t0=0, t1=1: [L(s * max(0, demi(t) * l - e), h * t) for s, q in ((1, range(41)), (-1, range(40, -1, -1))) for t in (t0 + (t1 - t0) * k / 40 for k in q)]
        forme(tour(-.006), vide=True), forme(tour(0)), forme(tour(bord, .03, .80), sur=d, v=0)
        if fente:
            f = lambda e: [L(s * (l * .17 * math.sin(math.pi * t ** .62) + e), h * (.20 + .56 * t)) for s, q in ((1, range(31)), (-1, range(30, -1, -1))) for t in (k / 30 for k in q)]
            forme(f(.006)), forme(f(0), v=0), forme(f(0), sur=dl)
            for s in (-1, 1):
                for t in (.10, .24, .38):
                    x = demi(t) * l - bord
                    fuseau([L(s * (x - x * .62 * u), h * (t + .16 * u ** 1.6)) for u in (k / 10 for k in range(11))], 3.2, 255, d, .3)
        else:
            for t in (.14, .30, .46):
                for s in (-1, 1):
                    fuseau([L(s * (demi(t) * l - bord) * u, h * (t + .10 * u)) for u in (k / 8 for k in range(9))], 2.6, 255, d, .4)
            fuseau([L(0, h * t / 20) for t in range(1, 16)], 3.5, 255, d, .5)
    def feuille(L, x, y, a, l, w):
        g = [(l * t, w * math.sin(math.pi * t ** .8)) for t in (k / 10 for k in range(11))]
        q = lambda u, v: L(x + u * cos(a) - v * sin(a), y + u * sin(a) + v * cos(a))
        forme([q(u, v) for u, v in g] + [q(u, -v) for u, v in g[::-1]])
        ligne([q(l * .12, 0), q(l * .8, 0)], 1.2, 60)
    def rubis(r, a, h, l):
        L = repere(r, a)
        g = lambda e: [L(l * e * cos(45 * k), h * e * sin(45 * k)) for k in range(8)]
        forme(g(1.45), vide=True), forme(g(1.36)), forme(g(1.06), v=0), forme(g(1), sur=dl)
        forme(g(.52), 1.6, 235)
        for k in range(8):
            ligne([L(l * e * cos(45 * k), h * e * sin(45 * k)) for e in (.52, 1)], 1.2, 190)
    if nom == "coeur":
        rond((C, C), .70, vide=True)
        for k in range(120):  # rayons gravés sous les lames
            fuseau([P(q, k * 3) for q in (.36, .42, .48, .54 + .06 * (k % 5 == 0))], 1.8, 120, d, .5)
        for i in range(6):
            a = i * 60 + 30
            for s in (-1, 1):  # laurier : une branche de chaque côté, qui se rejoignent
                fuseau([P(.60 - .0009 * (u - 3) ** 2, a + s * (22 - u * 2)) for u in range(0, 11)], 3, 255, d, .4)
                for u in range(1, 10):
                    L, t = repere(.60 - .0009 * (u - 3) ** 2, a + s * (22 - u * 2)), 1 - u * .045
                    for v in (-1, 1):
                        feuille(L, 0, 0, 90 + s * 90 - s * v * 34 if s > 0 else v * 34, .050 * t, .0085 * t)
            rubis(.585, a, .026, .019)
        for i in range(6):
            lame(i * 60 + 30, .375, .165, .036, .008, False)
            lame(i * 60, .375, .290, .064)
        rond((C, C), .385, vide=True), cordon(.374, 96)
        for k in range(72):
            fuseau([P(.300 + .012 * (k % 6 == 0), k * 5), P(.330, k * 5), P(.352, k * 5)], 2.4, 200, d, .5)
        cercle(.358, 3), cercle(.290, 2.4, 220), cercle(.272, 5), cercle(.255, 1.6, 170)
        cercle(.690, 6), cercle(.670, 2.2, 210)
    else:
        anneau(.725, .905)
        for i in range(12):
            a = i * 30
            for k in range(2):  # rinceau : une onde et ses volutes, entre deux rubis
                s, b = (1 if k else -1), a + 5 + k * 10
                fuseau([P(.815 + s * .030 * math.sin(math.pi * u / 20), b + 10 * u / 20) for u in range(21)], 4.2, 255, d, .7)
                L = repere(.815 + s * .010, b + 5)
                v = [(.034 * (1 - t) ** .7 * math.cos(5.2 * t), -s * .030 * (1 - t) ** .7 * math.sin(5.2 * t)) for t in (j / 30 for j in range(29))]
                fuseau([L(x, y) for x, y in v], 3.6, 255, d, .5)
                feuille(L, -.012, s * .016, 180 + s * 40, .036, .008), feuille(L, .012, s * .016, -s * 40, .036, .008)
        for r0, r1 in ((.725, .755), (.875, .905)):
            for q in (d, dl):
                q.ellipse([C - r1 * R, C - r1 * R, C + r1 * R, C + r1 * R], outline=0, width=round((r1 - r0) * R))
            cordon((r0 + r1) / 2, 180)
            cercle(r0 + .002, 4), cercle(r1 - .002, 4)
        for i in range(12):
            lame(i * 30 + 15, .903, .055, .017, .005, False)
            lame(i * 30, .903, .092, .027, .007, False)
            rubis(.815, i * 30, .043, .026)
        cercle(.905, 5)
    Image.merge("RGB", [x.resize((2048, 2048), Image.LANCZOS) for x in (c.plaque, c.metal, c.laque)]).save(f"{dossier}/royal_{nom}.png")

def graver(nom, dossier, images):
    """Relief éclairé de façon rasante, toujours dans le même sens autour du cercle : il peut donc tourner. (Méthode de cercle_japonais.py.)"""
    import bpy
    import numpy as np
    q = bpy.data.images.load(f"{os.path.abspath(dossier)}/royal_{nom}.png")
    q.colorspace_settings.name = "Non-Color"
    n = q.size[0]
    a = np.zeros(n * n * 4, np.float32)
    q.pixels.foreach_get(a)
    p, m, l = (a.reshape(n, n, 4)[::-1, :, i] for i in range(3))
    f = np.fft.rfftfreq(n)[None, :] ** 2 + np.fft.fftfreq(n)[:, None] ** 2
    flou = lambda x, s: np.fft.irfft2(np.fft.rfft2(x) * np.exp(-2 * math.pi ** 2 * s * s * f), (n, n))
    y, x = np.mgrid[0:n, 0:n] - (n - 1) / 2
    ray, ang = np.hypot(x, y) + 1e-6, np.arctan2(y, x)
    k = 6 if nom == "coeur" else 12
    use = sum(np.sin(k * j * ang + c1 + ray / n * c2) / j for j, c1, c2 in ((1, .4, 40), (2, 2.1, -65), (3, 4.0, 90), (5, 1.0, -120))) / 2.1
    h = 1.6 * flou(m, 2.2) + 1.1 * flou(m, 5) + .6 * flou(l, 4)
    gy, gx = np.gradient(h)
    rad, tan = (gx * x + gy * y) / ray, (-gx * y + gy * x) / ray
    lum = -(rad * .8 + tan * .6)
    creux = np.clip(flou(m, 9) - .25 * m, 0, 1)
    cote = lambda v, *c: np.stack([np.interp(v, [e[0] for e in c], [e[1][i] / 255 for e in c]) for i in range(3)], -1)
    onyx = cote(np.clip(.34 + 1.1 * lum - .35 * creux + .07 * use, 0, 1), (0, (6, 1, 3)), (.4, (26, 8, 14)), (1, (96, 34, 40)))
    dore = cote(np.clip(.50 + 2.5 * lum + .13 * use, 0, 1), (0, (62, 22, 6)), (.35, (164, 92, 24)), (.68, (238, 172, 66)), (1, (255, 238, 178)))
    laque = cote(np.clip(.42 + 1.3 * lum + .20 * use + .30 * (flou(l, 14) - .5), 0, 1), (0, (58, 0, 10)), (.45, (158, 4, 28)), (.8, (232, 22, 44)), (1, (255, 110, 100)))
    c = onyx + (laque - onyx) * l[..., None]
    c = c + (dore - c) * m[..., None]
    c += .22 * flou(l, 12)[..., None] * np.array([.95, .06, .08])
    alpha = np.clip(np.maximum(np.maximum(p, np.clip(flou(np.maximum(m, l), 4) * 2.2, 0, 1) * .92), np.maximum(m, l)), 0, 1)
    c = np.where(alpha[..., None] > .02, np.clip(c, 0, 1), np.array([30, 8, 8]) / 255)
    s = np.concatenate([c, alpha[..., None]], 2).reshape(n // 2, 2, n // 2, 2, 4).mean((1, 3))
    assert s[[0, -1]][..., 3].max() < .03 and s[:, [0, -1], 3].max() < .03, "le cercle touche le bord"
    q = bpy.data.images.new("s", n // 2, n // 2, alpha=True)
    q.pixels.foreach_set(s[::-1].astype(np.float32).ravel())
    q.filepath_raw, q.file_format = f"{os.path.abspath(images)}/CercleRoi{nom.capitalize()}1.png", "PNG"
    q.save()

if __name__ == "__main__":
    dessiner(*sys.argv[2:4]) if "masques" in sys.argv else graver(*sys.argv[sys.argv.index("graver") + 1:][:3])
