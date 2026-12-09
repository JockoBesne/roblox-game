# Décor des arènes Forêt et Néon (issue #26). Génère blender/decor.fbx : maillages nommés <Theme>_<Objet>.
# Relancer : blender -b -P blender/decor.py            (aperçu en plus : ... -- --preview chemin.png)
# Ensuite dans Studio : File › Import 3D de blender/decor.fbx, puis blender/decor.luau dans la barre de commande.
# Règles : facettes plates (style low-poly, léger sur mobile), une couleur par maillage (la Color de la MeshPart),
# le bas de chaque objet à z = 0 pour le poser au sol. Les tailles finales sont réglées dans decor.luau.
import math
import os
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector, noise

HERE = os.path.dirname(os.path.abspath(__file__))


def finish(name: str, bm: bmesh.types.BMesh, color: str, recenter: bool = True) -> bpy.types.Object:
    if recenter:
        lo_z = min(v.co.z for v in bm.verts)
        cx = sum(v.co.x for v in bm.verts) / len(bm.verts)
        cy = sum(v.co.y for v in bm.verts) / len(bm.verts)
        for v in bm.verts:
            v.co -= Vector((cx, cy, lo_z))
    else:
        # Studio place la MeshPart au centre de sa boîte : decor.luau a besoin de ce centre (axes Blender).
        lo = [min(v.co[i] for v in bm.verts) for i in range(3)]
        hi = [max(v.co[i] for v in bm.verts) for i in range(3)]
        print(name, "centre:", [round((a + b) / 2, 2) for a, b in zip(lo, hi)],
              "taille:", [round(b - a, 2) for a, b in zip(lo, hi)])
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
    print(name, "triangles:", sum(len(p.vertices) - 2 for p in mesh.polygons))
    return obj


def blob(name: str, sub: int, amp: float, freq: float, squash: Vector, seed: float, color: str):
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=sub, radius=1)
    for v in bm.verts:
        d = v.co.normalized()
        r = 1 + amp * noise.noise(d * freq + Vector((seed, 0, 0)))
        v.co = Vector((d.x * squash.x, d.y * squash.y, d.z * squash.z)) * r
    return finish(name, bm, color)


def tube(name: str, path, radii, sides: int, color: str):
    """Tronc ou racine : anneaux de `sides` sommets le long de `path`, rayon `radii[i]`."""
    bm = bmesh.new()
    rings = []
    for i, (p, r) in enumerate(zip(path, radii)):
        p = Vector(p)
        t = (Vector(path[min(i + 1, len(path) - 1)]) - Vector(path[max(i - 1, 0)])).normalized()
        side = t.cross(Vector((0, 0, 1)) if abs(t.z) < 0.9 else Vector((1, 0, 0))).normalized()
        up = side.cross(t)
        ring = []
        for k in range(sides):
            a = math.tau * k / sides
            wob = 1 + 0.12 * noise.noise(p * 0.8 + Vector((k, 0, 0)))
            ring.append(bm.verts.new(p + (side * math.cos(a) + up * math.sin(a)) * r * wob))
        rings.append(ring)
    for a, b in zip(rings, rings[1:]):
        for k in range(sides):
            bm.faces.new((a[k], a[(k + 1) % sides], b[(k + 1) % sides], b[k]))
    bm.faces.new(list(reversed(rings[0])))
    bm.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return finish(name, bm, color)


def tree_trunk():
    # Tronc tordu qui s'évase en racines à la base (8 côtés).
    n = 8
    path = [(0.35 * math.sin(i * 0.7), 0.25 * math.sin(i * 0.5), i * 1.6) for i in range(n)]
    radii = [1.9, 1.15, 0.95, 0.85, 0.75, 0.65, 0.55, 0.45]
    return tube("Forest_TreeTrunk", path, radii, 8, "5A3D2B")


def mushroom_stem():
    path = [(0, 0, 0), (0.1, 0, 1.2), (0.25, 0, 2.4), (0.3, 0, 3.2)]
    return tube("Forest_MushroomStem", path, [0.75, 0.55, 0.5, 0.55], 8, "E8DCC4")


def mushroom_cap():
    # Chapeau bombé : demi-sphère aplatie, bord retourné vers le bas.
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=12, v_segments=6, radius=1)
    for v in bm.verts:
        d = v.co.normalized()
        z = max(d.z, -0.25)
        v.co = Vector((d.x * 2, d.y * 2, z * 1.1))
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-4)
    return finish("Forest_MushroomCap", bm, "2FD6C8")


def root_arch():
    # Grosse racine qui enjambe le haut du muret : arc de 10 studs de large, 4 de haut.
    path = [(-5 + i, 0, 4 * math.sin(math.pi * i / 10) - 0.3) for i in range(11)]
    radii = [0.9, 0.8, 0.7, 0.6, 0.55, 0.5, 0.55, 0.6, 0.7, 0.8, 0.9]
    return tube("Forest_Root", path, radii, 6, "4A3324")


def neon_ring():
    # Anneau holographique qui flotte au-dessus de l'arène (Neon). 32 x 4 : léger.
    bm = bmesh.new()
    seg, sides, big, small = 32, 4, 10.0, 0.35
    rings = []
    for i in range(seg):
        a = math.tau * i / seg
        c = Vector((math.cos(a), math.sin(a), 0))
        rings.append([bm.verts.new(c * (big + small * math.cos(math.tau * k / sides + math.pi / 4))
                                   + Vector((0, 0, small * math.sin(math.tau * k / sides + math.pi / 4))))
                      for k in range(sides)])
    for i in range(seg):
        a, b = rings[i], rings[(i + 1) % seg]
        for k in range(sides):
            bm.faces.new((a[k], b[k], b[(k + 1) % sides], a[(k + 1) % sides]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return finish("Neon_Ring", bm, "00E5FF")


CITY_BOTTOM = -400.0  # bas des tours, noyé dans le brouillard
# Salle d'attente (Roblox x -45..45, z -195..-125, sol à y 0) en axes Blender (y = -z), avec 30 studs de marge.
LOBBY = (-75, 75, 95, 225)


def box(bm, lo: Vector, hi: Vector):
    """Pavé sans face du dessous (jamais vue) : 10 triangles."""
    v = [bm.verts.new((x, y, z)) for z in (lo.z, hi.z) for y in (lo.y, hi.y) for x in (lo.x, hi.x)]
    for f in ((4, 5, 7, 6), (0, 1, 5, 4), (1, 3, 7, 5), (3, 2, 6, 7), (2, 0, 4, 6)):
        bm.faces.new([v[i] for i in f])


def skyline():
    """Ville futuriste autour du gratte-ciel de l'arène : 3 maillages dans le même repère (toit = z 0).
    Neon_City (tours sombres), Neon_CityCyan et Neon_CityViolet (bandes de fenêtres, matière Neon).
    Les tours vont par paires opposées (p et -p), sauf celles qui traverseraient la salle d'attente.
    Moitié des toits sous l'arène (vus d'en haut depuis la tribune), moitié au-dessus (vus du terrain, par-dessus le muret)."""
    import random
    rnd = random.Random(7)
    towers, lights = bmesh.new(), [bmesh.new(), bmesh.new()]
    for i in range(24):
        a = math.tau * i / 24 + rnd.uniform(-0.1, 0.1)
        dist = rnd.uniform(170, 480)
        w, d = rnd.uniform(24, 60), rnd.uniform(24, 60)
        top = rnd.uniform(-120, -20) if rnd.random() < 0.45 else rnd.uniform(40, 160)
        bands = rnd.randint(3, 7)
        color = rnd.randint(0, 1)
        for sign in (1, -1):
            c = Vector((math.cos(a), math.sin(a), 0)) * dist * sign
            lo, hi = Vector((c.x - w / 2, c.y - d / 2, CITY_BOTTOM)), Vector((c.x + w / 2, c.y + d / 2, top))
            if top > -15 and hi.x > LOBBY[0] and lo.x < LOBBY[1] and hi.y > LOBBY[2] and lo.y < LOBBY[3]:
                continue
            box(towers, lo, hi)
            if rnd.random() < 0.5:  # étage en retrait avec une flèche
                box(towers, Vector((c.x - w / 4, c.y - d / 4, top)), Vector((c.x + w / 4, c.y + d / 4, top + 25)))
            for b in range(bands):
                z = top - 6 - b * 14
                g = Vector((0.6, 0.6, 0))
                box(lights[color], Vector((lo.x, lo.y, z - 0.8)) - g, Vector((hi.x, hi.y, z + 0.8)) + g)
    return [
        finish("Neon_City", towers, "141826", recenter=False),
        finish("Neon_CityCyan", lights[0], "00E5FF", recenter=False),
        finish("Neon_CityViolet", lights[1], "9D4DFF", recenter=False),
    ]


def srgb(hexa: str):
    def lin(c):
        c /= 255
        return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4
    return tuple(lin(int(hexa[i:i + 2], 16)) for i in (0, 2, 4)) + (1.0,)


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    objs = [
        tree_trunk(),
        blob("Forest_TreeCrown", 2, 0.25, 1.3, Vector((5, 5, 4)), 0.0, "3E7A3A"),
        mushroom_stem(),
        mushroom_cap(),
        blob("Forest_Rock", 2, 0.3, 1.1, Vector((2.2, 1.8, 1.3)), 3.0, "7C7F74"),
        root_arch(),
        neon_ring(),
    ]
    city = skyline()
    bpy.ops.export_scene.fbx(filepath=os.path.join(HERE, "decor.fbx"), object_types={"MESH"},
                             use_mesh_modifiers=False, bake_space_transform=True, path_mode="STRIP")
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    if "--preview" in argv:
        path = argv[argv.index("--preview") + 1]
        preview_city(city, path.replace(".png", "_ville.png"))
        preview(objs, path)


def preview_city(city, path):
    # Vue depuis la tribune (rayon 85, hauteur 25), vers l'horizon.
    scene = bpy.context.scene
    for o in bpy.data.objects:
        o.hide_render = o not in city
    bpy.ops.mesh.primitive_cylinder_add(vertices=24, radius=75, depth=400, location=(0, 0, -200))
    roof = bpy.context.object
    cam = bpy.data.objects.new("camCity", bpy.data.cameras.new("camCity"))
    cam.location = (0, -85, 25)
    cam.rotation_euler = (math.radians(80), 0, 0)
    cam.data.lens = 18
    scene.collection.objects.link(cam)
    scene.camera = cam
    scene.render.engine = "BLENDER_WORKBENCH"
    scene.display.shading.color_type = "MATERIAL"
    scene.render.resolution_x, scene.render.resolution_y = 1400, 700
    scene.render.filepath = path
    bpy.ops.render.render(write_still=True)
    for o in bpy.data.objects:
        o.hide_render = o in city or o is roof


def preview(objs, path):
    scene = bpy.context.scene
    x = 0.0
    for o in objs:
        w = o.dimensions.x
        o.location = (x + w / 2, 0, 0)
        x += w + 2
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    cam.data.type = "ORTHO"
    cam.data.ortho_scale = x + 4
    cam.location = (x / 2, -60, 12)
    cam.rotation_euler = (math.radians(82), 0, 0)
    scene.collection.objects.link(cam)
    scene.camera = cam
    scene.render.engine = "BLENDER_WORKBENCH"
    scene.display.shading.color_type = "MATERIAL"
    scene.display.shading.light = "STUDIO"
    scene.display.shading.show_shadows = True
    scene.render.resolution_x, scene.render.resolution_y = 1400, 500
    scene.render.filepath = path
    bpy.ops.render.render(write_still=True)


main()
