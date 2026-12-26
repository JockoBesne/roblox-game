# Les 60 haltères du Stade (#224), un par palier : T0 à T59, noms de Texts.Training.Gear. Outil : blender/halteres.py.
# dessin(p, x, R) : p(couleur) donne le maillage de cette couleur, p("Couleur!") une pièce fixée à la barre (jamais agrandie).
# Le dessin fait environ R de rayon ; halteres.py le met ensuite à taille(t), au-dessus du sol, et ajoute barre et bague.
import math
import random

import bmesh
from mathutils import Vector, noise

from halteres_formes import *  # noqa: F403
from halteres_formes import ALONG, FACE, T, V, o, relief, rot

HALTERES = {}  # palier -> (nom, dessin, couleurs, couleurs à facettes, biseau par couleur)


def haltere(tier: int, nom: str, couleurs: dict, facettes=(), biseau=None):
    """Range un dessin à son palier. Couleurs : hex, « * » = lumineux (Neon), « + » = métal."""
    def add(draw):
        HALTERES[tier] = (nom, draw, couleurs, set(facettes), biseau or {})
        return draw
    return add


# --- Les six premiers, validés par BBCypher le 24/12/2026 -------------------------------------------------------------
@haltere(0, "BOIS", {"Bark": "8A5A30", "Wood": "E8B878", "Leaf": "6CC24A"}, facettes={"Wood", "Leaf", "Bark"})
def bois(p, x, R):  # une bûche : écorce, bouts sciés aux cernes visibles, branche coupée avec une feuille
    segs, long = 18, 2.1
    bar(p, "Bark", x + 0.2, 0.15)

    def ring(at, k):
        out = []
        for i in range(segs):
            a = 2 * math.pi * i / segs
            q = R * k * (1 if i % 2 else 0.86) * (1 + 0.1 * noise.noise(V((math.cos(a) * 1.4, math.sin(a) * 1.4, at * 1.1))))
            out.append((at, q * math.cos(a), q * math.sin(a)))
        return out

    o.loft(p("Bark"), [ring(x + d, k) for d, k in ((0.05, 0.86), (0.1, 0.97), (0.7, 0.9), (1.35, 0.93), (long - 0.05, 0.98), (long, 0.86))])
    for e, s in ((x + 0.05, -1), (x + long, 1)):  # cernes : trois marches
        steps = [(0, 0.84), (0.07, 0.8), (0.07, 0.56), (0.13, 0.52), (0.13, 0.28), (0.18, 0.24), (0.18, 0)]
        o.lathe(p("Wood"), [(e - s * 0.05, 0)] + [(e + s * d, R * k) for d, k in steps], ALONG, 14)
    foot, top = V((x + 1.3, -0.3, R * 0.55)), V((x + 1.85, -0.6, R + 0.42))
    o.rod(p("Bark"), foot, top, 0.34, 0.25, 7)
    o.rod(p("Wood"), top - (top - foot) * 0.05, top + (top - foot) * 0.05, 0.2, 0.2, 7)
    leaf = [(0, 0), (0.2, 0.14), (0.27, 0.4), (0.15, 0.68), (0, 0.88), (-0.15, 0.68), (-0.27, 0.4), (-0.2, 0.14)]
    o.slab(p("Leaf"), leaf, 0.1, o.T(foot + (top - foot) * 0.72 + V((-0.12, -0.05, 0.05))) @ o.rot("Y", -42) @ o.rot("X", 10))


@haltere(13, "ÉMERAUDE", {"Gem": "0FA85A", "Shine": "4BEE94*", "Gold": "FFC02E+"}, facettes={"Gem", "Shine"}, biseau={"Gem": 0.03})
def emeraude(p, x, R):  # la pierre taillée « émeraude » (à degrés), serrée dans une monture en or
    hx, hz = R * 0.8, R * 0.94
    c = (x + 0.42 + hx, 0, 0)
    bar(p, "Gold", x + 0.2)
    collier(p, "Gold", x, 0.44)
    steps = [(1.02, 0.46), (0.98, 0.5), (0.72, 0.72), (0.42, 0.9), (0.14, 1.0)]  # (profondeur, part de la taille) d'une face
    rings = [(-y, k) for y, k in steps[1:]] + [(y, k) for y, k in reversed(steps[1:])]
    cut = R * 0.4
    o.loft(p("Gem"), [ring8(hx * k - (1 - k) * 0.1, hz * k + (1 - k) * 0.12, cut * k, y * R * 0.62, c) for y, k in rings])
    for s in (-1, 1):  # la table, plus claire
        o.loft(p("Shine"), [ring8(hx * 0.42, hz * 0.5, cut * 0.44, s * R * 0.62 * 0.9, c), ring8(hx * 0.4, hz * 0.48, cut * 0.42, s * R * 0.62 * 1.06, c)])
    # le cadre de la monture
    loops = [ring8(hx * k + e, hz * k + e, cut * k, y, c) for k, e, y in ((1, 0.13, -0.17), (1, 0.13, 0.17), (1, -0.1, 0.17), (1, -0.1, -0.17))]
    vs = [[p("Gold").verts.new(q) for q in loop] for loop in loops]
    for a, b in zip(vs, vs[1:] + vs[:1]):
        for k in range(8):
            p("Gold").faces.new((a[k], b[k], b[(k + 1) % 8], a[(k + 1) % 8]))
    for sx in (-1, 1):  # quatre griffes de chaque côté
        for sz in (-1, 1):
            for sy in (-1, 1):
                a = V(c) + V((sx * (hx - cut * 0.4), sy * 0.02, sz * (hz - cut * 0.4)))
                b = V(c) + V((sx * hx * 0.66, sy * R * 0.46, sz * hz * 0.7))
                o.tine(p("Gold"), a, a.lerp(b, 0.45) + V((sx * 0.1, sy * 0.16, sz * 0.1)), b, r0=0.27, r1=0.15, segs=5)
    o.lathe(p("Gold"), [(0, 0), (0, 0.3), (0.16, 0.34), (0.26, 0.2), (0.26, 0)], o.T((c[0], 0, hz + 0.08)), 8)  # fleuron
    o.lathe(p("Shine"), [(0.2, 0), (0.3, 0.22), (0.44, 0.24), (0.8, 0)], o.T((c[0], 0, hz + 0.08)), 6)
    o.lathe(p("Gold"), [(c[0] + hx, 0), (c[0] + hx, 0.4), (c[0] + hx + 0.3, 0.32), (c[0] + hx + 0.42, 0.14), (c[0] + hx + 0.42, 0)], ALONG, 10)


@haltere(27, "LAVE", {"Crust": "3B2226", "Lava": "FF7A12*", "Iron": "70748A+"}, facettes={"Crust"})
def lave(p, x, R):  # une boule de roche fendue, cerclée de fer, qui déborde par le haut
    rng, c = random.Random(12), V((x + 0.25 + R * 0.96, 0, 0))
    bar(p, "Iron", x + 0.4, 0.15)
    o.ball(p("Lava"), c, R * 0.87, segs=12)
    spots = []  # une plaque de croûte par point : points au hasard, jamais trop proches (plaques de tailles inégales)
    while len(spots) < 25:
        q = V((rng.gauss(0, 1), rng.gauss(0, 1), rng.gauss(0, 1))).normalized()
        if all((q - other).length > 0.56 for other in spots):
            spots.append(q)
    hull = bmesh.new()
    for q in spots:
        hull.verts.new(q)
    bmesh.ops.convex_hull(hull, input=hull.verts[:])
    for v in hull.verts:
        n = v.co.normalized()
        if n.z > 0.66:  # la bouche du volcan
            continue
        u = n.orthogonal().normalized()
        w = n.cross(u)
        mids = [f.normal.copy() if f.normal.dot(n) > 0 else -f.normal for f in v.link_faces]
        mids.sort(key=lambda q: math.atan2(q.dot(w), q.dot(u)))
        top = R * rng.uniform(0.93, 1.0)
        low, edge, high = ([c + (n + (q - n) * k).normalized() * r for q in mids] for k, r in ((0.88, R * 0.8), (0.88, top - 0.13), (0.66, top)))
        o.loft(p("Crust"), [low, edge, high])
    hull.free()
    for sx in (-1, 1):  # deux cercles de fer et leurs rivets
        dx = 0.5 * R
        q = math.sqrt(R * R - dx * dx) + 0.02
        o.band(p("Iron"), q, q, 0.28, o.T(c + V((sx * dx, 0, 0))) @ ALONG, 14, 4)
        for i in range(6):
            a = 2 * math.pi * (i + 0.5) / 6
            d = V((0, math.cos(a), math.sin(a)))
            o.disc(p("Iron"), c + V((sx * dx, 0, 0)) + d * (q + 0.15), d, 0.14, 0.12, 5)
        e = c.x + sx * R * 0.93  # chapeaux de fer aux deux bouts
        o.lathe(p("Iron"), [(e - 0.14, 0), (e - 0.14, 0.62), (e + 0.14, 0.62), (e + 0.14, 0)], ALONG, 10)
    for dx, dy, h, lean, r in ((0, 0, 1.9, 0.4, 0.72), (-0.66, -0.15, 1.1, -0.45, 0.5), (0.7, -0.1, 1.3, 0.55, 0.54), (-0.05, 0.55, 1.0, 0.1, 0.5)):  # les langues de lave
        foot = c + V((dx, dy, R * 0.6))
        o.tine(p("Lava"), foot, foot + V((lean * 0.15, 0, h * 0.45)), foot + V((lean * 0.65, 0, h * 0.8)), foot + V((lean * 0.75, 0, h + 0.25)), r0=r, r1=0.05, segs=7)
    for dx, dz, r in ((-0.6, 1.65, 0.19), (1.05, 1.95, 0.22)):
        o.lathe(p("Lava"), [(-r, 0), (-r * 0.6, r * 0.8), (0, r), (r * 1.8, 0)], o.T(c + V((dx, -0.1, R * 0.62 + dz))), 7)
    for a, z1, r in ((-24, 0.02, 0.24), (12, 0.42, 0.3)):  # deux coulées sur la face visible
        pts = []
        for z in (0.95, 0.78, (0.78 + z1) / 2, z1):
            q, b = math.sqrt(1 - z * z) * R, math.radians(a)
            pts.append(c + V((q * math.sin(b), -q * math.cos(b), z * R)))
        o.tine(p("Lava"), *pts, r0=r, r1=r * 0.85, segs=6)
        o.ball(p("Lava"), pts[-1], r * 1.05, segs=7)


@haltere(34, "SAMOURAÏ", {"Red": "E2362E", "Black": "2A1A24", "Gold": "FFC02E+"})
def samourai(p, x, R):  # un casque de samouraï (kabuto) posé sur des disques de fonte : couvre-nuque à lames, cornes d'or
    c = V((x + 0.3 + 1.95, 0, 0.1))
    bar(p, "Black", x + 0.5, 0.14)
    for i in range(6):  # poignée de sabre tressée
        o.lathe(p("Red!"), [(0.75 + i * 0.32, 0.12), (0.86 + i * 0.32, 0.2), (0.97 + i * 0.32, 0.12)], ALONG, 6)
    o.lathe(p("Gold!"), [(x - 0.22, 0), (x - 0.22, 0.7), (x, 0.7), (x, 0)], ALONG, 14)  # garde
    collier(p, "Black", x, 0.42)
    for i, r in enumerate((1.3, 1.22)):  # les disques de fonte, empilés sous le casque
        z = -0.4 - 0.84 * (i + 1)
        o.lathe(p("Black"), [(z, 0), (z, r - 0.14), (z + 0.14, r), (z + 0.64, r), (z + 0.78, r - 0.14), (z + 0.84, 0)], o.T(c), 14)
        o.lathe(p("Gold"), [(z + 0.76, 0), (z + 0.76, r - 0.06), (z + 0.92, r - 0.06), (z + 0.92, 0)], o.T(c), 14)
    dome = [(0.42, 1.42)] + [(0.45 + 1.22 * math.sin(a), 1.38 * math.cos(a)) for a in (math.radians(d) for d in (10, 32, 54, 74))] + [(1.68, 0)]
    o.lathe(p("Red"), [(0.42, 0)] + dome, o.T(c), 16)
    for k in range(8):  # côtes dorées de la calotte
        a = math.radians(45 * k)
        o.tine(p("Gold"), *[c + V((r * 1.02 * math.cos(a), r * 1.02 * math.sin(a), z + 0.01)) for z, r in dome[1:-1]], r0=0.09, r1=0.06, segs=3)
    o.lathe(p("Gold"), [(1.56, 0), (1.58, 0.36), (1.76, 0.3), (2.0, 0)], o.T(c), 9)
    o.lathe(p("Gold"), [(0.3, 0), (0.3, 1.47), (0.5, 1.47), (0.5, 1.3)], o.T(c), 16)
    gap = 48  # moitié de l'ouverture, devant (-Y = 270 degrés)
    for i in range(4):
        r, z, a = 1.42 + 0.14 * i, 0.3 - 0.5 * i, gap + 3 * i
        shell(p("Red"), r, z, r + 0.3, z - 0.52, 0.14, 270 + a, 630 - a, c, 7)
        shell(p("Gold"), r + 0.35, z - 0.45, r + 0.37, z - 0.6, 0.2, 270 + a, 630 - a, c, 7)
    shell(p("Red"), 1.4, 0.46, 2.0, 0.14, 0.14, 270 - gap, 270 + gap, c, 6)  # visière
    shell(p("Gold"), 2.0, 0.22, 2.04, 0.08, 0.16, 270 - gap, 270 + gap, c, 6)
    for s in (-1, 1):
        a = math.radians(270 + s * (gap - 2))  # oreilles repliées
        at = c + V((1.72 * math.cos(a), 1.72 * math.sin(a), -0.12))
        m = o.T(at) @ o.rot("Z", s * 24)
        o.slab(p("Red"), [(0, -0.42), (s * 0.62, -0.3), (s * 0.72, 0.1), (s * 0.55, 0.42), (0, 0.4)], 0.18, m)
        o.disc(p("Gold"), at + m.to_3x3() @ V((s * 0.36, -0.1, 0.02)), m.to_3x3() @ V((0, -1, 0)), 0.2, 0.12, 8)
        inner = [(0.16, 0.0), (0.34, 0.55), (0.78, 1.05), (1.02, 1.65), (0.95, 2.35)]  # cornes (kuwagata) : elles montent en s'écartant
        outer = [(1.22, 2.72), (1.5, 2.15), (1.55, 1.45), (1.3, 0.8), (0.86, 0.3), (0.5, -0.12)]
        o.slab(p("Gold"), [(s * u, v) for u, v in inner + outer], 0.19, o.T(c + V((0, -1.42, 0.62))) @ o.rot("X", -4))
    o.disc(p("Gold"), c + V((0, -1.5, 0.78)), (0, -1, 0.05), 0.46, 0.26, 14)
    o.disc(p("Red"), c + V((0, -1.63, 0.79)), (0, -1, 0.05), 0.28, 0.12, 12)


@haltere(40, "DRAGON", {"Scale": "17803F", "Web": "7ACB3E", "Pearl": "FFA62B*", "Horn": "FFE3A0"})
def dragon(p, x, R):  # une patte de dragon qui serre une perle, une aile dressée au-dessus
    Rp = R - 0.52
    c = V((x + 1.0 + Rp, 0, 0))
    bar(p, "Horn", x + 0.2, 0.16)
    o.lathe(p("Scale"), [(x + 0.2, 0), (x + 0.42, 0.72), (x + 0.42, 0.6), (x + 0.74, 0.86), (x + 0.74, 0.72), (x + 1.05, 0.95), (x + 1.05, 0)], ALONG, 10)
    collier(p, "Horn", x, 0.5)
    o.ball(p("Pearl"), c, Rp, segs=18)
    paw = bmesh.new()

    def on(theta, phi, high):
        t, f = math.radians(theta), math.radians(phi)
        return c + V((-math.cos(t), math.sin(t) * math.cos(f), math.sin(t) * math.sin(f))) * (Rp + high)

    o.ball(paw, c + V((-Rp * 0.82, 0, 0)), (0.55, 1.05, 1.05), segs=14)
    for phi in (90, 150, 210, 270, 0):
        o.limb(paw, on(24, phi, 0.12), on(50, phi, 0.28), on(80, phi, 0.16), r0=0.42, r1=0.34, segs=10)
        o.ball(paw, on(52, phi, 0.24), 0.45, segs=10)
        o.tine(p("Horn"), on(76, phi, 0.18), on(98, phi, 0.32), on(118, phi, 0.2), on(138, phi, -0.02), r0=0.32, r1=0.04, segs=6)
        if phi != 270:  # ergots, sauf dessous (le sol)
            o.tine(p("Horn"), on(46, phi, 0.55), on(38, phi, 1.05), r0=0.22, r1=0.03, segs=5)
    relief.join(p("Scale"), relief.fuse(paw, 0.07, 720, soft=2))
    root = V((x + 0.35, 0.5, 0.35))  # l'aile, derrière la perle : trois doigts, une toile creusée entre eux
    joint, tips = V((0.15, 0, 3.1)), [V((2.5, 0, 4.6)), V((4.3, 0, 3.5)), V((5.0, 0, 1.6))]
    web = [(0.1, 0.0), (0.15, 3.05)]
    for a, b, k in ((tips[0], tips[1], 0.3), (tips[1], tips[2], 0.3), (tips[2], V((1.6, 0, 0.2)), 0.12)):
        for t in (0, 0.25, 0.5, 0.75):
            q = a.lerp(b, t)
            q = q.lerp(joint, k * math.sin(math.pi * t))
            web.append((q.x, q.z))
    web.append((1.6, 0.2))
    o.slab(p("Web"), web, 0.12, o.T(root))
    o.tine(p("Scale"), root, root + joint * 0.5 + V((-0.22, 0, 0)), root + joint, r0=0.36, r1=0.26, segs=7)
    o.ball(p("Scale"), root + joint, 0.34, segs=8)
    o.tine(p("Horn"), root + joint, root + joint + V((-0.3, 0, 0.5)), root + joint + V((-0.18, 0, 1.0)), r0=0.24, r1=0.03, segs=6)
    for tip in tips:
        o.tine(p("Scale"), root + joint, root + joint.lerp(tip, 0.5) + V((0, 0, 0.18)), root + tip + (tip - joint).normalized() * 0.2, r0=0.22, r1=0.05, segs=5)


@haltere(55, "TROU NOIR", {"Void": "000000*", "Hot": "FFE8FF*", "Pink": "FF6BEB*", "Violet": "6A2BE8*", "Metal": "3A2C63"})
def trou_noir(p, x, R):  # un trou noir : boule noire, grand disque de lumière en spirale, halo courbé ; tenu par une fourche
    wide = R * 1.16  # le disque est presque à plat : il peut dépasser radius() sur les côtés
    c = V((x + 0.35 + wide, 0, 0))
    bar(p, "Metal", x + 0.3, 0.17)
    collier(p, "Metal", x, 0.5)
    o.ball(p("Void"), c, R * 0.59, segs=14)
    tilt = o.T(c) @ o.rot("Y", 9)
    halo = o.T(c + V((0, 0.3, 0))) @ o.rot("X", 90)

    anneau(p("Violet"), tilt, R * 0.85, wide, 0.26, 5, segs=30)
    anneau(p("Pink"), tilt, R * 0.75, R * 0.98, 0.46, 5, 0.14, 0.5, 30)
    anneau(p("Hot"), tilt, R * 0.6, R * 0.82, 0.66, segs=30)
    anneau(p("Hot"), halo, R * 0.58, R * 0.72, 0.4, segs=22)  # la lumière du disque caché, courbée autour du trou
    anneau(p("Pink"), halo, R * 0.7, R * 0.83, 0.28, segs=22)
    anneau(p("Violet"), halo, R * 0.81, R * 0.98, 0.16, 6, 0.1, segs=30)
    for s in (-1, 1):  # la fourche : deux bras en arc, pointés vers le trou
        q = wide + 0.14
        pts = [c + V((-q * math.cos(a), 0, s * q * math.sin(a))) for a in (math.radians(d) for d in (0, 13, 26, 38, 49))]
        o.tine(p("Metal"), *pts, r0=0.36, r1=0.24, segs=5)
        o.tine(p("Metal"), pts[-1], c + (pts[-1] - c) * 0.76, r0=0.28, r1=0.04, segs=5)
        o.ball(p("Pink"), pts[-1], 0.26, segs=6)
    rng = random.Random(3)
    for a, q, r in ((205, 1.0, 0.24), (322, 1.08, 0.32), (355, 1.12, 0.2)):  # rochers happés
        d = math.radians(a)
        at = tilt @ V((q * wide * math.cos(d), q * wide * math.sin(d), 0.3))
        o.lathe(p("Metal"), [(-r, 0), (-r * 0.4, r * 0.9), (r * 0.5, r * 0.8), (r, 0)], o.T(at) @ o.rot("X", rng.uniform(0, 90)) @ o.rot("Y", rng.uniform(0, 90)), 5)


# --- 1 à 10 : les matières ---------------------------------------------------------------------------------------------
@haltere(1, "PIERRE", {"Rock": "B4B8C8", "Dark": "7C8094", "Rope": "C08A4E"}, facettes={"Rock", "Dark"})
def pierre(p, x, R):  # deux gros cailloux liés par une corde
    bar(p, "Rope", x + 0.3, 0.14)
    a, b = x + 0.1 + R * 0.95, x + 0.1 + R * 2.45
    roche(p("Rock"), (a, 0, 0), (R, R, R * 1.0), 5, 18)
    roche(p("Dark"), (b, 0, R * 0.1), (R * 0.72, R * 0.8, R * 0.82), 8, 14)
    roche(p("Dark"), (a - R * 0.1, -R * 0.55, R * 0.85), (R * 0.42, R * 0.36, R * 0.34), 3, 10)
    for d in (-0.17, 0, 0.17):
        o.band(p("Rope"), R * 0.74, R * 0.74, 0.2, T((x + 0.1 + R * 1.82 + d, 0, 0)) @ ALONG, 12, 5)
    for d in (0, 0.2):
        o.band(p("Rope"), 0.34, 0.34, 0.22, T((x - 0.02 + d, 0, 0)) @ ALONG, 10, 5)


@haltere(2, "FER ROUILLÉ", {"Rust": "C8703A", "Dark": "6E3820", "Iron": "9098A8+"}, biseau={"Rust": 0.04})
def rouille(p, x, R):  # un vieil engrenage, une dent cassée, et son petit pignon
    c, n = V((x + 0.15 + R, 0, 0)), 9
    bar(p, "Iron", x + 0.3, 0.13)

    def roue(bm, c, r, n, thick, broken=-1):
        pts = []
        for k in range(n):
            top = 0.86 if k == broken else 1.0
            for a, q in ((-0.36, 0.76), (-0.2, top), (0.2, top), (0.36, 0.76)):
                f = 2 * math.pi * (k + a) / n + math.pi / 2 + math.pi / n
                pts.append((q * math.cos(f), q * math.sin(f)))
        plaque(bm, pts, thick, c, r)

    roue(p("Rust"), c, R * 1.02, n, 0.75, 7)
    for s in (-1, 1):
        for k in range(5):
            f = math.radians(72 * k + 54)
            o.disc(p("Dark"), c + V((0.47 * R * math.cos(f), s * 0.375, 0.47 * R * math.sin(f))), (0, 1, 0), R * 0.15, 0.06, 8)
        o.disc(p("Iron"), c + V((0, s * 0.4, 0)), (0, 1, 0), R * 0.24, 0.2, 6)
    d = c + V((R * 1.18, 0.05, R * 0.98))
    roue(p("Dark"), d, R * 0.56, 7, 0.5)
    o.disc(p("Iron"), d, (0, 1, 0), R * 0.18, 0.72, 6)


@haltere(3, "FONTE", {"Iron": "3C4056", "Light": "A5ADC6", "Red": "E2493B"})
def fonte(p, x, R):  # une kettlebell
    c = V((x + 0.15 + R * 0.95, 0, 0))
    bar(p, "Light", x + 0.3, 0.13)
    debout(p("Iron"), [(-R, 0), (-R, R * 0.55), (-R * 0.86, R * 0.74), (-R * 0.5, R * 0.94), (-R * 0.1, R), (R * 0.3, R * 0.9), (R * 0.58, R * 0.62), (R * 0.72, 0)], c, 18)
    tube(p("Iron"), [c + V((R * u, 0, R * v)) for u, v in ((-0.5, 0.45), (-0.62, 0.95), (-0.56, 1.35), (-0.25, 1.58), (0.25, 1.58), (0.56, 1.35), (0.62, 0.95), (0.5, 0.45))], R * 0.2, segs=8)
    for s in (-1, 1):
        o.lathe(p("Red"), [(-0.12, R * 0.27), (0.12, R * 0.27), (0.12, 0)], T(c + V((s * R * 0.6, 0, R * 0.84))) @ rot("Y", s * -14), 10)
    o.disc(p("Light"), c + V((0, 0, -R * 0.1)), (0, 1, 0), R * 0.56, R * 1.94, 16)
    plaque(p("Red"), rays(5, 1, 0.45), R * 2.02, c + V((0, 0, -R * 0.1)), R * 0.4)


@haltere(4, "ACIER", {"Steel": "9FB0D8+", "Dark": "46507A", "Paint": "FFC52E"}, facettes={"Steel"}, biseau={"Steel": 0.05})
def acier(p, x, R):  # une poutrelle en I boulonnée, avec son crochet de grue
    c = V((x + 0.1 + R * 0.95, 0, 0))
    collier(p, "Dark", x - 0.05, 0.36, 0.9)
    w, f, web = 0.95, 0.3, 0.24
    outline = [(-w, -1), (w, -1), (w, -1 + f), (web, -1 + f + 0.1), (web, 1 - f - 0.1), (w, 1 - f), (w, 1), (-w, 1), (-w, 1 - f), (-web, 1 - f - 0.1), (-web, -1 + f + 0.1), (-w, -1 + f)]
    plaque(p("Steel"), outline, R * 1.5, c, R * 0.98)
    for s in (-1, 1):
        for v in (-0.36, 0, 0.36):
            o.disc(p("Dark"), c + V((0, s * R * 0.76, v * R)), (0, 1, 0), R * 0.13, 0.14, 6)
        for k in range(4):  # bandes de chantier sur la semelle du haut
            u = -0.72 + 0.48 * k
            plaque(p("Paint"), [(u - 0.16, 0.71), (u + 0.04, 0.71), (u + 0.2, 0.97), (u, 0.97)], 0.06, c + V((0, s * R * 0.76, 0)), R * 0.98)
    top = c + V((0, 0, R))
    o.box(p("Dark"), top + V((0, 0, 0.08)), (R * 0.7, R * 0.6, 0.2))
    tube(p("Paint"), [top + V((R * u, 0, R * v)) for u, v in ((0, 0.1), (0, 0.32), (0.25, 0.45), (0.33, 0.7), (0.16, 0.95), (-0.12, 0.97), (-0.3, 0.8))], lambda t: R * (0.12 - 0.06 * t), segs=6)


@haltere(5, "CUIVRE", {"Copper": "E8834A+", "Deep": "A8492A+", "Dark": "3E2A34"})
def cuivre(p, x, R):  # une bobine de fil de cuivre, le bout du fil qui dépasse
    bar(p, "Dark", x + 0.3, 0.14)
    for e in (x, x + R * 1.72):
        tour(p("Dark"), [(e, 0), (e, R * 0.9), (e + 0.08, R), (e + 0.22, R), (e + 0.3, R * 0.9), (e + 0.3, 0)], 16)
    a, b, n = x + 0.3, x + R * 1.72, 7
    for k in range(n):
        u, w = a + (b - a) * k / n, (b - a) / n
        r = R * (0.84 if k % 2 else 0.8)
        tour(p("Deep" if k % 2 else "Copper"), [(u, 0), (u, r - 0.08), (u + w * 0.3, r + 0.06), (u + w * 0.7, r + 0.06), (u + w, r - 0.08), (u + w, 0)], 14)
    start = V((x + R * 0.9, 0, R * 0.7))
    tube(p("Copper"), [start + V((R * u, 0, R * v)) for u, v in ((-0.3, 0), (-0.32, 0.45), (0, 0.75), (0.5, 0.72), (0.72, 0.98), (0.55, 1.28), (0.25, 1.18), (0.32, 0.98))], lambda t: 0.17 - 0.06 * t, segs=6)
    tour(p("Dark"), [(b + 0.3, 0), (b + 0.3, 0.34), (b + 0.62, 0.3), (b + 0.62, 0)], 8)


@haltere(6, "BRONZE", {"Bronze": "D98B3A+", "Light": "FFC476+", "Dark": "6E3F1C"})
def bronze(p, x, R):  # une cloche
    c = V((x + 0.05 + R, 0, 0))
    bar(p, "Dark", x + 0.4, 0.14)
    debout(p("Bronze"), [(-0.72 * R, 0), (-0.72 * R, 0.9 * R), (-0.4 * R, 0.76 * R), (0.1 * R, 0.64 * R), (0.6 * R, 0.56 * R), (0.85 * R, 0.38 * R), (0.95 * R, 0)], c, 18)
    debout(p("Light"), [(-0.76 * R, 0.6 * R), (-0.8 * R, 0.98 * R), (-0.66 * R, 1.02 * R), (-0.54 * R, 0.88 * R), (-0.54 * R, 0.6 * R)], c, 18)
    debout(p("Light"), [(0.46 * R, 0.4 * R), (0.46 * R, 0.64 * R), (0.6 * R, 0.62 * R), (0.6 * R, 0.4 * R)], c, 18)
    o.ball(p("Dark"), c + V((0, 0, -0.8 * R)), R * 0.19, segs=8)
    o.band(p("Light"), R * 0.26, R * 0.26, R * 0.16, T(c + V((0, 0, 1.14 * R))) @ FACE, 12, 6)
    for s in (-1, 1):  # soleil en relief
        plaque(p("Light"), rays(8, 1, 0.55), 0.2, c + V((0, s * R * 0.7, -0.08 * R)), R * 0.33, rot("X", s * 9))
        o.disc(p("Dark"), c + V((0, s * (R * 0.7 + 0.1), -0.08 * R)), (0, 1, 0), R * 0.12, 0.08, 8)


@haltere(7, "CHROME", {"Chrome": "E4EEFF+", "Dark": "4C5B86", "Red": "F0443A"})
def chrome(p, x, R):  # un cylindre de moteur à ailettes, deux pots d'échappement dressés
    c = V((x + 0.05 + R * 0.92, 0, 0))
    collier(p, "Dark", x - 0.05, 0.38, 0.5)
    prof = [(-R, 0)]
    for k in range(6):
        z = -R + k * R * 0.26
        prof += [(z, R * 0.92), (z + R * 0.14, R * 0.92), (z + R * 0.14, R * 0.66), (z + R * 0.26, R * 0.66)]
    debout(p("Chrome"), prof + [(R * 0.56, 0)], c, 14)
    debout(p("Red"), [(R * 0.5, 0), (R * 0.5, R * 0.8), (R * 0.72, R * 0.8), (R * 0.88, R * 0.55), (R * 0.88, 0)], c, 14)
    debout(p("Dark"), [(R * 0.8, 0), (R * 0.8, R * 0.24), (R * 1.1, R * 0.2), (R * 1.1, 0)], c, 8)
    for y, h, u in ((-0.32, 1.55, 1.85), (0.34, 1.95, 1.5)):
        foot, bend, top = (c + V((R * a, R * y, R * b)) for a, b in ((0.7, -0.45), (1.2, -0.2), (u, h)))
        tube(p("Chrome"), [foot, foot.lerp(bend, 0.6) + V((0.06, 0, -0.04)), bend, bend.lerp(top, 0.3), top], R * 0.19, segs=8)
        d = (top - bend).normalized()
        m = o.along(top - d * 0.02, top + d * R * 0.4)
        o.lathe(p("Chrome"), [(-R * 0.2, R * 0.19), (0, R * 0.3), (R * 0.2, R * 0.33), (R * 0.2, R * 0.24), (0.05, R * 0.2)], m, 10)
        o.disc(p("Dark"), top + d * R * 0.3, d, R * 0.25, 0.05, 10)


@haltere(8, "ARGENT", {"Silver": "EDF1FF+", "Shade": "8E9BC4+", "Blue": "4F7BFF"}, facettes={"Silver"}, biseau={"Silver": 0.03})
def argent(p, x, R):  # une masse d'armes à ailettes
    bar(p, "Shade", x + 0.3, 0.15)
    tour(p("Shade"), [(x - 0.1, 0), (x - 0.1, 0.4), (x + 0.1, 0.5), (x + 0.3, 0.34), (x + 0.5, R * 0.5), (x + 1.75 * R, R * 0.5), (x + 1.95 * R, R * 0.3), (x + 1.95 * R, 0)], 12)
    fin = [(0.2, 0.3), (0.42, 0.62), (0.7, 0.72), (1.02, 1.0), (1.3, 0.78), (1.72, 0.66), (1.95, 0.3)]
    for k in range(8):
        o.slab(p("Silver"), [(x + u * R, v * R) for u, v in fin], 0.26, rot("X", 45 * k))
    tour(p("Silver"), [(x + 1.9 * R, 0), (x + 1.9 * R, 0.36), (x + 2.02 * R, 0.4), (x + 2.6 * R, 0)], 8)
    for k in range(8):
        a = math.radians(45 * k + 22.5)
        o.ball(p("Blue"), (x + 1.05 * R, R * 0.52 * math.cos(a), R * 0.52 * math.sin(a)), R * 0.17, segs=8)


@haltere(9, "OR", {"Gold": "FFC92E+", "Deep": "F09A12+", "Shine": "FFF3A8*"}, facettes={"Gold", "Deep"}, biseau={"Gold": 0.04, "Deep": 0.04})
def or_(p, x, R):  # une pyramide de lingots, une grosse pièce au sommet
    w, h, c = R * 0.86, R * 0.56, V((x + 0.05 + R * 1.3, 0, -R * 0.98))
    collier(p, "Deep", x - 0.05, 0.36, 0.7)
    for row, n in enumerate((3, 2, 1)):
        for k in range(n):
            at = c + V(((k - (n - 1) / 2) * w, 0, row * h))
            a, b = w * 0.49, w * 0.36
            q = R * (0.8 - 0.1 * row)
            o.loft(p("Gold" if (k + row) % 2 == 0 else "Deep"), [[(-a, -q, 0), (a, -q, 0), (a, q, 0), (-a, q, 0)], [(-b, -q + 0.16, h * 0.97), (b, -q + 0.16, h * 0.97), (b, q - 0.16, h * 0.97), (-b, q - 0.16, h * 0.97)]], T(at))
    top = c + V((0, 0, 3 * h + R * 0.4))
    o.disc(p("Deep"), top, (0, 1, 0), R * 0.52, 0.3, 18)
    o.disc(p("Gold"), top, (0, 1, 0), R * 0.42, 0.38, 16)
    plaque(p("Deep"), rays(5, 1, 0.45), 0.46, top, R * 0.27)
    etoile4(p("Shine"), top + V((R * 0.42, -0.3, R * 0.4)), R * 0.42, 0.12)


# --- 11 à 20 : les précieux --------------------------------------------------------------------------------------------
@haltere(10, "MARBRE", {"Marble": "EADFCB", "Shade": "BFA680", "Gold": "FFC02E+"}, biseau={"Marble": 0.03})
def marbre(p, x, R):  # une colonne grecque à volutes
    c = V((x + 0.1 + R * 1.16, 0, 0))
    collier(p, "Gold", x - 0.05, 0.4, 0.8)
    o.box(p("Marble"), c + V((0, 0, -0.88 * R)), (R * 1.7, R * 1.7, R * 0.24))
    debout(p("Gold"), [(-0.76 * R, 0), (-0.76 * R, 0.74 * R), (-0.68 * R, 0.8 * R), (-0.6 * R, 0.74 * R), (-0.6 * R, 0)], c, 16)

    def ring(z, k):
        return [(R * k * (1 if i % 2 else 0.84) * math.cos(math.pi * i / 10), R * k * (1 if i % 2 else 0.84) * math.sin(math.pi * i / 10), z * R) for i in range(20)]

    o.loft(p("Marble"), [ring(-0.6, 0.68), ring(0.72, 0.58)], T(c))
    debout(p("Gold"), [(0.66 * R, 0), (0.66 * R, 0.6 * R), (0.8 * R, 0.66 * R), (0.8 * R, 0)], c, 16)
    o.box(p("Marble"), c + V((0, 0, 0.98 * R)), (R * 1.5, R * 1.36, R * 0.36))
    for s in (-1, 1):
        at = c + V((s * 0.84 * R, 0, 0.86 * R))
        for r, d, color in ((0.38, 1.44, "Marble"), (0.26, 1.54, "Shade"), (0.15, 1.64, "Gold")):
            o.disc(p(color), at, (0, 1, 0), r * R, d * R, 14)
    o.box(p("Shade"), c + V((0, 0, 1.24 * R)), (R * 2.05, R * 1.5, R * 0.18))
    o.box(p("Marble"), c + V((0, 0, 1.4 * R)), (R * 2.2, R * 1.62, R * 0.16))


@haltere(11, "NÉON", {"Dark": "2C1A4E", "Cyan": "4FF3FF*", "Pink": "FF3FD0*"}, biseau={"Dark": 0.04})
def neon(p, x, R):  # une enseigne en étoile, tubes roses et bleus
    c = V((x + 0.05 + R * 1.16, 0, 0))
    collier(p, "Dark", x - 0.05, 0.42, 0.9)
    plaque(p("Dark"), rays(5, 1, 0.55), 0.5, c + V((0, 0.12, 0)), R * 1.21)
    for s in (-1, 1):
        y = V((0, 0.12 + s * 0.32, 0))
        for color, k, r in (("Pink", 1.03, 0.115), ("Cyan", 0.6, 0.1)):
            tube(p(color), [c + y + V((u * R * k, 0, v * R * k)) for u, v in rays(5, 1, 0.55)], r, True, 5)


@haltere(12, "BONBON", {"Pink": "FF5FA8", "White": "FFF2F8", "Wrap": "FFB0DE"})
def bonbon(p, x, R):  # un bonbon rayé dans son papier
    r = R * 0.98
    c = V((x + 0.3 + r * 1.62, 0, 0))
    bar(p, "White", x + 0.5, 0.14)
    o.ball(p("White"), c, r, segs=18)
    bandes(p("Pink"), c, r, rot("X", 90), 6, 1.5)
    for s in (-1, 1):  # le papier froissé, en éventail des deux côtés
        rows = []
        for d, q, z in ((0.9, 0.2, 0), (1.0, 0.24, 0.02), (1.34, 0.62, 0.12), (1.62, 0.86, 0.16)):
            if s < 0:
                d = 0.92 + (d - 0.92) * 0.98
            rows.append([(c.x + s * r * (d + (z if i % 2 else 0)), r * q * (1 if i % 2 else 0.8) * math.cos(math.pi * i / 9), r * q * (1 if i % 2 else 0.8) * math.sin(math.pi * i / 9)) for i in range(18)])
        o.loft(p("Wrap"), rows)
        o.band(p("Pink"), r * 0.24, r * 0.24, 0.16, T(c + V((s * r * 1.0, 0, 0))) @ ALONG, 10, 5)


POIRE = [(0, 1.25), (0.2, 0.92), (0.5, 0.45), (0.76, 0.0), (0.8, -0.38), (0.62, -0.74), (0.3, -0.94)]
POIRE = POIRE + [(0, -1.0)] + [(-u, v) for u, v in reversed(POIRE[1:])]


@haltere(14, "SAPHIR", {"Gem": "1F55EA", "Shine": "6FB4FF*", "Silver": "E8EEFF+"}, facettes={"Gem", "Shine"}, biseau={"Gem": 0.03})
def saphir(p, x, R):  # une goutte taillée, montée sur argent
    k = R * 0.9
    c = (x + 0.42 + k * 0.8, 0, 0)
    collier(p, "Silver", x, 0.42, 0.5)
    gemme(p, POIRE, c, k, R * 0.62)
    monture(p("Silver"), POIRE, c, k, 0.1)
    griffes(p("Silver"), POIRE, c, k, R * 0.62, (0, 3, 5, 9, 11), 0.17)
    debout(p("Silver"), [(1.32 * k, 0), (1.32 * k, 0.24), (1.45 * k, 0.28), (1.52 * k, 0.12), (1.52 * k, 0)], c, 8)
    debout(p("Shine"), [(1.5 * k, 0), (1.62 * k, 0.17), (1.95 * k, 0)], c, 6)
    for a in (-34, 0, 34):  # trois petites perles d'argent sur le côté
        f = math.radians(a)
        o.ball(p("Silver"), (c[0] + k * (0.92 + 0.16 * math.cos(f)), 0, k * (-0.2 + 0.7 * math.sin(f))), 0.17, segs=8)


@haltere(15, "AMÉTHYSTE", {"Rock": "5B5670", "Violet": "9A3FF0", "Light": "D9A0FF*"}, facettes={"Rock", "Violet", "Light"})
def amethyste(p, x, R):  # une géode ouverte d'où sortent les cristaux
    c = V((x + 0.1 + R * 1.02, 0, 0))
    bar(p, "Rock", x + 0.4, 0.16)

    def ring(y, k, seed):
        return [(R * k * (1 + 0.16 * noise.noise(V((math.cos(a) * 1.6, math.sin(a) * 1.6, seed)))) * math.cos(a), y * R, R * k * (1 + 0.16 * noise.noise(V((math.cos(a) * 1.6, math.sin(a) * 1.6, seed)))) * math.sin(a)) for a in (2 * math.pi * i / 11 for i in range(11))]

    o.loft(p("Rock"), [ring(0.8, 0.45, 1), ring(0.5, 0.84, 2), ring(0.0, 0.95, 3), ring(-0.32, 0.88, 4), ring(-0.3, 0.7, 4), ring(0.2, 0.5, 5)], T(c))
    rng = random.Random(5)
    root = c + V((0, R * 0.25, 0))
    for i, (a, h, k, tilt) in enumerate(((90, 1.95, 0.3, 14), (62, 1.6, 0.25, 22), (120, 1.55, 0.25, 20), (32, 1.45, 0.22, 26), (150, 1.12, 0.22, 34), (5, 1.3, 0.21, 34), (180, 0.98, 0.2, 44),
                                           (90, 1.15, 0.27, 50), (45, 1.1, 0.24, 58), (135, 1.05, 0.24, 60), (-30, 1.05, 0.22, 52), (215, 0.95, 0.2, 58), (270, 0.92, 0.22, 60), (0, 0.9, 0.24, 84))):
        f, e = math.radians(a), math.radians(tilt + rng.uniform(-4, 4))
        d = V((math.cos(f) * math.cos(e), -math.sin(e), math.sin(f) * math.cos(e)))
        o.crystal(p("Light" if i % 3 == 0 else "Violet"), root + d * R * 0.1, root + d * R * h, R * k * 0.9, 0.32)


COEUR = [(0, 0.55), (0.24, 0.86), (0.6, 0.95), (0.95, 0.74), (1.06, 0.36), (0.9, -0.08), (0.5, -0.56)]
COEUR = COEUR + [(0, -1.02)] + [(-u, v) for u, v in reversed(COEUR[1:])]


@haltere(16, "RUBIS", {"Gem": "D8123C", "Shine": "FF7088*", "Gold": "FFC02E+"}, facettes={"Gem", "Shine"}, biseau={"Gem": 0.03})
def rubis(p, x, R):  # un cœur taillé, sous une petite couronne
    k = R * 0.9
    c = (x + 0.4 + k * 1.08, 0, 0.08)
    collier(p, "Gold", x, 0.44, 0.6)
    gemme(p, COEUR, c, k, R * 0.68)
    monture(p("Gold"), COEUR, c, k, 0.1)
    griffes(p("Gold"), COEUR, c, k, R * 0.68, (2, 5, 7, 9, 12), 0.18)
    top, r = c[2] + k * 0.86, k * 0.42
    o.lathe(p("Gold"), [(0, 0), (0, r), (0.24, r * 1.04), (0.24, r * 0.8), (0.1, 0)], T((c[0], 0, top)), 12)
    for i in range(6):
        a = math.radians(60 * i + 30)
        foot = V((c[0] + r * 0.92 * math.cos(a), r * 0.92 * math.sin(a), top + 0.2))
        o.rod(p("Gold"), foot, foot + V((0.14 * math.cos(a), 0.14 * math.sin(a), k * 0.5)), 0.17, 0.05, 4)
        o.ball(p("Shine"), foot + V((0.16 * math.cos(a), 0.16 * math.sin(a), k * 0.55)), 0.12, segs=6)


TRILLION = [(0, 1.3), (0.34, 0.82), (0.72, 0.14), (1.06, -0.52), (0.86, -0.78), (0.4, -0.88)]
TRILLION = TRILLION + [(0, -0.9)] + [(-u, v) for u, v in reversed(TRILLION[1:])]


@haltere(17, "TOPAZE", {"Gem": "F58A0E", "Shine": "FFE066*", "Bronze": "C9803A+"}, facettes={"Gem", "Shine"}, biseau={"Gem": 0.03})
def topaze(p, x, R):  # un grand triangle taillé, serti de bronze
    k = R * 0.96
    c = (x + 0.3 + k * 1.06, 0, 0)
    collier(p, "Bronze", x, 0.44, 0.9)
    gemme(p, TRILLION, c, k, R * 0.7)
    monture(p("Bronze"), TRILLION, c, k, 0.09, 0.42)
    griffes(p("Bronze"), TRILLION, c, k, R * 0.7, (0, 3, 9), 0.26)


@haltere(18, "DIAMANT", {"Gem": "A6F0FA", "Shine": "F2FFFF*", "Deep": "58CFE4", "Silver": "DCE6FA+"}, facettes={"Gem", "Shine", "Deep"})
def diamant(p, x, R):  # le diamant de profil, posé dans ses griffes
    c, n = V((x + 0.35 + R * 1.18, 0, 0)), 8
    collier(p, "Silver", x, 0.42, 0.9)

    def ring(k, z, turn=0.0):
        return [(R * k * math.cos(2 * math.pi * (i + turn) / n), R * k * math.sin(2 * math.pi * (i + turn) / n), R * z) for i in range(n)]

    girdle, table = ring(1.2, 0.42), ring(0.72, 0.98, 0.5)
    tip = [(0, 0, -R * 0.99)]
    bms = [p("Gem"), p("Deep")]
    for i in range(n):  # chaque facette est un petit volume fermé, une sur deux plus foncée
        j, core = (i + 1) % n, (0, 0, R * 0.2)
        for bm, tri in ((bms[i % 2], (girdle[i], girdle[j], tip[0])), (bms[(i + 1) % 2], (girdle[i], girdle[j], table[i])), (p("Shine") if i % 2 else bms[0], (table[i], girdle[j], table[j]))):
            o.loft(bm, [list(tri), [core]], T(c))
    o.loft(p("Shine"), [table, ring(0.7, 1.02, 0.5)], T(c))
    for a in (45, 135, 225, 315):
        d = V((math.cos(math.radians(a)), math.sin(math.radians(a)), 0))
        o.tine(p("Silver"), c + d * R * 0.42 + V((0, 0, -R * 0.78)), c + d * R * 0.98 + V((0, 0, -0.1 * R)), c + d * R * 1.22 + V((0, 0, R * 0.4)), c + d * R * 1.02 + V((0, 0, R * 0.68)), r0=0.17, r1=0.11, segs=5)
    for u, v, k in ((1.35, 1.35, 0.3), (0.1, 1.75, 0.22)):
        etoile4(p("Shine"), c + V((u * R, -0.2, v * R)), R * k * 1.4, 0.1)


@haltere(19, "QUARTZ ROSE", {"Pink": "FF7FC0", "Deep": "E83F98", "Light": "FFA8DC*", "Gold": "FFC93D+"}, facettes={"Pink", "Deep", "Light"})
def quartz(p, x, R):  # une rose taillée dans le quartz, sur un éventail de cristaux
    c = V((x + 0.2 + R * 1.05, 0, 0))
    collier(p, "Gold", x, 0.46, 0.9)
    for a, h in ((90, 1.9), (62, 1.62), (118, 1.62), (34, 1.5), (146, 1.3), (6, 1.4), (174, 1.1), (-20, 1.15)):  # derrière
        d = V((math.cos(math.radians(a)), 0, math.sin(math.radians(a))))
        o.crystal(p("Light"), c + V((0, 0.35, 0)) + d * 0.3, c + V((0, 0.35, 0)) + d * R * h, R * 0.17, 0.35)
    m = T(c + V((0, 0.1, 0))) @ rot("X", 78)  # la fleur regarde la caméra, un peu vers le haut
    for color, n, foot, far, up, w, turn in (("Deep", 7, 0.3, 1.02, 0.1, 0.62, 0), ("Pink", 6, 0.22, 0.78, 0.3, 0.6, 26), ("Deep", 5, 0.12, 0.52, 0.42, 0.48, 10), ("Pink", 4, 0.05, 0.3, 0.52, 0.36, 40)):
        for i in range(n):
            rows = []
            for f, k in ((0, 0.5), (0.5, 1.0), (0.85, 0.8), (1.0, 0.3)):
                y, z = foot + (far - foot) * f, up * (0.4 + 0.6 * math.sin(f * math.pi / 2))
                rows.append([(-w * k * R * 0.5, y * R, z * R + 0.1), (0, y * R, z * R - 0.06), (w * k * R * 0.5, y * R, z * R + 0.1), (0, y * R, z * R + 0.1)])
            o.loft(p(color), rows, m @ rot("Z", 360 * i / n + turn))
    o.lathe(p("Gold"), [(R * 0.2, 0), (R * 0.3, R * 0.2), (R * 0.56, R * 0.17), (R * 0.68, 0)], m, 7)


# --- 21 à 30 : les éléments --------------------------------------------------------------------------------------------
@haltere(20, "GIVRE", {"Ice": "9ADCFF", "Snow": "F6FDFF*", "Blue": "4E9BEA"}, facettes={"Ice", "Blue"})
def givre(p, x, R):  # un flocon géant autour d'un cristal
    c = V((x + 0.15 + R * 1.14, 0, 0))
    collier(p, "Blue", x - 0.05, 0.4, 0.5)
    for k in range(6):
        a = math.radians(60 * k)
        d, side = V((math.cos(a), 0, math.sin(a))), V((-math.sin(a), 0, math.cos(a)))
        o.crystal(p("Ice"), c + d * R * 0.2, c + d * R * 1.14, R * 0.15, 0.2)
        for at, h in ((0.55, 0.36), (0.82, 0.24)):
            for s in (-1, 1):
                foot = c + d * R * at
                o.crystal(p("Ice"), foot, foot + (d * 0.62 + side * s * 0.8) * R * h, R * 0.09, 0.3)
        o.ball(p("Snow"), c + d * R * 0.66 + V((0, -R * 0.12, 0)), R * 0.09, segs=6)
    for r, y, color in ((0.44, 0.5, "Blue"), (0.34, 0.78, "Snow")):
        o.lathe(p(color), [(-y * R * 0.5, 0), (-y * R * 0.5, r * R * 0.7), (0, r * R), (y * R * 0.5, r * R * 0.7), (y * R * 0.5, 0)], T(c) @ FACE, 6)


@haltere(21, "GLACIER", {"Ice": "6CC4F7", "Deep": "2C78DA", "Snow": "F6FCFF"}, facettes={"Ice", "Deep", "Snow"})
def glacier(p, x, R):  # un iceberg à trois pics, la neige dessus, la glace sombre dessous
    c = V((x + 0.1 + R * 1.15, 0, 0))
    collier(p, "Deep", x - 0.05, 0.42, 0.6)
    roche(p("Deep"), c + V((0, 0, -R * 0.38)), (R * 1.12, R * 0.85, R * 0.62), 4, 15, 0.1)
    for u, y, h, r, lean in ((0.05, 0, 2.15, 0.62, 0.1), (-0.62, -0.12, 1.2, 0.46, -0.1), (0.68, -0.1, 1.5, 0.5, 0.22), (0.3, -0.5, 0.8, 0.42, 0.08), (-0.3, -0.5, 0.55, 0.4, -0.04)):
        foot, top = c + V((u * R, y * R, -0.3 * R)), c + V(((u + lean) * R, y * R, h * R))
        q = foot.lerp(top, 0.62)
        o.rod(p("Ice"), foot, q, r * R, r * R * 0.42, 5)
        o.rod(p("Snow"), q - (top - foot) * 0.04, top, r * R * 0.52, 0.03, 5)
    for u, y, h in ((-0.7, -0.3, 0.42), (-0.25, -0.5, 0.55), (0.25, -0.45, 0.48), (0.72, -0.25, 0.4)):  # stalactites
        o.rod(p("Ice"), c + V((u * R, y * R, -0.42 * R)), c + V((u * R, y * R, (-0.42 - h) * R)), R * 0.15, 0.02, 5)


@haltere(22, "OCÉAN", {"Deep": "1457C8", "Water": "2FB4F0", "Foam": "F2FDFF"})
def ocean(p, x, R):  # une grande vague qui s'enroule
    c = V((x + 0.15 + R * 1.05, 0, 0))
    collier(p, "Deep", x - 0.05, 0.42, 0.7)
    wave = [(-0.7, -0.92), (-1.0, -0.5), (-1.04, 0.1), (-0.9, 0.75), (-0.55, 1.3), (0.0, 1.62), (0.6, 1.62), (1.08, 1.32), (1.3, 0.86), (1.2, 0.5),
            (1.06, 0.82), (0.72, 1.04), (0.34, 0.98), (0.1, 0.68), (0.1, 0.3), (0.34, 0.02), (0.8, -0.12), (1.3, -0.4), (1.35, -0.72), (1.0, -0.96), (0.1, -1.0)]
    plaque(p("Deep"), wave, R * 1.15, c, R * 0.98)
    inner = [(-0.62, -0.74), (-0.82, -0.4), (-0.86, 0.1), (-0.72, 0.68), (-0.4, 1.12), (0.05, 1.38), (0.55, 1.38), (0.95, 1.14), (0.7, 1.2), (0.25, 1.14), (-0.1, 0.8), (-0.14, 0.25), (0.16, -0.18), (0.7, -0.34), (1.12, -0.56), (0.9, -0.78), (0.1, -0.82)]
    plaque(p("Water"), inner, R * 1.35, c, R * 0.98)
    for u, v, r in ((-0.98, 0.62, 0.15), (-0.66, 1.24, 0.2), (-0.1, 1.62, 0.23), (0.5, 1.7, 0.25), (1.05, 1.42, 0.25), (1.32, 0.95, 0.22), (1.22, 0.55, 0.16), (1.36, -0.45, 0.2), (0.95, -0.2, 0.17), (1.62, 1.5, 0.12), (0.2, 2.0, 0.1), (1.55, 0.2, 0.1)):
        o.ball(p("Foam"), c + V((u * R, 0, v * R)), (r * R, r * R * (2.6 if r > 0.14 else 1), r * R), segs=8)
    for s in (-1, 1):
        tube(p("Foam"), [c + V((u * R, s * R * 0.69, v * R)) for u, v in ((-0.62, -0.5), (-0.6, 0.1), (-0.42, 0.7), (0.0, 1.14))], lambda t: 0.09 * math.sin(math.pi * (0.1 + 0.8 * t)) + 0.01, segs=5)


@haltere(23, "ABYSSES", {"Skin": "27359E", "Deep": "10163F", "Glow": "4FF6FF*"})
def abysses(p, x, R):  # une boule sombre d'où sortent des tentacules lumineux
    c = V((x + 0.1 + R * 1.02, 0, 0))
    collier(p, "Skin", x - 0.05, 0.5, 0.5)
    o.ball(p("Deep"), c + V((0, 0, -0.12 * R)), R * 0.86, segs=14)

    def tentacule(foot, pts, r):
        path = [c + V((u * R, y * R, v * R)) for u, y, v in [foot] + pts]
        tube(p("Skin"), path, lambda t: r * R * (1 - 0.82 * t), segs=6)
        for i in range(1, len(path) - 1):
            q = r * R * (1 - 0.82 * i / (len(path) - 1))
            o.ball(p("Glow"), path[i] + V((0, -q * 0.9, 0)), q * 0.42, segs=5)

    tentacule((-0.4, -0.3, 0.3), [(-0.62, -0.5, 0.8), (-0.55, -0.5, 1.3), (-0.18, -0.45, 1.6), (0.12, -0.4, 1.4), (0.02, -0.4, 1.12), (-0.2, -0.4, 1.18)], 0.27)
    tentacule((0.35, 0.1, 0.4), [(0.55, 0.1, 1.0), (0.45, 0.1, 1.6), (0.7, 0.05, 2.1), (1.15, 0, 2.15), (1.3, 0, 1.8), (1.05, 0, 1.62)], 0.3)
    tentacule((0.6, -0.3, 0.0), [(1.05, -0.45, 0.3), (1.5, -0.45, 0.7), (1.95, -0.4, 0.62), (2.02, -0.4, 0.22), (1.72, -0.4, 0.14)], 0.27)
    tentacule((0.45, -0.55, -0.35), [(0.95, -0.7, -0.55), (1.45, -0.65, -0.72), (1.85, -0.6, -0.5), (1.8, -0.6, -0.2)], 0.24)
    tentacule((-0.2, -0.75, -0.1), [(-0.5, -0.98, -0.35), (-0.3, -1.05, -0.68), (0.1, -1.05, -0.62), (0.12, -1.02, -0.35)], 0.22)


@haltere(24, "TOXIQUE", {"Barrel": "4C4668", "Hoop": "FFC52E", "Slime": "B4F52A*"})
def toxique(p, x, R):  # un bidon qui déborde de boue verte
    c = V((x + 0.1 + R * 0.92, 0, 0))
    collier(p, "Barrel", x - 0.05, 0.4, 0.5)
    debout(p("Barrel"), [(-0.98 * R, 0), (-0.98 * R, 0.8 * R), (-0.4 * R, 0.84 * R), (0.3 * R, 0.84 * R), (0.9 * R, 0.8 * R), (0.9 * R, 0)], c, 16)
    for z in (-0.92, -0.34, 0.26, 0.84):
        o.band(p("Hoop" if abs(z) < 0.5 else "Barrel"), 0.86 * R, 0.86 * R, 0.15 * R, T(c + V((0, 0, z * R))), 16, 6)
    debout(p("Slime"), [(0.86 * R, 0), (0.86 * R, 0.9 * R), (1.0 * R, 0.94 * R), (1.14 * R, 0.76 * R), (1.24 * R, 0.4 * R), (1.26 * R, 0)], c, 14)
    for a, low, r in ((-128, -0.15, 0.17), (-98, 0.42, 0.15), (-66, -0.62, 0.21), (-36, 0.2, 0.16), (0, -0.3, 0.17), (100, 0.0, 0.2), (180, 0.35, 0.14)):  # coulures
        d = V((math.cos(math.radians(a)), math.sin(math.radians(a)), 0)) * R * 0.88
        o.tine(p("Slime"), c + d + V((0, 0, R)), c + d * 1.03 + V((0, 0, low * R)), r0=r * R * 1.2, r1=r * R * 0.8, segs=6)
        o.ball(p("Slime"), c + d * 1.03 + V((0, 0, low * R)), r * R * 1.05, segs=7)
    for u, y, v, r in ((-0.3, -0.2, 1.36, 0.27), (0.32, -0.1, 1.42, 0.36), (0.05, -0.1, 1.9, 0.2), (0.62, 0, 2.15, 0.15), (-0.32, 0, 2.3, 0.12)):  # bulles
        o.ball(p("Slime"), c + V((u * R, y * R, v * R)), r * R, segs=8)


@haltere(25, "RADIOACTIF", {"Dark": "2B2C33", "Glow": "B9FF3A*", "Yellow": "FFD21F"}, biseau={"Dark": 0.05, "Yellow": 0.04})
def radioactif(p, x, R):  # le symbole radioactif en relief, autour d'un cœur qui brille
    c = V((x + 0.15 + R * 0.98, 0, 0))
    collier(p, "Dark", x - 0.05, 0.45, 0.5)

    def pale(mid, r0, r1, half, n=6):
        arc = [math.radians(mid - half + 2 * half * i / n) for i in range(n + 1)]
        return [(r1 * math.cos(a), r1 * math.sin(a)) for a in arc] + [(r0 * math.cos(a), r0 * math.sin(a)) for a in reversed(arc)]

    for mid in (30, 150, 270):
        plaque(p("Yellow"), pale(mid, 0.36, 0.99, 31), R * 0.7, c, R)
        plaque(p("Dark"), pale(mid, 0.46, 0.89, 26), R * 0.86, c, R)
    o.ball(p("Glow"), c, R * 0.3, segs=12)
    o.band(p("Glow"), R * 0.66, R * 0.66, R * 0.2, T(c) @ FACE, 24, 6)
    for u, v, q in ((0.72, 1.28, 0.13), (0.1, 1.4, 0.1), (1.15, 1.0, 0.09)):  # trois lueurs qui s'échappent
        o.ball(p("Glow"), c + V((u, 0, v)) * R, q * R, segs=7)


@haltere(26, "BRAISE", {"Iron": "3C2C34", "Coal": "7A2A1C", "Ember": "FF8A24*"}, facettes={"Coal"})
def braise(p, x, R):  # un brasero de fer plein de charbons rouges
    c = V((x + 0.15 + R, 0, 0))
    collier(p, "Iron", x - 0.05, 0.42, 0.5)
    debout(p("Ember"), [(-0.7 * R, 0), (-0.62 * R, 0.4 * R), (-0.3 * R, 0.7 * R), (0.2 * R, 0.8 * R), (0.5 * R, 0.6 * R), (0.62 * R, 0)], c, 12)
    debout(p("Iron"), [(-0.98 * R, 0), (-0.98 * R, 0.5 * R), (-0.86 * R, 0.5 * R), (-0.78 * R, 0.24 * R), (-0.7 * R, 0.46 * R), (-0.6 * R, 0.5 * R), (-0.6 * R, 0)], c, 10)
    for z, r in ((-0.22, 0.86), (0.3, 1.0)):
        o.band(p("Iron"), r * R, r * R, 0.15 * R, T(c + V((0, 0, z * R))), 16, 4)
    for k in range(8):  # barreaux à pointe
        d = V((math.cos(math.radians(45 * k + 22)), math.sin(math.radians(45 * k + 22)), 0))
        o.tine(p("Iron"), *[c + d * u * R + V((0, 0, v * R)) for u, v in ((0.42, -0.66), (0.84, -0.24), (0.98, 0.3), (1.14, 0.82))], r0=R * 0.1, r1=R * 0.04, segs=4)
    rng = random.Random(6)
    for k in range(9):
        a, q = 2 * math.pi * k * 0.382, 0.62 * math.sqrt(k / 9)
        roche(p("Coal" if k % 3 else "Ember"), c + V((q * math.cos(a), q * math.sin(a), 0.58 - 0.3 * q)) * R, R * rng.uniform(0.24, 0.32), 20 + k, 9)
    for u, y, h, lean, r in ((0.05, 0.1, 1.15, 0.2, 0.3), (-0.42, 0, 0.72, -0.18, 0.2), (0.45, -0.05, 0.85, 0.28, 0.22)):
        langue(p("Ember"), c + V((u, y, 0.62)) * R, h * R, lean * R, r * R)


@haltere(28, "MAGMA", {"Basalt": "35262E", "Magma": "FF5A14*", "Hot": "FFC63A*"}, facettes={"Basalt"})
def magma(p, x, R):  # des orgues de basalte, le magma entre les colonnes
    c, q = V((x + 0.1 + R * 1.12, 0, 0)), R * 0.4
    collier(p, "Basalt", x - 0.05, 0.46, 0.5)
    spots = [(0, 0, 1.75, 0.95), (1, 0, 1.0, 0.8), (-1, 0, 0.75, 0.7), (0.5, -0.87, 0.62, 0.9), (-0.5, -0.87, 1.2, 0.72), (0.5, 0.87, 1.4, 0.7), (-0.5, 0.87, 0.95, 0.72),
             (1.5, -0.87, 0.3, 0.5), (-1.5, -0.87, 0.2, 0.45), (0, -1.74, 0.1, 0.55), (1, -1.74, -0.2, 0.4), (-1, -1.74, 0.42, 0.42), (2, 0, 0.5, 0.42)]
    for i, (u, y, top, low) in enumerate(spots):
        at = c + V((u * q * 1.5, y * q * 1.5 * 0.9, 0))
        o.lathe(p("Basalt"), [(-low * R, 0), (-low * R, q * 0.6), ((-low + 0.14) * R, q * 0.76), (top * R - 0.12, q * 0.76), (top * R, q * 0.6), (top * R, 0)], T(at), 6)
        if i in (0, 3, 4, 7, 10):
            o.lathe(p("Hot"), [(top * R - 0.02, 0), (top * R - 0.02, q * 0.42), (top * R + 0.1, q * 0.36), (top * R + 0.1, 0)], T(at), 6)
    debout(p("Magma"), [(-0.8 * R, 0), (-0.7 * R, 0.6 * R), (-0.2 * R, 0.88 * R), (0.2 * R, 0.8 * R), (0.6 * R, 0.5 * R), (0.9 * R, 0)], c, 12)
    for u, y, z0, z1, r in ((0.02, -0.42, 1.68, 0.7, 0.14), (-0.52, -0.82, 1.1, -0.1, 0.13), (0.34, -0.8, 0.55, -0.5, 0.13)):  # coulées
        o.tine(p("Hot"), c + V((u, y, z0)) * R, c + V((u, y - 0.03, z1)) * R, r0=r * R * 0.8, r1=r * R, segs=6)
        o.ball(p("Hot"), c + V((u, y - 0.03, z1)) * R, r * R * 1.2, segs=7)


@haltere(29, "VOLCAN", {"Rock": "55302C", "Lava": "FF6A14*", "Smoke": "7A6A7C"}, facettes={"Rock"})
def volcan(p, x, R):  # un volcan en éruption sous son panache
    c = V((x + 0.05 + R * 1.18, 0, 0))
    bar(p, "Rock", x + 0.5, 0.17)

    def ring(z, r, seed):
        return [(R * r * (1 + 0.2 * noise.noise(V((math.cos(a) * 1.7, math.sin(a) * 1.7, seed)))) * math.cos(a), R * r * (1 + 0.2 * noise.noise(V((math.cos(a) * 1.7, math.sin(a) * 1.7, seed)))) * math.sin(a), z * R) for a in (2 * math.pi * i / 12 for i in range(12))]

    o.loft(p("Rock"), [ring(-0.96, 0.7, 1), ring(-0.7, 1.12, 1.2), ring(-0.35, 0.98, 1.6), ring(0.25, 0.68, 2.2), ring(0.85, 0.46, 2.6), ring(0.92, 0.32, 2.7), ring(0.7, 0.26, 2.7)], T(c))
    debout(p("Lava"), [(0.6 * R, 0), (0.62 * R, 0.3 * R), (0.88 * R, 0.33 * R), (0.96 * R, 0)], c, 10)
    for a, low, r in ((-112, -0.3, 0.13), (-72, -0.62, 0.16), (-35, 0.0, 0.12), (-150, 0.2, 0.11), (70, -0.3, 0.13)):
        pts = []
        for z in (0.9, 0.6, 0.25, -0.05, -0.35, -0.62):
            if z >= low:
                q = o.lerp([(-0.7, 1.12), (-0.35, 0.98), (0.25, 0.68), (0.85, 0.46), (0.92, 0.4)], z)
                f = math.radians(a + 9 * math.sin(5 * z))
                pts.append(c + V((q * math.cos(f), q * math.sin(f), z)) * R)
        o.tine(p("Lava"), *pts, r0=r * R * 0.8, r1=r * R, segs=5)
        o.ball(p("Lava"), pts[-1], r * R * 1.15, segs=6)
    for h, lean, r in ((1.15, 0.12, 0.26), (0.8, -0.5, 0.18), (0.85, 0.62, 0.18)):
        langue(p("Lava"), c + V((0, -0.05, 0.85)) * R, h * R, lean * R, r * R)
    for u, v, r in ((-0.72, 1.55, 0.12), (0.95, 1.6, 0.14), (0.5, 1.95, 0.1)):
        goutte(p("Lava"), c + V((u, -0.1, v)) * R, r * R)
    cloud = bmesh.new()
    for u, y, v, r in ((0.05, 0.3, 1.75, 0.36), (-0.3, 0.25, 2.15, 0.42), (0.35, 0.25, 2.25, 0.46), (0.0, 0.2, 2.6, 0.5), (0.72, 0.2, 2.6, 0.36), (-0.62, 0.2, 2.5, 0.32)):
        o.ball(cloud, c + V((u, y, v)) * R, r * R, segs=12)
    relief.join(p("Smoke"), relief.fuse(cloud, 0.12, 520))


# --- 31 à 40 : les puissances ------------------------------------------------------------------------------------------
@haltere(30, "FOUDRE", {"Bolt": "FFE324*", "Blue": "2F4FE8", "White": "FFFDE0*"}, facettes={"Blue"})
def foudre(p, x, R):  # un éclair géant
    c = V((x + 0.2 + R * 0.72, 0, 0))
    collier(p, "Blue", x - 0.05, 0.5, 0.8)
    bolt = [(u * 0.95, v * 0.8 + 0.06) for u, v in eclair()]
    plaque(p("Blue"), grossir(bolt, 0.1), R * 0.6, c, R)
    bombe(p("Bolt"), bolt, R * 0.86, c, R, 0.05)
    for u, v, k, turn in ((1.15, 0.75, 0.42, -28), (1.05, -0.5, 0.3, -70), (-0.5, 1.15, 0.32, 24)):
        plaque(p("White" if k < 0.4 else "Bolt"), eclair(), R * 0.2, c + V((u, -0.05, v)) * R, R * k, rot("Y", turn))
    for d in (0.05, 0.32):  # bobine autour de la barre
        o.band(p("Bolt!"), 0.42, 0.42, 0.13, T((x - 0.45 + d, 0, 0)) @ ALONG, 12, 4)


@haltere(31, "TEMPÊTE", {"Cloud": "4A5796", "Light": "A9B8F2", "Bolt": "FFE75A*"})
def tempete(p, x, R):  # un gros nuage d'orage qui lance ses éclairs
    c = V((x + 0.1 + R * 1.3, 0, R * 0.25))
    collier(p, "Cloud", x - 0.05, 0.46, 0.7)
    low, high = bmesh.new(), bmesh.new()
    for u, y, v, r in ((-0.82, 0, -0.02, 0.44), (-0.3, -0.1, -0.05, 0.54), (0.35, -0.05, -0.05, 0.56), (0.95, 0, 0.0, 0.46), (-0.45, 0, 0.45, 0.5), (0.55, 0.05, 0.42, 0.52)):
        o.ball(low, c + V((u, y, v)) * R, r * R, segs=12)
    for u, y, v, r in ((-0.38, -0.02, 0.82, 0.42), (0.12, 0, 1.05, 0.52), (0.66, 0, 0.78, 0.44), (-0.85, 0, 0.36, 0.3), (1.15, 0, 0.4, 0.3)):
        o.ball(high, c + V((u, y, v)) * R, r * R, segs=12)
    relief.join(p("Cloud"), relief.fuse(low, 0.12, 620))
    relief.join(p("Light"), relief.fuse(high, 0.12, 520))
    for u, y, v, k, turn in ((-0.5, -0.05, -0.72, 0.5, 8), (0.42, -0.05, -0.66, 0.56, -6), (1.05, -0.05, -0.6, 0.42, -20)):
        plaque(p("Bolt"), eclair(1.0), R * 0.2, c + V((u, y, v)) * R, R * k, rot("Y", turn))
    for u, v, k, turn in ((1.55, 0.95, 0.42, -62), (-0.75, 1.3, 0.34, 40)):
        plaque(p("Bolt"), eclair(1.0), R * 0.18, c + V((u, 0, v)) * R, R * k, rot("Y", turn))


@haltere(32, "OURAGAN", {"Wind": "DDF4FF", "Deep": "5A8FC4", "Rock": "6A4A3A"}, facettes={"Rock"})
def ouragan(p, x, R):  # une tornade en spirale, des débris pris dedans
    c = V((x + 0.05 + R * 1.1, 0, 0))
    collier(p, "Deep", x - 0.05, 0.42, 1.2)

    def au(f):  # axe tordu et rayon de l'entonnoir, du pied (0) au sommet (1)
        return V((0.14 * math.sin(f * 6) + 0.2 * f, 0, -0.8 + 2.5 * f)) * R, (0.13 + 1.02 * f ** 1.5) * R

    turns, n = 5.2, 74
    path = []
    for i in range(n):
        f = i / (n - 1)
        mid, q = au(f)
        a = -2 * math.pi * turns * f
        path.append(c + mid + V((q * math.cos(a), q * math.sin(a), 0)))
    tube(p("Wind"), path, lambda t: R * (0.12 + 0.14 * t) * min(1, (1 - t) * 9 + 0.15), segs=6)
    o.loft(p("Deep"), [[tuple(mid + V((q * 0.92 * math.cos(math.pi * k / 6), q * 0.92 * math.sin(math.pi * k / 6), 0))) for k in range(12)] for mid, q in (au(f) for f in (0.02, 0.25, 0.5, 0.75, 0.97))], T(c))
    for a, z, q, k in ((330, 0.5, 1.2, 0.2), (255, 1.0, 1.15, 0.15), (15, -0.35, 0.85, 0.16), (300, -0.5, 0.62, 0.12)):
        f = math.radians(a)
        roche(p("Rock"), c + V((q * math.cos(f) + 0.12, q * math.sin(f), z)) * R, k * R, int(a), 8)


@haltere(33, "PLASMA", {"Ring": "33206E", "Pink": "FF5CF0*", "White": "FFE9FF*"})
def plasma(p, x, R):  # une boule de plasma en cage, des arcs qui s'en échappent
    c = V((x + 0.15 + R, 0, 0))
    collier(p, "Ring", x - 0.05, 0.48, 0.4)
    o.ball(p("White"), c, R * 0.3, segs=12)
    for turn in (0, 60, -60):  # la cage : trois anneaux croisés
        o.band(p("Ring"), R * 0.92, R * 0.92, R * 0.14, T(c) @ rot("Z", turn) @ FACE, 20, 4)
    for s in (-1, 1):
        debout(p("Ring"), [(s * 0.8 * R, 0), (s * 0.8 * R, R * 0.3), (s * 0.97 * R, R * 0.22), (s * 0.97 * R, 0)], c, 10)
    rng = random.Random(9)
    for k in range(13):
        y, a = 1 - 2 * (k + 0.5) / 13, k * 2.4
        d = V((math.sqrt(1 - y * y) * math.cos(a), y, math.sqrt(1 - y * y) * math.sin(a)))
        side = d.orthogonal().normalized()
        pts = [c + d * R * 0.2] + [c + d * R * f + side * R * w * rng.uniform(0.6, 1.2) for f, w in ((0.42, 0.13), (0.6, -0.12), (0.76, 0.1))] + [c + d * R * 0.9]
        o.tine(p("Pink"), *pts, r0=R * 0.11, r1=R * 0.05, segs=4)
    for u, v, k, turn in ((1.22, 0.92, 0.34, 48), (0.3, 1.42, 0.36, 8), (1.4, -0.25, 0.26, 100)):
        plaque(p("Pink"), eclair(), R * 0.16, c + V((u, 0, v)) * R, R * k, rot("Y", turn))


@haltere(35, "FANTÔME", {"Hull": "2C5674", "Sail": "E2FFFB", "Glow": "6FF7E4*"})
def fantome(p, x, R):  # un vaisseau fantôme, voiles en lambeaux
    c = V((x + 0.1 + R * 1.2, 0, 0))
    collier(p, "Hull", x - 0.05, 0.42, 0.5)
    hull = [(-1.18, 0.42), (-1.12, -0.2), (-0.92, -0.66), (-0.55, -0.93), (0.4, -0.96), (0.85, -0.72), (1.2, -0.22), (1.5, 0.3), (1.05, 0.14), (0.7, -0.06), (-0.55, -0.06), (-0.72, 0.42)]
    bombe(p("Hull"), hull, R * 0.86, c, R, 0.09)
    for z, a, b in ((-0.24, -1.08, 1.12), (-0.54, -0.94, 0.92)):  # deux lisses qui brillent
        o.box(p("Glow"), c + V(((a + b) / 2, 0, z)) * R, ((b - a) * R, R * 0.9, R * 0.07))
    o.rod(p("Hull"), c + V((1.2, 0, 0.12)) * R, c + V((1.85, 0, 0.55)) * R, R * 0.09, R * 0.04, 6)
    for u, h in ((-0.42, 1.75), (0.46, 2.15)):
        o.rod(p("Hull"), c + V((u, 0.05, -0.1)) * R, c + V((u, 0.05, h)) * R, R * 0.09, R * 0.05, 6)
        plaque(p("Glow"), [(0, 0.14), (0.42, 0.06), (0.26, 0.0), (0.42, -0.1), (0, -0.06)], 0.1, c + V((u, 0.05, h - 0.1)) * R, R)
        for v, w, tall in ((h * 0.5 + 0.02, 0.46, 0.62), (h * 0.86, 0.36, 0.5)):
            o.rod(p("Hull"), c + V((u - w - 0.06, 0, v)) * R, c + V((u + w + 0.06, 0, v)) * R, R * 0.055, R * 0.055, 5)
            torn = [(-w, 0), (-w * 1.12, -tall * 0.5), (-w * 0.95, -tall), (-w * 0.6, -tall * 0.72), (-w * 0.3, -tall * 1.05), (0, -tall * 0.78), (w * 0.35, -tall), (w * 0.6, -tall * 0.66), (w * 1.02, -tall * 0.92), (w * 1.12, -tall * 0.45), (w, 0)]
            plaque(p("Sail"), torn, R * 0.12, c + V((u, -0.06, v)) * R, R)
    for u, v, q in ((-0.95, 0.62, 0.15), (1.5, 0.95, 0.09), (1.75, 1.4, 0.07)):  # lanterne de poupe, feux follets
        goutte(p("Glow"), c + V((u, 0, v)) * R, q * R)


@haltere(36, "SPECTRE", {"Blade": "D3E4EA+", "Dark": "1E3440", "Soul": "3FF5CF*"}, facettes={"Blade"})
def spectre(p, x, R):  # deux faux autour d'une âme en lanterne
    c = V((x + 0.1 + R * 1.42, 0, 0))
    collier(p, "Dark", x - 0.05, 0.42, 1.3)

    def faux(r, a0, a1, w, y, n=9):
        """Lame en croissant, large au pied et pointue au bout."""
        out, inn = [], []
        for i in range(n + 1):
            f = i / n
            a = math.radians(a0 + (a1 - a0) * f)
            out.append((r * math.cos(a), r * math.sin(a)))
            q = r - w * (1 - f) ** 0.7
            inn.append((q * math.cos(a), q * math.sin(a)))
        pts = out + list(reversed(inn[:-1]))
        bombe(p("Blade"), pts, R * 0.26, c + V((0, y, 0)), R, 0.045)

    faux(1.62, 150, 12, 0.6, 0.18)
    faux(0.99, -20, -152, 0.34, -0.1)
    o.tine(p("Dark"), c + V((-1.15, 0.18, -0.1)) * R, c + V((-1.12, 0.18, 0.4)) * R, c + V((-1.0, 0.18, 0.95)) * R, r0=R * 0.17, r1=R * 0.15, segs=6)
    o.ball(p("Soul"), c, R * 0.44, segs=12)
    for u, h, lean, r in ((0, 1.15, 0.22, 0.34), (-0.22, 0.75, -0.2, 0.22), (0.26, 0.8, 0.34, 0.22)):
        langue(p("Soul"), c + V((u, -0.02, 0.18)) * R, h * R, lean * R, r * R)
    for z, r in ((-0.52, 0.42), (0.02, 0.56)):  # la lanterne : cercles et barreaux
        o.band(p("Dark"), r * R, r * R, R * 0.1, T(c + V((0, 0, z * R))), 12, 4)
    for k in range(5):
        d = V((math.cos(math.radians(72 * k + 18)), math.sin(math.radians(72 * k + 18)), 0))
        o.tine(p("Dark"), *[c + d * u * R + V((0, 0, v * R)) for u, v in ((0.3, -0.62), (0.44, -0.45), (0.57, 0.02), (0.44, 0.5))], r0=R * 0.07, r1=R * 0.05, segs=4)
    debout(p("Dark"), [(-0.82 * R, 0), (-0.62 * R, 0.4 * R), (-0.5 * R, 0.4 * R), (-0.5 * R, 0)], c, 8)


@haltere(37, "MAUDIT", {"Dark": "2A1844", "Curse": "B53CFF*", "Iron": "77729C+", "Lock": "FFC02E+"}, facettes={"Dark"})
def maudit(p, x, R):  # une boule scellée : chaînes croisées, clous plantés, cadenas
    c = V((x + 0.2 + R * 0.98, 0, 0))
    collier(p, "Iron", x - 0.05, 0.46, 0.5)
    o.ball(p("Curse"), c, R * 0.8, segs=12)
    croute(p("Dark"), c, R * 0.93, 31, 13)
    for turn in (38, -38):
        chaine(p("Iron"), [c + rot("Y", turn) @ V((R * math.cos(a), R * math.sin(a), 0)) for a in (2 * math.pi * i / 8 for i in range(8))], R * 0.42)
    for a, tilt, h in ((90, 0, 1.75), (48, 0, 1.55), (132, 0, 1.3), (6, 0, 1.45)):  # clous
        f = math.radians(a)
        d = V((math.cos(f), 0, math.sin(f)))
        o.rod(p("Iron"), c + d * R * 0.6, c + d * R * h, R * 0.07, R * 0.1, 5)
        o.disc(p("Iron"), c + d * R * h, d, R * 0.22, R * 0.13, 8)
    lock = c + V((0, -1.1, -0.1)) * R
    o.box(p("Lock"), lock, (R * 0.72, R * 0.28, R * 0.56))
    tube(p("Lock"), [lock + V((u, 0, v)) * R for u, v in ((-0.22, 0.24), (-0.22, 0.48), (0, 0.64), (0.22, 0.48), (0.22, 0.24))], R * 0.075, segs=6)
    o.disc(p("Curse"), lock + V((0, -0.14, 0.07)) * R, (0, 1, 0), R * 0.12, 0.08, 8)
    o.box(p("Curse"), lock + V((0, -0.14, -0.1)) * R, (R * 0.11, 0.08, R * 0.2))


@haltere(38, "DÉMON", {"Skin": "7E0E22", "Horn": "2B1620", "Glow": "FF4A2A*"})
def demon(p, x, R):  # deux grosses cornes de bélier, une boule griffée, une queue fourchue
    c = V((x + 0.15 + R * 0.98, 0, 0))
    collier(p, "Horn", x - 0.05, 0.48, 0.5)
    o.ball(p("Skin"), c + V((0, 0, -0.12 * R)), (R * 0.88, R * 0.86, R * 0.86), segs=16)
    for s in (-1, 1):
        path = [(0.36, 0.42), (0.58, 0.95), (0.72, 1.45), (0.62, 1.95), (0.3, 2.3)]
        pts = [c + V((s * u, -0.05, v)) * R for u, v in path]
        tube(p("Horn"), pts, lambda t: R * (0.31 - 0.28 * t), segs=8)
        for i, r in ((1, 0.27), (2, 0.2), (3, 0.13)):  # anneaux de la corne
            d = (pts[i + 1] - pts[i - 1]).normalized()
            o.disc(p("Glow"), pts[i], d, r * R, R * 0.07, 9)
        o.band(p("Horn"), R * 0.32, R * 0.32, R * 0.14, T(c + V((s * 0.36, -0.05, 0.5)) * R) @ rot("Y", s * 22), 10, 5)
    for k, (u, h) in enumerate(((-0.34, 0.42), (0, 0.56), (0.34, 0.42))):  # trois coups de griffe
        for s in (-1, 1):
            pts = []
            for f in (-1, -0.4, 0.3, 1):
                a, z = u + 0.12 * f, -0.14 + h * f
                pts.append(c + V((a * 0.88, s * math.sqrt(max(0, 1 - a * a - (z + 0.12) ** 2 * 1.3)) * 0.88, z)) * R)
            tube(p("Glow"), pts, lambda t: R * 0.075 * math.sin(math.pi * (0.08 + 0.84 * t)) + 0.01, segs=5)
    tail = [c + V((u, 0.1, v)) * R for u, v in ((0.6, -0.5), (1.1, -0.74), (1.55, -0.6), (1.75, -0.15), (1.62, 0.3), (1.78, 0.68))]
    tube(p("Skin"), tail, lambda t: R * (0.17 - 0.09 * t), segs=6)
    plaque(p("Glow"), [(0, 0.5), (0.3, -0.08), (0.08, 0.0), (0, -0.12), (-0.08, 0.0), (-0.3, -0.08)], R * 0.16, tail[-1] + V((0.02, 0, 0.05)) * R, R, rot("Y", 14))


@haltere(39, "ENFER", {"Stone": "45161C", "Hell": "FF6A14*", "Hot": "FFD03A*", "Iron": "241218"}, facettes={"Stone"}, biseau={"Stone": 0.04})
def enfer(p, x, R):  # la porte des Enfers : arche en ogive, herse, flammes
    c = V((x + 0.1 + R * 1.08, 0, 0))
    collier(p, "Iron", x - 0.05, 0.5, 0.5)

    def ogive(w, top, low, n=5):
        side = [(w * math.cos(a) ** 0.8, 0.55 + (top - 0.55) * math.sin(a)) for a in (math.pi / 2 * i / n for i in range(n))]
        return [(w, low)] + side + [(0, top)] + [(-u, v) for u, v in reversed(side)] + [(-w, low)]

    outer, inner = ogive(0.98, 1.62, -0.8), ogive(0.62, 1.2, -0.8)
    vs = [[p("Stone").verts.new(c + V((u, y, v)) * R) for u, v in line] for y, line in ((-0.36, outer), (0.36, outer), (0.36, inner), (-0.36, inner))]
    m = len(outer)
    for a, b in zip(vs, vs[1:] + vs[:1]):
        for k in range(m - 1):
            p("Stone").faces.new((a[k], b[k], b[k + 1], a[k + 1]))
    p("Stone").faces.new([v[0] for v in vs])
    p("Stone").faces.new([v[-1] for v in reversed(vs)])
    o.box(p("Stone"), c + V((0, 0, -0.88)) * R, (R * 2.2, R * 1.1, R * 0.2))
    o.box(p("Stone"), c + V((0, -0.16, -0.76)) * R, (R * 1.7, R * 1.1, R * 0.14))
    plaque(p("Hell"), ogive(0.68, 1.26, -0.8), R * 0.3, c, R)
    for u, h, lean, r in ((0, 1.5, 0.08, 0.3), (-0.3, 0.95, -0.05, 0.2), (0.32, 1.05, 0.05, 0.2)):  # le feu derrière la herse
        for s in (-1, 1):
            plaque(p("Hot"), flamme(h, r * 1.7, lean), 0.08, c + V((u, s * 0.17, -0.7)) * R, R)
    for u in (-0.36, 0, 0.36):
        for s in (-1, 1):
            o.rod(p("Iron"), c + V((u, s * 0.26, -0.7)) * R, c + V((u, s * 0.26, 1.18 - abs(u) * 0.9)) * R, R * 0.05, R * 0.05, 5)
    for s in (-1, 1):
        o.box(p("Iron"), c + V((0, s * 0.26, 0.2)) * R, (R * 1.3, R * 0.07, R * 0.1))
        o.rod(p("Stone"), c + V((s * 0.98, 0, 0.5)) * R, c + V((s * (0.98 if s < 0 else 1.05), 0, 1.75)) * R, R * 0.2, 0.03, 5)  # flèches
        o.box(p("Stone"), c + V((s * 0.96, 0, -0.1)) * R, (R * 0.3, R * 0.9, R * 1.3))
    for u, v, h, lean, r in ((0, 1.5, 1.15, 0.2, 0.28), (-0.42, 1.2, 0.8, -0.12, 0.22), (0.45, 1.2, 0.9, 0.3, 0.22)):
        langue(p("Hell"), c + V((u, 0, v)) * R, h * R, lean * R, r * R)
        langue(p("Hot"), c + V((u, -0.2, v)) * R, h * 0.6 * R, lean * 0.5 * R, r * 0.6 * R, 5)


# --- 41 à 50 : les légendes --------------------------------------------------------------------------------------------
@haltere(41, "DRAGON D'OR", {"Gold": "FFC12E+", "Web": "F08A1C", "Shell": "A81B38", "Fire": "FF5A1E*"}, facettes={"Shell"})
def dragon_or(p, x, R):  # un dragon d'or sort de son œuf rouge sombre : grandes ailes, griffes sur le bord, queue par le côté
    collier(p, "Gold", x, 0.5)
    egg = [(-1.0, 0.34), (-0.84, 0.66), (-0.5, 0.92), (-0.1, 1.02), (0.3, 0.94), (0.6, 0.78)]  # (hauteur, rayon)
    debout(p("Shell"), [(-R, 0)] + [(z * R, r * R) for z, r in egg] + [(0.6 * R, 0)], V((0, 0, 0)), 12)
    m, low, mid, high = 7, [], [], []  # la coquille cassée, en dents
    for k in range(2 * m):
        a, up = math.pi * k / m, k % 2
        d = V((math.cos(a), math.sin(a), 0))
        low.append((d * 0.8 + V((0, 0, 0.52))) * R)
        high.append((d * (0.74 if up else 0.7) + V((0, 0, 1.06 + 0.14 * math.sin(3 * a) if up else 0.64))) * R)
        mid.append((d * 0.6 + V((0, 0, 0.6))) * R)
    o.loft(p("Shell"), [low, high, mid])
    o.ball(p("Fire"), V((0, 0, 0.62)) * R, (R * 0.64, R * 0.64, R * 0.34), segs=10)
    for s in (-1, 1):  # fentes de la coquille, où passe la lumière, devant et derrière
        for pts in (((-0.5, 0.62), (-0.3, 0.3), (-0.42, 0.06), (-0.16, -0.22), (-0.24, -0.5)), ((0.42, 0.62), (0.52, 0.34), (0.34, 0.12), (0.44, -0.12)), ((-0.3, 0.3), (-0.04, 0.18), (0.08, -0.06))):
            line = [V((u, s * math.sqrt(max(0.05, o.lerp(egg, v) ** 2 - u * u)) * 0.985, v)) * R for u, v in pts]
            tube(p("Fire"), line, lambda t: R * (0.065 - 0.05 * t), segs=4)
    web = [(0.28, 0.72), (0.6, 1.5), (1.0, 2.42), (1.75, 2.72), (2.6, 2.6), (2.0, 2.0), (2.7, 1.5), (1.86, 1.3), (2.05, 0.7), (1.2, 0.86), (0.4, 0.5)]
    def dresse(u, v, a=math.radians(24)):  # aile relevée autour de l'épaule
        return 0.42 + (u - 0.3) * 0.76 * math.cos(a) - (v - 0.6) * 0.76 * math.sin(a), 0.6 + (u - 0.3) * 0.76 * math.sin(a) + (v - 0.6) * 0.76 * math.cos(a)

    web = [dresse(u + 0.32, v) for u, v in web]
    wrist = V((*dresse(1.3, 2.34), 0)).xzy + V((0, 0.16, 0))
    for s in (-1, 1):
        plaque(p("Web"), [(s * u, v) for u, v in web], R * 0.12, V((0, 0.16, 0)) * R, R)
        o.tine(p("Gold"), *[V((s * u, 0.16, v)) * R for u, v in ((0.34, 0.6), dresse(0.84, 1.45), (wrist.x, wrist.z), dresse(1.34, 2.95))], r0=R * 0.24, r1=R * 0.04, segs=6)
        for u, v in (dresse(3.0, 2.62), dresse(3.1, 1.48), dresse(2.44, 0.66)):
            o.tine(p("Gold"), V((s * wrist.x, 0.16, wrist.z)) * R, V((s * (wrist.x + u) / 2, 0.16, (wrist.z + v) / 2 + 0.12)) * R, V((s * u, 0.16, v)) * R, r0=R * 0.14, r1=R * 0.04, segs=5)
        for k in (-1, 0, 1):  # une patte agrippée au bord cassé
            a = math.radians(-90 + s * 38 + k * 13)
            d = V((math.cos(a), math.sin(a), 0))
            o.tine(p("Gold"), *[(d * q + V((0, 0, z))) * R for q, z in ((0.5, 0.86), (0.82, 0.98), (1.02, 0.66), (1.0, 0.36))], r0=R * 0.13, r1=R * 0.03, segs=5)
    tail = lisse([V(q) * R for q in ((0.7, -0.3, -0.42), (1.25, -0.4, -0.72), (1.75, -0.3, -0.62), (1.92, -0.1, -0.15), (1.72, 0, 0.2))], 1)
    tube(p("Gold"), tail, lambda t: R * (0.22 - 0.13 * t), segs=6)
    plaque(p("Gold"), [(0, 0.56), (0.32, 0.08), (0.1, 0.1), (0, -0.05), (-0.1, 0.1), (-0.32, 0.08)], R * 0.16, tail[-1], R, rot("Y", -24))


@haltere(42, "PHÉNIX", {"Red": "F0264E", "Orange": "FF7E1C*", "Gold": "FFD63A*"})
def phenix(p, x, R):  # une aile de plumes de feu autour d'un œuf d'or
    c = V((x + 0.15 + R * 0.72, 0, 0))
    collier(p, "Red", x - 0.05, 0.5, 0.5)
    o.ball(p("Gold"), c, (R * 0.5, R * 0.5, R * 0.6), segs=14)
    tour(p("Red"), [(c.x - R * 0.56, 0), (c.x - R * 0.56, R * 0.42), (c.x - R * 0.3, R * 0.56), (c.x - R * 0.3, 0)], 12)
    n = 8
    for i in range(n):
        f = i / (n - 1)
        a, h = 104 - 134 * f, 2.35 - 0.2 * math.cos(f * 7) - 0.75 * f
        turn = rot("Y", 90 - a)
        for color, y, k, w in (("Red", 0.2, 1.0, 0.56), ("Orange", 0.02, 0.74, 0.42), ("Gold", -0.16, 0.48, 0.28)):
            plaque(p(color), flamme(h * k, w, 0.16 * k), R * 0.16, c + V((0, y * R, 0)), R, turn)
        d = V((math.cos(math.radians(a)), 0, math.sin(math.radians(a))))
        o.ball(p("Gold"), c + V((0, 0.1 * R, 0)) + d * R * h * 0.76 + turn @ V((0.09 * R, 0, 0)), (R * 0.1, R * 0.12, R * 0.1), segs=6)


@haltere(43, "TITAN", {"Steel": "C2CDF0+", "Dark": "38426E", "Rune": "58DCFF*"}, facettes={"Steel"}, biseau={"Steel": 0.06, "Dark": 0.05})
def titan(p, x, R):  # un marteau de guerre colossal, gravé d'une rune
    c = V((x + 0.1 + R * 0.86, 0, 0))
    collier(p, "Dark", x - 0.05, 0.5, 0.5)

    def bloc(bm, z0, z1, hx, hy, cut, taper=0.0):
        rows = []
        for z, k in ((z0, 1 - taper), (z0 + 0.12, 1), (z1 - 0.12, 1), (z1, 1 - taper)):
            pts = [(-hx + cut, -hy), (hx - cut, -hy), (hx, -hy + cut), (hx, hy - cut), (hx - cut, hy), (-hx + cut, hy), (-hx, hy - cut), (-hx, -hy + cut)]
            rows.append([(u * k * R, v * k * R, z * R) for u, v in pts])
        o.loft(bm, rows, T(c))

    bloc(p("Dark"), -0.6, 1.2, 0.66, 0.6, 0.2)
    bloc(p("Steel"), -0.98, -0.3, 0.86, 0.8, 0.24, 0.14)
    bloc(p("Steel"), 0.9, 1.62, 0.86, 0.8, 0.24, 0.14)
    for z in (-0.18, 0.78):
        bloc(p("Rune"), z - 0.06 - 0.06, z + 0.06 + 0.06, 0.7, 0.64, 0.2)
    for s in (-1, 1):
        for a, b in (((-0.0, -0.02), (0.0, 0.62)), ((0, 0.62), (0.26, 0.4)), ((0, 0.62), (-0.26, 0.4)), ((0, 0.3), (0.26, 0.08)), ((0, 0.3), (-0.26, 0.08))):
            o.box(p("Rune"), (0, 0, 0), (R * 0.09, 0.14, (V(b) - V(a)).length * R + 0.12), T(c + V(((a[0] + b[0]) / 2, s * 0.6, (a[1] + b[1]) / 2)) * R) @ rot("Y", math.degrees(math.atan2(b[0] - a[0], b[1] - a[1]))))
        for z in (-0.64, 1.26):
            for u in (-0.42, 0.42):
                o.disc(p("Dark"), c + V((u, s * 0.8, z)) * R, (0, 1, 0), R * 0.11, 0.14, 6)
    tour(p("Steel"), [(c.x + 0.5 * R, 0), (c.x + 0.5 * R, 0.4 * R), (c.x + 0.9 * R, 0.36 * R), (c.x + 1.75 * R, 0)], 4)
    o.rod(p("Steel"), c + V((0, 0, 1.6)) * R, c + V((0, 0, 2.2)) * R, R * 0.36, 0.02, 4)


@haltere(44, "ANGE", {"White": "FFFFFF", "Shade": "BFD0F7", "Gold": "FFC22E+", "Light": "FFF3C0*"})
def ange(p, x, R):  # une harpe d'or entre deux grandes ailes, posée sur un nuage, l'auréole au-dessus
    collier(p, "Gold", x, 0.5)
    cloud = bmesh.new()
    for u, y, v, r in ((-0.95, 0, -0.62, 0.36), (-0.42, -0.1, -0.52, 0.48), (0.25, -0.1, -0.5, 0.5), (0.9, 0, -0.6, 0.4), (0, 0.3, -0.6, 0.4)):
        o.ball(cloud, V((u, y, v)) * R, r * R, segs=12)
    relief.join(p("White"), relief.fuse(cloud, 0.16, 300))
    for s in (-1, 1):  # les deux bras de la harpe, enroulés en haut
        arm = lisse([(0.1, -0.12), (0.52, 0.0), (0.72, 0.45), (0.58, 0.95), (0.44, 1.35), (0.6, 1.68), (0.86, 1.6), (0.82, 1.36)], 1)
        tube(p("Gold"), [V((s * q[0], -0.12, q[1])) * R for q in ((v.x, v.y) for v in arm)], lambda t: R * (0.17 - 0.07 * t), segs=5)
    for z, w in ((1.22, 0.5), (0.02, 0.42)):
        o.rod(p("Gold"), V((-w, -0.12, z)) * R, V((w, -0.12, z)) * R, R * 0.1, R * 0.1, 7)
    for k in range(5):
        u = (k - 2) * 0.17
        o.rod(p("Gold"), V((u, -0.16, 0.0)) * R, V((u, -0.16, 1.22)) * R, R * 0.028, R * 0.028, 3)
    plaque(p("Light"), [(-0.5, 0.02), (-0.62, 0.45), (-0.5, 0.9), (-0.42, 1.24), (0.42, 1.24), (0.5, 0.9), (0.62, 0.45), (0.5, 0.02)], R * 0.08, V((0, -0.04, 0)) * R, R)
    o.band(p("Gold"), R * 0.6, R * 0.6, R * 0.17, T(V((0, -0.1, 2.3)) * R) @ rot("X", 20), 18, 5)
    for s in (-1, 1):  # chaque aile : trois rangs de plumes en éventail
        for color, y, n, a0, a1, h0, h1, w in (("Shade", 0.34, 6, 72, -8, 2.5, 1.45, 0.52), ("White", 0.2, 4, 64, 2, 1.75, 1.05, 0.56), ("Shade", 0.06, 2, 48, 14, 1.15, 0.85, 0.6)):
            for i in range(n):
                f = i / (n - 1)
                a, h = a0 + (a1 - a0) * f, h0 + (h1 - h0) * f
                plaque(p(color), [(s * u, v) for u, v in plume(h, w, 0.16)], R * 0.15, V((s * (0.42 + 0.12 * f), y, 0.42 - 0.42 * f)) * R, R, rot("Y", s * (90 - a)))


@haltere(45, "DIVIN", {"Gold": "FFBE2A+", "Light": "FFF6C4*", "White": "FFFFFF"}, facettes={"Gold"})
def divin(p, x, R):  # un ostensoir : cœur de lumière, couronne de rayons
    c = V((x + 0.2 + R * 1.02, 0, 0))
    collier(p, "Gold", x - 0.05, 0.5, 0.5)
    long, court = borne(1.85), borne(1.32)
    plaque(p("Gold"), rays(12, lambda a: long(a) * (1 if round(a) % 60 == 30 else 0.84), 0.56), R * 0.2, c + V((0, 0.1 * R, 0)), R)
    plaque(p("Light"), rays(12, lambda a: court(a) * 0.96, 0.54, 105), R * 0.14, c + V((0, 0.06 * R, 0)), R)
    anneau(p("Gold"), T(c) @ FACE, R * 0.46, R * 0.7, R * 0.56, segs=24)
    anneau(p("White"), T(c) @ FACE, R * 0.52, R * 0.63, R * 0.68, segs=24)
    o.ball(p("Light"), c, R * 0.44, segs=14)
    for a in (90, 30, -30, 150):
        d = V((math.cos(math.radians(a)), 0, math.sin(math.radians(a))))
        for s in (-1, 1):
            o.lathe(p("Light"), [(-0.13 * R, 0), (0, 0.1 * R), (0.13 * R, 0)], T(c + d * 0.6 * R + V((0, s * 0.33 * R, 0))), 4)


@haltere(46, "LUNE", {"Moon": "F4F2FF", "Shade": "B4B8DC", "Star": "FFDE5C*"})
def lune(p, x, R):  # un croissant de lune, une étoile accrochée dedans
    c = V((x + 0.1 + R * 1.24, 0, R * 0.27))
    collier(p, "Shade", x - 0.05, 0.46, 0.7)
    croissant(p("Moon"), c, R * 1.24, R * 0.94, R * 0.56, 24, R * 0.8)
    for deg, q, r in ((205, 0.86, 0.15), (240, 0.94, 0.1), (168, 0.94, 0.09), (268, 0.96, 0.11), (140, 1.0, 0.07), (222, 0.7, 0.07)):  # cratères
        for s in (-1, 1):
            at = c + V((q * math.cos(math.radians(deg)), s * 0.39, q * math.sin(math.radians(deg)))) * R
            o.lathe(p("Shade"), [(-0.05, 0), (-0.05, r * R), (0.07, r * R * 0.9), (0.02, r * R * 0.6), (0.02, 0)], T(at) @ rot("X", 90 * s), 10)
    bombe(p("Star"), rays(5, 1, 0.5), R * 0.36, c + V((0.42, 0, 0.16)) * R, R * 0.52, 0.1)
    for u, v, q in ((1.25, 1.05, 0.22), (1.3, -0.35, 0.16)):
        etoile4(p("Star"), c + V((u, 0, v)) * R, q * R)


@haltere(47, "MARS", {"Rust": "D9562E", "Dark": "8E2F1E", "Ice": "FFF1E6", "Metal": "54475C"}, facettes={"Dark"})
def mars(p, x, R):  # la planète rouge dans sa fourche : canyon, calotte de glace, deux lunes
    c = V((x + 0.35 + R * 1.04, 0, 0))
    fourche(p, "Metal", x, c, R * 1.12, 50)
    r = R * 0.94
    o.ball(p("Rust"), c, r, segs=20)
    debout(p("Ice"), [(0.8 * r, 0), (0.8 * r, 0.63 * r), (0.93 * r, 0.46 * r), (1.04 * r, 0.2 * r), (1.05 * r, 0)], c, 14)

    def sur(a, z, k=1.0):  # point de la surface : angle depuis la caméra, hauteur
        q = math.sqrt(max(0, 1 - z * z))
        return c + V((q * math.sin(math.radians(a)), -q * math.cos(math.radians(a)), z)) * r * k

    for s in (0, 180):
        tube(p("Dark"), [sur(s + a, z) for a, z in ((-54, 0.52), (-34, 0.34), (-14, 0.3), (6, 0.04), (26, -0.06), (46, -0.36))], lambda t: r * 0.09 * math.sin(math.pi * (0.1 + 0.8 * t)) + 0.02, segs=6)
        for a, z, q in ((32, 0.42, 0.21), (-40, -0.12, 0.12), (-14, -0.5, 0.18), (62, 0.08, 0.08)):
            at = sur(s + a, z)
            o.band(p("Dark"), q * r, q * r, 0.07 * r, T(at) @ (at - c).to_track_quat("Z", "Y").to_matrix().to_4x4(), 10, 4)
    roche(p("Metal"), c + V((1.3, -0.1, 0.95)) * R, R * 0.24, 2, 11)
    roche(p("Metal"), c + V((0.55, -0.1, 1.5)) * R, R * 0.16, 5, 9)


@haltere(48, "SATURNE", {"Sand": "FFDF9A", "Tan": "D98F4A", "Ring": "F7C987", "Brown": "8A5A48"})
def saturne(p, x, R):  # la planète à rayures et ses grands anneaux
    c = V((x + 0.2 + R * 1.62, 0, 0))
    r = R * 0.93
    bar(p, "Brown", c.x - r * 0.8, 0.2)
    collier(p, "Brown", x, 0.5)
    m = T(c) @ rot("Y", 20) @ rot("X", 14)
    cuts = [-1, -0.72, -0.42, -0.16, 0.16, 0.4, 0.68, 1]
    for i, (a, b) in enumerate(zip(cuts, cuts[1:])):  # la boule, tranche par tranche
        prof = [(z * r, r * math.sqrt(max(0, 1 - z * z)) * (1.02 if i % 2 else 1)) for z in (a, (a + b) / 2, b)]
        prof = ([(prof[0][0], 0)] if prof[0][1] > 0.01 else []) + prof + ([(prof[-1][0], 0)] if prof[-1][1] > 0.01 else [])
        o.lathe(p("Tan" if i % 2 else "Sand"), prof, m, 18)
    anneau(p("Ring"), m, R * 1.12, R * 1.42, R * 0.12, segs=32)
    anneau(p("Brown"), m, R * 1.44, R * 1.52, R * 0.08, segs=32)
    anneau(p("Ring"), m, R * 1.54, R * 1.82, R * 0.1, segs=32)
    for u, v, q in ((1.5, 1.35, 0.17), (0.2, 1.45, 0.12)):
        o.ball(p("Sand"), c + V((u, 0, v)) * R, q * R, segs=8)


@haltere(49, "COMÈTE", {"Ice": "D8F8FF", "Blue": "2A5CFF*", "Cyan": "5FE4FF*"}, facettes={"Ice"})
def comete(p, x, R):  # un bloc de glace en feu bleu, sa longue queue vers le ciel
    c = V((x + 0.1 + R * 0.98, 0, 0))
    collier(p, "Blue", x - 0.05, 0.5, 0.5)
    d = V((0.72, 0, 1)).normalized()
    side = V((d.z, 0, -d.x))
    roche(p("Ice"), c - d * 0.1 * R, R * 0.84, 9, 20, 0.12)
    for u, y, long, r, bend in ((0, 0.25, 3.3, 0.72, 0.3), (0.52, 0.12, 2.3, 0.44, 0.75), (-0.52, 0.12, 2.2, 0.44, -0.2)):
        jet(p("Blue"), c + side * u * R + V((0, y * R, 0)), d, long * R, r * R, side * bend * R)
    for u, y, long, r, bend in ((0.18, -0.12, 2.3, 0.42, 0.3), (-0.3, -0.15, 1.75, 0.32, -0.1), (0.6, -0.12, 1.5, 0.28, 0.5)):
        jet(p("Cyan"), c + side * u * R + V((0, y * R, 0)) + d * 0.25 * R, d, long * R, r * R, side * bend * R)
    for a in (200, 235, 270, 305, 340):  # l'onde de choc devant le bloc
        f = math.radians(a)
        e = V((math.cos(f), 0, math.sin(f)))
        o.tine(p("Cyan"), c + e * R * 0.82, c + (e * 0.92 + d * 0.16) * R, c + (e * 0.86 + d * 0.62) * R, r0=R * 0.12, r1=0.03, segs=5)


# --- 51 à 60 : le cosmos -----------------------------------------------------------------------------------------------


@haltere(50, "SOLEIL", {"Core": "FFD93A*", "Fire": "FF7A12*", "Metal": "7A3A1E"})
def soleil(p, x, R):  # une étoile cernée de flammes qui tournent ; centre relevé pour garder des rayons égaux partout
    c = V((x + 0.2 + R * 1.42, 0, R * 0.46))
    collier(p, "Metal", x - 0.05, 0.52, 0.7)
    o.ball(p("Core"), c, R * 0.7, segs=20)
    for color, start, y, k, w, thick in (("Fire", 90, 0.12, 1.0, 0.62, 0.26), ("Core", 75, 0.04, 0.6, 0.4, 0.4)):
        for i in range(12):
            a, h = start + 30 * i, (1.0 if i % 2 == 0 else 0.76) * k
            d = V((math.cos(math.radians(a)), 0, math.sin(math.radians(a))))
            plaque(p(color), flamme(h, w, -0.2 * h), thick * R, c + (d * 0.42 + V((0, y, 0))) * R, R, rot("Y", 90 - a))


@haltere(51, "ÉCLIPSE", {"Void": "000000*", "Corona": "FF9A2E*", "Hot": "FFF3D2*", "Metal": "3A2036"})
def eclipse(p, x, R):  # un disque noir, sa couronne de lumière, un éclat au bord
    c = V((x + 0.35 + R * 1.06, 0, 0))
    fourche(p, "Metal", x, c, R * 1.14, 46)
    o.ball(p("Void"), c, R * 0.74, segs=20)
    long = borne(1.75, 0.96)
    plaque(p("Corona"), rays(16, lambda a: long(a) * (1 if round(a / 22.5) % 2 == 0 else 0.72), 0.8), R * 0.14, c + V((0, 0.12 * R, 0)), R)
    anneau(p("Hot"), T(c + V((0, 0.02, 0))) @ FACE, R * 0.7, R * 0.87, R * 0.3, segs=30)
    at = c + V((0.62, -0.3, 0.62)) * R
    etoile4(p("Hot"), at, R * 0.85, R * 0.12)
    o.ball(p("Hot"), at, R * 0.17, segs=8)


@haltere(52, "SUPERNOVA", {"Core": "FFF6D8*", "Fire": "FF8A2A*", "Pink": "F03A8C*", "Rock": "5A2248"}, facettes={"Rock"})
def supernova(p, x, R):  # une étoile qui explose : pointes dans tous les sens, onde de choc
    c = V((x + 0.25 + R * 1.05, 0, 0))
    collier(p, "Rock", x - 0.05, 0.52, 0.6)
    o.ball(p("Core"), c, R * 0.42, segs=12)
    n, court = 26, borne(1.0, 0.98)
    for i in range(n):
        y, a = 1 - 2 * (i + 0.5) / n, i * 2.39996
        q = math.sqrt(1 - y * y)
        d = V((q * math.cos(a), y, q * math.sin(a)))
        long = (1.15 if i % 2 else 0.86) * (1.25 if d.z > 0.2 or d.x > 0.5 else 1)
        long = min(long, 0.95 / -d.z if d.z < -0.05 else 9, 0.98 / -d.x if d.x < -0.05 else 9)
        o.tine(p("Fire" if i % 2 else "Pink"), c + d * 0.25 * R, c + d * long * R, r0=R * (0.2 if i % 2 else 0.25), r1=0.02, segs=5)
    m = T(c) @ rot("Y", 16) @ rot("X", 14)
    anneau(p("Pink"), m, R * 0.86, R * 1.04, R * 0.1, segs=30)
    plaque(p("Core"), [(u * min(1, court(math.degrees(math.atan2(v, u)) % 360)), v) for u, v in ((0, 2.0), (0.13, 0.13), (1.9, 0), (0.13, -0.13), (0, -0.96), (-0.13, -0.13), (-0.98, 0), (-0.13, 0.13))], R * 0.12, c + V((0, -0.42, 0)) * R, R)
    for u, v, q, k in ((1.45, 0.85, 0.15, 1), (0.85, 1.55, 0.17, 2), (1.6, -0.45, 0.13, 3), (-0.62, 1.35, 0.12, 4)):
        roche(p("Rock"), c + V((u, 0, v)) * R, q * R, k, 8)


@haltere(53, "NÉBULEUSE", {"Purple": "5B3FD0", "Pink": "FF7ACB", "Blue": "4FC3FF*", "Star": "FFF6C8*"})
def nebuleuse(p, x, R):  # une pouponnière d'étoiles : un nuage qui s'enroule autour d'une étoile bleue
    c = V((x + 0.1 + R * 1.24, 0, R * 0.26))
    collier(p, "Purple", x - 0.05, 0.5, 0.7)
    low, high = bmesh.new(), bmesh.new()
    n = 11
    for i in range(n):  # l'anneau s'ouvre vers le haut, côté extérieur, et s'effiloche aux deux bouts
        f = i / (n - 1)
        a, r = math.radians(88 + 262 * f), 0.22 + 0.24 * math.sin(math.pi * f) ** 0.7
        d = V((math.cos(a), 0, math.sin(a)))
        o.ball(low, c + (d * (1.2 - r) + V((0, 0.08, 0))) * R, r * R, segs=12)
        if i % 2 == 0:
            o.ball(high, c + (d * (0.94 - r * 0.9) + V((0, -0.3 if i % 4 else -0.12, 0))) * R, (r * 0.72 + 0.04) * R, segs=12)
    for u, v, r in ((0.32, 1.22, 0.24), (0.66, 1.42, 0.19), (0.98, 1.4, 0.13), (1.36, -0.02, 0.24), (1.62, 0.26, 0.18), (1.7, 0.56, 0.12)):
        o.ball(low, c + V((u, 0.08, v)) * R, r * R, segs=10)
    relief.join(p("Purple"), relief.fuse(low, 0.13, 800))
    relief.join(p("Pink"), relief.fuse(high, 0.13, 560))
    o.ball(p("Blue"), c + V((0.12, -0.05, 0.1)) * R, R * 0.32, segs=12)
    for r, a0, a1 in ((0.94, 100, 205), (1.02, 215, 335)):  # filaments
        tube(p("Blue"), [c + V((r * math.cos(math.radians(a)), -0.42, r * math.sin(math.radians(a)))) * R for a in (a0 + (a1 - a0) * k / 7 for k in range(8))], lambda t: R * 0.07 * math.sin(math.pi * (0.05 + 0.9 * t)) + 0.02, segs=5)
    for u, y, v, q in ((0.12, -0.4, 0.1, 0.62), (0.78, -0.2, 0.62, 0.3), (1.15, 0, 0.95, 0.36), (0.5, 0, 1.85, 0.22), (1.75, 0, 1.15, 0.24), (-0.75, -0.62, -0.42, 0.22)):
        etoile4(p("Star"), c + V((u, y, v)) * R, q * R, 0.14)


@haltere(54, "GALAXIE", {"Core": "FFF3E0*", "Arm": "C48CFF*", "Blue": "4A63F5*", "Base": "2B1F70"})
def galaxie(p, x, R):  # une spirale à deux bras, inclinée
    c = V((x + 0.2 + R * 1.18, 0, 0))
    bar(p, "Base", x + 0.6, 0.2)
    collier(p, "Base", x, 0.5)
    m = T(c + V((0, 0.38 * R, 0))) @ rot("X", 66)
    anneau(p("Base"), m, R * 0.1, R * 1.12, R * 0.12, 2, 0.16, 0.2, 32)

    def bras(bm, start, turns, r0, r1, wide, thick, n=20):
        rows = []
        for i in range(n + 1):
            f = i / n
            a, q = math.radians(start + 360 * turns * f), (r0 + (r1 - r0) * f ** 0.9) * R
            w = wide * R * (0.25 + 0.75 * math.sin(math.pi * min(1, f * 1.25 + 0.05)) if f < 0.76 else 0.25 + 0.75 * math.sin(math.pi * 1.0) + (1 - f) * 2.1) * 0.5
            d = V((math.cos(a), math.sin(a), 0))
            rows.append([m @ (d * (q + s * w) + V((0, 0, z * thick * R / 2))) for s, z in ((1, 0.4), (1, -0.4), (-1, -1), (-1, 1))])
        o.loft(bm, rows)

    for s in (0, 180):
        bras(p("Arm"), s, 0.95, 0.24, 1.14, 0.36, 0.26)
        bras(p("Blue"), s + 70, 0.75, 0.3, 1.1, 0.22, 0.2)
    o.ball(p("Core"), (0, 0, 0), (R * 0.36, R * 0.36, R * 0.27), m, segs=14)
    rng = random.Random(12)
    for i in range(12):
        a, q = i * 2.4, rng.uniform(0.55, 1.1) * R
        o.lathe(p("Core"), [(-0.13, 0), (0, 0.13), (0.13, 0)], m @ T((q * math.cos(a), q * math.sin(a), rng.choice((-1, 1)) * R * 0.17)), 4)


@haltere(56, "TROU BLANC", {"White": "FFFFFF*", "Blue": "5FA0FF*", "Deep": "2E4FC8", "Metal": "33406E"})
def trou_blanc(p, x, R):  # l'inverse du trou noir : une boule blanche qui crache deux jets et des ondes
    c = V((x + 0.35 + R * 1.12, 0, 0))
    bar(p, "Metal", x + 0.8, 0.2)
    collier(p, "Metal", x, 0.5)
    m = T(c) @ rot("Y", 14) @ rot("X", 20)
    o.ball(p("White"), c, R * 0.52, segs=16)
    o.lathe(p("Blue"), [(0.2 * R, 0), (0.3 * R, 0.4 * R), (0.62 * R, 0.24 * R), (1.1 * R, 0.3 * R), (1.7 * R, 0.24 * R), (2.7 * R, 0)], m, 10)
    o.lathe(p("Blue"), [(-0.2 * R, 0), (-0.3 * R, 0.4 * R), (-0.6 * R, 0.22 * R), (-0.95 * R, 0)], m, 10)
    for k in range(3):  # filets blancs qui s'enroulent autour du jet
        tube(p("White"), [m @ (V(((0.42 - 0.26 * f) * math.cos(a), (0.42 - 0.26 * f) * math.sin(a), 0.42 + 1.9 * f)) * R) for f, a in ((i / 9, 2 * math.pi * k / 3 + i * 0.62) for i in range(10))], lambda t: R * 0.06 * (1 - 0.6 * t), segs=5)
    anneau(p("White"), m, R * 0.62, R * 0.76, R * 0.14, segs=28)
    anneau(p("Blue"), m, R * 0.8, R * 0.92, R * 0.12, segs=28)
    anneau(p("Deep"), m, R * 0.96, R * 1.2, R * 0.1, 7, 0.14, segs=35)
    for z, r in ((1.02, 0.62), (1.62, 0.44)):  # ondes le long du jet
        anneau(p("Deep" if z < 1.5 else "Blue"), m @ T((0, 0, z * R)), R * (r - 0.12), R * r, R * 0.1, segs=20)


@haltere(57, "BIG BANG", {"Core": "FFF7C8*", "Fire": "FF7A2E*", "Shell": "6E1B58", "World": "3FC8F0"}, facettes={"Shell"})
def big_bang(p, x, R):  # une coquille qui éclate, des mondes qui en sortent
    c = V((x + 0.3 + R * 1.02, 0, 0))
    collier(p, "Shell", x - 0.05, 0.54, 0.5)
    o.ball(p("Core"), c, R * 0.5, segs=14)

    def ecart(q):
        free = min(1.0, max(0.0, 0.35 + 0.65 * q.x + 0.55 * q.z))
        return 0.06 + 0.72 * free

    croute(p("Shell"), c, R * 0.82, 44, 22, out=ecart, thick=0.22)
    n = 20
    for i in range(n):
        y, a = 1 - 2 * (i + 0.5) / n, i * 2.39996 + 0.5
        q = math.sqrt(1 - y * y)
        d = V((q * math.cos(a), y, q * math.sin(a)))
        long = 1.05 + 0.75 * max(0, 0.6 * d.x + 0.6 * d.z)
        long = min(long, 0.94 / -d.z if d.z < -0.05 else 9, 0.98 / -d.x if d.x < -0.05 else 9)
        o.tine(p("Fire"), c + d * 0.3 * R, c + d * long * R, r0=R * 0.17, r1=0.02, segs=5)
    for u, v, q, ringed in ((1.62, 0.55, 0.2, True), (0.62, 1.75, 0.24, False), (1.4, 1.5, 0.15, False), (-0.45, 1.5, 0.13, False)):
        at = c + V((u, -0.1, v)) * R
        o.ball(p("World"), at, q * R, segs=10)
        if ringed:
            anneau(p("Core"), T(at) @ rot("Y", 20) @ rot("X", 20), q * R * 1.3, q * R * 1.8, 0.1, segs=16)
    etoile4(p("Core"), c + V((0.0, -0.62, 0.0)) * R, R * 0.9, 0.16)


@haltere(58, "INFINI", {"Frame": "4A2A8C", "Gold": "FFC12E+", "Glass": "E9C4FF~", "Sand": "FF8A1C*", "Pink": "FF4FA8*"}, biseau={"Frame": 0.04})
def infini(p, x, R):  # le temps sans fin : un sablier géant dont le sable ne s'arrête jamais, cerclé par une orbite
    collier(p, "Gold", x, 0.52)
    top, mid = 2.5, 0.76
    for z0, s in ((-1.0, 1), (top, -1)):  # socle et chapeau, en marches
        prof = [(0, 0), (0, 1.12), (0.16, 1.12), (0.2, 1.0), (0.36, 0.94), (0.36, 0)]
        debout(p("Frame"), [((z0 + s * z) * R, r * R) for z, r in prof], (0, 0, 0), 8)
        o.band(p("Gold"), R * 1.12, R * 1.12, R * 0.16, T((0, 0, (z0 + s * 0.08) * R)), 8, 5)
    bulb = [(0.06, 0.12), (0.2, 0.2), (0.45, 0.5), (0.8, 0.76), (1.12, 0.78), (1.4, 0.62)]
    prof = [(mid - z, r) for z, r in reversed(bulb)] + [(mid + z, r) for z, r in bulb]
    debout(p("Glass"), [(prof[0][0] * R, 0)] + [(z * R, r * R) for z, r in prof] + [(prof[-1][0] * R, 0)], (0, 0, 0), 16)
    debout(p("Sand"), [(-0.62 * R, 0), (-0.62 * R, 0.56 * R), (-0.36 * R, 0.68 * R), (-0.2 * R, 0.6 * R), (0.28 * R, 0.08 * R), (mid * R, 0.05 * R), ((mid + 0.2) * R, 0.12 * R), ((mid + 0.5) * R, 0.46 * R), ((mid + 0.78) * R, 0.66 * R), ((mid + 0.72) * R, 0)], (0, 0, 0), 14)
    for k in range(4):  # colonnes à bague
        a = math.radians(45 + 90 * k)
        at = V((0.88 * math.cos(a), 0.88 * math.sin(a), 0)) * R
        debout(p("Gold"), [(-0.68 * R, 0.13 * R), (-0.4 * R, 0.08 * R), ((mid - 0.16) * R, 0.09 * R), (mid * R, 0.17 * R), ((mid + 0.16) * R, 0.09 * R), (1.92 * R, 0.08 * R), (2.2 * R, 0.13 * R)], at, 6)
    m = T((0, 0, mid * R)) @ rot("Y", 20) @ rot("X", 16)
    o.band(p("Pink"), R * 1.45, R * 1.45, R * 0.14, m, 26, 4)
    for k, q in ((0, 0.24), (150, 0.17), (255, 0.2)):  # astres qui tournent sur l'orbite
        a = math.radians(k - 20)
        o.ball(p("Frame"), m @ V((1.45 * R * math.cos(a), 1.45 * R * math.sin(a), 0)), q * R, segs=8)
    for z in (-1, 1):
        debout(p("Pink"), [((mid + z * 1.76) * R, 0), ((mid + z * 1.8) * R, 0.3 * R), ((mid + z * 1.9) * R, 0.24 * R), ((mid + z * (2.1 if z > 0 else 1.92)) * R, 0)], (0, 0, 0), 8)


@haltere(59, "AURA SUPRÊME", {"Gold": "FFBE28+", "Velvet": "C4163E", "Fur": "FFFFFF", "Aura": "8A3BFF*", "Hot": "E88CFF*", "Blue": "39B8FF*", "Green": "35E07A*", "Dark": "2A1A3C"}, facettes={"Blue", "Green"})
def aura(p, x, R):  # la couronne suprême, sertie des pierres des paliers passés, au milieu d'une aura qui brûle
    collier(p, "Gold", x, 0.56)
    o0 = (0, 0, 0)
    for i in range(9):  # l'aura : de grandes flammes qui montent, deux épaisseurs
        u = (i - 4) / 4
        h, lean = (4.0 if i == 4 else (3.5 if i % 2 == 0 else 2.9) - 1.25 * u * u), -0.24 * (1 if u >= 0 else -1) * (abs(u) > 0.1)
        foot, turn = V((u * 1.02, 0.12, -0.72)) * R, rot("Y", 27 * u)
        plaque(p("Aura"), flamme(h, 0.98, lean), R * 0.26, foot, R, turn)
        if 0 < i < 8:
            plaque(p("Hot"), flamme(h * 0.72, 0.52, lean * 0.6), R * 0.46, foot, R, turn)
    debout(p("Fur"), [(-0.98 * R, 0), (-0.98 * R, 1.06 * R), (-0.9 * R, 1.2 * R), (-0.7 * R, 1.2 * R), (-0.6 * R, 1.06 * R), (-0.6 * R, 0)], o0, 14)
    for k in range(6):  # mouchetures d'hermine
        a = 2 * math.pi * (k + 0.25) / 6
        d = V((math.cos(a), math.sin(a), 0))
        o.loft(p("Dark"), [[(d * (1.2 + e) + V((-d.y, d.x, 0)) * w + V((0, 0, z))) * R for w, z in ((-0.06, -0.74), (0, -0.92), (0.06, -0.74))] for e in (-0.06, 0.03)])
    debout(p("Gold"), [(-0.62 * R, 0.9 * R), (-0.6 * R, 1.09 * R), (-0.5 * R, 1.12 * R), (-0.46 * R, 1.05 * R), (-0.12 * R, 1.08 * R), (-0.08 * R, 1.16 * R), (0.04 * R, 1.16 * R), (0.06 * R, 1.0 * R)], o0, 15)
    debout(p("Velvet"), [(-0.1 * R, 0.94 * R), (0.3 * R, 1.06 * R), (0.7 * R, 0.98 * R), (0.98 * R, 0.66 * R), (1.05 * R, 0.3 * R), (0.98 * R, 0)], o0, 11)
    for k in range(8):
        a = math.radians(45 * k - 90)
        d, side = V((math.cos(a), math.sin(a), 0)), V((-math.sin(a), math.cos(a), 0))
        gem = ("Blue", "Velvet", "Green", "Velvet")[k % 4]
        m = T((d * 1.06 + V((0, 0, -0.29))) * R) @ rot("Z", math.degrees(a)) @ rot("Y", 90)
        o.lathe(p(gem), [(0, 0), (0, R * 0.17), (R * 0.1, R * 0.12), (R * 0.14, 0)], m, 6)
        if k % 2 == 0:  # fleuron à trois pétales
            fleur = [(-0.13, 0), (-0.13, 0.2), (-0.34, 0.26), (-0.36, 0.46), (-0.17, 0.46), (0, 0.86), (0.17, 0.46), (0.36, 0.46), (0.34, 0.26), (0.13, 0.2), (0.13, 0)]
            o.loft(p("Gold"), [[(d * (1.08 + 0.2 * v + e) + side * u + V((0, 0, v))) * R for u, v in fleur] for e in (-0.05, 0.09)])
            pts = [(1.06, 0.02), (1.24, 0.5), (1.08, 0.98), (0.6, 1.26), (0.1, 1.3)]
            o.tine(p("Gold"), *[(d * q + V((0, 0, z))) * R for q, z in pts], r0=R * 0.12, r1=R * 0.09, segs=5)
        else:
            o.rod(p("Gold"), (d * 1.08 + V((0, 0, 0))) * R, (d * 1.16 + V((0, 0, 0.42))) * R, R * 0.13, R * 0.05, 5)
            o.lathe(p("Fur"), [(-0.11 * R, 0), (0, 0.13 * R), (0.11 * R, 0)], T((d * 1.17 + V((0, 0, 0.5))) * R), 6)
    o.ball(p("Gold"), V((0, 0, 1.42)) * R, R * 0.24, segs=8)
    debout(p("Blue"), [(1.6 * R, 0), (1.92 * R, 0.27 * R), (2.06 * R, 0.2 * R), (2.06 * R, 0)], o0, 6)  # le grand diamant
