# Sommet du parcours du ciel : l'île flottante et le grand coffre à ouvrir (le légendaire de la boutique : ivoire, or, couronne, ailes).
#   blender -b -P blender/sommet.py -- <dossier de travail> [--preview [--ouvert]]
# Écrit blender/sommet.fbx. Posé par blender/parcours_sommet.luau, animé par Controllers/SkyChest.
# 1 unité = 1 stud, avant vers -Y. Une couleur par maillage : Sommet_<Morceau><Couleur>. Dessus de l'île à z = 0 ; les
# morceaux du coffre et le cristal ont leur origine au sol (coffre) ou sur la charnière (couvercle, ailes).
import math
import os
import random
import sys

ICI = os.path.dirname(os.path.abspath(__file__))
source = open(os.path.join(ICI, "../art/coffres/coffres.py"), encoding="utf8").read()
exec(source.split('\nworld = bpy.data.worlds.new("w")')[0])  # formes et dessin du coffre, sans les rendus

GROS = 3.2  # agrandissement du coffre
R = 11  # rayon de l'île

# Moins de facettes que pour une image : biseaux simples, tubes et tours plus sobres.
_add, _lathe, _tube, _curve = add, lathe, tube, curve
add = lambda bm, mat, m=None, bevel=0.0, smooth=True, segs=1: _add(bm, mat, m, bevel, smooth, 1)  # noqa: E731
lathe = lambda prof, mat, m=None, segs=40, bevel=0.0, smooth=True: _lathe(prof, mat, m, min(segs, 48 if segs > 40 else 14), bevel, smooth)  # noqa: E731
tube = lambda pts, r0, r1, mat, m=None, segs=12: _tube(pts, r0, r1, mat, m, min(segs, 7))  # noqa: E731
curve = lambda pts, k=6: _curve(pts, min(k, 4) if k > 3 else 1)  # noqa: E731
_arc, _slab, _gem = arc, slab, gem
arc = lambda d, h, n=24, k=1.0, z=0.0: _arc(d, h, min(n, 16), k, z)  # noqa: E731
slab = lambda contour, ep, mat, m=None, bevel=0.0, smooth=True: _slab(contour, ep, mat, m, bevel if ep > 0.03 else 0, smooth)  # noqa: E731


def gem(r, h, mat, m, sides=8, crown=0.55):
    o = _gem(r, h, mat, m, sides, crown)
    o.modifiers.clear()
    return o


def ball(c, r, mat, flat=1.0, m=None):
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=8, v_segments=5, radius=r)
    return add(bm, mat, at(*c) @ (m or Matrix()) @ Matrix.Diagonal((1, 1, flat, 1)))


def anneau(r0, r1, z0, z1, mat, segs=48, bevel=0.0):
    """Anneau plein à section rectangulaire."""
    bm = bmesh.new()
    tour = [[bm.verts.new((r * math.cos(2 * math.pi * i / segs), r * math.sin(2 * math.pi * i / segs), z)) for r, z in ((r0, z0), (r1, z0), (r1, z1), (r0, z1))] for i in range(segs)]
    for a, b in zip(tour, tour[1:] + tour[:1]):
        for i in range(4):
            bm.faces.new((a[i], a[(i + 1) % 4], b[(i + 1) % 4], b[i]))
    return add(bm, mat, None, bevel)


def eclat(p, h, r, tilt, turn, mat, s=6, sens=1):
    """Cristal taillé, planté en p, penché de tilt vers turn (degrés)."""
    ring = lambda k, z: [(r * k * math.cos(2 * math.pi * i / s), r * k * math.sin(2 * math.pi * i / s), sens * z) for i in range(s)]  # noqa: E731
    return loft([ring(0.7, 0), ring(1, h * 0.6), [(x * 0.06 + r * 0.15, y * 0.06, z) for x, y, z in ring(1, h)]], mat, at(*p) @ rz(turn) @ ry(tilt), 0, False)


def ile():
    g = bpy.data.objects.new("ile", None)
    scene.collection.objects.link(g)
    on(g)
    marbre, or_, pierre, roche, ame, rune = (material(n, c) for n, c in (("Marble", "e9e2f7"), ("Gold", "f2c14e"), ("Stone", "4b3a78"), ("Rock", "33206b"), ("Amethyst", "9a4dff"), ("Rune", "c58bff")))
    lathe([(-1.5, 0), (-1.5, R - 0.9), (-1.1, R - 0.1), (-0.3, R), (0, R - 0.25), (0, 0)], marbre, None, 48, 0, False)
    anneau(R - 0.3, R + 0.22, -0.95, -0.45, or_)
    anneau(8.0, 8.35, -0.1, 0.07, or_)
    anneau(9.35, 9.55, -0.1, 0.05, rune)
    for i in range(20):  # losanges de lumière entre les deux anneaux
        a = 2 * math.pi * (i + 0.5) / 20
        c = V((8.85 * math.cos(a), 8.85 * math.sin(a), 0))
        u, v = V((math.cos(a), math.sin(a), 0)), V((-math.sin(a), math.cos(a), 0))
        k = 1.5 if i % 4 == 0 else 1
        loft([[tuple(c + d + V((0, 0, z))) for d in (u * 0.3 * k, v * 0.17 * k, u * -0.3 * k, v * -0.17 * k)] for z in (-0.1, 0.06)], rune, None, 0, False)
    # l'estrade du coffre : deux marches à huit pans, bord d'or
    for r, z in ((6.2, 0.55), (5.2, 1.1)):
        huit = lambda k, h: [((r + k) * math.cos(math.pi / 8 + math.pi / 4 * i), (r + k) * math.sin(math.pi / 8 + math.pi / 4 * i), h) for i in range(8)]  # noqa: E731, B023
        loft([huit(0, z - 0.6), huit(0, z - 0.16)], pierre, None, 0, False)
        loft([huit(0.14, z - 0.16), huit(0.14, z - 0.03), huit(0, z)], or_, None, 0, False)
        loft([huit(-0.35, z), huit(-0.35, z + 0.02)], pierre, None, 0, False)
    # dessous : roche taillée en pointe, cristaux pendus
    rng = random.Random(9)
    n, anneaux = 18, []
    for z, k in ((-1.3, 0.93), (-2.6, 1.0), (-4.4, 0.83), (-6.6, 0.6), (-9.2, 0.37), (-12, 0.17), (-15, 0.03)):
        anneaux.append([((R * k * rng.uniform(0.86, 1.08)) * math.cos(2 * math.pi * i / n), (R * k * rng.uniform(0.86, 1.08)) * math.sin(2 * math.pi * i / n), z + rng.uniform(-0.5, 0.5) * (k < 0.95)) for i in range(n)])
    bm = bmesh.new()
    vs = [[bm.verts.new(p) for p in a] for a in anneaux]
    for a, b in zip(vs, vs[1:]):
        for i in range(n):
            j = (i + 1) % n
            q = (a[i], a[j], b[j], b[i])
            for t in ((0, 1, 2), (0, 2, 3)) if rng.random() < 0.5 else ((0, 1, 3), (1, 2, 3)):
                bm.faces.new([q[c] for c in t])
    bm.faces.new(vs[0][::-1])
    bm.faces.new(vs[-1])
    add(bm, roche, None, 0, False)
    for i in range(13):
        a, k = 360 * i / 13 + rng.uniform(-9, 9), rng.uniform(0.35, 0.8)
        x, y = R * k * math.cos(math.radians(a)), R * k * math.sin(math.radians(a))
        eclat((x, y, -3.2 - 7.5 * (0.8 - k)), rng.uniform(3, 6.5), rng.uniform(0.5, 0.95), rng.uniform(-32, -12), a, ame, 6, -1)
    return g


def cristal():
    """La gerbe d'améthystes qui pousse à chaque coup (hauteur 9)."""
    g = bpy.data.objects.new("cristal", None)
    scene.collection.objects.link(g)
    on(g)
    ame, coeur = material("Violet", "9a4dff"), material("Light", "f0d8ff")
    for h, r, tilt, turn in ((9, 1.0, 3, 0), (6.4, 0.75, 20, 40), (5.6, 0.7, 24, 165), (4.6, 0.62, 30, 280), (3.2, 0.5, 42, 100), (2.8, 0.45, 46, 225), (2.6, 0.42, 48, 335)):
        eclat((0, 0, -0.5), h + 0.5, r, tilt, turn, ame)
    for h, r, tilt, turn in ((3.6, 0.3, 14, 100), (3.0, 0.28, 18, 230), (2.4, 0.24, 34, 5)):
        eclat((0.5 * math.cos(math.radians(turn)), 0.5 * math.sin(math.radians(turn)), -0.3), h, r, tilt, turn, coeur)
    return g


racine, lid, ailes = legendary()
corps = next(o for o in racine.children if o.name == "Legendary_body")
morceaux = {"Chest": (corps, racine, GROS), "Lid": (lid, lid, GROS)}
for aile, s in ailes:  # s = 1 : du côté +X
    morceaux["WingRight" if s > 0 else "WingLeft"] = (aile, aile, GROS)
bpy.context.view_layer.update()
CHARNIERE = {nom: g.matrix_world.translation * GROS for nom, (g, _, _) in morceaux.items()}
dans_ailes = {o for aile, _ in ailes for o in aile.children_recursive}
g = ile()
morceaux["Island"] = (g, g, 1)
g = cristal()
morceaux["Spire"] = (g, g, 1)

bpy.context.view_layer.update()
dep = bpy.context.evaluated_depsgraph_get()
sortie, total = [], {}
for nom, (groupe, repere, k) in morceaux.items():
    par = {}
    base = Matrix.Scale(k, 4) @ repere.matrix_world.inverted()
    for o in groupe.children_recursive:
        if o.type != "MESH" or nom == "Chest" and o in dans_ailes:
            continue
        ev = o.evaluated_get(dep)
        me = bpy.data.meshes.new_from_object(ev)
        me.transform(base @ o.matrix_world)
        par.setdefault(o.data.materials[0].name.split(".")[0], []).append(me)
    for couleur, meshes in par.items():
        bm = bmesh.new()
        for me in meshes:
            bm.from_mesh(me)
        bmesh.ops.triangulate(bm, faces=bm.faces)
        bmesh.ops.dissolve_degenerate(bm, edges=bm.edges, dist=0.002)
        me = bpy.data.meshes.new(f"Sommet_{nom}{'Inside' if couleur == 'InsideRed' else couleur}")
        bm.to_mesh(me)
        bm.free()
        me.materials.clear()
        me.materials.append(meshes[0].materials[0])
        lisse = couleur in ("Gold", "GoldDeep", "Ivory")
        if lisse:
            me.shade_smooth()
            me.set_sharp_from_angle(angle=math.radians(38))
        else:
            me.shade_flat()
        o = bpy.data.objects.new(me.name, me)
        scene.collection.objects.link(o)
        sortie.append(o)
        total[nom] = total.get(nom, 0) + len(me.polygons)
        co = [v.co for v in me.vertices]
        lo, hi = [min(c[i] for c in co) for i in range(3)], [max(c[i] for c in co) for i in range(3)]
        # centre de la boîte, avant vers -Z comme dans Roblox : (x, z, y)
        print("MESH", me.name, "tri", len(me.polygons), "taille", [round(hi[i] - lo[i], 3) for i in (0, 2, 1)], "centre", [round(v, 3) for v in ((lo[0] + hi[0]) / 2, (lo[2] + hi[2]) / 2, (lo[1] + hi[1]) / 2)])
print("TOTAL", total, "charnières", {nom: [round(v, 3) for v in c] for nom, c in CHARNIERE.items()})

for o in list(bpy.data.objects):
    if o not in sortie:
        bpy.data.objects.remove(o)
bpy.ops.object.select_all(action="SELECT")
bpy.ops.export_scene.fbx(filepath=os.path.join(ICI, "sommet.fbx"), use_selection=True, object_types={"MESH"}, mesh_smooth_type="FACE", add_leaf_bones=False, bake_anim=False)

if "--preview" in argv:
    OUVERT = 112 if "--ouvert" in argv else 0  # couvercle levé, ailes dépliées
    for o in sortie:
        if "_Lid" in o.name:
            o.location = CHARNIERE["Lid"] + V((0, 0, 1.12))
            o.rotation_euler.x = -math.radians(OUVERT)
        elif "_Wing" in o.name:  # mêmes angles que Controllers/SkyChest
            cote, u = 1 if "Right" in o.name else -1, 1 - OUVERT / 112
            o.location = CHARNIERE[o.name.split("_")[1][: 9 if cote > 0 else 8]] + V((0, 0, 1.12))
            o.rotation_euler = (0, cote * math.radians(-24 * u), cote * math.radians(-28 * u))
        elif "_Chest" in o.name:
            o.location.z = 1.12
        elif "_Spire" in o.name:
            a = math.radians(54)
            o.location = (9.4 * math.cos(a), 9.4 * math.sin(a), 0)
    scene.render.engine = "BLENDER_EEVEE"
    w = bpy.data.worlds.new("w")
    scene.world = w
    w.use_nodes = True
    w.node_tree.nodes["Background"].inputs[0].default_value = (0.35, 0.45, 0.75, 1)
    s = bpy.data.objects.new("s", bpy.data.lights.new("s", "SUN"))
    s.data.energy, s.rotation_euler = 3, (math.radians(50), 0, math.radians(-35))
    scene.collection.objects.link(s)
    c = bpy.data.objects.new("c", bpy.data.cameras.new("c"))
    scene.collection.objects.link(c)
    scene.camera = c
    scene.render.resolution_x, scene.render.resolution_y = 900, 640
    for i, (p, vers) in enumerate((((20, -34, 13), (0, 0, -1)), ((7, -15, 7), (0, 0, 4.5)))):
        c.location = p
        c.rotation_euler = (V(vers) - V(p)).to_track_quat("-Z", "Y").to_euler()
        scene.render.filepath = os.path.join(SORTIE, f"sommet_{OUVERT}_{i}.png")
        bpy.ops.render.render(write_still=True)
