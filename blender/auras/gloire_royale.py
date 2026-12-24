"""Gloire de la King's Aura, derrière la tête et les épaules : lames d'or de la couronne en soleil, anneaux d'or et rubis, rendus en 3D.
Se répète tous les 60 degrés (rotation sans saut) ; le centre reste vide, le corps le cache.
Usage : blender -b --factory-startup -P gloire_royale.py -- brut.png   puis   python gloire_royale.py brut.png sortie.png"""
import math
import sys

def rendre(sortie):
    import bpy
    from mathutils import Vector
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene

    def matiere(nom, couleur, metal, rugosite, lueur=0.0):
        m = bpy.data.materials.new(nom)
        m.use_nodes = True
        b = m.node_tree.nodes["Principled BSDF"]
        c = [(int(couleur[i:i + 2], 16) / 255) ** 2.2 for i in (0, 2, 4)] + [1]
        b.inputs["Base Color"].default_value, b.inputs["Metallic"].default_value, b.inputs["Roughness"].default_value = c, metal, rugosite
        b.inputs["Emission Color"].default_value, b.inputs["Emission Strength"].default_value = c, lueur
        return m
    OR, SOMBRE = matiere("Or", "f0a828", .85, .24, .16), matiere("Sombre", "2a0a10", .7, .3, .05)
    BRAISE, RUBIS = matiere("Braise", "ff1428", 0, .3, 1.6), matiere("Rubis", "c00820", .1, .08, .5)

    def objet(nom, v, f, m, a):
        g = bpy.data.meshes.new(nom)
        g.from_pydata(v, [], f)
        g.materials.append(m)
        o = bpy.data.objects.new(nom, g)
        o.rotation_euler.z = -math.radians(a)
        sc.collection.objects.link(o)

    def lame(a, r, h, large, m, epais=.05, z=0.0, n=24):
        """Lame de la couronne, couchée face à nous : ventrue puis effilée, avec une arête au milieu."""
        v, f = [], []
        for k in range(n + 1):
            t = k / n
            l = large * (1 - t) ** .8 * (.72 + .56 * math.sin(math.pi * min(1, t * 1.6 + .15)))
            v += [(-l, r + h * t, z), (0, r + h * t, z + epais * (1 - t * .7)), (l, r + h * t, z)]
            if k:
                b = 3 * k
                f += [(b - 3, b - 2, b + 1, b), (b - 2, b - 1, b + 2, b + 1)]
        objet("Lame", v, f, m, a)

    def tore(r, e, m, z=0.0):
        bpy.ops.mesh.primitive_torus_add(major_radius=r, minor_radius=e, major_segments=192, minor_segments=16, location=(0, 0, z))
        bpy.context.object.data.materials.append(m)
        bpy.ops.object.shade_smooth()

    def gemme(a, r, l, h, m, z=.03):
        v = [Vector((0, r, z + .05))] + [Vector((l * math.sin(q), r + h * math.cos(q), z)) for q in [n * math.pi / 4 for n in range(8)]]
        objet("Gemme", v, [(0, 1 + n, 1 + (n + 1) % 8) for n in range(8)], m, a)

    for i in range(6):
        a = i * 60
        lame(a, .47, .50, .062, OR)  # six grandes lames, fendues de braise comme la couronne
        lame(a, .50, .36, .040, SOMBRE, .05, .012)
        lame(a, .52, .25, .012, BRAISE, .05, .03)
        lame(a + 30, .47, .36, .046, OR)
        lame(a + 30, .49, .25, .026, SOMBRE, .05, .010)
        for s in (-1, 1):
            lame(a + 15 * s, .47, .25, .026, OR)
            lame(a + 7.5 * s, .47, .13, .013, OR, .03)
            lame(a + 22.5 * s, .47, .13, .013, OR, .03)
        gemme(a, .435, .030, .042, RUBIS)
        gemme(a + 30, .435, .020, .028, RUBIS)
        for s in range(1, 6):  # perles d'or entre les rubis
            if s != 3:
                bpy.ops.mesh.primitive_uv_sphere_add(radius=.0105, location=(.435 * math.sin(math.radians(a + s * 10 - 0)), .435 * math.cos(math.radians(a + s * 10)), .02), segments=12, ring_count=8)
                bpy.context.object.data.materials.append(OR)
    for r, e in ((.475, .011), (.395, .008), (.375, .003)):
        tore(r, e, OR, .01)
    bpy.ops.mesh.primitive_circle_add(vertices=8, radius=.001)  # rien : garde la scène valide si tout est décalé
    cam = bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam"))
    sc.collection.objects.link(cam)
    cam.location, cam.data.type, cam.data.ortho_scale = (0, 0, 5), "ORTHO", 2.08
    sc.camera = cam
    # lumières en couronne, identiques tous les 60 degrés : l'éclairage ne trahit pas la rotation
    for i in range(6):
        q = math.radians(i * 60 + 18)
        l = bpy.data.objects.new("L", bpy.data.lights.new("L", "AREA"))
        l.data.energy, l.data.size, l.data.color = 26, .7, (1, .9, .74)
        l.location = (2.2 * math.sin(q), 2.2 * math.cos(q), 1.5)
        l.rotation_euler = (-Vector(l.location)).to_track_quat("-Z", "Y").to_euler()
        sc.collection.objects.link(l)
    w = bpy.data.worlds.new("W")
    sc.world = w
    w.use_nodes = True
    w.node_tree.nodes["Background"].inputs[0].default_value = (.60, .46, .34, 1)
    w.node_tree.nodes["Background"].inputs[1].default_value = .55
    sc.render.engine, sc.cycles.samples, sc.cycles.use_denoising = "CYCLES", 32, True
    sc.render.resolution_x = sc.render.resolution_y = 1024
    sc.render.film_transparent = True
    sc.view_settings.view_transform = "Standard"
    sc.render.image_settings.file_format, sc.render.image_settings.color_mode = "PNG", "RGBA"
    sc.render.filepath = sortie
    bpy.ops.render.render(write_still=True)

if "--" in sys.argv:
    rendre(sys.argv[-1])
else:
    from PIL import Image, ImageChops, ImageFilter
    im = Image.open(sys.argv[1]).convert("RGBA")
    N = im.width
    a = im.getchannel("A")
    # lueur d'or autour des lames, sous le métal
    lueur = ImageChops.lighter(a.filter(ImageFilter.GaussianBlur(9)).point(lambda v: round(v * .55)), a.filter(ImageFilter.GaussianBlur(26)).point(lambda v: round(v * .45)))
    fond = Image.merge("RGBA", [Image.new("L", (N, N), v) for v in (255, 150, 40)] + [lueur])
    fond.alpha_composite(im)
    al = fond.getchannel("A")
    assert max(al.crop(b).getextrema()[1] for b in ((0, 0, N, 2), (0, N - 2, N, N), (0, 0, 2, N), (N - 2, 0, N, N))) < 12, "touche le bord"
    f = ImageFilter.GaussianBlur(5)
    ecart = ImageChops.difference(al.filter(f), al.rotate(60, Image.BICUBIC).filter(f)).getextrema()[1]
    assert ecart < 30, f"ne se répète pas tous les 60 degrés (écart {ecart})"
    fond.save(sys.argv[2])
    print(sys.argv[2], fond.size, "écart", ecart)
