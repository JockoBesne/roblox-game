# Les objets de l'arène libre Inferno (#224), un par palier. Montage, couleurs, planches et export : entrainement_inferno.py.
# Repère : z vers le haut, face visible vers -Y (la caméra du jeu, derrière le joueur) ; objet posé sur z = 0, environ 2 de large.
# p(couleur) donne le maillage de cette couleur (PARTS dans entrainement_inferno.py) ; p(couleur, True) : faces à plat, sans arêtes marquées.
import math
import os
import random
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import entrainement_gladiator as g  # noqa: E402
import entrainement_neon as n  # noqa: E402
import objets as o  # noqa: E402

V = Vector


# --- Outils ----------------------------------------------------------------------------------------------------------
def ogive(w: float, h: float, steps: int = 4):
    """Contour d'une baie en arc brisé, posée sur v = 0."""
    r, hs = w / 2, h - 0.866 * w
    right = [(-r + w * math.cos(math.radians(60 * i / steps)), hs + w * math.sin(math.radians(60 * i / steps))) for i in range(steps + 1)]
    return [(-r, 0), (r, 0)] + right + [(-u, v) for u, v in reversed(right[:-1])]


def outward(x: float, y: float, z: float, deg: float):
    """Repère posé sur un mur dont l'extérieur regarde dans la direction deg (270 : vers la caméra)."""
    return o.T((x, y, z)) @ o.rot("Z", deg + 90)


def frame(bm, out, inn, z0: float, z1: float, m=o.I):
    """Paroi fermée entre deux contours [(x, y)] de même nombre de points : cuve, cadre."""
    loops = [[bm.verts.new(m @ V((x, y, z))) for x, y in pts] for pts, z in ((out, z0), (out, z1), (inn, z1), (inn, z0))]
    k = len(out)
    for a, b in zip(loops, loops[1:] + loops[:1]):
        for i in range(k):
            bm.faces.new((a[i], b[i], b[(i + 1) % k], a[(i + 1) % k]))


def shrink(pts, d: float):
    """Contour convexe rentré d'à peu près d."""
    out = []
    for i, q in enumerate(pts):
        a, b, c = V(pts[i - 1]), V(q), V(pts[(i + 1) % len(pts)])
        u, v = (a - b).normalized(), (c - b).normalized()
        half = (u + v).normalized()
        out.append(tuple(b + half * d / max(0.35, math.sqrt((1 - u.dot(v)) / 2))))
    return out


BAT = [(0, -0.42), (0.12, -0.2), (0.3, -0.34), (0.42, -0.12), (0.66, -0.24), (0.76, 0.0), (1.0, -0.08), (0.86, 0.26), (0.6, 0.4), (0.48, 0.24),
       (0.2, 0.14), (0.14, 0.2), (0.12, 0.4), (0.04, 0.26)]


def bat(bm, half: float, thick: float, m=o.I):
    """Chauve-souris découpée, demi-envergure half, face à -Y."""
    pts = BAT + [(-u, v) for u, v in reversed(BAT[1:])]
    o.slab(bm, [(u * half, v * half) for u, v in pts], thick, m)


def pinnacle(p, at, h: float, r: float, color: str = "Main", tip: str = "Trim"):
    """Pinacle gothique : pyramide à quatre pans, pointe ornée."""
    x, y, z = at
    o.rod(p(color), (x, y, z), (x, y, z + h), r, r * 0.12, 4)
    o.ball(p(tip), (x, y, z + h), r * 0.32, segs=6, rings=4)


def candle(p, at, h: float, r: float, wax: str = "Bone"):
    x, y, z = at
    o.rod(p(wax), (x, y, z), (x, y, z + h), r, r * 0.9, 6)
    o.lathe(p("Lit"), [(0, 0), (r * 0.9, r * 0.75), (r * 3.2, 0)], o.T((x, y, z + h + r * 0.2)), 5)


# --- Charges ---------------------------------------------------------------------------------------------------------
def chaudron(p):  # chaudron de sorcière qui déborde, une louche en os plantée dedans
    prof = [(0.16, 0.3), (0.24, 0.56), (0.42, 0.8), (0.68, 0.9), (0.94, 0.84), (1.14, 0.7), (1.24, 0.67)]
    o.lathe(p("Main"), [(0.14, 0)] + prof + [(1.24, 0)], segs=22)
    g.revolve(p("Trim"), [(1.17, 0.66), (1.22, 0.82), (1.32, 0.85), (1.38, 0.79), (1.36, 0.68)], segs=22)

    def r(z):
        return o.lerp(prof, z)

    g.revolve(p("Trim"), [(0.62, r(0.62) + 0.025), (0.74, r(0.74) + 0.025), (0.74, r(0.74) - 0.03), (0.62, r(0.62) - 0.03)], segs=22)
    for i in range(8):  # rivets
        a = math.radians(45 * i + 22)
        o.disc(p("Dark"), (0.925 * math.cos(a), 0.925 * math.sin(a), 0.68), (math.cos(a), math.sin(a), 0), 0.045, 0.05, 6)
    o.lathe(p("Lit"), [(1.2, 0), (1.2, 0.7), (1.31, 0.69), (1.345, 0.4), (1.35, 0)], segs=22)  # potion
    for x, y, q in ((-0.34, -0.3, 0.17), (0.08, -0.46, 0.1), (0.34, -0.2, 0.13), (-0.1, 0.12, 0.2), (0.2, 0.36, 0.14)):
        o.ball(p("Lit"), (x, y, 1.36), (q, q, q * 0.95), segs=10, rings=6)
    for x, y, z, q in ((-0.42, -0.2, 1.72, 0.07), (0.1, -0.1, 1.9, 0.09)):  # bulles qui montent
        o.ball(p("Lit"), (x, y, z), q, segs=6, rings=4)
    for a, low, w in ((232, 0.56, 0.085), (268, 0.86, 0.065), (301, 0.4, 0.09), (195, 0.7, 0.07)):  # coulures
        d = V((math.cos(math.radians(a)), math.sin(math.radians(a)), 0))
        pts = [d * 0.66 + V((0, 0, 1.36)), d * 0.8 + V((0, 0, 1.39)), d * 0.885 + V((0, 0, 1.31))]
        z = 1.14
        while z > low:
            pts.append(d * (max(r(z), 0.87) if z > 0.68 else r(z)) + V((0, 0, z)))
            z -= 0.22
        o.tine(p("Lit"), *pts, r0=w, r1=w, segs=7)
        for q in pts[1:3]:
            o.ball(p("Lit"), q, w, segs=7, rings=4)
        o.ball(p("Lit"), pts[-1], w * 1.25, segs=8, rings=5)
    for s in (-1, 1):  # anses
        o.box(p("Trim"), (s * 0.86, 0, 1.0), (0.14, 0.16, 0.16))
        o.band(p("Trim"), 0.2, 0.24, 0.075, o.T((s * 1.0, 0, 0.84)) @ o.rot("Y", s * 72), 12, 5)
    for a in (228, 312, 90):  # pieds griffus ; le joueur prend les deux de devant
        d = V((math.cos(math.radians(a)), math.sin(math.radians(a)), 0))
        o.tine(p("Dark"), d * 0.55 + V((0, 0, 0.36)), d * 0.8 + V((0, 0, 0.2)), d * 0.74 + V((0, 0, 0.02)), r0=0.15, r1=0.075, segs=5)
        for t in (-0.09, 0, 0.09):
            e = d * 0.76 + V((-d.y, d.x, 0)) * t
            o.tine(p("Trim"), (e.x, e.y, 0.05), (e.x + d.x * 0.12, e.y + d.y * 0.12, 0.0), r0=0.045, r1=0.01, segs=3)
    a, b = V((0.3, 0.2, 1.2)), V((0.86, 0.34, 2.02))  # louche : un os géant
    o.rod(p("Bone"), a, b, 0.055, 0.05, 7)
    side = V((0.8, 0, -0.55)).normalized()
    for s in (-1, 1):
        o.ball(p("Bone"), b + side * s * 0.075 + V((0.03, 0, 0.04)), 0.1, segs=8, rings=6)


def cercueil(p):  # cercueil de vampire en travers, capitonné, le couvercle ouvert derrière
    hexa = [(-1.12, -0.3), (0.5, -0.5), (1.12, -0.32), (1.12, 0.32), (0.5, 0.5), (-1.12, 0.3)]
    side = [(-1.12, 0.3), (0.5, 0.5), (1.12, 0.32)]
    m = o.T((0, 0, 0.12))

    def plate(color, d, z0, z1, at, d1=None):
        o.loft(p(color), [[(x, y, z) for x, y in q] for q, z in ((shrink(hexa, d), z0), (shrink(hexa, d if d1 is None else d1), z1))], at)

    plate("Main", 0.07, 0, 0.12, m, 0.0)
    frame(p("Main"), hexa, shrink(hexa, 0.08), 0.1, 0.56, m)
    big = shrink(hexa, -0.035)
    frame(p("Trim"), big, shrink(hexa, 0.07), 0.52, 0.6, m)
    frame(p("Trim"), big, shrink(hexa, 0.03), 0.06, 0.13, m)
    frame(p("Lit"), shrink(hexa, 0.07), shrink(hexa, 0.11), 0.48, 0.565, m)  # lueur tout autour
    plate("Cloth", 0.07, 0.1, 0.3, m)
    for i in range(6):  # capiton du fond
        for j in (-0.5, 0.5):
            x = -0.86 + 0.3 * i
            w = o.lerp(side, x) - 0.1
            o.ball(p("Cloth"), (x, j * w, 0.42), (0.19, w * 0.6, 0.09), segs=8, rings=4)
    o.ball(p("Bone"), (0.86, 0, 0.55), (0.17, 0.27, 0.12), segs=10, rings=6)
    for x, y in ((-1.0, -0.24), (-1.0, 0.24), (0.98, -0.28), (0.98, 0.28)):  # pieds
        o.lathe(p("Trim"), [(0, 0), (0, 0.06), (0.06, 0.09), (0.13, 0.05), (0.13, 0)], o.T((x, y, 0)), 8)
    slope = math.degrees(math.atan2(-0.2, 1.62))
    for x in (-0.86, -0.34, 0.18):  # poignées du flanc
        q = o.T((x, -o.lerp(side, x) - 0.03, 0.46)) @ o.rot("Z", slope)
        for e in (-1, 1):
            o.disc(p("Trim"), q @ V((e * 0.13, 0, 0)), (0, 1, 0), 0.05, 0.06, 7)
        o.band(p("Trim"), 0.13, 0.12, 0.045, q @ o.rot("X", 70) @ o.rot("Z", 180), 8, 5, 0.5)
    lid = o.T((0, 0.5, 0.7)) @ o.rot("X", 68) @ o.T((0, 0.5, 0))
    plate("Main", 0.0, 0.0, -0.1, lid)
    plate("Main", 0.0, -0.1, -0.2, lid, 0.13)
    frame(p("Trim"), big, shrink(hexa, 0.08), -0.04, 0.045, lid)
    plate("Cloth", 0.08, -0.02, 0.03, lid, 0.12)
    for i in range(6):
        for j in (-0.5, 0.5):
            x = -0.82 + 0.31 * i
            w = o.lerp(side, x) - 0.13
            o.ball(p("Cloth"), lid @ V((x, j * w, 0.03)), (0.17, w * 0.52, 0.07), segs=8, rings=4, turn=o.rot("X", 68))
    for i in range(5):
        o.ball(p("Trim"), lid @ V((-0.66 + 0.31 * i, 0, 0.06)), 0.035, segs=6, rings=4)
    o.box(p("Trim"), (0.5, 0.52, 0.7), (0.34, 0.07, 0.2))  # charnière, et compas qui tiennent le couvercle
    for x in (-1.02, 1.04):
        o.rod(p("Trim"), (x, 0.2, 0.68), lid @ V((x, 0.06, 0)), 0.022, 0.022, 5)


def orgue(p):  # grand orgue du vampire : tuyaux en flammes, ailes de chauve-souris
    o.box(p("Main"), (0, 0.16, 0.34), (2.0, 0.56, 0.68))  # soubassement
    o.box(p("Trim"), (0, 0.15, 0.03), (2.1, 0.66, 0.06))
    o.box(p("Trim"), (0, 0.15, 0.7), (2.08, 0.64, 0.05))
    for x in (-0.76, 0.76):  # panneaux ajourés
        for dx in (-0.12, 0.12):
            g.panel(p("Lit", True), ogive(0.15, 0.42), o.T((x + dx, -0.124, 0.13)))
            o.arcade(p("Trim"), 0.08, 0.105, 0.03, o.T((x + dx, -0.125, 0.42)), 6)
    for i, (y, z) in enumerate(((-0.42, 0.5), (-0.33, 0.58), (-0.24, 0.66))):  # trois claviers
        o.box(p("Main"), (0, y + 0.08, z - 0.05), (0.98, 0.24, 0.07))
        o.box(p("Bone"), (0, y, z), (0.9, 0.11, 0.035))
        for k in range(14):
            if k % 7 not in (2, 6):
                o.box(p("Dark"), (-0.39 + 0.06 * k, y + 0.02, z + 0.022), (0.03, 0.065, 0.025))
    for s in (-1, 1):
        o.slab(p("Main"), [(-0.5, 0.0), (0.1, 0.0), (0.1, 0.76), (-0.16, 0.76), (-0.5, 0.56)], 0.07, o.T((s * 0.52, 0, 0)) @ o.rot("Z", 90))
    o.box(p("Main"), (0, -0.42, 0.24), (0.7, 0.05, 0.4))
    o.box(p("Main"), (0, -0.1, -0.03), (2.14, 1.16, 0.06))  # estrade, que le joueur empoigne
    o.box(p("Trim"), (0, -0.685, -0.03), (2.16, 0.03, 0.075))
    for i in range(9):  # pédalier
        o.box(p("Bone" if i % 2 else "Dark"), (-0.32 + 0.08 * i, -0.56, 0.02), (0.045, 0.2, 0.035))
    o.slab(p("Bone"), [(-0.17, 0), (0.17, 0), (0.19, 0.22), (0, 0.19), (-0.19, 0.22)], 0.02, o.T((0, -0.17, 0.76)) @ o.rot("X", -14))  # partition

    def high(x):  # ligne des tuyaux : deux tourelles, deux plates-faces en creux, une flèche au centre
        a = abs(x)
        if a > 0.6:
            return 1.42 - 1.5 * abs(a - 0.79)
        if a > 0.24:
            return 0.62 + 0.9 * (a - 0.24)
        return 1.2 - 1.0 * a

    o.box(p("Dark"), (0, 0.3, 1.12), (1.92, 0.08, 0.84))
    k = 21
    for i in range(k):
        x = -0.95 + 1.9 * i / (k - 1)
        bay = 0 if abs(x) < 0.24 else 1 if abs(x) < 0.6 else 2
        y = 0.16 - (0.1 * math.cos(math.pi * x / 0.5) if bay == 0 else 0 if bay == 1 else 0.1 * math.cos(math.pi * (abs(x) - 0.79) / 0.42))
        r_, h = 0.043, high(x)
        o.lathe(p("Trim"), [(0.72, 0), (0.72, 0.012), (0.84, r_), (0.72 + h, r_), (0.72 + h, 0)], o.T((x, y, 0)), 7)
        o.box(p("Dark"), (x, y - r_ * 0.92, 0.9), (0.045, 0.02, 0.05))
        if i % 4 == 2 or i == 10:
            g.flame(p, (x, y, 0.72 + h - 0.01), 0.34 if i == 10 else 0.26, 0.055)
    for x in (-1.0, -0.6, -0.23, 0.23, 0.6, 1.0):  # montants et pinacles
        top = {1.0: 1.75, 0.6: 1.62, 0.23: 1.72}[abs(x)]
        o.box(p("Main"), (x, 0.13, (0.72 + top) / 2), (0.055, 0.2, top - 0.72))
        pinnacle(p, (x, 0.13, top), 0.3, 0.06)
    for s in (-1, 1):  # ailes
        ribs = [(0.0, 0.62), (0.3, 1.0), (0.62, 1.16), (0.74, 0.82), (0.64, 0.5)]
        edge = [(0, 0.0), (0.2, 0.2), (0.34, 0.12), (0.46, 0.34), (0.64, 0.44), (0.62, 0.64), (0.78, 0.8), (0.66, 0.92), (0.66, 1.18), (0.4, 1.02), (0, 0.8)]
        wing = o.T((s * 1.0, 0.2, 0.75)) @ o.rot("Z", -s * 16)
        o.slab(p("Cloth"), [(s * u, v) for u, v in edge][::s], 0.035, wing)
        for u, v in ((0.66, 1.18), (0.78, 0.8), (0.64, 0.44), (0.34, 0.12)):
            o.tine(p("Main"), wing @ V((0, 0, 0.62)), wing @ V((s * u * 0.55, -0.02, 0.62 + (v - 0.62) * 0.7 + 0.08)), wing @ V((s * u, 0, v)), r0=0.045, r1=0.012, segs=5)
        o.tine(p("Trim"), wing @ V((s * 0.66, 0, 1.16)), wing @ V((s * 0.7, 0, 1.36)), r0=0.03, r1=0.004, segs=5)
    for s in (-1, 1):  # chandeliers
        x, y = s * 0.74, -0.42
        o.lathe(p("Trim"), [(0, 0), (0, 0.13), (0.04, 0.04), (0.6, 0.025), (0.64, 0)], o.T((x, y, 0)), 8)
        o.tine(p("Trim"), (x - 0.15, y, 0.74), (x - 0.13, y, 0.62), (x, y, 0.57), (x + 0.13, y, 0.62), (x + 0.15, y, 0.74), r0=0.022, r1=0.022, segs=5)
        for dx, dz in ((-0.15, 0.73), (0, 0.64), (0.15, 0.73)):
            candle(p, (x + dx, y, dz), 0.12, 0.026)


def locomotive(p):  # train de l'enfer, l'avant vers +X, le tender plein de braises
    def wheel(x, s, r, spokes):
        m = o.T((x, s * 0.34, r)) @ o.rot("X", 90)
        big = r > 0.2
        o.band(p("Trim"), r - 0.025, r - 0.025, 0.065, m, 14 if big else 10, 3)
        o.disc(p("Trim"), m @ V((0, 0, 0)), (0, 1, 0), 0.06, 0.11, 5)
        for i in range(spokes):
            a = 2 * math.pi * i / spokes
            o.rod(p("Cloth"), m @ V((0.04 * math.cos(a), 0.04 * math.sin(a), 0)), m @ V(((r - 0.04) * math.cos(a), (r - 0.04) * math.sin(a), 0)), 0.026, 0.022, 3)

    along = o.T((0, 0, 0.74)) @ o.rot("Y", 90)
    o.lathe(p("Main"), [(-0.55, 0), (-0.55, 0.32), (0.62, 0.3), (0.62, 0)], along, 14)
    o.lathe(p("Dark"), [(0.6, 0), (0.6, 0.325), (0.98, 0.325), (1.0, 0.29), (1.0, 0)], along, 14)  # boîte à fumée
    o.lathe(p("Trim"), [(0.99, 0), (0.99, 0.24), (1.03, 0.22), (1.06, 0.1), (1.09, 0.09), (1.09, 0)], along, 10)
    for x in (0.05, 0.6, 0.97):  # cerclages
        n.wire(p("Trim"), x, 0.335 if x > 0.5 else 0.33 - 0.017 * (x + 0.55), 0.045, 14, along)
    for x, r, h in ((0.36, 0.115, 0.19), (-0.02, 0.135, 0.24)):  # dômes de vapeur
        o.lathe(p("Trim"), [(0, 0), (0, r * 1.2), (0.05, r), (h * 0.7, r * 0.95), (h * 0.95, r * 0.6), (h * 1.05, 0)], o.T((x, 0, 1.02)), 8)
    o.lathe(p("Dark"), [(0, 0), (0, 0.1), (0.24, 0.09), (0.36, 0.2), (0.42, 0.2), (0.52, 0.15), (0.52, 0)], o.T((0.8, 0, 1.03)), 10)  # cheminée
    n.wire(p("Trim"), 1.42, 0.2, 0.05, 10, o.T((0.8, 0, 0)))
    g.flame(p, (0.8, 0, 1.53), 0.62, 0.17)
    o.box(p("Dark"), (0.12, 0, 0.36), (2.0, 0.42, 0.14))  # châssis
    o.box(p("Trim"), (0.02, 0, 0.5), (1.5, 0.8, 0.04))  # tablier
    for s in (-1, 1):
        for x in (-0.42, 0.06, 0.52):
            wheel(x, s, 0.25, 6)
        wheel(0.97, s, 0.15, 5)
        y = s * 0.41
        o.box(p("Trim"), (0.05, y, 0.17), (1.0, 0.035, 0.05))  # bielles
        o.box(p("Trim"), (0.62, y + s * 0.03, 0.27), (0.62, 0.03, 0.04), o.I, o.rot("Y", -10))
        o.rod(p("Dark"), (0.82, s * 0.36, 0.36), (1.12, s * 0.36, 0.36), 0.105, 0.105, 10)
        for i in range(5):  # ouïes rougeoyantes le long de la chaudière
            a = V((-0.36 + 0.2 * i, s * 0.322, 0.77))
            o.box(p("Lit"), a, (0.09, 0.02, 0.17), o.I, o.rot("X", -s * 5))
        o.rod(p("Trim"), (-0.5, s * 0.33, 0.96), (0.95, s * 0.33, 0.96), 0.016, 0.016, 4)  # main courante
    # cabine
    for s in (-1, 1):
        o.slab(p("Main"), [(-0.98, 0.42), (-0.5, 0.42), (-0.5, 1.26), (-0.98, 1.26)], 0.05, o.T((0, s * 0.37, 0)))
        o.box(p("Trim"), (-0.74, s * 0.4, 0.8), (0.52, 0.03, 0.035))
        for x in (-0.86, -0.63):
            g.panel(p("Lit", True), ogive(0.16, 0.32), o.T((x, s * 0.398, 0.87)) @ o.rot("Z", 0 if s < 0 else 180))
    o.box(p("Main"), (-0.52, 0, 1.0), (0.05, 0.74, 0.52))
    o.box(p("Lit"), (-0.56, 0, 0.62), (0.04, 0.4, 0.3))  # foyer ouvert
    arc = [(0.47 * math.cos(math.pi * i / 8), 0.2 * math.sin(math.pi * i / 8)) for i in range(9)]
    o.slab(p("Cloth"), arc, 0.66, o.T((-0.74, 0, 1.24)) @ o.rot("Z", 90))
    o.slab(p("Trim"), [(u * 1.06, v * 1.06 - 0.02) for u, v in arc], 0.05, o.T((-0.41, 0, 1.24)) @ o.rot("Z", 90))
    for i in range(4):  # crête de piques sur le toit
        o.tine(p("Trim"), (-0.98 + 0.16 * i, 0, 1.42), (-1.02 + 0.16 * i, 0, 1.6), r0=0.035, r1=0.004, segs=4)
    # chasse-pierres
    for i in range(7):
        u = -1 + i / 3
        o.tine(p("Trim"), (1.12, u * 0.18, 0.42), (1.28 + 0.24 * (1 - abs(u)), u * 0.34, 0.03), r0=0.035, r1=0.03, segs=3)
    o.tine(p("Trim"), (1.28, -0.35, 0.05), (1.53, 0, 0.05), (1.28, 0.35, 0.05), r0=0.03, r1=0.03, segs=4)
    o.box(p("Dark"), (1.1, 0, 0.42), (0.1, 0.72, 0.1))
    o.lathe(p("Trim"), [(0, 0), (0, 0.1), (0.13, 0.115), (0.13, 0.08), (0.1, 0)], o.T((0.96, 0, 1.13)) @ o.rot("Y", 90), 10)  # phare
    o.disc(p("Lit"), (1.08, 0, 1.13), (1, 0, 0), 0.08, 0.04, 10)
    # tender
    o.box(p("Dark"), (-1.42, 0, 0.36), (0.8, 0.42, 0.12))
    for s in (-1, 1):
        o.slab(p("Main"), [(-1.82, 0.42), (-1.06, 0.42), (-1.06, 0.86), (-1.76, 0.96), (-1.86, 0.96)], 0.05, o.T((0, s * 0.36, 0)))
        o.box(p("Trim"), (-1.44, s * 0.39, 0.46), (0.78, 0.03, 0.04))
        bat(p("Trim"), 0.22, 0.03, o.T((-1.43, s * 0.39, 0.68)))
        for x in (-1.24, -1.62):
            wheel(x, s, 0.17, 5)
    for x in (-1.08, -1.82):
        o.box(p("Main"), (x, 0, 0.66), (0.05, 0.7, 0.46))
    for i in range(10):  # voie
        o.box(p("Dark"), (-1.86 + 0.36 * i, 0, -0.07), (0.17, 1.12 + 0.1 * (i % 2), 0.07))
    for s in (-1, 1):
        o.box(p("Trim"), (-0.2, s * 0.34, -0.015), (3.5, 0.06, 0.05))
        o.tine(p("Trim"), (-1.94, s * 0.34, -0.015), (-2.12, s * 0.36, 0.04), (-2.2, s * 0.4, 0.2), r0=0.035, r1=0.03, segs=4)  # rails tordus
        o.tine(p("Trim"), (1.54, s * 0.34, -0.015), (1.72, s * 0.37, 0.05), (1.78, s * 0.42, 0.24), r0=0.035, r1=0.03, segs=4)
    rng = random.Random(2)
    for i in range(14):
        x, y = rng.uniform(-1.72, -1.16), rng.uniform(-0.26, 0.26)
        z = 0.84 + 0.2 * (1 - (abs(x + 1.44) / 0.36) ** 2) * (1 - (y / 0.42) ** 2)
        o.ball(p("Lit" if i % 3 == 0 else "Dark"), (x, y, z), rng.uniform(0.09, 0.13), segs=5, rings=3)
    o.box(p("Dark"), (-1.03, 0, 0.4), (0.12, 0.14, 0.08))


def stalactites(p, rng, ring, z: float, deep: float):
    """Dessous arraché : roches pointues qui pendent."""
    for x, y, r in ring:
        h = deep * rng.uniform(0.6, 1.0)
        o.rod(p("Dark"), (x, y, z), (x + rng.uniform(-0.03, 0.03), y, z - h), r, 0.01, 5)


def porte(p):  # porte des Enfers : deux tours, un portail en feu, la lave qui coule sur les marches
    rng = random.Random(9)
    for s in (-1, 1):
        x = s * 0.74
        for z0, z1, w0, w1 in ((0, 0.16, 0.3, 0.3), (0.16, 1.3, 0.25, 0.215)):
            o.loft(p("Main"), [[(x + a * w, 0.05 + b * w, z) for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))] for z, w in ((z0, w0), (z1, w1))])
        for z in (0.16, 0.62, 1.3):
            w = o.lerp([(0.16, 0.25), (1.3, 0.215)], z) + 0.03
            o.box(p("Trim"), (x, 0.05, z), (2 * w, 2 * w, 0.045))
        g.panel(p("Lit", True), ogive(0.13, 0.38), o.T((x, -0.196, 0.78)))
        o.arcade(p("Trim"), 0.066, 0.09, 0.03, o.T((x, -0.19, 1.05)), 6)
        for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
            pinnacle(p, (x + a * 0.2, 0.05 + b * 0.2, 1.32), 0.34, 0.075)
            o.tine(p("Main"), (x + a * 0.27, 0.05 + b * 0.27, 0.0), (x + a * 0.21, 0.05 + b * 0.21, 0.6), r0=0.075, r1=0.03, segs=4)
        o.rod(p("Cloth"), (x, 0.05, 1.32), (x, 0.05, 2.02), 0.21, 0.01, 8)
        o.ball(p("Trim"), (x, 0.05, 2.02), 0.045, segs=7, rings=4)
        o.cloth(p("Cloth"), 0.22, 0.42, 0.015, o.T((x, -0.24, 0.6)), 1, 0.02, 6, 0.09)  # bannière à la chauve-souris
        bat(p("Trim"), 0.085, 0.02, o.T((x, -0.265, 0.42)))
        o.box(p("Trim"), (x, -0.24, 0.61), (0.28, 0.03, 0.03))
        m = o.T((s * 0.36, -0.5, 0))  # vasques
        o.lathe(p("Trim"), [(0, 0), (0, 0.07), (0.05, 0.03), (0.2, 0.03), (0.29, 0.1), (0.32, 0.1), (0.3, 0)], m, 8)
        g.flame(p, (s * 0.36, -0.5, 0.31), 0.3, 0.08)
    # mur et arc brisé
    door = ogive(0.72, 1.12, 6)
    top = [(0.5, 0), (0.5, 1.12), (0.3, 1.2), (0.0, 1.56), (-0.3, 1.2), (-0.5, 1.12), (-0.5, 0)]
    o.slab(p("Main"), top + [door[0]] + door[:1:-1] + [door[1]], 0.3, o.T((0, 0.05, 0)))
    for off, w, color in ((0.0, 0.05, "Trim"), (0.075, 0.03, "Trim")):  # voussures
        out = [V((u, -0.115 - 0.02 * (off == 0), v)) for u, v in ogive(0.72 + 2 * off, 1.12 + 1.2 * off, 6)[1:]] + [V((-0.36 - off, -0.115 - 0.02 * (off == 0), 0))]
        o.tine(p(color), *out, r0=w, r1=w, segs=5)
    for s in (-1, 1):  # rampants du gâble
        for i in range(4):
            q = V((s * 0.3, -0.05, 1.2)).lerp(V((0, -0.05, 1.56)), (i + 0.5) / 4)
            o.tine(p("Trim"), q, q + V((s * 0.09, 0, 0.12)), r0=0.03, r1=0.006, segs=4)
        o.rod(p("Trim"), (s * 0.3, -0.1, 1.2), (0, -0.1, 1.57), 0.03, 0.03, 5)
    o.tine(p("Trim"), (0, 0.0, 1.54), (0, 0.0, 1.86), r0=0.05, r1=0.006, segs=5)
    o.disc(p("Trim"), (0, -0.11, 1.33), (0, 1, 0), 0.085, 0.03, 12)
    o.disc(p("Lit"), (0, -0.125, 1.33), (0, 1, 0), 0.06, 0.03, 12)
    # portail : feu et tourbillon
    g.panel(p("Lit", True), door, o.T((0, 0.06, 0)))
    g.panel(p("Lit", True), door, o.T((0, 0.16, 0)) @ o.rot("Z", 180))  # vu de derrière
    for t in range(4):
        pts = []
        for i in range(7):
            a = math.pi * t / 2 + 0.36 * i
            r_ = 0.03 + 0.046 * i
            pts.append(V((r_ * math.cos(a), 0.05, 0.5 + 1.25 * r_ * math.sin(a))))
        o.tine(p("Cloth"), *pts, r0=0.008, r1=0.045, segs=4)
    for s in (-1, 1):  # vantaux de fer grands ouverts
        leaf = o.T((s * 0.37, -0.12, 0)) @ o.rot("Z", s * 62)
        half = [(0, 0.02), (-s * 0.34, 0.02), (-s * 0.34, 1.05), (-s * 0.24, 0.98), (-s * 0.1, 0.78), (0, 0.52)]
        for i in range(5):
            u = -s * (0.02 + 0.08 * i)
            h = o.lerp([(0, 0.52), (0.1, 0.78), (0.24, 0.98), (0.34, 1.05)], abs(u))
            o.rod(p("Dark"), leaf @ V((u, 0, 0.02)), leaf @ V((u, 0, h)), 0.017, 0.017, 4)
            o.tine(p("Trim"), leaf @ V((u, 0, h)), leaf @ V((u, 0, h + 0.1)), r0=0.03, r1=0.004, segs=4)
        for z in (0.08, 0.44):
            o.box(p("Dark"), (-s * 0.18, 0, z), (0.36, 0.035, 0.045), leaf)
    for i in range(4):  # marches, la lave coule au milieu
        o.box(p("Main"), (0, -0.2 - 0.12 * i, -0.02 - 0.05 * i), (1.06 + 0.1 * i, 0.16, 0.06))
        if i < 3:
            o.box(p("Lit"), (0.02 * (-1) ** i, -0.2 - 0.125 * i, -0.012 - 0.05 * i), (0.26 + 0.07 * i, 0.165, 0.065))
    for s in (-1, 1):  # nappes de lave qui débordent au pied des tours
        o.box(p("Lit"), (s * 0.8, -0.33, 0.0), (0.24, 0.16, 0.03))
        o.slab(p("Lit"), [(s * u, v) for u, v in ((-0.12, 0.015), (0.12, 0.015), (0.115, -0.15), (0.08, -0.25), (0.05, -0.15), (0.0, -0.31), (-0.05, -0.17), (-0.09, -0.21))][::s],
               0.035, o.T((s * 0.8, -0.405, 0)))
    o.loft(p("Dark"), [[(sx * (1.08 + q), 0.04 + sy * (0.36 + q * 0.6), z) for sx, sy in ((-1, -1), (-0.3, -1.15), (0.4, -1.1), (1, -1), (1.05, 0), (1, 1), (0, 1.1), (-1, 1), (-1.06, 0))]
                       for z, q in ((0.0, 0), (-0.14, -0.02), (-0.2, -0.12))])
    stalactites(p, rng, [(-0.86 + 0.215 * i + rng.uniform(-0.04, 0.04), y * rng.uniform(0.7, 1), rng.uniform(0.1, 0.16)) for i in range(9) for y in (-0.2, 0.26)], -0.15, 0.17)


def tower(p, x: float, y: float, z: float, h: float, r: float, roof: float, lit=(), segs: int = 9):
    """Tour ronde à toit pointu : hourd en surplomb, toit évasé, épi ; lit : (hauteur, direction) des fenêtres."""
    m = o.T((x, y, z))
    o.lathe(p("Main"), [(0, 0), (0, r * 1.08), (h * 0.7, r * 0.94), (h * 0.76, r * 1.2), (h, r * 1.2), (h, 0)], m, segs)
    n.wire(p("Trim"), h * 0.75, r * 1.13, r * 0.14, segs, m)
    o.lathe(p("Cloth"), [(h - 0.005, 0), (h - 0.005, r * 1.45), (h + roof * 0.16, r * 1.02), (h + roof * 0.55, r * 0.42), (h + roof, 0)], m, segs)
    o.tine(p("Trim"), m @ V((0, 0, h + roof * 0.93)), m @ V((0, 0, h + roof * 1.18)), r0=r * 0.1, r1=0.004, segs=4)
    for f, deg in lit:
        a = math.radians(deg)
        d = r * 1.2 * 0.985 if f > 0.76 else r * 1.0
        g.panel(p("Lit", True), ogive(r * 0.36, r * 0.8, 3), outward(x + d * math.cos(a), y + d * math.sin(a), z + f * h, deg))


def chateau(p):  # château du vampire au sommet d'un pic, chemin en lacets et nuée de chauves-souris
    rng = random.Random(21)
    rings, k = [], 14
    jag = [rng.uniform(0.9, 1.1) for _ in range(k)]
    for z, r in ((0, 1.02), (0.1, 0.98), (0.34, 0.78), (0.42, 0.79), (0.66, 0.6), (0.74, 0.62), (0.86, 0.56)):
        rings.append([(r * jag[i] * rng.uniform(0.95, 1.05) * math.cos(2 * math.pi * i / k), 0.86 * r * jag[i] * rng.uniform(0.95, 1.05) * math.sin(2 * math.pi * i / k),
                       z + (rng.uniform(-0.03, 0.03) if 0 < z < 0.86 else 0)) for i in range(k)])
    o.loft(p("Dark"), rings)
    for a, r, h, w in ((200, 0.84, 0.5, 0.17), (222, 0.9, 0.34, 0.14), (335, 0.86, 0.56, 0.18), (312, 0.92, 0.3, 0.13), (20, 0.84, 0.44, 0.16), (160, 0.85, 0.4, 0.17)):  # aiguilles
        x, y = r * math.cos(math.radians(a)), 0.86 * r * math.sin(math.radians(a))
        o.rod(p("Dark"), (x, y, 0), (x * 0.93, y * 0.93, h), w, 0.015, 5)
    skin = BVHTree.FromBMesh(p("Dark"))
    for i in range(44):  # escalier taillé dans le pic, en lacets, éclairé de loin en loin
        t = i / 43
        a = math.radians(270 + 40 * math.sin(3 * math.pi * t + 0.5) * (1 - 0.5 * t))
        d = V((math.cos(a), math.sin(a), 0))
        hit = skin.ray_cast(d * 2 + V((0, 0, 0.05 + 0.8 * t)), -d)[0]
        o.box(p("Main"), hit - d * 0.03, (0.085, 0.17, 0.05), o.I, o.rot("Z", math.degrees(a) + 90))
        if i % 7 == 3:
            o.ball(p("Lit"), hit + d * 0.05 + V((0, 0, 0.07)), 0.022, segs=5, rings=3)
    z = 0.86
    o.box(p("Main"), (0, 0.06, z + 0.21), (0.62, 0.5, 0.42))  # logis
    o.slab(p("Cloth"), [(-0.29, z + 0.41), (0.29, z + 0.41), (0, z + 0.74)], 0.7, o.T((0, 0.06, 0)) @ o.rot("Z", 90))
    o.box(p("Main"), (0.02, -0.2, z + 0.24), (0.3, 0.16, 0.48))  # façade
    o.slab(p("Cloth"), [(-0.19, z + 0.46), (0.19, z + 0.46), (0, z + 0.78)], 0.22, o.T((0.02, -0.18, 0)))
    g.panel(p("Lit", True), ogive(0.14, 0.24), o.T((0.02, -0.282, z)))
    o.arcade(p("Trim"), 0.075, 0.1, 0.03, o.T((0.02, -0.285, z + 0.13)), 6)
    o.disc(p("Trim"), (0.02, -0.285, z + 0.37), (0, 1, 0), 0.075, 0.02, 12)
    o.disc(p("Lit"), (0.02, -0.292, z + 0.37), (0, 1, 0), 0.055, 0.02, 10)
    for x in (-0.24, 0.27):
        g.panel(p("Lit", True), ogive(0.07, 0.16, 3), o.T((x, -0.196, z + 0.16)))
    tower(p, 0.06, 0.16, z, 1.12, 0.15, 0.62, ((0.55, 250), (0.55, 290), (0.84, 235), (0.84, 270), (0.84, 305)), 10)  # donjon
    tower(p, -0.42, -0.1, z - 0.12, 0.82, 0.125, 0.46, ((0.5, 265), (0.84, 240), (0.84, 285)))
    tower(p, 0.47, -0.06, z - 0.1, 0.62, 0.13, 0.42, ((0.45, 270), (0.84, 250), (0.84, 295)))
    tower(p, -0.27, 0.3, z - 0.05, 0.95, 0.1, 0.42, ((0.84, 250),), 8)
    tower(p, 0.36, 0.32, z - 0.05, 0.78, 0.1, 0.4, ((0.84, 290),), 8)
    tower(p, -0.62, 0.2, z - 0.45, 0.62, 0.095, 0.34, ((0.84, 250),), 8)
    tower(p, 0.7, 0.14, z - 0.5, 0.6, 0.1, 0.34, ((0.84, 280),), 8)
    # échauguette accrochée au donjon
    m = o.T((0.23, 0.05, z + 0.6))
    o.lathe(p("Main"), [(-0.1, 0), (0, 0.06), (0.16, 0.06), (0.16, 0)], m, 7)
    o.lathe(p("Cloth"), [(0.155, 0), (0.155, 0.085), (0.38, 0)], m, 7)
    for (x0, y0), (x1, y1) in (((-0.42, -0.1), (-0.13, -0.24)), ((0.47, -0.06), (0.17, -0.24)), ((-0.42, -0.1), (-0.27, 0.3)), ((0.47, -0.06), (0.36, 0.32))):  # courtines
        a, b = V((x0, y0, z + 0.06)), V((x1, y1, z + 0.06))
        d = b - a
        w = o.T((a + b) / 2) @ o.rot("Z", math.degrees(math.atan2(d.y, d.x)))
        o.box(p("Main"), (0, 0, 0), (d.length, 0.06, 0.3), w)
        c = max(2, round(d.length / 0.075))
        for i in range(c):
            o.box(p("Main"), (-d.length / 2 + d.length * (i + 0.5) / c, 0, 0.175), (0.036, 0.06, 0.05), w)
    bridge = [V((-0.42, 0.05, z + 0.34)), V((-0.55, 0.12, z + 0.02))]
    g.beam(p("Main"), *bridge, 0.05)
    for x, y, h, s, tilt in ((-0.72, -0.2, 1.75, 0.13, 14), (-0.5, 0.0, 2.15, 0.09, -10), (0.52, -0.2, 2.0, 0.12, -16), (0.78, 0, 1.6, 0.09, 12), (0.34, 0, 2.45, 0.08, 8)):  # nuée
        bat(p("Trim"), s, 0.02, o.T((x, y, h)) @ o.rot("Y", tilt) @ o.rot("X", -20))


def cloche(p):  # cloche fêlée dans son beffroi de bois, une lueur dedans
    for y in (-0.52, 0.52):
        g.beam(p("Dark"), (-1.0, y, 0.07), (1.0, y, 0.07), 0.15)
        for s in (-1, 1):
            o.box(p("Trim"), (s * 0.96, y, 0.07), (0.07, 0.18, 0.18))
    for s in (-1, 1):
        g.beam(p("Dark"), (s * 0.8, -0.56, 0.18), (s * 0.8, 0.56, 0.18), 0.12)
        for y in (-1, 1):
            g.beam(p("Dark"), (s * 0.8, y * 0.47, 0.2), (s * 0.76, y * 0.09, 1.74), 0.12)
            o.box(p("Trim"), (s * 0.8, y * 0.445, 0.3), (0.15, 0.15, 0.06))
        g.beam(p("Dark"), (s * 0.79, -0.3, 0.8), (s * 0.79, 0.3, 0.8), 0.09)
        g.beam(p("Dark"), (s * 0.77, 0, 1.3), (s * 0.44, 0, 1.72), 0.08)
        bat(p("Trim"), 0.13, 0.03, o.T((s * 0.62, -0.13, 1.6)) @ o.rot("Y", 180))  # chauves-souris endormies
    g.beam(p("Dark"), (-0.98, 0, 1.78), (0.98, 0, 1.78), 0.17)
    m = o.T((0, 0, 1.66)) @ o.rot("Y", 4.5) @ o.T((0, 0, -1.66))  # elle balance
    prof = [(0.44, 0.6), (0.48, 0.64), (0.56, 0.585), (0.72, 0.48), (0.95, 0.41), (1.2, 0.37), (1.34, 0.3), (1.42, 0.17)]
    o.lathe(p("Main"), [(0.44, 0.5)] + prof + [(1.44, 0)], m, 22)
    o.lathe(p("Lit"), [(0.47, 0), (0.47, 0.5), (0.52, 0.5), (0.52, 0)], m, 18)
    for z in (0.6, 0.68, 1.16, 1.24):
        n.wire(p("Trim"), z, o.lerp(prof, z) + 0.006, 0.035, 22, m)
    for i in range(12):  # clous dorés
        a = 2 * math.pi * i / 12
        o.ball(p("Trim"), m @ V((0.445 * math.cos(a), 0.445 * math.sin(a), 0.85)), 0.03, segs=6, rings=3)

    def skin(deg, z, out=0.004):
        r = o.lerp(prof, z) + out
        return m @ V((r * math.cos(math.radians(deg)), r * math.sin(math.radians(deg)), z))

    crackle = [(247, 0.5), (254, 0.66), (244, 0.8), (257, 0.93), (249, 1.08), (258, 1.2)]
    o.tine(p("Lit"), *[skin(a, z) for a, z in crackle], r0=0.045, r1=0.012, segs=4)  # fêlure
    for (a, z), (b, y) in (((254, 0.66), (272, 0.76)), ((257, 0.93), (276, 0.98)), ((244, 0.8), (229, 0.88))):
        o.tine(p("Lit"), skin(a, z), skin(b, y), r0=0.028, r1=0.006, segs=4)
    for k in range(3):  # anses de suspension
        o.band(p("Trim"), 0.1, 0.13, 0.045, m @ o.T((0, 0, 1.5)) @ o.rot("Z", 60 * k) @ o.rot("X", 90), 8, 4)
    o.rod(p("Dark"), m @ V((0, 0, 0.6)), m @ V((0.03, 0, 0.4)), 0.035, 0.035, 6)
    o.ball(p("Trim"), m @ V((0.04, 0, 0.36)), 0.11, segs=10, rings=6)
    hoop = o.T((0.93, 0, 1.44)) @ o.rot("Y", 90)  # roue de volée et sa corde
    o.band(p("Dark"), 0.34, 0.34, 0.06, hoop, 14, 4)
    for k in range(3):
        o.box(p("Dark"), (0, 0, 0), (0.66, 0.04, 0.04), hoop @ o.rot("Z", 60 * k + 15))
    o.tine(p("Bone"), (0.93, -0.36, 1.44), (0.93, -0.4, 0.9), (0.95, -0.37, 0.3), r0=0.018, r1=0.018, segs=4)
    o.ball(p("Cloth"), (0.95, -0.37, 0.3), (0.045, 0.045, 0.09), segs=6, rings=4)
    side = o.rot("Z", 90)  # toit à deux pans
    o.slab(p("Cloth"), [(-0.46, 1.88), (-0.4, 1.88), (0, 2.22), (0.4, 1.88), (0.46, 1.88), (0.02, 2.34), (-0.02, 2.34)], 2.16, side)
    for x in (-0.98, 0.98):
        o.slab(p("Dark"), [(-0.4, 1.86), (0.4, 1.86), (0, 2.22)], 0.05, o.T((x, 0, 0)) @ side)
        o.disc(p("Trim"), (x, 0, 1.98), (1, 0, 0), 0.07, 0.09, 8)
    for j in range(4):  # rangs de bardeaux, dépareillés
        for i in range(9 - j % 2):
            x = -0.96 + 0.24 * i + 0.12 * (j % 2)
            for e in (-1, 1):
                a, b = V((x, e * (0.49 - 0.115 * j), 1.88 + 0.115 * j - 0.025 * ((i * 7 + j * 3) % 3))), V((x, e * (0.37 - 0.115 * j), 2.03 + 0.115 * j))
                o.feather(p("Cloth"), a, b, 0.215, 0.035, (1, 0, 0))
    o.rod(p("Trim"), (-1.1, 0, 2.34), (1.1, 0, 2.34), 0.03, 0.03, 5)
    for i in range(5):
        o.tine(p("Trim"), (-1.0 + 0.5 * i, 0, 2.34), (-1.0 + 0.5 * i, 0, 2.52), r0=0.04, r1=0.005, segs=4)


def corbillard(p):  # corbillard à panaches, vu de côté ; on le prend par le marchepied
    def wheel(x, s, r):
        m = o.T((x, s * 0.46, r)) @ o.rot("X", 90)
        o.band(p("Trim"), r - 0.025, r - 0.025, 0.055, m, 16, 4)
        o.disc(p("Trim"), m @ V((0, 0, 0)), (0, 1, 0), 0.065, 0.12, 6)
        for i in range(8):
            a = 2 * math.pi * i / 8 + 0.2
            o.rod(p("Cloth"), m @ V((0, 0, 0)), m @ V(((r - 0.03) * math.cos(a), (r - 0.03) * math.sin(a), 0)), 0.026, 0.02, 3)

    for s in (-1, 1):
        wheel(-0.66, s, 0.36)
        wheel(0.7, s, 0.28)
        o.tine(p("Dark"), (-1.0, s * 0.34, 0.5), (-0.66, s * 0.36, 0.38), (-0.3, s * 0.34, 0.44), (0.4, s * 0.34, 0.44), (0.7, s * 0.36, 0.32), (1.02, s * 0.34, 0.46), r0=0.035, r1=0.035, segs=4)
        o.box(p("Trim"), (-0.06, s * 0.52, 0.03), (0.66, 0.2, 0.06))  # marchepied
        for x in (-0.3, 0.18):
            g.beam(p("Dark"), (x, s * 0.5, 0.04), (x, s * 0.32, 0.46), 0.05)
    for x, r in ((-0.66, 0.36), (0.7, 0.28)):
        o.rod(p("Dark"), (x, -0.46, r), (x, 0.46, r), 0.035, 0.035, 6)
    o.box(p("Main"), (-0.16, 0, 0.5), (1.6, 0.68, 0.08))
    o.box(p("Main"), (-0.24, 0, 0.6), (1.4, 0.62, 0.16))  # bas de caisse
    for s in (-1, 1):
        o.box(p("Trim"), (-0.16, s * 0.345, 0.5), (1.62, 0.02, 0.035))
        o.box(p("Trim"), (-0.24, s * 0.315, 0.69), (1.42, 0.03, 0.035))
        bat(p("Trim"), 0.17, 0.03, o.T((-0.24, s * 0.32, 0.6)))
    o.box(p("Lit"), (-0.24, 0, 0.93), (1.24, 0.46, 0.46))  # intérieur éclairé, le cercueil à contre-jour
    for s in (-1, 1):
        o.slab(p("Dark"), [(-0.48, 0), (0.48, 0), (0.42, 0.17), (0.2, 0.22), (-0.4, 0.15)], 0.03, o.T((-0.24, s * 0.245, 0.72)))
        for i in range(4):  # colonnettes, arcs et rideaux
            x = -0.9 + 0.44 * i
            o.rod(p("Trim"), (x, s * 0.29, 0.68), (x, s * 0.29, 1.2), 0.03, 0.026, 6)
            o.box(p("Main"), (x, s * 0.29, 1.14), (0.08, 0.07, 0.05))
            if i < 3:
                c = x + 0.22
                o.slab(p("Main"), [(-0.2, 0.0), (-0.17, 0.0), (-0.1, 0.1), (0, 0.16), (0.1, 0.1), (0.17, 0.0), (0.2, 0.0), (0.2, 0.2), (-0.2, 0.2)], 0.04, o.T((c, s * 0.29, 1.02)))
                for e in (-1, 1):
                    o.slab(p("Cloth"), [(e * u, v) for u, v in ((0.19, 0.0), (0.19, 0.42), (0.02, 0.42), (0.13, 0.26), (0.11, 0.16), (0.15, 0.0))][::e], 0.03, o.T((c, s * 0.262, 0.7)))
    for x in (-0.92, 0.44):  # bouts de la caisse
        o.box(p("Main"), (x, 0, 0.95), (0.05, 0.56, 0.54))
    o.box(p("Trim"), (-0.24, 0, 1.24), (1.56, 0.74, 0.05))  # corniche et toit bombé
    roof = [(1.5, 0.68, 1.26), (1.36, 0.6, 1.36), (1.0, 0.42, 1.44), (0.5, 0.2, 1.47)]
    o.loft(p("Main"), [[(-0.24 + sx * w / 2, sy * d / 2, z) for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1))] for w, d, z in roof])
    o.lathe(p("Trim"), [(0, 0), (0, 0.14), (0.04, 0.1), (0.07, 0.13), (0.1, 0.05), (0.1, 0)], o.T((-0.24, 0, 1.46)), 8)  # couronne au faîte
    for k in range(6):
        a = math.pi * k / 3
        o.tine(p("Trim"), (-0.24 + 0.1 * math.cos(a), 0.1 * math.sin(a), 1.53), (-0.24 + 0.14 * math.cos(a), 0.14 * math.sin(a), 1.66), r0=0.03, r1=0.006, segs=4)
    for x in (-0.96, -0.24, 0.48):  # panaches
        for s in (-1, 1):
            at = o.T((x, s * 0.32, 1.26))
            o.lathe(p("Trim"), [(0, 0), (0, 0.05), (0.05, 0.025), (0.09, 0.05), (0.09, 0)], at, 6)
            for lean, h, w in ((0, 0.3, 0.055), (24, 0.24, 0.045), (-24, 0.24, 0.045)):
                o.lathe(p("Cloth"), [(0.07, 0), (0.12, w * 0.7), (h * 0.7, w), (h, 0)], at @ o.rot("Y", lean), 5)
    o.box(p("Main"), (0.72, 0, 0.62), (0.3, 0.6, 0.3))  # siège du cocher
    o.box(p("Cloth"), (0.7, 0, 0.8), (0.3, 0.56, 0.07))
    o.box(p("Cloth"), (0.55, 0, 0.95), (0.06, 0.56, 0.26), o.I, o.rot("Y", -10))
    o.feather(p("Main"), (0.84, 0, 0.5), (1.08, 0, 0.72), 0.58, 0.05, (0, 1, 0))
    for s in (-1, 1):  # lanternes
        o.tine(p("Trim"), (0.84, s * 0.3, 0.66), (0.9, s * 0.42, 0.72), (0.92, s * 0.43, 0.8), r0=0.02, r1=0.02, segs=4)
        q = o.T((0.92, s * 0.43, 0.8))
        o.lathe(p("Trim"), [(0, 0), (0, 0.06), (0.03, 0.06), (0.03, 0)], q, 6)
        o.lathe(p("Lit"), [(0.03, 0), (0.03, 0.045), (0.17, 0.055), (0.17, 0)], q, 6)
        o.lathe(p("Trim"), [(0.17, 0), (0.17, 0.08), (0.27, 0.015), (0.3, 0)], q, 6)
    o.tine(p("Dark"), (0.98, 0, 0.36), (1.3, 0, 0.34), (1.52, 0, 0.42), (1.6, 0, 0.56), r0=0.04, r1=0.025, segs=5)  # timon
    o.rod(p("Trim"), (1.44, -0.24, 0.4), (1.44, 0.24, 0.4), 0.025, 0.025, 5)
    o.ball(p("Trim"), (1.61, 0, 0.58), 0.045, segs=6, rings=4)


def moulin(p):  # moulin hanté posé sur ses meules, les ailes en feu
    for z, r in ((-0.0, 0.8), (0.15, 0.68)):  # meules rayonnées
        o.lathe(p("Main"), [(z, 0), (z, r * 0.97), (z + 0.03, r), (z + 0.12, r), (z + 0.15, r * 0.96), (z + 0.15, 0)], segs=22)
        for k in range(16):
            q = o.rot("Z", 22.5 * k + 6 * z * 10)
            o.box(p("Dark"), (0, -r * 0.97, z + 0.075), (0.035, 0.08, 0.09), q)
    n.wire(p("Trim"), 0.225, 0.69, 0.045, 22)
    body_ = [(0.3, 0.47), (0.72, 0.4), (0.74, 0.38), (1.42, 0.29)]
    o.lathe(p("Main"), [(0.3, 0), (0.3, 0.47), (0.7, 0.405), (0.7, 0)], o.rot("Z", 22.5), 8)
    o.lathe(p("Wood"), [(0.7, 0), (0.7, 0.385), (1.42, 0.29), (1.42, 0)], o.rot("Z", 22.5), 8)
    for k in range(8):  # poteaux d'angle
        a = math.radians(45 * k + 22.5)
        o.rod(p("Dark"), (0.385 * math.cos(a), 0.385 * math.sin(a), 0.7), (0.295 * math.cos(a), 0.295 * math.sin(a), 1.44), 0.026, 0.024, 4)
        b = a + math.pi / 4
        for r, z in ((0.352, 0.96), (0.32, 1.2)):  # planches
            o.rod(p("Dark"), (r * math.cos(a), r * math.sin(a), z), (r * math.cos(b), r * math.sin(b), z), 0.012, 0.012, 3)
    o.lathe(p("Dark"), [(0.68, 0), (0.68, 0.58), (0.72, 0.58), (0.72, 0)], o.rot("Z", 22.5), 8)  # galerie
    for k in range(16):
        a, b = math.radians(22.5 * k), math.radians(22.5 * k + 22.5)
        rr = 0.56 if k % 2 else 0.535
        q = 0.56 if (k + 1) % 2 else 0.535
        if k in (3, 4, 9):  # rambarde arrachée par endroits
            continue
        o.rod(p("Dark"), (rr * math.cos(a), rr * math.sin(a), 0.72), (rr * math.cos(a), rr * math.sin(a), 0.86), 0.014, 0.014, 3)
        o.rod(p("Dark"), (rr * math.cos(a), rr * math.sin(a), 0.85), (q * math.cos(b), q * math.sin(b), 0.85), 0.014, 0.014, 3)
    for k in range(4):
        a = math.radians(90 * k + 45)
        g.beam(p("Dark"), (0.54 * math.cos(a), 0.54 * math.sin(a), 0.7), (0.41 * math.cos(a), 0.41 * math.sin(a), 0.5), 0.04)
    g.panel(p("Lit", True), ogive(0.2, 0.3), o.T((0, -0.442, 0.31)) @ o.rot("X", -9))  # porte et fenêtres
    o.arcade(p("Trim"), 0.105, 0.135, 0.03, o.T((0, -0.42, 0.47)) @ o.rot("X", -9), 6)
    for deg in (225, 315, 45, 135, 180, 0):
        d = V((math.cos(math.radians(deg)), math.sin(math.radians(deg)), 0))
        g.panel(p("Lit", True), ogive(0.1, 0.18, 3), outward(d.x * 0.345, d.y * 0.345, 0.88, deg) @ o.rot("X", -7))
        o.box(p("Trim"), (0, 0, 0), (0.15, 0.04, 0.025), outward(d.x * 0.35, d.y * 0.35, 0.87, deg))
    o.lathe(p("Cloth"), [(1.4, 0), (1.4, 0.38), (1.5, 0.33), (1.72, 0.2), (1.92, 0.05), (1.95, 0)], o.rot("Z", 22.5), 8)  # calotte
    n.wire(p("Trim"), 1.41, 0.37, 0.035, 8, o.rot("Z", 22.5))
    o.tine(p("Trim"), (0, 0, 1.93), (0, 0, 2.16), r0=0.03, r1=0.004, segs=4)
    bat(p("Trim"), 0.15, 0.025, o.T((0, 0, 2.17)))
    hub = V((0, -0.44, 1.5))
    o.rod(p("Dark"), (0, -0.1, 1.5), hub + V((0, -0.05, 0)), 0.055, 0.055, 6)
    o.disc(p("Trim"), hub + V((0, -0.06, 0)), (0, 1, 0), 0.1, 0.07, 8)
    for k in range(4):  # ailes entoilées, déchirées, leurs bouts brûlent
        m = o.T(hub) @ o.rot("Y", 32 + 90 * k)
        o.box(p("Dark"), (0, 0, 0.52), (0.05, 0.05, 1.04), m)
        for x in (0.11, 0.2):
            o.box(p("Dark"), (x, 0, 0.61), (0.02, 0.025, 0.76), m)
        for i in range(7):
            o.box(p("Dark"), (0.1, 0, 0.24 + 0.125 * i), (0.24, 0.02, 0.02), m)
        torn = [(0.02, 0.24), (0.2, 0.24), (0.2, 0.5), (0.12, 0.55), (0.2, 0.62), (0.2, 0.8 - 0.07 * (k % 2)), (0.13, 0.74), (0.09, 0.86), (0.02, 0.8)]
        o.slab(p("Cloth"), torn, 0.012, m @ o.T((0, -0.018, 0)))
        for x, z, h in ((0.03, 0.98, 0.26), (0.14, 0.94, 0.2)):
            q = m @ V((x, 0, z))
            o.tine(p("Lit"), q - V((0, 0, 0.05)), q + V((0.02, -0.02, h * 0.5)), q + V((-0.02, 0, h)), r0=0.07, r1=0.004, segs=5)


def cathedrale(p):  # cathédrale gothique, une tour écroulée en feu ; on la prend par le pied de sa crypte
    o.lathe(p("Dark"), [(-0.3, 0), (-0.3, 0.92), (0.0, 0.92), (0.0, 0)], segs=20)
    o.lathe(p("Main"), [(-0.32, 0), (-0.32, 1.04), (-0.26, 1.0), (-0.26, 0)], segs=20)
    o.lathe(p("Main"), [(-0.05, 0), (-0.05, 1.0), (-0.02, 1.04), (0.02, 1.04), (0.035, 1.0), (0.035, 0)], segs=20)
    for k in range(20):  # crypte : une voûte éclairée entre deux colonnes
        a = 18 * k - 22
        c, t = math.cos(math.radians(a)), math.sin(math.radians(a))
        g.panel(p("Lit", True), ogive(0.16, 0.2, 2), outward(0.925 * c, 0.925 * t, -0.26, a))
        c, t = math.cos(math.radians(a + 9)), math.sin(math.radians(a + 9))
        o.rod(p("Trim"), (0.96 * c, 0.96 * t, -0.27), (0.96 * c, 0.96 * t, -0.04), 0.036, 0.03, 5)
    for x, y, turn in ((-0.78, -0.42, 10), (-0.86, -0.2, -8), (0.84, 0.0, 30), (0.8, 0.24, -12), (-0.74, 0.5, 14)):  # tombes du parvis
        o.slab(p("Trim"), [(-0.04, 0), (0.04, 0), (0.04, 0.09), (0.0, 0.13), (-0.04, 0.09)], 0.03, o.T((x, y, 0.03)) @ o.rot("Z", turn - 22))

    def win(w, h, x, y, z, deg):
        g.panel(p("Lit", True), ogive(w, h, 3), outward(x, y, z, deg))

    lo, hi = -0.42, 0.78  # nef, d'avant en arrière
    mid, long = (lo + hi) / 2, hi - lo
    side = o.rot("Z", 90)
    o.box(p("Main"), (0, mid, 0.36), (0.44, long, 0.66))
    o.slab(p("Cloth"), [(-0.26, 0.68), (0.26, 0.68), (0, 1.02)], long + 0.04, o.T((0, mid, 0)))
    o.rod(p("Trim"), (0, lo, 1.02), (0, hi + 0.03, 1.02), 0.022, 0.022, 4)
    for s in (-1, 1):
        o.box(p("Main"), (s * 0.32, mid, 0.2), (0.24, long, 0.34))  # bas-côtés
        o.slab(p("Cloth"), [(s * 0.2, 0.37), (s * 0.46, 0.37), (s * 0.2, 0.47)][::s], long + 0.02, o.T((0, mid, 0)))
        for i in range(5):  # travées : vitraux et arcs-boutants
            y = lo + 0.1 + 0.25 * i
            if i != 3:
                if i < 4:
                    win(0.12, 0.24, s * 0.443, y + 0.125, 0.09, 0 if s > 0 else 180)
                    win(0.12, 0.2, s * 0.223, y + 0.125, 0.47, 0 if s > 0 else 180)
                o.box(p("Main"), (s * 0.5, y, 0.26), (0.09, 0.055, 0.46))
                o.rod(p("Trim"), (s * 0.5, y, 0.49), (s * 0.5, y, 0.68), 0.045, 0.004, 4)
                g.beam(p("Main"), (s * 0.5, y, 0.44), (s * 0.22, y, 0.62), 0.045)
    y = 0.34  # transept
    o.box(p("Main"), (0, y, 0.36), (1.04, 0.3, 0.66))
    o.slab(p("Cloth"), [(-0.18, 0.68), (0.18, 0.68), (0, 1.0)], 1.08, o.T((0, y, 0)) @ side)
    for s in (-1, 1):
        face = outward(s * 0.523, y, 0, 0 if s > 0 else 180)
        o.disc(p("Lit"), (s * 0.525, y, 0.56), (1, 0, 0), 0.09, 0.01, 12)
        n.wire(p("Trim"), 0, 0.1, 0.03, 12, o.T((s * 0.53, y, 0.56)) @ o.rot("Y", 90))
        g.panel(p("Lit", True), ogive(0.14, 0.3), face @ o.T((0, -0.002, 0.06)))
        for e in (-1, 1):
            o.rod(p("Trim"), (s * 0.5, y + e * 0.15, 0.68), (s * 0.5, y + e * 0.15, 0.9), 0.045, 0.004, 4)
    for k in range(5):  # chevet
        a = math.radians(18 + 36 * k)
        d = V((math.cos(a), math.sin(a), 0))
        o.rod(p("Main"), (d.x * 0.2, hi + d.y * 0.18, 0.02), (d.x * 0.2, hi + d.y * 0.18, 0.66), 0.075, 0.07, 5)
        o.rod(p("Trim"), (d.x * 0.24, hi + d.y * 0.24, 0.6), (d.x * 0.24, hi + d.y * 0.24, 0.8), 0.035, 0.004, 4)
    o.rod(p("Cloth"), (0, hi, 0.66), (0, hi, 1.0), 0.27, 0.01, 8)
    o.lathe(p("Main"), [(0.9, 0), (0.9, 0.12), (1.12, 0.11), (1.12, 0)], o.T((0, y, 0)), 8)  # flèche
    for k in range(4):
        a = math.radians(45 + 90 * k)
        o.rod(p("Trim"), (0.12 * math.cos(a), y + 0.12 * math.sin(a), 1.04), (0.12 * math.cos(a), y + 0.12 * math.sin(a), 1.3), 0.03, 0.003, 4)
    o.rod(p("Cloth"), (0, y, 1.12), (0, y, 2.0), 0.12, 0.006, 8)
    o.ball(p("Trim"), (0, y, 1.98), 0.035, segs=6, rings=4)
    # façade
    f = -0.6
    for s, h in ((-1, 1.32), (1, 0.92)):
        x = s * 0.3
        o.box(p("Main"), (x, f, h / 2 + 0.02), (0.27, 0.3, h))
        for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
            o.box(p("Main"), (x + a * 0.13, f + b * 0.145, h / 2), (0.07, 0.07, h))
        for z in (0.44, 0.82):
            o.box(p("Trim"), (x, f, z), (0.36, 0.39, 0.028))
        g.panel(p("Lit", True), ogive(0.15, 0.28), o.T((x, f - 0.156, 0.03)))
        o.arcade(p("Trim"), 0.08, 0.105, 0.03, o.T((x, f - 0.16, 0.18)), 6)
        for dx in (-0.055, 0.055):
            g.panel(p("Lit", True), ogive(0.07, 0.24, 3), o.T((x + dx, f - 0.154, 0.5)))
    x, h = -0.3, 1.32  # tour debout : abat-sons, balustrade et pinacles
    for deg, dx, dy in ((270, 0, -0.156), (180, -0.141, 0), (0, 0.141, 0)):
        win(0.13, 0.34, x + dx, f + dy, 0.9, deg)
    o.box(p("Trim"), (x, f, h + 0.02), (0.38, 0.4, 0.04))
    for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
        o.rod(p("Main"), (x + a * 0.15, f + b * 0.16, h), (x + a * 0.15, f + b * 0.16, h + 0.3), 0.05, 0.005, 4)
    for i in range(3):
        o.box(p("Main"), (x - 0.08 + 0.08 * i, f - 0.17, h + 0.07), (0.035, 0.03, 0.08))
    rng = random.Random(8)  # tour écroulée : dents de pierre et brasier
    for i in range(9):
        a = 2 * math.pi * i / 9
        hh = rng.uniform(0.05, 0.26)
        o.box(p("Main"), (0.3 + 0.115 * math.cos(a), f + 0.125 * math.sin(a), 0.92 + hh / 2), (0.08, 0.08, hh), o.I, o.rot("Z", math.degrees(a)))
    g.flame(p, (0.3, f, 0.93), 0.5, 0.11)
    for bx, by, r in ((0.62, -0.7, 0.075), (0.74, -0.52, 0.055), (0.52, -0.82, 0.05), (0.68, -0.36, 0.045)):  # gravats
        o.box(p("Main"), (bx, by, 0.035 + r * 0.7), (r * 1.7, r * 1.5, r * 1.4), o.I, o.rot("Z", 700 * r) @ o.rot("X", 20))
    o.box(p("Main"), (0, f + 0.02, 0.36), (0.34, 0.24, 0.7))  # corps central, rosace et grand portail
    o.slab(p("Main"), [(-0.17, 0.7), (0.17, 0.7), (0, 1.0)], 0.2, o.T((0, f + 0.02, 0)))
    o.disc(p("Lit"), (0, f - 0.105, 0.61), (0, 1, 0), 0.115, 0.012, 14)
    n.wire(p("Trim"), 0, 0.125, 0.04, 14, o.T((0, f - 0.11, 0.61)) @ o.rot("X", 90))
    for k in range(4):
        o.box(p("Trim"), (0, 0, 0), (0.23, 0.012, 0.014), o.T((0, f - 0.115, 0.61)) @ o.rot("Y", 45 * k))
    g.panel(p("Lit", True), ogive(0.2, 0.36), o.T((0, f - 0.103, 0.03)))
    o.arcade(p("Trim"), 0.11, 0.145, 0.05, o.T((0, f - 0.11, 0.23)), 8)
    o.rod(p("Trim"), (0, f + 0.02, 0.98), (0, f + 0.02, 1.2), 0.04, 0.004, 4)


def slope(p, rings, k: int, rng, flat: float = 1.0, rough: float = 0.07):
    """Montagne : anneaux (hauteur, rayon) cabossés ; renvoie les anneaux."""
    jag = [rng.uniform(1 - rough, 1 + rough) for _ in range(k)]
    out = []
    for z, r in rings:
        out.append([(r * jag[i] * rng.uniform(0.97, 1.03) * math.cos(2 * math.pi * i / k), flat * r * jag[i] * rng.uniform(0.97, 1.03) * math.sin(2 * math.pi * i / k), z)
                    for i in range(k)])
    return out


def volcan(p):  # volcan en éruption : coulées qui se divisent, bombes de lave, cristaux au pied
    rng = random.Random(17)
    k = 22
    rings = slope(p, [(0, 1.16), (0.07, 1.12), (0.26, 0.9), (0.31, 0.88), (0.58, 0.64), (0.64, 0.62), (0.92, 0.44), (1.16, 0.33)], k, rng)
    lip = [(x, y, z + rng.uniform(-0.07, 0.09)) for x, y, z in rings[-1]]
    o.loft(p("Main"), rings[:-1] + [lip] + [[(x * 0.8, y * 0.8, z - 0.05) for x, y, z in lip], [(x * 0.62, y * 0.62, 0.96) for x, y, _ in lip]])
    skin = BVHTree.FromBMesh(p("Main"))
    o.lathe(p("Lit"), [(0.98, 0), (0.98, 0.27), (1.06, 0.23), (1.1, 0)], segs=14)

    def river(a0, r0, r1, wander, w0, w1, steps):
        pts = []
        for i in range(steps + 1):
            t = i / steps
            a = math.radians(a0 + wander * math.sin(4.2 * t + a0))
            r = r0 + (r1 - r0) * t
            hit = skin.ray_cast(V((r * math.cos(a), r * math.sin(a), 3)), V((0, 0, -1)))[0]
            pts.append((hit or pts[-1][0] - V((0, 0, 0.12)), w0 + (w1 - w0) * t, a))
        for (q0, w, a), (q1, _, _) in zip(pts, pts[1:]):
            o.feather(p("Lit"), q0, q1 + (q1 - q0) * 0.15, w, 0.05, (-math.sin(a), math.cos(a), 0))
        o.ball(p("Lit"), pts[-1][0], (w1 * 0.62, w1 * 0.62, w1 * 0.4), segs=7, rings=4)

    for a, r1, wander, w0, w1 in ((262, 1.1, 9, 0.12, 0.2), (228, 1.06, 12, 0.09, 0.15), (300, 1.08, 10, 0.1, 0.16), (335, 0.86, 8, 0.07, 0.1), (190, 0.9, 8, 0.07, 0.11),
                                  (90, 1.05, 9, 0.1, 0.16), (45, 0.95, 9, 0.08, 0.12), (140, 0.95, 9, 0.08, 0.12)):
        river(a, 0.27, r1, wander, w0, w1, 9)
    o.lathe(p("Lit"), [(1.0, 0), (1.0, 0.2), (1.18, 0.11), (1.5, 0.06), (1.78, 0)], segs=8)  # gerbe
    for i in range(10):
        a = math.radians(36 * i + 12)
        d = V((math.cos(a), math.sin(a), 0))
        far, high = (0.62, 1.62) if i % 2 else (0.36, 2.02)
        far, high = far * rng.uniform(0.85, 1.1), high + rng.uniform(-0.08, 0.1)
        q = [d * 0.12 + V((0, 0, 1.04)), d * far * 0.42 + V((0, 0, 1.04 + (high - 1.04) * 0.78)), d * far * 0.72 + V((0, 0, high)), d * far * 0.95 + V((0, 0, high - 0.08)), d * far * 1.12 + V((0, 0, high - 0.27))]
        o.tine(p("Lit"), *q, r0=0.05, r1=0.012, segs=4)
        at = d * far * 1.2 + V((0, 0, high - 0.4))
        if i % 3 == 0:  # bombes de roche
            o.ball(p("Dark"), at, rng.uniform(0.055, 0.08), segs=6, rings=4)
        else:
            o.ball(p("Lit"), at, 0.035, segs=5, rings=3)
    for a in (205, 246, 281, 318, 350, 20, 70, 115, 160):  # orgues de basalte et cristaux au pied
        d = V((math.cos(math.radians(a)), math.sin(math.radians(a)), 0))
        t = V((-d.y, d.x, 0))
        base = d * 1.02
        for j, (dt, h, r) in enumerate(((0, 0.34, 0.07), (0.1, 0.24, 0.055), (-0.1, 0.2, 0.05))):
            q = base + t * dt
            if a in (205, 318, 70):
                o.crystal(p("Trim"), q, q + d * 0.1 + t * dt * 0.8 + V((0, 0, h * 1.15)), r)
            else:
                o.rod(p("Dark"), (q.x, q.y, 0), (q.x + d.x * 0.03, q.y + d.y * 0.03, h * 0.8), r * 1.1, r * 0.85, 6)
    for a, z in ((214, 0.42), (276, 0.72), (318, 0.52), (244, 0.86), (345, 0.4), (30, 0.5), (110, 0.6), (165, 0.45)):  # arbres calcinés
        d = V((math.cos(math.radians(a)), math.sin(math.radians(a)), 0))
        hit = skin.ray_cast(d * 2 + V((0, 0, z)), -d)[0]
        o.tine(p("Cloth"), hit - V((0, 0, 0.03)), hit + V((0.01, 0, 0.1)), hit + V((-0.01, 0, 0.2)), r0=0.022, r1=0.004, segs=4)
        for e, h in ((1, 0.09), (-1, 0.13)):
            o.tine(p("Cloth"), hit + V((0, 0, h)), hit + V((e * 0.07, 0, h + 0.06)), r0=0.012, r1=0.002, segs=3)


FIRST, VOLCANO = 5.6, 56.0  # plus grande dimension, en studs, aux paliers 1 et 59
ILE = 50  # l'Enfer entier est dessiné en studs, puis rangé au 1/50


def size(tier: int) -> float:
    """Plus grande dimension de l'objet du palier, en studs : + 4 % par palier."""
    return FIRST * (VOLCANO / FIRST) ** (tier / 58)


def stamp(p, draw, m=o.I, turn: float = 0.0, studs: float = 0.0, colors=None, small: float = 0.0):
    """Recopie un autre dessin dans celui-ci, sa plus grande dimension ramenée à studs ; colors : {sa couleur: la nôtre}.
    small : laisse les détails plus petits que ça (deux fois et demie plus grands derrière), invisibles à cette distance."""
    parts = {}
    draw(lambda color, flat=False: parts.setdefault((color, flat), bmesh.new()))
    co = [o.rot("Z", turn) @ v.co for bm in parts.values() for v in bm.verts]
    s = studs / max(max(v[k] for v in co) - min(v[k] for v in co) for k in range(3)) if studs else 1
    for (color, flat), bm in parts.items():
        bm.transform(m @ Matrix.Scale(s, 4) @ o.rot("Z", turn))
        seen = set()
        for first in list(bm.verts) if small else ():
            if first in seen:
                continue
            seen.add(first)
            bit = [first]
            for v in bit:
                for w in (e.other_vert(v) for e in v.link_edges):
                    if w not in seen:
                        seen.add(w)
                        bit.append(w)
            wide = max(max(v.co[k] for v in bit) - min(v.co[k] for v in bit) for k in range(3))
            if wide < small * (2.5 if min(v.co.y for v in bit) > m.translation.y + 2 else 1):
                bmesh.ops.delete(bm, geom=bit, context="VERTS")
        mesh = bpy.data.meshes.new("tampon")
        bm.to_mesh(mesh)
        bm.free()
        p((colors or {}).get(color, color), flat).from_mesh(mesh)
        bpy.data.meshes.remove(mesh)


def enfer(p):
    stamp(p, ile, Matrix.Scale(1 / ILE, 4))


def ile(p):
    """L'Enfer entier, en studs : un éventail de terrasses qui monte devant le joueur et passe au-dessus du muret et des gradins.
    Le volcan, le château et la cathédrale sont les vrais objets des paliers 59, 58 et 56, à leur vraie taille."""
    rng = random.Random(60)
    deck = [(0, 2.4), (4, 2.6), (10, 8), (17, 14), (19, 14), (20.5, 13), (56, 13), (59, 16), (62.5, 30), (79, 32), (83, 46), (86, 47), (170, 49)]
    under = [(0, 0), (14, 0.3), (30, 3), (45, 6.5), (58, 10), (60.5, 14.5), (76, 27.5), (91, 40), (170, 42)]  # frôle le muret et les gradins
    shore = [(22, 66), (28, 74), (40, 97), (50, 111), (60, 125), (75, 141), (90, 148)]

    def smooth(t):
        t = min(1, max(0, t))
        return t * t * (3 - 2 * t)

    turns = [22 + 136 * j / 22 for j in range(23)]
    radii = [4, 8, 13, 17, 20.5, 40, 55.5, 59, 62.5, 70, 79, 83, 92, 104, 118, 133, 150]
    limit = [o.lerp(shore, 90 - abs(90 - a)) * rng.uniform(0.96, 1.02) for a in turns]
    top, low = [], []
    for i, r in enumerate(radii):
        a_, b_ = [], []
        for j, deg in enumerate(turns):
            q, a = min(r, limit[j]), math.radians(deg)
            wob = 0 if i < 4 or q < r else rng.uniform(-1.3, 1.3)
            z = o.lerp(deck, q) + (rng.uniform(-0.6, 0.6) if q > 60 else 0) + 10 * smooth((q - 84) / 8) * smooth((20 - abs(deg - 90)) / 6)
            d = V((math.cos(a), math.sin(a), 0))
            a_.append(d * (q + wob) + V((0, -3, z)))
            b_.append(d * (q + wob * 0.5) + V((0, -3, o.lerp(under, q))))
        top.append(a_)
        low.append(b_)
    m_, k_ = len(radii) - 1, len(turns) - 1

    def face(color, *q):
        keep_ = [v for i, v in enumerate(q) if (v - q[i - 1]).length > 0.05]
        if len(keep_) > 2:
            bm = p(color, True)
            bm.faces.new([bm.verts.new(v) for v in keep_])

    cells = []
    for i in range(m_):
        for j in range(k_):
            q = (top[i][j], top[i + 1][j], top[i + 1][j + 1], top[i][j + 1])
            steep = max(v.z for v in q) - min(v.z for v in q) > 4
            face("Rock" if steep else "Main", *q)
            cells.append(q)
            face("Dark", low[i][j + 1], low[i + 1][j + 1], low[i + 1][j], low[i][j])
        face("Rock", low[i][0], low[i + 1][0], top[i + 1][0], top[i][0])
        face("Rock", top[i][k_], top[i + 1][k_], low[i + 1][k_], low[i][k_])
    for j in range(k_):
        face("Rock", low[0][j + 1], low[0][j], top[0][j], top[0][j + 1])
        face("Rock", low[m_][j], low[m_][j + 1], top[m_][j + 1], top[m_][j])
    for c in ("Main", "Rock", "Dark"):
        bmesh.ops.remove_doubles(p(c, True), verts=p(c, True).verts, dist=0.01)
    skin = BVHTree.FromPolygons([v for q in cells for v in q], [(4 * i, 4 * i + 1, 4 * i + 2, 4 * i + 3) for i in range(len(cells))])

    def ground(x, y):
        hit = skin.ray_cast(V((x, y, 200)), V((0, 0, -1)))[0]
        assert hit, f"rien sous ({x}, {y})"
        return hit.z

    def on(x, y, turn=0.0, sink=0.0):
        return o.T((x, y, ground(x, y) - sink)) @ o.rot("Z", turn)

    def flow(path, w0, w1, step=2.6):  # coulée qui épouse le terrain
        path = [V((*q, 0)) for q in path]
        pts = [a.lerp(b, i / max(1, round((b - a).length / step))) for a, b in zip(path, path[1:]) for i in range(max(1, round((b - a).length / step)))] + [path[-1]]
        rings = []
        for i, c in enumerate(pts):
            t = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
            e = V((-t.y, t.x, 0)) * (w0 + (w1 - w0) * i / len(pts)) / 2 * (1 + 0.07 * math.sin(2.1 * i))
            z = max(skin.ray_cast(V((q.x, q.y, 200)), V((0, 0, -1)))[0].z if skin.ray_cast(V((q.x, q.y, 200)), V((0, 0, -1)))[0] else 0 for q in (c - e, c, c + e)) + 0.45
            rings.append([c - e + V((0, 0, z)), c + e + V((0, 0, z)), c + e * 0.8 + V((0, 0, z - 1.6)), c - e * 0.8 + V((0, 0, z - 1.6))])
        o.loft(p("Lit"), rings)

    # le volcan, le château, la cathédrale : ceux des paliers 59, 58 et 56
    stamp(p, volcan, o.T((0, 115, ground(0, 95) - 1.5)), 0, size(58), {"Main": "Main", "Dark": "Rock", "Cloth": "Dark", "Trim": "Cloth"}, 2.6)
    stamp(p, chateau, o.T((-51, 86, 45.5)) @ o.rot("Z", 14), 0, size(57), {"Main": "Wall"}, 1.9)
    stamp(p, cathedrale, o.T((50, 89, 52.5)) @ o.rot("Z", -38), 22, size(55), {"Main": "Wall", "Cloth": "Roof"}, 2.6)

    # lac de lave, cascades de la montagne, deux déversoirs qui tombent de l'île
    o.lathe(p("Lit"), [(12.6, 0), (12.6, 1), (13.7, 0.985), (13.8, 0)], o.T((0, 36, 0)) @ Matrix.Diagonal((33, 16.5, 1, 1)), 20)
    flow([(1, 88), (-3, 82), (2, 76), (-1, 68), (1, 60), (0, 50)], 6, 9)
    for path, w, turn, x, y in (([(-27, 34), (-34, 28), (-38, 21), (-41, 14)], 6.5, -22, -41.2, 13.2), ([(26, 32), (30, 24), (31.5, 16), (32.4, 10.6)], 4.2, 22, 32.6, 9.8)):
        flow(path, w, w)
        o.slab(p("Lit"), [(u * w, v) for u, v in ((-0.5, 13.6), (0.5, 13.6), (0.56, 5), (0.4, 1.2), (0.26, 4.4), (0.08, 0.3), (-0.12, 3.6), (-0.3, 1.6), (-0.54, 6))][::-1], 1.0, o.T((x, y, 0)) @ o.rot("Z", turn))
    for i in range(16):  # rochers du rivage
        a = 2 * math.pi * i / 16 + rng.uniform(-0.1, 0.1)
        x, y = 34.5 * math.cos(a), 36 + 17.6 * math.sin(a)
        if abs(x) < 8 and y > 40 or y < 34 and 24 < abs(x):
            continue
        h = rng.uniform(1.6, 4.6)
        o.tine(p("Rock"), (x, y, 12.4), (x + rng.uniform(-0.6, 0.6), y, 13 + h), r0=rng.uniform(1.4, 2.6), r1=0.3, segs=5)
    for _ in range(11):  # racines de roche sous l'île
        a, r = rng.choice(((rng.uniform(28, 152), rng.uniform(26, 56)), (rng.uniform(28, 152), rng.uniform(26, 56)), (rng.uniform(58, 122), rng.uniform(94, 112))))
        a = math.radians(a)
        z = o.lerp(under, r)
        o.tine(p("Dark"), (r * math.cos(a), r * math.sin(a) - 3, z + 0.8), (r * math.cos(a), r * math.sin(a) - 3, max(0.2, z - rng.uniform(4, 9)) if r < 60 else z - 1.6), r0=rng.uniform(2.6, 4.6), r1=0.3, segs=5)

    # pont du Diable sur la coulée
    m = o.T((0, 69.5, 30.5))
    arcs = [[(cx + r * math.cos(math.pi * i / 7), 1.5 + 0.9 * r * math.sin(math.pi * i / 7)) for i in range(8)] for cx, r in ((11.5, 3.6), (0, 5.2), (-11.5, 3.6))]
    under_ = [(17.4, -1)] + [q for arc in arcs for q in [(arc[0][0], -1), *arc, (arc[-1][0], -1)]] + [(-17.4, -1)]
    o.slab(p("Wall"), under_[::-1] + [(17.4, 8.4), (9, 9.8), (0, 10.4), (-9, 9.8), (-17.4, 8.4)], 5.4, m)
    for s in (-1, 1):
        for i in range(6):
            o.box(p("Wall"), (-15.6 + 6.24 * i, s * 2.5, 10.2 - 0.06 * (i - 2.5) ** 2), (2.6, 0.7, 1.8), m)
        o.rod(p("Wall"), m @ V((s * 4, 0, 8)), m @ V((s * 4, 0, 22)), 2.1, 1.9, 7)
        o.rod(p("Cloth"), m @ V((s * 4, 0, 21.8)), m @ V((s * 4, 0, 28.5)), 2.9, 0.1, 7)
        g.panel(p("Lit", True), ogive(1.1, 2.6, 2), m @ o.T((s * 4, -2.05, 16)))
        for x in (10, 16.4):
            o.rod(p("Dark"), m @ V((s * x, -2.5, 9)), m @ V((s * x, -2.5, 13.4)), 0.3, 0.25, 4)
            o.ball(p("Lit"), m @ V((s * x, -2.5, 14)), 0.8, segs=6, rings=3)
    door = g.arch(4.4, 6.4, 5)
    o.slab(p("Wall"), [(3.6, 10), (3.6, 20), (-3.6, 20), (-3.6, 10)] + [(u, v + 10) for u, v in [door[0]] + door[:1:-1] + [door[1]]], 4.4, m)
    g.panel(p("Lit", True), door, m @ o.T((0, 0.6, 10)))
    for i in range(3):
        o.box(p("Wall"), (-2.6 + 2.6 * i, 0, 20.6), (1.5, 4.4, 1.6), m)

    # vaisseau fantôme sur le lac
    m = o.T((-14, 33, 13.4)) @ o.rot("Z", -12)
    o.loft(p("Wood"), [[(x, y * w, a + (b - a) * z) for y, z in ((0, 0), (0.8, 0.25), (1, 0.8), (0.9, 1), (-0.9, 1), (-1, 0.8), (-0.8, 0.25))] for x, w, a, b in ((-12.5, 2.2, 1.4, 8.4), (-9.5, 3.1, 0, 7), (-3, 3.5, -0.8, 4.4), (5, 3.2, -0.8, 4.2), (10, 1.7, 0.8, 5.4), (13, 0.1, 3.6, 6.4))], m)
    o.box(p("Wall"), (-10.4, 0, 8.4), (4.4, 4.8, 2.4), m)
    for y in (-2.45, 2.45):
        for x in (-11.6, -9.4):
            o.box(p("Lit"), (x, y, 8.4), (1.1, 0.1, 1.2), m)
    o.tine(p("Wood"), m @ V((11.5, 0, 5.8)), m @ V((18, 0, 9)), r0=0.45, r1=0.15, segs=5)
    for x, h, sails in ((-6.8, 20, ((18.4, 6, 5), (12.8, 8, 5.2))), (0.6, 24, ((22.4, 6.4, 5), (16.8, 8.6, 5.4), (10.8, 10, 5))), (7.2, 20, ((18.4, 6, 5), (12.8, 7.6, 5.2)))):
        o.rod(p("Wood"), m @ V((x, 0, 3)), m @ V((x, 0, h)), 0.42, 0.25, 5)
        for z, w, d in sails:
            q = m @ o.T((x, 0, z)) @ o.rot("Z", -34)
            o.loft(p("Bone"), [[(u * w, -0.4 - 1.5 * f * (1 - 2 * u * u), v) for u, v, f in ((-0.5, 0, 0), (0.5, 0, 0), (0.54, -d * 0.5, 1), (0.52, -d, 0.6), (0.25, -d * 0.76, 0.7), (0, -d * 1.02, 0.6), (-0.26, -d * 0.72, 0.7), (-0.52, -d * 0.94, 0.6), (-0.54, -d * 0.5, 1))], [(u * w, 0.05 - 1.5 * f * (1 - 2 * u * u), v) for u, v, f in ((-0.5, 0, 0), (0.5, 0, 0), (0.54, -d * 0.5, 1), (0.52, -d, 0.6), (0.25, -d * 0.76, 0.7), (0, -d * 1.02, 0.6), (-0.26, -d * 0.72, 0.7), (-0.52, -d * 0.94, 0.6), (-0.54, -d * 0.5, 1))]], q)

    # phare des naufragés, à gauche
    m = on(-57, 31, 0, 0.5)
    o.lathe(p("Rock"), [(-1, 0), (-1, 8.4), (2, 7), (4, 5), (4, 0)], m @ o.rot("Z", 20), 8)
    for i in range(6):
        r0, r1 = 3.8 - 0.32 * i, 3.8 - 0.32 * (i + 1)
        o.lathe(p("Cloth" if i % 2 else "Bone"), [(3.6 + 2.7 * i, 0), (3.6 + 2.7 * i, r0), (6.3 + 2.7 * i, r1), (6.3 + 2.7 * i, 0)], m, 10)
    o.lathe(p("Dark"), [(19.6, 0), (19.6, 2), (20.4, 3.3), (21, 3.3), (21, 0)], m, 10)
    o.lathe(p("Lit"), [(21, 0), (21, 1.7), (24.2, 1.7), (24.2, 0)], m, 8)
    o.lathe(p("Cloth"), [(24.1, 0), (24.1, 2.5), (27.6, 0)], m, 10)
    for z in (9, 14.6):
        g.panel(p("Lit", True), g.arch(1.1, 1.8, 3), m @ o.T((0.6, -3.35 + 0.1 * (z - 9), z)))
    for s in (-1, 1):
        o.loft(p("Lit"), [[(s * x, y * w, 22.6 + z * h) for y, z in ((-1, -1), (1, -1), (1, 1), (-1, 1))][::s] for x, w, h in ((1.6, 0.4, 0.5), (9.5, 0.5, 1.9))], m @ o.rot("Z", -10))

    # pagode des onis, à droite
    m = on(56, 36, -20, 0.6)
    o.box(p("Dark"), (0, 0, 0.8), (15, 14, 2.4), m)
    z, w = 2.0, 5.2
    for lvl in range(5):
        h = 3.4 - 0.25 * lvl
        o.box(p("Bone"), (0, 0, z + h / 2), (2 * w * 0.9, 2 * w * 0.9, h), m)
        for u in (-0.5, 0.5):
            o.box(p("Lit"), (u * w, -w * 0.9, z + h * 0.5), (w * 0.44, 0.15, h * 0.5), m)
        for sx in (-1, 1):
            o.box(p("Cloth"), (sx * w * 0.9, -w * 0.91, z + h / 2), (0.55, 0.5, h), m)
        z += h
        rings = []
        for f, dz, curl in ((1.0, -0.3, 1.2), (1.0, 0.3, 1.2), (0.6, 1.4, 0), (0.42 if lvl < 4 else 0.03, 2.4 if lvl < 4 else 4.6, 0)):
            ring = []
            for a in range(4):
                c0, c1 = [(-1, -1), (1, -1), (1, 1), (-1, 1)][a], [(1, -1), (1, 1), (-1, 1), (-1, -1)][a]
                for t in (0, 0.5):
                    e = 1.0 if t == 0 else 0.0
                    ring.append(((c0[0] + (c1[0] - c0[0]) * t) * (w + 3.2) * f * (1 + 0.06 * e), (c0[1] + (c1[1] - c0[1]) * t) * (w + 3.2) * f * (1 + 0.06 * e), z + dz + curl * e))
            rings.append(ring)
        o.loft(p("Roof"), rings, m)
        for sx in (-1, 1):
            c = m @ V((sx * (w + 3.2) * 1.05, -(w + 3.2) * 1.05, z + 0.9))
            o.tine(p("Trim"), c, c + V((sx * 0.7, -0.7, 1.6)), r0=0.45, r1=0.05, segs=4)
            o.ball(p("Lit"), c - V((0, 0, 1.4)), 0.62, segs=5, rings=3)
        z += 2.0
        w *= 0.85
    o.tine(p("Trim"), m @ V((0, 0, z + 1.6)), m @ V((0, 0, z + 7)), r0=0.5, r1=0.08, segs=5)

    # rive de devant : cimetière, arbres morts, cristaux de la mine
    for x, y, t, kind in ((-21, 13, 12, 0), (-16.5, 15, -8, 1), (20, 12.5, 6, 0), (24.5, 16, -20, 2), (43, 27, -12, 1), (-50, 19, 20, 2)):
        m = on(x, y, t, 0.3)
        if kind == 0:
            o.slab(p("Cloth"), [(-0.9, 0), (0.9, 0), (1.5, 3.6), (0.9, 5), (-0.9, 5), (-1.5, 3.6)], 1.2, m @ o.rot("X", -10))
            o.slab(p("Trim"), [(-0.6, 1.6), (0.6, 1.6), (0.9, 3.4), (0.6, 4.2), (-0.6, 4.2), (-0.9, 3.4)], 1.35, m @ o.rot("X", -10))
        elif kind == 1:
            o.slab(p("Wall"), g.arch(2.6, 4, 4), 0.8, m @ o.rot("Y", 6))
        else:
            o.box(p("Wall"), (0, 0, 0.6), (2.4, 1.6, 1.2), m)
            o.tine(p("Wall"), m @ V((0, 0, 1)), m @ V((0, 0, 5.6)), r0=1.0, r1=0.1, segs=4)
    for x, y, h, lean in ((46, 24, 17, -1), (-47, 23, 13, 1), (-29, 65, 14, 1), (33, 62, 16, -1)):  # arbres morts
        c = V((x, y, ground(x, y) - 0.6))
        o.tine(p("Wood"), c, c + V((lean * h * 0.08, 0, h * 0.4)), c + V((-lean * h * 0.04, 0, h * 0.7)), c + V((lean * h * 0.16, 0, h)), r0=h * 0.075, r1=0.12, segs=5)
        for f, dx, dz in ((0.42, 0.34, 0.3), (0.55, -0.36, 0.26), (0.72, 0.26, 0.2)):
            q = c + V((0, 0, h * f))
            o.tine(p("Wood"), q, q + V((lean * dx * h * 0.6, -0.6, dz * h * 0.3)), q + V((lean * dx * h, -0.8, dz * h)), r0=h * 0.03, r1=0.06, segs=4)
    for x, y, h in ((-68, 48, 11), (-63, 45, 7), (-27, 72, 9), (29, 74, 9), (68, 56, 11), (63, 53, 7), (-19, 84, 8), (20, 86, 9)):
        c = V((x, y, ground(x, y) - 0.5))
        for dx, f, col in ((0, 1, "Lit"), (1.8, 0.65, "Roof")):
            o.crystal(p(col), c + V((dx, 0, 0)), c + V((dx * 2.2, -0.6, h * f)), 1.3 * (0.5 + 0.5 * f))
    for path in ([(-2.4, 4), (-4.4, 6.2), (-3.6, 8.4), (-6.4, 11.4)], [(2.6, 5), (2.2, 7.6), (4.4, 9.4), (3.8, 12)], [(6.4, 3.4), (8.6, 4.2), (9.4, 6.4)]):  # fissures sur l'éperon empoigné
        o.tine(p("Lit"), *[(a, b, ground(a, b) + 0.02) for a, b in path], r0=0.1, r1=0.34, segs=4)
    for z, w, h, degs in ((18, 3.6, 7.4, (35, 45, 55, 66, 77, 104, 116, 127, 138)), (34.5, 3.2, 6.6, (44, 52, 60, 68, 111, 119, 127, 136))):  # cachots creusés dans les falaises
        for i, deg in enumerate(degs):
            a = math.radians(deg + rng.uniform(-1.5, 1.5))
            d, e = V((math.cos(a), math.sin(a), 0)), V((-math.sin(a), math.cos(a), 0))
            q = [(skin.ray_cast(V((0, -3, z + t)) + e * u, d)[0] - V((0, -3, 0))).dot(d) for t in (0, h) for u in (-w / 2, w / 2)]
            near, far = min(q[:2]), min(q[2:])
            m = o.T(d * (min(near, far) - 0.25) + V((0, -3, z))) @ o.rot("Z", deg - 90)
            o.slab(p("Dark"), ogive(w + 1.4, h + 1.2, 3), 2 * (max(q) - min(q)) + 1.5, m @ o.T((0, max(q) - min(q) + 0.75, -0.4)))
            g.panel(p("Lit", True), ogive(w, h, 3), m @ o.T((0, -0.12, 0)))
            for u in (-0.17, 0.17):
                g.panel(p("Dark", True), [(u * w - 0.17, 0), (u * w + 0.17, 0), (u * w + 0.17, h * 0.86), (u * w - 0.17, h * 0.86)], m @ o.T((0, -0.25, 0)))


# --- Paliers 2 à 21 --------------------------------------------------------------------------------------------------
def tube(bm, pts, radii, segs: int = 8, m=o.I, flute: float = 0.0, petals: int = 8, hollow: float = 0.0):
    """Tuyau de rayon variable le long de pts (corne, tentacule, cou). flute : bord du bout ondulé en pétales ; hollow : creux, paroi de cette épaisseur."""
    pts = [V(q) for q in pts]
    t0 = (pts[1] - pts[0]).normalized()
    side = t0.orthogonal().normalized()
    rings, last = [], len(pts) - 1
    for i, q in enumerate(pts):
        t = (pts[min(i + 1, last)] - pts[max(i - 1, 0)]).normalized()
        side = (side - t * side.dot(t)).normalized()
        up = t.cross(side)
        wave = flute * (i / last) ** 4
        rings.append([q + (side * math.cos(a) + up * math.sin(a)) * radii[i] * (1 + wave * abs(math.cos(petals * a / 2))) for a in (2 * math.pi * k / segs for k in range(segs))])
    if hollow:
        rings += [[c + (v - c) * max(0.05, 1 - hollow / max(r, hollow * 1.05)) for v in ring] for ring, c, r in reversed([x for x in zip(rings, pts, radii)][last // 2:])]
    o.loft(bm, rings, m)


def arc_pts(c, r: float, a0: float, a1: float, k: int, plane: str = "XZ"):
    """k + 1 points d'un arc de centre c, angles en degrés."""
    out = []
    for i in range(k + 1):
        a = math.radians(a0 + (a1 - a0) * i / k)
        u, v = r * math.cos(a), r * math.sin(a)
        out.append(V(c) + (V((u, 0, v)) if plane == "XZ" else V((u, v, 0)) if plane == "XY" else V((0, u, v))))
    return out


def rock(bm, rng, r: float, h: float, k: int = 11, top: float = 0.55, m=o.I, flat: float = 1.0):
    """Rocher à facettes, posé sur z = 0, plat dessus."""
    jag = [rng.uniform(0.86, 1.1) for _ in range(k)]
    o.loft(bm, [[(r * w * jag[i] * rng.uniform(0.95, 1.05) * math.cos(2 * math.pi * i / k), flat * r * w * jag[i] * rng.uniform(0.95, 1.05) * math.sin(2 * math.pi * i / k), z * h + (rng.uniform(-0.06, 0.06) * h if 0 < z < 1 else 0))
                 for i in range(k)] for z, w in ((0, 1.0), (0.35, 0.93), (0.75, (top + 0.9) / 2), (1, top))], m)


def wheel(p, at, r: float, w: float, spokes: int = 8, tyre: str = "Dark", rim: str = "Trim", spoke: str = "Trim", segs: int = 18):
    """Roue debout, axe sur Y."""
    m = o.T(at) @ o.rot("X", 90)
    o.band(p(tyre), r - w * 0.4, r - w * 0.4, w, m, segs, 5)
    n.wire(p(rim), 0, r * 0.76, w * 0.5, segs, m)
    o.disc(p(rim), at, (0, 1, 0), r * 0.2, w * 1.3, 8)
    for i in range(spokes):
        a = 2 * math.pi * i / spokes + 0.2
        o.rod(p(spoke), m @ V((0, 0, 0)), m @ V((r * 0.78 * math.cos(a), r * 0.78 * math.sin(a), 0)), r * 0.045, r * 0.035, 4)


def boule(p):  # boule de cristal prise dans quatre serres, sur un coussin à pompons
    o.lathe(p("Main"), [(0, 0), (0, 0.86), (0.07, 0.92), (0.13, 0.84), (0.2, 0.78), (0.2, 0)], segs=20)
    n.wire(p("Trim"), 0.07, 0.92, 0.05, 20)
    square = [(1 + 0.2 * abs(math.sin(2 * a)) ** 3, a) for a in (2 * math.pi * k / 24 for k in range(24))]
    o.loft(p("Cloth"), [[(w * r * math.cos(a), w * r * math.sin(a), z) for r, a in square] for z, w in ((0.18, 0.5), (0.24, 0.72), (0.34, 0.78), (0.44, 0.72), (0.52, 0.42))])
    c = V((0, 0, 1.2))
    o.ball(p("Lit"), c, 0.72, segs=22, rings=14)
    for t in range(3):  # brume qui tourne
        pts = []
        for i in range(8):
            la, lo = math.radians(-48 + 16 * i), math.radians(120 * t + 200 + 30 * i)
            pts.append(c + V((math.cos(la) * math.cos(lo), math.cos(la) * math.sin(lo), math.sin(la))) * 0.71)
        o.tine(p("Dark"), *pts, r0=0.02, r1=0.075, segs=4)
    for k in range(4):
        a = math.radians(45 + 90 * k)
        d, t = V((math.cos(a), math.sin(a), 0)), V((-math.sin(a), math.cos(a), 0))
        o.tine(p("Trim"), d * 0.52 + V((0, 0, 0.46)), d * 0.78 + V((0, 0, 0.72)), d * 0.8 + V((0, 0, 1.2)), d * 0.66 + V((0, 0, 1.62)), d * 0.5 + V((0, 0, 1.8)), r0=0.1, r1=0.02, segs=6)
        for s in (-1, 1):
            o.tine(p("Trim"), d * 0.78 + V((0, 0, 0.84)), d * 0.72 + t * s * 0.3 + V((0, 0, 1.12)), d * 0.58 + t * s * 0.42 + V((0, 0, 1.38)), r0=0.055, r1=0.012, segs=5)
        o.ball(p("Trim"), d * 0.92 + V((0, 0, 0.34)), 0.06, segs=8, rings=5)
        o.lathe(p("Trim"), [(-0.2, 0.0), (-0.2, 0.06), (0, 0.025), (0, 0)], o.T(d * 0.96 + V((0, 0, 0.3))), 6)
    for x, y, z, r in ((-0.86, -0.2, 1.72, 0.12), (0.9, 0, 1.94, 0.16), (0.62, -0.3, 2.14, 0.08), (-0.5, 0.1, 2.12, 0.1)):
        o.star(p("Trim"), (x, y, z), r, 0.03, points=4, inner=0.3)


def grimoire(p):  # grimoire ouvert sur son lutrin, les pages s'envolent
    o.lathe(p("Dark"), [(0, 0), (0, 0.62), (0.08, 0.62), (0.13, 0.5), (0.13, 0)], segs=8)
    o.lathe(p("Trim"), [(0.13, 0), (0.13, 0.3), (0.2, 0.16), (0.42, 0.11), (0.5, 0.2), (0.56, 0.11), (0.86, 0.13), (0.92, 0)], segs=8)
    for k in range(4):
        a = math.radians(45 + 90 * k)
        d = V((math.cos(a), math.sin(a), 0))
        o.tine(p("Trim"), d * 0.42 + V((0, 0, 0.16)), d * 0.68 + V((0, 0, 0.13)), d * 0.8 + V((0, 0, 0.0)), r0=0.09, r1=0.04, segs=5)
    m = o.T((0, -0.2, 0.74)) @ o.rot("X", -38)
    flat = m @ o.rot("X", 90)  # contours (x, vers l'avant), tranche le long du livre
    up = o.T((0, 0.62, 0))
    page = [(0.02, 0.02), (0.98, 0.02), (0.99, 0.11), (0.8, 0.19), (0.5, 0.25), (0.22, 0.24), (0.02, 0.12)]
    for s in (-1, 1):
        o.slab(p("Bone"), [(s * u, v) for u, v in page][::s], 1.16, flat @ up)
        o.box(p("Main"), (s * 0.54, 0.0, 0.62), (1.08, 0.06, 1.32), m)
        for z in (0.02, 1.22):
            o.slab(p("Trim"), [(s * u, v) for u, v in ((1.1, -0.06), (1.1, 0.24), (0.8, -0.06))][::s] if z < 1 else [(s * u, v) for u, v in ((1.1, 0.06), (0.8, 0.06), (1.1, -0.24))][::s], 0.09, m @ o.T((0, 0, z)))

        def ink(u, v, w, h):  # trait lumineux posé sur la page
            o.box(p("Lit"), (s * u, -o.lerp([(0.02, 0.12), (0.22, 0.24), (0.5, 0.25), (0.8, 0.19), (0.99, 0.11)], u) - 0.004, v), (w, 0.012, h), m)

        if s < 0:
            for j in range(7):
                for u, w in ((0.3, 0.2), (0.54, 0.18), (0.76, 0.16)):
                    ink(u, 0.2 + 0.135 * j, w * (0.6 + 0.4 * ((j * 5 + round(u * 10)) % 3) / 2), 0.035)
        else:
            c = m @ o.T((0.48, -0.262, 0.62)) @ o.rot("X", 90) @ o.rot("Y", 4)
            for r in (0.36, 0.28):
                n.wire(p("Lit"), 0, r, 0.03, 20, c)
            for k in range(8):
                o.box(p("Lit"), (0.32, 0, 0), (0.05, 0.03, 0.02), c @ o.rot("Z", 45 * k))
            bat(p("Lit"), 0.24, 0.02, c @ o.rot("X", -90))
    o.tine(p("Cloth"), m @ V((0.03, -0.14, 1.2)), m @ V((0.04, -0.2, 0.6)), m @ V((0.05, -0.2, 0.0)), m @ V((0.1, -0.22, -0.28)), r0=0.045, r1=0.05, segs=4)  # signet
    for x, y, z, turn, tilt, w in ((-0.62, 0.55, 1.95, 25, 18, 0.2), (0.2, 0.7, 2.2, -20, -14, 0.17), (0.8, 0.5, 1.9, 40, 24, 0.15), (-0.2, 0.75, 1.86, 8, -30, 0.13)):
        q = o.T((x, y, z)) @ o.rot("Z", turn) @ o.rot("Y", tilt)
        o.slab(p("Bone"), [(-w, -w * 1.2), (w * 0.8, -w * 1.3), (w, w * 1.1), (-w * 0.8, w * 1.3)], 0.015, q)
        for j in range(3):
            o.box(p("Lit"), (0, -0.012, w * (0.6 - 0.6 * j)), (w * 1.1, 0.01, 0.022), q)


def enclume(p):  # enclume du diable, une lame chauffée à blanc sur le dessus
    o.lathe(p("Wood"), [(0, 0), (0, 0.72), (0.1, 0.7), (0.52, 0.64), (0.56, 0.62), (0.56, 0)], segs=14)
    for z in (0.12, 0.44):
        n.wire(p("Trim"), z, 0.71 - 0.1 * z, 0.06, 14)
    for w, d, z0, z1, w1, d1 in ((0.62, 0.42, 0.56, 0.68, 0.6, 0.4), (0.5, 0.32, 0.68, 0.84, 0.3, 0.2), (0.3, 0.2, 0.84, 1.0, 0.34, 0.24), (0.34, 0.24, 1.0, 1.1, 0.62, 0.34), (0.62, 0.34, 1.1, 1.4, 0.62, 0.34)):
        o.loft(p("Main"), [[(x * a, y * b, z) for x, y in ((-1, -1), (1, -1), (1, 1), (-1, 1))] for a, b, z in ((w, d, z0), (w1, d1, z1))])
    tube(p("Main"), [(-0.56, 0, 1.25), (-0.8, 0, 1.27), (-1.02, 0, 1.33), (-1.2, 0, 1.43)], [0.2, 0.17, 0.11, 0.015], 8)  # bigorne
    o.loft(p("Main"), [[(x, y * w, z) for y, z in ((-1, 1.4), (1, 1.4), (1, 1.4 - h), (-1, 1.4 - h))] for x, w, h in ((0.6, 0.3, 0.28), (0.98, 0.26, 0.12))])
    o.box(p("Trim"), (0.02, 0, 1.415), (1.24, 0.7, 0.05))
    bat(p("Trim"), 0.24, 0.05, o.T((0, -0.35, 1.23)))
    blade = o.T((0.08, -0.05, 1.47)) @ o.rot("Z", -9) @ o.rot("X", 90)  # lame couchée
    o.slab(p("Lit"), [(-1.05, 0), (-0.86, -0.1), (0.5, -0.12), (0.5, 0.12), (-0.86, 0.1)], 0.05, blade)
    o.slab(p("Dark"), [(0.48, -0.26), (0.58, -0.26), (0.58, 0.26), (0.48, 0.26)], 0.09, blade)
    o.rod(p("Cloth"), blade @ V((0.56, 0, 0)), blade @ V((0.96, 0, 0)), 0.055, 0.05, 6)
    o.ball(p("Trim"), blade @ V((1.0, 0, 0)), 0.08, segs=8, rings=5)
    h = o.T((0.6, -0.3, 1.5)) @ o.rot("Z", 25) @ o.rot("Y", 62)  # marteau posé contre la lame
    o.rod(p("Wood"), h @ V((0, 0, -0.9)), h @ V((0, 0, 0.16)), 0.045, 0.05, 6)
    o.box(p("Dark"), (0, 0, 0.12), (0.5, 0.24, 0.24), h)
    for e in (-1, 1):
        o.box(p("Trim"), (e * 0.24, 0, 0.12), (0.06, 0.28, 0.28), h)
    rng = random.Random(2)
    for i in range(12):  # étincelles
        a, r = rng.uniform(0, 6.28), rng.uniform(0.25, 0.75)
        q = V((r * math.cos(a) - 0.2, r * math.sin(a) * 0.5, 1.62 + rng.uniform(0.05, 0.55)))
        o.tine(p("Lit"), q, q + V((r * math.cos(a) * 0.16, 0, 0.1)), r0=0.028, r1=0.004, segs=3)


def oeuf(p):  # œuf de dragon fendu, dans un nid de branches calcinées
    rng = random.Random(5)
    prof = [(0.3, 0), (0.32, 0.26), (0.46, 0.5), (0.7, 0.66), (0.96, 0.7), (1.24, 0.62), (1.5, 0.45), (1.7, 0.24), (1.78, 0)]
    o.lathe(p("Main"), prof, segs=18)
    for j in range(8):  # écailles
        z = 0.52 + 0.15 * j
        r, r1 = o.lerp(prof, z), o.lerp(prof, z + 0.2)
        k = max(6, round(r * 21))
        for i in range(k):
            a = 2 * math.pi * (i + 0.5 * (j % 2)) / k
            if abs((math.degrees(a) - 262 + 14 * math.sin(j * 2)) % 360) < 22:
                continue  # la fêlure passe là
            d, t = V((math.cos(a), math.sin(a), 0)), (-math.sin(a), math.cos(a), 0)
            o.feather(p("Trim" if (i + j) % 5 == 0 else "Cloth"), d * (r + 0.035) + V((0, 0, z)), d * (r1 + 0.005) + V((0, 0, z + 0.19)), 0.26 * r + 0.06, 0.03, t)

    def skin(deg, z, out=0.02):
        r = o.lerp(prof, z) + out
        return V((r * math.cos(math.radians(deg)), r * math.sin(math.radians(deg)), z))

    o.tine(p("Lit"), *[skin(a, z) for a, z in ((262, 0.42), (272, 0.64), (260, 0.8), (276, 1.0), (264, 1.16), (278, 1.34), (268, 1.52))], r0=0.1, r1=0.05, segs=5)
    for (a, z), (b, y) in (((272, 0.64), (294, 0.74)), ((276, 1.0), (300, 1.12)), ((260, 0.8), (238, 0.92)), ((264, 1.16), (244, 1.3)), ((278, 1.34), (296, 1.46))):
        o.tine(p("Lit"), skin(a, z), skin((a + b) / 2, (z + y) / 2 - 0.03), skin(b, y), r0=0.05, r1=0.01, segs=4)
    o.lathe(p("Lit"), [(0.1, 0), (0.1, 0.62), (0.26, 0.5), (0.3, 0)], segs=12)  # braises du nid
    for i in range(46):
        a = rng.uniform(0, 6.283)
        r, z = rng.uniform(0.66, 0.98), rng.uniform(0.05, 0.42)
        d, t = V((math.cos(a), math.sin(a), 0)), V((-math.sin(a), math.cos(a), 0))
        L = rng.uniform(0.3, 0.5)
        o.rod(p("Dark" if i % 6 else "Bone"), d * r - t * L + V((0, 0, z + rng.uniform(-0.05, 0.1))), d * r + t * L + V((0, 0, z + rng.uniform(-0.05, 0.14))), 0.055, 0.03, 4)
    for a, h in ((205, 0.5), (330, 0.62), (28, 0.5), (150, 0.6)):  # griffes de roche
        d = V((math.cos(math.radians(a)), math.sin(math.radians(a)), 0))
        o.tine(p("Dark"), d * 0.95, d * 1.12 + V((0, 0, h * 0.6)), d * 0.98 + V((0, 0, h * 1.3)), r0=0.13, r1=0.01, segs=5)


def gramophone(p):  # gramophone hanté : un grand pavillon en fleur, des notes de feu
    for s in (-1, 1):
        for y in (-0.42, 0.42):
            o.ball(p("Trim"), (s * 0.58, y, 0.07), 0.09, segs=7, rings=4)
    o.box(p("Main"), (0, 0, 0.36), (1.3, 1.04, 0.44))
    for z, w in ((0.13, 0.12), (0.6, 0.12)):
        o.box(p("Trim"), (0, 0, z), (1.3 + w, 1.04 + w, 0.07))
    bat(p("Trim"), 0.3, 0.04, o.T((0, -0.53, 0.36)))
    for s in (-1, 1):
        for y in (-1, 1):
            o.rod(p("Trim"), (s * 0.64, y * 0.51, 0.14), (s * 0.64, y * 0.51, 0.6), 0.045, 0.045, 6)
    o.disc(p("Dark"), (-0.1, -0.02, 0.67), (0, 0, 1), 0.48, 0.05, 20)
    for r in (0.4, 0.3):
        n.wire(p("Main"), 0.697, r, 0.012, 18, o.T((-0.1, -0.02, 0)))
    o.disc(p("Lit"), (-0.1, -0.02, 0.7), (0, 0, 1), 0.15, 0.03, 12)
    o.tine(p("Trim"), (0.68, 0.1, 0.36), (0.84, 0.1, 0.36), (0.86, 0.1, 0.14), r0=0.035, r1=0.03, segs=5)  # manivelle
    o.rod(p("Cloth"), (0.86, 0.1, 0.14), (1.02, 0.1, 0.14), 0.05, 0.05, 6)
    path = [(0.12, -0.05, 0.74), (0.3, 0.12, 0.86), (0.46, 0.34, 1.0), (0.46, 0.44, 1.24), (0.28, 0.36, 1.48), (0.02, 0.12, 1.62), (-0.16, -0.12, 1.72), (-0.3, -0.34, 1.8)]
    tube(p("Trim"), path, [0.04, 0.05, 0.07, 0.11, 0.19, 0.34, 0.54, 0.86], 24, flute=0.16, petals=12, hollow=0.05)
    o.ball(p("Lit"), (0.06, 0.1, 1.62), 0.2, segs=10, rings=6)
    a, b = V((0.02, 0.12, 1.62)), V((-0.3, -0.34, 1.8))
    axis = (b - a).normalized()
    u = axis.orthogonal().normalized()
    for k in range(12):  # nervures du pavillon
        ang = 2 * math.pi * k / 12
        d = u * math.cos(ang) + axis.cross(u) * math.sin(ang)
        o.tine(p("Cloth"), a + d * 0.32, a.lerp(b, 0.55) + d * 0.52, b + d * 0.96, r0=0.012, r1=0.028, segs=3)
    for x, y, z, q in ((-1.0, -0.6, 2.36, 0.9), (0.62, -0.3, 2.3, 0.75), (0.86, -0.2, 1.7, 0.6)):  # notes
        o.ball(p("Lit"), (x, y, z), (0.1 * q, 0.04, 0.075 * q), segs=8, rings=5)
        o.ball(p("Lit"), (x + 0.26 * q, y, z + 0.06 * q), (0.1 * q, 0.04, 0.075 * q), segs=8, rings=5)
        for e in (0, 1):
            o.box(p("Lit"), (x + (0.085 + 0.26 * e) * q, y, z + (0.19 + 0.06 * e) * q), (0.025, 0.03, 0.36 * q))
        o.slab(p("Lit"), [(0.07 * q, 0.32 * q), (0.36 * q, 0.38 * q), (0.36 * q, 0.47 * q), (0.07 * q, 0.41 * q)], 0.03, o.T((x, y, z)))


def sablier(p):  # sablier du destin : la lave s'écoule à la place du sable
    hexa = o.rot("Z", 30)
    for z, d in ((0, 1), (2.06, -1)):
        o.lathe(p("Main"), [(0, 0), (0, 0.8), (0.1, 0.86), (0.18, 0.86), (0.26, 0.7), (0.26, 0)] if d > 0 else [(0, 0), (0, 0.7), (0.08, 0.86), (0.16, 0.86), (0.26, 0.8), (0.26, 0)], hexa @ o.T((0, 0, z)), 6)
        n.wire(p("Trim"), z + 0.13, 0.87, 0.07, 6, hexa)
    for k in range(6):  # colonnes torses
        a = math.radians(60 * k + 30)
        c = V((0.68 * math.cos(a), 0.68 * math.sin(a), 0))
        if k in (3, 4):  # devant : laisser voir la lave
            c = c * 1.04
        o.rod(p("Dark"), c + V((0, 0, 0.24)), c + V((0, 0, 2.08)), 0.05, 0.05, 6)
        for z in (0.32, 1.16, 2.0):
            o.ball(p("Trim"), c + V((0, 0, z)), 0.085, segs=8, rings=5)
        o.tine(p("Trim"), *[c + V((0.06 * math.cos(2.1 * i), 0.06 * math.sin(2.1 * i), 0.36 + 0.13 * i)) for i in range(13)], r0=0.02, r1=0.02, segs=3)
    glass = [(0.27, 0.42), (0.5, 0.56), (0.78, 0.5), (1.02, 0.22), (1.16, 0.07), (1.3, 0.22), (1.54, 0.5), (1.82, 0.56), (2.05, 0.42)]
    for k in range(12):  # verre : ses méridiens
        a = math.radians(30 * k + 15)
        o.tine(p("Bone"), *[(r * math.cos(a), r * math.sin(a), z) for z, r in glass], r0=0.014, r1=0.014, segs=3)
    n.wire(p("Trim"), 1.16, 0.1, 0.06, 10)
    o.lathe(p("Lit"), [(0.27, 0), (0.27, 0.4), (0.46, 0.52), (0.56, 0.5), (0.72, 0.24), (0.84, 0.05), (1.16, 0.04), (1.3, 0.2), (1.54, 0.47), (1.64, 0.49), (1.6, 0.2), (1.56, 0)], segs=16)
    for s in (-1, 1):
        bat(p("Trim"), 0.34, 0.05, o.T((s * 0.0, s * 0.74, 2.42)))
    o.tine(p("Trim"), (0, 0, 2.3), (0, 0, 2.62), r0=0.1, r1=0.01, segs=6)


def epee(p):  # épée maudite plantée dans la roche, des chaînes qui tirent dessus
    rng = random.Random(12)
    rock(p("Dark"), rng, 0.98, 0.52, 12, 0.5)
    skin = BVHTree.FromBMesh(p("Dark"))
    for a0 in (258, 305, 215, 20, 130):  # fissures de lave
        a, prev = math.radians(a0), None
        for i in range(5):
            r = 0.12 + 0.2 * i
            b = a + 0.22 * math.sin(i * 2.4 + a0)
            hit = skin.ray_cast(V((r * math.cos(b), r * math.sin(b), 3)), V((0, 0, -1)))[0]
            if hit and prev:
                o.feather(p("Lit"), prev, hit + (hit - prev) * 0.1, 0.1 - 0.014 * i, 0.04, (-math.sin(b), math.cos(b), 0))
            prev = hit or prev
    m = o.T((0, 0, 0.36)) @ o.rot("Y", 6)
    edge = [(-0.17, 0), (0.17, 0), (0.21, 0.9), (0.24, 1.32), (-0.24, 1.32), (-0.21, 0.9)]
    o.loft(p("Trim"), [[(x * w, 0, z), (0, -0.06, z), (-x * w, 0, z), (0, 0.06, z)][::-1] for z, x, w in ((0, 1, 0.17), (0.9, 1, 0.21), (1.32, 1, 0.24))], m)
    for i in range(5):  # runes
        q = m @ o.T((0, -0.062, 0.3 + 0.2 * i))
        o.slab(p("Lit"), [(-0.05, 0), (0, -0.08), (0.05, 0), (0, 0.08)], 0.02, q)
        o.box(p("Lit"), (0, 0, 0.1), (0.02, 0.02, 0.1), q)
    for s in (-1, 1):  # garde en ailes de chauve-souris
        wing = [(0.0, 1.3), (0.3, 1.2), (0.42, 1.32), (0.6, 1.2), (0.74, 1.4), (0.92, 1.36), (1.0, 1.74), (0.6, 1.58), (0.0, 1.52)]
        o.slab(p("Main"), [(s * u, v) for u, v in wing][::s], 0.12, m)
        for u, v in ((0.42, 1.32), (0.74, 1.4), (1.0, 1.74)):
            o.tine(p("Trim"), m @ V((0, -0.05, 1.46)), m @ V((s * u * 0.6, -0.07, 1.56 - 0.04 * u)), m @ V((s * u, -0.05, v)), r0=0.035, r1=0.012, segs=4)
    o.disc(p("Lit"), m @ V((0, 0, 1.42)), m.to_3x3() @ V((0, 1, 0)), 0.11, 0.2, 8)
    o.rod(p("Cloth"), m @ V((0, 0, 1.5)), m @ V((0, 0, 2.0)), 0.075, 0.065, 8)
    for i in range(5):
        n.wire(p("Trim"), 1.56 + 0.1 * i, 0.08, 0.025, 8, m)
    o.lathe(p("Trim"), [(2.0, 0), (2.0, 0.12), (2.1, 0.15), (2.2, 0.08), (2.24, 0)], m, 8)
    for s, x, y in ((-1, -0.92, -0.36), (1, 0.94, -0.3), (-1, -0.7, 0.62), (1, 0.7, 0.62)):  # chaînes et anneaux
        o.rod(p("Main"), (x, y, 0), (x * 1.02, y * 1.02, 0.34), 0.06, 0.05, 6)
        g.chain(p("Main"), (x, y, 0.32), m @ V((s * 0.34, 0, 1.36)), 0.2)


def canon(p):  # canon à lave sur son affût, la gueule pleine
    for s in (-1, 1):
        o.slab(p("Wood"), [(-1.0, 0.12), (-0.7, 0.12), (0.0, 0.42), (0.62, 0.42), (0.62, 0.86), (0.1, 0.86), (-0.15, 0.7), (-0.5, 0.62), (-1.0, 0.3)], 0.12, o.T((0, s * 0.27, 0)))
        for x, z in ((0.4, 0.62), (-0.1, 0.52), (-0.75, 0.24)):
            o.disc(p("Trim"), (x, s * 0.34, z), (0, 1, 0), 0.05, 0.04, 6)
        wheel(p, (0.28, s * 0.52, 0.44), 0.44, 0.13, 8, "Dark", "Trim", "Wood")
    for x in (-0.85, -0.2, 0.5):
        o.box(p("Wood"), (x, 0, 0.3 if x < -0.5 else 0.5), (0.12, 0.56, 0.12))
    m = o.T((0.28, 0, 0.96)) @ o.rot("Y", 76)  # axe du fût, un peu levé
    o.lathe(p("Main"), [(-0.98, 0), (-0.98, 0.2), (-0.9, 0.32), (-0.6, 0.36), (0.3, 0.29), (0.86, 0.25), (0.92, 0.32), (1.06, 0.34), (1.1, 0.28), (1.1, 0.22), (0.96, 0.2), (0.96, 0)], m, 18)
    for z, r in ((-0.86, 0.34), (-0.52, 0.37), (-0.1, 0.34), (0.34, 0.31), (0.98, 0.35)):
        g.revolve(p("Trim"), [(z - 0.045, r - 0.04), (z - 0.045, r + 0.025), (z + 0.045, r + 0.025), (z + 0.045, r - 0.04)], m, 18)
    o.ball(p("Trim"), m @ V((0, 0, -1.08)), 0.12, segs=10, rings=6)
    o.disc(p("Trim"), (0.28, 0, 0.9), (0, 1, 0), 0.09, 0.8, 8)
    o.lathe(p("Lit"), [(0.9, 0), (0.9, 0.205), (1.08, 0.21), (1.13, 0.12), (1.14, 0)], m, 12)
    mouth = m @ V((-0.24, 0, 1.1))
    for y, L, w in ((-0.1, 0.62, 0.05), (0.06, 0.42, 0.06), (0.16, 0.3, 0.04)):  # coulures
        q = m @ V((0.2, y, 1.1))
        o.tine(p("Lit"), q, q + V((0.05, 0, -0.12)), q + V((0.05, 0, -L)), r0=w, r1=w * 0.7, segs=5)
        o.ball(p("Lit"), q + V((0.05, 0, -L)), w * 1.1, segs=6, rings=4)
    for x, y, z in ((1.0, -0.36, 0.13), (1.0, -0.1, 0.13), (1.22, -0.23, 0.13), (1.07, -0.23, 0.34)):  # boulets
        o.ball(p("Dark"), (x, y, z), 0.14, segs=9, rings=6)
    o.tine(p("Bone"), m @ V((-0.34, 0, -0.76)), m @ V((-0.46, 0, -0.82)), m @ V((-0.5, 0.02, -0.96)), r0=0.025, r1=0.02, segs=4)
    g.flame(p, m @ V((-0.5, 0.02, -0.96)), 0.24, 0.06)
    bat(p("Trim"), 0.2, 0.04, m @ o.T((0, -0.35, -0.3)) @ o.rot("Y", -90))


def cage(p):  # cage géante, une âme captive à l'intérieur
    o.lathe(p("Main"), [(0.1, 0), (0.1, 0.74), (0.18, 0.84), (0.3, 0.84), (0.36, 0.74), (0.36, 0)], segs=20)
    for z in (0.15, 0.33):
        n.wire(p("Trim"), z, 0.85 if z < 0.2 else 0.84, 0.05, 20)
    for k in range(5):
        a = math.radians(72 * k + 54)
        o.tine(p("Trim"), (0.7 * math.cos(a), 0.7 * math.sin(a), 0.14), (0.92 * math.cos(a), 0.92 * math.sin(a), 0.14), (0.96 * math.cos(a), 0.96 * math.sin(a), 0.0), r0=0.08, r1=0.05, segs=5)
    bars = [(0.36, 0.72), (0.8, 0.78), (1.3, 0.76), (1.6, 0.64), (1.82, 0.4), (1.94, 0.1)]
    for k in range(16):
        a = 2 * math.pi * k / 16 + 0.196
        if k in (11, 12):  # porte ouverte
            continue
        o.tine(p("Trim"), *[(r * math.cos(a), r * math.sin(a), z) for z, r in bars], r0=0.028, r1=0.024, segs=4)
    for z in (0.82, 1.3):
        o.band(p("Trim"), o.lerp(bars, z), o.lerp(bars, z), 0.055, o.T((0, 0, z)) @ o.rot("Z", 286), 28, 4, 0.9)
    n.wire(p("Main"), 1.6, 0.65, 0.07, 20)
    o.lathe(p("Main"), [(1.88, 0), (1.88, 0.2), (1.98, 0.16), (2.06, 0.06), (2.1, 0)], segs=10)
    o.band(p("Trim"), 0.15, 0.17, 0.055, o.T((0, 0, 2.22)) @ o.rot("X", 90), 12, 5)
    door = o.T((-0.02, -0.76, 0.42)) @ o.rot("Z", -58)  # la porte pend
    for i in range(4):
        o.rod(p("Trim"), door @ V((0.04 + 0.12 * i, 0, 0)), door @ V((0.04 + 0.12 * i, 0, 0.78)), 0.022, 0.022, 4)
    for z in (0.0, 0.4, 0.78):
        o.box(p("Trim"), (0.22, 0, z), (0.44, 0.035, 0.05), door)
    # l'âme : une grande flamme qui s'enroule, sans visage
    tube(p("Lit"), [(0.02, 0, 0.44), (0.0, 0, 0.62), (-0.04, 0, 0.9), (0.06, 0, 1.16), (0.18, 0, 1.36), (0.12, 0, 1.56), (0.0, 0, 1.6)], [0.1, 0.34, 0.38, 0.28, 0.17, 0.08, 0.01], 10)
    for a, h in ((20, 0.9), (140, 0.8), (250, 1.0)):
        d = V((math.cos(math.radians(a)), math.sin(math.radians(a)), 0))
        o.tine(p("Lit"), d * 0.24 + V((0, 0, 0.6)), d * 0.46 + V((0, 0, h)), d * 0.34 + V((0, 0, h + 0.32)), r0=0.12, r1=0.008, segs=5)
    for k, a in enumerate((215, 325, 90)):  # cadenas et chaînes qui pendent du faîte
        d = V((math.cos(math.radians(a)), math.sin(math.radians(a)), 0))
        g.chain(p("Main"), d * 0.66 + V((0, 0, 1.6)), d * 0.98 + V((0, 0, 0.98 - 0.12 * k)), 0.17)
        o.box(p("Cloth"), d * 1.0 + V((0, 0, 0.84 - 0.12 * k)), (0.2, 0.12, 0.2))


def trone(p):  # trône des Enfers : dossier de lames, grandes ailes, coussins de velours
    for i, (w, d, z) in enumerate(((1.0, 0.86, 0.0), (0.82, 0.7, 0.13))):
        o.box(p("Dark"), (0, 0.06 * i, z + 0.065), (2 * w, 2 * d, 0.13))
        o.box(p("Trim"), (0, 0.06 * i - d, z + 0.115), (2 * w + 0.03, 0.03, 0.035))
    o.box(p("Cloth"), (0, -0.44, 0.27), (0.6, 0.88, 0.02))  # tapis
    o.box(p("Main"), (0, 0.08, 0.5), (1.04, 0.84, 0.48))
    o.box(p("Trim"), (0, -0.35, 0.7), (1.08, 0.04, 0.06))
    bat(p("Trim"), 0.3, 0.04, o.T((0, -0.36, 0.5)))
    o.loft(p("Cloth"), [[(x * w, -0.02 + y * d, z) for x, y in ((-1, -1), (1, -1), (1, 1), (-1, 1))] for w, d, z in ((0.4, 0.34, 0.72), (0.43, 0.37, 0.78), (0.4, 0.34, 0.86))])
    back = ogive(1.02, 1.44, 5)
    o.slab(p("Main"), back, 0.2, o.T((0, 0.4, 0.7)))
    o.slab(p("Cloth"), [(u * 0.76, v * 0.86) for u, v in back], 0.1, o.T((0, 0.28, 0.78)))
    for x, z in ((-0.18, 1.14), (0.18, 1.14), (0, 1.34), (-0.18, 1.54), (0.18, 1.54), (0, 1.74)):
        o.ball(p("Trim"), (x, 0.225, z), 0.035, segs=6, rings=4)
    for i in range(9):  # lames en éventail
        a = math.radians(24 + 16.5 * i)
        d = V((math.cos(a), 0, math.sin(a)))
        L = 1.02 + (0.3 if i % 2 == 0 else 0.12)
        o.slab(p("Trim"), [(-0.055, 0.4), (0.055, 0.4), (0.065, L - 0.2), (0, L), (-0.065, L - 0.2)], 0.05, o.T((0, 0.5, 1.36)) @ o.rot("Y", 90 - math.degrees(a)))
    o.disc(p("Lit"), (0, 0.28, 2.02), (0, 1, 0), 0.1, 0.1, 8)
    n.wire(p("Trim"), 0, 0.12, 0.04, 10, o.T((0, 0.25, 2.02)) @ o.rot("X", 90))
    for s in (-1, 1):
        o.box(p("Main"), (s * 0.58, 0.04, 0.92), (0.18, 0.84, 0.12))  # accoudoirs, montants griffus
        o.rod(p("Trim"), (s * 0.58, -0.3, 0.26), (s * 0.58, -0.3, 0.88), 0.075, 0.06, 7)
        for t in (-0.06, 0, 0.06):
            o.tine(p("Trim"), (s * 0.58 + t, -0.38, 0.94), (s * 0.58 + t, -0.5, 0.92), (s * 0.58 + t, -0.54, 0.8), r0=0.035, r1=0.008, segs=4)
        o.lathe(p("Trim"), [(0.26, 0), (0.26, 0.13), (0.34, 0.05), (1.0, 0.045), (1.08, 0.15), (1.12, 0.15), (1.1, 0)], o.T((s * 0.86, -0.46, 0)), 8)  # braseros
        g.flame(p, (s * 0.86, -0.46, 1.1), 0.46, 0.13)


def crane(p):  # crâne de dragon, les cornes en arrière, des braises dans les orbites
    rng = random.Random(8)
    rock(p("Dark"), rng, 1.0, 0.24, 13, 0.8, flat=0.72)
    o.lathe(p("Lit"), [(0.2, 0), (0.2, 0.5), (0.26, 0.4), (0.27, 0)], o.T((-0.2, -0.1, 0)) @ Matrix.Diagonal((1.3, 0.9, 1, 1)), 12)

    def ring(x, w, top, low, c=0.0):
        return [(x, c + y * w, low + (top - low) * z) for y, z in ((0, 0), (0.7, 0.05), (1, 0.42), (0.78, 0.82), (0.3, 1), (-0.3, 1), (-0.78, 0.82), (-1, 0.42), (-0.7, 0.05))]

    bone = p("Main")
    o.loft(bone, [ring(x, w, top, low) for x, w, top, low in ((-1.08, 0.14, 0.88, 0.66), (-0.98, 0.24, 1.0, 0.62), (-0.66, 0.27, 1.02, 0.64), (-0.3, 0.33, 1.12, 0.66), (0.0, 0.46, 1.38, 0.68), (0.3, 0.52, 1.5, 0.66), (0.62, 0.44, 1.42, 0.62), (0.82, 0.24, 1.2, 0.7))])
    o.loft(bone, [ring(x, w, top, low) for x, w, top, low in ((-0.96, 0.12, 0.4, 0.3), (-0.84, 0.21, 0.42, 0.26), (-0.4, 0.27, 0.44, 0.28), (0.1, 0.36, 0.52, 0.28), (0.42, 0.42, 0.78, 0.36), (0.6, 0.38, 0.92, 0.56))])
    for s in (-1, 1):
        o.ball(p("Dark"), (0.08, s * 0.42, 1.12), (0.2, 0.12, 0.17), segs=12, rings=8)  # orbites
        o.ball(p("Lit"), (0.05, s * 0.5, 1.1), (0.09, 0.06, 0.09), segs=8, rings=6)
        o.tine(bone, (-0.26, s * 0.3, 1.1), (0.04, s * 0.43, 1.27), (0.3, s * 0.45, 1.3), r0=0.05, r1=0.1, segs=6)  # arcades
        o.ball(p("Dark"), (-0.92, s * 0.18, 0.92), (0.09, 0.06, 0.05), segs=8, rings=5)
        o.ball(p("Dark"), (0.5, s * 0.46, 0.94), (0.14, 0.06, 0.1), segs=8, rings=5)
        for i in range(7):  # crocs
            x = -0.98 + 0.15 * i
            q = 0.2 if i in (0, 1, 4) else 0.13
            y = s * (0.17 + 0.035 * i)
            o.tine(p("Bone"), (x, y, 0.7), (x - 0.01, y * 1.05, 0.7 - q * 0.6), (x + 0.03, y, 0.68 - q * 1.3), r0=0.05, r1=0.004, segs=5)
            if i < 6:
                o.tine(p("Bone"), (x + 0.1, y * 0.98, 0.38), (x + 0.09, y * 1.03, 0.4 + q), r0=0.042, r1=0.004, segs=5)
        tube(p("Trim"), [(0.5, s * 0.26, 1.4), (0.74, s * 0.38, 1.66), (1.08, s * 0.5, 1.8), (1.42, s * 0.56, 1.76), (1.66, s * 0.54, 1.94)], [0.15, 0.14, 0.11, 0.07, 0.008], 8)
        tube(p("Trim"), [(0.66, s * 0.38, 1.16), (0.92, s * 0.58, 1.2), (1.2, s * 0.66, 1.1), (1.34, s * 0.64, 1.2)], [0.1, 0.08, 0.05, 0.006], 7)
        for i in range(3):
            o.tine(p("Trim"), (0.42 + 0.14 * i, s * 0.42, 0.62 - 0.02 * i), (0.62 + 0.14 * i, s * 0.56, 0.5), r0=0.05, r1=0.005, segs=5)
        o.tine(p("Trim"), (-0.82, s * 0.1, 1.0), (-0.76, s * 0.12, 1.2), r0=0.06, r1=0.006, segs=5)
    for i in range(6):  # crête
        x = -0.5 + 0.2 * i
        z = o.lerp([(-0.66, 1.0), (-0.3, 1.1), (0.0, 1.36), (0.3, 1.48), (0.62, 1.4)], x)
        o.tine(p("Trim"), (x, 0, z - 0.03), (x + 0.1, 0, z + 0.12 + 0.025 * i), r0=0.06, r1=0.005, segs=5)


def miroir(p):  # miroir maudit : un tourbillon à la place du reflet, un voile à moitié tombé
    c = V((0, 0, 1.26))
    oval = [(0.62 * math.cos(a), 0.92 * math.sin(a)) for a in (2 * math.pi * k / 28 for k in range(28))]
    o.slab(p("Dark"), [(u * 1.06, v * 1.04) for u, v in oval], 0.12, o.T(c + V((0, 0.05, 0))))
    g.panel(p("Lit", True), oval, o.T(c + V((0, -0.03, 0))))
    for t in range(3):
        pts = []
        for i in range(10):
            a, r = 2.09 * t + 0.42 * i, 0.04 + 0.056 * i
            pts.append(c + V((r * math.cos(a), -0.035, 1.45 * r * math.sin(a))))
        o.tine(p("Main"), *pts, r0=0.01, r1=0.07, segs=4)
    out = [c + V((1.09 * u, -0.04, 1.06 * v)) for u, v in oval]
    o.tine(p("Trim"), *out, out[0], r0=0.09, r1=0.09, segs=6)
    for k in range(14):  # volutes et pointes du cadre
        a = 2 * math.pi * k / 14 + 0.224
        d = V((0.62 * math.cos(a), 0, 0.92 * math.sin(a)))
        e = d.normalized()
        o.tine(p("Trim"), c + d * 1.12 + V((0, -0.02, 0)), c + d * 1.12 + e * 0.14, c + d * 1.12 + e * 0.2 + V((e.z, 0, -e.x)) * 0.09, r0=0.06, r1=0.01, segs=5)
        if k % 2:
            o.ball(p("Lit"), c + d * 1.09 + V((0, -0.1, 0)), 0.04, segs=6, rings=4)
    bat(p("Trim"), 0.42, 0.08, o.T((0, -0.02, 2.42)))
    o.ball(p("Lit"), (0, -0.08, 2.4), 0.08, segs=8, rings=6)
    for s in (-1, 1):  # montants et pieds griffus
        o.tine(p("Main"), (s * 0.86, 0.05, 0.12), (s * 0.94, 0.05, 0.7), (s * 0.84, 0.05, 1.26), r0=0.09, r1=0.06, segs=6)
        o.ball(p("Trim"), (s * 0.84, 0.02, 1.28), 0.11, segs=8, rings=6)
        for y in (-0.44, 0.5):
            o.tine(p("Main"), (s * 0.86, 0.05, 0.16), (s * 0.9, y * 0.6, 0.18), (s * 0.94, y, 0.02), r0=0.09, r1=0.05, segs=5)
        g.beam(p("Main"), (-0.86, 0.05, 0.2), (0.86, 0.05, 0.2), 0.09) if s > 0 else None
        for i, h in enumerate((0.34, 0.22)):  # bougies au pied
            candle(p, (s * (0.5 - 0.2 * i), -0.34 - 0.1 * i, 0.0), h, 0.06)
    o.cloth(p("Cloth"), 0.62, 1.5, 0.05, o.T((0.56, -0.16, 2.12)) @ o.rot("Y", -9), 2.5, 0.09, 14)  # voile
    o.tine(p("Cloth"), (0.86, -0.12, 1.96), (0.5, -0.17, 2.2), (0.1, -0.16, 2.2), (-0.22, -0.14, 2.06), r0=0.1, r1=0.03, segs=6)
    for z0, x0, z1, x1 in ((1.7, -0.3, 1.5, -0.12), (1.5, -0.12, 1.42, -0.32), (1.5, -0.12, 1.3, -0.02)):  # fêlures
        o.tine(p("Bone"), (x0, -0.045, z0), (x1, -0.045, z1), r0=0.012, r1=0.012, segs=3)


def moto(p):  # moto d'enfer : longue fourche, roues en feu, réservoir à chauves-souris
    for x, r, w in ((-0.86, 0.44, 0.24), (1.02, 0.4, 0.15)):
        wheel(p, (x, 0, r), r, w, 7, "Dark", "Trim", "Trim", 20)
        n.wire(p("Lit"), 0, r * 0.62, 0.05, 20, o.T((x, 0, r)) @ o.rot("X", 90))
        for i in range(6):  # flammes de la jante, couchées par la vitesse
            a = math.radians(70 + 26 * i)
            q = V((x + r * 0.98 * math.cos(a), 0, r + r * 0.98 * math.sin(a)))
            o.tine(p("Lit"), q, q + V((-0.12, 0, 0.1)), q + V((-0.3 - 0.03 * i, 0, 0.12 + 0.02 * (i % 2))), r0=0.07, r1=0.004, segs=5)
    for s in (-1, 1):
        o.tine(p("Trim"), (1.02, s * 0.13, 0.4), (0.52, s * 0.13, 1.16), r0=0.035, r1=0.04, segs=6)  # fourche
        o.tine(p("Trim"), (0.54, s * 0.1, 1.14), (0.46, s * 0.18, 1.5), (0.3, s * 0.4, 1.62), (0.14, s * 0.5, 1.56), r0=0.035, r1=0.03, segs=6)  # guidon
        o.rod(p("Cloth"), (0.2, s * 0.47, 1.59), (0.02, s * 0.54, 1.52), 0.05, 0.05, 6)
        o.tine(p("Main"), (0.46, s * 0.06, 1.0), (0.0, s * 0.14, 0.42), (-0.5, s * 0.14, 0.4), (-0.86, s * 0.16, 0.44), r0=0.05, r1=0.05, segs=6)  # cadre
        for i in range(2):  # pots d'échappement
            o.tine(p("Trim"), (0.06, s * 0.2, 0.6 - 0.05 * i), (-0.1, s * 0.27, 0.34 - 0.1 * i), (-0.7, s * 0.29, 0.3 - 0.1 * i), (-1.24, s * 0.3, 0.44 - 0.1 * i), r0=0.045, r1=0.075, segs=7)
            g.flame(p, (-1.26, s * 0.3, 0.42 - 0.1 * i), 0.2, 0.05)
    o.box(p("Dark"), (-0.12, 0, 0.5), (0.62, 0.3, 0.26))  # moteur en V
    for d in (-1, 1):
        a, b = V((-0.12, 0, 0.56)), V((-0.12 + 0.24 * d, 0, 0.98))
        for i in range(5):
            o.disc(p("Trim" if i % 2 else "Dark"), a.lerp(b, 0.3 + 0.16 * i), b - a, 0.17, 0.06, 10)
    o.disc(p("Trim"), (-0.1, -0.17, 0.5), (0, 1, 0), 0.11, 0.05, 10)
    o.disc(p("Trim"), (-0.1, 0.17, 0.5), (0, 1, 0), 0.11, 0.05, 10)
    tube(p("Main"), [(0.5, 0, 1.12), (0.4, 0, 1.13), (0.16, 0, 1.12), (-0.14, 0, 1.02), (-0.28, 0, 0.96)], [0.06, 0.17, 0.22, 0.16, 0.05], 10)  # réservoir
    for s in (-1, 1):
        bat(p("Lit"), 0.2, 0.03, o.T((0.18, s * 0.215, 1.12)) @ o.rot("Y", 8))
    o.loft(p("Cloth"), [[(x, y * w, z + h) for y, h in ((-1, 0), (1, 0), (0.7, 0.1), (-0.7, 0.1))] for x, w, z in ((-0.2, 0.1, 0.92), (-0.46, 0.2, 0.84), (-0.74, 0.22, 0.92), (-0.86, 0.16, 1.12), (-0.96, 0.12, 1.34))])  # selle
    o.arcade(p("Main"), 0.46, 0.52, 0.3, o.T((-0.86, 0, 0.44)) @ o.rot("Y", -14), 12, 0.56)
    o.arcade(p("Main"), 0.42, 0.47, 0.2, o.T((1.02, 0, 0.4)) @ o.rot("Y", -26), 10, 0.42)
    o.rod(p("Trim"), (0.66, 0, 1.2), (0.84, 0, 1.16), 0.17, 0.2, 10)  # phare
    o.disc(p("Lit"), (0.85, 0, 1.16), (0.18, 0, -0.04), 0.16, 0.03, 10)
    for s in (-1, 1):
        o.tine(p("Bone"), (0.66, s * 0.12, 1.28), (0.7, s * 0.3, 1.44), (0.86, s * 0.34, 1.62), r0=0.06, r1=0.006, segs=6)  # cornes
    o.box(p("Trim"), (0.1, -0.36, 0.05), (1.5, 0.12, 0.08))  # marchepied que le joueur empoigne
    o.box(p("Trim"), (0.1, 0.36, 0.05), (1.5, 0.12, 0.08))
    for x in (-0.4, 0.5):
        g.beam(p("Dark"), (x, -0.36, 0.06), (x * 0.6, 0, 0.42), 0.06)
        g.beam(p("Dark"), (x, 0.36, 0.06), (x * 0.6, 0, 0.42), 0.06)


def forge(p):  # forge infernale : le four, son soufflet, la hotte qui crache des flammes
    rng = random.Random(6)
    for i in range(5):  # assises de pierre
        k = 7 - (i % 2)
        for j in range(k):
            w = 2.0 / k
            if 1 <= i <= 3 and abs(-1.0 + w * (j + 0.5)) < 0.44:
                continue
            o.box(p("Main"), (-1.0 + w * (j + 0.5), 0, 0.1 + 0.2 * i), (w * 0.95, 1.2 + rng.uniform(0, 0.05), 0.19))
    o.box(p("Dark"), (0, 0.03, 0.5), (1.94, 1.1, 0.94))
    o.arcade(p("Trim"), 0.4, 0.52, 0.14, o.T((0, -0.6, 0.5)), 10)
    for s in (-1, 1):
        o.box(p("Trim"), (s * 0.46, -0.6, 0.32), (0.12, 0.14, 0.42))
    g.panel(p("Lit", True), g.arch(0.8, 0.78, 8), o.T((0, -0.585, 0.12)))
    for x, h in ((-0.24, 0.26), (0.0, 0.42), (0.24, 0.3)):
        o.tine(p("Cloth"), (x, -0.6, 0.14), (x + 0.04, -0.6, 0.14 + h * 0.6), (x - 0.02, -0.6, 0.14 + h), r0=0.09, r1=0.004, segs=4)
    o.box(p("Trim"), (0, 0, 1.03), (2.12, 1.3, 0.07))
    o.loft(p("Main"), [[(x * w, 0.08 + y * d, z) for x, y in ((-1, -1), (1, -1), (1, 1), (-1, 1))] for w, d, z in ((0.86, 0.52, 1.06), (0.44, 0.34, 1.62), (0.4, 0.32, 2.1))])
    for z, w, d in ((1.62, 0.5, 0.4), (2.08, 0.48, 0.4)):
        o.box(p("Trim"), (0, 0.08, z), (2 * w, 2 * d, 0.08))
    for x in (-0.18, 0.16):
        g.flame(p, (x, 0.08, 2.1), 0.5, 0.17)
    bat(p("Trim"), 0.34, 0.05, o.T((0, -0.4, 1.36)) @ o.rot("X", -18))
    for s in (-1, 1):
        o.lathe(p("Dark"), [(1.06, 0), (1.06, 0.13), (1.2, 0.2), (1.3, 0.2), (1.3, 0)], o.T((s * 0.8, -0.34, 0)), 8)  # creusets
        o.disc(p("Lit"), (s * 0.8, -0.34, 1.3), (0, 0, 1), 0.16, 0.03, 8)
    m = o.T((1.14, -0.2, 0.62)) @ o.rot("Y", 14)  # soufflet
    pts = [(0, -0.24), (0.16, -0.24), (0.46, -0.12), (0.56, 0.0), (0.46, 0.12), (0.16, 0.24), (0, 0.24)]
    for z in (-0.2, 0.2):
        o.slab(p("Wood"), [(u * 1.0, v) for u, v in pts], 0.05, m @ o.T((0, 0, z)) @ o.rot("X", 90))
    for i in range(4):
        o.slab(p("Cloth"), [(u * (0.96 if i % 2 else 0.84), v * (0.96 if i % 2 else 0.84)) for u, v in pts], 0.09, m @ o.T((0, 0, -0.135 + 0.09 * i)) @ o.rot("X", 90))
    o.rod(p("Trim"), m @ V((-0.2, 0, 0)), m @ V((0.04, 0, 0)), 0.05, 0.1, 6)
    for i, (x, h) in enumerate(((-1.12, 0.95), (-1.2, 0.8))):  # lames qui attendent
        o.feather(p("Trim"), (x, -0.3 + 0.25 * i, 0.0), (x + 0.12, -0.2 + 0.25 * i, h), 0.1, 0.03, (0, 1, 0))
        o.rod(p("Wood"), (x + 0.12, -0.2 + 0.25 * i, h), (x + 0.15, -0.18 + 0.25 * i, h + 0.22), 0.035, 0.035, 5)


def araignee(p):  # araignée géante sur sa toile ; pas de tête de face : on la voit de trois quarts, prête à bondir
    for r in (0.34, 0.62, 0.92, 1.12):  # toile au sol, que le joueur empoigne
        pts = [V((r * math.cos(a), r * 0.9 * math.sin(a), 0.03)) for a in (2 * math.pi * k / 10 for k in range(11))]
        o.tine(p("Bone"), *pts, r0=0.028, r1=0.028, segs=3)
    for k in range(10):
        a = 2 * math.pi * k / 10
        o.rod(p("Bone"), (0, 0, 0.03), (1.2 * math.cos(a), 1.08 * math.sin(a), 0.03), 0.03, 0.022, 3)
    body_ = p("Main")
    o.ball(body_, (0.0, 0.36, 0.98), (0.44, 0.54, 0.42), turn=o.rot("X", 18), segs=16, rings=10)  # abdomen
    o.ball(body_, (0, -0.28, 0.74), (0.3, 0.34, 0.22), segs=14, rings=8)
    o.ball(body_, (0, -0.58, 0.7), (0.2, 0.17, 0.15), segs=12, rings=7)
    for y, z, w in ((0.08, 1.26, 0.13), (0.36, 1.4, 0.17), (0.64, 1.3, 0.11)):  # losanges de feu sur le dos
        o.loft(p("Lit"), [[(x * w * q, y + v * w * 0.9 * q, z + dz) for x, v in ((-1, 0), (0, -1), (1, 0), (0, 1))] for dz, q in ((-0.08, 1.0), (0.03, 0.9), (0.06, 0.3))])
    for s in (-1, 1):
        for i, (a, out, up) in enumerate(((-62, 1.1, 1.2), (-24, 1.12, 1.4), (14, 1.12, 1.46), (52, 1.16, 1.36))):
            d = V((s * math.cos(math.radians(a)), math.sin(math.radians(a)), 0))
            hip, knee, shin, foot = V((s * 0.22, -0.3 + 0.1 * i, 0.76)), V((0, 0.0, up)) + d * out * 0.55, V((0, 0, 0.62)) + d * out * 0.95, V((0, 0, 0.0)) + d * out * 1.1
            o.tine(body_, hip, knee, r0=0.085, r1=0.07, segs=6)
            o.tine(body_, knee, shin, foot, r0=0.075, r1=0.012, segs=6)
            o.ball(p("Trim"), knee, 0.09, segs=8, rings=5)
            for t in (0.35, 0.7):
                q = knee.lerp(shin, t)
                o.disc(p("Trim"), q, shin - knee, 0.075, 0.05, 6)
            o.tine(p("Trim"), knee, knee + d * 0.06 + V((0, 0, 0.18)), r0=0.05, r1=0.004, segs=4)
        o.tine(p("Trim"), (s * 0.08, -0.7, 0.66), (s * 0.13, -0.84, 0.58), (s * 0.06, -0.86, 0.36), r0=0.065, r1=0.006, segs=5)  # crochets
        for x, z, r in ((0.05, 0.8, 0.045), (0.13, 0.78, 0.035), (0.09, 0.72, 0.028)):
            o.ball(p("Lit"), (s * x, -0.72, z), r, segs=6, rings=4)
    for x, y, h in ((-0.8, -0.62, 0.4), (0.86, -0.5, 0.34), (0.74, 0.66, 0.4)):  # cocons
        o.ball(p("Bone"), (x, y, h * 0.55), (0.13, 0.13, h * 0.55), segs=9, rings=6)
        for z in (0.35, 0.65):
            n.wire(p("Trim"), h * z, 0.125, 0.02, 9, o.T((x, y, 0)))


def barque(p):  # barque du passeur : proue recourbée, lanternes, la rame qui attend
    plan = [(-1.2, 0.03, 0.62), (-1.0, 0.16, 0.36), (-0.6, 0.31, 0.24), (0, 0.36, 0.2), (0.6, 0.31, 0.24), (1.0, 0.16, 0.36), (1.2, 0.03, 0.62)]
    o.loft(p("Main"), [[(x, y * w, z) for y, z in ((0, low), (0.75, low + 0.05), (1, low + 0.34), (0.86, low + 0.34), (0.6, low + 0.12), (-0.6, low + 0.12), (-0.86, low + 0.34), (-1, low + 0.34), (-0.75, low + 0.05))] for x, w, low in plan])
    for s in (-1, 1):
        o.tine(p("Trim"), *[(x, s * w * 1.02, low + 0.35) for x, w, low in plan], r0=0.045, r1=0.045, segs=5)
        for i in range(9):  # membrures et clous
            x = -0.88 + 0.22 * i
            w, low = o.lerp([(a, b) for a, b, _ in plan], x), o.lerp([(a, c) for a, _, c in plan], x)
            o.feather(p("Wood"), (x, s * w * 0.8, low + 0.05), (x, s * (w + 0.015), low + 0.33), 0.06, 0.04, (1, 0, 0))
    for s in (-1, 1):  # proue et poupe en crosse
        tube(p("Main"), [(s * 1.12, 0, 0.72), (s * 1.3, 0, 1.04), (s * 1.34, 0, 1.42), (s * 1.18, 0, 1.7), (s * 0.96, 0, 1.68), (s * 0.94, 0, 1.52)], [0.1, 0.09, 0.075, 0.06, 0.045, 0.02], 7)
        for i in range(4):
            q = (V((s * 1.3, 0, 1.04)), V((s * 1.34, 0, 1.36)), V((s * 1.24, 0, 1.62)), V((s * 1.2, 0, 0.86)))[i]
            o.disc(p("Trim"), q, ((s * 0.1, 0, 1), (0, 0, 1), (-s * 0.6, 0, 1), (s * 0.5, 0, 1))[i], 0.105 - 0.008 * i, 0.05, 8)
        g.chain(p("Trim"), (s * 0.95, 0, 1.52), (s * 0.95, 0, 1.36), 0.1)
        q = o.T((s * 0.95, 0, 0.98))
        o.lathe(p("Trim"), [(0, 0), (0, 0.13), (0.06, 0.13), (0.06, 0)], q, 6)
        o.lathe(p("Lit"), [(0.05, 0), (0.05, 0.1), (0.26, 0.12), (0.26, 0)], q, 6)
        o.lathe(p("Trim"), [(0.26, 0), (0.26, 0.17), (0.36, 0.06), (0.4, 0)], q, 6)
    for x in (-0.44, 0.44):
        o.box(p("Wood"), (x, 0, 0.44), (0.18, 0.5, 0.05))
    o.tine(p("Wood"), (0.46, -0.44, 0.24), (0.1, 0.1, 1.3), (0.0, 0.24, 1.6), r0=0.035, r1=0.03, segs=6)  # rame
    o.feather(p("Wood"), (0.5, -0.5, 0.1), (0.42, -0.38, 0.4), 0.2, 0.04, (1, 0.6, 0))
    rng = random.Random(3)
    for i in range(12):  # butin des passagers : pièces et bourses
        o.disc(p("Trim"), (rng.uniform(-0.24, 0.24), rng.uniform(-0.18, 0.18), 0.36 + 0.035 * (i // 4)), (rng.uniform(-0.3, 0.3), rng.uniform(-0.3, 0.3), 1), 0.09, 0.03, 8)
    o.ball(p("Cloth"), (-0.72, 0, 0.52), (0.15, 0.15, 0.17), segs=10, rings=6)
    o.lathe(p("Cloth"), [(0.64, 0), (0.64, 0.05), (0.78, 0.12), (0.76, 0)], o.T((-0.72, 0, 0)), 8)
    # la vague de lave qui la porte
    ring = [(1.36 + 0.1 * math.sin(5 * a), a) for a in (2 * math.pi * k / 24 for k in range(24))]
    o.loft(p("Lit"), [[(r * w * math.cos(a), 0.46 * r * w * math.sin(a), z + (0.06 * math.sin(4 * a) if z > 0.1 else 0)) for r, a in ring] for z, w in ((0, 0.9), (0.1, 1.0), (0.2, 0.93), (0.24, 0.6))])
    for x, y, h in ((-1.24, -0.2, 0.36), (1.18, -0.26, 0.42), (0.9, 0.36, 0.34), (-0.8, 0.44, 0.4)):
        o.tine(p("Lit"), (x, y, 0.14), (x * 1.06, y * 1.15, h * 0.8), (x * 0.96, y * 1.2, h), r0=0.1, r1=0.01, segs=5)


def fontaine(p):  # fontaine de lave à trois vasques
    o.lathe(p("Dark"), [(0, 0), (0, 1.0), (0.08, 1.0), (0.08, 0)], segs=8)
    g.revolve(p("Main"), [(0.08, 0.9), (0.4, 0.94), (0.46, 0.98), (0.46, 0.8), (0.4, 0.78), (0.08, 0.76)], o.rot("Z", 22.5), 8)
    n.wire(p("Trim"), 0.46, 0.92, 0.07, 8, o.rot("Z", 22.5))
    o.lathe(p("Lit"), [(0.08, 0), (0.08, 0.78), (0.36, 0.78), (0.37, 0)], o.rot("Z", 22.5), 8)
    for k in range(8):  # panneaux du bassin
        m = o.rot("Z", 45 * k) @ o.T((0, -0.845, 0.25))
        bat(p("Trim"), 0.2, 0.04, m) if k % 2 == 0 else o.disc(p("Trim"), m @ V((0, 0, 0)), m.to_3x3() @ V((0, 1, 0)), 0.09, 0.04, 8)
    o.lathe(p("Main"), [(0.3, 0), (0.3, 0.3), (0.42, 0.2), (0.6, 0.13), (0.74, 0.2), (0.84, 0.13), (0.94, 0.2), (0.94, 0)], segs=12)
    for z, r in ((0.94, 0.62), (1.52, 0.36)):  # vasques
        o.lathe(p("Main"), [(z, 0), (z, 0.14), (z + 0.08, r * 0.7), (z + 0.2, r), (z + 0.24, r), (z + 0.24, 0)], segs=16)
        n.wire(p("Trim"), z + 0.22, r + 0.01, 0.05, 16)
        o.lathe(p("Lit"), [(z + 0.2, 0), (z + 0.2, r * 0.9), (z + 0.27, r * 0.86), (z + 0.28, 0)], segs=16)
    o.lathe(p("Main"), [(1.18, 0), (1.18, 0.16), (1.3, 0.08), (1.44, 0.1), (1.54, 0.2), (1.54, 0)], segs=10)
    tube(p("Lit"), [(0, 0, 1.76), (0, 0, 1.96), (0, 0, 2.2), (0, 0, 2.3)], [0.1, 0.07, 0.1, 0.01], 8)
    for r0, z0, r1, z1, k, w, off in ((0.05, 2.2, 0.27, 1.78, 6, 0.032, 0), (0.33, 1.78, 0.5, 1.2, 6, 0.045, 20), (0.6, 1.2, 0.72, 0.38, 8, 0.055, 11)):  # jets et rideaux
        for i in range(k):
            a = math.radians(360 * i / k + off + 22)
            d = V((math.cos(a), math.sin(a), 0))
            o.tine(p("Lit"), d * r0 + V((0, 0, z0)), d * (r0 + (r1 - r0) * 0.6) + V((0, 0, z0 + 0.05)), d * r1 + V((0, 0, z0 - (z0 - z1) * 0.35)), d * r1 * 1.02 + V((0, 0, z1)), r0=w, r1=w * 1.1, segs=5)
    for k in range(4):  # flambeaux d'angle
        a = math.radians(45 + 90 * k)
        x, y = 1.02 * math.cos(a), 1.02 * math.sin(a)
        o.lathe(p("Trim"), [(0, 0), (0, 0.12), (0.06, 0.05), (0.6, 0.045), (0.7, 0.12), (0.7, 0)], o.T((x, y, 0)), 7)
        g.flame(p, (x, y, 0.7), 0.34, 0.09)


# --- Paliers 8 à 40 --------------------------------------------------------------------------------------------------
def barbecue(p):  # barbecue du diable : saucisses sur la grille, couvercle à cornes, trident prêt
    for a in (270, 30, 150):
        d = V((math.cos(math.radians(a)), math.sin(math.radians(a)), 0))
        o.tine(p("Trim"), d * 0.4 + V((0, 0, 0.86)), d * 0.7 + V((0, 0, 0.04)), r0=0.06, r1=0.05, segs=6)
        o.disc(p("Dark"), d * 0.7 + V((0, 0, 0.05)), (0, 0, 1), 0.1, 0.1, 8)
    n.wire(p("Trim"), 0.34, 0.57, 0.045, 12)
    o.lathe(p("Main"), [(0.62, 0), (0.64, 0.28), (0.78, 0.66), (0.98, 0.84), (1.12, 0.9), (1.12, 0.82), (1.0, 0)], segs=20)
    n.wire(p("Trim"), 1.11, 0.88, 0.07, 20)
    o.lathe(p("Lit"), [(0.98, 0), (0.98, 0.8), (1.07, 0.6), (1.09, 0)], segs=16)
    for i in range(9):  # grille
        y = -0.68 + 0.17 * i
        h = math.sqrt(0.86 ** 2 - y * y)
        o.rod(p("Trim"), (-h, y, 1.17), (h, y, 1.17), 0.018, 0.018, 4)
    for x, y, t in ((-0.52, -0.1, 70), (-0.24, 0.12, 82), (0.06, -0.12, 74), (0.34, 0.14, 86), (0.6, -0.08, 78)):  # saucisses
        m = o.T((x, y, 1.27)) @ o.rot("Z", t)
        tube(p("Cloth"), [m @ V(q) for q in ((-0.38, 0.05, 0), (-0.32, 0.03, 0), (0, -0.03, 0.01), (0.32, 0.03, 0), (0.38, 0.05, 0))], [0.02, 0.095, 0.11, 0.095, 0.02], 8)
        for u in (-0.18, 0.0, 0.18):
            o.box(p("Dark"), (u, -0.01, 0.095), (0.035, 0.15, 0.03), m @ o.rot("Z", 25))
    for x, y, h in ((-0.7, -0.36, 0.34), (-0.36, 0.46, 0.5), (0.2, 0.56, 0.42), (0.74, 0.3, 0.46), (0.5, -0.5, 0.3), (-0.1, -0.62, 0.26)):
        g.flame(p, (x, y, 1.08), h, 0.1)
    lid = o.T((0, 0.92, 1.2)) @ o.rot("X", 78)  # couvercle ouvert derrière, l'intérieur vers la caméra
    o.lathe(p("Main"), [(0.02, 0), (0, 0.9), (-0.08, 0.92), (-0.28, 0.82), (-0.46, 0.5), (-0.52, 0)], lid @ o.T((0, 0.9, 0)), 20)
    o.disc(p("Dark"), lid @ V((0, 0.9, 0.03)), lid.to_3x3() @ V((0, 0, 1)), 0.8, 0.04, 20)
    bat(p("Lit"), 0.44, 0.04, lid @ o.T((0, 0.92, 0.06)) @ o.rot("X", -90) @ o.rot("Z", 180) @ o.rot("Y", 180) @ o.rot("Z", 180))
    for s in (-1, 1):
        o.tine(p("Bone"), (s * 0.5, 1.02, 2.72), (s * 0.78, 1.0, 2.92), (s * 0.84, 0.98, 3.2), r0=0.13, r1=0.01, segs=7)
    o.box(p("Wood"), (-1.18, -0.1, 1.06), (0.56, 0.72, 0.06))  # tablette
    g.beam(p("Trim"), (-1.4, -0.1, 1.02), (-0.7, -0.1, 0.78), 0.05)
    o.lathe(p("Lit"), [(0, 0), (0, 0.09), (0.24, 0.09), (0.32, 0.035), (0.42, 0.035), (0.42, 0)], o.T((-1.26, 0.04, 1.09)), 8)
    o.lathe(p("Bone"), [(0, 0), (0, 0.12), (0.04, 0.17), (0.04, 0)], o.T((-1.12, -0.26, 1.09)), 10)
    a, b = V((1.02, -0.62, 0.1)), V((1.3, -0.4, 2.3))  # trident, une saucisse au bout
    o.rod(p("Dark"), a, b, 0.045, 0.04, 6)
    up = (b - a).normalized()
    o.rod(p("Trim"), b - V((0.24, 0, 0)), b + V((0.24, 0, 0)), 0.035, 0.035, 5)
    for u in (-0.24, 0, 0.24):
        o.tine(p("Trim"), b + V((u, 0, 0)), b + V((u, 0, 0)) + up * 0.44, r0=0.04, r1=0.004, segs=5)
    tube(p("Cloth"), [b + up * 0.26 + V((-0.3, 0, 0.02)), b + up * 0.26 + V((-0.22, 0, 0)), b + up * 0.26 + V((0.22, 0, 0.0)), b + up * 0.26 + V((0.3, 0, 0.03))], [0.02, 0.09, 0.09, 0.02], 8)


def balance(p):  # balance du jugement : un cœur d'un côté, une âme de l'autre
    o.lathe(p("Main"), [(0, 0), (0, 0.92), (0.1, 0.92), (0.14, 0.76), (0.26, 0.72), (0.3, 0.5), (0.4, 0.44), (0.4, 0)], segs=8)
    for z, r in ((0.1, 0.93), (0.27, 0.72)):
        n.wire(p("Trim"), z, r, 0.05, 8)
    for k in range(8):
        d = o.rot("Z", 45 * k + 22.5)
        o.ball(p("Cloth"), d @ V((0.72, 0, 0.17)), 0.05, segs=6, rings=4)
    o.lathe(p("Trim"), [(0.4, 0), (0.4, 0.3), (0.5, 0.14), (0.7, 0.11), (0.78, 0.2), (0.86, 0.11), (1.6, 0.085), (1.68, 0.18), (1.78, 0.1), (2.2, 0.07), (2.2, 0)], segs=10)
    for k in range(6):
        d = o.rot("Z", 60 * k)
        o.tine(p("Main"), d @ V((0.1, 0, 0.8)), d @ V((0.11, 0, 1.2)), d @ V((0.09, 0, 1.6)), r0=0.03, r1=0.02, segs=4)
    bat(p("Trim"), 0.52, 0.08, o.T((0, -0.1, 2.14)))
    o.lathe(p("Trim"), [(2.2, 0), (2.2, 0.08), (2.3, 0.18), (2.36, 0.18), (2.36, 0)], segs=8)
    g.flame(p, (0, 0, 2.36), 0.5, 0.13)
    tilt = math.radians(9)
    for s in (-1, 1):
        end = V((s * 1.12 * math.cos(tilt), 0, 2.12 - s * 1.12 * math.sin(tilt)))
        o.tine(p("Trim"), (0, 0, 2.12), (s * 0.5, 0, 2.2 - s * 0.08), (s * 0.86, 0, 2.14 - s * 0.14), end, r0=0.085, r1=0.05, segs=6)
        o.tine(p("Trim"), end, end + V((s * 0.12, 0, 0.02)), end + V((s * 0.16, 0, 0.14)), end + V((s * 0.06, 0, 0.2)), r0=0.05, r1=0.02, segs=5)
        c = end - V((0, 0, 1.02))
        for k in range(3):
            a = math.radians(120 * k + 90)
            g.chain(p("Main"), end - V((0, 0, 0.04)), c + V((0.48 * math.cos(a), 0.48 * math.sin(a), 0.1)), 0.17)
        o.lathe(p("Trim"), [(-0.2, 0), (-0.16, 0.2), (-0.02, 0.46), (0.08, 0.54), (0.11, 0.5), (0.02, 0.4), (-0.04, 0)], o.T(c), 16)
        if s > 0:  # le cœur, plus lourd
            heart = [(0, -0.36), (0.3, 0.0), (0.33, 0.16), (0.24, 0.29), (0.1, 0.28), (0, 0.17), (-0.1, 0.28), (-0.24, 0.29), (-0.33, 0.16), (-0.3, 0.0)]
            m = o.T(c + V((0, 0, 0.36)))
            o.loft(p("Cloth"), [[(u * w, y, v * w) for u, v in heart] for y, w in ((-0.17, 0.55), (-0.1, 0.92), (0.0, 1.0), (0.1, 0.92), (0.17, 0.55))], m)
            for q0, q1, q2 in (((0.05, 0.2), (0.08, 0.4), (0.2, 0.46)), ((-0.06, 0.2), (-0.1, 0.36), (-0.06, 0.48))):
                o.tine(p("Cloth"), m @ V((q0[0], 0, q0[1])), m @ V((q1[0], 0, q1[1])), m @ V((q2[0], 0, q2[1])), r0=0.07, r1=0.05, segs=6)
        else:
            tube(p("Lit"), [c + V(q) for q in ((0, 0, -0.02), (0, 0, 0.12), (0.03, 0, 0.36), (0.1, 0, 0.56), (0.04, 0, 0.74))], [0.12, 0.27, 0.2, 0.1, 0.01], 9)
            for a, h in ((200, 0.4), (330, 0.5), (80, 0.44)):
                d = V((math.cos(math.radians(a)), math.sin(math.radians(a)), 0))
                o.tine(p("Lit"), c + d * 0.16 + V((0, 0, 0.1)), c + d * 0.3 + V((0, 0, h * 0.7)), c + d * 0.24 + V((0, 0, h)), r0=0.09, r1=0.006, segs=5)
    for k in range(4):  # pieds griffus
        d = o.rot("Z", 45 + 90 * k)
        o.tine(p("Trim"), d @ V((0.8, 0, 0.16)), d @ V((1.0, 0, 0.12)), d @ V((1.06, 0, 0.0)), r0=0.09, r1=0.04, segs=5)


def plante(p):  # plante carnivore, gueule grande ouverte ; des dents, pas de tête
    rng = random.Random(4)
    o.lathe(p("Dark"), [(0, 0), (0, 0.72), (0.12, 0.8), (0.24, 0.62), (0.34, 0.3), (0.36, 0)], segs=12)
    for i in range(9):  # racines
        a = 2 * math.pi * i / 9 + 0.35
        d, t = V((math.cos(a), math.sin(a), 0)), V((-math.sin(a), math.cos(a), 0))
        o.tine(p("Main"), d * 0.15 + V((0, 0, 0.42)), d * 0.62 + t * 0.08 + V((0, 0, 0.3)), d * 0.96 + V((0, 0, 0.1)), d * 1.1 + t * 0.16 + V((0, 0, 0.0)), r0=0.11, r1=0.02, segs=5)
    stem = [(0, 0.05, 0.3), (0.3, 0.2, 0.66), (0.26, 0.42, 1.06), (0.0, 0.52, 1.36), (-0.06, 0.4, 1.56)]
    tube(p("Main"), stem, [0.2, 0.15, 0.13, 0.13, 0.17], 9)
    for (x, y, z), e in zip(stem[1:4], (1, -1, 1)):
        o.tine(p("Trim"), (x, y, z), (x + e * 0.2, y - 0.08, z + 0.06), r0=0.06, r1=0.004, segs=5)
    head = o.T((-0.05, 0.46, 1.62)) @ o.rot("Z", 6)
    cup = [(-0.46, 0), (-0.4, 0.36), (-0.2, 0.62), (0.0, 0.72), (0.05, 0.7), (0.02, 0.64)]
    inn = [(0.02, 0.645), (-0.16, 0.55), (-0.32, 0.32), (-0.37, 0)]
    for up, tip in ((False, 16), (True, -44)):
        m = head @ o.rot("X", tip) @ o.T((0, -0.7, 0)) @ (o.rot("X", 180) if up else o.I)
        o.lathe(p("Main"), cup, m, 18)
        o.lathe(p("Trim"), inn, m, 18)
        for k in range(15):  # dents
            a = math.radians((90 if up else 270) - 126 + 18 * k)
            d = V((math.cos(a), math.sin(a), 0))
            q = 0.3 if k % 2 else 0.22
            o.tine(p("Bone"), m @ (d * 0.68), m @ (d * 0.72 + V((0, 0, q * 0.6))), m @ (d * 0.6 + V((0, 0, q))), r0=0.05, r1=0.004, segs=5)
        for k in range(6):  # taches
            a = math.radians((90 if up else 270) - 75 + 30 * k)
            d = V((math.cos(a), math.sin(a), 0))
            z, r = ((-0.2, 0.62), (-0.34, 0.45))[k % 2]
            o.disc(p("Lit"), m @ (d * r + V((0, 0, z))), m.to_3x3() @ (d * 0.7 + V((0, 0, -0.55 if k % 2 == 0 else -0.9))), 0.08 if k % 2 else 0.06, 0.05, 7)
    low = head @ o.rot("X", 16)
    o.tine(p("Cloth"), low @ V((0, -0.3, -0.2)), low @ V((0.04, -0.75, -0.14)), low @ V((0.1, -1.24, 0.02)), low @ V((0.2, -1.56, -0.2)), low @ V((0.34, -1.6, -0.42)), r0=0.17, r1=0.05, segs=7)  # langue
    b = low @ o.T((-0.3, -0.72, 0.02)) @ o.rot("Z", 50) @ o.rot("Y", 64)  # un os entre les dents
    o.rod(p("Bone"), b @ V((0, 0, -0.32)), b @ V((0, 0, 0.32)), 0.05, 0.05, 6)
    for z in (-0.34, 0.34):
        for e in (-0.05, 0.05):
            o.ball(p("Bone"), b @ V((e, 0, z)), 0.07, segs=6, rings=4)
    for a, L, h, w in ((196, 1.15, 0.72, 0.34), (344, 1.2, 0.6, 0.36), (240, 0.95, 0.44, 0.28), (300, 1.0, 0.52, 0.3), (60, 1.0, 0.7, 0.32), (130, 1.05, 0.8, 0.32)):  # feuilles
        d, t = V((math.cos(math.radians(a)), math.sin(math.radians(a)), 0)), V((-math.sin(math.radians(a)), math.cos(math.radians(a)), 0))
        rings = []
        for u, z, q in ((0.12, 0.34, 0.12), (0.4, h, 0.7), (0.72, h * 1.05, 1.0), (1.0, h * 0.5, 0.02)):
            c = d * L * u + V((0, 0, z))
            rings.append([c + t * w * 0.5 * q, c + V((0, 0, -0.06)), c - t * w * 0.5 * q, c + V((0, 0, 0.05 - 0.06 * q))])
        o.loft(p("Main"), rings)
        o.tine(p("Lit"), d * L * 0.4 + V((0, 0, h - 0.0)), d * L * 0.72 + V((0, 0, h * 1.05 - 0.0)), d * L * 0.94 + V((0, 0, h * 0.62)), r0=0.024, r1=0.006, segs=3)
    for x, y, z, L in ((0.86, 0.1, 0.0, 0.94), (-0.8, 0.24, 0.0, 1.16)):  # jeunes pousses fermées
        s = 1 if x > 0 else -1
        o.tine(p("Main"), (x * 0.3, y, 0.3), (x * 0.9, y, L * 0.6), (x * 1.05, y, L), r0=0.06, r1=0.05, segs=5)
        o.ball(p("Trim"), (x * 1.1, y - 0.04, L + 0.12), (0.17, 0.2, 0.15), segs=9, rings=6)
        for k in range(5):
            o.tine(p("Bone"), (x * 1.1 + s * 0.02, y - 0.22 + 0.04 * k, L + 0.1), (x * 1.1 + s * 0.17, y - 0.24 + 0.05 * k, L + 0.14 + 0.03 * (k % 2)), r0=0.025, r1=0.003, segs=4)
    for i in range(5):  # pollen
        o.ball(p("Lit"), (rng.uniform(-0.9, 0.9), rng.uniform(-0.6, 0.2), rng.uniform(2.1, 2.7)), rng.uniform(0.03, 0.05), segs=6, rings=4)


def lit(p):  # lit à baldaquin du vampire
    o.box(p("Main"), (0, 0, 0.26), (1.84, 2.04, 0.24))
    o.box(p("Trim"), (0, -1.03, 0.3), (1.6, 0.04, 0.06))
    o.loft(p("Bone"), [[(x * w, 0.02 + y * d, z) for x, y in ((-1, -1), (1, -1), (1, 1), (-1, 1))] for w, d, z in ((0.82, 0.92, 0.38), (0.86, 0.96, 0.44), (0.86, 0.96, 0.56), (0.8, 0.9, 0.62))])
    o.loft(p("Cloth"), [[(-0.92, y, 0.36), (-0.9, y, 0.62), (-0.5, y, 0.68 + h), (0, y, 0.7 - h), (0.5, y, 0.68 + h), (0.9, y, 0.62), (0.92, y, 0.36), (0.8, y, 0.5), (-0.8, y, 0.5)] for y, h in ((-1.0, 0.0), (-0.6, 0.03), (-0.2, 0.0), (0.2, 0.03), (0.34, 0.02))])
    o.box(p("Trim"), (0, 0.37, 0.66), (1.8, 0.1, 0.1))
    for s in (-1, 1):  # oreillers
        o.ball(p("Bone"), (s * 0.4, 0.68, 0.74), (0.36, 0.22, 0.14), turn=o.rot("X", 24), segs=12, rings=6)
    o.ball(p("Cloth"), (0, 0.5, 0.78), (0.22, 0.14, 0.12), turn=o.rot("X", 30), segs=10, rings=6)
    head = [(-0.8, 0), (0.8, 0), (0.86, 0.66), (0.5, 0.92), (0.3, 1.16), (0, 1.34), (-0.3, 1.16), (-0.5, 0.92), (-0.86, 0.66)]  # tête de lit
    o.slab(p("Main"), head, 0.12, o.T((0, 0.98, 0.4)))
    o.slab(p("Cloth"), [(u * 0.84, v * 0.86) for u, v in head], 0.08, o.T((0, 0.92, 0.44)))
    bat(p("Trim"), 0.42, 0.06, o.T((0, 0.86, 1.22)))
    for s in (-1, 1):
        for y in (-0.98, 0.98):  # montants torses
            o.lathe(p("Trim"), [(0, 0), (0, 0.06), (0.06, 0.11), (0.14, 0.06), (0.14, 0)], o.T((s * 0.88, y, 0)), 8)
            o.lathe(p("Main"), [(0.12, 0), (0.12, 0.08), (0.5, 0.09), (0.56, 0.055), (0.96, 0.05), (1.02, 0.085), (1.08, 0.05), (2.14, 0.045), (2.14, 0)], o.T((s * 0.88, y, 0)), 8)
            n.wire(p("Trim"), 1.02, 0.09, 0.03, 8, o.T((s * 0.88, y, 0)))
            pinnacle(p, (s * 0.88, y, 2.3), 0.36, 0.09)
            m = o.T((s * 0.84, y * 0.9, 2.1)) @ o.rot("Z", 90)  # rideaux noués
            o.loft(p("Cloth"), [[(s * 0.86 + w * math.cos(a) - s * (w - 0.06), y * (1 - 0.28 * d) + d * 0.3 * y * 0 + 0.0 + (0.34 * d) * -y / abs(y) * 0.4 + (0.3 * d) * math.sin(a), z) for a in (2 * math.pi * k / 8 for k in range(8))]
                                for z, w, d in ((2.12, 0.16, 1.0), (1.6, 0.15, 0.8), (1.18, 0.07, 0.3), (0.9, 0.12, 0.5), (0.42, 0.17, 0.75))])
    o.box(p("Main"), (0, 0, 2.2), (1.94, 2.14, 0.12))  # ciel de lit
    o.box(p("Trim"), (0, 0, 2.28), (2.0, 2.2, 0.05))
    k = 9
    for s in (-1, 1):  # lambrequin
        for i in range(k):
            x = -0.9 + 1.8 * (i + 0.5) / k
            tri = [(-0.1, 0), (-0.1, -0.12), (0, -0.24), (0.1, -0.12), (0.1, 0)]
            o.slab(p("Cloth"), tri, 0.03, o.T((x, s * 1.06, 2.18)))
            o.ball(p("Trim"), (x, s * 1.06, 1.93), 0.03, segs=5, rings=3) if s < 0 else None
            o.slab(p("Cloth"), tri, 0.03, o.T((s * 0.96, x * 1.12, 2.18)) @ o.rot("Z", 90))
    o.loft(p("Cloth"), [[(x * w, y * w * 1.08, z) for x, y in ((-1, -1), (1, -1), (1, 1), (-1, 1))] for w, z in ((0.9, 2.3), (0.5, 2.46), (0.22, 2.68), (0.02, 2.78))])
    o.tine(p("Trim"), (0, 0, 2.72), (0, 0, 3.0), r0=0.06, r1=0.005, segs=6)
    for s in (-1, 1):  # chandeliers au pied
        o.lathe(p("Trim"), [(0, 0), (0, 0.13), (0.05, 0.04), (0.62, 0.035), (0.66, 0.1), (0.7, 0)], o.T((s * 1.14, -0.94, 0)), 7)
        for u, z in ((-0.17, 0.66), (0, 0.74), (0.17, 0.66)):
            o.tine(p("Trim"), (s * 1.14, -0.94, 0.56), (s * 1.14 + u, -0.94, 0.58), (s * 1.14 + u, -0.94, z), r0=0.025, r1=0.03, segs=4)
            candle(p, (s * 1.14 + u, -0.94, z), 0.14, 0.035)


def scorpion(p):  # scorpion de feu, le dard dressé, sur un autel à runes
    o.lathe(p("Dark"), [(0, 0), (0, 0.94), (0.14, 1.02), (0.2, 0.98), (0.2, 0)], o.rot("Z", 22.5), 8)
    n.wire(p("Lit"), 0.205, 0.84, 0.05, 24)
    for k in range(12):
        o.box(p("Lit"), (0.93, 0, 0.202), (0.07, 0.03 + 0.04 * (k % 2), 0.02), o.rot("Z", 30 * k + 8))
    shell, z0 = p("Main"), 0.5
    segs = [(-0.36, 0.27, 0.15), (-0.14, 0.34, 0.2), (0.1, 0.34, 0.22), (0.32, 0.29, 0.2), (0.5, 0.22, 0.17)]  # (y, demi-largeur, demi-hauteur)
    for y, w, h in segs:
        o.ball(shell, (0, y, z0), (w, 0.17, h), segs=10, rings=7)
        o.tine(p("Trim"), (-w * 0.75, y + 0.05, z0 + h * 0.72), (0, y + 0.06, z0 + h * 1.02), (w * 0.75, y + 0.05, z0 + h * 0.72), r0=0.03, r1=0.03, segs=4)
    for s in (-1, 1):
        for x, r in ((0.07, 0.04), (0.14, 0.03)):
            o.ball(p("Lit"), (s * x, -0.5, z0 + 0.07), r, segs=6, rings=4)
        o.tine(p("Trim"), (s * 0.07, -0.5, z0 - 0.04), (s * 0.1, -0.62, z0 - 0.08), (s * 0.03, -0.66, z0 - 0.12), r0=0.05, r1=0.01, segs=5)
        for i in range(4):  # pattes
            y, a = -0.22 + 0.2 * i, math.radians(-26 + 24 * i)
            d = V((s * math.cos(a), math.sin(a), 0))
            q = V((s * 0.26, y, z0))
            o.tine(shell, q, q + d * 0.36 + V((0, 0, 0.26)), q + d * 0.66 + V((0, 0, 0.0)), V((*(q + d * 0.78).xy, 0.2)), r0=0.065, r1=0.014, segs=5)
            o.ball(p("Trim"), q + d * 0.36 + V((0, 0, 0.26)), 0.06, segs=6, rings=4)
        arm = [(s * 0.2, -0.36, z0), (s * 0.62, -0.5, z0 + 0.14), (s * 0.78, -0.86, z0 + 0.2), (s * 0.76, -1.0, z0 + 0.24)]
        o.tine(shell, *arm, r0=0.09, r1=0.08, segs=7)
        o.ball(p("Trim"), arm[1], 0.12, segs=8, rings=6)
        c = V((s * 0.76, -1.08, z0 + 0.28))  # pinces dressées, ouvertes vers le haut
        o.ball(shell, c + V((0, 0, 0.1)), (0.19, 0.14, 0.25), segs=10, rings=7)
        o.tine(shell, c + V((-0.09, 0, 0.26)), c + V((-0.23, 0, 0.5)), c + V((-0.15, 0, 0.74)), c + V((-0.02, 0, 0.84)), r0=0.12, r1=0.01, segs=6)
        o.tine(shell, c + V((0.09, 0, 0.26)), c + V((0.23, 0, 0.48)), c + V((0.17, 0, 0.68)), c + V((0.06, 0, 0.78)), r0=0.1, r1=0.01, segs=6)
        for z, e in ((0.4, -0.13), (0.52, -0.12), (0.46, 0.13)):
            o.tine(p("Bone"), c + V((e, 0, z)), c + V((e * 0.2, 0, z + 0.03)), r0=0.03, r1=0.004, segs=4)
    tail = [V(q) for q in ((0, 0.62, z0 + 0.04), (0, 0.9, z0 + 0.2), (0, 1.08, z0 + 0.5), (0, 1.1, z0 + 0.84), (0, 0.98, z0 + 1.16), (0, 0.74, z0 + 1.38), (0, 0.44, z0 + 1.48))]
    for i, q in enumerate(tail):
        o.ball(shell, q, 0.19 - 0.012 * i, segs=8, rings=6)
        if i:
            o.disc(p("Trim"), (q + tail[i - 1]) / 2, q - tail[i - 1], 0.14 - 0.008 * i, 0.1, 9)
        if 1 <= i <= 5:
            back = (q - V((0, 0.5, z0 + 0.7))).normalized()
            o.tine(p("Trim"), q + back * 0.12, q + back * 0.34 + V((0, 0, 0.05)), r0=0.055, r1=0.004, segs=5)
    tip = V((0, 0.24, z0 + 1.44))
    o.ball(p("Lit"), tip, (0.17, 0.2, 0.17), segs=10, rings=7)
    o.tine(p("Lit"), tip + V((0, -0.1, 0.02)), tip + V((0, -0.34, -0.02)), tip + V((0, -0.42, -0.24)), r0=0.1, r1=0.005, segs=6)
    o.ball(p("Lit"), tip + V((0, -0.42, -0.36)), (0.035, 0.035, 0.05), segs=6, rings=4)


def niche(p):  # niche de Cerbère : trois portes, trois colliers, trois gamelles
    o.box(p("Dark"), (0, 0, 0.06), (2.5, 1.66, 0.12))
    for i in range(12):  # planches du perron
        o.box(p("Wood"), (-1.13 + 0.205 * i, -0.72, 0.13), (0.19, 0.4, 0.05))
    o.box(p("Dark"), (0, 0.1, 0.62), (2.1, 1.02, 1.0))
    o.slab(p("Wood"), [(-1.04, 1.08), (1.04, 1.08), (0, 1.72)], 0.06, o.T((0, 0.56, 0)))  # pignon arrière
    doors = [(-0.68, 0.46, 0.72), (0.0, 0.56, 0.9), (0.68, 0.46, 0.72)]
    for x, w, h in doors:
        g.panel(p("Lit", True), g.arch(w, h, 8), o.T((x, -0.415, 0.13)))
        o.arcade(p("Trim"), w / 2, w / 2 + 0.07, 0.1, o.T((x, -0.46, 0.13 + h - w / 2)), 8)
        for s in (-1, 1):
            o.box(p("Trim"), (x + s * (w / 2 + 0.035), -0.46, 0.13 + (h - w / 2) / 2), (0.07, 0.1, h - w / 2))
    for i in range(17):  # planches de la façade, coupées au-dessus des portes
        x = -1.0 + 0.125 * i
        low = 0.13
        for cx, w, h in doors:
            if abs(x - cx) < w / 2 + 0.06:
                low = 0.13 + h - w / 2 + math.sqrt(max(0, (w / 2 + 0.06) ** 2 - (x - cx) ** 2))
        top = 1.72 - 0.6 * abs(x)
        if top - low > 0.05:
            o.box(p("Wood"), (x, -0.43, (low + top) / 2), (0.115, 0.05, top - low))
    for s in (-1, 1):
        for i in range(6):
            o.box(p("Wood"), (s * 1.06, -0.32 + 0.17 * i, 0.62), (0.05, 0.155, 1.0))
        roof = o.T((0, 0.08, 1.86)) @ o.rot("Y", s * 31)  # toit de bardeaux
        for i in range(5):
            for j in range(6):
                o.box(p("Main"), (s * (0.16 + 0.27 * i), -0.62 + 0.25 * j + 0.05 * (i % 2), -0.03 - 0.014 * (i % 2)), (0.29, 0.235, 0.05), roof @ o.rot("Y", s * 5))
    g.beam(p("Trim"), (0, -0.74, 1.92), (0, 0.9, 1.92), 0.12)
    for y in (-0.72, 0.1, 0.88):
        o.tine(p("Trim"), (0, y, 1.94), (0, y, 2.3), r0=0.07, r1=0.005, segs=5)
    for s in (-1, 1):  # cornes au faîte
        o.tine(p("Bone"), (s * 0.12, -0.6, 1.86), (s * 0.46, -0.62, 2.06), (s * 0.54, -0.62, 2.44), r0=0.13, r1=0.008, segs=7)
    bone = o.T((0, -0.52, 1.36))  # enseigne en os
    o.rod(p("Bone"), bone @ V((-0.36, 0, 0)), bone @ V((0.36, 0, 0)), 0.075, 0.075, 7)
    for e in (-1, 1):
        for z in (-0.07, 0.07):
            o.ball(p("Bone"), bone @ V((e * 0.4, 0, z)), 0.1, segs=8, rings=5)
    for (x, w, _), end in zip(doors, ((-1.04, -0.96), (0.42, -1.0), (1.06, -0.92))):  # chaînes et colliers à pointes
        q = V((end[0], end[1], 0.2))
        g.chain(p("Trim"), (x, -0.44, 0.24), q - V((0, 0, 0.04)), 0.15)
        c = o.T(q + V((0.0, -0.1, 0.12))) @ o.rot("X", 60)
        o.band(p("Cloth"), 0.17, 0.17, 0.09, c, 12, 4)
        for k in range(8):
            d = o.rot("Z", 45 * k)
            o.tine(p("Trim"), c @ d @ V((0.19, 0, 0)), c @ d @ V((0.3, 0, 0)), r0=0.035, r1=0.004, segs=4)
    for x, y in ((-1.36, -0.5), (-0.5, -1.02), (1.42, -0.46)):  # gamelles de feu
        o.lathe(p("Cloth"), [(0, 0), (0, 0.21), (0.16, 0.15), (0.16, 0)], o.T((x, y, 0)), 10)
        g.flame(p, (x, y, 0.14), 0.3, 0.1)


def labo(p):  # laboratoire du savant fou : table d'opération entre deux bobines qui crachent la foudre
    for i in range(7):  # dallage en damier
        for j in range(4):
            o.box(p("Main" if (i + j) % 2 else "Dark"), (-1.2 + 0.4 * i, -0.6 + 0.4 * j, 0.06), (0.4, 0.4, 0.12))
    tops = []
    for s in (-1, 1):  # bobines
        x = s * 0.98
        o.lathe(p("Dark"), [(0.12, 0), (0.12, 0.32), (0.3, 0.28), (0.3, 0)], o.T((x, 0.3, 0)), 8)
        o.rod(p("Main"), (x, 0.3, 0.3), (x, 0.3, 1.9), 0.12, 0.08, 8)
        for i in range(10):
            z = 0.4 + 0.14 * i
            n.wire(p("Trim"), z, 0.2 - 0.008 * i, 0.07, 10, o.T((x, 0.3, 0)))
        o.band(p("Trim"), 0.26, 0.26, 0.17, o.T((x, 0.3, 1.94)), 14, 6)
        o.ball(p("Trim"), (x, 0.3, 2.14), 0.17, segs=10, rings=7)
        tops.append(V((x, 0.3, 2.14)))
    rng = random.Random(11)
    for amp, r, sag in ((0.16, 0.05, 0.1), (0.2, 0.03, -0.28)):  # arcs électriques
        pts = [tops[0].lerp(tops[1], i / 9) + V((0, rng.uniform(-0.08, 0.08), rng.uniform(-amp, amp) * (0 < i < 9) + sag * math.sin(math.pi * i / 9))) for i in range(10)]
        o.tine(p("Lit"), *pts, r0=r, r1=r, segs=4)
        for i in (3, 6):
            o.tine(p("Lit"), pts[i], pts[i] + V((0.08, -0.05, 0.16)), pts[i] + V((0.02, -0.08, 0.32)), r0=r * 0.7, r1=0.004, segs=3)
    for s in (-1, 1):
        o.tine(p("Lit"), tops[(s + 1) // 2], tops[(s + 1) // 2] + V((s * 0.18, 0, 0.1)), tops[(s + 1) // 2] + V((s * 0.2, 0, 0.3)), tops[(s + 1) // 2] + V((s * 0.36, 0, 0.36)), r0=0.03, r1=0.004, segs=4)
    o.tine(p("Lit"), (-0.1, 0.24, 2.18), (0.05, 0.2, 1.96), (-0.06, 0.16, 1.8), (0.02, 0.12, 1.6), r0=0.045, r1=0.02, segs=4)
    m = o.T((0, 0.22, 0.86)) @ o.rot("X", 52)  # table relevée
    o.box(p("Main"), (0, 0, 0), (0.7, 1.5, 0.08), m)
    o.box(p("Trim"), (0, 0, -0.03), (0.78, 1.58, 0.05), m)
    o.ball(p("Bone"), m @ V((0, 0, 0.12)), (0.26, 0.62, 0.12), turn=o.rot("X", 52), segs=10, rings=7)  # drap
    for v in (-0.44, -0.08, 0.28):
        o.box(p("Cloth"), (0, v, 0.13), (0.62, 0.09, 0.2), m)
        o.box(p("Trim"), (0, v, 0.24), (0.1, 0.12, 0.03), m)
    for s in (-1, 1):
        g.beam(p("Dark"), (s * 0.3, 0.3, 0.12), (s * 0.3, 0.3, 0.84), 0.09)
        o.disc(p("Trim"), (s * 0.4, 0.3, 0.84), (1, 0, 0), 0.13, 0.06, 8)
    for x, y, h, r in ((-1.18, -0.42, 0.84, 0.17), (1.2, -0.44, 0.96, 0.17)):  # cuves lumineuses
        o.lathe(p("Dark"), [(0.12, 0), (0.12, r * 1.15), (0.22, r * 1.15), (0.22, 0)], o.T((x, y, 0)), 10)
        o.lathe(p("Lit"), [(0.2, 0), (0.2, r), (h - 0.1, r), (h - 0.1, 0)], o.T((x, y, 0)), 10)
        o.lathe(p("Dark"), [(h - 0.12, 0), (h - 0.12, r * 1.15), (h, r * 0.9), (h + 0.06, 0)], o.T((x, y, 0)), 10)
        o.ball(p("Cloth"), (x, y - r * 0.55, 0.5), (0.1, 0.1, 0.13), segs=7, rings=5)
        o.tine(p("Trim"), (x, y, h), (x * 0.98, y + 0.2, h + 0.2), (x * 0.9, 0.24, h + 0.02), r0=0.03, r1=0.03, segs=5)
    o.box(p("Cloth"), (0.62, -0.5, 0.42), (0.52, 0.3, 0.6))  # pupitre, cadrans et grande manette
    o.box(p("Cloth"), (0.62, -0.46, 0.76), (0.52, 0.2, 0.16))
    for x, z, r in ((0.48, 0.52, 0.08), (0.7, 0.52, 0.08), (0.6, 0.3, 0.05), (0.78, 0.3, 0.05), (0.44, 0.3, 0.05)):
        o.disc(p("Trim"), (x, -0.655, z), (0, 1, 0), r, 0.03, 9)
        o.disc(p("Lit"), (x, -0.67, z), (0, 1, 0), r * 0.65, 0.03, 8)
    o.rod(p("Trim"), (0.86, -0.56, 0.74), (0.98, -0.62, 1.16), 0.035, 0.03, 6)
    o.ball(p("Bone"), (0.99, -0.62, 1.2), 0.075, segs=8, rings=5)
    o.box(p("Wood"), (-0.62, -0.5, 0.52), (0.56, 0.3, 0.06))  # établi, fioles
    for s in (-1, 1):
        o.box(p("Wood"), (-0.62 + s * 0.24, -0.5, 0.32), (0.06, 0.26, 0.4))
    for x, r, h, col in ((-0.8, 0.09, 0.2, "Lit"), (-0.6, 0.075, 0.26, "Cloth"), (-0.42, 0.08, 0.18, "Lit")):
        o.lathe(p(col), [(0, 0), (0, r), (h * 0.5, r * 0.8), (h * 0.8, r * 0.3), (h * 1.3, r * 0.35), (h * 1.3, 0)], o.T((x, -0.52, 0.55)), 8)


def main(p):  # main du diable qui sort du sol, une flamme au creux de la paume
    rng = random.Random(14)
    o.lathe(p("Lit"), [(0.02, 0), (0.02, 0.72), (0.12, 0.62), (0.13, 0)], segs=14)
    for i in range(13):  # dalles soulevées tout autour
        a = 2 * math.pi * i / 13 + rng.uniform(-0.1, 0.1)
        d, t = V((math.cos(a), math.sin(a), 0)), V((-math.sin(a), math.cos(a), 0))
        w, h = rng.uniform(0.2, 0.28), rng.uniform(0.2, 0.4)
        base = [d * 0.6 + t * w + V((0, 0, h)), d * 0.56 - t * w * 0.8 + V((0, 0, h * 1.1)), d * 1.1 - t * w * 1.1, d * 1.06 + t * w * 1.2]
        o.loft(p("Dark"), [base, [q + d * 0.05 + V((0, 0, -0.14 if q.z > 0.1 else 0.0)) + (V((0, 0, 0.1)) if q.z < 0.1 else V((0, 0, 0))) for q in base]])
    o.lathe(p("Dark"), [(0, 0), (0, 0.98), (0.07, 0.94), (0.07, 0)], segs=13)
    skin = p("Main")

    def oval(w, d, z, x=0.0, y=0.0, k=12):
        return [(x + w * math.cos(2 * math.pi * i / k), y + d * math.sin(2 * math.pi * i / k), z) for i in range(k)]

    o.loft(skin, [oval(0.3, 0.26, 0.05), oval(0.27, 0.22, 0.4), oval(0.29, 0.21, 0.68), oval(0.42, 0.21, 0.92, 0.0, 0.03), oval(0.5, 0.2, 1.2, 0.0, 0.06), oval(0.5, 0.18, 1.42, 0.0, 0.08), oval(0.42, 0.13, 1.54, 0.0, 0.1)])
    for x, L, lean in ((-0.4, 0.74, -0.22), (-0.14, 0.92, -0.07), (0.13, 0.9, 0.06), (0.38, 0.72, 0.2)):  # doigts recourbés vers la caméra
        q = [V((x, 0.08, 1.38)), V((x + lean * 0.6, 0.12, 1.38 + L * 0.42)), V((x + lean, -0.02, 1.38 + L * 0.78)), V((x + lean * 1.1, -0.26, 1.38 + L * 0.92))]
        tube(skin, q, [0.145, 0.13, 0.115, 0.09], 8)
        for j in (1, 2):
            o.ball(skin, q[j], 0.145 - 0.014 * j, segs=8, rings=6)
        e = (q[3] - q[2]).normalized()
        o.tine(p("Trim"), q[3] - e * 0.05, q[3] + e * 0.2 + V((0, 0, -0.04)), q[3] + e * 0.34 + V((0, 0, -0.2)), r0=0.092, r1=0.004, segs=6)
    q = [V((-0.36, 0.0, 0.92)), V((-0.76, -0.06, 1.04)), V((-1.02, -0.16, 1.26)), V((-1.14, -0.3, 1.48))]  # pouce
    tube(skin, q, [0.17, 0.15, 0.125, 0.09], 8)
    o.ball(skin, q[1], 0.155, segs=8, rings=6)
    o.tine(p("Trim"), q[3] - V((0.02, -0.03, 0.04)), q[3] + V((-0.02, -0.1, 0.16)), q[3] + V((0.06, -0.2, 0.26)), r0=0.09, r1=0.004, segs=6)
    for x, z in ((-0.4, 1.0), (0.34, 1.02), (0.1, 0.96), (-0.12, 1.02)):  # plis de la paume
        o.tine(p("Dark"), (x * 0.9, -0.13, z + 0.32), (x * 0.6 + 0.05, -0.165, z + 0.12), r0=0.018, r1=0.006, segs=3)
    o.band(p("Cloth"), 0.33, 0.27, 0.19, o.T((0, 0, 0.56)), 16, 4)  # bracelet à pointes, chaînes rompues
    for k in range(8):
        a = 2 * math.pi * k / 8 + 0.2
        d = V((math.cos(a), math.sin(a) * 0.8, 0))
        o.tine(p("Cloth"), d * 0.36 + V((0, 0, 0.56)), d * 0.56 + V((0, 0, 0.6)), r0=0.065, r1=0.005, segs=5)
    for s, x1, y1, z1 in ((-1, -0.78, -0.42, 0.3), (1, 0.82, -0.34, 0.3)):
        g.chain(p("Trim"), (s * 0.34, -0.12, 0.54), (x1, y1, z1), 0.19)
    n.wire(p("Cloth"), 0, 0.14, 0.06, 10, o.T((0.17, 0.1, 1.62)) @ o.rot("X", -8))  # bague
    o.ball(p("Lit"), (0.17, -0.06, 1.64), 0.06, segs=7, rings=5)
    tube(p("Lit"), [(0, -0.4, 1.06), (0, -0.42, 1.16), (0.02, -0.42, 1.42), (0.08, -0.42, 1.68), (0.0, -0.42, 1.92)], [0.05, 0.21, 0.2, 0.1, 0.008], 9)  # flamme
    for a, h in ((200, 0.4), (330, 0.46), (90, 0.36)):
        d = V((math.cos(math.radians(a)), math.sin(math.radians(a)), 0))
        o.tine(p("Lit"), d * 0.12 + V((0, -0.42, 1.14)), d * 0.28 + V((0, -0.42, 1.14 + h * 0.6)), d * 0.22 + V((0, -0.42, 1.14 + h)), r0=0.08, r1=0.004, segs=5)


def champignons(p):  # champignons vénéneux géants sur un tronc couché, des lucarnes dans les pieds
    rng = random.Random(9)
    log = [(-1.28, -0.02, 0.26), (-0.7, 0.03, 0.3), (0.0, 0.0, 0.28), (0.7, 0.04, 0.32), (1.26, 0.0, 0.3)]  # tronc
    tube(p("Wood"), log, [0.27, 0.3, 0.29, 0.31, 0.29], 11)
    for x, r in ((-1.29, 0.23), (1.27, 0.25)):
        for q, c in ((1.0, "Bone"), (0.66, "Wood"), (0.36, "Bone")):
            o.disc(p(c), (x, 0, 0.27 if x < 0 else 0.3), (1, 0, 0), r * q, 0.03 + 0.03 * (1 - q), 11)
    for x, y, a in ((-0.95, -0.2, 200), (0.9, -0.2, 330), (0.3, 0.3, 90)):
        d = V((math.cos(math.radians(a)), math.sin(math.radians(a)), 0.5))
        o.tine(p("Wood"), (x, y, 0.36), V((x, y, 0.36)) + d * 0.26, r0=0.1, r1=0.06, segs=6)

    def mushroom(x, y, z, h, r, lean, door=False):
        top = V((x + lean, y, z + h))
        tube(p("Cloth"), [(x, y, z - 0.1), (x + lean * 0.2, y, z + h * 0.35), (x + lean * 0.65, y, z + h * 0.72), top], [r * 0.4, r * 0.28, r * 0.24, r * 0.3], 9)
        m = o.T(top) @ o.rot("Y", lean * 40)
        o.lathe(p("Main"), [(-0.02, 0), (-0.1 * r, r), (0.12 * r, r * 1.02), (0.45 * r, r * 0.84), (0.74 * r, r * 0.5), (0.86 * r, 0)], m, 16)
        o.lathe(p("Dark"), [(0.1 * r, 0), (-0.02, r * 0.3), (-0.03, r * 0.9), (0.08, 0)], m, 16)
        for k in range(10 if r > 0.3 else 0):  # lamelles qui luisent
            q = o.rot("Z", 36 * k)
            o.feather(p("Lit"), m @ q @ V((r * 0.3, 0, -0.03)), m @ q @ V((r * 0.86, 0, -0.06)), 0.05, 0.02, m.to_3x3() @ q.to_3x3() @ V((0, 0, 1)))
        o.lathe(p("Cloth"), [(-0.44 * r, 0), (-0.44 * r, r * 0.48), (-0.28 * r, r * 0.27), (-0.28 * r, 0)], m, 9) if r > 0.3 else None  # collerette
        for k, (la, lo, q) in enumerate(((68, 250, 0.17), (38, 215, 0.2), (36, 292, 0.17), (14, 252, 0.13), (12, 325, 0.15), (15, 182, 0.14), (45, 20, 0.2), (30, 110, 0.18), (45, 160, 0.13))[:9 if r > 0.3 else 5]):  # pois
            a, b = math.radians(la), math.radians(lo)
            d = V((math.cos(a) * math.cos(b), math.cos(a) * math.sin(b), math.sin(a) * 0.86))
            o.disc(p("Trim"), m @ (d * r * 0.985), m.to_3x3() @ V((d.x, d.y, d.z * 1.3)), q * r, 0.05, 7)
        if door:
            g.panel(p("Lit", True), g.arch(0.11, 0.17, 5), o.T((x + lean * 0.2, y - r * 0.33, z + h * 0.16)))
            o.disc(p("Lit"), (x + lean * 0.55, y - r * 0.24, z + h * 0.62), (0, 1, 0), 0.055, 0.04, 8)

    mushroom(-0.12, 0.06, 0.5, 1.4, 0.74, 0.06, True)
    mushroom(-0.86, -0.04, 0.5, 0.78, 0.46, -0.16, True)
    mushroom(0.7, -0.02, 0.52, 1.0, 0.52, 0.18, True)
    mushroom(1.12, 0.16, 0.52, 0.42, 0.26, 0.1)
    mushroom(-0.42, -0.26, 0.4, 0.3, 0.2, -0.05)
    mushroom(0.3, -0.24, 0.42, 0.42, 0.22, 0.03)
    for i in range(9):  # spores
        o.ball(p("Lit"), (rng.uniform(-1.2, 1.2), rng.uniform(-0.6, 0.3), rng.uniform(1.0, 2.5)), rng.uniform(0.025, 0.045), segs=5, rings=3)


def truck(p):  # monster truck d'enfer qui écrase un vieux bus
    sect = [(-1.34, 0.34), (-1.0, 0.42), (-0.6, 0.3), (-0.1, 0.42), (0.4, 0.3), (0.86, 0.42), (1.34, 0.36)]  # bus écrasé
    o.loft(p("Cloth"), [[(x, -0.56, 0.05), (x, 0.56, 0.05), (x, 0.58, h * 0.7), (x, 0.46, h), (x, -0.46, h), (x, -0.58, h * 0.7)] for x, h in sect])
    for i in range(8):
        x = -1.1 + 0.31 * i
        o.slab(p("Dark"), [(-0.11, 0.0), (0.11, 0.02), (0.09, 0.1), (-0.12, 0.09)], 0.05, o.T((x, -0.585, 0.15 + 0.02 * (i % 2))) @ o.rot("Y", 6 * (-1) ** i))
    for x in (-1.0, 1.02):
        o.disc(p("Dark"), (x, -0.56, 0.1), (0, 1, 0), 0.13, 0.14, 10)
    o.box(p("Trim"), (0, -0.6, 0.06), (2.6, 0.06, 0.07))
    o.ball(p("Lit"), (1.36, -0.34, 0.2), 0.07, segs=7, rings=5)
    for x in (-0.8, 0.8):  # roues
        for y in (-0.58, 0.58):
            o.lathe(p("Dark"), [(-0.18, 0), (-0.2, 0.42), (-0.14, 0.5), (0.14, 0.5), (0.2, 0.42), (0.18, 0)], o.T((x, y, 0.88)) @ o.rot("X", 90), 12)
            for k in range(12):
                q = o.T((x, y, 0.88)) @ o.rot("Y", 30 * k)
                o.box(p("Dark"), (0, 0.08 * (-1) ** k, 0.5), (0.1, 0.2, 0.07), q)
            e = 1 if y > 0 else -1
            o.lathe(p("Trim"), [(0.14, 0), (0.14, 0.3), (0.21, 0.3), (0.17, 0.2), (0.24, 0.08), (0.24, 0)], o.T((x, y, 0.88)) @ o.rot("X", -90 * e), 10)
            for k in range(5):
                a = 2 * math.pi * k / 5
                o.ball(p("Lit"), (x + 0.2 * math.cos(a), y + e * 0.2, 0.88 + 0.2 * math.sin(a)), 0.035, segs=5, rings=3)
        o.rod(p("Trim"), (x, -0.5, 0.88), (x, 0.5, 0.88), 0.07, 0.07, 8)
        for y in (-0.34, 0.34):  # amortisseurs
            for i in range(4):
                o.disc(p("Lit" if i % 2 else "Trim"), (x * (0.98 - 0.05 * i), y * (1 - 0.05 * i), 0.98 + 0.09 * i), (0, 0, 1), 0.075, 0.05, 7)
    o.box(p("Dark"), (0, 0, 1.24), (2.2, 0.62, 0.12))
    for s in (-1, 1):
        g.beam(p("Trim"), (-0.8, s * 0.3, 0.92), (0.0, s * 0.2, 1.22), 0.06)
        g.beam(p("Trim"), (0.8, s * 0.3, 0.92), (0.0, s * 0.2, 1.22), 0.06)
    side = [(-1.24, 1.3), (1.2, 1.3), (1.26, 1.46), (1.22, 1.62), (0.52, 1.7), (0.24, 2.04), (-0.34, 2.06), (-0.5, 1.72), (-1.24, 1.72)]  # carrosserie
    o.slab(p("Main"), side, 0.9, o.I)
    o.box(p("Dark"), (-0.88, 0, 1.7), (0.62, 0.74, 0.08))  # benne
    for s in (-1, 1):
        o.slab(p("Lit"), [(0.42, 1.72), (0.2, 1.97), (-0.02, 1.98), (-0.02, 1.72)], 0.03, o.T((0, s * 0.45, 0)))
        o.slab(p("Lit"), [(-0.08, 1.72), (-0.08, 1.98), (-0.3, 1.99), (-0.42, 1.72)], 0.03, o.T((0, s * 0.45, 0)))
        flames = [(1.2, 1.34), (1.24, 1.48), (0.9, 1.6), (0.98, 1.5), (0.6, 1.58), (0.68, 1.46), (0.2, 1.54), (0.32, 1.44), (-0.2, 1.46), (0.0, 1.38), (-0.5, 1.36)]
        o.slab(p("Cloth"), flames, 0.02, o.T((0, s * 0.455, 0)))
        for x in (-0.8, 0.8):
            o.arcade(p("Dark"), 0.44, 0.52, 0.2, o.T((x, s * 0.46, 1.16)) @ o.rot("Y", -12), 9, 0.56)
        o.tine(p("Bone"), (1.1, s * 0.3, 1.62), (1.3, s * 0.42, 1.82), (1.26, s * 0.46, 2.14), r0=0.1, r1=0.006, segs=7)  # cornes
        o.disc(p("Lit"), (1.26, s * 0.3, 1.46), (1, 0, 0), 0.09, 0.06, 9)
        o.rod(p("Trim"), (-0.56, s * 0.36, 1.6), (-0.56, s * 0.36, 2.26), 0.055, 0.055, 7)  # cheminées
        g.flame(p, (-0.56, s * 0.36, 2.26), 0.36, 0.08)
    o.slab(p("Lit"), [(0.55, 1.72), (0.27, 2.02), (0.24, 2.02), (0.5, 1.72)], 0.76, o.T((0.01, 0, 0)))
    o.box(p("Dark"), (0.8, 0, 1.76), (0.46, 0.4, 0.2))  # moteur qui dépasse du capot
    for i in range(3):
        for s in (-1, 1):
            o.tine(p("Trim"), (0.66 + 0.15 * i, s * 0.18, 1.8), (0.64 + 0.15 * i, s * 0.3, 1.84), (0.58 + 0.15 * i, s * 0.36, 2.0), r0=0.04, r1=0.045, segs=6)
    o.box(p("Trim"), (0.8, 0, 1.92), (0.3, 0.26, 0.14))
    g.flame(p, (0.8, 0, 1.98), 0.3, 0.1)
    for i in range(5):
        o.box(p("Trim"), (1.27, -0.18 + 0.09 * i, 1.46), (0.03, 0.05, 0.18))
    for i in range(4):  # rampe de phares
        o.ball(p("Lit"), (0.0, -0.3 + 0.2 * i, 2.12), 0.065, segs=6, rings=4)
    o.box(p("Trim"), (-0.02, 0, 2.07), (0.06, 0.84, 0.05))


def mausolee(p):  # mausolée gothique, la porte entrouverte sur une lueur verte
    for i, (w, y0, z) in enumerate(((1.24, -1.1, 0.0), (1.12, -0.95, 0.1), (1.0, -0.8, 0.2))):
        o.box(p("Main"), (0, (y0 + 0.86) / 2, z + 0.05), (2 * w, 0.86 - y0, 0.1))
    o.box(p("Main"), (0, 0.16, 0.84), (1.5, 1.24, 1.1))
    o.box(p("Dark"), (0, 0.16, 0.36), (1.58, 1.32, 0.12))
    for s in (-1, 1):  # contreforts et fenêtres des côtés
        for y in (-0.3, 0.16, 0.62):
            o.box(p("Dark"), (s * 0.79, y, 0.78), (0.12, 0.12, 0.92))
            pinnacle(p, (s * 0.79, y, 1.24), 0.34, 0.08)
        for y in (-0.07, 0.39):
            g.panel(p("Lit", True), ogive(0.2, 0.52, 4), outward(s * 0.757, y, 0.56, 0 if s > 0 else 180))
    gable = [(-0.84, 1.36), (0.84, 1.36), (0.0, 2.2)]
    o.slab(p("Cloth"), gable, 1.36, o.T((0, 0.16, 0)))  # toit
    o.slab(p("Main"), [(-0.94, 1.32), (0.94, 1.32), (0.94, 1.42), (0.0, 2.36), (-0.94, 1.42)], 0.16, o.T((0, -0.5, 0)))
    o.slab(p("Dark"), [(-0.62, 1.46), (0.62, 1.46), (0, 2.1)], 0.03, o.T((0, -0.585, 0)))
    bat(p("Trim"), 0.36, 0.05, o.T((0, -0.6, 1.62)))
    for i in range(6):  # crochets du pignon
        for s in (-1, 1):
            t = (i + 0.5) / 6
            q = V((s * 0.94 * (1 - t), -0.5, 1.42 + 0.94 * t))
            o.tine(p("Trim"), q, q + V((s * 0.07, 0, 0.14)), r0=0.045, r1=0.006, segs=5)
    o.lathe(p("Trim"), [(0, 0), (0, 0.09), (0.12, 0.04), (0.2, 0.11), (0.28, 0.04), (0.46, 0)], o.T((0, -0.5, 2.3)), 7)
    for s in (-1, 1):  # colonnettes du porche
        for x in (0.44, 0.78):
            g.column(p, (s * x, -0.6, 0.3), 1.06, 0.075, 8)
        o.lathe(p("Dark"), [(0, 0), (0, 0.13), (0.06, 0.06), (0.24, 0.16), (0.3, 0.16), (0.3, 0)], o.T((s * 1.06, -0.86, 0.2)), 8)  # vasques
        g.flame(p, (s * 1.06, -0.86, 0.5), 0.42, 0.13)
    o.slab(p("Main"), [(-0.36, 0.3), (-0.36, 1.34), (0.36, 1.34), (0.36, 0.3)] + [(u, v + 0.3) for u, v in [ogive(0.56, 0.94, 4)[1]] + ogive(0.56, 0.94, 4)[2:] + [ogive(0.56, 0.94, 4)[0]]], 0.12, o.T((0, -0.5, 0)))
    g.panel(p("Lit", True), ogive(0.56, 0.94, 5), o.T((0, -0.462, 0.3)))
    half = [(0, 0), (0.28, 0), (0.28, 0.45), (0.2, 0.68), (0.0, 0.92)]
    for s, turn in ((-1, 0), (1, 42)):  # battants, celui de droite entrouvert
        m = o.T((s * 0.28, -0.5, 0.3)) @ o.rot("Z", -turn) @ o.T((-s * 0.28, 0, 0)) if turn else o.T((0, -0.5, 0.3))
        leaf = [(s * u, v) for u, v in half]
        o.slab(p("Cloth"), leaf[::s], 0.05, m)
        for z in (0.12, 0.34, 0.56):
            o.box(p("Trim"), (s * 0.13, -0.035, z), (0.2, 0.03, 0.035), m)
        o.band(p("Trim"), 0.045, 0.045, 0.02, m @ o.T((s * 0.05, -0.05, 0.42)) @ o.rot("X", 90), 8, 4)
    rng = random.Random(7)
    for s in (-1, 1):  # lierre et fleurs fanées
        pts = [V((s * (0.72 + rng.uniform(-0.06, 0.03)), -0.475, 0.32 + 0.14 * i)) for i in range(8)]
        o.tine(p("Cloth"), *pts, r0=0.025, r1=0.012, segs=3)
        for q in pts:
            o.slab(p("Cloth"), [(0, -0.07), (0.065, 0.0), (0, 0.075), (-0.065, 0)], 0.02, o.T(q + V((rng.uniform(-0.07, 0.07), -0.02, 0))) @ o.rot("Y", rng.uniform(-50, 50)))
    for i, (x, z) in enumerate(((-0.62, 0.36), (0.6, 0.36))):
        for k in range(3):
            o.tine(p("Lit"), (x, -0.8, 0.3), (x + 0.07 * (k - 1), -0.82, 0.44), r0=0.012, r1=0.012, segs=3)
            o.ball(p("Lit"), (x + 0.07 * (k - 1), -0.82, 0.46), 0.03, segs=5, rings=3)


def arbre(p):  # arbre maudit : tronc tordu, creux qui luit, lanternes, balançoire et corbeaux
    rng = random.Random(27)
    trunk = [(0.05, 0.05, 0.0), (0.0, 0.08, 0.3), (-0.12, 0.1, 0.72), (-0.02, 0.1, 1.12), (0.16, 0.08, 1.42)]
    tube(p("Main"), trunk, [0.52, 0.36, 0.28, 0.25, 0.22], 11)
    for i in range(11):  # racines
        a = 2 * math.pi * i / 11 + rng.uniform(-0.15, 0.15)
        d, t = V((math.cos(a), math.sin(a), 0)), V((-math.sin(a), math.cos(a), 0))
        L = rng.uniform(0.92, 1.2)
        o.tine(p("Main"), d * 0.24 + V((0, 0.05, 0.42)), d * 0.5 + V((0, 0, 0.24)), d * L * 0.78 + t * rng.uniform(-0.15, 0.15) + V((0, 0, 0.1)), d * L + t * rng.uniform(-0.2, 0.2) + V((0, 0, 0.0)), r0=0.16, r1=0.02, segs=6)
    g.panel(p("Lit", True), ogive(0.3, 0.48, 5), o.T((-0.03, -0.29, 0.24)) @ o.rot("X", -8))  # creux
    out = ogive(0.36, 0.54, 5)
    o.tine(p("Trim"), *[o.T((-0.03, -0.29, 0.22)) @ o.rot("X", -8) @ V((u, 0, v)) for u, v in out[1:] + out[:1]], r0=0.05, r1=0.05, segs=5)
    o.disc(p("Lit"), (-0.16, -0.15, 0.94), (0, 1, 0), 0.07, 0.06, 9)
    n.wire(p("Trim"), 0, 0.085, 0.04, 9, o.T((-0.16, -0.18, 0.94)) @ o.rot("X", 90))
    tips = []

    def branch(q, d, L, r, deep):
        d = d.normalized()
        side = V((d.z, 0, -d.x)) * rng.uniform(-0.5, 0.5)
        mid, end = q + (d + side * 0.5) * L * 0.5, q + d * L + V((0, 0, 0.1 * L))
        o.tine(p("Main"), q, mid, end, r0=r, r1=r * 0.5 if deep else 0.008, segs=6 if deep > 1 else 4)
        if deep:
            for turn in (-1, 1):
                a = math.radians(turn * rng.uniform(24, 46))
                e = V((d.x * math.cos(a) - d.z * math.sin(a), d.y + rng.uniform(-0.4, 0.4), d.x * math.sin(a) + d.z * math.cos(a) + 0.1))
                branch(end, e, L * rng.uniform(0.6, 0.75), r * 0.5, deep - 1)
        else:
            tips.append(end)

    top = V(trunk[-1])
    for q, d, L, r in ((top, (0.65, -0.1, 0.6), 0.52, 0.15), (top, (-0.25, 0.25, 1), 0.5, 0.15), (top, (0.35, 0.5, 0.8), 0.46, 0.11), (V((-0.04, 0.1, 1.1)), (-0.55, -0.25, 0.9), 0.5, 0.11)):
        branch(V(q), V(d), L, r, 2)
    o.tine(p("Main"), (0.1, 0.06, 1.16), (0.44, -0.02, 1.4), (0.8, -0.06, 1.44), (1.16, -0.06, 1.62), (1.34, -0.06, 1.86), r0=0.14, r1=0.012, segs=6)
    o.tine(p("Main"), (-0.08, 0.06, 1.0), (-0.46, 0.0, 1.3), (-0.84, -0.04, 1.32), (-1.2, -0.04, 1.54), r0=0.14, r1=0.012, segs=6)
    for x, y, z, L in ((-0.62, -0.03, 1.3, 0.34), (0.88, -0.06, 1.46, 0.3), (1.16, -0.06, 1.6, 0.66), (-1.02, -0.04, 1.42, 0.62)):  # lanternes
        g.chain(p("Trim"), (x, y, z), (x, y, z - L), 0.12)
        m = o.T((x, y, z - L - 0.26))
        o.lathe(p("Trim"), [(0, 0), (0, 0.09), (0.04, 0.09), (0.04, 0)], m, 6)
        o.lathe(p("Lit"), [(0.03, 0), (0.03, 0.075), (0.18, 0.085), (0.18, 0)], m, 6)
        o.lathe(p("Trim"), [(0.18, 0), (0.18, 0.12), (0.27, 0.03), (0.28, 0)], m, 6)
    for x in (0.4, 0.68):  # balançoire
        o.rod(p("Trim"), (x, -0.05, 1.4), (x, -0.12, 0.62), 0.014, 0.014, 4)
    o.box(p("Dark"), (0.54, -0.12, 0.6), (0.38, 0.14, 0.04))
    for q in tips[::2]:  # dernières feuilles
        for _ in range(3):
            c = q + V((rng.uniform(-0.12, 0.12), rng.uniform(-0.1, 0.1), rng.uniform(-0.1, 0.12)))
            o.slab(p("Cloth"), [(0, -0.09), (0.05, 0.0), (0, 0.09), (-0.05, 0)], 0.02, o.T(c) @ o.rot("Z", rng.uniform(0, 180)) @ o.rot("Y", rng.uniform(-60, 60)))
    for q, s in ((tips[3], 1), (tips[-2], -1), (V((-0.38, 0.0, 1.32)), -1)):  # corbeaux
        c = q + V((0, 0, 0.1))
        o.ball(p("Dark"), c, (0.13, 0.07, 0.08), turn=o.rot("Y", -s * 25), segs=8, rings=5)
        o.ball(p("Dark"), c + V((s * 0.12, 0, 0.09)), 0.055, segs=6, rings=4)
        o.tine(p("Trim"), c + V((s * 0.16, 0, 0.09)), c + V((s * 0.25, 0, 0.07)), r0=0.025, r1=0.004, segs=4)
        o.feather(p("Dark"), c - V((s * 0.08, 0, 0.02)), c - V((s * 0.28, 0, 0.1)), 0.08, 0.02, (0, 1, 0))


def carrousel(p):  # manège hanté : chevaux d'os sous un chapeau rayé
    k = 16
    o.lathe(p("Dark"), [(0, 0), (0, 1.14), (0.08, 1.18), (0.2, 1.18), (0.2, 0)], segs=k)
    n.wire(p("Trim"), 0.19, 1.18, 0.06, k)
    for i in range(k):
        q = o.rot("Z", 360 * (i + 0.5) / k)
        o.box(p("Lit" if i % 2 else "Cloth"), (1.165, 0, 0.1), (0.05, 0.2, 0.09), q)
    o.lathe(p("Main"), [(0.2, 0), (0.2, 0.34), (0.3, 0.26), (1.5, 0.24), (1.62, 0.36), (1.62, 0)], segs=8)
    for i in range(8):  # miroirs du pilier
        m = o.rot("Z", 45 * i + 22.5) @ o.T((0, -0.236, 0.4))
        g.panel(p("Lit" if i % 2 else "Cloth", True), ogive(0.13, 0.94, 3), m)
    rim = 1.24
    for i in range(k):  # toit rayé, lambrequin et ampoules
        a0, a1 = 2 * math.pi * i / k, 2 * math.pi * (i + 1) / k
        c = "Cloth" if i % 2 else "Main"
        prof = [(1.76, rim), (1.98, 0.9), (2.2, 0.44), (2.44, 0.08)]
        rows = [[(r * math.cos(a), r * math.sin(a), z) for a in (a0, a1)] for z, r in prof]
        o.loft(p(c), [[r0[0], r0[1], (r0[1][0] * 0.97, r0[1][1] * 0.97, r0[1][2] - 0.05), (r0[0][0] * 0.97, r0[0][1] * 0.97, r0[0][2] - 0.05)] for r0 in rows])
        m = o.rot("Z", math.degrees((a0 + a1) / 2) + 90) @ o.T((0, -rim * 0.985, 1.76))
        w = rim * math.sin(math.pi / k)
        o.slab(p("Main" if i % 2 else "Cloth"), [(-w, 0.03), (-w, -0.12), (0, -0.26), (w, -0.12), (w, 0.03)], 0.03, m)
        o.ball(p("Lit"), m @ V((0, -0.03, -0.06)), 0.035, segs=6, rings=4)
    n.wire(p("Trim"), 1.77, rim, 0.06, k)
    o.lathe(p("Trim"), [(2.4, 0), (2.4, 0.12), (2.5, 0.05), (2.6, 0.12), (2.7, 0.03), (2.94, 0)], segs=7)
    o.slab(p("Cloth"), [(0, 0), (0.34, 0.07), (0, 0.16)], 0.02, o.T((0.01, 0, 2.74)))
    for i in range(6):  # chevaux d'os
        a = 60 * i + 18
        up = 0.66 + 0.12 * (i % 2) + 0.05 * (i % 3)
        m = o.rot("Z", a) @ o.T((0.8, 0, up)) @ o.rot("Z", 90)
        o.rod(p("Trim"), m @ V((0, 0, 0.2 - up)), m @ V((0, 0, 1.78 - up)), 0.026, 0.026, 6)
        o.ball(p("Bone"), m @ V((0, 0, 0)), (0.24, 0.1, 0.115), turn=m.to_3x3().to_4x4(), segs=8, rings=6)
        o.tine(p("Bone"), m @ V((0.17, 0, 0.03)), m @ V((0.27, 0, 0.23)), r0=0.09, r1=0.055, segs=6)
        o.tine(p("Bone"), m @ V((0.24, 0, 0.26)), m @ V((0.43, 0, 0.15)), r0=0.075, r1=0.04, segs=6)
        for e in (-1, 1):
            o.tine(p("Bone"), m @ V((0.17, e * 0.06, -0.04)), m @ V((0.31, e * 0.06, -0.12)), m @ V((0.24, e * 0.06, -0.25)), r0=0.036, r1=0.022, segs=4)
            o.tine(p("Bone"), m @ V((-0.17, e * 0.06, -0.04)), m @ V((-0.23, e * 0.06, -0.16)), m @ V((-0.35, e * 0.06, -0.23)), r0=0.036, r1=0.022, segs=4)
        for e in range(3):
            o.tine(p("Lit"), m @ V((0.16 + 0.05 * e, 0, 0.13 + 0.08 * e)), m @ V((0.06 + 0.04 * e, 0, 0.21 + 0.09 * e)), r0=0.045, r1=0.004, segs=4)  # crinière de feu
        o.tine(p("Lit"), m @ V((-0.22, 0, 0.03)), m @ V((-0.36, 0, 0.09)), m @ V((-0.46, 0, 0.0)), r0=0.05, r1=0.004, segs=4)
        o.box(p("Cloth"), (0, 0, 0.09), (0.17, 0.2, 0.06), m)


def kraken(p):  # kraken des laves : des tentacules qui brisent une épave
    rng = random.Random(21)
    ring = [(1.16 + 0.1 * math.sin(3 * a) + rng.uniform(-0.04, 0.04), a) for a in (2 * math.pi * i / 22 for i in range(22))]
    o.loft(p("Lit"), [[(r * w * math.cos(a), 0.86 * r * w * math.sin(a), z) for r, a in ring] for z, w in ((0, 0.92), (0.07, 1.0), (0.14, 0.98), (0.16, 0.7))])
    for i in range(7):  # récifs
        a = 2 * math.pi * i / 7 + 0.5
        q = V((1.06 * math.cos(a), 0.9 * math.sin(a), 0))
        o.tine(p("Dark"), q, q * 1.03 + V((0.02, 0, 0.16)), q * 1.06 + V((0.05, 0, 0.3 + 0.1 * (i % 2))), r0=0.15, r1=0.02, segs=5)

    def arm(pts, r0, tilt=0.0):
        pts = [V(q) for q in pts]
        for _ in range(2):  # courbe adoucie
            pts = [pts[0]] + [q for a, b in zip(pts, pts[1:]) for q in (a * 0.75 + b * 0.25, a * 0.25 + b * 0.75)] + [pts[-1]]
        last = len(pts) - 1
        tube(p("Main"), pts, [r0 * (1 - 0.94 * (i / last) ** 1.2) for i in range(last + 1)], 7)
        for i in range(1, last - 1, 2 if r0 > 0.2 else 3):  # ventouses, du côté intérieur de la courbe
            t = (pts[i + 1] - pts[i - 1]).normalized()
            bend = (pts[i + 1] + pts[i - 1]) / 2 - pts[i]
            d = (bend.normalized() if bend.length > 0.004 else V((0, -1, 0))) + V((0, -0.8, 0))
            d = (d - t * d.dot(t)).normalized()
            r = r0 * (1 - 0.94 * (i / last) ** 1.2)
            o.disc(p("Trim"), pts[i] + d * r * 0.92, d, r * 0.55, r * 0.4, 6)

    arm([(-0.62, -0.1, 0.0), (-0.9, -0.12, 0.6), (-1.06, -0.1, 1.2), (-0.7, -0.1, 1.72), (-0.34, -0.1, 1.46), (-0.52, -0.1, 1.2)], 0.23)
    arm([(0.66, -0.06, 0.0), (1.0, -0.1, 0.5), (0.9, -0.12, 1.1), (1.12, -0.12, 1.64), (1.02, -0.12, 2.1), (0.72, -0.12, 2.06), (0.76, -0.12, 1.84)], 0.23)
    arm([(0.1, 0.5, 0.0), (0.2, 0.62, 0.8), (-0.12, 0.56, 1.5), (0.1, 0.4, 2.1), (0.5, 0.3, 2.4), (0.62, 0.3, 2.16)], 0.25)
    arm([(-0.3, -0.52, 0.0), (-0.44, -0.62, 0.36), (-0.2, -0.6, 0.64), (0.1, -0.42, 0.7), (0.3, -0.16, 0.8), (0.18, 0.16, 0.98), (-0.12, 0.12, 1.08)], 0.17)
    arm([(0.56, -0.5, 0.0), (0.72, -0.62, 0.3), (0.62, -0.62, 0.62), (0.4, -0.56, 0.62), (0.44, -0.56, 0.44)], 0.13)
    arm([(-0.86, 0.36, 0.0), (-1.14, 0.4, 0.5), (-1.3, 0.36, 0.96), (-1.12, 0.32, 1.2), (-1.0, 0.32, 1.02)], 0.17)
    m = o.T((0.05, 0.05, 0.42)) @ o.rot("Y", -34) @ o.rot("X", 10)  # épave, la proue en l'air
    hull = [(-0.62, 0.28, 0.0), (-0.2, 0.31, -0.02), (0.26, 0.26, 0.02), (0.6, 0.13, 0.12), (0.82, 0.02, 0.24)]
    o.loft(p("Wood"), [[m @ V((x, y * w, z)) for y, z in ((0, low - 0.24), (0.7, low - 0.14), (1, low + 0.16), (-1, low + 0.16), (-0.7, low - 0.14))] for x, w, low in hull])
    for x, w, low in hull[:-1]:
        o.tine(p("Bone"), m @ V((x + 0.05, -w * 1.02, low + 0.18)), m @ V((x + 0.05, -w * 0.76, low - 0.14)), r0=0.03, r1=0.03, segs=4)
    o.tine(p("Wood"), m @ V((0.7, 0, 0.36)), m @ V((1.16, 0, 0.62)), r0=0.05, r1=0.02, segs=5)
    o.rod(p("Wood"), m @ V((0.0, 0, 0.1)), m @ V((0.02, 0, 1.24)), 0.05, 0.03, 6)
    o.rod(p("Wood"), m @ V((0.01, -0.36, 0.98)), m @ V((0.01, 0.36, 0.98)), 0.03, 0.03, 5)
    o.cloth(p("Cloth"), 0.62, 0.52, 0.03, m @ o.T((0.05, 0, 0.97)) @ o.rot("Z", 90), 1.5, 0.05, 8, 0.2)
    for x, y, h in ((-0.3, -0.36, 0.3), (0.34, -0.72, 0.24), (0.9, 0.3, 0.3)):  # éclaboussures
        o.tine(p("Lit"), (x, y, 0.1), (x * 1.05, y * 1.08, h * 0.8), (x * 1.16, y * 1.1, h), r0=0.08, r1=0.006, segs=5)


def cimetiere(p):  # motte de cimetière arrachée : cercueils et os dans la terre, tombes et grille dessus
    rng = random.Random(31)
    top, w, d = 0.56, 1.24, 0.86
    k = 28
    square = []
    for i in range(k):
        a = 2 * math.pi * i / k
        c, s = math.cos(a), math.sin(a)
        q = 1 / (abs(c) ** 5 + abs(s) ** 5) ** 0.2
        square.append((w * q * c, d * q * s))
    o.loft(p("Dark"), [[(x * f * rng.uniform(0.98, 1.02), y * f * rng.uniform(0.98, 1.02), z) for x, y in square] for z, f in ((0, 0.8), (0.12, 0.9), (0.34, 0.96), (top - 0.08, 1.0), (top - 0.06, 0))])
    o.loft(p("Cloth"), [[(x * f, y * f, z + rng.uniform(0, 0.02)) for x, y in square] for z, f in ((top - 0.1, 1.0), (top - 0.06, 1.03), (top, 1.0), (top + 0.01, 0.0))])
    for i in range(20):  # touffes qui débordent
        x, y = square[(i * 7) % k]
        o.tine(p("Cloth"), (x, y, top - 0.02), (x * 1.04, y * 1.05, top - 0.16 - 0.05 * (i % 3)), r0=0.09, r1=0.01, segs=4)
    for x, z, t in ((-0.66, 0.26, 4), (0.74, 0.24, -7)):  # cercueils dans la tranche
        o.slab(p("Wood"), [(-0.34, -0.06), (0.22, -0.1), (0.36, -0.05), (0.36, 0.05), (0.22, 0.1), (-0.34, 0.06)], 0.2, o.T((x, -0.76, z)) @ o.rot("Y", t))
        o.box(p("Trim"), (0.06, -0.11, 0), (0.05, 0.02, 0.16), o.T((x, -0.76, z)) @ o.rot("Y", t))
    for x, z, t in ((-0.1, 0.2, 20), (0.22, 0.34, -30), (-1.02, 0.36, 60), (0.12, 0.1, 80)):  # os
        m = o.T((x, -0.82, z)) @ o.rot("Y", t)
        o.rod(p("Bone"), m @ V((0, 0, -0.1)), m @ V((0, 0, 0.1)), 0.022, 0.022, 5)
        for e in (-0.11, 0.11):
            for u in (-0.022, 0.022):
                o.ball(p("Bone"), m @ V((u, 0, e)), 0.033, segs=5, rings=3)
    shapes = [[(-0.12, 0), (0.12, 0), (0.12, 0.26), (0.085, 0.35), (0, 0.4), (-0.085, 0.35), (-0.12, 0.26)],
              [(-0.13, 0), (0.13, 0), (0.13, 0.3), (0.0, 0.42), (-0.13, 0.3)],
              [(-0.1, 0), (0.1, 0), (0.1, 0.36), (0.14, 0.38), (0.14, 0.44), (-0.14, 0.44), (-0.14, 0.38), (-0.1, 0.36)]]
    for i, (x, y, h, t) in enumerate(((-0.86, -0.36, 1.0, -6), (-0.5, -0.42, 0.8, 5), (0.84, -0.4, 0.95, 8), (-0.98, 0.1, 1.15, 4), (-0.56, 0.12, 1.2, -7), (0.6, 0.08, 1.1, 5), (0.98, 0.14, 1.25, -5), (-0.3, 0.46, 1.4, 3), (0.34, 0.46, 1.35, -4), (0.76, 0.52, 1.1, 6))):
        m = o.T((x, y, top)) @ o.rot("Y", t) @ Matrix.Scale(h, 4)
        o.slab(p("Main"), shapes[i % 3], 0.08, m)
        o.box(p("Trim"), (0, 0, 0.02), (0.34, 0.16, 0.06), m)
        o.box(p("Trim"), (0, -0.045, 0.22), (0.13, 0.015, 0.02), m)
        o.box(p("Trim"), (0, -0.045, 0.16), (0.09, 0.015, 0.02), m)
        if i % 3 == 1:
            bat(p("Trim"), 0.08, 0.02, m @ o.T((0, -0.045, 0.29)))
    o.lathe(p("Main"), [(0, 0), (0, 0.17), (0.12, 0.17), (0.14, 0.12), (0.2, 0.12), (0.78, 0.075), (0.88, 0)], o.T((0.02, 0.18, top)) @ o.rot("Z", 45), 4)  # obélisque
    hole = o.T((0.28, -0.4, top + 0.012))  # tombe ouverte, le cercueil qui remonte
    o.box(p("Dark"), (0, 0, 0.0), (0.46, 0.42, 0.03), hole)
    g.panel(p("Lit", True), [(-0.18, -0.16), (0.18, -0.16), (0.18, 0.16), (-0.18, 0.16)], hole @ o.T((0, 0, 0.018)) @ o.rot("X", -90))
    o.slab(p("Wood"), [(-0.09, -0.12), (0.09, -0.12), (0.15, 0.24), (0.09, 0.38), (-0.09, 0.38), (-0.15, 0.24)], 0.13, hole @ o.T((0.03, 0.06, 0.06)) @ o.rot("X", -18) @ o.rot("Y", 12))
    for x, y, h in ((0.18, -0.52, 0.3), (0.4, -0.5, 0.22)):
        o.tine(p("Lit"), hole @ V((x - 0.28, y + 0.4, 0)), hole @ V((x - 0.24, y + 0.4, h * 0.6)), hole @ V((x - 0.29, y + 0.4, h)), r0=0.05, r1=0.004, segs=5)
    o.lathe(p("Dark"), [(0, 0), (0, 0.2), (0.07, 0.15), (0.15, 0.05), (0.16, 0)], o.T((0.64, -0.62, top)) @ Matrix.Diagonal((1.2, 0.8, 1, 1)), 9)
    o.tine(p("Wood"), (0.66, -0.62, top + 0.1), (0.72, -0.6, top + 0.52), r0=0.02, r1=0.02, segs=5)  # pelle
    o.rod(p("Trim"), (0.67, -0.6, top + 0.52), (0.78, -0.6, top + 0.52), 0.018, 0.018, 4)
    back = [(x * 0.95, y * 0.93) for x, y in square if y > -0.62 or abs(x) > 1.1]  # grille
    for x, y in square:
        x, y = x * 0.95, y * 0.93
        if y < -0.5 and abs(x) < 1.1:
            continue
        o.tine(p("Trim"), (x, y, top), (x, y, top + 0.42), (x, y, top + 0.52), r0=0.02, r1=0.004, segs=4)
    order = sorted(back, key=lambda q: (math.atan2(q[1], q[0]) + math.pi / 2) % (2 * math.pi))
    for z in (0.12, 0.36):
        o.tine(p("Trim"), *[(x, y, top + z) for x, y in order], r0=0.016, r1=0.016, segs=3)
    for s in (-1, 1):  # portail du fond et ses lanternes
        o.box(p("Main"), (s * 0.3, 0.78, top + 0.42), (0.15, 0.15, 0.84))
        o.lathe(p("Trim"), [(0, 0), (0, 0.12), (0.05, 0.12), (0.1, 0.05), (0.1, 0)], o.T((s * 0.3, 0.78, top + 0.84)) @ o.rot("Z", 45), 4)
        o.ball(p("Lit"), (s * 0.3, 0.78, top + 1.02), 0.085, segs=8, rings=6)
        o.tine(p("Trim"), (s * 0.3, 0.78, top + 0.9), (s * 0.2, 0.78, top + 1.16), (0, 0.78, top + 1.3), r0=0.03, r1=0.03, segs=4)
    bat(p("Trim"), 0.24, 0.04, o.T((0, 0.76, top + 1.32)))
    for x, y, z in ((-0.7, -0.3, 0.86), (0.1, 0.2, 1.06), (0.9, 0.0, 0.96), (-0.2, -0.1, 0.6)):  # feux follets
        o.ball(p("Lit"), (x, y - 0.1, top + z), 0.045, segs=6, rings=4)
        o.tine(p("Lit"), (x, y - 0.1, top + z + 0.02), (x + 0.03, y - 0.1, top + z + 0.15), r0=0.038, r1=0.003, segs=5)


def foreuse(p):  # foreuse des abysses, sa vis chauffée à blanc
    m = o.T((0.5, 0, 0.98)) @ o.rot("Y", 90)  # tête de forage vers +X
    cone = [(0.0, 0.72), (0.28, 0.6), (0.56, 0.42), (0.8, 0.22), (1.0, 0.02)]
    o.lathe(p("Trim"), [(-0.02, 0)] + cone[:-1] + [(1.0, 0)], m, 16)
    for t in range(2):  # filets de la vis
        pts, out = [], []
        for i in range(25):
            z = 0.02 + 0.92 * i / 24
            a = 2 * math.pi * (2.2 * i / 24) + math.pi * t
            r = o.lerp(cone, z)
            pts.append((V((r * 0.96 * math.cos(a), r * 0.96 * math.sin(a), z)), V(((r + 0.07) * math.cos(a), (r + 0.07) * math.sin(a), z + 0.05))))
        for (a, b), (c, d) in zip(pts, pts[1:]):
            o.loft(p("Lit"), [[m @ a, m @ b, m @ (a + V((0, 0, 0.09)))], [m @ c, m @ d, m @ (c + V((0, 0, 0.09)))]])
    g.revolve(p("Dark"), [(-0.26, 0.6), (-0.26, 0.82), (0.0, 0.82), (0.0, 0.6)], m, 16)
    o.disc(p("Dark"), (0.36, 0, 0.98), (1, 0, 0), 0.7, 0.2, 16)
    for k in range(16):  # dents de la couronne
        q = m @ o.rot("Z", 22.5 * k)
        o.tine(p("Trim"), q @ V((0.78, 0, -0.04)), q @ V((0.88, 0, 0.14)), r0=0.075, r1=0.01, segs=4)
    hull = [(-1.3, 0.42, 0.5, 1.3), (-1.18, 0.5, 0.42, 1.5), (0.0, 0.52, 0.4, 1.56), (0.26, 0.5, 0.42, 1.5)]
    o.loft(p("Main"), [[(x, -w, lo), (x, w, lo), (x, w, hi - 0.2), (x, w - 0.18, hi), (x, -w + 0.18, hi), (x, -w, hi - 0.2)] for x, w, lo, hi in hull])
    for x in (-1.0, -0.5, 0.0):  # cerclages boulonnés
        o.loft(p("Trim"), [[(x + e, -0.55, 0.44), (x + e, 0.55, 0.44), (x + e, 0.55, 1.36), (x + e, 0.36, 1.6), (x + e, -0.36, 1.6), (x + e, -0.55, 1.36)] for e in (-0.045, 0.045)])
        for z in (0.66, 0.9, 1.14):
            o.ball(p("Dark"), (x, -0.56, z), 0.035, segs=5, rings=3)
    for i in range(7):  # bande de danger
        x = -0.92 + 0.13 * i
        o.slab(p("Dark"), [(x, 1.2), (x + 0.07, 1.2), (x + 0.16, 1.36), (x + 0.09, 1.36)], 0.02, o.T((0, -0.535, 0)))
    for x in (-0.76, -0.26):
        o.disc(p("Trim"), (x, -0.53, 0.94), (0, 1, 0), 0.17, 0.06, 12)
        o.disc(p("Lit"), (x, -0.56, 0.94), (0, 1, 0), 0.12, 0.05, 10)
    for s in (-1, 1):  # chenilles
        track = [(-1.2, 0.3), (-1.06, 0.08), (0.1, 0.08), (0.28, 0.3), (0.12, 0.52), (-1.04, 0.52)]
        o.slab(p("Dark"), track, 0.3, o.T((0, s * 0.62, 0)))
        for i in range(5):
            o.disc(p("Trim"), (-0.96 + 0.25 * i, s * 0.76, 0.3), (0, 1, 0), 0.13 if i in (0, 4) else 0.11, 0.08, 10)
        loop = track + track[:1]
        for (x0, z0), (x1, z1) in zip(loop, loop[1:]):
            L = math.hypot(x1 - x0, z1 - z0)
            for i in range(max(1, round(L / 0.16))):
                t = (i + 0.5) / max(1, round(L / 0.16))
                c = V((x0 + (x1 - x0) * t, s * 0.62, z0 + (z1 - z0) * t))
                o.box(p("Dark"), (0, 0, 0), (0.09, 0.36, 0.09), o.T(c) @ o.rot("Y", -math.degrees(math.atan2(z1 - z0, x1 - x0))))
    o.box(p("Main"), (-0.62, 0, 1.74), (0.66, 0.66, 0.36))  # cabine
    o.box(p("Dark"), (-0.62, 0, 1.95), (0.78, 0.78, 0.07))
    o.box(p("Lit"), (-0.6, -0.335, 1.76), (0.46, 0.02, 0.18))
    o.box(p("Lit"), (-0.285, 0, 1.76), (0.02, 0.46, 0.18))
    for x, h in ((-1.02, 0.66), (-1.18, 0.5)):  # échappements
        o.rod(p("Dark"), (x, -0.16, 1.4), (x, -0.16, 1.5 + h), 0.07, 0.085, 8)
        g.flame(p, (x, -0.16, 1.5 + h), 0.3, 0.08)
    for s in (-1, 1):
        o.tine(p("Trim"), (0.1, s * 0.4, 1.5), (0.24, s * 0.46, 1.72), (0.42, s * 0.46, 1.86), r0=0.03, r1=0.05, segs=5)
        o.disc(p("Lit"), (0.44, s * 0.46, 1.87), (1, 0, 0.3), 0.09, 0.07, 9)
    o.tine(p("Trim"), (-1.28, 0.2, 0.9), (-1.42, 0.2, 0.7), (-1.4, 0.0, 0.5), (-1.26, -0.2, 0.62), r0=0.05, r1=0.05, segs=6)


# --- Paliers 41 à 57 -------------------------------------------------------------------------------------------------
def cercle(p):  # cercle de pierres des sorcières : linteaux, runes, balais et un feu violet au milieu
    rng = random.Random(41)
    k = 20
    jag = [rng.uniform(0.95, 1.06) for _ in range(k)]
    o.loft(p("Dark"), [[(1.3 * w * jag[i] * math.cos(2 * math.pi * i / k), 1.12 * w * jag[i] * math.sin(2 * math.pi * i / k), z) for i in range(k)] for z, w in ((0, 0.86), (0.14, 0.98), (0.2, 1.0))])
    o.loft(p("Trim"), [[(1.3 * w * jag[i] * math.cos(2 * math.pi * i / k), 1.12 * w * jag[i] * math.sin(2 * math.pi * i / k), z) for i in range(k)] for z, w in ((0.17, 1.0), (0.24, 1.01), (0.27, 0.94), (0.28, 0))])
    for r in (0.72, 0.46):  # cercle tracé au sol
        n.wire(p("Lit"), 0.285, r, 0.045, 28, Matrix.Diagonal((1, 0.86, 1, 1)))
    for i in range(6):
        a = math.radians(60 * i + 30)
        o.feather(p("Lit"), (0.46 * math.cos(a), 0.4 * math.sin(a), 0.285), (0.72 * math.cos(a), 0.62 * math.sin(a), 0.285), 0.045, 0.02, (-math.sin(a), math.cos(a), 0))
    tops = {}
    for i, (deg, h) in enumerate(((196, 1.0), (163, 1.12), (130, 1.3), (106, 1.34), (74, 1.34), (50, 1.3), (17, 1.12), (344, 1.0))):  # pierres levées
        a = math.radians(deg)
        m = o.T((1.02 * math.cos(a), 0.88 * math.sin(a), 0.24)) @ o.rot("Z", deg + 90) @ o.rot("Y", rng.uniform(-3, 3))
        rings = []
        for z, w in ((-0.05, 1.08), (0.3, 1.0), (0.7, 0.9), (1.0, 0.84)):
            rings.append([(x * w * rng.uniform(0.9, 1.08), y * w * rng.uniform(0.88, 1.08), z * h) for x, y in ((-0.17, -0.1), (0, -0.13), (0.17, -0.1), (0.19, 0.06), (0, 0.13), (-0.18, 0.07))])
        o.loft(p("Main"), rings, m)
        tops[deg] = (m, h)
        q = m @ o.T((0, -0.135, h * 0.62)) @ o.rot("X", 4)  # rune, une par pierre
        for (u0, v0), (u1, v1) in ([((0, -0.16), (0, 0.16)), ((0, 0.14), (0.08, 0.05)), ((0, 0.02), (-0.08, -0.07))], [((-0.07, -0.15), (-0.07, 0.15)), ((-0.07, 0.15), (0.07, 0.03)), ((0.07, 0.03), (-0.07, -0.05))], [((-0.08, 0.14), (0.08, -0.14)), ((0.08, 0.14), (-0.08, -0.14))])[i % 3]:
            o.feather(p("Lit"), q @ V((u0, 0, v0)), q @ V((u1, 0, v1)), 0.035, 0.03, m.to_3x3() @ V((1, 0, 0.3)))
    for a, b in ((130, 106), (74, 50), (196, 163), (17, 344)):  # linteaux moussus
        (ma, ha), (mb, hb) = tops[a], tops[b]
        p0, p1 = ma @ V((0, 0, ha + 0.06)), mb @ V((0, 0, hb + 0.06))
        e = (p1 - p0).normalized() * 0.2
        o.feather(p("Main"), p0 - e, p1 + e, 0.2, 0.3, (0, 0, 1))
        o.feather(p("Trim"), p0 - e * 0.9 + V((0, 0, 0.11)), p1 + e * 0.5 + V((0, 0, 0.11)), 0.05, 0.26, (0, 0, 1))
        for t in (0.2, 0.55, 0.8):
            q = p0.lerp(p1, t) - (V((p0.x, p0.y, 0)).normalized() * 0.15)
            o.tine(p("Trim"), q + V((0, 0, 0.12)), q + V((0, 0, -0.1 - 0.12 * t)), r0=0.055, r1=0.006, segs=4)
    o.loft(p("Main"), [[(x * w, y * w * 0.62, z) for x, y in ((-1, -1), (0, -1.15), (1, -1), (1.1, 0), (1, 1), (0, 1.1), (-1, 1), (-1.1, 0))] for z, w in ((0.24, 0.26), (0.46, 0.22), (0.47, 0.36), (0.57, 0.34))])  # autel
    tube(p("Lit"), [(0, 0, 0.56), (0, 0, 0.66), (0.03, 0, 0.92), (0.1, 0, 1.18), (0.02, 0, 1.46)], [0.12, 0.22, 0.17, 0.09, 0.006], 9)
    for a, h in ((200, 0.42), (330, 0.5), (80, 0.46), (265, 0.3)):
        d = V((math.cos(math.radians(a)), math.sin(math.radians(a)), 0))
        o.tine(p("Lit"), d * 0.13 + V((0, 0, 0.6)), d * 0.27 + V((0, 0, 0.6 + h * 0.6)), d * 0.2 + V((0, 0, 0.6 + h)), r0=0.09, r1=0.005, segs=5)
    for x, y, lean, turn in ((-0.72, -0.46, 24, -20), (0.8, -0.4, -20, 16), (0.62, 0.36, 14, 60)):  # balais plantés
        m = o.T((x, y, 0.28)) @ o.rot("Z", turn) @ o.rot("Y", lean)
        o.rod(p("Wood"), m @ V((0, 0, 0)), m @ V((0, 0, 0.62)), 0.022, 0.02, 5)
        o.lathe(p("Wood"), [(0.58, 0), (0.58, 0.05), (0.66, 0.1), (0.92, 0.13), (0.88, 0)], m, 8)
        n.wire(p("Cloth"), 0.62, 0.075, 0.035, 8, m)
    for deg, z in ((106, 1.34), (344, 1.0)):  # chapeaux pointus oubliés sur les pierres
        m = tops[deg][0] @ o.T((0.02, 0, z + (0.19 if deg != 344 else 0.19)))
        o.lathe(p("Cloth"), [(0, 0), (0, 0.24), (0.03, 0.24), (0.05, 0.13), (0.2, 0.07), (0.2, 0)], m, 12)
        o.tine(p("Cloth"), m @ V((0, 0, 0.18)), m @ V((0.02, 0, 0.32)), m @ V((0.12, 0, 0.42)), r0=0.075, r1=0.006, segs=7)
        n.wire(p("Lit"), 0.06, 0.125, 0.03, 10, m)
    for i in range(9):  # bougies
        a = math.radians(40 * i + 12)
        candle(p, (0.6 * math.cos(a), 0.52 * math.sin(a), 0.27), 0.1 + 0.05 * (i % 3), 0.03)


def phare(p):  # phare des naufragés sur son récif, un ponton de bois devant, des vagues de lave autour
    rng = random.Random(42)
    k = 20
    ring = [(1.16 + 0.08 * math.sin(5 * a), a) for a in (2 * math.pi * i / k for i in range(k))]
    o.loft(p("Lit"), [[(r * w * math.cos(a), 0.88 * r * w * math.sin(a), z + (0.04 * math.sin(4 * a) if z > 0.05 else 0)) for r, a in ring] for z, w in ((0, 0.92), (0.08, 1.0), (0.15, 0.95), (0.16, 0.5))])
    o.loft(p("Dark"), slope(p, [(0.02, 0.86), (0.2, 0.84), (0.3, 0.72), (0.44, 0.66), (0.5, 0.52)], 13, rng, 0.86, 0.12))
    for i in range(8):  # crêtes de vagues et pics
        a = math.radians(45 * i + 10)
        d, t = V((math.cos(a), 0.88 * math.sin(a), 0)), V((-math.sin(a), math.cos(a), 0))
        o.tine(p("Lit"), d * 1.02 + V((0, 0, 0.1)), d * 0.98 + t * 0.1 + V((0, 0, 0.3)), d * 0.86 + t * 0.2 + V((0, 0, 0.36)), r0=0.11, r1=0.01, segs=5)
        o.tine(p("Dark"), d * 0.8 + t * 0.16, d * 0.84 + t * 0.18 + V((0, 0, 0.42 + 0.1 * (i % 3))), r0=0.14, r1=0.015, segs=5)
    m = o.T((-0.12, 0.08, 0.46))
    prof = [(0, 0.38), (0.26, 0.335), (0.52, 0.3), (0.78, 0.27), (1.04, 0.245), (1.3, 0.225), (1.56, 0.21)]
    for i, ((z0, r0), (z1, r1)) in enumerate(zip(prof, prof[1:])):  # bandes rouges et blanches
        o.lathe(p("Trim" if i % 2 else "Main"), [(z0, 0), (z0, r0), (z1, r1), (z1, 0)], m, 16)
    for z, a in ((0.6, 262), (1.1, 250), (0.86, 330), (1.36, 285)):
        r = o.lerp(prof, z) * 0.985
        g.panel(p("Lit", True), g.arch(0.085, 0.16, 5), m @ outward(r * math.cos(math.radians(a)), r * math.sin(math.radians(a)), z, a) @ o.T((0, -0.01, 0)))
    g.panel(p("Dark", True), g.arch(0.2, 0.3, 6), m @ o.T((0, -0.375, 0.0)) @ o.rot("X", -9))
    o.lathe(p("Dark"), [(1.54, 0), (1.54, 0.23), (1.62, 0.36), (1.68, 0.36), (1.68, 0)], m, 16)  # galerie
    for i in range(12):
        a = 2 * math.pi * i / 12
        o.rod(p("Trim"), m @ V((0.34 * math.cos(a), 0.34 * math.sin(a), 1.68)), m @ V((0.34 * math.cos(a), 0.34 * math.sin(a), 1.84)), 0.012, 0.012, 4)
    n.wire(p("Trim"), 1.84, 0.34, 0.03, 16, m)
    o.lathe(p("Lit"), [(1.68, 0), (1.68, 0.17), (2.0, 0.17), (2.0, 0)], m, 10)
    for i in range(6):
        a = 2 * math.pi * i / 6 + 0.26
        o.rod(p("Dark"), m @ V((0.175 * math.cos(a), 0.175 * math.sin(a), 1.68)), m @ V((0.175 * math.cos(a), 0.175 * math.sin(a), 2.0)), 0.018, 0.018, 4)
    o.lathe(p("Cloth"), [(1.99, 0), (1.99, 0.25), (2.06, 0.2), (2.2, 0.08), (2.28, 0)], m, 12)
    o.tine(p("Trim"), m @ V((0, 0, 2.24)), m @ V((0, 0, 2.5)), r0=0.03, r1=0.004, segs=5)
    bat(p("Trim"), 0.13, 0.02, m @ o.T((0, 0, 2.46)))
    for a, w in ((198, 1), (12, 1)):  # faisceaux
        d = V((math.cos(math.radians(a)), math.sin(math.radians(a)), 0))
        t = V((-d.y, d.x, 0))
        o.loft(p("Lit"), [[m @ (d * L + t * q + V((0, 0, 1.84 + z * h))) for q, z in ((-0.02, -1), (0.02, -1), (0.02, 1), (-0.02, 1))] for L, h in ((0.17, 0.04), (0.92, 0.17))])
    c = o.T((0.52, -0.04, 0.42)) @ o.rot("Z", -12)  # maison du gardien
    o.box(p("Main"), (0, 0, 0.16), (0.5, 0.36, 0.34), c)
    o.slab(p("Cloth"), [(-0.24, 0.32), (0.24, 0.32), (0, 0.56)], 0.58, c @ o.rot("Z", 90))
    o.box(p("Dark"), (0.14, 0.06, 0.54), (0.09, 0.09, 0.24), c)
    for x in (-0.13, 0.13):
        g.panel(p("Lit", True), g.arch(0.1, 0.14, 4), c @ o.T((x, -0.186, 0.11)))
    for i in range(9):  # ponton
        o.box(p("Wood"), (-0.12 + 0.012 * (i % 2), -0.62 - 0.075 * i, 0.3), (0.46, 0.065, 0.035), o.rot("Z", 0))
    for y in (-0.72, -0.96, -1.2):
        for s in (-1, 1):
            o.rod(p("Wood"), (-0.12 + s * 0.2, y, 0.02), (-0.12 + s * 0.2, y, 0.38), 0.035, 0.03, 5)
    o.box(p("Wood"), (-0.12, -1.2, 0.05), (0.62, 0.07, 0.07))
    for i in range(4):  # marches
        o.box(p("Dark"), (-0.12, -0.36 - 0.07 * i, 0.44 - 0.045 * i), (0.34, 0.1, 0.06))
    w = o.T((0.84, -0.56, 0.24)) @ o.rot("Z", 30) @ o.rot("Y", -36)  # épave
    hull = [(-0.3, 0.12), (0.0, 0.15), (0.26, 0.1), (0.42, 0.01)]
    o.loft(p("Wood"), [[w @ V((x, y * q, z)) for y, z in ((0, -0.12), (1, 0.08), (-1, 0.08))] for x, q in hull])
    o.rod(p("Wood"), w @ V((0, 0, 0)), w @ V((0, 0, 0.5)), 0.022, 0.012, 5)
    o.cloth(p("Main"), 0.24, 0.24, 0.02, w @ o.T((0, 0, 0.44)) @ o.rot("Z", 90), 1, 0.03, 5, 0.1)


def chapiteau(p):  # chapiteau maudit à trois mâts, guirlandes et entrée de cirque
    o.lathe(p("Dark"), [(0, 0), (0, 1.36), (0.1, 1.4), (0.16, 1.4), (0.16, 0)], Matrix.Diagonal((1, 0.76, 1, 1)), 24)
    n.wire(p("Trim"), 0.15, 1.4, 0.05, 24, Matrix.Diagonal((1, 0.76, 1, 1)))
    k, ax, ay = 28, 1.18, 0.86

    def edge(i, f=1.0):
        a = 2 * math.pi * i / k
        c, s = math.cos(a), math.sin(a)
        q = 1 / (abs(c) ** 3 + abs(s) ** 3) ** (1 / 3)
        return ax * q * c * f, ay * q * s * f

    peaks = [(-0.66, 1.72), (0.0, 2.2), (0.66, 1.72)]

    def roof(x, y, t):  # du bord (t = 0) au mât le plus proche (t = 1)
        px, pz = min(peaks, key=lambda q: abs(q[0] - x * 0.9))
        sag = t ** 1.7
        return (x + (px - x) * t, y * (1 - t), 0.94 + (pz - 0.94) * sag)

    for i in range(k):
        (x0, y0), (x1, y1) = edge(i), edge(i + 1)
        c = "Cloth" if i % 2 else "Main"
        inner = 0.94
        o.loft(p(c), [[(x0, y0, z), (x1, y1, z), (x1 * inner, y1 * inner, z), (x0 * inner, y0 * inner, z)] for z in (0.14, 0.96)])
        o.loft(p(c), [[roof(x0 * 1.06, y0 * 1.06, t), roof(x1 * 1.06, y1 * 1.06, t), *(tuple(V(roof(x, y, t)) - V((0, 0, 0.05))) for x, y in ((x1, y1), (x0, y0)))] for t in (0.0, 0.3, 0.6, 0.94)])
        mid = V(((x0 + x1) / 2, (y0 + y1) / 2, 0)) * 1.065
        w = V((x1 - x0, y1 - y0, 0)).length / 2 * 1.04
        m = o.T(mid + V((0, 0, 0.94))) @ o.rot("Z", math.degrees(math.atan2(y1 - y0, x1 - x0)))
        o.slab(p("Trim"), [(-w, 0.02), (-w, -0.08), (0, -0.2), (w, -0.08), (w, 0.02)], 0.025, m)
        if i % 2:
            o.ball(p("Lit"), m @ V((0, -0.03, -0.22)), 0.032, segs=5, rings=3)
    for x, z in peaks:
        o.rod(p("Trim"), (x, 0, z - 0.1), (x, 0, z + 0.36), 0.035, 0.025, 6)
        o.lathe(p("Trim"), [(z - 0.08, 0), (z - 0.08, 0.11), (z + 0.04, 0.05), (z + 0.04, 0)], o.T((x, 0, 0)), 8)
        o.slab(p("Cloth" if x else "Main"), [(0, 0), (0.3, 0.07), (0, 0.15)], 0.02, o.T((x, 0, z + 0.2)))
    for (x0, z0), (x1, z1) in zip(peaks, peaks[1:]):  # guirlandes entre les mâts
        pts = [V((x0 + (x1 - x0) * t, 0, z0 + 0.28 + (z1 - z0) * t - 0.34 * math.sin(math.pi * t))) for t in (i / 7 for i in range(8))]
        o.tine(p("Trim"), *pts, r0=0.01, r1=0.01, segs=3)
        for q in pts[1:-1]:
            o.ball(p("Lit"), q - V((0, 0, 0.04)), 0.035, segs=5, rings=3)
    d = o.T((0, -0.94, 0.14))  # porche d'entrée
    for s in (-1, 1):
        o.box(p("Trim"), (s * 0.42, 0, 0.44), (0.12, 0.16, 0.88), d)
        o.ball(p("Lit"), d @ V((s * 0.42, 0, 0.96)), 0.085, segs=8, rings=6)
        curtain = [(s * 0.02, 0.78), (s * 0.36, 0.78), (s * 0.36, 0.0), (s * 0.28, 0.0), (s * 0.22, 0.4)]
        o.slab(p("Cloth"), curtain[::-s], 0.06, d @ o.T((0, 0.02, 0)))
        o.box(p("Trim"), (s * 0.27, -0.03, 0.38), (0.14, 0.03, 0.05), d)
    g.panel(p("Lit", True), [(-0.36, 0), (0.36, 0), (0.36, 0.8), (-0.36, 0.8)], d @ o.T((0, 0.05, 0)))
    sign = [(-0.56, 0.0), (0.56, 0.0), (0.6, 0.2), (0.3, 0.3), (0.0, 0.46), (-0.3, 0.3), (-0.6, 0.2)]
    o.slab(p("Dark"), sign, 0.12, d @ o.T((0, -0.02, 0.82)))
    bat(p("Lit"), 0.36, 0.04, d @ o.T((0, -0.1, 1.0)))
    for u, v in sign:
        o.ball(p("Lit"), d @ V((u * 0.94, -0.09, 0.84 + v * 0.9)), 0.03, segs=5, rings=3)
    for i in range(3):
        o.box(p("Main" if i % 2 else "Cloth"), (0, -0.12 - 0.1 * i, -0.02 - 0.045 * i), (0.8 + 0.08 * i, 0.12, 0.06), d)
    for x, y in ((-1.0, -0.86), (1.02, -0.86)):  # ballons et caisse
        for i, (u, h) in enumerate(((-0.1, 0.62), (0.05, 0.76), (0.16, 0.58))):
            o.tine(p("Trim"), (x, y, 0.2), (x + u, y, h), r0=0.008, r1=0.008, segs=3)
            o.ball(p(("Lit", "Cloth", "Main")[i]), (x + u, y, h + 0.1), (0.09, 0.09, 0.11), segs=8, rings=6)
        o.box(p("Trim"), (x, y, 0.16), (0.2, 0.16, 0.12))


def bateau(p):  # vaisseau fantôme porté par une brume, voiles en lambeaux
    hull = [(-1.36, 0.27, 0.6, 1.3), (-1.18, 0.33, 0.36, 1.26), (-0.7, 0.36, 0.24, 0.98), (-0.1, 0.38, 0.2, 0.82), (0.5, 0.36, 0.22, 0.84), (0.94, 0.26, 0.32, 0.96), (1.24, 0.1, 0.52, 1.08), (1.36, 0.02, 0.76, 1.12)]
    o.loft(p("Main"), [[(x, y * w, lo + (hi - lo) * z) for y, z in ((0, 0), (0.62, 0.1), (0.98, 0.42), (1.0, 0.72), (0.92, 1.0), (0.82, 1.0), (0.8, 0.84), (-0.8, 0.84), (-0.82, 1.0), (-0.92, 1.0), (-1.0, 0.72), (-0.98, 0.42), (-0.62, 0.1))] for x, w, lo, hi in hull])
    for s in (-1, 1):
        for f, r in ((0.72, 0.032), (0.42, 0.026), (1.0, 0.03)):
            o.tine(p("Trim" if f != 0.42 else "Wood"), *[(x, s * w * (1.02 if f < 1 else 0.88), lo + (hi - lo) * f) for x, w, lo, hi in hull], r0=r, r1=r, segs=4)
        for i in range(6):  # sabords et canons
            x = -0.78 + 0.27 * i
            w = o.lerp([(a, b) for a, b, _, _ in hull], x)
            z = o.lerp([(a, c + (e - c) * 0.57) for a, _, c, e in hull], x)
            o.box(p("Lit"), (x, s * w * 0.995, z), (0.12, 0.03, 0.1))
            o.rod(p("Dark"), (x, s * w * 0.9, z), (x, s * (w + 0.12), z + 0.01), 0.035, 0.04, 6)
    o.box(p("Main"), (-1.06, 0, 1.24), (0.5, 0.56, 0.24))  # château arrière
    o.box(p("Trim"), (-1.06, 0, 1.38), (0.58, 0.64, 0.05))
    for s in (-1, 1):
        for x in (-1.2, -1.06, -0.92):
            g.panel(p("Lit", True), g.arch(0.09, 0.14, 4), outward(x, s * 0.285, 1.18, 90 * s))
        o.tine(p("Trim"), (-1.32, s * 0.26, 1.4), (-1.4, s * 0.28, 1.56), r0=0.03, r1=0.02, segs=4)
        o.ball(p("Lit"), (-1.41, s * 0.28, 1.64), (0.065, 0.065, 0.085), segs=7, rings=5)
    for y in (-0.16, 0, 0.16):
        g.panel(p("Lit", True), g.arch(0.12, 0.22, 4), outward(-1.375, y, 0.94, 180))
    o.tine(p("Wood"), (1.2, 0, 1.0), (1.62, 0, 1.28), (1.84, 0, 1.38), r0=0.05, r1=0.02, segs=6)  # beaupré
    o.tine(p("Trim"), (1.3, 0, 0.92), (1.5, 0, 0.98), (1.58, 0, 1.14), (1.5, 0, 1.2), r0=0.07, r1=0.02, segs=5)
    rng = random.Random(44)
    for x, h, sails in ((-0.72, 2.3, ((2.12, 0.62, 0.42), (1.62, 0.84, 0.46))), (0.04, 2.7, ((2.52, 0.6, 0.4), (2.06, 0.86, 0.5), (1.48, 1.06, 0.5))), (0.72, 2.3, ((2.12, 0.62, 0.42), (1.64, 0.84, 0.5)))):
        o.rod(p("Wood"), (x, 0, 0.7), (x, 0, h), 0.045, 0.025, 7)
        o.lathe(p("Wood"), [(0, 0), (0, 0.06), (0.08, 0.1), (0.08, 0)], o.T((x, 0, h - 0.3)), 7)
        o.slab(p("Dark"), [(0, 0), (-0.26, 0.05), (-0.2, 0.09), (-0.28, 0.14), (0, 0.15)][::-1], 0.02, o.T((x, 0, h - 0.13)))
        for z, w, d in sails:  # voiles gonflées, bas déchiqueté
            yaw = o.T((x, 0, 0)) @ o.rot("Z", -36)
            o.rod(p("Wood"), yaw @ V((-w / 2 - 0.05, 0, z)), yaw @ V((w / 2 + 0.05, 0, z)), 0.024, 0.024, 5)
            cols = 8
            rows = []
            for v in (0, 0.5, 1):
                rows.append([(u * w * (1 + 0.08 * v), -0.05 - 0.2 * math.sin(math.pi * (0.15 + 0.6 * v)) * (1 - (2 * u) ** 2 * 0.6), z - d * v + (rng.uniform(-0.02, 0.17) if v == 1 else 0)) for u in (c / cols - 0.5 for c in range(cols + 1))])
            for a, b in zip(rows, rows[1:]):
                for c in range(cols):
                    if v == 1 and rng.random() < 0.08:
                        continue
                    q = [V(a[c]), V(b[c]), V(b[c + 1]), V(a[c + 1])]
                    o.loft(p("Cloth"), [q, [e + V((0, 0.018, 0)) for e in q]], yaw)
    for (x0, z0), (x1, z1) in (((0.72, 2.2), (1.8, 1.36)), ((0.04, 2.6), (0.72, 2.24)), ((-0.72, 2.2), (0.04, 2.56)), ((-0.72, 2.2), (-1.34, 1.4))):  # haubans
        o.rod(p("Trim"), (x0, 0, z0), (x1, 0, z1), 0.01, 0.01, 3)
    for x, h in ((-0.72, 1.9), (0.04, 2.2), (0.72, 1.9)):
        for s in (-1, 1):
            for e in (-0.12, 0.12):
                o.rod(p("Trim"), (x, 0, h), (x + e, s * 0.33, 0.84), 0.009, 0.009, 3)
    k = 26  # brume qui la porte
    ring = [(1.0 + 0.09 * math.sin(6 * a), a) for a in (2 * math.pi * i / k for i in range(k))]
    o.loft(p("Lit"), [[(1.5 * r * w * math.cos(a), 0.62 * r * w * math.sin(a), z + (0.05 * math.sin(5 * a) if z > 0.1 else 0)) for r, a in ring] for z, w in ((0, 0.86), (0.12, 1.0), (0.24, 0.92), (0.3, 0.6))])
    for x, y, s in ((-1.4, -0.3, -1), (1.34, -0.3, 1), (-0.5, -0.56, -1), (0.72, -0.54, 1), (1.1, 0.4, 1), (-1.0, 0.44, -1)):
        o.tine(p("Lit"), (x, y, 0.12), (x + s * 0.18, y * 1.08, 0.3), (x + s * 0.12, y * 1.1, 0.48), (x - s * 0.02, y * 1.06, 0.46), r0=0.14, r1=0.012, segs=6)


def ver(p):  # ver des laves : une boucle qui sort du sol, la gueule ronde pleine de crocs
    rng = random.Random(45)
    k = 22
    jag = [rng.uniform(0.94, 1.08) for _ in range(k)]
    o.loft(p("Cloth"), [[(1.34 * w * jag[i] * math.cos(2 * math.pi * i / k), 1.0 * w * jag[i] * math.sin(2 * math.pi * i / k), z) for i in range(k)] for z, w in ((0, 0.94), (0.08, 1.0), (0.2, 0.86), (0.3, 0.56), (0.32, 0))])
    for c, r in (((-0.62, 0.1), 0.5), ((0.62, 0.26), 0.46), ((0.98, -0.3), 0.26)):  # trous de lave
        o.lathe(p("Lit"), [(0.18, 0), (0.18, r * 1.02), (0.33, r * 0.96), (0.34, 0)], o.T((c[0], c[1], 0)), 14)
        for i in range(9):
            a = 2 * math.pi * i / 9 + rng.uniform(-0.15, 0.15)
            d = V((math.cos(a), math.sin(a), 0))
            o.tine(p("Dark"), V((*c, 0.1)) + d * r * 0.98, V((*c, 0.3 + rng.uniform(0.05, 0.2))) + d * r * 1.12, r0=0.13, r1=0.02, segs=5)
    path = [V(q) for q in ((0.66, 0.3, 0.1), (0.84, 0.36, 0.7), (0.72, 0.36, 1.3), (0.28, 0.32, 1.62), (-0.2, 0.26, 1.46), (-0.5, 0.2, 1.06))]
    body2 = [V(q) for q in ((-0.62, 0.12, 0.1), (-0.94, 0.2, 0.7), (-0.94, 0.16, 1.3), (-0.62, -0.02, 1.76), (-0.2, -0.26, 1.98), (0.08, -0.46, 1.9))]
    for pts, r0, r1 in ((path[:4] + [V((-0.1, 0.34, 1.3)), V((-0.2, 0.4, 0.7)), V((-0.16, 0.42, 0.2))], 0.27, 0.2), (body2, 0.34, 0.31)):
        for _ in range(2):
            pts = [pts[0]] + [q for a, b in zip(pts, pts[1:]) for q in (a * 0.75 + b * 0.25, a * 0.25 + b * 0.75)] + [pts[-1]]
        last = len(pts) - 1
        radii = [(r0 + (r1 - r0) * i / last) * (1.07 if i % 2 else 0.93) for i in range(last + 1)]
        tube(p("Main"), pts, radii, 10)
        for i in range(1, last, 2):  # plaques et épines du dos
            t = (pts[i + 1] - pts[i - 1]).normalized()
            up = V((0, 0.3, 0)) + (pts[i] - (pts[0] + pts[-1]) / 2)
            up = (up - t * up.dot(t)).normalized()
            o.tine(p("Trim"), pts[i] + up * radii[i] * 0.85, pts[i] + up * (radii[i] + 0.2) - t * 0.06, r0=0.1, r1=0.006, segs=5)
            side = t.cross(up)
            for e in (-1, 1) if r0 > 0.3 else ():
                o.tine(p("Trim"), pts[i] + side * e * radii[i] * 0.9, pts[i] + side * e * (radii[i] + 0.1) - t * 0.06, r0=0.06, r1=0.006, segs=4)
        if r0 > 0.3:
            end, axis = pts[-1], (pts[-1] - pts[-2]).normalized()
    m = o.T(end) @ (axis + V((0.1, -0.9, 0.1))).to_track_quat("Z", "Y").to_matrix().to_4x4()  # la gueule, vers la caméra
    o.lathe(p("Main"), [(-0.12, 0), (-0.12, 0.3), (0.1, 0.4), (0.28, 0.48), (0.34, 0.44), (0.24, 0.36), (0.1, 0)], m, 16)
    o.lathe(p("Lit"), [(0.08, 0), (0.08, 0.34), (0.16, 0.3), (0.17, 0)], m, 14)
    o.disc(p("Dark"), m @ V((0, 0, 0.18)), m.to_3x3() @ V((0, 0, 1)), 0.13, 0.03, 10)
    for r, L, c, off in ((0.43, 0.24, 14, 0), (0.33, 0.17, 11, 0.2)):
        for i in range(c):
            a = 2 * math.pi * i / c + off
            d = V((math.cos(a), math.sin(a), 0))
            z = 0.3 if r > 0.4 else 0.2
            o.tine(p("Bone"), m @ (d * r + V((0, 0, z))), m @ (d * (r - L * 0.45) + V((0, 0, z + 0.1))), m @ (d * (r - L) + V((0, 0, z + 0.07))), r0=0.052, r1=0.004, segs=4)
    for i in range(6):  # crochets autour de la gueule
        a = math.pi / 3 * i + 0.26
        d = V((math.cos(a), math.sin(a), 0))
        o.tine(p("Trim"), m @ (d * 0.38 + V((0, 0, 0.1))), m @ (d * 0.6 + V((0, 0, 0.3))), m @ (d * 0.62 + V((0, 0, 0.56))), m @ (d * 0.46 + V((0, 0, 0.72))), r0=0.1, r1=0.005, segs=5)
    tube(p("Main"), [(0.98, -0.3, 0.1), (1.04, -0.32, 0.5), (1.14, -0.34, 0.8), (1.06, -0.36, 1.06)], [0.17, 0.14, 0.09, 0.01], 8)  # la queue
    for z in (0.44, 0.66, 0.86):
        o.tine(p("Trim"), (1.08, -0.34, z), (1.28, -0.36, z + 0.08), r0=0.07, r1=0.005, segs=4)
    for i in range(8):  # pierres projetées
        a = rng.uniform(0, 6.28)
        o.ball(p("Dark"), (1.1 * math.cos(a), 0.8 * math.sin(a), rng.uniform(0.5, 1.0)), rng.uniform(0.04, 0.08), segs=5, rings=3)


def manoir(p):  # manoir hanté : tour centrale mansardée, perron, fenêtres allumées, tout penche un peu
    rng = random.Random(46)
    o.box(p("Dark"), (0, 0, 0.07), (2.7, 1.7, 0.14))
    for i in range(3):
        o.box(p("Trim"), (0, -0.9 - 0.09 * i, 0.12 - 0.045 * i), (0.7 + 0.1 * i, 0.12, 0.07))

    def win(x, y, z, w, h, deg=270, lit=True):
        m = outward(x, y, z, deg)
        o.box(p("Trim"), (0, -0.0, h / 2), (w + 0.07, 0.05, h + 0.07), m)
        g.panel(p("Lit" if lit else "Dark", True), [(-w / 2, 0), (w / 2, 0), (w / 2, h), (-w / 2, h)], m @ o.T((0, -0.03, 0)))
        o.box(p("Trim"), (0, -0.034, h / 2), (0.018, 0.012, h), m)
        o.box(p("Trim"), (0, -0.034, h * 0.56), (w, 0.012, 0.018), m)

    def block(x, y, z, w, d, h, tilt=0.0):  # corps de bâtiment et ses bardeaux
        m = o.T((x, y, z)) @ o.rot("Y", tilt)
        o.box(p("Main"), (0, 0, h / 2), (w, d, h), m)
        for i in range(1, int(h / 0.11)):
            o.box(p("Dark"), (0, 0, 0.11 * i), (w + 0.012, d + 0.012, 0.012), m)
        for sx in (-1, 1):
            for sy in (-1, 1):
                o.box(p("Trim"), (sx * w / 2, sy * d / 2, h / 2), (0.06, 0.06, h), m)
        o.box(p("Trim"), (0, 0, h), (w + 0.14, d + 0.14, 0.06), m)
        return m

    def mansard(m, w, d, z, h, top=0.62):
        o.loft(p("Cloth"), [[(sx * w * f / 2, sy * d * f / 2, z + h * v) for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1))] for v, f in ((0, 1.06), (0.35, 0.86), (0.8, top + 0.08), (1, top))], m)
        o.box(p("Trim"), (0, 0, z + h), (w * top + 0.06, d * top + 0.06, 0.05), m)

    m = block(-0.72, 0.1, 0.14, 0.86, 1.0, 0.78, -1.5)
    mansard(m, 0.96, 1.1, 0.8, 0.44)
    m2 = block(0.76, 0.14, 0.14, 0.86, 0.94, 0.86, 2)
    o.slab(p("Cloth"), [(-0.56, 0.86), (0.56, 0.86), (0.0, 1.5)], 1.06, m2)
    o.slab(p("Main"), [(-0.42, 0.88), (0.42, 0.88), (0.0, 1.36)], 1.09, m2)
    o.disc(p("Trim"), m2 @ V((0, -0.55, 1.06)), (0, 1, 0), 0.12, 0.03, 10)
    o.disc(p("Lit"), m2 @ V((0, -0.565, 1.06)), (0, 1, 0), 0.085, 0.03, 10)
    m3 = block(0.0, -0.1, 0.14, 0.7, 0.94, 1.46, 1.2)  # tour
    mansard(m3, 0.78, 1.02, 1.48, 0.62, 0.42)
    for x in (-0.16, 0.16):  # belvédère
        o.tine(p("Trim"), m3 @ V((x, 0, 2.1)), m3 @ V((x, 0, 2.34)), r0=0.025, r1=0.004, segs=4)
    o.rod(p("Trim"), m3 @ V((0, 0, 2.1)), m3 @ V((0, 0, 2.6)), 0.02, 0.014, 5)
    bat(p("Trim"), 0.2, 0.025, m3 @ o.T((0, 0, 2.56)))
    for x, z, lit in ((-0.92, 0.24, True), (-0.54, 0.24, False), (0.58, 0.26, True), (0.96, 0.26, True), (-0.73, 0.62, True), (0.77, 0.66, False)):
        win(x, -0.415 if x < 0 else -0.345, z + 0.06, 0.17, 0.26, lit=lit)
    for z in (0.92, 1.28):
        for x in (-0.15, 0.15):
            win(x + 0.01, -0.585, z, 0.15, 0.24, lit=z > 1 or x > 0)
    win(0.03, -0.53, 1.74, 0.16, 0.24)
    o.slab(p("Cloth"), [(-0.16, 0), (0.16, 0), (0, 0.16)], 0.2, m3 @ o.T((0, -0.42, 1.84)))
    win(-0.74, -0.36, 1.0, 0.15, 0.2)
    o.slab(p("Cloth"), [(-0.15, 0), (0.15, 0), (0, 0.15)], 0.2, o.T((-0.74, -0.3, 1.23)))
    for y in (-0.1, 0.3):
        win(1.205, y + 0.1, 0.4, 0.17, 0.28, 0)
        win(-1.165, y, 0.4, 0.17, 0.28, 180)
    for s in (-1, 1):  # porche
        for x in (0.2, 0.36):
            o.rod(p("Trim"), (s * x, -0.78, 0.14), (s * x, -0.78, 0.66), 0.025, 0.02, 5)
    o.box(p("Trim"), (0, -0.7, 0.68), (0.86, 0.36, 0.05))
    o.slab(p("Cloth"), [(-0.44, 0), (0.44, 0), (0, 0.2)], 0.34, o.T((0, -0.7, 0.7)))
    g.panel(p("Lit", True), g.arch(0.26, 0.42, 6), o.T((0, -0.578, 0.15)))
    o.slab(p("Wood"), [(0, 0), (0.12, 0), (0.12, 0.34), (0.05, 0.4), (0, 0.41)], 0.03, o.T((0.13, -0.6, 0.15)) @ o.rot("Z", -70))
    for x, y, z, h in ((-1.02, 0.36, 1.2, 0.46), (1.02, 0.4, 1.2, 0.56), (0.5, 0.36, 1.3, 0.5)):  # cheminées
        o.box(p("Dark"), (x, y, z + h / 2 - 0.1), (0.14, 0.14, h + 0.2))
        o.box(p("Trim"), (x, y, z + h), (0.19, 0.19, 0.05))
        g.flame(p, (x, y, z + h), 0.2, 0.055)
    for i in range(20):  # clôture
        x = -1.3 + 2.6 * i / 19
        if abs(x) < 0.42:
            continue
        lean = rng.uniform(-0.03, 0.03)
        o.feather(p("Trim"), (x, -0.8, 0.12), (x + lean, -0.8, 0.36 + rng.uniform(-0.03, 0.03)), 0.045, 0.02, (1, 0, 0))
    for s in (-1, 1):
        o.box(p("Trim"), (s * 0.86, -0.785, 0.26), (0.9, 0.02, 0.03))
        o.rod(p("Dark"), (s * 0.46, -0.86, 0.1), (s * 0.46, -0.86, 0.56), 0.02, 0.018, 5)  # réverbères
        o.lathe(p("Lit"), [(0, 0), (0, 0.04), (0.12, 0.06), (0.16, 0)], o.T((s * 0.46, -0.86, 0.55)), 6)


def pont(p):  # pont du Diable : trois arches au-dessus d'un fleuve de lave, une porte fortifiée au milieu
    o.loft(p("Lit"), [[(x, y * w, z) for y in (-1, 1)] + [(x, y * w * 0.9, 0.02) for y in (1, -1)] for x, w, z in ((-1.3, 0.7, 0.1), (-0.8, 0.62, 0.14), (0.0, 0.66, 0.1), (0.8, 0.6, 0.14), (1.3, 0.7, 0.1))])
    for s in (-1, 1):  # berges
        rng = random.Random(47 + s)
        o.loft(p("Dark"), slope(p, [(0, 0.44), (0.24, 0.42), (0.34, 0.34), (0.62, 0.3), (0.7, 0.2)], 10, rng, 1.6, 0.14), o.T((s * 1.32, 0, 0)))
    top = [(x, 0.98 + 0.34 * math.cos(math.pi * x / 3.1) ** 2) for x in (-1.5 + 0.25 * i for i in range(13))]  # tablier en dos d'âne

    def deck(x):
        return o.lerp(top, x)

    low = []
    for cx, r in ((0.86, 0.32), (0.0, 0.42), (-0.86, 0.32)):
        low += [(cx + r + 0.001, 0.02)] + [(cx + r * math.cos(math.pi * i / 10), deck(cx) - 0.2 - r + r * math.sin(math.pi * i / 10)) for i in range(11)] + [(cx - r - 0.001, 0.02)]
    outline = [(-1.5, 0.3), (-1.18 - 0.001, 0.02)] + [(-u, v) for u, v in low[:13][1:-1]] + [(-0.54, 0.02), (-0.42, 0.02)] + [(-u, v) for u, v in low[13:26][1:-1]] + [(0.42, 0.02), (0.54, 0.02)]
    outline += [(u, v) for u, v in reversed(low[:13][1:-1])] + [(1.18, 0.02), (1.5, 0.3)] + [(x, z) for x, z in reversed(top)]
    o.slab(p("Main"), outline, 0.52)
    for cx, r in ((-0.86, 0.32), (0.0, 0.42), (0.86, 0.32)):  # voussoirs
        for y in (-0.27, 0.27):
            for i in range(9):
                a = math.pi * (i + 0.5) / 9
                o.box(p("Trim" if i == 4 else "Dark"), (0, 0, 0), (0.12 if i != 4 else 0.17, 0.06, r * 0.32), o.T((cx + (r + 0.05) * math.cos(a), y, deck(cx) - 0.2 - r + (r + 0.05) * math.sin(a))) @ o.rot("Y", 90 - math.degrees(a)))
    for cx in (-0.48, 0.48):  # avant-becs
        for s in (-1, 1):
            o.loft(p("Dark"), [[(cx - 0.09, s * 0.25, z), (cx, s * (0.25 + 0.2 * f), z), (cx + 0.09, s * 0.25, z)][::s] for z, f in ((0, 1.0), (0.5, 0.9), (0.68, 0.02))])
    for s in (-1, 1):  # parapets crénelés et lampes
        for i in range(17):
            x = -1.4 + 0.175 * i
            if abs(x) < 0.3:
                continue
            o.box(p("Main"), (x, s * 0.24, deck(x) + 0.05), (0.18, 0.06, 0.14))
            if i % 2:
                o.box(p("Main"), (x, s * 0.24, deck(x) + 0.16), (0.11, 0.06, 0.1))
        for x in (-1.22, -0.7, 0.7, 1.22):
            z = deck(x)
            o.tine(p("Dark"), (x, s * 0.25, z), (x, s * 0.25, z + 0.48), r0=0.03, r1=0.022, segs=5)
            o.lathe(p("Lit"), [(0, 0), (0, 0.05), (0.13, 0.07), (0.13, 0)], o.T((x, s * 0.25, z + 0.46)), 6)
            o.lathe(p("Trim"), [(0, 0), (0, 0.1), (0.1, 0)], o.T((x, s * 0.25, z + 0.59)), 6)
    z = deck(0)  # porte fortifiée
    door = g.arch(0.3, 0.46, 8)
    for y in (-0.24, 0.24):
        wall_ = [(0.32, 0), (0.32, 0.86), (-0.32, 0.86), (-0.32, 0)] + [door[0]] + door[:1:-1] + [door[1]]
        o.slab(p("Main"), wall_, 0.08, o.T((0, y, z - 0.02)))
        for i in range(4):
            o.box(p("Main"), (-0.26 + 0.173 * i, y, z + 0.9), (0.1, 0.09, 0.12))
    o.box(p("Main"), (0, 0, z + 0.66), (0.62, 0.5, 0.36))
    for s in (-1, 1):
        o.box(p("Main"), (s * 0.27, 0, z + 0.4), (0.1, 0.5, 0.8))
        for y in (-0.26, 0.26):  # tourelles d'angle
            o.lathe(p("Main"), [(0.2, 0), (0.3, 0.07), (0.4, 0.1), (1.0, 0.1), (1.0, 0)], o.T((s * 0.34, y, z)), 8)
            o.lathe(p("Cloth"), [(0.99, 0), (0.99, 0.15), (1.12, 0.09), (1.42, 0)], o.T((s * 0.34, y, z)), 8)
            o.tine(p("Trim"), (s * 0.34, y, z + 1.38), (s * 0.34, y, z + 1.54), r0=0.02, r1=0.004, segs=4)
            g.panel(p("Lit", True), g.arch(0.05, 0.12, 4), o.T((s * 0.34, y - 0.099, z + 0.74)))
    g.panel(p("Lit", True), door, o.T((0, 0.16, z)))
    for i in range(3):  # herse
        o.tine(p("Trim"), (-0.08 + 0.08 * i, -0.24, z + 0.46), (-0.08 + 0.08 * i, -0.24, z + 0.22), r0=0.014, r1=0.004, segs=4)
    bat(p("Trim"), 0.2, 0.04, o.T((0, -0.3, z + 0.64)))
    for s in (-1, 1):
        o.tine(p("Bone"), (s * 0.1, -0.2, z + 0.92), (s * 0.24, -0.22, z + 1.1), (s * 0.2, -0.22, z + 1.36), r0=0.06, r1=0.005, segs=6)
        o.cloth(p("Cloth"), 0.13, 0.4, 0.02, o.T((s * 0.48, -0.29, 1.24)), 1, 0.02, 5, 0.1)
    for x, y in ((-0.86, -0.52), (0.1, -0.6), (0.8, -0.56), (0.4, 0.56)):  # remous
        o.tine(p("Lit"), (x - 0.12, y, 0.1), (x, y, 0.24), (x + 0.12, y, 0.2), r0=0.08, r1=0.01, segs=5)


def pagode(p):  # pagode des onis : cinq toits relevés, lanternes, portique devant
    for i, (w, z) in enumerate(((1.24, 0.0), (1.1, 0.1), (0.98, 0.2))):
        o.box(p("Dark" if i % 2 == 0 else "Trim"), (0, 0.02, z + 0.05), (2 * w, 2 * w * 0.86, 0.1))
    for i in range(4):
        o.box(p("Dark"), (0, -1.06 - 0.07 * i, 0.26 - 0.07 * i), (0.62, 0.09, 0.07))
    z, w = 0.3, 0.66
    for lvl in range(5):
        h = 0.38 - 0.03 * lvl
        o.box(p("Wood"), (0, 0, z + h / 2), (2 * w * 0.9, 2 * w * 0.9, h))
        for sx in (-1, 1):  # colonnes et fenêtres de papier
            for sy in (-1, 1):
                o.rod(p("Main"), (sx * w * 0.93, sy * w * 0.93, z), (sx * w * 0.93, sy * w * 0.93, z + h), 0.045, 0.045, 6)
        for deg in (270, 0, 180):
            m = o.rot("Z", deg + 90) @ o.T((0, -w * 0.905, z))
            for u in (-0.55, 0.55):
                g.panel(p("Lit", True), [(u * w - 0.13 * w / 0.6, 0.08), (u * w + 0.13 * w / 0.6, 0.08), (u * w + 0.13 * w / 0.6, h - 0.08), (u * w - 0.13 * w / 0.6, h - 0.08)], m @ o.T((0, -0.006, 0)))
                o.box(p("Main"), (u * w, -0.012, h / 2), (0.02, 0.015, h - 0.14), m)
            o.box(p("Main"), (0, -0.03, h - 0.03), (2 * w, 0.06, 0.06), m)
            if lvl:
                o.box(p("Main"), (0, -0.1, 0.07), (2 * w + 0.16, 0.025, 0.03), m)
        z += h
        out, rise = w + 0.36 - 0.02 * lvl, 0.3
        rings = []
        for f, dz, curl in ((1.0, -0.04, 0.14), (1.0, 0.03, 0.14), (0.8, 0.09, 0.04), (0.55, 0.2, 0.0), (0.4 if lvl < 4 else 0.02, rise if lvl < 4 else 0.5, 0.0)):
            pts = []
            for a in range(4):
                c0, c1 = [(-1, -1), (1, -1), (1, 1), (-1, 1)][a], [(1, -1), (1, 1), (-1, 1), (-1, -1)][a]
                for t in (0, 0.22, 0.78):
                    x, y = c0[0] + (c1[0] - c0[0]) * t, c0[1] + (c1[1] - c0[1]) * t
                    e = abs(2 * t - 1) ** 3
                    pts.append((x * out * f * (1 + 0.06 * e), y * out * f * (1 + 0.06 * e), z + dz + curl * e))
            rings.append(pts)
        o.loft(p("Cloth"), rings)
        o.loft(p("Trim"), [[(x * q, y * q, zz + d) for x, y, zz in rings[1]] for q, d in ((0.96, 0.0), (1.015, -0.02), (1.015, 0.03), (0.96, 0.03))])
        for sx in (-1, 1):
            for sy in (-1, 1):
                c = V((sx * out * 1.05, sy * out * 1.05, z + 0.15))
                o.tine(p("Trim"), c - V((sx * 0.06, sy * 0.06, 0.02)), c + V((sx * 0.08, sy * 0.08, 0.06)), c + V((sx * 0.09, sy * 0.09, 0.18)), r0=0.045, r1=0.006, segs=4)
                if sy < 0 or lvl == 0:  # lanternes
                    o.rod(p("Trim"), c - V((0, 0, 0.02)), c - V((0, 0, 0.12)), 0.008, 0.008, 3)
                    o.ball(p("Lit"), c - V((0, 0, 0.19)), (0.06, 0.06, 0.075), segs=6, rings=3)
        z += rise - 0.04
        w *= 0.84
    top = z + 0.2
    o.tine(p("Trim"), (0, 0, top - 0.12), (0, 0, top + 0.5), r0=0.04, r1=0.012, segs=6)
    for i in range(5):
        n.wire(p("Trim"), top + 0.06 + 0.075 * i, 0.1 - 0.013 * i, 0.03, 6)
    g.flame(p, (0, 0, top + 0.42), 0.22, 0.05)
    for s in (-1, 1):  # portique
        o.tine(p("Main"), (s * 0.44, -0.9, 0.2), (s * 0.4, -0.9, 1.0), r0=0.06, r1=0.05, segs=7)
        o.lathe(p("Dark"), [(0, 0), (0, 0.09), (0.1, 0.075), (0.1, 0)], o.T((s * 0.44, -0.9, 0.2)), 7)
        o.lathe(p("Dark"), [(0, 0), (0, 0.13), (0.06, 0.05), (0.26, 0.05), (0.28, 0.12), (0.32, 0.12), (0.32, 0)], o.T((s * 0.92, -0.86, 0.1)), 6)  # lanternes de pierre
        o.lathe(p("Lit"), [(0.32, 0), (0.32, 0.075), (0.46, 0.075), (0.46, 0)], o.T((s * 0.92, -0.86, 0.1)), 6)
        o.lathe(p("Dark"), [(0.46, 0), (0.46, 0.16), (0.56, 0.05), (0.62, 0)], o.T((s * 0.92, -0.86, 0.1)), 6)
        o.tine(p("Bone"), (s * 0.1, -0.92, 1.16), (s * 0.22, -0.94, 1.26), (s * 0.24, -0.94, 1.42), r0=0.05, r1=0.004, segs=5)  # cornes d'oni
    o.tine(p("Dark"), (-0.72, -0.9, 1.18), (-0.4, -0.9, 1.08), (0.4, -0.9, 1.08), (0.72, -0.9, 1.18), r0=0.06, r1=0.06, segs=5)
    o.box(p("Main"), (0, -0.9, 0.86), (1.02, 0.07, 0.07))
    o.box(p("Trim"), (0, -0.92, 0.97), (0.16, 0.05, 0.16))


def horloge(p):  # tour de l'horloge fêlée, ses rouages à l'air
    rng = random.Random(49)
    for i, w in enumerate((0.86, 0.76, 0.66)):
        o.box(p("Dark"), (0, 0, 0.05 + 0.1 * i), (2 * w, 2 * w, 0.1))
    m = o.T((0, 0, 0.3)) @ o.rot("Y", 2.5)  # elle penche un peu
    o.box(p("Main"), (0, 0, 0.75), (0.9, 0.9, 1.5), m)
    for i in range(1, 11):  # assises
        o.box(p("Dark"), (0, 0, 0.14 * i), (0.915, 0.915, 0.012), m)
    for sx in (-1, 1):  # contreforts
        for sy in (-1, 1):
            o.box(p("Main"), (sx * 0.45, sy * 0.45, 0.72), (0.18, 0.18, 1.44), m)
            for z in (0.5, 1.0, 1.42):
                o.box(p("Trim"), (sx * 0.45, sy * 0.45, z), (0.21, 0.21, 0.05), m)
    o.box(p("Trim"), (0, 0, 1.52), (1.16, 1.16, 0.08), m)
    o.box(p("Main"), (0, 0, 1.94), (1.02, 1.02, 0.78), m)
    o.box(p("Trim"), (0, 0, 2.36), (1.22, 1.22, 0.08), m)
    for deg in (0, 90, 180, 270):  # quatre cadrans
        q = m @ o.rot("Z", deg) @ o.T((0, -0.515, 1.94))
        o.disc(p("Trim"), q @ V((0, 0, 0)), q.to_3x3() @ V((0, 1, 0)), 0.38, 0.05, 20)
        o.disc(p("Lit"), q @ V((0, -0.02, 0)), q.to_3x3() @ V((0, 1, 0)), 0.32, 0.04, 20)
        if deg in (0, 90, 270):
            for i in range(12):
                o.box(p("Dark"), (0, -0.045, 0.265), (0.03 if i % 3 else 0.05, 0.015, 0.05 if i % 3 else 0.08), q @ o.rot("Y", 30 * i))
            o.slab(p("Dark"), [(-0.022, -0.06), (0.022, -0.06), (0.03, 0.16), (0, 0.22), (-0.03, 0.16)], 0.015, q @ o.T((0, -0.055, 0)) @ o.rot("Y", -8))
            o.slab(p("Dark"), [(-0.028, -0.05), (0.028, -0.05), (0.035, 0.1), (0, 0.15), (-0.035, 0.1)], 0.015, q @ o.T((0, -0.062, 0)) @ o.rot("Y", 12))
        if deg == 0:
            o.tine(p("Dark"), *[q @ V((u, -0.045, v)) for u, v in ((0.31, 0.12), (0.2, 0.02), (0.22, -0.06), (0.1, -0.14), (0.12, -0.3))], r0=0.02, r1=0.008, segs=3)
        for s in (-1, 1):
            o.slab(p("Dark"), [(s * u, v) for u, v in ((0.5, -0.38), (0.5, -0.24), (0.36, -0.38))][::s], 0.03, q)
        gable = [(-0.42, 0.0), (0.42, 0.0), (0, 0.42)]
        o.slab(p("Cloth"), gable, 0.3, m @ o.rot("Z", deg) @ o.T((0, -0.44, 2.4)))
        o.slab(p("Main"), [(u * 0.76, v * 0.76 + 0.01) for u, v in gable], 0.32, m @ o.rot("Z", deg) @ o.T((0, -0.44, 2.4)))
    o.loft(p("Cloth"), [[(sx * w, sy * w, z) for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1))] for z, w in ((2.4, 0.56), (2.62, 0.4), (3.0, 0.24), (3.6, 0.02))], m)
    o.tine(p("Trim"), m @ V((0, 0, 3.52)), m @ V((0, 0, 3.86)), r0=0.03, r1=0.004, segs=5)
    bat(p("Trim"), 0.2, 0.03, m @ o.T((0, 0, 3.74)))
    for sx in (-1, 1):
        for sy in (-1, 1):
            pinnacle(p, m @ V((sx * 0.54, sy * 0.54, 2.38)), 0.5, 0.1, "Main")
    hole = m @ o.T((0.02, -0.455, 0.98))  # brèche et rouages
    pts = [(0.34 * math.cos(a) * rng.uniform(0.8, 1.1), 0.36 * math.sin(a) * rng.uniform(0.8, 1.1)) for a in (2 * math.pi * i / 13 for i in range(13))]
    o.slab(p("Dark"), pts, 0.03, hole)

    def gear(x, y, z, r, teeth, color):
        q = hole @ o.T((x, y, z))
        o.disc(p(color), q @ V((0, 0, 0)), q.to_3x3() @ V((0, 1, 0)), r, 0.06, 14)
        o.disc(p("Dark"), q @ V((0, -0.02, 0)), q.to_3x3() @ V((0, 1, 0)), r * 0.62, 0.045, 12)
        for k in range(teeth):
            o.box(p(color), (0, 0, r), (r * 0.26, 0.06, r * 0.3), q @ o.rot("Y", 360 * k / teeth))
        for k in range(2):
            o.box(p(color), (0, -0.03, 0), (r * 0.16, 0.03, r * 1.4), q @ o.rot("Y", 90 * k + 20))
        o.disc(p(color), q @ V((0, -0.04, 0)), q.to_3x3() @ V((0, 1, 0)), r * 0.2, 0.05, 8)

    gear(-0.08, -0.05, 0.06, 0.19, 12, "Trim")
    gear(0.17, -0.09, -0.12, 0.13, 10, "Trim")
    gear(-0.16, -0.1, -0.2, 0.1, 8, "Lit")
    for x, z, t in ((-0.36, -0.6, 20), (0.26, -0.66, -15), (0.42, -0.62, 40), (-0.2, -0.68, 70)):  # briques tombées
        o.box(p("Main"), (x, -0.24, z), (0.16, 0.1, 0.09), hole @ o.T((0, 0, 0)) @ o.rot("Y", 0))
    door = ogive(0.34, 0.5, 5)
    g.panel(p("Lit", True), door, m @ o.T((0, -0.462, 0.0)))
    o.tine(p("Trim"), *[m @ V((u * 1.12, -0.46, v * 1.08)) for u, v in door[1:] + door[:1]], r0=0.04, r1=0.04, segs=4)
    for deg in (90, 270):
        for z in (0.3, 0.86):
            g.panel(p("Lit", True), ogive(0.16, 0.36, 4), m @ o.rot("Z", deg) @ o.T((0, -0.462, z)))
    for s in (-1, 1):  # cloches sous les auvents et lampes du perron
        o.rod(p("Dark"), (s * 0.72, -0.72, 0.2), (s * 0.72, -0.72, 0.66), 0.03, 0.025, 6)
        o.lathe(p("Lit"), [(0, 0), (0, 0.06), (0.15, 0.085), (0.2, 0)], o.T((s * 0.72, -0.72, 0.66)), 6)
        o.lathe(p("Trim"), [(0.14, 0), (0.14, 0.12), (0.26, 0)], o.T((s * 0.72, -0.72, 0.66)), 6)


def dirigeable(p):  # dirigeable fantôme à ailes de chauve-souris ; on le tient par la nacelle
    c, L, R = V((0, 0.12, 1.52)), 1.5, 0.56
    k = 16
    prof = [(-1.0, 0.0), (-0.92, 0.34), (-0.72, 0.7), (-0.4, 0.94), (0.0, 1.0), (0.4, 0.95), (0.72, 0.74), (0.92, 0.4), (1.0, 0.0)]
    o.lathe(p("Main"), [(u * L, q * R) for u, q in prof], o.T(c) @ o.rot("Y", 90) @ o.rot("Z", 360 / k / 2), k)
    for i in range(0, k, 4):  # fuseaux de couleur
        rows = []
        for u, q in prof[1:-1]:
            row = []
            for f, turn in ((1.015, 0.5), (1.015, 1.5), (0.95, 1.5), (0.95, 0.5)):
                a = 2 * math.pi * (i + turn) / k
                row.append(c + V((u * L, q * R * f * math.sin(a), -q * R * f * math.cos(a))))
            rows.append(row)
        o.loft(p("Cloth"), rows)
    for u in (-0.72, -0.4, 0.0, 0.4, 0.72):  # cerclages
        r = o.lerp(prof, u) * R
        n.wire(p("Trim"), 0, r + 0.01, 0.045, 20, o.T(c + V((u * L, 0, 0))) @ o.rot("Y", 90))
    o.tine(p("Trim"), c + V((L * 0.95, 0, 0)), c + V((L * 1.16, 0, 0)), r0=0.12, r1=0.005, segs=8)
    for s in (-1, 1):  # grandes ailes
        q = c + V((0.0, s * R * 0.86, 0.14))
        tips = [(0.5, 0.42, 0.62), (0.16, 0.86, 0.5), (-0.3, 0.98, 0.26), (-0.72, 0.8, 0.02)]
        base = [q + V((0.36, 0, 0)), q + V((0.12, 0, 0)), q + V((-0.2, 0, 0)), q + V((-0.5, 0, 0))]
        ends = [q + V((x, s * y * 0.72, z)) for x, y, z in tips]
        for a, b, d, e in zip(base, base[1:], ends, ends[1:]):
            mid = (d + e) / 2 * 0.72 + (a + b) / 2 * 0.28
            o.loft(p("Cloth"), [[a, b, e, mid, d], [v + V((0, 0, 0.025)) for v in (a, b, e, mid, d)]])
        for a, d in zip(base, ends):
            o.tine(p("Trim"), a, d, r0=0.04, r1=0.012, segs=5)
            o.tine(p("Trim"), d, d + (d - a).normalized() * 0.12, r0=0.03, r1=0.003, segs=4)
    for deg in (90, 0, 180, 270):  # empennage
        m = o.T(c + V((-L * 0.74, 0, 0))) @ o.rot("X", deg)
        o.slab(p("Cloth"), [(0.2, 0.3), (-0.3, 0.86), (-0.52, 0.78), (-0.42, 0.6), (-0.56, 0.5), (-0.44, 0.36), (-0.36, 0.12)], 0.04, m)
        o.tine(p("Trim"), m @ V((0.22, 0, 0.3)), m @ V((-0.3, 0, 0.88)), r0=0.03, r1=0.02, segs=4)
    hull = [(-0.78, 0.12, 0.3), (-0.6, 0.24, 0.12), (-0.1, 0.28, 0.06), (0.4, 0.27, 0.08), (0.74, 0.16, 0.2), (0.9, 0.02, 0.36)]  # nacelle
    o.loft(p("Wood"), [[(x, y * w, z) for y, z in ((0, lo - 0.06), (0.8, lo), (1, 0.42), (-1, 0.42), (-0.8, lo))] for x, w, lo in hull])
    for s in (-1, 1):
        o.tine(p("Trim"), *[(x, s * w * 1.02, 0.43) for x, w, _ in hull], r0=0.035, r1=0.035, segs=5)
        o.tine(p("Trim"), *[(x, s * w * 0.92, lo + 0.03) for x, w, lo in hull], r0=0.025, r1=0.025, segs=4)
        for i in range(5):
            x = -0.46 + 0.22 * i
            w = o.lerp([(a, b) for a, b, _ in hull], x)
            o.disc(p("Trim"), (x, s * w * 0.97, 0.27), (0, 1, 0), 0.075, 0.05, 9)
            o.disc(p("Lit"), (x, s * w * 1.0, 0.27), (0, 1, 0), 0.05, 0.05, 8)
        for x in (-0.6, -0.2, 0.2, 0.6):
            w = o.lerp([(a, b) for a, b, _ in hull], x)
            o.rod(p("Trim"), (x, s * w, 0.42), c + V((x * 1.1, s * R * 0.7, -R * 0.66)), 0.014, 0.014, 4)
        arm = V((-0.5, s * 0.5, 0.42))  # hélices
        o.tine(p("Trim"), (-0.4, s * 0.2, 0.4), arm, r0=0.035, r1=0.03, segs=5)
        o.lathe(p("Dark"), [(-0.16, 0), (-0.12, 0.08), (0.1, 0.09), (0.18, 0.03), (0.2, 0)], o.T(arm) @ o.rot("Y", -90), 8)
        for a in (0, 120, 240):
            o.slab(p("Trim"), [(-0.03, 0.03), (0.03, 0.03), (0.055, 0.24), (0, 0.28), (-0.05, 0.22)], 0.02, o.T(arm - V((0.18, 0, 0))) @ o.rot("Z", 90) @ o.rot("Y", a + 20) @ o.rot("Z", 18))
    o.box(p("Main"), (-0.22, 0, 0.54), (0.72, 0.4, 0.26))  # cabine
    o.slab(p("Cloth"), [(-0.27, 0), (0.27, 0), (0, 0.17)], 0.84, o.T((-0.22, 0, 0.66)) @ o.rot("Z", 90))
    for s in (-1, 1):
        for x in (-0.44, -0.22, 0.0):
            g.panel(p("Lit", True), g.arch(0.12, 0.16, 5), outward(x, s * 0.203, 0.47, 90 * s))
    o.lathe(p("Lit"), [(0, 0), (0, 0.07), (0.16, 0.09), (0.16, 0)], o.T((0.72, 0, 0.42)), 7)  # fanal
    o.lathe(p("Trim"), [(0.16, 0), (0.16, 0.12), (0.28, 0)], o.T((0.72, 0, 0.42)), 7)
    g.flame(p, (0.3, 0, 0.5), 0.5, 0.12)
    for x, y, z in ((-0.7, -0.22, 0.02), (0.62, -0.24, 0.02)):  # sacs de lest
        o.rod(p("Trim"), (x, y, 0.4), (x, y, z + 0.16), 0.012, 0.012, 3)
        o.ball(p("Dark"), (x, y, z + 0.1), (0.07, 0.07, 0.1), segs=7, rings=5)


def roue(p):  # grande roue infernale, les nacelles sont des cercueils
    o.box(p("Dark"), (0, 0, 0.06), (2.3, 1.2, 0.12))
    o.box(p("Trim"), (0, -0.61, 0.09), (2.3, 0.03, 0.05))
    for i in range(10):
        o.ball(p("Lit"), (-1.05 + 0.233 * i, -0.63, 0.06), 0.03, segs=5, rings=3)
    hub, R = V((0, 0, 1.52)), 1.2
    m = o.T(hub) @ o.rot("X", 90)
    for s in (-1, 1):
        for x in (-0.72, 0.72):
            g.beam(p("Main"), (x, s * 0.42, 0.1), (0, s * 0.3, 1.54), 0.11)
        g.beam(p("Trim"), (-0.44, s * 0.38, 0.66), (0.44, s * 0.38, 0.66), 0.06)
        g.beam(p("Trim"), (-0.6, s * 0.4, 0.34), (0.05, s * 0.36, 1.0 - 0.3), 0.045)
        g.beam(p("Trim"), (0.6, s * 0.4, 0.34), (-0.05, s * 0.36, 1.0 - 0.3), 0.045)
        o.band(p("Trim"), R, R, 0.06, m @ o.T((0, 0, s * 0.2)), 30, 4)
        o.band(p("Trim"), R * 0.72, R * 0.72, 0.04, m @ o.T((0, 0, s * 0.2)), 24, 3)
        for i in range(10):
            a = 2 * math.pi * i / 10
            d = V((math.cos(a), 0, math.sin(a)))
            o.rod(p("Main"), hub + d * 0.14 + V((0, s * 0.2, 0)), hub + d * R + V((0, s * 0.2, 0)), 0.026, 0.02, 4)
            if s < 0:
                e = V((math.cos(a + 0.314), 0, math.sin(a + 0.314)))
                for r in (0.98, 0.72):
                    o.ball(p("Lit"), hub + e * R * r + V((0, -0.245, 0)), 0.035, segs=5, rings=3)
                    o.ball(p("Lit"), hub + d * R * (r - 0.12) + V((0, -0.24, 0)), 0.03, segs=5, rings=3)
    o.rod(p("Dark"), hub + V((0, -0.42, 0)), hub + V((0, 0.42, 0)), 0.12, 0.12, 10)
    o.disc(p("Trim"), hub + V((0, -0.4, 0)), (0, 1, 0), 0.24, 0.05, 16)
    bat(p("Lit"), 0.2, 0.03, o.T(hub + V((0, -0.44, 0.0))))
    for i in range(10):  # nacelles
        a = 2 * math.pi * i / 10
        q = hub + V((math.cos(a), 0, math.sin(a))) * R
        o.rod(p("Trim"), q + V((0, -0.24, 0)), q + V((0, 0.24, 0)), 0.03, 0.03, 5)
        c = "Cloth" if i % 2 else "Main"
        coffin = [(-0.08, -0.38), (0.08, -0.38), (0.15, -0.12), (0.09, -0.01), (-0.09, -0.01), (-0.15, -0.12)]
        o.slab(p(c), coffin, 0.26, o.T(q))
        o.slab(p("Lit"), [(u * 0.62, -0.15 + (v + 0.15) * 0.62) for u, v in coffin], 0.27, o.T(q))
        o.slab(p("Trim"), [(-0.105, -0.0), (0.105, -0.0), (0.0, 0.07)], 0.3, o.T(q))
    b = o.T((0.86, -0.34, 0.12))  # guichet
    o.box(p("Cloth"), (0, 0, 0.17), (0.32, 0.28, 0.34), b)
    g.panel(p("Lit", True), g.arch(0.2, 0.2, 5), b @ o.T((0, -0.143, 0.1)))
    o.lathe(p("Main"), [(0.34, 0), (0.34, 0.28), (0.52, 0)], b, 4)
    for i in range(4):  # barrières
        x = -0.98 + 0.2 * i
        o.rod(p("Trim"), (x, -0.44, 0.12), (x, -0.44, 0.34), 0.016, 0.016, 4)
    o.rod(p("Trim"), (-0.98, -0.44, 0.33), (-0.38, -0.44, 0.33), 0.016, 0.016, 4)
    for s in (-1, 1):  # torchères
        o.tine(p("Dark"), (s * 1.06, -0.5, 0.1), (s * 1.06, -0.5, 0.62), r0=0.03, r1=0.045, segs=5)
        g.flame(p, (s * 1.06, -0.5, 0.6), 0.3, 0.08)


def usine(p):  # usine à lave : trois cheminées, toits en dents de scie, une poche de fonte qui verse
    o.box(p("Dark"), (0, 0, 0.06), (2.9, 1.7, 0.12))
    o.box(p("Main"), (-0.32, 0.24, 0.5), (1.9, 1.0, 0.78))  # halle
    for i in range(1, 6):
        o.box(p("Dark"), (-0.32, 0.24, 0.12 + 0.13 * i), (1.912, 1.012, 0.012))
    for i in range(4):  # sheds
        x = -1.27 + 0.475 * i
        o.slab(p("Cloth"), [(x, 0.88), (x + 0.475, 0.88), (x + 0.475, 0.94), (x + 0.03, 1.24), (x, 1.24)], 1.04, o.T((0, 0.24, 0)))
        o.box(p("Lit"), (x - 0.006, 0.24, 1.06), (0.02, 0.86, 0.22))
        o.box(p("Trim"), (x + 0.02, 0.24, 1.25), (0.07, 1.08, 0.04))
    for i in range(6):  # baies vitrées
        x = -1.1 + 0.31 * i
        if abs(x + 0.17) < 0.2:
            continue
        g.panel(p("Lit", True), g.arch(0.2, 0.42, 5), o.T((x, -0.272, 0.3)))
        o.box(p("Trim"), (x, -0.275, 0.5), (0.02, 0.02, 0.4))
        o.box(p("Trim"), (x, -0.275, 0.48), (0.2, 0.02, 0.02))
    g.panel(p("Lit", True), g.arch(0.36, 0.52, 7), o.T((-0.17, -0.272, 0.12)))
    o.arcade(p("Trim"), 0.18, 0.24, 0.08, o.T((-0.17, -0.28, 0.46)), 8)
    for x, y, h, r in ((-1.06, 0.62, 2.3, 0.15), (-0.5, 0.66, 2.6, 0.17), (0.1, 0.62, 2.1, 0.14)):  # cheminées
        o.lathe(p("Main"), [(0.1, 0), (0.1, r * 1.25), (h - 0.14, r * 0.8), (h - 0.12, r * 1.05), (h, r * 1.05), (h, 0)], o.T((x, y, 0)), 12)
        for f in (0.5, 0.64, 0.78, 0.9):
            n.wire(p("Trim"), h * f, r * (1.27 - 0.44 * f), 0.045, 9, o.T((x, y, 0)))
        g.flame(p, (x, y, h - 0.04), 0.4, r * 0.75)
    t = o.T((0.98, 0.32, 0.12))  # haut fourneau
    o.lathe(p("Trim"), [(0, 0), (0, 0.38), (0.3, 0.4), (0.62, 0.46), (0.96, 0.36), (1.36, 0.24), (1.36, 0.3), (1.46, 0.3), (1.46, 0)], t, 16)
    for z, r in ((0.3, 0.42), (0.64, 0.47), (0.98, 0.37)):
        n.wire(p("Dark"), z, r, 0.06, 16, t)
    o.lathe(p("Lit"), [(1.44, 0), (1.44, 0.22), (1.54, 0.14), (1.56, 0)], t, 10)
    for i in range(6):
        a = math.radians(200 + 28 * i)
        o.disc(p("Lit"), t @ V((0.44 * math.cos(a), 0.44 * math.sin(a), 0.47)), (math.cos(a), math.sin(a), -0.2), 0.06, 0.05, 7)
    for pts, r in (([(0.62, 0.36, 1.2), (0.62, 0.1, 1.36), (0.98, -0.1, 1.36), (0.98, -0.06, 0.9)], 0.055), ([(0.66, 0.5, 0.9), (0.4, 0.5, 1.42), (0.12, 0.6, 1.46)], 0.06), ([(1.3, 0.2, 0.7), (1.42, 0.1, 0.72), (1.42, 0.1, 0.14)], 0.06), ([(-1.27, 0.1, 0.5), (-1.42, 0.1, 0.52), (-1.42, 0.1, 0.12)], 0.055)):  # tuyaux
        o.tine(p("Trim"), *pts, r0=r, r1=r, segs=6)
    for s in (-1, 1):  # portique et poche qui verse
        g.beam(p("Trim"), (0.56 + s * 0.42, -0.62, 0.12), (0.56 + s * 0.36, -0.62, 1.1), 0.07)
    g.beam(p("Trim"), (0.1, -0.62, 1.12), (1.04, -0.62, 1.12), 0.09)
    m = o.T((0.52, -0.62, 0.74)) @ o.rot("Y", -38)
    o.lathe(p("Dark"), [(-0.2, 0), (-0.2, 0.15), (0.12, 0.21), (0.16, 0.21), (0.16, 0.17), (0.06, 0)], m, 12)
    o.disc(p("Lit"), m @ V((0, 0, 0.12)), m.to_3x3() @ V((0, 0, 1)), 0.18, 0.03, 10)
    for s in (-1, 1):
        o.rod(p("Trim"), (0.52, -0.62 + s * 0.2, 0.76), (0.52, -0.62, 1.1), 0.018, 0.018, 4)
    o.tine(p("Lit"), m @ V((-0.18, 0, 0.13)), m @ V((-0.3, 0, 0.08)), (0.2, -0.62, 0.42), (0.18, -0.62, 0.2), r0=0.05, r1=0.045, segs=6)
    o.box(p("Dark"), (0.12, -0.62, 0.2), (0.5, 0.32, 0.18))  # moule
    o.box(p("Lit"), (0.12, -0.62, 0.285), (0.4, 0.22, 0.03))
    for i in range(3):  # wagonnets de lingots
        x = -0.34 - 0.36 * i
        o.loft(p("Trim"), [[(x + sx * w, -0.64 + sy * w * 0.8, z) for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1))] for z, w in ((0.2, 0.1), (0.4, 0.15))])
        o.box(p("Lit"), (x, -0.64, 0.42), (0.22, 0.16, 0.05))
        for e in (-0.08, 0.08):
            o.disc(p("Dark"), (x + e, -0.77, 0.18), (0, 1, 0), 0.05, 0.04, 8)
    for y in (-0.76, -0.52):
        o.box(p("Trim"), (-0.6, y, 0.135), (1.5, 0.03, 0.03))
    q = o.T((-1.3, -0.3, 0.74))  # grand engrenage de façade
    o.disc(p("Trim"), q @ V((0, 0, 0)), (0, 1, 0), 0.24, 0.07, 14)
    o.disc(p("Dark"), q @ V((0, -0.02, 0)), (0, 1, 0), 0.14, 0.06, 12)
    for i in range(10):
        o.box(p("Trim"), (0, 0, 0.26), (0.08, 0.07, 0.1), q @ o.rot("Y", 36 * i))
    bat(p("Lit"), 0.26, 0.04, o.T((-0.17, -0.29, 0.86)))


def necromancien(p):  # tour du nécromancien : escalier en spirale, chambre en surplomb, anneaux autour d'un cristal
    rng = random.Random(54)
    o.loft(p("Dark"), slope(p, [(0, 0.98), (0.14, 0.95), (0.24, 0.78), (0.42, 0.7), (0.5, 0.5)], 14, rng, 0.94, 0.12))
    for a in (200, 238, 304, 342, 20, 70, 120, 160):  # cristaux au pied
        d = V((math.cos(math.radians(a)), math.sin(math.radians(a)), 0))
        h = rng.uniform(0.3, 0.52)
        o.crystal(p("Lit" if a in (200, 342, 70) else "Trim"), d * 0.8, d * 1.0 + V((0, 0, h)), 0.085)
        o.crystal(p("Trim"), d * 0.76 + V((-d.y, d.x, 0)) * 0.13, d * 0.9 + V((-d.y, d.x, 0)) * 0.2 + V((0, 0, h * 0.7)), 0.06)
    axis = [(0.0, 0.42, 0.44), (0.05, 0.9, 0.36), (0.1, 1.4, 0.32), (0.08, 1.86, 0.31), (0.03, 2.1, 0.33)]  # (x, z, r), un fût qui se tord

    def at(z):
        return o.lerp([(b, a) for a, b, _ in axis], z), o.lerp([(b, c) for _, b, c in axis], z)

    o.loft(p("Main"), [[(x + r * math.cos(2 * math.pi * i / 14), r * math.sin(2 * math.pi * i / 14), z) for i in range(14)] for x, z, r in axis])
    for z in (0.62, 1.12, 1.62):
        x, r = at(z)
        n.wire(p("Trim"), z, r + 0.012, 0.05, 14, o.T((x, 0, 0)))
    for i in range(30):  # escalier qui s'enroule
        a = math.radians(265 + 21 * i)
        z = 0.44 + 0.052 * i
        x, r = at(z)
        d, t = V((math.cos(a), math.sin(a), 0)), V((-math.sin(a), math.cos(a), 0))
        c = V((x, 0, z)) + d * (r + 0.085)
        o.feather(p("Cloth"), c - d * 0.1, c + d * 0.1, 0.17, 0.05, t)
        if i % 3 == 1:
            o.rod(p("Trim"), c + d * 0.08, c + d * 0.08 + V((0, 0, 0.17)), 0.012, 0.012, 3)
    door = ogive(0.24, 0.38, 5)
    g.panel(p("Lit", True), door, o.T((0.0, -0.432, 0.46)) @ o.rot("X", -9))
    for z, a in ((1.0, 235), (1.26, 300), (1.68, 245), (0.94, 350), (1.5, 190)):
        x, r = at(z)
        g.panel(p("Lit", True), ogive(0.11, 0.22, 3), outward(x + r * 0.99 * math.cos(math.radians(a)), r * 0.99 * math.sin(math.radians(a)), z, a) @ o.T((0, -0.012, 0)))
    m = o.T((0.03, 0, 2.06)) @ o.rot("Y", -4)  # chambre haute
    o.lathe(p("Main"), [(0, 0), (0, 0.32), (0.16, 0.5), (0.22, 0.52), (0.62, 0.52), (0.62, 0)], m, 10)
    for z in (0.2, 0.62):
        n.wire(p("Trim"), z, 0.54, 0.06, 10, m)
    for i in range(10):
        q = m @ o.rot("Z", 36 * i + 18)
        o.tine(p("Trim"), q @ V((0.32, 0, -0.06)), q @ V((0.42, 0, 0.0)), q @ V((0.52, 0, 0.16)), r0=0.035, r1=0.03, segs=4)
        g.panel(p("Lit", True), ogive(0.17, 0.3, 4), q @ o.rot("Z", 90) @ o.T((0, -0.502, 0.27)))
    roof = [(0.6, 0.0), (0.6, 0.68), (0.72, 0.5), (1.02, 0.28), (1.34, 0.12)]  # toit en chapeau, la pointe tordue
    o.lathe(p("Cloth"), roof + [(1.34, 0)], m, 12)
    o.tine(p("Cloth"), m @ V((0, 0, 1.3)), m @ V((0.05, 0, 1.54)), m @ V((0.2, 0, 1.68)), m @ V((0.3, 0, 1.64)), r0=0.125, r1=0.01, segs=8)
    n.wire(p("Trim"), 0.62, 0.66, 0.05, 12, m)
    n.wire(p("Trim"), 1.02, 0.29, 0.05, 12, m)
    o.ball(p("Lit"), m @ V((0.33, 0, 1.6)), 0.05, segs=6, rings=4)
    c = V((-0.92, -0.1, 1.72))  # cristal flottant dans ses anneaux
    o.lathe(p("Lit"), [(-0.26, 0), (-0.04, 0.12), (0.08, 0.12), (0.3, 0)], o.T(c), 6)
    for r, tx, tz in ((0.24, 70, 20), (0.32, 24, -40)):
        n.wire(p("Trim"), 0, r, 0.035, 20, o.T(c) @ o.rot("Z", tz) @ o.rot("X", tx))
    for x, y, z, t in ((0.86, -0.2, 1.1, 20), (0.94, -0.1, 1.6, -30), (-0.8, -0.2, 0.98, 10), (0.74, -0.3, 2.0, 35)):  # livres et parchemins envolés
        q = o.T((x, y, z)) @ o.rot("Z", t) @ o.rot("X", 40)
        for s in (-1, 1):
            o.box(p("Cloth"), (s * 0.07, 0, 0), (0.15, 0.03, 0.18), q @ o.rot("Z", s * 18))
            o.box(p("Bone"), (s * 0.068, -0.02, 0), (0.125, 0.03, 0.155), q @ o.rot("Z", s * 18))
    x0 = V((0.42, 0, 2.26))  # passerelle et petite tourelle
    o.lathe(p("Main"), [(-0.3, 0), (-0.02, 0.13), (0.34, 0.13), (0.34, 0)], o.T((0.68, 0.08, 1.72)), 8)
    o.lathe(p("Cloth"), [(0.33, 0), (0.33, 0.2), (0.44, 0.12), (0.74, 0)], o.T((0.68, 0.08, 1.72)), 8)
    g.panel(p("Lit", True), ogive(0.07, 0.15, 3), o.T((0.68, -0.052, 1.8)))
    g.beam(p("Main"), (0.34, 0.06, 1.72), (0.62, 0.08, 1.74), 0.1)


def dragon(p):  # dragon d'os dressé sur son trésor, les ailes déployées, un brasier dans les côtes
    rng = random.Random(55)
    k = 20
    o.loft(p("Trim"), slope(p, [(0, 1.02), (0.08, 1.0), (0.2, 0.76), (0.32, 0.5), (0.4, 0.2)], k, rng, 0.8, 0.08))  # tas d'or
    for i in range(26):
        a, f = rng.uniform(0, 6.283), rng.uniform(0.55, 1.0)
        x, y = 0.98 * f * math.cos(a), 0.78 * f * math.sin(a)
        z = o.lerp([(0.2, 0.4), (0.5, 0.32), (0.76, 0.2), (1.0, 0.06), (1.1, 0.0)], f)
        o.disc(p("Trim"), (x, y, z + 0.03), (rng.uniform(-0.6, 0.6), rng.uniform(-0.6, 0.6), 1), 0.07, 0.025, 7)
    for x, y, z, t in ((-0.72, -0.46, 0.1, 25), (0.78, -0.42, 0.1, -30)):  # coffres
        m = o.T((x, y, z)) @ o.rot("Z", t)
        o.box(p("Cloth"), (0, 0, 0.09), (0.34, 0.22, 0.18), m)
        o.box(p("Dark"), (0, 0, 0.17), (0.36, 0.24, 0.04), m)
        o.rod(p("Cloth"), m @ V((-0.17, 0.12, 0.26)), m @ V((0.17, 0.12, 0.26)), 0.11, 0.11, 8)
        o.ball(p("Lit"), m @ V((0, 0, 0.2)), (0.13, 0.08, 0.06), segs=7, rings=4)
    bone = p("Main")

    def spine(pts, r0, r1, spikes=True):
        for i, (a, b) in enumerate(zip(pts, pts[1:])):
            r = r0 + (r1 - r0) * i / max(1, len(pts) - 2)
            o.rod(bone, a, b, r * 0.6, r * 0.55, 4)
            o.ball(bone, a, r, segs=5, rings=3)
            if spikes:
                t = (b - a).normalized()
                up = (V((0, 0.35, 1)) - t * t.dot(V((0, 0.35, 1)))).normalized()
                o.tine(p("Dark"), a + up * r * 0.6, a + up * r * 2.3 - t * r * 0.6, r0=r * 0.45, r1=0.003, segs=4)

    def curve(pts, steps):
        pts = [V(q) for q in pts]
        for _ in range(3):
            pts = [pts[0]] + [q for a, b in zip(pts, pts[1:]) for q in (a * 0.75 + b * 0.25, a * 0.25 + b * 0.75)] + [pts[-1]]
        return [pts[round(i * (len(pts) - 1) / steps)] for i in range(steps + 1)]

    back = curve([(0.18, 0.3, 0.66), (0.1, 0.24, 1.0), (-0.02, 0.12, 1.36)], 5)
    spine(back, 0.1, 0.095)
    neck = curve([(-0.02, 0.12, 1.36), (-0.1, 0.04, 1.8), (-0.42, -0.02, 2.02), (-0.7, -0.16, 1.84), (-0.76, -0.26, 1.7)], 9)
    spine(neck, 0.09, 0.065)
    tail = curve([(0.18, 0.3, 0.66), (0.46, 0.36, 0.42), (0.9, 0.3, 0.34), (1.12, -0.06, 0.3), (0.92, -0.42, 0.42), (0.6, -0.56, 0.36), (0.36, -0.6, 0.44)], 14)
    spine(tail, 0.085, 0.03)
    o.slab(p("Dark"), [(0, -0.1), (0.1, 0.0), (0, 0.16), (-0.1, 0.0)], 0.03, o.T(tail[-1] + V((-0.06, 0, 0.06))) @ o.rot("Y", -50))
    for i, w in enumerate((0.24, 0.3, 0.32, 0.29, 0.22)):  # cage thoracique
        q = back[0].lerp(back[-1], 0.12 + 0.2 * i)
        for s in (-1, 1):
            o.tine(bone, q, q + V((s * w, -0.06, 0.02)), q + V((s * w * 1.05, -0.26, -0.06)), q + V((s * w * 0.5, -0.42, -0.1)), q + V((s * 0.05, -0.45, -0.08)), r0=0.045, r1=0.02, segs=3)
    tube(p("Lit"), [(0.08, 0.02, 0.72), (0.06, 0.0, 0.84), (0.04, -0.02, 1.08), (0.0, -0.02, 1.32)], [0.05, 0.17, 0.15, 0.01], 8)
    h = o.T(neck[-1] + V((-0.04, -0.05, 0.0))) @ o.rot("Z", 24) @ o.rot("Y", -14)  # crâne, le museau vers -X

    def ring(x, w, top, low):
        return [(x, y * w, low + (top - low) * z) for y, z in ((0, 0), (0.9, 0.2), (0.9, 0.7), (0.3, 1), (-0.3, 1), (-0.9, 0.7), (-0.9, 0.2))]

    o.loft(bone, [ring(*q) for q in ((-0.5, 0.05, 0.02, -0.08), (-0.42, 0.09, 0.07, -0.09), (-0.2, 0.1, 0.1, -0.08), (-0.06, 0.16, 0.2, -0.08), (0.1, 0.15, 0.2, -0.06), (0.2, 0.07, 0.12, -0.02))], h)
    o.loft(bone, [ring(*q) for q in ((-0.44, 0.04, -0.2, -0.24), (-0.2, 0.08, -0.17, -0.23), (0.02, 0.12, -0.08, -0.18), (0.1, 0.1, -0.04, -0.12))], h)
    for s in (-1, 1):
        o.ball(p("Lit"), h @ V((-0.05, s * 0.135, 0.08)), 0.045, segs=6, rings=4)
        tube(p("Dark"), [h @ V(q) for q in ((0.1, s * 0.1, 0.16), (0.28, s * 0.16, 0.26), (0.44, s * 0.18, 0.24), (0.56, s * 0.17, 0.34))], [0.055, 0.045, 0.028, 0.004], 5)
        for i in range(5):
            o.tine(p("Bone"), h @ V((-0.46 + 0.075 * i, s * (0.055 + 0.008 * i), -0.07)), h @ V((-0.46 + 0.075 * i, s * 0.06, -0.15)), r0=0.018, r1=0.002, segs=3)
        # pattes avant plantées dans l'or, pattes arrière
        a = V((s * 0.26, 0.04, 1.14))
        o.tine(bone, back[4], a, a + V((s * 0.2, -0.22, -0.32)), V((s * 0.5, -0.42, 0.42)), V((s * 0.52, -0.46, 0.3)), r0=0.05, r1=0.035, segs=5)
        b = V((s * 0.26 + 0.14, 0.24, 0.66))
        o.tine(bone, back[0], b, b + V((s * 0.26, -0.26, 0.04)), b + V((s * 0.24, -0.06, -0.3)), b + V((s * 0.26, -0.24, -0.42)), r0=0.06, r1=0.04, segs=5)
        for t in (-0.09, 0, 0.09):
            o.tine(p("Dark"), (s * 0.52 + t * 0.5, -0.46, 0.32), (s * 0.52 + t, -0.58, 0.32), (s * 0.52 + t * 1.2, -0.66, 0.2), r0=0.03, r1=0.004, segs=4)
        # ailes : bras, doigts, membrane déchirée
        root, elbow, wrist = back[4], V((s * 0.62, 0.3, 1.78)), V((s * 0.96, 0.22, 2.22))
        o.tine(bone, root, elbow, wrist, r0=0.06, r1=0.045, segs=5)
        for q in (elbow, wrist):
            o.ball(bone, q, 0.06, segs=6, rings=4)
        o.tine(p("Dark"), wrist, wrist + V((-s * 0.05, -0.02, 0.2)), r0=0.04, r1=0.004, segs=4)
        ends = [V((s * 1.62, 0.22, 2.42)), V((s * 1.68, 0.26, 1.8)), V((s * 1.4, 0.3, 1.24)), V((s * 0.92, 0.32, 0.98))]
        for e in ends:
            mid = wrist.lerp(e, 0.5) + V((s * 0.06, 0, 0.07))
            o.tine(bone, wrist, mid, e, r0=0.036, r1=0.008, segs=4)
        web = ends + [V((s * 0.3, 0.26, 1.0))]
        for a_, b_ in zip(web, web[1:]):
            inner = wrist if b_ != web[-1] else elbow
            m0, m1 = inner.lerp(a_, 0.94), inner.lerp(b_, 0.94)
            low = (m0 + m1) / 2 * 0.72 + inner * 0.28
            q = [inner, m0, (m0 + low) / 2 + V((0, 0, 0.05)), low, (m1 + low) / 2, m1]
            o.loft(p("Cloth"), [q, [v + V((0, 0.025, 0)) for v in q]])


def mine(p):  # mine des damnés : la montagne, sa galerie, le chevalement et les rails suspendus
    rng = random.Random(57)
    k = 13
    rings = slope(p, [(0, 1.22), (0.12, 1.2), (0.3, 1.02), (0.36, 1.0), (0.72, 0.9), (0.78, 0.88), (1.12, 0.66), (1.18, 0.62), (1.5, 0.32), (1.86, 0.03)], k, rng, 0.86, 0.12)
    rings = [[(x + 0.12 * min(z, 1.4) * -1, y + 0.16 * z, z) for x, y, z in ring] for ring in rings]
    o.loft(p("Main"), rings)
    skin = BVHTree.FromBMesh(p("Main"))

    def ground(x, y):
        hit = skin.ray_cast(V((x, y, 4)), V((0, 0, -1)))[0]
        return hit.z if hit else 0.0

    def face(x, z):  # premier point de la montagne vu de devant
        return skin.ray_cast(V((x, -4, z)), V((0, 1, 0)))[0].y

    for x, z, w, h in ((-0.1, 0.2, 0.46, 0.5), (0.52, 0.8, 0.24, 0.28), (-0.6, 0.84, 0.24, 0.28)):  # galeries boisées
        y = face(x, z + h * 0.5) - 0.02
        m = o.T((x, y, z))
        o.box(p("Dark"), (0, 0.2, h / 2), (w, 0.5, h), m)
        g.panel(p("Lit", True), [(-w * 0.36, 0), (w * 0.36, 0), (w * 0.3, h * 0.8), (-w * 0.3, h * 0.8)], m @ o.T((0, -0.056, 0)))
        for s in (-1, 1):
            g.beam(p("Wood"), (s * w * 0.56, -0.08, -0.02), (s * w * 0.46, -0.08, h), w * 0.17, m)
        g.beam(p("Wood"), (-w * 0.72, -0.1, h), (w * 0.72, -0.1, h), w * 0.2, m)
    y0 = face(-0.1, 0.45)
    bat(p("Trim"), 0.22, 0.04, o.T((-0.1, y0 - 0.17, 0.86)))
    for s in (-1, 1):
        o.lathe(p("Lit"), [(0, 0), (0, 0.045), (0.12, 0.055), (0.16, 0)], o.T((-0.1 + s * 0.36, y0 - 0.16, 0.52)), 6)
        o.rod(p("Trim"), (-0.1 + s * 0.36, y0 - 0.16, 0.67), (-0.1 + s * 0.36, y0 - 0.02, 0.74), 0.014, 0.014, 4)

    def rails(path, w=0.09):  # voie sur chevalets
        path = [V(q) for q in path]
        for a, b in zip(path, path[1:]):
            d = (b - a).normalized()
            t = d.cross(V((0, 0, 1))).normalized()
            for s in (-1, 1):
                o.rod(p("Trim"), a + t * s * w, b + t * s * w, 0.016, 0.016, 4)
            c = max(1, round((b - a).length / 0.12))
            for i in range(c):
                q = a.lerp(b, (i + 0.5) / c) - V((0, 0, 0.03))
                o.feather(p("Wood"), q - t * w * 1.5, q + t * w * 1.5, 0.045, 0.03, d)
            q = a.lerp(b, 0.5)
            z = ground(q.x, q.y)
            if q.z - z > 0.12:
                for s in (-1, 1):
                    o.rod(p("Wood"), q + t * s * w - V((0, 0, 0.04)), (q.x + t.x * s * w * 1.9, q.y + t.y * s * w * 1.9, z - 0.02), 0.022, 0.022, 4)

    def cart(q, turn, load):
        m = o.T(q) @ o.rot("Z", turn)
        o.loft(p("Trim"), [[(sx * w, sy * w * 0.72, z) for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1))] for z, w in ((0.06, 0.1), (0.2, 0.14))], m)
        for x in (-0.07, 0.07):
            o.rod(p("Dark"), m @ V((x, -0.1, 0.04)), m @ V((x, 0.1, 0.04)), 0.04, 0.04, 7)
        for i in range(4):
            c = V((-0.07 + 0.045 * i, 0.03 * (-1) ** i, 0.17))
            o.crystal(p(load), m @ c, m @ (c + V((0.03 * (i - 1.5), 0.02 * (-1) ** i, 0.15))), 0.032)

    rails([(-0.1, y0 - 0.1, 0.2), (-0.1, y0 - 0.34, 0.2), (0.1, y0 - 0.5, 0.2), (0.46, y0 - 0.56, 0.2), (0.86, y0 - 0.5, 0.2)])
    cart((-0.1, y0 - 0.26, 0.2), 90, "Lit")
    cart((0.6, y0 - 0.545, 0.2), 6, "Cloth")
    y1, y2 = face(0.52, 0.94), face(-0.6, 0.98)
    rails([(0.52, y1 - 0.04, 0.82), (0.4, y1 - 0.24, 0.84), (-0.02, min(y1, y2) - 0.3, 0.98), (-0.46, y2 - 0.24, 0.88), (-0.6, y2 - 0.04, 0.86)])
    cart((0.1, min(y1, y2) - 0.29, 0.96), 170, "Lit")
    top = o.T((0.84, 0.02, 0.0))  # chevalement
    z0 = ground(0.84, 0.02)
    for sx in (-1, 1):
        for sy in (-1, 1):
            g.beam(p("Wood"), (sx * 0.26, sy * 0.24, ground(0.84 + sx * 0.26, 0.02 + sy * 0.24) - 0.04), (sx * 0.12, sy * 0.12, 1.86), 0.06, top)
    for z, w in ((0.8, 0.2), (1.2, 0.17), (1.56, 0.145)):
        for s in (-1, 1):
            g.beam(p("Wood"), (-w, s * w, z), (w, s * w, z), 0.04, top)
            g.beam(p("Wood"), (s * w, -w, z), (s * w, w, z), 0.04, top)
            g.beam(p("Wood"), (-w * s, -w, z), (w * 0.86 * s, -w * 0.9, z + 0.36), 0.03, top)
    o.box(p("Wood"), (0, 0, 1.88), (0.4, 0.4, 0.06), top)
    wheel(p, (0.84, 0.02, 2.14), 0.24, 0.06, 6, "Trim", "Trim", "Trim", 16)
    o.slab(p("Cloth"), [(-0.32, 0), (0.32, 0), (0, 0.24)], 0.34, top @ o.T((0, 0, 2.4)))
    for s in (-1, 1):
        g.beam(p("Wood"), (s * 0.16, 0, 1.9), (s * 0.22, 0, 2.42), 0.05, top)
    o.rod(p("Trim"), (0.84, 0.02, 2.1), (0.84, 0.02, 1.36), 0.014, 0.014, 4)
    o.box(p("Trim"), (0.84, 0.02, 1.26), (0.16, 0.16, 0.2))
    o.box(p("Lit"), (0.84, -0.062, 1.27), (0.1, 0.01, 0.1))
    for a, r, h, c in ((238, 1.0, 0.46, "Cloth"), (205, 0.98, 0.5, "Cloth"), (322, 0.98, 0.38, "Lit"), (160, 0.94, 0.5, "Lit"), (30, 1.0, 0.44, "Cloth"), (80, 0.92, 0.5, "Lit")):  # filons
        d = V((math.cos(math.radians(a)), 0.86 * math.sin(math.radians(a)), 0))
        t = V((-d.y, d.x, 0))
        z = ground(d.x * r * 0.9, d.y * r * 0.9) * 0.6
        for dt, f in ((0, 1), (0.14, 0.7), (-0.13, 0.62)):
            o.crystal(p(c), d * r * 0.92 + t * dt + V((0, 0, z)), d * r * 1.1 + t * dt * 1.5 + V((0, 0, z + h * f)), 0.075 * (0.6 + 0.4 * f))
    for i, (a, z, h) in enumerate(((228, 0.3, 0.34), (252, 0.74, 0.26), (300, 0.72, 0.3), (318, 0.3, 0.3), (282, 1.12, 0.26), (236, 1.12, 0.22), (200, 0.74, 0.3), (345, 0.34, 0.34), (20, 0.8, 0.3), (120, 0.7, 0.3))):  # aiguilles sur les corniches
        d = V((math.cos(math.radians(a)), 0.86 * math.sin(math.radians(a)), 0))
        f = o.lerp([(0.3, 1.0), (0.74, 0.88), (1.12, 0.64)], z)
        q = V((d.x * f - 0.12 * z, d.y * f + 0.16 * z, z - 0.08))
        for e, g_ in ((0, 1.0), (0.13, 0.62)):
            o.tine(p("Dark"), q + V((e, 0, 0)), q + V((e * 1.3 + 0.03, 0.03, h * g_ + 0.08)), r0=0.12 * g_, r1=0.015, segs=5)
    for x, z in ((-0.36, 1.2), (0.2, 1.34), (-0.12, 1.5)):  # lave qui perce
        y = face(x, z)
        pts = [V((x + 0.05 * math.sin(3 * i), face(x, max(0.3, z - 0.1 * i)) - 0.015, z - 0.1 * i)) for i in range(4)]
        o.tine(p("Lit"), *pts, r0=0.045, r1=0.02, segs=4)
