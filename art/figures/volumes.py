"""Sculpture par champ de distances (volumes fondus, OpenVDB de Blender), reprise de blender/auras/spectre_sculpt.py."""
import numpy as np


class Champ:
    """Distances signées sur une grille ; chaque forme ne touche que sa boîte."""
    def __init__(s, bas, haut, pas):
        s.bas, s.pas = np.array(bas, float), pas
        s.n = np.ceil((np.array(haut) - s.bas) / pas).astype(int) + 1
        s.F = np.full(s.n, 9., np.float32)

    def _boite(s, lo, hi, m):
        a = np.clip(((np.array(lo) - m - s.bas) / s.pas).astype(int), 0, s.n - 1)
        b = np.clip(((np.array(hi) + m - s.bas) / s.pas).astype(int) + 2, 1, s.n)
        g = np.meshgrid(*[(s.bas[i] + np.arange(a[i], b[i]) * s.pas).astype(np.float32) for i in range(3)], indexing="ij", sparse=True)
        return tuple(slice(p, q) for p, q in zip(a, b)), g

    def _pose(s, b, d, k, creuse):
        f = s.F[b]
        if creuse:
            f, d = -f, d
        h = np.clip(.5 + .5 * (f - d) / k, 0, 1)
        f = f * (1 - h) + d * h - k * h * (1 - h)
        s.F[b] = -f if creuse else f

    def os(s, a, b, ra, rb, k=.03, creuse=False, plat=None):
        """Tige de a à b ; plat = (direction, facteur) l'aplatit dans cette direction."""
        a, b = np.array(a, float), np.array(b, float)
        w, g = s._boite(np.minimum(a, b), np.maximum(a, b), max(ra, rb) + .30)
        u = b - a
        p = [g[i] - a[i] for i in range(3)]
        t = np.clip(sum(p[i] * u[i] for i in range(3)) / max(u @ u, 1e-9), 0, 1)
        q = [p[i] - t * u[i] for i in range(3)]
        d2 = sum(c * c for c in q)
        if plat:
            v = np.array(plat[0], float) / np.linalg.norm(plat[0])
            d2 = d2 + (plat[1] ** 2 - 1) * sum(q[i] * v[i] for i in range(3)) ** 2
        s._pose(w, np.sqrt(d2) - (ra + (rb - ra) * t), k, creuse)

    def chaine(s, pts, rayons, k=.03, **q):
        for i in range(len(pts) - 1):
            s.os(pts[i], pts[i + 1], rayons[i], rayons[i + 1], k, **q)

    def boule(s, c, r, k=.03, creuse=False, tour=None):
        r = np.array(r if hasattr(r, "__len__") else (r,) * 3, float)
        w, g = s._boite(np.array(c) - r.max(), np.array(c) + r.max(), .30)
        p = [g[i] - c[i] for i in range(3)]
        if tour is not None:
            p = [sum(tour[j][i] * p[j] for j in range(3)) for i in range(3)]
        k0 = np.sqrt(sum((p[i] / r[i]) ** 2 for i in range(3)))
        k1 = np.sqrt(sum((p[i] / r[i] ** 2) ** 2 for i in range(3))) + 1e-6
        s._pose(w, k0 * (k0 - 1) / k1, k, creuse)

    def grain(s, force, taille, graine=0):
        """Irrégularité de l'os : bruit lisse à plusieurs échelles, seulement près de la surface."""
        R = np.random.default_rng(graine)
        for f, t in ((force, taille), (force * .5, taille * .45), (force * .25, taille * .2)):
            m = np.maximum(2, np.ceil(s.n * s.pas / t).astype(int) + 2)
            G_ = R.standard_normal(m).astype(np.float32)
            for ax in range(3):  # interpolation axe par axe
                x = np.arange(s.n[ax]) * s.pas / t
                i = np.minimum(x.astype(int), m[ax] - 2)
                u = (x - i).astype(np.float32)
                u = u * u * (3 - 2 * u)
                forme = [1, 1, 1]
                forme[ax] = -1
                G_ = np.take(G_, i, ax) * (1 - u.reshape(forme)) + np.take(G_, i + 1, ax) * u.reshape(forme)
            s.F += f * G_

    def maille(s, niveau=0.):
        import openvdb
        g = openvdb.FloatGrid(9.)
        g.copyFromArray(s.F)
        P, T, Q = g.convertToPolygons(niveau)
        P = P * s.pas + s.bas
        F = np.concatenate([T.reshape(-1, 3), Q[:, [0, 1, 2]], Q[:, [0, 2, 3]]]).astype(int)
        v = np.einsum("ij,ij->", np.cross(P[F[:, 0]], P[F[:, 1]]), P[F[:, 2]])
        return P, F if v > 0 else F[:, ::-1]
