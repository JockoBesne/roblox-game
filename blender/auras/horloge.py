"""Images 3D de l'aura « Maître du temps » : bronze vieilli, émail sombre, chiffres turquoise.
HorlogeCadran1 (1024) : grand cadran brisé, mécanisme à nu ; HorlogeAiguille1/2 (512) : aiguilles, l'axe au centre de l'image ;
HorlogeEclats1 (1024, 4x4, au hasard) : rouages, éclats de cadran et chiffres.
Usage : blender -b --factory-startup -P horloge.py -- dossier cadran|aiguilles|eclats   puis   python horloge.py dossier images"""
import math
import os
import sys

BRONZE, OR, EMAIL, BLEU = (.30, .165, .070), (.62, .40, .16), (.010, .020, .024), (.05, .85, .78)

def objets(dossier, quoi):
    import bpy
    import bmesh
    import numpy as np
    from mathutils import Matrix, Vector as V, noise
    sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
    from rendu import image, scene
    lampes = (((-3, -4, 4), 330, (1, .90, .76), 1.0), ((3.5, -1.5, 1.5), 120, (.35, .95, .90), 1.4), ((-3.5, 1, -2.5), 200, (.20, .90, .85), 1.2), ((0, -5, -3), 36, (1, .8, .6), 2))
    if quoi == "eclats":  # petits objets : le métal renvoie toute la lampe
        lampes = tuple((l, e * .42, c, t) for l, e, c, t in lampes)
    sc = scene(1024 if quoi == "cadran" else 512, 2.0, lampes, 32)

    def matiere(nom, col, metal, rug, lueur=0.0, usure=0.0):
        m = bpy.data.materials.new(nom)
        m.use_nodes = True
        n, b = m.node_tree, m.node_tree.nodes["Principled BSDF"]
        b.inputs["Base Color"].default_value = (*col, 1)
        b.inputs["Metallic"].default_value, b.inputs["Roughness"].default_value = metal, rug
        b.inputs["Emission Color"].default_value, b.inputs["Emission Strength"].default_value = (*col, 1), lueur
        if usure:  # taches de vert-de-gris et de crasse
            t, r = n.nodes.new("ShaderNodeTexNoise"), n.nodes.new("ShaderNodeValToRGB")
            t.inputs["Scale"].default_value, t.inputs["Detail"].default_value = 7, 8
            r.color_ramp.elements[0].position, r.color_ramp.elements[0].color = .36, (.03, .10, .085, 1)
            r.color_ramp.elements[1].position, r.color_ramp.elements[1].color = .36 + usure, (*col, 1)
            n.links.new(t.outputs["Fac"], r.inputs["Fac"]), n.links.new(r.outputs["Color"], b.inputs["Base Color"])
        return m
    M = {"bronze": matiere("b", BRONZE, 1, .38, 0, .20), "or": matiere("o", OR, 1, .26), "email": matiere("e", EMAIL, .1, .22), "bleu": matiere("t", BLEU, 0, .4, 2.6), "sombre": matiere("s", (.05, .032, .02), 1, .5)}
    fond = bpy.data.worlds.new("W")
    sc.world = fond
    fond.use_nodes = True
    fond.node_tree.nodes["Background"].inputs[0].default_value = (.10, .13, .14, 1)

    def maille(bm, mat, biseau=.006, seg=2):
        me = bpy.data.meshes.new("m")
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        bm.to_mesh(me), bm.free()
        o = bpy.data.objects.new("m", me)
        sc.collection.objects.link(o)
        me.materials.append(M[mat])
        if biseau:
            z = o.modifiers.new("b", "BEVEL")
            z.width, z.segments, z.limit_method, z.angle_limit = biseau, seg, "ANGLE", .6
        return o

    def plaque(contour, y, ep, mat, trous=(), biseau=.006):
        """Contour (x, z) épaissi vers la caméra ; `trous` : contours évidés."""
        cu = bpy.data.curves.new("c", "CURVE")
        cu.dimensions, cu.fill_mode, cu.extrude, cu.bevel_depth, cu.bevel_resolution = "2D", "BOTH", ep / 2, biseau, 2
        for c in (contour, *trous):
            s = cu.splines.new("POLY")
            s.points.add(len(c) - 1)
            for q, p in zip(s.points, c):
                q.co = (*p, 0, 1)
            s.use_cyclic_u = True
        o = bpy.data.objects.new("p", cu)
        o.matrix_world = Matrix.Translation((0, y, 0)) @ Matrix.Rotation(math.pi / 2, 4, "X")
        cu.materials.append(M[mat])
        sc.collection.objects.link(o)
        return o

    def piece(contour, y, ep, mat, biseau=.009):
        """Morceau cassé : maillage, dont le biseau s'arrête tout seul dans les creux (celui des courbes fait des fils)."""
        bm = bmesh.new()
        f = bm.faces.new([bm.verts.new((x, y + ep / 2, z)) for x, z in contour])
        g = bmesh.ops.extrude_face_region(bm, geom=[f])
        bmesh.ops.translate(bm, vec=(0, -ep, 0), verts=[v for v in g["geom"] if isinstance(v, bmesh.types.BMVert)])
        return maille(bm, mat, biseau)

    rond = lambda r, n=96, c=(0, 0): [(c[0] + r * math.sin(2 * math.pi * k / n), c[1] + r * math.cos(2 * math.pi * k / n)) for k in range(n)]
    def dents(c, r, n, h, a0=0.0):
        p = []
        for k in range(n):
            for f, q in ((-.5, r - h), (-.24, r - h), (-.14, r), (.14, r), (.24, r - h)):
                a = a0 + 2 * math.pi * (k + f) / n
                p.append((c[0] + q * math.sin(a), c[1] + q * math.cos(a)))
        return p
    def rouage(c, r, n, y, mat, rayons=5, a0=0.0, ep=.035):
        """Roue dentée ajourée, moyeu et rubis turquoise."""
        r0, r1, trous = r * .26, r * .74, []
        for k in range(rayons):
            a, l = a0 + 2 * math.pi * k / rayons, 2 * math.pi / rayons
            f = lambda q, t: (c[0] + q * math.sin(a + t * l), c[1] + q * math.cos(a + t * l))
            trous.append([f(r1, .13 + .74 * j / 12) for j in range(13)] + [f(r0, .26 + .48 * j / 6) for j in range(6, -1, -1)])
        plaque(dents(c, r, n, r * .11, a0), y, ep, mat, trous)
        plaque(rond(r * .17, 32, c), y - ep * .7, ep, "or")
        plaque(rond(r * .075, 24, c), y - ep * 1.3, ep, "bleu")

    def texte(t, x, z, taille, tour, y, mat="bleu", ep=.012):
        cu = bpy.data.curves.new("t", "FONT")
        cu.font = bpy.data.fonts.load("C:/Windows/Fonts/timesbd.ttf", check_existing=True)
        cu.body, cu.size, cu.extrude, cu.align_x, cu.align_y, cu.bevel_depth = t, taille, ep, "CENTER", "CENTER", .003
        o = bpy.data.objects.new("t", cu)
        o.matrix_world = Matrix.Translation((x, y, z)) @ Matrix.Rotation(tour, 4, "Y") @ Matrix.Rotation(math.pi / 2, 4, "X")
        cu.materials.append(M[mat])
        sc.collection.objects.link(o)

    ROMAINS = ("XII", "I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX", "X", "XI")
    def secteur(r0, r1, a0, a1, bruit=0.0, g=0, n=110):
        """Part d'anneau, bouts cassés ; angles en degrés depuis le haut."""
        P = lambda r, a: (r * math.sin(math.radians(a)), r * math.cos(math.radians(a)))
        cas = lambda a, s: [P(r0 + (r1 - r0) * t, a + s * bruit * (noise.noise((t * 3.1 + g * 5, a, 0)) * 1.6 + (.35 if round(t * 6) % 2 else -.35))) for t in (.0, .16, .33, .5, .66, .84, 1)]
        ext = [P(r1, a) for a in (a0 + (a1 - a0) * k / n for k in range(1, n)) if a0 + 2.2 * bruit < a < a1 - 2.2 * bruit]
        inn = [P(r0, a) for a in (a0 + (a1 - a0) * k / n for k in range(1, n)) if a0 + 2.2 * bruit < a < a1 - 2.2 * bruit]
        return cas(a0, 1) + ext + cas(a1, 1)[::-1] + inn[::-1]  # bruit plus petit que l'angle du premier point, sinon le contour se croise

    if quoi == "cadran":
        # anneau extérieur brisé : il manque un grand morceau en haut à droite, trois éclats s'en écartent
        for a0, a1, dx, dz, tour in ((74, 377, 0, 0, 0), (22, 41, .035, .035, 3), (47, 60, .075, .045, -7), (64, 71, .05, .01, 9)):
            for r0, r1, y, ep, mat in ((.845, .905, -.05, .10, "bronze"), (.62, .85, .0, .04, "email"), (.595, .635, -.03, .08, "bronze"), (.900, .925, -.03, .05, "or")):
                o = piece(secteur(r0, r1, a0, a1, 1.7 if a1 - a0 > 9 else .8, 0), y, ep, mat)
                o.matrix_world = Matrix.Translation((dx, 0, dz)) @ Matrix.Rotation(math.radians(tour), 4, "Y") @ o.matrix_world
        for k in range(60):
            a = k * 6
            if not 76 <= a <= 376 - 0 and not a <= 16:
                continue
            g = k % 5 == 0
            r0, r1, l = (.785, .838, .007) if g else (.812, .838, .0032)
            s, c = math.sin(math.radians(a)), math.cos(math.radians(a))
            plaque([(r * s + e * c, r * c - e * s) for r, e in ((r0, -l), (r1, -l), (r1, l), (r0, l))], -.032, .012, "or", biseau=0)
        for k, t in enumerate(ROMAINS):
            a = math.radians(k * 30)
            if k in (1, 2):
                continue
            texte(t, .715 * math.sin(a), .715 * math.cos(a), .150, a, -.045)
        texte("I", .715 * math.sin(math.radians(35)) + .035, .715 * math.cos(math.radians(35)) + .035, .15, math.radians(34), -.05)
        for k in range(12):  # rivets
            a = math.radians(k * 30 + 15)
            if 15 < k * 30 + 15 < 74:
                continue
            bm = bmesh.new()
            bmesh.ops.create_uvsphere(bm, u_segments=16, v_segments=8, radius=.017, matrix=Matrix.Translation((.875 * math.sin(a), -.105, .875 * math.cos(a))))
            for f in bm.faces:
                f.smooth = True
            maille(bm, "or", 0)
        # mécanisme à nu : quatre roues, un pont en croissant ; l'arrière est vide, la fumée passe au travers
        rouage((.0, .0), .30, 30, .02, "bronze", 6, .1)
        rouage((-.315, .215), .185, 20, .07, "or", 5, .3)
        rouage((.250, -.310), .205, 22, .07, "bronze", 5, .0)
        rouage((-.215, -.335), .150, 16, .10, "sombre", 4, .5)
        rouage((.345, .200), .175, 18, .10, "sombre", 5, .2)
        piece(secteur(.40, .455, 150, 262, 0), .12, .03, "sombre")
        piece(secteur(.555, .600, 82, 370, 1.5, 7), .09, .05, "sombre")
        image(sc, f"{dossier}/cadran.png")
    elif quoi == "aiguilles":
        def aiguille(long_, large, ajour):
            """Aiguille ouvragée : talon, fuseau ajouré, pointe ; l'axe est à l'origine."""
            g = [(large * w, long_ * z) for w, z in ((.34, -.26), (.62, -.20), (.34, -.14), (.26, -.05), (.30, .06), (.44, .20), (1.0, .40), (.72, .52), (.30, .60), (.42, .66), (.24, .72), (.10, .98), (.0, 1.0))]
            t = [(large * w, long_ * z) for w, z in ((.0, .22), (.26, .27), (.66, .40), (.42, .50), (.0, .56))]
            miroir = lambda p: p + [(-x, z) for x, z in p[::-1] if x > 0]
            plaque(miroir(g), 0, .03, "or", [miroir(t)] if ajour else [], .008)
            plaque([(x * .55, z) for x, z in miroir([(large * w, long_ * z) for w, z in ((.0, .28), (.50, .40), (.0, .52))])], -.004, .02, "bleu", biseau=.004)
            plaque(rond(large * .72, 48), -.02, .06, "bronze")
            plaque(rond(large * .38, 32), -.05, .05, "bleu")
        for nom, l, w in (("aiguille1", .92, .105), ("aiguille2", .62, .135)):
            for o in [o for o in sc.collection.objects if o.type in ("CURVE", "MESH")]:
                bpy.data.objects.remove(o)
            aiguille(l, w, True)
            image(sc, f"{dossier}/{nom}.png")
    else:
        sc.render.resolution_x = sc.render.resolution_y = 256
        R = np.random.default_rng(8)
        for k in range(16):
            for o in [o for o in sc.collection.objects if o.type in ("CURVE", "FONT", "MESH")]:
                bpy.data.objects.remove(o)
            tour = Matrix.Rotation(R.uniform(-.45, .45), 4, "X") @ Matrix.Rotation(R.uniform(-.45, .45), 4, "Z") @ Matrix.Rotation(R.uniform(-.5, .5), 4, "Y")
            if k < 7:
                rouage((0, 0), .80, (14, 18, 12, 22, 16, 20, 14)[k], 0, ("bronze", "bronze", "sombre")[k % 3], (5, 6, 4)[k % 3], R.uniform(0, 1), .12)
            elif k < 12:  # éclat de cadran avec son chiffre
                n = 9
                c = [((.78 if j % 2 else .60) * R.uniform(.75, 1.1) * math.sin(2 * math.pi * j / n), .80 * R.uniform(.72, 1.1) * math.cos(2 * math.pi * j / n)) for j in range(n)]
                plaque(c, .03, .09, "email", biseau=.012), plaque([(x * 1.05, z * 1.05) for x, z in c], .09, .05, "bronze", biseau=.012)
                texte(ROMAINS[(k * 5) % 12], 0, 0, .62, 0, -.05, ep=.02)
            else:
                texte(("VII", "IX", "XII", "IV")[k - 12], 0, 0, .95, 0, 0, ep=.05)
            bpy.context.view_layer.update()
            for o in sc.collection.objects:
                if o.type in ("CURVE", "FONT"):
                    o.matrix_world = tour @ o.matrix_world
            image(sc, f"{dossier}/eclat_{k:02d}.png")

def monter(dossier, images):
    from PIL import Image, ImageFilter
    def fini(im, c, halo, rgb=(40, 224, 206), marge=.94):
        """Lueur turquoise autour des parties claires, liseré sombre, contrôle des bords."""
        q = round(c * marge)
        f = Image.new("RGBA", (c, c))
        f.paste(im.convert("RGBA").resize((q, q), Image.LANCZOS), ((c - q) // 2,) * 2)
        r, g, b, a = f.split()
        vif = Image.composite(g, Image.new("L", (c, c)), a).point(lambda v: max(0, v - 150) * 2)
        vif = Image.composite(vif, Image.new("L", (c, c)), r.point(lambda v: 255 if v < 170 else 0))
        o = Image.new("RGBA", (c, c), (*rgb, 0))
        for m, rayon, force in ((a, c / 60, .34), (vif, c / 50, halo)):
            l = m.filter(ImageFilter.GaussianBlur(rayon)).point(lambda v: min(255, round(v * force)))
            o.alpha_composite(Image.merge("RGBA", [Image.new("L", (c, c), v) for v in rgb] + [l]))
        o.alpha_composite(f)
        z = o.getchannel("A")
        assert max(z.crop(b).getextrema()[1] for b in ((0, 0, c, 1), (0, c - 1, c, c), (0, 0, 1, c), (c - 1, 0, c, c))) < 8, "touche le bord"
        return o
    lire = lambda n: Image.open(f"{dossier}/{n}.png")
    fini(lire("cadran"), 1024, .8).save(f"{images}/HorlogeCadran1.png")
    fini(lire("aiguille1"), 512, .6).save(f"{images}/HorlogeAiguille1.png")
    fini(lire("aiguille2"), 512, .6).save(f"{images}/HorlogeAiguille2.png")
    f = Image.new("RGBA", (1024, 1024))
    for k in range(16):
        f.paste(fini(lire(f"eclat_{k:02d}"), 256, .8, marge=.88), (k % 4 * 256, k // 4 * 256))
    f.save(f"{images}/HorlogeEclats1.png")
    print("horloge : 4 images")

if __name__ == "__main__":
    if "--" in sys.argv:
        objets(*sys.argv[sys.argv.index("--") + 1:])
    else:
        monter(*sys.argv[1:])
