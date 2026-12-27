"""Planche d'une ou plusieurs figures : 6 instants en l'air puis 3 au sol, vus de profil (haut) et de dos en biais (bas).
Usage : python art/figures/voir.py sortie.png Shinobi FreeRunner...   (« base » = les figures du jeu)
En gris : le corps de base, celui que les balles touchent. Il faut numpy et Pillow."""
import sys

import numpy as np
from PIL import Image, ImageDraw

import moteur as m

FACES = [(0, 1, 3, 2), (4, 5, 7, 6), (0, 1, 5, 4), (2, 3, 7, 6), (0, 2, 6, 4), (1, 3, 7, 5)]
INSTANTS = [-0.05, 0.17, 0.34, 0.5, 0.67, 0.84, 1.0, 1.2, 1.45, 1.75]
COULEUR = {"Left": (90, 150, 255), "Right": (255, 140, 70), "Head": (255, 214, 120), "Torso": (225, 225, 235)}
L, H, E = 170, 190, 19  # case, studs -> points


def vue(angle, plonge):
    return m.rx(plonge) @ m.ry(angle)


VUES = [vue(-90, 6), vue(-28, 16)]  # profil (avance vers la droite), dos


def dessiner(d, parties, R, cx, cy, monte, ombre=False):
    faces = []
    for nom in m.MEMBRES:
        c = m.coins(nom, parties[nom]) + np.array([0, monte, 0])
        p = c @ R.T
        teinte = next(v for k, v in COULEUR.items() if k in nom)
        if nom == "Head":
            teinte = COULEUR["Head"]
        for f in FACES:
            q = p[list(f)]
            n = np.cross(q[1] - q[0], q[2] - q[1])
            n = n / (np.linalg.norm(n) + 1e-9)
            jour = 0.55 + 0.45 * abs(n[2] * 0.5 + n[1] * 0.8)
            faces.append((q[:, 2].mean(), [(cx + a * E, cy - b * E) for a, b in q[:, :2]], tuple(int(v * min(jour, 1)) for v in teinte)))
    for _, pts, c in sorted(faces, key=lambda f: f[0]):
        d.polygon(pts, fill=(70, 72, 84) if ombre else c, outline=(84, 86, 98) if ombre else tuple(v // 2 for v in c))


def planche(styles, sortie, listes):
    lignes = [(s, f) for s in styles for f in m.TEMPS]
    img = Image.new("RGB", (L * len(INSTANTS), H * 2 * len(lignes)), (38, 40, 50))
    d = ImageDraw.Draw(img)
    for i, (style, figure) in enumerate(lignes):
        pistes = None if style == "base" else m.recaler(figure, m.ranger(listes[style][figure]))
        for j, u in enumerate(INSTANTS):
            vu = m.base(figure, u) if pistes is None else m.pose(pistes, u)
            k = min(max(u, 0), 1)
            monte = 6.5 * 4 * k * (1 - k) * 0.35  # la hauteur du bond, écrasée pour tenir dans la case
            for n, R in enumerate(VUES):
                cx, cy = L * (j + 0.5), H * (2 * i + n + 0.62)
                y = cy - (np.array([0, m.SOL, 0]) @ R.T)[1] * E
                d.line([(L * j + 6, y), (L * (j + 1) - 6, y)], fill=(80, 120, 90), width=2)
                if pistes is not None and 0 <= u <= 1:
                    dessiner(d, m.enchainer(m.base(figure, u)), R, cx, cy, monte, True)
                dessiner(d, m.enchainer(vu), R, cx, cy, monte)
        note = ""
        if pistes is not None:
            e = m.ecart(figure, pistes)
            note = f"  ecart moyen {e.mean():.2f}  90 % sous {np.quantile(e, 0.9):.2f}  max {e.max():.2f}"
        d.text((6, H * 2 * i + 4), f"{style} {figure}{note}", fill=(255, 255, 255))
        print(style, figure, note)
    img.save(sortie)


if __name__ == "__main__":
    try:
        from styles import STYLES
    except ImportError:
        STYLES = {}
    planche(sys.argv[2:], sys.argv[1], STYLES)
