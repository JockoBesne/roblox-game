"""SagittaireArc1 (1024) : le symbole du Sagittaire en 3D. Une flèche d'argent monte vers la droite, l'arc fait sa barre.
Usage : blender -b --factory-startup -P sagittaire.py -- dossier   puis   python sagittaire.py dossier images"""
import math
import os
import sys

# repère de l'arme : x en travers, z le long de la flèche ; à l'image, z monte vers la droite à 45 degrés
TALON, POINTE, POIGNEE, ENVERGURE, RECUL = -1.02, 1.08, -.26, .72, .32
image_de = lambda x, z: ((z + x) / math.sqrt(2), (z - x) / math.sqrt(2))
def branche(t, s):
    """Une branche de l'arc, de la poignée (t = 0) au bout : elle recule, puis se relève en crosse."""
    return s * ENVERGURE * (t + .10 * math.sin(math.pi * t)) / 1.0, POIGNEE + .05 * math.sin(math.pi * min(1, t * 2.2)) - RECUL * t ** 1.9 + .13 * max(0, (t - .80) / .20) ** 2
def barbe(t, s):
    """Une des deux longues lames de la pointe, à 45 degrés de la flèche."""
    return s * (.42 * t + .035 * math.sin(math.pi * t)), POINTE - .02 - .42 * t + .045 * t ** 3

def rendre(dossier):
    import bpy
    import bmesh
    from mathutils import Matrix
    sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
    from rendu import image, scene
    sc = scene(1024, 2.0, (((-2.6, -3.6, 3.4), 270, (.95, .97, 1), .8), ((3.0, -1.6, -1.2), 120, (.42, .56, 1), 1.0), ((-3.0, 1.2, -1.0), 170, (.40, .50, 1), 1.0), ((1.5, 1.8, 3.2), 240, (.86, .90, 1), 1.2)), 48)
    w = bpy.data.worlds.new("W")
    sc.world, w.use_nodes = w, True
    w.node_tree.nodes["Background"].inputs[0].default_value = (.05, .08, .20, 1)

    def matiere(nom, col, metal, rug, lueur=(0, 0, 0), force=0.0, etoiles=0.0):
        m = bpy.data.materials.new(nom)
        m.use_nodes = True
        n = m.node_tree
        b = n.nodes["Principled BSDF"]
        b.inputs["Base Color"].default_value, b.inputs["Metallic"].default_value, b.inputs["Roughness"].default_value = (*col, 1), metal, rug
        b.inputs["Emission Color"].default_value, b.inputs["Emission Strength"].default_value = (*lueur, 1), force
        if etoiles:
            v, q = n.nodes.new("ShaderNodeTexVoronoi"), n.nodes.new("ShaderNodeValToRGB")
            v.inputs["Scale"].default_value = etoiles
            q.color_ramp.elements[0].color, q.color_ramp.elements[0].position = (5, 6, 8, 1), .06
            q.color_ramp.elements[1].color, q.color_ramp.elements[1].position = (*lueur, 1), .12
            n.links.new(v.outputs["Distance"], q.inputs["Fac"]), n.links.new(q.outputs["Color"], b.inputs["Emission Color"])
        return m
    ARGENT = matiere("argent", (.86, .90, 1), .55, .24)
    n = ARGENT.node_tree  # les bords fuyants prennent la lumière du ciel
    f, q = n.nodes.new("ShaderNodeLayerWeight"), n.nodes.new("ShaderNodeValToRGB")
    f.inputs["Blend"].default_value = .35
    q.color_ramp.elements[0].color, q.color_ramp.elements[0].position = (0, 0, 0, 1), .30
    q.color_ramp.elements[1].color, q.color_ramp.elements[1].position = (.30, .46, 1, 1), .95
    n.links.new(f.outputs["Facing"], q.inputs["Fac"]), n.links.new(q.outputs["Color"], n.nodes["Principled BSDF"].inputs["Emission Color"])
    n.nodes["Principled BSDF"].inputs["Emission Strength"].default_value = .5
    ACIER = matiere("acier", (.16, .20, .36), 1, .34)
    NUIT = matiere("nuit", (.012, .022, .085), .3, .30, (.010, .022, .10), .9, 22)
    OR = matiere("or", (1, .66, .26), .3, .22, (1, .46, .12), .55)
    CORDE = matiere("corde", (.7, .82, 1), 0, .5, (.62, .78, 1), 4)
    TOUR = Matrix.Rotation(math.pi / 4, 4, "Y")

    def objet(bm, mat, lisse=False):
        me = bpy.data.meshes.new("m")
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        for f in bm.faces:
            f.smooth = lisse
        bm.to_mesh(me), bm.free()
        me.materials.append(mat)
        o = bpy.data.objects.new("m", me)
        o.matrix_world = TOUR
        sc.collection.objects.link(o)

    def lame(chemin, larg, mat, ep=.45, y=0.0, n=30, arete=0.0):
        """Lame à section en losange le long de `chemin(t)` ; larg(t) : demi-largeur ; arete décale le fil vers un bord."""
        bm, rangs = bmesh.new(), []
        for k in range(n + 1):
            t = k / n
            (x0, z0), (x1, z1) = chemin(max(0, t - .01)), chemin(min(1, t + .01))
            l = math.hypot(x1 - x0, z1 - z0) or 1
            nx, nz, (x, z), e = -(z1 - z0) / l, (x1 - x0) / l, chemin(t), max(.0008, larg(t))
            rangs.append([bm.verts.new(p) for p in ((x + nx * e, y, z + nz * e), (x + nx * e * arete, y - e * ep, z + nz * e * arete), (x - nx * e, y, z - nz * e), (x + nx * e * arete, y + e * ep, z + nz * e * arete))])
        for a, b in zip(rangs, rangs[1:]):
            for i in range(4):
                bm.faces.new((a[i], a[(i + 1) % 4], b[(i + 1) % 4], b[i]))
        bm.faces.new(rangs[0]), bm.faces.new(rangs[-1])
        objet(bm, mat)

    def fil(pts, r, mat):
        cu = bpy.data.curves.new("c", "CURVE")
        cu.dimensions, cu.bevel_depth, cu.bevel_resolution = "3D", r, 4
        s = cu.splines.new("POLY")
        s.points.add(len(pts) - 1)
        for p, q in zip(s.points, pts):
            p.co = (*q, 1)
        cu.materials.append(mat)
        o = bpy.data.objects.new("c", cu)
        o.matrix_world = TOUR
        sc.collection.objects.link(o)

    def gemme(x, z, r, h, mat, y=0.0, tour=0.0):
        """Cristal taillé : deux pyramides à six pans."""
        bm = bmesh.new()
        c = [bm.verts.new((r * math.cos(a) , r * math.sin(a), 0)) for a in (k * math.pi / 3 for k in range(6))]
        haut, bas = bm.verts.new((0, 0, h)), bm.verts.new((0, 0, -h * .55))
        for k in range(6):
            bm.faces.new((c[k], c[(k + 1) % 6], haut)), bm.faces.new((c[(k + 1) % 6], c[k], bas))
        bmesh.ops.transform(bm, matrix=Matrix.Translation((x, y, z)) @ Matrix.Rotation(tour, 4, "Y"), verts=bm.verts)
        objet(bm, mat)

    def bague(z, r, h, mat):
        bm = bmesh.new()
        bmesh.ops.create_cone(bm, cap_ends=True, segments=24, radius1=r, radius2=r, depth=h, matrix=Matrix.Translation((0, 0, z)))
        objet(bm, mat, True)

    seg = lambda a, b: (lambda t: (a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t))
    # flèche : fût d'acier sombre, deux fils d'argent en torsade, bagues
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, segments=16, radius1=.020, radius2=.017, depth=1.92, matrix=Matrix.Translation((0, 0, .0)))
    objet(bm, ACIER, True)
    for p in (0, math.pi):
        fil([(.0225 * math.cos(p + 46 * z), .0225 * math.sin(p + 46 * z), z) for z in (-.62 + 1.48 * k / 700 for k in range(701))], .0052, ARGENT)
    for z, r in ((-.66, .034), (-.60, .028), (.30, .030), (.80, .036), (.86, .030)):
        bague(z, r, .022, ARGENT)
    # pointe du symbole : deux longues lames, une gouttière de nuit, un cristal d'or
    for s in (-1, 1):
        lame(lambda t, s=s: barbe(t, s), lambda t: .058 * (.30 + .70 * math.sin(math.pi * min(1, .12 + .88 * t)) ** .7) * (1 - t ** 5) , ARGENT, .55, arete=.15 * s)
        lame(lambda t, s=s: barbe(.14 + .62 * t, s), lambda t: .012 * math.sin(math.pi * t) ** .5, NUIT, 1.0, y=-.026)
        lame(lambda t, s=s: (s * (.012 + .10 * t), .86 - .13 * t - .05 * t * t), lambda t: .024 * (1 - t) ** .7, ARGENT)  # ergots
    gemme(0, POINTE - .055, .052, .150, OR, -.02)
    # arc : deux branches en lame, plates-bandes de nuit, piques sur le dos, cristaux
    for s in (-1, 1):
        lame(lambda t, s=s: branche(t, s), lambda t: .052 * (1 - t) ** .55 * (1 - .25 * t) + .009, ARGENT, .60, n=60, arete=.25 * s)
        lame(lambda t, s=s: branche(.13 + .52 * t, s), lambda t: .015 * math.sin(math.pi * t) ** .45, NUIT, 1.1, y=-.022)
        for t, h in ((.20, .15), (.33, .135), (.46, .118), (.58, .10), (.69, .082), (.79, .065)):  # piques, couchées vers le bout
            x, z = branche(t, s)
            lame(seg((x, z + .010), (x + s * h * .80, z + h)), lambda u, h=h: .15 * h * (1 - u) ** .8, ARGENT)
        x, z = branche(1, s)
        gemme(x, z, .026, .062, OR, -.01, s * .9)
        x, z = branche(.71, s)
        gemme(x, z, .020, .034, OR, -.030)
        fil([(*branche(.985, s)[:1], .0, branche(.985, s)[1]), (0, 0, TALON + .05)], .0042, CORDE)
    for z, r in ((POIGNEE - .055, .046), (POIGNEE + .055, .046)):
        bague(z, r, .020, ARGENT)
    bague(POIGNEE, .040, .10, NUIT)
    gemme(0, POIGNEE, .034, .050, OR, -.040)
    # empennage : plumes de métal, couchées vers le talon
    for s in (-1, 1):
        for k in range(8):
            z, h = -.66 - .040 * k, .155 - .008 * abs(k - 3)
            lame(lambda t, s=s, z=z, h=h: (s * (.014 + h * t), z - .16 * t - .05 * t * t), lambda t: .024 * math.sin(math.pi * min(1, .25 + .75 * t)) ** .7, NUIT if k % 3 == 1 else ARGENT, .35, y=.004 * k)
    lame(seg((0, -.93), (0, TALON - .03)), lambda t: .030 * (1 - .5 * t), ARGENT)
    image(sc, f"{dossier}/sagittaire.png")

def monter(dossier, images):
    from PIL import Image, ImageDraw, ImageFilter
    N, E = 1024, 3
    BLEU, FEU = (74, 124, 255), (255, 190, 96)
    im = Image.open(f"{dossier}/sagittaire.png").convert("RGBA")
    a = im.getchannel("A")
    P = lambda x, z: tuple(((q + 1) / 2 if i == 0 else (1 - q) / 2) * N * E for i, q in enumerate(image_de(x, z)))
    or_, bleu = Image.new("L", (N * E,) * 2), Image.new("L", (N * E,) * 2)
    def eclat(m, p, l):
        x, y = P(*p)
        k = N * E / 2
        for lx, ly in ((l * .62, l * .055), (l * .055, l)):
            ImageDraw.Draw(m).polygon([(x - lx * k, y), (x, y - ly * k), (x + lx * k, y), (x, y + ly * k)], fill=255)
    eclat(or_, (0, POINTE + .02), .17)
    for s in (-1, 1):
        eclat(bleu, branche(1, s), .10), eclat(bleu, barbe(1, s), .075)
    eclat(bleu, (0, POIGNEE), .06)
    or_, bleu = or_.resize((N, N), Image.LANCZOS), bleu.resize((N, N), Image.LANCZOS)
    flou = lambda m, r, f: m.filter(ImageFilter.GaussianBlur(r)).point(lambda v: min(255, round(v * f)))
    uni = lambda rgb, m: Image.merge("RGBA", [Image.new("L", (N, N), v) for v in rgb] + [m])
    o = Image.new("RGBA", (N, N), (*BLEU, 0))
    for rgb, m in ((BLEU, flou(a, 15, .34)), (BLEU, flou(a, 4, .50)), (BLEU, flou(bleu, 9, 1.8)), (FEU, flou(or_, 16, 2.4))):
        o.alpha_composite(uni(rgb, m))
    o.alpha_composite(im)
    for rgb, m in ((FEU, flou(or_, 5, 1.2)), ((255, 250, 236), or_), ((255, 255, 255), bleu)):
        o.alpha_composite(uni(rgb, m))
    q = round(N * .96)
    f = Image.new("RGBA", (N, N))
    f.paste(o.resize((q, q), Image.LANCZOS), ((N - q) // 2,) * 2)
    b = f.getchannel("A")
    assert max(b.crop(c).getextrema()[1] for c in ((0, 0, N, 1), (0, N - 1, N, N), (0, 0, 1, N), (N - 1, 0, N, N))) < 8, "touche le bord"
    f.save(f"{images}/SagittaireArc1.png")
    print("SagittaireArc1")

if __name__ == "__main__":
    if "--" in sys.argv:
        rendre(sys.argv[-1])
    else:
        monter(*sys.argv[1:])
