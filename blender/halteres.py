# Haltères de l'arène libre du Stade (#224) : chaque poids prend la forme de son nom (Texts.Training.Gear, T0 à T59).
# DA (BBCypher, 24/12/2026) : on reconnaît l'haltère à son ombre ; volumes massifs, 2 ou 3 couleurs franches, pas de
# visage, un seul effet fort. Le contour noir est ajouté par le jeu (Controllers/ExerciseFx), pas dessiné ici.
# Taille : taille(t) studs, chacun 4,8 % plus grand que le précédent, le dernier 1,8 fois ; à la fin le joueur est minuscule entre deux poids.
# Contrat : X = longueur de la barre, (0, 0, 0) = Grip ; rien à moins de reach(t) studs du centre sauf la barre (mains,
# tête) ; rien plus bas que radius(t), sinon le poids touche le sol pendant le squat : ce qui dépasse monte au-dessus de la
# barre. Paul fait reculer la caméra avec la taille (accord du 24/12/2026 sur #224).
# L'avant des poids (-Y) regarde la caméra du jeu, qui est derrière le joueur.
# Aperçu : blender -b -P blender/halteres.py -- --preview dossier [--only 0-9,13] [--biais]   puis   python blender/halteres_planche.py dossier
# Tailles  : blender -b -P blender/halteres.py -- --frise dossier --only 0,9,19,29,39,49,59   puis   python blender/halteres_planche.py --frise dossier sortie.png
# Import   : blender -b -P blender/halteres.py -- --fbx [--only 59 : halteres_T59.fbx, un seul palier à réimporter]   ->   blender/halteres_1.fbx à halteres_6.fbx (une famille de 10 par fichier)
#            et les données de blender/halteres.luau, qui monte les 60 modèles dans Studio
import math
import os
import json
import sys

import bmesh
import bpy
import numpy as np
from bpy_extras.object_utils import world_to_camera_view
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import objets as o  # noqa: E402
import relief  # noqa: E402
from halteres_dessins import HALTERES  # noqa: E402
from halteres_formes import ATTACHE, radius, reach, size, taille  # noqa: E402

MAX_TRIS = 4000  # un seul haltère à l'écran (accord de Paul sur #224)
GAP = 60.0  # studs entre deux paliers dans le FBX, sur Y
FEET = -4.0  # semelles du joueur sous la barre, à taille 1
V = Vector
WRONG: list[str] = []  # paliers trop lourds ou qui touchent le sol


def mirror(bm):
    """Ajoute le côté gauche : le reflet du droit."""
    new = bmesh.ops.duplicate(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:])["geom"]
    for v in new:
        if isinstance(v, bmesh.types.BMVert):
            v.co.x = -v.co.x
    bmesh.ops.reverse_faces(bm, faces=[f for f in new if isinstance(f, bmesh.types.BMFace)])


def material(code: str):
    if code in bpy.data.materials:
        return bpy.data.materials[code]
    mat = bpy.data.materials.new(code)
    mat.use_nodes = True
    mat.use_backface_culling = True  # comme Roblox : une face à l'envers se voit
    b, rgb = mat.node_tree.nodes["Principled BSDF"].inputs, o.srgb(code[:6])
    b["Base Color"].default_value = rgb
    b["Roughness"].default_value = 0.35 if code.endswith("+") else 0.55
    b["Metallic"].default_value = 0.35 if code.endswith("+") else 0
    b["Specular IOR Level"].default_value = 0 if code.startswith("000000") else 0.5
    b["Emission Color"].default_value, b["Emission Strength"].default_value = rgb, 0.75 if code.endswith("*") else 0
    if code.endswith("~"):  # verre
        b["Alpha"].default_value = 0.25
        mat.surface_render_method = "BLENDED"
    return mat


def plein(bms, lo, hi, n: int = 90) -> float:
    """Part du cadre (largeur x hauteur) couverte par l'ombre du poids, vu de dos."""
    grid = np.zeros((n, n), bool)
    for bm in bms:
        for tri in bm.calc_loop_triangles():
            p = np.array([((q.vert.co.x - lo[0]) / (hi[0] - lo[0]), (q.vert.co.z - lo[2]) / (hi[2] - lo[2])) for q in tri]) * n
            (x0, y0), (x1, y1) = np.floor(p.min(0)).astype(int), np.ceil(p.max(0)).astype(int)
            x, y = np.meshgrid(np.arange(x0, x1) + 0.5, np.arange(y0, y1) + 0.5)
            side = [(p[i - 2][0] - p[i][0]) * (y - p[i][1]) - (p[i - 2][1] - p[i][1]) * (x - p[i][0]) for i in range(3)]
            grid[y0:y1, x0:x1] |= np.all([s >= 0 for s in side], 0) | np.all([s <= 0 for s in side], 0)
    return float(grid.mean())


def poser(t: int, parts: dict) -> float:
    """Met le poids à taille(t), contre les mains et au-dessus du sol, puis ajoute la barre jusqu'au poids. Renvoie l'échelle."""
    fixed = {c: parts.pop(c) for c in list(parts) if c.endswith("!")}
    lo, hi = o.bounds(parts.values())
    # moitié cadre, moitié ombre : un poids fin ou ajouré ne paraît pas plus petit que son voisin plein
    k = taille(t) / math.sqrt((hi[0] - lo[0]) * (hi[2] - lo[2])) * (0.6 / plein(parts.values(), lo, hi)) ** 0.25
    lift, x0 = max(0.0, -lo[2] * k - radius(t)), reach(t)
    for bm in parts.values():
        for v in bm.verts:
            v.co = V(((v.co.x - lo[0]) * k + x0, v.co.y * k, v.co.z * k + lift))
    trees, hits = [BVHTree.FromBMesh(bm) for bm in parts.values()], []
    for dy in (0, 0.02, -0.02, 0.04, -0.04):  # la barre est épaisse : elle peut toucher le poids un peu à côté de son axe
        hits = hits or [h for h in (tree.ray_cast(V((x0 - 0.5, 0.011 + dy * taille(t), 0.013)), V((1, 0, 0)))[0] for tree in trees) if h]
    if not hits:
        WRONG.append(f"T{t} (la barre passe à côté)")
        return k
    end = min(h.x for h in hits)
    color, r = ATTACHE.get("bague") or (ATTACHE["barre"], 0.36)
    r *= 0.75 + taille(t) / 16
    grip, sleeve = parts.setdefault(ATTACHE["barre"], bmesh.new()), parts.setdefault(color, bmesh.new())
    o.rod(grip, (0, 0, 0), (x0, 0, 0), 0.14 * size(t), 0.14 * size(t), 8)
    if end > x0 + 0.2:  # manchon, quand le poids commence plus loin que les mains
        o.rod(sleeve, (x0 - 0.05, 0, 0), (end, 0, 0), max(r * 0.5, 0.2), max(r * 0.5, 0.2), 8)
    a, b = max(x0 - 0.15, end - r * 0.8), end + min(r * 1.2, taille(t) * 0.12)
    o.lathe(sleeve, [(a, 0), (a, r * 0.8), (a + r * 0.2, r), (b, r), (b, 0)], o.rot("Y", 90), 10)
    for c, bm in fixed.items():
        relief.join(parts.setdefault(c[:-1], bmesh.new()), bm)
    return k


def build(t: int):
    name, draw, colors, flat, bevel = HALTERES[t]
    parts, objs, tris = {}, [], 0
    ATTACHE.clear()
    draw(lambda color: parts.setdefault(color, bmesh.new()), reach(t), radius(t))
    k = poser(t, parts)
    lo, hi = o.bounds(parts.values())
    for color, bm in sorted(parts.items()):
        relief.mark(bm)
        for f in bm.faces:
            f.smooth = color not in flat
        mirror(bm)
        obj = relief.finish(f"Sport_T{t}{color}", bm, bevel.get(color, 0) * k)
        obj.data.materials.append(material(colors[color]))
        tris += relief.tris(obj)
        objs.append(obj)
    print(f"T{t} {name} : taille {taille(t):.1f}, largeur {2 * hi[0]:.1f}, haut {hi[2]:.1f}, bas {lo[2]:.2f} (limite {-radius(t):.2f}), triangles {tris}")
    if tris > MAX_TRIS or lo[2] < -radius(t) - 0.05 or set(parts) != set(colors):
        WRONG.append(f"T{t}")
    return objs


# --- Aperçu : la vue du jeu, derrière le joueur ------------------------------------------------------------------------
def player(k: float):
    """Personnage R15 en blocs, barre sur la nuque : il regarde +Y, la caméra est derrière lui."""
    skin_, shirt, pants = bmesh.new(), bmesh.new(), bmesh.new()
    o.box(shirt, (0, 0.68, -0.95), (2, 1, 1.9))
    o.box(skin_, (0, 0.72, 0.68), (1.15, 1.15, 1.15))
    for s in (-1, 1):
        o.box(pants, (s * 0.52, 0.68, -2.95), (0.94, 1, 2.1))
        for a, b in (((s * 1.4, 0.6, -0.35), (s * 1.85, 0.5, -1.25)), ((s * 1.85, 0.5, -1.25), (s * 1.62, 0.02, 0.12))):
            m = o.along(a, b)
            o.box(shirt if a[2] > -1 else skin_, (0, 0, 0), (0.72, 0.72, (V(b) - V(a)).length + 0.35), m)
    out = []
    for bm, code in ((skin_, "F2C08A"), (shirt, "3E7BFA"), (pants, "2B3350")):
        relief.mark(bm)
        obj = relief.finish("Joueur", bm, 0.08, 2)
        obj.matrix_world = Matrix.Scale(k, 4)
        obj.data.materials.append(material(code))
        out.append(obj)
    return out


def stage():
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_EEVEE"
    scene.eevee.taa_render_samples = 8
    scene.render.resolution_x, scene.render.resolution_y = 900, 640
    scene.view_settings.view_transform = "Standard"
    scene.render.film_transparent = True
    world = bpy.data.worlds.new("w")
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs[0].default_value = (0.55, 0.6, 0.72, 1)
    scene.world = world
    for angle, energy in (((48, 0, -32), 2.6), ((60, 0, 55), 0.7)):
        sun = bpy.data.objects.new("s", bpy.data.lights.new("s", "SUN"))
        sun.data.energy, sun.rotation_euler = energy, [math.radians(a) for a in angle]
        scene.collection.objects.link(sun)
    scene.camera = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    scene.collection.objects.link(scene.camera)


def look(yaw: float, pitch: float, far: float, at, wide: float):
    cam = bpy.context.scene.camera
    a, e = math.radians(yaw), math.radians(pitch)
    back = V((math.sin(a) * math.cos(e), -math.cos(a) * math.cos(e), math.sin(e)))
    cam.location = V(at) + back * far
    cam.rotation_euler = back.to_track_quat("Z", "Y").to_euler()
    cam.data.angle = 2 * math.atan(wide / 2 / far)
    cam.data.clip_end = 2000


def shot(path: str, weights=(), body=(), mask: bool = False):
    """mask : poids en blanc, joueur en noir, pour ajouter le contour noir du jeu (halteres_planche.py)."""
    kept = [(x, x.data.materials[0]) for x in (*weights, *body)]
    if mask:
        for color, objs in (("FFFFFF", weights), ("000000", body)):
            mat = bpy.data.materials.get("masque" + color) or bpy.data.materials.new("masque" + color)
            mat.use_nodes = True
            nodes, links = mat.node_tree.nodes, mat.node_tree.links
            nodes.clear()
            e, out = nodes.new("ShaderNodeEmission"), nodes.new("ShaderNodeOutputMaterial")
            e.inputs[0].default_value = o.srgb(color)
            links.new(e.outputs[0], out.inputs[0])
            for x in objs:
                x.data.materials[0] = mat
    bpy.context.scene.render.filepath = path
    bpy.ops.render.render(write_still=True)
    for x, mat in kept:
        x.data.materials[0] = mat


def montage(parts: list[str]):
    """Écrit dans halteres.luau les tailles, positions et couleurs des maillages exportés."""
    lines = ["-- stylua: ignore start", "local PARTS: { [string]: { number } } = {", *parts, "}", "local TIERS: { [number]: { any } } = {"]
    for t, (name, _, colors, _, _) in sorted(HALTERES.items()):
        lines.append(f'\t[{t}] = {{ "{name}", {{ ' + ", ".join(f'{c} = "{h}"' for c, h in sorted(colors.items())) + " } },")
    lines += ["}", "-- stylua: ignore end"]
    path = os.path.join(HERE, "halteres.luau")
    text = open(path, encoding="utf-8").read()
    head, tail = text.index("-- <données>\n") + len("-- <données>\n"), text.index("-- </données>")
    open(path, "w", encoding="utf-8", newline="\n").write(text[:head] + "\n".join(lines) + "\n" + text[tail:])


if __name__ == "__main__":
    bpy.ops.wm.read_factory_settings(use_empty=True)
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    only = [t for x in argv[argv.index("--only") + 1].split(",") for t in range(int(x.split("-")[0]), int(x.split("-")[-1]) + 1) if t in HALTERES] if "--only" in argv else sorted(HALTERES)
    if "--fbx" in argv:  # une famille par fichier : si un import échoue, on ne relance que celui-là
        parts = []
        for first in sorted({t // 10 * 10 for t in only}):
            objs = []
            for t in (t for t in only if t // 10 * 10 == first):
                for x in build(t):
                    lo, hi = (V([f(v.co[k] for v in x.data.vertices) for k in range(3)]) for f in (min, max))
                    # Blender (x, y, z) devient (x, z, -y) : le beau côté (-Y) vers +Z, dans le dos du joueur
                    parts.append(f"\t{x.name} = {{ " + ", ".join(f"{v:.3f}" for v in (hi.x - lo.x, hi.z - lo.z, hi.y - lo.y, (hi.z + lo.z) / 2, -(hi.y + lo.y) / 2)) + " },")
                    x.location.y = GAP * (t - first)
                    objs.append(x)
            bpy.context.view_layer.update()
            file = f"halteres_T{only[0]}.fbx" if len(only) == 1 else f"halteres_{first // 10 + 1}.fbx"
            relief.export(objs, os.path.join(HERE, file))
            print(f"{file} : {len(objs)} maillages")
            for x in objs:
                bpy.data.objects.remove(x)
        assert not WRONG, f"hors contrat : {', '.join(WRONG)}"
        if len(only) == 60:
            montage(parts)
        sys.exit()
    if "--frise" in argv:  # quelques haltères côte à côte, à la même échelle
        stage()
        scene, cursor, all_w, all_b, spots = bpy.context.scene, 0.0, [], [], []
        for t in only:
            weights, body = build(t), player(size(t))
            wide = max(v.co.x for x in weights for v in x.data.vertices)
            cursor += wide + 1.5
            for x in (*weights, *body):
                x.location = (cursor, 0, -FEET * size(t))
            spots.append((t + 1, HALTERES[t][0], cursor))
            cursor += wide + 1.5
            all_w, all_b = all_w + weights, all_b + body
        cam = scene.camera
        cam.data.type, cam.data.ortho_scale, cam.data.clip_end = "ORTHO", cursor, 2000
        high = max(cursor * 0.2, max(v.co.z + x.location.z for x in all_w for v in x.data.vertices) + 5)
        cam.location, cam.rotation_euler = (cursor / 2, -300, high / 2 - 3), (math.radians(90), 0, 0)
        scene.render.resolution_x, scene.render.resolution_y = 2600, round(2600 * high / cursor)
        out = argv[argv.index("--frise") + 1]
        os.makedirs(out, exist_ok=True)
        shot(os.path.join(out, "frise.png"), all_w, all_b)
        shot(os.path.join(out, "frise_masque.png"), all_w, all_b, True)
        json.dump([(n, name, x / cursor) for n, name, x in spots] + [(high - 3) / high], open(os.path.join(out, "frise.json"), "w", encoding="utf-8"))
        sys.exit()
    folder = argv[argv.index("--preview") + 1]
    os.makedirs(folder, exist_ok=True)
    stage()
    names = {}
    for t in only:
        weights, body = build(t), player(size(t))
        pts = [v.co for x in weights for v in x.data.vertices]
        half = max(max(q.x for q in pts), (max(q.z for q in pts) - FEET * size(t)) * 0.82, 6.4)  # tout tient dans l'image, joueur compris
        mid = FEET * size(t) + half * 0.54  # les pieds au même endroit de l'image à tous les paliers
        for view, (yaw, pitch, at, wide) in {"dos": (0, 12, (0, 0, mid + half * 0.08), half * 2.45), "biais": (-32, 16, (half * 0.12, 0, mid), half * 2.15)}.items():
            if view == "biais" and "--biais" not in argv:
                continue
            look(yaw, pitch, max(13 * size(t) * 1.25, half * 1.7), at, wide)
            if view == "dos":  # où sont les pieds dans l'image, pour y poser le sol
                bpy.context.view_layer.update()
                names[t] = (HALTERES[t][0], 1 - world_to_camera_view(bpy.context.scene, bpy.context.scene.camera, V((0, 0, FEET * size(t)))).y)
            shot(os.path.join(folder, f"T{t}_{view}.png"), weights, body)
            shot(os.path.join(folder, f"T{t}_{view}_masque.png"), weights, body, True)
        for x in body:
            x.hide_render = True
        look(24, 17, half * 6, (0, 0, half * 0.12), half * 2.3)  # la vignette du prochain haltère : son ombre
        shot(os.path.join(folder, f"T{t}_ombre.png"), weights, (), True)
        for x in (*weights, *body):
            bpy.data.objects.remove(x)
    json.dump(names, open(os.path.join(folder, f"noms_{only[0]}_{only[-1]}.json"), "w", encoding="utf-8"))
    assert not WRONG, f"hors contrat : {', '.join(WRONG)}"
