# Figures du personnage : convertit une animation Mixamo (.fbx) en données pour blender/mixamo.luau.
# Relancer : blender -b --factory-startup -P blender/mixamo.py -- Cartwheel.fbx roue.txt [premiere derniere]
# Mixamo : FBX Binary, Without Skin, 30 images/s, « In Place » décoché.
# Sortie : une ligne par image (séparées par « ; »), 48 nombres : déplacement des hanches (x, y, z, en mètres
# depuis la pose de repos), puis pour chaque partie de PARTS la rotation dans le monde par rapport à la pose de repos
# Mixamo, en quaternion (x, y, z ; w >= 0 se déduit). Tout est déjà dans le repère Roblox : (x, y, z) -> (-x, z, y).
# Le script affiche aussi la hauteur des mains, de la tête et des hanches à chaque image, pour repérer les appuis.
import sys

import bpy
from mathutils import Matrix

# Partie du mannequin R15 -> os Mixamo qui la porte (même ordre que NAMES dans mixamo.luau)
PARTS = [("LowerTorso", "Hips"), ("UpperTorso", "Spine2"), ("Head", "Head"),
         ("LeftUpperArm", "LeftArm"), ("LeftLowerArm", "LeftForeArm"), ("LeftHand", "LeftHand"),
         ("RightUpperArm", "RightArm"), ("RightLowerArm", "RightForeArm"), ("RightHand", "RightHand"),
         ("LeftUpperLeg", "LeftUpLeg"), ("LeftLowerLeg", "LeftLeg"), ("LeftFoot", "LeftFoot"),
         ("RightUpperLeg", "RightUpLeg"), ("RightLowerLeg", "RightLeg"), ("RightFoot", "RightFoot")]
P = Matrix(((-1, 0, 0), (0, 0, 1), (0, 1, 0)))  # Blender -> Roblox


def fmt(v: float) -> str:
    s = ("%.3f" % v).rstrip("0").rstrip(".")
    if s in ("", "-", "-0"):
        return "0"
    if s.startswith("0."):
        return s[1:]
    if s.startswith("-0."):
        return "-" + s[2:]
    return s


argv = sys.argv[sys.argv.index("--") + 1:]
src, dst = argv[0], argv[1]
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.fbx(filepath=src)
arm = next(o for o in bpy.data.objects if o.type == "ARMATURE")
scene = bpy.context.scene
f0, f1 = (int(f) for f in arm.animation_data.action.frame_range)
first, last = (int(argv[2]), int(argv[3])) if len(argv) >= 4 else (f0, f1)

pb = {b.name.split(":")[-1]: b for b in arm.pose.bones}
W = arm.matrix_world
rest = {n: (W @ pb[n].bone.matrix_local).to_3x3().normalized().inverted() for _, n in PARTS}
hips_rest = W @ pb["Hips"].bone.head_local

rows = []
for f in range(f0, f1 + 1):
    scene.frame_set(f)
    h = W @ pb["Hips"].head
    vals = [-(h.x - hips_rest.x), h.z - hips_rest.z, h.y - hips_rest.y]
    for _, n in PARTS:
        q = (P @ ((W @ pb[n].matrix).to_3x3().normalized() @ rest[n]) @ P.inverted()).to_quaternion()
        if q.w < 0:
            q.negate()
        vals += [q.x, q.y, q.z]
    if first <= f <= last:
        rows.append(",".join(fmt(v) for v in vals))
    lh, rh, hd = (W @ pb[n].head for n in ("LeftHand", "RightHand", "Head"))
    print("IMAGE %d  main G %.2f  main D %.2f  tête %.2f  hanches %.2f  avance %.2f" % (f, lh.z, rh.z, hd.z, h.z, h.y))
open(dst, "w").write(";".join(rows))
print("OK", len(rows), "images, première =", first, "| fps", scene.render.fps)
