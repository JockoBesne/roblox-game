"""Le squelette du Léviathan (dash en l'air) : écrit objets/Lev<Pièce>.mesh (essai dans Studio) et .obj (à publier), et OsRampe1.png.
Repère de Roblox : X à droite, Y en haut, l'avant vers -Z. Chaque pièce est une seule maille, ombrée par sa position dans la rampe.
Usage : blender -b --factory-startup -P art/trainees/leviathan_corps.py -- [pièce ...] [--voir image.png]"""
import math
import os
import struct
import sys

import bpy
import numpy as np

ICI = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, ICI)
from leviathan import courbe
from volumes import Champ

RAMPE = ((0, (10, 6, 10)), (.22, (58, 38, 32)), (.45, (150, 118, 82)), (.7, (222, 200, 158)), (1, (255, 248, 226)))
Y, X = (0, 1, 0), (1, 0, 0)


def interp(n, *q):
    return np.interp(np.linspace(0, 1, n), *zip(*q))


def crane():
    c = Champ((-1.1, -.75, -2.7), (1.1, 1.25, 1.5), .028)
    c.chaine(courbe([(0, .12, .55), (0, .20, 0), (0, .08, -.9), (0, -.06, -1.8), (0, -.12, -2.35)], 12), interp(12, (0, .50), (.25, .52), (.5, .30), (.85, .24), (1, .13)), .10, plat=(Y, 1.25))
    c.chaine(courbe([(0, .52, .5), (0, .60, 0), (0, .36, -.8), (0, .16, -1.7), (0, .10, -2.2)], 10), interp(10, (0, .10), (.4, .10), (1, .06)), .08)  # arête du museau
    c.boule((0, .06, -2.22), (.17, .15, .22), .12)  # bout du museau
    for s in (1, -1):
        c.chaine(courbe([(s * .30, .0, -2.0), (s * .42, .0, -1.1), (s * .62, .02, -.2), (s * .74, .0, .55)], 10), interp(10, (0, .09), (.6, .13), (1, .15)), .08)  # joue
        c.chaine(courbe([(s * .30, .40, -.85), (s * .60, .56, -.35), (s * .66, .62, .10)], 7), interp(7, (0, .07), (.5, .14), (1, .12)), .06)  # arcade
        c.chaine(courbe([(s * .62, .60, .05), (s * .78, .82, .55), (s * .80, 1.0, 1.0), (s * .70, 1.12, 1.38)], 10), interp(10, (0, .17), (.6, .09), (1, .006)), .06)  # corne
        c.chaine(courbe([(s * .68, .10, .45), (s * .88, .10, .75), (s * .95, .02, 1.05)], 6), interp(6, (0, .12), (1, .006)), .05)
        c.boule((s * .56, .24, -.18), (.24, .19, .28), .04, creuse=True)  # orbite
        c.boule((s * .56, .22, .52), (.22, .20, .20), .04, creuse=True)  # fosse derrière l'œil
        c.boule((s * .22, .30, -1.45), (.07, .10, .24), .04, creuse=True)  # narine
        c.chaine([(s * .33, .16, -.75), (s * .27, .06, -1.9)], [.035, .02], .02, creuse=True)
        for k, z in enumerate((-2.18, -1.88, -1.58, -1.28, -.98, -.70)):  # dents
            l = (.42, .30, .38, .26, .30, .20)[k]
            x = .17 + .26 * (z + 2.2) / 1.5
            c.os((s * x, -.10, z), (s * (x + .03), -.20 - l, z + .07), .072, .008, .03)
    c.boule((0, -.45, .35), (.42, .38, .9), .06, creuse=True)
    c.grain(.016, .3, 2)
    return c


def machoire():
    c = Champ((-1, -.75, -2.5), (1, .55, .8), .028)
    for s in (1, -1):
        c.chaine(courbe([(s * .70, .12, .45), (s * .66, -.10, 0), (s * .44, -.22, -1.0), (s * .20, -.22, -1.85), (0, -.16, -2.18)], 14), interp(14, (0, .10), (.25, .20), (.7, .15), (1, .15)), .06, plat=(X, 1.5))
        c.chaine([(s * .70, .0, .1), (s * .74, .30, .30)], [.13, .06], .05)
        for k, z in enumerate((-2.02, -1.72, -1.42, -1.12, -.84)):
            l = (.44, .28, .34, .24, .22)[k]
            x = .13 + .29 * (z + 2.1) / 1.4
            c.os((s * x, -.14, z), (s * (x + .02), l - .04, z + .05), .066, .008, .03)
        c.os((s * .56, -.24, -.5), (s * .60, -.52, -.25), .10, .008, .05)
    c.os((0, -.22, -2.0), (0, -.52, -1.85), .12, .01, .06)
    c.grain(.014, .3, 4)
    return c


def vertebre(c, haut):
    c.os((0, 0, -.36), (0, 0, .36), .25, .25, .04)
    for z in (-.38, .38):
        a = [(.27 * math.cos(q), .27 * math.sin(q), z) for q in np.linspace(0, 2 * math.pi, 16)]
        c.chaine(a, [.075] * 16, .04)
    c.chaine(courbe([(0, .15, -.05), (0, .55, .05), (0, haut * .75, .28), (0, haut, .62)], 9), interp(9, (0, .24), (.5, .17), (1, .01)), .06, plat=(X, 2.2))


def buste():
    """Une vertèbre et sa paire de côtes."""
    c = Champ((-1.55, -1.95, -.7), (1.55, 1.3, 1.1), .030)
    vertebre(c, 1.15)
    for s in (1, -1):
        a = courbe([(s * .15, .08, 0), (s * .62, .18, .06), (s * 1.12, -.22, .20), (s * 1.18, -.85, .38), (s * .80, -1.42, .58), (s * .36, -1.68, .74)], 18)
        c.chaine(a, interp(18, (0, .15), (.3, .115), (.6, .135), (1, .01)), .05)
        c.os(a[7], a[7] + [s * .30, .12, .22], .09, .008, .05)
        c.os(a[11], a[11] + [s * .22, -.02, .22], .08, .008, .05)
        for k, t in ((5, .07), (9, .06), (13, .05)):
            c.boule(a[k] + [s * .10, .06, -.08], t, .015, creuse=True)
    c.grain(.016, .3, 6)
    return c


def queue():
    c = Champ((-.95, -1.1, -.7), (.95, 1.3, 1.1), .028)
    vertebre(c, 1.05)
    c.chaine(courbe([(0, -.15, 0), (0, -.5, .2), (0, -.85, .6)], 6), interp(6, (0, .17), (1, .01)), .05, plat=(X, 1.8))
    for s in (1, -1):
        c.chaine(courbe([(s * .15, .02, 0), (s * .5, .04, .10), (s * .85, -.08, .42)], 6), interp(6, (0, .15), (1, .01)), .05, plat=(Y, 1.8))
    c.grain(.015, .3, 8)
    return c


def nageoires():
    """Deux palettes de doigts, ouvertes vers l'arrière."""
    c = Champ((-3.1, -1.3, -.5), (3.1, .5, 2.6), .036)
    for s in (1, -1):
        c.os((s * .9, 0, 0), (s * 1.45, -.18, .35), .19, .15, .05)
        for k, (dx, dz, l) in enumerate(((1.5, .55, 1), (1.35, 1.0, 1), (1.05, 1.4, .95), (.62, 1.6, .85))):
            d = np.array([s * dx, -.42, dz]) * l
            p = np.array([s * (1.48 - .05 * k), -.20, .32 + .10 * k])
            for u, v, r in ((0, .36, .10), (.40, .68, .085), (.72, 1, .07)):  # phalanges
                c.os(p + d * u + [0, -.18 * u * u, 0], p + d * v + [0, -.18 * v * v, 0], r, r * (.15 if v == 1 else .85), .02)
    c.grain(.014, .3, 9)
    return c


PIECES = {"Crane": (crane, 2600), "Machoire": (machoire, 1300), "Buste": (buste, 1100), "Queue": (queue, 520), "Nageoires": (nageoires, 900)}


def echantillon(c, P):
    """Valeur du champ aux points P (trilinéaire)."""
    q = np.clip((P - c.bas) / c.pas, 0, np.array(c.F.shape) - 1.001)
    i = q.astype(int)
    u = q - i
    s = 0
    for k in np.ndindex(2, 2, 2):
        s = s + c.F[tuple((i + k).T)] * np.prod(np.where(k, u, 1 - u), 1)
    return s


def piece(nom):
    f, budget = PIECES[nom]
    c = f()
    P, T = c.maille()
    me = bpy.data.meshes.new(nom)
    me.from_pydata(P.tolist(), [], T.tolist())
    o = bpy.data.objects.new(nom, me)
    bpy.context.scene.collection.objects.link(o)
    m = o.modifiers.new("d", "DECIMATE")
    m.ratio = min(1, budget / len(T))
    e = o.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh()
    P = np.array([v.co[:] for v in e.vertices])
    T = np.array([t.vertices[:] for t in e.loop_triangles] or [p.vertices[:] for p in e.polygons])
    N = np.array([v.normal[:] for v in e.vertices])
    creux = np.clip(echantillon(c, P + N * .10) / .10, 0, 1) * .6 + np.clip(echantillon(c, P + N * .25) / .25, 0, 1) * .4  # 1 = à l'air libre
    tache = .5 + .5 * np.sin(P[:, 0] * 5 + 2 * np.sin(P[:, 2] * 4)) * np.sin(P[:, 1] * 6 + P[:, 2] * 3)
    clair = np.clip(creux ** 1.6 * (.86 + .14 * tache) + .10 * N[:, 1], .02, .98)
    bpy.data.objects.remove(o)
    S = np.concatenate([P, N, clair[:, None], np.full((len(P), 1), .5)], 1).astype(np.float32)
    with open(f"{ICI}/objets/Lev{nom}.mesh", "wb") as s:
        s.write(b"version 2.00\n" + struct.pack("<HBBII", 12, 40, 12, len(S), len(T)))
        s.write(b"".join(struct.pack("<8f4b4B", *v, 0, 0, 0, 127, 255, 255, 255, 255) for v in S) + T.astype("<u4").tobytes())
    with open(f"{ICI}/objets/Lev{nom}.obj", "w", newline="\n") as s:
        s.write(f"o Lev{nom}\n" + "".join("v %.4f %.4f %.4f\n" % tuple(v[:3]) for v in S) + "".join("vt %.4f %.4f\n" % (v[6], v[7]) for v in S) + "".join("vn %.3f %.3f %.3f\n" % tuple(v[3:6]) for v in S))
        s.write("".join("f " + " ".join(f"{i}/{i}/{i}" for i in q) + "\n" for q in T + 1))
    print(f"fait {nom} : {len(T)} triangles, de {P.min(0).round(2)} à {P.max(0).round(2)}")


def rampe():
    x = np.linspace(0, 1, 128)
    a = np.ones((8, 128, 4))
    for k in range(3):
        a[..., k] = np.interp(x, [q[0] for q in RAMPE], [q[1][k] / 255 for q in RAMPE])
    i = bpy.data.images.new("r", 128, 8)
    i.pixels = a.ravel().tolist()
    i.filepath_raw, i.file_format = f"{ICI}/OsRampe1.png", "PNG"
    i.save()


def voir(sortie):
    """Le Léviathan monté, en plein bond : de profil, puis de trois quarts arrière."""
    from mathutils import Matrix, Vector
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    im = bpy.data.images.load(f"{ICI}/OsRampe1.png")
    m = bpy.data.materials.new("os")
    m.use_nodes = True
    t = m.node_tree.nodes.new("ShaderNodeTexImage")
    t.image = im
    m.node_tree.links.new(t.outputs[0], m.node_tree.nodes["Principled BSDF"].inputs[0])
    M = {}
    for n in PIECES:
        L = [l.split() for l in open(f"{ICI}/objets/Lev{n}.obj")]
        v = [tuple(map(float, l[1:])) for l in L if l[0] == "v"]
        vt = [tuple(map(float, l[1:])) for l in L if l[0] == "vt"]
        me = bpy.data.meshes.new(n)
        me.from_pydata(v, [], [[int(q.split("/")[0]) - 1 for q in l[1:]] for l in L if l[0] == "f"])
        me.shade_smooth()
        uv = me.uv_layers.new()
        for l in me.loops:
            uv.data[l.index].uv = vt[l.vertex_index]
        me.materials.append(m)
        M[n] = me
    B = Matrix(((1, 0, 0, 0), (0, 0, -1, 0), (0, 1, 0, 0), (0, 0, 0, 1)))
    def place(n, s, ech=1, ouvre=0):
        a = s / 6.5
        p = Vector((0, 4 * math.cos(a) - 2, 6.5 * math.sin(a)))
        o = bpy.data.objects.new(n, M[n])
        o.matrix_world = B @ Matrix.Translation(p) @ Matrix.Rotation(math.atan2(4 * math.sin(a), 6.5 * math.cos(a)), 4, "X") @ Matrix.Rotation(ouvre, 4, "X") @ Matrix.Scale(ech, 4)
        sc.collection.objects.link(o)
    place("Crane", -5.2), place("Machoire", -5.2, 1, -.42)
    for k in range(12):
        place("Buste" if 0 < k < 7 else "Queue", -4.1 + .92 * k, [.7, .85, 1, 1, .92, .8, .66, .75, .64, .53, .42, .3][k])
    place("Nageoires", -2.3, .8)
    for e, r, c in ((3.5, (50, 0, -35), (1, .97, .9)), (1.2, (65, 0, 150), (.6, .8, 1))):
        l = bpy.data.objects.new("S", bpy.data.lights.new("S", "SUN"))
        l.data.energy, l.data.color, l.rotation_euler = e, c, tuple(math.radians(q) for q in r)
        sc.collection.objects.link(l)
    w = bpy.data.worlds.new("w")
    w.use_nodes = True
    w.node_tree.nodes["Background"].inputs[0].default_value = (.16, .30, .12, 1)
    sc.world = w
    cam = bpy.data.objects.new("c", bpy.data.cameras.new("c"))
    sc.collection.objects.link(cam)
    sc.camera, sc.render.resolution_x, sc.render.resolution_y, sc.render.engine = cam, 900, 620, "BLENDER_EEVEE"
    sc.view_settings.view_transform = "Standard"
    for k, (p, v) in enumerate((((15, 1, 1.5), (0, 0, .3)), ((6, 13, 1.5), (0, 3, .8)))):
        cam.location = p
        cam.rotation_euler = (Vector(v) - Vector(p)).to_track_quat("-Z", "Y").to_euler()
        sc.render.filepath = sortie.replace(".png", f"{k}.png")
        bpy.ops.render.render(write_still=True)


if __name__ == "__main__":
    a = sys.argv[sys.argv.index("--") + 1:]
    if "--voir" in a:
        voir(a[a.index("--voir") + 1])
    else:
        rampe()
        for n in [q for q in a if q in PIECES] or PIECES:
            piece(n)
