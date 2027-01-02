"""Écrit art/figures/objets/{Lance,Estoc}.mesh (essai dans Studio) et .obj (à publier), et images/Armes1.png (leurs couleurs).
Usage : python art/figures/armes.py   (numpy et Pillow). L'arme est couchée le long de Z, pointe vers -Z, origine dans la main."""
import os
import struct

import numpy as np
from PIL import Image

ICI = os.path.dirname(os.path.abspath(__file__))
# une bande de l'image par matière : couleur au bord, couleur au milieu
BANDES = [((38, 44, 58), (96, 108, 130)), ((120, 74, 16), (255, 214, 110)), ((120, 140, 172), (248, 252, 255)), ((150, 200, 255), (255, 255, 255)), ((46, 4, 8), (150, 14, 26)), ((14, 12, 16), (60, 54, 62))]
ACIER, OR, LAME, FIL, ROUGE, NOIR = range(6)


def couleurs():
    im = np.zeros((96, 64, 3))
    for i, (a, b) in enumerate(BANDES):
        t = np.linspace(0, 1, 64)
        im[i * 16:i * 16 + 16] = (np.array(a) + (np.array(b) - np.array(a)) * t[:, None])[None]
    Image.fromarray(im.astype(np.uint8)).save(f"{ICI}/images/Armes1.png")


class Forme:
    def __init__(s):
        s.S, s.F = [], []

    def face(s, pts, bande, clair):
        """Un triangle ou quadrilatère plat ; clair = position de chaque coin dans la bande (0 sombre, 1 clair)."""
        P = np.array(pts, float)
        n = np.cross(P[1] - P[0], P[2] - P[0])
        n /= np.linalg.norm(n) + 1e-12
        c = len(s.S)
        s.S += [(*p, *n, .04 + .92 * k, (bande + .5) / 6) for p, k in zip(P, clair)]
        s.F += [(c, c + i, c + i + 1) for i in range(1, len(P) - 1)]

    def tour(s, profil, bande, cotes=8):
        """Pièce tournée : [(z, rayon)]."""
        for (z0, r0), (z1, r1) in zip(profil, profil[1:]):
            for j in range(cotes):
                a, b = 2 * np.pi * j / cotes, 2 * np.pi * (j + 1) / cotes
                q = [(r0 * np.cos(a), r0 * np.sin(a), z0), (r1 * np.cos(a), r1 * np.sin(a), z1), (r1 * np.cos(b), r1 * np.sin(b), z1), (r0 * np.cos(b), r0 * np.sin(b), z0)]
                k = [abs(np.sin(a * 1.5)) * .9 + .05, abs(np.sin(a * 1.5)) * .9 + .05, abs(np.sin(b * 1.5)) * .9 + .05, abs(np.sin(b * 1.5)) * .9 + .05]
                s.face(q, bande, k)

    def lame(s, bord, arete, ep, bande, clair=(.05, .95), sens=1):
        """Lame à deux pans : `bord` et `arete` sont des suites de points (y, z) ; l'épaisseur est sur l'arête (axe x)."""
        for (b0, b1, a0, a1) in zip(bord, bord[1:], arete, arete[1:]):
            for x in (1, -1):
                q = [(0, *b0), (0, *b1), (x * ep, *a1), (x * ep, *a0)]
                s.face(q if x * sens > 0 else q[::-1], bande, (clair[0], clair[0], clair[1], clair[1]) if x * sens > 0 else (clair[1], clair[1], clair[0], clair[0]))


def lance():
    f = Forme()
    f.tour([(2.7, .002), (2.35, .075), (2.2, .05)], OR, 6)
    f.tour([(2.2, .062), (-1.75, .062)], ACIER)
    for z in (1.6, .55, -.55, -1.45):  # bagues d'or
        f.tour([(z + .09, .062), (z + .06, .098), (z - .06, .098), (z - .09, .062)], OR)
    f.tour([(-1.7, .062), (-1.85, .14), (-2.05, .115), (-2.2, .05)], OR)
    for s in (1, -1):
        # grande lame en feuille, tranchant de lumière
        bord = [(0, -1.95), (s * .20, -2.15), (s * .33, -2.55), (s * .25, -3.1), (s * .12, -3.6), (0, -4.05)]
        coeur = [(0, -1.95), (s * .13, -2.22), (s * .24, -2.57), (s * .17, -3.08), (s * .07, -3.52), (0, -3.95)]
        axe = [(0, z) for _, z in coeur]
        f.lame(bord, coeur, .02, FIL, (.2, 1), s)
        for (b0, b1, a0, a1) in zip(coeur, coeur[1:], axe, axe[1:]):
            for x in (1, -1):
                q = [(x * .02, *b0), (x * .02, *b1), (x * .055, *a1), (x * .055, *a0)]
                f.face(q if x * s > 0 else q[::-1], LAME, (.15, .15, .8, .8) if x * s > 0 else (.8, .8, .15, .15))
        # deux ailes de garde recourbées vers l'avant
        for k, (L, d) in enumerate(((.62, 0), (.44, .16))):
            f.lame([(s * .08, -1.72 + d), (s * L * .7, -1.62 + d), (s * L, -2.05 + d)], [(s * .08, -1.92 + d), (s * L * .62, -1.80 + d), (s * L, -2.05 + d)], .03, OR, sens=s)
    return f


def estoc():
    f = Forme()
    f.tour([(.62, .002), (.58, .10), (.46, .115), (.38, .05)], OR)
    f.tour([(.40, .062), (.10, .078), (-.18, .062)], ROUGE)
    f.tour([(-.16, .07), (-.20, .27), (-.25, .27), (-.33, .09), (-.42, .05)], OR, 12)
    for s in (1, -1):  # quillons, puis lame étroite légèrement courbée au bout
        f.lame([(s * .05, -.20), (s * .45, -.15), (s * .60, -.30)], [(s * .05, -.30), (s * .42, -.24), (s * .60, -.30)], .035, OR, sens=s)
        courbe = lambda z: .05 * max(0, (-z - 2.2)) ** 1.5
        z = np.array([-.36, -1.2, -2.2, -2.9, -3.35])
        f.lame([(s * w + courbe(q), q) for w, q in zip((.085, .075, .062, .045, 0), z)], [(courbe(q), q) for q in z], .028, LAME, sens=s)
    return f


def ecrire(nom, f):
    S, F = np.array(f.S, np.float32), np.array(f.F)
    lo, hi = S[:, :3].min(0), S[:, :3].max(0)
    with open(f"{ICI}/objets/{nom}.mesh", "wb") as s:
        s.write(b"version 2.00\n" + struct.pack("<HBBII", 12, 40, 12, len(S), len(F)))
        s.write(b"".join(struct.pack("<8f4b4B", *v, 0, 0, 0, 127, 255, 255, 255, 255) for v in S) + F.astype("<u4").tobytes())
    with open(f"{ICI}/objets/{nom}.obj", "w", newline="\n") as s:
        s.write(f"o {nom}\n" + "".join("v %.4f %.4f %.4f\n" % tuple(v[:3]) for v in S) + "".join("vt %.4f %.4f\n" % (v[6], 1 - v[7]) for v in S) + "".join("vn %.3f %.3f %.3f\n" % tuple(v[3:6]) for v in S))
        s.write("".join("f " + " ".join(f"{i}/{i}/{i}" for i in q) + "\n" for q in F + 1))
    print(f"{nom} : {len(F)} triangles, de {lo.round(2)} à {hi.round(2)}")


if __name__ == "__main__":
    os.makedirs(f"{ICI}/objets", exist_ok=True)
    couleurs()
    ecrire("Lance", lance()), ecrire("Estoc", estoc())
