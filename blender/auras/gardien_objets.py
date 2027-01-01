"""Armes et armures brisées de l'aura légendaire « Le Gardien recollé » : acier sombre, tranchants clairs, cassures qui brûlent en rose.
Usage (dans blender/auras) :
  blender -b --factory-startup -P gardien_objets.py -- ArmesBrisees1 | LameRessoudee1 | EclatsVitre1     (un rendu par planche)
  python gardien_objets.py            halo rose des trois planches, vitre fêlée et fissure du sol
ArmesBrisees1 : 16 morceaux (4x4, tirés au hasard). LameRessoudee1 : une épée en morceaux se ressoude puis s'efface (4x4).
EclatsVitre1 : quatre grands éclats (2x2). VitreFelee1 : l'air fêlé par les coups. FissureRose1 : le sol fendu."""
import math
import os
import random
import sys

ICI = os.path.dirname(os.path.abspath(__file__))

# ---------------------------------------------------------------- formes (contour dans ±1, côtés cassés, épaisseur)
def formes():
    lame = lambda c, k, e=.10, m="acier": (c, set(k), e, m)
    poignee = [lame([(-.62, .06), (-.72, -.12), (.72, -.12), (.62, .06)], (), .13), lame([(-.08, -.10), (-.08, -.74), (.08, -.74), (.08, -.10)], (), .09, "cuir"), lame([(-.15, -.80), (0, -.98), (.15, -.80), (0, -.66)], (), .12)]
    return [
        [lame([(0, 1), (.27, .5), (.27, -.72), (.09, -.46), (-.07, -.9), (-.27, -.56), (-.27, .5)], (2, 3, 4))],  # pointe d'épée
        [lame([(-.22, .0), (.22, .0), (.22, .72), (.07, .48), (-.05, .98), (-.22, .60)], (2, 3, 4))] + poignee,  # poignée, lame rompue
        [lame([(-.22, .34), (.12, .28), (.62, .88), (.92, .30), (.84, -.30), (.52, -.12), (.40, -.62), (.12, -.22), (-.22, -.30)], (4, 5, 6)), lame([(-.18, .72), (.02, .80), (.02, -.80), (-.06, -.62), (-.18, -.95)], (2, 3), .09, "cuir")],  # hache
        [lame([(0, 1), (.32, .22), (.12, .02), (.12, -.68), (.02, -.46), (-.12, -.92), (-.12, .02), (-.32, .22)], (3, 4))],  # lance
        [lame([(-.72, .66), (.10, .88), (-.04, .42), (.34, .20), (.06, -.18), (.28, -.52), (-.08, -.96), (-.62, -.22)], (1, 2, 3, 4, 5), .13), lame([(-.50, .20), (-.30, .34), (-.14, .14), (-.34, -.04)], (), .20, "clair")],  # écu
        [lame([(-.62, .05), (-.52, .66), (-.05, .96), (.14, .62), (-.02, .34), (.22, .0), (.02, -.34), (.14, -.84), (-.30, -.62), (-.60, -.34)], (3, 4, 5, 6), .20), lame([(-.50, .16), (-.08, .06), (-.10, -.06), (-.48, .02)], (), .24, "vide")],  # heaume
        "chaine", "maillon",
        [lame([(-.1, 1), (.42, .10), (.10, -.95), (-.34, -.10)], (1, 2), .06, "verre")],
        [lame([(-.8, .52), (.72, .72), (.20, -.10), (-.22, -.80)], (1, 2), .06, "verre")],
        [lame([(.1, .98), (.30, -.20), (-.02, -.98), (-.20, .14)], (0, 1), .05, "verre")],
        [lame([(-.66, .30), (.10, .90), (.70, -.20), (-.12, -.70)], (2, 3), .06, "verre")],
        [lame([(-.86, .10), (-.40, .70), (.36, .72), (.88, .16), (.52, .10), (.40, -.36), (.06, -.10), (-.22, -.52), (-.44, .0)], (3, 4, 5, 6, 7), .22)],  # épaulière
        [lame([(.30, .95), (.52, .30), (.20, -.40), (-.02, -.20), (-.20, -.72), (-.16, .10), (.08, .48)], (2, 3))],  # sabre courbe
        [lame([(-.70, .46), (.20, .74), (.78, .10), (.30, -.10), (.16, -.62), (-.30, -.30)], (2, 3, 4), .15)],
        [lame([(-.16, .96), (.30, .46), (.18, -.10), (.34, -.76), (-.10, -.52), (-.36, -.86), (-.30, .22)], (3, 4), .12)],
    ]

def scene(nom):
    import bpy
    from mathutils import Euler, Matrix, Vector
    sys.path[:0] = [ICI, os.path.dirname(ICI)]
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    MAT = {}
    for n, couleur, metal, rude, lum in (("acier", (.13, .13, .30), .95, .34, 0), ("clair", (.50, .60, .92), .95, .20, 0), ("cuir", (.035, .025, .09), .1, .6, 0), ("vide", (.002, .001, .01), 0, 1, 0),
                                         ("verre", (.10, .13, .40), .9, .10, 0), ("rose", (1, .05, .34), 0, .5, 1.05)):
        m = MAT[n] = bpy.data.materials.new(n)
        m.use_nodes = True
        b = next(q for q in m.node_tree.nodes if q.type == "BSDF_PRINCIPLED")
        b.inputs["Base Color"].default_value, b.inputs["Metallic"].default_value, b.inputs["Roughness"].default_value = (*couleur, 1), metal, rude
        b.inputs["Emission Color"].default_value, b.inputs["Emission Strength"].default_value = (*couleur, 1), lum
        if n in ("acier", "cuir"):  # rayures et coups : le métal a servi
            N = m.node_tree
            bruit, relief = N.nodes.new("ShaderNodeTexNoise"), N.nodes.new("ShaderNodeBump")
            bruit.inputs["Scale"].default_value, bruit.inputs["Detail"].default_value, relief.inputs["Strength"].default_value = 7, 8, .28
            N.links.new(bruit.outputs[0], relief.inputs["Height"]), N.links.new(relief.outputs[0], b.inputs["Normal"])
    noms = list(MAT)
    A = random.Random(4)
    def objet(V, F, M, matrice):
        me = bpy.data.meshes.new("o")
        me.from_pydata([tuple(v) for v in V], [], F)
        for n in noms:
            me.materials.append(MAT[n])
        for p, m in zip(me.polygons, M):
            p.material_index = noms.index(m)
        o = bpy.data.objects.new("o", me)
        o.matrix_world = matrice
        sc.collection.objects.link(o)
    def plaque(contour, casses, e, m, matrice):
        """Plaque biseautée : biseau clair, plat dans la matière, tranche rose du côté cassé."""
        C, K = [], set()  # une cassure n'est jamais droite : on l'ébrèche
        for i, (p, q) in enumerate(zip(contour, contour[1:] + contour[:1])):
            C.append(p)
            if i in casses:
                L = math.dist(p, q)
                nb = max(2, round(L / .13))
                for j in range(nb):
                    K.add(len(C) - 1 + j)
                    if j:
                        t, h = (j + A.uniform(-.3, .3)) / nb, A.uniform(-.075, .075) * min(1, L * 2)
                        C.append((p[0] + (q[0] - p[0]) * t - (q[1] - p[1]) / L * h, p[1] + (q[1] - p[1]) * t + (q[0] - p[0]) / L * h))
        contour, casses = C, K
        n = len(contour)
        cx, cy = sum(p[0] for p in contour) / n, sum(p[1] for p in contour) / n
        f = .90 if m != "cuir" else .75
        V, F, M = [], [], []
        for z, k in ((-e, f), (-e * .45, 1), (e * .45, 1), (e, f)):
            V += [(cx + (x - cx) * k, cy + (y - cy) * k, z) for x, y in contour]
        for a in range(3):
            for i in range(n):
                j = (i + 1) % n
                F.append((a * n + j, a * n + i, a * n + n + i, a * n + n + j))
                M.append("rose" if i in casses and a == 1 else "clair" if m in ("acier", "verre") else m)
        F += [tuple(range(n)), tuple(range(3 * n, 4 * n))[::-1]]
        M += [m, m]
        objet(V, F, M, matrice)
    def maillon(x, y, tour, matrice, ouvert=0.0, long=1.5):
        """Maillon de chaîne ; `ouvert` : part manquante, bouts roses."""
        A, B = 28, 8
        n = round(A * (1 - ouvert))
        V, F, M = [], [], []
        for i in range(n + (ouvert > 0)):
            a = 2 * math.pi * i / A + .4
            for j in range(B):
                b = 2 * math.pi * j / B
                V.append(((.24 + .075 * math.cos(b)) * math.cos(a), (.24 + .075 * math.cos(b)) * math.sin(a) * long, .075 * math.sin(b)))
        for i in range(n):
            for j in range(B):
                F.append((i * B + j, (i + 1) % (n + (ouvert > 0)) * B + j, (i + 1) % (n + (ouvert > 0)) * B + (j + 1) % B, i * B + (j + 1) % B))
                M.append("rose" if ouvert and i in (n - 1,) else "acier")
        if ouvert:
            F += [tuple(range(B)), tuple(range(n * B, n * B + B))]
            M += ["rose", "rose"]
        objet(V, F, M, matrice @ Matrix.Translation((x, y, 0)) @ Matrix.Rotation(tour, 4, "Y"))
    if nom == "LameRessoudee1":
        import gardien
        L = {k: v for k, v in gardien.epee().items()}
        T = {gardien.CORPS: "clair", gardien.PLAQUE: "acier", gardien.JOINT: "rose", gardien.ENCRE: "cuir"}
        tours = [(A.uniform(-1.1, 1.1), A.uniform(-1.2, 1.2), A.uniform(-1.0, 1.0)) for _ in L]
        for k in range(16):
            case = Matrix.Translation((k % 4 * 2 - 3, 3 - k // 4 * 2, 0)) @ Matrix.Rotation(-.62, 4, "Z") @ Matrix.Scale(.172, 4) @ Matrix.Translation((0, 3.6, 0))
            loin = max(0, 1 - k / 7) ** 1.7
            for i, (n, morceaux) in enumerate(L.items()):
                y = -.3 if n == "EpeeGarde" else (-1.4, -2.6, -3.7, -5.0, -7.0)[i]
                bouge = Matrix.Translation((.9 * math.sin(2.4 * i + 1) * loin, (y + 3) * .30 * loin, .5 * math.cos(3 * i) * loin))
                M_ = case @ bouge @ Matrix.Translation((0, y, 0)) @ Euler([q * loin for q in tours[i]]).to_matrix().to_4x4() @ Matrix.Translation((0, -y, 0))
                for P, F, m in morceaux:
                    objet(P, F, [T[m]] * len(F), M_)
        demi = 4
    elif nom == "EclatsVitre1":
        for k, c in enumerate(([(-.30, .90), (.34, .42), (.62, -.70), (-.10, -.34), (-.56, .10)], [(.02, .94), (.40, .10), (.16, -.92), (-.22, -.30), (-.34, .34)], [(-.82, .24), (.10, .66), (.80, .40), (.26, -.12), (-.10, -.66), (-.28, -.10)], [(-.44, .74), (.52, .62), (.70, -.26), (.04, -.80), (-.16, -.10)])):
            plaque([(x * .86, y * .86) for x, y in c], {1, 2, 3}, .05, "verre", Matrix.Translation((k % 2 * 2 - 1, 1 - k // 2 * 2, 0)) @ Euler((A.uniform(-.5, .5), A.uniform(-.5, .5), 0)).to_matrix().to_4x4())
        demi = 2
    else:
        for k, q in enumerate(formes()):
            case = Matrix.Translation((k % 4 * 2 - 3, 3 - k // 4 * 2, 0)) @ Euler((A.choice((-1, 1)) * A.uniform(.25, .5), A.choice((-1, 1)) * A.uniform(.3, .6), A.uniform(-.5, .5))).to_matrix().to_4x4() @ Matrix.Scale(.80, 4)
            if q == "chaine":
                for i, (y, t, o) in enumerate(((.66, 0, .0), (.14, 1.35, 0), (-.40, .1, .36))):
                    maillon(0, y, t, case, o)
            elif q == "maillon":
                maillon(-.06, .30, .3, case @ Matrix.Scale(1.25, 4), .30), maillon(.02, -.34, 1.2, case @ Matrix.Scale(1.25, 4), 0)
            else:
                for c, casses, e, m in q:
                    plaque(c, casses, e, m, case)
        demi = 4
    for p, e, t, c in (((-4, 5, 7), 700, 3, (.80, .88, 1)), ((6, -3, 4), 420, 2, (1, .30, .66)), ((0, -6, 6), 160, 4, (.35, .40, 1))):
        l = bpy.data.lights.new("l", "AREA")
        l.energy, l.size, l.color = e, t, c
        o = bpy.data.objects.new("l", l)
        o.location, o.rotation_euler = p, (-Vector(p)).to_track_quat("-Z", "Y").to_euler()
        sc.collection.objects.link(o)
    w = bpy.data.worlds.new("w")  # un ciel à bandes : le métal a quelque chose à refléter
    w.use_nodes = True
    N = w.node_tree
    co, sep, ra = N.nodes.new("ShaderNodeTexCoord"), N.nodes.new("ShaderNodeSeparateXYZ"), N.nodes.new("ShaderNodeValToRGB")
    N.links.new(co.outputs["Generated"], sep.inputs[0]), N.links.new(sep.outputs["Y"], ra.inputs[0]), N.links.new(ra.outputs[0], next(q for q in N.nodes if q.type == "BACKGROUND").inputs[0])
    e = ra.color_ramp.elements
    e[0].color, e[1].color = (.03, .02, .10, 1), (.12, .14, .40, 1)
    for x, c in ((.30, (.05, .04, .16, 1)), (.40, (.75, .85, 1.3, 1)), (.47, (.06, .06, .20, 1)), (.66, (.5, .16, .5, 1)), (.72, (.05, .05, .18, 1))):
        q = e.new(x)
        q.color = c
    sc.world = w
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    cam.data.type, cam.data.ortho_scale, cam.location = "ORTHO", demi * 2, (0, 0, 20)
    sc.collection.objects.link(cam)
    sc.camera = cam
    sc.render.engine, sc.cycles.samples, sc.cycles.device, sc.cycles.use_denoising = "CYCLES", 48, "CPU", True
    sc.render.film_transparent, sc.view_settings.view_transform = True, "Standard"
    sc.render.threads_mode, sc.render.threads = "FIXED", 4
    sc.render.resolution_x = sc.render.resolution_y = 1024
    sc.render.filepath = f"{ICI}/apercu/{nom}_brut.png"
    bpy.ops.render.render(write_still=True)

# ---------------------------------------------------------------- finitions (PIL)
def halo(nom, g):
    from PIL import Image, ImageChops, ImageFilter
    im = Image.open(f"apercu/{nom}_brut.png").convert("RGBA")
    r, v, b, a = im.split()
    rose = ImageChops.multiply(ImageChops.subtract(r, v).point(lambda x: 0 if x < 95 else 255), a)
    o, n = Image.new("RGBA", im.size, (150, 30, 120, 0)), 1024 // g
    for k in range(g * g):  # par case : le halo ne coule pas chez la voisine
        x, y = k % g * n, k // g * n
        c = Image.new("RGBA", (n, n), (255, 60, 160, 0))
        c.putalpha(rose.crop((x, y, x + n, y + n)).filter(ImageFilter.GaussianBlur(6)).point(lambda q: min(170, round(q * 1.3))))
        m = im.crop((x, y, x + n, y + n))
        fil = Image.new("RGBA", (n, n), (176, 210, 255, 0))  # liseré d'acier clair : l'arme se détache de la fumée sombre
        fil.putalpha(m.getchannel("A").filter(ImageFilter.MaxFilter(5)).filter(ImageFilter.GaussianBlur(.8)).point(lambda q: round(q * .85)))
        c.alpha_composite(fil), c.alpha_composite(m)
        bord = Image.new("L", (n, n), 0)
        bord.paste(255, (3, 3, n - 3, n - 3))
        fondu = min(1, (k + 1) / 3) if k < 12 else 1 - (k - 11) / 4.6
        c.putalpha(ImageChops.multiply(c.getchannel("A"), bord.filter(ImageFilter.GaussianBlur(1.5))).point(lambda q: round(q * (fondu if nom == "LameRessoudee1" else 1))))
        o.paste(c, (x, y))
    o.save(f"images/{nom}.png")

def vitre():
    """Étoile de fêlures dans le vide : rayons brisés, quelques arcs, facettes à peine teintées."""
    from PIL import Image, ImageChops, ImageDraw, ImageFilter
    A, N = random.Random(11), 2048
    R = [0, .10, .24, .40, .58, .78, .97]
    B = []
    n = 21
    for i in range(n):
        a, L = 2 * math.pi * (i + A.uniform(-.3, .3)) / n, []
        for r in R:
            a += A.uniform(-.05, .05)
            L.append((N / 2 + r * N / 2 * math.cos(a), N / 2 + r * N / 2 * math.sin(a)))
        B.append((L, A.choice((3, 4, 5, 6, 6))))
    traits, facettes = Image.new("L", (N, N), 0), Image.new("L", (N, N), 0)
    d, f = ImageDraw.Draw(traits), ImageDraw.Draw(facettes)
    for i, (L, fin) in enumerate(B):
        M, fin2 = B[(i + 1) % n]
        for k in range(min(fin, fin2)):
            if A.random() < .5:
                f.polygon([L[k], L[k + 1], M[k + 1], M[k]], fill=A.randint(24, 92))
            if A.random() < .55:
                d.line((L[k + 1], M[k + 1]), fill=235, width=max(2, 5 - k))
        for k in range(fin):
            d.line((L[k], L[k + 1]), fill=255, width=max(2, 9 - 2 * k))
            if k > 1 and A.random() < .5:
                x, y = L[k + 1]
                d.line((L[k], (x + A.uniform(-90, 90), y + A.uniform(-90, 90))), fill=230, width=2)
    net = traits.filter(ImageFilter.GaussianBlur(1.2))
    o = Image.new("RGBA", (N, N), (255, 90, 175, 0))
    for rgb, m in (((96, 84, 200), facettes), ((255, 60, 160), traits.filter(ImageFilter.GaussianBlur(10)).point(lambda q: min(110, q))), ((255, 240, 250), net)):
        c = Image.new("RGBA", (N, N), (*rgb, 0))
        c.putalpha(m)
        o.alpha_composite(c)
    o.resize((1024, 1024), Image.LANCZOS).save("images/VitreFelee1.png")

def fissure():
    from PIL import Image
    r, v, b, a = Image.open("images/FissureEclipse1.png").convert("RGBA").split()  # la nôtre (Éclipse), en rose
    melange = lambda k, base: Image.merge("L", (r,)).point(lambda q: min(255, round(q * k + base)))
    Image.merge("RGBA", (r, Image.blend(v, melange(.22, 0), .6), melange(.66, 12), a)).save("images/FissureRose1.png")

if __name__ == "__main__":
    if "--" in sys.argv:
        scene(sys.argv[sys.argv.index("--") + 1])
    else:
        for nom, g in (("ArmesBrisees1", 4), ("LameRessoudee1", 4), ("EclatsVitre1", 2)):
            halo(nom, g)
        vitre(), fissure()
