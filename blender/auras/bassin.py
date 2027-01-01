"""Cercle magique de l'aura « Dragon de jade » : un bassin de laque noire où deux carpes koï nagent l'une derrière l'autre.
BassinCoeur1 (1024, 2x2) : eau noire, ondes et carpes ; 4 images de nage. Se répète tous les 180 degrés : 45 degrés/s, une copie
        toutes les 4 s, 6 images/s (24 images en 4 s : les deux copies du relais nagent ensemble).
BassinBord1  (1024) : façon miroir de bronze, vagues en écailles, crêtes qui s'enroulent et perles de corail. Tous les 60 degrés : 15 degrés/s.
Usage : blender -b --factory-startup -P bassin.py -- dossier   puis   python bassin.py coeur dossier   et   python bassin.py bord"""
import math
import os
import sys

ICI, COTE = os.path.dirname(os.path.abspath(__file__)), 640
RK, LONG = .415, .60  # rayon de la ronde et longueur d'une carpe, en rayons du cercle

def rendre(dossier):
    import bpy
    import random
    from mathutils import Vector as V, noise
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    m = bpy.data.materials.new("Koi")
    m.use_nodes = True
    n, b = m.node_tree, m.node_tree.nodes["Principled BSDF"]
    a = n.nodes.new("ShaderNodeVertexColor")
    a.layer_name = "Col"
    n.links.new(a.outputs["Color"], b.inputs["Base Color"]), n.links.new(a.outputs["Alpha"], b.inputs["Alpha"])
    b.inputs["Roughness"].default_value = .28
    IVOIRE, CORAIL, OMBRE = V((.86, .80, .68)), V((.90, .085, .022)), V((.10, .02, .015))

    def place(s, x, z, k):
        """Point de la carpe : s de 0 (nez) à 1 (racine de la queue), x en travers ; posé sur la ronde, tête vers les aiguilles d'une montre."""
        x += .050 * max(0, s - .12) ** 1.35 * math.sin(2 * math.pi * (.80 * s - k / 4))
        t, r = (.5 - s) * LONG / RK, RK + x
        return (r * math.sin(t), r * math.cos(t), z)

    def objet(nom, v, f, c):
        me = bpy.data.meshes.new(nom)
        me.from_pydata(v, [], f)
        me.materials.append(m)
        me.shade_smooth()
        q = me.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
        for i, k in enumerate(c):
            q.data[i].color = k
        for tour in (0, math.pi):
            o = bpy.data.objects.new(nom, me)
            o.rotation_euler.z = tour
            sc.collection.objects.link(o)

    prof = ((0, .012), (.03, .036), (.09, .056), (.18, .072), (.30, .080), (.44, .076), (.60, .058), (.76, .036), (.90, .021), (1, .017))
    def large(s):
        for (s0, w0), (s1, w1) in zip(prof, prof[1:]):
            if s <= s1:
                t = (s - s0) / (s1 - s0)
                return w0 + (w1 - w0) * t * t * (3 - 2 * t) if s0 > .3 else w0 + (w1 - w0) * math.sin(t * math.pi / 2)
        return prof[-1][1]

    def tache(s, x):  # robe : ivoire à taches de corail irrégulières
        d = noise.noise(V((s * 7, x * 30, 3.7))) * .5 + noise.noise(V((s * 17, x * 60, 1.2))) * .22
        f = max(1 - abs(s - .07) / .065 - abs(x) * 9, 1.25 - abs(s - .33) / .11 + x * 3, 1.1 - abs(s - .60) / .10 - x * 4, 1 - abs(s - .88) / .07) + d
        return max(0, min(1, (f - .28) / .12))

    def carpe(k):
        NS, NT, v, f, c = 90, 28, [], [], []
        for i in range(NS + 1):
            s = i / NS
            w = large(s)
            for j in range(NT):
                t = 2 * math.pi * j / NT
                x, z = w * math.sin(t), .78 * w * math.cos(t)
                v.append(place(s, x, .10 + z, k))
                g = IVOIRE.lerp(CORAIL, tache(s, x))
                if s > .17:  # mailles d'écailles
                    e = abs(math.sin(s * 74 + (math.pi / 2 if j % 4 < 2 else 0)) * math.cos(j * math.pi / 2 + .4))
                    g = g * (1 - .26 * e)
                c.append((*(g.lerp(OMBRE, .5 * max(0, abs(x) / w - .72) / .28)), 1))
                if i and j is not None:
                    a, q = (i - 1) * NT + j, (i - 1) * NT + (j + 1) % NT
                    f.append((a, q, q + NT, a + NT))
        objet("corps", v, f, c)
        for s in (-1, 1):
            v, f, c = [], [], []
            for i in range(7):  # oeil
                for j in range(10):
                    a, t = math.pi * i / 6, 2 * math.pi * j / 10
                    v.append(place(.085 + .011 * math.sin(a) * math.cos(t) * 1.4, s * .047 + .009 * math.sin(a) * math.sin(t), .133 + .010 * math.cos(a), k))
                    c.append((.004, .004, .006, 1))
                    if i:
                        p, q = (i - 1) * 10 + j, (i - 1) * 10 + (j + 1) % 10
                        f.append((p, q, q + 10, p + 10))
            objet("oeil", v, f, c)

        def voile(s0, x0, sens, ouvre, l, z, fourche=0.0, bat=0.0, force=.95):
            """Nageoire en éventail : part de (s0, x0), axe `sens` (0 = vers l'arrière, 90 = dehors à droite), plis fins."""
            R, A, v, f, c = 12, 44, [], [], []
            for i in range(R + 1):
                for j in range(A + 1):
                    u, r = j / A * 2 - 1, i / R
                    ll = l * (1 - fourche * (1 - abs(u)) ** 1.4) * (1 - .22 * abs(u) ** 5) * (1 + .03 * math.sin(j * 1.9))
                    a = math.radians(sens + bat + ouvre * u * (.55 + .45 * r) + 8 * math.sin(r * 3 + u * 2 + k * math.pi / 2) * r)
                    v.append(place(s0 + r * ll * math.cos(a) / LONG, x0 + r * ll * math.sin(a), z + .006 * math.sin(j * 1.45) * r - .03 * r, k))
                    pli = .5 + .5 * math.cos(j * 1.45)
                    g = CORAIL.lerp(IVOIRE, min(1, .15 + .75 * r)) * (.72 + .34 * pli)
                    c.append((*g, force * (1 - .62 * r ** 1.5) * (.55 + .45 * pli)))
                    if i and j:
                        q = i * (A + 1) + j
                        f.append((q - A - 2, q - A - 1, q, q - 1))
            objet("voile", v, f, c)
        for s in (-1, 1):
            voile(.20, s * .062, s * 58, 30, .135, .085, bat=s * 9 * math.sin(k * math.pi / 2))
            voile(.50, s * .058, s * 40, 24, .080, .075)
            voile(.97, s * .004, s * 17, 17, .250, .100, .12)
        voile(.97, 0, 0, 13, .150, .096)
        voile(.33, 0, 0, 5, .170, .190, force=.8)  # dorsale

    cam = bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam"))
    sc.collection.objects.link(cam)
    cam.location, cam.data.type, cam.data.ortho_scale, sc.camera = (0, 0, 5), "ORTHO", 2, cam
    for lieu, e, t in (((-2.2, 2.4, 2.6), 95, 1.6), ((2.4, -1.4, 2.0), 45, 1.6), ((0, 0, 4), 34, 2.5)):
        l = bpy.data.objects.new("L", bpy.data.lights.new("L", "AREA"))
        l.data.energy, l.data.size, l.location = e, t, lieu
        l.rotation_euler = (-V(lieu)).to_track_quat("-Z", "Y").to_euler()
        sc.collection.objects.link(l)
    sc.render.engine, sc.cycles.samples, sc.cycles.use_denoising, sc.cycles.transparent_max_bounces = "CYCLES", 16, True, 16
    sc.render.resolution_x = sc.render.resolution_y = COTE
    sc.render.film_transparent, sc.view_settings.view_transform = True, "Standard"
    sc.render.image_settings.file_format, sc.render.image_settings.color_mode = "PNG", "RGBA"
    for k in range(4):
        for o in [o for o in sc.collection.objects if o.type == "MESH"]:
            bpy.data.objects.remove(o)
        carpe(k)
        sc.render.filepath = f"{dossier}/carpes_{k}.png"
        bpy.ops.render.render(write_still=True)

LAQUE, JADE, CLAIR, PERLE = (4, 12, 13), (58, 196, 148), (190, 255, 226), (255, 96, 58)

def coeur(dossier):
    from PIL import Image, ImageChops, ImageDraw, ImageFilter
    E, N = 4, 512
    T, C = N * E, N * E / 2
    fond, onde = Image.new("L", (T, T)), Image.new("L", (T, T))
    d, w = ImageDraw.Draw(fond), ImageDraw.Draw(onde)
    b = lambda r: (C - r * C, C - r * C, C + r * C, C + r * C)
    d.ellipse(b(.655), fill=236)
    for r, v, l in ((.648, 230, 7), (.622, 120, 3), (.545, 66, 3), (.500, 40, 3), (.330, 52, 3), (.285, 84, 3), (.262, 40, 2), (.185, 96, 3), (.120, 60, 2)):
        w.ellipse(b(r), outline=v, width=l)
    fond, onde = (x.resize((N, N), Image.LANCZOS) for x in (fond.filter(ImageFilter.GaussianBlur(5)), onde))
    uni = lambda c, m: Image.merge("RGBA", [Image.new("L", (N, N), v) for v in c] + [m])
    feuille = Image.new("RGBA", (2 * N, 2 * N), (*LAQUE, 0))
    for k in range(4):
        im = uni(LAQUE, fond)
        im.alpha_composite(uni(JADE, onde.filter(ImageFilter.GaussianBlur(4)).point(lambda v: round(v * .7))))
        im.alpha_composite(uni(JADE, onde))
        p = Image.open(f"{dossier}/carpes_{k}.png").convert("RGBA").resize((N, N), Image.LANCZOS)
        p.paste(p.crop((0, 0, N, N // 2)).rotate(180), (0, N // 2))  # la seconde est la copie exacte de la première, lumière comprise
        a = p.getchannel("A")
        im.alpha_composite(uni((0, 3, 4), ImageChops.offset(a.filter(ImageFilter.GaussianBlur(5)), 0, 0).point(lambda v: round(v * .9))))  # l'eau est sombre autour d'elles
        im.alpha_composite(uni(JADE, a.filter(ImageFilter.MaxFilter(3)).filter(ImageFilter.GaussianBlur(2)).point(lambda v: round(v * .35))))
        im.alpha_composite(p)
        x = im.getchannel("A")
        assert max(x.crop(q).getextrema()[1] for q in ((0, 0, N, 2), (0, N - 2, N, N), (0, 0, 2, N), (N - 2, 0, N, N))) < 6, "touche le bord"
        ecart = ImageChops.difference(*(q.convert("L").filter(ImageFilter.GaussianBlur(3)) for q in (im, im.rotate(180)))).getextrema()[1]
        assert ecart < 34, f"les deux carpes ne sont pas pareilles ({ecart})"
        feuille.paste(im, (k % 2 * N, k // 2 * N))
    feuille.save(f"{ICI}/images/BassinCoeur1.png")
    print("coeur", feuille.size)

def bord():
    from PIL import Image, ImageChops, ImageFilter
    src = open(f"{ICI}/cercle_alchimie.py", encoding="utf-8").read()  # mêmes outils de gravure
    o = {}
    exec(src[:src.index("def croissant(")], o)
    P, repere, fuseau, rond, cercle, ligne, dp, C, R, N = (o[k] for k in "P repere fuseau rond cercle ligne dp C R N".split())
    corail = Image.new("L", o["trait"].size)
    dc = o["ImageDraw"].Draw(corail)
    b = lambda r: (C - r * R, C - r * R, C + r * R, C + r * R)
    dp.ellipse(b(.845), fill=232), dp.ellipse(b(.690), fill=0)
    cercle(.694, 5), cercle(.708, 1.8, 190), cercle(.826, 1.8, 190), cercle(.840, 4.5)
    n = 48
    for rang, r0 in enumerate((.716, .748, .780)):  # vagues en écailles, trois rangs
        for k in range(n):
            a = (k + rang % 2 / 2) * 360 / n
            for q, v in ((.042, 235), (.029, 180), (.016, 150)):
                pts = [(r0 + q * math.sin(math.pi * t / 14) * .95, a + math.degrees(q * math.cos(math.pi * t / 14) / r0) * 1.12) for t in range(15)]
                ligne([P(min(r, .824), e) for r, e in pts], 2.2 if q > .04 else 1.5, v)
    def crete(a, e):
        """Crête de vague qui s'enroule dans le sens de la ronde, avec ses griffes d'écume."""
        L = repere(.838, a, e)
        volute = lambda t, k=1.0: L(.050 + (.050 * k * (1 - .80 * t)) * math.cos(math.radians(200 - 420 * t)), .062 + (.050 * k * (1 - .80 * t)) * math.sin(math.radians(200 - 420 * t)))
        dos = [L(-.115 + .115 * t / 12, .078 * (t / 12) ** 1.9) for t in range(13)]
        dp.polygon([L(-.125, -.004)] + dos + [volute(t / 20) for t in range(9)] + [L(.108, .050), L(.070, .020), L(.085, -.004)], fill=228)
        fuseau(dos[2:] + [volute(t / 40) for t in range(41)], 6.5)
        fuseau([L(-.085 + .10 * t / 12, .058 * (t / 12) ** 1.8) for t in range(13)], 2.6, 200)
        fuseau([L(-.050 + .075 * t / 12, .036 * (t / 12) ** 1.6) for t in range(13)], 2.2, 180)
        for g, l in ((62, .030), (38, .034), (14, .030), (-10, .024)):  # griffes d'écume
            x, y = .050 + .050 * math.cos(math.radians(g)), .062 + .050 * math.sin(math.radians(g))
            fuseau([L(x + l * t / 6 * math.cos(math.radians(g - 26 - 7 * t)), y + l * t / 6 * math.sin(math.radians(g - 26 - 7 * t))) for t in range(7)], 4)
        for x, y, q in ((.118, .104, .0046), (.134, .078, .0034), (.100, .124, .0030)):
            rond(L(x, y), q * e)
    for i in range(6):
        a = i * 60
        crete(a + 17, .86), crete(a + 34, 1.0), crete(a + 50.5, .80)
        L = repere(.838, a)  # perle de corail dans deux nuages
        rond(L(0, 0), .052, vide=True)
        rond(L(0, 0), .052, 4), rond(L(0, 0), .041, 1.6, 190)
        q, (x, y) = .029 * R, L(0, 0)
        dc.ellipse((x - q, y - q, x + q, y + q), fill=255)
        for s in (-1, 1):
            fuseau([L(s * (.060 + .030 * math.sin(t / 16 * 4.4)) , -.030 + .060 * t / 16 + .012 * math.cos(t / 16 * 4.4)) for t in range(17)], 3.4)
        d = [L(0, .062), L(.010, .084), L(0, .112), L(-.010, .084)]
        o["d"].polygon(d, fill=245)
    c, p, k = (x.resize((N, N), Image.LANCZOS) for x in (o["trait"], o["plaque"], corail))
    c = ImageChops.subtract(c, k)
    cerne = c.filter(ImageFilter.MaxFilter(5)).filter(ImageFilter.GaussianBlur(1.6))
    uni = lambda rgb, m: Image.merge("RGBA", [Image.new("L", (N, N), v) for v in rgb] + [m])
    fois = lambda m, f: m.point(lambda v: min(255, round(v * f)))
    im = Image.new("RGBA", (N, N), (*LAQUE, 0))
    for rgb, m in ((LAQUE, fois(p.filter(ImageFilter.GaussianBlur(2)), .97)), (LAQUE, fois(cerne, .85)), (JADE, fois(c.filter(ImageFilter.GaussianBlur(8)), .55)), (JADE, c), (CLAIR, c.point(lambda v: max(0, v - 205) * 5).filter(ImageFilter.GaussianBlur(.6))),
                   (PERLE, fois(k.filter(ImageFilter.GaussianBlur(9)), .7)), (PERLE, k), ((255, 206, 170), ImageChops.offset(k.filter(ImageFilter.MinFilter(9)).filter(ImageFilter.GaussianBlur(3)), -2, -2))):
        im.alpha_composite(uni(rgb, m))
    z = im.getchannel("A")
    assert max(z.crop(q).getextrema()[1] for q in ((0, 0, N, 2), (0, N - 2, N, N), (0, 0, 2, N), (N - 2, 0, N, N))) < 6, "touche le bord"
    flou = ImageFilter.GaussianBlur(5)
    g = im.convert("L")
    ecart = ImageChops.difference(g.filter(flou), g.rotate(60, Image.BICUBIC).filter(flou)).crop((60, 60, N - 60, N - 60)).getextrema()[1]
    assert ecart < 34, f"ne se répète pas tous les 60 degrés ({ecart})"
    im.save(f"{ICI}/images/BassinBord1.png")
    print("bord", im.size)

if "--" in sys.argv:
    rendre(sys.argv[-1])
elif sys.argv[1] == "coeur":
    coeur(sys.argv[2])
else:
    bord()
