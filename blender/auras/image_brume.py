"""Fonds de brume R4 : des grains portés par un courant d'air simulé -> planche PNG transparente 1024 (4x4).
Usage (python de Blender, pour numpy) : python.exe image_brume.py croissant|filets sortie.png [graine] [grains]
croissant : nuage doux en C qui bouillonne ; filets : bouffée qui se plisse en fils d'énergie puis s'éteint."""
import struct
import sys
import zlib
import numpy as np

mode, sortie = sys.argv[1:3]
rng = np.random.default_rng(int(sys.argv[3]) if len(sys.argv) > 3 else 1)
tirage = np.random.default_rng(99)  # grains à part : la forme ne dépend que de la graine
M, C, L = int(sys.argv[4]) if len(sys.argv) > 4 else 2_000_000, 512, 256  # grains (400000 = brouillon rapide), case de calcul, grille des courants
f32 = np.float32

def champ(k0, pente):  # bruit lisse périodique : k0 = nombre de bosses sur la largeur
    k = np.hypot(*np.meshgrid(np.fft.fftfreq(L, 1 / L), np.fft.fftfreq(L, 1 / L)))
    f = np.fft.fft2(rng.standard_normal((L, L))) * (k / k0) * np.exp(-(k / k0) ** pente)
    g = np.fft.ifft2(f).real
    return g / g.std()

def pente_de(g):  # dérivées x et y, écart-type 1
    gx, gy = np.roll(g, -1, 1) - np.roll(g, 1, 1), np.roll(g, -1, 0) - np.roll(g, 1, 0)
    s = np.sqrt((gx ** 2 + gy ** 2).mean())
    return (gx / s).astype(f32), (gy / s).astype(f32)

def lire(g, x, y):  # valeur du champ sous chaque grain (domaine -1,6..1,6)
    u, v = (x + 1.6) * (L / 3.2), (y + 1.6) * (L / 3.2)
    i, j = np.floor(u).astype(np.int32), np.floor(v).astype(np.int32)
    a, b = (u - i).astype(f32), (v - j).astype(f32)
    i, j, i1, j1 = i % L, j % L, (i + 1) % L, (j + 1) % L
    return (g[j, i] * (1 - a) + g[j, i1] * a) * (1 - b) + (g[j1, i] * (1 - a) + g[j1, i1] * a) * b

def flou(d, s):  # flou gaussien, en pixels de la case de calcul
    k = np.fft.rfftfreq(C)[None, :] ** 2 + np.fft.fftfreq(C)[:, None] ** 2
    return np.fft.irfft2(np.fft.rfft2(d) * np.exp(-2 * (np.pi * s) ** 2 * k), s=(C, C))

def densite(x, y, p):  # nombre de grains par pixel, moyenne 1 = répartition égale
    return np.histogram2d(y, x, bins=C, range=[[-1, 1], [-1, 1]], weights=p)[0] * (C * C / M)

lisse = lambda a, b, v: (lambda t: t * t * (3 - 2 * t))(np.clip((v - a) / (b - a), 0, 1))
yy, xx = np.mgrid[0:C, 0:C]
bord = 1 - lisse(.86, .97, np.maximum(abs((xx + .5) / C * 2 - 1), abs((yy + .5) / C * 2 - 1)))  # rien au bord des cases

def remous(x, y, tours, tourne):  # un pas de courant d'air : tourbillons de plusieurs tailles + rotation lente
    u, v = -tourne * y, tourne * x
    for force, (gx, gy) in tours:
        u, v = u - force * lire(gy, x, y), v + force * lire(gx, x, y)
    return u, v

def grumeaux(x, y, bas, haut, *tailles):  # poids des grains : zones denses et zones vides
    g = sum(lire(champ(k, 2).astype(f32), x, y) / (n + 1) for n, k in enumerate(tailles))
    return lisse(bas, haut, g).astype(f32)

cases = []
if mode == "croissant":
    # arc ouvert à droite : gros ventre à gauche, une bouffée détachée en haut, une queue qui s'étire en bas
    masses = [(.50, 182, 32, .47, .15), (.12, 285, 14, .52, .10), (.22, 108, 24, .55, .10), (.08, 58, 12, .60, .06), (.08, 200, 60, .52, .22)]
    x, y = [], []
    for part, angle, ouvre, rayon, epais in masses:
        n = round(M * part)
        a, r = np.radians(angle + ouvre * tirage.standard_normal(n)), rayon + epais * tirage.standard_normal(n)
        x.append(r * np.cos(a)), y.append(r * np.sin(a))
    x, y = np.concatenate(x).astype(f32), np.concatenate(y).astype(f32)
    p = .15 + grumeaux(x, y, -1.1, 1.3, 4, 9, 18)
    tours = [(f, pente_de(champ(k, 2))) for f, k in ((.0030, 4), (.0021, 9), (.0013, 19))]
    for _ in range(14):  # déjà déchiré à la première étape
        u, v = remous(x, y, tours, 0)
        x, y = x + u, y + v
    for n in range(16):
        d = densite(x, y, p / p.mean())
        d = .55 * flou(d, 13) + .30 * flou(d, 5) + .15 * flou(d, 1.8)  # masse douce, volutes, un peu de fil
        cases.append(.75 * (1 - np.exp(-.26 * np.clip(d - .10, 0, None))))
        for _ in range(3):
            u, v = remous(x, y, tours, .005)
            x, y = x + u, y + v
else:
    # bouffée de départ ; chaque grain file ensuite vers des plis (plis = fils brillants)
    a, r = tirage.random(M) * 2 * np.pi, np.sqrt(tirage.random(M)) * .85
    x, y = (r * np.cos(a)).astype(f32), (r * np.sin(a)).astype(f32)
    p = np.exp(-(r / .36) ** 2).astype(f32) * (.04 + grumeaux(x, y, -.7, 1.2, 3.5, 8))
    p /= p.mean()
    plis = [(f, pente_de(champ(k, 2))) for f, k in ((.0175, 2.8), (.0085, 6), (.0036, 13))]
    ux, uy = (sum(f * lire(g[c], x, y) for f, g in plis) for c in (0, 1))
    tours = [(f, pente_de(champ(k, 2))) for f, k in ((.0050, 3.2), (.0026, 7), (.0013, 15))]
    for _ in range(9):
        u, v = remous(x, y, tours, 0)
        x, y = x + u, y + v
    for n in range(16):
        t = n / 15
        d = densite(x, y, p)
        d1 = flou(d, 1.3)
        seuil = 3.2 * lisse(.42, 1, t) ** 1.4  # à la fin, seuls les fils les plus denses restent
        aretes = 2.2 * np.clip(d1 - 1.05 * flou(d, 4.5), 0, None)  # lignes fines seules, sans les pâtés
        fin = lisse(.5, .85, t)
        d = ((.78 * d1 + .22 * flou(d, 8)) * (1 - fin) + aretes * fin) * lisse(seuil * .6 - .01, seuil * 1.5, flou(d, 2.6))
        al = (1 - np.exp(-(.13 + .13 * t) * np.clip(d - .1, 0, None))) ** 1.5  # voiles plus légers, fils toujours vifs
        cases.append(al * (1 - .7 * lisse(.78, 1.02, t)))
        for _ in range(3):
            u, v = remous(x, y, tours, .004)
            x, y = x + u + ux / 3, y + v + uy / 3

feuille = np.zeros((1024, 1024))
for n, c in enumerate(cases):
    c = (c * bord).reshape(256, 2, 256, 2).mean((1, 3))
    assert max(c[:2].max(), c[-2:].max(), c[:, :2].max(), c[:, -2:].max()) < .015  # pas de débordement entre étapes
    feuille[n // 4 * 256:n // 4 * 256 + 256, n % 4 * 256:n % 4 * 256 + 256] = c
    print(n + 1, "max %.2f couverture %.2f" % (c.max(), (c > .08).mean()))

def png(chemin, im):
    bloc = lambda n, d: struct.pack(">I", len(d)) + n + d + struct.pack(">I", zlib.crc32(n + d))
    lignes = b"".join(b"\0" + l.tobytes() for l in im)
    with open(chemin, "wb") as f:
        f.write(b"\x89PNG\r\n\x1a\n" + bloc(b"IHDR", struct.pack(">IIBBBBB", 1024, 1024, 8, 6, 0, 0, 0))
                + bloc(b"IDAT", zlib.compress(lignes, 9)) + bloc(b"IEND", b""))

im = np.full((1024, 1024, 4), 255, np.uint8)
im[..., 3] = np.round(np.clip(feuille, 0, 1) * 255)
png(sortie, im)
