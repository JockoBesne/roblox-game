"""Eau du bassin pour l'emote « Dragon de jade ».
GerbeJade1 (2048, 4x4, une fois) : couronne d'eau noire bordée de jade qui jaillit et retombe ; le bas de chaque case est la surface.
OndeJade1  (1024) : anneaux d'une onde, irréguliers, presque blancs (la fiche leur donne leur couleur).
Usage (Python de Blender, qui a numpy) : python image_gerbe.py"""
import os
import struct
import zlib

import numpy as np

ICI = os.path.dirname(os.path.abspath(__file__))

def png(nom, im):
    h, l = im.shape[:2]
    o = np.clip(im * 255 + .5, 0, 255).astype(np.uint8)
    brut = b"".join(b"\0" + o[y].tobytes() for y in range(h))
    bloc = lambda t, d: struct.pack(">I", len(d)) + t + d + struct.pack(">I", zlib.crc32(t + d))
    open(f"{ICI}/images/{nom}.png", "wb").write(b"\x89PNG\r\n\x1a\n" + bloc(b"IHDR", struct.pack(">IIBBBBB", l, h, 8, 6, 0, 0, 0)) + bloc(b"IDAT", zlib.compress(brut, 9)) + bloc(b"IEND", b""))
    print(nom, im.shape)

pas = lambda a, b, x: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1))

def gerbe(N=512):
    R = np.random.default_rng(8)
    # jets : doigts d'eau tout autour d'un anneau, chacun fait de gouttes de plus en plus rapides et petites
    X0, V, T = [], [], []
    for j in range(44):
        a = 2 * np.pi * (j + R.uniform(-.45, .45)) / 44
        # évasée comme une fleur : pied étroit, grands jets au milieu, courts et couchés sur les bords
        f, ecart = R.uniform(.70, 1.12) * (1 - .42 * abs(np.cos(a)) ** 1.5), R.uniform(.30, .72)
        cote, gros = R.normal(0, .13), R.uniform(.55, 1.1)  # chaque jet penche et grossit à sa façon
        for s in np.linspace(.10, 1, 34):
            X0.append((.135 * np.cos(a), .016 * np.sin(a)))
            V.append(((np.cos(a) * ecart * 1.05 + cote) * s + R.normal(0, .02), f * s * 1.62 + R.normal(0, .03)))
            T.append(.024 * gros * (1 - .74 * s) * R.uniform(.75, 1.3))
    for k in range(230):  # embruns
        a = R.uniform(0, 2 * np.pi)
        X0.append((.13 * np.cos(a), 0)), V.append((np.cos(a) * R.uniform(.1, .85), R.uniform(.6, 1.9))), T.append(R.uniform(.004, .009))
    X0, V, T = map(np.array, (X0, V, T))
    u, v = np.meshgrid((np.arange(N) + .5) / N - .5, 1 - (np.arange(N) + .5) / N)
    feuille = np.zeros((4 * N, 4 * N, 4))
    for k in range(16):
        t = .05 + k / 15 * 1.08
        x, y = X0[:, 0] + V[:, 0] * t, .045 + V[:, 1] * t - 1.55 * t * t
        r = T * (1 + .35 * t) * (1 - .55 * pas(.75, 1.15, t))
        D = np.zeros((N, N))
        for i in np.nonzero(y > .03)[0]:  # gouttes fondues : eau liquide et non poussière
            q = r[i]
            a, b = int((x[i] + .5) * N), int((1 - y[i]) * N)
            m = int(q * N * 3.2) + 2
            f = (slice(max(0, b - m), max(0, b + m)), slice(max(0, a - m), max(0, a + m)))
            vy = V[i, 1] - 3.1 * t
            al = 1 + min(1.2, abs(vy) * .8)  # étirée dans le sens de la chute
            c, s = np.array([V[i, 0], vy]) / (np.hypot(V[i, 0], vy) + 1e-6)
            dx, dy = u[f] - x[i], v[f] - y[i]
            D[f] += np.exp(-(((dx * c + dy * s) / al) ** 2 + (dx * s - dy * c) ** 2) / (q * q) * 1.1)
        D += .9 * np.exp(-((u / (.13 + .07 * t)) ** 2 + ((v - .04) / (.055 * (1 - .5 * t / 1.1))) ** 2))  # pied de la gerbe
        D *= pas(-.006, .006, v - .055 + .038 * np.sqrt(np.clip(1 - (u / .24) ** 2, 0, 1)))  # posé sur l'eau : bord arrondi
        al = pas(.42, .62, D)
        gy, gx = (q * N / 256 for q in np.gradient(D))
        bord = al * (1 - pas(.62, 1.5, D))
        lum = np.clip((gx - gy) / (np.hypot(gx, gy) + .02), 0, 1) * al  # lumière d'en haut à gauche
        noir, jade, clair = np.array([.01, .07, .075]), np.array([.20, .78, .58]), np.array([.88, 1, .95])
        col = noir + (jade - noir) * np.clip(bord * .75 + lum * .35, 0, 1)[..., None]
        col += (clair - col) * np.clip(bord * lum * 1.6, 0, 1)[..., None]
        al = al * (.90 + .10 * bord) * (1 - pas(.80, 1.13, t)) * pas(0, .02, v)
        al *= pas(.5, .47, abs(u)) * pas(1, .975, v)
        feuille[k // 4 * N:(k // 4 + 1) * N, k % 4 * N:(k % 4 + 1) * N] = np.dstack([np.clip(col, 0, 1), al])
    z = feuille[..., 3]
    for k in range(4):  # rien ne touche le haut ni les côtés d'une case
        assert max(z[k * N].max(), z[:, k * N].max(), z[:, (k + 1) * N - 1].max()) < .03, "touche le bord"
    png("GerbeJade1", feuille)

def onde(N=1024):
    u, v = np.meshgrid((np.arange(N) + .5) / N * 2 - 1, (np.arange(N) + .5) / N * 2 - 1)
    r, a = np.hypot(u, v), np.arctan2(v, u)
    al = np.zeros((N, N))
    for r0, l, f, ph in ((.90, .011, 1, .3), (.80, .007, .62, 2.1), (.66, .006, .42, 4.0), (.50, .005, .24, 5.2)):
        rr = r + .005 * np.sin(3 * a + ph) + .0025 * np.sin(5 * a - ph)
        irr = .62 + .38 * np.sin(3 * a + ph) * np.sin(5 * a - 2 * ph)
        al += f * irr * (np.exp(-((rr - r0) / l) ** 2) + .30 * np.exp(-(np.clip(r0 - rr, 0, 9) / (l * 7)) ** 1.2) * (rr < r0))
    al = np.clip(al, 0, 1) * pas(.985, .95, r)
    assert al[0].max() < .01
    png("OndeJade1", np.dstack([np.full((N, N), .94), np.ones((N, N)), np.full((N, N), .97), al]))

gerbe()
onde()
