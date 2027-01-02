"""Complète arenes.json avec les FBX du dépôt, pour les maillages que Studio refuse de lire (publiés par un autre compte) :
blender -b -P completer.py -- <dossier>/arenes.json <racine du projet>"""
import glob
import json
import os
import sys

import bpy
import numpy as np

J, DEP = sys.argv[-2:]
d = json.load(open(J))
manque = {}
for ps in d["arenas"].values():
    for p in ps:
        if p[1] == "M" and not d["meshes"][p[7]]["v"]:
            manque[p[0].split(".")[-1]] = p[7]
for f in sorted(glob.glob(DEP + "/blender/*.fbx"), key=os.path.getsize):
    if not manque:
        break
    if "entrainement" in f or "halteres" in f:
        continue
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.fbx(filepath=f)
    dg = bpy.context.evaluated_depsgraph_get()
    for o in bpy.data.objects:
        n = o.name if o.name in manque else o.name.split(".")[0]
        if o.type != "MESH" or n not in manque:
            continue
        me = o.evaluated_get(dg).to_mesh()
        me.calc_loop_triangles()
        M = np.array(o.matrix_world)
        v = np.array([x.co for x in me.vertices]) @ M[:3, :3].T + M[:3, 3]
        v = np.stack([v[:, 0], v[:, 2], -v[:, 1]], 1)
        a, b = v.min(0), v.max(0)
        ms = np.array(d["meshes"][manque[n]]["ms"])
        k = ms / np.maximum(b - a, 1e-6)
        print("OK" if k.max() / max(k.min(), 1e-9) < 1.05 else "TAILLE DIFFERENTE", n, os.path.basename(f))
        if k.max() / max(k.min(), 1e-9) < 1.05:
            m = d["meshes"][manque.pop(n)]
            m["v"] = np.round((v - (a + b) / 2) * k, 4).ravel().tolist()
            m["f"] = [i for t in me.loop_triangles for i in t.vertices]
print("RESTE", list(manque))
json.dump(d, open(J, "w"))
