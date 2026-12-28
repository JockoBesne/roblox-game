# Les objets de l'arène libre Gladiateur (#224), un par palier. Montage, couleurs, planches et export : entrainement_gladiator.py.
# Repère : z vers le haut, face visible vers -Y (la caméra du jeu, derrière le joueur) ; environ 2 de large.
# p(couleur) donne le maillage de cette couleur (PARTS et EXTRA dans entrainement_gladiator.py) ; p(couleur, True) : faces à plat, sans
# arêtes marquées.
import math
import os
import random
import sys
from contextlib import contextmanager

import bmesh
from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import entrainement_neon as n  # noqa: E402
import objets as o  # noqa: E402
import relief  # noqa: E402


# --- Outils ----------------------------------------------------------------------------------------------------------
def revolve(bm, section, m=o.I, segs: int = 24):
    """Anneau plein : section fermée [(z, r)] tournée autour de Z."""
    loops = [[bm.verts.new(m @ Vector((r * math.cos(a), r * math.sin(a), z))) for a in (2 * math.pi * k / segs for k in range(segs))]
             for z, r in section]
    for a, b in zip(loops, loops[1:] + loops[:1]):
        for k in range(segs):
            bm.faces.new((a[k], b[k], b[(k + 1) % segs], a[(k + 1) % segs]))


def wall(bm, plan, low, high, thick: float, m=o.I):
    """Paroi courbe : suit plan [(x, y)] de z = low[i] à high[i], épaissie vers l'intérieur (la gauche du tracé)."""
    pts = [Vector(q) for q in plan]
    rings = []
    for i, q in enumerate(pts):
        d = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
        q2 = q + Vector((-d.y, d.x)) * thick
        rings.append([(q.x, q.y, low[i]), (q.x, q.y, high[i]), (q2.x, q2.y, high[i]), (q2.x, q2.y, low[i])])
    o.loft(bm, rings, m)


def panel(bm, outline, m=o.I):
    """Face seule, tournée vers -Y (contour (u, v) dans le sens inverse des aiguilles) : à dessiner dans un calque à plat."""
    bm.faces.new([bm.verts.new(m @ Vector((u, 0, v))) for u, v in outline])


def arch(w: float, h: float, steps: int = 4):
    """Contour d'une baie en plein cintre, posée sur v = 0."""
    r = w / 2
    return [(-r, 0), (r, 0)] + [(r * math.cos(math.pi * i / steps), h - r + r * math.sin(math.pi * i / steps)) for i in range(steps + 1)]


def chain(bm, p0, p1, pitch: float, m=o.I):
    """Chaîne tendue, maillons légers (36 triangles)."""
    p0, p1 = Vector(p0), Vector(p1)
    count = max(2, round((p1 - p0).length / pitch))
    step = (p1 - p0) / count
    turn = step.to_track_quat("Z", "Y").to_matrix().to_4x4()
    for i in range(count):
        o.band(bm, 0.22 * pitch, 0.64 * pitch, 0.14 * pitch,
               m @ o.T(p0 + step * (i + 0.5)) @ turn @ o.rot("Z", 90 * (i % 2)) @ o.rot("X", 90), 6, 3)


def column(p, at, h: float, r: float, segs: int = 6, m=o.I, caps: bool = True):
    x, y, z = at
    o.rod(p("Main"), m @ Vector((x, y, z)), m @ Vector((x, y, z + h)), r, r * 0.85, segs)
    if not caps:
        return
    o.box(p("Main"), (x, y, z + h - r * 0.4), (r * 2.8, r * 2.8, r * 0.8), m)
    o.box(p("Main"), (x, y, z + r * 0.4), (r * 2.8, r * 2.8, r * 0.8), m)


# --- Charges ---------------------------------------------------------------------------------------------------------
def amphore(p):
    prof = [(0, 0.12), (0.05, 0.12), (0.1, 0.07), (0.24, 0.18), (0.44, 0.31), (0.62, 0.35), (0.76, 0.31), (0.87, 0.18), (0.93, 0.115), (1.14, 0.1)]
    o.lathe(p("Main"), [(0, 0)] + prof + [(1.14, 0)], segs=18)
    o.lathe(p("Trim"), [(1.12, 0), (1.12, 0.12), (1.16, 0.165), (1.21, 0.165), (1.21, 0.11), (1.13, 0.08), (1.13, 0)], segs=18)

    def radius(z):
        return o.lerp(prof, z)

    def stripe(color, z0, z1):
        revolve(p(color), [(z0, radius(z0) + 0.012), (z1, radius(z1) + 0.012), (z1, radius(z1) - 0.03), (z0, radius(z0) - 0.03)], segs=18)

    for z0, z1 in ((0.13, 0.19), (0.44, 0.47), (0.7, 0.73)):
        stripe("Dark", z0, z1)
    stripe("Cloth", 0.47, 0.7)
    for k in range(9):  # frise de vagues carrées
        turn = o.rot("Z", 40 * k)
        for (x, z, w, h) in ((-0.045, 0.585, 0.025, 0.14), (0.0, 0.645, 0.11, 0.025), (0.05, 0.6, 0.025, 0.09), (0.02, 0.565, 0.05, 0.025), (0.06, 0.525, 0.13, 0.025)):
            o.box(p("Dark"), (x, -radius(z) - 0.012, z), (w, 0.02, h), turn)
    for s in (-1, 1):
        o.tine(p("Trim"), (s * 0.09, 0, 1.06), (s * 0.24, 0, 1.12), (s * 0.34, 0, 1.03), (s * 0.35, 0, 0.88), (s * 0.27, 0, 0.74), r0=0.035, r1=0.035, segs=6)


def casque(p):  # casque de gladiateur : large rebord, grille d'un seul tenant (pas d'yeux), crinière
    ov = Matrix.Diagonal((0.94, 1.06, 1, 1))
    o.lathe(p("Main"), [(0.0, 0), (0.0, 0.5), (0.2, 0.485), (0.36, 0.4), (0.47, 0.25), (0.51, 0)], ov, 18)
    revolve(p("Trim"), [(0.0, 0.49), (0.075, 0.53), (0.1, 0.5)], ov, 18)
    revolve(p("Main"), [(0.05, 0.47), (0.0, 0.6), (-0.06, 0.72), (-0.1, 0.72), (-0.04, 0.6), (0.0, 0.47)], ov, 22)
    revolve(p("Trim"), [(-0.05, 0.7), (-0.05, 0.75), (-0.12, 0.75), (-0.12, 0.7)], ov, 22)

    def round_(a0, a1, r, k=8):
        return [(0.94 * r * math.cos(math.radians(a0 + (a1 - a0) * i / k)), 1.06 * r * math.sin(math.radians(a0 + (a1 - a0) * i / k))) for i in range(k + 1)]

    def plate(color, a0, a1, z0, z1, r0, r1, thick=0.05, k=8):  # paroi évasée entre deux arcs
        low, high = round_(a0, a1, r0, k), round_(a0, a1, r1, k)
        rings = [[(*lo, z0), (*hi, z1), (hi[0] * (1 - thick / r1), hi[1] * (1 - thick / r1), z1), (lo[0] * (1 - thick / r0), lo[1] * (1 - thick / r0), z0)]
                 for lo, hi in zip(low, high)]
        o.loft(p(color), rings)

    plate("Main", -178, -2, -0.92, -0.42, 0.44, 0.5)  # joues
    plate("Dark", -174, -6, -0.44, 0.0, 0.45, 0.46, k=10)  # ombre derrière la grille
    for i in range(13):  # barreaux
        a = math.radians(-168 + 13 * i)
        x, y = 0.94 * 0.49 * math.cos(a), 1.06 * 0.49 * math.sin(a)
        o.rod(p("Trim"), (x, y, -0.45), (x, y, 0.0), 0.019, 0.019, 4)
    plate("Trim", -176, -4, -0.25, -0.2, 0.505, 0.505, k=10)
    plate("Trim", -178, -2, -0.46, -0.4, 0.51, 0.515, k=10)
    plate("Trim", -178, -2, -0.96, -0.89, 0.45, 0.455)
    o.tine(p("Trim"), (0, -0.54, -0.42), (0, -0.51, -0.65), (0, -0.48, -0.92), r0=0.035, r1=0.03, segs=5)  # arête du milieu
    for s in (-1, 1):
        for i, z in enumerate((-0.56, -0.67, -0.78)):  # trous d'aération
            for a in (-64, -46, -28)[: 3 - (i == 2)]:
                r = 0.5 + (z + 0.42) * 0.12
                ang = math.radians(-90 + s * (90 + a))
                d = Vector((0.94 * math.cos(ang), 1.06 * math.sin(ang), 0))
                o.disc(p("Dark"), d * r + Vector((0, 0, z)), (d.x, d.y, -0.27), 0.024, 0.02, 6)
    plate("Main", 8, 172, -0.42, 0.0, 0.62, 0.48)  # couvre-nuque
    plate("Trim", 8, 172, -0.46, -0.4, 0.635, 0.62)
    k = 20
    arc = [math.radians(232 - 212 * i / k) for i in range(k + 1)]  # de la nuque au front
    low = [(0.52 * math.cos(a), 0.06 + 0.44 * math.sin(a)) for a in arc]
    mid = [(0.63 * math.cos(a), 0.08 + 0.58 * math.sin(a)) for a in arc]
    high = [((1.0 if i % 2 else 0.94) * math.cos(a), 0.12 + (1.0 if i % 2 else 0.94) * math.sin(a)) for i, a in enumerate(arc)]
    for color, inner, outer, thick, top in (("Trim", low, mid, 0.13, 0.13), ("Cloth", mid, high, 0.19, 0.1)):
        o.loft(p(color), [[(-thick / 2, -u0, v0), (-top / 2, -u1, v1), (top / 2, -u1, v1), (thick / 2, -u0, v0)]
                          for (u0, v0), (u1, v1) in zip(inner, outer)])
    for s in (-1, 1):  # rosaces des tempes
        o.disc(p("Trim"), (s * 0.47, -0.05, 0.2), (s, -0.1, 0.25), 0.1, 0.06, 10)
        o.disc(p("Cloth"), (s * 0.495, -0.052, 0.207), (s, -0.1, 0.25), 0.05, 0.05, 8)


def char(p):  # char de course, vu de côté : l'avant à droite
    for y in (-0.52, 0.52):
        m = o.T((-0.08, y, 0.46)) @ o.rot("X", 90)
        o.band(p("Dark"), 0.4, 0.4, 0.07, m, 18, 4)
        o.band(p("Trim"), 0.45, 0.45, 0.045, m, 18, 4)
        for i in range(8):
            a = math.pi * i / 4
            o.rod(p("Trim" if i % 2 else "Dark"), m @ Vector((0.06 * math.cos(a), 0.06 * math.sin(a), 0)), m @ Vector((0.39 * math.cos(a), 0.39 * math.sin(a), 0)), 0.03, 0.024, 4)
        o.lathe(p("Trim"), [(-0.09, 0), (-0.09, 0.07), (0.05, 0.1), (0.09, 0.06), (0.09, 0)], m, 8)
    o.rod(p("Dark"), (-0.08, -0.52, 0.46), (-0.08, 0.52, 0.46), 0.035, 0.035, 6)
    o.box(p("Dark"), (0, 0, 0.55), (0.98, 0.76, 0.06))
    k = 12
    plan, high = [], []
    for i in range(k + 1):  # caisse en U : basse à l'arrière, haute devant
        a = math.radians(-125 + 250 * i / k)
        plan.append((0.5 * math.cos(a) + (0.06 if abs(i - k / 2) < 4 else 0), 0.4 * max(-1, min(1, 1.15 * math.sin(a)))))
        high.append(0.8 + 0.5 * max(0, math.cos(a * 0.62)) ** 2)
    wall(p("Main"), plan, [0.55] * (k + 1), high, 0.045)
    rail = [Vector((x, y, h + 0.015)) for (x, y), h in zip(plan, high)]
    o.tine(p("Trim"), *rail, r0=0.032, r1=0.032, segs=5)
    o.tine(p("Trim"), *[Vector((x * 1.02, y * 1.02, 0.6)) for x, y in plan], r0=0.028, r1=0.028, segs=4)
    for s in (-1, 1):  # soleil d'or sur le flanc
        c = Vector((0.12, s * 0.4, 0.87))
        o.disc(p("Cloth"), c, (0, s, 0), 0.15, 0.05, 12)
        o.disc(p("Trim"), c, (0, s, 0), 0.075, 0.09, 8)
        for i in range(8):
            a = math.pi * i / 4
            d = Vector((math.cos(a), 0, math.sin(a)))
            o.rod(p("Trim"), c + d * 0.09 + Vector((0, s * 0.02, 0)), c + d * 0.2 + Vector((0, s * 0.02, 0)), 0.026, 0.004, 4)
    o.tine(p("Dark"), (0.5, 0, 0.56), (0.92, 0, 0.55), (1.22, 0, 0.72), (1.4, 0, 0.98), r0=0.05, r1=0.035, segs=6)  # timon
    o.tine(p("Dark"), (1.22, -0.42, 0.7), (1.24, -0.2, 0.8), (1.24, 0.2, 0.8), (1.22, 0.42, 0.7), r0=0.035, r1=0.035, segs=5)  # joug
    for at in ((1.41, 0, 1.0), (1.22, -0.44, 0.69), (1.22, 0.44, 0.69)):
        o.ball(p("Trim"), at, 0.055, segs=8, rings=4)
    for y, lean in ((-0.12, -0.3), (0.02, -0.36), (0.16, -0.28)):  # javelots
        base, tip = Vector((0.18, y, 0.6)), Vector((0.18 + lean, y * 1.6, 1.62))
        o.rod(p("Dark"), base, tip, 0.018, 0.018, 4)
        o.rod(p("Trim"), tip, tip + (tip - base).normalized() * 0.17, 0.042, 0.002, 4)
    o.rod(p("Dark"), (-0.36, 0.3, 0.58), (-0.44, 0.32, 1.72), 0.02, 0.018, 5)  # étendard
    o.rod(p("Trim"), (-0.64, 0.32, 1.62), (-0.22, 0.32, 1.62), 0.02, 0.02, 5)
    o.cloth(p("Cloth"), 0.36, 0.52, 0.02, o.T((-0.43, 0.32, 1.61)), 1.5, 0.03, 6, 0.1)
    o.ball(p("Trim"), (-0.44, 0.32, 1.76), 0.05, segs=8, rings=4)


def galere(p):  # galère de combat : éperon de bronze, rames, voile rouge
    st = [(-1.0, 0.05, 0.3, 0.5), (-0.85, 0.15, 0.13, 0.42), (-0.55, 0.22, 0.04, 0.34), (0, 0.25, 0.0, 0.32), (0.5, 0.22, 0.03, 0.34),
          (0.82, 0.13, 0.08, 0.4), (1.0, 0.035, 0.14, 0.48)]  # x, demi-largeur, quille, pont
    rings = []
    for x, w, k, d in st:
        half = [(w, d), (w * 0.97, k + (d - k) * 0.55), (w * 0.6, k + (d - k) * 0.18)]
        rings.append([(x, y, z) for y, z in half] + [(x, 0, k)] + [(x, -y, z) for y, z in reversed(half)])
    o.loft(p("Main"), rings)
    for s in (-1, 1):
        for color, f, r in (("Trim", 1.0, 0.022), ("Cloth", 0.55, 0.026)):  # lisse dorée, préceinte rouge
            o.tine(p(color), *[Vector((x, s * w * 1.02, k + (d - k) * f)) for x, w, k, d in st], r0=r, r1=r, segs=4)
        for i in range(9):
            x = -0.62 + 0.15 * i
            w = o.lerp([(a, b) for a, b, *_ in st], x)
            d = o.lerp([(a, e) for a, _, _, e in st], x)
            o.disc(p("Cloth" if i % 2 else "Trim"), (x, s * (w + 0.025), d + 0.02), (0, s, 0.12), 0.066, 0.03, 8)  # boucliers
            o.disc(p("Trim" if i % 2 else "Dark"), (x, s * (w + 0.045), d + 0.02), (0, s, 0.12), 0.022, 0.03, 5)
            a, b = Vector((x + 0.07, s * w * 0.9, 0.2)), Vector((x - 0.05, s * (w + 0.4), -0.02))
            o.rod(p("Dark"), a, b, 0.011, 0.011, 3)
            o.feather(p("Dark"), b, b + (b - a) * 0.28, 0.055, 0.014, (1, 0, 0))
    for z, l in ((0.13, 0.34), (0.2, 0.24)):  # éperon
        o.tine(p("Trim"), (0.93, 0, z + 0.02), (1.0 + l * 0.6, 0, z), (1.0 + l, 0, z), r0=0.05, r1=0.012, segs=5)
    o.tine(p("Main"), (0.98, 0, 0.44), (1.08, 0, 0.6), (1.04, 0, 0.74), (0.95, 0, 0.76), r0=0.045, r1=0.03, segs=6)  # proue
    for i, (dx, dz) in enumerate(((-0.02, 0.34), (0.06, 0.38), (0.15, 0.38), (0.24, 0.33))):  # poupe en éventail, courbée vers l'avant
        o.tine(p("Trim"), (-0.97, 0, 0.46), (-1.12 + 0.02 * i, 0, 0.62), (-1.09 + dx * 0.6, 0, 0.5 + dz), (-1.0 + dx, 0, 0.54 + dz), r0=0.034, r1=0.014, segs=5)
    o.box(p("Dark"), (0, 0, 0.335), (1.4, 0.36, 0.03))  # pont
    m = o.T((-0.68, 0, 0.38))  # tente du capitaine
    o.slab(p("Cloth"), [(-0.13, 0), (0.13, 0), (0.13, 0.12), (0.08, 0.2), (0, 0.23), (-0.08, 0.2), (-0.13, 0.12)], 0.28, m @ o.rot("Z", 90))
    for y in (-0.145, 0.145):
        o.slab(p("Trim"), [(-0.145, 0.12), (0.145, 0.12), (0.09, 0.215), (0, 0.25), (-0.09, 0.215)], 0.03, m @ o.rot("Z", 90) @ o.T((0, y, 0)))
    o.rod(p("Dark"), (0.05, 0, 0.32), (0.05, 0, 1.36), 0.032, 0.022, 6)  # mât
    yard = o.T((0.05, -0.04, 0)) @ o.rot("Z", -28)  # vergue brassée : la voile se montre à la caméra
    o.rod(p("Dark"), yard @ Vector((-0.56, 0, 1.22)), yard @ Vector((0.56, 0, 1.22)), 0.024, 0.024, 5)
    cols, rows = 6, 5
    for color, x0, x1 in (("Cloth", 0, 2), ("Main", 2, 4), ("Cloth", 4, 6)):  # trois lés, gonflés vers la caméra
        def point(i, j, back):
            u, v = i / cols * 2 - 1, j / rows
            belly = 0.17 * math.sin(math.pi * min(1, v * 0.85 + 0.08)) * (1 - 0.55 * u * u)
            return yard @ Vector((u * (0.5 + 0.04 * v), -belly - 0.02 + back, 1.2 - 0.66 * v - 0.05 * v * (1 - u * u)))
        grid = [[[p(color).verts.new(point(i, j, back)) for i in range(x0, x1 + 1)] for j in range(rows + 1)] for back in (0, 0.02)]
        bm = p(color)
        for j in range(rows):
            for i in range(x1 - x0):
                bm.faces.new((grid[0][j][i], grid[0][j + 1][i], grid[0][j + 1][i + 1], grid[0][j][i + 1]))
                bm.faces.new((grid[1][j][i], grid[1][j][i + 1], grid[1][j + 1][i + 1], grid[1][j + 1][i]))
            for i, turn in ((0, 1), (x1 - x0, -1)):
                q = (grid[0][j][i], grid[1][j][i], grid[1][j + 1][i], grid[0][j + 1][i])
                bm.faces.new(q[::turn])
        for j, turn in ((0, -1), (rows, 1)):
            for i in range(x1 - x0):
                bm.faces.new((grid[0][j][i], grid[1][j][i], grid[1][j][i + 1], grid[0][j][i + 1])[::turn])
    c = yard @ Vector((0, -0.2, 0.9))  # couronne de laurier dorée sur la voile
    for i in range(14):
        a = math.radians(-70 + 320 * i / 13)
        d, t = Vector((math.cos(a), 0, math.sin(a))), Vector((-math.sin(a), 0, math.cos(a)))
        t = t if math.cos(a) > 0 else -t
        rot = o.rot("Z", -28)
        o.rod(p("Trim"), c + rot @ (d * 0.115), c + rot @ (d * 0.15 + t * 0.075), 0.022, 0.004, 4)
    o.cloth(p("Cloth"), 0.2, 0.06, 0.012, o.T((0.16, 0, 1.4)), 1, 0.02, 4)  # flamme


def oval(a: float, r: float, flat: float = 0.84) -> Vector:
    return Vector((r * math.cos(math.radians(a)), flat * r * math.sin(math.radians(a)), 0))


def colisee(p):  # le Colisée, moitié ruiné : grand mur à gauche, anneau intérieur à droite
    bays, h = 30, 0.165
    step = 360 / bays

    def floors(k):  # (étages, rayon) de la travée k ; 270° : face caméra
        a = (k + 0.5) * step
        off = min(abs(a - 172), 360 - abs(a - 172))
        return (4, 1.0) if off < 102 else (3, 1.0) if off < 114 else (2, 1.0) if off < 126 else (2, 0.88)

    for k in range(bays):
        n_, r = floors(k)
        a0, a1, am = k * step, (k + 1) * step, (k + 0.5) * step
        q0, q1 = oval(a0, r), oval(a1, r)
        i0, i1 = oval(a0, 0.8), oval(a1, 0.8)
        o.loft(p("Main"), [[(*q.xy, z) for q in (q0, q1, i1, i0)] for z in (0, n_ * h)])
        mid, d = (q0 + q1) / 2, (q1 - q0)
        w = d.length
        face = o.T(mid) @ o.rot("Z", math.degrees(math.atan2(d.y, d.x)))  # -Y local : vers l'extérieur
        for f in range(n_):
            z = f * h
            if f < 3:
                panel(p("Lit" if f == 0 else "Dark", True), arch(w * 0.56, h * 0.74), face @ o.T((0, -0.004, z + h * 0.06)))
            elif k % 2:
                panel(p("Dark", True), [(-0.03, 0.06), (0.03, 0.06), (0.03, 0.115), (-0.03, 0.115)], face @ o.T((0, -0.004, z)))
            o.box(p("Main"), (0, 0, z + h - 0.012), (w * 1.02, 0.05, 0.024), face)  # corniche
        o.box(p("Main"), (-w / 2, 0, n_ * h / 2), (0.028, 0.045, n_ * h), face)  # pilastre
        if n_ == 4 and k % 3 == 1:  # étendards
            o.box(p("Cloth"), (0, -0.03, 3.05 * h), (w * 0.42, 0.012, h * 1.5), face)
            o.box(p("Trim"), (0, -0.032, 3.82 * h), (w * 0.52, 0.02, 0.016), face)
    ov = Matrix.Diagonal((1, 0.84, 1, 1))
    tiers = [(2 * h, 0.82)]
    for i in range(4):  # gradins
        z, r = 2 * h - 0.065 * i, 0.82 - 0.085 * i
        tiers += [(z, r - 0.085), (z - 0.065, r - 0.085)]
    o.lathe(p("Main"), tiers + [(0.0, 0.48), (0.0, 0.82)], ov, 30)
    o.lathe(p("Cloth"), [(0.03, 0), (0.03, 0.485), (0.075, 0.485), (0.075, 0.455), (0.045, 0.455), (0.045, 0)], ov, 24)
    for i in range(5):  # couloirs sous le sable
        o.box(p("Dark"), (0, -0.2 + 0.1 * i, 0.04), (0.6 - 0.1 * abs(i - 2), 0.03, 0.03))
    o.lathe(p("Main"), [(-0.05, 0), (-0.05, 1.05), (0.0, 1.05), (0.0, 0)], ov, 30)
    rng = random.Random(3)  # les souterrains, arrachés avec lui : une cellule sur trois est éclairée
    for k in range(24):
        q0, q1 = oval(15 * k, 0.97), oval(15 * k + 15, 0.97)
        d, deep = q1 - q0, rng.uniform(0.24, 0.36)
        i0, i1 = q0 * 0.6, q1 * 0.6
        o.loft(p("Dark"), [[(*q.xy, z) for q in (q0, q1, i1, i0)] for z in (-deep, -0.04)])
        if k % 3 == 0:
            face = o.T((q0 + q1) / 2) @ o.rot("Z", math.degrees(math.atan2(d.y, d.x)))
            panel(p("Lit", True), arch(d.length * 0.5, 0.15, 3), face @ o.T((0, -0.004, -0.215)))
            o.box(p("Main"), (0, 0, -0.225), (d.length * 0.62, 0.04, 0.02), face)
    o.lathe(p("Dark"), [(-0.2, 0), (-0.2, 0.62), (-0.1, 0.62), (-0.1, 0)], ov, 16)


# --- Formes ajoutées après la validation des six premières -------------------------------------------------------------
def beam(bm, p0, p1, w: float, m=o.I):
    """Poutre carrée de p0 à p1."""
    p0, p1 = m @ Vector(p0), m @ Vector(p1)
    d = (p1 - p0).normalized()
    o.feather(bm, p0, p1, w, w, (1, 0, 0) if abs(d.x) < 0.8 else (0, 0, 1))


def flame(p, at, h: float, r: float):
    """Flamme : trois langues qui se tordent."""
    x, y, z = at
    for a, k in ((20, 1.0), (140, 0.72), (260, 0.8)):
        d = Vector((math.cos(math.radians(a)), math.sin(math.radians(a)), 0)) * r
        q = Vector((x, y, z))
        o.tine(p("Lit"), q + d * 0.4, q + d * 0.75 + Vector((0, 0, h * 0.45 * k)), q + d * 0.1 + Vector((0, 0, h * k)), r0=r * 0.62, r1=0.004, segs=5)


def coffre(p):  # coffre au butin, ouvert et débordant de pièces
    rng = random.Random(5)
    for y in (-0.5, 0.5):
        o.box(p("Main"), (0, y, 0.31), (1.6, 0.08, 0.62))
    for x in (-0.77, 0.77):
        o.box(p("Main"), (x, 0, 0.31), (0.08, 1.0, 0.62))
    o.box(p("Dark"), (0, 0, 0.05), (1.56, 0.98, 0.1))
    for x in (-0.77, -0.4, 0.4, 0.77):  # ferrures
        o.box(p("Trim"), (x, -0.545, 0.31), (0.1, 0.03, 0.64))
    for z in (0.04, 0.59):
        o.box(p("Trim"), (0, -0.545, z), (1.64, 0.035, 0.08))
        for x in (-0.815, 0.815):
            o.box(p("Trim"), (x, 0, z), (0.035, 1.08, 0.08))
    o.box(p("Trim"), (0, -0.565, 0.47), (0.24, 0.04, 0.26))
    o.disc(p("Dark"), (0, -0.59, 0.5), (0, 1, 0), 0.035, 0.02, 8)
    o.box(p("Dark"), (0, -0.59, 0.44), (0.028, 0.02, 0.1))
    lid = o.T((0, 0.5, 0.62)) @ o.rot("X", -108) @ o.rot("Z", 90)  # u = profondeur (0 à -1), v = bombé

    def curve(r, k=9):
        return [(-0.5 + r * math.cos(math.pi * i / k), 0.82 * r * math.sin(math.pi * i / k)) for i in range(k + 1)]

    o.slab(p("Main"), curve(0.52) + curve(0.45)[::-1], 1.56, lid)
    for x in (-0.76, 0.76):
        o.slab(p("Main"), curve(0.47), 0.05, lid @ o.T((0, x, 0)))
    for x in (-0.77, -0.4, 0.4, 0.77):
        o.slab(p("Trim"), curve(0.55) + curve(0.5)[::-1], 0.1, lid @ o.T((0, x, 0)))
    heap = [(0.4, 1.0), (0.62, 0.94), (0.76, 0.7), (0.87, 0.38), (0.92, 0)]
    o.lathe(p("Trim"), [(0.4, 0)] + heap, Matrix.Diagonal((0.74, 0.46, 1, 1)), 16)
    for _ in range(30):  # pièces
        a, r = rng.uniform(0, 2 * math.pi), math.sqrt(rng.random()) * 0.92
        z = o.lerp(sorted((q, h) for h, q in heap), r)
        tilt = Vector((math.cos(a) * r * 0.6 + rng.uniform(-0.3, 0.3), math.sin(a) * r * 0.6 + rng.uniform(-0.3, 0.3), 1))
        o.disc(p("Trim"), (0.74 * r * math.cos(a), 0.46 * r * math.sin(a), z + 0.015), tilt, 0.062, 0.022, 7)
    m = o.T((-0.34, -0.14, 0.82)) @ o.rot("X", 22) @ o.rot("Y", -14)  # couronne
    revolve(p("Trim"), [(0, 0.17), (0.1, 0.185), (0.1, 0.16), (0, 0.145)], m, 12)
    for k in range(6):
        a = math.pi * k / 3
        o.tine(p("Trim"), m @ Vector((0.17 * math.cos(a), 0.17 * math.sin(a), 0.08)), m @ Vector((0.2 * math.cos(a), 0.2 * math.sin(a), 0.24)), r0=0.045, r1=0.008, segs=4)
        o.ball(p("Lit" if k % 2 else "Cloth"), m @ Vector((0.19 * math.cos(a + 0.5), 0.19 * math.sin(a + 0.5), 0.05)), 0.03, segs=6, rings=3)
    m = o.T((0.36, 0.0, 0.8)) @ o.rot("Y", 16)  # coupe
    o.lathe(p("Trim"), [(0, 0), (0, 0.11), (0.03, 0.1), (0.06, 0.03), (0.17, 0.03), (0.22, 0.12), (0.38, 0.16), (0.38, 0.13), (0.26, 0.09), (0.25, 0)], m, 10)
    for x, y, z, r in ((0.05, -0.3, 0.72, 0.075), (0.56, -0.2, 0.66, 0.06), (-0.6, -0.22, 0.62, 0.065), (0.12, 0.1, 0.93, 0.07), (-0.08, -0.12, 0.88, 0.055)):  # gemmes
        o.ball(p("Lit"), (x, y, z), (r, r, r * 0.8), segs=6, rings=4)
    o.cloth(p("Cloth"), 0.34, 0.42, 0.025, o.T((0.6, -0.58, 0.68)), 1.5, 0.03, 7, 0.08)  # velours qui dépasse
    o.box(p("Cloth"), (0.6, -0.46, 0.67), (0.34, 0.26, 0.03))
    for s in (-1, 1):  # anses
        o.band(p("Trim"), 0.11, 0.13, 0.035, o.T((s * 0.87, 0, 0.42)) @ o.rot("Y", 90), 8, 4)


def catapulte(p):  # onagre armé, boulet en feu dans la cuillère
    for s in (-1, 1):
        beam(p("Main"), (-1.0, s * 0.34, 0.32), (1.0, s * 0.34, 0.32), 0.11)
        beam(p("Main"), (0.3, s * 0.34, 0.3), (0.3, s * 0.34, 1.14), 0.12)
        beam(p("Main"), (0.92, s * 0.34, 0.36), (0.34, s * 0.34, 1.0), 0.08)
        beam(p("Main"), (-0.3, s * 0.34, 0.36), (0.26, s * 0.34, 0.9), 0.08)
        for x in (-0.66, 0.66):  # roues de planches cerclées de fer
            m = o.T((x, s * 0.48, 0.26)) @ o.rot("X", 90)
            o.lathe(p("Dark"), [(-0.05, 0), (-0.05, 0.25), (0.05, 0.25), (0.05, 0)], m, 14)
            o.band(p("Trim"), 0.255, 0.255, 0.05, m, 14, 4)
            o.lathe(p("Trim"), [(-0.09, 0), (-0.09, 0.05), (0.09, 0.05), (0.09, 0)], m, 6)
            for u in (-0.09, 0.09):
                o.box(p("Trim"), (u, 0, 0), (0.03, 0.4, 0.115), m)
        o.disc(p("Trim"), (0.28, s * 0.42, 0.38), (0, 1, 0), 0.17, 0.05, 10)  # rondelles du ressort
        for i in range(4):
            a = math.pi * i / 2 + 0.4
            o.rod(p("Trim"), (0.28, s * 0.46, 0.38), (0.28 + 0.2 * math.cos(a), s * 0.46, 0.38 + 0.2 * math.sin(a)), 0.02, 0.02, 4)
    for x in (-0.94, -0.42, 0.62, 0.94):
        beam(p("Main"), (x, -0.36, 0.32), (x, 0.36, 0.32), 0.1)
    for i in range(5):  # faisceau de cordes
        a = 2 * math.pi * i / 5
        o.rod(p("Cloth"), (0.28 + 0.05 * math.cos(a), -0.4, 0.38 + 0.05 * math.sin(a)), (0.28 - 0.05 * math.cos(a), 0.4, 0.38 - 0.05 * math.sin(a)), 0.045, 0.045, 5)
    beam(p("Main"), (0.3, -0.46, 1.16), (0.3, 0.46, 1.16), 0.14)
    o.box(p("Cloth"), (0.19, 0, 1.13), (0.12, 0.5, 0.24))  # coussin de choc
    for y in (-0.16, 0.16):
        o.box(p("Trim"), (0.185, y, 1.13), (0.14, 0.04, 0.26))
    o.tine(p("Main"), (0.3, 0, 0.38), (-0.3, 0, 0.58), (-0.78, 0, 0.72), r0=0.075, r1=0.05, segs=6)  # bras
    for t in (0.25, 0.5, 0.75):
        q = Vector((0.3, 0, 0.38)).lerp(Vector((-0.78, 0, 0.74)), t)
        o.disc(p("Trim"), q, (-1.08, 0, 0.36), 0.085, 0.05, 6)
    o.lathe(p("Trim"), [(0, 0), (0, 0.1), (0.07, 0.22), (0.13, 0.25), (0.13, 0.21), (0.06, 0.1), (0.05, 0)], o.T((-0.88, 0, 0.72)), 10)
    o.ball(p("Dark"), (-0.88, 0, 0.93), 0.19, segs=9, rings=6)
    flame(p, (-0.9, 0, 0.98), 0.5, 0.17)
    o.rod(p("Dark"), (-0.94, -0.44, 0.46), (-0.94, 0.44, 0.46), 0.045, 0.045, 6)  # treuil et corde
    for s in (-1, 1):
        for a in (30, 120):
            d = Vector((math.cos(math.radians(a)), 0, math.sin(math.radians(a)))) * 0.15
            o.rod(p("Trim"), Vector((-0.94, s * 0.45, 0.46)) - d, Vector((-0.94, s * 0.45, 0.46)) + d, 0.018, 0.018, 4)
    o.rod(p("Cloth"), (-0.94, 0, 0.5), (-0.7, 0, 0.68), 0.02, 0.02, 4)
    for x, y, z in ((0.68, -0.13, 0.46), (0.68, 0.13, 0.46), (0.86, 0, 0.46), (0.74, 0, 0.62)):  # réserve de boulets
        o.ball(p("Dark"), (x, y, z), 0.115, segs=7, rings=5)
    o.box(p("Main"), (0.76, 0, 0.36), (0.42, 0.6, 0.04))


def tour(p):  # tour de siège sur rouleaux : bélier en bas, pont-levis en haut
    def half(z):
        return 0.48 - 0.08 * (z - 0.24) / 1.4

    rings = [[(sx * half(z), sy * half(z) * 0.92, z) for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1))] for z in (0.24, 1.64)]
    o.loft(p("Main"), rings)
    for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1)):  # poteaux d'angle
        beam(p("Dark"), (sx * half(0.2), sy * half(0.2) * 0.92, 0.18), (sx * half(1.7), sy * half(1.7) * 0.92, 1.72), 0.075)
    for z in (0.26, 0.72, 1.18):  # ceintures de poutres
        w = half(z) + 0.02
        for s in (-1, 1):
            o.box(p("Dark"), (0, s * w * 0.92, z), (2 * w, 0.05, 0.07))
            o.box(p("Dark"), (s * w, 0, z), (0.05, 2 * w * 0.92, 0.07))
    o.box(p("Dark"), (0, 0, 1.68), (0.98, 0.92, 0.07))
    for i in range(4):  # créneaux
        for s in (-1, 1):
            u = -0.41 + 0.273 * i
            o.box(p("Main"), (u, s * 0.42, 1.8), (0.15, 0.06, 0.18))
            if 0 < i < 3:
                o.box(p("Main"), (s * 0.45, u * 0.95, 1.8), (0.06, 0.15, 0.18))
    for x in (-0.33, 0, 0.33):  # rouleaux
        o.rod(p("Dark"), (x, -0.56, 0.11), (x, 0.56, 0.11), 0.11, 0.11, 9)
        for y in (-0.5, 0.5):
            o.rod(p("Trim"), (x, y - 0.035, 0.11), (x, y + 0.035, 0.11), 0.122, 0.122, 9)
    for z, us in ((0.96, (-0.2, 0.2)), (1.44, (-0.2, 0.2))):  # meurtrières éclairées
        for s in (-1, 1):
            for u in us:
                o.box(p("Lit"), (u, s * half(z) * 0.92, z), (0.06, 0.03, 0.2))
                o.box(p("Dark"), (u, s * (half(z) * 0.92 + 0.012), z + 0.12), (0.12, 0.03, 0.035))
    for s in (-1, 1):  # rangée de boucliers de légionnaires
        w = half(0.5) * 0.92 + 0.03
        for u in (-0.3, -0.1, 0.1, 0.3):
            o.box(p("Trim"), (u, s * w, 0.5), (0.17, 0.03, 0.33))
            o.box(p("Cloth"), (u, s * (w + 0.012), 0.5), (0.14, 0.03, 0.3))
            o.box(p("Trim"), (u, s * (w + 0.03), 0.5), (0.05, 0.04, 0.09))
    x = half(1.2)  # pont-levis, côté +X
    o.box(p("Lit"), (half(1.42), 0, 1.4), (0.03, 0.42, 0.34))
    bridge = o.T((x + 0.03, 0, 1.24)) @ o.rot("Y", -14)
    for i in range(5):
        o.box(p("Main"), (0.06 + 0.11 * i, 0, 0), (0.1, 0.5, 0.045), bridge)
    for s in (-1, 1):
        o.box(p("Dark"), (0.28, s * 0.22, -0.03), (0.6, 0.05, 0.04), bridge)
        o.rod(p("Trim"), bridge @ Vector((0.5, s * 0.23, 0.02)), (half(1.6), s * 0.23, 1.62), 0.014, 0.014, 4)
        o.tine(p("Trim"), bridge @ Vector((0.55, s * 0.13, 0.0)), bridge @ Vector((0.66, s * 0.13, 0.0)), bridge @ Vector((0.7, s * 0.13, -0.09)), r0=0.025, r1=0.01, segs=4)
    o.rod(p("Dark"), (0.3, 0, 0.5), (0.86, 0, 0.5), 0.075, 0.075, 8)  # bélier
    o.lathe(p("Trim"), [(-0.1, 0), (-0.1, 0.1), (0.05, 0.12), (0.17, 0.085), (0.21, 0)], o.T((0.88, 0, 0.5)) @ o.rot("Y", 90), 8)
    for s in (-1, 1):  # cornes enroulées
        pts = [Vector((0.86 - 0.09 * math.sin(a) * (1 - a / 9), s * (0.09 + 0.022 * a), 0.55 + 0.1 * math.cos(a) * (1 - a / 9))) for a in (0, 0.9, 1.8, 2.7, 3.6, 4.5)]
        o.tine(p("Trim"), *pts, r0=0.05, r1=0.015, segs=5)
    for y in (-0.09, 0.09):  # échelle
        o.rod(p("Dark"), (-0.57, y, 0.0), (-half(1.0) - 0.05, y, 1.05), 0.016, 0.016, 4)
    for i in range(7):
        z = 0.12 + 0.14 * i
        o.rod(p("Dark"), (-0.56 + 0.055 * z, -0.09, z), (-0.56 + 0.055 * z, 0.09, z), 0.013, 0.013, 4)
    o.rod(p("Dark"), (-0.34, 0.28, 1.7), (-0.34, 0.28, 2.25), 0.018, 0.014, 5)
    o.cloth(p("Cloth"), 0.42, 0.26, 0.02, o.T((-0.55, 0.28, 2.22)), 1.4, 0.04, 6)
    o.ball(p("Trim"), (-0.34, 0.28, 2.28), 0.035, segs=6, rings=4)


def cheval(p):  # cheval de Troie sur son chariot, la trappe ouverte
    o.box(p("Dark"), (0, 0, 0.23), (1.76, 0.66, 0.1))
    for y in (-0.335, 0.335):
        o.box(p("Trim"), (0, y, 0.23), (1.8, 0.03, 0.05))
    for x in (-0.6, 0.6):
        for s in (-1, 1):
            m = o.T((x, s * 0.39, 0.17)) @ o.rot("X", 90)
            o.lathe(p("Main"), [(-0.045, 0), (-0.045, 0.17), (0.045, 0.17), (0.045, 0)], m, 12)
            for k in range(3):
                o.box(p("Dark"), (0, 0, 0), (0.3, 0.035, 0.1), m @ o.rot("Z", 60 * k))
            o.disc(p("Trim"), (x, s * 0.44, 0.17), (0, 1, 0), 0.05, 0.04, 6)
    for x, bend in ((0.42, 0.03), (-0.45, -0.05)):  # jambes
        for s in (-1, 1):
            o.tine(p("Main"), (x + bend, s * 0.2, 0.36), (x - bend, s * 0.2, 0.62), (x, s * 0.17, 1.0), r0=0.07, r1=0.13, segs=6)
            o.lathe(p("Dark"), [(0.27, 0), (0.27, 0.1), (0.38, 0.075), (0.38, 0)], o.T((x + bend, s * 0.2, 0)), 6)
            o.disc(p("Trim"), (x - bend, s * 0.2, 0.62), (0, 0, 1), 0.105, 0.05, 6)
    prof = [(-0.7, 0), (-0.67, 0.14), (-0.55, 0.28), (-0.25, 0.33), (0.1, 0.32), (0.4, 0.34), (0.58, 0.26), (0.67, 0.12), (0.69, 0)]
    along = o.T((0, 0, 1.14)) @ o.rot("Y", 90)
    o.lathe(p("Main"), prof, along, 10)
    for x in (-0.42, 0.3):  # cerclages
        n.wire(p("Trim"), x, o.lerp(prof, x) + 0.012, 0.05, 10, along)
    head = [(0.18, 1.36), (0.6, 0.98), (0.74, 1.36), (0.82, 1.58), (0.92, 1.6), (1.13, 1.46), (1.24, 1.53), (1.22, 1.68), (0.98, 1.9), (0.84, 2.02), (0.7, 2.02),
            (0.5, 1.84), (0.34, 1.6)]
    o.slab(p("Main"), head, 0.2, o.I)
    o.slab(p("Main"), [(0.72, 1.62), (0.92, 1.6), (1.02, 1.72), (0.94, 1.9), (0.78, 1.96), (0.66, 1.84)], 0.28)  # joues
    for s in (-1, 1):
        o.tine(p("Main"), (0.75, s * 0.075, 1.98), (0.72, s * 0.09, 2.17), r0=0.055, r1=0.012, segs=4)  # oreilles
        o.disc(p("Dark"), (0.88, s * 0.145, 1.8), (0, s, 0), 0.032, 0.02, 6)
        o.disc(p("Dark"), (1.18, s * 0.105, 1.6), (0, s, 0), 0.02, 0.02, 5)
        for a, b in (((1.05, 1.5), (1.09, 1.8)), ((0.72, 1.62), (0.75, 1.98)), ((1.07, 1.66), (0.74, 1.8))):  # bride
            o.rod(p("Trim"), (a[0], s * 0.15, a[1]), (b[0], s * (0.13 if a[0] > 1 else 0.15), b[1]), 0.02, 0.02, 4)
        for i in range(3):  # planches du poitrail
            o.rod(p("Dark"), (0.3 + 0.11 * i, s * 0.102, 1.52 + 0.12 * i), (0.62 + 0.05 * i, s * 0.102, 1.16 + 0.17 * i), 0.012, 0.012, 3)
    mane, back = [], [(0.86, 2.06), (0.7, 2.05), (0.49, 1.87), (0.32, 1.62), (0.14, 1.4)]
    for i in range(9):
        t = i / 8 * 3.999
        a, b = Vector(back[int(t)]), Vector(back[int(t) + 1])
        q = a.lerp(b, t % 1)
        nrm = Vector((-(b - a).y, (b - a).x)).normalized() * -1
        mane.append(tuple(q + nrm * (0.16 if i % 2 else 0.09)))
    o.slab(p("Cloth"), [(0.84, 1.98)] + mane + [(0.2, 1.32), (0.5, 1.76), (0.7, 1.95)], 0.09)
    o.tine(p("Cloth"), (-0.66, 0, 1.24), (-0.84, 0, 1.24), (-0.95, 0, 1.0), (-0.93, 0, 0.62), r0=0.055, r1=0.09, segs=6)
    o.disc(p("Trim"), (-0.85, 0, 1.22), (-0.6, 0, -0.5), 0.075, 0.05, 6)
    k = 8
    for color, r, x0, x1 in (("Cloth", 0.355, -0.24, 0.14), ("Trim", 0.36, -0.27, -0.23), ("Trim", 0.36, 0.13, 0.17)):  # tapis de selle
        arcs = [[(x, -r * math.cos(a), 1.14 + r * math.sin(a)) for a in (math.radians(-12 + 204 * i / k) for i in range(k + 1))] for x in (x0, x1)]
        ring = [q for q in arcs[0]] + [(q[0], q[1] * 0.9, 1.14 + (q[2] - 1.14) * 0.9) for q in reversed(arcs[0])]
        ring2 = [q for q in arcs[1]] + [(q[0], q[1] * 0.9, 1.14 + (q[2] - 1.14) * 0.9) for q in reversed(arcs[1])]
        o.loft(p(color), [ring, ring2])
    o.box(p("Lit"), (-0.05, -0.25, 0.9), (0.26, 0.16, 0.14))  # trappe éclairée, échelle de corde
    o.box(p("Dark"), (-0.05, -0.4, 0.84), (0.28, 0.2, 0.03), o.I, o.rot("X", 28))
    for x in (-0.13, 0.03):
        o.rod(p("Cloth"), (x, -0.3, 0.86), (x, -0.31, 0.28), 0.012, 0.012, 4)
    for i in range(4):
        o.rod(p("Dark"), (-0.13, -0.305, 0.36 + 0.13 * i), (0.03, -0.305, 0.36 + 0.13 * i), 0.012, 0.012, 4)


def temple(p):  # grand temple : fronton d'or, toit de tuiles, fondations de blocs arrachés
    rng = random.Random(4)
    w, d = 0.7, 0.95
    for i in range(6):  # fondations
        for j in range(7):
            if (i in (0, 5) or j in (0, 6)) or rng.random() < 0.35:
                x, y = -0.68 + 0.272 * i, -0.92 + 0.307 * j
                hh = rng.uniform(0.1, 0.34)
                o.box(p("Dark"), (x, y, -hh / 2), (0.26, 0.295, hh))
    for i in range(3):
        k = 0.08 - 0.035 * i
        o.box(p("Main"), (0, 0, 0.03 + 0.055 * i), (2 * (w + k), 2 * (d + k), 0.056))
    top = 0.165
    for i in range(4):  # escalier de face
        o.box(p("Main"), (0, -d - 0.07 - 0.05 * (3 - i), 0.02 + 0.04 * i), (0.62, 0.05, 0.042))
    o.box(p("Main"), (0, 0.05, top + 0.31), (0.94, 1.36, 0.62))
    o.box(p("Dark"), (0, -0.64, top + 0.25), (0.4, 0.03, 0.5))
    o.box(p("Lit"), (0, -0.655, top + 0.22), (0.3, 0.03, 0.44))
    for i in range(6):
        for y in (-d + 0.04, d - 0.04):
            column(p, (-w + 0.04 + (2 * w - 0.08) * i / 5, y, top), 0.62, 0.052, 8)
    for i in range(1, 7):
        for x in (-w + 0.04, w - 0.04):
            column(p, (x, -d + 0.04 + (2 * d - 0.08) * i / 7, top), 0.62, 0.05, 6)
    z = top + 0.62
    o.box(p("Main"), (0, 0, z + 0.035), (2 * w + 0.06, 2 * d + 0.06, 0.07))
    o.box(p("Cloth"), (0, 0, z + 0.105), (2 * w + 0.03, 2 * d + 0.03, 0.075))
    for i in range(9):  # frise
        o.box(p("Trim"), (-w + 2 * w * i / 8, 0, z + 0.105), (0.05, 2 * d + 0.06, 0.07))
    for j in range(1, 11):
        o.box(p("Trim"), (0, -d + 2 * d * j / 11, z + 0.105), (2 * w + 0.06, 0.05, 0.07))
    o.box(p("Main"), (0, 0, z + 0.165), (2 * w + 0.12, 2 * d + 0.12, 0.05))
    z += 0.19
    o.slab(p("Main"), [(-w - 0.05, z), (w + 0.05, z), (0, z + 0.36)], 2 * d + 0.02)
    o.slab(p("Cloth"), [(-w + 0.16, z + 0.03), (w - 0.16, z + 0.03), (0, z + 0.29)], 2 * d + 0.04)
    for a in range(12):  # couronne de rayons au fronton
        t = 2 * math.pi * a / 12
        c = Vector((0, -d - 0.03, z + 0.13))
        o.rod(p("Trim"), c + Vector((math.cos(t), 0, math.sin(t))) * 0.06, c + Vector((math.cos(t), 0, math.sin(t))) * 0.125, 0.016, 0.003, 4)
    o.disc(p("Trim"), (0, -d - 0.03, z + 0.13), (0, 1, 0), 0.065, 0.05, 10)
    slope = math.atan2(0.36, w + 0.05)
    for s in (-1, 1):  # toit
        run = math.hypot(w + 0.13, 0.36 * (w + 0.13) / (w + 0.05))
        roof = o.T((0, 0, z + 0.375)) @ (o.rot("Y", math.degrees(slope)) if s > 0 else o.rot("Z", 180) @ o.rot("Y", math.degrees(slope)))
        o.box(p("Cloth"), (run / 2, 0, 0.012), (run, 2 * d + 0.14, 0.045), roof)
        for j in range(12):
            o.box(p("Cloth"), (run / 2, -d - 0.04 + (2 * d + 0.08) * j / 11, 0.04), (run, 0.035, 0.035), roof)
        for y in (-d - 0.08, d + 0.08):
            o.box(p("Trim"), (run / 2, y, 0.0), (run, 0.035, 0.07), roof)
    o.rod(p("Trim"), (0, -d - 0.08, z + 0.4), (0, d + 0.08, z + 0.4), 0.032, 0.032, 5)
    for x, zz, k in ((0, z + 0.4, 1.0), (-w - 0.09, z + 0.03, 0.7), (w + 0.09, z + 0.03, 0.7)):  # palmettes
        for a in (-50, -25, 0, 25, 50):
            q = Vector((x, -d - 0.05, zz))
            o.tine(p("Trim"), q, q + Vector((math.sin(math.radians(a)), 0, math.cos(math.radians(a)))) * 0.17 * k, r0=0.014, r1=0.03, segs=4)
    for x in (-0.45, 0.45):  # vasques en feu
        m = o.T((x, -d - 0.2, 0))
        o.box(p("Main"), (0, 0, 0.0), (0.2, 0.2, 0.18), m)
        o.lathe(p("Trim"), [(0.08, 0), (0.08, 0.03), (0.2, 0.03), (0.27, 0.11), (0.3, 0.11), (0.28, 0)], m, 8)
        flame(p, (x, -d - 0.2, 0.28), 0.22, 0.075)


def aigle(bm, m):
    """Aigle aux ailes déployées, haut d'environ 1, posé sur un globe, face à -Y."""
    o.ball(bm, m @ Vector((0, 0, 0.13)), 0.15, segs=8, rings=5)
    o.loft(bm, [[(x * w, y * w * 0.8 + dy, z) for x, y in ((1, 0), (0.5, 0.87), (-0.5, 0.87), (-1, 0), (-0.5, -0.87), (0.5, -0.87))]
                for z, w, dy in ((0.26, 0.07, 0.04), (0.42, 0.15, 0.0), (0.62, 0.17, -0.02), (0.76, 0.1, -0.02), (0.88, 0.085, -0.04), (0.96, 0.04, -0.04))], m)
    o.tine(bm, m @ Vector((0, -0.09, 0.89)), m @ Vector((0, -0.2, 0.88)), m @ Vector((0, -0.23, 0.81)), r0=0.045, r1=0.008, segs=5)  # bec
    for s in (-1, 1):
        o.tine(bm, m @ Vector((s * 0.07, 0, 0.42)), m @ Vector((s * 0.08, -0.04, 0.24)), r0=0.05, r1=0.035, segs=4)
        o.tine(bm, m @ Vector((s * 0.1, 0.02, 0.66)), m @ Vector((s * 0.42, 0.05, 0.92)), m @ Vector((s * 0.72, 0.06, 0.98)), r0=0.075, r1=0.03, segs=5)
        for i in range(7):  # rémiges, de plus en plus couchées vers le bout de l'aile
            u = i / 6
            root = Vector((s * (0.14 + 0.58 * u), 0.04, 0.68 + 0.28 * min(1, 1.5 * u)))
            tip = root + Vector((s * (0.02 + 0.3 * u), 0.03, -0.4 + 0.12 * u))
            o.feather(bm, m @ root, m @ tip, 0.115, 0.03, (1, 0, 0))
    for x in (-0.07, 0, 0.07):
        o.feather(bm, m @ Vector((x * 0.5, 0.08, 0.36)), m @ Vector((x * 1.6, 0.16, 0.1)), 0.08, 0.03, (1, 0, 0))


def triomphe(p):  # arc de triomphe à trois baies, aigle d'or, posé sur une tranche de voie romaine
    rng = random.Random(12)
    w, deep = 0.95, 0.52
    bays = ((0.62, 0.3, 0.56), (0, 0.5, 0.82), (-0.62, 0.3, 0.56))
    pts = [(-w, 0), (-w, 1.0), (w, 1.0), (w, 0)]
    for c, b, h in bays:
        r = b / 2
        pts += [(c + r, 0)] + [(c + r * math.cos(math.pi * i / 8), h - r + r * math.sin(math.pi * i / 8)) for i in range(9)] + [(c - r, 0)]
        o.arcade(p("Trim"), r, r + 0.035, deep + 0.05, o.T((c, 0, h - r)), 8)
        for s in (-1, 1):
            o.box(p("Main"), (c + s * (r + 0.015), 0, h - r - 0.02), (0.06, deep + 0.06, 0.04))
    o.slab(p("Main"), pts, deep)
    for y in (-1, 1):
        for x in (-0.86, -0.36, 0.36, 0.86):  # colonnes détachées
            o.box(p("Main"), (x, y * 0.33, 0.1), (0.18, 0.16, 0.2))
            o.box(p("Trim"), (x, y * 0.33, 0.19), (0.2, 0.18, 0.025))
            column(p, (x, y * 0.34, 0.2), 0.74, 0.045, 6)
            o.box(p("Main"), (x, y * 0.31, 1.02), (0.15, 0.2, 0.16))
        for c in (-0.62, 0.62):  # médaillons
            o.disc(p("Trim"), (c, y * (deep / 2 + 0.005), 0.78), (0, 1, 0), 0.095, 0.04, 12)
            o.disc(p("Cloth"), (c, y * (deep / 2 + 0.02), 0.78), (0, 1, 0), 0.068, 0.04, 10)
            o.star(p("Trim"), (c, y * (deep / 2 + 0.04), 0.78), 0.055, 0.03)
            o.box(p("Trim"), (c, y * deep / 2, 0.64), (0.3, 0.03, 0.03))
    o.box(p("Main"), (0, 0, 1.02), (2 * w + 0.08, deep + 0.08, 0.06))
    o.box(p("Main"), (0, 0, 1.21), (2 * w - 0.08, deep - 0.04, 0.34))
    o.box(p("Trim"), (0, 0, 1.385), (2 * w + 0.02, deep + 0.05, 0.03))
    o.box(p("Main"), (0, 0, 1.42), (2 * w + 0.06, deep + 0.09, 0.05))
    o.box(p("Cloth"), (0, -deep / 2 + 0.01, 1.21), (0.98, 0.03, 0.26))
    o.text(p("Trim"), "SPQR", (0, -deep / 2 - 0.01, 1.21), 0.27, 0.03)
    for s in (-1, 1):
        for x in (0.62, 0.79):
            o.box(p("Trim"), (s * x, -deep / 2 + 0.015, 1.21), (0.03, 0.02, 0.24))
        o.cloth(p("Cloth"), 0.24, 0.3, 0.015, o.T((s * 0.62, 0, 0.5)), 1.5, 0.025, 6, 0.07)  # tentures
        m = o.T((s * 0.36, -0.52, 0))  # torchères
        o.lathe(p("Trim"), [(0, 0), (0, 0.06), (0.03, 0.02), (0.24, 0.02), (0.31, 0.075), (0.33, 0.075), (0.32, 0)], m, 6)
        flame(p, (s * 0.36, -0.52, 0.32), 0.18, 0.055)
    o.box(p("Main"), (0, 0, 1.49), (0.4, 0.34, 0.1))
    aigle(p("Trim"), o.T((0, 0, 1.54)) @ Matrix.Scale(0.6, 4))
    for i in range(7):  # voie pavée
        for j in range(4):
            x, y = -0.99 + 0.32 * i + 0.08 * (j % 2), -0.58 + 0.385 * j
            if abs(x) < 1.12:
                o.box(p("Dark"), (x, y, -0.05 + rng.uniform(-0.012, 0.012)), (0.3, 0.365, 0.1), o.I, o.rot("Z", rng.uniform(-3, 3)))
    for z, h, x, y, color in ((-0.125, 0.05, 2.2, 1.5, "Main"), (-0.19, 0.08, 2.08, 1.38, "Dark"), (-0.255, 0.05, 1.94, 1.24, "Main")):  # les couches de la voie
        o.box(p(color), (0, 0, z), (x, y, h))
    for i in range(9):  # gros cailloux de la couche du bas
        for y in (-0.6, 0.6):
            o.ball(p("Dark"), (-0.84 + 0.21 * i, y * rng.uniform(0.85, 1.0), -0.26), (rng.uniform(0.08, 0.12), 0.1, rng.uniform(0.05, 0.08)), segs=5, rings=3)


HILLS = [(-0.52, 0.42, 0.2, 0.3), (0.42, 0.46, 0.26, 0.3), (0.0, 0.62, 0.17, 0.24), (0.66, 0.05, 0.12, 0.22), (-0.72, -0.05, 0.1, 0.2),
         (0.48, -0.45, 0.06, 0.2), (-0.35, -0.55, 0.05, 0.2)]  # les sept collines : x, y, hauteur, largeur


def relief_at(x: float, y: float) -> float:
    return sum(h * math.exp(-((x - a) ** 2 + (y - b) ** 2) / (w * w)) for a, b, h, w in HILLS)


def tiber(t: float) -> Vector:
    """Le Tibre : du fond à gauche jusqu'au bord avant."""
    return Vector((-0.12 + 0.3 * math.sin(t * 5.2 + 2.9) * (1 - 0.35 * t), 0.86 - 1.72 * t, 0))


def rome(p):  # Rome entière sur son rocher : les sept collines, le Tibre qui tombe dans le vide, tous les monuments
    rng = random.Random(8)
    segs, rows = 24, 6
    edge = [0.98 + rng.uniform(-0.05, 0.05) for _ in range(segs)]
    top = []
    for j in range(rows, -1, -1):
        ring = []
        for i in range(segs):
            a, r = 2 * math.pi * i / segs, edge[i] * j / rows
            x, y = r * math.cos(a), 0.9 * r * math.sin(a)
            bed = min((Vector((x, y, 0)) - tiber(k / 20)).length for k in range(21))
            ring.append((x, y, relief_at(x, y) - 0.03 * (bed < 0.09)) if j else (0, 0, relief_at(0, 0)))
        top.append(ring if j else [ring[0]])
    o.loft(p("Leaf"), top + [], caps=False)
    under = [[(x, y, z) for x, y, z in top[0]]]
    for z, r, j in ((-0.1, 1.0, 0.04), (-0.2, 0.86, 0.09), (-0.34, 0.58, 0.12), (-0.46, 0.3, 0.1)):
        under.append([(edge[i] * r * math.cos(2 * math.pi * i / segs) * (1 + rng.uniform(-j, j)), 0.9 * edge[i] * r * math.sin(2 * math.pi * i / segs) * (1 + rng.uniform(-j, j)),
                       z + rng.uniform(-0.05, 0.05)) for i in range(segs)])
    o.loft(p("Dark"), under + [[(0, 0, -0.52)]], caps=False)

    def on(x, y, turn=0.0, k=1.0):
        return o.T((x, y, relief_at(x, y) - 0.012)) @ o.rot("Z", turn) @ Matrix.Scale(k, 4)

    # le Tibre et sa cascade
    path = [tiber(i / 14) for i in range(15)]
    rings = []
    for i, q in enumerate(path):
        d = (path[min(i + 1, 14)] - path[max(i - 1, 0)]).normalized()
        s = Vector((-d.y, d.x, 0)) * 0.062
        z = relief_at(q.x, q.y) + 0.016
        rings.append([(q.x + s.x, q.y + s.y, z), (q.x - s.x, q.y - s.y, z), (q.x - s.x, q.y - s.y, z - 0.05), (q.x + s.x, q.y + s.y, z - 0.05)])
    x, y = path[-1].x, path[-1].y
    for dy, z, w in ((-0.06, 0.0, 0.062), (-0.1, -0.12, 0.055), (-0.11, -0.28, 0.035), (-0.11, -0.44, 0.004)):
        rings.append([(x + w, y + dy, z), (x - w, y + dy, z), (x - w, y + dy + 0.04, z - 0.02), (x + w, y + dy + 0.04, z - 0.02)])
    o.loft(p("Water"), rings)
    q = tiber(0.72)  # pont de pierre
    m = o.T((q.x, q.y, 0.0))
    for i in (-1, 0, 1):
        o.arcade(p("Main"), 0.035, 0.06, 0.07, m @ o.T((0.095 * i, 0, 0.005)), 5)
    o.box(p("Main"), (0, 0, 0.07), (0.34, 0.085, 0.02), m)

    # le Colisée, au centre droit
    m = on(0.3, -0.12)
    ov = m @ Matrix.Diagonal((0.27, 0.225, 0.27, 1))
    h = 0.2
    for z, r, l in ((0, 1.0, 3), ):
        revolve(p("Main"), [(0, 1), (3 * h, 1), (3 * h, 0.86), (0.1, 0.5), (0, 0.5)], ov, 18)
        for f in (1, 2, 3):
            revolve(p("Main"), [(f * h - 0.04, 0.99), (f * h - 0.01, 1.06), (f * h + 0.02, 0.99)], ov, 18)
        for k in range(18):
            c = math.cos(math.radians(10))
            face = ov @ o.rot("Z", 20 * k + 10 + 90) @ o.T((0, -c - 0.012, 0))
            for f in range(3):
                panel(p("Lit" if f == 0 else "Dark", True), arch(0.2, h * 0.72, 3), face @ o.T((0, 0, f * h + 0.012)))
    o.lathe(p("Cloth"), [(0.0, 0), (0.0, 0.52), (0.12, 0.52), (0.12, 0)], ov, 14)

    def temple(m, wide, cols, deep):
        for i in range(2):
            o.box(p("Main"), (0, 0, 0.012 + 0.022 * i), (wide + 0.1 - 0.05 * i, deep + 0.1 - 0.05 * i, 0.024), m)
        o.box(p("Dark"), (0, 0.03, 0.13), (wide * 0.7, deep * 0.72, 0.17), m)
        for i in range(cols):
            for y in (-deep / 2 + 0.015, deep / 2 - 0.015):
                column(p, (-wide / 2 + 0.02 + (wide - 0.04) * i / (cols - 1), y, 0.045), 0.17, 0.017, 4, m, False)
        o.box(p("Main"), (0, 0, 0.225), (wide + 0.04, deep + 0.03, 0.025), m)
        o.slab(p("Main"), [(-wide / 2 - 0.02, 0.237), (wide / 2 + 0.02, 0.237), (0, 0.237 + wide * 0.25)], deep + 0.02, m)
        for s in (-1, 1):  # toit
            a, b = Vector((0, 0.25 + wide * 0.25)), Vector((s * (wide / 2 + 0.04), 0.238))
            o.slab(p("Cloth"), [tuple(a), tuple(b), (b.x, b.y - 0.016), (0, a.y - 0.016)][::s], deep + 0.06, m)
        o.ball(p("Trim"), m @ Vector((0, -deep / 2 - 0.02, 0.27 + wide * 0.25)), 0.022, segs=6, rings=4)

    temple(on(0.42, 0.42, -8, 1.25), 0.34, 6, 0.24)
    temple(on(-0.52, 0.4, 16), 0.26, 5, 0.2)
    m = on(0.02, 0.56, 0)  # Panthéon et sa coupole d'or
    o.lathe(p("Main"), [(0, 0), (0, 0.13), (0.13, 0.13), (0.14, 0)], m, 14)
    o.lathe(p("Trim"), [(0.13, 0.135), (0.19, 0.115), (0.235, 0.07), (0.25, 0.02), (0.25, 0)], m, 14)
    for i in range(4):
        column(p, (-0.075 + 0.05 * i, -0.17, 0), 0.11, 0.012, 4, m, False)
    o.slab(p("Main"), [(-0.1, 0.11), (0.1, 0.11), (0, 0.16)], 0.1, m @ o.T((0, -0.14, 0)))

    # aqueduc à deux étages, de la colline de gauche vers l'avant
    m = o.T((-0.93, -0.08, 0)) @ o.rot("Z", -33)
    for i in range(7):
        x = 0.05 + 0.095 * i
        o.box(p("Main"), (x - 0.0475, 0, 0.06), (0.022, 0.045, 0.2), m)
        o.arcade(p("Main"), 0.037, 0.05, 0.04, m @ o.T((x, 0, 0.13)), 3)
        o.box(p("Main"), (x - 0.0475, 0, 0.24), (0.018, 0.036, 0.13), m)
        o.arcade(p("Main"), 0.037, 0.05, 0.034, m @ o.T((x, 0, 0.28)), 3)
    for z, w in ((0.187, 0.056), (0.335, 0.05)):
        o.box(p("Main"), (0.335, 0, z), (0.7, w, 0.016), m)
    o.box(p("Water"), (0.335, 0, 0.346), (0.7, 0.026, 0.012), m)

    # colonne à l'aigle d'or, arc de triomphe
    m = on(-0.36, -0.06)
    o.box(p("Main"), (0, 0, 0.03), (0.09, 0.09, 0.06), m)
    column(p, (0, 0, 0.05), 0.36, 0.026, 8, m)
    o.ball(p("Trim"), m @ Vector((0, 0, 0.44)), (0.022, 0.02, 0.034), segs=6, rings=4)
    for s in (-1, 1):
        o.slab(p("Trim"), [(0.0, 0.43), (s * 0.08, 0.5), (s * 0.075, 0.45), (s * 0.02, 0.41)][::s], 0.012, m)
    m = on(0.05, -0.5, 12)
    for s in (-1, 1):
        o.box(p("Main"), (s * 0.055, 0, 0.055), (0.045, 0.07, 0.11), m)
    o.arcade(p("Main"), 0.033, 0.077, 0.07, m @ o.T((0, 0, 0.105)), 5)
    o.box(p("Main"), (0, 0, 0.2), (0.18, 0.08, 0.055), m)
    o.box(p("Trim"), (0, 0, 0.235), (0.05, 0.05, 0.03), m)

    # maisons aux toits rouges et cyprès, là où il reste de la place
    taken = [(0.3, -0.12, 0.33), (0.42, 0.42, 0.26), (-0.52, 0.4, 0.2), (0.02, 0.56, 0.2), (-0.36, -0.06, 0.09), (0.05, -0.5, 0.13)]
    taken += [(q.x, q.y, 0.11) for q in path] + [(-0.93 + 0.1 * i * 0.84, -0.08 - 0.1 * i * 0.545, 0.075) for i in range(8)]
    houses = trees = 0
    while houses < 26 or trees < 20:
        a, r = rng.uniform(0, 2 * math.pi), 0.9 * math.sqrt(rng.random())
        x, y = r * math.cos(a), 0.9 * r * math.sin(a)
        size = 0.055 if houses < 26 else 0.03
        if any((x - u) ** 2 + (y - v) ** 2 < (w + size) ** 2 for u, v, w in taken):
            continue
        taken.append((x, y, size))
        m = on(x, y, rng.choice((0, 90)) + rng.uniform(-12, 12))
        if houses < 26:
            houses += 1
            w, d, hh = rng.uniform(0.07, 0.1), rng.uniform(0.06, 0.075), rng.uniform(0.05, 0.12)
            o.box(p("Main"), (0, 0, hh / 2), (w, d, hh), m)
            o.slab(p("Cloth"), [(-d * 0.62, hh), (d * 0.62, hh), (0, hh + d * 0.42)], w * 1.12, m @ o.rot("Z", 90))
        else:
            trees += 1
            hh = rng.uniform(0.09, 0.15)
            o.lathe(p("Tree"), [(0, 0), (0.02, 0.024), (hh * 0.5, 0.02), (hh, 0)], m, 5)


n.FINISH["Tree"] = (0, 0.8, False)
# --- Les 60 paliers --------------------------------------------------------------------------------------------------
def round_hooks(angles, r: float, q: float, z: float):
    return [(r * math.cos(math.radians(a)), q * math.sin(math.radians(a)), z) for a in angles]


def corners(x: float, y: float, z: float):
    return [(sx * x, sy * y, z) for sx in (-1, 1) for sy in (-1, 1)]


# --- Outils des objets suivants ----------------------------------------------------------------------------------------
def polar(a: float, r: float, z: float = 0.0) -> Vector:
    return Vector((r * math.cos(math.radians(a)), r * math.sin(math.radians(a)), z))


def smooth(pts, k: int = 3):
    """Courbe douce passant par pts (Catmull-Rom), k morceaux entre deux points."""
    q = [Vector(v) for v in pts]
    q = [q[0] * 2 - q[1], *q, q[-1] * 2 - q[-2]]
    out = []
    for a, b, c, d in zip(q, q[1:], q[2:], q[3:]):
        for i in range(k):
            u = i / k
            out.append((b * 2 + (c - a) * u + (a * 2 - b * 5 + c * 4 - d) * u * u + (b * 3 - a - c * 3 + d) * u**3) / 2)
    return out + [q[-2]]


def tube(bm, pts, r0: float, r1: float, segs: int = 6, rads=()):
    """Tube d'un seul tenant le long de pts, du rayon r0 au rayon r1, ou un rayon par point (corne, serpent, corde)."""
    pts = [Vector(v) for v in pts]
    rings, side = [], None
    for i, q in enumerate(pts):
        d = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
        side = d.orthogonal() if side is None else side - d * side.dot(d)
        side.normalize()
        up, rad = d.cross(side), rads[i] if rads else r0 + (r1 - r0) * i / (len(pts) - 1)
        rings.append([q + (side * math.cos(2 * math.pi * k / segs) + up * math.sin(2 * math.pi * k / segs)) * rad for k in range(segs)])
    o.loft(bm, rings)


@contextmanager
def peau(p, color: str, tris: int, voxel: float = 0.025, soft: int = 2):
    """Formes fondues en une seule peau (animal, statue)."""
    bm = bmesh.new()
    yield bm
    relief.join(p(color), relief.fuse(bm, voxel, tris, soft=soft))


def patch(bm, prof, a0: float, a1: float, m=o.I, lift: float = 0.015, k: int = 3):
    """Part de surface tournée : prof [(z, r)] entre les angles a0 et a1, posée juste au-dessus."""
    rings = []
    for i in range(k + 1):
        a = a0 + (a1 - a0) * i / k
        rings.append([polar(a, r, z + lift) for z, r in prof] + [polar(a, r, z - 0.01) for z, r in reversed(prof)])
    o.loft(bm, rings, m)


def spiral(r0: float, r1: float, z0: float, z1: float, a0: float, a1: float, k: int):
    """Points d'une hélice autour de Z."""
    return [polar(a0 + (a1 - a0) * i / k, r0 + (r1 - r0) * i / k, z0 + (z1 - z0) * i / k) for i in range(k + 1)]


def leaves(bm, c, r: float, a0: float, a1: float, count: int, size: float, m=o.I):
    """Couronne de laurier dans le plan XZ de m, de a0 à a1 (degrés) : feuilles couchées par deux."""
    for i in range(count):
        a = math.radians(a0 + (a1 - a0) * i / (count - 1))
        d, t = Vector((math.cos(a), 0, math.sin(a))), Vector((-math.sin(a), 0, math.cos(a))) * (1 if a1 > a0 else -1)
        for side in (-1, 1):
            q = Vector(c) + d * r
            o.rod(bm, m @ q, m @ (q + (d * side * 0.6 + t) * size), size * 0.28, size * 0.04, 4)


def grapes(p, c, r: float, rows: int = 4, color: str = "Cloth"):
    """Grappe qui pend de c."""
    for j in range(rows):
        k = max(1, 6 - 5 * j // max(1, rows - 1))
        for i in range(k):
            q = polar(360 * i / k + 40 * j, 0 if k == 1 else r * 0.38 * k ** 0.6, -1.25 * r * j)
            o.ball(p(color), Vector(c) + q, r, segs=6, rings=4)


def wheel(p, m, r: float, w: float, spokes: int, rim: str = "Dark", spoke: str = "Main", hub: str = "Trim"):
    """Roue à rayons, axe Z de m."""
    o.band(p(rim), r - w * 0.5, r - w * 0.5, w, m, 16, 4)
    for i in range(spokes):
        a = 360 * i / spokes
        o.rod(p(spoke), m @ polar(a, w * 0.5), m @ polar(a, r - w), w * 0.32, w * 0.26, 4)
    o.lathe(p(hub), [(-w * 1.1, 0), (-w * 1.1, w * 0.7), (w * 1.1, w * 0.7), (w * 1.1, 0)], m, 7)


def person(bm, m, right, left, knee: float = 0.1, stride: float = 0.16):
    """Corps d'athlète haut d'environ 1,8, face à -Y, à fondre ; right et left : coude puis main de chaque bras."""
    def at(*q):
        return m @ Vector(q)
    o.loft(bm, [[(hx * math.cos(a), hy * math.sin(a), z) for a in (2 * math.pi * k / 14 for k in range(14))]
                for z, hx, hy in ((0.8, 0.15, 0.11), (0.9, 0.18, 0.13), (1.02, 0.17, 0.12), (1.16, 0.215, 0.14), (1.3, 0.25, 0.155), (1.41, 0.23, 0.13), (1.48, 0.1, 0.09), (1.6, 0.075, 0.075))], m)
    for s, y in ((-1, -knee), (1, knee)):
        hip, kn, an = at(s * 0.1, 0, 0.9), at(s * stride * 0.85, y - 0.05, 0.49), at(s * stride, y, 0.07)
        o.limb(bm, hip, kn, r0=0.115, r1=0.085, segs=9)
        o.limb(bm, kn, an, r0=0.08, r1=0.05, segs=9)
        o.ball(bm, kn.lerp(an, 0.32) + m.to_3x3() @ Vector((0, 0.035, 0)), 0.08, segs=8, rings=6)
        o.limb(bm, at(s * stride, y + 0.03, 0.045), at(s * stride * 1.1, y - 0.16, 0.04), r0=0.055, r1=0.045, segs=6)
    for s, arm in ((-1, right), (1, left)):
        o.ball(bm, at(s * 0.23, 0, 1.38), 0.105, segs=9, rings=6)
        o.limb(bm, at(s * 0.24, 0, 1.38), at(*arm[0]), r0=0.085, r1=0.07, segs=8)
        o.limb(bm, at(*arm[0]), at(*arm[1]), r0=0.07, r1=0.05, segs=8)
        o.ball(bm, at(*arm[1]), 0.07, segs=8, rings=6)
    o.ball(bm, at(0, -0.02, 1.68), (0.105, 0.12, 0.135))


def cypress(p, at, h: float):
    x, y, z = at
    o.lathe(p("Tree"), [(0, 0), (h * 0.1, h * 0.13), (h * 0.4, h * 0.15), (h, 0)], o.T((x, y, z)), 6)


def pin(p, at, h: float):
    """Pin parasol."""
    x, y, z = at
    o.rod(p("Wood"), (x, y, z), (x + h * 0.06, y, z + h * 0.75), h * 0.05, h * 0.035, 5)
    o.ball(p("Tree"), (x + h * 0.06, y, z + h * 0.82), (h * 0.4, h * 0.4, h * 0.17), segs=8, rings=4)


def gable(p, at, w: float, d: float, h: float, color: str = "Cloth", tiles: int = 6, turn: float = 0, front: str = "Main", over: float = 0.06):
    """Toit à deux pans, faîte le long de Y : fronton plein, tuiles en côtes."""
    m = o.T(at) @ o.rot("Z", turn)
    o.slab(p(front), [(-w / 2, 0), (w / 2, 0), (0, h)], d * 0.96, m)
    slope = math.hypot(w / 2, h)
    for s in (-1, 1):
        side = m @ o.T((0, 0, h)) @ (o.rot("Y", math.degrees(math.atan2(h, w / 2))) if s > 0 else o.rot("Z", 180) @ o.rot("Y", math.degrees(math.atan2(h, w / 2))))
        run = slope * (1 + over * 2)
        o.box(p(color), (run / 2, 0, 0.012), (run, d + over, 0.035), side)
        for j in range(tiles):
            o.box(p(color), (run / 2, -d / 2 + d * j / (tiles - 1), 0.036), (run, d * 0.028, 0.025), side)


def motte(p, rx: float, ry: float, deep: float, top: str = "Leaf", rock: str = "Dark", seed: int = 1, segs: int = 20, thick: float = 0.07):
    """Morceau de terrain arraché : dessus plat à z = 0, roche dessous."""
    rng = random.Random(seed)
    edge = [1 + rng.uniform(-0.05, 0.05) for _ in range(segs)]

    def ring(k, z, wob=0.0):
        return [(rx * k * e * math.cos(2 * math.pi * i / segs), ry * k * e * math.sin(2 * math.pi * i / segs), z + rng.uniform(-wob, wob)) for i, e in enumerate(edge)]

    o.loft(p(top), [[(0, 0, 0)], ring(1, 0), ring(1, -thick), [(0, 0, -thick)]], caps=False)
    o.loft(p(rock), [ring(0.97, -thick * 0.9)] + [ring(k, -deep * u, deep * 0.05) for k, u in ((0.88, 0.32), (0.62, 0.62), (0.32, 0.86))] + [[(0, 0, -deep)]])


# --- Paliers 1 à 20 ----------------------------------------------------------------------------------------------------
def bouclier(p):  # bouclier rond, deux glaives croisés derrière
    m = o.T((0, -0.1, 0.95)) @ o.rot("X", 84)
    prof = [(0.0, 0.88), (0.1, 0.66), (0.17, 0.4), (0.2, 0.2)]
    o.lathe(p("Main"), [(-0.05, 0), (-0.05, 0.88)] + prof + [(0.2, 0)], m, 28)
    o.band(p("Trim"), 0.88, 0.88, 0.1, m @ o.T((0, 0, -0.01)), 28, 6)
    for k in range(8):
        patch(p("Cloth"), [(0.04, 0.79), (0.1, 0.66), (0.17, 0.4), (0.186, 0.3)], 45 * k - 9, 45 * k + 9, m)
        for z, r, h in ((0.065, 0.74, 5), (0.135, 0.53, 3.4)):  # éclairs d'or
            patch(p("Trim"), [(z, r), (z + 0.035, r - 0.17)], 45 * k + 22.5 - h, 45 * k + 22.5 + h, m, 0.018, 1)
        o.ball(p("Dark"), m @ polar(45 * k, 0.88, 0.04), 0.035, segs=6, rings=4)
    o.lathe(p("Trim"), [(0.16, 0), (0.16, 0.26), (0.21, 0.26), (0.23, 0.18), (0.33, 0.13), (0.38, 0)], m, 16)
    for s in (-1, 1):
        g = o.T((0, 0.09 + 0.05 * s, 0.95)) @ o.rot("Y", s * 42)
        o.loft(p("Steel"), [[(-w, 0, z), (0, -0.035, z), (w, 0, z), (0, 0.035, z)] for z, w in ((-0.86, 0.1), (0.9, 0.085), (1.1, 0.105))] + [[(0, 0, 1.46)]], g)
        o.box(p("Trim"), (0, 0, -0.9), (0.36, 0.1, 0.08), g)
        o.lathe(p("Dark"), [(-1.18, 0.04), (-1.1, 0.06), (-1.04, 0.045), (-0.98, 0.06), (-0.93, 0.045)], g, 8)
        o.ball(p("Trim"), (0, 0, -1.24), 0.085, g, segs=8, rings=6)


def lyre(p):  # la lyre de Néron, dorée, sept cordes
    o.ball(p("Main"), (0, 0, 0.5), (0.62, 0.22, 0.46), segs=16, rings=10)
    o.lathe(p("Cloth"), [(0.075, 0), (0.06, 0.4), (0.03, 0.52), (-0.02, 0.54)][::-1], o.T((0, -0.17, 0.5)) @ o.rot("X", 90) @ Matrix.Diagonal((1, 0.74, 1, 1)), 18)
    n.wire(p("Trim"), 0, 0.53, 0.06, 18, o.T((0, -0.17, 0.5)) @ o.rot("X", 90) @ Matrix.Diagonal((1, 0.75, 1, 1)))
    o.star(p("Dark"), (0, -0.25, 0.5), 0.17, 0.03, points=8, inner=0.5)
    for s in (-1, 1):
        tube(p("Main"), smooth([(s * 0.4, 0, 0.66), (s * 0.63, 0, 0.98), (s * 0.68, 0, 1.3), (s * 0.54, 0, 1.58), (s * 0.48, 0, 1.8), (s * 0.6, 0, 1.98), (s * 0.78, 0, 1.98),
                                (s * 0.82, 0, 1.84), (s * 0.72, 0, 1.78)]), 0.13, 0.045, 9)
        for z, x in ((0.92, 0.565), (1.44, 0.61)):
            o.disc(p("Trim"), (s * x, 0, z), (s * 0.3 * (1 if z < 1 else -1), 0, 1), 0.135 if z < 1 else 0.115, 0.06, 10)
        for i in range(5):  # laurier le long des bras
            q = Vector((s * (0.6 + 0.09 * math.sin(math.pi * i / 4)), -0.12, 0.86 + 0.16 * i))
            for e in (-1, 1):
                o.rod(p("Leaf"), q, q + Vector((e * 0.12, -0.05, 0.13)), 0.04, 0.005, 4)
    o.rod(p("Trim"), (-0.7, -0.02, 1.68), (0.7, -0.02, 1.68), 0.06, 0.06, 8)
    for i in range(7):
        x = -0.27 + 0.09 * i
        o.rod(p("Steel"), (x * 0.7, -0.29, 0.3), (x * 1.15, -0.09, 1.68), 0.012, 0.012, 4)
        o.disc(p("Dark"), (x * 1.15, -0.02, 1.68), (1, 0, 0), 0.085, 0.035, 8)
    o.box(p("Dark"), (0, -0.25, 0.28), (0.5, 0.1, 0.06))
    o.lathe(p("Dark"), [(0, 0), (0, 0.42), (0.06, 0.42), (0.1, 0.3), (0.14, 0.3), (0.14, 0)], Matrix.Diagonal((1, 0.7, 1, 1)), 14)


def tonneau(p):  # tonneau d'huile d'olive percé d'un robinet, la jarre se remplit
    m = o.T((0, 0, 0.92)) @ o.rot("X", 90)
    prof = [(-0.82, 0.55), (-0.5, 0.68), (0, 0.74), (0.5, 0.68), (0.82, 0.55)]
    for k in range(16):  # douelles
        patch(p("Main"), prof, 22.5 * k + 0.9, 22.5 * k + 21.6, m, 0.0, 1)
    o.lathe(p("Dark"), [(-0.76, 0), (-0.76, 0.56), (0, 0.72), (0.76, 0.56), (0.76, 0)], m, 16)
    for z, r in ((-0.74, 0.6), (-0.42, 0.72), (0.42, 0.72), (0.74, 0.6)):
        revolve(p("Trim"), [(z - 0.05, r - 0.05), (z - 0.05, r + 0.015), (z + 0.05, r + 0.015), (z + 0.05, r - 0.05)], m, 20)
    for i in range(5):  # fond de planches
        x = -0.4 + 0.2 * i
        h = 2 * math.sqrt(0.51 ** 2 - x * x)
        o.box(p("Main"), (x, -0.77, 0.92), (0.185, 0.03, h))
    o.box(p("Dark"), (0, -0.8, 0.92), (0.96, 0.05, 0.12))
    o.text(p("Dark"), "OLEVM", (0, -0.79, 1.14), 0.21, 0.03, 0.008)
    o.rod(p("Trim"), (0, -0.78, 0.6), (0, -1.02, 0.6), 0.055, 0.045, 8)  # robinet
    o.rod(p("Trim"), (0, -1.0, 0.63), (0, -1.0, 0.48), 0.05, 0.035, 8)
    o.rod(p("Trim"), (-0.12, -0.93, 0.74), (0.12, -0.93, 0.74), 0.03, 0.03, 6)
    o.rod(p("Trim"), (0, -0.93, 0.6), (0, -0.93, 0.74), 0.025, 0.025, 6)
    o.rod(p("Cloth"), (0, -1.0, 0.5), (0, -1.0, 0.3), 0.018, 0.026, 6)
    c = o.T((0, -1.02, 0.0))
    # jarre ventrue à deux anses, sans pied : rien d'une coupe à boire
    o.lathe(p("Main"), [(0, 0), (0, 0.12), (0.12, 0.21), (0.22, 0.2), (0.3, 0.15), (0.35, 0.19), (0.35, 0.15), (0.3, 0.12), (0.3, 0)], c, 14)
    o.lathe(p("Cloth"), [(0.29, 0), (0.29, 0.14), (0.335, 0.15), (0.335, 0)], c, 14)
    for s in (-1, 1):
        o.tine(p("Main"), c @ Vector((s * 0.16, 0, 0.33)), c @ Vector((s * 0.29, 0, 0.29)), c @ Vector((s * 0.19, 0, 0.13)), r0=0.024, r1=0.024, segs=5)
    for y in (-0.48, 0.48):  # berceau
        o.slab(p("Dark"), [(-0.72, 0), (0.72, 0), (0.72, 0.2), (0.6, 0.5), (0.35, 0.26), (0, 0.17), (-0.35, 0.26), (-0.6, 0.5), (-0.72, 0.2)], 0.16, o.T((0, y, 0)))
    for x in (-0.6, 0.6):
        beam(p("Dark"), (x, -1.18, 0.05), (x, 0.7, 0.05), 0.12)
    o.box(p("Dark"), (0, -1.02, 0.0), (1.2, 0.36, 0.06))
    for side, y in ((-1, -0.3), (1, -0.1), (-1, 0.12)):  # rameaux d'olivier : feuilles étroites, grosses olives vertes
        twig = smooth([(-0.1 * side, y, 1.67), (side * 0.18, y - 0.04, 1.75), (side * 0.46, y - 0.1, 1.6)], 3)
        tube(p("Dark"), twig, 0.024, 0.014, 5)
        for i, q in enumerate(twig[1:]):
            for e in (-1, 1):
                m = o.T(q) @ o.rot("Z", math.degrees(math.atan2(e * 0.9, side * 0.75)) - 90) @ o.rot("X", 90 - 70)
                o.slab(p("Leaf"), [(0, 0), (0.042, 0.09), (0, 0.24), (-0.042, 0.09)], 0.02, m @ o.rot("X", -90))
            if i % 2 == 0:
                o.ball(p("Tree"), q + Vector((0, -0.08, 0.06)), (0.062, 0.062, 0.085), segs=8, rings=5)


def cuirasse(p):  # cuirasse de centurion et sa cape, sur un porte-armure
    with peau(p, "Main", 1300, 0.03, 3) as b:
        o.ball(b, (0, 0, 1.2), (0.56, 0.36, 0.52), segs=16, rings=12)
        o.ball(b, (0, 0, 0.84), (0.46, 0.31, 0.34), segs=16, rings=10)
        o.rod(b, (0, 0.0, 0.62), (0, 0, 0.7), 0.42, 0.4, 16)
        for s in (-1, 1):
            o.box(b, (s * 0.21, -0.27, 1.32), (0.38, 0.16, 0.26), o.I, o.rot("Z", s * 14) @ o.rot("X", 8))
            o.ball(b, (s * 0.5, 0, 1.46), (0.17, 0.24, 0.17), segs=10, rings=8)
            for i, z in enumerate((1.03, 0.89, 0.75)):
                o.ball(b, (s * 0.1, -0.28 + 0.02 * i, z), (0.105, 0.08, 0.075), segs=8, rings=6)
            o.ball(b, (s * 0.33, -0.17, 0.92), (0.1, 0.1, 0.22), segs=8, rings=6)
    ov = Matrix.Diagonal((1, 0.72, 1, 1))
    revolve(p("Trim"), [(0.6, 0.4), (0.6, 0.5), (0.7, 0.47), (0.7, 0.4)], ov, 20)
    revolve(p("Dark"), [(1.6, 0.2), (1.66, 0.3), (1.74, 0.28), (1.72, 0.2)], ov, 14)  # col
    for k in range(14):  # lanières cloutées, en deux rangs
        a = 360 * k / 14
        for r, z0, z1, w in ((0.44, 0.62, 0.16, 0.17), (0.47, 0.62, 0.36, 0.13)):
            q0, q1 = polar(a, r, z0), polar(a + (0 if w > 0.15 else 0), r + 0.09, z1)
            q0.y, q1.y = q0.y * 0.75, q1.y * 0.75
            o.feather(p("Dark" if w > 0.15 else "Cloth"), q0, q1, w, 0.03, polar(a + 90, 1))
            o.ball(p("Trim"), q1 + Vector((0, 0, 0.05)) + polar(a, 0.02), 0.032, segs=6, rings=3)
    for s in (-1, 1):  # épaules : lanières courtes, agrafes d'or
        for i in range(5):
            a = -70 + 35 * i
            o.feather(p("Dark"), (s * 0.58, 0.16 * math.sin(math.radians(a)), 1.5), (s * 0.78, 0.3 * math.sin(math.radians(a)), 1.12), 0.12, 0.03, (0, 1, 0))
        o.disc(p("Trim"), (s * 0.4, -0.27, 1.56), (s * 0.2, -1, 0.5), 0.1, 0.05, 10)
    m = o.T((0, -0.41, 1.2)) @ o.rot("X", 8)  # médaille à rayons, laurier
    o.disc(p("Trim"), (0, -0.4, 1.23), (0, -1, 0.1), 0.12, 0.05, 12)
    o.disc(p("Cloth"), (0, -0.43, 1.23), (0, -1, 0.1), 0.06, 0.05, 8)
    for k in range(10):
        a = math.pi * k / 5
        o.rod(p("Trim"), m @ Vector((0.12 * math.cos(a), 0, 0.03 + 0.12 * math.sin(a))), m @ Vector((0.2 * math.cos(a), 0, 0.03 + 0.2 * math.sin(a))), 0.025, 0.004, 4)
    o.cloth(p("Cloth"), 1.35, 1.5, 0.04, o.T((0, 0.36, 1.62)) @ o.rot("X", -9), 3, 0.09, 18)
    o.rod(p("Wood"), (0, 0.06, 0), (0, 0.06, 1.86), 0.06, 0.05, 8)
    o.ball(p("Wood"), (0, 0.06, 1.88), 0.12, segs=10, rings=6)
    for a in (45, 135, 225, 315):
        o.tine(p("Wood"), (0, 0.06, 0.2), polar(a, 0.3, 0.1) + Vector((0, 0.06, 0)), polar(a, 0.5, 0.0) + Vector((0, 0.06, 0.03)), r0=0.055, r1=0.045, segs=5)


def meule(p):  # moulin à grain de Pompéi : cône de lave, sablier de pierre qui tourne
    o.lathe(p("Stone"), [(0, 0), (0, 0.92), (0.24, 0.92), (0.24, 0.8), (0.18, 0.78), (0.18, 0.5), (0.3, 0.48), (0.95, 0.1), (0.95, 0)], segs=24)
    o.lathe(p("Cloth"), [(0.17, 0.48), (0.24, 0.5), (0.2, 0.78), (0.17, 0.8)], segs=24)  # farine
    revolve(p("Main"), [(0.32, 0.68), (0.42, 0.7), (0.86, 0.36), (1.02, 0.36), (1.5, 0.68), (1.6, 0.68), (1.6, 0.58), (1.02, 0.22), (0.86, 0.22), (0.34, 0.6)], segs=20)
    o.lathe(p("Trim"), [(1.4, 0), (1.42, 0.52), (1.5, 0.42), (1.58, 0.2), (1.61, 0)], segs=14)  # grain
    for z in (0.88, 1.0):
        revolve(p("Dark"), [(z - 0.035, 0.34), (z - 0.035, 0.41), (z + 0.035, 0.41), (z + 0.035, 0.34)], segs=16)
    for s in (-1, 1):
        beam(p("Wood"), (s * 0.34, 0, 0.94), (s * 1.12, 0, 0.94), 0.13)
        beam(p("Wood"), (s * 0.82, 0, 0.94), (s * 0.82, 0, 1.78), 0.1)
        o.box(p("Dark"), (s * 0.82, 0, 0.94), (0.16, 0.16, 0.18))
    beam(p("Wood"), (-0.98, 0, 1.78), (0.98, 0, 1.78), 0.13)
    for s in (-1, 1):
        o.tine(p("Dark"), (s * 0.82, 0, 1.72), (s * 0.7, 0, 1.6), (s * 0.63, 0, 1.52), r0=0.03, r1=0.03, segs=4)
    for x, y, h, r in ((-0.74, -0.86, 0.52, 0.27), (0.98, -0.5, 0.42, 0.24)):  # sacs
        o.lathe(p("Cream"), [(0, 0), (0.02, r * 0.9), (h * 0.35, r * 1.05), (h * 0.75, r * 0.75), (h * 0.85, r * 0.45), (h, r * 0.72), (h * 0.97, r * 0.55), (h * 0.9, 0)], o.T((x, y, 0)), 10)
        n.wire(p("Dark"), h * 0.85, r * 0.47, 0.04, 8, o.T((x, y, 0)))
        o.ball(p("Trim"), (x, y, h * 0.92), (r * 0.55, r * 0.55, 0.05), segs=8, rings=4)
    for k in range(3):  # épis
        q = Vector((-0.36 + 0.1 * k, -0.93, 0.25))
        o.rod(p("Trim"), q, q + Vector((-0.12 + 0.1 * k, -0.06, 0.3)), 0.012, 0.012, 3)
        o.ball(p("Trim"), q + Vector((-0.14 + 0.12 * k, -0.07, 0.36)), (0.035, 0.035, 0.09), segs=6, rings=4)


def cornu(p):  # cornu : le grand cor de guerre enroulé
    c = Vector((0, 0, 1.0))
    pts = [c + Vector((0.78 * math.cos(a), 0, 0.78 * math.sin(a))) for a in (math.radians(120 + 290 * i / 22) for i in range(23))]
    o.tine(p("Main"), *pts, r0=0.035, r1=0.1, segs=9)
    end, d = pts[-1], (pts[-1] - pts[-2]).normalized()
    bell = [end, end + d * 0.12 + Vector((-0.02, 0, 0.0)), end + d * 0.3 + Vector((-0.08, 0, 0.02))]
    o.tine(p("Main"), *bell, r0=0.1, r1=0.15, segs=9)
    m = o.along(bell[-1], bell[-1] + (bell[-1] - bell[-2]))
    o.lathe(p("Main"), [(-0.12, 0.13), (0.0, 0.17), (0.1, 0.26), (0.16, 0.38), (0.14, 0.38), (0.06, 0.24), (-0.1, 0.12)], m, 18)
    o.band(p("Trim"), 0.38, 0.38, 0.05, m @ o.T((0, 0, 0.15)), 18, 6)
    o.lathe(p("Dark"), [(-0.08, 0), (-0.08, 0.14), (0.05, 0.22), (0.02, 0)], m, 14)
    for i in range(2, 22, 4):
        o.disc(p("Trim"), pts[i], pts[i + 1] - pts[i - 1], 0.075 + 0.0035 * i, 0.07, 10)
    o.tine(p("Trim"), pts[0], pts[0] + (pts[0] - pts[1]).normalized() * 0.16, r0=0.035, r1=0.03, segs=7)
    o.disc(p("Trim"), pts[0] + (pts[0] - pts[1]).normalized() * 0.18, pts[0] - pts[1], 0.075, 0.05, 8)
    a, b = c + Vector((-0.78 * math.cos(math.radians(42)), 0, 0.78 * math.sin(math.radians(42)))), c + Vector((0.78 * math.cos(math.radians(42)), 0, -0.78 * math.sin(math.radians(42))))
    o.rod(p("Dark"), a, b, 0.055, 0.055, 8)  # traverse de bois
    for t in (0.0, 0.3, 0.5, 0.7, 1.0):
        o.disc(p("Trim"), a.lerp(b, t), b - a, 0.085, 0.07, 10)
    o.cloth(p("Cloth"), 0.72, 0.86, 0.03, o.T((0, 0.0, 1.0)) @ o.T((0, 0.02, 0.05)), 2, 0.05, 12, 0.22)
    o.box(p("Trim"), (0, 0.02, 1.03), (0.82, 0.07, 0.07))
    leaves(p("Trim"), (0, -0.05, 0.62), 0.13, -60, 240, 8, 0.1)
    for s in (-1, 1):  # deux lances plantées derrière
        q0, q1 = Vector((s * 0.3, 0.2, 0.0)), Vector((-s * 0.62, 0.2, 2.0))
        o.rod(p("Wood"), q0, q1, 0.03, 0.03, 6)
        u = (q1 - q0).normalized()
        o.loft(p("Steel"), [[q1 + u * z + Vector(k) for k in ((-w, 0, 0), (0, -0.025, 0), (w, 0, 0), (0, 0.025, 0))] for z, w in ((-0.02, 0.03), (0.1, 0.08))] + [[q1 + u * 0.36]])
    o.lathe(p("Stone"), [(-0.02, 0), (-0.02, 0.62), (0.14, 0.56), (0.24, 0.3), (0.24, 0)], Matrix.Diagonal((1, 0.72, 1, 1)), 9)


def trepied(p):  # trépied de l'oracle : trois serpents tressés portent la vasque en feu
    o.lathe(p("Stone"), [(0, 0), (0, 0.7), (0.1, 0.7), (0.1, 0.58), (0.2, 0.58), (0.2, 0)], segs=18)
    for k in range(3):
        a = 120 * k + 30
        tube(p("Main"), [*spiral(0.12, 0.12, 0.2, 1.0, a, a + 560, 18), polar(a + 580, 0.2, 1.1), polar(a + 594, 0.36, 1.18), polar(a + 600, 0.54, 1.17)], 0.1, 0.075, 8)
        head = polar(a + 600, 0.6, 1.17)
        o.ball(p("Main"), head, (0.13, 0.13, 0.075), segs=9, rings=6)
        for e in (-14, 14):
            o.ball(p("Lit"), polar(a + 600 + e, 0.66, 1.21), 0.025, segs=5, rings=3)
        o.tine(p("Cloth"), polar(a + 600, 0.7, 1.15), polar(a + 600, 0.82, 1.14), r0=0.014, r1=0.004, segs=3)
        o.tine(p("Trim"), polar(a, 0.44, 0.2), polar(a, 0.5, 0.6), polar(a, 0.62, 1.0), polar(a, 0.78, 1.46), r0=0.06, r1=0.045, segs=6)  # pieds
        o.ball(p("Trim"), polar(a, 0.46, 0.24), (0.12, 0.12, 0.07), segs=8, rings=4)
        o.band(p("Trim"), 0.1, 0.1, 0.035, o.T(polar(a, 0.86, 1.68)) @ o.rot("Z", a) @ o.rot("X", 90), 9, 4)
    for z in (0.62,):
        n.wire(p("Trim"), z, 0.5, 0.05, 18)
    o.lathe(p("Trim"), [(1.26, 0), (1.28, 0.32), (1.4, 0.6), (1.6, 0.76), (1.68, 0.84), (1.74, 0.84), (1.74, 0.76), (1.6, 0.66), (1.58, 0)], segs=20)
    for k in range(20):
        o.box(p("Dark"), (0.79, 0, 1.63), (0.04, 0.12, 0.05), o.rot("Z", 18 * k))
    for i in range(9):  # braises
        o.ball(p("Dark" if i % 2 else "Lit"), polar(40 * i, 0.42, 1.64), (0.14, 0.14, 0.1), segs=6, rings=4)
    for a, r, h, w in ((0, 0.0, 0.95, 0.4), (70, 0.34, 0.6, 0.24), (190, 0.36, 0.68, 0.26), (300, 0.34, 0.52, 0.24)):
        flame(p, polar(a, r, 1.62), h, w)


def trone(p):  # trône de César : lions d'or aux bras, coussin de pourpre
    for i in range(3):
        o.box(p("Stone"), (0, -0.05 - 0.02 * i, 0.05 + 0.1 * i), (1.9 - 0.24 * i, 1.7 - 0.24 * i, 0.1))
    o.box(p("Main"), (0, 0.05, 0.56), (1.1, 0.92, 0.5))
    for x in (-0.36, 0, 0.36):
        o.box(p("Dark"), (x, -0.415, 0.55), (0.28, 0.02, 0.36))
        o.star(p("Trim"), (x, -0.43, 0.55), 0.1, 0.03, points=6)
    o.box(p("Trim"), (0, 0.04, 0.82), (1.16, 0.98, 0.06))
    o.ball(p("Cloth"), (0, -0.02, 0.92), (0.47, 0.42, 0.13), segs=14, rings=8)
    for sx in (-1, 1):
        for sy in (-1, 1):
            o.ball(p("Trim"), (sx * 0.4, -0.02 + sy * 0.34, 0.9), 0.05, segs=6, rings=4)
    back = [(-0.58, 0.8), (0.58, 0.8), (0.58, 1.72), (0.5, 1.92), (0.3, 2.04), (0, 2.1), (-0.3, 2.04), (-0.5, 1.92), (-0.58, 1.72)]
    o.slab(p("Main"), back, 0.16, o.T((0, 0.45, 0)))
    o.slab(p("Trim"), [(u * 0.93, 0.8 + (v - 0.8) * 0.95) for u, v in back], 0.2, o.T((0, 0.45, 0)))
    o.slab(p("Cloth"), [(u * 0.8, 0.86 + (v - 0.8) * 0.83) for u, v in back], 0.24, o.T((0, 0.45, 0)))
    leaves(p("Trim"), (0, 0.31, 1.48), 0.26, -70, 80, 7, 0.13)
    leaves(p("Trim"), (0, 0.31, 1.48), 0.26, 250, 100, 7, 0.13)
    for k in range(9):  # soleil au sommet
        a = math.radians(20 * k + 10)
        o.rod(p("Trim"), (0.1 * math.cos(a), 0.45, 2.08 + 0.1 * math.sin(a)), (0.32 * math.cos(a), 0.45, 2.08 + 0.32 * math.sin(a)), 0.04, 0.008, 4)
    o.disc(p("Trim"), (0, 0.45, 2.1), (0, 1, 0), 0.13, 0.12, 12)
    for s in (-1, 1):
        o.box(p("Main"), (s * 0.6, -0.0, 1.0), (0.16, 0.86, 0.34))
        o.rod(p("Trim"), (s * 0.6, -0.42, 1.2), (s * 0.6, 0.4, 1.2), 0.1, 0.1, 9)
        with peau(p, "Trim", 260, 0.022, 1) as b:  # tête de lion
            o.ball(b, (s * 0.6, -0.46, 1.2), (0.17, 0.1, 0.18), segs=10, rings=7)
            o.ball(b, (s * 0.6, -0.56, 1.17), (0.085, 0.1, 0.075), segs=8, rings=6)
            for e in (-1, 1):
                o.ball(b, (s * 0.6 + e * 0.1, -0.5, 1.33), 0.05, segs=6, rings=4)
        for k in range(10):  # crinière
            d = Vector((math.cos(k * 0.628), 0, math.sin(k * 0.628)))
            o.tine(p("Trim"), Vector((s * 0.6, -0.42, 1.2)) + d * 0.12, Vector((s * 0.6, -0.4, 1.2)) + d * 0.225, r0=0.07, r1=0.03, segs=5)
        o.tine(p("Trim"), (s * 0.6, -0.4, 0.86), (s * 0.6, -0.46, 0.6), (s * 0.6, -0.42, 0.38), r0=0.09, r1=0.07, segs=6)
        for e in (-0.06, 0, 0.06):
            o.ball(p("Trim"), (s * 0.6 + e, -0.52, 0.34), (0.045, 0.08, 0.05), segs=6, rings=4)
        o.rod(p("Trim"), (s * 0.58, 0.45, 0.3), (s * 0.58, 0.45, 1.9), 0.07, 0.06, 8)
        o.ball(p("Trim"), (s * 0.58, 0.45, 1.97), 0.1, segs=8, rings=6)
    o.box(p("Cloth"), (0, -0.55, 0.305), (0.62, 0.32, 0.025))  # tapis sur les marches
    for i in range(3):
        o.box(p("Cloth"), (0, -0.71 - 0.1 * i, 0.255 - 0.1 * i), (0.62, 0.025, 0.12))
        o.box(p("Cloth"), (0, -0.755 - 0.1 * i, 0.205 - 0.1 * i), (0.62, 0.115, 0.025))


def ancre(p):  # ancre de galère, enroulée dans son cordage
    o.rod(p("Main"), (0, 0, 0.2), (0, 0, 1.92), 0.12, 0.085, 8)
    arc = [Vector((0.82 * math.sin(math.radians(a)), 0, 0.92 - 0.82 * math.cos(math.radians(a)))) for a in range(-78, 79, 12)]
    half = len(arc) // 2
    for side in (arc[half::-1], arc[half:]):
        o.tine(p("Main"), *side, r0=0.13, r1=0.07, segs=8)
        tip, d = side[-1], (side[-1] - side[-2]).normalized()
        inner = Vector((-d.z, 0, d.x)) * (1 if side[-1].x > 0 else -1)
        o.loft(p("Trim"), [[tip + d * u + inner * v + Vector((0, w, 0)) for w in (-t, t)] + [tip + d * u + inner * (v - 0.07) + Vector((0, w, 0)) for w in (t, -t)]
                           for u, v, t in ((-0.36, 0.2, 0.03), (-0.14, 0.1, 0.2), (0.06, 0.06, 0.13), (0.24, 0.02, 0.012))])
    o.rod(p("Dark"), (-0.62, 0, 1.6), (0.62, 0, 1.6), 0.085, 0.085, 8)  # jas de bois ferré
    for x in (-0.6, -0.3, 0.3, 0.6):
        o.disc(p("Trim"), (x, 0, 1.6), (1, 0, 0), 0.11, 0.07, 10)
    o.box(p("Trim"), (0, 0, 1.6), (0.3, 0.28, 0.2))
    o.band(p("Trim"), 0.19, 0.19, 0.07, o.T((0, 0, 2.08)) @ o.rot("X", 90), 14, 6)
    rope = spiral(0.17, 0.17, 1.42, 0.34, 0, 360 * 4, 32)
    o.tine(p("Cloth"), *rope, r0=0.05, r1=0.05, segs=5)
    o.tine(p("Cloth"), (0, -0.02, 1.9), (0.2, -0.12, 1.98), (0.46, -0.14, 1.72), (0.4, -0.16, 1.46), (0.17, -0.1, 1.44), r0=0.05, r1=0.05, segs=5)
    coil = [polar(30 * i, 0.5 - 0.0028 * 3 * i, 0.06 + 0.0045 * i) + Vector((0.0, -0.36, 0)) for i in range(38)]
    o.tine(p("Cloth"), *coil, r0=0.055, r1=0.055, segs=5)
    o.star(p("Lit"), (0, 0, 0), 0.17, 0.06, o.T((-0.34, -0.13, 0.4)) @ o.rot("Y", 18), inner=0.42)  # étoile de mer
    for x, z, r in ((0.5, 0.36, 0.06), (0.6, 0.44, 0.045), (0.42, 0.28, 0.05), (-0.62, 0.5, 0.05), (-0.7, 0.62, 0.04)):
        o.lathe(p("Cream"), [(0, 0), (0, r), (r * 1.1, r * 0.5), (r * 0.9, 0)], o.T((x, -0.11, z)) @ o.rot("X", 90), 7)
    for s, x, z in ((-1, -0.75, 0.66), (1, 0.77, 0.7), (1, 0.68, 0.5)):  # algues
        o.tine(p("Leaf"), (x, -0.06, z), (x + s * 0.05, -0.1, z - 0.24), (x - s * 0.04, -0.09, z - 0.46), r0=0.05, r1=0.012, segs=4)


def enseigne(p):  # enseigne de la légion : la main, les couronnes, la bannière XIII
    o.rod(p("Dark"), (0, 0, 0.1), (0, 0, 2.05), 0.05, 0.045, 8)
    for z, r in ((0.95, 0.075), (1.06, 0.06), (1.95, 0.075)):
        o.disc(p("Trim"), (0, 0, z), (0, 0, 1), r, 0.05, 10)
    o.rod(p("Trim"), (-0.58, 0, 1.92), (0.58, 0, 1.92), 0.035, 0.035, 8)
    for s in (-1, 1):
        o.loft(p("Trim"), [[(s * 0.58, -0.03, 1.9), (s * 0.58, 0.03, 1.9), (s * 0.58, 0.03, 1.94), (s * 0.58, -0.03, 1.94)], [(s * 0.66, -0.02, 1.82), (s * 0.66, 0.02, 1.82), (s * 0.66, 0.02, 2.02), (s * 0.66, -0.02, 2.02)],
                               [(s * 0.8, 0, 1.92)]])
        o.tine(p("Cloth"), (s * 0.55, -0.03, 1.9), (s * 0.63, -0.05, 1.5), (s * 0.58, -0.05, 1.16), r0=0.022, r1=0.035, segs=5)  # rubans
        o.ball(p("Trim"), (s * 0.58, -0.05, 1.12), (0.05, 0.03, 0.07), segs=6, rings=4)
    o.cloth(p("Cloth"), 1.0, 0.78, 0.03, o.T((0, -0.07, 1.89)), 2, 0.03, 12)
    for i in range(11):
        o.rod(p("Trim"), (-0.47 + 0.094 * i, -0.07, 1.12), (-0.47 + 0.094 * i, -0.07, 1.0), 0.025, 0.008, 4)
    for z in (1.82, 1.18):
        o.box(p("Trim"), (0, -0.115, z), (0.9, 0.03, 0.035))
    o.text(p("Trim"), "XIII", (0, -0.13, 1.5), 0.42, 0.04, 0.012)
    m = o.T((0, 0, 2.1))  # la main ouverte
    o.slab(p("Trim"), [(-0.09, 0), (0.09, 0), (0.13, 0.12), (0.12, 0.24), (-0.12, 0.24), (-0.13, 0.12)], 0.08, m)
    for i, h in enumerate((0.2, 0.25, 0.23, 0.17)):
        o.rod(p("Trim"), m @ Vector((-0.09 + 0.06 * i, 0, 0.22)), m @ Vector((-0.11 + 0.075 * i, 0, 0.24 + h)), 0.034, 0.026, 6)
    o.rod(p("Trim"), m @ Vector((-0.1, 0, 0.1)), m @ Vector((-0.23, -0.02, 0.26)), 0.036, 0.026, 6)
    for z, r in ((0.82, 0.24), (0.42, 0.2)):  # médaillons couronnés
        o.disc(p("Trim"), (0, -0.05, z), (0, -1, 0), r * 0.62, 0.1, 14)
        o.disc(p("Cloth"), (0, -0.09, z), (0, -1, 0), r * 0.44, 0.06, 12)
        o.star(p("Trim"), (0, -0.13, z), r * 0.34, 0.03)
        leaves(p("Leaf"), (0, -0.05, z), r * 0.86, -80, 80, 6, 0.11)
        leaves(p("Leaf"), (0, -0.05, z), r * 0.86, 260, 100, 6, 0.11)
    for s in (-1, 1):  # deux boucliers et des pilums au pied
        q = o.T((s * 0.42, -0.1, 0.42)) @ o.rot("Y", s * 14)
        pts = [(0.24 * math.sin(math.radians(a)), 0.05 - 0.13 * math.cos(math.radians(a))) for a in range(-75, 76, 25)]
        wall(p("Main"), pts, [-0.36] * 7, [0.36] * 7, 0.035, q)
        wall(p("Trim"), [(x * 1.03, y - 0.012) for x, y in pts], [0.33] * 7, [0.38] * 7, 0.05, q)
        wall(p("Trim"), [(x * 1.03, y - 0.012) for x, y in pts], [-0.38] * 7, [-0.33] * 7, 0.05, q)
        o.ball(p("Trim"), (0, -0.09, 0), (0.08, 0.06, 0.1), q, segs=8, rings=5)
        for k in (-1, 1):
            o.tine(p("Trim"), q @ Vector((0, -0.095, k * 0.12)), q @ Vector((k * 0.05, -0.09, k * 0.2)), q @ Vector((-k * 0.04, -0.09, k * 0.22)), q @ Vector((0, -0.09, k * 0.33)), r0=0.018, r1=0.012, segs=4)
        a, b = Vector((s * 0.2, 0.12, 0.1)), Vector((s * 0.78, 0.14, 1.15))
        o.rod(p("Wood"), a, b, 0.024, 0.024, 6)
        o.rod(p("Steel"), b, b + (b - a) * 0.22, 0.014, 0.012, 5)
        o.rod(p("Steel"), b + (b - a) * 0.22, b + (b - a) * 0.32, 0.045, 0.002, 4)
    o.lathe(p("Stone"), [(0, 0), (0, 0.72), (0.07, 0.72), (0.09, 0.62), (0.16, 0.6), (0.16, 0)], Matrix.Diagonal((1, 0.62, 1, 1)), 10)


def mannequin(p):  # mannequin d'entraînement : il tourne, masse d'un côté, bouclier de l'autre
    for a in (45, 135):
        d = polar(a, 0.72)
        beam(p("Wood"), (-d.x, -d.y, 0.07), (d.x, d.y, 0.07), 0.15)
        for s in (-1, 1):
            beam(p("Wood"), (s * d.x * 0.72, s * d.y * 0.72, 0.12), (0, 0, 0.55), 0.09)
    o.rod(p("Wood"), (0, 0, 0.05), (0, 0, 2.0), 0.085, 0.075, 8)
    o.lathe(p("Dark"), [(0.52, 0), (0.52, 0.13), (0.62, 0.13), (0.62, 0)], segs=10)
    o.lathe(p("Main"), [(0.62, 0), (0.62, 0.3), (0.74, 0.28), (1.0, 0.36), (1.26, 0.34), (1.38, 0.2), (1.42, 0)], Matrix.Diagonal((1, 0.8, 1, 1)), 14)  # corps de paille
    rng = random.Random(2)
    for i in range(26):  # paille qui dépasse
        a = 360 * i / 26
        for z, r, dz in ((0.64, 0.27, -0.2), (1.36, 0.17, 0.14)):
            q = polar(a, r, z)
            q.y *= 0.8
            if dz < 0 or i % 2:
                o.rod(p("Main"), q, q + polar(a, 0.08) + Vector((0, 0, dz * rng.uniform(0.7, 1.2))), 0.026, 0.006, 3)
    for z, r in ((0.74, 0.29), (1.27, 0.345)):
        n.wire(p("Dark"), z, r, 0.06, 14, Matrix.Diagonal((1, 0.8, 1, 1)))
    c = Vector((0, -0.285, 1.0))  # cible peinte
    for color, r, y in (("Cloth", 0.25, 0), ("Cream", 0.18, -0.012), ("Cloth", 0.11, -0.024), ("Trim", 0.045, -0.036)):
        o.disc(p(color), c + Vector((0, y, 0)), (0, -1, 0), r, 0.03, 16)
    for q, t in (((0.09, -0.34, 1.05), (0.16, -1, 0.1)), ((-0.12, -0.33, 0.9), (-0.2, -1, 0.25))):  # flèches
        q, d = Vector(q), Vector(t).normalized()
        o.rod(p("Wood"), q, q + d * 0.45, 0.014, 0.014, 5)
        for k in range(3):
            u = d.orthogonal().normalized()
            u.rotate(Matrix.Rotation(2.094 * k, 3, d))
            o.feather(p("Cloth"), q + d * 0.36 + u * 0.035, q + d * 0.47 + u * 0.035, 0.06, 0.008, u)
    beam(p("Wood"), (-0.86, 0, 1.52), (0.86, 0, 1.52), 0.11)  # bras
    o.lathe(p("Dark"), [(1.42, 0), (1.42, 0.13), (1.62, 0.13), (1.62, 0)], segs=10)
    o.ball(p("Main"), (0, 0, 1.86), (0.2, 0.2, 0.22), segs=12, rings=8)  # tête sous un casque de légionnaire
    o.lathe(p("Trim"), [(1.84, 0.23), (1.96, 0.235), (2.08, 0.19), (2.15, 0.1), (2.17, 0), ], segs=14)
    o.lathe(p("Trim"), [(1.83, 0.2), (1.83, 0.33), (1.87, 0.33), (1.88, 0.2)], segs=16)
    for s in (-1, 1):
        o.slab(p("Trim"), [(-0.09, 0.02), (0.08, 0.02), (0.05, -0.2), (-0.04, -0.24)], 0.03, o.T((s * 0.215, -0.04, 1.86)) @ o.rot("Z", 90))
    o.slab(p("Cloth"), [(0.27 * math.cos(math.radians(a)), 0.27 * math.sin(math.radians(a))) for a in range(0, 181, 18)] +
           [((0.47 if i % 2 else 0.43) * math.cos(math.radians(a)), (0.47 if i % 2 else 0.43) * math.sin(math.radians(a))) for i, a in enumerate(range(180, -1, -12))], 0.09, o.T((0, 0, 1.94)))
    m = o.T((-0.92, -0.06, 1.42)) @ o.rot("X", 90)  # bouclier d'osier
    o.lathe(p("Cloth"), [(0, 0), (0, 0.36), (0.05, 0.34), (0.09, 0.14), (0.09, 0)], m, 18)
    o.band(p("Trim"), 0.35, 0.35, 0.05, m @ o.T((0, 0, 0.02)), 18, 5)
    o.lathe(p("Trim"), [(0.06, 0), (0.06, 0.12), (0.14, 0.08), (0.17, 0)], m, 10)
    chain(p("Steel"), (0.8, 0, 1.46), (0.92, 0, 0.98), 0.1)  # masse à pointes
    o.ball(p("Steel"), (0.94, 0, 0.84), 0.16, segs=10, rings=7)
    for d in ((1, 0, 0), (-1, 0, 0), (0, 1, 0), (0, -1, 0), (0, 0, -1), (0.6, -0.6, 0.5), (-0.6, -0.6, 0.5), (0.6, -0.6, -0.5), (-0.6, -0.6, -0.5), (0.6, 0.6, 0.5), (-0.6, 0.6, -0.5)):
        d = Vector(d).normalized()
        o.rod(p("Steel"), Vector((0.94, 0, 0.84)) + d * 0.13, Vector((0.94, 0, 0.84)) + d * 0.26, 0.045, 0.004, 5)


def banquet(p):  # table du banquet : sanglier rôti, raisins, pain, coupes
    o.box(p("Main"), (0, 0, 0.66), (2.1, 1.0, 0.08))
    o.box(p("Trim"), (0, 0, 0.6), (2.0, 0.92, 0.06))
    for s in (-1, 1):  # pieds en pattes de lion
        for y in (-0.34, 0.34):
            o.tine(p("Trim"), (s * 0.82, y, 0.6), (s * 0.94, y, 0.42), (s * 0.84, y, 0.2), (s * 0.9, y, 0.05), r0=0.09, r1=0.05, segs=6)
            o.ball(p("Trim"), (s * 0.94, y, 0.04), (0.1, 0.075, 0.05), segs=7, rings=4)
        o.rod(p("Trim"), (s * 0.86, -0.34, 0.24), (s * 0.86, 0.34, 0.24), 0.03, 0.03, 6)
    o.rod(p("Trim"), (-0.86, 0, 0.24), (0.86, 0, 0.24), 0.03, 0.03, 6)
    o.box(p("Cloth"), (0, 0, 0.71), (0.9, 1.03, 0.02))  # chemin de table
    for y in (-0.52, 0.52):
        o.cloth(p("Cloth"), 0.9, 0.42, 0.025, o.T((0, y, 0.715)), 3, 0.03, 12)
    for i in range(10):
        o.rod(p("Trim"), (-0.4 + 0.089 * i, -0.52, 0.31), (-0.4 + 0.089 * i, -0.52, 0.22), 0.02, 0.008, 4)
    o.lathe(p("Trim"), [(0.72, 0), (0.72, 0.4), (0.8, 0.62), (0.77, 0.62), (0.75, 0)], Matrix.Diagonal((1, 0.68, 1, 1)), 20)  # plat
    with peau(p, "Dark", 620, 0.024, 2) as b:  # sanglier
        o.ball(b, (-0.02, 0, 0.98), (0.44, 0.24, 0.23), segs=14, rings=9)
        o.ball(b, (0.26, 0, 1.03), (0.24, 0.21, 0.22), segs=12, rings=8)
        o.limb(b, (0.42, 0, 1.0), (0.58, 0, 0.97), (0.74, 0, 0.92), r0=0.15, r1=0.075, segs=8)
        o.disc(b, (0.8, 0, 0.91), (1, 0, -0.1), 0.075, 0.05, 10)
        for s in (-1, 1):
            o.tine(b, (0.42, s * 0.1, 1.1), (0.36, s * 0.17, 1.25), r0=0.06, r1=0.015, segs=5)
            o.limb(b, (0.24, s * 0.17, 0.9), (0.42, s * 0.24, 0.82), r0=0.08, r1=0.045, segs=6)
            o.limb(b, (-0.26, s * 0.16, 0.9), (-0.1, s * 0.27, 0.82), r0=0.1, r1=0.05, segs=6)
        o.tine(b, (-0.44, 0, 1.04), (-0.55, 0, 1.12), (-0.5, 0, 1.2), r0=0.03, r1=0.02, segs=5)
    for s in (-1, 1):
        o.tine(p("Cream"), (0.68, s * 0.07, 0.92), (0.72, s * 0.12, 0.97), (0.7, s * 0.13, 1.05), r0=0.024, r1=0.004, segs=5)
    o.ball(p("Leaf"), (0.88, 0, 0.9), 0.085, segs=8, rings=6)  # pomme dans la gueule
    for i in range(10):  # salade autour du plat
        q = polar(36 * i + 12, 0.53, 0.8)
        o.ball(p("Leaf"), (q.x, q.y * 0.68, q.z), (0.1, 0.09, 0.04), segs=6, rings=3)
    for x, y in ((-0.82, -0.2), (-0.8, 0.02)):
        grapes(p, (x, y, 0.92), 0.075, 3)
    for x, y, r in ((0.84, -0.26, 0.15), (0.86, 0.28, 0.13)):  # miches entaillées
        o.ball(p("Wood"), (x, y, 0.77), (r, r, r * 0.62), segs=10, rings=6)
        for a in (0, 90):
            o.box(p("Cream"), (x, y, 0.77 + r * 0.58), (r * 1.1, 0.025, 0.02), o.I, o.rot("Z", a + 30))
    for x, y in ((-0.56, -0.38), (0.5, 0.4)):  # coupes
        o.lathe(p("Trim"), [(0.71, 0), (0.71, 0.08), (0.73, 0.02), (0.84, 0.02), (0.9, 0.09), (1.0, 0.1), (1.0, 0.08), (0.92, 0)], o.T((x, y, 0)), 10)
    o.lathe(p("Main"), [(0.71, 0), (0.71, 0.08), (0.82, 0.16), (0.98, 0.16), (1.1, 0.07), (1.24, 0.06), (1.27, 0.1), (1.24, 0)], o.T((-0.6, 0.32, 0)), 12)  # cruche
    o.tine(p("Trim"), (-0.6, 0.38, 1.2), (-0.6, 0.55, 1.16), (-0.6, 0.48, 0.96), r0=0.025, r1=0.025, segs=5)


def cage(p):  # le lion de l'arène dans sa cage à roulettes
    o.box(p("Wood"), (0, 0, 0.32), (2.0, 1.2, 0.14))
    for x in (-0.95, 0.95):
        o.box(p("Dark"), (x, 0, 0.32), (0.12, 1.26, 0.18))
    for x in (-0.66, 0.66):
        for s in (-1, 1):
            m = o.T((x, s * 0.68, 0.22)) @ o.rot("X", 90)
            o.lathe(p("Wood"), [(-0.05, 0), (-0.05, 0.22), (0.05, 0.22), (0.05, 0)], m, 12)
            o.disc(p("Dark"), (x, s * 0.74, 0.22), (0, 1, 0), 0.07, 0.05, 8)
            o.box(p("Dark"), (0, 0, 0), (0.38, 0.05, 0.12), m @ o.rot("Z", 40))
    for z in (0.44, 1.02, 1.58):
        for s in (-1, 1):
            o.box(p("Dark"), (0, s * 0.55, z), (1.9, 0.06, 0.07))
            o.box(p("Dark"), (s * 0.92, 0, z), (0.06, 1.12, 0.07))
    for i in range(9):
        for s in (-1, 1):
            if not (s < 0 and i in (3,)):
                o.rod(p("Steel"), (-0.92 + 0.23 * i, s * 0.55, 0.4), (-0.92 + 0.23 * i, s * 0.55, 1.6), 0.028, 0.028, 5)
    o.tine(p("Steel"), (-0.23, -0.55, 0.42), (-0.32, -0.6, 0.8), (-0.24, -0.55, 1.3), (-0.23, -0.55, 1.58), r0=0.028, r1=0.028, segs=5)  # barreau tordu
    for i in range(1, 5):
        for s in (-1, 1):
            o.rod(p("Steel"), (s * 0.92, -0.55 + 0.22 * i, 0.4), (s * 0.92, -0.55 + 0.22 * i, 1.6), 0.028, 0.028, 5)
    o.box(p("Wood"), (0, 0, 1.66), (2.08, 1.3, 0.1))
    for i in range(7):  # toit : crans de fer
        o.box(p("Dark"), (-0.93 + 0.31 * i, 0, 1.72), (0.08, 1.32, 0.05))
    o.box(p("Trim"), (0.0, -0.66, 1.66), (0.72, 0.05, 0.24))
    o.text(p("Dark"), "LEO", (0, -0.69, 1.66), 0.2, 0.02, 0.008)
    with peau(p, "Main", 900, 0.026, 2) as b:  # lion debout, la tête vers la caméra
        o.ball(b, (0.22, 0, 0.98), (0.3, 0.2, 0.22), segs=12, rings=8)
        o.ball(b, (-0.16, -0.02, 1.0), (0.26, 0.21, 0.25), segs=12, rings=8)
        o.ball(b, (0.46, 0.02, 0.98), (0.2, 0.18, 0.21), segs=10, rings=7)
        for x, y in ((-0.28, -0.13), (-0.2, 0.13), (0.42, -0.12), (0.52, 0.13)):
            o.limb(b, (x, y, 0.9), (x + 0.02, y, 0.66), (x - 0.03, y, 0.46), r0=0.1, r1=0.06, segs=7)
            o.ball(b, (x - 0.07, y, 0.43), (0.09, 0.065, 0.045), segs=7, rings=4)
        o.ball(b, (-0.34, -0.2, 1.18), (0.15, 0.15, 0.16), segs=10, rings=8)
        o.ball(b, (-0.38, -0.34, 1.12), (0.085, 0.1, 0.075), segs=8, rings=6)
        o.tine(b, (0.62, 0.04, 1.06), (0.78, 0.06, 0.98), (0.8, 0.02, 0.72), r0=0.035, r1=0.028, segs=6)
    face = Vector((-0.34, -0.2, 1.18))
    look = o.T(face) @ o.rot("Z", -14)
    for r, k, y, l in ((0.17, 13, 0.02, 0.2), (0.14, 11, 0.12, 0.24)):  # crinière
        for i in range(k):
            a = 2 * math.pi * i / k
            d = Vector((math.cos(a), 0, math.sin(a)))
            o.tine(p("Cloth"), look @ (d * r + Vector((0, y, 0))), look @ (d * (r + l) + Vector((0, y + 0.1, -0.03))), r0=0.075, r1=0.01, segs=5)
    for s in (-1, 1):
        o.ball(p("Main"), look @ Vector((s * 0.12, -0.02, 0.16)), 0.045, segs=6, rings=4)
        o.ball(p("Dark"), look @ Vector((s * 0.06, -0.14, 0.05)), 0.02, segs=6, rings=4)
    o.ball(p("Dark"), look @ Vector((-0.01, -0.235, -0.02)), (0.035, 0.025, 0.025), segs=6, rings=4)
    o.ball(p("Cloth"), (0.8, 0.02, 0.68), (0.05, 0.05, 0.08), segs=7, rings=5)


def baliste(p):  # baliste : l'arbalète géante, son trait prêt à partir (vers la droite)
    top = 1.18
    beam(p("Main"), (-1.05, 0, top - 0.09), (0.86, 0, top - 0.09), 0.17)
    o.box(p("Dark"), (-0.1, 0, top + 0.01), (1.8, 0.1, 0.05))
    for x, y in ((0.55, -0.62), (0.55, 0.62), (-0.75, 0)):  # chevalet
        beam(p("Main"), (0.1 if y else -0.05, y * 0.15, top - 0.16), (x, y, 0.04), 0.12)
        o.box(p("Trim"), (x, y, 0.05), (0.2, 0.2, 0.08))
    beam(p("Main"), (-0.5, 0, 0.36), (0.36, 0, 0.6), 0.08)
    beam(p("Main"), (0.42, -0.42, 0.4), (0.42, 0.42, 0.4), 0.08)
    for z in (top - 0.3, top + 0.34):  # cadre des ressorts
        o.box(p("Main"), (0.6, 0, z), (0.3, 1.1, 0.1))
        o.box(p("Trim"), (0.6, 0, z), (0.32, 0.9, 0.05))
    for s in (-1, 1):
        for y in (0.18, 0.52):
            o.box(p("Main"), (0.6, s * y, top + 0.02), (0.26, 0.09, 0.6))
        for z in (top - 0.38, top + 0.42):
            o.disc(p("Trim"), (0.6, s * 0.35, z), (0, 0, 1), 0.14, 0.09, 10)
        o.rod(p("Cloth"), (0.6, s * 0.35, top - 0.26), (0.6, s * 0.35, top + 0.3), 0.115, 0.115, 8)
        o.tine(p("Dark"), (0.6, s * 0.35, top + 0.02), (0.42, s * 0.72, top + 0.03), (0.12, s * 1.06, top + 0.05), r0=0.065, r1=0.045, segs=6)
        o.ball(p("Trim"), (0.11, s * 1.07, top + 0.05), 0.065, segs=7, rings=5)
        o.rod(p("Cloth"), (0.12, s * 1.06, top + 0.05), (-0.62, 0, top + 0.08), 0.02, 0.02, 4)
        wheel(p, o.T((-0.9, s * 0.2, top - 0.08)) @ o.rot("X", 90), 0.2, 0.05, 6, "Trim", "Trim", "Dark")
    o.rod(p("Dark"), (-0.9, -0.2, top - 0.08), (-0.9, 0.2, top - 0.08), 0.07, 0.07, 8)
    o.rod(p("Wood"), (-0.62, 0, top + 0.08), (0.98, 0, top + 0.08), 0.045, 0.045, 7)  # trait
    o.loft(p("Steel"), [[(x, -w, top + 0.08), (x, 0, top + 0.08 - t), (x, w, top + 0.08), (x, 0, top + 0.08 + t)] for x, w, t in ((0.94, 0.06, 0.05), (1.04, 0.17, 0.05))] + [[(1.44, 0, top + 0.08)]])
    for a in (90, 210, 330):
        d = Vector((0, math.cos(math.radians(a)), math.sin(math.radians(a))))
        o.feather(p("Cloth"), Vector((-0.6, 0, top + 0.08)) + d * 0.1, Vector((-0.28, 0, top + 0.08)) + d * 0.09, 0.16, 0.015, d)
    for i in range(3):  # réserve de traits
        q = Vector((-0.1 + 0.02 * i, -0.72 - 0.09 * i, 0.06))
        o.rod(p("Wood"), q + Vector((-0.6, 0, 0)), q + Vector((0.45, 0.02 * i, 0)), 0.035, 0.035, 6)
        o.rod(p("Steel"), q + Vector((0.45, 0.02 * i, 0)), q + Vector((0.72, 0.03 * i, 0)), 0.08, 0.004, 4)


def tambour(p):  # le grand tambour des rameurs et ses maillets
    m = o.T((0, 0, 1.06)) @ o.rot("X", 90)
    prof = [(-0.5, 0.72), (-0.22, 0.86), (0, 0.89), (0.22, 0.86), (0.5, 0.72)]
    o.lathe(p("Main"), [(-0.48, 0)] + prof + [(0.48, 0)], m, 24)
    for s in (-1, 1):
        o.lathe(p("Cream"), [(s * 0.49, 0.74), (s * 0.53, 0.68), (s * 0.545, 0)] if s > 0 else [(s * 0.545, 0), (s * 0.53, 0.68), (s * 0.49, 0.74)], m, 24)
        revolve(p("Trim"), [(s * 0.38, 0.76), (s * 0.38, 0.84), (s * 0.5, 0.78), (s * 0.5, 0.7)], m, 24)
        for k in range(16):
            o.ball(p("Dark"), m @ polar(22.5 * k, 0.8, s * 0.45), 0.035, segs=5, rings=3)
    for k in range(16):  # cordes en zigzag
        a, b = 22.5 * k, 22.5 * k + 11.25
        q0, q1, mid = polar(a, 0.82, 0.38), polar(b, 0.82, -0.38), polar((a + b) / 2, 0.91, 0)
        o.tine(p("Dark"), m @ q0, m @ mid, m @ q1, r0=0.02, r1=0.02, segs=3)
        o.tine(p("Dark"), m @ q1, m @ polar(b + 5.6, 0.91, 0), m @ polar(a + 22.5, 0.82, 0.38), r0=0.02, r1=0.02, segs=3)
    f = o.T((0, -0.55, 1.06))  # trirème peinte sur la peau
    o.slab(p("Cloth"), [(-0.4, -0.06), (-0.3, -0.18), (0.3, -0.18), (0.48, -0.1), (0.36, -0.06), (0.4, 0.1), (0.3, -0.02), (-0.34, -0.02), (-0.44, 0.12)], 0.02, f)
    o.slab(p("Cloth"), [(-0.2, 0.05), (0.2, 0.05), (0.23, 0.34), (-0.23, 0.34)], 0.02, f)
    for i in range(5):
        o.box(p("Cloth"), (-0.24 + 0.12 * i, 0, -0.24), (0.025, 0.02, 0.12), f, o.rot("Y", 14))
    for y in (-0.34, 0.34):  # chevalet
        for s in (-1, 1):
            beam(p("Wood"), (s * 0.2, y, 0.1), (s * 0.98, y, 0.86), 0.12)
            beam(p("Wood"), (s * 0.82, y, 0.04), (s * 0.82, y, 0.72), 0.1)
        beam(p("Wood"), (-0.98, y, 0.07), (0.98, y, 0.07), 0.13)
    for x in (-0.82, 0.82):
        beam(p("Wood"), (x, -0.5, 0.07), (x, 0.5, 0.07), 0.12)
    for s in (-1, 1):  # maillets
        a, b = Vector((s * 1.02, -0.62, 0.5)), Vector((s * 0.3, -0.72, 1.32))
        o.rod(p("Wood"), a, b, 0.035, 0.03, 7)
        o.ball(p("Cloth"), b, 0.13, segs=10, rings=7)
        o.disc(p("Trim"), a.lerp(b, 0.84), b - a, 0.055, 0.06, 8)


def statue(p):  # statue du champion, glaive levé
    o.box(p("Dark"), (0, 0, 0.05), (1.02, 0.86, 0.1))
    o.box(p("Stone"), (0, 0, 0.3), (0.84, 0.7, 0.42))
    o.box(p("Dark"), (0, 0, 0.53), (0.94, 0.8, 0.08))
    o.box(p("Trim"), (0, -0.36, 0.3), (0.6, 0.03, 0.24))
    o.text(p("Dark"), "VICTOR", (0, -0.38, 0.3), 0.15, 0.02, 0.006)
    m = o.T((0, 0, 0.57))
    hand, fist = (-0.46, -0.1, 1.98), (0.42, -0.34, 1.2)
    with peau(p, "Main", 1300, 0.016, 1) as b:
        person(b, m, ((-0.44, -0.04, 1.64), hand), ((0.44, -0.12, 1.16), fist), 0.12, 0.2)
    h = m @ o.T((0, -0.02, 1.7))  # casque à crinière, sans visage
    o.lathe(p("Trim"), [(-0.03, 0.135), (0.05, 0.14), (0.12, 0.1), (0.155, 0)], h, 12)
    o.lathe(p("Trim"), [(-0.04, 0.12), (-0.04, 0.2), (-0.01, 0.2), (-0.01, 0.12)], h, 14)
    wall(p("Trim"), [polar(a, 0.14).xy for a in range(190, 351, 20)], [-0.17] * 9, [-0.03] * 9, 0.02, h)
    o.slab(p("Cloth"), [(0.15 * math.cos(math.radians(a)), 0.15 * math.sin(math.radians(a))) for a in range(20, 221, 25)] +
           [(0.27 * math.cos(math.radians(a)), 0.27 * math.sin(math.radians(a))) for a in range(220, 19, -20)], 0.06, h @ o.rot("Z", 90))
    g = m @ o.T(hand) @ o.rot("Y", -8)  # glaive
    o.loft(p("Steel"), [[(-w, 0, z), (0, -0.02, z), (w, 0, z), (0, 0.02, z)] for z, w in ((0.1, 0.05), (0.52, 0.045))] + [[(0, 0, 0.68)]], g)
    o.box(p("Trim"), (0, 0, 0.09), (0.2, 0.06, 0.04), g)
    o.ball(p("Trim"), (0, 0, -0.1), 0.045, g, segs=7, rings=5)
    q = m @ o.T((0.44, -0.42, 1.12)) @ o.rot("Z", 12)  # grand bouclier
    pts = [(0.27 * math.sin(math.radians(a)), 0.1 - 0.17 * math.cos(math.radians(a))) for a in range(-75, 76, 25)]
    wall(p("Cloth"), pts, [-0.44] * 7, [0.4] * 7, 0.03, q)
    for z in (-0.44, 0.36):
        wall(p("Trim"), [(x * 1.03, y - 0.012) for x, y in pts], [z] * 7, [z + 0.05] * 7, 0.05, q)
    o.ball(p("Trim"), (0, -0.07, 0), (0.08, 0.06, 0.09), q, segs=8, rings=5)
    leaves(p("Trim"), (0, -0.08, 0), 0.16, -240, 60, 9, 0.08, q)
    o.cloth(p("Cloth"), 0.6, 1.1, 0.03, m @ o.T((0, 0.2, 1.44)) @ o.rot("X", -8), 2.5, 0.06, 12)
    ov = m @ Matrix.Diagonal((1, 0.76, 1, 1))
    revolve(p("Trim"), [(0.92, 0.15), (0.92, 0.205), (1.0, 0.195), (1.0, 0.15)], ov, 14)  # ceinture et lanières
    o.disc(p("Trim"), m @ Vector((0, -0.16, 0.96)), (0, -1, 0), 0.06, 0.04, 8)
    for k in range(12):
        a = 30 * k + 15
        o.feather(p("Cloth"), ov @ polar(a, 0.19, 0.95), ov @ polar(a, 0.31, 0.6), 0.14, 0.025, polar(a + 90, 1))
        o.ball(p("Trim"), ov @ polar(a, 0.315, 0.63), 0.024, segs=5, rings=3)
    for s in (-1, 1):  # jambières et brassards
        q = m @ Vector((s * 0.2, s * 0.12, 0))
        o.rod(p("Trim"), q + Vector((-s * 0.005, -0.015, 0.14)), q + Vector((-s * 0.025, -0.04, 0.46)), 0.075, 0.105, 9)
    for a0, a1 in ((Vector((-0.44, -0.04, 1.64)), Vector(hand)), (Vector((0.44, -0.12, 1.16)), Vector(fist))):
        o.rod(p("Trim"), m @ a0.lerp(a1, 0.3), m @ a0.lerp(a1, 0.75), 0.08, 0.07, 8)


def ble(p):  # chariot de blé, gerbes jusqu'en haut
    rng = random.Random(6)
    for y in (-0.56, 0.56):
        wheel(p, o.T((-0.05, y, 0.42)) @ o.rot("X", 90), 0.42, 0.075, 8, "Dark", "Wood", "Trim")
    o.rod(p("Dark"), (-0.05, -0.66, 0.42), (-0.05, 0.66, 0.42), 0.04, 0.04, 6)
    o.box(p("Wood"), (0, 0, 0.56), (1.6, 0.84, 0.08))
    for s in (-1, 1):
        for i in range(7):  # ridelles
            x = -0.75 + 0.25 * i
            o.rod(p("Wood"), (x, s * 0.4, 0.58), (x * 1.08, s * 0.52, 1.02), 0.028, 0.028, 5)
        beam(p("Wood"), (-0.86, s * 0.53, 1.02), (0.86, s * 0.53, 1.02), 0.07)
        beam(p("Wood"), (0.7, s * 0.3, 0.54), (1.35, s * 0.22, 0.2), 0.07)
    beam(p("Wood"), (1.3, -0.34, 0.22), (1.3, 0.34, 0.22), 0.07)
    o.box(p("Dark"), (0.98, 0, 0.12), (0.08, 0.08, 0.5))
    o.ball(p("Main"), (0, 0, 0.86), (0.78, 0.46, 0.42), segs=14, rings=8)

    def gerbe(c, d, k):
        m = o.T(c) @ Vector(d).to_track_quat("Z", "Y").to_matrix().to_4x4() @ Matrix.Scale(k, 4)
        o.lathe(p("Main"), [(-0.4, 0), (-0.42, 0.2), (0, 0.1), (0.32, 0.24), (0.4, 0)], m, 10)
        o.lathe(p("Cloth"), [(-0.06, 0.1), (-0.05, 0.135), (0.05, 0.135), (0.06, 0.1)], m, 10)
        for i in range(17):  # épis
            a, r = 137.5 * i, 0.065 * math.sqrt(i)
            q0, d1 = polar(a, r, 0.3), (polar(a, r * 1.5, 0.34 + rng.uniform(-0.04, 0.04))).normalized()
            for z0, z1, r0, r1 in ((0, 0.14, 0.03, 0.05), (0.14, 0.36, 0.05, 0.004)):
                o.rod(p("Trim"), m @ (q0 + d1 * z0), m @ (q0 + d1 * z1), r0 * k, r1 * k, 4)

    for c, d, k in (((-0.5, -0.14, 1.26), (-0.4, -0.25, 1), 1.0), ((-0.05, -0.2, 1.38), (-0.05, -0.35, 1), 1.1), ((0.42, -0.16, 1.26), (0.45, -0.25, 1), 1.0), ((-0.28, 0.2, 1.42), (-0.2, 0.3, 1), 1.0),
                    ((0.24, 0.2, 1.42), (0.25, 0.3, 1), 1.0)):
        gerbe(c, d, k)
    a, b = Vector((0.5, -0.36, 0.9)), Vector((0.98, -0.5, 1.75))  # fourche
    o.rod(p("Wood"), a, b, 0.028, 0.028, 6)
    for e in (-0.12, 0, 0.12):
        o.tine(p("Steel"), b, b + Vector((e, 0, 0.08)), b + Vector((e * 1.2 + 0.09, -0.02, 0.36)), r0=0.024, r1=0.008, segs=4)
    pts = [Vector((-0.62, -0.57, 1.0)) + Vector((0.26 * math.cos(math.radians(t)), 0, 0.26 * math.sin(math.radians(t)))) for t in range(-60, 171, 33)]
    o.tine(p("Steel"), *pts, r0=0.03, r1=0.006, segs=4)
    o.rod(p("Cloth"), pts[0], pts[0] + Vector((-0.12, 0, -0.2)), 0.035, 0.035, 6)


# --- Paliers 21 à 40 ---------------------------------------------------------------------------------------------------
def taureau(p):  # taureau de bronze qui charge, cornes d'or
    o.box(p("Stone"), (0.02, 0, 0.07), (1.9, 0.86, 0.14))
    o.box(p("Dark"), (0.02, 0, 0.02), (2.02, 0.98, 0.05))
    with peau(p, "Main", 1700, 0.024, 2) as b:
        for c, r in (((0.36, 0, 0.98), (0.36, 0.3, 0.37)), ((-0.42, 0, 0.94), (0.33, 0.26, 0.32)), ((-0.04, 0, 0.94), (0.42, 0.26, 0.29)), ((0.34, 0, 1.26), (0.27, 0.17, 0.2)),
                     ((0.92, 0, 0.98), (0.19, 0.17, 0.2)), ((1.04, 0, 0.8), (0.12, 0.12, 0.17))):
            o.ball(b, c, r, segs=14, rings=9)
        o.limb(b, (0.5, 0, 1.12), (0.86, 0, 1.0), r0=0.25, r1=0.18, segs=10)
        for x, s, kn, an in ((0.44, -1, (0.66, 0.62), (0.52, 0.42)), (0.44, 1, (0.5, 0.48), (0.42, 0.2)), (-0.5, -1, (-0.62, 0.54), (-0.72, 0.2)), (-0.5, 1, (-0.42, 0.54), (-0.52, 0.2))):
            o.limb(b, (x, s * 0.17, 0.86), (kn[0], s * 0.18, kn[1]), r0=0.15, r1=0.085, segs=8)
            o.limb(b, (kn[0], s * 0.18, kn[1]), (an[0], s * 0.18, an[1]), r0=0.075, r1=0.055, segs=8)
        for s in (-1, 1):
            o.limb(b, (0.84, s * 0.14, 1.08), (0.8, s * 0.32, 1.04), r0=0.06, r1=0.03, segs=6)
        o.ball(b, (-0.38, 0, 0.62), (0.08, 0.06, 0.08), segs=7, rings=5)
    for x, s, z in ((0.5, -1, 0.35), (0.42, 1, 0.14), (-0.72, -1, 0.14), (-0.52, 1, 0.14)):  # sabots
        o.lathe(p("Dark"), [(0, 0), (0, 0.095), (0.1, 0.065), (0.1, 0)], o.T((x, s * 0.18, z)), 8)
    for s in (-1, 1):
        tube(p("Trim"), smooth([(0.9, s * 0.12, 1.12), (0.92, s * 0.36, 1.16), (1.02, s * 0.52, 1.28), (1.16, s * 0.5, 1.5)]), 0.075, 0.008, 8)
        o.ball(p("Lit"), (1.03, s * 0.135, 1.02), 0.035, segs=6, rings=4)
        o.ball(p("Dark"), (1.13, s * 0.06, 0.78), 0.03, segs=6, rings=4)
    o.band(p("Trim"), 0.075, 0.075, 0.025, o.T((1.15, 0, 0.7)) @ o.rot("Y", 90) @ o.rot("Z", 0), 10, 4)
    tube(p("Main"), smooth([(-0.72, 0, 1.02), (-0.92, 0, 1.18), (-1.02, 0.05, 1.0), (-0.94, 0.1, 0.72)]), 0.04, 0.028, 6)
    o.ball(p("Dark"), (-0.93, 0.1, 0.64), (0.06, 0.06, 0.13), segs=7, rings=5)
    arc = [Vector((0.58 + 0.04 * math.cos(a), 0.34 * math.sin(a), 1.02 + 0.38 * math.cos(a))) for a in (2 * math.pi * i / 16 for i in range(17))]
    tube(p("Cloth"), arc, 0.05, 0.05, 5)  # guirlande
    for i, q in enumerate(arc[:-1]):
        o.ball(p("Leaf" if i % 2 else "Trim"), q + (q - Vector((0.58, 0, 1.02))).normalized() * 0.04, 0.05, segs=5, rings=4)
    k = 10
    for color, w, r in (("Cloth", 0.3, 0.3), ("Trim", 0.36, 0.292)):  # caparaçon
        o.loft(p(color), [[(x, -r * 1.02 * math.cos(a), 0.95 + r * 1.06 * math.sin(a)) for a in (math.radians(-5 + 190 * i / k) for i in range(k + 1))] +
                          [(x, -r * 0.9 * math.cos(a), 0.95 + r * 0.93 * math.sin(a)) for a in (math.radians(185 - 190 * i / k) for i in range(k + 1))] for x in (-0.14 - w / 2, -0.14 + w / 2)])


def tente(p):  # tente du général : toile rayée, festons d'or, tapis et braseros
    o.box(p("Wood"), (0, 0, 0.04), (2.1, 1.7, 0.08))
    o.box(p("Cloth"), (0, -0.62, 0.09), (0.6, 0.7, 0.03))
    w, d, h, top = 0.82, 0.6, 0.78, 1.42
    for i in range(8):  # murs en bandes
        x = -w + w / 8 + w * i / 4
        for y in (-d, d):
            if not (y < 0 and i in (3, 4)):
                o.box(p("Cloth" if i % 2 else "Main"), (x, y, 0.08 + h / 2), (w / 4, 0.05, h))
    for i in range(6):
        y = -d + d / 6 + d * i / 3
        for x in (-w, w):
            o.box(p("Main" if i % 2 else "Cloth"), (x, y, 0.08 + h / 2), (0.05, d / 3, h))
    o.box(p("Lit"), (0, 0.1, 0.44), (0.7, 0.06, 0.7))  # lumière au fond
    for s in (-1, 1):  # pans relevés
        o.loft(p("Main"), [[(s * 0.2, -d - 0.03, 0.86), (s * 0.22, -d - 0.03, 0.86), (s * 0.24, -d + 0.02, 0.86), (s * 0.2, -d + 0.02, 0.86)],
                           [(s * 0.1, -d - 0.14, 0.62), (s * 0.24, -d - 0.12, 0.62), (s * 0.24, -d + 0.02, 0.62), (s * 0.14, -d - 0.02, 0.62)],
                           [(s * 0.19, -d - 0.08, 0.4), (s * 0.25, -d - 0.08, 0.4), (s * 0.25, -d, 0.4), (s * 0.19, -d, 0.4)],
                           [(s * 0.14, -d - 0.12, 0.1), (s * 0.27, -d - 0.1, 0.1), (s * 0.27, -d + 0.02, 0.1), (s * 0.16, -d, 0.1)]])
        o.box(p("Trim"), (s * 0.22, -d - 0.05, 0.4), (0.11, 0.12, 0.05))
    eaves, ridge = 0.86, 0.42
    corner = [(-w - 0.14, -d - 0.14), (w + 0.14, -d - 0.14), (w + 0.14, d + 0.14), (-w - 0.14, d + 0.14)]
    o.loft(p("Main"), [[(x, y, eaves) for x, y in corner], [(x * 0.72, y * 0.55, 1.1) for x, y in corner], [(x * 0.44, y * 0.05, top) for x, y in corner]])
    for s in (-1, 1):  # bandes de couleur du toit
        for x0, x1, q0, q1 in ((-0.62, -0.38, -0.3, -0.18), (-0.12, 0.12, -0.06, 0.06), (0.38, 0.62, 0.18, 0.3)):
            y = s * (d + 0.14)
            o.loft(p("Cloth"), [[(x0, y * 1.005, eaves + z), (x1, y * 1.005, eaves + z), (x1, y * 0.95, eaves - 0.02), (x0, y * 0.95, eaves - 0.02)] for z in (0.012,)] +
                   [[(a, y * k, z + 0.014), (b, y * k, z + 0.014), (b, y * k * 0.9, z - 0.02), (a, y * k * 0.9, z - 0.02)] for a, b, k, z in ((x0 * 0.8, x1 * 0.8, 0.55, 1.1), (q0, q1, 0.06, top))])
    for i in range(9):  # festons
        for s in (-1, 1):
            o.slab(p("Trim"), [(-0.11, 0), (0.11, 0), (0.07, -0.1), (0, -0.14), (-0.07, -0.1)], 0.03, o.T((-0.86 + 0.215 * i, s * (d + 0.14), eaves + 0.02)))
            if i < 7:
                o.slab(p("Trim"), [(-0.11, 0), (0.11, 0), (0.07, -0.1), (0, -0.14), (-0.07, -0.1)], 0.03, o.T((s * (w + 0.14), -0.64 + 0.213 * i, eaves + 0.02)) @ o.rot("Z", 90))
    o.rod(p("Trim"), (-0.46, 0, top + 0.01), (0.46, 0, top + 0.01), 0.04, 0.04, 6)
    for s in (-1, 1):
        o.rod(p("Wood"), (s * 0.42, 0, top), (s * 0.42, 0, top + 0.4), 0.022, 0.018, 5)
        o.cloth(p("Cloth"), 0.36, 0.17, 0.018, o.T((s * 0.42 + 0.19, 0, top + 0.39)), 1.3, 0.03, 6, 0.0)
        o.ball(p("Trim"), (s * 0.42, 0, top + 0.43), 0.04, segs=6, rings=4)
        for y in (-1, 1):  # haubans et piquets
            a, b = Vector((s * (w + 0.13), y * (d + 0.13), eaves)), Vector((s * 1.02, y * 0.82, 0.12))
            o.rod(p("Cream"), a, b, 0.012, 0.012, 4)
            o.rod(p("Wood"), b + Vector((0, 0, 0.06)), b - Vector((0, 0, 0.06)), 0.03, 0.02, 5)
        m = o.T((s * 0.44, -0.78, 0.08))
        for a in (90, 210, 330):
            o.rod(p("Trim"), m @ polar(a, 0.09), m @ polar(a, 0.05, 0.28), 0.014, 0.014, 4)
        o.lathe(p("Trim"), [(0.24, 0), (0.25, 0.05), (0.31, 0.11), (0.33, 0.11), (0.31, 0)], m, 9)
        flame(p, (s * 0.44, -0.78, 0.38), 0.2, 0.07)
    q = o.T((-0.62, -0.7, 0.36)) @ o.rot("X", -12)  # bouclier et lances contre la toile
    o.lathe(p("Trim"), [(0, 0), (0, 0.21), (0.04, 0.18), (0.07, 0)], q @ o.rot("X", 90), 14)
    o.lathe(p("Cloth"), [(0.012, 0.18), (0.05, 0.15), (0.075, 0.05), (0.06, 0.05), (0.0, 0.15)], q @ o.rot("X", 90), 14)


def trident(p):  # trident de Neptune, dressé dans la vague
    rng = random.Random(9)
    o.rod(p("Main"), (0, 0, 0.1), (0, 0, 1.3), 0.05, 0.055, 9)
    for z, r in ((0.62, 0.08), (0.9, 0.075), (1.22, 0.085), (1.3, 0.1)):
        o.lathe(p("Trim"), [(-0.04, 0.05), (-0.02, r), (0.02, r), (0.04, 0.05)], o.T((0, 0, z)), 9)
    for z in range(6):
        o.rod(p("Dark"), polar(60 * z, 0.054, 0.64), polar(60 * z + 60, 0.056, 0.88), 0.012, 0.012, 3)
    for s in (-1, 1):
        tube(p("Main"), smooth([(0, 0, 1.3), (s * 0.24, 0, 1.36), (s * 0.4, 0, 1.52), (s * 0.4, 0, 1.78), (s * 0.35, 0, 1.96)]), 0.065, 0.045, 8)
        tube(p("Trim"), smooth([(s * 0.2, 0, 1.33), (s * 0.3, -0.02, 1.2), (s * 0.44, -0.02, 1.22), (s * 0.42, -0.02, 1.34), (s * 0.34, -0.02, 1.32)]), 0.032, 0.012, 6)
    o.rod(p("Main"), (0, 0, 1.3), (0, 0, 2.08), 0.06, 0.045, 8)
    for x, z in ((-0.35, 1.94), (0, 2.06), (0.35, 1.94)):  # fers à barbelures
        o.slab(p("Trim"), [(-0.045, 0), (-0.15, -0.09), (0, 0.42), (0.15, -0.09), (0.045, 0)], 0.055, o.T((x, 0, z)))
        o.loft(p("Trim"), [[(x - 0.03, 0, z), (x, -0.05, z), (x + 0.03, 0, z), (x, 0.05, z)], [(x, 0, z + 0.38)]])
    o.ball(p("Lit"), (0, -0.04, 1.4), (0.1, 0.09, 0.1), segs=10, rings=7)
    o.lathe(p("Water"), [(-0.26, 0), (-0.22, 0.4), (-0.08, 0.8), (0.1, 0.92), (0.24, 0.72), (0.34, 0.4), (0.38, 0)], Matrix.Diagonal((1, 0.78, 1, 1)), 18)
    for k in range(7):  # vagues qui s'enroulent
        a = 360 * k / 7 + 10
        m = o.rot("Z", a) @ o.T((0.5, 0, 0.16)) @ Matrix.Scale(rng.uniform(0.8, 1.15), 4)
        o.slab(p("Water"), [(-0.2, 0), (0.4, 0), (0.42, 0.14), (0.35, 0.3), (0.22, 0.4), (0.06, 0.4), (-0.04, 0.3), (0.0, 0.2), (0.07, 0.25), (0.14, 0.26), (0.2, 0.2), (0.15, 0.1)], 0.3, m @ o.rot("Z", 180) @ o.T((-0.2, 0, 0)))
        for q, r in (((0.05, 0, 0.41), 0.08), ((0.18, 0.06, 0.36), 0.06), ((0.2, -0.08, 0.28), 0.05), ((-0.06, 0.05, 0.42), 0.055)):
            o.ball(p("Cream"), m @ Vector(q), r, segs=6, rings=4)
    for a, r in ((255, 0.72), (300, 0.8), (205, 0.78)):  # coquillages et corail
        q = polar(a, r, 0.16)
        for e in range(-3, 4):
            d = Vector((math.sin(e * 0.36), -0.25, math.cos(e * 0.36)))
            o.tine(p("Cloth"), q, q + d * 0.2, r0=0.012, r1=0.045, segs=5)
    for a in (230, 330):
        q = polar(a, 0.74, 0.12)
        for d in ((-0.1, 0, 0.34), (0.05, 0, 0.42), (0.16, 0, 0.26)):
            o.tine(p("Lit"), q, q + Vector(d) * 0.55, q + Vector((d[0] * 1.6, 0, d[2])), r0=0.04, r1=0.018, segs=5)


def cadran(p):  # cadran solaire géant
    m = o.T((0, 0.02, 0.92)) @ o.rot("X", 52)
    o.lathe(p("Main"), [(-0.12, 0), (-0.12, 0.94), (-0.04, 1.0), (0.03, 1.0), (0.05, 0.95), (0.05, 0)], m, 32)
    revolve(p("Trim"), [(0.04, 0.9), (0.04, 0.97), (0.075, 0.97), (0.075, 0.9)], m, 32)
    revolve(p("Trim"), [(0.04, 0.5), (0.04, 0.53), (0.065, 0.53), (0.065, 0.5)], m, 24)
    o.lathe(p("Cloth"), [(0.045, 0), (0.045, 0.49), (0.06, 0.49), (0.06, 0)], m, 24)
    for k, s in enumerate(("XII", "I", "II", "III", "IIII", "V", "VI", "VII", "VIII", "IX", "X", "XI")):
        a = 90 - 30 * k
        q = m @ o.T(polar(a, 0.71, 0.055)) @ o.rot("Z", a - 90) @ o.rot("X", -90)
        bm = bmesh.new()
        o.text(bm, s, (0, 0, 0), 0.2, 0.03, 0.006)
        bmesh.ops.transform(bm, matrix=q, verts=bm.verts)
        relief.join(p("Dark"), bm)
        for j in range(1, 4):
            o.box(p("Dark"), polar(a - 7.5 * j, 0.86, 0.055), (0.05, 0.012, 0.02), m, o.rot("Z", a - 7.5 * j))
    for k in range(16):  # soleil
        a = 22.5 * k
        o.rod(p("Trim"), m @ polar(a, 0.14, 0.065), m @ polar(a, 0.44 if k % 2 else 0.32, 0.065), 0.045, 0.004, 4)
    o.lathe(p("Trim"), [(0.05, 0), (0.05, 0.16), (0.1, 0.12), (0.12, 0)], m, 14)
    o.slab(p("Trim"), [(-0.1, 0.06), (0.86, 0.06), (0.86, 0.1), (0.05, 0.7), (-0.06, 0.6)], 0.06, m @ o.rot("Z", 90))  # style
    o.slab(p("Dark"), [(0.1, 0.12), (0.62, 0.12), (0.12, 0.5)], 0.075, m @ o.rot("Z", 90))
    o.slab(p("Stone"), [(-0.5, 0.1), (0.5, 0.1), (0.36, 0.5), (0.36, 0.86), (-0.36, 0.86), (-0.36, 0.5)], 0.42, o.T((0, 0.16, 0)))
    for i in range(2):
        o.box(p("Stone"), (0, 0.06, 0.05 + 0.09 * i), (1.7 - 0.3 * i, 1.24 - 0.24 * i, 0.1))
    for s in (-1, 1):  # volutes et sphères armillaires
        tube(p("Stone"), smooth([(s * 0.4, 0.02, 0.8), (s * 0.56, 0.02, 0.6), (s * 0.5, 0.02, 0.36), (s * 0.66, 0.02, 0.22), (s * 0.74, 0.02, 0.34), (s * 0.64, 0.02, 0.4)]), 0.09, 0.05, 6)
        q = Vector((s * 0.68, -0.44, 0.28))
        o.ball(p("Trim"), q, 0.06, segs=8, rings=5)
        for ax, an in (("X", 90), ("Y", 90), ("X", 30)):
            o.band(p("Trim"), 0.16, 0.16, 0.02, o.T(q) @ o.rot(ax, an), 14, 4)
        o.rod(p("Trim"), q - Vector((0, 0, 0.2)), q + Vector((0, 0, 0.2)), 0.012, 0.012, 4)


def four(p):  # four à pain : dôme de briques, gueule en feu, miches dorées
    rng = random.Random(12)
    o.box(p("Stone"), (0, 0.06, 0.22), (1.9, 1.5, 0.44))
    o.box(p("Main"), (0, 0.06, 0.47), (2.0, 1.6, 0.08))
    panel(p("Dark", True), arch(0.5, 0.36), o.T((-0.5, -0.695, 0.02)))  # niche à bois
    for i in range(3):
        for j in range(3 - i):
            o.rod(p("Wood"), (-0.66 + 0.15 * j + 0.075 * i, -0.8, 0.08 + 0.125 * i), (-0.66 + 0.15 * j + 0.075 * i, -0.55, 0.08 + 0.125 * i), 0.07, 0.07, 7)
    c, r0 = Vector((0, 0.16, 0.5)), 0.74
    o.lathe(p("Dark"), [(0, 0), (0, r0 * 0.97)] + [(r0 * 0.97 * math.sin(math.radians(a)), r0 * 0.97 * math.cos(math.radians(a))) for a in (18, 36, 54, 72)] + [(r0 * 0.97, 0)], o.T(c), 20)
    for j in range(6):  # rangs de briques
        lat, k = 7 + 14 * j, max(5, round(18 * math.cos(math.radians(7 + 14 * j))))
        for i in range(k):
            a = 360 * i / k + 10 * (j % 2)
            if j < 3 and abs((a - 270 + 180) % 360 - 180) < 27 + 4 * (j == 0):
                continue
            q = c + polar(a, r0 * math.cos(math.radians(lat)), r0 * math.sin(math.radians(lat)))
            turn = o.rot("Z", a) @ o.rot("Y", -lat)
            o.box(p("Main" if rng.random() < 0.72 else "Cloth"), q, (0.07, 2 * math.pi * r0 * math.cos(math.radians(lat)) / k * 0.92, r0 * 0.222), o.I, turn)
    front = c.y - r0 - 0.04
    o.arcade(p("Stone"), 0.27, 0.4, 0.3, o.T((0, front + 0.1, 0.62)), 12)
    for s in (-1, 1):
        o.box(p("Stone"), (s * 0.335, front + 0.1, 0.56), (0.13, 0.3, 0.14))
    o.box(p("Trim"), (0, front - 0.05, 0.99), (0.14, 0.06, 0.16))
    panel(p("Lit", True), arch(0.54, 0.4, 8), o.T((0, front + 0.02, 0.5)))
    for x, h in ((-0.12, 0.24), (0.1, 0.3)):
        flame(p, (x, front - 0.02, 0.52), h, 0.08)
    o.box(p("Main"), (0, 0.5, 1.36), (0.34, 0.34, 0.62))  # cheminée
    o.box(p("Stone"), (0, 0.5, 1.7), (0.44, 0.44, 0.08))
    o.box(p("Dark"), (0, 0.5, 1.745), (0.24, 0.24, 0.02))
    for x, z, r in ((0.02, 1.86, 0.1), (0.1, 2.0, 0.13), (0.02, 2.16, 0.1)):
        o.ball(p("Cream"), (x, 0.5, z), r, segs=8, rings=6)

    def miche(x, y, z, r):  # pain de Pompéi, huit parts
        o.lathe(p("Trim"), [(0, 0), (0, r * 0.9), (r * 0.35, r), (r * 0.62, r * 0.72), (r * 0.7, 0)], o.T((x, y, z)), 12)
        for k in range(4):
            o.box(p("Dark"), (x, y, z + r * 0.66), (r * 1.5, r * 0.08, r * 0.1), o.I, o.rot("Z", 45 * k))

    for q in ((0.64, -0.5, 0.51, 0.17), (0.82, -0.2, 0.51, 0.16), (0.72, -0.36, 0.63, 0.15), (-0.74, -0.42, 0.51, 0.17)):
        miche(*q)
    a, b = Vector((-0.62, -1.02, 0.02)), Vector((-0.86, -0.72, 1.24))  # pelle
    o.rod(p("Wood"), a, b, 0.025, 0.025, 6)
    o.slab(p("Wood"), [(-0.06, 0), (0.06, 0), (0.16, 0.1), (0.16, 0.38), (0.08, 0.46), (-0.08, 0.46), (-0.16, 0.38), (-0.16, 0.1)], 0.03, o.T(b) @ (b - a).to_track_quat("Z", "Y").to_matrix().to_4x4())
    o.lathe(p("Cream"), [(0, 0), (0.02, 0.18), (0.2, 0.2), (0.34, 0.13), (0.38, 0.16), (0.36, 0)], o.T((0.62, -0.9, 0)), 10)  # sac de farine


def elephant(p):  # éléphant de guerre de Carthage, sa tour sur le dos
    with peau(p, "Main", 1500, 0.026, 2) as b:
        for c, r in (((0, 0, 0.92), (0.58, 0.37, 0.4)), ((0.3, 0, 0.98), (0.32, 0.34, 0.38)), ((-0.36, 0, 0.92), (0.3, 0.34, 0.38)), ((0.72, 0, 1.14), (0.24, 0.23, 0.28)), ((0.7, 0, 1.3), (0.17, 0.17, 0.16))):
            o.ball(b, c, r, segs=14, rings=9)
        for x, s, dx in ((0.36, -1, 0.1), (0.36, 1, -0.04), (-0.4, -1, -0.08), (-0.4, 1, 0.08)):
            o.limb(b, (x, s * 0.2, 0.8), (x + dx, s * 0.21, 0.16), r0=0.18, r1=0.125, segs=9)
            o.rod(b, (x + dx, s * 0.21, 0.02), (x + dx, s * 0.21, 0.2), 0.145, 0.12, 9)
        o.limb(b, *smooth([(0.84, 0, 1.08), (1.0, 0, 0.84), (1.1, 0, 0.62), (1.26, 0, 0.62), (1.3, 0, 0.82), (1.24, 0, 0.96)], 2), r0=0.14, r1=0.055, segs=8)
        tube(b, smooth([(-0.62, 0, 1.06), (-0.74, 0, 0.92), (-0.74, 0, 0.62)]), 0.035, 0.025, 6)
    for s in (-1, 1):
        m = o.T((0.6, s * 0.2, 1.2)) @ o.rot("Z", -s * 62)  # oreilles
        o.slab(p("Main"), [(0, 0.12), (-s * 0.18, 0.2), (-s * 0.38, 0.14), (-s * 0.46, -0.06), (-s * 0.38, -0.3), (-s * 0.22, -0.42), (-s * 0.08, -0.26), (0, -0.1)], 0.045, o.T((0.62, s * 0.18, 1.18)) @ o.rot("Z", 90 - s * 24) @ Matrix.Diagonal((-1, 1, 1, 1)))
        tube(p("Cream"), smooth([(0.86, s * 0.13, 0.98), (1.02, s * 0.2, 0.84), (1.22, s * 0.2, 0.84), (1.36, s * 0.16, 1.0)]), 0.055, 0.008, 7)
        o.lathe(p("Trim"), [(-0.05, 0.0), (-0.05, 0.066), (0.05, 0.062), (0.05, 0)], o.T((1.03, s * 0.2, 0.835)) @ o.rot("Y", 90), 7)
        o.ball(p("Dark"), (0.88, s * 0.17, 1.2), 0.028, segs=6, rings=4)
        for x, dx in ((0.36, 0.1 if s < 0 else -0.04), (-0.4, -0.08 if s < 0 else 0.08)):
            revolve(p("Trim"), [(0.24, 0.1), (0.24, 0.145), (0.31, 0.15), (0.31, 0.1)], o.T((x + dx * 0.9, s * 0.21, 0)), 10)
            for k in range(-1, 2):
                o.ball(p("Cream"), (x + dx + 0.125, s * 0.21 + 0.06 * k, 0.05), (0.03, 0.03, 0.035), segs=5, rings=3)
    k = 10
    for color, x0, x1, r in (("Cloth", -0.42, 0.28, 0.4), ("Trim", -0.46, -0.42, 0.405), ("Trim", 0.28, 0.32, 0.405)):  # tapis
        o.loft(p(color), [[(x, -r * math.cos(a), 0.93 + r * 1.04 * math.sin(a)) for a in (math.radians(-12 + 204 * i / k) for i in range(k + 1))] +
                          [(x, -r * 0.93 * math.cos(a), 0.93 + r * 0.95 * math.sin(a)) for a in (math.radians(192 - 204 * i / k) for i in range(k + 1))] for x in (x0, x1)])
    for i in range(6):
        for s in (-1, 1):
            o.tine(p("Trim"), (-0.38 + 0.125 * i, s * 0.4, 0.86), (-0.38 + 0.125 * i, s * 0.41, 0.74), r0=0.03, r1=0.012, segs=4)
    o.star(p("Trim"), (-0.07, -0.415, 1.0), 0.1, 0.03, points=8)
    o.slab(p("Cloth"), [(-0.12, 0.14), (0.12, 0.14), (0.1, -0.12), (0, -0.24), (-0.1, -0.12)], 0.04, o.T((0.93, 0, 1.22)) @ o.rot("Z", 90) @ o.rot("X", 14))
    o.disc(p("Trim"), (0.965, 0, 1.24), (1, 0, 0.2), 0.055, 0.04, 8)
    o.box(p("Wood"), (-0.07, 0, 1.4), (0.66, 0.6, 0.08))  # tour
    for sx in (-1, 1):
        for sy in (-1, 1):
            beam(p("Wood"), (-0.07 + sx * 0.29, sy * 0.26, 1.4), (-0.07 + sx * 0.29, sy * 0.26, 2.0), 0.06)
    for z, h in ((1.54, 0.2),):
        for s in (-1, 1):
            o.box(p("Dark"), (-0.07, s * 0.27, z), (0.6, 0.04, h))
            o.box(p("Dark"), (-0.07 + s * 0.3, 0, z), (0.04, 0.52, h))
            for i in range(3):
                o.disc(p("Trim" if i != 1 else "Cloth"), (-0.25 + 0.18 * i, s * 0.305, z), (0, s, 0), 0.075, 0.03, 9)
    o.loft(p("Cloth"), [[(-0.07 + sx * 0.4, sy * 0.36, 1.98) for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1))], [(-0.07 + sx * 0.03, sy * 0.03, 2.26) for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1))]])
    for i in range(5):
        for s in (-1, 1):
            o.slab(p("Trim"), [(-0.08, 0), (0.08, 0), (0, -0.1)], 0.025, o.T((-0.39 + 0.16 * i, s * 0.36, 1.99)))
    o.ball(p("Trim"), (-0.07, 0, 2.28), 0.05, segs=7, rings=5)
    for y in (-0.16, 0.14):  # sarisses
        o.rod(p("Wood"), (0.0, y, 1.5), (0.52, y * 1.3, 2.3), 0.018, 0.018, 5)
        o.rod(p("Steel"), (0.52, y * 1.3, 2.3), (0.62, y * 1.32, 2.45), 0.045, 0.003, 4)


def roue(p):  # roue à eau : les augets montent, l'eau retombe
    c = o.T((0, 0, 1.06)) @ o.rot("X", 90)
    for s in (-1, 1):
        o.band(p("Main"), 0.88, 0.88, 0.09, c @ o.T((0, 0, s * 0.2)), 24, 4)
        o.band(p("Trim"), 0.5, 0.5, 0.05, c @ o.T((0, 0, s * 0.2)), 18, 4)
        for i in range(8):
            o.rod(p("Main"), c @ polar(45 * i, 0.08, s * 0.2), c @ polar(45 * i, 0.86, s * 0.2), 0.045, 0.035, 4)
    for i in range(16):  # augets
        m = c @ o.rot("Z", 22.5 * i) @ o.T((0.9, 0, 0))
        o.box(p("Dark"), (0, 0, 0), (0.2, 0.035, 0.42), m, o.rot("Z", -28))
        if i in (0, 1, 2, 3, 15):
            o.box(p("Water"), (0.02, 0.05, 0), (0.15, 0.09, 0.36), m, o.rot("Z", -28))
    o.lathe(p("Trim"), [(-0.52, 0), (-0.52, 0.07), (-0.3, 0.07), (-0.28, 0.12), (0.28, 0.12), (0.3, 0.07), (0.52, 0.07), (0.52, 0)], c, 10)
    for s in (-1, 1):  # chevalets
        for x in (-0.52, 0.52):
            beam(p("Wood"), (x, s * 0.42, 0.14), (x * 0.06, s * 0.42, 1.16), 0.1)
        beam(p("Wood"), (-0.36, s * 0.42, 0.52), (0.36, s * 0.42, 0.52), 0.08)
        o.box(p("Trim"), (0, s * 0.42, 1.06), (0.22, 0.13, 0.22))
    for s in (-1, 1):  # bassin
        o.box(p("Stone"), (0, s * 0.64, 0.16), (2.1, 0.16, 0.32))
        o.box(p("Stone"), (s * 1.0, 0, 0.16), (0.16, 1.2, 0.32))
    o.box(p("Stone"), (0, 0, 0.04), (2.0, 1.2, 0.08))
    o.box(p("Water"), (0, 0, 0.2), (1.86, 1.14, 0.06))
    for s in (-1, 1):  # canal du haut
        o.box(p("Wood"), (0.86, s * 0.16, 2.04), (0.86, 0.045, 0.14))
    o.box(p("Wood"), (0.86, 0, 1.98), (0.86, 0.34, 0.04))
    o.box(p("Water"), (0.84, 0, 2.03), (0.88, 0.27, 0.05))
    for s in (-1, 1):
        beam(p("Wood"), (1.14, s * 0.24, 0.3), (1.14, s * 0.17, 1.98), 0.09)
    beam(p("Wood"), (1.14, -0.2, 1.2), (1.14, 0.2, 1.2), 0.07)
    fall = [(0.42, 2.05), (0.34, 2.02), (0.27, 1.9), (0.24, 1.78)]
    o.loft(p("Water"), [[(x, -0.12, z), (x, 0.12, z), (x + 0.05, 0.12, z + 0.02), (x + 0.05, -0.12, z + 0.02)] for x, z in fall])
    rng = random.Random(4)
    for i in range(14):  # écume
        a = 360 * i / 14
        o.ball(p("Cream"), (0.62 * math.cos(math.radians(a)) + 0.1, 0.4 * math.sin(math.radians(a)), 0.24), rng.uniform(0.05, 0.09), segs=6, rings=4)
    for x, y in ((-0.98, -0.66), (-0.86, -0.68), (0.96, 0.66)):  # roseaux
        for e in (-0.05, 0.03, 0.09):
            o.tine(p("Leaf"), (x + e, y, 0.3), (x + e * 1.6, y, 0.6 + abs(e) * 2), r0=0.025, r1=0.005, segs=4)


def grue(p):  # grue romaine : la cage à écureuil hisse un bloc de marbre
    o.box(p("Dark"), (-0.1, 0, 0.06), (1.9, 1.0, 0.12))
    for i in range(7):
        o.box(p("Wood"), (-0.96 + 0.286 * i, 0, 0.13), (0.26, 1.04, 0.05))
    foot, top = Vector((-0.1, 0, 0.2)), Vector((0.62, 0, 2.2))
    for s in (-1, 1):
        beam(p("Main"), (foot.x, s * 0.4, foot.z), (top.x, s * 0.08, top.z), 0.1)
    for t in (0.18, 0.42, 0.64, 0.84):
        q = foot.lerp(top, t)
        w = 0.4 - 0.32 * t
        beam(p("Main"), (q.x, -w, q.z), (q.x, w, q.z), 0.065)
        for s in (-1, 1):
            o.disc(p("Trim"), (q.x, s * w, q.z), (0.34, 0, 0.94), 0.085, 0.06, 7)
    o.box(p("Trim"), top, (0.16, 0.3, 0.16))
    c = o.T((-0.5, 0, 0.84)) @ o.rot("X", 90)  # roue où marchent les hommes
    for s in (-1, 1):
        o.band(p("Main"), 0.56, 0.56, 0.08, c @ o.T((0, 0, s * 0.24)), 20, 4)
        for i in range(6):
            o.rod(p("Wood"), c @ polar(60 * i, 0.05, s * 0.24), c @ polar(60 * i, 0.55, s * 0.24), 0.032, 0.03, 4)
        beam(p("Main"), (-0.86, s * 0.42, 0.16), (-0.5, s * 0.42, 0.9), 0.08)
        beam(p("Main"), (-0.16, s * 0.42, 0.16), (-0.5, s * 0.42, 0.9), 0.08)
    for i in range(20):
        o.box(p("Dark"), (0.54, 0, 0), (0.03, 0.12, 0.46), c @ o.rot("Z", 18 * i))
    o.rod(p("Trim"), (-0.5, -0.5, 0.84), (-0.5, 0.5, 0.84), 0.06, 0.06, 8)
    o.rod(p("Cream"), (-0.5, 0.36, 0.84), (-0.5, 0.44, 0.84), 0.1, 0.1, 8)
    o.rod(p("Cream"), (-0.44, 0.4, 0.9), (top.x - 0.04, 0.03, top.z - 0.12), 0.016, 0.016, 4)
    for s in (-1, 1):  # haubans
        o.rod(p("Cream"), top, (-1.0, s * 0.44, 0.16), 0.013, 0.013, 4)
        o.rod(p("Trim"), (-1.0, s * 0.44, 0.1), (-1.0, s * 0.44, 0.24), 0.04, 0.03, 6)
    x = 0.78
    for z in (2.0, 1.5):  # palans
        o.box(p("Main"), (x, 0, z), (0.16, 0.12, 0.22))
        for e in (-0.05, 0.05):
            o.disc(p("Trim"), (x, 0, z + e), (0, 1, 0), 0.07, 0.16, 9)
    beam(p("Main"), (top.x, 0, top.z - 0.02), (x + 0.06, 0, 2.13), 0.08)
    for e in (-0.06, 0, 0.06):
        o.rod(p("Cream"), (x + e, 0, 1.6), (x + e, 0, 1.9), 0.012, 0.012, 4)
    b = Vector((x, 0, 0.84))  # chapiteau de marbre qui monte
    o.box(p("Stone"), b + Vector((0, 0, 0.18)), (0.62, 0.62, 0.09))
    o.lathe(p("Stone"), [(-0.24, 0), (-0.24, 0.2), (0.0, 0.2), (0.14, 0.3), (0.14, 0)], o.T(b), 12)
    for sx in (-1, 1):
        for sy in (-1, 1):
            o.disc(p("Stone"), b + Vector((sx * 0.24, sy * 0.24, 0.07)), (sx, -sy, 0), 0.1, 0.09, 9)
            o.rod(p("Cream"), b + Vector((sx * 0.28, sy * 0.28, 0.2)), (x, 0, 1.4), 0.014, 0.014, 4)
    for k in range(8):
        o.tine(p("Trim"), b + polar(45 * k, 0.2, -0.22), b + polar(45 * k, 0.24, -0.04), b + polar(45 * k, 0.33, -0.02), r0=0.06, r1=0.02, segs=4)
    o.cloth(p("Cloth"), 0.34, 0.22, 0.02, o.T((top.x - 0.02, 0, 2.62)), 1.3, 0.03, 6)
    o.rod(p("Wood"), top, (top.x + 0.0 - 0.2, 0, 2.66), 0.018, 0.015, 5)


def herse(p):  # porte de l'arène, la herse à moitié levée
    rng = random.Random(10)
    o.box(p("Dark"), (0, 0, 0.05), (2.3, 1.0, 0.1))
    for s in (-1, 1):  # deux tours rondes
        m = o.T((s * 0.8, 0, 0))
        o.lathe(p("Main"), [(0.1, 0), (0.1, 0.38), (0.2, 0.34), (1.3, 0.32), (1.36, 0.38), (1.5, 0.38), (1.5, 0)], m, 14)
        for k in range(8):
            o.box(p("Main"), (0.33, 0, 1.57), (0.11, 0.17, 0.16), m @ o.rot("Z", 45 * k + 22.5))
        for z in (0.5, 0.9):
            n.wire(p("Dark"), z, 0.332, 0.03, 14, m)
        for z in (0.68, 1.12):
            o.box(p("Lit"), (s * 0.8, -0.325, z), (0.07, 0.03, 0.2))
        for i in range(9):  # pierres apparentes
            a, z = 270 + rng.uniform(-70, 70), rng.uniform(0.25, 1.24)
            o.box(p("Stone"), (0.325, 0, 0), (0.03, 0.15, 0.08), m @ o.T((0, 0, z)) @ o.rot("Z", a))
        o.rod(p("Wood"), (s * 0.44, -0.44, 0.62), (s * 0.44, -0.52, 0.9), 0.03, 0.04, 6)  # torches
        o.rod(p("Trim"), (s * 0.44, -0.3, 0.68), (s * 0.44, -0.46, 0.72), 0.02, 0.02, 5)
        flame(p, (s * 0.44, -0.525, 0.9), 0.26, 0.08)
        o.rod(p("Wood"), (s * 0.8, 0, 1.45), (s * 0.8, 0, 2.2), 0.022, 0.018, 5)
        o.cloth(p("Cloth"), 0.42, 0.24, 0.02, o.T((s * 0.8 + 0.22, 0, 2.18)), 1.4, 0.035, 7)
        o.ball(p("Trim"), (s * 0.8, 0, 2.23), 0.045, segs=6, rings=4)
    w, zs = 0.42, 0.72  # arche et mur
    o.arcade(p("Stone"), w, w + 0.13, 0.66, o.T((0, 0, zs)), 13)
    top = 1.62
    arc = [(w * math.cos(math.pi * i / 12), zs + w * math.sin(math.pi * i / 12)) for i in range(13)]
    o.slab(p("Main"), [(0.56, 0.1), (0.56, top), (-0.56, top), (-0.56, 0.1), (-w, 0.1)] + arc[::-1] + [(w, 0.1)], 0.56)
    o.box(p("Dark"), (0, 0, top + 0.02), (1.1, 0.64, 0.07))
    for i in range(4):
        for y in (-0.27, 0.27):
            o.box(p("Main"), (-0.42 + 0.28 * i, y, top + 0.14), (0.15, 0.1, 0.18))
    panel(p("Lit", True), arch(2 * w, 1.04, 10), o.T((0, 0.2, 0.1)))
    z0 = 0.5  # herse
    for i in range(6):
        x = -0.35 + 0.14 * i
        o.rod(p("Steel"), (x, -0.12, z0), (x, -0.12, zs + math.sqrt(max(0.001, w * w - x * x))), 0.026, 0.026, 5)
        o.rod(p("Steel"), (x, -0.12, z0), (x, -0.12, z0 - 0.15), 0.045, 0.003, 5)
    for i in range(4):
        o.box(p("Steel"), (0, -0.12, z0 + 0.08 + 0.15 * i), (0.82 - 0.1 * max(0, i - 1), 0.05, 0.045))
    o.slab(p("Trim"), [(-0.34, -0.12), (0.34, -0.12), (0.34, 0.12), (-0.34, 0.12)], 0.05, o.T((0, -0.3, 1.42)))
    o.text(p("Dark"), "ARENA", (0, -0.335, 1.42), 0.19, 0.02, 0.008)
    for s in (-1, 1):  # glaives croisés sous l'enseigne
        o.box(p("Stone"), (s * 0.3, -0.62, 0.12), (0.5, 0.26, 0.08))


def belier(p):  # tortue bélière : toit de boucliers, tête de bélier en bronze
    for x in (-0.62, 0.5):
        for s in (-1, 1):
            m = o.T((x, s * 0.52, 0.24)) @ o.rot("X", 90)
            o.lathe(p("Dark"), [(-0.05, 0), (-0.05, 0.24), (0.05, 0.24), (0.05, 0)], m, 14)
            n.wire(p("Trim"), 0, 0.24, 0.05, 14, m)
            for k in range(2):
                o.box(p("Trim"), (0, 0, 0), (0.42, 0.05, 0.12), m @ o.rot("Z", 90 * k + 20))
    for s in (-1, 1):
        beam(p("Main"), (-0.92, s * 0.4, 0.3), (0.82, s * 0.4, 0.3), 0.11)
        for x in (-0.84, -0.06, 0.74):
            beam(p("Main"), (x, s * 0.4, 0.3), (x, s * 0.4, 1.12), 0.1)
        beam(p("Main"), (-0.92, s * 0.4, 1.12), (0.82, s * 0.4, 1.12), 0.1)
        beam(p("Main"), (-0.8, s * 0.4, 0.36), (-0.1, s * 0.4, 1.06), 0.06)
        beam(p("Main"), (0.7, s * 0.4, 0.36), (-0.02, s * 0.4, 1.06), 0.06)
    for x in (-0.84, 0.74):
        beam(p("Main"), (x, -0.4, 0.3), (x, 0.4, 0.3), 0.1)
        for s in (-1, 1):
            beam(p("Main"), (x, s * 0.4, 1.12), (x, 0, 1.62), 0.09)
    beam(p("Main"), (-1.0, 0, 1.62), (0.9, 0, 1.62), 0.09)
    slope = math.degrees(math.atan2(0.5, 0.4))
    for s in (-1, 1):  # toit : boucliers qui se chevauchent
        m = o.T((-0.05, s * 0.0, 1.68)) @ (o.rot("Z", 0) if s < 0 else o.rot("Z", 180)) @ o.rot("X", slope)
        o.box(p("Dark"), (0, -0.36, 0), (1.94, 0.76, 0.03), m)
        for j in range(3):
            for i in range(6):
                q = m @ o.T((-0.8 + 0.32 * i, -0.14 - 0.235 * j, 0.05 - 0.004 * j)) @ o.rot("X", 5)
                o.box(p("Cloth"), (0, 0, 0), (0.29, 0.27, 0.035), q)
                o.box(p("Trim"), (0, -0.13, 0.004), (0.3, 0.025, 0.045), q)
                o.box(p("Trim"), (0, 0, 0.02), (0.075, 0.075, 0.04), q, o.rot("Z", 45))
    o.rod(p("Wood"), (-1.1, 0, 0.72), (1.02, 0, 0.72), 0.115, 0.115, 10)  # le bélier pendu
    for x in (-0.9, -0.5, 0.0, 0.5, 0.86):
        o.disc(p("Trim"), (x, 0, 0.72), (1, 0, 0), 0.135, 0.06, 10)
    for x in (-0.5, 0.5):
        for s in (-1, 1):
            o.rod(p("Steel"), (x, s * 0.1, 0.78), (x, s * 0.12, 1.5), 0.018, 0.018, 4)
    with peau(p, "Trim", 420, 0.022, 1) as b:
        o.ball(b, (1.08, 0, 0.74), (0.19, 0.17, 0.2), segs=12, rings=8)
        o.limb(b, (1.14, 0, 0.72), (1.34, 0, 0.6), r0=0.14, r1=0.09, segs=9)
        o.rod(b, (0.92, 0, 0.72), (1.06, 0, 0.72), 0.16, 0.17, 12)
    for s in (-1, 1):
        horn = [Vector((1.06 - 0.17 * math.sin(a) * (1 - a / 9), s * (0.13 + 0.03 * a), 0.82 + 0.17 * math.cos(a) * (1 - a / 9) - 0.1)) for a in (0.7 * i for i in range(9))]
        tube(p("Steel"), horn, 0.075, 0.015, 7)
        o.ball(p("Dark"), (1.22, s * 0.125, 0.76), 0.022, segs=5, rings=4)


def obelisque(p):  # obélisque de granit rose, pointe d'or
    for i in range(3):
        o.box(p("Stone"), (0, 0, 0.05 + 0.1 * i), (1.24 - 0.2 * i, 1.24 - 0.2 * i, 0.1))
    o.box(p("Main"), (0, 0, 0.46), (0.56, 0.56, 0.34))
    o.box(p("Trim"), (0, 0, 0.64), (0.62, 0.62, 0.04))
    for sx in (-1, 1):
        for sy in (-1, 1):
            o.ball(p("Trim"), (sx * 0.17, sy * 0.17, 0.7), 0.065, segs=8, rings=5)
            o.lathe(p("Trim"), [(0.0, 0), (0, 0.1), (0.05, 0.04), (0.16, 0.05), (0.26, 0.12), (0.26, 0)], o.T((sx * 0.5, sy * 0.5, 0.2)), 8)
            flame(p, (sx * 0.5, sy * 0.5, 0.44), 0.18, 0.07)
    z0, z1, w0, w1 = 0.76, 2.5, 0.22, 0.145
    quad = ((-1, -1), (1, -1), (1, 1), (-1, 1))
    o.loft(p("Main"), [[(sx * w, sy * w, z) for sx, sy in quad] for z, w in ((z0, w0), (z1, w1))])
    o.loft(p("Trim"), [[(sx * w, sy * w, z) for sx, sy in quad] for z, w in ((z1 - 0.03, w1 + 0.012), (z1 + 0.02, w1 + 0.012))] + [[(0, 0, z1 + 0.32)]])
    for k in range(4):  # hiéroglyphes
        turn = o.rot("Z", 90 * k)
        lean = -math.degrees(math.atan2(w0 - w1, z1 - z0))
        for i in range(11):
            z = z0 + 0.12 + 0.15 * i
            w = w0 + (w1 - w0) * (z - z0) / (z1 - z0)
            m = turn @ o.T((0, -w - 0.002, z)) @ o.rot("X", lean)
            kind = (i * 5 + k * 2) % 6
            f = p("Dark")
            if kind == 0:
                o.disc(f, m @ Vector((0, 0, 0)), m.to_3x3() @ Vector((0, 1, 0)), 0.05, 0.02, 9)
            elif kind == 1:
                for e in (-0.035, 0, 0.035):
                    o.box(f, (0, 0, e), (0.14, 0.02, 0.016), m)
            elif kind == 2:
                o.slab(f, [(-0.07, -0.04), (0.07, -0.04), (0.03, 0.0), (0.05, 0.05), (0.0, 0.03), (-0.02, 0.05)], 0.02, m)
            elif kind == 3:
                o.box(f, (0, 0, -0.01), (0.022, 0.02, 0.09), m)
                o.box(f, (0, 0, 0.01), (0.09, 0.02, 0.02), m)
                o.band(f, 0.025, 0.033, 0.016, m @ o.T((0, 0, 0.055)) @ o.rot("X", 90), 8, 4)
            elif kind == 4:
                o.slab(f, [(-0.06, 0), (0, -0.03), (0.06, 0), (0, 0.035)], 0.02, m)
            else:
                for e in (-0.04, 0.04):
                    o.tine(f, m @ Vector((e, 0, -0.045)), m @ Vector((e + 0.015, 0, 0.0)), m @ Vector((e, 0, 0.045)), r0=0.012, r1=0.012, segs=3)
        for s in (-1, 1):
            o.box(p("Dark"), (s * (w0 + w1) * 0.36, 0, 0), (0.012, 0.016, 1.62), turn @ o.T((0, -(w0 + w1) / 2 - 0.002, (z0 + z1) / 2)) @ o.rot("X", lean))
        o.box(p("Cloth"), (0, -0.285, 0.46), (0.34, 0.02, 0.2), turn)
        o.star(p("Trim"), (0, -0.3, 0.46), 0.08, 0.02, turn, points=8)


def fontaine(p):  # fontaine aux dauphins
    o.lathe(p("Main"), [(0, 0), (0, 1.0), (0.06, 1.02), (0.12, 0.94), (0.28, 0.98), (0.34, 1.04), (0.38, 1.0), (0.36, 0.9), (0.2, 0.86), (0.16, 0)], segs=24)
    o.lathe(p("Water"), [(0.2, 0), (0.29, 0.9), (0.3, 0.88), (0.31, 0)], segs=24)
    o.lathe(p("Main"), [(0.2, 0), (0.2, 0.26), (0.36, 0.22), (0.46, 0.12), (0.86, 0.1), (0.92, 0.16), (1.0, 0.36), (1.1, 0.5), (1.14, 0.5), (1.13, 0.43), (1.05, 0.34), (1.03, 0)], segs=20)
    o.lathe(p("Water"), [(1.04, 0), (1.09, 0.42), (1.11, 0)], segs=20)
    o.lathe(p("Main"), [(1.04, 0), (1.04, 0.1), (1.12, 0.06), (1.36, 0.055), (1.42, 0.1), (1.48, 0.23), (1.52, 0.23), (1.5, 0.17), (1.46, 0)], segs=14)
    o.lathe(p("Water"), [(1.46, 0), (1.49, 0.18), (1.51, 0)], segs=14)
    o.lathe(p("Trim"), [(1.5, 0), (1.5, 0.05), (1.6, 0.08), (1.7, 0.04), (1.78, 0)], segs=8)  # pomme de pin
    for k in range(4):  # dauphins, la queue en l'air
        m = o.rot("Z", 90 * k + 45)
        body = smooth([(0.72, 0, 0.42), (0.5, 0, 0.36), (0.32, 0, 0.5), (0.26, 0, 0.74), (0.36, 0, 0.94)], 3)
        pts = [m @ q for q in body]
        tube(p("Trim"), pts, 0, 0, 8, (0.05, 0.085, 0.11, 0.12, 0.12, 0.11, 0.1, 0.088, 0.074, 0.062, 0.05, 0.04, 0.03))
        o.tine(p("Trim"), pts[0], m @ Vector((0.82, 0, 0.45)), r0=0.05, r1=0.02, segs=6)
        for s in (-1, 1):
            o.slab(p("Trim"), [(0, 0), (s * 0.06, 0.05), (s * 0.17, 0.13), (s * 0.05, 0.12)], 0.03, m @ o.T((0.35, 0, 0.92)) @ o.rot("Z", 90))
            o.tine(p("Trim"), m @ Vector((0.5, s * 0.08, 0.36)), m @ Vector((0.46, s * 0.22, 0.32)), r0=0.05, r1=0.01, segs=4)
            o.ball(p("Dark"), m @ Vector((0.66, s * 0.075, 0.44)), 0.018, segs=5, rings=3)
        o.tine(p("Trim"), m @ Vector((0.34, 0, 0.6)), m @ Vector((0.44, 0, 0.74)), r0=0.05, r1=0.008, segs=4)
        jet = [m @ Vector((0.82 + 0.1 * t, 0, 0.45 + 0.5 * t - 0.62 * t * t)) for t in (0, 0.3, 0.6, 0.9, 1.1)]
        tube(p("Water"), jet, 0.02, 0.035, 5)
    for r, z0, z1, out in ((0.49, 1.12, 0.3, 0.16), (0.23, 1.5, 1.1, 0.1)):  # filets d'eau
        for k in range(8):
            a = 45 * k
            tube(p("Water"), [polar(a, r + out * t, z0 + (z1 - z0) * t * t) for t in (0, 0.3, 0.6, 0.85, 1.0)], 0.016, 0.028, 4)
    for k in range(4):
        tube(p("Water"), [polar(90 * k, 0.24 * u, 1.72 + 0.36 * u - 0.72 * u * u) for u in (0, 0.35, 0.7, 1.0)], 0.014, 0.024, 4)
    for k in range(12):
        o.disc(p("Cloth"), polar(30 * k + 15, 0.965, 0.2), polar(30 * k + 15, 1), 0.055, 0.04, 8)
    for a, r in ((20, 0.6), (150, 0.7), (255, 0.74), (300, 0.5)):  # nénuphars
        o.disc(p("Leaf"), polar(a, r, 0.31), (0, 0, 1), 0.1, 0.015, 9)
        o.lathe(p("Cream"), [(0, 0), (0.04, 0.05), (0.06, 0)], o.T(polar(a, r, 0.315)), 6)


def rhinoceros(p):  # rhinocéros de l'arène, caparaçonné de bronze
    with peau(p, "Main", 1500, 0.026, 2) as b:
        for c, r in (((0.3, 0, 0.78), (0.4, 0.33, 0.37)), ((-0.36, 0, 0.78), (0.36, 0.33, 0.36)), ((0, 0, 0.74), (0.5, 0.33, 0.33)), ((0.86, 0, 0.66), (0.26, 0.18, 0.2)), ((1.08, 0, 0.54), (0.15, 0.13, 0.14))):
            o.ball(b, c, r, segs=14, rings=9)
        o.limb(b, (0.5, 0, 0.82), (0.8, 0, 0.7), r0=0.27, r1=0.2, segs=10)
        for x, s, dx in ((0.4, -1, 0.14), (0.4, 1, -0.06), (-0.42, -1, -0.1), (-0.42, 1, 0.1)):
            o.limb(b, (x, s * 0.19, 0.62), (x + dx, s * 0.2, 0.14), r0=0.17, r1=0.11, segs=9)
            o.rod(b, (x + dx, s * 0.2, 0.02), (x + dx, s * 0.2, 0.15), 0.13, 0.11, 9)
        for s in (-1, 1):
            o.limb(b, (0.76, s * 0.12, 0.84), (0.72, s * 0.17, 0.99), r0=0.055, r1=0.03, segs=6)
        tube(b, smooth([(-0.7, 0, 0.88), (-0.82, 0, 0.76), (-0.8, 0, 0.52)]), 0.035, 0.025, 6)
    tube(p("Trim"), smooth([(1.1, 0, 0.62), (1.2, 0, 0.8), (1.22, 0, 1.02), (1.14, 0, 1.24)]), 0.11, 0.006, 9)
    tube(p("Trim"), smooth([(0.94, 0, 0.8), (0.99, 0, 0.92), (0.96, 0, 1.04)]), 0.075, 0.006, 8)
    for s in (-1, 1):
        o.ball(p("Dark"), (0.96, s * 0.165, 0.72), 0.026, segs=6, rings=4)
        for x, dx in ((0.4, 0.14 if s < 0 else -0.06), (-0.42, -0.1 if s < 0 else 0.1)):
            for k in (-1, 0, 1):
                o.ball(p("Cream"), (x + dx + 0.115, s * 0.2 + 0.055 * k, 0.05), (0.03, 0.03, 0.035), segs=5, rings=3)
    k = 10

    def plaque(color, x0, x1, r, z, low=-24, grow=1.0):  # plaque en berceau sur le dos
        o.loft(p(color), [[(x, -r * g * math.cos(a), z + r * g * 1.03 * math.sin(a)) for a in (math.radians(low + (180 - 2 * low) * i / k) for i in range(k + 1))] +
                          [(x, -r * g * 0.9 * math.cos(a), z + r * g * 0.92 * math.sin(a)) for a in (math.radians(180 - low - (180 - 2 * low) * i / k) for i in range(k + 1))] for x, g in ((x0, grow), (x1, 1.0))])

    for x0, x1, r in ((0.34, 0.62, 0.36), (0.1, 0.38, 0.385), (-0.14, 0.14, 0.375), (-0.38, -0.1, 0.38), (-0.62, -0.34, 0.36)):  # écailles d'armure
        plaque("Steel", x0, x1, r, 0.77, -18, 1.05)
        plaque("Trim", x0 - 0.02, x0 + 0.025, r * 1.06, 0.77, -18)
        for a in (20, 55, 90, 125, 160):
            q = Vector(((x0 + x1) / 2 - 0.04, -r * 1.02 * math.cos(math.radians(a)), 0.77 + r * 1.05 * math.sin(math.radians(a))))
            d = Vector((-0.2, -math.cos(math.radians(a)), math.sin(math.radians(a))))
            o.rod(p("Trim"), q, q + d * (0.15 if a == 90 else 0.09), 0.045, 0.003, 5)
    o.slab(p("Steel"), [(0.72, 0.9), (0.84, 0.9), (1.0, 0.78), (1.1, 0.66), (1.04, 0.6), (0.86, 0.72), (0.72, 0.78)], 0.3)  # chanfrein
    plaque("Cloth", -0.06, 0.06, 0.405, 0.77, -40)
    for s in (-1, 1):
        o.disc(p("Trim"), (0, s * 0.4, 0.8), (0, s, 0), 0.1, 0.05, 10)


def pyramide(p):  # pyramide de Cestius : marbre blanc, porte d'or, palmiers et sable
    rng = random.Random(14)
    o.dish(p("Cloth"), [(0, 0.06), (0.6, 0.06), (0.86, 0.04), (1.0, -0.06)], rng, 1.24, 1.12, segs=22, wob=0.12, grain=0.02)
    steps, w0, h = 9, 0.86, 1.72
    for i in range(steps):  # assises de marbre
        t0, t1 = i / steps, (i + 1) / steps
        a, b = w0 * (1 - t0), w0 * (1 - t1)
        o.loft(p("Main"), [[(sx * w, sy * w, z) for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
                           for z, w in ((0.05 + h * t0, a), (0.05 + h * t1 - 0.012, b + 0.008), (0.05 + h * t1, b + 0.004))] if i < steps - 1 else
               [[(sx * a, sy * a, 0.05 + h * t0) for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1))], [(0, 0, 0.05 + h)]])
    o.loft(p("Trim"), [[(sx * 0.13, sy * 0.13, 0.05 + h * 0.865) for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1))], [(0, 0, h + 0.1)]])
    lean = math.degrees(math.atan2(w0, h))
    for k in range(4):  # joints verticaux
        for i in range(1, 8):
            t = (i - 0.5) / steps
            w = w0 * (1 - t)
            for j in range(int(5 * (1 - t)) + 1):
                x = (-1 + 2 * (j + 0.5 + 0.5 * (i % 2)) / (int(5 * (1 - t)) + 1.5)) * w * 0.9
                o.box(p("Stone"), (x, -w - 0.0, 0.05 + h * t), (0.014, 0.012, h / steps * 0.9), o.rot("Z", 90 * k), o.rot("X", -lean))
    y = -w0 * 0.9
    o.box(p("Stone"), (0, y - 0.03, 0.27), (0.56, 0.34, 0.5))  # porte
    gable(p, (0, y - 0.03, 0.52), 0.64, 0.38, 0.17, "Trim", 3, 0, "Stone")
    panel(p("Lit", True), arch(0.26, 0.4), o.T((0, y - 0.205, 0.04)))
    for s in (-1, 1):
        column(p, (s * 0.22, y - 0.22, 0.03), 0.48, 0.035, 7)
        flame(p, (s * 0.46, y - 0.2, 0.34), 0.2, 0.06)
        o.lathe(p("Trim"), [(0.05, 0), (0.05, 0.06), (0.09, 0.025), (0.24, 0.025), (0.3, 0.08), (0.31, 0)], o.T((s * 0.46, y - 0.2, 0.02)), 8)
    bm = bmesh.new()
    o.text(bm, "C · CESTIVS", (0, 0, 0), 0.17, 0.03, 0.006)
    bmesh.ops.transform(bm, matrix=o.T((0, -w0 * (1 - 0.46) - 0.004, 0.05 + h * 0.46)) @ o.rot("X", -lean), verts=bm.verts)
    relief.join(p("Dark"), bm)
    for x, yy, k in ((-0.98, -0.42, 1.0), (0.98, -0.3, 1.15), (0.86, 0.72, 0.9)):  # palmiers
        top = Vector((x + 0.07, yy, 0.62 * k))
        tube(p("Wood"), smooth([(x, yy, 0.02), (x - 0.02, yy, 0.3 * k), top], 2), 0.05, 0.035, 6)
        for i in range(7):
            d = polar(51.4 * i, 1)
            o.loft(p("Leaf"), [[top + d * r + Vector((0, 0, z)) + d.cross(Vector((0, 0, 1))) * w * e + Vector((0, 0, t)) for e, t in ((-1, -0.02), (0, 0.012), (1, -0.02))]
                               for r, z, w in ((0.02, 0.0, 0.02), (0.14, 0.07, 0.055), (0.28, 0.03, 0.05), (0.38, -0.1, 0.01))])
        for i in range(3):
            o.ball(p("Dark"), top + polar(120 * i, 0.05, -0.03), 0.03, segs=5, rings=4)
    for q, r in (((-0.7, -0.95, 0.05), 0.09), ((0.78, -0.86, 0.06), 0.12), ((-1.06, 0.3, 0.02), 0.1)):
        o.pebble(p("Stone"), q, (r, r * 0.8, r * 0.7), rng, segs=7)


def marche(p):  # le marché : halle à arcades, balance d'or au fronton, deux étals rayés et leurs cageots
    o.box(p("Stone"), (0, -0.06, 0.05), (2.36, 1.9, 0.1))
    o.box(p("Main"), (0, 0.36, 0.55), (1.9, 0.8, 0.9))  # la halle
    for x, w, h in ((-0.62, 0.4, 0.66), (0, 0.5, 0.78), (0.62, 0.4, 0.66)):
        panel(p("Lit", True), arch(w, h, 8), o.T((x, -0.044, 0.1)))
        o.slab(p("Cream"), arch(w + 0.1, h + 0.05, 8)[1:] + arch(w, h, 8)[1:][::-1], 0.05, o.T((x, -0.05, 0.1)))
    for x in (-0.92, -0.33, 0.33, 0.92):
        column(p, (x, -0.1, 0.1), 0.86, 0.045, 6)
    o.box(p("Cream"), (0, 0.33, 1.0), (2.04, 0.98, 0.09))  # corniche
    for s in (-1, 1):  # toits bas des ailes, tuiles en côtes
        m = o.T((s * 0.72, -0.15, 1.05)) @ o.rot("X", 17)
        o.box(p("Cloth"), (0, 0.5, 0.0), (0.6, 1.04, 0.05), m)
        for i in range(5):
            o.box(p("Cloth"), (-0.25 + 0.125 * i, 0.5, 0.035), (0.045, 1.04, 0.035), m)
        o.slab(p("Main"), [(-0.1, 0), (0.78, 0), (0.78, 0.24)], 0.56, o.T((s * 0.72, 0, 1.04)) @ o.rot("Z", 90))
    o.box(p("Main"), (0, 0.36, 1.2), (0.86, 0.84, 0.36))  # nef du milieu
    for x in (-0.26, 0, 0.26):
        panel(p("Lit", True), arch(0.15, 0.24, 5), o.T((x, -0.064, 1.09)))
    gable(p, (0, 0.33, 1.38), 1.06, 0.98, 0.36, "Cloth", 8)
    y = -0.17  # la balance, au fronton
    o.rod(p("Trim"), (0, y, 1.38), (0, y, 1.98), 0.022, 0.018, 6)
    o.ball(p("Trim"), (0, y, 2.0), 0.045, segs=8, rings=5)
    beam(p("Trim"), (-0.34, y, 1.89), (0.34, y, 1.89), 0.034)
    for s in (-1, 1):
        for e in (-0.1, 0.1):
            o.rod(p("Trim"), (s * 0.33, y, 1.89), (s * 0.33 + e, y, 1.64), 0.009, 0.009, 4)
        o.lathe(p("Trim"), [(-0.05, 0), (-0.04, 0.07), (0, 0.13), (0.015, 0.13), (0.015, 0)], o.T((s * 0.33, y, 1.63)), 10)

    for s, color in ((-1, "Cloth"), (1, "Water")):  # les étals : poteaux, toile rayée, table, cageots penchés
        x0 = s * 0.67
        for x in (-0.42, 0.42):
            beam(p("Wood"), (x0 + x, -0.84, 0.1), (x0 + x, -0.84, 0.8), 0.045)
        for i in range(6):
            m = o.T((x0 - 0.4 + 0.16 * i, -0.2, 0.99)) @ o.rot("X", 17)
            shade = color if i % 2 == 0 else "Cream"
            o.box(p(shade), (0, -0.36, 0), (0.161, 0.74, 0.03), m)
            o.slab(p(shade), [(-0.08, 0.01), (-0.08, -0.07), (-0.05, -0.11), (0.05, -0.11), (0.08, -0.07), (0.08, 0.01)], 0.025, m @ o.T((0, -0.72, 0)) @ o.rot("X", -17))
        o.box(p("Wood"), (x0, -0.72, 0.24), (0.8, 0.36, 0.28))
        for i, goods in enumerate(("Cloth", "Leaf", "Trim") if s < 0 else ("Trim", "Cloth", "Leaf")):
            m = o.T((x0 - 0.265 + 0.265 * i, -0.8, 0.4)) @ o.rot("X", 24)
            o.box(p("Dark"), (0, 0, 0), (0.25, 0.36, 0.09), m)
            for e in (-1, 1):
                o.box(p("Wood"), (e * 0.12, 0, 0.03), (0.022, 0.38, 0.11), m)
                o.box(p("Wood"), (0, e * 0.18, 0.03), (0.25, 0.022, 0.11), m)
            for j in range(9):  # pommes, choux, oranges
                q = Vector((-0.07 + 0.07 * (j % 3), -0.115 + 0.115 * (j // 3), 0.075 + (0.025 if j == 4 else 0)))
                o.ball(p(goods), m @ q, 0.052 if goods != "Leaf" else 0.058, segs=6, rings=3)
    # devant, dans l'allée et sur les côtés : panier de pains, sacs de grain, fromages, rouleaux de tissu
    q = o.T((-0.02, -0.68, 0.1))
    o.lathe(p("Wood"), [(0, 0), (0, 0.1), (0.13, 0.15), (0.13, 0.12), (0.09, 0.11), (0.09, 0)], q, 10)
    for i in range(5):
        o.ball(p("Main"), q @ polar(72 * i, 0.06, 0.13), (0.045, 0.085, 0.04), o.I, o.rot("Z", 40 * i), segs=6, rings=3)
    for x, y, h in ((1.08, -0.42, 0.24), (1.06, -0.18, 0.2)):
        o.lathe(p("Cream"), [(0, 0), (0, 0.09), (h * 0.4, 0.115), (h * 0.8, 0.085), (h, 0.1), (h - 0.02, 0.075), (h - 0.02, 0)], o.T((x, y, 0.1)), 9)
        o.lathe(p("Trim"), [(h - 0.03, 0), (h - 0.03, 0.08), (h + 0.035, 0)], o.T((x, y, 0.1)), 9)
    for i, (y, z) in enumerate(((-0.46, 0.17), (-0.32, 0.17), (-0.39, 0.29))):
        o.rod(p(("Cloth", "Water", "Leaf")[i]), (-1.14, y, z), (-1.0, y, z), 0.068, 0.068, 9)
    for i in range(3):
        o.disc(p("Trim"), (-1.06, -0.1, 0.13 + 0.065 * i), (0, 0, 1), 0.1 - 0.012 * i, 0.06, 12)


def vignes(p):  # colline aux raisins, terrasses et petite villa
    rng = random.Random(17)
    segs = 22
    edge = [1 + rng.uniform(-0.06, 0.06) for _ in range(segs)]

    def ring(k, z):
        return [(1.12 * k * e * math.cos(2 * math.pi * i / segs), 0.86 * k * e * math.sin(2 * math.pi * i / segs) + 0.1 * (1 - k), z) for i, e in enumerate(edge)]

    levels = [(1.0, 0.0), (0.8, 0.2), (0.61, 0.4), (0.43, 0.6)]
    for k, z in levels:  # murets de pierre et dessus d'herbe
        o.loft(p("Stone"), [ring(k, z - 0.14), ring(k * 0.985, z + 0.055)])
        o.loft(p("Leaf"), [ring(k * 0.965, z + 0.03), ring(k * 0.96, z + 0.07)])
    o.loft(p("Dark"), [ring(0.98, -0.1), ring(0.9, -0.3), ring(0.62, -0.52), ring(0.26, -0.72), [(0.05, 0.1, -0.82)]])
    for li, (k, z) in enumerate(levels[:3]):  # rangs de vigne
        count = (15, 11, 8)[li]
        for i in range(count):
            a = 180 + 180 * (i + 0.5) / count if li else 172 + 196 * (i + 0.5) / count
            if abs(a - 288) < 9:
                continue
            q = Vector((1.12 * (k - 0.1) * math.cos(math.radians(a)), 0.86 * (k - 0.1) * math.sin(math.radians(a)) + 0.1 * (1 - k), z + 0.06))
            t = Vector((-1.12 * math.sin(math.radians(a)), 0.86 * math.cos(math.radians(a)), 0)).normalized()
            o.rod(p("Wood"), q, q + Vector((0, 0, 0.17)), 0.014, 0.012, 4)
            o.ball(p("Tree"), q + Vector((0, 0, 0.17)), (0.11, 0.055, 0.075), o.I, o.rot("Z", math.degrees(math.atan2(t.y, t.x))), segs=6, rings=3)
            for e in (-0.055, 0.055):
                o.rod(p("Cloth"), q + t * e + Vector((0, 0, 0.03)) + polar(a, 0.04), q + t * e + Vector((0, 0, 0.14)) + polar(a, 0.04), 0.012, 0.042, 4)
    for i in range(12):  # escalier
        t = i / 11
        q = Vector((1.12 * (1.0 - 0.56 * t) * math.cos(math.radians(288)), 0.86 * (1.0 - 0.56 * t) * math.sin(math.radians(288)), 0.04 + 0.62 * t))
        o.box(p("Cream"), q + Vector((0, 0.02, -0.03)), (0.17, 0.08, 0.09))
    z = 0.67  # villa
    o.box(p("Main"), (0.0, 0.18, z + 0.17), (0.52, 0.3, 0.34))
    gable(p, (0.0, 0.18, z + 0.34), 0.4, 0.62, 0.14, "Trim", 8, 90)
    o.box(p("Main"), (-0.24, 0.2, z + 0.28), (0.2, 0.22, 0.56))
    gable(p, (-0.24, 0.2, z + 0.56), 0.28, 0.28, 0.12, "Trim", 5)
    for x in (-0.05, 0.08, 0.2):
        panel(p("Lit", True), arch(0.07, 0.15), o.T((x, 0.026, z + 0.05)))
    panel(p("Lit", True), arch(0.07, 0.12), o.T((-0.24, 0.086, z + 0.36)))
    for x, y, h in ((0.4, 0.14, 0.52), (0.36, 0.34, 0.44), (-0.42, 0.24, 0.48)):
        cypress(p, (x, y, z - 0.02), h)
    pin(p, (0.86, 0.36, 0.05), 0.5)
    for x, y in ((-0.12, -0.12), (0.12, -0.12)):  # jarres et cuve de raisin
        o.lathe(p("Trim"), [(0, 0), (0, 0.03), (0.07, 0.055), (0.12, 0.03), (0.14, 0.04), (0.14, 0)], o.T((x, y + 0.02, z)), 7)
    q = o.T((0.72, -0.5, 0.05))
    o.lathe(p("Wood"), [(0, 0), (0, 0.13), (0.13, 0.155), (0.13, 0.125), (0.1, 0.12), (0.1, 0)], q, 12)
    for i in range(9):
        o.ball(p("Cloth"), q @ polar(137 * i, 0.034 * math.sqrt(i), 0.12), 0.04, segs=5, rings=4)


# --- Paliers 41 à 60 ---------------------------------------------------------------------------------------------------
def bay(bm, w: float, h: float, aw: float, ah: float, depth: float, m=o.I, steps: int = 6):
    """Travée de mur large de w, haute de h, percée d'une baie en plein cintre ; posée sur z = 0, centrée."""
    hole = arch(aw, ah, steps)[1:]
    o.slab(bm, [(-w / 2, 0), (-aw / 2, 0)] + [(u, v) for u, v in reversed(hole)][0:-1] + [(aw / 2, 0), (w / 2, 0), (w / 2, h), (-w / 2, h)], depth, m)


def dome(p, color: str, at, r: float, h: float, segs: int = 14, tip: str = "Trim"):
    o.lathe(p(color), [(0, 0)] + [(h * math.sin(math.radians(a)), r * math.cos(math.radians(a))) for a in (0, 22, 44, 66)] + [(h, 0)], o.T(at), segs)
    if tip:
        o.lathe(p(tip), [(h * 0.97, 0), (h * 0.98, r * 0.12), (h + r * 0.12, r * 0.05), (h + r * 0.34, 0)], o.T(at), 6)


def windows(p, xs, z: float, y: float, w: float, h: float, color: str = "Lit", m=o.I):
    for u in xs:
        panel(p(color, True), arch(w, h, 3), m @ o.T((u, y, z)))


def insula(p):  # insula : l'immeuble romain, boutiques en bas, linge aux fenêtres
    o.box(p("Stone"), (0, 0, 0.04), (2.1, 1.7, 0.08))
    blocks = [(-0.42, 0.1, 1.06, 1.1, 5), (0.56, 0.14, 0.9, 1.02, 4)]  # x, y, largeur, profondeur, étages
    f = 0.34
    for b, (x, y, w, d, floors) in enumerate(blocks):
        o.box(p("Main" if b == 0 else "Cream"), (x, y, 0.08 + f * floors / 2), (w, d, f * floors))
        front = y - d / 2
        for k in range(floors):
            z = 0.08 + f * k
            o.box(p("Dark"), (x, y, z + f), (w + 0.05, d + 0.05, 0.035))
            for i in range(4 - b):
                u = x - w / 2 + w * (i + 0.5) / (4 - b)
                if k == 0:  # boutiques
                    panel(p("Lit", True), arch(0.17, 0.25, 4), o.T((u, front - 0.006, z)))
                    m = o.T((u, front, z + 0.29)) @ o.rot("X", 28)
                    o.box(p("Cloth" if i % 2 else "Trim"), (0, -0.12, 0), (0.22, 0.24, 0.018), m)
                    continue
                o.box(p("Lit" if (i * 2 + k + b) % 3 else "Dark"), (u, front, z + 0.18), (0.1, 0.02, 0.16))
                for s in (-1, 1):
                    o.box(p("Wood"), (u + s * 0.08, front - 0.012, z + 0.18), (0.055, 0.02, 0.17))
            for i in range(3):  # côtés
                for s, on in ((-1, b == 0), (1, b == 1)):
                    if on and k:
                        o.box(p("Lit" if (i + k) % 2 else "Dark"), (x + s * w / 2, y - 0.32 + 0.32 * i, z + 0.18), (0.02, 0.1, 0.16))
        top = 0.08 + f * floors
        gable(p, (x, y, top), d + 0.12, w + 0.1, 0.28, "Cloth", 8, 90, "Main" if b == 0 else "Cream")
    front = 0.1 - 0.55
    for x, z, w in ((-0.68, 0.76, 0.5), (-0.16, 1.1, 0.46), (0.56, 0.76, 0.72)):  # balcons
        y = front if x < 0.3 else 0.14 - 0.51
        o.box(p("Wood"), (x, y - 0.11, z + 0.02), (w, 0.22, 0.03))
        o.box(p("Wood"), (x, y - 0.21, z + 0.16), (w, 0.02, 0.02))
        for i in range(6):
            o.box(p("Wood"), (x - w / 2 + 0.01 + (w - 0.02) * i / 5, y - 0.21, z + 0.09), (0.018, 0.018, 0.13))
        for s in (-1, 1):
            o.rod(p("Wood"), (x + s * w * 0.4, y, z - 0.12), (x + s * w * 0.4, y - 0.19, z + 0.01), 0.015, 0.015, 4)
        for i in range(3):
            o.ball(p("Leaf"), (x - w * 0.3 + w * 0.3 * i, y - 0.17, z + 0.07), (0.06, 0.04, 0.05), segs=6, rings=4)
    for z, x0, x1 in ((1.32, -0.86, 0.02), (1.16, 0.16, 0.96)):  # linge
        y = -0.6
        o.rod(p("Cream"), (x0, y, z), (x1, y, z), 0.008, 0.008, 3)
        for i in range(5):
            o.box(p(("Cloth", "Trim", "Cream", "Leaf", "Cloth")[i]), (x0 + (x1 - x0) * (i + 0.6) / 5.2, y, z - 0.08), (0.11, 0.012, 0.15 + 0.03 * (i % 2)))
        for u in (x0, x1):
            o.rod(p("Wood"), (u, y, z), (u, -0.4, z), 0.012, 0.012, 4)
    o.lathe(p("Stone"), [(0, 0), (0, 0.13), (0.14, 0.13), (0.14, 0.09), (0.1, 0)], o.T((0.72, -0.68, 0.08)), 10)  # puits
    o.disc(p("Water"), (0.72, -0.68, 0.19), (0, 0, 1), 0.095, 0.02, 10)
    for q, h in (((-0.86, -0.7, 0.08), 0.3), ((0.98, -0.5, 0.08), 0.26)):
        cypress(p, q, h)
    for x, y in ((0.2, -0.68), (0.34, -0.62)):
        o.lathe(p("Trim"), [(0, 0), (0, 0.025), (0.07, 0.05), (0.13, 0.025), (0.15, 0.035), (0.15, 0)], o.T((x, y, 0.08)), 7)


def aqueduc(p):  # aqueduc à trois étages au-dessus de la rivière
    motte(p, 1.3, 0.56, 0.5, "Leaf", "Dark", 5, 20)
    river = [(-0.02, 0.56), (0.1, 0.2), (-0.06, -0.2), (0.06, -0.56)]
    for (x0, y0), (x1, y1) in zip(river, river[1:]):
        o.loft(p("Water"), [[(x - 0.17, y, 0.012), (x + 0.17, y, 0.012), (x + 0.17, y, -0.02), (x - 0.17, y, -0.02)] for x, y in ((x0, y0), (x1, y1))])
    o.loft(p("Water"), [[(x - w, y, z), (x + w, y, z), (x + w, y + 0.04, z), (x - w, y + 0.04, z)] for x, y, z, w in ((0.06, -0.57, 0.012, 0.17), (0.07, -0.61, -0.14, 0.15), (0.06, -0.6, -0.5, 0.1), (0.06, -0.57, -0.78, 0.03))])
    z = 0.0
    for count, w, h, aw, d in ((5, 0.46, 0.62, 0.34, 0.34), (5, 0.46, 0.54, 0.34, 0.27), (14, 0.17, 0.26, 0.11, 0.2)):
        span = count * w
        for i in range(count):
            bay(p("Main"), w, h, aw, h * 0.84, d, o.T((-span / 2 + w * (i + 0.5), 0, z)), 7 if count == 5 else 4)
        for i in range(count + 1) if count == 5 else ():
            o.box(p("Main"), (-span / 2 + w * i, 0, z + h * 0.32), (0.13, d + 0.07, h * 0.64))
            o.box(p("Stone"), (-span / 2 + w * i, 0, z + h * 0.65), (0.16, d + 0.1, 0.04))
        o.box(p("Stone"), (0, 0, z + h + 0.015), (span + 0.04, d + 0.07, 0.05))
        z += h + 0.03
    for s in (-1, 1):  # canal
        o.box(p("Main"), (0, s * 0.085, z + 0.07), (2.4, 0.04, 0.12))
    o.box(p("Water"), (0, 0, z + 0.07), (2.42, 0.14, 0.05))
    for s in (-1, 1):  # l'eau se jette aux deux bouts
        pts = [(1.2, z + 0.08), (1.29, z + 0.05), (1.35, z - 0.12), (1.37, z - 0.5), (1.37, z - 0.9)]
        o.loft(p("Water"), [[(s * x, -0.07, q), (s * x, 0.07, q), (s * (x - 0.04), 0.07, q - 0.03), (s * (x - 0.04), -0.07, q - 0.03)] for x, q in pts])
        for i, (e, q) in enumerate(((0.0, z - 0.92), (0.05, z - 0.86), (-0.05, z - 0.84))):
            o.ball(p("Cream"), (s * (1.36 + e), (i - 1) * 0.05, q), 0.06, segs=6, rings=4)
    for i in range(8):  # vigne vierge et étendards
        x = -1.0 + 0.29 * i
        o.ball(p("Leaf"), (x, -0.19 if i % 2 else -0.16, 1.22 if i % 2 else 0.68), (0.09, 0.04, 0.07), segs=6, rings=4)
    for x in (-0.46, 0.46):
        o.box(p("Cloth"), (x, -0.2, 0.98), (0.12, 0.015, 0.34))
        o.box(p("Trim"), (x, -0.205, 1.15), (0.16, 0.025, 0.025))
    for x, y, h in ((-0.98, -0.36, 0.36), (-0.8, -0.42, 0.28), (0.84, -0.36, 0.38), (1.02, 0.28, 0.3), (-1.0, 0.3, 0.3)):
        cypress(p, (x, y, 0), h)
    pin(p, (0.46, -0.4, 0), 0.34)
    for q in ((0.28, -0.34, 0.02), (-0.24, -0.4, 0.02), (0.24, 0.3, 0.02)):
        o.ball(p("Dark"), q, (0.07, 0.06, 0.05), segs=6, rings=4)


def trajane(p):  # colonne Trajane : la frise monte en spirale jusqu'à l'empereur d'or
    for i in range(2):
        o.box(p("Stone"), (0, 0, 0.04 + 0.07 * i), (1.16 - 0.16 * i, 1.16 - 0.16 * i, 0.08))
    o.box(p("Main"), (0, 0, 0.36), (0.72, 0.72, 0.46))
    for z, w in ((0.17, 0.78), (0.6, 0.82)):
        o.box(p("Trim"), (0, 0, z), (w, w, 0.04))
    o.box(p("Dark"), (0, -0.365, 0.3), (0.18, 0.02, 0.26))
    o.box(p("Cloth"), (0, -0.365, 0.5), (0.46, 0.02, 0.1))
    for k in range(1, 4):
        leaves(p("Trim"), (0, -0.375, 0.38), 0.12, -240, 60, 9, 0.07, o.rot("Z", 90 * k))
    revolve(p("Trim"), [(0.63, 0.2), (0.63, 0.36), (0.71, 0.38), (0.76, 0.34), (0.76, 0.2)], segs=16)
    z0, z1, r0, r1 = 0.74, 2.34, 0.27, 0.235
    o.lathe(p("Main"), [(z0, 0), (z0, r0), (z1, r1), (z1, 0)], segs=16)
    turns, k = 5, 60
    pts = [polar(360 * turns * i / k - 90, r0 + (r1 - r0) * i / k + 0.008, z0 + 0.04 + (z1 - z0 - 0.08) * i / k) for i in range(k + 1)]
    tube(p("Trim"), pts, 0.024, 0.02, 3)
    rng = random.Random(16)
    for i in range(43):  # soldats, boucliers et arbres de la frise
        t = (i + 0.5) / 47
        a, r, z = 360 * turns * t - 90, r0 + (r1 - r0) * t, z0 + 0.04 + (z1 - z0 - 0.08) * t + 0.15
        m = o.rot("Z", a) @ o.T((r, 0, z))
        if i % 5 == 4:
            o.ball(p("Leaf"), (0, 0, 0.03), (0.02, 0.04, 0.06), m, segs=5, rings=4)
        else:
            o.box(p("Dark"), (0.006, 0, 0), (0.03, 0.055, 0.14), m)
            o.box(p("Dark"), (0.012, 0, 0.095), (0.035, 0.038, 0.04), m)
            o.disc(p("Cloth" if i % 2 else "Trim"), m @ Vector((0.03, 0.012 * rng.choice((-1, 1)), 0.0)), m.to_3x3() @ Vector((1, 0, 0)), 0.032, 0.02, 6)
    o.lathe(p("Main"), [(z1, 0), (z1, 0.24), (z1 + 0.05, 0.27), (z1 + 0.09, 0.3), (z1 + 0.09, 0)], segs=16)
    o.box(p("Stone"), (0, 0, z1 + 0.12), (0.64, 0.64, 0.07))
    for i in range(4):
        m = o.rot("Z", 90 * i)
        o.box(p("Trim"), (0, -0.29, z1 + 0.25), (0.6, 0.02, 0.02), m)
        for j in range(4):
            o.box(p("Trim"), (-0.29 + 0.193 * j, -0.29, z1 + 0.2), (0.02, 0.02, 0.1), m)
    o.lathe(p("Stone"), [(z1 + 0.15, 0), (z1 + 0.15, 0.16), (z1 + 0.27, 0.14), (z1 + 0.27, 0)], segs=10)
    m = o.T((0, 0, z1 + 0.26)) @ Matrix.Scale(0.36, 4)  # l'empereur en toge
    gold = p("Trim")
    o.lathe(gold, [(0, 0), (0, 0.32), (0.12, 0.27), (0.75, 0.19), (0.95, 0.17), (1.25, 0.25), (1.42, 0.2), (1.5, 0.08), (1.58, 0.08), (1.58, 0)], m @ Matrix.Diagonal((1, 0.8, 1, 1)), 10)
    o.ball(gold, m @ Vector((0, -0.02, 1.7)), 0.055, segs=8, rings=6)
    tube(gold, [m @ Vector(v) for v in ((0.26, -0.02, 1.36), (0.3, -0.2, 0.95), (0.0, -0.26, 0.7), (-0.24, -0.1, 0.45))], 0.035, 0.02, 5)
    for a, b, c in (((-0.22, 0, 1.36), (-0.5, -0.06, 1.3), (-0.58, -0.1, 1.72)), ((0.22, 0, 1.36), (0.42, -0.06, 1.05), (0.3, -0.36, 1.05))):
        o.rod(gold, m @ Vector(a), m @ Vector(b), 0.036, 0.03, 6)
        o.rod(gold, m @ Vector(b), m @ Vector(c), 0.03, 0.024, 6)
        o.ball(gold, m @ Vector(c), 0.032, segs=6, rings=4)
    o.ball(p("Cloth"), m @ Vector((0.3, -0.38, 1.24)), 0.05, segs=7, rings=5)
    o.rod(gold, m @ Vector((-0.58, -0.1, 0.0)), m @ Vector((-0.58, -0.1, 2.3)), 0.014, 0.014, 5)
    o.lathe(gold, [(0, 0.02), (0.05, 0.035), (0.15, 0)], o.T(m @ Vector((-0.58, -0.1, 2.3))), 4)


def phare(p):  # phare d'Alexandrie : trois étages, le feu au sommet, la mer au pied
    rng = random.Random(23)
    o.lathe(p("Water"), [(-0.2, 0), (-0.18, 0.7), (-0.06, 1.12), (0, 1.16), (0.03, 1.1), (0.02, 0)], segs=22)
    for i in range(16):
        a = 22.5 * i + rng.uniform(-6, 6)
        o.ball(p("Cream"), polar(a, 1.1, 0.03), (0.11, 0.09, 0.05), segs=6, rings=4)
    for i in range(13):  # rochers
        a = 27.7 * i
        o.pebble(p("Dark"), polar(a, rng.uniform(0.58, 0.72), 0.05), (0.2, 0.17, rng.uniform(0.12, 0.2)), rng, segs=7)
    o.box(p("Stone"), (0, 0, 0.16), (1.12, 1.12, 0.2))
    for k in range(4):  # enceinte
        m = o.rot("Z", 90 * k)
        for i in range(5):
            o.box(p("Main"), (-0.48 + 0.24 * i, -0.52, 0.31), (0.12, 0.07, 0.12), m)
    quad = ((-1, -1), (1, -1), (1, 1), (-1, 1))
    o.loft(p("Main"), [[(sx * w, sy * w, z) for sx, sy in quad] for z, w in ((0.26, 0.36), (1.3, 0.275))])
    for z, w in ((0.6, 0.345), (0.95, 0.315)):
        o.box(p("Stone"), (0, 0, z), (2 * w, 2 * w, 0.03))
    o.box(p("Stone"), (0, 0, 1.33), (0.68, 0.68, 0.07))
    for k in range(4):
        m = o.rot("Z", 90 * k)
        lean = -math.degrees(math.atan2(0.085, 1.04))
        for i, z in enumerate((0.36, 0.7, 1.04)):
            w = 0.36 - 0.085 * (z + 0.06 - 0.26) / 1.04
            for u in ((-0.18, 0, 0.18) if i < 2 else (-0.1, 0.1)):
                panel(p("Lit", True), arch(0.075, 0.16, 3), m @ o.T((u, -w - 0.008, z)) @ o.rot("X", lean))
        o.ball(p("Trim"), m @ Vector((0.29, -0.29, 1.42)), 0.045, segs=6, rings=4)
        for s in (-1, 1):
            o.box(p("Main"), (s * 0.15, -0.31, 1.41), (0.1, 0.04, 0.09), m)
    o.lathe(p("Main"), [(1.36, 0), (1.36, 0.225), (1.86, 0.19), (1.86, 0)], o.rot("Z", 22.5), 8)
    o.lathe(p("Stone"), [(1.84, 0), (1.84, 0.24), (1.9, 0.25), (1.9, 0)], o.rot("Z", 22.5), 8)
    for k in range(8):
        panel(p("Lit", True), arch(0.07, 0.17, 3), o.rot("Z", 45 * k) @ o.T((0, -0.202, 1.52)) @ o.rot("X", -4))
    o.lathe(p("Main"), [(1.9, 0), (1.9, 0.14), (2.16, 0.12), (2.16, 0)], segs=10)
    o.lathe(p("Trim"), [(2.15, 0), (2.15, 0.17), (2.2, 0.18), (2.2, 0)], segs=12)
    for k in range(6):
        o.rod(p("Trim"), polar(60 * k, 0.135, 2.2), polar(60 * k, 0.135, 2.5), 0.02, 0.018, 5)
    o.lathe(p("Trim"), [(2.5, 0), (2.5, 0.18), (2.56, 0.15), (2.66, 0.06), (2.78, 0)], segs=12)
    o.lathe(p("Dark"), [(2.2, 0), (2.2, 0.08), (2.26, 0.1), (2.26, 0)], segs=8)
    flame(p, (0, 0, 2.26), 0.26, 0.1)
    for i in range(7):  # rampe d'entrée et bateau
        o.box(p("Stone"), (0, -0.62 - 0.07 * i, 0.22 - 0.032 * i), (0.26, 0.075, 0.06))
    m = o.T((0.78, -0.62, 0.05)) @ o.rot("Z", 24)
    o.loft(p("Wood"), [[(x, -w, 0.07 + e), (x, w, 0.07 + e), (x, w * 0.5, 0), (x, -w * 0.5, 0)] for x, w, e in ((-0.2, 0.02, 0.05), (-0.1, 0.065, 0.0), (0.1, 0.065, 0.0), (0.21, 0.015, 0.06))], m)
    o.rod(p("Wood"), m @ Vector((0, 0, 0.05)), m @ Vector((0, 0, 0.36)), 0.01, 0.008, 4)
    o.slab(p("Cloth"), [(-0.12, 0.12), (0.1, 0.1), (0.12, 0.32), (-0.1, 0.33)], 0.012, m @ o.rot("Z", 14))


def theatre(p):  # théâtre antique : gradins en demi-cercle, scène à colonnes
    steps = 8
    for i in range(steps):  # gradins, ouverts vers la caméra
        r1, r0, h = 1.12 - 0.082 * i, 1.12 - 0.082 * (i + 1), 0.74 - 0.08 * i
        plan = [polar(a, r1).xy for a in range(-4, 185, 18)]
        inner = [polar(a, r0).xy for a in range(-4, 185, 18)]
        o.loft(p("Main"), [[(*a, 0), (*a, h), (*b, h), (*b, 0)] for a, b in zip(plan, inner)])
    for a in (34, 90, 146):  # escaliers et drapeaux de secteur
        for i in range(steps):
            o.box(p("Stone"), polar(a, 1.12 - 0.082 * (i + 0.5), 0.752 - 0.08 * i), (0.08, 0.055, 0.03), o.I, o.rot("Z", a))
    bays = 13
    for k in range(bays):  # mur du fond, deux rangs d'arcades
        a = -2 + 184 * (k + 0.5) / bays
        w = 2 * 1.16 * math.sin(math.radians(92 / bays)) * 1.01
        m = o.rot("Z", a + 90) @ o.T((0, -1.15, 0))
        o.box(p("Main"), (0, 0, 0.45), (w, 0.08, 0.98), m)
        bay(p("Main"), w, 0.24, w * 0.6, 0.19, 0.08, m @ o.T((0, 0, 0.94)), 3)
        for z in (0.06, 0.44):
            panel(p("Lit" if z < 0.1 else "Dark", True), arch(w * 0.55, 0.3, 3), m @ o.T((0, -0.043, z)))
        o.box(p("Stone"), (0, 0, 1.2), (w * 1.02, 0.12, 0.04), m)
        o.box(p("Stone"), (0, -0.02, 0.4), (w * 1.02, 0.1, 0.03), m)
        if k % 2 == 0:  # mâts du vélum
            o.rod(p("Wood"), m @ Vector((0, 0, 1.2)), m @ Vector((0, 0, 1.52)), 0.013, 0.01, 4)
            o.loft(p("Cloth" if k % 4 else "Cream"), [[m @ Vector((u, y, z)) for u, y, z in ((-w * e, y0, z0), (w * e, y0, z0), (w * e, y0, z0 - 0.02), (-w * e, y0, z0 - 0.02))]
                                                      for e, y0, z0 in ((0.95, 0.0, 1.46), (0.72, 0.28, 1.36), (0.42, 0.56, 1.34))])
    o.lathe(p("Cloth"), [(0, 0), (0.0, 0.46), (0.03, 0.46), (0.03, 0)], segs=24)  # orchestre en mosaïque
    for r, c in ((0.36, "Trim"), (0.24, "Cream"), (0.12, "Trim")):
        o.lathe(p(c), [(0.0, 0), (0.0, r), (0.036 + 0.01 * (0.36 - r) / 0.12, r), (0.036 + 0.01 * (0.36 - r) / 0.12, 0)], segs=20)
    o.box(p("Wood"), (0, -0.56, 0.1), (1.9, 0.34, 0.2))  # scène
    o.box(p("Trim"), (0, -0.74, 0.17), (1.92, 0.03, 0.04))
    for i in range(9):
        o.box(p("Dark"), (-0.8 + 0.2 * i, -0.735, 0.08), (0.1, 0.02, 0.11))
    for s in (-1, 1):
        for x in (0.6, 0.76, 0.92):
            for z, h in ((0.2, 0.42), (0.68, 0.32)):
                column(p, (s * x, -0.56, z), h, 0.03, 6)
        o.box(p("Stone"), (s * 0.76, -0.56, 0.65), (0.44, 0.16, 0.06))
        o.box(p("Stone"), (s * 0.76, -0.56, 1.03), (0.44, 0.16, 0.06))
        gable(p, (s * 0.76, -0.56, 1.06), 0.46, 0.18, 0.13, "Trim", 3, 0, "Stone")
        o.box(p("Cloth"), (s * 0.76, -0.5, 0.42), (0.36, 0.02, 0.42))
        o.lathe(p("Trim"), [(0.2, 0), (0.2, 0.06), (0.26, 0.025), (0.4, 0.025), (0.47, 0.075), (0.48, 0)], o.T((s * 0.44, -0.68, 0)), 8)
        flame(p, (s * 0.44, -0.68, 0.48), 0.18, 0.06)
    o.lathe(p("Dark"), [(-0.34, 0), (-0.3, 0.5), (-0.12, 0.98), (0.0, 1.18), (0.0, 0)], o.T((0, 0.08, 0)) @ Matrix.Diagonal((1.02, 0.98, 1, 1)), 18)


def camp(p):  # camp de la légion : palissade, quatre tours, tentes en rangs
    rng = random.Random(31)
    o.box(p("Leaf"), (0, 0, -0.03), (2.3, 2.0, 0.06))
    o.loft(p("Dark"), [[(sx * w, sy * d, z) for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1))] for z, w, d in ((-0.06, 1.13, 0.98), (-0.2, 1.05, 0.9), (-0.42, 0.7, 0.6))])
    for a, b in (((0, -0.92), (0, 0.92)), ((-1.05, 0), (1.05, 0))):
        o.box(p("Cream"), (0, 0, 0.004), (abs(a[0] - b[0]) + 0.16, abs(a[1] - b[1]) + 0.16, 0.012))
    w, d = 1.02, 0.86
    for s in (-1, 1):  # palissade de pieux
        for i in range(25):
            x = -w + 2 * w * i / 24
            if abs(x) > 0.14:
                o.rod(p("Main"), (x, s * d, 0), (x, s * d, 0.3 + 0.02 * (i % 2)), 0.045, 0.035, 5)
        for i in range(21):
            y = -d + 2 * d * i / 20
            if abs(y) > 0.12:
                o.rod(p("Main"), (s * w, y, 0), (s * w, y, 0.3 + 0.02 * (i % 2)), 0.045, 0.035, 5)
        for e in (-1, 1):
            o.box(p("Wood"), (e * 0.58, s * (d - 0.07), 0.17), (0.84, 0.1, 0.03))
            o.box(p("Dark"), (e * 0.58, s * d, 0.22), (0.88, 0.1, 0.03))
            o.box(p("Dark"), (s * w, e * 0.49, 0.22), (0.1, 0.72, 0.03))
    for sx, sy, k in ((-1, -1, 1), (1, -1, 1), (1, 1, 1), (-1, 1, 1), (-0.2, -1, 0.86), (0.2, -1, 0.86)):  # tours
        c, r = Vector((sx * w, sy * d, 0)), 0.13 * k
        for ex in (-1, 1):
            for ey in (-1, 1):
                beam(p("Main"), c + Vector((ex * r, ey * r, 0)), c + Vector((ex * r * 0.86, ey * r * 0.86, 0.74 * k)), 0.035)
        o.box(p("Wood"), c + Vector((0, 0, 0.52 * k)), (r * 2.5, r * 2.5, 0.035))
        for q, s1 in (((0, -1), (2.5, 0.12)), ((0, 1), (2.5, 0.12)), ((-1, 0), (0.12, 2.5)), ((1, 0), (0.12, 2.5))):
            o.box(p("Wood"), c + Vector((q[0] * r * 1.2, q[1] * r * 1.2, 0.59 * k)), (r * s1[0], r * s1[1], 0.1))
        o.loft(p("Cloth"), [[(c.x + ex * r * 1.45, c.y + ey * r * 1.45, 0.74 * k) for ex, ey in ((-1, -1), (1, -1), (1, 1), (-1, 1))], [(c.x, c.y, 0.98 * k)]])
        o.box(p("Lit"), c + Vector((0, 0, 0.66 * k)), (r * 0.9, r * 0.9, 0.08))
    beam(p("Dark"), (-0.2, -d, 0.44), (0.2, -d, 0.44), 0.06)  # porte
    o.box(p("Cloth"), (0, -d - 0.035, 0.36), (0.2, 0.015, 0.14))
    for i in range(3):  # tentes
        for j in range(4):
            for s in (-1, 1):
                x, y = s * (0.28 + 0.235 * i), -0.58 + 0.3 * j + (0.14 if j > 1 else 0)
                o.slab(p("Cream" if (i + j) % 3 else "Cloth"), [(-0.085, 0), (0.085, 0), (0, 0.17)], 0.2, o.T((x, y, 0.01)))
                o.slab(p("Dark"), [(-0.03, 0), (0.03, 0), (0, 0.12)], 0.206, o.T((x, y, 0.01)))
    o.box(p("Stone"), (0, 0.0, 0.04), (0.34, 0.34, 0.08))  # autel et enseigne au centre
    o.rod(p("Trim"), (0, 0, 0.08), (0, 0, 0.92), 0.02, 0.016, 6)
    o.rod(p("Trim"), (-0.14, 0, 0.86), (0.14, 0, 0.86), 0.014, 0.014, 5)
    o.cloth(p("Cloth"), 0.24, 0.28, 0.014, o.T((0, -0.02, 0.85)), 1.5, 0.02, 7)
    leaves(p("Trim"), (0, 0, 1.0), 0.07, -240, 60, 8, 0.05)
    o.box(p("Cloth"), (0, 0.5, 0.14), (0.3, 0.32, 0.28))  # tente du chef
    gable(p, (0, 0.5, 0.28), 0.36, 0.36, 0.17, "Cream", 5, 0, "Trim")
    panel(p("Lit", True), arch(0.1, 0.2), o.T((0, 0.335, 0.01)))
    for x, y in ((-0.12, -0.36), (0.12, 0.28)):  # feux de camp
        for a in (0, 60, 120):
            o.rod(p("Wood"), Vector((x, y, 0.02)) + polar(a, 0.05), Vector((x, y, 0.02)) - polar(a, 0.05), 0.012, 0.012, 4)
        flame(p, (x, y, 0.02), 0.13, 0.04)
    for i in range(7):
        x, y = rng.uniform(-0.9, 0.9), -0.95
        o.ball(p("Tree"), (x, y, 0.02), (0.05, 0.04, 0.05), segs=5, rings=4)


def thermes(p):  # thermes : bassins fumants, dômes bleus, le feu de l'hypocauste sous le sol
    o.box(p("Main"), (0, 0, 0.0), (2.3, 1.7, 0.08))
    for i in range(9):  # piles de l'hypocauste, braises dessous
        for y in (-0.76, -0.4, 0.4, 0.76):
            o.box(p("Dark"), (-1.04 + 0.26 * i, y, -0.14), (0.09, 0.09, 0.2))
    o.box(p("Lit"), (0, 0, -0.225), (2.1, 1.5, 0.03))
    o.box(p("Dark"), (0, 0, -0.27), (2.26, 1.66, 0.07))
    x0 = -0.34
    for sx, sy, w, d in ((0, -1, 1.44, 0.1), (0, 1, 1.44, 0.1), (-1, 0, 0.1, 0.78), (1, 0, 0.1, 0.78)):  # grand bassin
        o.box(p("Cream"), (x0 + sx * 0.67, -0.34 + sy * 0.39, 0.08), (w, d, 0.1))
    o.box(p("Water"), (x0, -0.34, 0.07), (1.26, 0.7, 0.06))
    for i in range(3):
        o.box(p("Cream"), (x0 - 0.5, -0.34, 0.12 - 0.02 * i), (0.09 + 0.08 * i, 0.4, 0.02))
    for x in (-0.94, -0.54, -0.14, 0.26):  # colonnade derrière
        column(p, (x, 0.12, 0.04), 0.6, 0.042, 8)
    o.box(p("Main"), (x0, 0.12, 0.68), (1.4, 0.13, 0.08))
    o.box(p("Trim"), (x0, 0.12, 0.74), (1.44, 0.17, 0.03))
    for x in (-0.94, -0.54, -0.14, 0.26):
        o.lathe(p("Trim"), [(0, 0), (0, 0.03), (0.04, 0.015), (0.08, 0.05), (0.14, 0.03), (0.15, 0)], o.T((x, 0.12, 0.755)), 7)
    o.box(p("Main"), (x0, 0.5, 0.42), (1.5, 0.6, 0.76))  # grande salle à voûte
    for i in range(5):
        panel(p("Lit", True), arch(0.18, 0.44, 5), o.T((x0 - 0.56 + 0.28 * i, 0.195, 0.05)))
    o.box(p("Trim"), (x0, 0.5, 0.81), (1.56, 0.66, 0.04))
    half = [(0.3 * math.cos(math.radians(a)), 0.27 * math.sin(math.radians(a))) for a in range(0, 181, 20)]
    o.slab(p("Cloth"), half, 1.46, o.T((x0, 0.5, 0.82)) @ o.rot("Z", 90))
    for i in range(6):
        o.slab(p("Trim"), [(u * 1.04, v * 1.05) for u, v in half], 0.03, o.T((x0 - 0.7 + 0.28 * i, 0.5, 0.82)) @ o.rot("Z", 90))
    for s in (-1, 1):
        o.disc(p("Lit"), (x0 + s * 0.735, 0.5, 0.92), (1, 0, 0), 0.08, 0.03, 10)
    c = Vector((0.72, 0.3, 0.04))  # rotonde et son dôme
    o.lathe(p("Main"), [(0, 0), (0, 0.42), (0.62, 0.42), (0.62, 0)], o.T(c), 18)
    o.lathe(p("Trim"), [(0.6, 0), (0.6, 0.47), (0.67, 0.47), (0.67, 0)], o.T(c), 18)
    dome(p, "Cloth", c + Vector((0, 0, 0.66)), 0.42, 0.36, 18)
    for k in range(9):
        a = 180 + 22.5 * k
        panel(p("Lit", True), arch(0.09, 0.26, 4), o.T(c) @ o.rot("Z", a + 90) @ o.T((0, -0.423, 0.22)))
    for k in range(9):
        o.rod(p("Trim"), c + polar(40 * k, 0.43, 0.68), c + polar(40 * k, 0.24, 0.965), 0.014, 0.01, 3)
    c = Vector((0.74, -0.48, 0.04))  # bassin rond, fontaine au milieu
    revolve(p("Cream"), [(0, 0.27), (0, 0.36), (0.1, 0.36), (0.1, 0.27)], o.T(c), 18)
    o.disc(p("Water"), c + Vector((0, 0, 0.05)), (0, 0, 1), 0.28, 0.05, 18)
    o.lathe(p("Trim"), [(0, 0), (0, 0.05), (0.2, 0.03), (0.24, 0.1), (0.26, 0)], o.T(c), 8)
    for k in range(6):
        tube(p("Water"), [c + polar(60 * k, 0.17 * u, 0.25 + 0.3 * u - 0.48 * u * u) for u in (0, 0.35, 0.7, 1.0)], 0.012, 0.02, 4)
    for x, y, z, r in ((-0.7, -0.4, 0.24, 0.1), (-0.62, -0.36, 0.38, 0.075), (-0.2, -0.24, 0.26, 0.11), (-0.12, -0.2, 0.42, 0.08), (0.08, -0.46, 0.22, 0.085), (-0.42, -0.52, 0.2, 0.08)):  # vapeur
        o.ball(p("Cream"), (x, y, z), (r, r * 0.8, r * 0.75), segs=8, rings=6)
    for x, y in ((-1.06, -0.74), (0.3, -0.76), (1.06, -0.14)):
        o.lathe(p("Trim"), [(0, 0), (0, 0.05), (0.09, 0.07), (0.09, 0)], o.T((x, y, 0.04)), 8)
        cypress(p, (x, y, 0.12), 0.36)
    for i in range(12):  # mosaïque du bord
        o.box(p("Cloth" if i % 2 else "Trim"), (-1.02 + 0.115 * i, -0.8, 0.043), (0.08, 0.06, 0.01))


def colosse(p):  # le Colosse de Néron : géant d'or couronné de rayons
    rng = random.Random(2)
    o.lathe(p("Water"), [(-0.14, 0), (-0.12, 0.5), (0, 0.78), (0.04, 0.74), (0.03, 0)], segs=20)
    for i in range(12):
        o.ball(p("Cream"), polar(30 * i, 0.72, 0.04), (0.08, 0.07, 0.04), segs=6, rings=4)
    for s in (-1, 1):  # deux môles, un pied sur chacun
        o.lathe(p("Stone"), [(-0.05, 0), (-0.05, 0.27), (0.22, 0.25), (0.22, 0.28), (0.28, 0.28), (0.28, 0)], o.T((s * 0.34, 0.02, 0)), 10)
        for k in range(5):
            o.box(p("Dark"), o.T((s * 0.34, 0.02, 0.1)) @ (o.rot("Z", 180 + 36 * k + 18) @ Vector((0.258, 0, 0))), (0.03, 0.08, 0.1), o.I, o.rot("Z", 180 + 36 * k + 18))
        o.rod(p("Trim"), (s * 0.34, -0.2, 0.28), (s * 0.34, -0.2, 0.36), 0.03, 0.04, 6)
        flame(p, (s * 0.34, -0.2, 0.36), 0.14, 0.045)
    k = 1.22
    m = o.T((0, 0.02, 0.27)) @ Matrix.Scale(k, 4)
    hand, orb = (-0.44, -0.12, 2.0), (0.46, -0.3, 1.16)
    with peau(p, "Main", 1350, 0.02, 1) as b:
        person(b, m, ((-0.45, -0.04, 1.62), hand), ((0.42, -0.02, 1.08), orb), 0.03, 0.27)
        for s in (-1, 1):  # oreilles et cheveux
            o.ball(b, m @ Vector((0, 0.03, 1.73)), 0.13 * k, segs=10, rings=7)
    head = m @ Vector((0, 0.0, 1.74))
    for i in range(9):  # couronne solaire
        a = math.radians(-20 + 27.5 * i)
        d = Vector((math.cos(a), 0, math.sin(a)))
        o.rod(p("Trim"), head + d * 0.13, head + d * 0.42, 0.035, 0.004, 4)
    o.band(p("Trim"), 0.165, 0.165, 0.035, o.T(head) @ o.rot("X", 90), 16, 4)
    q = m @ Vector(hand)  # torche
    o.lathe(p("Trim"), [(-0.16, 0), (-0.14, 0.025), (0.1, 0.035), (0.16, 0.11), (0.2, 0.12), (0.2, 0)], o.T(q), 9)
    flame(p, q + Vector((0, 0, 0.19)), 0.36, 0.13)
    q = m @ Vector(orb)  # globe
    o.ball(p("Cloth"), q + Vector((0, -0.02, 0.17)), 0.12, segs=12, rings=8)
    o.band(p("Trim"), 0.125, 0.125, 0.02, o.T(q + Vector((0, -0.02, 0.17))), 14, 4)
    o.band(p("Trim"), 0.125, 0.125, 0.02, o.T(q + Vector((0, -0.02, 0.17))) @ o.rot("X", 70), 14, 4)
    ov = m @ Matrix.Diagonal((1, 0.8, 1, 1))  # pagne et drapé
    o.lathe(p("Cloth"), [(0.6, 0.26), (0.62, 0.285), (0.8, 0.235), (0.98, 0.19), (0.98, 0.15)], ov, 14)
    revolve(p("Trim"), [(0.95, 0.15), (0.95, 0.205), (1.02, 0.2), (1.02, 0.15)], ov, 14)
    tube(p("Cloth"), [m @ Vector(v) for v in smooth([(-0.2, -0.13, 1.02), (0.0, -0.185, 1.18), (0.2, -0.12, 1.4), (0.24, 0.06, 1.46), (0.12, 0.17, 1.2), (0.05, 0.16, 0.9)])], 0.05, 0.07, 6)
    for i in range(7):
        o.feather(p("Cloth"), ov @ polar(200 + 23 * i, 0.27, 0.66), ov @ polar(200 + 23 * i, 0.29, 0.5), 0.12, 0.03, polar(290 + 23 * i, 1))
    b0 = o.T((0, -0.36, 0.05)) @ o.rot("Z", 78)  # navire entre les jambes
    o.loft(p("Wood"), [[(x, -w, 0.09 + e), (x, w, 0.09 + e), (x, w * 0.5, 0), (x, -w * 0.5, 0)] for x, w, e in ((-0.24, 0.015, 0.07), (-0.12, 0.06, 0.0), (0.12, 0.06, 0.0), (0.26, 0.012, 0.06))], b0)
    o.rod(p("Wood"), b0 @ Vector((0, 0, 0.06)), b0 @ Vector((0, 0, 0.42)), 0.01, 0.008, 4)
    o.slab(p("Cream"), [(-0.13, 0.14), (0.13, 0.14), (0.14, 0.38), (-0.14, 0.38)], 0.012, b0 @ o.T((0.02, 0, 0)) @ o.rot("Z", 90))
    for i in range(4):
        o.pebble(p("Dark"), polar(200 + 47 * i, 0.62, 0.03), (0.1, 0.08, 0.08), rng, segs=6)


def circus(p):  # Circus Maximus : la piste, la spina et ses obélisques, quatre chars lancés
    def track(r, a_half=0.62, n_=10):
        """Contour en stade : deux demi-cercles de rayon r autour de ± a_half."""
        right = [(a_half + r * math.cos(math.radians(a)), r * math.sin(math.radians(a))) for a in (-90 + 180 * i / n_ for i in range(n_ + 1))]
        return right + [(-x, -y) for x, y in right]

    def ring_at(r, z):
        return [(x, y, z) for x, y in track(r)]

    o.loft(p("Cream"), [ring_at(0.52, 0.0), ring_at(0.52, 0.05)])  # sable
    rows = 5
    for i in range(rows):
        r0, h = 0.5 + 0.07 * i, 0.12 + 0.075 * i
        rings = [ring_at(r0, 0), ring_at(r0, h), ring_at(r0 + 0.078, h), ring_at(r0 + 0.078, 0)]
        vs = [[p("Main" if i % 2 else "Stone").verts.new(q) for q in ring] for ring in rings]
        bm = p("Main" if i % 2 else "Stone")
        for a, b in zip(vs, vs[1:] + vs[:1]):
            for k in range(len(a)):
                k2 = (k + 1) % len(a)
                bm.faces.new((a[k], b[k], b[k2], a[k2]))
    outer = track(0.862)
    count = len(outer)
    for k in range(count):  # façade : arcades tout autour
        q0, q1 = Vector((*outer[k], 0)), Vector((*outer[(k + 1) % count], 0))
        d = q1 - q0
        cuts = max(1, round(d.length / 0.22))
        for j in range(cuts):
            a, b = q0 + d * j / cuts, q0 + d * (j + 1) / cuts
            m = o.T((a + b) / 2) @ o.rot("Z", math.degrees(math.atan2(d.y, d.x)))
            w = (b - a).length
            o.box(p("Main"), (0, 0, 0.24), (w * 1.02, 0.04, 0.5), m)
            for z, c in ((0.03, "Lit"), (0.25, "Dark")):
                panel(p(c, True), arch(w * 0.56, 0.17, 3), m @ o.T((0, -0.023, z)))
            o.box(p("Stone"), (0, -0.01, 0.49), (w * 1.04, 0.06, 0.03), m)
            if (k + j) % 3 == 0 and w > 0.15:
                o.rod(p("Wood"), m @ Vector((0, 0, 0.5)), m @ Vector((0, 0, 0.72)), 0.01, 0.008, 4)
                o.box(p("Cloth"), (0.06, 0, 0.67), (0.11, 0.01, 0.08), m)
    o.box(p("Cloth"), (0, 0, 0.09), (1.2, 0.12, 0.09))  # spina
    o.box(p("Stone"), (0, 0, 0.14), (1.24, 0.15, 0.02))
    for x, h in ((0, 0.5), (-0.34, 0.3), (0.34, 0.3)):
        o.box(p("Stone"), (x, 0, 0.18), (0.1, 0.1, 0.07))
        o.loft(p("Trim"), [[(x + sx * w, sy * w, z) for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1))] for z, w in ((0.21, 0.035), (0.21 + h, 0.022))] + [[(x, 0, 0.26 + h)]])
    for s in (-1, 1):
        for y in (-0.045, 0, 0.045):  # bornes
            o.rod(p("Trim"), (s * 0.66, y, 0.05), (s * 0.66, y, 0.27), 0.028, 0.006, 6)
        for i in range(3):  # compte-tours : les œufs
            o.ball(p("Cream"), (s * (0.14 + 0.05 * i), 0, 0.19), (0.018, 0.018, 0.026), segs=5, rings=4)
    for x, y, a, c in ((-0.36, -0.3, 0, "Cloth"), (0.12, -0.36, 4, "Water"), (0.62, -0.26, 24, "Leaf"), (-0.02, 0.3, 180, "Trim")):  # chars
        m = o.T((x, y, 0.05)) @ o.rot("Z", a) @ Matrix.Scale(1.15, 4)
        o.lathe(p(c), [(0.03, 0), (0.03, 0.035), (0.09, 0.045), (0.09, 0)], m, 7)
        for s in (-1, 1):
            o.disc(p("Dark"), m @ Vector((0, s * 0.05, 0.03)), m.to_3x3() @ Vector((0, 1, 0)), 0.03, 0.012, 8)
        o.box(p("Dark"), (0, 0, 0.12), (0.03, 0.03, 0.07), m)
        for yy in (-0.035, 0.035):
            o.box(p("Wood"), (0.13, yy, 0.055), (0.1, 0.03, 0.045), m)
            o.box(p("Wood"), (0.185, yy, 0.09), (0.03, 0.022, 0.06), m)
            o.box(p("Wood"), (0.16, yy, 0.018), (0.018, 0.022, 0.05), m)
            o.box(p("Wood"), (0.1, yy, 0.018), (0.018, 0.022, 0.05), m)
    o.box(p("Main"), (0, 0.8, 0.62), (0.42, 0.16, 0.3))  # loge de l'empereur
    gable(p, (0, 0.79, 0.77), 0.48, 0.22, 0.13, "Cloth", 4, 0, "Trim")
    o.box(p("Lit"), (0, 0.715, 0.62), (0.3, 0.01, 0.18))
    for x in (-0.18, 0.18):
        column(p, (x, 0.69, 0.47), 0.3, 0.02, 6)
    o.loft(p("Dark"), [ring_at(0.84, 0.0), ring_at(0.78, -0.12), ring_at(0.5, -0.26)])


def pantheon(p):  # le Panthéon : coupole à oculus, portique à huit colonnes
    c = Vector((0, 0.32, 0))
    o.box(p("Stone"), (0, -0.68, 0.03), (1.5, 0.9, 0.1))
    for i in range(3):
        o.box(p("Stone"), (0, -1.14 - 0.045 * (2 - i), 0.0 + 0.028 * i), (1.44, 0.05, 0.05))
    o.lathe(p("Stone"), [(-0.03, 0), (-0.03, 1.0), (0.08, 1.0), (0.08, 0)], o.T(c), 20)
    o.lathe(p("Main"), [(0.06, 0), (0.06, 0.92), (0.98, 0.92), (0.98, 0)], o.T(c), 20)
    for z in (0.38, 0.68, 0.98):
        revolve(p("Stone"), [(z - 0.025, 0.9), (z - 0.025, 0.955), (z + 0.025, 0.955), (z + 0.025, 0.9)], o.T(c), 20)
    for k in range(16):
        a = 168 + 204 * k / 15
        if abs(a - 270) > 42:
            for z in (0.12, 0.43):
                panel(p("Lit" if z > 0.4 else "Dark", True), arch(0.16, 0.2, 4), o.T(c) @ o.rot("Z", a + 90) @ o.T((0, -0.925, z)))
    rings = [(1.0, 0.95), (1.06, 0.95), (1.06, 0.87), (1.12, 0.87), (1.12, 0.79), (1.18, 0.79), (1.18, 0.71)] + [(1.18 + 0.4 * math.sin(math.radians(a)), 0.71 * math.cos(math.radians(a))) for a in (18, 36, 54, 74)]
    o.lathe(p("Trim"), [(1.0, 0)] + rings + [(1.5, 0.17), (1.5, 0)], o.T(c), 20)
    o.disc(p("Lit"), c + Vector((0, 0, 1.51)), (0, 0, 1), 0.165, 0.03, 16)
    for k in range(14):  # nervures
        a = 360 * k / 14
        o.tine(p("Dark"), *[c + polar(a, 0.715 * math.cos(math.radians(e)), 1.19 + 0.4 * math.sin(math.radians(e))) for e in (0, 25, 50, 70)], r0=0.018, r1=0.012, segs=3)
    o.box(p("Main"), (0, -0.52, 0.5), (1.2, 0.3, 0.86))  # avant-corps
    panel(p("Dark", True), arch(0.36, 0.64, 6), o.T((0, -0.675, 0.08)))
    panel(p("Lit", True), arch(0.26, 0.54, 6), o.T((0, -0.68, 0.08)))
    for i in range(8):
        column(p, (-0.62 + 1.24 * i / 7, -1.04, 0.08), 0.68, 0.045, 7)
    for x in (-0.62, -0.26, 0.26, 0.62):
        column(p, (x, -0.8, 0.08), 0.68, 0.045, 6)
    o.box(p("Main"), (0, -0.86, 0.82), (1.4, 0.48, 0.13))
    o.box(p("Cloth"), (0, -1.105, 0.82), (1.3, 0.02, 0.1))
    o.text(p("Trim"), "M · AGRIPPA · FECIT", (0, -1.122, 0.822), 0.105, 0.02, 0.004)
    gable(p, (0, -0.72, 0.89), 1.5, 0.82, 0.36, "Trim", 7, 0, "Main")
    leaves(p("Trim"), (0, -1.13, 1.02), 0.085, -240, 60, 9, 0.06)
    for s in (-1, 1):
        o.lathe(p("Trim"), [(0, 0), (0, 0.06), (0.03, 0.03), (0.2, 0.03), (0.27, 0.09), (0.29, 0)], o.T((s * 0.84, -1.0, -0.02)), 8)
        flame(p, (s * 0.84, -1.0, 0.27), 0.22, 0.075)
        cypress(p, (s * 0.92, -0.62, 0.0), 0.46)
    o.lathe(p("Dark"), [(-0.32, 0), (-0.28, 0.44), (-0.12, 0.86), (-0.03, 1.02), (-0.03, 0)], o.T((0, 0.02, 0)) @ Matrix.Diagonal((0.98, 1.2, 1, 1)), 18)


def port(p):  # port d'Ostie : bassin à six pans, navires, entrepôts et grue
    rng = random.Random(41)
    o.lathe(p("Stone"), [(-0.1, 0), (-0.1, 1.22), (0.08, 1.22), (0.08, 0.74), (0.0, 0.74), (0.0, 0)], o.rot("Z", 30), 6)
    o.lathe(p("Water"), [(0.0, 0), (0.0, 0.75), (0.03, 0.75), (0.035, 0)], o.rot("Z", 30), 6)
    o.lathe(p("Dark"), [(-0.5, 0), (-0.42, 0.44), (-0.2, 1.0), (-0.09, 1.18), (-0.09, 0)], o.rot("Z", 30), 6)
    o.box(p("Water"), (0, -0.92, 0.02), (0.44, 0.5, 0.13))  # la passe et sa cascade
    o.loft(p("Water"), [[(-w, y, z), (w, y, z), (w, y + 0.05, z), (-w, y + 0.05, z)] for y, z, w in ((-1.17, 0.085, 0.22), (-1.23, 0.0, 0.21), (-1.25, -0.3, 0.17), (-1.22, -0.62, 0.1))])
    for k, (deg, w, h, c) in enumerate(((30, 0.92, 0.42, "Main"), (90, 1.0, 0.5, "Cream"), (150, 0.92, 0.42, "Main"))):  # entrepôts
        m = o.rot("Z", deg - 90) @ o.T((0, 0.88, 0.08))
        o.box(p(c), (0, 0, h / 2), (w, 0.24, h), m)
        q = m @ Vector((0, 0, h))
        gable(p, q, 0.32, w + 0.06, 0.16, "Cloth", 9, deg - 90 + 90, c)
        for i in range(5):
            u = -w / 2 + w * (i + 0.5) / 5
            panel(p("Dark" if (i + k) % 2 else "Lit", True), arch(0.11, 0.22, 4), m @ o.T((u, -0.125, 0.0)))
            o.box(p("Lit"), (u, -0.122, 0.33), (0.06, 0.012, 0.06), m)
    for k, (x, y, a, c, s) in enumerate(((-0.3, 0.06, 20, "Cloth", 1.0), (0.32, 0.28, -34, "Trim", 0.86), (0.05, -0.62, 86, "Cream", 0.8))):  # navires
        m = o.T((x, y, 0.02)) @ o.rot("Z", a) @ Matrix.Scale(s, 4)
        o.loft(p("Wood"), [[(u, -w, 0.12 + e), (u, w, 0.12 + e), (u, w * 0.55, 0), (u, -w * 0.55, 0)] for u, w, e in ((-0.36, 0.02, 0.12), (-0.26, 0.09, 0.03), (0, 0.11, 0.0), (0.24, 0.09, 0.02), (0.38, 0.015, 0.1))], m)
        o.tine(p("Trim"), m @ Vector((-0.34, 0, 0.2)), m @ Vector((-0.42, 0, 0.32)), m @ Vector((-0.36, 0, 0.38)), r0=0.025, r1=0.012, segs=5)
        o.rod(p("Wood"), m @ Vector((0.02, 0, 0.1)), m @ Vector((0.02, 0, 0.74)), 0.014, 0.01, 5)
        y0 = o.T((0.02, 0, 0)) @ o.rot("Z", 62)
        o.rod(p("Wood"), m @ y0 @ Vector((-0.24, 0, 0.68)), m @ y0 @ Vector((0.24, 0, 0.68)), 0.011, 0.011, 4)
        o.loft(p(c), [[y0 @ Vector((u * e, -0.02 - b, z)) for u in (-0.21, 0.21)] + [y0 @ Vector((u * e, -b, z)) for u in (0.21, -0.21)] for z, b, e in ((0.67, 0, 1), (0.5, 0.05, 1.04), (0.3, 0.02, 1.08))], m)
        for i in range(5):
            for e in (-1, 1):
                o.rod(p("Dark"), m @ Vector((-0.18 + 0.09 * i, e * 0.09, 0.09)), m @ Vector((-0.21 + 0.09 * i, e * 0.2, 0.0)), 0.006, 0.01, 3)
    for s in (-1, 1):  # deux petites tours à feu à l'entrée
        q = Vector((s * 0.38, -0.9, 0.08))
        o.lathe(p("Main"), [(0, 0), (0, 0.13), (0.46, 0.1), (0.46, 0.14), (0.52, 0.14), (0.52, 0)], o.T(q), 10)
        windows(p, (0,), 0.2, -0.122, 0.05, 0.12, "Lit", o.T(q))
        flame(p, q + Vector((0, 0, 0.52)), 0.17, 0.06)
    for x, y in ((-0.78, -0.42), (-0.9, -0.2), (0.86, -0.34), (0.74, -0.52)):  # marchandises
        for i in range(3):
            q = Vector((x + rng.uniform(-0.09, 0.09), y + rng.uniform(-0.08, 0.08), 0.08))
            if i:
                o.lathe(p("Cloth"), [(0, 0), (0, 0.02), (0.06, 0.045), (0.11, 0.02), (0.13, 0.03), (0.13, 0)], o.T(q), 6)
            else:
                o.box(p("Wood"), q + Vector((0, 0, 0.05)), (0.12, 0.12, 0.1), o.I, o.rot("Z", rng.uniform(0, 80)))
    q = Vector((-0.66, -0.2, 0.08))  # grue du quai
    beam(p("Wood"), q, q + Vector((0, 0, 0.46)), 0.05)
    beam(p("Wood"), q + Vector((-0.12, -0.02, 0.36)), q + Vector((0.3, 0.05, 0.56)), 0.035)
    o.rod(p("Cream"), q + Vector((0.28, 0.05, 0.55)), q + Vector((0.28, 0.05, 0.3)), 0.007, 0.007, 3)
    o.box(p("Wood"), q + Vector((0.28, 0.05, 0.25)), (0.1, 0.1, 0.09))


def palais(p):  # palais impérial sur le Palatin : terrasses, colonnades, coupoles d'or, pourpre
    rng = random.Random(51)
    motte(p, 1.22, 1.0, 0.62, "Leaf", "Dark", 9, 20, 0.08)
    def aile(x, y, z, w, d, h, bays, roof="Cloth", turn=0):
        m = o.T((x, y, z)) @ o.rot("Z", turn)
        o.box(p("Main"), (0, 0, h / 2), (w, d, h), m)
        for i in range(bays):
            panel(p("Lit" if i % 2 == 0 else "Dark", True), arch(w / bays * 0.5, h * 0.62, 4), m @ o.T((-w / 2 + w * (i + 0.5) / bays, -d / 2 - 0.006, h * 0.08)))
        for i in range(bays + 1):
            o.box(p("Stone"), (-w / 2 + w * i / bays, -d / 2 - 0.012, h * 0.46), (0.03, 0.03, h * 0.92), m)
        o.box(p("Trim"), (0, 0, h), (w + 0.06, d + 0.06, 0.035), m)
        if roof:
            o.loft(p(roof), [[m @ Vector((sx * (w / 2 + 0.03 - e), sy * (d / 2 + 0.03 - e), h + 0.018 + e * 0.62)) for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1))] for e in (0, min(w, d) * 0.42)])

    o.box(p("Stone"), (0, 0.1, 0.13), (2.0, 1.3, 0.26))  # terrasse basse, arcades
    for i in range(11):
        if abs(i - 5) > 1:
            panel(p("Dark", True), arch(0.12, 0.19, 4), o.T((-0.9 + 0.18 * i, -0.556, 0.01)))
    for i in range(8):  # grand escalier
        o.box(p("Cream"), (0, -0.84 + 0.04 * i, 0.016 + 0.032 * i), (0.44, 0.045, 0.034))
    o.box(p("Cloth"), (0, -0.72, 0.15), (0.13, 0.34, 0.01), o.I, o.rot("X", 38.6))
    for i in range(9):  # balustrade
        x = -0.94 + 0.235 * i
        if abs(x) > 0.24:
            o.lathe(p("Trim"), [(0.26, 0), (0.26, 0.03), (0.32, 0.018), (0.36, 0.045), (0.4, 0)], o.T((x, -0.5, 0)), 6)
    aile(-0.68, 0.12, 0.26, 0.56, 0.5, 0.36, 4)
    aile(0.68, 0.12, 0.26, 0.56, 0.5, 0.36, 4)
    aile(0, 0.38, 0.26, 0.86, 0.5, 0.52, 5, "")
    aile(-0.7, 0.55, 0.26, 0.46, 0.34, 0.62, 3)
    aile(0.7, 0.55, 0.26, 0.46, 0.34, 0.62, 3)
    for i in range(6):  # portique d'honneur
        column(p, (-0.35 + 0.14 * i, -0.06, 0.26), 0.46, 0.03, 7)
    o.box(p("Main"), (0, 0.02, 0.76), (0.84, 0.26, 0.08))
    gable(p, (0, 0.02, 0.8), 0.9, 0.3, 0.2, "Trim", 5, 0, "Main")
    o.disc(p("Cloth"), (0, -0.135, 0.88), (0, 1, 0), 0.055, 0.03, 10)
    o.box(p("Stone"), (0, 0.42, 0.86), (0.8, 0.44, 0.14))  # étage de la coupole
    o.lathe(p("Main"), [(0.9, 0), (0.9, 0.25), (1.16, 0.25), (1.16, 0)], o.T((0, 0.42, 0)), 14)
    for k in range(7):
        panel(p("Lit", True), arch(0.06, 0.15, 3), o.T((0, 0.42, 0.96)) @ o.rot("Z", -75 + 25 * k) @ o.T((0, -0.253, 0)))
    dome(p, "Trim", (0, 0.42, 1.16), 0.28, 0.3, 14)
    for s in (-1, 1):
        o.lathe(p("Main"), [(0.9, 0), (0.9, 0.11), (1.06, 0.11), (1.06, 0)], o.T((s * 0.7, 0.55, 0.06)), 10)
        dome(p, "Trim", (s * 0.7, 0.55, 1.11), 0.13, 0.14, 10)
        o.cloth(p("Cloth"), 0.16, 0.38, 0.014, o.T((s * 0.52, -0.155, 0.62)), 1.5, 0.014, 6, 0.06)
        o.cloth(p("Cloth"), 0.16, 0.38, 0.014, o.T((s * 0.86, -0.155, 0.62)), 1.5, 0.014, 6, 0.06)
        o.box(p("Water"), (s * 0.62, -0.32, 0.268), (0.42, 0.14, 0.02))
        o.box(p("Cream"), (s * 0.62, -0.32, 0.262), (0.48, 0.2, 0.02))
        for x, y, h in ((0.98, -0.62, 0.36), (0.8, -0.7, 0.3), (1.08, -0.2, 0.34), (0.42, -0.7, 0.24)):
            cypress(p, (s * x, y, 0), h)
    pin(p, (-1.06, 0.46, 0), 0.4)
    pin(p, (1.04, 0.5, 0), 0.36)
    for i in range(6):
        o.ball(p("Leaf"), (rng.uniform(-0.9, 0.9), -0.66 - rng.uniform(0, 0.1), 0.02), 0.045, segs=5, rings=4)


def forum(p):  # forum romain : basilique, temple rond, colonnes d'honneur, marché
    rng = random.Random(61)
    o.box(p("Cream"), (0, 0, -0.03), (2.3, 1.9, 0.06))
    for i in range(1, 8):  # dalles
        o.box(p("Stone"), (-1.15 + 0.2875 * i, 0, 0.001), (0.014, 1.88, 0.006))
        if i < 7:
            o.box(p("Stone"), (0, -0.95 + 0.27 * i, 0.001), (2.28, 0.014, 0.006))
    for i in range(6):  # le vieux sol dessous : blocs et amphores
        for j in range(5):
            h = rng.uniform(0.12, 0.34) * (1.25 - 0.11 * (abs(i - 2.5) + abs(j - 2)))
            o.box(p("Dark"), (-0.94 + 0.375 * i, -0.76 + 0.38 * j, -0.06 - h / 2), (0.36, 0.365, h))
    x, y = -0.62, 0.52  # basilique
    o.box(p("Stone"), (x, y, 0.04), (0.98, 0.74, 0.08))
    o.box(p("Main"), (x, y + 0.03, 0.34), (0.86, 0.58, 0.54))
    for i in range(6):
        u = x - 0.36 + 0.144 * i
        panel(p("Lit", True), arch(0.085, 0.34, 4), o.T((u, y - 0.267, 0.08)))
        o.box(p("Stone"), (u - 0.072, y - 0.27, 0.33), (0.026, 0.03, 0.5))
    o.box(p("Stone"), (x, y + 0.03, 0.62), (0.92, 0.64, 0.05))
    o.box(p("Main"), (x, y + 0.03, 0.75), (0.8, 0.32, 0.22))
    for i in range(6):
        o.box(p("Lit"), (x - 0.33 + 0.132 * i, y - 0.135, 0.75), (0.06, 0.012, 0.11))
    gable(p, (x, y + 0.03, 0.86), 0.4, 0.88, 0.17, "Cloth", 9, 90)
    c = Vector((0.12, 0.6, 0))  # temple rond de Vesta
    o.lathe(p("Stone"), [(0, 0), (0, 0.34), (0.05, 0.34), (0.05, 0.3), (0.1, 0.3), (0.1, 0)], o.T(c), 16)
    o.lathe(p("Main"), [(0.1, 0), (0.1, 0.17), (0.56, 0.17), (0.56, 0)], o.T(c), 12)
    panel(p("Lit", True), arch(0.12, 0.3, 4), o.T(c + Vector((0, -0.176, 0.1))))
    for k in range(10):
        column(p, c + polar(36 * k + 18, 0.255, 0.1), 0.44, 0.024, 5, o.I, False)
    o.lathe(p("Stone"), [(0.54, 0), (0.54, 0.3), (0.6, 0.31), (0.6, 0)], o.T(c), 16)
    o.lathe(p("Trim"), [(0.6, 0), (0.6, 0.32), (0.74, 0.14), (0.79, 0.05), (0.79, 0)], o.T(c), 14)
    flame(p, c + Vector((0, 0, 0.79)), 0.16, 0.05)
    x, y = 0.76, 0.5  # temple à escalier
    o.box(p("Stone"), (x, y + 0.06, 0.12), (0.6, 0.7, 0.24))
    for i in range(6):
        o.box(p("Stone"), (x, y - 0.46 + 0.034 * i, 0.02 + 0.036 * i), (0.42, 0.036, 0.04))
    o.box(p("Main"), (x, y + 0.14, 0.45), (0.44, 0.46, 0.44))
    panel(p("Lit", True), arch(0.14, 0.32, 4), o.T((x, y - 0.096, 0.24)))
    for i in range(4):
        column(p, (x - 0.225 + 0.15 * i, y - 0.23, 0.24), 0.42, 0.03, 7)
    o.box(p("Stone"), (x, y + 0.05, 0.69), (0.58, 0.66, 0.06))
    gable(p, (x, y + 0.05, 0.72), 0.62, 0.68, 0.2, "Cloth", 7)
    for i, (x, y, h) in enumerate(((-0.3, -0.06, 0.62), (0.02, 0.02, 0.74), (0.34, -0.06, 0.62))):  # colonnes d'honneur
        o.box(p("Stone"), (x, y, 0.05), (0.15, 0.15, 0.1))
        o.lathe(p("Main"), [(0.1, 0), (0.1, 0.045), (h, 0.036), (h, 0)], o.T((x, y, 0)), 8)
        o.box(p("Stone"), (x, y, h + 0.015), (0.12, 0.12, 0.04))
        m = o.T((x, y, h + 0.035)) @ Matrix.Scale(0.13, 4)
        o.lathe(p("Trim"), [(0, 0), (0, 0.32), (0.9, 0.2), (1.35, 0.27), (1.5, 0.1), (1.5, 0)], m, 7)
        o.ball(p("Trim"), (0, 0, 1.68), 0.17, m, segs=6, rings=4)
        o.tine(p("Trim"), m @ Vector((-0.2, 0, 1.38)), m @ Vector((-0.5, -0.1, 2.0)), r0=0.012, r1=0.008, segs=4)
    for i, (x, y, a) in enumerate(((-0.86, -0.42, 8), (-0.5, -0.56, -6), (-0.84, -0.78, 0), (0.52, -0.5, 6), (0.86, -0.36, -8), (0.84, -0.74, 4))):  # étals
        m = o.T((x, y, 0)) @ o.rot("Z", a)
        o.box(p("Wood"), (0, 0, 0.07), (0.24, 0.14, 0.13), m)
        for sx in (-1, 1):
            for sy in (-1, 1):
                o.box(p("Wood"), (sx * 0.12, sy * 0.09, 0.13), (0.015, 0.015, 0.26 if sy < 0 else 0.34), m)
        for j in range(4):
            o.box(p("Cloth" if (i + j) % 2 else "Trim" if i % 2 else "Cream"), (-0.105 + 0.07 * j, -0.01, 0.31), (0.07, 0.26, 0.014), m, o.rot("X", 17))
        for j in range(4):
            o.ball(p(("Leaf", "Lit", "Cloth", "Trim")[(i + j) % 4]), m @ Vector((-0.08 + 0.055 * j, -0.03, 0.15)), 0.03, segs=4, rings=3)
    c = Vector((0.12, -0.52, 0))  # fontaine au centre
    o.lathe(p("Stone"), [(0, 0), (0, 0.17), (0.09, 0.18), (0.09, 0.14), (0.06, 0.14), (0.06, 0)], o.T(c), 12)
    o.disc(p("Water"), c + Vector((0, 0, 0.065)), (0, 0, 1), 0.145, 0.02, 12)
    o.lathe(p("Trim"), [(0.05, 0), (0.05, 0.025), (0.2, 0.02), (0.23, 0.07), (0.25, 0)], o.T(c), 7)
    for x, y, h in ((-1.05, 0.02, 0.36), (1.05, 0.02, 0.34), (-1.06, -0.86, 0.3), (1.06, -0.12, 0.3)):
        cypress(p, (x, y, 0), h)


def jardins(p):  # jardins suspendus : quatre terrasses d'arcades, verdure et cascades
    rng = random.Random(71)
    z = 0.0
    tiers = [(1.12, 0.92, 0.42), (0.88, 0.7, 0.4), (0.64, 0.48, 0.38), (0.38, 0.28, 0.36)]
    o.box(p("Stone"), (0, 0, -0.05), (2.4, 2.0, 0.1))
    o.box(p("Dark"), (0, 0, -0.14), (2.2, 1.8, 0.1))
    for li, (w, d, h) in enumerate(tiers):
        o.box(p("Main"), (0, 0, z + h / 2), (2 * w, 2 * d, h))
        count = (8, 6, 5, 3)[li]
        for i in range(count):
            u = -w + 2 * w * (i + 0.5) / count
            if abs(u) < 0.16 and li < 3:
                continue
            panel(p("Lit" if (i + li) % 2 else "Dark", True), arch(w / count * 1.05, h * 0.66, 5), o.T((u, -d - 0.006, z + 0.02)))
        side = max(2, count - 2)
        for i in range(side):
            v = -d + 2 * d * (i + 0.5) / side
            for s in (-1, 1):
                panel(p("Dark", True), arch(d / side * 1.05, h * 0.62, 4), o.T((s * (w + 0.006), v, z + 0.02)) @ o.rot("Z", 90 * s))
        o.box(p("Trim"), (0, 0, z + h + 0.012), (2 * w + 0.08, 2 * d + 0.08, 0.045))
        z += h
        nw = tiers[li + 1][0] if li < 3 else 0.0
        o.box(p("Leaf"), (0, 0, z + 0.04), (2 * w - 0.04, 2 * d - 0.04, 0.03))
        for i in range(int(10 * w) + 2):  # verdure qui déborde
            u = -w + 0.05 + (2 * w - 0.1) * i / (int(10 * w) + 1)
            if abs(u) < 0.17:
                continue
            k = rng.uniform(0.7, 1.25)
            o.ball(p("Leaf" if i % 2 else "Tree"), (u, -d + 0.0, z + 0.07), (0.12 * k, 0.1, 0.09 * k), segs=6, rings=3)
            if i % 2 == 0:
                o.rod(p("Tree" if i % 4 else "Leaf"), (u, -d - 0.05, z + 0.04), (u + 0.02, -d - 0.045, z - 0.16 * k), 0.05, 0.008, 5)
            if i % 3 == 0:
                o.ball(p("Cloth"), (u + 0.03, -d - 0.07, z + 0.1), 0.035, segs=5, rings=4)
        for i in range(int(6 * d)):
            for s in (-1, 1):
                o.ball(p("Tree" if i % 2 else "Leaf"), (s * w, -d + 0.14 + (2 * d - 0.2) * i / max(1, int(6 * d) - 1), z + 0.07), (0.09, 0.11, 0.09), segs=6, rings=3)
        if li < 3:
            for s in (-1, 1):
                q = (s * (w + nw) / 2, -d * 0.55, z + 0.03)
                if li % 2:
                    cypress(p, q, 0.34)
                else:
                    pin(p, q, 0.34)
                cypress(p, (s * (w + nw) / 2, d * 0.4, z + 0.03), 0.3)
    zs = [0]
    for _, _, h in tiers:
        zs.append(zs[-1] + h)
    for li in range(4):  # cascades, d'un bassin à l'autre
        w, d, h = tiers[li]
        o.loft(p("Water"), [[(-e, y, q), (e, y, q), (e, y + 0.04, q), (-e, y + 0.04, q)] for e, y, q in ((0.09, -d + 0.02, zs[li + 1] + 0.07), (0.1, -d - 0.09, zs[li + 1] + 0.03), (0.12, -d - 0.12, zs[li] + 0.05))])
        for e in (-0.08, 0, 0.08):
            o.ball(p("Cream"), (e, -d - 0.13, zs[li] + 0.06), 0.055, segs=6, rings=4)
        o.box(p("Water"), (0, -d - (0.12 if li == 0 else 0.09), zs[li] + (0.005 if li == 0 else 0.055)), (0.3, 0.2, 0.03))
    for i in range(6):  # kiosque du sommet
        a = 60 * i
        o.rod(p("Main"), polar(a, 0.2, z + 0.04), polar(a, 0.2, z + 0.34), 0.024, 0.02, 6)
    o.lathe(p("Trim"), [(z + 0.33, 0), (z + 0.33, 0.27), (z + 0.38, 0.27), (z + 0.38, 0)], segs=12)
    dome(p, "Cloth", (0, 0, z + 0.38), 0.24, 0.24, 12)
    o.lathe(p("Trim"), [(z + 0.05, 0), (z + 0.05, 0.05), (z + 0.14, 0.02), (z + 0.17, 0.08), (z + 0.18, 0)], segs=8)
    flame(p, (0, 0, z + 0.18), 0.12, 0.05)


def olympe(p):  # le mont Olympe : le temple des dieux au-dessus des nuages
    rng = random.Random(81)
    segs = 18
    wob = [[1 + rng.uniform(-0.13, 0.13) for _ in range(segs)] for _ in range(8)]

    def ring(j, r, z, k=1.0):
        return [(r * wob[j][i] * math.cos(2 * math.pi * i / segs), r * wob[j][i] * k * math.sin(2 * math.pi * i / segs), z + (rng.uniform(-0.03, 0.03) if 0 < j < 5 else 0)) for i in range(segs)]

    low = [ring(0, 1.0, -0.1), ring(1, 0.92, 0.12), ring(2, 0.74, 0.42), ring(3, 0.6, 0.74), ring(4, 0.5, 1.02)]
    bm = p("Main", True)  # facettes de roche
    vs = [[bm.verts.new(q) for q in r] for r in low]
    for a, b in zip(vs, vs[1:]):
        for k in range(segs):
            k2 = (k + 1) % segs
            bm.faces.new((a[k], a[k2], b[k]))
            bm.faces.new((a[k2], b[k2], b[k]))
    under = [ring(0, 1.0, -0.1), ring(5, 0.72, -0.34), ring(6, 0.36, -0.56)]
    o.loft(p("Dark"), under + [[(0, 0, -0.7)]])
    snow = [[(q[0] * 1.015, q[1] * 1.015, q[2]) for q in low[4]], [(x * 1.03, y * 1.03, z - (0.05 if i % 2 else 0.2)) for i, (x, y, z) in enumerate(low[4])]]
    o.loft(p("Cream"), [[(0, 0, 1.06)], [(q[0] * 0.98, q[1] * 0.98, 1.05) for q in low[4]], snow[1]], caps=False)
    o.lathe(p("Cream"), [(0.98, 0), (0.98, 0.44), (1.075, 0.44), (1.075, 0)], segs=16)
    for i in range(3):  # temple des dieux
        o.box(p("Stone"), (0, 0, 1.09 + 0.035 * i), (0.78 - 0.05 * i, 0.62 - 0.05 * i, 0.036))
    z = 1.18
    o.box(p("Stone"), (0, 0.02, z + 0.19), (0.42, 0.34, 0.38))
    panel(p("Lit", True), arch(0.15, 0.32, 5), o.T((0, -0.156, z)))
    for i in range(5):
        for y in (-0.225, 0.225):
            o.rod(p("Trim"), (-0.29 + 0.145 * i, y, z), (-0.29 + 0.145 * i, y, z + 0.38), 0.03, 0.025, 7)
    for y in (-0.075, 0.075):
        for s in (-1, 1):
            o.rod(p("Trim"), (s * 0.29, y, z), (s * 0.29, y, z + 0.38), 0.03, 0.025, 7)
    o.box(p("Stone"), (0, 0, z + 0.41), (0.72, 0.56, 0.06))
    gable(p, (0, 0, z + 0.44), 0.78, 0.6, 0.23, "Trim", 7, 0, "Stone")
    for k in range(13):  # soleil derrière le temple
        a = math.radians(-6 + 16 * k)
        d = Vector((math.cos(a), 0, math.sin(a)))
        c = Vector((0, 0.3, z + 0.34))
        o.rod(p("Lit"), c + d * 0.5, c + d * (0.92 if k % 2 else 0.74), 0.034, 0.004, 4)
    o.band(p("Trim"), 0.48, 0.48, 0.045, o.T((0, 0.3, z + 0.34)) @ o.rot("X", 90), 22, 5, 0.5)

    def cloud(x, y, zc, k):
        for dx, dy, dz, r in ((0, 0, 0, 0.16), (0.16, 0.02, -0.02, 0.12), (-0.16, 0.02, -0.02, 0.125), (0.05, -0.04, 0.08, 0.115)):
            o.ball(p("Cloth"), (x + dx * k, y + dy * k, zc + dz * k), (r * k * 1.2, r * k * 0.85, r * k * 0.75), segs=7, rings=4)

    for a, r, zc, k in ((250, 0.82, 0.42, 1.25), (300, 0.86, 0.62, 1.15), (200, 0.86, 0.66, 1.2), (345, 0.84, 0.36, 1.2), (150, 0.86, 0.4, 1.1), (60, 0.82, 0.55, 1.2), (272, 0.98, 0.02, 1.1), (218, 1.02, 0.0, 1.05), (322, 1.0, 0.02, 1.05)):
        q = polar(a, r, zc)
        cloud(q.x, q.y, q.z, k)
    for i in range(17):  # escalier d'or qui serpente
        t = i / 16
        a = 236 + 64 * math.sin(t * 5.6) * (1 - 0.3 * t) * 0.5 + 34 * t
        r = o.lerp([(0.12, 0.96), (0.42, 0.79), (0.74, 0.65), (1.06, 0.5)], 0.14 + 0.92 * t)
        o.box(p("Trim"), polar(a, r, 0.14 + 0.92 * t), (0.13, 0.17, 0.035), o.I, o.rot("Z", a))
    for s, x, zc in ((-1, -0.86, 1.02), (1, 0.88, 0.98)):  # foudre de Jupiter
        pts = [(0, 0.34), (0.13, 0.34), (0.06, 0.12), (0.16, 0.12), (-0.06, -0.3), (0.0, 0.0), (-0.1, 0.0)]
        o.slab(p("Lit"), [(s * u, v) for u, v in pts], 0.05, o.T((x, -0.1, zc)))
        cloud(x, -0.08, zc + 0.36, 0.9)
    for a, r, zc in ((262, 0.6, 0.74), (205, 0.78, 0.36), (318, 0.78, 0.34)):
        q = polar(a, r, zc - 0.02)
        cypress(p, q, 0.22)
