# Images de l'effet Tempête d'aura (Controllers/AuraStormFx), calculées ici : de la lumière, sans contour ni aplat.
# Elles s'ajoutent à l'image du jeu (LightEmission) : ce qui est transparent ne se voit pas, ce qui est clair brille.
#   <python de Blender> art/cartes-bonus/effets/tempete.py        -> art/cartes-bonus/effets/tempete/*.png
# aura : colonne d'énergie, se répète de bas en haut (elle défile). vent : l'œil de la tempête, au sol. foudre : électricité au
# sol. onde : le souffle final. lueur : point de lumière (balles aspirées, étincelles, ombre au sol).
import os
import struct
import sys
import zlib
from concurrent.futures import ThreadPoolExecutor

import numpy as np

DOSSIER = os.path.join(os.path.dirname(os.path.abspath(__file__)), "tempete")
CHAUD = ((0.0, (150, 38, 6)), (0.25, (226, 88, 10)), (0.5, (255, 158, 28)), (0.75, (255, 212, 96)), (1.0, (255, 250, 226)))


def bruit(h, l, long_x, long_y, graine):  # brouillard qui se répète sur les bords ; grains de long_x par long_y points ; de 0 à 1
    fy, fx = np.fft.fftfreq(h)[:, None], np.fft.rfftfreq(l)[None]
    blanc = np.random.default_rng(graine).standard_normal((h, l))
    y = np.fft.irfft2(np.fft.rfft2(blanc) * np.exp(-((fx * long_x) ** 2 + (fy * long_y) ** 2) * 6), (h, l))
    return np.clip(0.5 + (y - y.mean()) / y.std() * 0.2, 0, 1)


def flou(x, r):
    fy, fx = np.fft.fftfreq(x.shape[0])[:, None], np.fft.rfftfreq(x.shape[1])[None]
    return np.fft.irfft2(np.fft.rfft2(x) * np.exp(-2 * (np.pi * r) ** 2 * (fx**2 + fy**2)), x.shape)


def lisse(x, a, b):
    u = np.clip((x - a) / (b - a), 0, 1)
    return u * u * (3 - 2 * u)


def chauffe(force, fond=1.0):  # force de 0 à 1 : braise, or, puis blanc
    force = np.clip(force, 0, 1)
    pas, couleurs = [c[0] for c in CHAUD], np.array([c[1] for c in CHAUD], float)
    rgb = np.stack([np.interp(force, pas, couleurs[:, k]) for k in range(3)], -1)
    return np.concatenate([rgb, (np.clip(force * 1.25, 0, 1) ** fond * 255)[..., None]], -1).astype(np.uint8)


def pris(champ, x, y):  # valeur du brouillard en x, y (en points), entre les points aussi
    h, l = champ.shape
    x0, y0 = np.floor(x).astype(int), np.floor(y).astype(int)
    u, v = x - x0, y - y0
    at = lambda i, j: champ[(y0 + j) % h, (x0 + i) % l]
    return (at(0, 0) * (1 - u) + at(1, 0) * u) * (1 - v) + (at(0, 1) * (1 - u) + at(1, 1) * u) * v


def aura():
    h, l = 512, 256
    x = np.linspace(-1, 1, l)[None] + 0 * np.zeros((h, 1))
    tord = (bruit(h, l, 50, 90, 1) - 0.5) * 0.5 + (bruit(h, l, 14, 40, 2) - 0.5) * 0.22
    bord = 0.66 + (bruit(h, l, 60, 36, 3) - 0.5) * 0.75  # le bord avance et recule : des langues
    dedans = lisse(bord - np.abs(x + tord), -0.05, 0.4)
    colonnes, lignes = np.meshgrid(np.arange(l), np.arange(h))
    fils = sum(p * lisse(pris(bruit(h, l, lx, ly, g), colonnes + tord * 60, lignes), 0.42, 0.88) for p, lx, ly, g in ((0.55, 9, 110, 4), (0.5, 4, 70, 14), (0.3, 2, 40, 24)))
    voile = bruit(h, l, 34, 60, 5)
    force = dedans * (0.12 + 0.3 * voile + 0.8 * fils)
    return chauffe(force * lisse(1 - np.abs(x), 0, 0.2), 1.15)


def rond(n):
    y, x = np.mgrid[0:n, 0:n] * 2 / (n - 1) - 1
    return np.hypot(x, y), np.arctan2(y, x)


def vent():
    r, a = rond(1024)
    enroule = 2.1 * np.log(np.maximum(r, 0.02))
    tour = (a + enroule) / (2 * np.pi)  # constant le long d'un bras
    voile = pris(bruit(512, 1024, 30, 60, 5), tour * 1024, np.log(np.maximum(r, 0.02)) * 300)
    fins = pris(bruit(512, 1024, 5, 110, 6), tour * 1024, np.log(np.maximum(r, 0.02)) * 210)
    bras = 0.5 + 0.5 * np.cos(3 * (a + enroule) + 5 * (voile - 0.5))
    force = bras**1.6 * (0.18 + 0.5 * voile) + bras * lisse(fins, 0.56, 0.9) * 0.75
    return chauffe(force * lisse(r, 0.09, 0.22) * (1 - lisse(r, 0.62, 0.99)), 1.2)


def foudre():
    n, hasard = 1024, np.random.default_rng(11)
    trace = np.zeros((n, n))

    def branche(p, angle, long, force, niveau):
        pas = 7.0
        for i in range(int(long / pas)):
            angle += hasard.normal(0, 0.34)
            vise = np.arctan2(p[1] - n / 2, p[0] - n / 2)  # toujours vers le dehors
            angle += 0.16 * np.angle(np.exp(1j * (vise - angle)))
            q = p + pas * np.array([np.cos(angle), np.sin(angle)])
            for u in np.linspace(0, 1, 10):
                x, y = (p + (q - p) * u).astype(int)
                if 0 <= x < n and 0 <= y < n:
                    trace[y, x] = max(trace[y, x], force * (1 - 0.75 * i * pas / long))
            p = q
            if niveau < 3 and hasard.random() < 0.085:
                branche(p, angle + hasard.choice([-1, 1]) * hasard.uniform(0.4, 0.9), long * hasard.uniform(0.25, 0.5), force * 0.6, niveau + 1)

    for i in range(7):
        a = 2 * np.pi * (i + hasard.uniform(-0.25, 0.25)) / 7
        branche(np.array([n / 2 + 60 * np.cos(a), n / 2 + 60 * np.sin(a)]), a, hasard.uniform(330, 450), 1.0, 0)
    force = flou(trace, 1.3) * 3.6 + flou(trace, 5) * 4.5 + flou(trace, 20) * 6
    r, _ = rond(n)
    return chauffe(force * (1 - lisse(r, 0.85, 0.99)), 1.0)


def onde():
    r, a = rond(1024)
    tour = (a / (2 * np.pi)) * 1024
    fines = pris(bruit(256, 1024, 2.2, 160, 8), tour, r * 120)
    larges = pris(bruit(256, 1024, 26, 200, 18), tour, r * 120)
    force = 0
    for recul, large, poids, g in ((0.0, 0.012, 0.8, 9), (0.035, 0.02, 0.45, 10), (0.09, 0.03, 0.3, 12)):  # trois fronts qui se suivent
        front = r + recul + 0.07 * (pris(bruit(64, 1024, 22, 60, g), tour, 0 * r) - 0.5)
        force = force + poids * np.exp(-(((front - 0.9) / large) ** 2)) * (0.35 + 0.9 * larges)
    traine = np.clip(r / 0.9, 0, 1) ** 5 * (1 - lisse(r, 0.88, 0.95))
    return chauffe(force + traine * (0.08 + 0.35 * larges + 0.7 * lisse(fines, 0.52, 0.9)), 1.1)


def lueur():
    r, _ = rond(128)
    force = np.exp(-((r / 0.16) ** 2)) + 0.45 * np.exp(-((r / 0.42) ** 2))
    alpha = np.clip(force, 0, 1) * (1 - lisse(r, 0.75, 1))
    return np.concatenate([np.full((128, 128, 3), 255.0), alpha[..., None] * 255], -1).astype(np.uint8)  # blanche : la couleur vient du jeu


def ecrire(nom, rgba):
    h, l = rgba.shape[:2]
    lignes = b"".join(b"\0" + rgba[i].tobytes() for i in range(h))
    bloc = lambda t, d: struct.pack(">I", len(d)) + t + d + struct.pack(">I", zlib.crc32(t + d))
    with open(os.path.join(DOSSIER, nom + ".png"), "wb") as f:
        f.write(b"\x89PNG\r\n\x1a\n" + bloc(b"IHDR", struct.pack(">IIBBBBB", l, h, 8, 6, 0, 0, 0)) + bloc(b"IDAT", zlib.compress(lignes, 9)) + bloc(b"IEND", b""))


if __name__ == "__main__":
    os.makedirs(DOSSIER, exist_ok=True)
    demandes = sys.argv[1:] or ["aura", "vent", "foudre", "onde", "lueur"]
    with ThreadPoolExecutor(5) as equipe:
        list(equipe.map(lambda nom: ecrire(nom, globals()[nom]()), demandes))
