# Relief commun aux générateurs (objets.py, canon.py, inferno.py, stade.py).
# Roblox ne garde qu'une couleur par maillage et lit les normales du FBX : tout le relief vient de la forme.
#   mark(bm)            : pièces « dures » (métal, bois, pierre taillée) : ombrage lisse, arêtes vives repérées pour
#                         le biseau.
#   fuse(bm, voxel, n)  : pièces « vivantes » (animal, statue, roche) : les formes qui se croisent sont fondues en une
#                         seule peau continue (remaillage en voxels), allégée à environ n triangles.
#   join(bm, autre)     : ajoute les pièces d'un bmesh à un autre (une couleur = un seul maillage pour Roblox).
#   finish(nom, bm)     : objet Blender avec un biseau sur les arêtes repérées et des normales « durcies » (faces plates
#                         bien plates, biseaux arrondis qui accrochent la lumière).
#   export(objets, f)   : FBX avec use_mesh_modifiers=True (biseau et normales sont appliqués à l'export).
import math

import bmesh
import bpy

SHARP = math.radians(55)  # au-delà, une arête est « vive » (cube, bord de disque) ; en deçà, c'est une rondeur
LAYER = "bevel_weight_edge"


def mark(bm, sharp: float = SHARP) -> None:
    bm.normal_update()  # recalc_face_normals se fie aux normales en place : périmées, il retourne des morceaux
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.normal_update()
    weight = bm.edges.layers.float.get(LAYER) or bm.edges.layers.float.new(LAYER)
    for f in bm.faces:
        f.smooth = True
    for e in bm.edges:
        e[weight] = 1.0 if e.is_manifold and e.calc_face_angle(0) > sharp else 0.0


def fuse(bm, voxel: float, tris: int, rough: float = 0.0, grain: float = 1.0, soft: int = 0):
    """Fond les formes de bm en une peau lisse d'environ `tris` triangles et la renvoie (bm est libéré).
    rough > 0 : surface bosselée (pierre, roche), creux et bosses de ± rough / 2, espacés d'environ `grain`.
    soft > 0 : passes de lissage qui arrondissent les plis là où deux formes se rejoignent (poignet, doigts)."""
    bm.normal_update()  # recalc_face_normals se fie aux normales en place : périmées, il retourne des morceaux
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new("_fusion")
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new("_fusion", mesh)
    bpy.context.scene.collection.objects.link(obj)
    rem = obj.modifiers.new("fusion", "REMESH")
    rem.mode = "VOXEL"
    rem.voxel_size = voxel
    rem.adaptivity = 0
    rem.use_smooth_shade = True
    if rough > 0:
        tex = bpy.data.textures.new("_rugosite", "CLOUDS")
        tex.noise_scale = grain
        tex.noise_depth = 2
        disp = obj.modifiers.new("rugosite", "DISPLACE")
        disp.texture = tex
        disp.strength = rough
    if soft > 0:
        sm = obj.modifiers.new("plis", "SMOOTH")
        sm.factor = 0.5
        sm.iterations = soft
    dec = obj.modifiers.new("allege", "DECIMATE")
    dg = bpy.context.evaluated_depsgraph_get()
    n = sum(len(p.vertices) - 2 for p in obj.evaluated_get(dg).data.polygons)
    dec.ratio = min(1.0, tris / max(n, 1))
    dg = bpy.context.evaluated_depsgraph_get()
    out = bmesh.new()
    ev = obj.evaluated_get(dg)
    out.from_mesh(ev.to_mesh())
    ev.to_mesh_clear()
    bpy.data.objects.remove(obj)
    bpy.data.meshes.remove(mesh)
    for f in out.faces:
        f.smooth = True
    return out


def join(bm, other) -> None:
    mesh = bpy.data.meshes.new("_join")
    other.to_mesh(mesh)
    other.free()
    bm.from_mesh(mesh)  # ajoute à ce qui est déjà dans bm
    bpy.data.meshes.remove(mesh)


def finish(name: str, bm, width: float = 0.06, segments: int = 1):
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    if width > 0 and LAYER in mesh.attributes:
        mod = obj.modifiers.new("biseau", "BEVEL")
        mod.limit_method = "WEIGHT"
        mod.width = width
        mod.segments = segments
        mod.harden_normals = True
        mod.use_clamp_overlap = True
    return obj


def tris(obj) -> int:
    ev = obj.evaluated_get(bpy.context.evaluated_depsgraph_get())
    return sum(len(p.vertices) - 2 for p in ev.data.polygons)


def export(objs, path: str) -> None:
    for o in bpy.data.objects:
        o.select_set(o in objs)
    bpy.ops.export_scene.fbx(filepath=path, object_types={"MESH"}, use_selection=True, use_mesh_modifiers=True,
                             use_triangles=True, bake_space_transform=True, path_mode="STRIP")
