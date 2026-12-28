# Le cyclone de l'effet Tempête d'aura (Controllers/AuraStormFx), modelé ici et rendu en dessin animé, comme la couronne du roi.
#   blender -b --factory-startup --python .claude/skills/roblox-vfx-animation/scripts/blender_job.py -- \
#     art/cartes-bonus/effets/tempete_cyclone.py art/cartes-bonus/effets/tempete
# cyclone.flipbook.png : 16 images de 256 (4 x 4), un tiers de tour ; il a trois côtés pareils, donc il tourne sans fin.
import math

import bpy

scene = bpy.context.scene
for o in list(bpy.data.objects):
    bpy.data.objects.remove(o)
scene.render.engine = "BLENDER_EEVEE"
scene.frame_start, scene.frame_end = 1, 17
pivot = bpy.data.objects.new("Pivot", None)
scene.collection.objects.link(pivot)


def lineaire(c):  # couleur de dessin (0 à 255) → couleur de Blender
    return tuple((v / 255 / 12.92 if v < 10 else ((v / 255 + 0.055) / 1.055) ** 2.4) for v in c) + (1,)


def matiere(nom, *tons):  # tons du plus sombre au plus clair, en aplats comme sur les cartes
    m = bpy.data.materials.new(nom)
    m.use_nodes = True
    n, l = m.node_tree.nodes, m.node_tree.links
    n.clear()
    sortie, lueur = n.new("ShaderNodeOutputMaterial"), n.new("ShaderNodeEmission")
    l.new(lueur.outputs[0], sortie.inputs[0])
    if len(tons) == 1:
        lueur.inputs["Color"].default_value = lineaire(tons[0])
        m.use_backface_culling = True
        return m
    mat, vers, rampe = n.new("ShaderNodeBsdfDiffuse"), n.new("ShaderNodeShaderToRGB"), n.new("ShaderNodeValToRGB")
    mat.inputs["Color"].default_value = (1, 1, 1, 1)
    l.new(mat.outputs[0], vers.inputs[0])
    l.new(vers.outputs[0], rampe.inputs[0])
    l.new(rampe.outputs[0], lueur.inputs["Color"])
    rampe.color_ramp.interpolation = "CONSTANT"
    e = rampe.color_ramp.elements
    seuils = (0.0, 0.28, 0.62, 0.93)[: len(tons)]
    while len(e) < len(tons):
        e.new(0.5)
    for k, (s, c) in enumerate(zip(seuils, tons)):
        e[k].position, e[k].color = s, lineaire(c)
    return m


OR = matiere("Or", (206, 104, 16), (248, 164, 32), (255, 206, 66), (255, 246, 190))
CLAIR = matiere("Clair", (240, 160, 40), (255, 214, 96), (255, 240, 170), (255, 253, 232))
NUAGE = matiere("Nuage", (214, 124, 48), (66, 46, 86), (98, 72, 120), (150, 122, 164))  # dessous éclairé par le cyclone
FOUDRE = matiere("Foudre", (255, 236, 140), (255, 250, 214))
TRAIT = matiere("Trait", (38, 18, 12))


def objet(nom, points, faces, mat, epais=0.0, contour=0.055, lisse=False):
    me = bpy.data.meshes.new(nom)
    me.from_pydata(points, [], faces)
    me.materials.append(mat)
    me.materials.append(TRAIT)
    o = bpy.data.objects.new(nom, me)
    scene.collection.objects.link(o)
    o.parent = pivot
    for p in me.polygons:
        p.use_smooth = lisse
    if epais:
        s = o.modifiers.new("Epais", "SOLIDIFY")
        s.thickness, s.offset = epais, 0
    c = o.modifiers.new("Contour", "SOLIDIFY")  # le trait sombre : la même forme, un peu plus grosse, vue de l'intérieur
    c.thickness, c.offset, c.use_flip_normals, c.material_offset, c.use_rim = contour, 1, True, 1, False
    return o


def autour(a, r, z):
    return (r * math.sin(a), -r * math.cos(a), z)


HAUT = 2.3
rayon = lambda s: 0.1 + 0.2 * s + 0.62 * s ** 3  # étroit, puis très évasé en haut


def ruban(depart, tours, bas, haut, large, mat, dehors=0.0, n=80):  # une bande de vent qui monte en tournant ; pointue aux deux bouts
    pts, faces = [], []
    for i in range(n + 1):
        u = i / n
        s = bas + (haut - bas) * u
        demi = max(large * math.sin(math.pi * u) ** 0.7 * (0.35 + 0.65 * s) / 2, 0.004)
        a = depart + 2 * math.pi * tours * u ** 0.8
        for k in (-1, 0, 1):
            z = s * HAUT + k * demi
            pts.append(autour(a, rayon(min(max(z / HAUT, 0), 1.04)) + dehors + (0.03 if k == 0 else 0), z))
    for i in range(n):
        for k in range(2):
            faces.append((i * 3 + k, i * 3 + 3 + k, i * 3 + 4 + k, i * 3 + 1 + k))
    objet("Ruban", pts, faces, mat, epais=0.03, contour=0.036, lisse=True)


nuages, faces_nuages = [], []


def bouffee(centre, r, n=10):  # toutes réunies en un seul nuage : un seul contour autour
    base = len(nuages)
    for i in range(n + 1):
        for j in range(2 * n):
            a, b = math.pi * i / n, math.pi * j / n
            nuages.append((centre[0] + r * math.sin(a) * math.cos(b), centre[1] + r * math.sin(a) * math.sin(b), centre[2] + 0.7 * r * math.cos(a)))
    for i in range(n):
        for j in range(2 * n):
            k = (j + 1) % (2 * n)
            faces_nuages.append((base + i * 2 * n + j, base + (i + 1) * 2 * n + j, base + (i + 1) * 2 * n + k, base + i * 2 * n + k))


for t in range(3):  # trois côtés pareils
    a = 2 * math.pi * t / 3
    ruban(a, 1.5, 0.0, 1.0, 0.36, OR)
    ruban(a + 1.1, 1.0, 0.3, 0.98, 0.17, CLAIR, 0.07)
    ruban(a + 0.3, 0.42, 0.05, 0.3, 0.12, CLAIR, 0.16)  # vent qui s'échappe en bas
    for da, r, z, gros in ((0.0, 0.8, 0.06, 0.36), (0.36, 1.12, 0.0, 0.25), (0.62, 0.86, 0.16, 0.38), (1.0, 1.2, 0.05, 0.2), (1.2, 0.84, 0.04, 0.34), (1.55, 1.06, 0.12, 0.28), (1.8, 1.24, 0.02, 0.17)):
        bouffee(autour(a + da, r, HAUT + 0.08 + z), gros)
    zig = [(0.0, 0.0), (0.2, -0.3), (0.06, -0.34), (0.3, -0.78), (0.18, -0.4), (0.34, -0.35), (0.18, 0.0)]  # un éclair sous les nuages
    pts = [autour(a + 0.55 + x, 1.0, HAUT - 0.05 + y) for x, y in zig]
    objet("Foudre", pts, [tuple(range(len(pts)))], FOUDRE, epais=0.05, contour=0.035)
objet("Nuages", nuages, faces_nuages, NUAGE, contour=0.05, lisse=True)
fondu = bpy.data.objects["Nuages"].modifiers.new("Fondu", "REMESH")
fondu.mode, fondu.voxel_size, fondu.use_smooth_shade = "VOXEL", 0.045, True
bpy.data.objects["Nuages"].modifiers.move(1, 0)

# Le cyclone ondule : chaque hauteur se balance, la même chose après seize images.
REPOS = {o.name: [v.co.copy() for v in o.data.vertices] for o in scene.objects if o.type == "MESH"}


def onduler(scene, *_):
    t = (scene.frame_current - 1) / 16
    c, d = math.cos(-2 * math.pi / 3 * t), math.sin(-2 * math.pi / 3 * t)
    for nom, points in REPOS.items():
        me = bpy.data.objects[nom].data
        for v, q in zip(me.vertices, points):
            h = q.z / HAUT
            v.co = (c * q.x - d * q.y + 0.17 * math.sin(3.6 * h - 2 * math.pi * t) * min(h, 1), d * q.x + c * q.y, q.z)
        me.update()


bpy.app.handlers.frame_change_pre.append(onduler)

soleil = bpy.data.objects.new("Soleil", bpy.data.lights.new("Soleil", "SUN"))
soleil.data.energy, soleil.data.use_shadow = 3.6, False
soleil.rotation_euler = (math.radians(48), 0, math.radians(-38))
scene.collection.objects.link(soleil)
camera = bpy.data.objects.new("Camera", bpy.data.cameras.new("Camera"))
camera.data.type, camera.data.ortho_scale = "ORTHO", 3.45
pente = math.radians(16)  # vue un peu d'en haut, comme dans le jeu
camera.location = (0, -10 * math.cos(pente), 1.38 + 10 * math.sin(pente))
camera.rotation_euler = (math.radians(90) - pente, 0, 0)
scene.collection.objects.link(camera)
scene.camera = camera
scene.world = scene.world or bpy.data.worlds.new("Monde")
fx.flipbook("cyclone", grid=4, mode="alpha", loop=True)
