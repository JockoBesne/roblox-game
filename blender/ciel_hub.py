"""Ciel « anime » du hub : peint les six images d'un Sky Roblox (cumulus à ombres lilas, horizon rosé).
Usage (le Python de Blender a numpy) :
  "C:/Program Files/Blender Foundation/Blender 5.3/5.3/python/bin/python.exe" blender/ciel_hub.py art/ciel [apercu.png]
Raccords relevés sur le ciel par défaut de Roblox : en tournant à droite, ft (-Z) > lf (+X) > bk (+Z) > rt (-X)."""
import struct
import sys
import zlib
from multiprocessing import Pool

import numpy as np

N = 1024  # côté d'une image, calculée en double puis réduite
SOLEIL = np.array([-0.475, 0.823, 0.313])  # Lighting:GetSunDirection() dans le hub (ClockTime 14)
FACES = {  # devant, droite, haut
    "ft": ((0, 0, -1), (1, 0, 0), (0, 1, 0)),
    "lf": ((1, 0, 0), (0, 0, 1), (0, 1, 0)),
    "bk": ((0, 0, 1), (-1, 0, 0), (0, 1, 0)),
    "rt": ((-1, 0, 0), (0, 0, -1), (0, 1, 0)),
    "up": ((0, 1, 0), (0, 0, -1), (1, 0, 0)),
    "dn": ((0, -1, 0), (0, 0, -1), (-1, 0, 0)),
}
# Hauteur dans le ciel (degrés) : couleur
DEGRADE = [(-90, "CFC6F2"), (-25, "DDD6F8"), (-6, "F3E6F4"), (0, "FFE9DF"), (5, "E3F1FB"), (13, "A5DEFC"),
           (28, "58B4F7"), (50, "2B86EA"), (90, "1A5CCB")]
# Nuages : azimut (0 = face aux portails, vers la droite), hauteur de la base, largeur, hauteur/largeur, graine
NUAGES = [
    (-36, 3, 40, 0.58, 3), (31, 8, 24, 0.42, 8), (2, 21, 13, 0.32, 5),
    (88, 3, 42, 0.55, 12), (136, 10, 22, 0.40, 14), (184, 3, 42, 0.58, 17), (264, 4, 34, 0.50, 30),
]
# Chapelet lointain au ras de l'horizon : pâle, serré, il cache la ligne d'horizon
NUAGES += [(i * 20 + (i * 37) % 9, -5.5 + (i * 5) % 3, 25 + (i * 7) % 8, 0.24 + 0.03 * (i % 4), 40 + i % 5) for i in range(18)]


def rgb(h):
    return np.array([int(h[i : i + 2], 16) for i in (0, 2, 4)]) / 255


def pas(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def bruit(x, y, graine):
    """Bruit lisse, entre -1 et 1."""
    t = np.random.default_rng(graine).uniform(-1, 1, (256, 256))
    i, j = np.floor(x).astype(int), np.floor(y).astype(int)
    fx, fy = pas(0, 1, x - i), pas(0, 1, y - j)
    g = lambda a, b: t[(j + b) % 256, (i + a) % 256]
    return (g(0, 0) * (1 - fx) + g(1, 0) * fx) * (1 - fy) + (g(0, 1) * (1 - fx) + g(1, 1) * fx) * fy


def boules(alea, ratio):
    """Chou-fleur : de grosses boules sur la base, couvertes de plus petites, elles-mêmes couvertes de plus petites."""
    total = []
    for x in np.linspace(-0.40, 0.40, 9):
        haut = ratio * max(0.16, (1 - (x / 0.46) ** 2) * alea.uniform(0.45, 1.0))
        r = min(0.12, haut * 0.55) * alea.uniform(0.85, 1.15)
        for y in np.arange(r * 0.35, max(haut - r, r * 0.36), r * 0.8):
            total.append((x + alea.normal(0, 0.018), y, alea.normal(0, 0.03), r * (1 - 0.35 * y / max(haut, r))))
    niveau = total
    for combien, taille in ((9, 0.46), (8, 0.42)):
        petites = []
        for x, y, z, r in niveau:
            for _ in range(combien):
                a, h = alea.uniform(-0.25, np.pi + 0.25), alea.uniform(-0.1, 1)
                c = np.sqrt(max(0, 1 - h * h))
                petites.append((x + r * c * np.cos(a) * 0.86, y + r * c * np.sin(a) * 0.86, z + r * h * 0.86,
                                r * taille * alea.uniform(0.6, 1.15)))
        total, niveau = total + petites, petites
    return total


def nuage(ratio, graine, lumiere, L):
    """Image (couleur, opacité) d'un nuage large de 1 ; lumiere = vers le soleil (droite, haut, vers nous)."""
    H = int(L * (ratio + 0.24))
    px = 1 / L
    X, Y = np.meshgrid((np.arange(L) + 0.5) * px - 0.5, (H - np.arange(H) - 0.5) * px - 0.12)
    # contour un peu tremblé : sinon on voit des ronds parfaits
    Xd = X + 0.007 * bruit(X * 26, Y * 26, graine) + 0.0028 * bruit(X * 75, Y * 75, graine + 1)
    Yd = Y + 0.007 * bruit(X * 26, Y * 26, graine + 2) + 0.0028 * bruit(X * 75, Y * 75, graine + 3)
    Z = np.full((H, L), -9.0)
    for x, y, z, r in boules(np.random.default_rng(graine), ratio):
        a, b = int((x - r + 0.49) * L) - 8, int((x + r + 0.51) * L) + 8
        c, d = int(H - (y + r + 0.13) * L) - 8, int(H - (y - r + 0.11) * L) + 8
        s = (slice(max(c, 0), max(d, 0)), slice(max(a, 0), max(b, 0)))
        q = r * r - (Xd[s] - x) ** 2 - (Yd[s] - y) ** 2
        Z[s] = np.maximum(Z[s], np.where(q > 0, z + np.sqrt(np.maximum(q, 0)), -9))
    plein = Z > -8
    F = np.where(plein, Z, 0)

    def flou(m, k):
        for axe in (0, 1):
            for _ in range(2):
                c = np.cumsum(np.pad(m, [(k + 1, k) if i == axe else (0, 0) for i in (0, 1)], mode="edge"), axe)
                m = (np.take(c, range(2 * k + 1, c.shape[axe]), axe) - np.take(c, range(c.shape[axe] - 2 * k - 1), axe)) / (2 * k + 1)
        return m

    def relief(k):
        poids = flou(plein * 1.0, k) + 1e-6
        S = flou(F, k) / poids
        gy, gx = np.gradient(S, px)
        n = np.stack([-gx, gy, np.ones_like(gx)], -1)
        return n / np.linalg.norm(n, axis=-1, keepdims=True), S

    # deux reliefs : les grandes masses (décident ombre ou lumière) et les petites bosses (le détail)
    gros, S = relief(L // 38)
    fin, _ = relief(max(2, L // 300))
    creux = np.clip((S - F) * 18, 0, 1) * plein
    haut = np.clip(Y / ratio, 0, 1)
    v = 0.70 * (gros @ lumiere) + 0.30 * (fin @ lumiere) + 0.42 * (haut - 0.45) - 0.25 * creux
    # peint en aplats, bords à peine fondus : c'est ce qui fait « anime »
    c = rgb("8FA3E3") + 0 * v[..., None]
    for seuil, doux, teinte in ((0.02, 0.10, "AFBDF0"), (0.26, 0.07, "D3D8FA"), (0.46, 0.05, "FBF3F6"), (0.74, 0.06, "FFFDF4")):
        c = c + (rgb(teinte) - c) * pas(seuil - doux, seuil + doux, v)[..., None]
    a = flou(plein * 1.0, 1)
    # base plate qui se dissout en brume
    a = a * pas(-0.045, 0.05, Y + 0.022 * bruit(X * 9, Y * 3, graine + 4))
    c = c + (rgb("DCE4FB") - c) * (0.55 * (1 - pas(0.0, 0.16, Y)))[..., None]
    return c, a


def direction(az, el):
    az, el = np.radians(az), np.radians(el)
    return np.array([np.sin(az) * np.cos(el), np.sin(el), -np.cos(az) * np.cos(el)])


def lire(img, x, y):
    """Lecture lissée de img aux pixels (x, y), déjà dans l'image."""
    h, w = img.shape[:2]
    x, y = np.clip(x, 0, w - 1.001), np.clip(y, 0, h - 1.001)
    i, j = x.astype(int), y.astype(int)
    fx, fy = x - i, y - j
    if img.ndim == 3:
        fx, fy = fx[..., None], fy[..., None]
    return (img[j, i] * (1 - fx) + img[j, i + 1] * fx) * (1 - fy) + (img[j + 1, i] * (1 - fx) + img[j + 1, i + 1] * fx) * fy


def preparer():
    liste = []
    for az, el, large, ratio, graine in NUAGES:
        el += np.degrees(np.arctan(ratio * np.tan(np.radians(large / 2))))  # el : de la base au milieu du nuage
        f = direction(az, el)
        r = np.array([np.cos(np.radians(az)), 0, np.sin(np.radians(az))])
        u = np.cross(r, f)
        lum = np.array([SOLEIL @ r, SOLEIL @ u, -(SOLEIL @ f)])
        lum = lum * (1, 1, 0.6) + (0, 0.1, 0.25)  # un peu de lumière de face, même à contre-jour
        liste.append((f, r, u, 2 * np.tan(np.radians(large / 2)), ratio, el, *nuage(ratio, graine, lum / np.linalg.norm(lum), int(large * 27))))
    return liste


def ciel(D, nuages):
    """Couleur du ciel dans les directions D (…, 3), unitaires."""
    el = np.degrees(np.arcsin(np.clip(D[..., 1], -1, 1)))
    e, t = [p[0] for p in DEGRADE], np.array([rgb(p[1]) for p in DEGRADE])
    c = np.stack([np.interp(el, e, t[:, k]) for k in range(3)], -1)
    # halo chaud autour du soleil
    c = c + (rgb("FFF6DC") - c) * (0.55 * np.clip(D @ SOLEIL, 0, 1) ** 26)[..., None]
    # voiles fins en altitude : bandes étirées, vues sur un plafond plat (donc sans raccord ni pincement)
    p = 1 / np.maximum(D[..., 1], 0.12)
    x, y = D[..., 0] * p, D[..., 2] * p
    x, y = x * 0.8 + y * 0.6 + 100, y * 0.8 - x * 0.6 + 100
    y = y + 0.22 * bruit(x * 0.9, y * 0.9, 61)
    trait = 0.5 * bruit(x * 0.7, y * 11, 62) + 0.5 * bruit(x * 1.5, y * 27, 63)
    voile = pas(0.12, 0.62, trait) * pas(0.05, 0.55, bruit(x * 0.75, y * 0.75, 64)) * pas(16, 30, el)
    c = c + (1 - c) * (0.6 * voile)[..., None]
    for f, r, u, large, ratio, centre, img, alpha in sorted(nuages, key=lambda n: -n[5]):
        k = D @ f
        ok = k > 0.3
        if not ok.any():
            continue
        X, Y = (D[ok] @ r) / k[ok] / large, (D[ok] @ u) / k[ok] / large + ratio / 2
        H, L = alpha.shape
        px, py = (X + 0.5) * L - 0.5, H - (Y + 0.12) * L - 0.5
        dans = (px > 1) & (px < L - 2) & (py > 1) & (py < H - 2)
        if not dans.any():
            continue
        a = np.zeros_like(X)
        a[dans] = lire(alpha, px[dans], py[dans])
        teinte = np.zeros(X.shape + (3,))
        teinte[dans] = lire(img, px[dans], py[dans])
        # perspective aérienne : plus c'est bas, plus ça prend la couleur de l'horizon
        teinte = teinte + (rgb("EAF0FD") - teinte) * (0.6 * (1 - pas(0, 17, el[ok])))[..., None]
        c[ok] += (teinte - c[ok]) * a[..., None]
    return np.clip(c, 0, 1)


def png(chemin, im):
    # léger tramage : évite les marches dans le dégradé
    im = np.clip(im * 255 + np.random.default_rng(1).uniform(-0.5, 0.5, im.shape[:2] + (1,)), 0, 255).round().astype(np.uint8)
    h, w = im.shape[:2]
    brut = np.concatenate([np.zeros((h, 1), np.uint8), im.reshape(h, -1)], 1).tobytes()
    bloc = lambda t, d: struct.pack(">I", len(d)) + t + d + struct.pack(">I", zlib.crc32(t + d))
    open(chemin, "wb").write(b"\x89PNG\r\n\x1a\n" + bloc(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 2, 0, 0, 0))
                             + bloc(b"IDAT", zlib.compress(brut, 6)) + bloc(b"IEND", b""))


def rendre(f, r, u, w, h, tan, nuages, lignes=slice(None)):
    X, Y = np.meshgrid(((np.arange(w) + 0.5) / w * 2 - 1) * tan, (1 - (np.arange(h)[lignes] + 0.5) / h * 2) * tan * h / w)
    D = np.asarray(f, float) + X[..., None] * np.asarray(r, float) + Y[..., None] * np.asarray(u, float)
    return ciel(D / np.linalg.norm(D, axis=-1, keepdims=True), nuages)


def face(nom, nuages):
    f, r, u = FACES[nom]
    im = np.concatenate([bande.reshape(-1, 2, N, 2, 3).mean((1, 3)) for bande in (rendre(f, r, u, N * 2, N * 2, 1, nuages, slice(k, k + 256)) for k in range(0, N * 2, 256))])
    png(f"{sys.argv[1]}/ciel_{nom}.png", im)
    return im


def main():
    nuages = preparer()
    if len(sys.argv) > 2:  # quatre vues comme en jeu (70° de haut), pour juger sans Studio
        vues = []
        for az in (0, 90, 180, 270):
            f = direction(az, 14)
            r = np.array([np.cos(np.radians(az)), 0, np.sin(np.radians(az))])
            vues.append(rendre(f, r, np.cross(r, f), 960, 540, 1.2, nuages))
        png(sys.argv[2], np.concatenate([np.concatenate(vues[:2], 1), np.concatenate(vues[2:], 1)], 0))
        if sys.argv[1] == "-":
            return
    with Pool(3) as p:
        im = dict(zip(FACES, p.starmap(face, [(nom, nuages) for nom in FACES])))
    # contrôle : les douze arêtes du cube se touchent sans saut de couleur
    t = [(im[a][:, -1], im[b][:, 0]) for a, b in (("ft", "lf"), ("lf", "bk"), ("bk", "rt"), ("rt", "ft"))]
    up, dn = im["up"], im["dn"]
    t += [(im["rt"][0], up[-1]), (im["ft"][0], up[::-1, -1]), (im["bk"][0], up[:, 0]), (im["lf"][0], up[0, ::-1])]
    t += [(im["rt"][-1], dn[0]), (im["ft"][-1], dn[:, -1]), (im["bk"][-1], dn[::-1, 0]), (im["lf"][-1], dn[-1, ::-1])]
    ecarts = [float(np.abs(a - b).mean() * 255) for a, b in t]
    assert max(ecarts) < 3, f"raccord visible : {ecarts}"
    print("raccords OK, écart maximal", round(max(ecarts), 2), "sur 255")


if __name__ == "__main__":
    main()
