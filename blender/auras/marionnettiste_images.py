"""Images de l'aura légendaire « Le Marionnettiste » (ses mains et leur peau : marionnettiste.py).
EclatPorcelaine1 (1024, 2x2) : quatre éclats de porcelaine peinte. FilCoupe1 (1024, 4x4) : un fil qui casse, fouette et tombe.
MarionnettisteFil1 (128 x 512) : la lumière qui court le long des fils tendus (haut de l'image = départ du fil).
Emote : Projecteur1 (cône de lumière de théâtre), Poursuite1 (son rond au sol), CoupeArc1 (1024, 2x2 : le geste qui tranche les fils).
Usage (python de Blender, pour numpy) : python.exe marionnettiste_images.py dossier Nom1 Nom2…"""
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from ciel_images import bezier, eclat4, trace
from communes_images import fini, hx
from eclipse_images import champ, lire, lisse, plan, planche, png, poser, vide

NACRE, ENCRE, ROSE, PALE, BLANC = hx("eee8f0"), hx("1c0e1e"), hx("ff3a96"), hx("ffc4e2"), np.ones(3)

def eclat(k):
    """Morceau de porcelaine bombé, un bout de décor noir dessus, tranche rose qui luit."""
    n = 1024
    R = np.random.default_rng(70 + k)
    x, y, _, _ = plan(n)
    m = 5 + k % 2
    a = np.sort((np.arange(m) + R.uniform(-.42, .42, m)) / m * 2 * np.pi)
    q = R.uniform(.46, .74, m)
    pts = np.stack([np.sin(a) * q * .56, np.cos(a) * q * 1.02], 1)
    ce = pts.mean(0)
    def dedans(dx=0.0, dy=0.0):
        d = np.full((n, n), 9.)
        for i in range(m):
            A, B = pts[i], pts[(i + 1) % m]
            e = np.array([B[1] - A[1], A[0] - B[0]]) / np.hypot(*(B - A))
            if e @ (A - ce) < 0:
                e = -e
            d = np.minimum(d, -((x - dx - A[0]) * e[0] + (y - dy - A[1]) * e[1]))
        return d
    d, tranche = dedans(), dedans(.035, -.045)  # la tranche dépasse en bas à droite
    im = vide(n)
    im = poser(im, ROSE, np.exp(-(np.clip(-np.maximum(d, tranche), 0, 9) / .07) ** 2) * .5 * (np.maximum(d, tranche) < 0))
    im = poser(im, hx("ff62ac"), lisse(-.004, .004, tranche))
    jour = np.clip(.92 + .30 * (-(x - ce[0]) * .5 + (y - ce[1]) * .8), .66, 1.1)
    im = poser(im, np.clip(NACRE * jour[..., None], 0, 1), lisse(-.004, .004, d))
    dans = lisse(.0, .03, d)
    c = ce + R.uniform(-.5, .5, 2)  # décor : arcs concentriques et perles, comme sur le dos des mains
    r, t = np.hypot(x - c[0], y - c[1]), np.arctan2(y - c[1], x - c[0])
    for rayon, w in ((.34, .013), (.40, .006), (.62, .010)):
        im = poser(im, ENCRE, lisse(w, w * .5, abs(r - rayon)) * dans)
    perle = np.hypot(r - .51, ((t * 14 / (2 * np.pi) + .5) % 1 - .5) * 2 * np.pi / 14 * .51)
    im = poser(im, ENCRE, lisse(.034, .026, perle) * dans)
    im = poser(im, BLANC, np.exp(-(abs(d - .035) / .012) ** 2) * lisse(-.1, .6, y - x) * .8)
    return fini(im, n // 2, ROSE)

def fil(k):
    """Un fil qui casse : éclair, puis le bout fouette en tombant et s'éteint."""
    n, q = 512, k / 15
    x, y, _, _ = plan(n)
    im = vide(n)
    fin = 1 - lisse(.55, 1.0, q)
    u = np.linspace(0, 1, 90)  # 0 : le bout cassé, qui fouette ; 1 : l'autre bout
    fouet = (1 - u) ** .8 * min(1, 3.5 * q) * (1 - .35 * q)
    vague = .30 * fouet * np.sin(2 * np.pi * (1.15 * u + 1.5 * q) + .4) + .07 * np.sin(3 * u + 4 * q) * q
    pts = np.stack([vague + .10 * (u - .5), .80 - .50 * q ** 1.4 - (1.45 - .35 * q) * u + .16 * fouet * np.cos(2 * np.pi * (1.15 * u + 1.5 * q))], 1)
    pts[:, 1] -= max(0, pts[:, 1].max() - .80)
    pts[:, 1] += max(0, -.84 - pts[:, 1].min())
    assert abs(pts).max() < .88, "fil hors de sa case"
    f = np.full_like(x, -1.0)
    trace(f, x, y, pts[::2], .007, .003, 1, .18)
    im = poser(im, ROSE, np.exp(-(np.clip(-f, 0, 9) / .034) ** 2) * .60 * fin * (f > -.9))
    im = poser(im, PALE, lisse(-.004, .006, f) * fin)
    im = poser(im, BLANC, lisse(.001, .008, f) * fin)
    if q < .4:
        g, h = eclat4(x, y, *pts[0], .30 * (1 - q / .4) ** .7 + .02)
        im = poser(poser(im, ROSE, h * .9 * (1 - q / .4)), BLANC, g)
    m = lisse(.99, .92, np.maximum(abs(x), abs(y)))[..., None]
    return fini((im[0] * m, im[1] * m), n // 2, ROSE)

def corde():
    """Fil tendu : coeur clair, halo rose, deux perles de lumière ; se répète de haut en bas."""
    h, l = 512, 128
    v, u = np.meshgrid(np.arange(h) / h, (np.arange(l) + .5) / l * 2 - 1, indexing="ij")
    perle = sum(f * np.exp(-((((v - c + .5) % 1) - .5) / .055) ** 2) for c, f in ((.25, 1), (.70, .55)))
    halo = np.exp(-(u / .42) ** 2) * (.42 + .5 * perle) * lisse(1, .75, abs(u))
    coeur = lisse(.20, .10, abs(u) / (1 + 1.2 * perle))
    c = ROSE + (np.array([1, .80, .93]) - ROSE) * coeur[..., None]
    c = c + (1 - c) * (coeur * perle)[..., None]
    return np.concatenate([c, np.maximum(halo, coeur * .96)[..., None]], -1)

def projecteur():
    """Cône de lumière, étroit en haut ; bords doux, rais inégaux, il s'éteint avant le sol."""
    n = 2048
    x, y, _, _ = plan(n)
    h = np.clip((.96 - y) / 1.9, 0, 1)  # 0 en haut, 1 au sol
    q = x / (.045 + .60 * h)
    rais = .80 + .16 * lire(champ(8, 14, 1), q / 4 + .5, 0 * q) + .10 * lire(champ(9, 40, 1), q / 4 + .5, 0 * q)
    a = lisse(1.0, .70, abs(q)) * (.62 - .34 * h) * np.clip(rais, .45, 1.25) * lisse(.97, .90, y) * lisse(-.95, -.62, y)
    a = a + np.exp(-(np.hypot(x, (y - .90) * 1.6) / .055) ** 2) * .8 * lisse(.985, .93, y)
    return fini(poser(vide(n), BLANC, a), n // 2, BLANC)

def poursuite():
    """Rond de lumière au sol : bord net et irisé."""
    n = 2048
    x, y, r, t = plan(n)
    b = .88 + .004 * np.sin(2 * np.pi * 7 * t)
    im = poser(vide(n), BLANC, lisse(b, b - .035, r) * (.34 + .16 * lisse(.3, .86, r)))
    im = poser(im, hx("ffb8dc"), np.exp(-((r - b + .012) / .012) ** 2) * .75)
    im = poser(im, hx("ff5aa8"), np.exp(-((r - b - .016) / .016) ** 2) * .55)
    return fini(im, n // 2, BLANC)

def tranche(k):
    """Un seul geste, d'en bas à gauche jusqu'en haut à droite : lame de lumière au bord net, traîne en filaments, dos noir."""
    n = 1024
    x, y, _, _ = plan(n)
    cx, cy, rayon = .02, -.16, .74
    r = np.hypot(x - cx, y - cy)
    u = ((np.arctan2(x - cx, y - cy) + 2.15) % (2 * np.pi)) / 3.65  # 0 : départ, 1 : arrivée du geste
    debut, bout = ((0, .62), (.06, 1), (.46, 1), (.72, 1))[k]
    v = np.clip((u - debut) / (bout - debut), 0, 1)
    dans = (u > debut) & (u < bout)
    large = (.23, .20, .11, .05)[k] * np.sin(np.pi * v ** 1.7) ** .8 * dans
    d = (rayon + (.0, .02, .05, .07)[k] - r) / np.maximum(large, 1e-4)  # 0 sur le tranchant, 1 au dos
    file_ = lire(champ(40, 1, 60), u * .22 + .1, r * 1.0)  # filaments le long du geste
    ronge = (.0, .25, .75, 1.1)[k]
    corps = lisse(-.02, .03, d) * lisse(1, .15 + .25 * (file_ > 0), d + .30 * np.clip(file_, -1.5, 1.5) * d) * (large > .002)
    corps = corps * np.clip(1.15 - ronge * np.clip(.35 + .6 * file_, 0, 1) * lisse(.0, .5, d), 0, 1)
    im = vide(n)
    ombre = lisse(-.55, .0, d) * lisse(1.7, .8, d) * (large > .004) * (.85, .8, .5, .2)[k]
    im = poser(im, hx("12040f"), ombre)
    halo = np.exp(-(np.clip(-d * large, 0, 9) / .035) ** 2) * (d < 0) * (large > .002) * lisse(.0, .03, large)
    im = poser(im, ROSE, halo * .8)
    coul = PALE + (ROSE - PALE) * lisse(.10, .55, d)[..., None]
    im = poser(im, coul, corps)
    im = poser(im, BLANC, lisse(-.02, .02, d) * lisse(.34, .12, d) * (large > .002) * (1, 1, .9, .7)[k])
    m = lisse(.98, .90, np.maximum(abs(x), abs(y)))[..., None]
    return fini((im[0] * m, im[1] * m), n // 2, ROSE)

def ecrire_png(chemin, im):
    """png() de eclipse_images.py ne sait écrire que des carrés."""
    import struct
    import zlib
    b = np.round(np.clip(im, 0, 1) * 255).astype(np.uint8)
    h, l = b.shape[:2]
    bloc = lambda t, d: struct.pack(">I", len(d)) + t + d + struct.pack(">I", zlib.crc32(t + d))
    lignes = b"".join(b"\0" + r.tobytes() for r in b)
    open(chemin, "wb").write(b"\x89PNG\r\n\x1a\n" + bloc(b"IHDR", struct.pack(">IIBBBBB", l, h, 8, 6, 0, 0, 0)) + bloc(b"IDAT", zlib.compress(lignes, 9)) + bloc(b"IEND", b""))

if __name__ == "__main__":
    DESSINS = {"EclatPorcelaine1": lambda: planche(eclat, 2), "FilCoupe1": lambda: planche(fil), "MarionnettisteFil1": corde,
               "Projecteur1": projecteur, "Poursuite1": poursuite, "CoupeArc1": lambda: planche(tranche, 2)}
    for nom in sys.argv[2:]:
        im = DESSINS[nom]()
        assert np.isfinite(im).all(), f"{nom} : image trouée"
        (ecrire_png if im.shape[0] != im.shape[1] else png)(f"{sys.argv[1]}/{nom}.png", im)
        print(nom, im.shape, "opacité moyenne", round(float(im[..., 3].mean()), 3))
