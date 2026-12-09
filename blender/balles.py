# Balles par arène (issues #25 et #26). Génère blender/balles.fbx : 10 maillages nommés <Theme>_<Balle>.
# Relancer : blender -b -P blender/balles.py            (aperçu en plus : ... -- --preview chemin.png)
# Règles : boîte englobante exactement 3 x 3 x 3 (= zone de touche du serveur), une seule couleur par balle
# (la Color de la MeshPart sert aussi à la lampe du canon), peu de triangles (mobile).
# Repère du type, le même dans toutes les arènes : BallNormal est lisse, BallRolling a 3 rainures profondes
# (6 quartiers, façon ballon de plage) qui laissent voir qu'elle roule.
import math
import os
import sys

import bmesh
import bpy
from mathutils import Vector, noise

HERE = os.path.dirname(os.path.abspath(__file__))
SIZE = 3.0

# Couleurs (sRGB) et matière Roblox, choisies contre le sol et le décor de chaque arène (issue #26).
# Neon ne montre pas le relief : la balle roulante reste en SmoothPlastic pour que ses rainures se voient.
THEMES = {
    "Sport": {"Normal": "FF2E88", "Rolling": "00C8FF", "style": "smooth", "seg": 36, "neon": False},
    "Forest": {"Normal": "FF3FB0", "Rolling": "FF8A00", "style": "seed", "seg": 36, "neon": True},
    "Neon": {"Normal": "FFD21F", "Rolling": "FF3B5C", "style": "facets", "seg": 12, "neon": True},
    "Gladiator": {"Normal": "1F5BFF", "Rolling": "19D15A", "style": "stone", "seg": 24, "neon": False},
    "Inferno": {"Normal": "19E6FF", "Rolling": "B6FF2E", "style": "flame", "seg": 36, "neon": True},
}

ICO = [Vector(v).normalized() for v in [
    (0, 1, 1.618), (0, -1, 1.618), (0, 1, -1.618), (0, -1, -1.618),
    (1, 1.618, 0), (-1, 1.618, 0), (1, -1.618, 0), (-1, -1.618, 0),
    (1.618, 0, 1), (-1.618, 0, 1), (1.618, 0, -1), (-1.618, 0, -1),
]]


def style_radius(style: str, d: Vector) -> float:
    if style == "seed":  # baie lumineuse : 12 petites alvéoles
        return 1 - 0.13 * max(math.exp(-((d.angle(c) / 0.28) ** 2)) for c in ICO)
    if style == "stone":  # boulet taillé, bosselé
        return 1 - 0.07 * (noise.noise(d * 2.2) + 1)
    if style == "flame":  # boule de feu : langues de flamme qui ondulent
        return 0.86 + 0.14 * abs(noise.noise(d * 2.6 + Vector((0, 0, d.z * 2))))
    return 1.0


def build(name: str, style: str, seg: int, rolling: bool) -> bpy.types.Object:
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=seg, v_segments=seg // 2, radius=1)
    step = math.tau / 6
    for v in bm.verts:
        d = v.co.normalized()
        r = style_radius(style, d)
        if rolling and abs(d.z) < 0.999:
            a = math.atan2(d.y, d.x)
            if abs(a - round(a / step) * step) < 1e-4:
                r *= 0.78  # rainure : 3 grands cercles par les pôles
        v.co = d * r
    # Boîte englobante exactement SIZE sur chaque axe, centrée.
    lo = Vector([min(v.co[i] for v in bm.verts) for i in range(3)])
    hi = Vector([max(v.co[i] for v in bm.verts) for i in range(3)])
    for v in bm.verts:
        v.co = Vector([(v.co[i] - (lo[i] + hi[i]) / 2) * SIZE / (hi[i] - lo[i]) for i in range(3)])
    flat = style in ("facets", "stone")
    for f in bm.faces:
        f.smooth = not flat
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    return obj


def srgb(hexa: str):
    def lin(c):
        c /= 255
        return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4
    return tuple(lin(int(hexa[i:i + 2], 16)) for i in (0, 2, 4)) + (1.0,)


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    balls = []
    for theme, t in THEMES.items():
        for kind in ("Normal", "Rolling"):
            obj = build(f"{theme}_Ball{kind}", t["style"], t["seg"], kind == "Rolling")
            mat = bpy.data.materials.new(obj.name)
            mat.diffuse_color = srgb(t[kind])
            obj.data.materials.append(mat)
            balls.append(obj)
            print(obj.name, "triangles:", sum(len(p.vertices) - 2 for p in obj.data.polygons))
    bpy.ops.export_scene.fbx(filepath=os.path.join(HERE, "balles.fbx"), object_types={"MESH"},
                             use_mesh_modifiers=False, bake_space_transform=True, path_mode="STRIP")
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    if "--preview" in argv:
        preview(balls, argv[argv.index("--preview") + 1])


# Aperçu : chaque arène sur deux carrés de sol (couleurs approximatives de #26), balles posées dessus.
FLOORS = {
    "Sport": ("D8B07A", "3F8F3F"), "Forest": ("5C7A3A", "7A7A70"), "Neon": ("0E1633", "00E5FF"),
    "Gladiator": ("D9C08A", "B03030"), "Inferno": ("1C1A1A", "FF4A00"),
}


def preview(balls, path):
    scene = bpy.context.scene
    for b in balls:
        scene.collection.objects.unlink(b)
    for row, theme in enumerate(THEMES):
        for col, floor in enumerate(FLOORS[theme]):
            bpy.ops.mesh.primitive_plane_add(size=9, location=(col * 9, -row * 9, 0))
            m = bpy.data.materials.new(f"floor{row}{col}")
            m.diffuse_color = srgb(floor)
            bpy.context.object.data.materials.append(m)
            for k, kind in enumerate(("Normal", "Rolling")):
                src = bpy.data.objects[f"{theme}_Ball{kind}"]
                dup = src.copy()
                dup.location = (col * 9 - 2 + 4 * k, -row * 9, 1.5)
                scene.collection.objects.link(dup)
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    cam.data.type = "ORTHO"
    cam.data.ortho_scale = 48
    cam.location = (4.5, -18 - 40 * math.tan(0.35), 40)
    cam.rotation_euler = (0.35, 0, 0)
    scene.collection.objects.link(cam)
    scene.camera = cam
    scene.render.engine = "BLENDER_WORKBENCH"
    scene.display.shading.color_type = "MATERIAL"
    scene.display.shading.light = "STUDIO"
    scene.display.shading.show_shadows = True
    scene.render.resolution_x, scene.render.resolution_y = 900, 1100
    scene.render.filepath = path
    bpy.ops.render.render(write_still=True)


main()
