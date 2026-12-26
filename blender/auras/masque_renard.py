"""MasqueRenard1 (1024, 4x4, en boucle) : masque de renard en porcelaine, relief calculé, traits de laque rouge, crinière de feu.
Usage (python de Blender, pour numpy) : python.exe masque_renard.py dossier"""
import os
import sys
from concurrent.futures import ProcessPoolExecutor

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from communes_images import fini
from eclipse_images import lisse, melange, plan, png, poser, vide

hx = lambda h: np.array([int(h[i:i + 2], 16) for i in (0, 2, 4)]) / 255
IVOIRE, OMBRE, LAQUE, NOIR, FEU, BRAISE, OR = (hx(h) for h in ("fff4e2", "8a5a4c", "d8200c", "140607", "ff5a18", "ffc27a", "ffb23c"))

def bosse(x, y, cx, cy, rx, ry, tour=0.0):
    c, s = np.cos(np.radians(tour)), np.sin(np.radians(tour))
    u, v = ((x - cx) * c + (y - cy) * s) / rx, ((y - cy) * c - (x - cx) * s) / ry
    return np.exp(-(u * u + v * v))

def segment(x, y, a, b, w0, w1):
    """> 0 dans un trait effilé de a (largeur w0) à b (largeur w1)."""
    d = np.array(b, float) - a
    t = np.clip(((x - a[0]) * d[0] + (y - a[1]) * d[1]) / (d @ d), 0, 1)
    return w0 + (w1 - w0) * t - np.hypot(x - a[0] - d[0] * t, y - a[1] - d[1] * t)

def masque(k):
    n, q = 512, k / 16
    x, y, _, _ = plan(n)
    X = abs(x)
    # contour : joues larges, museau fin, deux oreilles dressées
    larg = np.interp(y, [-.60, -.55, -.44, -.28, -.08, .12, .28, .38], [0, .07, .12, .20, .36, .42, .35, .16])
    tete = np.minimum((larg - X) * 1.0, np.minimum(y + .60, .40 - y))
    oreille = np.minimum(np.minimum((.74 - y) * .55 - abs(X - .30 - .10 * (y - .3)) * 1.0 - .085 * (y > 9), y - .10), .5)
    f = np.maximum(tete, oreille)
    al = lisse(-.004, .010, f)
    # relief : front bombé, arcades, museau, creux des oreilles
    h = .30 * np.sqrt(np.clip(f / .22, 0, 1)) + .16 * bosse(X, y, 0, .20, .26, .20) + .30 * bosse(X, y, 0, -.34, .085, .26) + .10 * bosse(X, y, .27, -.02, .12, .12) + .07 * bosse(X, y, .20, .16, .16, .035, 24)
    h -= .13 * bosse(X, y, .185, .045, .10, .040, 28) + .20 * bosse(X, y, .335, .46, .060, .14, -10)
    gy, gx = np.gradient(h, 2 / n)
    nz = 1 / np.sqrt(1 + (gx * .9) ** 2 + (gy * .9) ** 2)
    nx, ny = -gx * .9 * nz, gy * .9 * nz
    lum = np.clip(-.42 * nx + .55 * ny + .72 * nz, 0, 1)
    refl = np.clip(-.30 * nx + .42 * ny + .857 * nz, 0, 1) ** 40
    col = melange(OMBRE, IVOIRE, lisse(.12, .86, lum))
    # peinture : tout est tracé d'un côté, l'autre est son reflet
    laque = np.full_like(x, -1.0)
    for a, b, w0, w1 in (((.075, -.02), (.33, .19), .008, .026), ((.33, .19), (.36, .27), .026, .003), ((.17, -.10), (.36, -.13), .016, .002), ((.15, -.17), (.31, -.23), .014, .002), ((.12, -.24), (.24, -.33), .011, .002),
                         ((.0, .14), (.0, .30), .004, .030), ((.05, .20), (.10, .33), .004, .017)):
        laque = np.maximum(laque, segment(X, y, a, b, w0, w1))
    creux = np.minimum((.66 - y) * .50 - abs(X - .315 - .08 * (y - .3)) - .035, y - .27)
    laque = np.maximum(laque, creux)
    im = poser(vide(n), melange(IVOIRE, LAQUE, 0 * x), 0 * x)
    # crinière de feu : langues effilées qui ondulent, et gouttes de feu qui s'en détachent ; boucle parfaite
    R = np.random.default_rng(12)
    feu = np.full_like(x, -9.0)
    for px, py, ht, l, penche in ((-.44, .02, .50, .105, -.30), (.45, .00, .54, .110, .28), (-.34, .12, .74, .120, -.16), (.33, .12, .70, .115, .20), (-.14, .20, .60, .110, -.06), (.12, .20, .66, .115, .10),
                                  (.0, .22, .70, .100, .0), (-.33, -.18, .34, .085, -.42), (.33, -.20, .36, .085, .40), (-.20, -.38, .30, .070, -.40), (.21, -.40, .28, .070, .42)):
        a = R.random()
        ht = ht * (1 + .16 * np.sin(2 * np.pi * (q + a)))
        t = (y - py) / ht
        axe = px + penche * ht * t + .075 * np.clip(t, 0, 1.2) * np.sin(2 * np.pi * (.9 * t - q + a))
        w = l * np.where(t > 0, np.clip(1 - t, 0, 1) ** .85 * (1 + .55 * np.sin(np.pi * np.clip(t, 0, 1))), np.sqrt(np.clip(1 - (t * ht / l) ** 2, 0, 1)))  # pied arrondi
        feu = np.maximum(feu, np.where((t * ht > -l) & (t < 1), (w - abs(x - axe)) / l, -9))
        m = (q + a + .3) % 1  # goutte : elle quitte la pointe, monte et s'éteint
        gx_, gy_, g = px + penche * ht * (1 + .3 * m) + .05 * np.sin(2 * np.pi * (a + m)), py + ht * (.92 + .42 * m), .030 * (1 - m) ** .7
        feu = np.maximum(feu, (g - np.hypot(x - gx_, (y - gy_) * .5)) / .05)
    feu = np.where(np.maximum(X, abs(y)) < .95, feu, -9)
    im = poser(im, FEU * .30, lisse(-.24, -.10, feu) * .65)
    im = poser(im, LAQUE, lisse(-.05, .02, feu))
    im = poser(im, FEU, lisse(.24, .32, feu))
    im = poser(im, BRAISE, lisse(.72, .82, feu))
    # masque
    im = poser(im, NOIR, lisse(-.022, -.006, f))
    im = poser(im, col, al)
    im = poser(im, melange(LAQUE * .42, LAQUE * 1.05, lum), al * lisse(-.004, .004, laque))
    oeil = np.minimum(.030 - abs((y - .045) - .53 * (X - .185)) * 1.0 - 1.9 * (X - .195) ** 2, .105 - abs(X - .190))
    im = poser(im, NOIR, lisse(-.016, -.004, oeil))
    vif = .82 + .18 * np.sin(2 * np.pi * q)
    im = poser(im, melange(FEU, OR, lisse(.004, .022, oeil)) * vif, lisse(-.002, .005, oeil))
    im = poser(im, hx("fff6d8"), lisse(.014, .024, oeil) * .9)
    im = poser(im, NOIR, np.maximum(lisse(-.004, .006, .040 - np.hypot(x * .9, (y + .515) * 1.35)), lisse(-.004, .004, segment(X, y, (0, -.545), (.075, -.500), .008, .002))))  # truffe et bouche
    im = poser(im, np.ones(3), al * refl * .75)
    return fini(im, n // 2, FEU)

if __name__ == "__main__":
    with ProcessPoolExecutor(8) as pool:
        l = list(pool.map(masque, range(16)))
    png(f"{sys.argv[1]}/MasqueRenard1.png", np.concatenate([np.concatenate(l[i * 4:i * 4 + 4], 1) for i in range(4)], 0))
    print("MasqueRenard1")
