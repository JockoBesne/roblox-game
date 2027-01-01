"""Objets 3D de la King's Aura : sa couronne (modèle C), puis pour son emote le trône, dans le même style,
et la main de justice en or.
Repère : 1 unité = 1 stud, +Z en haut, l'avant vers -Y. Trône : (0, 0, 0) = le sol sous le joueur, assise à 1,62, haut de marche à 0,8.
Main de justice : dressée sur Z, (0, 0, 0) = la prise de la main.
Couronne : à plat, (0, 0, 0) = son centre.
Chaque couleur sort en .mesh (lu par Studio en local, sans rien publier) et le tout en .fbx (pour l'import, le jour de la publication).
Usage : blender -b --factory-startup -P trone.py -- dossier_mesh dossier_apercu"""
import math
import os
import struct
import sys

import bmesh
import bpy

ICI = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.dirname(ICI))
import relief  # noqa: E402

# formes de base de blender/objets.py (ce fichier se lance tout seul : on n'en prend que les fonctions)
_src = open(os.path.join(os.path.dirname(ICI), "objets.py"), encoding="utf-8").read()
_o = {"__name__": "objets", "__file__": os.path.join(os.path.dirname(ICI), "objets.py")}
exec(compile(_src, "objets.py", "exec"), _o)
ball, box, rod, limb, disc, lathe, band, slab, loft, crystal, rot, T, V, srgb = (_o[n] for n in "ball box rod limb disc lathe band slab loft crystal rot T V srgb".split())

COULEURS = {"Gold": "d8961e", "Dark": "1d0c12", "Velvet": "8c0a1c", "Ember": "ff1a2c", "Ruby": "a4061c"}


def socle(bm, w, d, y, z0, z1, coin=.5, bord=0.0):
    """Marche à coins coupés, un peu plus étroite en haut si bord > 0."""
    def tour(z, e):
        a, b, c = w / 2 - e, d / 2 - e, coin
        return [(a, y - b + c, z), (a, y + b - c, z), (a - c, y + b, z), (-a + c, y + b, z), (-a, y + b - c, z), (-a, y - b + c, z), (-a + c, y - b, z), (a - c, y - b, z)]
    loft(bm, [tour(z0, 0), tour(z1, bord)])


def lame(large, haut, n=14, k=1.0):
    """Contour d'une lame de la couronne : ventrue en bas, effilée en haut."""
    g = [(large * k * (1 - t) ** .8 * (.72 + .56 * math.sin(math.pi * min(1, t * 1.6 + .15))), haut * t) for t in [i / n for i in range(n + 1)]]
    return [(x, z) for x, z in g] + [(-x, z) for x, z in reversed(g[:-1])]


def coussin(bm, c, w, d, h, n=16, plis=4):
    """Coussin bombé : anneaux de superellipse."""
    def tour(z, k):
        r = []
        for i in range(n * 2):
            a = 2 * math.pi * i / (n * 2)
            x, y = math.cos(a), math.sin(a)
            r.append((c[0] + w / 2 * k * math.copysign(abs(x) ** .35, x), c[1] + d / 2 * k * math.copysign(abs(y) ** .35, y), z))
        return r
    loft(bm, [tour(c[2] + h * t, k) for t, k in ((0, .94), (.3, 1), (.62, .98), (.86, .9), (1, .72))])


# dossier : x, demi-largeur, hauteur, penché, recul
LAMES = ((0, 1.32, 7.6, 0, 0), (1.25, .74, 5.6, 7, .06), (-1.25, .74, 5.6, -7, .06), (2.0, .52, 4.0, 15, .12), (-2.0, .52, 4.0, -15, .12))


def trone(p, lames=True):
    gold, dark, velvet, ember, ruby = p("Gold"), p("Dark"), p("Velvet"), p("Ember"), p("Ruby")
    # deux marches, soulignées d'or, un filet de braise entre elles
    socle(dark, 6.2, 5.3, -.35, 0, .36, .8)
    socle(gold, 6.3, 5.4, -.35, .3, .38, .8)
    socle(dark, 6.1, 5.2, -.35, .37, .39, .78)
    socle(ember, 5.36, 4.46, -.25, .37, .45, .62)
    socle(dark, 5.2, 4.3, -.25, .37, .76, .6)
    socle(gold, 5.3, 4.4, -.25, .7, .79, .6)
    socle(dark, 5.1, 4.2, -.25, .78, .8, .58)
    # tapis rouge sur les marches, devant
    box(velvet, (0, -1.75, .81), (1.9, 1.4, .05))
    box(velvet, (0, -2.49, .6), (1.9, .06, .44))
    box(velvet, (0, -2.78, .4), (1.9, .56, .05))
    # siège
    socle(dark, 3.0, 2.3, -.12, .78, 1.24, .12)
    socle(gold, 3.08, 2.38, -.12, 1.14, 1.22, .12)
    coussin(velvet, (0, -.2, 1.16), 2.74, 2.24, .47)
    for s in (-1, 0, 1):
        crystal(ember, (s * .85, -1.3, .86), (s * .85, -1.3, 1.12), .09, .5)
    # accoudoirs
    for s in (-1, 1):
        x = 1.86 * s
        lathe(gold, [(0.78, 0), (0.78, 0.3), (0.93, 0.3), (1.01, 0.19), (1.25, 0.16), (1.5, 0.27), (1.75, 0.3), (2.0, 0.2), (2.25, 0.15), (2.44, 0.15), (2.57, 0.24), (2.72, 0.24), (2.72, 0)], T((x, -.7, 0)), 10)
        box(dark, (x, .12, 2.78), (.62, 1.66, .2))
        box(gold, (x, .12, 2.69), (.7, 1.74, .07))
        coussin(velvet, (x, .2, 2.86), .6, 1.4, .2, 8)
        rod(gold, (x - .38, -.76, 2.82), (x + .38, -.76, 2.82), .27, .27, 12)  # volute
        for t in (-1, 1):
            rod(ruby, (x + .36 * t, -.76, 2.82), (x + .43 * t, -.76, 2.82), .19, .1, 8)
        box(dark, (x, .2, 1.7), (.16, 1.7, 1.9))  # flanc
        for t in (-1, 1):  # losange de braise sur le flanc
            slab(gold, [(0, -.5), (.34, 0), (0, .5), (-.34, 0)], .05, T((x + .085 * t, .2, 1.75)) @ rot("Z", 90))
            slab(ember, [(0, -.33), (.21, 0), (0, .33), (-.21, 0)], .05, T((x + .115 * t, .2, 1.75)) @ rot("Z", 90))
    # dossier : cinq lames comme celles de la couronne, penchées en arrière
    fond = T((0, 1.1, 1.0)) @ rot("X", -5)
    for x, large, haut, tour, y in LAMES if lames else ():
        m = fond @ T((x, y, 0)) @ rot("Y", tour)
        slab(gold, lame(large, haut), .16, m)
        slab(dark, lame(large, haut * .93, k=.86), .26, m @ T((0, 0, .06)))
        bas = .52 if x == 0 else .3
        slab(ember, lame(large, haut * (.9 - bas), k=.2 if x == 0 else .26), .34, m @ T((0, 0, haut * bas)))
    # velours capitonné dans son cadre d'or
    ogive = lambda w, h, e=0: [(-w, e), (w, e)] + [(w * math.cos(a) ** .8 if a < math.pi / 2 - .01 else 0, h * .72 + h * .28 * math.sin(a)) for a in [math.pi / 2 * i / 7 for i in range(8)]] \
        + [(-w * math.cos(a) ** .8, h * .72 + h * .28 * math.sin(a)) for a in [math.pi / 2 * i / 7 for i in range(6, -1, -1)]]
    d = fond @ T((0, -.17, .35))
    slab(gold, ogive(1.18, 3.3), .2, d)
    slab(velvet, ogive(1.04, 3.12, .08), .26, d)
    for r in range(5):
        for c in range(-1, 2):
            x, z = (c + (.5 if r % 2 else 0)) * .66, .42 + r * .52
            if abs(x) < .95 and z < 2.7:
                ball(velvet, (x, -.13, z), (.33, .11, .3), d, segs=8, rings=6)
            if r < 4 and abs(x + .33) < .8:
                ball(gold, (x + .33, -.2, z), .045, d, segs=6, rings=4)
    # soleil royal au-dessus de la tête, des deux côtés
    for s in (-1, 1):
        m = fond @ T((0, .2 * s, 5.5)) @ rot("X", 90)
        band(gold, .4, .4, .1, m, 16, 6)
        for i in range(12):
            a, l = i * math.pi / 6, .42 if i % 2 == 0 else .24
            q = m @ rot("Z", math.degrees(a))
            loft(gold, [[(.44, -.06, -.03), (.44, .06, -.03), (.44, .06, .03), (.44, -.06, .03)], [(.46 + l, 0, 0)]], q)
        ball(ruby, (0, 0, 0), (.27, .27, .16), m, segs=8, rings=5)


def main_de_justice(p):
    gold, grip, ruby = p("Gold"), p("Dark"), p("Ruby")
    lathe(gold, [(-3.04, 0), (-3, .1), (-2.88, .13), (-2.78, .07), (-2.72, .07), (-2.68, .12), (-2.62, .12), (-2.58, .075), (-.5, .085), (-.46, .15), (-.38, .15), (-.36, .08),
                 (.36, .08), (.38, .15), (.46, .15), (.5, .085), (1.38, .075), (1.42, .13), (1.5, .13), (1.54, .08), (1.6, .08), (1.6, 0)], segs=12)
    rod(grip, (0, 0, -.38), (0, 0, .38), .11, .11, 10)
    rod(ruby, (0, 0, 1.55), (0, 0, 1.72), .1, .22, 8)
    rod(ruby, (0, 0, 1.72), (0, 0, 1.89), .22, .1, 8)
    for i in range(8):  # petite corolle de lames, rappel de la couronne
        a = i * math.pi / 4
        slab(gold, lame(.075, .34, 5), .035, rot("Z", math.degrees(a)) @ T((0, -.17, 1.86)) @ rot("X", 24))
    lathe(gold, [(1.84, 0), (1.84, .13), (1.95, .12), (2.05, .15), (2.15, .21), (2.2, .21), (2.2, 0)], segs=12)  # manchette
    main = p("Gold", (.022, 1500))  # la main, fondue d'une pièce : pouce, index et majeur levés, les deux autres repliés
    limb(main, (0, 0, 2.1), (0, 0, 2.32), r0=.13, r1=.14)
    ball(main, (0, 0, 2.5), (.225, .115, .25))
    limb(main, (.13, 0, 2.62), (.16, 0, 2.84), (.165, .0, 3.02), (.165, .0, 3.17), r0=.068, r1=.052)  # index
    limb(main, (.02, 0, 2.66), (.02, 0, 2.92), (.02, 0, 3.12), (.02, 0, 3.28), r0=.072, r1=.054)  # majeur
    limb(main, (.17, -.03, 2.4), (.3, -.07, 2.56), (.36, -.08, 2.72), (.37, -.07, 2.86), r0=.075, r1=.055)  # pouce
    limb(main, (-.1, -.02, 2.66), (-.105, -.12, 2.76), (-.1, -.2, 2.66), (-.09, -.15, 2.53), r0=.066, r1=.055)  # annulaire replié
    limb(main, (-.19, -.01, 2.6), (-.2, -.1, 2.68), (-.19, -.17, 2.58), (-.17, -.13, 2.47), r0=.058, r1=.048)  # auriculaire replié


def couronne(p):
    """Mêmes formes que le modèle C, allégées ; échelle : 2 studs pour la case de 2,9 de l'image."""
    gold, dark, ember = p("Gold"), p("Dark"), p("Ember")
    E = 2 / 2.9
    m = T((0, 0, -.78 * E)) @ T((0, 0, 0)).Scale(E, 4)

    def pointe(bm, a, r, z0, h, large, evase, epais, n=7):
        """Lame effilée à arête centrale, qui s'évase en montant."""
        tours = []
        for k in range(n):
            t = k / n
            l = large * (1 - t) ** .8 * (.72 + .56 * math.sin(math.pi * min(1, t * 1.6 + .15)))
            q, z, e = r + evase * t ** 1.8, z0 + h * t, epais * (1 - t * .8)
            tours.append([(q, -l, z), (q + e, 0, z), (q, l, z), (q - e, 0, z)])
        loft(bm, tours + [[(r + evase, 0, z0 + h)]], m @ rot("Z", a))
    for bm, r0, r1, z0, z1 in ((gold, .94, 1.02, .16, .24), (dark, .95, .985, .2, .5), (gold, .955, 1.01, .465, .515)):
        lathe(bm, [(z0, r0), (z0, r1), (z1, r1), (z1, r0), (z0, r0)], m, 32)
    for i in range(8):
        pointe(gold, i * 45, .97, .34, 1.2, .25, .34, .03)
        pointe(dark, i * 45, 1.0, .4, 1.0, .19, .29, .05)
        pointe(ember, i * 45, 1.045, .5, .72, .045, .2, .03, 4)
        pointe(dark, i * 45 + 22.5, .99, .34, .5, .14, .1, .05, 4)


def en_mesh(obj, chemin):
    """Écrit un objet au format .mesh 2.00 de Roblox : avant de Blender (-Y) = avant de Roblox (-Z). Le maillage est centré ;
    renvoie son nombre de triangles et la place de son centre."""
    me = obj.evaluated_get(bpy.context.evaluated_depsgraph_get()).data
    pts = [(-v.co.x, v.co.z, v.co.y) for v in me.vertices]
    m = [(min(q[i] for q in pts) + max(q[i] for q in pts)) / 2 for i in range(3)]
    me.calc_loop_triangles()
    ids, V_, T_ = {}, [], []
    for t in me.loop_triangles:
        tri = []
        for li, vi in zip(t.loops, t.vertices):
            c, n = me.vertices[vi].co, me.corner_normals[li].vector
            k = tuple(round(q, 4) for q in (-c.x - m[0], c.z - m[1], c.y - m[2], -n.x, n.z, n.y))
            if k not in ids:
                ids[k] = len(V_)
                V_.append(struct.pack("<3f3f2f4b4B", *k, 0, 0, 0, 0, 0, 127, 255, 255, 255, 255))
            tri.append(ids[k])
        T_.append(struct.pack("<3I", *tri))
    with open(chemin, "wb") as f:
        f.write(b"version 2.00\n" + struct.pack("<HBBII", 12, 40, 12, len(V_), len(T_)) + b"".join(V_) + b"".join(T_))
    return len(T_), [round(q, 4) for q in m]


def construire(nom, fabrique, biseau):
    durs, mous, objs = {}, {}, []
    fabrique(lambda c, f=None: durs.setdefault(c, bmesh.new()) if f is None else mous.setdefault((c, f), bmesh.new()))
    for bm in durs.values():
        relief.mark(bm)
    for (c, f), bm in mous.items():
        relief.join(durs.setdefault(c, bmesh.new()), relief.fuse(bm, *f))
    for c, bm in sorted(durs.items()):
        o = relief.finish(f"{nom}{c}", bm, biseau.get(c, 0))
        m = bpy.data.materials.new(o.name)
        m.diffuse_color = srgb(COULEURS[c])
        m.metallic, m.roughness = (.8, .3) if c in ("Gold", "Dark") else (0, .6)
        o.data.materials.append(m)
        if not biseau.get(c, 0):
            o.data.set_sharp_from_angle(angle=math.radians(40))
        objs.append(o)
    return objs


def rendu(objs, chemin, tours, cote):
    s = bpy.context.scene
    if not s.camera:
        s.camera = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
        s.collection.objects.link(s.camera)
        s.camera.data.type = "ORTHO"
        s.render.engine = "BLENDER_WORKBENCH"
        s.display.shading.color_type, s.display.shading.light = "MATERIAL", "STUDIO"
        s.display.shading.show_backface_culling = True
        s.display.shading.show_cavity = True
        s.render.resolution_x, s.render.resolution_y = cote
    for o in bpy.data.objects:
        o.hide_render = o.type == "MESH" and o not in objs
    pts = [v.co for o in objs for v in o.data.vertices]
    lo, hi = [min(q[i] for q in pts) for i in range(3)], [max(q[i] for q in pts) for i in range(3)]
    c = V([(a + b) / 2 for a, b in zip(lo, hi)])
    for t in tours:
        a, e = math.radians(t), math.radians(12)
        s.camera.location = c + V((math.sin(a) * math.cos(e), -math.cos(a) * math.cos(e), math.sin(e))) * 40
        s.camera.rotation_euler = (math.radians(90) - e, 0, a)
        s.camera.data.ortho_scale = max(hi[2] - lo[2], (hi[0] - lo[0]) * cote[1] / cote[0]) * 1.12
        s.render.filepath = f"{chemin}_{t}.png"
        bpy.ops.render.render(write_still=True)


if __name__ == "__main__":
    mesh, apercu = sys.argv[sys.argv.index("--") + 1:]
    bpy.ops.wm.read_factory_settings(use_empty=True)
    for nom, fabrique, biseau, tours in (("Trone", trone, {}, (28, 0, 208)), ("Justice", main_de_justice, {}, (0, 35, 180)), ("Couronne", couronne, {}, (0, 11))):
        objs = construire(nom, fabrique, biseau)
        n = {o.name: en_mesh(o, f"{mesh}/{o.name}.mesh") for o in objs}
        total = sum(q for q, _ in n.values())
        print(nom, "triangles", total, n)
        assert total < {"Trone": 6000, "Justice": 2600, "Couronne": 2600}[nom], "trop de triangles"
        relief.export(objs, f"{apercu}/{nom}.fbx")
        rendu(objs, f"{apercu}/{nom}", tours, (420, 620))
