# La couronne de l'effet Roi de l'arène (Controllers/ArenaKingFx) : celle de la carte, modelée ici et rendue en dessin animé.
#   blender -b --factory-startup --python .claude/skills/roblox-vfx-animation/scripts/blender_job.py -- \
#     art/cartes-bonus/effets/roi_couronne.py art/cartes-bonus/effets/roi
# couronne.flipbook.png : 16 images de 256 (4 x 4), un tiers de tour ; elle a trois côtés pareils, donc elle tourne sans fin.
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


OR = matiere("Or", (214, 112, 18), (248, 164, 32), (255, 206, 66), (255, 246, 190))
BANDE = matiere("Bande", (186, 88, 20), (228, 136, 34), (250, 180, 62), (255, 236, 170))
ROSE = matiere("Rose", (190, 30, 70), (255, 84, 116), (255, 128, 150), (255, 236, 240))
BLEU = matiere("Bleu", (28, 110, 200), (72, 190, 255), (130, 216, 255), (240, 252, 255))
RUBIS = matiere("Rubis", (150, 8, 44), (226, 24, 70), (255, 74, 108), (255, 200, 210))
VERT = matiere("Vert", (36, 130, 70), (92, 220, 130), (150, 240, 170), (240, 255, 244))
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


def boule(centre, r, mat, plat=(1, 1, 1), n=20):
    pts, faces = [], []
    for i in range(n + 1):
        a = math.pi * i / n
        for j in range(2 * n):
            b = math.pi * j / n
            pts.append(tuple(c + r * k * v for c, k, v in zip(centre, plat, (math.sin(a) * math.cos(b), math.sin(a) * math.sin(b), math.cos(a)))))
    for i in range(n):
        for j in range(2 * n):
            k = (j + 1) % (2 * n)
            faces.append((i * 2 * n + j, (i + 1) * 2 * n + j, (i + 1) * 2 * n + k, i * 2 * n + k))
    objet("Boule", pts, faces, mat, contour=0.045, lisse=True)


def autour(a, r, z):
    return (r * math.sin(a), -r * math.cos(a), z)


PIC, CREUX, BAS = 1.3, 0.62, 0.3
N = 6 * 16
rayon = lambda z: 0.98 + 0.2 * z
haut = lambda j: CREUX + (PIC - CREUX) * abs(((j / 16) % 1) - 0.5) * 2  # une pointe tous les 60 degrés
pts, faces = [], []
for j in range(N):
    a = 2 * math.pi * j / N
    for k in range(7):
        z = BAS + (haut(j) - BAS) * k / 6
        pts.append(autour(a, rayon(z), z))
for j in range(N):
    q = (j + 1) % N
    for k in range(6):
        faces.append((j * 7 + k, q * 7 + k, q * 7 + k + 1, j * 7 + k + 1))
objet("Couronne", pts, faces, OR, epais=0.08)

profil = [(1.0, -0.02), (1.1, 0.0), (1.13, 0.18), (1.11, 0.34), (1.02, 0.37), (0.94, 0.34), (0.94, 0.0)]  # la bande du bas
pts = [autour(2 * math.pi * j / N, r, z) for j in range(N) for r, z in profil]
m = len(profil)
faces = [(j * m + k, (j + 1) % N * m + k, (j + 1) % N * m + (k + 1) % m, j * m + (k + 1) % m) for j in range(N) for k in range(m)]
objet("Bande", pts, faces, BANDE)

for i in range(6):
    a = 2 * math.pi * i / 6
    boule(autour(a, rayon(PIC) + 0.02, PIC + 0.1), 0.17, BLEU if i % 2 == 0 else ROSE)
    r, z, g = rayon(0.72) + 0.045, 0.72, (0.2, 0.29, 0.1) if i % 2 == 0 else (0.14, 0.21, 0.08)  # rubis en losange
    cx, sx = (math.cos(a), math.sin(a)), (math.sin(a), -math.cos(a))
    base = lambda x, y, p: (r * sx[0] + cx[0] * x + sx[0] * p, r * sx[1] + cx[1] * x + sx[1] * p, z + y)
    pts = [base(-g[0], 0, 0), base(0, -g[1], 0), base(g[0], 0, 0), base(0, g[1], 0), base(0, 0, g[2]), base(0, 0, 0)]
    objet("Rubis", pts, [(0, 1, 4), (1, 2, 4), (2, 3, 4), (3, 0, 4), (1, 0, 5), (2, 1, 5), (3, 2, 5), (0, 3, 5)], RUBIS, contour=0.04)
for i in range(12):
    a = 2 * math.pi * (i + 0.5) / 12
    boule(autour(a, 1.12, 0.18), 0.075, VERT if i % 2 else BLEU, n=12)

for f, a in ((1, 0), (17, 120)):
    pivot.rotation_euler.z = math.radians(a)
    pivot.keyframe_insert("rotation_euler", frame=f)
try:
    courbes = pivot.animation_data.action.fcurves
except AttributeError:
    courbes = [c for couche in pivot.animation_data.action.layers for bande in couche.strips for sac in bande.channelbags for c in sac.fcurves]
for c in courbes:
    for k in c.keyframe_points:
        k.interpolation = "LINEAR"

soleil = bpy.data.objects.new("Soleil", bpy.data.lights.new("Soleil", "SUN"))
soleil.data.energy, soleil.data.use_shadow = 3.6, False
soleil.rotation_euler = (math.radians(48), 0, math.radians(-38))
scene.collection.objects.link(soleil)
camera = bpy.data.objects.new("Camera", bpy.data.cameras.new("Camera"))
camera.data.type, camera.data.ortho_scale = "ORTHO", 2.95
pente = math.radians(16)  # vue un peu d'en haut, comme dans le jeu
camera.location = (0, -10 * math.cos(pente), 0.72 + 10 * math.sin(pente))
camera.rotation_euler = (math.radians(90) - pente, 0, 0)
scene.collection.objects.link(camera)
scene.camera = camera
scene.world = scene.world or bpy.data.worlds.new("Monde")
fx.flipbook("couronne", grid=4, mode="alpha", loop=True)
