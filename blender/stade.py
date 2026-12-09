# Arène sportive : le grand stade autour de la tribune (étage de gradins, bandeau lumineux, toit, projecteurs,
# spectateurs). Génère blender/stade.fbx : maillages nommés Stade_<Objet>.
# Relancer : blender -b -P blender/stade.py            (aperçu en plus : ... -- --preview chemin.png)
# Ensuite dans Studio : File › Import 3D de blender/stade.fbx, puis blender/stade.luau dans la barre de commande.
# Règles (comme inferno.py) : facettes plates, une couleur par maillage (la Color de la MeshPart).
# Repère : origine = centre du terrain, z = 0 = dessus du sol, 1 unité = 1 stud. Tout est un anneau autour du
# centre ; la tribune existante (rayon 61 → 74, 20 studs de haut) reste dedans, intacte.
# Le script affiche le centre et la taille de chaque pièce (lignes PIECE) : stade.luau les recopie pour les poser.
import math
import os
import random
import sys

import bmesh
import bpy
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
SEG = 128  # découpage du tour
AISLE_EVERY = 8  # une allée (escalier en béton) tous les 8 segments : 16 allées
ROWS = 14  # rangées du deuxième étage
ROW_R0, ROW_R1 = 78.5, 115.0  # premier et dernier bord des rangées
ROW_Z0, ROW_H = 30.0, 2.4  # hauteur de la première rangée, hauteur d'une marche
RED_SECTORS = (0, 4, 8, 12)  # secteurs (entre deux allées) aux sièges rouges, les autres sont bleus

COLORS = {
    "Concrete": "BEBEC3",  # comme les gradins de la tribune
    "SeatsBlue": "235AC8",  # comme les sièges de la tribune
    "SeatsRed": "CD3232",  # comme le muret
    "Metal": "2B2D33",  # comme les projecteurs
    "Roof": "E8EAEE",
    "Ribbon": "00C8FF",
    "Lights": "F4F8FF",
    "Crowd1": "FF2E88",
    "Crowd2": "00C8FF",
    "Crowd3": "F2F2F2",
    "Crowd4": "FFC83A",
    "Crowd5": "2A2F45",
    "Heads1": "F1C27D",
    "Heads2": "C68642",
    "Heads3": "8D5524",
}


def srgb(hexa: str):
    def lin(c):
        return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4

    return tuple(lin(int(hexa[i : i + 2], 16) / 255) for i in (0, 2, 4)) + (1,)


def finish(name: str, bm):
    lo = [min(v.co[i] for v in bm.verts) for i in range(3)]
    hi = [max(v.co[i] for v in bm.verts) for i in range(3)]
    print("PIECE", name, "centre", [round((a + b) / 2, 3) for a, b in zip(lo, hi)],
          "taille", [round(b - a, 3) for a, b in zip(lo, hi)])
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.001)
    for f in bm.faces:
        f.smooth = False
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    mat = bpy.data.materials.new(name)
    mat.diffuse_color = srgb(COLORS[name.removeprefix("Stade_")])
    mesh.materials.append(mat)
    print("     triangles:", sum(len(p.vertices) - 2 for p in mesh.polygons))
    return obj


def ring_pt(r: float, z: float, t: float) -> Vector:
    return Vector((r * math.cos(t), r * math.sin(t), z))


def quad(bm, pts):
    bm.faces.new([bm.verts.new(p) for p in pts])


def profile():
    """Coupe du stade, du terrain vers l'extérieur. La face visible est toujours du côté terrain / ciel du trait :
    marche vers l'extérieur → face vers le haut ; vers le haut → face vers le terrain ; vers le bas → vers l'extérieur."""
    p = [((72.5, 19.9), (76.5, 19.9), "Concrete")]  # coursive derrière la dernière rangée (sous les gradins existants)
    p.append(((76.5, 19.9), (76.5, 31.0), "Metal"))  # façade de l'étage (porte le bandeau lumineux)
    p.append(((76.5, 31.0), (78.5, 31.0), "Metal"))  # rambarde
    p.append(((78.5, 31.0), (78.5, ROW_Z0), "Metal"))
    depth = (ROW_R1 - ROW_R0) / ROWS
    for i in range(ROWS):
        r, z = ROW_R0 + i * depth, ROW_Z0 + i * ROW_H
        p.append(((r, z), (r + depth, z), "Seat"))
        if i < ROWS - 1:
            p.append(((r + depth, z), (r + depth, z + ROW_H), "Seat"))  # dossiers : ce qu'on voit du terrain
    top = ROW_Z0 + (ROWS - 1) * ROW_H
    p.append(((ROW_R1, top), (ROW_R1, 78.0), "Metal"))  # mur du fond
    p.append(((ROW_R1, 78.0), (88.0, 75.0), "Roof"))  # dessous du toit
    p.append(((88.0, 75.0), (88.0, 76.2), "Roof"))  # bord du toit
    p.append(((88.0, 76.2), (117.0, 79.2), "Roof"))  # dessus du toit
    p.append(((117.0, 79.2), (117.0, 0.0), "Metal"))  # façade extérieure
    return p


def bowl():
    bms = {k: bmesh.new() for k in ("Concrete", "SeatsBlue", "SeatsRed", "Metal", "Roof")}
    dt = 2 * math.pi / SEG
    for k in range(SEG):
        t0, t1 = k * dt, (k + 1) * dt
        sector = k // AISLE_EVERY
        for (r1, z1), (r2, z2), kind in profile():
            if kind == "Seat":
                kind = "Concrete" if k % AISLE_EVERY == 0 else ("SeatsRed" if sector in RED_SECTORS else "SeatsBlue")
            # ordre A, D, C, B : normale = Δr·haut − Δz·extérieur (voir profile)
            quad(bms[kind], [ring_pt(r1, z1, t0), ring_pt(r2, z2, t0), ring_pt(r2, z2, t1), ring_pt(r1, z1, t1)])
    return bms


def ribbon():
    """Bandeaux lumineux : sur la façade de l'étage (au-dessus de la tribune) et en haut du mur du fond."""
    bm = bmesh.new()
    dt = 2 * math.pi / SEG
    for k in range(SEG):
        t0, t1 = k * dt, (k + 1) * dt
        for r, z0, z1 in ((76.35, 23.0, 28.0), (ROW_R1 - 0.15, 68.0, 71.0)):  # façade de l'étage, mur du fond
            quad(bm, [ring_pt(r, z0, t0), ring_pt(r, z1, t0), ring_pt(r, z1, t1), ring_pt(r, z0, t1)])
    return finish("Stade_Ribbon", bm)


def box(bm, center: Vector, t: float, w: float, d: float, h: float, faces=("in", "out", "l", "r", "top", "bot")):
    """Boîte posée sur center (milieu du bas), tournée vers le centre du stade (angle t) : w le long du tour,
    d vers l'extérieur, h vers le haut. faces : lesquelles construire."""
    out = Vector((math.cos(t), math.sin(t), 0))
    side = Vector((-math.sin(t), math.cos(t), 0))
    up = Vector((0, 0, 1))

    def c(sx, sd, sh):
        return center + side * (sx * w / 2) + out * (sd * d / 2) + up * (sh * h)

    table = {
        "in": [c(-1, -1, 0), c(1, -1, 0), c(1, -1, 1), c(-1, -1, 1)],
        "out": [c(1, 1, 0), c(-1, 1, 0), c(-1, 1, 1), c(1, 1, 1)],
        "l": [c(-1, 1, 0), c(-1, -1, 0), c(-1, -1, 1), c(-1, 1, 1)],
        "r": [c(1, -1, 0), c(1, 1, 0), c(1, 1, 1), c(1, -1, 1)],
        "top": [c(-1, -1, 1), c(1, -1, 1), c(1, 1, 1), c(-1, 1, 1)],
        "bot": [c(-1, 1, 0), c(1, 1, 0), c(1, -1, 0), c(-1, -1, 0)],
    }
    for f in faces:
        quad(bm, table[f][::-1])  # coins listés dans le sens horaire vus de dehors : on les retourne


def lights(ribs):
    """32 projecteurs sous le bord du toit, et 32 poutres sous le toit (ajoutées au métal : ribs)."""
    lamps = bmesh.new()
    for i in range(32):
        t = (i + 0.5) * 2 * math.pi / 32
        box(lamps, ring_pt(89.0, 74.2, t), t, 4.0, 1.5, 0.8)
        # poutre : de r = 88 à 115, collée sous le toit (qui monte de 75 à 78)
        for j in range(9):
            r0, r1 = 88 + j * 3, 88 + (j + 1) * 3
            z0, z1 = 75 + (r0 - 88) / 27 * 3, 75 + (r1 - 88) / 27 * 3
            mid = ring_pt((r0 + r1) / 2, (z0 + z1) / 2 - 1.5, t)
            box(ribs, mid, t, 0.8, 3.0, 1.6, ("in", "l", "r", "bot"))
    return finish("Stade_Lights", lamps)


def crowd():
    """Spectateurs assis, moitié des places environ, hors allées : un corps (5 couleurs) et une tête (3 teintes)."""
    rnd = random.Random(7)
    bodies = [bmesh.new() for _ in range(5)]
    heads = [bmesh.new() for _ in range(3)]
    depth = (ROW_R1 - ROW_R0) / ROWS
    dt = 2 * math.pi / SEG
    count = 0
    for i in range(ROWS):
        r = ROW_R0 + i * depth + depth * 0.55
        z = ROW_Z0 + i * ROW_H
        n = int(2 * math.pi * r / 2.0)  # une place tous les 2 studs
        for s in range(n):
            t = (s + 0.5) * 2 * math.pi / n
            if int(t / dt) % AISLE_EVERY == 0 or rnd.random() > 0.45:
                continue
            p = ring_pt(r, z, t)
            box(rnd.choice(bodies), p, t, 1.4, 0.9, 1.6, ("in", "l", "r", "top"))
            box(rnd.choice(heads), p + Vector((0, 0, 1.6)) - Vector((math.cos(t), math.sin(t), 0)) * 0.05, t,
                0.9, 0.9, 0.9, ("in", "l", "r", "top"))
            count += 1
    print("spectateurs :", count)
    return [finish(f"Stade_Crowd{i + 1}", bm) for i, bm in enumerate(bodies)] + [
        finish(f"Stade_Heads{i + 1}", bm) for i, bm in enumerate(heads)
    ]


def preview(path):
    scene = bpy.context.scene
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    scene.collection.objects.link(cam)
    scene.camera = cam
    sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN"))
    sun.rotation_euler = (math.radians(40), 0, math.radians(-30))
    scene.collection.objects.link(sun)
    scene.render.engine = "BLENDER_WORKBENCH"
    scene.display.shading.color_type = "MATERIAL"
    scene.display.shading.light = "STUDIO"
    scene.display.shading.show_backface_culling = True  # comme Roblox
    scene.render.resolution_x, scene.render.resolution_y = 1400, 800
    # depuis le terrain (un joueur au bord, regarde vers l'autre bout) puis depuis la tribune
    for suffix, loc, rot in (("", (-50, 0, 5), (102, 0, -90)), ("_tribune", (68, 0, 24), (96, 0, 90)),
                             ("_ciel", (0, -260, 160), (58, 0, 0))):
        cam.location = loc
        cam.rotation_euler = tuple(math.radians(a) for a in rot)
        cam.data.lens = 18
        scene.render.filepath = path.replace(".png", suffix + ".png")
        bpy.ops.render.render(write_still=True)


def main():
    for o in list(bpy.data.objects):
        bpy.data.objects.remove(o)
    bms = bowl()
    lights(bms["Metal"])
    for k, bm in bms.items():
        finish("Stade_" + k, bm)
    ribbon()
    crowd()
    objs = [o for o in bpy.data.objects if o.name.startswith("Stade_")]
    total = sum(sum(len(p.vertices) - 2 for p in o.data.polygons) for o in objs)
    print("triangles en tout :", total)
    for o in objs:
        o.select_set(True)
    bpy.ops.export_scene.fbx(filepath=os.path.join(HERE, "stade.fbx"), object_types={"MESH"}, use_selection=True,
                             use_mesh_modifiers=False, bake_space_transform=True, path_mode="STRIP")
    if "--preview" in sys.argv:
        preview(sys.argv[sys.argv.index("--preview") + 1])


main()
