# Matériel d'exercice de l'arène libre (#224, lot 2b). Celui du Stade est dans halteres.py.
#   Forest : la pierre des pompes, posée sur le dos. 60 paliers : elle gagne 1,2 stud à chacun, du galet à la montagne
#            (WIDEST), et change de couleurs (LOOKS) ; une forme tous les dix paliers, l'arbre-monde pour les 56 à 59, le
#            monde entier pour le 60, peint facette par facette (paint).
# Génère blender/entrainement_<Theme>.fbx : un maillage par forme et par couleur, <Theme>_T<forme><Couleur>, et les données
# de blender/entrainement.luau (tailles, positions, couleurs des 60 paliers).
# Relancer : blender -b -P blender/entrainement.py -- --only Forest
#   (image seulement : --preview chemin.png [--tiers 0,24,59] ; une seule forme à réimporter : --shape 7)
# Ensuite dans Studio : File › Import 3D (créateur : le groupe), puis blender/entrainement.luau.
# Contrat : (0, 0, 0) de chaque forme = Grip, le point posé sur le dos ; MAX_TRIS triangles au plus par forme. Dans le FBX,
# une forme tous les GAP studs sur Y.
import math
import os
import random
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector, noise
from mathutils.bvhtree import BVHTree

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import objets as o  # noqa: E402
import relief  # noqa: E402

MAX_TRIS = {"Forest": [1500, 1500, 1500, 1500, 2500, 3500, 4000, 4000]}  # la montagne remplit l'écran, seule
GAP = 90.0  # studs entre deux formes dans le FBX

# Couleur -> (hex, métal, rugosité, lueur) : l'hex est repris dans entrainement.luau, le reste sert à l'aperçu.
COLORS = {
    # Forest : les couleurs du décor de l'arène (objets.py)
    "Moss": ("4E8B3A", 0, 1, 0), "Cap": ("B5532E", 0, 0.6, 0), "Fungus": ("DCCB9E", 0, 0.8, 0),
    "Rune": ("4DFFD2", 0, 0.5, 1), "Rock": ("7C7F74", 0, 0.85, 0), "Bark": ("4B3626", 0, 0.9, 0), "Leaf": ("3E7A3A", 0, 0.9, 0),
    "Gem": ("4DFFD2", 0, 0.2, 1), "Water": ("9EF5E6", 0, 0.3, 1),
}


# --- Forest : la pierre des pompes, du galet à la montagne ---------------------------------------------------------------
# z = 0 : le dos du joueur (Grip), sa tête regarde -Y. Chaque forme est dessinée à la largeur de son premier palier
# (wide(0), wide(10)…), puis agrandie jusqu'au suivant. Dessous en cône : rien ne touche la tête ni le sol.
NARROWEST, WIDEST = 1.2, 73.0  # les arbres de Forest commencent à 95 studs du centre, la caméra doit rester devant
LAST = 86.0  # le 60e palier fait un saut : 20 % de plus que le 59e, sinon la différence ne se voit pas
TIP = 0.6  # rayon de la pointe posée sur le dos : la tête du joueur reste dégagée


def wide(tier: int) -> float:
    """Largeur de la pierre : 1,2 stud de plus à chaque palier (demande de BBCypher : déjà 16 studs au 13e)."""
    return LAST if tier == 59 else NARROWEST + (WIDEST - NARROWEST) * tier / 59


def shape(tier: int):
    """(numéro de la forme, palier auquel elle est dessinée)."""
    return (7, 59) if tier == 59 else (6, 55) if tier >= 55 else (tier // 10, tier // 10 * 10)


def boulder(profile, R: float, seed: int, tris: int, lobes=(), rough: float = 0.16, blocks: int = 0, extra=()):
    """Rocher d'un seul tenant : profil tourné [(z, rayon)] et bosses [(x, y, z, rayon)], en parts de R, fondus et cabossés.
    blocks : blocs anguleux plantés dans les flancs (falaises), jamais dessous, où sont la tête et les bras du joueur.
    extra : pics placés à la main [(pied, sommet, rayon du pied)]."""
    rng = random.Random(seed)
    noise.seed_set(seed)
    bm = bmesh.new()
    o.lathe(bm, [(profile[0][0] * R, 0)] + [(z * R, q * R) for z, q in profile] + [(profile[-1][0] * R + 0.05 * R, 0)], segs=20)
    for x, y, z, q in lobes:
        o.ball(bm, (x * R, y * R, z * R), q * R, segs=12)
    for k in range(blocks):
        a, z = 2 * math.pi * (k * 0.382 + rng.uniform(-0.06, 0.06)), rng.uniform(0.62, profile[-1][0] * 0.85)
        q, w = o.lerp(sorted(profile), z) - 0.1, rng.uniform(0.34, 0.62)
        turn = o.rot("Z", math.degrees(a)) @ o.rot("Y", rng.uniform(-14, 14)) @ o.rot("X", rng.uniform(-20, 20))
        o.box(bm, (q * math.cos(a) * R, q * math.sin(a) * R, z * R), (w * 0.8 * R, w * 1.2 * R, w * rng.uniform(0.9, 1.5) * R), turn=turn)
    for foot, top, q in extra:
        o.rod(bm, Vector(foot) * R, Vector(top) * R, q * R, 0.05 * R, 7)
    out = relief.fuse(bm, R * (0.045 if blocks or extra else 0.06), tris, R * rough, R * 0.55)
    low = min(v.co.z for v in out.verts)
    for v in out.verts:
        v.co.z += 0.1 * R - low
    foot = [(0.1, 0.3), (0.2, 0.4)] if profile[0][1] > 0.2 else [(0.15, 0.2), (0.3, 0.3)]  # la pointe, cachée dans la roche
    o.lathe(out, [(0, 0), (0, TIP)] + [(z * R, q * R) for z, q in foot] + [(foot[-1][0] * R + 0.02 * R, 0)], segs=12)
    return out


def skin(bm, rock, R: float, slope: float, above: float, lift: float = 0.035):
    """Couche de mousse, d'herbe ou de neige : les faces du rocher tournées vers le haut, gonflées ; le bord rentre dedans."""
    keep = [f for f in rock.faces if f.normal.z > slope and f.calc_center_median().z > above * R]
    inside = {v for f in keep for v in f.verts if all(g in keep for g in v.link_faces)}
    made = {}
    for f in keep:
        for v in f.verts:
            if v not in made:
                made[v] = bm.verts.new(v.co + v.normal * R * (lift if v in inside else -0.012))
        bm.faces.new([made[v] for v in f.verts])


class Ground:
    """Surface du rocher : où poser un arbre, une rune, un cristal."""

    def __init__(self, rock, R: float):
        rock.normal_update()
        self.tree, self.R = BVHTree.FromBMesh(rock), R

    def top(self, x: float, y: float):
        return self.tree.ray_cast(Vector((x * self.R, y * self.R, 1000)), Vector((0, 0, -1)))[:2]

    def side(self, a: float, z: float):
        out = Vector((math.cos(a), math.sin(a), 0))
        return self.tree.ray_cast(out * 1000 + Vector((0, 0, z * self.R)), -out)[:2]

    def front(self, x: float, z: float):
        return self.tree.ray_cast(Vector((x * self.R, -1000, z * self.R)), Vector((0, 1, 0)))[:2]


def rune(bm, ground, i: int, x: float, z: float, size: float):
    """Rune de lumière (celles du décor de Forest) plaquée sur le devant du rocher."""
    spots = [ground.front(x + 0.03 * i, z + 0.03 * j) for i in range(-2, 3) for j in range(-2, 3)]
    at, n = min(spots, key=lambda hit: hit[1].y if hit[0] is not None else 1)  # tout près, là où la roche fait face
    if at is None:
        return
    k = size * ground.R
    m = o.T(at) @ o.rot("Z", math.degrees(math.atan2(n.x, -n.y))) @ o.rot("X", -math.degrees(math.asin(max(-0.7, min(0.7, n.z)))))
    for (u0, v0), (u1, v1) in o.RUNES[i % 3]:
        length, turn = k * math.hypot(u1 - u0, v1 - v0), math.degrees(math.atan2(v1 - v0, u1 - u0))
        o.box(bm, (k * (u0 + u1) / 2, 0, k * (v0 + v1) / 2), (length + 0.12 * k, 0.24 * k, 0.12 * k), m, o.rot("Y", -turn))


def tree(p, ground, x: float, y: float, h: float, rng):
    at, _ = ground.top(x, y)
    if at is not None:
        plant(p, at, h, rng)


def plant(p, at, h: float, rng):
    o.rod(p("Bark"), at - Vector((0, 0, 0.1 * h)), at + Vector((0, 0, 0.35 * h)), 0.07 * h, 0.05 * h, 5)
    for z0, z1, q in ((0.22, 0.7, 0.3), (0.5, 1.0, 0.22)):
        a = o.rot("Z", rng.uniform(0, 60))
        o.lathe(p("Leaf"), [(z0 * h, 0), (z0 * h, q * h), (z1 * h, 0)], o.T(at) @ a, 6)


def gems(bm, ground, spots, h: float):
    for x, y, tx, ty, k in spots:
        at, _ = ground.top(x, y)
        if at is not None:
            up = Vector((tx, ty, 1)).normalized() * h * k
            o.crystal(bm, at - up * 0.2, at + up, h * k * 0.17)


def forest_0(p):  # galet de rivière
    R = wide(0) / 2
    bm, seed = p("Rock"), Vector((3, 8, 1))
    for v in bmesh.ops.create_uvsphere(bm, u_segments=18, v_segments=12, radius=1)["verts"]:
        q = v.co * (1 + 0.13 * noise.noise(v.co * 1.2 + seed))
        v.co = Vector((q.x * R, q.y * R * 0.88, max(0, (q.z * 0.86 + 0.84) * R)))


def forest_1(p):  # pierre moussue
    R = wide(10) / 2
    rock = boulder([(0, 0.35), (0.22, 0.66), (0.6, 0.92), (1.15, 0.86), (1.6, 0.58), (1.85, 0.3)], R, 4, 620,
                   [(0.38, -0.2, 0.8, 0.55), (-0.42, 0.2, 1.1, 0.5)], 0.14, 7)
    skin(p("Moss"), rock, R, 0.5, 1.1, 0.04)
    relief.join(p("Rock"), rock)


def forest_2(p):  # rocher aux champignons
    R = wide(20) / 2
    rock = boulder([(0, 0.32), (0.25, 0.62), (0.7, 0.92), (1.2, 0.86), (1.55, 0.5)], R, 9, 750,
                   [(0.45, -0.15, 0.85, 0.5), (-0.5, 0.1, 0.8, 0.48), (0.1, 0.1, 1.4, 0.42)], 0.14, 7)
    g = Ground(rock, R)
    skin(p("Moss"), rock, R, 0.6, 0.9, 0.04)
    for x, y, h, q in ((0.55, -0.3, 0.4, 0.24), (0.75, -0.05, 0.28, 0.17), (0.4, -0.55, 0.24, 0.14), (-0.5, -0.3, 0.46, 0.27),
                       (-0.75, -0.1, 0.3, 0.17), (-0.3, -0.55, 0.22, 0.13), (0.1, -0.1, 0.34, 0.2)):
        at, _ = g.top(x, y)
        if at is not None:
            top = at + Vector((x * 0.12, y * 0.12, h)) * R
            o.rod(p("Fungus"), at - Vector((0, 0, 0.05 * R)), top, q * R * 0.34, q * R * 0.26, 6)
            o.lathe(p("Cap"), [(-0.1 * q * R, 0), (-0.05 * q * R, q * R), (0.4 * q * R, q * R * 0.78), (0.7 * q * R, 0)], o.T(top), 9)
    relief.join(p("Rock"), rock)


def forest_3(p):  # rocher dressé, couvert de runes
    R = wide(30) / 2
    rock = boulder([(0, 0.12), (0.32, 0.55), (0.75, 0.93), (1.15, 0.88), (1.6, 0.62), (1.95, 0.35)], R, 15, 900,
                   [(0.5, 0.0, 0.75, 0.48), (-0.5, 0.15, 0.7, 0.48), (-0.15, 0.1, 1.7, 0.38)], 0.14, 9)
    g = Ground(rock, R)
    skin(p("Moss"), rock, R, 0.62, 0.8, 0.03)
    for i, (x, z, k) in enumerate(((-0.5, 0.85, 0.36), (0, 0.95, 0.42), (0.5, 0.85, 0.36), (-0.22, 1.42, 0.32), (0.24, 1.42, 0.32), (0, 1.8, 0.26))):
        rune(p("Rune"), g, i, x, z, k)
    relief.join(p("Rock"), rock)


def forest_4(p):  # piton : un étage d'arbres, des cristaux, des runes
    R, rng = wide(40) / 2, random.Random(6)
    rock = boulder([(0, 0.2), (0.35, 0.62), (0.75, 0.95), (0.95, 0.95), (1.05, 0.72), (1.5, 0.5), (1.95, 0.25)], R, 21, 1250,
                   [(0.55, -0.1, 0.7, 0.42), (-0.55, 0.0, 0.72, 0.42), (0.15, 0.1, 1.5, 0.35)], 0.14, 12)
    g = Ground(rock, R)
    skin(p("Moss"), rock, R, 0.66, 0.75, 0.02)
    for x, y, h in ((-0.72, -0.25, 0.42), (-0.55, -0.5, 0.32), (0.75, -0.2, 0.38), (-0.85, 0.15, 0.36), (0.8, 0.2, 0.42), (0.1, 0.05, 0.36)):
        tree(p, g, x, y, h * R, rng)
    gems(p("Gem"), g, ((0.42, -0.6, 0.25, -0.35, 1), (0.58, -0.5, 0.5, -0.2, 0.7), (0.28, -0.68, -0.05, -0.5, 0.6), (-0.25, -0.62, -0.3, -0.4, 0.8),
                       (-0.12, -0.7, 0.1, -0.5, 0.5), (0.3, 0.0, 0.5, -0.1, 0.8), (-0.2, 0.05, -0.5, -0.1, 0.7)), 0.5 * R)
    for i, (x, z) in enumerate(((-0.4, 0.62), (0, 0.66), (0.4, 0.62))):
        rune(p("Gem"), g, i, x, z, 0.26)
    relief.join(p("Rock"), rock)


def falls(water, g, streams):
    """Cascade en filets (x, z du haut, z du bas, demi-largeur) : du col au bord du plateau, puis dans le vide."""
    for x, z0, z1, w in streams:
        rings, edge = [], 0.0
        for i in range(9):
            z = z0 + (z1 - z0) * i / 8
            at, _ = g.front(x, z)
            edge = min(edge, at.y if at is not None else edge)
            half = w * min(1, (9 - i) / 3) * (1 if i < 8 else 0.2)
            rings.append([water.verts.new(Vector((dx, edge / g.R + dy, z)) * g.R) for dx, dy in ((x - half, -0.03), (x + half, -0.03), (x, 0.02))])
        for u, v in zip(rings, rings[1:]):  # filet fermé (section en triangle) : un simple ruban aurait des trous dans Roblox
            for k in range(3):
                water.faces.new((u[k], u[(k + 1) % 3], v[(k + 1) % 3], v[k]))
        water.faces.new(rings[0])
        water.faces.new(rings[-1])


def world_tree(p, g, base, k: float, rng, roots, tris, wisps: int, down=(1.0, 0.86, 0.72, 0.58, 0.44, 0.32)):
    """Arbre-monde de taille k : tronc creux où brille une lumière, racines (degrés) sur le plateau puis les flancs (hauteurs
    down), feuillage, feux follets. tris : triangles du tronc et du feuillage."""
    R = g.R

    def at(x, y, z):
        return base + Vector((x, y, z)) * k

    trunk, line = bmesh.new(), [at(0, 0, -0.12), at(0.03, 0, 0.12), at(0.05, 0, 0.4), at(-0.03, 0.02, 0.7), at(0, 0, 0.95)]
    for u, v, r0, r1 in zip(line, line[1:], (0.36, 0.22, 0.17, 0.15), (0.22, 0.17, 0.15, 0.1)):
        o.rod(trunk, u, v, r0 * k, r1 * k, 10)
    for x, y, z in ((0.68, 0.05, 0.85), (-0.7, 0.1, 0.88), (0.12, -0.6, 0.85), (0.15, 0.62, 0.85)):
        o.rod(trunk, at(x * 0.05, y * 0.05, 0.5), at(x, y, z), 0.1 * k, 0.04 * k, 8)
    trunk = relief.fuse(trunk, 0.03 * k, tris[0])
    hollow = Ground(trunk, R).front((base.x + 0.05 * k) / R, (base.z + 0.26 * k) / R)[0]
    o.ball(p("Water"), hollow, (0.075 * k, 0.035 * k, 0.13 * k), segs=8)
    relief.join(p("Bark"), trunk)
    for deg in roots:
        a = math.radians(deg + rng.uniform(-6, 6))
        out = Vector((math.cos(a), math.sin(a), 0))
        pts = [at(0, 0, 0.18) + out * 0.14 * k]
        for d in (0.45, 0.72):
            pts.append(g.top(out.x * d, out.y * d)[0] + Vector((0, 0, 0.04 * R)))
        for z in down:
            pts.append(g.side(a + 0.12 * math.sin(9 * z + deg), z)[0] + out * 0.045 * R)
        o.tine(p("Bark"), *pts, r0=0.12 * k, r1=0.03 * k, segs=5)
    crown = bmesh.new()
    for x, y, z, q in ((0, 0, 1.15, 0.6), (0.7, 0.05, 0.95, 0.46), (-0.72, 0.1, 0.98, 0.48), (0.1, -0.64, 0.92, 0.42), (0.15, 0.66, 0.95, 0.44),
                       (-0.42, -0.42, 1.18, 0.36), (0.46, 0.2, 1.25, 0.36)):
        o.ball(crown, at(x, y, z), (q * k, q * k, q * 0.68 * k), segs=12)
    relief.join(p("Leaf"), relief.fuse(crown, 0.06 * k, tris[1], 0.16 * k, 0.28 * k))
    for i in range(wisps):  # feux follets sous le feuillage
        a, d = 2 * math.pi * i * 0.382, rng.uniform(0.4, 1.0)
        q = rng.uniform(0.03, 0.05) * k
        o.lathe(p("Water"), [(-1.3 * q, 0), (0, 0.7 * q), (1.0 * q, 0)], o.T(at(d * math.cos(a), d * math.sin(a), rng.uniform(0.42, 0.68))), 5)


def forest_5(p):  # la montagne : pics, forêt, cascade de lumière, bois du cerf-esprit au sommet
    R, rng = wide(50) / 2, random.Random(12)
    bm = [(0, 0.12), (0.3, 0.45), (0.62, 0.86), (0.82, 0.98), (0.95, 0.94), (1.05, 0.7), (1.45, 0.42), (1.95, 0.12)]
    rock = boulder(bm, R, 33, 1850, [(0.6, -0.15, 0.78, 0.36), (-0.62, 0.0, 0.78, 0.36), (0.45, 0.05, 1.1, 0.34), (0.5, 0.05, 1.35, 0.2),
                                     (-0.46, 0.1, 1.05, 0.32), (-0.5, 0.1, 1.25, 0.18)], 0.16, 18)
    g = Ground(rock, R)
    skin(p("Moss"), rock, R, 0.62, 0.75, 0.012)
    planted = 0
    while planted < 16:  # la forêt, sur le plateau et les pentes douces, jamais devant la cascade
        a, d = rng.uniform(0, 2 * math.pi), rng.uniform(0.45, 0.92)
        x, y = d * math.cos(a), d * math.sin(a)
        at, n = g.top(x, y)
        if at is not None and n.z > 0.55 and not (abs(x) < 0.2 and y < 0):
            tree(p, g, x, y, rng.uniform(0.16, 0.27) * R, rng)
            planted += 1
    falls(p("Water"), g, ((-0.075, 1.36, 0.5, 0.022), (0, 1.4, 0.3, 0.034), (0.07, 1.3, 0.42, 0.018)))
    for i, (x, z) in enumerate(((-0.6, 0.76), (-0.27, 0.6), (0.3, 0.6), (0.6, 0.76))):
        rune(p("Water"), g, i, x, z, 0.2)
    top, _ = g.top(0, 0)
    for s in (-1, 1):
        pts = [top + Vector((s * x, y, z)) * R for x, y, z in ((0.03, 0, -0.03), (0.17, 0.02, 0.1), (0.27, 0, 0.24), (0.25, -0.03, 0.4))]
        o.tine(p("Water"), *pts, r0=0.03 * R, r1=0.01 * R, segs=5)
        for i, d in ((1, (0.03, -0.08, 0.17)), (2, (0.13, -0.03, 0.12))):
            o.tine(p("Water"), pts[i], pts[i] + Vector((s * d[0], d[1], d[2])) * R, r0=0.018 * R, r1=0.006 * R, segs=5)
    relief.join(p("Rock"), rock)


def forest_6(p):  # l'arbre-monde : il pousse sur le rocher et le serre dans ses racines
    R, rng = wide(55) / 2, random.Random(8)
    rock = boulder([(0, 0.12), (0.3, 0.45), (0.62, 0.86), (0.85, 0.98), (1.0, 0.9), (1.14, 0.6)], R, 41, 950,
                   [(0.5, -0.2, 0.85, 0.4), (-0.5, 0.1, 0.85, 0.42)], 0.16, 14)
    g = Ground(rock, R)
    skin(p("Moss"), rock, R, 0.6, 0.85, 0.015)
    world_tree(p, g, g.top(0, 0)[0], R, rng, (-55, -128, -8, 185, 35, 88, 140), (420, 900), 11)
    for i, (x, z) in enumerate(((-0.42, 0.72), (0, 0.66), (0.42, 0.72))):
        rune(p("Water"), g, i, x, z, 0.22)
    relief.join(p("Rock"), rock)


def forest_7(p):  # le 60e palier, unique : toute la série sur un seul rocher, avec des îlots qui flottent autour
    R, rng = wide(59) / 2, random.Random(5)
    peaks = [((-0.76, 0.1, 0.8), (-0.95, 0.12, 1.98), 0.44), ((-0.6, 0.45, 0.8), (-0.7, 0.55, 1.6), 0.36),  # de part et d'autre de l'arbre
             ((0.76, 0.15, 0.8), (0.95, 0.18, 1.78), 0.42), ((0.62, 0.5, 0.8), (0.72, 0.6, 1.5), 0.34)]
    rock = boulder([(0, 0.12), (0.3, 0.45), (0.62, 0.86), (0.82, 0.98), (0.98, 0.92), (1.1, 0.55)], R, 33, 780,
                   [(0.6, -0.15, 0.78, 0.36), (-0.62, 0.0, 0.78, 0.36)], 0.14, 13, peaks)
    for at, n in STRATA:  # couches de roche : une arête nette là où la couleur change
        bmesh.ops.bisect_plane(rock, geom=rock.verts[:] + rock.edges[:] + rock.faces[:], plane_co=Vector((0, 0, at * R)), plane_no=n, dist=0.02 * R)
    bmesh.ops.triangulate(rock, faces=rock.faces[:])
    g = Ground(rock, R)
    skin(p("Moss"), rock, R, 0.62, 0.8, 0.013)
    world_tree(p, g, g.top(0, 0.12)[0], 0.76 * R, rng, (-90, -32, -148), (240, 490), 7, ())
    for x, low, w in ((-0.4, 0.22, 0.085), (0.42, 0.32, 0.07)):
        sheet(p("Water"), g, x, low, w)
    gems(p("Gem"), g, ((-0.72, -0.5, -0.3, -0.3, 1), (-0.84, -0.36, -0.5, -0.15, 0.7), (-0.6, -0.62, -0.1, -0.45, 0.65), (0.92, -0.3, 0.35, -0.2, 0.75), (0.8, -0.42, 0.1, -0.3, 0.5)), 0.42 * R)
    for x, y, h, q in ((0.24, -0.68, 0.3, 0.17), (0.08, -0.8, 0.18, 0.1), (0.6, -0.55, 0.26, 0.15)):  # champignons géants
        at = g.top(x, y)[0]
        cap = at + Vector((0, 0, h * R))
        o.rod(p("Fungus"), at - Vector((0, 0, 0.04 * R)), cap, q * R * 0.32, q * R * 0.24, 5)
        o.lathe(p("Cap"), [(0.12 * q * R, 0), (-0.05 * q * R, q * R), (0.4 * q * R, q * R * 0.78), (0.7 * q * R, 0)], o.T(cap), 8)
        for k in range(4):  # pois clairs, posés sur le chapeau
            a, d, up = math.radians(-135 + 45 * k), 0.8 if k % 2 else 0.5, 0.25 if k % 2 else 0.5
            dot = Vector((d * math.cos(a), d * math.sin(a), up)) * q * R
            lean = Vector((math.cos(a), math.sin(a), 0.5 if k % 2 else 2.6)).normalized()
            o.lathe(p("Fungus"), [(-0.06 * q * R, 0.24 * q * R), (0.07 * q * R, 0)], o.along(cap + dot, cap + dot + lean), 5)
    for x, y, h in ((-0.3, -0.74, 0.2), (-0.16, -0.62, 0.25), (0.3, 0.7, 0.24), (0.95, -0.12, 0.2)):
        tree(p, g, x, y, h * R, rng)
    for i, (x, z) in enumerate(((-0.28, 0.66), (0.0, 0.68), (0.28, 0.66))):
        rune(p("Water"), g, i, x, z, 0.18)
    for x, y, z, q, on in ((-1.1, -0.35, 1.5, 0.15, "tree"), (1.12, -0.2, 1.62, 0.14, "gem"), (-1.02, -0.35, 0.36, 0.11, ""), (0.98, -0.5, 0.34, 0.1, ""),
                           (-1.0, 0.2, 2.15, 0.09, ""), (1.06, 0.25, 2.3, 0.08, ""), (0.05, 1.1, 1.4, 0.14, "tree")):
        c, turn = Vector((x, y, z)) * R, o.rot("Z", rng.uniform(0, 60)) @ o.rot("X", rng.uniform(-9, 9))
        chunk = bmesh.new()
        o.lathe(chunk, [(-1.5, 0), (-0.7, 0.55), (-0.1, 1), (0.12, 0.9), (0.14, 0)], segs=7)
        bmesh.ops.delete(chunk, geom=[f for f in chunk.faces if f.calc_center_median().z > 0.121], context="FACES")  # caché par la mousse
        for v in chunk.verts:
            v.co = o.T(c) @ turn @ (v.co * (1 + rng.uniform(-0.16, 0.16)) * q * R)
        relief.join(p("Rock"), chunk)
        o.lathe(p("Moss"), [(0.08, 0), (0.1, 0.86), (0.26, 0.6), (0.3, 0)], o.T(c) @ turn @ Matrix.Scale(q * R, 4), 7)
        if on == "tree":
            plant(p, c + Vector((0, 0, 0.2 * q * R)), 0.24 * R, rng)
        elif on == "gem":
            o.crystal(p("Gem"), c, c + Vector((0.04, 0, 0.3)) * R, 0.05 * R)
    for i in range(17):  # lianes qui pendent du plateau, collées à la roche : jamais vues de dos
        a, z, w = math.radians(-168 + 21.2 * i + rng.uniform(-6, 6)), 1.12, rng.uniform(0.014, 0.026)
        vine(p("Moss"), g, a, z, rng.uniform(0.14, 0.42), w)
    for i in range(9):  # buissons
        a, d = math.radians(-170 + 20 * i + rng.uniform(-8, 8)), rng.uniform(0.52, 0.8)
        at, n = g.top(d * math.cos(a), d * math.sin(a))
        if at is not None and n.z > 0.6 and at.z < 1.25 * R:
            q = rng.uniform(0.035, 0.06) * R
            o.lathe(p("Leaf"), [(-0.4 * q, q), (0.5 * q, q * 0.85), (1.1 * q, 0)], o.T(at) @ o.rot("Z", rng.uniform(0, 60)), 6)
    relief.join(p("Rock"), rock)


def sheet(water, g, x: float, low: float, w: float):
    """Cascade en nappe plissée : un ruisseau sur le plateau, le bord, la falaise, puis l'eau s'effiloche dans le vide."""
    R = g.R
    edge = next(y for y in (-1.2 + 0.02 * k for k in range(60)) if (hit := g.top(x, y))[0] is not None and hit[0].z > 0.78 * R and hit[1].z > 0.5)
    path = [(g.top(x, edge + d)[0], Vector((0, 0, 1)), q * w) for d, q in ((0.3, 0.35), (0.14, 0.8))]
    lip = g.top(x, edge + 0.02)[0]
    path.append((lip + Vector((0, -0.03, 0.005)) * R, Vector((0, -0.7, 0.7)), w))
    out = path[-1][0].y
    for i in range(1, 6):
        z = lip.z + (low * R - lip.z) * i / 5
        at, _ = g.front(x, z / R)
        out = min(out, at.y - 0.015 * R if at is not None else out)
        path.append((Vector((x * R, out, z)), Vector((0, -1, 0)), w * (1, 1.05, 0.95, 0.85, 0.5)[i - 1]))
    rows = []
    for i, (c, n, half) in enumerate(path):
        row = [(u * half, d, (0, -0.1, 0.05, -0.04)[k] if i == 7 else 0) for k, (u, d) in enumerate(((-1, 0.005), (-0.3, 0.035), (0.25, 0.012), (1, 0.03)))]
        rows.append([water.verts.new(c + (Vector((dx, 0, dz)) + n * d) * R) for dx, d, dz in row + [(0, -0.03, 0)]])
    for u, v in zip(rows, rows[1:]):
        for k in range(5):
            water.faces.new((u[k], u[(k + 1) % 5], v[(k + 1) % 5], v[k]))
    water.faces.new(rows[0])
    water.faces.new(rows[-1])


def vine(bm, g, a: float, top: float, length: float, w: float):
    """Liane : ruban qui suit la roche et finit en pointe."""
    side, rows = Vector((-math.sin(a), math.cos(a), 0)), []
    while top > 0.7 and (g.side(a, top)[0] is None or g.side(a, top - 0.06)[1].z > 0.4):  # descendre jusqu'au bord du plateau
        top -= 0.03
    for k in range(4):
        at, n = g.side(a, top - length * k / 3)
        if at is None:
            break
        rows.append((at + Vector((n.x, n.y, max(n.z, 0))) * 0.02 * g.R, w * g.R * (1, 0.9, 0.65, 0)[k]))
    if len(rows) < 4:
        return
    flat = bm.faces.layers.int.get("liane") or bm.faces.layers.int.new("liane")
    left, right = [bm.verts.new(c - side * q) for c, q in rows[:3]], [bm.verts.new(c + side * q) for c, q in rows[:3]]
    for k in range(2):
        bm.faces.new((left[k], left[k + 1], right[k + 1], right[k]))[flat] = 1
    bm.faces.new((left[2], bm.verts.new(rows[3][0]), right[2]))[flat] = 1


# Peinture du 60e palier : une couleur par facette (« vertex colors » du FBX, lues par Roblox), aucun triangle en plus.
STRATA = [(h, Vector((dx, dy, 1)).normalized()) for h, dx, dy in ((0.3, 0.05, -0.04), (0.5, -0.07, 0.05), (0.66, 0.04, 0.06), (0.84, -0.05, -0.05))]
LAYERS = ("34424E", "5A6A72", "85735F", "4A5B62", "7C8C86")  # de bas en haut


def mix(a, b, t: float):
    a, b = (Vector([int(q[k:k + 2], 16) / 255 for k in (0, 2, 4)]) if isinstance(q, str) else q for q in (a, b))
    return a.lerp(b, max(0.0, min(1.0, t)))


def tone(color: str, c, n, R: float, k: float, crown):
    """Couleur d'une facette : centre c, normale n, k au hasard entre 0 et 1, crown = bas et haut du grand feuillage."""
    z, cloud = c.z / R, noise.noise(c / R * 2.6)
    if color == "Rock":
        if z > 1.5 + 0.25 * cloud and abs(c.x) < 0.99 * R:
            return mix("CFE0E6", "F7FCFF", k)  # neige des pics
        if n.z > 0.45 or (0.8 < z < 1.2 and cloud > 0.16):
            return mix("3C9A55", "74C660", k)
        layer = LAYERS[sum((c - Vector((0, 0, h * R))).dot(up) > 0 for h, up in STRATA)]
        return mix(mix(layer, "1D2630", 0.25 * k), "A9BDBD", max(0, n.z) * 0.5)
    if color == "Bark":
        return mix("4F9A4E", "7CC25C", k) if n.z > 0.72 and z < 1.2 else mix("4A3122", "9A7550", 0.65 * k + 0.35 * max(0, n.z))
    if color == "Leaf":
        t = (c.z - crown[0]) / (crown[1] - crown[0]) if c.z > crown[0] else 0.35 + 0.4 * n.z
        base = mix("0F6F68", "2FC295", t * 1.7) if t < 0.6 else mix("2FC295", "B4F29A", (t - 0.6) * 2)
        return mix(base, "0C5F63", 0.35 * k)
    if color == "Moss":
        return mix("2C8B4C", "8AD35F", 0.5 + 0.5 * cloud + 0.4 * (k - 0.5))
    if color == "Cap":
        return mix("FFE9C4", "FFC98A", k) if n.z < 0 else mix("D94A2B", "FF9553", 0.55 * k + 0.45 * n.z)
    if color == "Fungus":
        return mix("FFF6DF", "FFFFFF", k) if n.z > 0.2 else mix("BFA77C", "EADBB4", k)
    if color == "Gem":
        return mix("7B3FE0", "EBD3FF", 0.25 + 0.75 * k)
    foam = max((0.5 - z) / 0.2, 1 if z > 1.2 else 0)  # cascade bleue, écume en bas ; feux follets blancs
    return mix("58C8F2", "F4FFFF", max(foam, 0.45 * (n.x > 0) + 0.2 * k))


def paint(objs, R: float):
    """Peint les maillages du palier et assombrit les creux (rayons lancés autour de chaque facette)."""
    verts, polys = [], []
    for obj in objs:
        polys += [[i + len(verts) for i in q.vertices] for q in obj.data.polygons]
        verts += [v.co.copy() for v in obj.data.vertices]
    tree_, rng = BVHTree.FromPolygons(verts, polys), random.Random(60)
    rays = [Vector((rng.gauss(0, 1), rng.gauss(0, 1), rng.gauss(0, 1))).normalized() for _ in range(24)]
    home = Vector((0, GAP * 7, 0))
    crown = (1.72 * R, max(v.z for v in verts))
    for obj in objs:
        color, me = obj.name.split("_T7")[1], obj.data
        layer = me.color_attributes.new("Peinture", "BYTE_COLOR", "CORNER")
        for q in me.polygons:
            rgb = tone(color, q.center - home, q.normal, R, rng.random(), crown)
            if not COLORS[color][3]:  # pas d'ombre sur ce qui brille
                out = [d if d.dot(q.normal) > 0 else -d for d in rays]
                dark = sum(tree_.ray_cast(q.center + q.normal * 0.01 * R, d, 0.45 * R)[0] is not None for d in out) / len(out)
                rgb = mix(rgb, Vector((0.05, 0.08, 0.13)), 0.62 * dark)
            for i in q.loop_indices:
                layer.data[i].color_srgb = (*rgb, 1)


# Les 60 aspects : (nom, couleurs qui changent). Couleur absente : celle de la forme (COLORS). « * » : lumineux (Neon).
LOOKS = [
    [("CRAIE", {"Rock": "E4DFD0"}), ("GRÈS", {"Rock": "C9A36B"}), ("ARGILE", {"Rock": "B5694A"}), ("SCHISTE", {"Rock": "727880"}),
     ("GRANIT", {"Rock": "9A9896"}), ("GRANIT ROSE", {"Rock": "C08E86"}), ("ARDOISE", {"Rock": "46505E"}), ("BASALTE", {"Rock": "303238"}),
     ("JASPE", {"Rock": "8E3B32"}), ("JADE", {"Rock": "4F9E78"})],
    [("MOUSSE TENDRE", {"Moss": "8DBB4A"}), ("MOUSSE ÉPAISSE", {"Moss": "4E8B3A"}), ("LICHEN", {"Moss": "C9B84A"}), ("FOUGÈRE", {"Moss": "2F7A46"}),
     ("BRUYÈRE", {"Moss": "A565B5"}), ("AUTOMNE", {"Moss": "C8702B"}), ("FEUILLES ROUGES", {"Moss": "A8322A"}), ("PÉTALES", {"Moss": "F0A8C8"}),
     ("ROSÉE", {"Moss": "6FC7A8"}), ("GIVRE", {"Moss": "DDEFF5"})],
    [("BOLETS", {"Cap": "8A5A34"}), ("GIROLLES", {"Cap": "E09A2E"}), ("AMANITES", {"Cap": "C4302B"}), ("PIEDS BLEUS", {"Cap": "6A5FB8"}),
     ("MORILLES", {"Cap": "4E3A2A", "Moss": "7A8B4A"}), ("CORAIL", {"Cap": "F0785A", "Moss": "2F7A46"}), ("ENCRE", {"Cap": "26262F", "Rock": "9A9896"}),
     ("FEU FOLLET", {"Cap": "8CFF9A*", "Rock": "46505E"}), ("CLAIR DE LUNE", {"Cap": "9FD8FF*", "Rock": "3C4456"}), ("BRAISE", {"Cap": "FF8A3A*", "Rock": "3A3230"})],
    [("RUNES DE CRAIE", {"Rune": "F2F2E8"}), ("RUNES D'OCRE", {"Rune": "D98A3A"}), ("RUNES D'EAU", {"Rune": "4FB4FF*"}), ("RUNES DE SÈVE", {"Rune": "8CFF5C*"}),
     ("RUNES D'AMBRE", {"Rune": "FFB52E*"}), ("RUNES DE SANG", {"Rune": "FF4438*"}), ("RUNES DE BRUME", {"Rune": "C8D8FF*", "Rock": "565E70"}),
     ("RUNES D'ORAGE", {"Rune": "FFF27A*", "Rock": "3A4050"}), ("RUNES DE NUIT", {"Rune": "A878FF*", "Rock": "2E2C3C"}),
     ("RUNES ANCIENNES", {"Rune": "4DFFD2*", "Rock": "3C4641"})],
    [("QUARTZ", {"Gem": "F2F6FF*"}), ("CITRINE", {"Gem": "FFD94A*"}), ("AMBRE", {"Gem": "FF9A2E*", "Leaf": "8A8A2E"}), ("GRENAT", {"Gem": "E8324A*", "Leaf": "A8502A"}),
     ("QUARTZ ROSE", {"Gem": "FF8FC8*", "Leaf": "E8A0C0"}), ("AMÉTHYSTE", {"Gem": "A45BFF*", "Rock": "4A4458"}), ("SAPHIR", {"Gem": "4A7BFF*", "Rock": "3E4658"}),
     ("TURQUOISE", {"Gem": "35E0D8*", "Rock": "3C4641"}), ("ÉMERAUDE", {"Gem": "2FE07A*", "Rock": "33403A"}), ("OPALE", {"Gem": "E8C8FF*", "Rock": "D8D4E0", "Leaf": "9FD8C8"})],
    [("MONT VERT", {}), ("MONT D'AUTOMNE", {"Leaf": "D0702A", "Moss": "B08A3A"}), ("MONT CERISIER", {"Leaf": "F4A6CC", "Moss": "8DBB6A"}),
     ("MONT DES NEIGES", {"Moss": "EAF4FA", "Leaf": "5E8A78", "Water": "BFE6FF*"}), ("MONT DES BRUMES", {"Rock": "6E7888", "Leaf": "4A6A70", "Moss": "7A9A98", "Water": "E0ECFF*"}),
("ARBRE D'ORAGE", {"Rock": "3A4050", "Bark": "7A6E66", "Leaf": "4A6078", "Moss": "465A50", "Water": "FFF27A*"}),
     ("ARBRE D'OR", {"Rock": "7A6242", "Bark": "4A2E18", "Leaf": "F0C040", "Moss": "C89A3A", "Water": "FFF4C8*"}),
     ("ARBRE DE MINUIT", {"Rock": "2E2E48", "Bark": "6A60A0", "Leaf": "3F56B0", "Moss": "34407A", "Water": "8CD4FF*"}),
     ("ARBRE DE L'AURORE", {"Rock": "443C5E", "Bark": "E4DCEC", "Leaf": "B05AE0", "Moss": "2FA88A", "Water": "FFB0F4*"}),
     ("CŒUR DE LA FORÊT", {"Rock": "4A5658", "Bark": "6E5238", "Leaf": "35C99A", "Moss": "3FA05A", "Gem": "B78CFF*", "Cap": "FF8A5A*", "Water": "C8FBFF*"})],
]


THEMES = {
    "Forest": [forest_0, forest_1, forest_2, forest_3, forest_4, forest_5, forest_6, forest_7],
}


def fits(lo, hi) -> bool:
    """Le contrat de taille : charge posée sur Grip (z = 0)."""
    return abs(lo[2]) < 0.01 and hi[0] - lo[0] <= LAST * 1.3


def build(theme: str):
    objs, wrong = [], []
    for tier, builder in enumerate(THEMES[theme]):
        parts = {}
        builder(lambda color: parts.setdefault(color, bmesh.new()))
        lo, hi = o.bounds(parts.values())
        tris = 0
        for color, bm in sorted(parts.items()):
            relief.mark(bm)
            flat = bm.faces.layers.int.get("liane")  # ruban plat : mark() peut l'avoir retourné contre la roche
            for f in [f for f in bm.faces if flat and f[flat] and f.normal.dot(f.calc_center_median() * Vector((1, 1, 0))) < 0]:
                f.normal_flip()
            bmesh.ops.translate(bm, vec=(0, GAP * tier, 0), verts=bm.verts)
            obj = relief.finish(f"{theme}_T{tier}{color}", bm, 0)
            cliff = theme == "Forest" and tier >= 1 and (color == "Rock" or tier == 7)  # falaise : arêtes visibles entre les facettes
            obj.data.set_sharp_from_angle(angle=math.radians(16 if cliff else 40))
            obj.data.materials.append(material(color))
            tris += relief.tris(obj)
            objs.append(obj)
        if (theme, tier) == ("Forest", 7):
            paint(objs[-len(parts):], wide(59) / 2)
            for obj in objs[-len(parts):]:
                obj.data.materials[0] = material(obj.name.split("_T7")[1], "peint")
        print(f"{theme}_T{tier} de {[round(x, 2) for x in lo]} à {[round(x, 2) for x in hi]} triangles {tris} {sorted(parts)}")
        if tris > MAX_TRIS[theme][tier] or not fits(lo, hi):
            wrong.append(f"T{tier}")
    assert not wrong, f"hors contrat : {', '.join(wrong)}"
    return objs


def material(color: str, look: str = ""):
    """Matière de l'aperçu ; look : autre couleur (LOOKS), « * » à la fin = lumineuse."""
    name = "M_" + color + look
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    hexa, metal, rough, glow = COLORS[color]
    if look == "peint":
        glow *= 0.35
    elif look:
        hexa, glow = look.rstrip("*"), 0.9 if look.endswith("*") else 0
    mat = bpy.data.materials.new(name)
    mat.diffuse_color = o.srgb(hexa)
    mat.use_nodes = True
    mat.use_backface_culling = True  # comme Roblox : une face à l'envers se voit
    b = mat.node_tree.nodes["Principled BSDF"].inputs
    b["Base Color"].default_value = o.srgb(hexa)
    b["Metallic"].default_value, b["Roughness"].default_value = metal, rough
    b["Emission Color"].default_value, b["Emission Strength"].default_value = o.srgb(hexa), glow
    if look == "peint":
        layer = mat.node_tree.nodes.new("ShaderNodeVertexColor")
        layer.layer_name = "Peinture"
        for name in ("Base Color", "Emission Color"):
            mat.node_tree.links.new(layer.outputs["Color"], b[name])
    return mat


BODY = {  # personnage R15 en blocs, pour juger la taille : (centre, taille)
    "Forest": (((0, 0.1, -0.5), (2, 2, 1)), ((0, -1.5, -0.35), (1.2, 1.2, 1.2)), ((-0.52, 2.1, -0.55), (0.96, 2, 0.95)),
               ((0.52, 2.1, -0.55), (0.96, 2, 0.95)), ((-1.45, -0.5, -1.2), (0.85, 0.85, 1.9)), ((1.45, -0.5, -1.2), (0.85, 0.85, 1.9))),
}


def dummy(theme: str, m):
    bm = bmesh.new()
    for c, size in BODY[theme]:
        o.box(bm, c, size)
    obj = relief.finish("dummy", bm, 0)
    obj.matrix_world = m
    mat = bpy.data.materials.new("M_dummy")
    mat.use_nodes = True
    mat.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.95, 0.35, 0.05, 1)  # orange : on le voit même sous la montagne
    obj.data.materials.append(mat)


def studio(width: int, height: int, view: float, center, tilt: float):
    """Rendu orthographique : `view` studs de large, centré sur center, vu de `tilt` degrés au-dessus."""
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_EEVEE"  # Cycles : dix fois plus long pour la même planche
    scene.eevee.taa_render_samples = 8
    scene.render.resolution_x, scene.render.resolution_y = width, height
    scene.view_settings.view_transform = "Standard"
    if scene.camera is None:
        world = bpy.data.worlds.new("w")
        world.use_nodes = True
        world.node_tree.nodes["Background"].inputs[0].default_value = (0.2, 0.23, 0.3, 1)
        scene.world = world
        for angle, energy in (((50, 0, -35), 2.6), ((60, 0, 50), 1.0)):
            sun = bpy.data.objects.new("s", bpy.data.lights.new("s", "SUN"))
            sun.data.energy, sun.rotation_euler = energy, [math.radians(a) for a in angle]
            scene.collection.objects.link(sun)
        scene.camera = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
        scene.camera.data.type, scene.camera.data.clip_end = "ORTHO", 2000
        scene.collection.objects.link(scene.camera)
    e = math.radians(tilt)
    scene.camera.data.ortho_scale = view
    scene.camera.location = Vector(center) + Vector((0, -math.cos(e), math.sin(e))) * 500
    scene.camera.rotation_euler = (math.radians(90) - e, 0, 0)


def shot(path: str):
    bpy.context.scene.render.filepath = path
    bpy.ops.render.render(write_still=True)


def preview_forest(objs, path: str, tiers=()):
    """Les 60 paliers, chacun cadré comme en jeu (la caméra recule) ; --tiers 0,12,59 : ces paliers à la même échelle."""
    turn, cell = o.rot("Z", 24), 10.0
    shapes = [[x for x in objs if x.name.startswith(f"Forest_T{i}")] for i in range(8)]
    tops = [max((x.matrix_world @ v.co).z for x in shape for v in x.data.vertices) for shape in shapes]

    def pose(tier: int, m):
        (stage, base), body = shape(tier), 1 + 0.3 * tier / 59
        k = wide(tier) / wide(base)
        for x in shapes[stage]:
            c = x.copy()
            bpy.context.scene.collection.objects.link(c)
            c.hide_render = False
            c.matrix_world = m @ turn @ Matrix.Scale(k, 4) @ o.T((0, -GAP * stage, 0))
            color = x.name.split(f"_T{stage}")[1]
            look = LOOKS[tier // 10][tier % 10][1].get(color, "")
            if look and stage != 7:  # le 60 est peint
                c.material_slots[0].link = "OBJECT"
                c.material_slots[0].material = material(color, look)
        dummy("Forest", m @ turn @ Matrix.Scale(body, 4))
        return tops[stage] * k

    for x in objs:
        x.hide_render = True
    for tier in range(0 if tiers else 60):
        stage, base = shape(tier)
        seen = max(7.5, tops[stage] * wide(tier) / wide(base) + 4, wide(tier) * 1.2)  # studs visibles dans la case : le recul de la caméra
        m = o.T((tier % 10 * cell, 0, -(tier // 10) * cell)) @ Matrix.Scale(cell * 0.86 / seen, 4) @ o.T((0, 0, 3 - seen * 0.4))
        pose(tier, m)
    if not tiers:
        studio(1700, 1050, cell * 10.2, (cell * 4.5, 0, -cell * 2.55), 8)
        return shot(path)
    at, high = 0.0, 0.0
    for tier in tiers:
        at += wide(tier) * 0.58 + 3
        high = max(high, pose(tier, o.T((at, 0, 0))))
        at += wide(tier) * 0.58 + 3
    studio(1700, 760, max(at + 16, (high + 16) * 1700 / 760), (at / 2, 0, high / 2 - 1), 5)
    shot(path)


def montage(objs):
    """Écrit dans entrainement.luau les tailles, positions et couleurs des 60 paliers. Blender (x, y, z) devient (-x, z, y)
    dans Roblox : l'avant (-Y) passe vers -Z."""
    lines, colors = ['local THEME = "Forest"', "-- stylua: ignore start",
                     "local PARTS: { [string]: { number } } = {"], {}
    for obj in objs:
        i, color = int(obj.name.split("_T")[1][0]), obj.name.split("_T")[1][1:]
        colors.setdefault(i, []).append(color)
        pts = [obj.matrix_world @ v.co - Vector((0, GAP * i, 0)) for v in obj.data.vertices]
        lo, hi = (Vector([f(q[k] for q in pts) for k in range(3)]) for f in (min, max))
        size, mid = hi - lo, (hi + lo) / 2
        lines.append(f"\t{obj.name} = {{ " + ", ".join(f"{v:.3f}" for v in (size.x, size.z, size.y, -mid.x, mid.z, mid.y)) + " },")
    lines += ["}", "local TIERS: { [number]: { any } } = {"]
    for tier in range(60):
        (i, base), (name, look) = shape(tier), LOOKS[tier // 10][tier % 10]
        assert set(look) <= set(colors[i]), f"palier {tier + 1} : couleur sans maillage"
        if i == 7:  # peint : la pièce reste blanche, ses couleurs sont dans le maillage
            look = {c: "FFFFFF" + "*" * (COLORS[c][3] > 0) for c in colors[i]}
        paint = ", ".join(f'{c} = "{look.get(c) or COLORS[c][0] + "*" * (COLORS[c][3] > 0)}"' for c in colors[i])
        lines.append(f'\t[{tier}] = {{ {i}, {wide(tier) / wide(base):.4f}, {{ {paint} }}, "{name}" }},')
    lines += ["}", "-- stylua: ignore end"]
    path = os.path.join(HERE, "entrainement.luau")
    text = open(path, encoding="utf-8").read()
    head, tail = text.index("-- <données>\n") + len("-- <données>\n"), text.index("-- </données>")
    open(path, "w", encoding="utf-8", newline="\n").write(text[:head] + "\n".join(lines) + "\n" + text[tail:])


if __name__ == "__main__":
    bpy.ops.wm.read_factory_settings(use_empty=True)
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    for name in THEMES:
        if "--only" in argv and name != argv[argv.index("--only") + 1]:
            continue
        built = build(name)
        if "--preview" not in argv:
            shape_ = f"_T{argv[argv.index('--shape') + 1]}" if "--shape" in argv else ""  # une seule forme à réimporter
            relief.export([x for x in built if shape_ in x.name], os.path.join(HERE, f"entrainement_{name}{shape_}.fbx"))
            if name == "Forest":
                montage(built)
        else:
            path = argv[argv.index("--preview") + 1]
            preview_forest(built, path, [int(x) for x in argv[argv.index("--tiers") + 1].split(",")] if "--tiers" in argv else ())
