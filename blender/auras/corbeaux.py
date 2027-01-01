"""Corbeaux de l'aura « Lune aux corbeaux » : un corbeau en 3D, plume par plume, vu d'au-dessus, ailes qui battent.
Vu ainsi, il vole toujours vers le haut de l'image : la direction reste juste quel que soit l'angle de la caméra.
CorbeauVol1 (1024, 4x4) : deux battements en 16 images, pour les corbeaux qui s'envolent.
CorbeauRonde1 (1024, 2x2) : deux corbeaux loin du centre ; la particule tourne sur elle-même, donc ils font le tour de la lune.
Usage : blender -b --factory-startup -P corbeaux.py -- dossier   puis   python corbeaux.py dossier dossier_images"""
import math
import sys

COTE, VUES = 384, 16

def rendre(dossier):
    import bpy
    from mathutils import Matrix, Vector as V
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene

    def matiere(nom, c, rug, lueur=0):
        m = bpy.data.materials.new(nom)
        m.use_nodes = True
        b = m.node_tree.nodes["Principled BSDF"]
        b.inputs["Base Color"].default_value, b.inputs["Roughness"].default_value = (*c, 1), rug
        b.inputs["Emission Color"].default_value, b.inputs["Emission Strength"].default_value = (*c, 1), lueur
        return m
    PLUME, FONCE, BEC = matiere("Plume", (.030, .031, .042), .32), matiere("Fonce", (.012, .012, .018), .42), matiere("Bec", (.05, .05, .055), .22)

    def plume(base, angle, long, large, z, courbe=0.0, bout=.55):
        """Lame de plume : base, sens (0 = dehors, -90 = arrière), arête au milieu, plus large vers `bout`."""
        v, f, n = [], [], 9
        for k in range(n + 1):
            t = k / n
            w = large * (min(1, t / .16 + .35)) * (1 if t < bout else max(0, 1 - ((t - bout) / (1 - bout)) ** 2.2) ** .5)
            a = math.radians(angle + courbe * t)
            p = V((base[0] + math.cos(a) * long * t, base[1] + math.sin(a) * long * t, z))
            q = V((-math.sin(a), math.cos(a), 0)) * w
            v += [p - q, p + V((0, 0, .010)), p + q]
            if k:
                b = 3 * k
                f += [(b - 3, b, b + 1, b - 2), (b - 2, b + 1, b + 2, b - 1)]
        return v, f

    def objet(v, f, m, lisse=False):
        g = bpy.data.meshes.new("o")
        g.from_pydata([tuple(p) for p in v], [], f)
        g.materials.append(m)
        g.validate()
        if lisse:
            g.shade_smooth()
        o = bpy.data.objects.new("o", g)
        sc.collection.objects.link(o)

    def corps():
        prof = [(-.36, .012), (-.28, .045), (-.12, .082), (.06, .098), (.20, .082), (.29, .062), (.36, .066), (.43, .052), (.47, .030), (.52, .018), (.60, .002)]
        v, f, n = [], [], 16
        for y, r in prof:
            v += [(r * math.cos(k * math.tau / n), y, .9 * r * math.sin(k * math.tau / n)) for k in range(n)]
        for i in range(len(prof) - 1):
            f += [(i * n + k, i * n + (k + 1) % n, (i + 1) * n + (k + 1) % n, (i + 1) * n + k) for k in range(n)]
        objet(v, [q for q in f if max(q) < 9 * n], PLUME, True)
        objet(v, [q for q in f if max(q) >= 9 * n], BEC, True)
        for i, a in enumerate((-13, -8.5, -4.2, 0, 4.2, 8.5, 13)):  # queue en coin
            objet(*plume((.012 * (i - 3), -.24), -90 + a, .47 - .035 * abs(i - 3) ** 1.25, .036, -.03 + .004 * (3 - abs(i - 3)), 0, .75), PLUME if i % 2 else FONCE)

    def aile(s, leve, plie):
        """s : côté ; leve : angle du bras ; plie : 0 ouverte, 1 repliée (le poignet recule quand l'aile remonte)."""
        epaule, coude = V((.055, .19, .03)), None
        poignet = V((.055 + .36 - .07 * plie, .19 + .115 + .05 * plie, .03))
        bras, main = Matrix.Rotation(math.radians(leve), 4, "Y"), Matrix.Rotation(math.radians(leve * .75 - 16 * plie), 4, "Y")
        def pose(v, dehors):  # deux articulations : l'épaule, puis le poignet
            o = []
            for p in v:
                p = V(p)
                if dehors:
                    p = poignet + main.inverted() @ (p - poignet)
                p = epaule + bras.inverted() @ (p - epaule)
                o.append((p.x * s, p.y, p.z))
            return o
        for rang, (nb, l0, l1, w, z, m) in enumerate(((11, .34, .37, .034, 0, FONCE), (10, .20, .23, .030, .014, PLUME), (9, .11, .13, .026, .024, PLUME))):
            for i in range(nb):  # plumes du bras, trois rangs qui se recouvrent
                t = i / (nb - 1)
                b = epaule.lerp(poignet, t)
                v, f = plume((b.x, b.y - .01), -93 + 16 * t - 6 * plie, l0 + (l1 - l0) * t, w, z + .0012 * i, 4, .8)
                objet(pose(v, False), f, m)
        for i in range(10):  # rémiges de la main : des doigts écartés
            t = i / 9
            a = -76 + 80 * t ** .92 - 38 * plie * t
            l = .40 + .22 * math.sin(math.pi * min(1, .20 + t * .62)) - .05 * t
            b = poignet + V((.11 * t, .035 * t, 0))
            v, f = plume((b.x, b.y), a, l, .031 - .006 * t, .002 * (10 - i), 9 - 5 * t, .62)
            objet(pose(v, True), f, FONCE if i % 2 else PLUME)
        for i in range(7):
            t = i / 6
            b = poignet + V((.10 * t, .03 * t, 0))
            v, f = plume((b.x, b.y), -72 + 66 * t - 30 * plie * t, .22, .028, .022 + .001 * i, 6, .7)
            objet(pose(v, True), f, PLUME)
        v = [epaule + V((-.02, .03, .03)), epaule + V((0, -.05, .034)), poignet + V((0, -.03, .03)), poignet + V((.12, .012, .024)), poignet + V((.02, .035, .026))]
        objet(pose(v, False), [(0, 1, 2, 4), (4, 2, 3)], PLUME)

    cam = bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam"))
    sc.collection.objects.link(cam)
    cam.location, cam.data.type, cam.data.ortho_scale = (0, 0, 5), "ORTHO", 2.3
    sc.camera = cam
    for lieu, e, c, t in (((-2.2, 2.4, 1.6), 120, (1, .95, .84), 1.2), ((2.4, 1.2, 1.0), 60, (.75, .82, 1), 1.5), ((0, -2.6, 1.4), 26, (1, .94, .85), 2)):
        l = bpy.data.objects.new("L", bpy.data.lights.new("L", "AREA"))
        l.data.energy, l.data.size, l.data.color, l.location = e, t, c, lieu
        l.rotation_euler = (-V(lieu)).to_track_quat("-Z", "Y").to_euler()
        l["garde"] = 1
        sc.collection.objects.link(l)
    sc.render.engine, sc.cycles.samples, sc.cycles.use_denoising = "CYCLES", 12, True
    sc.render.resolution_x = sc.render.resolution_y = COTE
    sc.render.film_transparent, sc.view_settings.view_transform = True, "Standard"
    sc.render.image_settings.file_format, sc.render.image_settings.color_mode = "PNG", "RGBA"
    for k in range(VUES):
        for o in [o for o in sc.collection.objects if o.type == "MESH"]:
            bpy.data.objects.remove(o)
        # 8 images par battement : l'aile descend vite et ouverte, remonte repliée ; second battement un peu moins ample
        t, ampl = (k % 8) / 8, 1 if k < 8 else .86
        q = t / .42 if t < .42 else 1 - (t - .42) / .58
        q = q * q * (3 - 2 * q)
        leve, plie = (52 - 84 * q) * ampl, 0 if t < .42 else .85 * math.sin(math.pi * (t - .42) / .58)
        corps()
        for s in (-1, 1):
            aile(s, leve, plie)
        sc.render.filepath = f"{dossier}/corbeau_{k:02d}.png"
        bpy.ops.render.render(write_still=True)

def monter(dossier, images):
    from PIL import Image, ImageChops, ImageFilter
    IVOIRE = (232, 222, 200)
    def liser(im, force, l):  # liseré de lune : le corbeau se lit aussi sur une fumée noire
        a = im.getchannel("A")
        dehors = a.filter(ImageFilter.MaxFilter(2 * l + 1)).filter(ImageFilter.GaussianBlur(l * .7)).point(lambda v: round(v * force))
        o = Image.merge("RGBA", [Image.new("L", im.size, c) for c in IVOIRE] + [dehors])
        o.alpha_composite(im)
        return o
    vues = [Image.open(f"{dossier}/corbeau_{k:02d}.png").convert("RGBA") for k in range(VUES)]
    vol = Image.new("RGBA", (1024, 1024), (*IVOIRE, 0))
    for k, im in enumerate(vues):
        vol.paste(liser(im.resize((248, 248), Image.LANCZOS), .55, 1), (k % 4 * 256 + 4, k // 4 * 256 + 4))
    ronde = Image.new("RGBA", (1024, 1024), (*IVOIRE, 0))
    for k in range(4):
        case = Image.new("RGBA", (512, 512), (*IVOIRE, 0))
        for angle, rayon, taille, decal in ((0, 164, 192, 0), (152, 182, 134, 5)):
            b = liser(vues[(2 * k + decal) % 8].resize((taille, taille), Image.LANCZOS), .55, 1)
            # tourne dans le sens des aiguilles d'une montre : à midi il vole vers la droite, un peu penché vers la lune
            b = b.rotate(-(angle + 90 + 8), Image.BICUBIC, expand=True)
            x, y = 256 + rayon * math.sin(math.radians(angle)), 256 - rayon * math.cos(math.radians(angle))
            c = Image.new("RGBA", case.size, (*IVOIRE, 0))
            c.paste(b, (round(x - b.width / 2), round(y - b.height / 2)))
            case.alpha_composite(c)
        ronde.paste(case, (k % 2 * 512, k // 2 * 512))
    for im, n, nom in ((vol, 4, "CorbeauVol1"), (ronde, 2, "CorbeauRonde1")):
        c, a = 1024 // n, im.getchannel("A")
        for k in range(n * n):
            q = a.crop((k % n * c, k // n * c, k % n * c + c, k // n * c + c))
            assert max(q.crop(b).getextrema()[1] for b in ((0, 0, c, 2), (0, c - 2, c, c), (0, 0, 2, c), (c - 2, 0, c, c))) < 8, f"{nom} case {k} touche le bord"
        im.save(f"{images}/{nom}.png")
        print(nom, im.size)

if "--" in sys.argv:
    rendre(sys.argv[-1])
else:
    monter(*sys.argv[1:3])
