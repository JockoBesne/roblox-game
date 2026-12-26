"""Prépare l'aperçu des effets des pierres (art/haltere/voir.py --pierres) : chaque pierre de Forest vue de derrière le joueur, comme en jeu.
Usage : blender -b -P art/pierre/fonds.py -- dossier [--only 10-59]
Écrit aussi art/pierre/lieux.json : pour chaque forme, son cadre, la place de ses détails (chapeaux, runes, cristaux…) et sa surface côté
caméra, dont effets_pierres.py se sert pour poser les effets."""
import json
import os
import sys

import bpy
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

ICI = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [os.path.join(ICI, "..", "haltere"), os.path.join(ICI, "..", "..", "blender")]
import entrainement as e  # noqa: E402
import fonds  # noqa: E402

PAS = 20  # surface relevée tous les 1/20 du cadre


def details(me, y0):
    """Cadres [x0, x1, y0, y1, z0, z1] des morceaux séparés d'un maillage, ceux qui se touchent réunis. Roblox : +Z vers la caméra."""
    chef = list(range(len(me.vertices)))

    def f(a):
        while chef[a] != a:
            a = chef[a]
        return a
    vus = {}
    for v in me.vertices:
        chef[f(v.index)] = f(vus.setdefault(tuple(round(q, 3) for q in v.co), v.index))
    for a in me.edges:
        chef[f(a.vertices[0])] = f(a.vertices[1])
    lots = {}
    for v in me.vertices:
        lots.setdefault(f(v.index), []).append((v.co.x, v.co.z, y0 - v.co.y))
    b = [[g(p[j] for p in q) for j in range(3) for g in (min, max)] for q in lots.values()]
    i = 0
    while i < len(b):
        for j in range(i + 1, len(b)):
            if all(b[i][k] - 0.6 < b[j][k + 1] and b[j][k] - 0.6 < b[i][k + 1] for k in (0, 2, 4)):
                c = b.pop(j)
                b[i] = [g(b[i][k], c[k]) for k, g in enumerate((min, max) * 3)]
                i = -1
                break
        i += 1
    return [[round(q, 1) for q in c] for c in sorted(b, key=lambda c: -c[3])]


def lieux(objs, forme):
    y0 = e.GAP * forme
    pts, faces, out = [], [], {}
    for x in objs:
        n, nom = len(pts), x.name.split(f"_T{forme}")[1]
        pts += [v.co for v in x.data.vertices]
        faces += [[i + n for i in p.vertices] for p in x.data.polygons]
        if nom in ("Cap", "Rune", "Gem", "Leaf", "Water"):
            out[nom] = details(x.data, y0)
    lo, hi = (Vector([g(p[k] for p in pts) for k in range(3)]) for g in (min, max))
    arbre = BVHTree.FromPolygons(pts, faces)
    out["cadre"] = [round(q, 1) for q in (lo.x, hi.x, lo.z, hi.z, y0 - hi.y, y0 - lo.y)]
    out["face"] = []
    for j in range(PAS + 1):
        ligne = []
        for i in range(PAS + 1):
            p = arbre.ray_cast(Vector((lo.x + (hi.x - lo.x) * i / PAS, lo.y - 1, lo.z + (hi.z - lo.z) * j / PAS)), Vector((0, 1, 0)))[0]
            ligne.append(round(y0 - p.y, 1) if p else None)
        out["face"].append(ligne)
    return out


if __name__ == "__main__":
    dossier, only = fonds.demande()
    r = bpy.context.scene.render
    r.resolution_x = r.resolution_y = 640
    formes = {}
    for x in e.build("Forest"):
        formes.setdefault(int(x.name.split("_T")[1][0]), []).append(x)
        x.hide_render = True
    with open(os.path.join(ICI, "lieux.json"), "w", newline="\n") as f:
        f.write("{\n" + ",\n".join(f' "{i}": {json.dumps(lieux(objs, i))}' for i, objs in formes.items() if i) + "\n}\n")
    for t in only:
        (forme, base), corps, objs = e.shape(t), 1 + 0.3 * t / 59, formes[e.shape(t)[0]]
        k, look = e.wide(t) / e.wide(base), e.LOOKS[t // 10][t % 10][1]
        for x in objs:
            x.matrix_world = Matrix.Scale(k, 4) @ Matrix.Translation((0, -e.GAP * forme, 0))
            couleur = x.name.split(f"_T{forme}")[1]
            if forme != 7:  # la 60 est peinte
                x.data.materials[0] = e.material(couleur, look.get(couleur, ""))
            x.hide_render = False
        e.dummy("Forest", Matrix.Rotation(3.14159265, 4, "Z") @ Matrix.Scale(corps, 4))  # il tourne le dos à la caméra
        joueur = next(x for x in bpy.data.objects if x.name.startswith("dummy"))
        x0, x1, _, y1, _, _ = (q * k for q in lieux(objs, forme)["cadre"])
        sol = -2.15 * corps
        demi = max(x1, -x0, (y1 - sol) / 2) * 1.24
        fonds.h.look(0, 8, demi * 2.2, (0, 0, (y1 + sol) / 2 - demi * 0.02), demi * 2)
        fonds.photo(dossier, t, objs, [joueur], sol=sol, bouge=0.6 * corps)
        bpy.data.objects.remove(joueur)
        for x in objs:
            x.hide_render = True
    json.dump({t: e.LOOKS[t // 10][t % 10][0] for t in range(60)}, open(f"{dossier}/noms.json", "w", encoding="utf-8"))
