# Les quatre coffres de la boutique, un par rareté : dessin 3D et rendus. Assembler ensuite avec images.py.
#   blender -b -P art/coffres/coffres.py -- <dossier de travail> [--only Common,Epic] [--vues affiche,planche] [--essai]
# affiche : le coffre de trois quarts, entrouvert, pour la carte de la boutique.
# planche : quatre poses (fermé, entrouvert, à moitié, ouvert) pour l'animation d'ouverture, chacune rendue deux fois :
#   le coffre seul, puis la lumière seule qui sort du coffre (le jeu la teinte à la couleur de l'objet gagné).
# 1 unité = 1 stud, avant vers -Y. Chaque coffre a une caisse (body) et un couvercle (lid) qui tourne sur sa charnière.
import math
import os
import random
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector as V

argv = sys.argv[sys.argv.index("--") + 1 :]
SORTIE = os.path.abspath(argv[0])
option = lambda n, d: argv[argv.index(n) + 1].split(",") if n in argv else d  # noqa: E731
ESSAI = "--essai" in argv
os.makedirs(SORTIE, exist_ok=True)

bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
GROUP = None  # vide auquel se rattachent les pièces en cours de dessin


# ---------------------------------------------------------------- matières
def rgb(h, k=1.0):
    c = [int(h[i : i + 2], 16) / 255 for i in (0, 2, 4)]
    return (*[k * (v / 12.92 if v <= 0.04045 else ((v + 0.055) / 1.055) ** 2.4) for v in c], 1)


def material(name, color, edge=None, metal=0.0, rough=0.4, coat=0.0, glow=0.0, grain=0.0, wood=None, wear=0.02):
    """Matière avec arêtes éclaircies (edge), veines de bois (wood = couleur sombre) ou grain."""
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    n, l = m.node_tree.nodes, m.node_tree.links
    b = n["Principled BSDF"]
    b.inputs["Metallic"].default_value, b.inputs["Roughness"].default_value = metal, rough
    b.inputs["Coat Weight"].default_value, b.inputs["Coat Roughness"].default_value = coat, 0.08
    base = n.new("ShaderNodeRGB")
    base.outputs[0].default_value = rgb(color)
    out = base.outputs[0]

    def mix(a, b_, fac):
        x = n.new("ShaderNodeMix")
        x.data_type = "RGBA"
        l.new(a, x.inputs[6])
        if isinstance(b_, tuple):
            x.inputs[7].default_value = b_
        else:
            l.new(b_, x.inputs[7])
        l.new(fac, x.inputs[0])
        return x.outputs[2]

    def ramp(src, lo, hi):
        r = n.new("ShaderNodeMapRange")
        r.inputs[1].default_value, r.inputs[2].default_value = lo, hi
        l.new(src, r.inputs[0])
        return r.outputs[0]

    if wood or grain:
        co, info, add = n.new("ShaderNodeTexCoord"), n.new("ShaderNodeObjectInfo"), n.new("ShaderNodeVectorMath")
        scl = n.new("ShaderNodeVectorMath")
        scl.operation = "SCALE"
        scl.inputs[0].default_value, add.operation = (31, 17, 23), "ADD"
        l.new(info.outputs["Random"], scl.inputs[3])
        l.new(co.outputs["Object"], add.inputs[0])
        l.new(scl.outputs[0], add.inputs[1])
        sq = n.new("ShaderNodeVectorMath")
        sq.operation, sq.inputs[1].default_value = "MULTIPLY", ((0.55, 5, 5) if wood else (9, 9, 9))
        l.new(add.outputs[0], sq.inputs[0])
        noise = n.new("ShaderNodeTexNoise")
        noise.inputs["Scale"].default_value, noise.inputs["Detail"].default_value = 3.2, 7
        noise.inputs["Distortion"].default_value = 1.4 if wood else 0.3
        l.new(sq.outputs[0], noise.inputs["Vector"])
        if wood:
            out = mix(out, rgb(wood), ramp(noise.outputs["Fac"], 0.42, 0.66))  # une planche plus claire, une plus sombre
            shade = n.new("ShaderNodeHueSaturation")
            l.new(out, shade.inputs["Color"])
            l.new(ramp(info.outputs["Random"], -1.6, 1.4), shade.inputs["Value"])
            out = shade.outputs[0]
        bump = n.new("ShaderNodeBump")
        bump.inputs["Strength"].default_value, bump.inputs["Distance"].default_value = (0.5 if wood else grain), 0.03
        l.new(noise.outputs["Fac"], bump.inputs["Height"])
        l.new(bump.outputs[0], b.inputs["Normal"])
    if edge:  # arête usée : là où la normale adoucie s'écarte de la vraie
        bev, geo, dot = n.new("ShaderNodeBevel"), n.new("ShaderNodeNewGeometry"), n.new("ShaderNodeVectorMath")
        bev.inputs["Radius"].default_value, dot.operation = wear, "DOT_PRODUCT"
        l.new(bev.outputs[0], dot.inputs[0])
        l.new(geo.outputs["Normal"], dot.inputs[1])
        out = mix(out, rgb(edge), ramp(dot.outputs["Value"], 0.995, 0.85))
    l.new(out, b.inputs["Base Color"])
    if glow:
        b.inputs["Emission Color"].default_value = rgb(color)
        b.inputs["Emission Strength"].default_value = glow
        m["glow"] = glow
    return m


# ---------------------------------------------------------------- formes
def rx(a):
    return Matrix.Rotation(math.radians(a), 4, "X")


def ry(a):
    return Matrix.Rotation(math.radians(a), 4, "Y")


def rz(a):
    return Matrix.Rotation(math.radians(a), 4, "Z")


def at(*p):
    return Matrix.Translation(p)


def add(bm, mat, m=None, bevel=0.0, smooth=True, segs=3):
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new("p")
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new("p", me)
    scene.collection.objects.link(o)
    me.materials.append(mat)
    o.matrix_world = m or Matrix()
    if bevel:
        mod = o.modifiers.new("b", "BEVEL")
        mod.width, mod.segments, mod.limit_method, mod.angle_limit = bevel, segs, "ANGLE", math.radians(28)
        mod.harden_normals = True
    if smooth:
        me.shade_smooth()
        me.set_sharp_from_angle(angle=math.radians(38))
    o.parent = GROUP
    o.matrix_parent_inverse = GROUP.matrix_world.inverted()
    return o


def box(c, s, mat, bevel=0.025, m=None):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1, matrix=Matrix.Diagonal((*s, 1)))
    return add(bm, mat, at(*c) @ (m or Matrix()), bevel)


def loft(rings, mat, m=None, bevel=0.0, smooth=True, closed=True):
    bm = bmesh.new()
    vs = [[bm.verts.new(p) for p in r] for r in rings]
    for a, b in zip(vs, vs[1:]):
        for i in range(len(a)):
            bm.faces.new((a[i], a[(i + 1) % len(a)], b[(i + 1) % len(a)], b[i]))
    if closed:
        bm.faces.new(vs[0][::-1])
        bm.faces.new(vs[-1])
    return add(bm, mat, m, bevel, smooth)


def prism(outline, x0, x1, mat, bevel=0.02, m=None):
    """Contour (y, z) tiré le long de X."""
    return loft([[(x, y, z) for y, z in outline] for x in (x0, x1)], mat, m, bevel)


def slab(outline, thick, mat, m=None, bevel=0.015, smooth=True):
    """Contour (x, z) épaissi vers -Y : la face avant est à y = -thick."""
    return loft([[(x, y, z) for x, z in outline] for y in (0, -thick)], mat, m, bevel, smooth)


def lathe(prof, mat, m=None, segs=40, bevel=0.0, smooth=True):
    """Profil (hauteur, rayon) tourné autour de Z."""
    return loft([[(max(r, 1e-4) * math.cos(a), max(r, 1e-4) * math.sin(a), z) for a in (2 * math.pi * k / segs for k in range(segs))] for z, r in prof], mat, m, bevel, smooth)


FACE = rx(90)  # un tour posé sur une façade : son axe regarde -Y


def curve(pts, k=6):
    q = [V(p) for p in pts]
    q = [q[0] * 2 - q[1], *q, q[-1] * 2 - q[-2]]
    out = []
    for a, b, c, d in zip(q, q[1:], q[2:], q[3:]):
        out += [(b * 2 + (c - a) * u + (a * 2 - b * 5 + c * 4 - d) * u * u + (b * 3 - a - c * 3 + d) * u**3) / 2 for u in (i / k for i in range(k))]
    return out + [q[-2]]


def tube(pts, r0, r1, mat, m=None, segs=12):
    rings, side = [], None
    for i, q in enumerate(pts):
        d = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
        side = d.orthogonal() if side is None else side - d * side.dot(d)
        side.normalize()
        up, r = d.cross(side), r0 + (r1 - r0) * i / (len(pts) - 1)
        rings.append([q + (side * math.cos(t) + up * math.sin(t)) * r for t in (2 * math.pi * k / segs for k in range(segs))])
    return loft(rings, mat, m)


def ball(c, r, mat, flat=1.0, m=None):
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=20, v_segments=12, radius=r)
    return add(bm, mat, at(*c) @ (m or Matrix()) @ Matrix.Diagonal((1, 1, flat, 1)))


def rivet(x, y, z, mat, r=0.035, n=FACE):
    ball((x, y, z), r, mat, 0.6, n)


def gem(r, h, mat, m, sides=8, crown=0.55):
    """Pierre taillée, posée face à +Z : table, couronne, ceinture."""
    ring = lambda k, z, o=0: [(r * k * math.cos(2 * math.pi * (i + o) / sides), r * k * math.sin(2 * math.pi * (i + o) / sides), z) for i in range(sides)]  # noqa: E731
    return loft([ring(0.6, -h * 0.4), ring(1, 0), ring(0.98, h * 0.12), ring(crown, h, 0.5)], mat, m, 0.008, False)


def arc(d, h, n=24, k=1.0, z=0.0):
    """Demi-ellipse (y, z) de l'avant vers l'arrière, de profondeur d et de hauteur h, agrandie de k."""
    return [(-d / 2 * k * math.cos(math.pi * i / n), z + h * k * math.sin(math.pi * i / n)) for i in range(n + 1)]


def bande(outer, inner, x0, x1, mat, z, bevel=0.015):
    """Arceau posé sur le couvercle : entre deux contours (y, z), à la hauteur z."""
    return prism([(y, zz + z) for y, zz in outer] + [(y, zz + z) for y, zz in inner[::-1]], x0, x1, mat, bevel)


def cadre(w, d, z, h, t, mat, bevel=0.02, out=0.0):
    """Ceinture rectangulaire autour de la caisse."""
    for s in (-1, 1):
        box((0, s * (d / 2 - t / 2 + out), z), (w + 2 * out, t, h), mat, bevel)
        box((s * (w / 2 - t / 2 + out), 0, z), (t, d + 2 * out - 2 * t, h), mat, bevel)


def coffre(name, depth, hinge):
    """Crée la racine, la caisse et le couvercle ; renvoie (racine, corps, couvercle)."""
    out = []
    for n, loc in (("root", (0, 0, 0)), ("body", (0, 0, 0)), ("lid", (0, depth / 2, hinge))):
        e = bpy.data.objects.new(f"{name}_{n}", None)
        scene.collection.objects.link(e)
        e.matrix_world = at(*loc)
        if out:
            e.parent = out[0]
        out.append(e)
    bpy.context.view_layer.update()
    return out


def on(group):
    global GROUP
    GROUP = group


# ---------------------------------------------------------------- les coffres
def common():
    """Coffre de la forêt : chêne et fer forgé, un lierre qui grimpe."""
    W, D, H, L = 2.5, 1.6, 1.08, 0.74
    oak = material("Oak", "9a6233", "d79a5c", wood="4a2a13", rough=0.55, coat=0.15)
    iron = material("Iron", "4b5059", "aeb6c2", metal=0.9, rough=0.38, grain=0.12)
    dark = material("Inside", "1c120b", rough=0.9)
    leaf = (material("Leaf", "2f7a2c", rough=0.4, coat=0.3), material("LeafLight", "5da83a", rough=0.4, coat=0.3))
    stem = material("Stem", "4a3a1e", rough=0.8)
    key = material("KeyGreen", "2fe04a", glow=1.3)
    root, body, lid = coffre("Common", D, H)
    on(body)
    rows = 4
    for i in range(rows):
        z, h = H * (i + 0.5) / rows, H / rows - 0.014
        for s in (-1, 1):
            box((0, s * (D / 2 - 0.05), z), (W - 0.04, 0.1, h), oak, 0.022)
            box((s * (W / 2 - 0.05), 0, z), (0.1, D - 0.2, h), oak, 0.022)
    box((0, 0, 0.06), (W - 0.1, D - 0.1, 0.1), dark, 0)
    box((0, 0, H / 2), (W - 0.17, D - 0.17, H - 0.12), dark, 0).scale.z = 0.02
    cadre(W, D, 0.07, 0.16, 0.08, iron, 0.025, 0.035)
    cadre(W, D, H - 0.06, 0.12, 0.08, iron, 0.025, 0.03)
    for sx in (-1, 1):
        for sy in (-1, 1):
            box((sx * (W / 2 - 0.06), sy * (D / 2 - 0.06), H / 2), (0.22, 0.22, H - 0.02), iron, 0.03)
            box((sx * (W / 2 - 0.1), sy * (D / 2 - 0.1), -0.05), (0.34, 0.34, 0.12), iron, 0.035)
            for z in (0.24, 0.5, 0.78):
                rivet(sx * (W / 2 - 0.06), sy * (D / 2 + 0.055), z, iron)
        box((sx * 0.68, -D / 2 - 0.02, H / 2), (0.2, 0.05, H - 0.02), iron, 0.018)
        for z in (0.24, 0.5, 0.78):
            rivet(sx * 0.68, -D / 2 - 0.05, z, iron)
        # poignée : un anneau de fer qui pend
        tube(curve([(sx * (W / 2 + 0.05), -0.3, 0.72), (sx * (W / 2 + 0.16), -0.28, 0.5), (sx * (W / 2 + 0.18), 0, 0.42), (sx * (W / 2 + 0.16), 0.28, 0.5), (sx * (W / 2 + 0.05), 0.3, 0.72)]), 0.045, 0.045, iron)
    # serrure : plaque en écu et trou de clé qui luit
    plate = [(-0.27, 0.02), (-0.27, -0.34), (-0.15, -0.52), (0, -0.6), (0.15, -0.52), (0.27, -0.34), (0.27, 0.02)]
    slab(plate, 0.09, iron, at(0, -D / 2 - 0.0, H - 0.02), 0.025)
    slab([(x * 0.72, z * 0.72 - 0.06) for x, z in plate], 0.03, material("IronDark", "2b2e35", "6f7784", metal=0.9, rough=0.45), at(0, -D / 2 - 0.085, H - 0.02), 0.012)
    hole = [(0.075 * math.cos(math.radians(a)), 0.075 * math.sin(math.radians(a))) for a in range(-60, 241, 20)] + [(-0.06, -0.21), (0.06, -0.21)]
    slab(hole, 0.02, key, at(0, -D / 2 - 0.105, H - 0.27), 0.0)
    ivy = curve([(-1.3, -0.72, -0.05), (-1.22, -0.9, 0.18), (-0.98, -0.9, 0.34), (-0.9, -0.88, 0.62), (-1.1, -0.88, 0.8), (-1.02, -0.88, 1.0)], 5)
    vine(ivy, stem, leaf, 3, 14)
    vine(curve([(-1.22, -0.92, 0.12), (-0.8, -0.95, 0.06), (-0.45, -0.93, 0.14), (-0.2, -0.93, 0.04)], 5), stem, leaf, 5, 8)
    on(lid)
    n, z = 8, H + 0.01
    outer, inner = arc(D, L, n), arc(D, L, n, 0.87)
    for i in range(n):
        g = 0.006
        a, b, c, d = V(outer[i]), V(outer[i + 1]), V(inner[i + 1]), V(inner[i])
        t = (b - a).normalized() * g
        prism([(p[0], p[1] + z) for p in (a + t, b - t, c - t, d + t)], -W / 2 + 0.02, W / 2 - 0.02, oak, 0.016)
    for s in (-1, 1):
        prism([(y, zz + z) for y, zz in arc(D, L, 20, 0.9)], s * (W / 2 - 0.12), s * (W / 2 - 0.02), oak, 0.01)
        x = s * (W / 2 - 0.05)
        bande(arc(D, L, 28, 1.06), arc(D, L, 28, 0.86), x - 0.1, x + 0.1, iron, z, 0.025)
        bande(arc(D, L, 28, 1.05), arc(D, L, 28, 0.98), s * 0.68 - 0.1, s * 0.68 + 0.1, iron, z, 0.018)
        for i in (3, 7, 11, 15, 19):
            y, zz = arc(D, L, 28, 1.055)[i]
            tilt = at(0, 0, 0) @ rx(90 - math.degrees(math.atan2(zz / L, -y / (D / 2))))
            for xx in (x, s * 0.68):
                ball((xx, y, zz + z), 0.036, iron, 0.6, tilt)
    cadre(W, D, z + 0.055, 0.11, 0.08, iron, 0.025, 0.035)
    slab([(-0.15, 0.3), (-0.15, -0.12), (-0.08, -0.2), (0.08, -0.2), (0.15, -0.12), (0.15, 0.3)], 0.08, iron, at(0, -D / 2 - 0.08, z), 0.025)
    rivet(0, -D / 2 - 0.17, z + 0.12, iron, 0.05)
    vine(curve([(-1.06, -0.9, H + 0.08), (-1.0, -0.86, H + 0.35), (-0.86, -0.62, H + 0.6)], 5), stem, leaf, 9, 7)
    return root, lid, []


def vine(pts, stem, leaf, seed, count):
    rng = random.Random(seed)
    tube(pts, 0.03, 0.012, stem, segs=7)
    shape = [(0, 0.0), (0.08, -0.05), (0.16, 0.0), (0.17, 0.09), (0.1, 0.22), (0, 0.36)]
    shape += [(-x, z) for x, z in shape[-2:0:-1]]
    for i in range(count):
        q = pts[min(len(pts) - 1, round((i + 0.5) * len(pts) / count))]
        k = rng.uniform(0.55, 0.95)
        bm = bmesh.new()  # feuille pliée en éventail autour de sa nervure
        heart = bm.verts.new((0, -0.035 * k, 0.07 * k))
        rim = [bm.verts.new((x * k, 0.02 * (abs(x) > 0.1), z * k)) for x, z in shape]
        for a, b in zip(rim, rim[1:] + rim[:1]):
            bm.faces.new((heart, a, b))
        m = at(q.x + rng.uniform(-0.08, 0.08), q.y - 0.05 - rng.uniform(0, 0.05), q.z + rng.uniform(-0.06, 0.06))
        add(bm, leaf[i % 2], m @ rx(rng.uniform(-40, 20)) @ rz(rng.uniform(-35, 35)) @ ry(rng.uniform(110, 250)), 0, False)


def rare():
    """Coffre du gladiateur : acier et plaques bleues, un bouclier pour serrure."""
    W, D, H, L = 2.5, 1.62, 1.1, 0.72
    steel = material("Steel", "aab4c4", "ffffff", metal=0.95, rough=0.24, grain=0.05)
    blue = material("BlueSteel", "14509e", "5fb0ff", metal=0.55, rough=0.3, coat=0.5, grain=0.04)
    dark = material("DarkSteel", "2c3646", "7f8ea6", metal=0.9, rough=0.38)
    inside = material("InsideBlue", "0a1322", rough=0.9)
    sapphire = material("Sapphire", "1c8dff", rough=0.04, coat=1, glow=0.55)
    root, body, lid = coffre("Rare", D, H)
    on(body)
    k = 0.9  # pied plus étroit : la caisse s'évase
    def quad(z, t=0.0):
        s = k + (1 - k) * z / H
        return [(sx * (W / 2 * s - t), sy * (D / 2 * s - t), z) for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
    loft([quad(0.05), quad(H), quad(H, 0.12), quad(0.12, 0.12)], blue, bevel=0.02, closed=False)
    loft([quad(0.05), quad(0.13)], inside)
    cadre(W * k, D * k, 0.08, 0.2, 0.1, steel, 0.035, 0.05)
    cadre(W, D, H - 0.07, 0.14, 0.1, steel, 0.03, 0.035)
    lean_x, lean_y = math.degrees(math.atan2(W / 2 * (1 - k), H)), math.degrees(math.atan2(D / 2 * (1 - k), H))
    for sx in (-1, 1):
        for sy in (-1, 1):
            m = rx(sy * -lean_y) @ ry(sx * lean_x)
            box((sx * (W / 2 * 0.95 - 0.05), sy * (D / 2 * 0.95 - 0.05), H / 2), (0.26, 0.26, H - 0.02), steel, 0.05, m)
            loft([[(0.24 * a, 0.24 * b, 0) for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))], [(0.17 * a, 0.17 * b, 0.2) for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))]],
                 steel, at(sx * (W / 2 * k - 0.1), sy * (D / 2 * k - 0.1), -0.12), 0.03)
            for z in (0.36, 0.8):
                s = k + (1 - k) * z / H
                loft([[(0.075 * a, 0.075 * b, 0) for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))], [(0.004 * a, 0.004 * b, 0.075) for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))]],
                     dark, at(sx * (W / 2 * s - 0.05), sy * (D / 2 * s + 0.075), z) @ rx(90 * -sy) @ rx(180 if sy < 0 else 0) @ (rx(180) if sy < 0 else Matrix()), 0.0, False)
        # croisillon de chaque côté du bouclier
        for a in (-1, 1):
            box((sx * 0.8, -D / 2 * 0.95 - 0.03, 0.56), (1.05, 0.05, 0.1), steel, 0.02, rx(-lean_y) @ ry(a * 45))
        rivet(sx * 0.8, -D / 2 * 0.95 - 0.07, 0.56, steel, 0.075)
        tube(curve([(sx * (W / 2 + 0.02), -0.28, 0.72), (sx * (W / 2 + 0.17), -0.26, 0.56), (sx * (W / 2 + 0.17), 0.26, 0.56), (sx * (W / 2 + 0.02), 0.28, 0.72)]), 0.05, 0.05, steel)
    on(lid)
    z = H + 0.01
    prof = [(-D / 2, 0), (-D / 2, 0.24), (-0.4, L), (0.4, L), (D / 2, 0.24), (D / 2, 0)]
    grow = lambda t: [(-D / 2 - t, 0), (-D / 2 - t, 0.24 + t * 0.4), (-0.4 - t * 0.5, L + t), (0.4 + t * 0.5, L + t), (D / 2 + t, 0.24 + t * 0.4), (D / 2 + t, 0)]  # noqa: E731
    bande(prof, grow(-0.11), -W / 2 + 0.03, W / 2 - 0.03, blue, z, 0.02)
    for s in (-1, 1):
        prism([(y, zz + z) for y, zz in grow(-0.02)], s * (W / 2 - 0.1), s * (W / 2 - 0.01), blue, 0.015)
        bande(grow(0.055), grow(-0.12), s * (W / 2 - 0.05) - 0.13, s * (W / 2 - 0.05) + 0.13, steel, z, 0.035)
        bande(grow(0.045), grow(-0.02), s * 0.62 - 0.075, s * 0.62 + 0.075, steel, z, 0.022)
        for y in (-0.42, 0.42):  # pointes sur les arêtes du couvercle
            lathe([(0, 0.13), (0.05, 0.14), (0.09, 0.1), (0.42, 0.0)], steel, at(s * (W / 2 - 0.05), y, z + L + 0.03) @ rx(-14 if y > 0 else 14) @ ry(s * 14), 24)
            lathe([(0, 0.085), (0.04, 0.09), (0.07, 0.065), (0.24, 0.0)], steel, at(s * 0.62, y, z + L + 0.03), 24)
        for i in range(3):
            y, zz = -D / 2 + (D / 2 - 0.4) * (0.2 + 0.3 * i), 0.24 + (L - 0.24) * (0.2 + 0.3 * i)
            ball((s * (W / 2 - 0.05), y - 0.05, zz + z + 0.05), 0.04, dark, 0.6, rx(45))
    cadre(W, D, z + 0.06, 0.12, 0.1, steel, 0.03, 0.04)
    # le bouclier : cercles d'acier, champ bleu, saphir ; il cache la serrure et se lève avec le couvercle
    m = at(0, -D / 2 - 0.06, H + 0.02) @ FACE
    lathe([(0, 0), (0, 0.6), (0.05, 0.62), (0.11, 0.6), (0.13, 0.55), (0.1, 0.51), (0.1, 0)], steel, m, 56)
    lathe([(0.09, 0), (0.09, 0.505), (0.17, 0.36), (0.19, 0.3), (0.19, 0)], blue, m, 56)
    lathe([(0.15, 0), (0.17, 0.33), (0.23, 0.32), (0.25, 0.27), (0.22, 0.22), (0.2, 0)], steel, m, 56)
    for i in range(8):
        a = math.radians(45 * i + 22.5)
        rivet(0.565 * math.cos(a), -D / 2 - 0.185, H + 0.02 + 0.565 * math.sin(a), dark, 0.034)
        slab([(-0.03, 0.31), (0.03, 0.31), (0.012, 0.5), (-0.012, 0.5)], 0.05, steel, at(0, -D / 2 - 0.16, H + 0.02) @ ry(45 * i), 0.01)
    gem(0.23, 0.17, sapphire, m @ at(0, 0, 0.21), 8)
    return root, lid, []


def epic():
    """Coffre d'obsidienne : griffes de métal sombre, améthystes qui percent la roche."""
    W, D, H, L = 2.4, 1.55, 1.08, 0.66
    rock = material("Obsidian", "3c1f78", "a878ff", metal=0.75, rough=0.22, coat=0.25, wear=0.015)
    claw = material("Claw", "6d6590", "dcd2ff", metal=0.95, rough=0.26)
    inside = material("InsideViolet", "0d0716", rough=0.9)
    ame = material("Amethyst", "8a35f5", "e9ccff", rough=0.06, coat=1, glow=0.32, wear=0.02)
    crack = material("Crack", "b04dff", glow=1.7)
    root, body, lid = coffre("Epic", D, H)
    rng = random.Random(4)

    def rocky(rings, mat, seed, amp=0.035):
        """Peau de roche taillée : contours subdivisés, points déplacés, facettes franches."""
        r = random.Random(seed)
        bm = bmesh.new()
        vs = [[bm.verts.new((x + r.uniform(-amp, amp), y + r.uniform(-amp, amp), z + r.uniform(-amp, amp) * 0.7)) for x, y, z in ring] for ring in rings]
        for a, b in zip(vs, vs[1:]):
            for i in range(len(a)):
                j = (i + 1) % len(a)
                q = (a[i], a[j], b[j], b[i])
                tris = ((0, 1, 2), (0, 2, 3)) if r.random() < 0.5 else ((0, 1, 3), (1, 2, 3))
                for t in tris:
                    bm.faces.new([q[c] for c in t])
        for ring, turn in ((vs[0], -1), (vs[-1], 1)):
            bm.faces.new(ring[::turn])
        return add(bm, mat, None, 0.012, False, 2)

    def rect(w, d, z, nx=7, ny=4):
        return ([(-w / 2 + w * i / nx, -d / 2, z) for i in range(nx)] + [(w / 2, -d / 2 + d * i / ny, z) for i in range(ny)]
                + [(w / 2 - w * i / nx, d / 2, z) for i in range(nx)] + [(-w / 2, d / 2 - d * i / ny, z) for i in range(ny)])

    def shard(p, h, r, tilt, turn, s=6):
        m = at(*p) @ rz(turn) @ ry(tilt)
        ring = lambda k, z, o=0.0: [(r * k * math.cos(2 * math.pi * i / s + o), r * k * math.sin(2 * math.pi * i / s + o), z) for i in range(s)]  # noqa: E731
        bm_rings = [ring(0.75, 0.0), ring(1.0, h * 0.62), [(x * 0.05 + r * 0.18, y * 0.05, h) for x, y, _ in ring(1, 0)]]
        loft(bm_rings, ame, m, 0.012, False)

    on(body)
    e = 0.13
    outer = [rect(W * s, D * s, z) for s, z in ((0.86, 0.02), (0.9, 0.3), (0.96, 0.66), (1.0, H - 0.06))]
    rocky(outer + [rect(W - e, D - e, H - 0.03), rect(W - 2 * e, D - 2 * e, H - 0.12), rect(W - 2.6 * e, D - 2.6 * e, 0.16)], rock, 2)
    box((0, 0, 0.17), (W - 0.36, D - 0.36, 0.03), inside, 0)
    cadre(W, D, H - 0.06, 0.13, 0.11, claw, 0.03, 0.04)
    for sx in (-1, 1):
        for sy in (-1, 1):  # griffe de chaque coin : part du sol, longe l'arête, s'ouvre vers l'extérieur
            x, y = sx * W / 2, sy * D / 2
            tube(curve([(x * 1.12, y * 1.16, -0.1), (x * 0.93, y * 0.96, 0.12), (x * 0.96, y * 0.99, 0.55), (x * 1.03, y * 1.05, H - 0.04)], 7), 0.12, 0.1, claw)
            lathe([(-0.06, 0), (-0.06, 0.13), (-0.03, 0.155), (0.0, 0.13), (0.0, 0)], claw, at(x * 1.03, y * 1.05, H), 20)
            for j in (-1, 0, 1):
                a = math.atan2(sy, sx) + j * 0.62
                p = V((x * 0.96, y * 0.98, 0.02))
                d = V((math.cos(a), math.sin(a), 0))
                tube(curve([p, p + d * 0.2 + V((0, 0, 0.03)), p + d * 0.36 + V((0, 0, -0.13))], 6), 0.085, 0.008, claw)
        # veine qui luit sur la façade
        pts = [V((sx * a, -D / 2 * (0.87 + 0.13 * z / H) - 0.05, z)) for a, z in ((0.42, 0.98), (0.55, 0.78), (0.48, 0.62), (0.74, 0.42), (0.68, 0.26), (0.86, 0.1))]
        tube(pts, 0.034, 0.012, crack, segs=5)
        tube([pts[2], pts[2] + V((sx * -0.16, -0.0, -0.16)), pts[2] + V((sx * -0.12, 0.02, -0.34))], 0.024, 0.008, crack, segs=5)
        tube([pts[3], pts[3] + V((sx * 0.2, -0.01, 0.1))], 0.024, 0.008, crack, segs=5)
        for dx, h, r, t in ((0.0, 0.42, 0.11, 34), (0.16, 0.3, 0.085, 55), (-0.16, 0.26, 0.08, 14)):  # touffe au pied
            shard((sx * (0.98 + dx * 0.6), -D / 2 * 0.9 - 0.02, 0.0), h, r, sx * t, -90 * 0 - sx * 25)
    on(lid)
    z = H + 0.01
    xs = [-W / 2 + W * i / 7 for i in range(8)]
    prof = arc(D, L, 7)
    under = arc(D, L, 7, 0.82)
    rocky([[(x, y, zz + z) for y, zz in prof + under[::-1]] for x in xs], rock, 8, 0.03)
    for s in (-1, 1):
        prism([(y, zz + z) for y, zz in arc(D, L, 9, 0.92)], s * (W / 2 - 0.14), s * (W / 2 - 0.03), rock, 0.01)
        bande(arc(D, L, 28, 1.08), arc(D, L, 28, 0.86), s * (W / 2 - 0.02) - 0.09, s * (W / 2 - 0.02) + 0.09, claw, z, 0.03)
        for sy in (-1, 1):  # corne qui prolonge la griffe du coin
            x, y = s * W / 2, sy * D / 2
            tube(curve([(x * 1.0, y * 1.02, z + 0.02), (x * 1.09, y * 1.1, z + 0.3), (x * 1.24, y * 1.0, z + 0.62), (x * 1.22, y * 0.8, z + 0.98)], 8), 0.115, 0.006, claw)
            lathe([(0, 0), (0, 0.13), (0.03, 0.155), (0.06, 0.13), (0.08, 0)], claw, at(x * 1.0, y * 1.03, z), 20)
        for i in (5, 9, 13):
            y, zz = arc(D, L, 28, 1.08)[i]
            tine = V((0, y / (D / 2), zz / L)).normalized()
            p = V((s * (W / 2 - 0.02), y, zz + z))
            tube([p, p + tine * 0.2], 0.055, 0.004, claw)
    cadre(W, D, z + 0.055, 0.11, 0.11, claw, 0.03, 0.045)
    # les améthystes : une grande qui domine, penchées en éventail
    for x, y, h, r, tilt, turn in ((0.02, 0.05, 1.12, 0.21, 3, 20), (-0.34, 0.0, 0.8, 0.17, -24, 8), (0.36, 0.08, 0.86, 0.165, 22, -10), (-0.66, 0.05, 0.5, 0.13, -40, -6),
                                   (0.68, 0.0, 0.52, 0.13, 42, 12), (-0.14, -0.3, 0.55, 0.12, -10, 70), (0.2, -0.32, 0.46, 0.11, 12, -70), (0.16, 0.36, 0.6, 0.12, 8, 80)):
        shard((x, y, z + L * math.sqrt(max(0, 1 - (y / (D / 2)) ** 2)) - 0.05), h, r, tilt, turn + rng.uniform(-8, 8))
    # serrure : quatre griffes serrent une améthyste taillée
    m = at(0, -D / 2 - 0.05, H + 0.02) @ FACE
    lathe([(0, 0), (0, 0.36), (0.07, 0.37), (0.12, 0.32), (0.09, 0.27), (0.07, 0)], claw, m, 8, 0.02, False)
    gem(0.25, 0.2, ame, m @ at(0, 0, 0.08) @ rz(22.5), 8, 0.5)
    for i in range(4):
        q = m @ rz(90 * i + 45)
        tube([q @ p for p in curve([(0.44, 0, 0.0), (0.4, 0, 0.16), (0.27, 0, 0.27), (0.14, 0, 0.26)], 6)], 0.06, 0.008, claw)
    return root, lid, []


def legendary():
    """Coffre royal : ivoire et or, soleil pour serrure, couronne sur le couvercle, ailes qui s'ouvrent."""
    W, D, H, L = 2.4, 1.52, 1.06, 0.72
    ivory = material("Ivory", "d3c3a4", "fff6e2", rough=0.34, coat=0.5, grain=0.02)
    gold = material("Gold", "f2a92b", "ffe9a0", metal=1.0, rough=0.2, grain=0.03)
    deep = material("GoldDeep", "b8690f", "ffc94d", metal=1.0, rough=0.32)
    inside = material("InsideRed", "3a0a10", rough=0.9)
    fire = material("FireGem", "ff5a14", "ffe0a0", rough=0.04, coat=1, glow=0.6)
    root, body, lid = coffre("Legendary", D, H)
    on(body)
    for s in (-1, 1):
        box((0, s * (D / 2 - 0.06), H / 2), (W - 0.1, 0.1, H - 0.05), ivory, 0.02)
        box((s * (W / 2 - 0.06), 0, H / 2), (0.1, D - 0.22, H - 0.05), ivory, 0.02)
    box((0, 0, 0.08), (W - 0.1, D - 0.1, 0.1), inside, 0)
    for zz, h, o in ((0.05, 0.16, 0.09), (0.17, 0.09, 0.045), (H - 0.15, 0.07, 0.025), (H - 0.06, 0.13, 0.06)):
        cadre(W, D, zz, h, 0.12, gold, 0.028, o)
    for sx in (-1, 1):
        for sy in (-1, 1):  # colonne d'angle et pied en boule
            x, y = sx * (W / 2 - 0.03), sy * (D / 2 - 0.03)
            lathe([(0.2, 0.0), (0.2, 0.15), (0.26, 0.15), (0.29, 0.105), (0.55, 0.12), (0.8, 0.1), (0.83, 0.15), (0.9, 0.16), (0.9, 0)], gold, at(x, y, 0), 28)
            for zz in (0.42, 0.55, 0.68):
                lathe([(-0.022, 0.11), (0, 0.135), (0.022, 0.11)], deep, at(x, y, zz), 28)
            lathe([(-0.2, 0.0), (-0.19, 0.08), (-0.1, 0.17), (0.0, 0.12), (0.03, 0.17), (0.03, 0)], gold, at(x, y, 0), 28)
        # rinceaux d'or sur la façade
        def scroll(cx, cz, r, a0, a1, w0):
            return curve([(cx + sx * r * (1 - 0.8 * t) * math.cos(math.radians(a0 + (a1 - a0) * t)), -D / 2 - 0.02, cz + r * (1 - 0.8 * t) * math.sin(math.radians(a0 + (a1 - a0) * t))) for t in (i / 12 for i in range(13))], 3), w0
        for cx, cz, r, a0, a1, w0 in ((0.86, 0.66, 0.17, 200, 660, 0.034), (0.78, 0.38, 0.13, 20, -430, 0.03), (0.58, 0.5, 0.09, -60, 300, 0.024)):
            pts, w = scroll(sx * cx, cz, r, a0, a1, w0)
            tube(pts, w, w * 0.55, gold, segs=8)
            ball(tuple(pts[-1]), w * 1.5, gold)
    wings = []
    for s in (-1, 1):
        w = bpy.data.objects.new(f"wing{s}", None)
        scene.collection.objects.link(w)
        w.matrix_world = at(s * (W / 2 + 0.02), 0.1, 0.72)
        w.parent = body
        bpy.context.view_layer.update()
        on(w)
        feathers(s, gold, deep, ivory)
        wings.append((w, s))
    on(lid)
    z = H + 0.01
    bande(arc(D, L, 36), arc(D, L, 36, 0.86), -W / 2 + 0.03, W / 2 - 0.03, ivory, z, 0.01)
    for s in (-1, 1):
        prism([(y, zz + z) for y, zz in arc(D, L, 28, 0.93)], s * (W / 2 - 0.13), s * (W / 2 - 0.02), ivory, 0.01)
        for x, t, k in ((W / 2 - 0.05, 0.1, 1.08), (W / 2 - 0.2, 0.035, 1.04), (0.5, 0.06, 1.05), (0.61, 0.022, 1.03), (0.39, 0.022, 1.03)):
            bande(arc(D, L, 36, k), arc(D, L, 36, 0.9), s * x - t, s * x + t, gold, z, 0.018)
        pts = [(s * (0.86 + 0.16 * (1 - 0.8 * t) * math.cos(math.radians(200 + 460 * t))), 0.0, 0.16 * (1 - 0.8 * t) * math.sin(math.radians(200 + 460 * t))) for t in (i / 12 for i in range(13))]
        m = at(0, -D / 2 * 0.83, z + L * 0.56) @ rx(-38)
        tube([m @ p for p in curve(pts, 3)], 0.032, 0.018, gold, segs=8)
    cadre(W, D, z + 0.06, 0.12, 0.12, gold, 0.028, 0.06)
    # couronne : bandeau, sept pointes perlées, pierres
    cz = z + L - 0.03
    lathe([(0, 0.36), (0.02, 0.41), (0.07, 0.41), (0.08, 0.38), (0.17, 0.385), (0.18, 0.415), (0.22, 0.415), (0.22, 0.35), (0.0, 0.34)], gold, at(0, 0, cz), 56)
    for i in range(8):
        a = 360 / 8 * i + 22.5
        m = at(0, 0, cz + 0.2) @ rz(a) @ at(0, -0.385, 0) @ rx(12)
        big = i % 2 == 0
        h = 0.46 if big else 0.3
        slab([(-0.165, 0), (0.165, 0), (0.1, h * 0.4), (0, h), (-0.1, h * 0.4)], 0.05, gold, m, 0.012)
        ball((0, 0, 0), 0.055 if big else 0.042, ivory if big else gold, 1, m @ at(0, -0.02, h + 0.03))
        gem(0.055, 0.05, fire, at(0, 0, cz + 0.125) @ rz(a) @ at(0, -0.385, 0) @ FACE, 6)
    # soleil : rayons longs et courts, disque, pierre de feu
    m = at(0, -D / 2 - 0.1, H + 0.02)
    for i in range(16):
        long = i % 2 == 0
        r = 0.66 if long else 0.5
        slab([(-0.075, 0.26), (0.075, 0.26), (0.05 if long else 0.035, r * 0.72), (0, r), (-0.05 if long else -0.035, r * 0.72)], 0.05 if long else 0.035, gold if long else deep, m @ ry(22.5 * i), 0.014)
    lathe([(0, 0), (0.0, 0.34), (0.08, 0.35), (0.13, 0.3), (0.1, 0.25), (0.09, 0)], gold, m @ FACE, 56)
    for i in range(16):
        a = math.radians(22.5 * i + 11.25)
        ball((0.3 * math.cos(a), -D / 2 - 0.225, H + 0.02 + 0.3 * math.sin(a)), 0.026, ivory)
    gem(0.22, 0.18, fire, m @ FACE @ at(0, 0, 0.1) @ rz(22.5), 8, 0.5)
    return root, lid, wings


def feathers(s, gold, deep, ivory):
    """Aile dressée du côté s, dans le plan XZ : trois rangs de plumes serrées, larges et courbes, puis l'os."""
    base = GROUP.matrix_world.copy()

    def plume(n, w, bend):
        side = [(0.35, 0.0), (0.8, 0.2), (1.0, 0.5), (0.95, 0.75), (0.65, 0.93), (0.2, 1.0)]
        return [(w * x + bend * z * z, n * z) for x, z in side] + [(-w * x + bend * z * z, n * z) for x, z in side[::-1]]

    bone = curve([(0, 0, -0.12), (0.2, 0, 0.12), (0.36, 0, 0.48), (0.4, 0, 0.84), (0.3, 0, 1.08)], 6)
    for count, l0, l1, w, y, mat in ((11, 0.5, 1.22, 0.125, 0.06, gold), (9, 0.36, 0.78, 0.115, 0.0, ivory), (8, 0.22, 0.42, 0.1, -0.06, gold)):
        for i in range(count):
            t = i / (count - 1)
            p = bone[round((0.08 + 0.92 * t) * (len(bone) - 1))]
            n = l0 + (l1 - l0) * t**0.8
            m = base @ Matrix.Diagonal((s, 1, 1, 1)) @ at(p.x - 0.04, y - 0.012 * i, p.z) @ ry(122 - 100 * t) @ rx(3)
            slab(plume(n, w * (0.8 + 0.3 * t), 0.16 * n), 0.03, mat, m, 0.011)
            rib = [(0.16 * n * z * z, -0.034, n * z) for z in (0.05, 0.3, 0.55, 0.85)]
            tube([m @ V(q) for q in curve(rib, 2)], 0.012, 0.005, deep, segs=5)
    tube([base @ V((p.x * s, p.y - 0.12, p.z)) for p in bone], 0.105, 0.06, gold)
    ball(tuple(base @ V((0, -0.1, -0.1))), 0.15, gold)
    c = bone[-1]
    tube([base @ V((q.x * s, q.y - 0.12, q.z)) for q in curve([c, c + V((-0.13, 0, 0.09)), c + V((-0.21, 0, -0.03)), c + V((-0.11, 0, -0.09))], 6)], 0.06, 0.025, gold)


def mythic():
    """Coffre de l'éclipse : il flotte. Onyx noir fendu de rouge, une lune noire cerclée de feu pour serrure, et derrière un
    grand anneau de flammes noires, assez large pour que le couvercle passe au travers en s'ouvrant."""
    W, D, H, L = 2.4, 1.52, 1.06, 0.7
    onyx = material("Onyx", "150710", "a06a86", metal=0.35, rough=0.36, coat=0.3, grain=0.05, wear=0.02)
    metal = material("Gunmetal", "4a4352", "efe4f2", metal=0.95, rough=0.27, grain=0.04)
    inside = material("InsideBlack", "0a0205", rough=0.9)
    fire = material("Corona", "ff2418", glow=2.6)
    hot = material("CoronaHot", "ff8a5c", glow=3.2)
    moon = material("Moon", "040206", rough=0.3, coat=0.35)
    root, body, lid = coffre("Mythic", D, H)

    def flame(n, w, bend, mat, m, thick=0.45):
        """Lame courbe à arête vive, dressée vers +Z et couchée vers +X : large au tiers, effilée au bout."""
        rings = []
        for t in (0, 0.12, 0.28, 0.46, 0.64, 0.82, 0.97):
            k = w * (0.72 + 1.5 * t) if t < 0.2 else w * 1.02 * (1 - t) ** 0.72 * 1.18
            x, zz = bend * n * t**1.7, n * t * (1 - 0.12 * t)
            rings.append([(x - k, 0, zz), (x, -k * thick, zz), (x + k, 0, zz), (x, k * thick, zz)])
        return loft(rings, mat, m, 0, False)

    on(body)
    quad = lambda s, z, t=0.0: [(a * (W / 2 * s - t), b * (D / 2 * s - t), z) for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))]  # noqa: E731
    loft([quad(0.93, 0.0), quad(1, H), quad(1, H, 0.12), quad(0.93, 0.12, 0.12)], onyx, bevel=0.03, closed=False)
    loft([quad(0.2, -0.5), quad(0.72, -0.2), quad(0.93, 0.0), quad(0.93, 0.13)], onyx, bevel=0.03)  # quille : il ne touche pas le sol
    box((0, 0, 0.16), (W - 0.36, D - 0.36, 0.03), inside, 0)
    cadre(W * 0.93, D * 0.93, 0.05, 0.13, 0.1, metal, 0.035, 0.05)
    cadre(W, D, H - 0.06, 0.12, 0.1, metal, 0.03, 0.045)
    cadre(W, D, H - 0.145, 0.03, 0.06, fire, 0.0, 0.012)
    for sx in (-1, 1):
        for sy in (-1, 1):  # lame d'angle : elle part sous la caisse, longe l'arête et se dresse
            x, y = sx * W / 2, sy * D / 2
            tube(curve([(x * 0.55, y * 0.55, -0.52), (x * 0.9, y * 0.92, -0.16), (x * 0.97, y * 0.99, 0.25), (x * 1.02, y * 1.03, H - 0.03)], 7), 0.03, 0.12, metal)
        # rayons fendus sur la façade : ils partent de la lune
        for a, r1, w in ((9, 1.1, 0.013), (21, 0.94, 0.009), (33, 1.2, 0.016), (47, 0.9, 0.009), (61, 0.99, 0.014), (76, 0.84, 0.009)):
            slab([(-w * 1.9, 0.5), (w * 1.9, 0.5), (w, r1 * 0.8), (0.0, r1), (-w, r1 * 0.8)], 0.03, fire, at(0, -D / 2 * 0.985 - 0.005, H) @ ry(-sx * (90 + a)), 0.0)
        # panneau en relief de part et d'autre, comme deux battants scellés par la lune
        for z0, z1, x0, x1 in ((0.13, 0.2, 0.06, 1.0), (0.13, 0.86, 0.96, 1.03)):
            box((sx * (x0 + x1) / 2, -D / 2 * 0.96 - 0.045, (z0 + z1) / 2), (x1 - x0, 0.06, z1 - z0), metal, 0.02)
        for z in (0.3, 0.55, 0.8):
            rivet(sx * W / 2 * 0.985, -D / 2 * 0.985 - 0.115, z, metal, 0.04)
    # l'anneau : jonc sombre, filet de feu, flammes noires bordées de rouge
    R, c = 1.5, at(0, D / 2 + 0.2, 1.18) @ FACE
    def ring(prof, mat):
        loft([[(r * math.cos(a), r * math.sin(a), h) for a in (2 * math.pi * k / 96 for k in range(96))] for h, r in prof], mat, c, closed=False)

    ring([(-0.07, R - 0.02), (-0.1, R + 0.06), (-0.06, R + 0.17), (0.06, R + 0.17), (0.1, R + 0.06), (0.07, R - 0.02), (-0.07, R - 0.02)], metal)
    ring([(-0.045, R - 0.06), (-0.045, R), (0.045, R), (0.045, R - 0.06), (-0.045, R - 0.06)], hot)
    rng = random.Random(3)
    for i in range(30):
        a = 12 * i
        up = (1 + math.cos(math.radians(a - 14))) / 2  # plus hautes vers le ciel
        n = (0.36 + 0.5 * up) * (1.0, 0.62, 0.8)[i % 3] * rng.uniform(0.94, 1.06)
        w = 0.12 + 0.05 * up
        m = at(0, D / 2 + 0.2, 1.18) @ ry(a) @ at(0, 0, R + 0.1)
        flame(n, w, 0.62, onyx, m @ at(0, -0.03, 0))
        flame(n * 1.07, w * 1.16, 0.64, fire, m @ at(-0.012, 0.05, 0), 0.2)
    on(lid)
    z = H + 0.01
    prof = lambda k: [(-D / 2 * k, 0), (-D / 2 * k, 0.2 * k), (-0.5 * k, 0.52 * k), (-0.16 * k, L * k), (0.16 * k, L * k), (0.5 * k, 0.52 * k), (D / 2 * k, 0.2 * k), (D / 2 * k, 0)]  # noqa: E731
    bande(prof(1.0), prof(0.86), -W / 2 + 0.03, W / 2 - 0.03, onyx, z, 0.025)
    for s in (-1, 1):
        prism([(y, zz + z) for y, zz in prof(0.93)], s * (W / 2 - 0.12), s * (W / 2 - 0.02), onyx, 0.01)
        bande(prof(1.08), prof(0.88), s * (W / 2 - 0.03) - 0.1, s * (W / 2 - 0.03) + 0.1, metal, z, 0.035)
        bande(prof(1.045), prof(0.95), s * 0.72 - 0.085, s * 0.72 + 0.085, metal, z, 0.022)
        bande(prof(1.06), prof(0.95), s * 0.72 - 0.02, s * 0.72 + 0.02, fire, z, 0.0)
        bande(prof(1.012), prof(0.95), s * 0.4 - 0.009, s * 0.4 + 0.009, fire, z, 0.0)
        for y in (-0.44, 0.0, 0.44):  # crête de lames
            zz = 0.56 if y else L
            tube(curve([(s * (W / 2 - 0.03), y, z + zz), (s * (W / 2 + 0.03), y, z + zz + 0.2), (s * (W / 2 + 0.16), y * 1.05, z + zz + (0.34 if y else 0.5))], 6), 0.085, 0.004, metal)
    cadre(W, D, z + 0.055, 0.11, 0.11, metal, 0.03, 0.05)
    # serrure : la lune noire devant le feu
    m = at(0, -D / 2 - 0.07, H + 0.02)
    for i in range(22):
        big = i % 2 == 0
        n = (0.34 if big else 0.22) * rng.uniform(0.85, 1.2)
        flame(n, 0.05 if big else 0.042, 0.55, fire if big else hot, m @ ry(360 / 22 * i) @ at(0, -0.02, 0.42), 0.3)
    lathe([(0, 0), (0, 0.46), (0.05, 0.47), (0.08, 0.455), (0.08, 0)], hot, m @ FACE, 64)
    lathe([(0.04, 0), (0.04, 0.43), (0.12, 0.425), (0.19, 0.36), (0.24, 0.22), (0.255, 0)], moon, m @ FACE, 64)
    return root, lid, []


# couleur de la rareté (lumière de l'affiche) ; cadrages : largeur vue et hauteur visée, pour l'affiche et la planche
COFFRES = {
    "Common": (common, "5ee35a", (4.35, 0.86), (3.9, 1.2)),
    "Rare": (rare, "3fa9ff", (4.5, 1.0), (4.0, 1.25)),
    "Epic": (epic, "b05cff", (5.4, 1.14), (4.6, 1.45)),
    "Legendary": (legendary, "ffb52e", (5.6, 1.35), (5.4, 1.6)),
    "Mythic": (mythic, "ff2f3a", (6.9, 1.42), (5.7, 1.48)),
}
POSES = (0, 13, 52, 104)  # ouverture du couvercle, en degrés


# ---------------------------------------------------------------- lumière et caméra
def light(name, loc, size, energy, color="ffffff"):
    d = bpy.data.lights.new(name, "AREA")
    d.size, d.energy, d.color = size, energy, rgb(color)[:3]
    o = bpy.data.objects.new(name, d)
    scene.collection.objects.link(o)
    o.location = loc
    o.rotation_euler = (V((0, 0, 0.8)) - V(loc)).to_track_quat("-Z", "Y").to_euler()
    return o


STUDIO = [
    light("key", (-4.5, -6, 6), 3.5, 620, "fff1dc"),
    light("fill", (6, -5, 2.5), 4, 210, "bcd4ff"),
    light("rimL", (-5, 4, 4), 2.5, 520, "cfe0ff"),
    light("rimR", (5, 4, 4.5), 2.5, 620, "ffe2c0"),
    light("top", (0, -1, 7), 3, 160),
]
world = bpy.data.worlds.new("w")
scene.world = world
world.use_nodes = True
wn, wl = world.node_tree.nodes, world.node_tree.links
sky, sep, tex = wn.new("ShaderNodeValToRGB"), wn.new("ShaderNodeSeparateXYZ"), wn.new("ShaderNodeTexCoord")
wl.new(tex.outputs["Generated"], sep.inputs[0])
half = wn.new("ShaderNodeMapRange")
half.inputs[1].default_value = -1
wl.new(sep.outputs[2], half.inputs[0])
wl.new(half.outputs[0], sky.inputs[0])
for p, c in ((0.0, "0c0a18"), (0.45, "2a2744"), (0.55, "8f93b8"), (1.0, "e8ecff")):
    (sky.color_ramp.elements.new(p) if 0 < p < 1 else sky.color_ramp.elements[int(p)]).color = rgb(c)
back = wn["Background"]
wl.new(sky.outputs[0], back.inputs[0])

cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
scene.collection.objects.link(cam)
scene.camera = cam
cam.data.lens = 85

scene.render.engine = "CYCLES"
prefs = bpy.context.preferences.addons["cycles"].preferences
for kind in ("OPTIX", "CUDA"):
    try:
        prefs.compute_device_type = kind
        prefs.get_devices()
        for d in prefs.devices:
            d.use = d.type == kind
        scene.cycles.device = "GPU"
        break
    except TypeError:
        continue
scene.cycles.samples = 48 if ESSAI else 256
scene.cycles.use_denoising = True
scene.cycles.max_bounces = 8
scene.render.film_transparent = True
scene.render.use_persistent_data = True  # garde la scène sur la carte graphique d'une pose à l'autre
scene.render.image_settings.color_mode = "RGBA"
scene.view_settings.view_transform = "Standard"
scene.view_settings.look = "Medium High Contrast"


def shoot(path, w, h, wide, aim, elev):
    dist = wide / 2 / math.tan(cam.data.angle / 2) * (1 if w >= h else h / w)
    e = math.radians(elev)
    cam.location = (0, -dist * math.cos(e), aim + dist * math.sin(e))
    cam.rotation_euler = (V((0, 0, aim)) - cam.location).to_track_quat("-Z", "Y").to_euler()
    scene.render.resolution_x, scene.render.resolution_y, scene.render.filepath = w, h, path
    bpy.ops.render.render(write_still=True)


def glows(on_):
    for m in bpy.data.materials:
        if "glow" in m:
            m.node_tree.nodes["Principled BSDF"].inputs["Emission Strength"].default_value = m["glow"] if on_ else 0


def pose(lid, wings, angle):
    lid.rotation_euler.x = -math.radians(angle)
    for w, s in wings:  # repliées contre le coffre fermé, grandes ouvertes à la fin
        w.rotation_euler = (0, s * math.radians(-24 + 24 * angle / 104), s * math.radians(-28 + 26 * angle / 104))


wanted, vues = option("--only", list(COFFRES)), option("--vues", ["affiche", "planche"])
for name in wanted:
    draw, color, affiche, planche = COFFRES[name]
    before = set(bpy.data.objects)
    root, lid, wings = draw()
    # lumière du dedans : une nappe et une lampe au ras du bord
    lamp = bpy.data.lights.new("dedans", "AREA")
    lamp.shape, lamp.size, lamp.size_y = "RECTANGLE", 1.9, 1.1
    lampe = bpy.data.objects.new("dedans", lamp)
    scene.collection.objects.link(lampe)
    lampe.location, lampe.rotation_euler, lampe.parent = (0, 0, 0.72), (math.pi, 0, 0), root
    mat = material("Lueur", "ffffff", glow=6)
    on(root)
    nappe = box((0, 0, 0.7), (2.05, 1.2, 0.02), mat, 0)
    mat.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0, 0, 0, 1)
    size = 512
    if "affiche" in vues:
        root.rotation_euler.z = math.radians(-27)
        pose(lid, wings, 8)
        lamp.energy, lamp.color = 260, rgb(color)[:3]
        em = mat.node_tree.nodes["Principled BSDF"].inputs["Emission Color"]
        em.default_value = rgb(color)
        shoot(os.path.join(SORTIE, f"{name}_affiche.png"), *((616, 440) if ESSAI else (1232, 880)), affiche[0], affiche[1], 15)
    if "planche" in vues:
        root.rotation_euler.z = math.radians(-16)
        em = mat.node_tree.nodes["Principled BSDF"].inputs["Emission Color"]
        em.default_value, lamp.color = (1, 1, 1, 1), (1, 1, 1)
        for i, angle in enumerate(POSES):
            pose(lid, wings, angle)
            for kind in ("coffre", "lumiere"):
                seul = kind == "lumiere"
                glows(not seul)
                mat.node_tree.nodes["Principled BSDF"].inputs["Emission Strength"].default_value = 6 if seul else 0
                lamp.energy, back.inputs[1].default_value = (120 if seul else 0), (0 if seul else 0.75)
                for o in STUDIO:
                    o.hide_render = seul
                nappe.hide_render = not seul
                scene.cycles.samples = 48 if ESSAI or seul else 160
                shoot(os.path.join(SORTIE, f"{name}_{i}_{kind}.png"), size, size, planche[0], planche[1], 14)
        glows(True)
        back.inputs[1].default_value = 0.75
        for o in STUDIO:
            o.hide_render = False
    for o in set(bpy.data.objects) - before:
        bpy.data.objects.remove(o)
    print("FAIT", name)
