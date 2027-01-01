"""Sculpte le samouraï spectral de l'aura « Samouraï des âmes » : squelette humain et armure en haute définition, puis report des
détails (creux, arêtes usées, fêlures, laçage) dans la texture d'un modèle léger.
Usage (dans blender/auras) : blender -b --factory-startup -P spectre_sculpt.py
Écrit objets/Spectre*.mesh, .json, .fbx, images/SpectrePeau1.png, SpectreLueur1.png et apercu/spectre_seul.png.
Repères : ceux de pose() dans spectre.py. Os : volumes fondus (champ de distances, OpenVDB). Armure : lamelles posées une à une."""
import json
import math
import os
import random
import struct
import sys
import time

import bpy
import numpy as np

ICI = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [ICI, os.path.dirname(ICI)]
from spectre import EMOTE, G, GARDE, L1, L2, opacite, pose

TEX = 1024
T0 = time.time()
A = random.Random(3)
sin, cos, pi = math.sin, math.cos, math.pi

# ---------------------------------------------------------------- volumes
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

# ---------------------------------------------------------------- surfaces (armure)
def oriente(P, F):
    P, F = np.asarray(P, float), np.asarray(F, int)
    c = P.mean(0)
    v = np.einsum("ij,ij->", np.cross(P[F[:, 0]] - c, P[F[:, 1]] - c), P[F[:, 2]] - c)
    return P, F if v > 0 else F[:, ::-1]

def nappe(f, nu, nv, ep, u=(0, 1), v=(0, 1), rond=0.):
    """Plaque d'épaisseur ep tendue sur f(u, v) ; rond : coins du bout v=1 arrondis."""
    us, vs = np.linspace(*u, nu + 1), np.linspace(*v, nv + 1)
    S = np.array([[f(a, b - (rond * (v[1] - v[0]) * (abs(2 * (a - u[0]) / (u[1] - u[0]) - 1) ** 3) * ((b - v[0]) / (v[1] - v[0])))) for b in vs] for a in us], float)
    du, dv = np.gradient(S, axis=0), np.gradient(S, axis=1)
    n = np.cross(du, dv)
    n /= np.linalg.norm(n, axis=2, keepdims=True) + 1e-12
    P = np.concatenate([(S + n * ep / 2).reshape(-1, 3), (S - n * ep / 2).reshape(-1, 3)])
    m, F = (nu + 1) * (nv + 1), []
    I = lambda i, j: i * (nv + 1) + j
    for i in range(nu):
        for j in range(nv):
            a, b, c, d = I(i, j), I(i + 1, j), I(i + 1, j + 1), I(i, j + 1)
            F += [(a, b, c), (a, c, d), (m + a, m + c, m + b), (m + a, m + d, m + c)]
    bord = [I(i, 0) for i in range(nu)] + [I(nu, j) for j in range(nv)] + [I(i, nv) for i in range(nu, 0, -1)] + [I(0, j) for j in range(nv, 0, -1)]
    for a, b in zip(bord, bord[1:] + bord[:1]):
        F += [(a, m + a, m + b), (a, m + b, b)]
    return P, np.array(F)  # sens cohérent : +n devant

def tige(pts, r, cotes=6, plat=1.):
    """Cordon, anneau, corne : section ronde le long d'une ligne."""
    pts = np.array(pts, float)
    r = np.broadcast_to(np.array(r, float), (len(pts),))
    t = np.gradient(pts, axis=0)
    t /= np.linalg.norm(t, axis=1, keepdims=True) + 1e-12
    x = np.cross(t[0], (0, 1, 0) if abs(t[0][1]) < .9 else (0, 0, 1))
    P = []
    for p, d, q in zip(pts, t, r):
        x = x - d * (x @ d)
        x /= np.linalg.norm(x)
        y = np.cross(d, x)
        P += [p + (x * cos(a) * plat + y * sin(a)) * q for a in (2 * pi * j / cotes for j in range(cotes))]
    F, n = [], len(pts)
    for k in range(n - 1):
        for j in range(cotes):
            a, b = k * cotes + j, k * cotes + (j + 1) % cotes
            F += [(a, b, b + cotes), (a, b + cotes, a + cotes)]
    for j in range(1, cotes - 1):
        F += [(0, j + 1, j), ((n - 1) * cotes, (n - 1) * cotes + j, (n - 1) * cotes + j + 1)]
    return oriente(P, F)

class Piece:
    def __init__(s):
        s.fin, s.leger = [], []  # haute définition (points, faces, matière) ; léger (points, faces, triangles visés)

    def os(s, champ, triangles):
        P, F = champ.maille()
        s.fin.append((P, F, "os")), s.leger.append((P, F, triangles))

    def ajoute(s, m, matiere):
        s.fin.append((*m, matiere))

    def simple(s, m, matiere=None):
        s.leger.append((*m, None))
        if matiere:
            s.fin.append((*m, matiere))

def rang(p, surf, n, u=(0, 1), cols=2, simple=(8, 1), ep=.05, lacet=True):
    """Un rang de lamelles lacées : surf(u, v) avec v = 0 en haut, 1 en bas."""
    du = (u[1] - u[0]) / n
    milieu = surf(.5 * (u[0] + u[1]), .5)
    def sur(a, b, h):  # point relevé de h au-dessus de la surface
        e = 1e-3
        q = surf(a, b)
        v = np.cross(surf(a + e, b) - q, surf(a, b + e) - q)
        return q + v / (np.linalg.norm(v) + 1e-12) * h * p.sens
    for i in range(n):
        a0 = u[0] + i * du
        t = A.uniform(-.006, .006)
        p.ajoute(nappe(lambda a, b: sur(a, b, .012 + t + .030 * (a - a0) / du), 3, 4, ep * .5, (a0 - .10 * du, a0 + 1.12 * du), (.02, 1 + A.uniform(-.03, .03)), .10), "fer")
        if lacet:
            for c in range(cols):
                a = a0 + du * (c + .5) / cols
                p.ajoute(tige([sur(a + du * .10 * sin(6 * b), b, .058 + .012 * sin(pi * min(1, (b - .05) / .55))) for b in np.linspace(.04, .62, 6)], du_large(surf, a, du) * .17, 5), "soie")
    p.ajoute(tige([sur(a, .97, .05) for a in np.linspace(*u, 4 * n)], .030, 6), "soie")
    p.ajoute(tige([sur(a, .70, .052) for a in np.linspace(*u, 4 * n)], .013, 5), "soie")
    P, F = nappe(lambda a, b: sur(a, b, .035), *simple, ep + .02, u)
    p.simple((P, F))

def du_large(surf, a, du):
    return float(np.linalg.norm(surf(a + du, .5) - surf(a, .5)))

# ---------------------------------------------------------------- pièces
def crane():
    p, c = Piece(), Champ((-.48, .0, -.62), (.48, 1.22, .62), .0095)
    p.sens = 1
    D = (1, -1)
    # boîte crânienne : front fuyant, tempes creusées, nuque
    c.boule((0, .80, .10), (.335, .325, .45), .02)
    c.boule((0, .83, -.14), (.270, .25, .24), .10)
    c.boule((0, .62, .34), (.23, .19, .19), .10)
    c.boule((0, .50, .10), (.20, .10, .26), .10)
    for s in D:
        c.boule((s * .415, .63, -.17), (.105, .20, .19), .07, True)
    # arcades froncées, orbites, nez, pommettes, mâchoire du haut
    for s in D:
        c.chaine([(s * .035, .625, -.385), (s * .13, .672, -.392), (s * .225, .690, -.335), (s * .285, .625, -.255)], [.036, .042, .040, .034], .035)
        c.chaine([(s * .285, .625, -.255), (s * .292, .53, -.262), (s * .250, .452, -.300)], [.032, .030, .040], .03)
        c.chaine([(s * .07, .505, -.385), (s * .15, .455, -.375), (s * .250, .452, -.300)], [.026, .030, .042], .03)
        c.chaine([(s * .250, .445, -.290), (s * .325, .458, -.13), (s * .338, .478, .03), (s * .305, .515, .13)], [.050, .030, .024, .034], .03)
        c.chaine([(s * .235, .43, -.30), (s * .175, .345, -.31)], [.045, .055], .05)
        c.boule((s * .29, .50, .20), (.045, .10, .055), .04)  # os derrière l'oreille
    c.boule((0, .345, -.235), (.165, .125, .170), .05)
    c.chaine([(0, .640, -.365), (0, .575, -.405), (0, .530, -.442)], [.040, .030, .022], .03)
    for s in D:
        t = np.array([[cos(.20 * s), -sin(.20 * s), 0], [sin(.20 * s), cos(.20 * s), 0], [0, 0, 1]])
        c.boule((s * .158, .562, -.355), (.098, .078, .19), .018, True, t)
        c.boule((s * .150, .560, -.24), (.055, .045, .16), .02, True)
        c.boule((s * .030, .432, -.43), (.034, .062, .13), .012, True)
        c.boule((s * .235, .335, -.17), (.065, .085, .10), .04, True)
        c.boule((s * .115, .405, -.405), (.030, .028, .035), .03, True)
    c.boule((0, .505, -.44), (.022, .045, .08), .012, True)
    # dents : arcade, racines en relief, canines allongées
    arc = lambda q: (.150 * sin(q), -.235 - .165 * cos(q))
    for s in D:
        for j, (q, l, h) in enumerate(((.10, .030, .066), (.31, .026, .060), (.53, .028, .104), (.75, .029, .062), (.96, .030, .058), (1.18, .036, .054), (1.42, .036, .048))):
            x, z = arc(q)
            c.os((s * x * .96, .335, z * .97), (s * x, .262, z), .017, .021, .016)
            c.os((s * x, .262, z), (s * x * .99, .262 - h, z + .008), l * .74, l * (.18 if j == 2 else .46), .006, plat=((cos(q) * s, 0, sin(q)), .80))
    c.grain(.0048, .16, 1)
    fr = [((.07, 1.04, -.17), (.10, .93, -.30), (.055, .84, -.345), (.12, .75, -.36), (.10, .69, -.40)), ((-.20, .80, -.27), (-.24, .72, -.23), (-.285, .68, -.16)), ((.29, .47, -.20), (.24, .40, -.33), (.20, .35, -.36))]
    for f in fr:  # fractures
        c.chaine(f, [.010] * len(f), .006, creuse=True)
    P, F = c.maille()
    p.fin.append((P * G, F, "os")), p.leger.append((P * G, F, 900))
    for s in D:  # braise au fond de l'orbite, pas un oeil dessiné
        c2 = Champ((-.3, .45, -.42), (.3, .68, -.18), .012)
        c2.os((s * .125, .545, -.315), (s * .185, .570, -.300), .017, .013, .01)
        P, F = c2.maille()
        p.fin.append((P * G, F, "oeil")), p.leger.append((P * G, F, 40))

    masque(p, False, np.zeros(3))
    return p

def regard():
    """Les yeux du géant : deux fentes de braise au bord des orbites, penchées vers le nez. Pièce à part, en matière lumineuse."""
    p = Piece()
    for s in (1, -1):
        def fente(a, b, s=s):
            u = 2 * a - 1
            h = (1 - abs(u) ** 2.2) ** .9
            x = .080 * u
            return np.array([s * (.158 + x), .604 + .36 * x + (.013 - .044 * b) * h, -.372 + .35 * max(0, x)]) * G
        m = nappe(fente, 10, 2, .012 * G)
        p.ajoute(m, "oeil"), p.simple(m)
    return p

def casque():
    """Pièce à part : transparent, il ne doit jamais se dessiner par-dessus le visage, qui est plein."""
    p, D = Piece(), (1, -1)
    p.sens = 1
    # ---- casque : bol à 32 côtes rivetées, ligne de coupe basse sur la nuque
    def bol(a, b, h=0.):
        """a : tour (0 devant), b : 0 sommet, 1 bord."""
        q = b * 1.66
        r = 1 + h
        x, z = .425 * sin(q) * r, .545 * sin(q) * r
        y = .775 + .375 * cos(q) * r
        t = 2 * pi * a
        return np.array([x * sin(t), y + (.045 * cos(t) - .02) * b ** 3, .055 - z * cos(t)]) * G
    p.ajoute(nappe(lambda a, b: bol(a, b, .012 * (1 - abs(2 * ((a * 32) % 1) - 1)) ** 2 * min(1, b * 5)), 256, 20, .03, v=(.02, 1)), "fer")
    for i in range(32):
        p.ajoute(tige([bol(i / 32, b, .016) for b in np.linspace(.10, 1, 14)], .0085 * G * np.linspace(.5, 1, 14), 5), "acier" if i % 8 == 0 else "fer")
        for b in np.linspace(.25, .92, 7):
            q = bol((i + .5) / 32, b, .010)
            p.ajoute(tige([q * .9995, q * 1.012], .0085 * G, 6), "fer")
    p.simple(nappe(lambda a, b: bol(a, b, .012), 20, 5, .03, v=(.0, 1)))
    sommet = bol(0, 0)
    for r, y in ((.075, .0), (.055, .022), (.036, .040)):  # ornement du sommet, bas et plat
        p.ajoute(tige([sommet + np.array([0, (y - .012) * G, 0]), sommet + np.array([0, (y + .016) * G, 0])], r * G, 24), "acier")
    p.simple(tige([sommet + np.array([0, -.01 * G, 0]), sommet + np.array([0, .045 * G, 0])], [.075 * G, .04 * G], 8))
    p.ajoute(tige([bol(a, 1, .03) for a in np.linspace(0, 1, 97)], .017 * G, 8), "acier")
    vis = lambda a, b: np.array([.405 * sin(1.15 * (2 * a - 1)) * (1 + .16 * b), .745 - .055 * b - .055 * (2 * a - 1) ** 2, .06 - .505 * cos(1.15 * (2 * a - 1)) - .125 * b * cos(1.2 * (2 * a - 1))]) * G
    p.ajoute(nappe(vis, 40, 5, .022), "fer"), p.ajoute(tige([vis(a, 1) for a in np.linspace(0, 1, 40)], .010 * G, 7), "acier")
    p.simple(nappe(vis, 8, 1, .035))
    # couvre-nuque : quatre rangs de lamelles lacées
    for j in range(4):
        def surf(a, b, j=j):
            t = pi + (2 * a - 1) * (2.02 - .07 * j)
            r = 1 + .115 * j + .125 * b
            return np.array([.455 * r * sin(t), .655 - .118 * j - .150 * b, .055 - .565 * r * cos(t)]) * G
        p.sens = 1
        rang(p, surf, 34 + 3 * j, simple=(14, 1), ep=.045)
    for s in D:  # retours du couvre-nuque, de chaque côté du visage
        def aile(a, b, s=s):
            t = .55 * a
            return np.array([s * (.455 + .27 * a * cos(t) + .03 * b), .690 - .27 * b + .04 * a, -.155 - .150 * sin(2.2 * a) * .8 + .03 * b]) * G
        p.ajoute(nappe(aile, 12, 12, .030, rond=.12), "fer")
        p.ajoute(tige([aile(a, b) for a, b in [(x, 0) for x in np.linspace(0, 1, 10)] + [(1, x) for x in np.linspace(.08, .9, 9)] + [(x, 1 - .1 * x) for x in np.linspace(.95, 0, 10)]], .010 * G, 6), "acier")
        p.simple(nappe(aile, 3, 2, .035))
    # croissant fin, en acier usé ; une pointe est ébréchée
    ext = lambda q: np.array([.335 * sin(q), 1.035 - .335 * cos(q) * 1.0, 0])
    def lune(a, b):
        q = (2 * a - 1) * 1.90
        e = .135 * max(.03, cos(q * .79)) ** .8
        o = np.array([(.365 - e * b) * sin(q), 1.120 - (.365 - e * b) * cos(q), -.500 - .015 * cos(q) + .05 * (q / 2) ** 2])
        return o * G
    p.ajoute(nappe(lune, 64, 4, .040, u=(0, .93)), "acier"), p.simple(nappe(lune, 12, 1, .045, u=(0, .93)))
    for b in (.22, .78):
        p.ajoute(tige([lune(a, b) + np.array([0, 0, -.022]) for a in np.linspace(.12, .85, 40)], .007 * G, 5), "fer")
    return p

# masque d'oni en deux mâchoires, repère du crâne : la surface est un ovoïde sur lequel courent bourrelets et rides
def sur(x, y, h=0., bas=False):
    """Point du masque vu de face en (x, y), relevé de h."""
    cy, ry = (.115, .190) if bas else (.420, .230)
    d = 1 - (x / .385) ** 2 - ((y - cy) / ry) ** 2 * .35
    return np.array([x, y, -.10 - (.385 + h) * math.sqrt(max(0, d)) - h * .2])

def ride(c, pts, r, k=.012, bas=False, h=.0, creuse=False):
    """Bourrelet lisse qui suit le masque ; pts en (x, y), des deux côtés du visage."""
    pts = np.array(pts, float)
    t = np.linspace(0, len(pts) - 1, 6 * (len(pts) - 1) + 1)
    fin = np.stack([np.interp(t, range(len(pts)), pts[:, i]) for i in (0, 1)], 1)
    for _ in range(5):
        fin[1:-1] = (fin[:-2] + 2 * fin[1:-1] + fin[2:]) / 4
    n = len(fin)
    ray = [r * (.30 + .70 * sin(pi * min(1, .12 + .88 * i / (n - 1))) ** .7) for i in range(n)]
    for s in (1, -1):
        c.chaine([sur(s * x, y, h, bas) for x, y in fin], ray, k, creuse=creuse)

def masque(p, bas, o):
    c, d = (Champ((-.52, y0, -.72), (.52, y1, .16), .0078) for y0, y1 in ((-.14, .52) if bas else (.10, .74), (-.14, .52) if bas else (.10, .74)))
    if bas:
        c.boule((0, .115, -.13), (.335, .165, .365), .02)
        for s in (1, -1):  # joues qui remontent vers l'articulation
            c.chaine([(s * .285, .15, -.23), (s * .335, .25, -.08), (s * .340, .40, .03)], [.070, .060, .042], .04)
        ride(c, [(0, .192), (.13, .196), (.25, .222), (.325, .275)], .030, .015, True, .010)  # lèvre
        ride(c, [(0, .128), (.12, .136), (.24, .160), (.33, .220)], .015, .012, True, -.006, True)
        for s in (1, -1):  # menton fendu, volutes gravées
            c.boule(sur(s * .075, .030, .004, True), (.088, .066, .055), .04)
            v = [(.205 + (.078 - .066 * u) * cos(-1.2 + 9.6 * u), .085 + (.062 - .052 * u) * sin(-1.2 + 9.6 * u)) for u in np.linspace(0, 1, 34)]
            c.chaine([sur(s * x, y, .004, True) for x, y in v], np.linspace(.0165, .0125, 34), .010)
        c.chaine([sur(0, .10, .02, True), sur(0, .02, .03, True), sur(0, -.05, .02, True)], [.016, .026, .030], .02, creuse=True)
        ride(c, [(.12, -.012), (.20, .004), (.28, .070), (.325, .160)], .016, .006, True, .010), ride(c, [(.215, .165), (.27, .185), (.32, .235)], .013, .005, True, .012)
        ride(c, [(.285, .100), (.312, .150), (.330, .225)], .013, .005, True, .012)
        c.boule((0, .20, -.05), (.300, .50, .300), .02, True)
        c.boule((0, .345, -.45), (.60, .140, .42), .015, True)  # gueule ouverte
    else:
        c.boule((0, .420, -.10), (.378, .200, .392), .02)
        for s in (1, -1):
            c.chaine([(s * .30, .46, -.22), (s * .350, .47, -.08), (s * .350, .47, .05)], [.085, .070, .045], .05)
            # nez : ailes larges, narines profondes
            c.boule(sur(s * .082, .462, .040), (.062, .050, .062), .025)
        c.boule(sur(0, .480, .085), (.066, .056, .062), .035)
        c.chaine([sur(0, .500, .055), sur(0, .575, .030), np.array([0, .655, -.440])], [.052, .046, .034], .03)
        for s in (1, -1):
            c.boule(sur(s * .060, .446, .100), (.034, .026, .050), .010, True)
        for y, l in ((.545, .085), (.585, .075), (.622, .062)):  # nez froncé
            c.chaine([sur(x, y - .16 * abs(x), .062 - 2.2 * x * x - .1 * (y - .545)) for x in np.linspace(-l, l, 7)], [.008, .014, .017, .018, .017, .014, .008], .008)
        ride(c, [(0, .372), (.09, .384), (.20, .372), (.29, .318), (.335, .262)], .034, .015, h=.012)  # lèvre retroussée
        ride(c, [(.105, .415), (.20, .412), (.29, .365), (.345, .300)], .013, .010, h=-.002, creuse=True)
        # joues lisses et saillantes, un seul pli de rage de l'aile du nez au coin de la gueule (des rides en éventail faisaient des moustaches de chat)
        for s in (1, -1):
            c.boule(sur(s * .240, .480, -.004), (.100, .052, .050), .05)
        ride(c, [(.120, .478), (.178, .452), (.232, .405), (.262, .350)], .015, .012, h=.010, creuse=True)
        c.boule((0, .40, -.05), (.300, .50, .300), .02, True)
        c.boule((0, .205, -.45), (.60, .140, .42), .015, True)
        for s in (1, -1):  # dégage les yeux
            c.boule((s * .165, .645, -.36), (.125, .085, .24), .02, True)
    c.grain(.0022, .07, 21 + bas)
    # dents : rang serré, crocs
    for s in (1, -1):
        for j, x in enumerate((.026, .076, .125, .172, .217, .258)):
            y, l = (.215 + .45 * x * x, .066) if bas else (.350 - .45 * x * x, -.070)
            l *= (1.0, 1.1, .95, 1.75, .95, .8)[j]
            a, b = sur(s * x, y, -.040, bas), sur(s * x, y + l, -.030, bas)
            d.os(a, b, .023, .004 if j == 3 else .008, .004, plat=((0, 0, 1), 1.35))
    P, F = c.maille()
    p.fin.append(((P - o) * G, F, "laque")), p.leger.append(((P - o) * G, F, 1000 if bas else 1150))
    P, F = d.maille()
    p.fin.append(((P - o) * G, F, "ivoire")), p.leger.append(((P - o) * G, F, 190))
    for s in (1, -1):  # grands crocs : ceux du bas montent et s'écartent, ceux du haut plongent
        q = [(.262, .200, -.385), (.335, .205, -.470), (.405, .270, -.500), (.430, .370, -.480), (.415, .480, -.440)] if bas else [(.285, .335, -.350), (.340, .285, -.420), (.372, .205, -.440), (.375, .110, -.425)]
        t = np.linspace(0, len(q) - 1, 13)
        pts = np.stack([np.interp(t, range(len(q)), np.array(q)[:, i]) for i in range(3)], 1) * (s, 1, 1)
        for _ in range(2):
            pts[1:-1] = (pts[:-2] + 2 * pts[1:-1] + pts[2:]) / 4
        e = [(.046 if bas else .034) * max(.04, 1 - (i / 12) ** 1.8) for i in range(13)]
        p.ajoute(tige((pts - o) * G, np.array(e) * G, 16), "ivoire"), p.simple(tige((pts[::2] - o) * G, np.array(e[::2]) * G, 6))

def machoire():
    """Mâchoire du bas du masque ; repère : l'articulation."""
    p = Piece()
    masque(p, True, np.array([0, .44, .06]))
    return p

def cage():
    p, c = Piece(), Champ((-3.0, -2.75, -1.75), (3.0, 3.85, 2.75), .034)
    # colonne : corps, apophyses arrière et latérales
    col = [np.array([0, 3.10 - .43 * k, 1.22 + .40 * sin(pi * min(1, (k + .5) / 10))]) for k in range(12)]
    for k, q in enumerate(col):
        e = 1 - .50 * (k / 11) ** 2.2
        if k:
            c.os(col[k - 1], q, .150 * e, .150 * e, .03)
        c.boule(q, (.215 * e, .165, .185 * e), .03)
        c.os(q + (0, .02, .12), q + (0, -.17 * e, .56 * e), .085 * e, .045 * e, .05, plat=((1, 0, 0), 1.7))
        for s in (1, -1):
            c.os(q, q + (s * .42 * e, .05, .20 * e), .075 * e, .060 * e, .05)
    for q in ((0, 3.62, .92), (0, 3.36, 1.05)):  # cou
        c.boule(q, (.165, .115, .150), .03), c.os((q[0], q[1], q[2] + .1), (0, q[1] - .08, q[2] + .42), .06, .035, .04), c.os((-.27, q[1], q[2] + .08), (.27, q[1], q[2] + .08), .055, .055, .04)
    c.os((0, 3.72, .88), (0, 3.10, 1.2), .115, .125, .03)
    # sept paires de côtes : tordues, aplaties, refermées devant en pointes rompues
    for k in range(7):
        y0, bas, rx = 2.62 - .43 * k, 1.20 - .25 * k, (1.80, 2.04, 2.08, 1.97, 1.80, 1.62, 1.44)[k]
        devant = (1.24, 1.38, 1.38, 1.24, 1.08, .96, .86)[k]  # poitrine en avant, taille rentrée
        zc = .10
        for s in (1, -1):
            fin = -95 + k - (11 if (k + (s > 0)) % 2 else 0)  # les pointes s'entrecroisent devant
            coupe = {5: .80, 6: .62}.get(k, 1)
            n, pts, ray = 16, [], []
            for j in range(n + 1):
                u = coupe * j / n
                a = math.radians(90 + (fin - 90) * u)
                r = 1 + .025 * sin(9 * u + k)
                pts.append(np.array([s * (rx * cos(a) * r + .16 * (1 - u) ** 6), y0 + .17 * sin(pi * u) - (y0 - bas) * u ** 1.75 + A.uniform(-.012, .012), zc + (1.50 if sin(a) > 0 else devant) * sin(a) * r]))
                ray.append((.084 + .030 * sin(pi * min(1, u * 1.15))) * (1 if j < .80 * n else max(.16, (1 - j / n) / .20) ** .62))
            for j in range(n):
                t = pts[j + 1] - pts[j]
                rad = np.array([pts[j][0], 0, pts[j][2] - zc])
                nor = rad - t * (rad @ t) / (t @ t)
                nor /= np.linalg.norm(nor)
                nor = nor + np.array([0, .35 * (1 - 2 * j / n), 0])  # torsion naturelle
                c.os(pts[j], pts[j + 1], ray[j] * 1.30, ray[j + 1] * 1.30, .02, plat=(nor, 2.1))
    for s in (1, -1):
        c.chaine([(s * .16, 2.62, -.10), (s * .75, 2.80, -.22), (s * 1.50, 2.94, .15), (s * 2.40, 2.88, .62)], [.13, .100, .095, .13], .05)  # clavicule
        # omoplate : lame triangulaire, bords épais, épine et acromion
        a, b, d = np.array([s * .98, 2.42, 1.74]), np.array([s * 1.98, 2.36, 1.36]), np.array([s * 1.42, 1.12, 1.70])
        nor = np.cross(b - a, d - a)
        for u in np.linspace(0, 1, 9):
            c.os(a + (b - a) * u, d + (b - a) * .10 * u, .105, .095, .07, plat=(nor, 2.4))
        c.chaine([a, (a + d) / 2 + (-s * .10, 0, .03), d], [.055, .060, .085], .09), c.chaine([b, (b + d) / 2 + (-s * .08, 0, .02), d], [.095, .080, .080], .09), c.chaine([a, b], [.045, .06], .08)
        c.chaine([a + (d - a) * .22 + (0, 0, .06), (s * 1.50, 2.46, 1.88), (s * 2.10, 2.72, 1.52), (s * 2.62, 2.86, 1.02)], [.06, .085, .11, .13], .05)
        c.boule((s * 2.30, 2.42, 1.10), (.20, .24, .20), .06)
    c.grain(.012, .42, 2)
    p.os(c, 2500)
    return p

def bras():
    p, c = Piece(), Champ((-.60, -.50, -.60), (.60, L1 + .40, .60), .021)
    c.boule((-.06, .02, .0), .285, .05), c.boule((.17, .02, -.10), (.15, .19, .15), .06)
    c.chaine([(.03, .10, 0), (.06, .60, .02), (.03, 1.2, .03), (0, L1 - .30, 0)], [.20, .150, .135, .160], .06)
    c.os((.07, .55, -.05), (.07, .95, -.03), .10, .08, .06)
    c.os((0, L1 - .30, 0), (0, L1 - .06, -.20), .14, .13, .06), c.os((0, L1 - .30, 0), (0, L1 - .06, .20), .14, .15, .06)
    c.os((0, L1 - .02, -.17), (0, L1 - .02, .17), .155, .155, .03), c.boule((0, L1 - .02, .0), (.30, .06, .05), .02, True)
    c.boule((.17, L1 - .16, 0), (.09, .13, .10), .04, True)
    c.grain(.009, .30, 7)
    p.os(c, 240)
    return p

def avant():
    p, c = Piece(), Champ((-.62, -.45, -.62), (.75, L2 + .35, .62), .021)
    p.sens = 1
    c.boule((.10, -.10, .06), (.15, .19, .15), .05)
    c.chaine([(.06, .0, .08), (.04, .55, .19), (.0, 1.35, .22), (0, L2 - .08, .15)], [.165, .115, .088, .090], .05)
    c.boule((0, .06, -.15), (.135, .075, .135), .03)
    c.chaine([(0, .12, -.15), (.05, .32, -.13), (.04, 1.0, -.25), (.0, 1.75, -.22), (0, L2 - .10, -.12)], [.085, .100, .095, .115, .175], .05)
    c.boule((0, L2 - .05, .16), .115, .04)
    for z, x in ((-.05, .02), (.05, -.05), (.12, .05)):  # tendons desséchés
        c.chaine([(x, .25, z * .6), (x + .05, 1.0, z), (x, L2 - .05, z * 1.3)], [.022, .016, .020], .02)
    c.grain(.008, .28, 9)
    p.os(c, 300)
    # brassard : attelles de fer rivetées sur trois sangles
    cyl = lambda t, y, r=.40: np.array([r * cos(t) * (1.05 - .13 * y / L2) + .03, y, r * sin(t) * (1.18 - .22 * y / L2)])
    for i in range(5):
        t0 = -1.05 + .42 * i
        f = lambda a, b, t0=t0: cyl(t0 + .34 * a, .42 + 1.42 * b - .05 * abs(i - 2))
        p.ajoute(nappe(f, 6, 16, .045, rond=.05), "fer")
        p.ajoute(tige([f(.5, b) + np.array([.030 * cos(t0 + .17), 0, .030 * sin(t0 + .17)]) for b in np.linspace(.05, .95, 12)], .022, 6), "acier")
        for b in (.10, .50, .90):
            q = f(.5, b)
            n = np.array([cos(t0 + .17), 0, sin(t0 + .17)])
            p.ajoute(tige([q, q + n * .065], .034, 8), "acier")
    for y in (.62, 1.12, 1.62):
        p.ajoute(tige([cyl(t, y, .385) for t in np.linspace(0, 2 * pi, 40)], .040, 6, .6), "soie")
    p.simple(nappe(lambda a, b: cyl(-1.08 + 2.08 * a, .42 + 1.42 * b, .42), 6, 2, .05))
    return p

def phalange(c, a, b, r, bout=1.25):
    a, b = np.array(a, float), np.array(b, float)
    c.os(a, b, r * .66, r * .60, .02), c.boule(a, r * bout, .03), c.boule(b, r * bout * .9, .03)

MAIN = 1.75  # grandeur des mains
def griffes():
    """Grande main ouverte : poignet, métacarpes, phalanges fines, dernier os effilé en pointe."""
    p, c = Piece(), Champ((-1.45, -.25, -1.05), (.35, 1.95, .75), .0165)
    for x, y, z in ((0, .02, -.16), (.02, .0, .0), (0, .03, .16), (-.02, .16, -.18), (-.01, .17, -.03), (0, .17, .13)):
        c.boule((x, y, z), (.092, .082, .090), .02)
    for z0, z1, l in ((-.17, -.32, .86), (-.05, -.11, 1.0), (.07, .12, .95), (.17, .34, .78)):
        m = np.array([.03, .62, z1])
        phalange(c, (0, .24, z0), m, .074)
        q = [m, m + (-.03, .46 * l, z1 * .22), m + (-.22, .80 * l, z1 * .34), m + (-.40, .98 * l, z1 * .36), m + (-.68, 1.12 * l, z1 * .34)]
        phalange(c, q[0], q[1], .066), phalange(c, q[1], q[2], .056)
        c.chaine(q[2:], [.056, .040, .006], .015)
    q = [(-.03, .10, -.24), (-.16, .36, -.50), (-.30, .68, -.62), (-.46, .86, -.60), (-.74, 1.00, -.52)]
    phalange(c, q[0], q[1], .078), phalange(c, q[1], q[2], .064)
    c.chaine(q[2:], [.060, .042, .006], .015)
    c.grain(.005, .18, 11)
    P, F = c.maille()
    p.fin.append((P * MAIN, F, "os")), p.leger.append((P * MAIN, F, 640))
    return p

def poing():
    """Main fermée sur la poignée du sabre (le long de z, centre en (-.22, .53))."""
    p, c = Piece(), Champ((-.80, -.25, -.65), (.35, 1.05, .65), .0165)
    for x, y, z in ((0, .02, -.16), (.02, .0, .0), (0, .03, .16), (-.02, .16, -.18), (-.01, .17, -.03), (0, .17, .13)):
        c.boule((x, y, z), (.095, .085, .092), .02)
    for z0, z1 in ((-.17, -.27), (-.05, -.09), (.07, .09), (.17, .27)):
        q = [(.04, .56, z1), (-.10, .78, z1), (-.38, .74, z1), (-.44, .50, z1)]
        phalange(c, (0, .24, z0), q[0], .082), phalange(c, q[0], q[1], .078, 1.3), phalange(c, q[1], q[2], .070), phalange(c, q[2], q[3], .058)
        c.os(q[3], (-.33, .33, z1), .050, .018, .02)
    phalange(c, (-.03, .10, .24), (-.18, .34, .42), .088), phalange(c, (-.18, .34, .42), (-.44, .46, .40), .074)
    c.grain(.006, .18, 13)
    P, F = c.maille()
    p.fin.append((P * MAIN, F, "os")), p.leger.append((P * MAIN, F, 520))
    return p

def lame():
    """Lame du katana de l'emote, seule : elle s'allonge en sortant d'une déchirure."""
    p = Piece()
    dos = lambda u: np.array([0, .12 * u - .66 * u * u, .56 + 4.6 * u])
    def coupe(u):  # dos, arête, tranchant ; pointe en biseau
        w = .185 - .040 * u
        o, fin = dos(u), max(0, (u - .93) / .07)
        haut = o + np.array([0, -.105 + fin * .0, 0])
        l = 1 - fin ** 1.6
        return haut, haut + (0, .09, 0), haut + (0, .10 + (w - .035) * l, 0), haut + (0, .10 + w * l, 0)
    def bati(n):
        P, F1, F2 = [], [], []
        for k in range(n + 1):
            u = min(k / n, .9985)
            a, m, h, t = coupe(u)
            e = .046 * (1 - .35 * u)
            P += [a + (e * .6, 0, 0), m + (e, 0, 0), h + (e * .25, 0, 0), t, h - (e * .25, 0, 0), m - (e, 0, 0), a - (e * .6, 0, 0)]
        for k in range(n):
            for j in range(7):
                x, y = 7 * k + j, 7 * k + (j + 1) % 7
                (F2 if j in (2, 3) else F1).extend(((x, y, y + 7), (x, y + 7, x + 7)))
        P, F = oriente(P, F1 + F2)
        return P, F[:len(F1)], F[len(F1):]
    P, F1, F2 = bati(90)
    p.fin += [(P, F1, "trempe"), (P, F2, "tranchant")]
    P, F1, F2 = bati(11)
    p.simple((P, np.concatenate([F1, F2])))
    return p

def poignee():
    p = Piece()
    disque = lambda r, z0, z1, m=48, l=0.: tige([(0, 0, z0), (0, 0, z1)], r, m)
    p.ajoute(disque(.385, .47, .53), "noir"), p.ajoute(tige([(.385 * cos(a), .385 * sin(a), .50) for a in np.linspace(0, 2 * pi, 49)], .038, 8), "trempe")
    for k in range(8):  # garde ajourée : rayons en relief
        a = pi * k / 4
        p.ajoute(tige([(.17 * cos(a), .17 * sin(a), .50), (.34 * cos(a + .25), .34 * sin(a + .25), .50)], .042, 6), "trempe")
    p.ajoute(disque(.155, .40, .60, 20), "trempe"), p.simple(disque(.40, .455, .545, 12))
    axe = lambda z: np.array([0, -.05 * ((z - .4) / 1.4) ** 2, z])
    zs = np.linspace(.42, -1.02, 60)
    p.ajoute(tige([axe(z) for z in zs], .112, 14, .82), "noir")
    for s in (1, -1):  # tresse croisée de la poignée
        for ph in (0, pi):
            p.ajoute(tige([axe(z) + np.array([.122 * cos(s * 19 * (z - .42) + ph) * .86, .122 * sin(s * 19 * (z - .42) + ph), 0]) for z in np.linspace(.40, -.98, 150)], .030, 5, .55), "soie")
    p.ajoute(tige([axe(-.98), axe(-1.10)], .145, 20, .84), "trempe")
    p.simple(tige([axe(z) for z in (.44, -.3, -1.10)], [.140, .138, .150], 7, .86))
    return p

def saya():
    """Fourreau : laque noire, bagues d'acier, cordon tressé ; il suit la courbe de la lame et commence à la garde."""
    p = Piece()
    axe = lambda u: np.array([0, .12 * u - .66 * u * u, .57 + 4.72 * u])
    bout = lambda a, b, n: [axe(u) for u in np.linspace(a, b, n)]
    p.ajoute(tige(bout(0, 1, 90), np.linspace(.172, .150, 90), 22, .80), "noir")
    for a, b, r in ((0, .022, .196), (.13, .145, .188), (.285, .30, .186), (.955, 1.008, .176)):
        p.ajoute(tige(bout(a, b, 4), r, 24, .80), "trempe")
    for u in np.linspace(.155, .275, 9):  # cordon enroulé entre les deux bagues
        p.ajoute(tige([axe(u) + (.182 * cos(a), .182 * sin(a) * .86, .035 * sin(a + u * 40)) for a in np.linspace(0, 2 * pi, 28)], .030, 6), "soie")
    for s in (1, -1):  # les deux bouts du cordon pendent
        p.ajoute(tige([axe(.21) + (s * (.16 + .06 * t), -.16 - .62 * t, .05 * sin(7 * t) + s * .05 * t) for t in np.linspace(0, 1, 16)], .030, 6), "soie")
    p.simple(tige(bout(0, 1.008, 8), .182, 8, .82))
    p.simple(tige([axe(.21) + (.16, -.16, 0), axe(.21) + (.22, -.78, .05)], .040, 4)), p.simple(tige([axe(.21) + (-.16, -.16, 0), axe(.21) + (-.22, -.78, -.05)], .040, 4))
    return p

def epaule():
    """Grande épaulière : plaque de tête puis six rangs de lamelles lacées, qui suivent l'arrondi du bras."""
    p = Piece()
    p.sens = -1
    a0, pas = 14, 11.5
    x, y, lignes = 2.18, 3.20, []
    for j in range(7):
        q = math.radians(a0 + pas * j)
        l = .22 if j == 0 else .345
        lignes.append(((x, y), (x + (l + .07) * cos(q + .10), y - (l + .07) * sin(q + .10))))
        x, y = x + l * cos(q), y - l * sin(q)
    for j, ((x0, y0), (x1, y1)) in enumerate(lignes):
        def surf(a, b, j=j, x0=x0, y0=y0, x1=x1, y1=y1):
            z = 2 * a - 1
            c = .17 * z * z
            return np.array([x0 + (x1 - x0) * b - c * .8 + .02 * b, y0 + (y1 - y0) * b - c * .5, .80 + z * (1.0 + .035 * j)])
        if j == 0:
            p.ajoute(nappe(surf, 30, 4, .06), "fer"), p.simple(nappe(surf, 6, 1, .07))
            p.ajoute(tige([surf(a, .1) for a in np.linspace(0, 1, 30)], .045, 7), "acier")
            for a in np.linspace(.06, .94, 9):
                q = surf(a, .6)
                p.ajoute(tige([q, q + np.array([.03, .085, 0])], .035, 8), "acier")
        else:
            rang(p, surf, 20, simple=(6, 1), ep=.05)
    return p

# ---------------------------------------------------------------- matières : couleur et lueur calculées d'après la forme
def matieres():
    def rampe(N, l, *c):
        r = N.nodes.new("ShaderNodeValToRGB")
        r.color_ramp.elements.remove(r.color_ramp.elements[1])
        for i, (x, q) in enumerate(c):
            e = r.color_ramp.elements[0] if i == 0 else r.color_ramp.elements.new(x)
            e.position, e.color = x, (*[(v / 255) ** 2.2 for v in q], 1)
        N.links.new(l, r.inputs[0])
        return r.outputs[0]
    def calc(N, op, a, b=0., c=None):
        m = N.nodes.new("ShaderNodeMath")
        m.operation = op
        for i, v in enumerate((a, b) if c is None else (a, b, c)):
            if hasattr(v, "is_output") or not isinstance(v, (int, float)):
                N.links.new(v, m.inputs[i])
            else:
                m.inputs[i].default_value = v
        return m.outputs[0]
    o = {}
    REG = {  # rampe du creux vers l'arête, force du bruit, distance d'ombre, lueur
        "os": (((0, (10, 2, 34)), (.30, (34, 10, 92)), (.54, (76, 34, 160)), (.74, (126, 78, 212)), (.90, (178, 134, 244)), (1, (230, 210, 255))), .44, .42, .30),
        "fer": (((0, (7, 2, 26)), (.36, (30, 10, 82)), (.60, (62, 28, 138)), (.80, (104, 62, 190)), (.92, (158, 116, 234)), (1, (218, 194, 255))), .30, .18, .22),  # l'armure est du même spectre que l'os
        "noir": (((0, (2, 1, 6)), (.50, (11, 8, 20)), (.74, (28, 22, 44)), (.90, (62, 54, 84)), (1, (140, 132, 160))), .26, .16, 0),
        "laque": (((0, (3, 1, 10)), (.34, (16, 5, 44)), (.58, (46, 16, 104)), (.78, (92, 50, 172)), (1, (196, 164, 246))), .24, .10, .04),
        "ivoire": (((0, (60, 40, 96)), (.30, (170, 152, 190)), (.60, (232, 224, 236)), (1, (255, 252, 255))), .10, .12, .12),
        "soie": (((0, (6, 2, 16)), (.42, (30, 9, 62)), (.70, (62, 22, 118)), (1, (150, 100, 224))), .22, .07, .22),
        "acier": (((0, (22, 8, 62)), (.42, (92, 56, 176)), (.72, (164, 122, 240)), (1, (240, 226, 255))), .12, .12, .30),
        "trempe": (((0, (6, 4, 14)), (.42, (44, 38, 62)), (.72, (112, 104, 132)), (1, (226, 220, 236))), .10, .12, 0),
        "tranchant": (((0, (176, 130, 250)), (.5, (206, 176, 255)), (1, (244, 234, 255))), .12, .10, .7),
        "oeil": (((0, (186, 120, 255)), (1, (206, 150, 255))), 0, .1, 1)}
    for nom, (tons, bruit, dist, lueur) in REG.items():
        m = bpy.data.materials.new(nom)
        m.use_nodes = True
        N = m.node_tree
        N.nodes.clear()
        n = lambda t, **k: [N.nodes.new(t)][0]
        ao, geo, tex = n("ShaderNodeAmbientOcclusion"), n("ShaderNodeNewGeometry"), n("ShaderNodeTexCoord")
        ao.samples, ao.only_local = 12, True
        ao.inputs["Distance"].default_value = dist
        large, fin = n("ShaderNodeTexNoise"), n("ShaderNodeTexNoise")
        for q, e, r in ((large, 2.6, .62), (fin, 17., .70)):
            q.inputs["Scale"].default_value, q.inputs["Detail"].default_value, q.inputs["Roughness"].default_value = e, 8, r
            N.links.new(tex.outputs["Object"], q.inputs["Vector"])
        pointe = calc(N, "MULTIPLY", calc(N, "SUBTRACT", geo.outputs["Pointiness"], .5), {"os": 5.5, "laque": 9.}.get(nom, 3.))
        sep = n("ShaderNodeSeparateXYZ")
        N.links.new(geo.outputs["Normal"], sep.inputs[0])
        v = calc(N, "MULTIPLY", calc(N, "POWER", ao.outputs["AO"], 1.5), .60)
        v = calc(N, "ADD", v, calc(N, "MULTIPLY", sep.outputs["Y"], .13))
        v = calc(N, "ADD", v, pointe)
        v = calc(N, "ADD", v, calc(N, "MULTIPLY", calc(N, "SUBTRACT", large.outputs[0], .5), bruit * 1.5))
        v = calc(N, "ADD", v, calc(N, "MULTIPLY", calc(N, "SUBTRACT", fin.outputs[0], .5), bruit * 1.5))
        v = calc(N, "ADD", v, .06)
        couleur, brille = rampe(N, v, *tons), None
        if nom == "os":  # fêlures : fines lignes d'énergie, par endroits seulement
            vor, tord = n("ShaderNodeTexVoronoi"), n("ShaderNodeVectorMath")
            vor.feature = "DISTANCE_TO_EDGE"
            vor.inputs["Scale"].default_value = 1.7
            tord.operation = "MULTIPLY_ADD"
            N.links.new(fin.outputs[1], tord.inputs[0]), N.links.new(tex.outputs["Object"], tord.inputs[2])
            tord.inputs[1].default_value = (.22, .22, .22)
            N.links.new(tord.outputs[0], vor.inputs["Vector"])
            ligne = calc(N, "SUBTRACT", 1., calc(N, "MINIMUM", calc(N, "DIVIDE", vor.outputs[0], .016), 1.))
            masque = calc(N, "MINIMUM", calc(N, "MAXIMUM", calc(N, "MULTIPLY", calc(N, "SUBTRACT", large.outputs[0], .53), 14.), 0.), 1.)
            brille = calc(N, "MAXIMUM", calc(N, "MULTIPLY", ligne, masque), lueur)
            mix = n("ShaderNodeMix")
            mix.data_type = "RGBA"
            N.links.new(calc(N, "MULTIPLY", ligne, masque), mix.inputs[0]), N.links.new(couleur, mix.inputs[6])
            mix.inputs[7].default_value = (.36, .10, 1., 1)
            couleur = mix.outputs[2]
        em, sortie = n("ShaderNodeEmission"), n("ShaderNodeOutputMaterial")
        N.links.new(em.outputs[0], sortie.inputs[0])
        em2 = n("ShaderNodeEmission")
        if brille is not None:
            N.links.new(brille, em2.inputs[0])
        else:
            em2.inputs[0].default_value = (lueur,) * 3 + (1,)
        N.links.new(couleur, em.inputs[0])
        o[nom] = (m, em, em2, sortie)
    return o

def objet(nom, morceaux, M=None):
    P, F, S, noms, k = [], [], [], [], 0
    for q in morceaux:
        P.append(np.asarray(q[0], float)), F.append(np.asarray(q[1], int) + k)
        k += len(q[0])
        if M:
            if q[2] not in noms:
                noms.append(q[2])
            S += [noms.index(q[2])] * len(q[1])
    P, F = np.concatenate(P), np.concatenate(F)
    me = bpy.data.meshes.new(nom)
    me.vertices.add(len(P)), me.vertices.foreach_set("co", P.astype(np.float32).ravel())
    me.loops.add(F.size), me.loops.foreach_set("vertex_index", F.astype(np.int32).ravel())
    me.polygons.add(len(F)), me.polygons.foreach_set("loop_start", np.arange(0, F.size, 3, dtype=np.int32))
    me.update(calc_edges=True)
    if M:
        for n in noms:
            me.materials.append(M[n][0])
        me.polygons.foreach_set("material_index", np.array(S, np.int32))
    me.shade_smooth()
    ob = bpy.data.objects.new(nom, me)
    bpy.context.scene.collection.objects.link(ob)
    return ob

def alleger(P, F, triangles, nom="leger"):
    ob = objet(nom, [(P, F)])
    if triangles:
        ob.modifiers.new("d", "DECIMATE").ratio = min(1, triangles / len(F))
        me = bpy.data.meshes.new_from_object(ob.evaluated_get(bpy.context.evaluated_depsgraph_get()))
        ob.modifiers.clear()
        ob.data = me
    return ob

def normales(ob, P, F):
    """Le modèle léger s'éclaire comme la sculpture fine."""
    from mathutils.kdtree import KDTree
    n = np.zeros_like(P)
    c = np.cross(P[F[:, 1]] - P[F[:, 0]], P[F[:, 2]] - P[F[:, 0]])
    for j in range(3):
        np.add.at(n, F[:, j], c)
    n /= np.linalg.norm(n, axis=1, keepdims=True) + 1e-12
    k = KDTree(len(P))
    for i, p in enumerate(P):
        k.insert(p, i)
    k.balance()
    ob.data.shade_smooth()
    m = [n[[i for _, i, _ in k.find_n(v.co, 12)]].sum(0) for v in ob.data.vertices]
    ob.data.normals_split_custom_set_from_vertices([(q / (np.linalg.norm(q) + 1e-9)).tolist() for q in m])

def choisir(obs, actif):
    bpy.ops.object.select_all(action="DESELECT")
    for q in obs:
        q.select_set(True)
    bpy.context.view_layer.objects.active = actif

def main():
    from concurrent.futures import ThreadPoolExecutor
    import relief
    import rendu
    sc = rendu.scene(64, 1, [], 6)
    FAITS = {"Crane": crane, "Casque": casque, "Regard": regard, "Machoire": machoire, "Cage": cage, "EpauleD": epaule, "BrasD": bras, "AvantD": avant, "MainD": griffes, "PoingD": poing, "Poignee": poignee, "Lame": lame, "Saya": saya}
    with ThreadPoolExecutor(6) as ex:
        pieces = dict(zip(FAITS, ex.map(lambda f: f(), FAITS.values())))
    print("sculpture", round(time.time() - T0, 1), "s ; faces fines", {n: sum(len(q[1]) for q in p.fin) for n, p in pieces.items()})
    M, hauts, legers = matieres(), {}, {}
    for nom, p in pieces.items():
        hauts[nom] = objet("H" + nom, p.fin, M)
        obs = [alleger(*q) for q in p.leger]
        for o, (P, F, n) in zip(obs, p.leger):
            if n and n > 100:
                normales(o, np.asarray(P, float), np.asarray(F, int))
            else:
                o.data.shade_smooth(), o.data.set_sharp_from_angle(angle=math.radians(50))
        choisir(obs, obs[0])
        if len(obs) > 1:
            bpy.ops.object.join()
        legers[nom] = bpy.context.view_layer.objects.active
    # dépliage commun
    choisir(legers.values(), legers["Crane"])
    bpy.ops.object.mode_set(mode="EDIT"), bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(82), island_margin=.0025, area_weight=.2)
    bpy.ops.object.mode_set(mode="OBJECT")
    # report des détails
    sc.render.bake.use_selected_to_active, sc.render.bake.cage_extrusion, sc.render.bake.max_ray_distance, sc.render.bake.margin = True, .09, .24, 6
    cible = bpy.data.materials.new("cible")
    cible.use_nodes = True
    im = {n: bpy.data.images.new(n, 2 * TEX, 2 * TEX) for n in ("peau", "lueur")}
    im["lueur"].colorspace_settings.name = "Non-Color"
    noeud = cible.node_tree.nodes.new("ShaderNodeTexImage")
    cible.node_tree.nodes.active = noeud
    for q in legers.values():
        q.data.materials.clear(), q.data.materials.append(cible)
    for passe in ("peau", "lueur"):
        noeud.image = im[passe]
        for m, em, em2, sortie in M.values():
            m.node_tree.links.new((em if passe == "peau" else em2).outputs[0], sortie.inputs[0])
        for k, nom in enumerate(pieces):
            for n in hauts:
                hauts[n].hide_render = n != nom
            choisir([hauts[nom], legers[nom]], legers[nom])
            sc.render.bake.use_clear = k == 0
            bpy.ops.object.bake(type="EMIT")
    print("report", round(time.time() - T0, 1), "s")
    def lire(q):
        a = np.zeros(q.size[0] * q.size[1] * 4, np.float32)
        q.pixels.foreach_get(a)
        return a.reshape(TEX, 2, TEX, 2, 4).mean((1, 3))[::-1, :, :3]
    peau, lueur = lire(im["peau"]), lire(im["lueur"]).mean(2)
    for a, nom in ((np.clip(peau, 0, 1), "Peau"), (np.repeat(np.clip(lueur, 0, 1)[..., None], 3, 2), "Lueur")):
        q = bpy.data.images.new(nom, TEX, TEX)
        q.pixels.foreach_set(np.concatenate([a, np.ones((TEX, TEX, 1))], 2)[::-1].astype(np.float32).ravel())
        q.filepath_raw, q.file_format = f"{ICI}/images/Spectre{nom}1.png", "PNG"
        q.save()
    centres, triangles, objets = {}, {}, []
    def ecrire(nom, ob, retourne=False):
        me = ob.data
        me.calc_loop_triangles()
        nl = len(me.loops)
        co, no, uv = (np.zeros(q, np.float32) for q in (3 * len(me.vertices), 3 * nl, 2 * nl))
        vi, tl = np.zeros(nl, np.int32), np.zeros(3 * len(me.loop_triangles), np.int32)
        me.vertices.foreach_get("co", co), me.loops.foreach_get("vertex_index", vi), me.loop_triangles.foreach_get("loops", tl)
        me.corner_normals.foreach_get("vector", no)
        co, no = co.reshape(-1, 3)[vi], no.reshape(-1, 3)
        me.uv_layers.active.data.foreach_get("uv", uv)
        uv = uv.reshape(-1, 2).copy()
        uv[:, 1] = 1 - uv[:, 1]
        V, inv = np.unique(np.round(np.concatenate([co, no, uv], 1), 5), axis=0, return_inverse=True)
        F = inv.reshape(-1)[tl].reshape(-1, 3)
        F = F[(F[:, 0] != F[:, 1]) & (F[:, 1] != F[:, 2]) & (F[:, 0] != F[:, 2])]  # triangles écrasés : font planter Blender
        _, un = np.unique(np.sort(F, 1), axis=0, return_index=True)
        F = F[np.sort(un)]
        garde, F = np.unique(F, return_inverse=True)
        V, F = V[garde], F.reshape(-1, 3)
        if retourne:
            V[:, [0, 3]] *= -1
            F = F[:, ::-1]
        assert np.isfinite(V).all(), nom
        c = (V[:, :3].min(0) + V[:, :3].max(0)) / 2
        V[:, :3] -= c
        # pièce transparente : Studio dessine les triangles dans l'ordre du fichier ; d'abord ceux qui regardent vers le dedans, puis ceux du dehors
        a, b, d = (V[F[:, i], :3] for i in range(3))
        dehors = (np.cross(b - a, d - a) * ((a + b + d) / 3 + [c[0], 0, 0])).sum(1) > 0
        F = np.concatenate([F[~dehors], F[dehors]])
        with open(f"{ICI}/objets/Spectre{nom}.mesh", "wb") as s:
            s.write(b"version 2.00\n" + struct.pack("<HBBII", 12, 40, 12, len(V), len(F)))
            s.write(b"".join(struct.pack("<8f4b4B", *v, 0, 0, 0, 127, 255, 255, 255, 255) for v in V) + F.astype("<u4").tobytes())
        centres[nom], triangles[nom] = [round(float(q), 4) for q in c], len(F)
        me2 = bpy.data.meshes.new(f"Spectre{nom}")  # pour la publication (Studio X, Y, Z = Blender -X, Z, Y)
        tourne = lambda q: (-float(q[0]), float(q[2]), float(q[1]))
        me2.from_pydata([tourne(v) for v in V], [], F.tolist())
        me2.shade_smooth()
        me2.normals_split_custom_set_from_vertices([tourne(v[3:6]) for v in V])
        l = me2.uv_layers.new()
        for q in me2.loops:
            l.data[q.index].uv = (float(V[q.vertex_index][6]), 1 - float(V[q.vertex_index][7]))
        objets.append(bpy.data.objects.new(f"Spectre{nom}", me2))
        bpy.context.scene.collection.objects.link(objets[-1])
    for nom, q in legers.items():
        ecrire(nom, q)
        if nom in ("EpauleD", "BrasD", "AvantD", "MainD", "PoingD"):
            ecrire(nom[:-1] + "G", q, True)
    json.dump(centres, open(f"{ICI}/objets/Spectre.json", "w"))
    print(triangles, "au total", sum(triangles.values()), "triangles,", len(triangles), "pièces", round(time.time() - T0, 1), "s")
    relief.export(objets, f"{ICI}/objets/Spectre.fbx")
    voir({q.name.removeprefix("Spectre"): q.data for q in objets})
    print("fini", round(time.time() - T0, 1), "s")
    assert sum(n for q, n in triangles.items() if q not in EMOTE) < 10900, "trop lourd pour un téléphone"

def voir(modeles):
    """Contrôle : le spectre éclairé, autour d'un joueur gris : face, dos, trois quarts, bras refermés, puis le visage de près."""
    import rendu
    from mathutils import Matrix, Vector
    sc = rendu.scene(64, 40, [], 40)
    def matiere(alpha):
        m = bpy.data.materials.new("m")
        m.use_nodes = True
        N = m.node_tree
        b, sortie = N.nodes["Principled BSDF"], N.nodes["Material Output"]
        t, l = N.nodes.new("ShaderNodeTexImage"), N.nodes.new("ShaderNodeTexImage")
        t.image, l.image = bpy.data.images.load(f"{ICI}/images/SpectrePeau1.png"), bpy.data.images.load(f"{ICI}/images/SpectreLueur1.png")
        l.image.colorspace_settings.name = "Non-Color"
        N.links.new(t.outputs[0], b.inputs["Base Color"]), N.links.new(t.outputs[0], b.inputs["Emission Color"]), N.links.new(l.outputs[0], b.inputs["Emission Strength"])
        b.inputs["Roughness"].default_value = .6
        g, k = N.nodes.new("ShaderNodeNewGeometry"), N.nodes.new("ShaderNodeMath")
        k.operation, k.inputs[0].default_value = "MULTIPLY_ADD", -alpha
        k.inputs[2].default_value = alpha
        N.links.new(g.outputs["Backfacing"], k.inputs[1]), N.links.new(k.outputs[0], b.inputs["Alpha"])
        return m
    gris = bpy.data.materials.new("g")
    gris.diffuse_color = (.3, .3, .35, 1)
    copies = {}
    for nom, me in modeles.items():
        copies[nom] = me
    # la scène a été vidée : on relit les .mesh
    from dragon import lire
    C = json.load(open(f"{ICI}/objets/Spectre.json"))
    B = np.array([[-1, 0, 0], [0, 0, 1], [0, 1, 0]], float)
    M_ = {}
    for nom in C:
        v, tr = lire(f"{ICI}/objets/Spectre{nom}.mesh")
        me = bpy.data.meshes.new(nom)
        me.from_pydata((v[:, :3] @ B.T).tolist(), [], tr.tolist())
        me.shade_smooth()
        me.normals_split_custom_set_from_vertices((v[:, 3:6] @ B.T).tolist())
        l = me.uv_layers.new()
        for q in me.loops:
            l.data[q.index].uv = (float(v[q.vertex_index][6]), 1 - float(v[q.vertex_index][7]))
        me.materials.append(matiere(opacite(nom)))
        M_[nom] = me
    for k, (t, tour) in enumerate(((2, 0), (2, 180), (2, 50), (GARDE + .8, 35))):
        ici = Matrix.Translation((k * 9.5, 0, 0)) @ Matrix.Rotation(math.radians(tour), 4, "Z")
        for nom, p, R in pose(t)[0]:
            o = bpy.data.objects.new(nom, M_[nom])
            M = Matrix((B @ R @ B.T).tolist()).to_4x4()
            M.translation = Vector((B @ p).tolist())
            o.matrix_world = ici @ M
            sc.collection.objects.link(o)
        for c, d in (((0, 0, 0), (2, 1, 2)), ((-1.5, 0, 0), (1, 1, 2)), ((1.5, 0, 0), (1, 1, 2)), ((0, 0, -2), (2, 1, 2)), ((0, 0, 1.55), (1.2, 1.1, 1.1))):
            bpy.ops.mesh.primitive_cube_add(size=1)
            o = bpy.context.object
            o.data.materials.append(gris)
            o.matrix_world = ici @ Matrix.Translation(c) @ Matrix.Diagonal((*d, 1))
    for e, r, c in ((3.2, (50, 0, -35), (1, .97, 1)), (1.6, (65, 0, 150), (.65, .5, 1))):
        l = bpy.data.objects.new("S", bpy.data.lights.new("S", "SUN"))
        l.data.energy, l.data.color, l.data.angle, l.rotation_euler = e, c, .1, tuple(math.radians(q) for q in r)
        sc.collection.objects.link(l)
    w = bpy.data.worlds.new("w")
    w.use_nodes = True
    w.node_tree.nodes["Background"].inputs[0].default_value = (.045, .04, .07, 1)
    sc.world, sc.render.film_transparent = w, False
    cam = sc.camera
    cam.data.ortho_scale = 39
    cam.location, cam.rotation_euler = (14.2, -30, 7.0), (math.radians(80), 0, 0)
    sc.render.resolution_x, sc.render.resolution_y, sc.cycles.max_bounces, sc.cycles.transparent_max_bounces = 2000, 620, 4, 24
    rendu.image(sc, f"{ICI}/apercu/spectre_seul.png")
    cam.data.ortho_scale = 6.2
    cam.location, cam.rotation_euler = (0, -30, 6.0), (math.radians(87), 0, 0)
    sc.render.resolution_x, sc.render.resolution_y = 1000, 900
    rendu.image(sc, f"{ICI}/apercu/spectre_visage.png")

if __name__ == "__main__":
    main()
