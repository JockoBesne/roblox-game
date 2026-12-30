# Arène Inferno, le volcan vu d'en bas (début de la cinématique d'arrivée) et sa couronne : montagne déchiquetée et ses
# coulées (inferno.py), crâne de démon colossal qui vomit la lave, griffes d'obsidienne autour du cratère, chaînes, pics.
# Relancer : blender -b -P blender/inferno_volcan.py   → blender/inferno_volcan.fbx
# Ensuite dans Studio : File › Import 3D du fbx, puis blender/inferno_volcan.luau (il recopie les lignes PIECE).
# Tout est dans le repère du volcan : centre de l'arène, z = 0 à la surface de la lave. Studio (x, z) = Blender (x, -y).
import math
import os
import random
import sys

import bmesh
import bpy
import numpy as np
import openvdb
from mathutils import Matrix, Vector, noise
from mathutils.bvhtree import BVHTree

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import inferno  # noqa: E402

SKULL_DEG, SKULL_R = 270, 232  # sur la coulée d'en face du vampire : la caméra monte par là
CLAWS = [36, 14, -8, -29, -60, -76, -104, -120, -151, 188, 166, 144]  # angles Studio ; la caméra passe entre -76 et -104


def pol(deg, r, z=0.0):
    a = math.radians(-deg)
    return Vector((math.cos(a) * r, math.sin(a) * r, z))


def sculpt(f, lo, hi, voxel, tris):
    """Surface de la fonction distance f(x, y, z) (négative dedans), ramenée à `tris` triangles."""
    n = [int((b - a) / voxel) + 1 for a, b in zip(lo, hi)]
    x, y, z = np.meshgrid(*[a + np.arange(k) * voxel for a, k in zip(lo, n)], indexing="ij")
    grid = openvdb.FloatGrid(1e3)
    grid.copyFromArray(f(x, y, z).astype(np.float32))
    pts, tri, quad = grid.convertToPolygons(0.0, 0.0)
    me = bpy.data.meshes.new("t")
    me.from_pydata((pts * voxel + np.array(lo)).tolist(), [], [t[::-1] for t in tri.tolist()] + [q[::-1] for q in quad.tolist()])
    ob = bpy.data.objects.new("t", me)
    bpy.context.scene.collection.objects.link(ob)
    m = ob.modifiers.new("d", "DECIMATE")
    m.ratio = min(1.0, tris / (len(tri) + 2 * len(quad)))
    ev = ob.evaluated_get(bpy.context.evaluated_depsgraph_get())
    bm = bmesh.new()
    bm.from_mesh(ev.to_mesh())
    bpy.data.objects.remove(ob)
    bm.normal_update()
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    if bm.calc_volume(signed=True) < 0:
        bmesh.ops.reverse_faces(bm, faces=bm.faces)
    return bm


def ell(p, c, r):
    q = [(a - b) / k for a, b, k in zip(p, c, r)]
    d = np.sqrt(q[0] ** 2 + q[1] ** 2 + q[2] ** 2)
    return (d - 1) * min(r)


def cap(p, a, b, ra, rb):
    ab = [j - i for i, j in zip(a, b)]
    t = np.clip(sum((q - i) * d for q, i, d in zip(p, a, ab)) / sum(d * d for d in ab), 0, 1)
    return np.sqrt(sum((q - i - d * t) ** 2 for q, i, d in zip(p, a, ab))) - (ra + (rb - ra) * t)


def join(a, b, k):  # réunion fondue
    h = np.clip(0.5 + 0.5 * (b - a) / k, 0, 1)
    return b + (a - b) * h - k * h * (1 - h)


def cut(a, b, k):  # a moins b, bord fondu
    return -join(-a, b, k)


def bone(x, y, z):
    s = np.abs(x)
    p = (s, y, z)
    d = ell(p, (0, 20, 64), (36, 46, 31))
    d = cut(d, 0.8 * (y + 21) - 0.6 * (z - 78), 6)  # front fuyant
    d = join(d, cap(p, (0, -24, 54), (31, -13, 71), 7.5, 5), 4)  # arcades en V : regard furieux
    d = join(d, cap(p, (31, -13, 71), (36, 8, 76), 5, 3), 4)
    d = join(d, cap(p, (12, -25, 35), (32, -9, 41), 7, 5), 4)  # pommettes saillantes
    d = join(d, cap(p, (32, -9, 41), (35, 18, 48), 5, 5), 4)
    d = join(d, ell(p, (0, -15, 30), (21, 20, 16)), 5)  # museau
    d = join(d, cap(p, (0, -26, 58), (0, -31, 40), 5, 3), 5)  # arête du nez
    d = join(d, cap(p, (0, -14, 84), (0, 40, 97), 4, 3), 4)  # crête du crâne
    e = (s - 17.5, y + 32 + (s - 17) * 0.35, z - 47 - (s - 17.5) * 0.42)
    d = cut(d, np.maximum(ell(e, (0, 0, 0), (12.5, 27, 10.5)), 0.3 * e[0] + e[2] - 6.5), 1.5)  # orbites, coupées net par l'arcade
    d = cut(d, np.maximum(ell((s, y, z), (4.8, -38, 33), (5, 16, 9.5)), 1.4 - s), 1)  # deux trous de nez
    d = cut(d, ell(p, (0, -10, 5), (22, 38, 14)), 2)  # gueule grande ouverte
    d = cut(d, ell(p, (26, -28, 25), (8, 12, 8)), 3)  # joues creuses
    d = cut(d, ell(p, (45, -8, 58), (11, 17, 11)), 3)  # tempes creuses
    for k in (6.5, 12.7, 19):  # racines des dents
        d = cut(d, cap(p, (k, -40 + 0.028 * k * k, 32), (k, -38 + 0.028 * k * k, 12), 1.5, 1.8), 1.2)
    jaw = join(cap(p, (31, 24, 52), (32, 2, 0), 9, 8), cap(p, (32, 2, 0), (13, -34, -13), 8, 7), 2)
    jaw = join(jaw, cap(p, (13, -34, -13), (0, -39, -15), 7, 8.5), 3)
    jaw = join(jaw, cap(p, (33, 4, -2), (36, 12, -12), 5, 1.5), 4)  # angle de la mâchoire en pointe
    jaw = join(jaw, cap(p, (6, -42, -18), (4, -45, -25), 5, 2), 3)  # menton fourchu
    d = np.minimum(d, jaw)
    w = np.sin(x * 0.21 + 2 * np.sin(z * 0.13)) * np.sin(z * 0.23 + y * 0.17) * np.sin(y * 0.19 + 1.3)
    crack = np.abs(np.sin(x * 0.055 + 1.7 * np.sin(z * 0.08 + 1) + 0.9 * np.sin(y * 0.09 + z * 0.05)))
    return d + 0.8 * w + 2.4 * np.clip(1 - crack * 11, 0, 1)


def horn(bm, path, r0, sides=8, power=0.8, grooves=0.0, blade=1.0, wob=0.0, seed=0.0):
    """Corne le long de path (points), effilée jusqu'à la pointe ; grooves : anneaux en relief ; blade : aplatie."""
    prev, n = None, len(path) - 1
    ref = Vector((1, 0, 0))
    for i, c in enumerate(path[:-1]):
        d = (path[i + 1] - path[max(i - 1, 0)]).normalized()
        u = (ref - d * ref.dot(d)).normalized()
        v = d.cross(u)
        r = r0 * (1 - i / n) ** power * (1 + (grooves if i % 2 else 0))
        ring = []
        for k in range(sides):
            a = 2 * math.pi * k / sides
            q = c + u * math.cos(a) * r * blade + v * math.sin(a) * r
            j = 1 + wob * noise.noise(q * 0.07 + Vector((seed, 0, 0)))
            ring.append(bm.verts.new(c + (q - c) * j))
        if prev:
            for k in range(sides):
                bm.faces.new((prev[k], prev[(k + 1) % sides], ring[(k + 1) % sides], ring[k]))
        else:
            bm.faces.new(ring[::-1])
        prev = ring
    tip = bm.verts.new(path[-1])
    for k in range(sides):
        bm.faces.new((prev[k], prev[(k + 1) % sides], tip))


def curve(pts, n):  # Catmull-Rom
    p = [Vector(q) for q in pts]
    p = [p[0] * 2 - p[1]] + p + [p[-1] * 2 - p[-2]]
    out = []
    for i in range(n + 1):
        t = i / n * (len(p) - 3)
        k = min(int(t), len(p) - 4)
        t -= k
        a, b, c, d = p[k : k + 4]
        out.append(((b * 2) + (c - a) * t + (a * 2 - b * 5 + c * 4 - d) * t * t + (b * 3 - a - c * 3 + d) * t**3) / 2)
    return out


def skull():
    deg = inferno.RIVERS.index(SKULL_DEG)
    out, side = inferno.river_axes(SKULL_DEG)
    rim = inferno.rim_dist(math.radians(-SKULL_DEG))
    foot = out * (SKULL_R + 22) + side * inferno.river_lat(deg, SKULL_R + 22 - rim)
    # visage (-Y) vers l'extérieur, un peu penché vers le bas : il regarde la caméra qui monte
    at = out * SKULL_R + side * inferno.river_lat(deg, SKULL_R - rim)
    frame = (Matrix.Translation((at.x, at.y, inferno.GROUND(foot.x, foot.y) + 34))
             @ Matrix.Rotation(math.atan2(out.y, out.x) + math.pi / 2, 4, "Z") @ Matrix.Rotation(math.radians(9), 4, "X")
             @ Matrix.Scale(1.15, 4))
    head = sculpt(bone, (-60, -56, -30), (60, 72, 112), 1.15, 8000)

    teeth = bmesh.new()
    for s in (-1, 1):
        for x, up, long, r in ((4, 1, 9, 2.6), (9.5, 1, 11, 2.8), (16, 1, 25, 4.2), (21.5, 1, 10, 2.8), (24, 1, 8, 2.6),
                               (3.5, 0, 9, 2.6), (9, 0, 11, 2.8), (15, 0, 21, 3.9), (21, 0, 10, 2.8), (25.5, 0, 9, 2.8)):
            y = -31 + 0.028 * x * x if up else -39 + 0.045 * x * x
            z = 21 if up else -11 + 0.02 * x * x
            d = -1 if up else 1
            horn(teeth, curve([(s * x, y, z), (s * x, y - 2.5, z + d * long * 0.55), (s * x * 0.96, y, z + d * long)], 4), r, 6, 0.7)
    horns = bmesh.new()
    horn(horns, curve([(26, 14, 80), (56, 4, 94), (74, -20, 92), (76, -44, 104), (66, -56, 126)], 18), 14, 9, 0.75, 0.13)
    broken = curve([(-26, 14, 80), (-56, 4, 94), (-74, -20, 92), (-76, -44, 104), (-66, -56, 126)], 18)[:10]
    horn(horns, broken + [broken[-1] + Vector((-3, -5, 2))], 14, 9, 0.3, 0.13)  # corne brisée

    lava, eyes = bmesh.new(), bmesh.new()
    for s in (-1, 1):
        inferno.ico(eyes, (s * 17, -14, 46.5), (6.5, 3, 3.6), sub=2, rot=(0, -s * math.radians(24), 0))
    # le vomi de lave : du fond de la gorge, par-dessus la mâchoire, jusqu'à la coulée
    rows = [(20, 4, 14, 2), (-10, 1, 15, 2), (-32, -1, 14, 3), (-46, -5, 13, 5), (-53, -16, 13, 6), (-57, -30, 14, 6), (-65, -45, 16, 4), (-80, -62, 17, 3)]
    last = None
    for y, z, w, bulge in rows:
        now = []
        for k in range(9):
            u = k / 4 - 1
            now.append(Vector((u * w, y - bulge * (1 - u * u) - 1.6 * math.cos(k * 2.6), z + 1.2 * (1 - u * u))))
        if last:
            for k in range(8):
                lava.faces.new([lava.verts.new(v) for v in (last[k], now[k], now[k + 1], last[k + 1])])
        last = now
    bmesh.ops.remove_doubles(lava, verts=lava.verts, dist=0.01)
    inferno.ico(lava, (0, 6, 8), (19, 10, 11), sub=2)  # gorge en feu
    out_ = []
    for name, bm, color, smooth in (("Crane", head, "7A675A", True), ("CraneDents", teeth, "D8C6A4", False),
                                    ("CraneCornes", horns, "2A2024", False), ("CraneLave", lava, "FF6A1A", True),
                                    ("CraneYeux", eyes, "FFB02E", True)):
        bm.transform(frame)
        out_.append(inferno.finish("Inferno_" + name, bm, color, recenter=False, smooth=smooth))
    print("ANCRES", "gueule", [round(c, 1) for c in frame @ Vector((0, -50, -5))], "front", [round(c, 1) for c in frame @ Vector((0, 0, 98))])
    return out_


def claws():
    """Couronne de griffes plantées juste hors du cratère, pointe vers l'arène ; veines de lave côté arène ; chaînes."""
    rock, hot, chain = bmesh.new(), bmesh.new(), bmesh.new()
    rnd = random.Random(4)
    hooks = []
    for i, deg in enumerate(CLAWS):
        gate = deg in (-76, -104)
        h = 128 if gate else rnd.uniform(92, 122)
        r = inferno.rim_dist(math.radians(-deg)) + 13
        base, inn = pol(deg, r), pol(deg, -1)
        side = Vector((-inn.y, inn.x, 0)) * rnd.uniform(-0.08, 0.08)
        base.z = min(0.0, inferno.GROUND(base.x, base.y))

        def at(up, toward):
            return base + (inn * toward + side * up) * h + Vector((0, 0, up * h))

        path = curve([at(-0.22, 0.02), at(0.12, -0.07), at(0.42, -0.09), at(0.72, 0.03), at(1.0, 0.32)], 14)
        horn(rock, path, h * 0.125, 7, 0.72, 0.05, 0.8, 0.35, i * 3.1)
        for k in range(5):  # rochers brisés à son pied
            a = rnd.uniform(0, 6.28)
            q = base + Vector((math.cos(a), math.sin(a), 0)) * h * 0.13
            q.z = inferno.GROUND(q.x, q.y) - 5
            t = q + Vector((math.cos(a) * 7, math.sin(a) * 7, rnd.uniform(18, 34)))
            horn(rock, [q, q.lerp(t, 0.5) + Vector((0, 0, 3)), t], rnd.uniform(5, 8), 5, 0.6, wob=0.3, seed=k + i)
        tree = BVHTree.FromBMesh(rock)
        for s in (-1, 1):  # fissures de lave, face à l'arène
            last = None
            for k in range(11):
                p = curve(path[2:11 if s > 0 else 8], 10)[k]
                p = p + Vector((-inn.y, inn.x, 0)) * (s * 2.2 + (2.4 if k % 2 else -2.4)) * h / 100
                hit = tree.ray_cast(p + inn * 60, -inn)[0]
                if not hit:
                    last = None
                    continue
                w = 1.5 * math.sin(math.pi * (k + 0.7) / 11.4) * h / 100
                e = Vector((-inn.y, inn.x, 0)) * w
                now = [hit + inn * 0.7 - e, hit + inn * 0.7 + e]
                if last:
                    f = hot.faces.new([hot.verts.new(v) for v in (last[0], last[1], now[1], now[0])])
                    f.normal_update()
                    if f.normal.dot(inn) < 0:
                        f.normal_flip()
                last = now
        hooks.append((path[10], path[9]))

    def link(c, d, flip, size):
        u = d.cross(Vector((0, 0, 1))).normalized()
        w = d.cross(u) if flip else u
        n = d.cross(w)
        rings = []
        for k in range(8):
            a = 2 * math.pi * k / 8
            e = d * math.cos(a) * size * 0.72 + w * math.sin(a) * size * 0.42
            m = e.normalized()
            rings.append([chain.verts.new(c + e + (m * math.cos(b) + n * math.sin(b)) * size * 0.13)
                          for b in (0.785, 2.356, 3.927, 5.498)])
        for k in range(8):
            for j in range(4):
                chain.faces.new((rings[k][j], rings[(k + 1) % 8][j], rings[(k + 1) % 8][(j + 1) % 4], rings[k][(j + 1) % 4]))

    for i in range(len(CLAWS) - 1):
        if CLAWS[i] == -76:
            continue  # la porte : la caméra passe là
        a, b = (hooks[i][0], hooks[i + 1][1]) if i % 2 else (hooks[i][1], hooks[i + 1][0])
        span = (b - a).length
        pts = [a.lerp(b, t / 60) - Vector((0, 0, 0.17 * span * 4 * (t / 60) * (1 - t / 60))) for t in range(61)]
        length = sum((q - p).length for p, q in zip(pts, pts[1:]))
        n = max(6, round(length / 8.6))
        done, j = 0.0, 0
        for p, q in zip(pts, pts[1:]):
            step = (q - p).length
            while j < n and done + step >= (j + 0.5) * length / n:
                link(p.lerp(q, ((j + 0.5) * length / n - done) / step), (q - p).normalized(), j % 2, length / n * 0.86)
                j += 1
            done += step
    bmesh.ops.recalc_face_normals(chain, faces=chain.faces)
    bmesh.ops.recalc_face_normals(rock, faces=rock.faces)
    return [inferno.finish("Inferno_Griffes", rock, "1C151B", recenter=False),
            inferno.finish("Inferno_GriffesLave", hot, "FF5A14", recenter=False),
            inferno.finish("Inferno_Chaines", chain, "3A2E2C", recenter=False)]


def spikes():
    """Bouquets de pics de basalte sur les flancs, plus serrés de part et d'autre du chemin de la caméra."""
    bm = bmesh.new()
    rnd = random.Random(9)
    spots = [(SKULL_DEG + s * d, r, k) for s in (-1, 1) for d, r, k in
             ((9, 372, 2.0), (15, 325, 2.3), (20, 280, 2.2), (24, 236, 2.0), (13, 410, 1.5), (30, 330, 2.6), (27, 196, 1.6))]
    for deg in range(-60, 230, 15):
        spots.append((deg + rnd.uniform(-5, 5), rnd.uniform(185, 400), rnd.uniform(1.4, 2.6)))
    for deg, r, size in spots:
        if min(abs((deg - d + 180) % 360 - 180) * r / 57.3 for d in inferno.RIVERS) < 30:
            continue
        c = pol(deg, r)
        out = pol(deg, 1)
        for k in range(rnd.randint(4, 6)):
            a = rnd.uniform(0, 6.28)
            d = Vector((math.cos(a), math.sin(a), 0))
            q = c + d * rnd.uniform(3, 9) * size
            q.z = inferno.GROUND(q.x, q.y) - 6
            h = rnd.uniform(14, 34) * size * (1.3 if k == 0 else 1)
            t = q + (d * 0.22 + out * 0.25) * h + Vector((0, 0, h))
            horn(bm, [q, q.lerp(t, 0.4) + d * -1, q.lerp(t, 0.75), t], h * 0.16, 5, 0.65, 0, 1, 0.4, k * 2.3 + deg)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return [inferno.finish("Inferno_Pics", bm, "241B1D", recenter=False)]


def main():
    for o in list(bpy.data.objects):
        bpy.data.objects.remove(o)
    objs = inferno.mountain() + skull() + claws() + spikes()
    for o in objs:
        assert sum(len(p.vertices) - 2 for p in o.data.polygons) < 20000, o.name  # limite d'import de Roblox
        o.select_set(True)
    bpy.ops.export_scene.fbx(filepath=os.path.join(HERE, "inferno_volcan.fbx"), object_types={"MESH"}, use_selection=True,
                             use_mesh_modifiers=False, bake_space_transform=True, path_mode="STRIP")
    if "--blend" in sys.argv:
        bpy.ops.wm.save_as_mainfile(filepath=sys.argv[sys.argv.index("--blend") + 1])


main()
