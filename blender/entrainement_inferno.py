# Matériel d'exercice de l'arène libre Inferno (#224) : le soulevé de terre. Le personnage, de dos, attrape à pleines mains
#   l'objet posé devant lui et l'arrache du sol, sans barre ni chaînes (BBCypher, 24/12/2026) ; la lave apparaît dessous.
#   Douze objets, 60 paliers (GEARS, LOOKS). Sans --preview : écrit entrainement_Inferno.fbx, à importer dans Studio.
# Relancer : blender -b -P blender/entrainement_inferno.py -- --preview dossier vue      (vues : voir preview())
# Repère : z vers le haut, face visible vers -Y (la caméra du jeu, derrière le joueur) ; charge posée sur z = 0, environ 2 de large.
# L'arène est sombre (basalte, ciel rouge) : chaque charge garde une teinte moyenne, des arêtes claires et une lumière.
import math
import os
import random
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import entrainement_gladiator as g  # noqa: E402
import entrainement_neon as n  # noqa: E402
import objets as o  # noqa: E402
import relief  # noqa: E402

MAX_TRIS = 4000  # une seule charge à l'écran
FIRST, LAST = 5.6, 62.0  # plus grande dimension, en studs : dès le palier 1, l'objet dépasse du dos du joueur
GROW = 0.06  # dans une même forme ; le vrai saut est à la forme suivante (+ 25 %)
body = n.body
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
        o.slab(p("Lit"), [(s * u, v) for u, v in ((-0.12, 0.015), (0.12, 0.015), (0.115, -0.17), (0.08, -0.31), (0.05, -0.17), (0.0, -0.42), (-0.05, -0.2), (-0.09, -0.26))][::s],
               0.035, o.T((s * 0.8, -0.405, 0)))
    o.loft(p("Dark"), [[(sx * (1.08 + q), 0.04 + sy * (0.36 + q * 0.6), z) for sx, sy in ((-1, -1), (-0.3, -1.15), (0.4, -1.1), (1, -1), (1.05, 0), (1, 1), (0, 1.1), (-1, 1), (-1.06, 0))]
                       for z, q in ((0.0, 0), (-0.14, -0.02), (-0.2, -0.12))])
    stalactites(p, rng, [(-0.86 + 0.215 * i + rng.uniform(-0.04, 0.04), y * rng.uniform(0.7, 1), rng.uniform(0.1, 0.16)) for i in range(9) for y in (-0.2, 0.26)], -0.15, 0.28)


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
    o.lathe(p("Dark"), [(-0.32, 0), (-0.32, 0.92), (0.0, 0.92), (0.0, 0)], segs=20)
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


def enfer(p):  # l'Enfer entier : tous les objets des paliers d'avant réunis sur une île, entre deux cornes géantes
    rng = random.Random(33)
    hills = [(-0.56, 0.3, 0.3, 0.24), (0.6, 0.3, 0.12, 0.3), (-0.74, -0.26, 0.09, 0.22), (0.66, -0.3, 0.07, 0.22), (0.0, 0.5, 0.1, 0.4)]

    def up(x, y):
        return 0.02 + sum(h * math.exp(-((x - a) ** 2 + (y - b) ** 2) / (w * w)) for a, b, h, w in hills)

    k, flat = 26, 0.86
    jag = [rng.uniform(0.95, 1.05) for _ in range(k)]
    ground = []
    for r in (1.0, 0.86, 0.72, 0.56, 0.4, 0.22):
        ring = []
        for i in range(k):
            a = 2 * math.pi * i / k
            x, y = r * jag[i] * math.cos(a), flat * r * jag[i] * math.sin(a)
            ring.append((x, y, up(x, y) if r < 1 else 0.0))
        ground.append(ring)
    o.loft(p("Main"), ground)
    o.loft(p("Dark"), [[(x * q, y * q, z) for x, y, _ in ground[0]] for q, z in ((1.0, 0.0), (1.015, -0.05), (0.9, -0.1), (0.7, -0.12))])
    for i in range(11):  # racines de roche
        a = 2 * math.pi * i / 11 + 0.1
        o.rod(p("Dark"), (0.84 * math.cos(a), 0.84 * flat * math.sin(a), -0.08), (0.86 * math.cos(a), 0.86 * flat * math.sin(a), -0.115 - 0.02 * (i % 3)), 0.12, 0.02, 5)

    def on(x, y, turn=0.0, size_=1.0):
        return o.T((x, y, up(x, y))) @ o.rot("Z", turn) @ Matrix.Scale(size_, 4)

    # lac de lave et ses deux fleuves, différents, qui tombent de chaque côté du joueur
    o.lathe(p("Lit"), [(0.0, 0), (0.0, 0.34), (0.055, 0.33), (0.06, 0)], o.T((0, -0.1, 0.02)) @ Matrix.Diagonal((1.15, 0.72, 1, 1)), 20)
    for path, w, x, y, turn in (([(-0.3, -0.2), (-0.44, -0.3), (-0.42, -0.42), (-0.55, -0.52), (-0.6, -0.72)], 0.15, -0.6, -0.755, -27),
                                ([(0.2, -0.28), (0.33, -0.4), (0.27, -0.52), (0.34, -0.64), (0.33, -0.83)], 0.09, 0.33, -0.865, 14)):
        pts = [V((a, b, up(a, b) + 0.022)) for a, b in path]
        for k_, (a, b) in enumerate(zip(pts, pts[1:])):
            o.feather(p("Lit"), a, b + (b - a) * 0.15, w * (0.55 + 0.15 * k_), 0.04, (1, 0, 0))
        o.slab(p("Lit"), [(u * w, v) for u, v in ((-0.5, 0.05), (0.5, 0.05), (0.5, -0.07), (0.36, -0.13), (0.24, -0.08), (0.08, -0.155), (-0.08, -0.09), (-0.24, -0.14), (-0.36, -0.075), (-0.5, -0.11))],
               0.03, o.T((x, y, 0)) @ o.rot("Z", turn))
    # volcan au fond
    m = o.T((0.0, 0.5, 0.05))
    cone = slope(p, [(0, 0.42), (0.18, 0.32), (0.22, 0.31), (0.46, 0.19), (0.68, 0.115)], 14, rng)
    o.loft(p("Rock"), cone + [[(x * 0.7, y * 0.7, 0.6) for x, y, _ in cone[-1]]], m)
    o.lathe(p("Lit"), [(0.6, 0), (0.6, 0.09), (0.66, 0.07), (0.68, 0)], m, 10)
    skin = BVHTree.FromBMesh(p("Rock"))
    for a0, r1 in ((262, 0.42), (232, 0.36), (300, 0.38)):
        prev = None
        for i in range(7):
            a = math.radians(a0 + 9 * math.sin(i * 0.9))
            r = 0.09 + (r1 - 0.09) * i / 6
            hit = skin.ray_cast(m @ V((r * math.cos(a), r * math.sin(a), 3)), V((0, 0, -1)))[0] or m @ V((r * math.cos(a), r * math.sin(a), 0.02))
            if prev:
                o.feather(p("Lit"), prev, hit + (hit - prev) * 0.15, 0.05 + 0.006 * i, 0.03, (-math.sin(a), math.cos(a), 0))
            prev = hit
    o.lathe(p("Lit"), [(0.62, 0), (0.62, 0.06), (0.86, 0.02), (0.98, 0)], m, 6)
    for i in range(6):
        a = 2 * math.pi * i / 6 + 0.3
        d = V((math.cos(a), math.sin(a), 0))
        r, h = (0.27, 0.88) if i % 2 else (0.17, 1.02)
        o.tine(p("Lit"), *[m @ (d * r * u + V((0, 0, v))) for u, v in ((0.2, 0.62), (0.45, h - 0.07), (0.75, h), (1.1, h - 0.14))], r0=0.028, r1=0.008, segs=3)

    def keep(at, h, r, roof, lit=True, segs=7):  # petite tour à toit pointu
        o.rod(p("Wall"), at @ V((0, 0, -0.03)), at @ V((0, 0, h)), r, r * 0.92, segs)
        o.rod(p("Cloth"), at @ V((0, 0, h)), at @ V((0, 0, h + roof)), r * 1.45, 0.004, segs)
        if lit:
            g.panel(p("Lit", True), ogive(r * 0.6, r * 1.3, 2), at @ o.T((0, -r * 1.0, h * 0.68)))

    # château du vampire sur son piton, à gauche
    c = on(-0.56, 0.3)
    o.loft(p("Rock"), slope(p, [(-0.08, 0.3), (0.06, 0.22), (0.1, 0.22), (0.17, 0.18)], 9, rng), c)
    for x, y, z, h, r, roof in ((0, 0.03, 0.15, 0.42, 0.06, 0.26), (-0.13, -0.05, 0.12, 0.27, 0.045, 0.17), (0.14, -0.04, 0.12, 0.22, 0.045, 0.16), (-0.08, 0.13, 0.12, 0.32, 0.036, 0.15), (0.1, 0.12, 0.12, 0.28, 0.036, 0.15)):
        keep(c @ o.T((x, y, z)), h, r, roof)
    o.box(p("Wall"), (0, -0.03, 0.24), (0.24, 0.16, 0.18), c)
    o.slab(p("Cloth"), [(-0.1, 0.33), (0.1, 0.33), (0, 0.45)], 0.26, c @ o.T((0, -0.03, 0)) @ o.rot("Z", 90))
    g.panel(p("Lit", True), ogive(0.06, 0.1), c @ o.T((0, -0.112, 0.16)))
    # cathédrale, à droite
    c = on(0.6, 0.3, 22, 1.15)
    o.box(p("Wall"), (0, 0.08, 0.1), (0.16, 0.4, 0.24), c)
    o.slab(p("Cloth"), [(-0.1, 0.22), (0.1, 0.22), (0, 0.36)], 0.42, c @ o.T((0, 0.08, 0)))
    o.box(p("Wall"), (0, 0.12, 0.1), (0.36, 0.12, 0.24), c)
    o.slab(p("Cloth"), [(-0.075, 0.22), (0.075, 0.22), (0, 0.34)], 0.38, c @ o.T((0, 0.12, 0)) @ o.rot("Z", 90))
    o.rod(p("Cloth"), c @ V((0, 0.12, 0.32)), c @ V((0, 0.12, 0.76)), 0.045, 0.003, 6)
    for s in (-1, 1):
        o.box(p("Wall"), (s * 0.1, -0.15, 0.2), (0.1, 0.1, 0.46), c)
        g.panel(p("Lit", True), ogive(0.045, 0.12, 2), c @ o.T((s * 0.1, -0.202, 0.26)))
        for e in (-1, 1):
            o.rod(p("Trim"), c @ V((s * 0.1 + e * 0.035, -0.18, 0.42)), c @ V((s * 0.1 + e * 0.035, -0.18, 0.52)), 0.02, 0.002, 4)
        for i in range(3):
            g.panel(p("Lit", True), ogive(0.05, 0.12, 2), c @ outward(s * 0.082, -0.05 + 0.11 * i if i < 2 else 0.24, 0.05, 0 if s > 0 else 180))
    o.disc(p("Lit"), c @ V((0, -0.13, 0.2)), c.to_3x3() @ V((0, 1, 0)), 0.045, 0.02, 10)
    g.panel(p("Lit", True), ogive(0.07, 0.12), c @ o.T((0, -0.125, 0.0)))
    # moulin en feu, à gauche devant
    c = on(-0.74, -0.26, 12)
    o.rod(p("Wall"), c @ V((0, 0, -0.03)), c @ V((0, 0, 0.3)), 0.09, 0.06, 8)
    o.rod(p("Cloth"), c @ V((0, 0, 0.3)), c @ V((0, 0, 0.42)), 0.08, 0.004, 8)
    g.panel(p("Lit", True), ogive(0.05, 0.08), c @ o.T((0, -0.09, 0.0)))
    for q in range(4):
        b = c @ o.T((0, -0.09, 0.3)) @ o.rot("Y", 30 + 90 * q)
        o.box(p("Bone"), (0.02, 0, 0.13), (0.06, 0.012, 0.2), b)
        tip = b @ V((0.02, 0, 0.22))
        o.tine(p("Lit"), tip, tip + V((0, 0, 0.09)), r0=0.025, r1=0.002, segs=4)
    # chaudron géant, à droite devant
    c = on(0.68, -0.28)
    o.lathe(p("Dark"), [(0.02, 0), (0.02, 0.07), (0.08, 0.125), (0.14, 0.115), (0.18, 0.09), (0.2, 0.115), (0.2, 0)], c, 12)
    o.lathe(p("Lit"), [(0.195, 0), (0.195, 0.1), (0.215, 0.07), (0.22, 0)], c, 10)
    for x, y, r in ((-0.03, -0.02, 0.035), (0.04, 0.01, 0.026)):
        o.ball(p("Lit"), c @ V((x, y, 0.215)), r, segs=6, rings=4)
    o.tine(p("Lit"), c @ V((-0.05, -0.09, 0.205)), c @ V((-0.06, -0.118, 0.19)), c @ V((-0.06, -0.125, 0.07)), r0=0.022, r1=0.022, segs=4)
    # train sur son viaduc, au-dessus du lac
    for i in range(8):
        a0, a1 = math.radians(200 + 17.5 * i), math.radians(200 + 17.5 * (i + 1))
        q0, q1 = V((0.5 * math.cos(a0), 0.06 + 0.33 * math.sin(a0), 0.33)), V((0.5 * math.cos(a1), 0.06 + 0.33 * math.sin(a1), 0.33))
        o.feather(p("Wall"), q0, q1 + (q1 - q0) * 0.06, 0.07, 0.03, (q1 - q0).cross(V((0, 0, 1))))
        o.rod(p("Wall"), (q0.x, q0.y, 0), (q0.x, q0.y, 0.33), 0.035, 0.02, 4)
        if 2 <= i <= 5:
            c = o.T((q0 + q1) / 2 + V((0, 0, 0.02))) @ o.rot("Z", math.degrees(math.atan2((q1 - q0).y, (q1 - q0).x)))
            if i < 5:
                o.box(p("Cloth"), (0, 0, 0.045), (0.105, 0.05, 0.06), c)
                o.box(p("Lit"), (0, 0, 0.055), (0.08, 0.056, 0.022), c)
            else:
                o.rod(p("Dark"), c @ V((-0.05, 0, 0.045)), c @ V((0.07, 0, 0.045)), 0.03, 0.03, 7)
                o.rod(p("Dark"), c @ V((0.04, 0, 0.06)), c @ V((0.04, 0, 0.125)), 0.012, 0.022, 6)
                o.tine(p("Lit"), c @ V((0.04, 0, 0.12)), c @ V((0.03, 0, 0.2)), r0=0.024, r1=0.002, segs=4)
    # porte des Enfers, tout devant, et ses marches
    c = o.T((0, -0.62, 0.03))
    for s in (-1, 1):
        keep(c @ o.T((s * 0.135, 0, 0)), 0.3, 0.05, 0.17)
        o.tine(p("Trim"), c @ V((s * 0.05, 0, 0.3)), c @ V((s * 0.07, 0, 0.38)), r0=0.016, r1=0.002, segs=4)
    door = ogive(0.16, 0.24, 4)
    top = [(0.11, 0), (0.11, 0.24), (0.0, 0.36), (-0.11, 0.24), (-0.11, 0)]
    o.slab(p("Wall"), top + [door[0]] + door[:1:-1] + [door[1]], 0.07, c)
    g.panel(p("Lit", True), door, c)
    for i in range(3):
        o.box(p("Wall"), (0, -0.08 - 0.05 * i, -0.0 - 0.012 * i), (0.28 + 0.05 * i, 0.055, 0.03), c)
    # cimetière : cercueils et tombes
    for i, (x, y, t) in enumerate(((-0.36, -0.66, 15), (0.48, -0.66, -20), (0.52, -0.42, -14), (0.62, -0.58, -30), (-0.24, -0.5, 5), (0.86, -0.08, -70), (-0.9, 0.02, 60))):
        if i % 3 == 0:
            o.slab(p("Cloth"), [(-0.022, 0), (0.022, 0), (0.038, 0.08), (0.022, 0.11), (-0.022, 0.11), (-0.038, 0.08)], 0.03, on(x, y, t) @ o.rot("X", -12))
        else:
            o.slab(p("Wall"), [(-0.03, -0.01), (0.03, -0.01), (0.03, 0.06), (0.0, 0.09), (-0.03, 0.06)], 0.02, on(x, y, t) @ o.rot("Y", 7 * (-1) ** i))
    # cornes géantes qui encadrent l'île
    for s in (-1, 1):
        q = [(0.93, 0.08, -0.06), (1.12, 0.1, 0.16), (1.22, 0.12, 0.44), (1.2, 0.12, 0.72), (1.08, 0.1, 0.96), (0.9, 0.06, 1.12)]
        r = [0.16, 0.145, 0.12, 0.09, 0.055, 0.006]
        horn = p("Rock")
        for i in range(5):
            o.rod(horn if i < 3 else p("Trim"), V((s * q[i][0], *q[i][1:])), V((s * q[i + 1][0], *q[i + 1][1:])), r[i], r[i + 1], 7)
            if i < 4:
                o.disc(p("Trim"), (s * q[i + 1][0], *q[i + 1][1:]), V((s * (q[i + 1][0] - q[i][0]), 0, q[i + 1][2] - q[i][2])), r[i + 1] * 1.16, 0.035, 7)
    for x, y, h, w, tilt in ((-0.3, 0.1, 0.86, 0.075, 14), (0.34, 0.0, 0.78, 0.065, -12), (-0.82, 0.0, 0.98, 0.06, -8)):
        bat(p("Trim"), w, 0.015, o.T((x, y, h)) @ o.rot("Y", tilt))


# --- Paliers ---------------------------------------------------------------------------------------------------------
# Premier palier, nom, dessin, tour vers la caméra, prise des mains à l'échelle du dessin :
# hauteur du dessous à empoigner, et (écart, profondeur) quand ce n'est pas simplement le bord de devant.
GEARS = [
    (0, "CHAUDRON", chaudron, 0, 0.1, (0.5, -0.54)),  # par les deux pieds de devant
    (10, "CERCUEIL", cercueil, 0, 0.12, None),
    (20, "CLOCHE MAUDITE", cloche, 0, -0.005, None),
    (24, "GRAND ORGUE", orgue, 0, -0.06, None),
    (28, "CORBILLARD", corbillard, 0, 0, None),
    (32, "TRAIN INFERNAL", locomotive, -9, -0.1, None),  # par la voie arrachée avec lui
    (36, "MOULIN HANTÉ", moulin, 0, 0, None),
    (40, "PORTE DES ENFERS", porte, 0, -0.2, None),  # par la dernière marche
    (44, "CATHÉDRALE MAUDITE", cathedrale, 22, -0.32, None),
    (49, "CHÂTEAU DU VAMPIRE", chateau, 0, 0, None),
    (54, "VOLCAN", volcan, 0, 0, None),
    (59, "L'ENFER ENTIER", enfer, 0, -0.05, None),
]
# Nom, puis Main, Trim, Dark, Cloth, Lit : matière principale, métal ou dorures, ombre ou bois, étoffe ou toits, lave ou lumière (et bois du moulin).
PARTS = ("Main", "Trim", "Dark", "Cloth", "Lit", "Wood")
G = "E6B450"  # or
LOOKS = [
    ("CHAUDRON DE FONTE", "6B5E6E", "B9A7B8", "3A3038", "", "FF7A1E"), ("SOUPE DE SORCIÈRE", "5E6B52", "B7C09A", "333A2C", "", "8CFF3A"),
    ("POISON VIOLET", "6A4A86", "C9A8E6", "33214A", "", "C45AFF"), ("SANG DE DRAGON", "8A5048", "E0A892", "3E2422", "", "FF2E2E"),
    ("CHAUDRON DE CUIVRE", "B5673A", "F0B07A", "5A2E1E", "", "3AF0C8"), ("FEU FOLLET", "4E6478", "A9C6DC", "26323E", "", "5AC8FF"),
    ("CHAUDRON DE BRONZE", "9A7A3E", "E8C873", "4A3818", "", "FFD23A"), ("PHILTRE D'AMOUR", "8A4A66", "F0B0C8", "4A2236", "", "FF6AB0"),
    ("CHAUDRON D'ARGENT", "A4ACBA", "EEF2F8", "4E5666", "", "FF7A1E"), ("CHAUDRON D'OR", "E2AE3C", "FFE9A0", "8A5A1A", "", "FF5A1E"),

    ("CERCUEIL DE PIN", "B07A4A", "8A8F98", "", "8E3A3A", "FFC45A"), ("CERCUEIL D'ACAJOU", "7A3B2A", G, "", "B3182A", "FFB23A"),
    ("CROQUE-MORT", "5A4E60", "C3CAD4", "", "6A5A8A", "B48AFF"), ("CERCUEIL DE MARBRE", "E3DCE0", "C9A24A", "", "7A1F33", "FFD98A"),
    ("VERT-DE-GRIS", "4E7A6A", "D9B25A", "", "2E5A4A", "6BFFB0"), ("SARCOPHAGE", "D9B46A", "2A8AA0", "", "F0E3C4", "5AE0FF"),
    ("CERCUEIL D'OS", "E8DCC0", "A88A6A", "", "6A2A2A", "FF8A1E"), ("CERCUEIL DE LA COMTESSE", "8A3A6A", "F0C8D8", "", "F2D8E4", "FF7AC0"),
    ("CERCUEIL DU COMTE", "4A3440", "E8B43C", "", "C4201F", "FF5A3A"), ("CERCUEIL D'OR", "E6B13C", "FFF0B8", "", "7A1FA0", "FFFBE0"),

    ("GLAS DU VILLAGE", "B58A4A", "8A8F98", "6E4A38", "8A4A3A", "FF8A1E"), ("CLOCHE DE FER", "8A8E9A", "C9CED8", "4A4450", "3E5A78", "5AC8FF"),
    ("CLOCHE EMPOISONNÉE", "5E9A86", "D9B25A", "4E4238", "5A4480", "8CFF5A"), ("BOURDON D'OR", "E8B43C", "FFE9A0", "7A3A32", "A3203A", "FF5A1E"),

    ("ORGUE DE L'OPÉRA", "7A4030", G, "2E1814", "B01E32", "FF9A2E"), ("ORGUE D'ARGENT", "565A7A", "D3DAE8", "262A40", "3A5AB8", "7AC8FF"),
    ("ORGUE DES SPECTRES", "3E6A62", "B8E0C8", "1E3632", "2E8A6A", "7CFFB2"), ("ORGUE DU DIABLE", "8E1F2A", "FFCE4A", "2E1018", "6A2A8E", "FF5A1E"),

    ("CORBILLARD", "5A4658", "C3CAD4", "2E2430", "8A7AA0", "FFC45A"), ("CARROSSE DE SANG", "8E1F2A", G, "3E161A", "E8DCC0", "FFB23A"),
    ("CARROSSE DES BRUMES", "5A7A8A", "DCE8EE", "2E404A", "3A5A9A", "7FE0FF"), ("CARROSSE CITROUILLE", "E0782A", "FFD27A", "5A3A1E", "4E8A3A", "FFE05A"),

    ("TRAIN FANTÔME", "5E7A78", "CFE0D8", "303C3E", "8FB0A8", "7CFFD0"), ("TRAIN INFERNAL", "8E1F24", "E0AC45", "3B343C", "C7432E", "FF8A1E"),
    ("EXPRESS DE MINUIT", "2E4488", "E0C06A", "262A40", "4F7BDA", "FFD23A"), ("LOCOMOTIVE D'OR", "E2AE3C", "FFF0B8", "6A3A1E", "C4201F", "FF5A1E"),

    ("VIEUX MOULIN", "8E8A86", "B98A45", "4A3A34", "D8CBB0", "FFB347", "8A6A4A"), ("MOULIN EN FLAMMES", "8A6A66", "D9A24A", "4A2E2A", "B3302A", "FF7A1E", "9A5234"),
    ("MOULIN DES SORCIÈRES", "6E6A8A", "C9B25A", "3A3248", "6A3A9A", "8CFF5A", "5E5470"), ("MOULIN D'OS", "E8DCC0", "C98B4A", "6A4A3A", "8E1F2A", "FF5A3A", "C9B08A"),

    ("PORTE DES ENFERS", "8A6A78", G, "4A3A42", "A81E2A", "FF7418"), ("PORTE DES ÂMES", "6A8A92", "D3E4E8", "36484E", "2E5AA0", "5AE0FF"),
    ("PORTE DU POISON", "7A8A5E", "D9C45A", "3E4630", "5A2E8E", "8CFF3A"), ("PORTE DU NÉANT", "7A5AA8", "F0C8FF", "3A2A5A", "4A2AA0", "D05AFF"),

    ("CATHÉDRALE MAUDITE", "9A8894", G, "54424C", "5E4A78", "FF9A2E"), ("CATHÉDRALE DES ROSES", "D8A8A0", G, "7A4A4E", "A3203A", "FFC45A"),
    ("CATHÉDRALE DE GIVRE", "B8CCDC", "F0F6FF", "5A7088", "3F6FB0", "7FE0FF"), ("CATHÉDRALE DES OMBRES", "5E5274", "C9B8E8", "30283E", "6A3AA0", "D05AFF"),
    ("CATHÉDRALE D'IVOIRE", "F0E6D0", "FFCE4A", "9A7A5A", "8E1F2A", "FF7A1E"),

    ("CHÂTEAU DU VAMPIRE", "8E7F9C", G, "54424C", "A3203A", "FFB23A"), ("CHÂTEAU DES BRUMES", "9AA8B4", "D9E4EC", "4E5C68", "35608E", "FFE07A"),
    ("CHÂTEAU DES SORCIÈRES", "7E8A6E", "E0C45A", "46503E", "5A2E8E", "8CFF5A"), ("CHÂTEAU DE SANG", "B85A54", "FFCE4A", "5A2A2E", "7A1A3A", "FFD23A"),
    ("CHÂTEAU DE DRACULA", "EDE4E0", G, "6A4E5A", "C4201F", "FF5A2E"),

    ("VOLCAN", "7A5E5E", "E0523A", "4A3C44", "2E2226", "FF7418"), ("VOLCAN DE SOUFRE", "9A8A5E", "FFE05A", "5A4E3A", "3A2E22", "FFC81E"),
    ("VOLCAN BLEU", "5E6E8A", "9AE0FF", "38465A", "1E2838", "3AA8FF"), ("VOLCAN TOXIQUE", "6A7A5E", "D05AFF", "3E4A3A", "26301E", "7CFF3A"),
    ("VOLCAN D'OBSIDIENNE", "5E4E70", "F0B8FF", "342A40", "1E1626", "FF3A2E"),

    ("L'ENFER ENTIER", "7A5A5E", G, "4A3840", "A3203A", "FF7A1E"),
]
EXTRA = {"Bone": "F3E6CC", "Rock": "5E4850", "Wall": "A08C9A"}  # os et ivoire partout pareils ; roche et murs de l'Enfer entier
n.FINISH.update({**{c: (0, 0.85, False) for c in ("Bone", "Wood", "Rock", "Wall")}, "Hot": (0, 0.5, True)})
EDGE = (0.3, 2.05)  # hauteur du bord empoigné, accroupi puis debout (personnage de taille 1)


def tint(tier: int, color: str) -> str:
    return EXTRA.get(color) or LOOKS[tier][1 + PARTS.index(color)]


def shape(tier: int) -> int:
    return sum(x[0] <= tier for x in GEARS) - 1


def size(tier: int) -> float:
    """Plus grande dimension de la charge, en studs."""
    k = shape(tier)
    first, after = GEARS[k][0], GEARS[k + 1][0] if k + 1 < len(GEARS) else 60
    t = (tier - first) / max(1, after - 1 - first)
    return FIRST * (LAST / FIRST) ** (k / (len(GEARS) - 1)) * (1 + GROW * t)


def build():
    """{rang : (objets, coin bas, coin haut)} des douze objets, tournés vers la caméra."""
    built, heavy = {}, []
    for i, (_, name, draw, turn, *_) in enumerate(GEARS):
        parts = {}
        draw(lambda color, flat=False: parts.setdefault((color, flat), bmesh.new()))
        objs = [g.finish(f"Inferno_Gear{i:02d}", c, parts.get((c, False)) or bmesh.new(), parts.get((c, True))) for c in sorted({c for c, _ in parts})]
        for x in objs:
            x.data.transform(o.rot("Z", turn))
        co = [v.co for x in objs for v in x.data.vertices]
        low, high = (V([f(v[k] for v in co) for k in range(3)]) for f in (min, max))
        load = sum(map(relief.tris, objs))
        built[i] = (objs, low, high)
        for t in range(GEARS[i][0], GEARS[i + 1][0] if i + 1 < len(GEARS) else 60):
            for c, _ in parts:
                assert tint(t, c), f"palier {t + 1} : il manque la couleur {c}"
            s, at, _ = place(built, t)
            assert at.z + low.z * s > -0.05, f"palier {t + 1} : soulevé, {name} reste enfoncé de {-(at.z + low.z * s):.1f} studs"
            assert at.y + high.y * s < 60, f"palier {t + 1} : {name} touche le muret"
        detail = ", ".join(f"{x.name[14:]} {relief.tris(x)}" for x in objs)
        print(f"{i:2d} {name:20s} {load} triangles ({detail}), {high.x - low.x:.2f} x {high.y - low.y:.2f} x {high.z - low.z:.2f}")
        heavy += [f"{name} : {load} triangles"] * (load > MAX_TRIS)
    assert not heavy or "--preview" in sys.argv, f"{MAX_TRIS} au plus : {heavy}"
    if heavy:
        print("TROP LOURD :", heavy)
    return built


# --- Aperçu ----------------------------------------------------------------------------------------------------------
def show(built, tier: int, m):
    for x in built[shape(tier)][0]:
        color = x.name[len("Inferno_Gear00"):]
        g.copy(x, m, color, tint(tier, color))


def place(built, tier: int, up: float = 1.0):
    """(échelle, décalage) de l'objet et place de la main droite ; up : 0 accroupi, 1 debout."""
    i, k = shape(tier), body(tier)
    objs, low, high = built[i]
    s = size(tier) / max(high - low)
    under, hold = GEARS[i][4:]
    cx = (low.x + high.x) / 2
    near = min(v.co.y for x in objs for v in x.data.vertices if abs(v.co.x - cx) * s < 1.7 * k)  # ce qui est devant le joueur
    edge = (EDGE[0] + (EDGE[1] - EDGE[0]) * up) * k
    at = V((-cx * s, 0.68 * k - near * s, edge - under * s))
    hand = V((hold[0] * s, hold[1] * s + at.y, edge)) if hold else V((1.25 * k, 0.95 * k, edge - 0.12 * k))
    return s, at, hand


def pose(built, tier: int, m=o.I, up: float = 1.0):
    """Le palier monté : l'objet et le personnage vu de dos, mains dessous. Renvoie (largeur, haut)."""
    i, k = shape(tier), body(tier)
    _, low, high = built[i]
    s, at, hand = place(built, tier, up)
    show(built, tier, m @ o.T(at) @ Matrix.Scale(s, 4))
    bm = bmesh.new()
    hip = V((0, -0.75 * (1 - up), 1.25 + 0.75 * up)) * k
    neck = V((0, -0.75 + 0.95 * 1, 1.25 + 1.75)) * k if up < 1 else V((0, 0, 4)) * k
    o.feather(bm, hip, neck, 2 * k, 1 * k, (1, 0, 0))
    lean = (neck - hip).normalized()
    head = neck + (lean + V((0, 0, 1))).normalized() * 0.64 * k
    o.box(bm, head, (1.2 * k, 1.2 * k, 1.2 * k))
    for e in (-1, 1):
        foot = V((e * 0.55, 0, 0)) * k
        top = hip + V((e * 0.52 * k, 0, 0))
        knee = V((e * 0.8, 0.35, 1.45)) * k if up < 1 else (foot + top) / 2
        o.feather(bm, top, knee, 0.92 * k, 0.95 * k, (1, 0, 0))
        o.feather(bm, knee, foot, 0.88 * k, 0.9 * k, (1, 0, 0))
        shoulder = neck + V((e * 1.42 * k, 0, 0)) - lean * 0.35 * k
        o.feather(bm, shoulder, V((e * hand.x, hand.y, hand.z)), 0.76 * k, 0.76 * k, (1, 0, 0))
    n.solid("joueur", bm, "C2C6D0", m)
    return (high.x - low.x) * s, at.z + high.z * s


def studio(width: int, height: int):
    """Lumière de l'Inferno : ciel rouge sombre, lune froide derrière la caméra, lueur de lave par-dessous."""
    scene = n.studio(width, height)
    bg = scene.world.node_tree.nodes["Background"].inputs
    bg[0].default_value, bg[1].default_value = (0.2, 0.065, 0.045, 1), 1.0
    for x in [x for x in scene.objects if x.type == "LIGHT"]:
        bpy.data.objects.remove(x)
    for angle, energy, color in (((48, 0, -34), 3.4, (1, 0.88, 0.8)), ((62, 0, 55), 1.3, (1, 0.62, 0.42)), ((160, 0, 0), 0.9, (1, 0.35, 0.12))):
        sun = bpy.data.objects.new("s", bpy.data.lights.new("s", "SUN"))
        sun.data.energy, sun.data.color, sun.rotation_euler = energy, color, [math.radians(a) for a in angle]
        scene.collection.objects.link(sun)


def label(s: str, at, size_: float):
    bm = bmesh.new()
    o.text(bm, s, at, size_, 0.01)
    n.solid("nom", bm, "FFE3C0")


def view_60(built, path: str, first: int = 0, last: int = 60, cols: int = 10):
    """Les paliers first à last, chacun cadré comme si la caméra reculait, avec son nom."""
    cell, tall = 10.0, 11.4
    rows = math.ceil((last - first) / cols)
    back = V((-0.3, -1, 0.34)).normalized()
    right = V((0, 0, 1)).cross(back).normalized()
    up = back.cross(right)
    face = Matrix((right, -back, up)).transposed().to_4x4()
    for tier in range(first, last):
        j = tier - first
        cell_at = o.T(right * (j % cols) * cell - up * (j // cols) * tall - back * 90 * (j // cols))
        s, at, _ = place(built, tier)
        span = [at + v.co * s for x in built[shape(tier)][0] for v in x.data.vertices] + [V((0, 0, 0)), V((0, 0, 5.4 * body(tier)))]
        us, vs = [q.dot(right) for q in span], [q.dot(up) for q in span]
        fit = min(9.4 / (max(us) - min(us)), 9.4 / (max(vs) - min(vs)))
        pose(built, tier, cell_at @ o.T(-right * (max(us) + min(us)) / 2 * fit - up * min(vs) * fit) @ Matrix.Scale(fit, 4))
        name = bmesh.new()
        o.text(name, f"{tier + 1}. {LOOKS[tier][0]}", (0, 0, -0.85), 0.66, 0.01)
        n.solid("nom", name, "FFE3C0", cell_at @ o.T(back * 25) @ face)
    studio(2400, round(2400 * (rows * tall) / (cols * cell)))
    mid = right * cell * (cols - 1) / 2 + up * (4.4 - tall * (rows - 1) / 2)
    n.shot(path, mid + back * 400, mid, ortho=cell * cols)


def view_formes(built, path: str):
    """Les douze objets, de près et sans personnage."""
    for j, i in enumerate(built):
        _, low, high = built[i]
        s = 2.5 / max(high - low)
        x, z = (j % 4) * 3.1, -(j // 4) * 3.2
        show(built, GEARS[i][0], o.T((x - (low.x + high.x) / 2 * s, 0, z - low.z * s)) @ Matrix.Scale(s, 4))
        label(f"{GEARS[i][0] + 1}. {GEARS[i][1]}", (x, -3, z - 0.5 + 3 * 0.32), 0.19)
    studio(2400, 1870)
    n.shot(path, (4.65, -50, -2.1 + 16), (4.65, 0, -2.1), ortho=12.7)


def view_echelle(built, path: str):
    """La première de chaque forme, à la même échelle."""
    at = 0.0
    for i in built:
        half = max(size(GEARS[i][0]) / 2, 3.2)
        at += half + 1.2
        pose(built, GEARS[i][0], o.T((at, 0, 0)))
        at += half + 1.2
    studio(2400, 1040)
    n.shot(path, (at / 2, -500, 130), (at / 2, 0, 20), ortho=at + 3)


def view_forme(built, path: str, i: int):
    """Une charge seule, de près."""
    _, low, high = built[i]
    show(built, GEARS[i][0], o.I)
    mid = (low + high) / 2
    studio(1000, 1000)
    n.shot(path, mid + V((0, -50, 16)), mid, ortho=max(high - low) * 1.12)


def pose_high(built, tier: int) -> float:
    s, at, _ = place(built, tier)
    return at.z + built[shape(tier)][2].z * s


def view_jeu(built, path: str, tier: int, up: float = 1.0, close: bool = False):
    """Comme en jeu : caméra dans le dos du joueur, dalles de basalte, lave sous l'objet, muret à 61 studs, ciel rouge."""
    wide, high = pose(built, tier, up=up)
    rng = random.Random(4)
    _, low, top = built[shape(tier)]
    s, at, _ = place(built, tier)
    front, deep = at.y + low.y * s, (top.y - low.y) * s
    ground, mur, ember, rows, cracks = (bmesh.new() for _ in range(5))
    o.lathe(ground, [(-0.02, 0), (-0.02, 61), (-0.6, 61), (-0.6, 0)], segs=64)
    for a, r in [(rng.uniform(0, 360), rng.uniform(12, 50)) for _ in range(16)]:  # fissures du sol
        d = V((math.cos(math.radians(a)), math.sin(math.radians(a))))
        t = V((-d.y, d.x))
        o.crack(cracks, [d * (r + 3 * j) + t * rng.uniform(-1.6, 1.6) for j in range(5)], 0.7, 0.1, 0.01)
    hole = [(rng.uniform(0.9, 1.12) * wide * 0.52 * math.cos(2 * math.pi * j / 22), front + deep / 2 + rng.uniform(0.9, 1.12) * (deep * 0.53) * math.sin(2 * math.pi * j / 22))
            for j in range(22)]
    cracks.faces.new([cracks.verts.new((x, y, 0.02)) for x, y in hole])
    n.ring(mur, 0, 12, 61, 63, 48)
    n.ring(ember, 12, 12.5, 60.9, 63.1, 48)
    for j in range(6):
        n.ring(rows, 12 + 4 * j, 14.6 + 4 * j, 64 + 4.4 * j, 69 + 4.4 * j, 48)
    for bm, hexa in ((ground, "4A3E3E"), (mur, "2A2230"), (rows, "3A2A2C")):
        n.solid("decor", bm, hexa)
    for bm in (cracks, ember):
        obj = relief.finish("lave", bm, 0)
        obj.data.materials.append(n.material("Hot", "FF5A14"))
    glow = bpy.data.objects.new("lueur", bpy.data.lights.new("lueur", "AREA"))
    glow.data.energy, glow.data.color, glow.data.size = 60 * wide * wide, (1, 0.35, 0.08), wide * 0.7
    glow.location, glow.rotation_euler = (0, front + deep / 2, 0.1), (math.pi, 0, 0)
    bpy.context.scene.collection.objects.link(glow)
    high = pose_high(built, tier)  # même cadrage, accroupi ou debout
    far = max(13, 1.3 * max(wide * 0.75, high))
    studio(1400, 788)
    n.shot(path, (-far * 0.3, -far, high * 0.5 + far * 0.3), (0, front * 0.6, high * 0.46), 27)
    if close:
        n.shot(path, V((-10.5, -5.5, 4.2)) * body(tier), V((0, 0.9, 2.5)) * body(tier), 32)


def preview(built, folder: str, view: str):
    """view : 60, f1 à f6 (dix paliers en grand), formes, echelle, forme<n> (une charge, n = rang dans GEARS), jeu<palier> (debout), bas<palier> (accroupi), prise<palier> (les mains, de près)."""
    path = os.path.join(folder, f"inferno_{view}.png")
    if view[0] == "f" and view[1:].isdigit():
        view_60(built, path, 10 * int(view[1:]) - 10, 10 * int(view[1:]), 5)
    elif view.startswith("jeu"):
        view_jeu(built, path, int(view[3:]) - 1)
    elif view.startswith("bas"):
        view_jeu(built, path, int(view[3:]) - 1, 0.0)
    elif view.startswith("prise"):
        view_jeu(built, path, int(view[5:]) - 1, close=True)
    elif view[:5] == "forme" and view[5:].isdigit():
        view_forme(built, path, int(view[5:]))
    else:
        {"60": view_60, "formes": view_formes, "echelle": view_echelle}[view](built, path)


def export(built):
    """Un objet tous les 4 studs sur X dans le fichier : le script de pose en déduit si l'import a tout retourné."""
    objs = []
    for i, (group, *_) in built.items():
        for x in group:
            x.hide_render = False
            x.location = (4 * i, 0, 0)
            objs.append(x)
    relief.export(objs, os.path.join(HERE, "entrainement_Inferno.fbx"))


if __name__ == "__main__":
    assert len(LOOKS) == 60 and all(len(x) == 6 + (GEARS[shape(t)][2] is moulin) for t, x in enumerate(LOOKS)), "il faut 60 aspects de 5 couleurs"
    bpy.ops.wm.read_factory_settings(use_empty=True)
    made = build()
    sizes = [size(t) for t in range(60)]
    print("tailles :", ", ".join(f"{x:.1f}" for x in sizes))
    assert all(a < b for a, b in zip(sizes, sizes[1:])), "chaque palier doit être plus gros que le précédent"
    if "--preview" in sys.argv:
        preview(made, *sys.argv[sys.argv.index("--preview") + 1:][:2])
    else:
        export(made)
