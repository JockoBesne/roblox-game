# Canons des arènes : un style par thème, mais même taille et même bouche partout (aucune arène plus facile).
# Génère blender/canon.fbx : 3 maillages par thème, qui remplacent les pièces du même nom dans Arena.Cannons.<Canon> :
#   <Theme>_CannonBase   → Base   (support)
#   <Theme>_CannonBarrel → Barrel (fût)
#   <Theme>_CannonLight  → Light  (anneau autour de la bouche, coloré par le code pendant l'avertissement)
# Le Muzzle (départ des balles) ne change pas : bouche à 3,6 studs devant le centre du socle, axe à 3 studs du sol.
# Rien à plus de 0,9 stud derrière le centre du socle (le muret est juste derrière), largeur max 6 studs.
# Met aussi à jour les mesures dans blender/canons.luau (entre DEBUT MESURES et FIN MESURES).
# Relief (blender/relief.py) : arêtes vives arrondies, bois et roche fondus en une peau bosselée.
# Relancer : blender -b -P blender/canon.py            (aperçus en plus : ... -- --preview chemin.png)
# Ensuite dans Studio : File › Import 3D de blender/canon.fbx, puis blender/canons.luau dans la barre de commande.
# Repère Blender : +Y = vers le centre de l'arène, +Z = haut, origine = sol sous le centre du socle.
import math
import os
import re
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector, noise

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import relief  # noqa: E402

AXIS_Z = 3.0  # hauteur de l'axe du fût
MOUTH = 3.6  # avant de la bouche (= Muzzle)


def srgb(hexa: str):
    def lin(c):
        c /= 255
        return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4
    return tuple(lin(int(hexa[i:i + 2], 16)) for i in (0, 2, 4)) + (1.0,)


def revolve(bm, profile, segs: int, closed: bool = False, phase: float = 0):
    """Tourne un profil [(t, r)] autour de l'axe du fût (t = avance sur Y, r = rayon, r = 0 : pointe)."""
    rings = []
    for t, r in profile:
        if r == 0:
            rings.append([bm.verts.new((0, t, AXIS_Z))])
        else:
            angles = [phase + 2 * math.pi * k / segs for k in range(segs)]
            rings.append([bm.verts.new((r * math.cos(a), t, AXIS_Z + r * math.sin(a))) for a in angles])
    pairs = list(zip(rings, rings[1:])) + ([(rings[-1], rings[0])] if closed else [])
    for a, b in pairs:
        for k in range(segs):
            k2 = (k + 1) % segs
            if len(a) == 1:
                bm.faces.new((a[0], b[k], b[k2]))
            elif len(b) == 1:
                bm.faces.new((a[k], b[0], a[k2]))
            else:
                bm.faces.new((a[k], b[k], b[k2], a[k2]))


def cylinder_x(bm, x0: float, x1: float, t: float, z: float, r: float, segs: int):
    """Cylindre couché le long de X (roues, tourillons)."""
    m = Matrix.Translation(((x0 + x1) / 2, t, z)) @ Matrix.Rotation(math.pi / 2, 4, "Y")
    bmesh.ops.create_cone(bm, cap_ends=True, segments=segs, radius1=r, radius2=r, depth=x1 - x0, matrix=m)


def cylinder_z(bm, x: float, t: float, z0: float, z1: float, r0: float, r1: float, segs: int, phase: float = 0):
    """Cylindre debout (ou tronc de cône : r0 en bas, r1 en haut)."""
    m = Matrix.Translation((x, t, (z0 + z1) / 2)) @ Matrix.Rotation(phase, 4, "Z")
    bmesh.ops.create_cone(bm, cap_ends=True, segments=segs, radius1=r0, radius2=r1, depth=z1 - z0, matrix=m)


def box(bm, lo, hi):
    m = Matrix.Translation([(a + b) / 2 for a, b in zip(lo, hi)]) @ Matrix.Diagonal(
        [b - a for a, b in zip(lo, hi)] + [1])
    bmesh.ops.create_cube(bm, size=1, matrix=m)


def prism_x(bm, pts, x0: float, x1: float):
    """Profil [(t, z)] extrudé entre x0 et x1 (flasques, ailerons)."""
    a = [bm.verts.new((x0, t, z)) for t, z in pts]
    b = [bm.verts.new((x1, t, z)) for t, z in pts]
    bm.faces.new(list(reversed(a)))
    bm.faces.new(b)
    for i in range(len(pts)):
        j = (i + 1) % len(pts)
        bm.faces.new((a[i], a[j], b[j], b[i]))


def light(segs: int, bore: float, outer: float, phase: float = 0):
    """Anneau de la bouche : le même partout, seul le nombre de côtés suit le fût."""
    bm = bmesh.new()
    revolve(bm, [(3.2, bore), (3.2, outer - 0.15), (3.4, outer), (MOUTH, outer - 0.15), (MOUTH, bore)],
            segs, closed=True, phase=phase)
    return bm


MEASURES = {}


def finish(name: str, bm, color: str, sharp: float = relief.SHARP, fuse=None):
    """fuse = (voxel, triangles, bosses, grain) : pièce fondue en une peau (bois, roche) au lieu d'arêtes biseautées."""
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-4)
    if fuse:
        bm = relief.fuse(bm, *fuse)
    else:
        relief.mark(bm, sharp)
    obj = relief.finish(name, bm)
    ev = obj.evaluated_get(bpy.context.evaluated_depsgraph_get()).data  # mesuré après le biseau, comme exporté
    lo = [min(v.co[i] for v in ev.vertices) for i in range(3)]
    hi = [max(v.co[i] for v in ev.vertices) for i in range(3)]
    assert lo[1] >= -0.9 and hi[1] <= MOUTH + 0.01 and hi[0] - lo[0] <= 6, f"{name} dépasse : {lo} {hi}"
    # Studio place la MeshPart au centre de sa boîte : canons.luau a besoin de ce centre et de la largeur (X).
    MEASURES[name] = ([round((a + b) / 2, 3) for a, b in zip(lo, hi)], round(hi[0] - lo[0], 3))
    mat = bpy.data.materials.new(name)
    mat.diffuse_color = srgb(color)
    obj.data.materials.append(mat)
    print(name, "triangles:", relief.tris(obj))
    return obj


def beam(bm, p0, p1, w: float, h: float):
    """Poutre de section w × h entre deux points (bras d'arc, cordes)."""
    p0, p1 = Vector(p0), Vector(p1)
    d = p1 - p0
    m = (Matrix.Translation((p0 + p1) / 2) @ d.to_track_quat("Y", "Z").to_matrix().to_4x4()
         @ Matrix.Diagonal((w, d.length, h, 1)))
    bmesh.ops.create_cube(bm, size=1, matrix=m)


def ring(bm, t: float, r0: float, r1: float, width: float, segs: int, phase: float = 0):
    """Anneau plat autour du fût (bandes, bagues)."""
    revolve(bm, [(t - width / 2, r0), (t + width / 2, r0), (t + width / 2, r1), (t - width / 2, r1)],
            segs, closed=True, phase=phase)


# --- Gladiateur : vieux tube de bronze romain, dans un cadre de baliste en bois (bras et cordes) --------------------
def gladiator():
    bm = bmesh.new()
    revolve(bm, [
        (-0.9, 0), (-0.9, 1.3), (-0.6, 1.8),  # culasse arrondie
        (0.0, 1.8), (0.0, 1.95), (0.25, 1.95), (0.25, 1.8),  # bague
        (1.3, 1.8), (1.3, 1.95), (1.55, 1.95), (1.55, 1.8),  # bague
        (2.7, 1.8), (2.7, 2.0), (3.2, 2.0),  # renfort de bouche
        (3.2, 1.55), (1.2, 1.55), (1.2, 0),  # âme
    ], 24)
    barrel = finish("Gladiator_CannonBarrel", bm, "A8742F")

    bm = bmesh.new()
    for s in (1, -1):
        box(bm, (min(s * 1.7, s * 2.2), -0.8, 0), (max(s * 1.7, s * 2.2), 3.3, 0.45))  # patins au sol
        box(bm, (min(s * 2.05, s * 2.45), 2.3, 0), (max(s * 2.05, s * 2.45), 2.7, 5.4))  # montants du cadre
        cylinder_z(bm, s * 2.68, 2.5, 1.0, 4.9, 0.22, 0.22, 12)  # écheveaux tordus (le ressort de la baliste)
        for k in range(6):  # spires de la corde
            cylinder_z(bm, s * 2.68, 2.5, 1.15 + 0.62 * k, 1.45 + 0.62 * k, 0.27, 0.27, 12, k * 0.3)
        beam(bm, (s * 2.6, 2.5, 4.7), (s * 2.75, -0.3, 5.5), 0.28, 0.28)  # bras de l'arc
        beam(bm, (s * 2.75, -0.3, 5.5), (0, -0.85, 5.4), 0.1, 0.1)  # corde
    box(bm, (-2.45, 2.3, 5.0), (2.45, 2.7, 5.4))  # traverse haute
    box(bm, (-2.45, 2.3, 0.45), (2.45, 2.7, 1.0))  # traverse basse, le tube y repose
    box(bm, (-1.7, -0.6, 0.45), (1.7, -0.2, 1.2))  # chevalet arrière
    base = finish("Gladiator_CannonBase", bm, "5A3D2B")
    return [base, barrel, finish("Gladiator_CannonLight", light(24, 1.55, 2.25), "F5E600")]


# --- Sport : machine lance-balles, roues de lancement noires, trémie à balles sur le dessus ------------------------
def sport():
    bm = bmesh.new()
    revolve(bm, [
        (-0.9, 0), (-0.85, 0.8), (-0.7, 1.35), (-0.4, 1.75), (0.0, 1.9),  # arrière arrondi
        (0.9, 1.9), (0.9, 2.05), (1.4, 2.05), (1.4, 1.9),  # bande
        (3.2, 1.9), (3.2, 1.55), (1.2, 1.55), (1.2, 0),
    ], 24)
    cylinder_z(bm, 0, 0.5, 4.6, 6.1, 0.55, 1.3, 24)  # trémie (entonnoir à balles)
    cylinder_z(bm, 0, 0.5, 6.0, 6.2, 1.38, 1.38, 24)  # rebord de la trémie
    barrel = finish("Sport_CannonBarrel", bm, "F2F2F2")

    bm = bmesh.new()
    cylinder_z(bm, 0, 1.1, 0, 0.25, 1.9, 1.8, 24)  # pied rond
    cylinder_z(bm, 0, 0.9, 0.25, 1.0, 0.45, 0.4, 12)  # colonne
    box(bm, (-2.45, 0.3, 0.9), (2.45, 1.0, 1.2))  # traverse de la fourche
    for s in (1, -1):
        prism_x(bm, [(0.3, 0.9), (1.0, 0.9), (0.95, 3.4), (0.3, 3.4)], *sorted((s * 2.15, s * 2.45)))
        cylinder_x(bm, *sorted((s * 1.8, s * 2.45)), 0.6, AXIS_Z, 0.3, 12)  # axes de la fourche
        cylinder_x(bm, *sorted((s * 1.75, s * 2.3)), 2.2, AXIS_Z, 1.0, 24)  # roues de lancement (pneus)
        for k in range(12):  # sculptures du pneu
            a = 2 * math.pi * k / 12
            m = (Matrix.Translation((s * 2.025, 2.2 + 1.0 * math.cos(a), AXIS_Z + 1.0 * math.sin(a)))
                 @ Matrix.Rotation(-a, 4, "X") @ Matrix.Diagonal((0.45, 0.16, 0.12, 1)))
            bmesh.ops.create_cube(bm, size=1, matrix=m)
        cylinder_x(bm, *sorted((s * 2.3, s * 2.5)), 2.2, AXIS_Z, 0.35, 12)  # moyeux
    base = finish("Sport_CannonBase", bm, "2B2D33")
    return [base, barrel, finish("Sport_CannonLight", light(24, 1.55, 2.2), "F5E600")]


# --- Forêt : tronc creusé, cerclé et à moignons de branches, posé sur deux rondins et tenu par des fourches ----------
def forest():
    seg = 10
    bm = bmesh.new()
    revolve(bm, [(-0.82, 0), (-0.82, 1.85), (-0.67, 2.0), (3.2, 2.0), (3.2, 1.65), (1.2, 1.65), (1.2, 0)], seg)
    for v in bm.verts:  # écorce irrégulière, sauf l'âme et l'axe
        r = math.hypot(v.co.x, v.co.z - AXIS_Z)
        if r > 1.9:
            k = 1 + 0.06 * noise.noise(Vector((v.co.x, v.co.y * 2.5, v.co.z)) * 1.3)
            v.co.x *= k
            v.co.z = AXIS_Z + (v.co.z - AXIS_Z) * k
    for t in (0.2, 2.6):
        ring(bm, t, 1.95, 2.18, 0.3, seg)  # liens qui cerclent le tronc
    for p, d in (((1.3, 1.1, 3.5), (1, 0.3, 0.6)), ((-1.0, 1.8, 4.5), (-0.5, 0.2, 1))):  # moignons de branches
        d = Vector(d).normalized()
        m = (Matrix.Translation(Vector(p) + d * 0.6) @ d.to_track_quat("Z", "Y").to_matrix().to_4x4())
        bmesh.ops.create_cone(bm, cap_ends=True, segments=6, radius1=0.35, radius2=0.25, depth=1.4, matrix=m)
    barrel = finish("Forest_CannonBarrel", bm, "8B5A2B", fuse=(0.05, 1800, 0.1, 0.35))

    bm = bmesh.new()
    for t in (0.0, 2.5):
        cylinder_x(bm, -2.5, 2.5, t, 0.5, 0.5, 12)  # rondins en travers, le tronc pose dessus
    for s in (1, -1):
        cylinder_z(bm, s * 2.25, 1.2, 0, 3.1, 0.28, 0.22, 7)  # piquet
        beam(bm, (s * 2.25, 1.2, 2.9), (s * 2.65, 1.2, 4.0), 0.3, 0.3)  # fourche : branche qui s'écarte
        beam(bm, (s * 2.25, 1.2, 2.9), (s * 2.25, 1.0, 3.9), 0.26, 0.26)  # fourche : branche droite
    base = finish("Forest_CannonBase", bm, "5A3D2B", fuse=(0.05, 1400, 0.08, 0.3))
    return [base, barrel, finish("Forest_CannonLight", light(seg, 1.65, 2.3), "F5E600")]


FACETS = math.radians(30)  # Néon : les 8 pans restent des facettes nettes au lieu d'être lissés


# --- Néon : canon futuriste octogonal qui flotte au-dessus d'un socle, anneaux lumineux autour du fût -------------
def neon():
    octo = math.pi / 8  # un côté à plat en bas
    bm = bmesh.new()
    revolve(bm, [
        (-0.9, 0), (-0.9, 1.0), (-0.5, 1.7), (0.2, 1.95), (3.2, 1.95),
        (3.2, 1.75), (1.2, 1.75), (1.2, 0),
    ], 8, phase=octo)
    for s in (1, -1):
        box(bm, (min(s * 1.85, s * 2.4), 2.25, 2.6), (max(s * 1.85, s * 2.4), 3.05, 3.4))  # émetteurs latéraux
        box(bm, (min(s * 1.75, s * 2.15), -0.4, 2.8), (max(s * 1.75, s * 2.15), 0.5, 3.2))  # ailettes arrière
    barrel = finish("Neon_CannonBarrel", bm, "2A3042", FACETS)

    bm = bmesh.new()
    cylinder_z(bm, 0, 1.3, 0, 0.2, 2.2, 2.1, 8, octo)  # socle
    cylinder_z(bm, 0, 1.3, 0.2, 0.45, 1.6, 1.3, 8, octo)  # émetteur du coussin (le fût flotte au-dessus)
    base = finish("Neon_CannonBase", bm, "1A1E2A", FACETS)

    bm = light(8, 1.75, 2.45, octo)
    for t in (0.7, 1.75):
        ring(bm, t, 2.15, 2.35, 0.24, 8, octo)  # anneaux flottants : s'allument aussi pendant l'avertissement
    return [base, barrel, finish("Neon_CannonLight", bm, "F5E600", FACETS)]


# --- Inferno : fer noir à cornes de démon, collier de pointes et bouche évasée, posé sur un rocher de basalte ---
def inferno():
    seg = 12
    bm = bmesh.new()
    revolve(bm, [
        (-0.9, 0), (-0.9, 1.2), (-0.6, 1.7), (-0.2, 1.9),  # culasse
        (0.0, 1.9), (0.0, 2.1), (0.3, 2.1), (0.3, 1.9),  # collier
        (2.5, 1.8), (2.9, 2.15), (3.2, 2.15),  # bouche évasée
        (3.2, 1.55), (1.2, 1.55), (1.2, 0),  # âme
    ], seg)
    for k in range(6):  # pointes du collier, une vers le haut
        a = math.pi / 2 + k * math.pi / 3
        d = Vector((math.cos(a), 0, math.sin(a)))
        m = (Matrix.Translation(Vector((0, 0.15, AXIS_Z)) + d * 2.45) @ d.to_track_quat("Z", "Y").to_matrix().to_4x4())
        bmesh.ops.create_cone(bm, cap_ends=True, segments=8, radius1=0.25, radius2=0, depth=0.8, matrix=m)
    for s in (1, -1):  # cornes de démon sur la culasse, pointe vers l'arrière
        d = Vector((s * 0.5, -0.2, 1)).normalized()
        m = (Matrix.Translation(Vector((s * 1.0, -0.3, AXIS_Z + 1.4)) + d * 1.0) @ d.to_track_quat("Z", "Y").to_matrix().to_4x4())
        bmesh.ops.create_cone(bm, cap_ends=True, segments=7, radius1=0.4, radius2=0.03, depth=2.0, matrix=m)
    barrel = finish("Inferno_CannonBarrel", bm, "2E2626")

    bm = bmesh.new()
    cylinder_z(bm, 0, 1.25, 0, 1.3, 1.95, 1.5, 7)  # rocher : le fût repose dessus
    for v in bm.verts:  # roche irrégulière
        k = 1 + 0.08 * noise.noise(Vector((v.co.x, v.co.y, v.co.z * 2)) * 1.5)
        v.co.x *= k
        v.co.y = 1.25 + (v.co.y - 1.25) * k
    base = finish("Inferno_CannonBase", bm, "201A1A", fuse=(0.05, 900, 0.18, 0.5))
    return [base, barrel, finish("Inferno_CannonLight", light(seg, 1.55, 2.3), "F5E600")]


def write_measures():
    path = os.path.join(HERE, "canons.luau")
    with open(path, encoding="utf-8") as f:
        text = f.read()
    lines = [f'\t{name} = {{ Vector3.new({c[0]}, {c[1]}, {c[2]}), {w} }},' for name, (c, w) in sorted(MEASURES.items())]
    text = re.sub(r"(-- DEBUT MESURES\n).*?(\t?-- FIN MESURES)", lambda m: m.group(1) + "\n".join(lines) + "\n" + m.group(2),
                  text, flags=re.S)
    with open(path, "w", encoding="utf-8", newline="\n") as f:
        f.write(text)


def preview(groups, path):
    scene = bpy.context.scene
    for i, group in enumerate(groups):
        for o in group:
            o.location.x = i * 8
    bpy.ops.mesh.primitive_plane_add(size=60, location=(12, 0, 0))
    wall = bpy.data.objects.new("wall", bpy.data.meshes.new("wall"))
    bm = bmesh.new()
    box(bm, (-4, -1.0, 0), (8 * len(groups), -2.0, 8))  # muret, 1 stud derrière le centre du socle
    bm.to_mesh(wall.data)
    scene.collection.objects.link(wall)
    sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN"))
    sun.rotation_euler = (math.radians(40), 0, math.radians(150))
    scene.collection.objects.link(sun)
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    cam.data.type = "ORTHO"
    scene.collection.objects.link(cam)
    scene.camera = cam
    scene.render.engine = "BLENDER_WORKBENCH"
    scene.display.shading.color_type = "MATERIAL"
    scene.display.shading.light = "STUDIO"
    scene.display.shading.show_shadows = True
    # Vus par un joueur dans l'arène (de face, un peu en hauteur).
    scene.render.resolution_x, scene.render.resolution_y = 1600, 600
    n = len(groups)
    cam.location, cam.rotation_euler, cam.data.ortho_scale = (4 * (n - 1), 22, 10), (math.radians(68), 0, math.radians(172)), 8 * n + 2
    scene.render.resolution_x = 400 * n
    scene.render.filepath = path
    bpy.ops.render.render(write_still=True)
    # De profil, empilés (le muret à gauche).
    for i, group in enumerate(groups):
        for o in group:
            o.location = (0, 0, 7 * (n - 1 - i))
    scene.render.resolution_x, scene.render.resolution_y = 600, 280 * n
    cam.location, cam.rotation_euler, cam.data.ortho_scale = (40, 1.4, 3.5 * n), (math.radians(90), 0, math.radians(90)), 7 * n + 2
    scene.render.filepath = path.replace(".png", "_profil.png")
    bpy.ops.render.render(write_still=True)


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    groups = [sport(), forest(), neon(), gladiator(), inferno()]
    objs = [o for g in groups for o in g]
    for o in bpy.data.objects:
        o.select_set(o in objs)
    bpy.ops.export_scene.fbx(filepath=os.path.join(HERE, "canon.fbx"), object_types={"MESH"}, use_selection=True,
                             use_mesh_modifiers=True, use_triangles=True, bake_space_transform=True, path_mode="STRIP")
    write_measures()
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    if "--preview" in argv:
        preview(groups, argv[argv.index("--preview") + 1])


main()
