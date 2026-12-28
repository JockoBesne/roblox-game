"""Prépare les effets du matériel des arènes libres (toutes sauf le Stade) : chaque objet vu de derrière le joueur, comme en jeu.
Usage : blender -b -P art/charge/fonds.py -- Gladiator dossier [10-59]     images de fond pour art/haltere/voir.py --charge Gladiator
        blender -b -P art/charge/fonds.py -- Gladiator                     écrit art/charge/Gladiator.json, dont effets_charges.py se sert :
pour chaque palier, en studs autour du point d'attache (Grip, ou Waist pour une charge pendue) et dans le repère de Roblox (+Z vers la caméra) :
son cadre, sa surface côté caméra (grille), le centre de ses morceaux lumineux, la place du joueur."""
import json
import os
import sys

import bpy
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

ICI = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [os.path.join(ICI, "..", "haltere"), os.path.join(ICI, "..", "..", "blender")]
import fonds as f  # noqa: E402

PAS = 24  # surface relevée tous les 1/24 du cadre


def gladiator(t):
    import entrainement_gladiator as g
    built = g.build([t])
    k, pieds = g.body(t), g.place(built, t)[1]
    g.pose(built, t, Matrix.Translation((0, 0, -pieds - g.BELT * k)), sky=True)
    # le joueur, des semelles aux mains ; la charge pend dessous
    return built[0][t][0], g.GEARS[t][0], [-2.6 * k, 2.6 * k, -(g.BELT + g.HANG) * k, 6 * k], -pieds - g.BELT * k


def inferno(t):
    import entrainement_inferno as i
    built = i.build([t])
    k, main = i.body(t), i.place(built, t)[2]
    i.pose(built, t, Matrix.Translation((0, -main.y, -main.z)))
    return built[t][0], i.GEARS[t][0], [-2.2 * k, 2.2 * k, -2.2 * k, 3.7 * k], -main.z


def forest(t):
    import entrainement_forest as g
    built, k = g.construire([t]), g.body(t)
    g.pose(built, t, Matrix())
    return built[t].objs, g.GEARS[t].name, [-2.2 * k, 2.2 * k, -2.4 * k, 4.5], -2.2 * k  # 4,5 studs au-dessus du dos : la place de son aura


def neon(t):
    import entrainement_neon60 as g
    built, k, (y, z) = g.construire([t]), g.q.n.body(t), g.q.EPAULES
    g.pose(built, t, Matrix.Translation((0, y * k, -z * k)))
    return built[t].objs, g.GEARS[t].name, [-2.2 * k, 2.2 * k, -z * k, 2.4 * k], -z * k


THEMES = {"Gladiator": gladiator, "Inferno": inferno, "Forest": forest, "Neon": neon}


def monter(theme, t):
    """(morceaux de l'objet, le reste, nom, place du joueur, sol). Les copies gardent leur couleur dans le maillage : photo() la change."""
    avant = set(bpy.data.objects)
    originaux, nom, joueur, sol = THEMES[theme](t)
    noms = {x.data.name: x.name for x in originaux}
    objs, reste = [], []
    for x in set(bpy.data.objects) - avant:
        if x.hide_render:
            continue
        origine = noms.get(x.data.name, "")
        if x.material_slots[0].link == "OBJECT":
            mat, x.data = x.material_slots[0].material, x.data.copy()
            x.material_slots[0].link, x.data.materials[0] = "DATA", mat
        if origine and not origine.endswith("Chain"):
            objs.append(x)
        else:
            reste.append(x)
    bpy.context.view_layer.update()
    return objs, reste, nom, joueur, sol


def amas(points, ecart):
    """Cadres [x0, x1, y0, y1, z0, z1] des morceaux séparés, ceux qui sont à moins de `ecart` réunis."""
    b = [[q for v in p for q in (v, v)] for p in points]
    i = 0
    while i < len(b):
        for j in range(len(b) - 1, i, -1):
            if all(b[i][k] - ecart < b[j][k + 1] and b[j][k] - ecart < b[i][k + 1] for k in (0, 2, 4)):
                c = b.pop(j)
                b[i] = [g(b[i][k], c[k]) for k, g in enumerate((min, max) * 3)]
                i = -1
                break
        i += 1
    return b


def lieux(objs, joueur):
    pts, faces, vifs = [], [], []
    for x in objs:
        n = len(pts)
        co = [x.matrix_world @ v.co for v in x.data.vertices]
        pts += co
        faces += [[i + n for i in p.vertices] for p in x.data.polygons]
        if x.data.materials[0].node_tree.nodes["Principled BSDF"].inputs["Emission Strength"].default_value > 0:
            vifs += co
    lo, hi = (Vector([g(p[k] for p in pts) for k in range(3)]) for g in (min, max))
    arbre, d = BVHTree.FromPolygons(pts, faces), hi - lo
    face = []
    for j in range(PAS + 1):
        ligne = []
        for i in range(PAS + 1):
            p = arbre.ray_cast(Vector((lo.x + d.x * (i + 1e-3) / (PAS + 2e-3), lo.y - 1, lo.z + d.z * (j + 1e-3) / (PAS + 2e-3))), Vector((0, 1, 0)))[0]
            ligne.append(round(-p.y, 1) if p else None)
        face.append(ligne)
    # Un point lumineux compte s'il se voit de la caméra
    vus = {tuple(round(q, 2) for q in (p.x, p.z, -p.y)) for p in vifs}
    vus = [p for p in vus if arbre.ray_cast(Vector((p[0], lo.y - 1, p[1])), Vector((0, 1, 0)))[0] is None
           or -arbre.ray_cast(Vector((p[0], lo.y - 1, p[1])), Vector((0, 1, 0)))[0].y < p[2] + 0.04 * d.length]
    lumieres = sorted(amas(vus, 0.035 * d.length), key=lambda b: -(b[1] - b[0] + 0.01) * (b[3] - b[2] + 0.01))[:12]
    return dict(cadre=[round(q, 2) for q in (lo.x, hi.x, lo.z, hi.z, -hi.y, -lo.y)], joueur=[round(q, 2) for q in joueur], face=face, lumieres=[[round(q, 1) for q in b] for b in lumieres])


if __name__ == "__main__":
    theme, *suite = sys.argv[sys.argv.index("--") + 1:]
    a, _, b = (suite[1] if len(suite) > 1 else "10-59").partition("-")
    paliers, lignes, noms = range(int(a), int(b or a) + 1), [], {}
    if suite:
        dossier = os.path.abspath(suite[0])
        os.makedirs(dossier, exist_ok=True)
    for t in paliers:
        bpy.ops.wm.read_factory_settings(use_empty=True)
        f.h.stage()
        r = bpy.context.scene.render
        r.resolution_x = r.resolution_y = 640
        objs, reste, noms[t], joueur, sol = monter(theme, t)
        if not suite:
            if theme == "Neon" and t < 59:  # le poids de droite ; l'autre est en miroir
                objs = [x for x in objs if x.matrix_world.translation.x > 0]
            lignes.append(f' "{t}": {json.dumps(dict(nom=noms[t], **lieux(objs, joueur)))}')
            continue
        x0, x1, y0, y1, _, _ = [g(q) for g, q in zip((min, max) * 3, zip(*[(p.x, p.x, p.z, p.z, p.y, p.y) for x in objs for p in (x.matrix_world @ v.co for v in x.data.vertices)]))]
        y0, y1 = min(y0, sol), max(y1, joueur[3])
        demi = max(x1, -x0, joueur[1], (y1 - y0) / 2) * 1.2
        f.h.look(0, 8, demi * 2.6, (0, 0, (y0 + y1) / 2), demi * 2)
        f.photo(dossier, t, objs, reste, sol=sol, bouge=0.5 * joueur[1] / 2.4)
    if not suite:
        open(os.path.join(ICI, theme + ".json"), "w", encoding="utf-8", newline="\n").write("{\n" + ",\n".join(lignes) + "\n}\n")
