"""Aura épique « Méduse » : couronne de serpents en 3D, émeraude et bronze, yeux d'or ; éclats de marbre.
SerpentsMeduse1 (2048, 4x4) : 16 images d'une boucle, la couronne ondule et deux serpents sifflent.
MarbreMeduse1 (1024, 2x2) : quatre éclats de statue antique (cannelure, frise, mèche, éclat nu).
Usage : blender -b --factory-startup -P meduse.py -- serpents dossier debut fin   (images debut à fin - 1)
        blender -b --factory-startup -P meduse.py -- marbre dossier
        puis   python meduse.py dossier   (monte ce qui est rendu)"""
import math
import os
import sys

ICI = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, ICI)
VUES = 16
# lieu de la tête (x, z), départ (angle depuis le haut), recul, taille, regard (degrés vers la caméra), gueule, phase
SERPENTS = (
    (-.74, -.30, -112, .10, .25, 34, 4, .10), (.76, -.16, 100, .12, .26, 40, 34, .55),
    (-.67, .22, -74, .04, .29, 44, 42, .35), (.63, .36, 60, .06, .27, 34, 5, .80),
    (-.40, .62, -34, .10, .27, 56, 5, .00), (.17, .76, 12, .02, .31, 60, 50, .45),
    (-.33, .13, -40, -.10, .20, 60, 5, .65), (.38, .06, 80, -.10, .20, 50, 30, .20),
    (-.10, .43, -4, -.02, .20, 72, 5, .90),
)

def rendre_serpents(dossier, debut, fin):
    import bpy
    import numpy as np
    from rendu import image, scene
    sc = scene(1024, 2.16, (((-3.2, 1.8, 2.2), 420, (.15, 1, .50), 1.4), ((3.4, 2.0, 1.4), 400, (.30, 1, .40), 1.4),
                         ((-1.6, -4.2, 3.6), 260, (1, .90, .70), 1.0), ((2.2, -4.0, -1.8), 70, (1, .58, .22), 1.6)), 24)
    def matiere(nom, rug, metal, lueur=0, c=None):
        m = bpy.data.materials.new(nom)
        m.use_nodes = True
        n = m.node_tree
        b = n.nodes["Principled BSDF"]
        b.inputs["Roughness"].default_value, b.inputs["Metallic"].default_value = rug, metal
        if c:
            b.inputs["Base Color"].default_value = b.inputs["Emission Color"].default_value = (*c, 1)
            b.inputs["Emission Strength"].default_value = lueur
        else:
            a = n.nodes.new("ShaderNodeVertexColor")
            a.layer_name = "Teinte"
            n.links.new(a.outputs["Color"], b.inputs["Base Color"])
        return m
    PEAU, OEIL, FENTE = matiere("Peau", .30, .35), matiere("Oeil", .2, 0, 1.5, (1, .50, .03)), matiere("Fente", .2, 0, 0, (.01, .01, .0))
    CORNE = matiere("Corne", .3, .6, 0, (.10, .045, .015))
    GUEULE, CROC, LANGUE = matiere("Gueule", .4, 0, .25, (.42, .03, .05)), matiere("Croc", .25, 0, .25, (.95, .88, .70)), matiere("Langue", .4, 0, .3, (.03, .01, .02))
    NOIR, VERT, CLAIR, BRONZE, PALE = (np.array(q) for q in ((.002, .008, .006), (.004, .050, .026), (.03, .26, .11), (.22, .088, .020), (.50, .28, .085)))
    uni = lambda q: q / np.linalg.norm(q, axis=-1, keepdims=True)
    doux = lambda a, b, x: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1))
    mel = lambda a, b, k: a + (b - a) * np.asarray(k)[..., None]
    def objet(v, f, m, c=None):
        g = bpy.data.meshes.new("m")
        g.from_pydata(v.reshape(-1, 3).tolist(), [], f)
        g.materials.append(m)
        g.shade_smooth()
        if c is not None:
            t = g.color_attributes.new("Teinte", "FLOAT_COLOR", "POINT")
            t.data.foreach_set("color", np.c_[c.reshape(-1, 3), np.ones(c.size // 3)].astype(np.float32).ravel())
        sc.collection.objects.link(bpy.data.objects.new("m", g))
    grille = lambda n, s: [(i * s + j, i * s + (j + 1) % s, (i + 1) * s + (j + 1) % s, (i + 1) * s + j) for i in range(n - 1) for j in range(s)]
    def ecailles(u, v):
        """Losanges qui se recouvrent : hauteur 0 au joint, 1 au milieu."""
        a, b = (u + v) % 1, (u - v) % 1
        return np.minimum(np.minimum(a, 1 - a), np.minimum(b, 1 - b)) * 2
    def boule(c, rx, ax, m, n=14):
        th, ph = np.meshgrid(np.linspace(0, math.pi, n), np.arange(2 * n) * math.pi / n, indexing="ij")
        d = np.stack([np.sin(th) * np.cos(ph), np.sin(th) * np.sin(ph), np.cos(th)], -1) * np.array(rx)
        objet(c + d @ ax, grille(n, 2 * n), m)
    def corne(pts, r, m):
        pts, n = np.array(pts), 10
        t = uni(np.gradient(pts, axis=0))
        a = uni(np.cross(t, np.array([.31, .87, .37])))
        b = np.cross(t, a)
        q = np.arange(n) * math.tau / n
        objet(pts[:, None] + (a[:, None] * np.cos(q)[None, :, None] + b[:, None] * np.sin(q)[None, :, None]) * np.array(r)[:, None, None], grille(len(pts), n), m)
    def tete(h, F, U, e, gueule, t, ph):
        """Vipère : crâne en fer de lance, arcades froncées, crocs. Repère : x côté, y avant, z haut ; longueur 1."""
        X = np.cross(F, U)
        ax = np.stack([X, F, U]) * e
        M = lambda q: h + np.asarray(q, float) @ ax
        n, S = 70, 56
        s, a = np.linspace(0, 1, n), np.arange(S) * math.tau / S
        larg = np.interp(s, (0, .10, .28, .42, .60, .80, .93, 1), (.19, .25, .37, .345, .245, .195, .150, .03))
        haut = np.interp(s, (0, .15, .35, .55, .72, .90, 1), (.17, .20, .235, .225, .165, .120, .03))
        bas = np.interp(s, (0, .2, .5, .9, 1), (.16, .13, .10, .06, .01))
        lisse = lambda q: np.convolve(np.pad(q, 4, mode="edge"), np.ones(9) / 9, "valid")
        larg, haut, bas = lisse(larg), lisse(haut), lisse(bas)
        larg[-1] = haut[-1] = bas[-1] = .004
        rot = lambda p, g: np.stack([p[..., 0], .2 + (p[..., 1] - .2) * math.cos(g) - p[..., 2] * math.sin(g), (p[..., 1] - .2) * math.sin(g) + p[..., 2] * math.cos(g)], -1)
        ouvre = math.radians(gueule)
        for dessus in (True, False):
            ca, sa = np.cos(a)[None], np.sin(a)[None]
            x = larg[:, None] * np.sign(ca) * np.abs(ca) ** .85 * (1 if dessus else .90)
            if dessus:
                z = np.where(sa > 0, haut[:, None] * np.abs(sa) ** .8, -.030 * np.abs(sa))
                arcade = np.exp(-((s[:, None] - .56) / .15) ** 2) * np.exp(-((np.abs(ca) - .66) / .20) ** 2) * (sa > 0)
                z, x = z + .070 * arcade, x * (1 + .40 * arcade)
                z = z - .035 * np.exp(-((s[:, None] - .74) / .12) ** 2) * np.exp(-(ca / .35) ** 2) * (sa > 0)
            else:
                z = np.where(sa > 0, .012, -bas[:, None] * np.abs(sa) ** .8)
            p = np.stack([x, np.broadcast_to(s[:, None], x.shape) * (1 if dessus else .94), z], -1)
            ec = ecailles(s[:, None] * 9, (a / math.tau)[None] * 14)
            if dessus:
                k = np.clip(sa, 0, 1)
                c = mel(NOIR, VERT, doux(.05, .5, ec))
                c = mel(c, CLAIR, .55 * arcade + .30 * doux(.5, .9, ec) * k)
                marque = np.exp(-((np.abs(x) - .10 - .16 * (1 - s[:, None])) / .030) ** 2) * (sa > .2)  # V de bronze sur le crâne
                c = mel(c, BRONZE, np.clip(marque, 0, 1))
                c = mel(c, PALE, .8 * (np.abs(sa) < .16))
                p[..., 2] += .012 * ec * (sa > .1)
            else:
                c = mel(BRONZE, PALE, doux(.1, .6, ec))
            p = rot(p, ouvre * (.36 if dessus else -.64))
            objet(M(p), grille(n, S), PEAU, c)
        if gueule > 12:
            for dessus in (True, False):  # chair : voile dans la gueule
                q = np.array([(sx * larg[i] * .80, s[i] * .92, -.040 if dessus else .026) for i in range(8, 66) for sx in (-1, 0, 1)])
                q = rot(q, ouvre * (.36 if dessus else -.64))
                f = [(i * 3 + j, i * 3 + j + 1, i * 3 + j + 4, i * 3 + j + 3) for i in range(57) for j in range(2)]
                objet(M(q), f, GUEULE)
            for sx in (-1, 1):
                k = np.linspace(0, 1, 9)
                q = np.stack([sx * (.115 + .01 * k), .86 - .13 * k ** 1.6, -.02 - .24 * k], -1)
                corne(M(rot(q, ouvre * .36)), .026 * e * (1 - k) ** .7 + .001, CROC)
            sort = .5 + .5 * math.sin(math.tau * (2 * t + ph))
            k = np.linspace(0, 1, 16)
            for sx in (-1, 1):
                q = np.stack([sx * .10 * np.clip((k - .6) / .4, 0, 1) ** 1.3, .35 + (.62 + .28 * sort) * k, .02 - .05 * k + .10 * k * k * math.sin(math.tau * (2 * t + ph) + 1)], -1)
                corne(M(rot(q, -ouvre * .30)), .020 * e * (1 - .7 * k), LANGUE)
        base = np.stack([uni(X), uni(F), uni(U)])
        for sx in (-1, 1):
            c = rot(np.array((sx * .250, .600, .098)), ouvre * .36)
            boule(M(c), (.040 * e, .070 * e, .044 * e), base, OEIL)
            boule(M(c + (sx * .027, .020, 0)), (.018 * e, .013 * e, .042 * e), base, FENTE)
            k = np.linspace(0, 1, 8)
            q = np.stack([sx * (.225 + .06 * k), .54 - .30 * k, .235 + .13 * k ** .7], -1)
            corne(M(rot(q, ouvre * .36)), .042 * e * (1 - k) ** .8 + .001, CORNE)
    for k in range(debut, fin):
        for o in [o for o in sc.collection.objects if o.type == "MESH"]:
            bpy.data.objects.remove(o)
        t = k / VUES
        onde = lambda f, ph: math.sin(math.tau * (f * t + ph))
        for x, z, a0, y, e, regard, gueule, ph in SERPENTS:
            cote = math.copysign(1, x)
            H = np.array((x + .030 * onde(1, ph), y - .18, z + .026 * onde(1, ph + .3)))
            g = math.radians(regard + 7 * onde(1, ph + .15))
            F = uni(np.array((cote * math.cos(g), -math.sin(g), -.16 + .10 * onde(1, ph + .5))))
            U = uni(np.array((cote * -.10, -.34, 1.0)))
            U = uni(U - F * (U @ F))
            d0 = np.array((math.sin(math.radians(a0)), 0, math.cos(math.radians(a0))))
            B = np.array((.05 * cote, .22, -.16))
            L = np.linalg.norm(H - B)
            n, S = 420, 40
            s = np.linspace(0, 1, n)[:, None]
            d0 = uni(d0 + np.array((0, 0, .35)))
            P1, P2 = B + d0 * L * .75, H - F * L * .62 + np.array((0, .05, .05))
            p = (1 - s) ** 3 * B + 3 * (1 - s) ** 2 * s * P1 + 3 * (1 - s) * s * s * P2 + s ** 3 * H
            tan = uni(np.gradient(p, axis=0))
            lat = uni(np.cross(tan, np.array((0., -1, 0))))
            p = p + lat * (np.sin(math.tau * (1.35 * s - t + ph)) * .075 * L * np.sin(math.pi * s) ** 1.2)  # la vague remonte le corps
            tan = uni(np.gradient(p, axis=0))
            dos = uni(np.array((-cote * .55, -.65, .5))) * (1 - s ** 2) + U * s ** 2
            dos = uni(dos - tan * (dos * tan).sum(1, keepdims=True))
            lat = np.cross(tan, dos)
            r = e * np.interp(s[:, 0], (0, .45, .8, .93, 1), (.27, .29, .235, .185, .185))
            a = np.arange(S) * math.tau / S
            long_ = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))])
            u = long_[:, None] / (e * .175)
            ec = ecailles(u, a[None] / math.tau * 16)
            dessus = np.sin(a)[None]  # 1 sur le dos, -1 sous le ventre
            ventre = doux(-.35, -.62, dessus) * np.ones_like(u)
            plaque = 1 - np.abs((u * 1.25 % 1) * 2 - 1) ** 6
            haut = ec * .055 * (1 - ventre) + plaque * .05 * ventre
            v = p[:, None] + (lat[:, None] * np.cos(a)[None, :, None] + dos[:, None] * np.sin(a)[None, :, None]) * (r[:, None] * (1 + haut))[..., None]
            c = mel(NOIR, VERT, doux(.05, .55, ec))
            c = mel(c, CLAIR, .55 * doux(.55, .95, ec) * doux(-.3, .5, dessus))
            zig = np.abs(((u / 5.5) % 1) * 2 - 1)  # losanges de bronze le long du dos
            motif = doux(.10, -.02, np.abs(np.arcsin(np.clip(dessus, -1, 1)) - math.pi / 2) / 1.5 - .62 * zig + .12) * doux(.1, .35, ec)
            c = mel(c, BRONZE, .85 * motif)
            c = mel(c, mel(BRONZE * .35, PALE, plaque), ventre)
            c = c * (.25 + .75 * doux(.02, .35, s[:, 0]))[:, None, None]  # le pied se perd dans l'ombre
            objet(v, grille(n, S), PEAU, c)
            tete(H - F * e * .10, F, U, e * 1.08, gueule * (.72 + .28 * onde(1, ph + .2)), t, ph)
        image(sc, f"{dossier}/serpents_{k:02d}.png")

def rendre_marbre(dossier):
    import random
    import bmesh
    import bpy
    from mathutils import Matrix, Vector as V
    from rendu import image, scene
    sc = scene(1024, 2.3, (((-3, -2.5, 3.6), 300, (1, .95, .84), .8), ((3.4, .6, .6), 34, (.55, 1, .72), 1.2), ((-2.6, 1.6, -2.4), 26, (.5, .95, .68), 1.4)), 32)
    m = bpy.data.materials.new("Marbre")
    m.use_nodes = True
    n, L = m.node_tree.nodes, m.node_tree.links
    b = n["Principled BSDF"]
    b.inputs["Roughness"].default_value = .62
    bruit, rampe, grain, bosse = n.new("ShaderNodeTexNoise"), n.new("ShaderNodeValToRGB"), n.new("ShaderNodeTexNoise"), n.new("ShaderNodeBump")
    bruit.inputs["Scale"].default_value, bruit.inputs["Detail"].default_value, bruit.inputs["Distortion"].default_value = 1.6, 9, 2.4
    e = rampe.color_ramp.elements
    e[0].position, e[0].color, e[1].position, e[1].color = .47, (.42, .41, .36, 1), .53, (.40, .39, .35, 1)
    veine = e.new(.50)
    veine.color = (.02, .10, .06, 1)
    grain.inputs["Scale"].default_value, grain.inputs["Detail"].default_value = 9, 8
    bosse.inputs["Strength"].default_value, bosse.inputs["Distance"].default_value = .5, .06
    L.new(bruit.outputs[0], rampe.inputs[0]), L.new(rampe.outputs[0], b.inputs["Base Color"])
    L.new(grain.outputs[0], bosse.inputs["Height"]), L.new(bosse.outputs[0], b.inputs["Normal"])
    def mesh(nom, bm):
        g = bpy.data.meshes.new(nom)
        bm.to_mesh(g), bm.free()
        g.materials.append(m)
        o = bpy.data.objects.new(nom, g)
        sc.collection.objects.link(o)
        return o
    def bloc(graine, q):  # éclat : enveloppe de points au hasard, à grandes faces
        R, bm = random.Random(graine), bmesh.new()
        for _ in range(15):
            d = V([R.gauss(0, 1) for _ in range(3)]).normalized()
            bm.verts.new([d[i] * q[i] * R.uniform(.86, 1.1) for i in range(3)])
        x = bmesh.ops.convex_hull(bm, input=bm.verts)
        bmesh.ops.delete(bm, geom=list({v for v in x["geom_interior"] if isinstance(v, bmesh.types.BMVert)}), context="VERTS")
        return mesh("Eclat", bm)
    def prisme(pts, y0, y1):
        bm = bmesh.new()
        f = bm.faces.new([bm.verts.new((x, y0, z)) for x, z in pts])
        x = bmesh.ops.extrude_face_region(bm, geom=[f])
        bmesh.ops.translate(bm, vec=(0, y1 - y0, 0), verts=[v for v in x["geom"] if isinstance(v, bmesh.types.BMVert)])
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        return bm
    def couper(a, o):
        k = a.modifiers.new("B", "BOOLEAN")
        k.operation, k.object, k.solver, k.use_self = "INTERSECT", o, "EXACT", True
        o.hide_render = True
    def sculpture(i):
        if i == 0:  # tambour de colonne cannelée
            r = lambda a: 1.0 - .13 * abs(math.sin(a * 9)) ** .7
            pts = [(r(a) * math.cos(a), r(a) * math.sin(a)) for a in (k * math.tau / 400 for k in range(400))]
            o = mesh("Colonne", prisme(pts, -1.4, 1.4))
            o.data.transform(Matrix.Rotation(math.pi / 2, 4, "X") @ Matrix.Translation((0, 0, 0)))
            o.data.transform(Matrix.Translation((0, .62, 0)))
            couper(o, bloc(4, (.62, .85, .92)))
        elif i == 1:  # frise à la grecque
            bm = prisme([(-1.3, -.62), (1.3, -.62), (1.3, .62), (-1.3, .62)], -.12, .5)
            def barre(x0, z0, x1, z1):
                q = prisme([(x0, z0), (x1, z0), (x1, z1), (x0, z1)], -.26, -.05)
                g = bpy.data.meshes.new("t")
                q.to_mesh(g), q.free(), bm.from_mesh(g)
            w = .085
            for z in (-.60, .515):
                barre(-1.3, z, 1.3, z + w)
            for k in range(-2, 3):
                x = k * .62 - .28
                barre(x, -.40, x + w, .40), barre(x, .315, x + .50, .40), barre(x + .415, -.18, x + .50, .40), barre(x + .20, -.18, x + .50, -.095), barre(x + .20, -.18, x + .20 + w, .16), barre(x, -.40, x + .62, -.315)
            o = mesh("Frise", bm)
            couper(o, bloc(11, (.92, .62, .74)))
        else:
            o = bloc(21 + i, (.55, .5, .88) if i == 2 else (.74, .5, .56))
        o.rotation_euler = ((.25, .3, -.35), (-.15, -.35, .4), (.2, .5, .3), (.1, -.3, -.5))[i]
        k = o.modifiers.new("Biseau", "BEVEL")
        k.width, k.segments, k.limit_method = (.006 if i < 2 else .018), 2, "ANGLE"
    for i in range(4):
        for o in [o for o in sc.collection.objects if o.type == "MESH"]:
            bpy.data.objects.remove(o)
        sculpture(i)
        image(sc, f"{dossier}/marbre_{i}.png")

def monter(dossier):
    from PIL import Image, ImageChops, ImageFilter
    uni = lambda rgb, m: Image.merge("RGBA", [Image.new("L", m.size, v) for v in rgb] + [m])
    def case(im, c, lueur, force):  # liseré clair : lisible sur une fumée sombre
        im = im.resize((c, c), Image.LANCZOS)
        a = im.getchannel("A")
        o = uni(lueur, a.filter(ImageFilter.MaxFilter(5)).filter(ImageFilter.GaussianBlur(1.6)).point(lambda v: round(v * force)))
        o.alpha_composite(im)
        a = o.getchannel("A")
        for b in ((0, 0, c, 3), (0, c - 3, c, c), (0, 0, 3, c), (c - 3, 0, c, c)):
            assert a.crop(b).getextrema()[1] < 8, "le dessin touche le bord de sa case"
        return o
    if os.path.exists(f"{dossier}/serpents_{VUES - 1:02d}.png"):
        f = Image.new("RGBA", (2048, 2048), (20, 90, 50, 0))
        for k in range(VUES):
            f.paste(case(Image.open(f"{dossier}/serpents_{k:02d}.png").convert("RGBA"), 512, (52, 214, 124), .34), (k % 4 * 512, k // 4 * 512))
        f.save(f"{ICI}/images/SerpentsMeduse1.png")
        print("serpents", f.size)
    if os.path.exists(f"{dossier}/pierre.raw"):  # sol en pierre, de meduse_pierre.py
        Image.frombytes("RGBA", (1024, 1024), open(f"{dossier}/pierre.raw", "rb").read()).save(f"{ICI}/images/PierreMeduse1.png")
    if os.path.exists(f"{dossier}/marbre_3.png"):
        f = Image.new("RGBA", (1024, 1024), (120, 130, 118, 0))
        for k in range(4):
            f.paste(case(Image.open(f"{dossier}/marbre_{k}.png").convert("RGBA"), 512, (60, 190, 120), .22), (k % 2 * 512, k // 2 * 512))
        f.save(f"{ICI}/images/MarbreMeduse1.png")
        print("marbre", f.size)

if "--" in sys.argv:
    q = sys.argv[sys.argv.index("--") + 1:]
    rendre_marbre(q[1]) if q[0] == "marbre" else rendre_serpents(q[1], int(q[2]), int(q[3]))
elif __name__ == "__main__":
    monter(sys.argv[1])
