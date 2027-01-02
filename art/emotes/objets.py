"""Écrit art/emotes/objets/*.mesh (essai dans Studio, sans rien publier) et *.obj (à importer pour publier) : les objets de l'emote CleanCut.
Usage : python art/emotes/objets.py   (il faut numpy). Couleurs : images/TemariPeau1.png, une seule image pour les quatre objets.
  TemariHaut, TemariBas  les deux moitiés de la balle géante, rayon 5,5 ; pôle vers +Y ou -Y, face coupée en y = 0
  Katana                 origine à la garde, lame vers +Y (2,6 studs), poignée vers -Y, tranchant vers +X
  Fourreau               origine à l'entrée, vers +Y, même courbe que la lame
Emote Checkmate, couleurs : images/OnyxEchecs1.png (haut : la pierre, u autour, v en hauteur ; bas : l'intérieur, or).
  RoiSocle RoiFut RoiCol RoiTete   un roi d'échecs de 8,2 studs en quatre morceaux aux cassures irrégulières ; origine au sol, sous le roi
  Pion                             3,2 studs, origine au sol"""
import os
import struct

import numpy as np

ICI = os.path.dirname(os.path.abspath(__file__))
RAYON, LAME = 5.5, 2.6


def moitie(haut, anneaux=12, tours=40):
    """Demi-sphère (couleurs vues du pôle, comme images.disque) fermée par sa face coupée."""
    k, S, F = 1 if haut else -1, [], []
    for i in range(anneaux + 1):
        lat = i / anneaux * np.pi / 2
        for j in range(tours + 1):
            a = j / tours * 2 * np.pi
            n = np.array([np.sin(lat) * np.cos(a), k * np.cos(lat), np.sin(lat) * np.sin(a)])
            r = i / anneaux * 0.97
            S.append((*n * RAYON, *n, (r * np.cos(a) + 1) / 4 + (0 if haut else 0.5), (r * np.sin(a) + 1) / 4))
    for i in range(anneaux):
        for j in range(tours):
            a, b = i * (tours + 1) + j, (i + 1) * (tours + 1) + j
            F += [(a, b, b + 1), (a, b + 1, a + 1)] if i else [(a, b, b + 1)]
    c = len(S)
    S.append((0, 0, 0, 0, -k, 0, 0.25, 0.75))
    for j in range(tours + 1):
        a = j / tours * 2 * np.pi
        S.append((RAYON * np.cos(a), 0, RAYON * np.sin(a), 0, -k, 0, (0.97 * np.cos(a) + 1) / 4, 0.5 + (0.97 * np.sin(a) + 1) / 4))
    return S, F + [(c, c + 1 + j, c + 2 + j) for j in range(tours)]


def courbe(y):
    return -0.03 * y * y  # la lame se cambre vers son dos


def tube(coupes, bande, S, F, cotes=8, plat=False):
    """Relie des sections (y, demi-largeur x, demi-épaisseur z, décalage x) ; bande = ligne de couleurs de l'image, le long de u."""
    L = max(abs(coupes[-1][0] - coupes[0][0]), 1e-6)
    for (y0, x0, z0, d0), (y1, x1, z1, d1) in zip(coupes, coupes[1:]):
        for j in range(cotes):
            c = len(S)
            quatre = []
            for y, lx, lz, d in ((y0, x0, z0, d0), (y1, x1, z1, d1)):
                for q in (j, j + 1):
                    a = q / cotes * 2 * np.pi
                    # v : du dos (0) au tranchant (1) pour la lame, tout autour pour le reste
                    v = (np.cos(a) + 1) / 2 if plat else abs((q / cotes * 2 + 0.5) % 2 - 1)
                    quatre.append((courbe(y) + d + lx * np.cos(a), y, lz * np.sin(a), 0.5 + 0.5 * np.clip(0.02 + 0.96 * abs(y - coupes[0][0]) / L, 0, 1), 0.5 + (bande + 0.04 + 0.92 * v) / 8))
            P = np.array([q[:3] for q in quatre])
            n = np.cross(P[1] - P[0] + P[3] - P[2], P[2] - P[0] + P[3] - P[1])
            axe = np.array([courbe((y0 + y1) / 2) + (d0 + d1) / 2, (y0 + y1) / 2, 0])
            n = n / (np.linalg.norm(n) + 1e-9) * (1 if n @ (P.mean(0) - axe) > 0 else -1)
            S += [(*q[:3], *n, *q[3:]) for q in quatre]
            F += [(c, c + 2, c + 3), (c, c + 3, c + 1)]


def bout(y, lx, lz, d, bande, S, F, sens, cotes=8):
    c = len(S)
    S.append((courbe(y) + d, y, 0, 0, sens, 0, 0.75, 0.5 + (bande + 0.5) / 8))
    for j in range(cotes + 1):
        a = j / cotes * 2 * np.pi
        S.append((courbe(y) + d + lx * np.cos(a), y, lz * np.sin(a), 0, sens, 0, 0.75 + 0.1 * np.cos(a), 0.5 + (bande + 0.5 + 0.3 * np.sin(a)) / 8))
    F += [(c, c + 1 + j, c + 2 + j) for j in range(cotes)]


def katana():
    S, F = [], []
    lame = [(y, 0.15, 0.045, 0) for y in np.linspace(0.05, LAME - 0.32, 7)] + [(LAME - 0.12, 0.1, 0.035, -0.05), (LAME, 0.004, 0.004, -0.14)]
    tube(lame, 0, S, F, cotes=4, plat=True)
    for y0, y1, r in ((-0.03, 0.04, 0.31), (0.04, 0.12, 0.19)):  # garde, puis collier
        tube([(y0, r, r if r > 0.2 else 0.09, 0), (y1, r, r if r > 0.2 else 0.09, 0)], 3, S, F, cotes=12 if r > 0.2 else 8)
        bout(y0, r, r if r > 0.2 else 0.09, 0, 3, S, F, -1, 12 if r > 0.2 else 8)
        bout(y1, r, r if r > 0.2 else 0.09, 0, 3, S, F, 1, 12 if r > 0.2 else 8)
    tube([(-0.03, 0.15, 0.12, 0), (-0.45, 0.135, 0.11, 0), (-0.86, 0.15, 0.12, 0)], 2, S, F)
    tube([(-0.86, 0.17, 0.14, 0), (-0.95, 0.16, 0.13, 0)], 3, S, F)
    bout(-0.95, 0.16, 0.13, 0, 3, S, F, -1)
    return S, F


def fourreau():
    S, F = [], []
    tube([(0, 0.215, 0.12, 0), (0.1, 0.215, 0.12, 0)], 3, S, F)
    bout(0, 0.215, 0.12, 0, 1, S, F, -1)
    tube([(y, 0.2, 0.105, 0) for y in np.linspace(0.1, LAME + 0.08, 7)], 1, S, F)
    tube([(0.42, 0.235, 0.14, 0), (0.78, 0.235, 0.14, 0)], 2, S, F)  # le cordon noué
    bout(0.42, 0.235, 0.14, 0, 2, S, F, -1), bout(0.78, 0.235, 0.14, 0, 2, S, F, 1)
    tube([(LAME + 0.08, 0.215, 0.12, 0), (LAME + 0.24, 0.17, 0.09, 0)], 3, S, F)
    bout(LAME + 0.24, 0.17, 0.09, 0, 3, S, F, 1)
    return S, F


ROI = [(1.9, 0), (1.92, .34), (1.74, .46), (1.74, .66), (1.52, .80), (1.60, .98), (1.34, 1.16), (1.04, 1.7), (.84, 2.4), (.75, 3.3), (.78, 4.2), (.90, 4.75), (1.26, 4.92), (1.28, 5.10), (.98, 5.22), (1.12, 5.36), (1.12, 5.48), (.84, 5.62), (.74, 5.95), (.80, 6.45), (.98, 6.95), (1.06, 7.02), (1.06, 7.16), (.80, 7.22), (.62, 7.42), (.22, 7.60), (.0, 7.62)]
PION = [(.82, 0), (.83, .16), (.72, .24), (.74, .38), (.52, .52), (.36, .95), (.30, 1.55), (.33, 1.72), (.56, 1.80), (.56, 1.90), (.33, 1.98), (.52, 2.16), (.60, 2.45), (.52, 2.76), (.30, 2.98), (.0, 3.05)]
COUPES = [1.95, 4.05, 5.72]


def tourne(profil, haut, bas=None, dessus=None, cotes=28):
    """Pièce tournée ; bas et dessus : numéros des cassures (hauteur qui varie autour de l'axe), fermées par l'intérieur d'or."""
    S, F = [], []
    casse = lambda c: COUPES[c] + np.append(0.30 * np.interp(np.arange(cotes) % cotes, np.arange(cotes), np.random.default_rng(c + 4).uniform(-1, 1, cotes)), 0) if c is not None else None
    B, H = casse(bas), casse(dessus)
    for q in (B, H):
        if q is not None:
            q[-1] = q[0]
    r, y = np.array(profil).T
    lim = lambda j, v: float(np.clip(v, B[j] if B is not None else -9, H[j] if H is not None else 99))
    for i in range(len(y) - 1):
        n = np.array([y[i + 1] - y[i], r[i] - r[i + 1]])
        n = n / np.linalg.norm(n)
        base = len(S)
        for j in range(cotes + 1):
            a = j / cotes * 2 * np.pi
            for v in (lim(j, y[i]), lim(j, y[i + 1])):
                q = np.interp(v, y, r)
                S.append((q * np.cos(a), v, q * np.sin(a), n[0] * np.cos(a), n[1], n[0] * np.sin(a), j / cotes, 0.01 + 0.84 * (1 - v / haut)))
        for j in range(cotes):
            c = base + 2 * j
            plein = [S[c + k][1] for k in range(4)]
            if max(plein[1] - plein[0], plein[3] - plein[2]) > 1e-3:
                F += [(c, c + 1, c + 3), (c, c + 3, c + 2)]
    for q, sens in ((B, -1), (H, 1)):
        if q is not None:
            c = len(S)
            S.append((0, q.mean() + sens * 0.18, 0, 0, sens, 0, 0.5, 0.94))
            for j in range(cotes + 1):
                a, R = j / cotes * 2 * np.pi, np.interp(q[j], y, r)
                S.append((R * np.cos(a), q[j], R * np.sin(a), 0, sens, 0, 0.5 + 0.45 * np.cos(a), 0.94 + 0.05 * np.sin(a)))
            F += [(c, c + 1 + j, c + 2 + j) for j in range(cotes)]
    if bas is None:  # dessous du socle
        c = len(S)
        S.append((0, 0, 0, 0, -1, 0, 0.5, 0.8))
        S += [(r[0] * np.cos(a), 0, r[0] * np.sin(a), 0, -1, 0, 0.5, 0.84) for a in np.linspace(0, 2 * np.pi, cotes + 1)]
        F += [(c, c + 1 + j, c + 2 + j) for j in range(cotes)]
    return S, F


def facettes(S, F, points, tris, uv):
    """Ajoute des triangles à arêtes vives, tournés vers l'extérieur de leur propre centre."""
    P = np.array(points, float)
    for t in tris:
        q = P[list(t)]
        n = np.cross(q[1] - q[0], q[2] - q[0])
        n = n / np.linalg.norm(n) * (1 if n @ (q.mean(0) - P.mean(0)) > 0 else -1)
        c = len(S)
        S += [(*v, *n, uv[0] + 0.02 * k, uv[1]) for k, v in enumerate(q)]
        F.append((c, c + 1, c + 2))


def tete_du_roi():
    S, F = tourne(ROI, 8.2, 2, None)
    for k in range(9):  # couronne de lames, penchées vers l'extérieur ; pas de croix
        a = k / 9 * 2 * np.pi
        P = lambda r, d, y: (r * np.cos(a + d), y, r * np.sin(a + d))
        facettes(S, F, [P(1.10, -0.26, 7.1), P(1.10, 0.26, 7.1), P(0.80, 0, 7.1), P(1.34, 0, 8.02 if k % 3 == 0 else 7.72)], [(0, 1, 3), (1, 2, 3), (2, 0, 3)], (0.2, 0.89 + 0.02))
    g = [(0.30 * np.cos(a), 7.86, 0.30 * np.sin(a)) for a in np.arange(6) * np.pi / 3]
    facettes(S, F, g + [(0, 8.2, 0), (0, 7.52, 0)], [(j, (j + 1) % 6, e) for j in range(6) for e in (6, 7)], (0.5, 0.945))
    return S, F


def ecrire(nom, S, F):
    S = np.array(S, np.float32)
    F = np.array(F)
    n = np.cross(S[F[:, 1], :3] - S[F[:, 0], :3], S[F[:, 2], :3] - S[F[:, 0], :3])
    F[(n * S[F].mean(1)[:, 3:6]).sum(1) < 0] = F[(n * S[F].mean(1)[:, 3:6]).sum(1) < 0][:, ::-1]  # chaque face regarde vers l'extérieur
    lo, hi = S[:, :3].min(0), S[:, :3].max(0)
    milieu = np.append((lo + hi) / 2, np.zeros(5))  # centré, comme Roblox le fait à la publication (CENTRES dans effets.py)
    with open(f"{ICI}/objets/{nom}.mesh", "wb") as s:
        s.write(b"version 2.00\n" + struct.pack("<HBBII", 12, 40, 12, len(S), len(F)))
        s.write(b"".join(struct.pack("<8f4b4B", *v, 0, 0, 0, 127, 255, 255, 255, 255) for v in S - milieu) + F.astype("<u4").tobytes())
    with open(f"{ICI}/objets/{nom}.obj", "w", newline="\n") as s:
        s.write(f"o {nom}\n" + "".join("v %.4f %.4f %.4f\n" % tuple(v[:3]) for v in S) + "".join("vt %.4f %.4f\n" % (v[6], 1 - v[7]) for v in S) + "".join("vn %.3f %.3f %.3f\n" % tuple(v[3:6]) for v in S))
        s.write("".join("f " + " ".join(f"{i}/{i}/{i}" for i in f) + "\n" for f in F + 1))
    print(f"{nom:11} {len(F):4} triangles, de {lo.round(2)} à {hi.round(2)}, centre {((lo + hi) / 2).round(4)}")
    assert S[:, 6:].min() >= 0 and S[:, 6:].max() <= 1
    return S, F


if __name__ == "__main__":
    os.makedirs(f"{ICI}/objets", exist_ok=True)
    for nom, (S, F) in {"TemariHaut": moitie(True), "TemariBas": moitie(False), "Katana": katana(), "Fourreau": fourreau(),
                        "RoiSocle": tourne(ROI, 8.2, None, 0), "RoiFut": tourne(ROI, 8.2, 0, 1), "RoiCol": tourne(ROI, 8.2, 1, 2), "RoiTete": tete_du_roi(), "Pion": tourne(PION, 3.05, cotes=20)}.items():
        ecrire(nom, S, F)
