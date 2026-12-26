"""Planche d'une ou plusieurs emotes : 12 instants (ou ceux donnés), vus de face en biais (haut) et de profil (bas).
Usage : python art/emotes/voir.py sortie.png PeaceSign Clap ...   ou   python art/emotes/voir.py sortie.png CleanCut@2.1:2.9
Vert : dans la boucle. Il faut numpy et Pillow."""
import sys
from multiprocessing import Pool

import numpy as np
from PIL import Image, ImageDraw

import moteur as m
from gestes import EMOTES

FACES = [(0, 1, 3, 2), (4, 5, 7, 6), (0, 1, 5, 4), (2, 3, 7, 6), (0, 2, 6, 4), (1, 3, 7, 5)]
COULEUR = {"Left": (90, 150, 255), "Right": (255, 140, 70), "Head": (255, 214, 120), "Torso": (225, 225, 235)}
L, H, E, N = 165, 205, 22, 12
VUES = [m.rx(9) @ m.ry(157), m.rx(6) @ m.ry(90)]


def dessiner(d, parties, R, cx, cy):
    faces = []
    for nom in m.MEMBRES:
        p = m.coins(nom, parties[nom]) @ R.T
        teinte = COULEUR["Head"] if nom == "Head" else next(v for k, v in COULEUR.items() if k in nom)
        for i, f in enumerate(FACES):
            q = p[list(f)]
            n = m.unit(np.cross(q[1] - q[0], q[2] - q[1]))
            jour = 0.5 + 0.5 * abs(n[2] * 0.45 + n[1] * 0.8)
            faces.append((q[:, 2].mean(), [(cx + a * E, cy - b * E) for a, b in q[:, :2]], tuple(int(v * min(jour, 1)) for v in teinte), nom == "Head" and i == 4))
    for _, pts, c, visage in sorted(faces, key=lambda f: f[0]):
        d.polygon(pts, fill=c, outline=tuple(v // 2 for v in c))
    # le visage : deux yeux et une bouche sur la face avant
    Q, c = parties["Head"]
    if (R @ Q @ np.array([0, 0, -1]))[2] > 0.05:
        for x, y, r in ((-0.22, 0.12, 2.2), (0.22, 0.12, 2.2), (0, -0.22, 1.6)):
            q = R @ (c + Q @ np.array([x, y, -0.6]))
            d.ellipse([cx + q[0] * E - r, cy - q[1] * E - r, cx + q[0] * E + r, cy - q[1] * E + r], fill=(30, 25, 20))


def bande(quoi):
    nom, _, bornes = quoi.partition("@")
    e = EMOTES[nom]
    a, b = map(float, bornes.split(":")) if bornes else (0, e.duree)
    img = Image.new("RGB", (L * N, H * 2), (38, 40, 50))
    d = ImageDraw.Draw(img)
    for j, t in enumerate(np.linspace(a, b, N)):
        parties = m.enchainer(e.pose(t))
        dedans = e.boucle and e.boucle[0] - 0.01 <= t <= e.boucle[1] + 0.01
        for n, R in enumerate(VUES):
            cx, cy = L * (j + 0.5), H * (n + 0.56)
            y = cy - (np.array([0, m.SOL, 0]) @ R.T)[1] * E
            d.line([(L * j + 6, y), (L * (j + 1) - 6, y)], fill=(80, 170, 90) if dedans else (90, 90, 110), width=2)
            dessiner(d, parties, R, cx, cy)
        d.text((L * j + 4, H * 2 - 14), f"{t:.2f}", fill=(200, 255, 200) if dedans else (200, 200, 200))
    d.text((6, 4), nom, fill=(255, 255, 255))
    return img


if __name__ == "__main__":
    with Pool(8) as pool:
        bandes = pool.map(bande, sys.argv[2:], 1)
    o = Image.new("RGB", (L * N, H * 2 * len(bandes)))
    for i, b in enumerate(bandes):
        o.paste(b, (0, H * 2 * i))
    o.save(sys.argv[1])
