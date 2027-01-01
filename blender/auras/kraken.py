"""Kraken de l'aura « Appel des abysses », en 3D : peau noire et mouillée, bords violets, ventouses et yeux lilas qui luisent.
Tentacule1 (2048, 8x8) : 64 images d'un tentacule qui sort du sol, ondule, s'enroule et replonge ; le bas de la case est le sol.
KrakenTete1 et KrakenYeux1 (1024) : la tête, paupières closes, et ses yeux ouverts seuls : posés l'un sur l'autre, il cligne.
Usage : blender -b --factory-startup -P kraken.py -- tentacule dossier debut fin   (images debut à fin - 1, pour répartir)
        blender -b --factory-startup -P kraken.py -- tete dossier fermee|ouverte
        puis   python kraken.py dossier   (monte ce qui est rendu)"""
import math
import os
import sys

ICI = os.path.dirname(os.path.abspath(__file__))
VUES, COTE = 64, 320
doux = lambda a, b, x: (lambda t: t * t * (3 - 2 * t))(max(0, min(1, (x - a) / (b - a))))
LONG = 2.42  # longueur du tentacule ; la case va de -1 à 1

def scene(cote, echelle):
    import bpy
    from mathutils import Vector as V
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    cam = bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam"))
    sc.collection.objects.link(cam)
    cam.location, cam.rotation_euler = (0, -8, 0), (math.pi / 2, 0, 0)
    cam.data.type, cam.data.ortho_scale = "ORTHO", echelle
    sc.camera = cam
    # contre-jours violets de chaque côté, un peu de lumière froide devant
    for lieu, e, c, t in (((-3.4, 2.2, 1.6), 420, (.50, .20, 1), 1.6), ((3.4, 2.4, 1.0), 380, (.78, .26, 1), 1.6), ((-1.2, -4.5, 3.4), 120, (.72, .74, 1), 1.2), ((0, 1.0, 4.2), 160, (.62, .36, 1), 1.4)):
        l = bpy.data.objects.new("L", bpy.data.lights.new("L", "AREA"))
        l.data.energy, l.data.size, l.data.color, l.location = e, t, c, lieu
        l.rotation_euler = (-V(lieu)).to_track_quat("-Z", "Y").to_euler()
        sc.collection.objects.link(l)
    sc.render.engine, sc.cycles.samples, sc.cycles.use_denoising = "CYCLES", 14, True
    sc.render.resolution_x = sc.render.resolution_y = cote
    sc.render.film_transparent, sc.view_settings.view_transform = True, "Standard"
    sc.render.image_settings.file_format, sc.render.image_settings.color_mode = "PNG", "RGBA"
    return sc

def matiere(nom, c, rug, lueur=0, peinte=False):
    import bpy
    m = bpy.data.materials.new(nom)
    m.use_nodes = True
    n = m.node_tree
    b = n.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value, b.inputs["Roughness"].default_value = (*c, 1), rug
    b.inputs["Emission Color"].default_value, b.inputs["Emission Strength"].default_value = (*c, 1), lueur
    if peinte:  # couleur par sommet : marbrures qui suivent la peau
        a = n.nodes.new("ShaderNodeVertexColor")
        a.layer_name = "Teinte"
        n.links.new(a.outputs["Color"], b.inputs["Base Color"])
    return m

def objet(sc, nom, v, f, m, teintes=None):
    import bpy
    g = bpy.data.meshes.new(nom)
    g.from_pydata(v, [], f)
    g.materials.append(m)
    g.shade_smooth()
    if teintes:
        t = g.color_attributes.new("Teinte", "FLOAT_COLOR", "POINT")
        for i, c in enumerate(teintes):
            t.data[i].color = (*c, 1)
    o = bpy.data.objects.new(nom, g)
    sc.collection.objects.link(o)
    return o

def ventouse(centre, dehors, long_, q, V, F, F2):
    """Petite coupe posée sur la peau : bourrelet (F) et creux (F2)."""
    a = long_.normalized()
    b = dehors.cross(a)
    base = len(V)
    prof = ((1.06, -.10), (1.02, .30), (.80, .44), (.58, .22), (.30, .06), (0, .02))
    n = 12
    for r, h in prof:
        V += [tuple(centre + (a * math.cos(k * math.tau / n) + b * math.sin(k * math.tau / n)) * r * q + dehors * h * q) for k in range(n)]
    for i in range(len(prof) - 1):
        for k in range(n):
            (F if i < 3 else F2).append((base + i * n + k, base + i * n + (k + 1) % n, base + (i + 1) * n + (k + 1) % n, base + (i + 1) * n + k))

def tentacule(dossier, debut, fin):
    import bpy
    from mathutils import Vector as V, noise
    sc = scene(COTE, 2)
    PEAU, BORD, CREUX = matiere("Peau", (.03, .012, .06), .24, 0, True), matiere("Bord", (.16, .07, .27), .34, .30), matiere("Creux", (.86, .10, .74), .4, 1.25)
    N, S = 150, 22
    for k in range(debut, fin):
        for o in [o for o in sc.collection.objects if o.type == "MESH"]:
            bpy.data.objects.remove(o)
        t = (k + .5) / VUES
        sorti = doux(0, .27, t) * (1 - doux(.79, 1, t))
        visible = LONG * max(.02, sorti)
        w = math.tau * t
        enroule = math.radians(400) * (.42 + .58 * doux(.12, .42, t)) * (1 - .35 * doux(.80, 1, t)) + math.radians(26) * math.sin(2 * w + 1)
        cap = math.radians(17 + 9 * math.sin(2 * w))  # penche d'abord vers la droite, puis s'enroule vers la gauche
        p, h = V((.05, 0, -1.08)), visible / N
        centres, axes, corps = [], [], []
        for i in range(N + 1):
            s = 1 - (visible - i * h) / LONG  # place sur le corps : 0 à la base, 1 à la pointe
            av = V((math.sin(cap), 0, math.cos(cap)))
            centres.append(p.copy()), axes.append(av), corps.append(s)
            p += av * h + V((0, -.10 * h * max(0, s - .5), 0))
            onde = math.radians(172) * math.cos(math.tau * (1.05 * s - 1.7 * t) + 1.0) * (.35 + .65 * s) * (1 - doux(.62, .85, s))
            boucle = enroule * 2.3 / .42 * max(0, (s - .58) / .42) ** 1.3
            cap += (onde - math.radians(46) * (1 - doux(.5, .7, s)) - boucle) * h / LONG
        rayon = lambda s: .010 + .150 * (1 - s) ** .82
        v, f, c = [], [], []
        camera = V((0, -1, 0))
        for q, av, s in zip(centres, axes, corps):
            dedans = V((-av.z, 0, av.x))  # côté vers lequel il s'enroule
            for j in range(S):
                a = j * math.tau / S
                d = dedans * math.cos(a) + camera * math.sin(a)
                g = noise.noise(V((s * 26, math.cos(a) * 1.6, math.sin(a) * 1.6)))
                v.append(tuple(q + d * rayon(s) * (1 + .055 * g)))
                m = doux(.05, .55, g) * .8 + .25 * max(0, math.cos(a - .66)) ** 4  # marbrures ; plus clair sous le tentacule
                c.append(tuple(x + (y - x) * min(1, m) for x, y in zip((.010, .005, .022), (.120, .034, .230))))
        for i in range(N):
            f += [(i * S + j, i * S + (j + 1) % S, (i + 1) * S + (j + 1) % S, (i + 1) * S + j) for j in range(S)]
        b = len(v)
        v.append(tuple(centres[-1] + axes[-1] * .012)), c.append(c[-1])
        f += [(N * S + j, N * S + (j + 1) % S, b) for j in range(S)]
        objet(sc, "Peau", v, f, PEAU, c)
        v, f, f2, d, rang = [], [], [], .035, 0
        while d < 1:  # deux rangs de ventouses en quinconce, de la pointe vers la base
            i = (1 - d - corps[0]) / (corps[-1] - corps[0]) * N if corps[-1] > corps[0] else -1
            if 0 <= i < N:
                i0 = int(i)
                q, av, r = centres[i0].lerp(centres[i0 + 1], i - i0), axes[i0], rayon(1 - d)
                a = math.radians(40 + (21 if rang % 2 else -21))
                dehors = V((-av.z, 0, av.x)) * math.cos(a) + camera * math.sin(a)
                ventouse(q + dehors * r * .97, dehors, av, r * .29, v, f, f2)
            d, rang = d + .0085 + .030 * d ** .8, rang + 1
        if v:
            objet(sc, "Bord", v, f, BORD), objet(sc, "Creux", v, f2, CREUX)
        sc.render.filepath = f"{dossier}/tentacule_{k:02d}.png"
        bpy.ops.render.render(write_still=True)

def tete(dossier, nom):
    import bmesh
    import bpy
    from mathutils import Matrix, Vector as V, noise
    sc = scene(1024, 2)
    sc.cycles.samples = 24
    for l in sc.collection.objects:  # visage dans l'ombre : la bête se devine à ses bords
        if l.type == "LIGHT" and l.location.y < -1:
            l.data.energy = 46
    # volumes fondus : manteau, front, arcades froncées, poches des yeux, naissance des bras
    bm = bmesh.new()
    def boule(c, q, tour=0):
        m = Matrix.Translation(V(c)) @ Matrix.Rotation(math.radians(tour), 4, "Y") @ Matrix.Diagonal((*q, 1))
        bmesh.ops.create_uvsphere(bm, u_segments=40, v_segments=24, radius=1, matrix=m)
    boule((0, .18, .36), (.43, .42, .44)), boule((0, .26, .60), (.31, .33, .34)), boule((0, .08, .02), (.35, .34, .34)), boule((0, .02, -.26), (.29, .30, .30))
    for s in (-1, 1):
        boule((s * .285, -.20, -.005), (.235, .17, .075), s * -30)  # arcade : basse au milieu, haute dehors
        boule((s * .43, -.10, .12), (.10, .10, .13), s * 38)  # corne de peau
        boule((s * .335, -.15, -.14), (.160, .150, .135))
        boule((s * .19, -.20, -.30), (.13, .14, .20), s * 18)
        for a, l in ((.20, .62), (.42, .60), (.60, .46)):  # bras qui partent vers le bas et se perdent dans l'encre
            for i in range(9):
                t = i / 8
                boule((s * (a * .55 + a * .95 * t ** 1.3), -.10 + .10 * t, -.42 - l * t), [.135 * (1 - .45 * t)] * 3)
    g = bpy.data.meshes.new("Tete")
    bm.to_mesh(g), bm.free()
    o = bpy.data.objects.new("Tete", g)
    sc.collection.objects.link(o)
    m = o.modifiers.new("R", "REMESH")
    m.mode, m.voxel_size = "VOXEL", .016
    m = o.modifiers.new("L", "SMOOTH")
    m.factor, m.iterations = .6, 14
    g = bpy.data.meshes.new_from_object(o.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    bpy.data.objects.remove(o)
    v, f, c = [], [tuple(p.vertices) for p in g.polygons], []
    for x in g.vertices:
        q, n = x.co, x.normal
        haut = doux(.05, .35, q.z)
        cote = math.atan2(q.x, .3 - q.y)
        fibre = 1 - abs(noise.noise(V((cote * 6.5 + .5 * noise.noise(q * 5), q.z * .9, 3)))) * 2  # longs plis du manteau
        front = 1 - abs(noise.noise(V((q.x * 3, q.y * 3, q.z * 13 + 1.5 * noise.noise(q * 4))))) * 2  # plis du front
        rides = (fibre * haut + front * (1 - haut) * .8) ** 3
        grain = noise.noise(q * 17)
        verrue = max(0, noise.noise(q * 21 + V((7, 0, 0))) - .40) * doux(.10, .34, abs(q.x))  # rares, sur les côtés
        v.append(tuple(q + n * (.017 * rides + .0045 * grain + .050 * verrue)))
        k = min(1, max(0, .42 * doux(.05, .5, noise.noise(q * 7)) + 1.5 * verrue + .30 * doux(.2, .9, rides)))
        c.append(tuple(a + (b - a) * k for a, b in zip((.009, .005, .020), (.125, .036, .240))))
    peau = matiere("Peau", (.03, .012, .06), .27, 0, True)
    corps = objet(sc, "Peau", v, f, peau, c)
    lueur = matiere("Lueur", (.80, .20, .95), .4, 2.2)
    from mathutils.bvhtree import BVHTree
    arbre = BVHTree.FromPolygons([V(q) for q in v], f)
    import random
    R = random.Random(6)
    for i in range(46):  # points de lumière semés sur les tempes et le manteau, comme les bêtes des grands fonds
        s, t = 1 if i % 2 else -1, R.random() ** .8
        q = V((s * (.17 + .26 * R.random() ** .6) * (1 - .45 * t ** 2), -2, .10 + .74 * t))
        lieu = arbre.ray_cast(q, V((0, 1, 0)))[0]
        if lieu:
            bpy.ops.mesh.primitive_uv_sphere_add(segments=12, ring_count=8, radius=.0032 + .0085 * R.random() ** 2.5, location=lieu)
            bpy.context.object.data.materials.append(lueur)
    def oeil(s, ouvert):
        """Globe luisant dans sa poche, entre deux paupières qui se rejoignent en amande penchée : le regard est mauvais."""
        centre, p = V((s * .338, -.262, -.138)), math.radians(s * 24)
        plan = lambda x, z: (x * math.cos(p) + z * math.sin(p), z * math.cos(p) - x * math.sin(p))
        nr, na = 110, 160
        V_, L_, F_ = [], [], {"Noir": [], "Iris": [], "Clair": [], "Paupiere": []}
        fil = lambda a, r: noise.noise(V((math.cos(a) * 7, math.sin(a) * 7, r * 1.4 + s)))
        for i in range(nr + 1):
            r = i / nr
            for j in range(na):
                a = j * math.tau / na
                d = V((math.cos(a) * r, -math.sqrt(max(0, 1 - r * r * .97)), math.sin(a) * r))
                x, z = plan(d.x, d.z)
                h = max(0, 1 - (x / .92) ** 2)
                bord = (.36 * h if z > 0 else .52 * h) - abs(z)  # > 0 : dans l'ouverture
                V_.append(tuple(centre + d * .118))
                L_.append(tuple(centre + d * (.130 + .012 * math.exp(-(bord / .07) ** 2) + .003 * math.sin(26 * z + 3 * x))))
        for i in range(nr):
            for j in range(na):
                r, a = (i + .5) / nr, (j + .5) * math.tau / na
                x, z = plan(r * math.cos(a), r * math.sin(a))
                h = max(0, 1 - (x / .92) ** 2)
                q = (i * na + j, i * na + (j + 1) % na, (i + 1) * na + (j + 1) % na, (i + 1) * na + j)
                if ouvert:
                    fente = abs(z + .06) < .085 * max(0, 1 - (x / .50) ** 2) ** .5
                    F_["Noir" if fente or r > .80 + .05 * fil(a, r) else "Clair" if r < .44 + .24 * fil(a, r) else "Iris"].append(q)
                if not ouvert or abs(z) > (.36 * h if z > 0 else .52 * h):
                    F_["Paupiere"].append(q)
        if not ouvert:  # fermée : un pli sombre là où les paupières se touchent
            L_ = [tuple(centre + (V(q) - centre) * (1 - .10 * math.exp(-((plan((q[0] - centre.x) / .13, (q[2] - centre.z) / .13)[1] + .10) / .05) ** 2))) for q in L_]
        objet(sc, "Paupiere", L_, F_["Paupiere"], matiere("Paupiere", (.034, .010, .066), .30))
        for n, q in (("Noir", ((.004, .001, .010), .1, 0)), ("Iris", ((.52, .03, .62), .2, .95)), ("Clair", ((.98, .30, .90), .2, 1.0))):
            if F_[n]:
                objet(sc, n, V_, F_[n], matiere(n, *q))
    for s in (-1, 1):
        oeil(s, nom == "ouverte")
    sc.render.filepath = f"{dossier}/tete_{nom}.png"
    bpy.ops.render.render(write_still=True)

def monter(dossier):
    from PIL import Image, ImageChops, ImageFilter
    LILAS, NUIT = (150, 84, 255), (10, 5, 22)
    uni = lambda rgb, m: Image.merge("RGBA", [Image.new("L", m.size, v) for v in rgb] + [m])
    def liser(im, l, force):  # bord violet : la bête se lit aussi sur une fumée noire
        a = im.getchannel("A")
        o = uni(LILAS, a.filter(ImageFilter.MaxFilter(2 * l + 1)).filter(ImageFilter.GaussianBlur(l * .8)).point(lambda v: round(v * force)))
        o.alpha_composite(im)
        return o
    vide = lambda a, bords, nom: [None for b in bords if a.crop(b).getextrema()[1] > 7 and (_ for _ in ()).throw(AssertionError(f"{nom} touche le bord"))]
    if os.path.exists(f"{dossier}/tentacule_{VUES - 1:02d}.png"):
        f, c = Image.new("RGBA", (2048, 2048), (*LILAS, 0)), 256
        fondu = Image.new("L", (c, c))  # le pied se perd dans l'encre au lieu d'être coupé net
        fondu.putdata([min(255, max(0, (c - 5 - y) * 11)) for y in range(c) for _ in range(c)])
        for k in range(VUES):
            im = liser(Image.open(f"{dossier}/tentacule_{k:02d}.png").convert("RGBA").resize((c, c), Image.LANCZOS), 1, .60)
            im.putalpha(ImageChops.multiply(im.getchannel("A"), fondu))
            vide(im.getchannel("A"), ((0, 0, c, 2), (0, c - 2, c, c), (0, 0, 2, c), (c - 2, 0, c, c)), f"tentacule {k}")
            f.paste(im, (k % 8 * c, k // 8 * c))
        f.save(f"{ICI}/images/Tentacule1.png")
        print("tentacule", f.size)
    # élargie de 30 % : plus étroite que les épaules du joueur, la bête avait l'air d'un casque posé sur sa tête
    fermee, ouverte = (Image.open(f"{dossier}/tete_{n}.png").convert("RGBA").resize((1332, 1024), Image.LANCZOS).crop((154, 0, 1178, 1024)) for n in ("fermee", "ouverte"))
    bas = Image.new("L", (1024, 1024))  # les bras se fondent vers le bas
    bas.putdata([round(255 * (1 - doux(630, 790, y)) * doux(6, 60, min(x, 1023 - x))) for y in range(1024) for x in range(1024)])
    t = liser(fermee, 3, .62)
    t.putalpha(ImageChops.multiply(t.getchannel("A"), bas))
    vide(t.getchannel("A"), ((0, 0, 1024, 3), (0, 1021, 1024, 1024), (0, 0, 3, 1024), (1021, 0, 1024, 1024)), "tete")
    t.save(f"{ICI}/images/KrakenTete1.png")
    # ce qui change entre les deux rendus = les yeux ; leur éclat déborde un peu
    m = ImageChops.difference(fermee.convert("RGB"), ouverte.convert("RGB")).convert("L").point(lambda v: 255 if v > 40 else 0)
    m = m.filter(ImageFilter.MedianFilter(5)).filter(ImageFilter.MaxFilter(7)).filter(ImageFilter.GaussianBlur(1.5))
    r_, g_, b_, _ = ouverte.split()
    vif = ImageChops.multiply(ImageChops.lighter(r_, b_).point(lambda v: max(0, v - 120) * 2), m)
    o = uni((206, 60, 255), vif.filter(ImageFilter.GaussianBlur(16)).point(lambda v: min(255, round(v * .95))))
    y = ouverte.copy()
    y.putalpha(m)
    o.alpha_composite(y)
    assert o.getchannel("A").getextrema()[1] > 250, "pas d'yeux"
    o.save(f"{ICI}/images/KrakenYeux1.png")
    print("tete", t.size)

if "--" in sys.argv:
    q = sys.argv[sys.argv.index("--") + 1:]
    tentacule(q[1], int(q[2]), int(q[3])) if q[0] == "tentacule" else tete(q[1], q[2])
else:
    monter(sys.argv[1])
