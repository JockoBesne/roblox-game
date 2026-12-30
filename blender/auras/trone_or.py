"""Objets de l'emote de la King's Aura, version 2 : mêmes formes que trone.py (l'animation ne change pas), matière de la couronne (roi_or.py).
Trône : or martelé, cinq lames gravées comme celles de la couronne, frises de rinceaux sur les marches, l'assise et les accoudoirs.
Usage (dans blender/auras) : blender -b --factory-startup -P trone_or.py -- Trone|Justice dossier_apercu
Écrit objets/<Nom>Roi<Couleur>.mesh et affiche la table de pièces pour anim_couronne_roi.luau."""
import math
import os
import sys

ICI = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, ICI)
import bpy  # noqa: E402

import roi_or as R  # noqa: E402
import trone as O  # noqa: E402
from rendu import image, scene  # noqa: E402

nom, dossier = sys.argv[sys.argv.index("--") + 1:][:2]

def en_tuiles(o, cote=2.0):
    """Projection à plat par face, une tuile tous les `cote` studs."""
    M, me = R.Maille(), o.data
    me.calc_loop_triangles()
    for t in me.loop_triangles:
        n = t.normal
        k = max(range(3), key=lambda i: abs(n[i]))
        s = 1 if n[k] > 0 else -1
        p = [me.vertices[v].co for v in t.vertices]
        uv = [((-s * q.x if k == 1 else s * q.y if k == 0 else q.x) / cote, (-(q.y * s) if k == 2 else -q.z) / cote) for q in p]
        M.face([tuple(q) for q in p], uv, [tuple(me.corner_normals[l].vector) for l in t.loops])
    return M

def frise(M, pts, z0, z1, ferme=True):
    """Rinceau du bandeau de la couronne, le long d'un contour vu d'en haut (sens inverse des aiguilles)."""
    x0, y0, x1, y1 = R.BANDEAU
    for a, b in zip(pts, pts[1:] + pts[:1] if ferme else pts[1:]):
        n = max(1, round(math.dist(a, b) / ((z1 - z0) * (x1 - x0) / (y1 - y0))))
        for i in range(n):
            (ax, ay), (bx, by) = ([p + (q - p) * k / n for p, q in zip(a, b)] for k in (i, i + 1))
            M.face([(ax, ay, z0), (bx, by, z0), (bx, by, z1), (ax, ay, z1)], [(x0 / R.N, y1 / R.N), (x1 / R.N, y1 / R.N), (x1 / R.N, y0 / R.N), (x0 / R.N, y0 / R.N)])

def grave():
    """Pièces du trône qui portent la peau de la couronne."""
    M = R.Maille()
    fond = O.T((0, 1.1, 1.0)) @ O.rot("X", -5)
    for x, large, haut, tour, y in O.LAMES:
        m = fond @ O.T((x, y, 0)) @ O.rot("Y", tour)
        R.lame_3d(M, R.GRANDE, R.H1, R.L1, .17, lambda u, e, t, m=m, l=large / R.L1, h=haut: tuple(m @ O.V((u * l, -e, h * t))), 12)
    def marche(w, d, y, coin):
        a, b, c = w / 2, d / 2, coin
        return [(a, y - b + c), (a, y + b - c), (a - c, y + b), (-a + c, y + b), (-a, y + b - c), (-a, y - b + c), (-a + c, y - b), (a - c, y - b)]
    frise(M, marche(6.23, 5.33, -.35, .8), .01, .30)
    frise(M, marche(5.23, 4.33, -.25, .6), .455, .70)
    frise(M, marche(3.03, 2.33, -.12, .12), .80, 1.14)
    for s in (-1, 1):
        x = 1.86 * s
        frise(M, [(x + .315, -.71), (x + .315, .95)], 2.725, 2.88, False)
        frise(M, [(x - .315, .95), (x - .315, -.71)], 2.725, 2.88, False)
    return M

haut = nom == "Trone"
sc = scene(1000, 9.4 if haut else 7.0, [(tuple(q * (3 if haut else 1.6) for q in l), e * (9 if haut else 2.6), c, 5) for l, e, c in (((-3, -5, 4), 420, (1, .93, .82)), ((4, -3, 1), 160, (1, .6, .4)), ((0, 5, 3), 260, (.7, .8, 1)))], 48)
R.monde(sc, (.55, .60, .72), .6)
objs = O.construire(nom, (lambda p: O.trone(p, False)) if haut else O.main_de_justice, {})
total = 0
def mat(c, rug, met, lueur=0):
    m = bpy.data.materials.new(c)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    for k, v in (("Base Color", O.srgb(c)), ("Roughness", rug), ("Metallic", met), ("Emission Color", O.srgb(c)), ("Emission Strength", lueur)):
        b.inputs[k].default_value = v
    return m
unis = {"Dark": ("1d0c12", .3, .2), "Velvet": ("4a0410", .9, 0), "Ember": ("e8101f", .5, 0, 1.2), "Ruby": ("b00a22", .08, .3)}
pieces = [(o.name[len(nom):], en_tuiles(o, 2 if haut else 1), o) for o in objs] + ([("Grave", grave(), None)] if haut else [])
for c, M, o in pieces:
    f = f"{ICI}/objets/{nom}Roi{c}.mesh"
    centre = R.en_mesh(M, f, 1, 0, 6000)
    total += len(M.F)
    print(f"PIECE {c} = Vector3.new({', '.join(str(round(float(q), 4)) for q in centre)})")
    if o:
        o.data.materials.clear()
    if c in ("Gold", "Grave"):
        x = R.objet(M, R.matiere_roi(lueur=.5) if c == "Grave" else R.matiere_roi(prefixe="OrRoi", lueur=0))
        if o:
            o.hide_render = True
    else:
        o.data.materials.append(mat(*unis[c]))
print("TOTAL", nom, total)
assert total < (6000 if haut else 2600), "trop de triangles"
z, e = (4.0, math.radians(12)) if haut else (.1, math.radians(8))
for t in ((25, 0, 205) if haut else (0, 40)):
    a = math.radians(t)
    sc.camera.location = (30 * math.sin(a) * math.cos(e), -30 * math.cos(a) * math.cos(e), z + 30 * math.sin(e))
    sc.camera.rotation_euler = (math.pi / 2 - e, 0, a)
    image(sc, f"{dossier}/{nom}_{t}.png")
