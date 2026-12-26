"""Les 12 styles côte à côte, vus de dos comme en jeu et sans effets, et ceux qui se ressemblent trop.
Usage : python art/figures/comparer.py JumpOverCourt sortie.png
Ressemblance : distance moyenne (studs) entre les mêmes membres de deux styles, au meilleur calage de miroir. Il faut numpy et Pillow."""
import sys
from multiprocessing import Pool

import numpy as np
from PIL import Image, ImageDraw

import moteur as m
import voir
from styles import STYLES

L, H = 128, 118
INSTANTS = [0.0, 0.12, 0.24, 0.36, 0.48, 0.6, 0.72, 0.84, 0.94, 1.03, 1.12, 1.25, 1.4, 1.55, 1.7]
DOS = m.rx(14)
BOUTS = ["Head", "UpperTorso", "LowerTorso", "LeftHand", "RightHand", "LeftFoot", "RightFoot", "LeftLowerLeg", "RightLowerLeg", "LeftLowerArm", "RightLowerArm"]


def ligne(quoi):
    style, figure = quoi
    pistes = None if style == "base" else m.recaler(figure, m.ranger(STYLES[style][figure]))
    img = Image.new("RGB", (L * len(INSTANTS), H), (38, 40, 50))
    d = ImageDraw.Draw(img)
    points = []
    voir.E = 13
    cap = m.ry(0 if figure == "JumpOverCourt" else -90)  # la roue part vers la droite de l'écran
    for j, u in enumerate(INSTANTS):
        parties = m.enchainer(m.base(figure, u) if pistes is None else m.pose(pistes, u))
        k = min(max(u, 0), 1)
        points.append([cap @ parties[n][1] for n in BOUTS])
        cx, cy = L * (j + 0.5), H * 0.6
        y = cy - (np.array([0, m.SOL, 0]) @ DOS.T)[1] * voir.E
        d.line([(L * j + 5, y), (L * (j + 1) - 5, y)], fill=(80, 120, 90) if not 0 < u < 1 else (60, 66, 78), width=2)
        voir.dessiner(d, parties, DOS @ cap, cx, cy, 0)
    d.text((5, 3), style, fill=(255, 255, 255))
    return style, img, np.array(points)


if __name__ == "__main__":
    figure, sortie = sys.argv[1:3]
    noms = ["base", *(sys.argv[3:] or STYLES)]
    with Pool(6) as p:
        lignes = p.map(ligne, [(s, figure) for s in noms], 1)
    img = Image.new("RGB", (L * len(INSTANTS), H * len(lignes)))
    for i, (_, bande, _) in enumerate(lignes):
        img.paste(bande, (0, i * H))
    img.save(sortie)
    miroir = [BOUTS.index(b.replace("Left", "#").replace("Right", "Left").replace("#", "Right")) for b in BOUTS]
    paires = []
    for i, (a, _, pa) in enumerate(lignes):
        for b, _, pb in lignes[i + 1:]:
            autre = pb[:, miroir] * np.array([-1, 1, 1])
            e = min(np.linalg.norm(pa - q, axis=2)[:10].mean() for q in (pb, autre))
            paires.append((e, a, b))
    paires.sort()
    print(f"{figure} en l'air, moyenne {np.mean([p[0] for p in paires]):.2f} ; les plus proches :")
    print("\n".join(f"  {e:.2f}  {a} / {b}" for e, a, b in paires[:12]))
