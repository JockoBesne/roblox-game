# César cartoon pour la loge de l'empereur de l'arène Gladiateur, qui danse le « scuba » : il se pince le nez
# (joues gonflées, il retient sa respiration), tend l'autre bras devant lui et l'ondule, en rebondissant sur les genoux.
# Toge blanche et rouge, épingle en or, couronne de laurier, visage vieilli (rides, front dégarni, cheveux gris).
# Un peu plus grand qu'un personnage Roblox : 6,4 studs. Décor seulement : aucune collision.
# Génère blender/cesar.fbx : un maillage par morceau qui bouge et par couleur, Gladiator_Cesar<Morceau><Couleur> :
#   Legs (jambes, immobiles), Body (buste, se baisse et se balance autour des hanches),
#   Head (tête et main qui pince le nez, hoche autour du cou), Wave (avant-bras tendu, ondule autour du coude).
# Met aussi à jour les mesures et les pivots dans blender/cesar.luau (entre DEBUT MESURES et FIN MESURES).
# Relancer : blender -b -P blender/cesar.py            (aperçus en plus : ... -- --preview chemin.png)
# Ensuite dans Studio : File › Import 3D de blender/cesar.fbx, puis blender/cesar.luau dans la barre de commande.
# Repère Blender : le visage regarde -Y, +Z = haut, origine = sol entre les pieds. Sa gauche à lui = +X.
import math
import os
import re
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

HERE = os.path.dirname(os.path.abspath(__file__))
PREFIX = "Gladiator_Cesar"
I = Matrix.Identity(4)
T = Matrix.Translation
V = Vector

# Mêmes couleurs que LOOK dans cesar.luau.
COLORS = {"Skin": "F2B98F", "Toga": "F5F2EA", "Red": "B3122A", "Gold": "E8B62E", "Laurel": "3E9B35",
          "Brown": "5A3A22", "Hair": "8A7D70", "Dark": "241A16", "Line": "B5714A"}
PARTS: dict = {}  # (morceau, couleur) → bmesh
PIECES: list = []  # (nom, centre, taille) pour cesar.luau


def rot(axis: str, deg: float) -> Matrix:
    return Matrix.Rotation(math.radians(deg), 4, axis)


# --- Pose de repos et pivots de la danse -----------------------------------------------------------------------------
HIPS = V((0, 0, 1.5))  # pivot du buste
BODY = T(HIPS) @ rot("X", -3) @ T(-HIPS)  # buste un peu en arrière : l'air détendu
NECK = BODY @ V((0, 0, 4.3))  # pivot de la tête
HEAD = BODY @ T((0, 0, 5.2)) @ rot("Z", 10) @ rot("X", -6)  # menton levé, tourné vers la main tendue
SHOULDER_L, ELBOW_L, WRIST_L = BODY @ V((0.88, 0, 3.85)), BODY @ V((1.3, -1.0, 3.7)), BODY @ V((1.42, -2.1, 3.88))
SHOULDER_R, ELBOW_R = BODY @ V((-0.88, 0, 3.85)), V((-1.05, -0.9, 4.55))
NOSE_TIP = HEAD @ V((0, -1.33, -0.12))
FIST_R = NOSE_TIP + V((-0.24, -0.1, -0.06))


def srgb(hexa: str):
    def lin(c):
        c /= 255
        return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4
    return tuple(lin(int(hexa[i:i + 2], 16)) for i in (0, 2, 4)) + (1.0,)


def part(group: str, color: str):
    key = (group, color)
    if key not in PARTS:
        PARTS[key] = bmesh.new()
    return PARTS[key]


def ball(bm, c, r, m=I, turn=I, segs: int = 12, rings: int = 8):
    """Boule ou ellipsoïde (r = rayon ou trois demi-axes), tournée par turn autour de son centre."""
    r = (r, r, r) if isinstance(r, (int, float)) else r
    bmesh.ops.create_uvsphere(bm, u_segments=segs, v_segments=rings, radius=1,
                              matrix=m @ T(c) @ turn @ Matrix.Diagonal((*r, 1)))


def box(bm, c, size, m=I, turn=I):
    bmesh.ops.create_cube(bm, size=1, matrix=m @ T(c) @ turn @ Matrix.Diagonal((*size, 1)))


def along(p0, p1) -> Matrix:
    """Repère dont +Z va de p0 vers p1 (Y vers le haut autant que possible), centré au milieu."""
    p0, p1 = V(p0), V(p1)
    return T((p0 + p1) / 2) @ (p1 - p0).to_track_quat("Z", "Y").to_matrix().to_4x4()


def limb(bm, p0, p1, r0: float, r1: float, m=I, segs: int = 8):
    """Membre arrondi de p0 (rayon r0) à p1 (rayon r1)."""
    bmesh.ops.create_cone(bm, cap_ends=True, segments=segs, radius1=r0, radius2=r1,
                          depth=(V(p1) - V(p0)).length, matrix=m @ along(p0, p1))
    ball(bm, p0, r0, m, segs=segs, rings=4)
    ball(bm, p1, r1, m, segs=segs, rings=4)


def disc(bm, c, normal, r: float, depth: float, m=I, segs: int = 12):
    """Pastille de rayon r posée en c, face tournée vers normal (épingle, lanières)."""
    c, n = V(c), V(normal).normalized()
    bmesh.ops.create_cone(bm, cap_ends=True, segments=segs, radius1=r, radius2=r, depth=depth,
                          matrix=m @ along(c - n * depth / 2, c + n * depth / 2))


def rings_to_faces(bm, rings, segs: int):
    for a, b in zip(rings, rings[1:]):
        for k in range(segs):
            k2 = (k + 1) % segs
            if len(a) == 1:
                bm.faces.new((a[0], b[k], b[k2]))
            elif len(b) == 1:
                bm.faces.new((a[k], b[0], a[k2]))
            else:
                bm.faces.new((a[k], b[k], b[k2], a[k2]))


def lathe(bm, profile, m=I, segs: int = 20, flat: float = 1.0):
    """Tourne un profil [(z, r)] autour de Z (r = 0 : pointe) ; flat écrase l'avant-arrière."""
    rings = []
    for z, r in profile:
        if r == 0:
            rings.append([bm.verts.new(m @ V((0, 0, z)))])
        else:
            angles = [2 * math.pi * k / segs for k in range(segs)]
            rings.append([bm.verts.new(m @ V((r * math.cos(a), flat * r * math.sin(a), z))) for a in angles])
    rings_to_faces(bm, rings, segs)


def band(bm, a: float, b: float, width: float, thick: float, m=I, segs: int = 24):
    """Bande de tissu en anneau ovale (demi-axes a sur X, b sur Y), de section width × thick."""
    rings = []
    for k in range(segs):
        t = 2 * math.pi * k / segs
        c = V((a * math.cos(t), b * math.sin(t), 0))
        n = V((b * math.cos(t), a * math.sin(t), 0)).normalized()
        rings.append([bm.verts.new(m @ (c + n * dr + V((0, 0, dz))))
                      for dr, dz in ((-thick / 2, -width / 2), (thick / 2, -width / 2),
                                     (thick / 2, width / 2), (-thick / 2, width / 2))])
    for k in range(segs):
        r0, r1 = rings[k], rings[(k + 1) % segs]
        for j in range(4):
            j2 = (j + 1) % 4
            bm.faces.new((r0[j], r1[j], r1[j2], r0[j2]))


def stroke(bm, pts, r: float, m=I, sides: int = 5):
    """Trait de crayon : tube qui s'affine en pointe aux deux bouts (rides, mèches, sourcils)."""
    n = len(pts)
    angles = [2 * math.pi * k / sides for k in range(sides)]
    rings = []
    for i, p in enumerate(pts):
        if i in (0, n - 1):
            rings.append([bm.verts.new(m @ p)])
            continue
        d = (pts[i + 1] - pts[i - 1]).normalized()
        u = d.orthogonal().normalized()
        w = d.cross(u)
        rr = r * math.sin(math.pi * i / (n - 1)) ** 0.5
        rings.append([bm.verts.new(m @ (p + (u * math.cos(a) + w * math.sin(a)) * rr)) for a in angles])
    rings_to_faces(bm, rings, sides)


# --- Le personnage ---------------------------------------------------------------------------------------------------
def legs():
    skin, brown = part("Legs", "Skin"), part("Legs", "Brown")
    for hip, ankle in (((-0.4, 0.05, 1.7), (-0.6, 0.05, 0.32)), ((0.4, 0.05, 1.7), (0.64, -0.12, 0.32))):
        hip, ankle = V(hip), V(ankle)
        limb(skin, hip, ankle, 0.25, 0.2)
        # Sandales : semelle arrondie et deux lanières sur le mollet.
        ball(brown, ankle + V((0, -0.2, -0.15)), (0.28, 0.48, 0.17))
        for t in (0.62, 0.8):
            disc(brown, hip.lerp(ankle, t), ankle - hip, 0.25 - 0.05 * t + 0.03, 0.08)


def body():
    toga, red, gold, skin = (part("Body", c) for c in ("Toga", "Red", "Gold", "Skin"))
    # Tunique blanche : une cloche de l'ourlet (genoux) au cou, plus plate d'avant en arrière.
    lathe(toga, [(1.15, 0), (1.15, 1.05), (1.9, 0.95), (2.7, 0.82), (3.4, 0.92), (3.85, 0.85), (4.1, 0.55),
                 (4.22, 0.32), (4.22, 0)], BODY, flat=0.8)
    for s in (V((0.88, 0, 3.85)), V((-0.88, 0, 3.85))):  # manches courtes bouffantes
        ball(toga, s + V((0, 0, -0.05)), (0.42, 0.4, 0.4), BODY)
    # Rouge : liseré de l'ourlet, écharpe de l'épaule gauche à la hanche droite, pan qui pend dans le dos.
    lathe(red, [(1.1, 0), (1.1, 1.09), (1.4, 1.055), (1.4, 0)], BODY, flat=0.8)
    sash = BODY @ T((0, 0, 3.3)) @ rot("Y", -38)
    band(red, 1.17, 0.8, 0.62, 0.2, sash)
    box(red, (0.52, 0.74, 2.95), (0.85, 0.14, 2.1), BODY, rot("Z", -8))
    # Épingle en or, sur l'écharpe, devant l'épaule gauche.
    pin = sash @ V((1.17 * math.cos(math.radians(-50)), 0.8 * math.sin(math.radians(-50)), 0))
    local = BODY.inverted() @ pin
    out = (local - V((0, 0, 3.4))).normalized()
    disc(gold, local + out * 0.1, out, 0.27, 0.1, BODY, segs=14)
    ball(gold, local + out * 0.15, 0.12, BODY, segs=8, rings=6)
    # Cou et haut des bras (les avant-bras sont dans Head et Wave).
    limb(skin, V((0, 0, 4.1)), V((0, 0, 4.5)), 0.32, 0.3, BODY)
    limb(skin, SHOULDER_L, ELBOW_L, 0.25, 0.22)
    limb(skin, SHOULDER_R, ELBOW_R, 0.25, 0.22)


def wave_arm():
    skin = part("Wave", "Skin")
    limb(skin, ELBOW_L, WRIST_L, 0.22, 0.19)
    # Main tendue à plat, paume vers le sol, doigts vers l'avant ; pouce sur le côté.
    d = (WRIST_L - ELBOW_L).normalized()
    ball(skin, (0, 0, 0), (0.25, 0.11, 0.4), along(WRIST_L + d * 0.25, WRIST_L + d * 0.35))
    limb(skin, WRIST_L + d * 0.1 + V((-0.18, 0, 0.02)), WRIST_L + d * 0.35 + V((-0.27, 0, 0.04)), 0.08, 0.07, segs=6)


class Head:
    """Tête dans son propre repère (HEAD) ; les traits du visage sont posés à sa surface par lancer de rayon."""

    def __init__(self):
        self.probe = bmesh.new()

    def ball(self, color, c, r, turn=I, segs: int = 12, rings: int = 8, solid: bool = True):
        ball(part("Head", color), c, r, HEAD, turn, segs, rings)
        if solid:
            ball(self.probe, c, r, I, turn, segs, rings)

    def ready(self):
        self.bvh = BVHTree.FromBMesh(self.probe)

    def surf(self, az: float, el: float, off: float, z0: float = 0.0):
        """Point de la surface vu depuis l'axe de la tête (az : vers sa gauche, el : vers le haut, en degrés)."""
        a, e = math.radians(az), math.radians(el)
        d = V((math.sin(a) * math.cos(e), -math.cos(a) * math.cos(e), math.sin(e)))
        o = V((0, 0, z0))
        hit, normal, _, _ = self.bvh.ray_cast(o + d * 4, -d)
        return hit + normal * off, normal

    def line(self, color, ctrl, r: float, off: float = 0.0, steps: int = 3):
        """Trait qui suit la surface, entre les points de contrôle (az, el)."""
        pts = []
        for (a0, e0), (a1, e1) in zip(ctrl, ctrl[1:]):
            for k in range(steps):
                t = k / steps
                pts.append(self.surf(a0 + (a1 - a0) * t, e0 + (e1 - e0) * t, off)[0])
        pts.append(self.surf(*ctrl[-1], off)[0])
        stroke(part("Head", color), pts, r, HEAD)


def head():
    h = Head()
    h.ball("Skin", (0, 0, 0), (1.05, 1.0, 1.0), segs=20, rings=12)
    for s in (-1, 1):
        h.ball("Skin", (s * 1.04, 0.05, -0.02), (0.12, 0.2, 0.27), segs=8, rings=6)  # oreilles
        h.ball("Skin", (s * 0.5, -0.72, -0.38), (0.36, 0.33, 0.32), segs=12, rings=8)  # joues gonflées
    h.ball("Skin", (0, -1.03, -0.12), (0.18, 0.3, 0.3), rot("X", -18), segs=10, rings=6)  # grand nez romain
    h.ball("Skin", (0, -0.74, -0.8), (0.3, 0.25, 0.22), segs=10, rings=6)  # menton carré
    # Cheveux gris, front dégarni : une calotte reculée qui ne couvre que le haut et l'arrière du crâne.
    h.ball("Hair", (0, 0.28, 0.18), (1.07, 1.0, 1.02), segs=20, rings=12)
    for s in (-1, 1):
        # Yeux mi-clos (l'air sûr de lui) : la paupière couvre le haut de l'œil.
        h.ball("Dark", (s * 0.36, -0.925, 0.08), (0.12, 0.07, 0.19), segs=10, rings=6, solid=False)
        h.ball("Skin", (s * 0.36, -0.945, 0.21), (0.16, 0.09, 0.12), segs=10, rings=6, solid=False)
    h.ball("Line", (0, -0.86, -0.5), (0.14, 0.09, 0.08), segs=10, rings=6, solid=False)  # bouche pincée
    h.ball("Dark", (0, -0.93, -0.5), (0.07, 0.03, 0.025), segs=8, rings=4, solid=False)
    h.ready()
    # Rides : trois au front, deux entre les sourcils, pattes d'oie, poches sous les yeux, plis du nez aux joues.
    for el, wob in ((31, 1.5), (37, -1.5), (43, 1.5)):
        h.line("Line", [(-24, el - 2), (-12, el + wob), (0, el), (12, el - wob), (24, el - 2)], 0.032)
    for s in (-1, 1):
        h.line("Line", [(s * 5, 22), (s * 6, 30)], 0.03)
        for a, e in ((40, 12), (42, 4), (40, -4)):
            h.line("Line", [(s * 31, (4 + e) / 2 - 2), (s * a, e)], 0.03)
        h.line("Line", [(s * 14, -7), (s * 22, -10), (s * 30, -7)], 0.026)
        h.line("Line", [(s * 10, -15), (s * 15, -26), (s * 14, -38)], 0.03, steps=4)
    # Sourcils gris et touffus : celui de gauche levé.
    h.line("Hair", [(-8, 17), (-20, 19), (-32, 15)], 0.075, off=0.02)
    h.line("Hair", [(8, 19), (20, 24), (32, 20)], 0.075, off=0.02)
    # Mèches peignées vers l'avant, à la façon de César, qui s'arrêtent au-dessus du front.
    for az in (-30, -15, 0, 15, 30):
        h.line("Hair", [(az, 82), (az, 72), (az * 0.9, 63)], 0.05, off=0.02)
    # Couronne de laurier : deux rangées de feuilles de chaque côté, de la nuque vers le front, ouverte devant.
    up = V((0, 0, 1))
    leaves = part("Head", "Laurel")
    for s in (-1, 1):
        for i, deg in enumerate(range(8, 153, 18)):
            p, n = h.surf(s * (180 - deg), 0, 0.03, z0=0.5)
            radial = V((n.x, n.y, 0)).normalized()
            tangent = up.cross(radial) * (-s)
            if tangent.y > 0:  # les feuilles pointent vers le front
                tangent = -tangent
            size = 1 - 0.03 * i  # feuilles un peu plus petites vers le front
            for row in (1, -1):
                d = (tangent + up * (0.6 if row == 1 else -0.3) + radial * 0.15).normalized()
                c = p + d * 0.14 + up * row * 0.07 + radial * 0.04
                turn = d.to_track_quat("Y", "Z").to_matrix().to_4x4()
                ball(leaves, c, (0.06 * size, 0.3 * size, 0.14 * size), HEAD, turn, segs=6, rings=4)
    h.probe.free()
    # Avant-bras droit et main qui pince le nez : ils suivent la tête quand elle hoche.
    skin = part("Head", "Skin")
    limb(skin, ELBOW_R, FIST_R, 0.22, 0.19)
    ball(skin, FIST_R, 0.24, segs=10, rings=6)
    limb(skin, FIST_R, NOSE_TIP + V((0.1, -0.02, 0.05)), 0.075, 0.065, segs=6)  # index par-dessus le nez
    limb(skin, FIST_R, NOSE_TIP + V((-0.02, -0.06, -0.1)), 0.075, 0.065, segs=6)  # pouce dessous


# --- Export ----------------------------------------------------------------------------------------------------------
def finish(group: str, color: str, bm):
    name = group + color
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    for f in bm.faces:
        f.smooth = True
    lo = [min(v.co[i] for v in bm.verts) for i in range(3)]
    hi = [max(v.co[i] for v in bm.verts) for i in range(3)]
    # Studio place chaque MeshPart au centre de sa boîte : cesar.luau a besoin de ce centre et de la taille.
    PIECES.append((name, [round((a + b) / 2, 3) for a, b in zip(lo, hi)], [round(b - a, 3) for a, b in zip(lo, hi)]))
    mesh = bpy.data.meshes.new(PREFIX + name)
    bm.to_mesh(mesh)
    bm.free()
    mesh.set_sharp_from_angle(angle=math.radians(50))  # arêtes vives (bande, pastilles), le reste lisse
    obj = bpy.data.objects.new(PREFIX + name, mesh)
    obj["group"] = group
    bpy.context.scene.collection.objects.link(obj)
    mat = bpy.data.materials.new(PREFIX + name)
    mat.diffuse_color = srgb(COLORS[color])
    mesh.materials.append(mat)
    return obj, lo, hi, sum(len(p.vertices) - 2 for p in mesh.polygons)


def lua_vec(p) -> str:
    return ", ".join(str(round(v, 3)) for v in p)


def write_measures():
    path = os.path.join(HERE, "cesar.luau")
    if not os.path.exists(path):
        return
    lines = ['\t{ "%s", %s, %s },' % (n, lua_vec(c), lua_vec(s)) for n, c, s in sorted(PIECES)]
    lines += ["\t-- FIN PIECES", "\tHips = { %s }," % lua_vec(HIPS), "\tNeck = { %s }," % lua_vec(NECK),
              "\tElbow = { %s }," % lua_vec(ELBOW_L)]
    with open(path, encoding="utf-8") as f:
        text = f.read()
    text = re.sub(r"(-- DEBUT MESURES\n).*?(\t-- FIN MESURES)", lambda m: m.group(1) + "\n".join(lines) + "\n" + m.group(2),
                  text, flags=re.S)
    with open(path, "w", encoding="utf-8", newline="\n") as f:
        f.write(text)


def dance(objs, dip: float, sway: float, nod: float, wave: float):
    """La même pose que ScubaDance.pose (client) : pour vérifier les pivots dans l'aperçu."""
    def around(p, m):
        return T(p) @ m @ T(-p)
    b = T((0, 0, -dip)) @ around(HIPS, Matrix.Rotation(sway, 4, "Y"))
    moves = {"Legs": I, "Body": b, "Head": b @ around(NECK, Matrix.Rotation(nod, 4, "X") @ Matrix.Rotation(-sway * 0.6, 4, "Y")),
             "Wave": b @ around(ELBOW_L, Matrix.Rotation(wave, 4, "Z"))}
    for o in objs:
        o.matrix_world = moves[o["group"]]


def preview(objs, path: str):
    scene = bpy.context.scene
    bpy.ops.mesh.primitive_plane_add(size=30)
    sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN"))
    sun.rotation_euler = (math.radians(50), 0, math.radians(-30))
    scene.collection.objects.link(sun)
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    cam.data.type = "ORTHO"
    scene.collection.objects.link(cam)
    scene.camera = cam
    scene.render.engine = "BLENDER_WORKBENCH"
    scene.display.shading.color_type = "MATERIAL"
    scene.display.shading.light = "STUDIO"
    scene.display.shading.show_backface_culling = True  # comme Roblox
    scene.render.resolution_x, scene.render.resolution_y = 700, 700
    shots = [("", 0, 6.5, 3.4, 8.5, None), ("_34", 40, 6.5, 3.4, 8.5, None), ("_profil", 90, 6.5, 3.4, 8.5, None),
             ("_visage", 15, 5.3, 5.2, 3.2, None), ("_danse", 25, 6.5, 3.4, 8.5, (0.18, math.radians(5), math.radians(6), math.radians(28))),
             ("_danse2", 25, 6.5, 3.4, 8.5, (0.09, math.radians(-5), math.radians(-6), math.radians(-28)))]
    for suffix, turn, z, look_z, scale, pose in shots:
        dance(objs, *(pose or (0, 0, 0, 0)))
        a = math.radians(turn)
        cam.data.ortho_scale = scale
        cam.location = (25 * math.sin(a), -25 * math.cos(a), z + (look_z - z))
        cam.rotation_euler = (math.radians(90), 0, a)
        scene.render.filepath = path.replace(".png", suffix + ".png")
        bpy.ops.render.render(write_still=True)
    dance(objs, 0, 0, 0, 0)


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    legs()
    body()
    wave_arm()
    head()
    objs, lo, hi, tris = [], [9.0] * 3, [-9.0] * 3, 0
    for (group, color), bm in sorted(PARTS.items()):
        obj, plo, phi, n = finish(group, color, bm)
        objs.append(obj)
        lo, hi, tris = [min(a, b) for a, b in zip(lo, plo)], [max(a, b) for a, b in zip(hi, phi)], tris + n
    print("CESAR boite", [round(v, 2) for v in lo], [round(v, 2) for v in hi], "triangles", tris, "pieces", len(objs))
    # Le contrat : pieds au sol, un peu plus grand qu'un personnage Roblox (5 à 5,5 studs), léger pour les téléphones.
    assert abs(lo[2]) < 0.02 and 6.2 <= hi[2] <= 6.9, f"hauteur hors contrat : {lo[2]} à {hi[2]}"
    assert tris <= 8000, f"trop de triangles : {tris}"
    for o in bpy.data.objects:
        o.select_set(o in objs)
    bpy.ops.export_scene.fbx(filepath=os.path.join(HERE, "cesar.fbx"), object_types={"MESH"}, use_selection=True,
                             use_mesh_modifiers=False, bake_space_transform=True, path_mode="STRIP")
    write_measures()
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    if "--preview" in argv:
        preview(objs, argv[argv.index("--preview") + 1])


main()
