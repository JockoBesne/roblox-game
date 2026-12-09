# Arène Inferno : le seigneur vampire de lave (pose « 6-7 ») et le décor (têtes de mort, chauves-souris, zombies,
# pics de basalte, volcan, fissures du sol). Génère blender/inferno.fbx : maillages nommés Inferno_<Objet>.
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
HEAD_C = Vector((0, -1.5, 53))
HEAD_R = Vector((5.6, 6.2, 8))


def head_shape(d: Vector, grow: float = 1.0) -> Vector:
    x, y, z = d.x * HEAD_R.x, d.y * HEAD_R.y, d.z * HEAD_R.z
    if d.z < 0:  # mâchoire étroite, menton en pointe
        x *= 1 + 0.48 * d.z
        y *= 1 + 0.22 * d.z
        if d.z < -0.75:
            z *= 1.12
    if -0.55 < d.z < 0.05 and abs(d.x) > 0.55 and d.y < 0:  # joues creuses
        x *= 0.88
    if 0.18 < d.z < 0.42 and d.y < -0.55:  # arcades sourcilières
        y *= 1.1
    if d.y > 0:  # crâne plus long derrière
        y *= 1.12
    return Vector((x, y, z)) * grow


def vampire():
    out = []
    skin, dark, bone = "6E6670", "120A0E", "E8DFC8"

    # Buste, cou, épaules, bras (jusqu'au coude). Peau d'obsidienne : la matière CrackedLava vient de Studio.
    bm = bmesh.new()
    loft(bm, [(-3, 11, 7, 0.5), (8, 11.5, 7, 0), (18, 13.5, 8, -0.5), (27, 16, 8.5, -0.5), (33, 16.5, 8, 0),
              (37, 12, 6.5, 0.5), (40, 5, 4.6, 0), (45, 3.9, 3.9, -0.8), (50, 3, 3, -1.2)], sides=12, amp=0.6, seed=1)
    for s in (-1, 1):
        ico(bm, (s * 16, 0.5, 34.5), (5.6, 5.6, 5), sub=2, amp=0.08, seed=s)
        tube(bm, [(s * 17, 0, 33), (s * 20, -2.5, 29.5), (s * 22, -5, 26)], [4.4, 3.9, 3.5], sides=8)
        ico(bm, ELBOW_R * Vector((s, 1, 1)), (3.7, 3.7, 3.7), sub=1)
        # côtes et muscles secs, en relief sous la peau
        for k, z in enumerate((14, 18, 22)):
            tube(bm, [(s * 3, -7.6 + k * 0.1, z), (s * 8, -6.9, z - 1.2), (s * 11.5, -4.5, z - 2.5)],
                 [0.7, 0.8, 0.5], sides=4)
    out.append(finish("Inferno_VampireBody", bm, skin, recenter=False))

    # Tête : visage allongé, oreilles pointues, nez busqué.
    bm = bmesh.new()
    ico(bm, HEAD_C, None, sub=3, shape=head_shape)
    tube(bm, [HEAD_C + Vector((0, -5.8, 2.2)), HEAD_C + Vector((0, -7.9, -1.6)), HEAD_C + Vector((0, -6.6, -2.6))],
         [0.9, 0.7, 0.3], sides=4)
    for s in (-1, 1):
        tube(bm, [HEAD_C + Vector((s * 4.6, 0.5, 0)), HEAD_C + Vector((s * 7, 1.5, 2.2)),
                  HEAD_C + Vector((s * 9.8, 3.2, 5.6))], [1.7, 1.1, 0], sides=4)
    out.append(finish("Inferno_VampireHead", bm, skin, recenter=False))

    # Noir : cheveux plaqués en pointe sur le front, sourcils froncés, bouche en sourire narquois.
    bm = bmesh.new()
    hv = ico(bm, HEAD_C, None, sub=3, shape=lambda d: head_shape(d, 1.06))
    drop = []
    for v in hv:
        d = (v.co - HEAD_C)
        d = Vector((d.x / HEAD_R.x, d.y / HEAD_R.y, d.z / HEAD_R.z)).normalized()
        line = 0.28 + 0.4 * min(1, abs(d.x) / 0.45)  # pointe au milieu du front
        if not (d.z > line or (d.y > 0.05 and d.z > -0.3)):
            drop.append(v)
    bmesh.ops.delete(bm, geom=drop, context="VERTS")
    for s in (-1, 1):
        tube(bm, [HEAD_C + Vector((s * 0.8, -6.6, 1.4)), HEAD_C + Vector((s * 2.6, -6.5, 2.1)),
                  HEAD_C + Vector((s * 4.4, -5.6, 3.1))], [0.45, 0.55, 0.3], sides=4)
    tube(bm, [HEAD_C + Vector((-2.6, -4.9, -4.1)), HEAD_C + Vector((0, -5.4, -4.9)),
              HEAD_C + Vector((2.8, -4.7, -3.6))], [0.4, 0.45, 0.35], sides=4)
    # gilet sombre ouvert en V sur le torse (on voit la peau de lave au milieu)
    vest = bmesh.new()
    loft(vest, [(-3, 11.6, 7.6, 0.5), (8, 12.1, 7.6, 0), (18, 14.1, 8.6, -0.5), (27, 16.6, 9.1, -0.5),
                (33, 17.1, 8.6, 0), (37, 12.6, 7.1, 0.5)], sides=24, amp=0.6, seed=1)
    cut = [f for f in vest.faces if (c := f.calc_center_median()).y < -3 and abs(c.x) < 1.5 + max(0, c.z - 8) * 0.32]
    cut += [f for f in vest.faces if f.calc_center_median().z > 36.5 or f.calc_center_median().z < -2.5]
    bmesh.ops.delete(vest, geom=list(set(cut)), context="FACES")
    vm = bpy.data.meshes.new("tmp")
    vest.to_mesh(vm)
    vest.free()
    bm.from_mesh(vm)
    bpy.data.meshes.remove(vm)
    out.append(finish("Inferno_VampireDark", bm, dark, recenter=False))

    # Yeux (Neon dans Studio) : en amande, coin extérieur relevé.
    bm = bmesh.new()
    for s in (-1, 1):
        ico(bm, HEAD_C + Vector((s * 2.5, -5.9, 0.9)), (1.25, 0.45, 0.5), sub=1, rot=(0, -s * 0.38, 0))
    out.append(finish("Inferno_VampireEyes", bm, "FF2020", recenter=False))

    # Crocs.
    bm = bmesh.new()
    for s in (-1, 1):
        spike(bm, HEAD_C + Vector((s * 1.2, -5.2, -4.6)), 0.55, HEAD_C + Vector((s * 1.05, -5.5, -7.4)))
    out.append(finish("Inferno_VampireFangs", bm, bone, recenter=False))

    # Cornes : partent des tempes, filent en arrière puis remontent.
    bm = bmesh.new()
    for s in (-1, 1):
        tube(bm, [HEAD_C + Vector((s * 3.6, -1.5, 5.8)), HEAD_C + Vector((s * 6.8, 1, 8.6)),
                  HEAD_C + Vector((s * 9.2, 4.8, 10.4)), HEAD_C + Vector((s * 10.4, 8.6, 13.6)),
                  HEAD_C + Vector((s * 10, 10.2, 18.5))], [1.9, 1.6, 1.2, 0.7, 0], sides=6)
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
                                                                             "Inferno_FloorCracks")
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
    objs = vampire() + skulls() + [bat()] + zombie() + [spire()] + volcano() + [floor_cracks()]
    for o in objs:
        o.select_set(True)
    bpy.ops.export_scene.fbx(filepath=os.path.join(HERE, "inferno.fbx"), object_types={"MESH"}, use_selection=True,
                             use_mesh_modifiers=False, bake_space_transform=True, path_mode="STRIP")
    if "--preview" in sys.argv:
        preview(objs, sys.argv[sys.argv.index("--preview") + 1])


main()
