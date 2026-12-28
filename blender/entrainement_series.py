# Commun aux arènes libres où chaque palier est un objet différent (#310) : Forest (entrainement_forest.py) et Néon
#   (entrainement_neon60.py). Construit les dessins, les contrôle, les photographie.
# Un palier (Gear) : nom, dessin, tour vers la caméra, couleurs {nom: hex} ; « * » après l'hex = lumineux, « ! » = métal.
# Pour Studio : exporter() écrit les FBX, montage() les données de entrainement_series.luau, qui monte les paliers après l'import.
# Dessin : z vers le haut, face visible vers -Y (la caméra du jeu), environ 2 de large ; p(couleur) donne le maillage de cette
# couleur, p(couleur, True) un calque à plat. Outils : formes.py.
import math
import os
import re
import sys
from typing import NamedTuple

import bmesh
import bpy
from mathutils import Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import objets as o  # noqa: E402
import relief  # noqa: E402


class Gear(NamedTuple):
    name: str
    draw: object
    turn: float
    colors: dict
    seat: tuple = (0, 0, 0)  # point du dessin posé sur le joueur (Forest) ou traversé par la barre (Néon)


class Made(NamedTuple):
    objs: list
    low: Vector
    high: Vector
    tris: int


def material(look: str):
    if look in bpy.data.materials:
        return bpy.data.materials[look]
    hexa = look.rstrip("*!")
    mat = bpy.data.materials.new(look)
    mat.use_nodes = True
    mat.use_backface_culling = True  # comme Roblox : une face à l'envers se voit
    b = mat.node_tree.nodes["Principled BSDF"].inputs
    b["Base Color"].default_value = o.srgb(hexa)
    b["Metallic"].default_value, b["Roughness"].default_value = (0.6, 0.38) if "!" in look else (0, 0.75)
    if "*" in look:
        b["Base Color"].default_value = (0, 0, 0, 1)
        b["Emission Color"].default_value, b["Emission Strength"].default_value = o.srgb(hexa), 1.0
    return mat


def build(gears, prefix: str, limit: int, tiers=None) -> dict:
    """{palier: Made}, chaque objet nommé <prefix><palier><Couleur>, tourné vers la caméra, siège en (0, 0, 0)."""
    built, wrong = {}, []
    for t in tiers if tiers is not None else sorted(gears):
        g, parts = gears[t], {}
        same = {look: c for c, look in reversed(g.colors.items())}  # même code couleur : une seule pièce
        g.draw(lambda color, flat=False: parts.setdefault((same.get(g.colors.get(color), color), flat), bmesh.new()))
        objs = []
        for color in sorted({c for c, _ in parts}):
            assert color in g.colors, f"palier {t + 1} : il manque la couleur {color}"
            assert re.fullmatch("[A-Z][a-z]+", color), f"{color} : un seul mot, une majuscule"
            bm = parts.get((color, False)) or bmesh.new()
            relief.mark(bm)
            if (color, True) in parts:
                relief.join(bm, parts[color, True])
            obj = relief.finish(f"{prefix}{t:02d}{color}", bm, 0)
            obj.data.transform(o.rot("Z", g.turn) @ o.T(-Vector(g.seat)))
            obj.data.set_sharp_from_angle(angle=math.radians(35))
            obj.data.materials.append(material(g.colors[color]))
            obj.hide_render = True
            objs.append(obj)
        co = [v.co for x in objs for v in x.data.vertices]
        low, high = (Vector([f(v[k] for v in co) for k in range(3)]) for f in (min, max))
        tris = sum(map(relief.tris, objs))
        built[t] = Made(objs, low, high, tris)
        d = high - low
        print(f"PALIER {t + 1:2d} {g.name:24s} {tris:5d} triangles, {len(objs)} couleurs, {d.x:.2f} x {d.y:.2f} x {d.z:.2f}, z de {low.z:.2f} à {high.z:.2f}")
        if tris > limit:
            wrong.append(f"{g.name} {tris}")
    if wrong:
        print(f"TROP LOURD ({limit} au plus) :", ", ".join(wrong))
    return built


def size(made: Made) -> float:
    """Taille qu'on perçoit de face : un objet tout en longueur paraît plus petit qu'un bloc de même largeur."""
    d = made.high - made.low
    return math.sqrt(d.x * d.z)


# --- Studio ----------------------------------------------------------------------------------------------------------
def miroir(made: Made, prefix: str, copie: str) -> list:
    """Les mêmes pièces en miroir (x devient -x), nommées <copie>… : Roblox ne sait pas retourner un maillage."""
    objs = []
    for x in made.objs:
        c = x.copy()
        c.name, c.data = x.name.replace(prefix, copie), x.data.copy()
        c.data.transform(Matrix.Diagonal((-1, 1, 1, 1)))
        c.data.flip_normals()
        bpy.context.scene.collection.objects.link(c)
        objs.append(c)
    return objs


def boite(obj):
    """Taille et centre dans le repère du jeu : x = X, y = Z, z = -Y d'ici."""
    co = [v.co for v in obj.data.vertices]
    a, b = (Vector([f(v[k] for v in co) for k in range(3)]) for f in (min, max))
    d, mid = b - a, (a + b) / 2
    assert min(d) > 0.005, f"{obj.name} : pièce sans épaisseur"
    return (d.x, d.z, d.y), (mid.x, mid.z, -mid.y)


def exporter(objs, path: str) -> None:
    """Un palier tous les 4 studs sur X dans le fichier : le script de montage en déduit si l'import a tout retourné."""
    for x in objs:
        n = re.search(r"\d\d", x.name)
        x.location = (4 * int(n[0]) if n else 240, 0, 0 if "_Gear" in x.name else 4)
    relief.export(objs, path)


def montage(theme: str, objs, tiers: dict) -> None:
    """Écrit le bloc <theme> de entrainement_series.luau. tiers : palier -> (nom, taille du joueur, [(préfixe des pièces, échelle, x, y, z)],
    {couleur: hex}, [(nom, hex, de, à, rayon)] pour les tiges couchées sur X)."""
    lines, volume = ["DATA." + theme + " = {", "\tPARTS = {"], {}
    for x in objs:
        d, mid = boite(x)
        volume[x.name] = d[0] * d[1] * d[2]
        lines.append(f"\t\t{x.name} = {{ {', '.join(f'{v:.4f}' for v in (*d, *mid))} }},")
    lines += ["\t},", "\tTIERS = {"]
    for t, (name, body, groups, colors, rods) in tiers.items():
        # la plus grosse pièce d'abord : ExerciseFx.tower prend la première de Forest T9 pour en faire une butte
        used = sorted((c for c in colors if any(g[0] + c in volume for g in groups)), key=lambda c: -max(volume.get(g[0] + c, 0) for g in groups))
        text = [", ".join(f'{{ "{g[0]}", {", ".join(f"{v:.4f}" for v in g[1:])} }}' for g in groups),
                ", ".join(f'{{ "{c}", "{colors[c]}" }}' for c in used),
                ", ".join(f'{{ "{r[0]}", "{r[1]}", {", ".join(f"{v:.4f}" for v in r[2:])} }}' for r in rods)]
        lines.append(f'\t\t[{t}] = {{ "{name}", {body:.4f}, ' + ", ".join(f"{{ {q} }}" if q else "{}" for q in text) + " },")
    lines += ["\t},", "}"]
    path = os.path.join(HERE, "entrainement_series.luau")
    text = open(path, encoding="utf-8").read()
    head, tail = text.index(f"-- <{theme}>\n") + len(f"-- <{theme}>\n"), text.index(f"-- </{theme}>")
    open(path, "w", encoding="utf-8", newline="\n").write(text[:head] + "\n".join(lines) + "\n" + text[tail:])
    print(f"MONTAGE {theme} : {len(tiers)} paliers, {len(objs)} pièces")


# --- Aperçu ----------------------------------------------------------------------------------------------------------
def copy(made: Made, m) -> None:
    for x in made.objs:
        c = x.copy()
        bpy.context.scene.collection.objects.link(c)
        c.hide_render = False
        c.matrix_world = m


def solid(bm, look: str, m=o.I):
    obj = relief.finish("decor", bm, 0)
    obj.matrix_world = m
    obj.data.materials.append(material(look))
    return obj


def label(s: str, at, size_: float, look: str):
    bm = bmesh.new()
    o.text(bm, s, at, size_, 0.01)
    solid(bm, look)


def studio(width: int, height: int, sky, suns):
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_EEVEE"
    scene.eevee.taa_render_samples = 16
    scene.render.resolution_x, scene.render.resolution_y = width, height
    scene.view_settings.view_transform = "Standard"
    world = scene.world = bpy.data.worlds.new("w")
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs[0].default_value = (*sky, 1)
    for angle, energy, color in suns:
        sun = bpy.data.objects.new("s", bpy.data.lights.new("s", "SUN"))
        sun.data.energy, sun.data.color, sun.rotation_euler = energy, color, [math.radians(a) for a in angle]
        scene.collection.objects.link(sun)
    scene.camera = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    scene.camera.data.clip_end = 5000
    scene.collection.objects.link(scene.camera)


def shot(path: str, eye, target, lens: float = 26, ortho: float = 0):
    cam = bpy.context.scene.camera
    cam.data.type = "ORTHO" if ortho else "PERSP"
    cam.data.ortho_scale, cam.data.lens = ortho or 1, lens
    cam.location = eye
    cam.rotation_euler = (Vector(target) - Vector(eye)).to_track_quat("-Z", "Y").to_euler()
    bpy.context.scene.render.filepath = path
    bpy.ops.render.render(write_still=True)
    print("IMAGE", path)


def planche(gears, built: dict, path: str, sky, suns, ink: str, cols: int = 0, tilt: float = 0.2, back: bool = False):
    """Les objets seuls, de près, tous à la même taille."""
    count = len(built)
    cols = cols or min(count, 5 if count > 4 else count)
    rows = math.ceil(count / cols)
    for i, (t, made) in enumerate(built.items()):
        k = 2.3 / max(made.high.x - made.low.x, (made.high.z - made.low.z) * 1.02)
        x, z = (i % cols) * 2.9, -(i // cols) * 3.1
        mid = (made.low + made.high) / 2
        copy(made, o.T((x, 0, z)) @ Matrix.Scale(k, 4) @ o.rot("Z", 180 if back else 0) @ o.T((-mid.x, -mid.y, -mid.z)))
        label(f"{t + 1}. {gears[t].name}", (x, -9, z - 1.42 + 9 * tilt), min(0.2, 3.4 / len(gears[t].name)), ink)
    studio(480 * cols, 513 * rows, sky, suns)
    mid = (1.45 * (cols - 1), 0, -1.55 * (rows - 1) - 0.08)
    shot(path, (mid[0], -100, mid[2] + 100 * tilt), mid, ortho=max(2.9 * cols, 3.1 * rows))
