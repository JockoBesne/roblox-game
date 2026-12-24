# Matériel d'exercice de l'arène libre Gladiateur (#224) : les tractions lestées, 60 paliers (T0 à T59). Le personnage, de
#   dos, se hisse à une barre et soulève une charge pendue à sa ceinture par des chaînes. Douze formes (GEARS) : amphore,
#   casque, coffre, catapulte, char, tour de siège, galère, cheval de Troie, temple, arc de triomphe, Colisée, et Rome entière
#   au palier 60. Couleurs et nom à chaque palier (LOOKS), saut de taille à chaque forme (size() : de 1,7 stud à 62).
# Génère blender/entrainement_Gladiator.fbx : chaque charge par couleur, Gladiator_Gear<nn><Couleur> (à l'échelle du dessin,
# environ 2 de large), ses chaînes, Gladiator_Gear<nn>Chain, et ce qui tient au joueur, en studs, pieds à z = 0 :
# Gladiator_BeltChain (ceinture), _BarChain (barre), _SkyChain (dix studs de chaîne, à répéter vers le haut), _PostsMain (portique).
# Relancer : blender -b -P blender/entrainement_gladiator.py       (aperçu : -- --preview dossier vue, voir preview())
# Repère : z vers le haut, face visible vers -Y : la caméra du jeu, donc le dos du joueur. place() donne l'échelle et la
# hauteur des pieds : bras tendus, la charge touche tout juste le sol.
import math
import os
import random
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import entrainement_neon as n  # noqa: E402
import objets as o  # noqa: E402
import relief  # noqa: E402

MAX_TRIS = 4000  # une seule charge à l'écran, comme les pierres de Forest
FIRST, LAST = 1.7, 62.0  # plus grande dimension, en studs : première et dernière forme (sol de l'arène : 122 de large)
GROW = 0.06  # dans une même forme, à peine plus gros ; le vrai saut est à la forme suivante (+ 39 %)
n.FINISH.update({"Main": (0, 0.7, False), "Trim": (1, 0.35, False), "Dark": (0, 0.8, False), "Cloth": (0, 0.7, False),
                 "Lit": (0, 0.5, True), "Leaf": (0, 0.8, False), "Water": (0, 0.3, False)})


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


# Premier palier, dessin, tour vers la caméra, points d'accroche des chaînes, hauteur de l'anneau où elles se rejoignent.
GEARS = [
    (0, amphore, 0, [(-0.33, 0, 1.0), (0.33, 0, 1.0)], 1.62),
    (10, casque, 52, [(-0.7, 0, -0.07), (0.7, 0, -0.07)], 1.75),
    (20, coffre, 20, [(-0.88, 0, 0.54), (0.88, 0, 0.54)], 2.1),
    (24, catapulte, 26, [(-0.94, -0.34, 0.38), (-0.94, 0.34, 0.38), (0.3, -0.42, 1.24), (0.3, 0.42, 1.24)], 2.15),
    (28, char, 24, [(0.5, 0, 1.3), (-0.33, -0.4, 0.95), (-0.33, 0.4, 0.95)], 2.35),
    (32, tour, -34, corners(0.47, 0.44, 1.72), 2.75),
    (36, galere, 26, [(-0.9, 0, 0.45), (0.92, 0, 0.45)], 2.25),
    (40, cheval, -24, [(-0.42, -0.34, 1.16), (-0.42, 0.34, 1.16), (0.3, -0.34, 1.16), (0.3, 0.34, 1.16)], 2.6),
    (44, temple, 28, corners(0.76, 1.0, 0.98), 2.35),
    (49, triomphe, 22, corners(0.95, 0.27, 1.44), 2.6),
    (54, colisee, 0, round_hooks((45, 135, 225, 315), 0.84, 0.71, 0.34), 1.9),
    (59, rome, 0, round_hooks((35, 145, 215, 325), 0.9, 0.8, 0.03), 1.25),
]

# Nom, puis Main, Trim, Dark, Cloth, Lit : matière principale, ferrures ou dorures, bois ou ombre, étoffe ou décor peint, lumière.
PARTS = ("Main", "Trim", "Dark", "Cloth", "Lit")
G = "E2AE3C"  # or
LOOKS = [
    ("TERRE CUITE", "C2623A", "8C3F24", "2A1C18", "E8B883", ""), ("HUILE D'OLIVE", "8A9440", "5A6328", "2B2E16", "DDD79A", ""),
    ("VIN", "7A1F33", "4E1220", "210A10", "D9A0A0", ""), ("MIEL", "E09A2B", "A8641A", "4A2A0E", "FBE3A0", ""),
    ("CÉRAMIQUE NOIRE", "2B2523", "4A3A34", "C2623A", "15110F", ""), ("ALBÂTRE", "EFE6D6", "CDBBA0", "8A7A66", "FFFFFF", ""),
    ("LAPIS-LAZULI", "2448A0", G, "10204E", "4F7BDA", ""), ("VERRE SOUFFLÉ", "3FB8A8", "BFEDE2", "1B6B66", "9FE5D6", ""),
    ("ARGENT", "C3CAD4", "EEF2F8", "5A6472", "98A3B3", ""), ("AMPHORE D'OR", "EDB93A", "FFE08A", "7A4A12", "FFF0B8", ""),

    ("CUIR", "8A5630", "5C3A22", "20150E", "3E2C22", ""), ("FER", "7C8087", "A5ABB5", "17181B", "4A4E57", ""),
    ("BRONZE", "B98A45", "F0CB6A", "1D1714", "B3231F", ""), ("ACIER", "A9B2C0", "DDE4EE", "15181E", "2C5FB8", ""),
    ("MURMILLO", "8E959F", G, "17181B", "D9661F", ""), ("THRACE", "9A7A3C", "E9C765", "15180F", "2F8F45", ""),
    ("SECUTOR", "3A3F4A", "B9C0CC", "0E0F12", "E9E4D8", ""), ("PRÉTORIEN", "C3CAD4", G, "1A1426", "5B2A8E", ""),
    ("CHAMPION", "F0EDE4", G, "2A1A16", "C4201F", ""), ("CASQUE D'OR", "EDB93A", "FFE9A0", "3A2208", "FFFFFF", ""),

    ("SOLDE DU LÉGIONNAIRE", "7A4E2C", "C98B4A", "3A2415", "A3201C", "E5533A"), ("BUTIN DE GUERRE", "5E2A22", G, "2A1411", "2C5FB8", "46C7F0"),
    ("TRÉSOR DE CARTHAGE", "1F4A52", "F0C24A", "0E262B", "C98B1F", "FF5A6E"), ("COFFRE DE CÉSAR", "4A1F6E", "FFD35A", "220C36", "C4201F", "7CFFB2"),

    ("ONAGRE", "8A5C34", "7E838C", "4B4642", "C9A878", "FF9A2E"), ("FEU GRÉGEOIS", "4E5A3C", "9AA38C", "2B3126", "C9C08A", "6BFF5A"),
    ("CATAPULTE DE FER", "4A4F5A", "B9C0CC", "26282E", "8E1F1A", "FF6A2E"), ("COLÈRE DE MARS", "7A1712", G, "1E1210", "2A2020", "FFD24A"),

    ("FACTION ROUGE", "A3201C", G, "5B3A22", "3B1D5E", ""), ("FACTION BLEUE", "1F4FA8", "D9DEE8", "3E3A46", "F0C24A", ""),
    ("FACTION VERTE", "2C7A3A", "F0CB6A", "4A3520", "F2ECDC", ""), ("CHAR DU TRIOMPHE", "F2ECDC", "FFCE4A", "8E1F1A", "7A1FA0", ""),

    ("TOUR DE BOIS", "A87443", "8A8F98", "5E3E24", "B58E5E", "FFB347"), ("TOUR DE LA LÉGION", "8E1F1A", G, "3E261A", "E8DCC0", "FFC45A"),
    ("TOUR DE FER", "656C78", "C3CAD4", "2F333B", "2C5FB8", "7FD8FF"), ("CONQUÉRANTE", "2A2430", "F0C24A", "15121A", "7A1FA0", "FF7A3A"),

    ("GALÈRE MARCHANDE", "9A6A3E", "C98B4A", "5A3B24", "E8DCC0", ""), ("GALÈRE PIRATE", "4A3A34", "9BA3AF", "241B18", "26222A", ""),
    ("GALÈRE AMIRALE", "8A5A33", G, "4A2F1D", "B3231F", ""), ("GALÈRE DE CLÉOPÂTRE", "D9A53A", "FFE9A0", "2A6E78", "6A2A9E", ""),

    ("CHEVAL DE TROIE", "A9753F", "C9A24A", "553720", "A3201C", "FFB347"), ("CHEVAL D'ÉBÈNE", "2E2628", "C3CAD4", "141012", "2C5FB8", "7FD8FF"),
    ("CHEVAL DE MARBRE", "EDE6D8", G, "8A7A66", "2F8F6A", "FFC45A"), ("CHEVAL D'OR", "EDB93A", "FFF0B8", "7A4A12", "C4201F", "FFFFFF"),

    ("TEMPLE DE MARS", "E6D3B4", G, "8A6A4C", "A3201C", "FF8A2E"), ("TEMPLE DE NEPTUNE", "DCE6EA", "B9D9E0", "5A7480", "1F6FA8", "5AE0FF"),
    ("TEMPLE DE DIANE", "E9E8D4", "D9DEE8", "5E6B48", "3F7A4A", "C8FFD0"), ("TEMPLE DE PLUTON", "3A3440", "B08A3A", "1A161E", "5B1A2E", "B45AFF"),
    ("TEMPLE DE JUPITER", "F6F1E6", "FFCE4A", "B59A72", "E2AE3C", "FFF3B0"),

    ("ARC DE PIERRE", "D9C39A", "B98A45", "7A6248", "8E1F1A", "FFB347"), ("ARC ROSE", "E3B7A4", G, "8A6258", "6E2A4A", "FFC45A"),
    ("ARC DE GRANIT", "7C828E", "D9DEE8", "474B55", "1F4FA8", "7FD8FF"), ("ARC DE MARBRE", "F0EADC", G, "9A8568", "5B2A8E", "FFB347"),
    ("ARC DES VAINQUEURS", "2B2733", "FFCE4A", "4A4252", "C4201F", "FF8A2E"),

    ("COLISÉE", "DCC6A0", G, "5E4532", "B3231F", "FFB347"), ("COLISÉE AU COUCHANT", "E8956A", "FFD07A", "6E2E3A", "7A1F4A", "FFE07A"),
    ("COLISÉE DE NUIT", "5A6A9A", "C9D6F5", "1E2440", "2F3F86", "FFC45A"), ("COLISÉE EN FLAMMES", "6A4A42", "FF9A3A", "2A1614", "D93A1A", "FF6A1E"),
    ("COLISÉE D'OR", "F0C04A", "FFF0B8", "8A5A1A", "C4201F", "FFFBE0"),

    ("ROME ÉTERNELLE", "E9E0CC", G, "8C6B4C", "B5472F", "FFB347"),
]
EXTRA = {"Leaf": "8FA04E", "Tree": "3F6B3A", "Water": "4FB4D8"}  # Rome seulement
# Barre, ceinture et chaînes : fer brut, bronze, acier, or, or blanc.
METAL = [(0, "8C8478"), (10, "B98A45"), (20, "A9B2C0"), (36, "E2AE3C"), (59, "FFE08A")]
LINKS = 10  # maillons du plus long brin
n.FINISH["Chain"] = (1, 0.35, False)
body = n.body


def shape(tier: int) -> int:
    return sum(g[0] <= tier for g in GEARS) - 1


def size(tier: int) -> float:
    """Plus grande dimension de la charge, en studs."""
    k = shape(tier)
    first, after = GEARS[k][0], GEARS[k + 1][0] if k + 1 < len(GEARS) else 60
    return FIRST * (LAST / FIRST) ** (k / (len(GEARS) - 1)) * (1 + GROW * (tier - first) / max(1, after - 1 - first))


def tint(tier: int, color: str) -> str:
    if color == "Chain":
        return [hexa for first, hexa in METAL if first <= tier][-1]
    return EXTRA.get(color) or LOOKS[tier][1 + PARTS.index(color)]


HANG = 0.35  # studs sous les pieds : l'anneau où se rejoignent les chaînes


def finish(name: str, color: str, bm, flat=None):
    relief.mark(bm)
    if flat:
        relief.join(bm, flat)
    obj = relief.finish(name + color, bm, 0)
    obj.data.set_sharp_from_angle(angle=math.radians(35))
    obj.data.materials.append(n.material(color, "808080"))
    obj.hide_render = True
    return obj


def build():
    """Charges à l'échelle du dessin, chaînes comprises : [(objets, bas, plus grande dimension)], et ce qui tient au joueur."""
    built = []
    for i, (first, draw, turn, hooks, apex) in enumerate(GEARS):
        parts = {}
        draw(lambda color, flat=False: parts.setdefault((color, flat), bmesh.new()))
        assert {c for c, _ in parts} <= {*PARTS, *(EXTRA if draw is rome else ())}
        for t in range(first, GEARS[i + 1][0] if i + 1 < len(GEARS) else 60):
            for c, _ in parts:
                assert tint(t, c), f"palier {t + 1} : il manque la couleur {c}"
        objs = []
        for color in sorted({c for c, _ in parts}):
            objs.append(finish(f"Gladiator_Gear{i:02d}", color, parts.get((color, False)) or bmesh.new(), parts.get((color, True))))
        co = [v.co for x in objs for v in x.data.vertices]
        low, high = (Vector([f(v[k] for v in co) for k in range(3)]) for f in (min, max))
        wide = max(high.x - low.x, high.y - low.y, high.z - low.z)
        load = sum(map(relief.tris, objs))
        links = bmesh.new()
        knot = Vector((0, 0, apex))
        far = max((Vector(q) - knot).length for q in hooks)
        pitch = max(far / LINKS, 0.34 * wide / size(first))
        for q in hooks:
            chain(links, knot, q, pitch)
        objs.append(finish(f"Gladiator_Gear{i:02d}", "Chain", links))
        for x in objs:
            x.data.transform(o.rot("Z", turn))
        total = load + relief.tris(objs[-1])
        built.append((objs, low.z, wide))
        print(f"{i:2d} {draw.__name__:10s} charge {load}, avec chaînes {total} triangles, {wide:.2f} de large ou de haut, z de {low.z:.2f} à {high.z:.2f}")
        assert load <= MAX_TRIS, f"{draw.__name__} : {load} triangles, {MAX_TRIS} au plus"
    return built, rig()


def rig():
    """Ce qui est à la taille du joueur (1 stud = 1, pieds à z = 0) : ceinture et sa chaîne, barre, portique, chaînes du ciel."""
    parts = {name: bmesh.new() for name in ("Belt", "Bar", "Posts", "Sky")}
    o.box(parts["Belt"], (0, 0, 2.08), (2.14, 1.14, 0.34))
    o.disc(parts["Belt"], (0, -0.6, 2.08), (0, 1, 0), 0.26, 0.1, 10)
    chain(parts["Belt"], (0, -0.62, 1.95), (0, -0.1, -HANG), 0.34)
    o.rod(parts["Bar"], (-2.9, 0, 6.05), (2.9, 0, 6.05), 0.17, 0.17, 8)
    for e in (-1, 1):
        o.ball(parts["Bar"], (e * 2.95, 0, 6.05), 0.3, segs=8, rings=5)
        chain(parts["Sky"], (e * 2.6, 0, 6.1), (e * 2.6, 0, 16.1), 0.8)  # dix studs, à répéter vers le haut
        o.rod(parts["Posts"], (e * 2.9, 0, -4), (e * 2.9, 0, 6.7), 0.26, 0.22, 7)
        o.rod(parts["Posts"], (e * 2.9, 0, 4.6), (e * 1.9, 0, 6.0), 0.1, 0.1, 5)
    o.rod(parts["Posts"], (-3.3, 0, 6.05), (3.3, 0, 6.05), 0.17, 0.17, 8)
    return {name: finish(f"Gladiator_{name}", "Chain" if name != "Posts" else "Main", bm) for name, bm in parts.items()}


def place(built, tier: int):
    """(échelle du dessin, hauteur des pieds) : la charge touche tout juste le sol, bras tendus."""
    _, low, wide = built[0][shape(tier)]
    s = size(tier) / wide
    return s, (GEARS[shape(tier)][4] - low) * s + HANG * body(tier)


# --- Aperçu ----------------------------------------------------------------------------------------------------------
def copy(obj, m, color: str, hexa: str):
    c = obj.copy()
    bpy.context.scene.collection.objects.link(c)
    c.hide_render = False
    c.matrix_world = m
    c.material_slots[0].link = "OBJECT"
    c.material_slots[0].material = n.material(color, hexa)


def pose(built, tier: int, m, sky: bool = False):
    """Monte le palier : charge, chaînes, personnage (sky : sans les chaînes du ciel). Renvoie (demi-largeur, hauteur)."""
    gears, held = built
    objs, low, _ = gears[shape(tier)]
    s, feet = place(built, tier)
    for x in objs:
        color = x.name[len("Gladiator_Gear00"):]
        copy(x, m @ o.T((0, 0, -low * s)) @ Matrix.Scale(s, 4), color, tint(tier, color))
    k = body(tier)
    high = feet + 6.8 * k
    bm = bmesh.new()  # personnage R15 en blocs, vu de dos
    for c, box in (((0, 0, 3), (2, 1, 2)), ((0, 0, 4.62), (1.2, 1.2, 1.2)), ((-0.52, 0, 1), (0.94, 1, 2)), ((0.52, 0, 1), (0.94, 1, 2))):
        o.box(bm, c, box)
    for e in (-1, 1):
        o.feather(bm, (e * 1.4, 0, 3.6), (e * 1.75, 0, 6.0), 0.8, 0.8, (0, 1, 0))
    me = m @ o.T((0, 0, feet)) @ Matrix.Scale(k, 4)
    n.solid("joueur", bm, "C2C6D0", me)
    metal = tint(tier, "Chain")
    copy(held["Belt"], me, "Chain", metal)
    if tier < 10:  # portique de bois, coupé au niveau du sable
        posts = bmesh.new()
        posts.from_mesh(held["Posts"].data)
        bmesh.ops.bisect_plane(posts, geom=posts.verts[:] + posts.edges[:] + posts.faces[:], plane_co=(0, 0, -feet / k), plane_no=(0, 0, 1), clear_inner=True)
        n.solid("portique", posts, "7A4E2C", me)
    else:
        copy(held["Bar"], me, "Chain", metal)
        up = 0 if sky else max(1, round(high * 0.05))
        for j in range(up):
            copy(held["Sky"], me @ o.T((0, 0, 10 * j)), "Chain", metal)
    return max(size(tier) / 2 * 1.04, 3.4 * k), high


def studio(width: int, height: int):
    scene = n.studio(width, height)
    scene.world.node_tree.nodes["Background"].inputs[0].default_value = (0.5, 0.38, 0.25, 1)
    scene.world.node_tree.nodes["Background"].inputs[1].default_value = 0.75
    for x in [x for x in scene.objects if x.type == "LIGHT"]:  # soleil de fin d'après-midi, derrière la caméra à gauche
        bpy.data.objects.remove(x)
    for angle, energy, color in (((52, 0, -38), 3.6, (1, 0.9, 0.75)), ((60, 0, 60), 0.9, (0.75, 0.85, 1))):
        sun = bpy.data.objects.new("s", bpy.data.lights.new("s", "SUN"))
        sun.data.energy, sun.data.color, sun.rotation_euler = energy, color, [math.radians(a) for a in angle]
        scene.collection.objects.link(sun)


def label(s: str, at, size_: float):
    bm = bmesh.new()
    o.text(bm, s, at, size_, 0.01)
    n.solid("nom", bm, "2A1C12")


def view_60(built, path: str, first: int = 0, last: int = 60, cols: int = 10):
    """Les paliers first à last, chacun cadré comme si la caméra reculait, avec son nom."""
    cell, tall = 10.0, 11.6
    for tier in range(first, last):
        i = tier - first
        s, feet = place(built, tier)
        k = body(tier)
        fit = cell * 0.9 / max(size(tier) * 1.06, 6.9 * k, feet + 6.8 * k)
        x, z = (i % cols) * cell, -(i // cols) * tall
        pose(built, tier, o.T((x, 0, z)) @ Matrix.Scale(fit, 4), sky=True)
        label(f"{tier + 1}. {LOOKS[tier][0]}", (x, -40, z - 0.95 + 40 * 0.22), 0.72)
    rows = math.ceil((last - first) / cols)
    studio(2400, round(2400 * (rows * tall) / (cols * cell)))
    mid = (cell * (cols - 1) / 2, 0, -tall * (rows - 1) / 2 + 3.9)
    n.shot(path, (mid[0], -500, mid[2] + 110), mid, ortho=cell * cols)


def view_formes(built, path: str):
    """Les douze charges, de près et sans personnage."""
    for i, (first, *_ ) in enumerate(GEARS):
        objs, low, wide = built[0][i]
        at = o.T(((i % 4) * 3.0, 0, -(i // 4) * 2.75)) @ Matrix.Scale(2.35 / wide, 4) @ o.T((0, 0, -low))
        for x in objs:
            color = x.name[len("Gladiator_Gear00"):]
            if color != "Chain":
                copy(x, at, color, tint(first, color))
    studio(2000, 1380)
    n.shot(path, (4.5, -50, -1.65 + 11), (4.5, 0, -1.65), ortho=12.0)


def view_echelle(built, path: str):
    """La première de chaque forme, à la même échelle."""
    at = 0.0
    for first, *_ in GEARS:
        half = max(size(first) / 2, 3.6)
        at += half + 1.5
        pose(built, first, o.T((at, 0, 0)))
        at += half + 1.5
    studio(2600, 800)
    n.shot(path, (at / 2, -500, 70), (at / 2, 0, 33), ortho=at + 4)


def view_forme(built, path: str, i: int):
    """Une charge seule, de près."""
    objs, _, wide = built[0][i]
    for x in objs[:-1]:
        color = x.name[len("Gladiator_Gear00"):]
        copy(x, o.I, color, tint(GEARS[i][0], color))
    co = [v.co for x in objs[:-1] for v in x.data.vertices]
    mid = (Vector([min(v[k] for v in co) for k in range(3)]) + Vector([max(v[k] for v in co) for k in range(3)])) / 2
    studio(1000, 1000)
    n.shot(path, mid + Vector((0, -50, 12)), mid, ortho=wide * 1.2)


def view_jeu(built, path: str, tier: int):
    """Comme en jeu : caméra dans le dos du joueur, sable, muret de marbre à 61 studs et gradins derrière."""
    half, high = pose(built, tier, o.I)
    ground, mur, red, rows, sky = (bmesh.new() for _ in range(5))
    o.lathe(ground, [(-0.02, 0), (-0.02, 61), (-0.6, 61), (-0.6, 0)], segs=64)
    n.ring(mur, 0, 12, 61, 63, 48)
    n.ring(red, 9, 10.4, 60.9, 61.2, 48)
    for j in range(9):
        n.ring(rows, 12 + 4 * j, 14.6 + 4 * j, 64 + 4.4 * j, 69 + 4.4 * j, 48)
    n.ring(sky, 48, 62, 104, 108, 48)
    for bm, hexa in ((ground, "D9B77E"), (mur, "E6DDC8"), (red, "8E1F1A"), (rows, "C9B48E"), (sky, "BFA880")):
        n.solid("decor", bm, hexa)
    far = max(13, 1.6 * max(half, high * 0.72))
    studio(1400, 788)
    n.shot(path, (-far * 0.12, -far - size(tier) * 0.35, high * 0.55 + far * 0.16), (0, 0, high * 0.5), 26)


def preview(built, folder: str, view: str):
    """view : 60, f1 à f6 (dix paliers en grand), formes, echelle, forme<n> (une charge), jeu<palier>."""
    path = os.path.join(folder, f"gladiator_{view}.png")
    if view[0] == "f" and view[1:].isdigit():
        view_60(built, path, 10 * int(view[1:]) - 10, 10 * int(view[1:]), 5)
    elif view.startswith("jeu"):
        view_jeu(built, path, int(view[3:]) - 1)
    elif view[:5] == "forme" and view[5:].isdigit():
        view_forme(built, path, int(view[5:]))
    else:
        {"60": view_60, "formes": view_formes, "echelle": view_echelle}[view](built, path)


if __name__ == "__main__":
    assert len(LOOKS) == 60 and all(len(x) == 6 for x in LOOKS), "il faut 60 aspects de 5 couleurs"
    bpy.ops.wm.read_factory_settings(use_empty=True)
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    made = build()
    feet = [place(made, t)[1] for t in range(60)]
    print("pieds :", ", ".join(f"{h:.1f}" for h in feet))
    assert all(a < b for a, b in zip(feet, feet[1:])), "le joueur doit être plus haut à chaque palier"
    if "--preview" in argv:
        preview(made, *argv[argv.index("--preview") + 1:][:2])
    else:
        relief.export([x for objs, *_ in made[0] for x in objs] + list(made[1].values()), os.path.join(HERE, "entrainement_Gladiator.fbx"))
