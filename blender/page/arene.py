"""Monte dans Blender une arène relevée dans Studio (arenes.json) : vraies pièces, vraies couleurs. 1 unité = 1 stud, Z en haut."""
import json
import math
from collections import defaultdict

import bpy
import numpy as np
from mathutils import Matrix

DATA = {}
C = Matrix(((1, 0, 0), (0, 0, -1), (0, 1, 0)))  # Roblox (x, y, z) → Blender (x, -z, y)


def lire(chemin):
    DATA.update(json.load(open(chemin)))
    for m in DATA["meshes"]:
        m["v"] = np.array(m["v"], np.float32).reshape(-1, 3)
        m["f"] = np.array(m["f"], np.int32).reshape(-1, 3)


def hexa(h, a=1.0):
    r = [int(h[i : i + 2], 16) / 255 for i in (0, 2, 4)]
    return tuple(c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4 for c in r) + (a,)


def matiere(nom, couleur, sorte="SmoothPlastic", transp=0.0, force=None):
    cle = f"{nom}|{couleur}|{sorte}|{transp:.2f}|{force}"
    if cle in bpy.data.materials:
        return bpy.data.materials[cle]
    m = bpy.data.materials.new(cle)
    m.use_nodes = True
    n, l = m.node_tree.nodes, m.node_tree.links
    b = n["Principled BSDF"]
    c = hexa(couleur)
    b.inputs["Base Color"].default_value = c
    rug, met = {"Metal": (0.32, 0.85), "CorrodedMetal": (0.6, 0.7), "Marble": (0.28, 0), "Glass": (0.05, 0), "Fabric": (0.95, 0)}.get(sorte, (0.45 if "Plastic" in sorte else 0.85, 0))
    b.inputs["Roughness"].default_value, b.inputs["Metallic"].default_value = rug, met
    if sorte == "Neon":
        b.inputs["Emission Color"].default_value = c
        b.inputs["Emission Strength"].default_value = 4.0 if force is None else force
    elif "Plastic" not in sorte and sorte != "Glass":
        ech, amp = {"Grass": (1.6, 0.35), "Sand": (2.5, 0.18), "Marble": (0.35, 0.16), "Wood": (0.8, 0.3), "WoodPlanks": (0.8, 0.3)}.get(sorte, (0.6, 0.3))
        geo, bruit, mix, bosse = n.new("ShaderNodeNewGeometry"), n.new("ShaderNodeTexNoise"), n.new("ShaderNodeMix"), n.new("ShaderNodeBump")
        bruit.inputs["Scale"].default_value, bruit.inputs["Detail"].default_value = ech, 8
        l.new(geo.outputs["Position"], bruit.inputs["Vector"])
        mix.data_type = "RGBA"
        mix.inputs[6].default_value = tuple(x * (1 - amp) ** 2 for x in c[:3]) + (1,)
        mix.inputs[7].default_value = tuple(min(1, x * (1 + amp)) for x in c[:3]) + (1,)
        l.new(bruit.outputs["Fac"], mix.inputs[0])
        l.new(mix.outputs[2], b.inputs["Base Color"])
        bosse.inputs["Strength"].default_value, bosse.inputs["Distance"].default_value = 0.35, 0.3
        l.new(bruit.outputs["Fac"], bosse.inputs["Height"])
        l.new(bosse.outputs["Normal"], b.inputs["Normal"])
    if transp > 0:
        b.inputs["Alpha"].default_value = 1 - transp
    return m


def _cube():
    v = np.array([[x, y, z] for x in (-0.5, 0.5) for y in (-0.5, 0.5) for z in (-0.5, 0.5)], np.float32)
    f = [(0, 1, 3), (0, 3, 2), (4, 6, 7), (4, 7, 5), (0, 4, 5), (0, 5, 1), (2, 3, 7), (2, 7, 6), (0, 2, 6), (0, 6, 4), (1, 5, 7), (1, 7, 3)]
    return v, np.array(f, np.int32)


def _cylindre(k=48):
    v, f = [(-0.5, 0, 0), (0.5, 0, 0)], []
    for i in range(k):
        a = 2 * math.pi * i / k
        v += [(-0.5, math.cos(a) / 2, math.sin(a) / 2), (0.5, math.cos(a) / 2, math.sin(a) / 2)]
        p, q = 2 + 2 * i, 2 + 2 * ((i + 1) % k)
        f += [(0, q, p), (1, p + 1, q + 1), (p, q, q + 1), (p, q + 1, p + 1)]
    return np.array(v, np.float32), np.array(f, np.int32)


def _boule(a=32, b=16):
    v = [(math.sin(math.pi * j / b) * math.cos(2 * math.pi * i / a) / 2, math.cos(math.pi * j / b) / 2, math.sin(math.pi * j / b) * math.sin(2 * math.pi * i / a) / 2) for j in range(b + 1) for i in range(a)]
    f = []
    for j in range(b):
        for i in range(a):
            p, q, r, s = j * a + i, j * a + (i + 1) % a, (j + 1) * a + i, (j + 1) * a + (i + 1) % a
            f += [(p, q, r), (q, s, r)]
    return np.array(v, np.float32), np.array(f, np.int32)


FORMES = {"Block": _cube(), "Cylinder": _cylindre(), "Ball": _boule()}


def geometrie(p):
    chemin, sorte, taille, cf, coul, mat, tr, im = p
    if sorte == "M":
        m = DATA["meshes"][im]
        v, f, e = m["v"], m["f"], np.array(taille) / np.maximum(np.array(m["ms"]), 1e-6)
    else:
        v, f = FORMES.get(sorte, FORMES["Block"])
        e = np.array(taille)
    R = np.array(cf[3:]).reshape(3, 3)
    return (v * e) @ R.T + np.array(cf[:3]), f


def objet(nom, v, f, mat, lisse=False):
    me = bpy.data.meshes.new(nom)
    v = np.stack([v[:, 0], -v[:, 2], v[:, 1]], 1)
    me.from_pydata(v.tolist(), [], f.tolist())
    me.materials.append(mat)
    if lisse:
        me.shade_smooth()
        me.set_sharp_from_angle(angle=math.radians(35))
    o = bpy.data.objects.new(nom, me)
    bpy.context.scene.collection.objects.link(o)
    return o


def monter(nom, sans=lambda p: False, neon=4.0):
    tas = defaultdict(list)
    for p in DATA["arenas"][nom]:
        if p[6] >= 0.98 or sans(p):
            continue
        tas[p[4], p[5], round(p[6], 1), p[1] in ("M", "Ball", "Cylinder")].append(p)
    for (coul, mat, tr, lisse), ps in tas.items():
        V, F, k = [], [], 0
        for p in ps:
            v, f = geometrie(p)
            V.append(v)
            F.append(f + k)
            k += len(v)
        if k:
            objet(f"{nom}_{mat}_{coul}", np.concatenate(V), np.concatenate(F), matiere("A", coul, mat, tr, neon if mat == "Neon" else None), lisse)


def lampes(nom, k=1.0):
    for s, x, y, z, coul, br, portee, lx, ly, lz in DATA["lights"][nom]:
        d = bpy.data.lights.new("L", "POINT")
        d.energy, d.color, d.shadow_soft_size = br * portee**2 * 2.5 * k, hexa(coul)[:3], 1.0
        o = bpy.data.objects.new("L", d)
        o.location = (x, -z, y)
        bpy.context.scene.collection.objects.link(o)


def balle(theme, sorte, lieu, taille=1.0, rot=None, rond=False):
    """Une vraie balle du jeu (toutes ses couleurs), à l'endroit voulu."""
    base = f"Arenas.{theme}.Ball{sorte}"
    ps = [p for p in DATA["assets"] if p[0] == base or p[0].startswith(base + ".")]
    centre = np.array(next(p for p in ps if p[0] == base)[3][:3])
    vide = bpy.data.objects.new(f"Balle{sorte}", None)
    bpy.context.scene.collection.objects.link(vide)
    for p in ps:
        v, f = geometrie(p)
        o = objet(p[0], v - centre, f, matiere("B", p[4], p[5], p[6], 6.0 if p[5] == "Neon" else None), True)
        o.parent = vide
        if rond:  # vue de très près : contour lissé
            o.modifiers.new("w", "WELD").merge_threshold = 0.002
            o.modifiers.new("s", "SUBSURF").render_levels = 2
    vide.location, vide.scale = lieu, (taille,) * 3
    if rot:
        vide.rotation_euler = rot
    return vide


def scene(l=1920, h=1080, ech=64):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    s = bpy.context.scene
    s.render.engine = "CYCLES"
    pr = bpy.context.preferences.addons["cycles"].preferences
    for t in ("OPTIX", "CUDA"):
        try:
            pr.compute_device_type = t
            pr.get_devices()
            for d in pr.devices:
                d.use = d.type == t
            s.cycles.device = "GPU"
            break
        except Exception:
            pass
    s.cycles.samples, s.cycles.use_denoising = ech, True
    s.render.resolution_x, s.render.resolution_y = l, h
    s.view_settings.view_transform = "Khronos PBR Neutral"
    s.render.image_settings.color_mode = "RGBA"
    return s


def ciel(bas, haut, force=1.0):
    w = bpy.data.worlds.new("Ciel")
    bpy.context.scene.world = w
    w.use_nodes = True
    n, l = w.node_tree.nodes, w.node_tree.links
    co, sep, rampe = n.new("ShaderNodeTexCoord"), n.new("ShaderNodeSeparateXYZ"), n.new("ShaderNodeValToRGB")
    l.new(co.outputs["Generated"], sep.inputs[0])
    l.new(sep.outputs["Z"], rampe.inputs[0])
    rampe.color_ramp.elements[0].color, rampe.color_ramp.elements[1].color = hexa(bas), hexa(haut)
    rampe.color_ramp.elements[1].position = 0.55
    l.new(rampe.outputs[0], n["Background"].inputs[0])
    n["Background"].inputs[1].default_value = force


def soleil(rot, force, coul="ffffff", doux=2.0):
    d = bpy.data.lights.new("Soleil", "SUN")
    d.energy, d.color, d.angle = force, hexa(coul)[:3], math.radians(doux)
    o = bpy.data.objects.new("Soleil", d)
    o.rotation_euler = [math.radians(a) for a in rot]
    bpy.context.scene.collection.objects.link(o)
    return o


def spot(lieu, vers, watts, coul, taille=3.0):
    from mathutils import Vector

    d = bpy.data.lights.new("Zone", "AREA")
    d.energy, d.color, d.size = watts, hexa(coul)[:3], taille
    o = bpy.data.objects.new("Zone", d)
    o.location = lieu
    o.rotation_euler = (Vector(vers) - Vector(lieu)).to_track_quat("-Z", "Y").to_euler()
    bpy.context.scene.collection.objects.link(o)
    return o


def camera(lieu, vers, champ=60, roulis=0):
    from mathutils import Vector

    c = bpy.data.cameras.new("Cam")
    c.lens_unit, c.angle = "FOV", math.radians(champ)
    c.clip_end = 5000
    o = bpy.data.objects.new("Cam", c)
    o.location = lieu
    o.rotation_euler = (Vector(vers) - Vector(lieu)).to_track_quat("-Z", "Y").to_euler()
    o.rotation_euler.rotate_axis("Z", math.radians(roulis))
    bpy.context.scene.collection.objects.link(o)
    bpy.context.scene.camera = o
    return o


def rendre(sortie):
    s = bpy.context.scene
    s.render.filepath = sortie
    bpy.ops.render.render(write_still=True)


def couches(dossier, groupes, fond=True):
    """Un fichier par groupe d'objets (fond transparent), plus « fond » : le décor avec les ombres et les reflets de tout le monde."""
    s = bpy.context.scene
    tous = {o for g in groupes.values() for r in g for o in [r, *r.children_recursive] if o.type == "MESH"}
    decor = [o for o in s.objects if o.type == "MESH" and o not in tous]
    if fond:
        for o in tous:
            o.visible_camera = False
        rendre(f"{dossier}/fond.png")
    s.render.film_transparent = True
    for o in decor:
        o.visible_camera = False
    for nom, g in groupes.items():
        siens = {o for r in g for o in [r, *r.children_recursive]}
        for o in tous:
            o.visible_camera = o in siens
        rendre(f"{dossier}/{nom}.png")


def ecran(p):
    """Point du monde → pixels de l'image."""
    from bpy_extras.object_utils import world_to_camera_view
    from mathutils import Vector

    s = bpy.context.scene
    bpy.context.view_layer.update()
    q = world_to_camera_view(s, s.camera, Vector(p))
    return [q.x * s.render.resolution_x, (1 - q.y) * s.render.resolution_y, q.z]


def noter(dossier, balles):
    """balles = {nom: (lieu, d'où elle vient, rayon)} : positions à l'écran, pour dessiner les traînées."""
    from mathutils import Vector

    r = {}
    for nom, (p, q, rayon) in balles.items():
        a, b = ecran(p), ecran(q)
        droite = bpy.context.scene.camera.matrix_world.to_3x3() @ Vector((1, 0, 0))
        c = ecran(Vector(p) + droite * rayon)
        r[nom] = {"p": a, "q": b, "r": math.hypot(c[0] - a[0], c[1] - a[1])}
    json.dump(r, open(f"{dossier}/ecran.json", "w"))
