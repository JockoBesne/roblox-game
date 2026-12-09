# Arène Inferno : le seigneur vampire de lave (pose « 6-7 ») et le décor (têtes de mort, chauves-souris, zombies,
# pics de basalte, volcan, fissures du sol, et le grand volcan dont l'arène occupe le cratère). Génère blender/inferno.fbx : maillages nommés Inferno_<Objet>.
# Relancer : blender -b -P blender/inferno.py            (aperçu en plus : ... -- --preview chemin.png)
# Ensuite dans Studio : File › Import 3D de blender/inferno.fbx, puis blender/inferno.luau dans la barre de commande.
# Règles (comme decor.py) : facettes plates, une couleur par maillage (la Color de la MeshPart).
# Le vampire : toutes ses pièces dans le même repère (origine = surface de la lave sous son nombril, il regarde
# vers -Y). Le script affiche le centre et la taille de chaque pièce : inferno.luau les recopie pour le remonter.
# Les avant-bras (ArmL, ArmR) sont des pièces à part, articulées au coude : pour animer le « 6-7 » plus tard.
import math
import os
import sys

import bmesh
import bpy
from mathutils import Euler, Matrix, Vector, noise

HERE = os.path.dirname(os.path.abspath(__file__))
ELBOW_L = Vector((-22, -5, 26))
ELBOW_R = Vector((22, -5, 26))
WRIST_L = Vector((-30, -17, 37))  # main haute
WRIST_R = Vector((30, -17, 20))  # main basse


def srgb(hexa: str):
    def lin(c):
        return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4

    return tuple(lin(int(hexa[i : i + 2], 16) / 255) for i in (0, 2, 4)) + (1,)


def finish(name: str, bm, color: str, recenter: bool = True):
    if recenter:
        lo_z = min(v.co.z for v in bm.verts)
        cx = sum(v.co.x for v in bm.verts) / len(bm.verts)
        cy = sum(v.co.y for v in bm.verts) / len(bm.verts)
        for v in bm.verts:
            v.co -= Vector((cx, cy, lo_z))
    lo = [min(v.co[i] for v in bm.verts) for i in range(3)]
    hi = [max(v.co[i] for v in bm.verts) for i in range(3)]
    print("PIECE", name, "centre", [round((a + b) / 2, 2) for a, b in zip(lo, hi)],
          "taille", [round(b - a, 2) for a, b in zip(lo, hi)])
    for f in bm.faces:
        f.smooth = False
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    mat = bpy.data.materials.new(name)
    mat.diffuse_color = srgb(color)
    mesh.materials.append(mat)
    print("     triangles:", sum(len(p.vertices) - 2 for p in mesh.polygons))
    return obj


def ico(bm, center, radii, sub=2, amp=0.0, freq=1.6, seed=0.0, rot=(0, 0, 0), shape=None):
    """Sphère déformée ajoutée à bm. shape(d) -> Vector (d = direction unitaire) remplace l'ellipsoïde."""
    m = Euler(rot).to_matrix()
    verts = bmesh.ops.create_icosphere(bm, subdivisions=sub, radius=1)["verts"]
    for v in verts:
        d = v.co.normalized()
        p = shape(d) if shape else Vector((d.x * radii[0], d.y * radii[1], d.z * radii[2]))
        p *= 1 + amp * noise.noise(d * freq + Vector((seed, seed * 0.7, 0)))
        v.co = m @ p + Vector(center)
    return verts


def tube(bm, path, radii, sides=6, wobble=0.0, seed=0.0):
    """Membre, corne, doigt : anneaux le long de path. Rayon 0 au bout = pointe."""
    path = [Vector(p) for p in path]
    rings = []
    for i, (p, r) in enumerate(zip(path, radii)):
        if r == 0:
            rings.append([bm.verts.new(p)])
            continue
        t = (path[min(i + 1, len(path) - 1)] - path[max(i - 1, 0)]).normalized()
        side = t.cross(Vector((0, 0, 1)) if abs(t.z) < 0.9 else Vector((1, 0, 0))).normalized()
        up = side.cross(t)
        ring = []
        for k in range(sides):
            a = 2 * math.pi * k / sides
            rr = r * (1 + wobble * noise.noise(p * 0.3 + Vector((k, seed, 0))))
            ring.append(bm.verts.new(p + (side * math.cos(a) + up * math.sin(a)) * rr))
        rings.append(ring)
    for a, b in zip(rings, rings[1:]):
        if len(b) == 1:
            for k in range(sides):
                bm.faces.new((a[k], a[(k + 1) % sides], b[0]))
        elif len(a) == 1:
            for k in range(sides):
                bm.faces.new((a[0], b[(k + 1) % sides], b[k]))
        else:
            for k in range(sides):
                bm.faces.new((a[k], a[(k + 1) % sides], b[(k + 1) % sides], b[k]))
    if len(rings[0]) > 1:
        bm.faces.new(list(reversed(rings[0])))
    if len(rings[-1]) > 1:
        bm.faces.new(rings[-1])


def loft(bm, rings_def, sides=12, amp=0.0, seed=0.0):
    """Tronc vertical : rings_def = [(z, rx, ry, cy)], fermé en haut et en bas."""
    rings = []
    for z, rx, ry, cy in rings_def:
        ring = []
        for k in range(sides):
            a = 2 * math.pi * k / sides
            p = Vector((math.cos(a) * rx, cy + math.sin(a) * ry, z))
            p += Vector((math.cos(a), math.sin(a), 0)) * amp * noise.noise(p * 0.15 + Vector((seed, 0, 0)))
            ring.append(bm.verts.new(p))
        rings.append(ring)
    for a, b in zip(rings, rings[1:]):
        for k in range(sides):
            bm.faces.new((a[k], a[(k + 1) % sides], b[(k + 1) % sides], b[k]))
    bm.faces.new(list(reversed(rings[0])))
    bm.faces.new(rings[-1])


def poly(bm, pts, toward):
    """Face plate orientée vers toward (une seule face visible, comme dans Roblox)."""
    vs = [bm.verts.new(Vector(p)) for p in pts]
    n = (vs[1].co - vs[0].co).cross(vs[2].co - vs[0].co)
    if n.dot(Vector(toward)) < 0:
        vs.reverse()
    bm.faces.new(vs)


def spike(bm, base_center, base_r, tip, sides=4):
    tube(bm, [base_center, tip], [base_r, 0], sides)


# --- Le vampire ----------------------------------------------------------------------------------------------------
HEAD_C = Vector((0, -1.5, 51))
HEAD_R = Vector((6.6, 7.0, 9.0))


def head_shape(d: Vector, grow: float = 1.0) -> Vector:
    x, y, z = d.x * HEAD_R.x, d.y * HEAD_R.y, d.z * HEAD_R.z
    if d.z < 0:  # mâchoire étroite, menton en pointe
        x *= 1 + 0.42 * d.z
        y *= 1 + 0.15 * d.z
        if d.z < -0.75:
            z *= 1.12
    if d.y < -0.3 and -0.25 < d.z < 0.12 and abs(d.x) > 0.5:  # pommettes saillantes
        x *= 1.1
    if d.y < 0 and -0.65 < d.z < -0.28 and abs(d.x) > 0.45:  # joues creuses
        x *= 0.88
    if 0.16 < d.z < 0.42 and d.y < -0.5:  # arcades sourcilières
        y *= 1.1
    if d.y > 0:  # crâne plus long derrière
        y *= 1.12
    return Vector((x, y, z)) * grow


_FACE = []


def face_pt(x: float, z: float, out: float = 0.0) -> Vector:
    """Point de la surface du visage (devant, -Y) en (x, z) par rapport au centre de la tête, avancé de out."""
    if not _FACE:
        n = 140
        for i in range(n):
            for j in range(n):
                th, ph = math.pi * (i + 0.5) / n, math.pi * (j + 0.5) / n
                d = Vector((math.cos(ph) * math.sin(th), -math.sin(ph) * math.sin(th), math.cos(th)))
                _FACE.append(head_shape(d))
    best = min(_FACE, key=lambda p: (p.x - x) ** 2 + (p.z - z) ** 2)
    return HEAD_C + Vector((x, best.y - out, z))


def front_y(x: float, z: float, rings) -> float:
    """Devant du tronc (loft) en (x, z) : y de la surface."""
    for (z0, rx0, ry0, cy0), (z1, rx1, ry1, cy1) in zip(rings, rings[1:]):
        if z0 <= z <= z1:
            t = (z - z0) / (z1 - z0)
            rx, ry, cy = rx0 + (rx1 - rx0) * t, ry0 + (ry1 - ry0) * t, cy0 + (cy1 - cy0) * t
            return cy - ry * math.sqrt(max(0.0, 1 - (x / rx) ** 2))
    raise ValueError(z)


TORSO = [(-3, 11, 7, 0.5), (8, 11.5, 7, 0), (18, 13.5, 8, -0.5), (27, 16, 8.5, -0.5), (33, 16.5, 8, 0),
         (37, 12, 6.5, 0.5), (40, 7.6, 6.2, 0), (44, 6.6, 5.6, -0.6), (48, 5.8, 5.0, -1.0)]


def vampire():
    out = []
    skin, dark, bone = "BDB5C2", "120A0E", "E8DFC8"

    # Buste, cou court et épais, épaules, bras (jusqu'au coude). Peau blafarde de vampire.
    bm = bmesh.new()
    loft(bm, TORSO, sides=12, amp=0.6, seed=1)
    for s in (-1, 1):
        ico(bm, (s * 16, 0.5, 34.5), (5.6, 5.6, 5), sub=2, amp=0.08, seed=s)
        tube(bm, [(s * 17, 0, 33), (s * 20, -2.5, 29.5), (s * 22, -5, 26)], [4.4, 3.9, 3.5], sides=8)
        ico(bm, ELBOW_R * Vector((s, 1, 1)), (3.7, 3.7, 3.7), sub=1)
        # côtes et muscles secs, en relief sous la peau
        for k, z in enumerate((14, 18, 22)):
            tube(bm, [(s * 3, -7.6 + k * 0.1, z), (s * 8, -6.9, z - 1.2), (s * 11.5, -4.5, z - 2.5)],
                 [0.7, 0.8, 0.5], sides=4)
    out.append(finish("Inferno_VampireBody", bm, skin, recenter=False))

    # Tête : grosse tête anguleuse, pommettes, nez crochu, grandes oreilles de chauve-souris.
    bm = bmesh.new()
    ico(bm, HEAD_C, None, sub=3, shape=head_shape)
    tube(bm, [face_pt(0, 2.2, -0.3), face_pt(0, -1.4, 1.6), face_pt(0, -2.9, 0.5)], [0.85, 1.0, 0.45], sides=5)
    for s in (-1, 1):
        ico(bm, face_pt(s * 0.95, -2.3, 0.4), (0.65, 0.5, 0.45), sub=1)  # ailes du nez
        tube(bm, [HEAD_C + Vector((s * 6.0, 0.8, 0.5)), HEAD_C + Vector((s * 8.8, 2.0, 3.4)),
                  HEAD_C + Vector((s * 12.4, 3.8, 7.8))], [2.4, 1.6, 0], sides=4)
    out.append(finish("Inferno_VampireHead", bm, skin, recenter=False))

    # Noir : cheveux plaqués en pointe sur le front, sourcils froncés épais, pupilles fendues, bouche en rictus.
    bm = bmesh.new()
    hv = ico(bm, HEAD_C, None, sub=3, shape=lambda d: head_shape(d, 1.06))
    drop = []
    for v in hv:
        d = (v.co - HEAD_C)
        d = Vector((d.x / HEAD_R.x, d.y / HEAD_R.y, d.z / HEAD_R.z)).normalized()
        line = 0.32 + 0.4 * min(1, abs(d.x) / 0.45)  # pointe au milieu du front
        if not (d.z > line or (d.y > 0.05 and d.z > -0.3)):
            drop.append(v)
    bmesh.ops.delete(bm, geom=drop, context="VERTS")
    grin = [(-3.6, -3.7), (-1.8, -4.6), (0, -4.9), (1.8, -4.6), (3.6, -3.7)]
    for s in (-1, 1):
        tube(bm, [face_pt(s * 0.7, 2.2, 0.5), face_pt(s * 2.7, 3.0, 0.6), face_pt(s * 5.0, 4.1, 0.3)],
             [1.15, 1.25, 0.45], sides=5)
        ico(bm, face_pt(s * 2.7, 1.0, 0.75), (0.22, 0.2, 0.55), sub=1)
    tube(bm, [face_pt(x, z, 0.15) for x, z in grin], [0.35, 0.85, 1.0, 0.85, 0.35], sides=6)
    # gilet sombre ouvert en V sur le torse (on voit la peau au milieu)
    vest = bmesh.new()
    loft(vest, [(z, rx + 0.6, ry + 0.6, cy) for z, rx, ry, cy in TORSO[:6]], sides=24, amp=0.6, seed=1)
    cut = [f for f in vest.faces if (c := f.calc_center_median()).y < -3 and abs(c.x) < 1.5 + max(0, c.z - 8) * 0.32]
    cut += [f for f in vest.faces if f.calc_center_median().z > 36.5 or f.calc_center_median().z < -2.5]
    bmesh.ops.delete(vest, geom=list(set(cut)), context="FACES")
    vm = bpy.data.meshes.new("tmp")
    vest.to_mesh(vm)
    vest.free()
    bm.from_mesh(vm)
    bpy.data.meshes.remove(vm)
    out.append(finish("Inferno_VampireDark", bm, dark, recenter=False))

    # Ombres du visage (violet sombre) : orbites creuses autour des yeux, lèvre inférieure.
    bm = bmesh.new()
    for s in (-1, 1):
        ico(bm, face_pt(s * 2.7, 1.1, -0.15), (2.5, 0.55, 1.4), sub=2, rot=(0, -s * 0.4, s * 0.35))
    tube(bm, [face_pt(x, z - 0.95, 0.2) for x, z in grin[1:-1]], [0.35, 0.45, 0.35], sides=5)
    out.append(finish("Inferno_VampireShade", bm, "4A2238", recenter=False))

    # Yeux (Neon dans Studio) : grands, en amande, coin extérieur relevé.
    bm = bmesh.new()
    for s in (-1, 1):
        ico(bm, face_pt(s * 2.7, 1.0, 0.1), (1.7, 0.5, 0.62), sub=1, rot=(0, -s * 0.4, s * 0.35))
    out.append(finish("Inferno_VampireEyes", bm, "FF2020", recenter=False))

    # Dents : rangée du haut et deux longs crocs qui descendent sur le menton.
    bm = bmesh.new()
    for x in (-1.0, -0.35, 0.35, 1.0):
        spike(bm, face_pt(x, -4.3, 0.55), 0.3, face_pt(x, -5.1, 0.6))
    for s in (-1, 1):
        spike(bm, face_pt(s * 1.75, -4.2, 0.6), 0.6, face_pt(s * 1.6, -7.4, 0.95), sides=5)
    out.append(finish("Inferno_VampireFangs", bm, bone, recenter=False))

    # Veines de lave (Neon) qui partent du médaillon sur la poitrine, dans l'ouverture du gilet.
    bm = bmesh.new()
    for path in ([(0, 31), (-2.4, 26), (-3.2, 20), (-2.6, 14)], [(0, 31), (2.6, 25), (3.0, 19), (2.4, 13)],
                 [(-2.4, 26), (-5.4, 23.5)], [(2.6, 25), (5.6, 27.5)], [(0, 30), (0.6, 22), (-0.3, 11)],
                 [(-3.2, 20), (-1.2, 17)], [(3.0, 19), (4.2, 16.5)]):
        tube(bm, [Vector((x, front_y(x, z, TORSO) - 0.75, z)) for x, z in path], [0.45] * len(path), sides=4)
    out.append(finish("Inferno_VampireVeins", bm, "FF5A14", recenter=False))

    # Cornes et épaulières de basalte à pointes.
    bm = bmesh.new()
    for s in (-1, 1):
        tube(bm, [HEAD_C + Vector((s * 4.1, -1.5, 6.7)), HEAD_C + Vector((s * 7.8, 1, 9.9)),
                  HEAD_C + Vector((s * 10.6, 4.8, 12)), HEAD_C + Vector((s * 12, 8.6, 15.6)),
                  HEAD_C + Vector((s * 11.5, 10.2, 21.3))], [2.2, 1.8, 1.4, 0.8, 0], sides=6)
        ico(bm, (s * 16.5, 0.3, 36), (7.2, 7.0, 4.4), sub=2, amp=0.05, seed=s * 3)
        for base, tip in (((s * 13.5, -1.5, 39.5), (s * 14.5, -2.5, 46)), ((s * 17.5, 0.5, 39.8), (s * 20, 0.5, 47.5)),
                          ((s * 21, 2.0, 37.5), (s * 25.5, 2.5, 43))):
            spike(bm, base, 1.4, tip, sides=5)
    out.append(finish("Inferno_VampireHorns", bm, "2B2322", recenter=False))

    # Cape et grand col pointu : dehors noir (vu de dos), doublure rouge (vue de face, autour du corps et de la tête).
    def cape_grid(inset: float):
        cols, rows = 26, 9
        grid = []
        for j in range(rows + 1):
            t = j / rows  # 0 = bas (dans la lave), 1 = haut du col
            z = -1 + t * 63
            if z < 40:  # cape : s'évase vers le bas
                rx, ry, cy, umax = 20 + (40 - z) * 0.16, 10 + (40 - z) * 0.1, 0.5, 1.65
            else:  # col : resserré à la nuque, s'ouvre en éventail derrière la tête
                k = (z - 40) / 22
                rx, ry, cy, umax = 15 + 2 * k, 7 + 3 * k, 1 + k, 1.45
            row = []
            for i in range(cols + 1):
                u = -umax + 2 * umax * i / cols
                zz = z
                if j == 0:  # ourlet déchiqueté
                    zz += 4.5 if i % 2 else 0
                if j == rows:  # deux grandes pointes de chaque côté de la tête
                    zz = 58 + 12 * abs(math.sin(u)) ** 2.2
                rr = 1 - inset / max(rx, ry)
                row.append(Vector((rx * rr * math.sin(u), cy + ry * rr * math.cos(u), zz)))
            grid.append(row)
        return grid

    for name, color, inset, inward in (("Inferno_VampireCape", "1A1216", 0, False),
                                       ("Inferno_VampireLining", "8E0E1E", 0.35, True)):
        bm = bmesh.new()
        g = [[bm.verts.new(p) for p in row] for row in cape_grid(inset)]
        for j in range(len(g) - 1):
            for i in range(len(g[0]) - 1):
                f = bm.faces.new((g[j][i], g[j][i + 1], g[j + 1][i + 1], g[j + 1][i]))
                f.normal_update()
                c = (sum((v.co for v in f.verts), Vector()) / 4)
                away = Vector((c.x, c.y - 0.5, 0))
                if (f.normal.dot(away) > 0) == inward:
                    f.normal_flip()
        out.append(finish(name, bm, color, recenter=False))

    # Ailes de chauve-souris, à moitié ouvertes derrière la cape (membrane tournée vers l'avant).
    bm = bmesh.new()
    for s in (-1, 1):
        S, W = Vector((s * 9, 13, 30)), Vector((s * 34, 17, 62))
        tips = [Vector((s * 52, 19, 76)), Vector((s * 62, 20, 56)), Vector((s * 57, 19, 34)),
                Vector((s * 42, 17, 18))]
        B = Vector((s * 14, 14, 12))
        tube(bm, [S, (S + W) / 2 + Vector((0, 0, 3)), W], [1.8, 1.5, 1.2], sides=5)
        spike(bm, W + Vector((0, 0, 1)), 1.6, W + Vector((s * -3, 0, 7)), sides=5)  # griffe du pouce
        for tp in tips:
            tube(bm, [W, tp], [1.0, 0], sides=4)
        chain = [W] + tips
        for a, b in zip(tips, tips[1:]):
            mid = W + ((a + b) / 2 - W) * 0.72  # bord festonné
            poly(bm, [W, a, mid], (0, -1, 0))
            poly(bm, [W, mid, b], (0, -1, 0))
        poly(bm, [S, W, tips[-1], B], (0, -1, 0))
        del chain
    out.append(finish("Inferno_VampireWings", bm, "2A1219", recenter=False))

    # Avant-bras + mains, paumes vers le ciel. Gauche haute, droite basse : le « 6-7 ».
    for name, elbow, wrist in (("Inferno_VampireArmL", ELBOW_L, WRIST_L), ("Inferno_VampireArmR", ELBOW_R, WRIST_R)):
        s = 1 if wrist.x > 0 else -1
        bm = bmesh.new()
        tube(bm, [elbow, (elbow + wrist) / 2, wrist], [3.5, 3, 2.5], sides=8)
        fwd = Vector((s * 0.12, -1, 0)).normalized()
        side = Vector((1, 0, 0))
        palm = wrist + fwd * 3.2 + Vector((0, 0, 0.4))
        ico(bm, palm, (3.4, 3.6, 1.3), sub=1, rot=(0, 0, s * 0.12))
        for k, off in enumerate((-2.4, -0.8, 0.8, 2.4)):
            ln = 1.0 - abs(off) * 0.06
            p0 = palm + fwd * 3 + side * off
            p1 = p0 + fwd * 2.6 * ln + Vector((0, 0, 0.5))
            p2 = p1 + fwd * 2.2 * ln + Vector((0, 0, 1.6))
            p3 = p2 + fwd * 1.2 + Vector((0, 0, 2.2))  # griffe
            tube(bm, [p0, p1, p2, p3], [0.75, 0.62, 0.45, 0], sides=5)
        t0 = palm - side * s * -3 + fwd * 0.5  # pouce côté intérieur
        tube(bm, [t0, t0 + Vector((-s * 1.8, -1.8, 1)), t0 + Vector((-s * 2.4, -3.4, 2.6))], [0.8, 0.6, 0], sides=5)
        out.append(finish(name, bm, skin, recenter=False))
        print("PALM", name, [round(c, 2) for c in palm + Vector((0, 0, 1.5))],
              "ELBOW", [round(c, 2) for c in elbow])
    return out


# --- Décor ---------------------------------------------------------------------------------------------------------
def skulls():
    """Tas de 5 têtes de mort (os) et leurs orbites (noir), même repère."""
    spots = [((0, 0, 0), 0.3), ((2.1, 0.4, 0), -0.4), ((-2.0, 0.5, 0), 0.6), ((1.0, 1.2, 1.9), -0.2),
             ((-0.9, 1.0, 1.9), 0.25)]
    bone, holes = bmesh.new(), bmesh.new()
    for (x, y, z), rz in spots:
        rot = (0.15 * rz, 0, rz)
        m = Euler(rot).to_matrix()
        c = Vector((x, y, z))
        ico(bone, c + m @ Vector((0, 0.1, 1.15)), (1, 1.15, 0.95), sub=2, rot=rot)
        ico(bone, c + m @ Vector((0, -0.5, 0.45)), (0.72, 0.62, 0.5), sub=1, rot=rot)
        for s in (-1, 1):
            ico(holes, c + m @ Vector((s * 0.4, -0.98, 1.05)), (0.32, 0.18, 0.34), sub=1, rot=rot)
        spike(holes, c + m @ Vector((0, -1.0, 0.62)), 0.16, c + m @ Vector((0, -1.05, 0.88)), sides=3)
    lo = min(v.co.z for v in bone.verts)
    for bm in (bone, holes):
        for v in bm.verts:
            v.co.z -= lo
    return [finish("Inferno_Skulls", bone, "DCD2BC", recenter=False),
            finish("Inferno_SkullHoles", holes, "1A0E0E", recenter=False)]


def bat():
    """Chauve-souris en vol, ailes en V. 4 studs d'envergure."""
    bm = bmesh.new()
    ico(bm, (0, 0, 0), (0.45, 0.42, 0.7), sub=1)
    ico(bm, (0, -0.2, 0.75), (0.34, 0.32, 0.32), sub=1)
    for s in (-1, 1):
        spike(bm, (s * 0.18, -0.2, 0.95), 0.12, (s * 0.3, -0.15, 1.35), sides=3)
        W = Vector((s * 1.1, 0, 0.5))
        tips = [Vector((s * 2.1, 0.1, 1.1)), Vector((s * 2.0, 0.1, 0.1)), Vector((s * 1.3, 0.05, -0.5))]
        root_top, root_bot = Vector((s * 0.3, 0, 0.4)), Vector((s * 0.3, 0, -0.4))
        pts = [root_top, W, tips[0]]
        for a, b in zip(tips, tips[1:]):
            pts += [W + ((a + b) / 2 - W) * 0.65, b]
        pts.append(root_bot)
        for k in range(1, len(pts) - 1):
            for toward in ((0, -1, 0), (0, 1, 0)):  # visible des deux côtés
                poly(bm, [pts[0], pts[k], pts[k + 1]], toward)
    return finish("Inferno_Bat", bm, "1E1418")


def zombie():
    """Zombie qui sort du sol à mi-corps, un bras tendu vers le ciel. Peau verdâtre + chemise en lambeaux."""
    skin, cloth = bmesh.new(), bmesh.new()
    loft(cloth, [(-0.5, 1.15, 0.75, 0), (1.5, 1.1, 0.7, -0.25), (2.8, 1.35, 0.75, -0.5), (3.4, 0.85, 0.6, -0.65)],
         sides=8, amp=0.15, seed=3)
    ico(skin, (0.15, -1.0, 4.3), (0.8, 0.82, 0.95), sub=1, amp=0.12, seed=2, rot=(0.35, 0.25, 0))
    tube(skin, [(0, -0.6, 3.2), (0.08, -0.85, 3.7)], [0.34, 0.32], sides=5)
    # bras levé (manche courte puis bras nu)
    tube(cloth, [(-1.25, -0.2, 3.0), (-1.6, -0.6, 3.9)], [0.48, 0.44], sides=6)
    tube(skin, [(-1.6, -0.6, 3.9), (-1.85, -1.3, 5.0), (-1.9, -2.0, 6.0)], [0.36, 0.32, 0.28], sides=5)
    for k in (-0.2, 0, 0.2):
        tube(skin, [(-1.9 + k, -2.05, 6.0), (-1.9 + k * 1.6, -2.4, 6.7)], [0.1, 0], sides=3)
    # bras appuyé au sol
    tube(cloth, [(1.25, -0.2, 2.8), (1.6, -0.5, 2.2)], [0.48, 0.44], sides=6)
    tube(skin, [(1.6, -0.5, 2.2), (1.9, -1.2, 1.0), (2.0, -1.6, 0.1)], [0.36, 0.32, 0.3], sides=5)
    ico(skin, (2.05, -1.8, 0.1), (0.4, 0.5, 0.18), sub=1)
    return [finish("Inferno_ZombieSkin", skin, "6E8B5A", recenter=False),
            finish("Inferno_ZombieCloth", cloth, "4B3F35", recenter=False)]


def spire():
    bm = bmesh.new()
    verts = ico(bm, (0, 0, 1), (1, 1, 1), sub=2, amp=0.25, freq=2.2, seed=5)
    for v in verts:
        t = max(0.0, v.co.z)  # 0..2 → pointe effilée
        k = 1 - 0.42 * t
        v.co.x *= k
        v.co.y *= k
        v.co.z = v.co.z * 3.2 if v.co.z > 0 else v.co.z * 0.6
    return finish("Inferno_Spire", bm, "2A2220")


def volcano():
    """Volcan : cône à cratère (100 studs de base) + coulées de lave (Neon dans Studio)."""
    bm, lava = bmesh.new(), bmesh.new()
    sides, rows = 18, 6

    def surf(a, h):  # h 0..1 (bas..bord du cratère)
        r = 50 * (1 - 0.72 * h) * (1 + 0.08 * noise.noise(Vector((math.cos(a) * 3, math.sin(a) * 3, h * 4))))
        return Vector((math.cos(a) * r, math.sin(a) * r, h * 38))

    rings = [[bm.verts.new(surf(2 * math.pi * k / sides, j / rows)) for k in range(sides)] for j in range(rows + 1)]
    crater = [bm.verts.new(Vector((v.co.x * 0.55, v.co.y * 0.55, 32))) for v in rings[-1]]
    rings.append(crater)
    for a, b in zip(rings, rings[1:]):
        for k in range(sides):
            bm.faces.new((a[k], a[(k + 1) % sides], b[(k + 1) % sides], b[k]))
    bm.faces.new(crater)
    for k, a0 in enumerate((0.3, 1.5, 2.6, 4.1, 5.3)):
        path, rad = [], []
        for j in range(7):
            h = 1 - j / 6 * (0.75 + 0.2 * (k % 2))
            a = a0 + 0.12 * math.sin(j * 1.7 + k)
            path.append(surf(a, h) * 1.015)
            rad.append(1.8 * (1 - j / 9))
        tube(lava, path, rad, sides=4)
    loft(lava, [(31, 13, 13, 0), (32.5, 13.5, 13.5, 0)], sides=12)
    return [finish("Inferno_Volcano", bm, "2E2420", recenter=False),
            finish("Inferno_VolcanoLava", lava, "FF5A14", recenter=False)]


RIM, DROP, FOOT, EDGE = 150, 400, 800, 1000  # bord du cratère, hauteur du volcan, pied des pentes, bout de la plaine
OFF = Vector((0, -25, 0))  # centre du cratère, décalé vers le vampire (Studio +Z) ; le pied reste centré sur l'arène
RIVERS = [28, 162, 197, 232, 270, 310, 90]  # angles des coulées dans Studio (at()) ; la dernière part du vampire


def mountain():
    """Le volcan sous l'arène. Repère : centre de l'arène, z = 0 à la surface de la lave. Le cratère (rayon ~150, décalé de OFF)
    est plein de lave : l'arène et le vampire sont dedans. Son bord est bas, pour que les gradins voient les
    pentes plonger de 450 studs jusqu'à la plaine. Les coulées (Neon) partent de l'île de l'arène et du vampire,
    traversent la lave, débordent par des encoches du bord et dévalent jusqu'en bas."""
    from mathutils.bvhtree import BVHTree

    def rim_dist(a0):  # distance, depuis le centre de l'arène, jusqu'au bord du cratère dans la direction a0
        d = Vector((math.cos(a0), math.sin(a0), 0))
        b = d.dot(OFF)
        return b + math.sqrt(b * b - OFF.length_squared + RIM * RIM)

    def rim_pt(a0):
        d = Vector((math.cos(a0), math.sin(a0), 0)) * rim_dist(a0) - OFF
        return math.atan2(d.y, d.x)

    notches = [rim_pt(math.radians(-d)) for d in RIVERS]  # Studio (x, z) = Blender (x, -y) : l'angle change de signe

    def angdist(a, b):
        return abs((a - b + math.pi) % (2 * math.pi) - math.pi)

    def rim_r(a):
        return RIM + 5 * noise.noise(Vector((math.cos(a) * 2, math.sin(a) * 2, 7)))

    def lip(a):  # hauteur de la crête : rochers déchiquetés, brèches où la lave déborde, bas derrière le vampire
        c, si = math.cos(a), math.sin(a)
        z = 1.5 + 20 * max(0.0, noise.noise(Vector((c * 3, si * 3, 3))) - 0.1)  # larges brèches basses : on voit les pentes
        z += 12 * max(0.0, noise.noise(Vector((c * 11, si * 11, 5))) - 0.15)
        moon = angdist(a, math.radians(-90))  # la lune doit continuer à sortir de derrière le bord
        if moon < math.radians(40):
            z = min(z, 2.5 + 30 * max(0.0, moon - math.radians(28)))
        lobby = angdist(a, math.radians(90))  # la salle d'attente (Studio 270°) déborde sur la crête : bord bas
        if lobby < math.radians(30):
            z = min(z, 1.5 + 30 * max(0.0, lobby - math.radians(20)))
        near = min(angdist(a, n) for n in notches)
        return 0.8 + (z - 0.8) * min(1.0, near / math.radians(6))

    def flank(a, t):  # t : 0 au bord, 1 au pied
        gully = noise.noise(Vector((math.cos(a) * 9, math.sin(a) * 9, t * 2.5)))
        return -DROP * (1 - (1 - t) ** 2) + 45 * math.sin(math.pi * t) * gully

    rock = bmesh.new()
    n = 96
    rows = [[] for _ in range(18)]
    for k in range(n):
        a = 2 * math.pi * k / n
        c, si = math.cos(a), math.sin(a)
        r0, z0 = rim_r(a), lip(a)
        prof = [(r0 - 16, -12), (r0 - 6, 0.55 * z0), (r0, z0), (r0 + 12, max(0.5, 0.4 * z0))]
        for t in (0.03, 0.07, 0.12, 0.18, 0.25, 0.33, 0.42, 0.52, 0.63, 0.75, 0.88, 1.0):
            prof.append((r0 + 12 + t * (FOOT - r0 - 12), flank(a, t)))
        prof += [(900, -DROP + 4 * noise.noise(Vector((c * 5, si * 5, 1)))), (EDGE, -DROP)]
        for j, (r, z) in enumerate(prof):  # le décalage du cratère s'efface en descendant : le pied reste centré
            shift = OFF * min(1.0, max(0.0, (FOOT - r) / (FOOT - r0 - 12)))
            rows[j].append(rock.verts.new(Vector((c * r, si * r, z)) + shift))
    for ra, rb in zip(rows, rows[1:]):
        for k in range(n):
            rock.faces.new((ra[k], ra[(k + 1) % n], rb[(k + 1) % n], rb[k]))
    rock.normal_update()
    for f in rock.faces:
        if f.normal.z < 0:
            f.normal_flip()
    rock.normal_update()
    tree = BVHTree.FromBMesh(rock)

    def ground(x, y):
        a = math.atan2(y - OFF.y, x - OFF.x)
        hit = tree.ray_cast(Vector((x, y, 100)), Vector((0, 0, -1)))[0]
        z = hit.z if hit else 0.0
        return max(z, 0.0) if math.hypot(x - OFF.x, y - OFF.y) < rim_r(a) else z

    lava = bmesh.new()

    def quad(p):
        f = lava.faces.new([lava.verts.new(v) for v in p])
        f.normal_update()
        if f.normal.z < 0:
            f.normal_flip()

    for i, deg in enumerate(RIVERS):
        a0 = math.radians(-deg)
        out, side = Vector((math.cos(a0), math.sin(a0), 0)), Vector((-math.sin(a0), math.cos(a0), 0))
        start = 155 if deg == 90 else 86.5
        rim = rim_dist(a0)
        rs, r = [], start
        while r < FOOT + 60:
            rs.append(r)
            r += 3 if abs(r - rim) < 30 else 10
        rs.append(FOOT + 60)
        edges = []
        for r in rs:
            lat = 10 * (math.sin((r - rim) * 0.025 + i * 1.7) - math.sin(i * 1.7))
            w = 6 + 4 * min(1.0, max(0.0, (r - rim + 75) / 75)) + 16 * min(1.0, max(0.0, (r - rim) / (FOOT - rim)))
            if deg == 90:
                w += 3
            c = out * r + side * lat
            lift = 0.35 if r < rim - 2 else 2.5
            edges.append([Vector((q.x, q.y, ground(q.x, q.y) + lift)) for q in (c - side * w / 2, c + side * w / 2)])
        if deg != 90:  # cascade : la lave sort de la base de l'île de l'arène (rayon 84, 5 studs au-dessus)
            c = out * 84.3 + side * 10 * (math.sin((84.3 - rim) * 0.025 + i * 1.7) - math.sin(i * 1.7))
            edges.insert(0, [Vector((q.x, q.y, 4.6)) for q in (c - side * 3, c + side * 3)])
        for (l0, r0_), (l1, r1) in zip(edges, edges[1:]):
            quad([l0, r0_, r1, l1])
        end = (edges[-1][0] + edges[-1][1]) / 2
        ring = [end + Vector((math.cos(2 * math.pi * k / 10) * 45, math.sin(2 * math.pi * k / 10) * 45, 0))
                for k in range(10)]
        f = lava.faces.new([lava.verts.new(Vector((q.x, q.y, ground(q.x, q.y) + 1.5))) for q in ring])
        f.normal_update()
        if f.normal.z < 0:
            f.normal_flip()
    return [finish("Inferno_Mountain", rock, "2A2020", recenter=False),
            finish("Inferno_MountainLava", lava, "FF6A1A", recenter=False)]


def preview_mountain(path):
    """Vues du volcan pour vérifier : de loin, et depuis un gradin (l'arène est figurée par des cylindres)."""
    scene = bpy.context.scene
    for o in list(scene.objects):
        o.hide_render = not o.name.startswith("Inferno_Mountain")

    def stand(name, r, z0, z1, color):
        bpy.ops.mesh.primitive_cylinder_add(vertices=48, radius=r, depth=z1 - z0, location=(0, 0, (z0 + z1) / 2))
        o = bpy.context.object
        o.name = name
        m = bpy.data.materials.new(name)
        m.diffuse_color = srgb(color)
        o.data.materials.append(m)

    stand("lake", RIM + 5, -1, 0, "B8401A")
    bpy.context.object.location.y = OFF.y
    stand("island", 84, -35, 4.95, "2A2424")
    cam = bpy.data.objects.new("camm", bpy.data.cameras.new("camm"))
    scene.collection.objects.link(cam)
    scene.camera = cam
    scene.render.engine = "BLENDER_WORKBENCH"
    scene.display.shading.color_type = "MATERIAL"
    scene.display.shading.light = "STUDIO"
    scene.display.shading.show_backface_culling = True
    scene.render.resolution_x, scene.render.resolution_y = 1400, 800
    for suffix, loc, target, lens in (("_loin", (1100, -1100, 500), (0, 0, -150), 35),
                                      ("_gradin", (70, 0, 27), (-300, -60, -10), 20)):
        cam.location = loc
        cam.rotation_euler = (Vector(target) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
        cam.data.lens = lens
        cam.data.clip_end = 5000
        scene.render.filepath = path.replace(".png", suffix + ".png")
        bpy.ops.render.render(write_still=True)


def floor_cracks():
    """Fissures de lave dans le sol de l'arène (rayon 60) : bandes plates, discrètes pour que les balles ressortent."""
    import random

    rnd = random.Random(11)
    bm = bmesh.new()

    def strip(a: Vector, b: Vector, w: float):
        d = (b - a).normalized()
        n = Vector((-d.y, d.x, 0)) * w / 2
        poly(bm, [a - n, a + n, b + n, b - n], (0, 0, 1))
        lo = Vector((0, 0, -0.1))  # dessous : épaisseur de 0,1 (Studio refuse une taille nulle)
        poly(bm, [a - n + lo, a + n + lo, b + n + lo, b - n + lo], (0, 0, -1))

    for _ in range(9):
        ang, r = rnd.uniform(0, 2 * math.pi), rnd.uniform(14, 52)
        p = Vector((math.cos(ang) * r, math.sin(ang) * r, 0))
        heading = rnd.uniform(0, 2 * math.pi)
        w = 0.55
        for _ in range(rnd.randint(5, 9)):
            heading += rnd.uniform(-0.7, 0.7)
            q = p + Vector((math.cos(heading), math.sin(heading), 0)) * rnd.uniform(3, 5)
            if q.length > 57:
                break
            strip(p, q, w)
            if rnd.random() < 0.3:  # petite branche
                hb = heading + rnd.choice((-1, 1)) * rnd.uniform(0.6, 1.1)
                strip(q, q + Vector((math.cos(hb), math.sin(hb), 0)) * 2.5, w * 0.6)
            p, w = q, max(0.25, w * 0.9)
    # sol à z = 0 : on garde l'origine au centre de l'arène (pas de recentrage)
    return finish("Inferno_FloorCracks", bm, "C8400F", recenter=False)


def preview(objs, path):
    scene = bpy.context.scene
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    cam.location = (35, -150, 45)
    cam.rotation_euler = (math.radians(88), 0, math.radians(13))
    cam.data.lens = 40
    scene.collection.objects.link(cam)
    scene.camera = cam
    for o in objs:
        if not o.name.startswith("Inferno_Vampire"):
            o.hide_render = True
    sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN"))
    sun.rotation_euler = (math.radians(40), 0, math.radians(-30))
    scene.collection.objects.link(sun)
    scene.render.engine = "BLENDER_WORKBENCH"
    scene.display.shading.color_type = "MATERIAL"
    scene.display.shading.light = "STUDIO"
    scene.display.shading.show_shadows = True
    scene.display.shading.show_backface_culling = True  # comme Roblox
    scene.render.resolution_x, scene.render.resolution_y = 1000, 1000
    scene.render.filepath = path
    bpy.ops.render.render(write_still=True)
    # face + profil
    cam.location = (0, -60, 52)
    cam.rotation_euler = (math.radians(90), 0, 0)
    cam.data.lens = 50
    scene.render.filepath = path.replace(".png", "_tete.png")
    bpy.ops.render.render(write_still=True)
    cam.location = (-150, -30, 40)
    cam.rotation_euler = (math.radians(88), 0, math.radians(-78))
    cam.data.lens = 35
    scene.render.filepath = path.replace(".png", "_profil.png")
    bpy.ops.render.render(write_still=True)
    # décor, alignés
    for o in objs:
        o.hide_render = o.name.startswith("Inferno_Vampire") or o.name in ("Inferno_Volcano", "Inferno_VolcanoLava",
                                                                             "Inferno_FloorCracks",
                                                                             "Inferno_Mountain",
                                                                             "Inferno_MountainLava")
    x = 0.0
    for o in objs:
        if not o.hide_render and o.name not in ("Inferno_SkullHoles", "Inferno_ZombieCloth"):
            o.location = (x, 0, 0)
            twin = {"Inferno_Skulls": "Inferno_SkullHoles", "Inferno_ZombieSkin": "Inferno_ZombieCloth"}.get(o.name)
            if twin:
                bpy.data.objects[twin].location = (x, 0, 0)
            x += o.dimensions.x + 2
    cam.data.type = "ORTHO"
    cam.data.ortho_scale = x + 4
    cam.location = (x / 2 - 2, -60, 6)
    cam.rotation_euler = (math.radians(88), 0, 0)
    scene.render.resolution_x, scene.render.resolution_y = 1400, 500
    scene.render.filepath = path.replace(".png", "_decor.png")
    bpy.ops.render.render(write_still=True)


def main():
    for o in list(bpy.data.objects):
        bpy.data.objects.remove(o)
    objs = vampire() + skulls() + [bat()] + zombie() + [spire()] + volcano() + [floor_cracks()] + mountain()
    for o in objs:
        o.select_set(True)
    bpy.ops.export_scene.fbx(filepath=os.path.join(HERE, "inferno.fbx"), object_types={"MESH"}, use_selection=True,
                             use_mesh_modifiers=False, bake_space_transform=True, path_mode="STRIP")
    if "--preview" in sys.argv:
        preview(objs, sys.argv[sys.argv.index("--preview") + 1])
    if "--mountain" in sys.argv:
        preview_mountain(sys.argv[sys.argv.index("--mountain") + 1])


main()
