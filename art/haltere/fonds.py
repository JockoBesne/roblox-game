"""Prépare l'aperçu des effets (voir.py) : chaque haltère du Stade vu de dos comme en jeu, avec sa profondeur.
Usage : blender -b -P art/haltere/fonds.py -- dossier [--only 0-9,13]
Écrit aussi art/haltere/poids.json (avec les 60) : la place de chaque morceau du poids droit, dont effets_halteres.py se sert pour poser les effets."""
import json
import os
import sys

import bpy
import numpy as np

ICI = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(ICI, "..", "..", "blender"))
import halteres as h  # noqa: E402

W, H = 720, 512


def lire(chemin):
    im = bpy.data.images.load(chemin)
    im.colorspace_settings.name = "Non-Color"
    a = np.empty(len(im.pixels), np.float32)
    im.pixels.foreach_get(a)
    a = a.reshape(im.size[1], im.size[0], 4)[::-1].copy()
    bpy.data.images.remove(im)
    return a


def profondeur():
    m = bpy.data.materials.get("Profondeur") or bpy.data.materials.new("Profondeur")
    m.use_nodes = True
    n, l = m.node_tree.nodes, m.node_tree.links
    n.clear()
    cam, e, out = n.new("ShaderNodeCameraData"), n.new("ShaderNodeEmission"), n.new("ShaderNodeOutputMaterial")
    l.new(cam.outputs["View Z Depth"], e.inputs[0])
    l.new(e.outputs[0], out.inputs[0])
    return m


def photo(dossier, t, objs, corps, **infos):
    """Range dans T<t>.npz l'image, le masque du contour, la distance de chaque pixel et la caméra (voir.py)."""
    r, cam, f = bpy.context.scene.render, bpy.context.scene.camera, {}
    bpy.context.view_layer.update()
    for nom, args in (("art", (objs, corps)), ("masque", (objs, corps, True))):
        h.shot(f"{dossier}/_{t}_{nom}.png", *args)
        f[nom] = lire(f"{dossier}/_{t}_{nom}.png")
    m = profondeur()
    garde = [(x, x.data.materials[0]) for x in (*objs, *corps)]
    for x, _ in garde:
        x.data.materials[0] = m
    s = r.image_settings
    s.file_format, s.color_depth = "OPEN_EXR", "32"
    r.filepath = f"{dossier}/_{t}_z.exr"
    bpy.ops.render.render(write_still=True)
    s.file_format, s.color_depth = "PNG", "8"
    for x, mat in garde:
        x.data.materials[0] = mat
    z = lire(f"{dossier}/_{t}_z.exr")
    f["z"] = np.where(z[..., 3] > 0.5, z[..., 0] / np.maximum(z[..., 3], 1e-3), 1e6)
    np.savez(f"{dossier}/T{t}.npz", **f, cam=np.array(cam.matrix_world), angle=cam.data.angle, **infos)


def demande():
    """(dossier, paliers demandés) d'après la ligne de commande ; prépare une scène vide."""
    argv = sys.argv[sys.argv.index("--") + 1:]
    os.makedirs(argv[0], exist_ok=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    h.stage()
    return os.path.abspath(argv[0]), [t for x in argv[2].split(",") for t in range(int(x.split("-")[0]), int(x.split("-")[-1]) + 1)] if len(argv) > 2 else range(60)


def main():
    dossier, only = demande()
    r = bpy.context.scene.render
    r.resolution_x, r.resolution_y = W, H
    poids = {}
    for t in only:
        objs, corps = h.build(t), h.player(h.size(t))
        pts = np.array([v.co for x in objs for v in x.data.vertices])
        k, x0 = h.size(t), h.reach(t)
        poids[t] = {}
        for x in objs:
            p = np.array([v.co for v in x.data.vertices])
            p = p[p[:, 0] >= x0 - 0.01]
            if len(p):  # Blender (x, y, z) -> Roblox (x, z, -y) : le beau côté, vers la caméra, est +Z
                lo, hi = p.min(0), p.max(0)
                poids[t][x.name.split(f"T{t}")[1]] = [round(float(v), 2) for v in (lo[0], hi[0], lo[2], hi[2], -hi[1], -lo[1])]
        demi = max(pts[:, 0].max(), (pts[:, 2].max() - h.FEET * k) * 0.82, 6.4) * 1.12
        mid = h.FEET * k + demi * 0.62
        h.look(0, 12, max(13 * k * 1.25, demi * 1.7), (0, 0, mid), demi * 2.45)
        photo(dossier, t, objs, corps, sol=h.FEET * k, bouge=0.6 * k)
        for x in (*objs, *corps):
            bpy.data.objects.remove(x)
    if len(poids) == 60:
        lignes = ",\n".join(f' "{t}": {json.dumps(p)}' for t, p in poids.items())
        open(os.path.join(ICI, "poids.json"), "w", newline="\n").write("{\n" + lignes + "\n}\n")
    json.dump({t: h.HALTERES[t][0] for t in range(60)}, open(f"{dossier}/noms.json", "w", encoding="utf-8"))


if __name__ == "__main__":
    main()
