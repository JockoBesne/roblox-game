"""Chaînes de l'aura rare « Chaînes » : maillons d'acier noir à facettes, vrais objets 3D, énergie violette qui court dedans.
ChaineTour1 (2048, 4x4, en boucle) : l'avant d'un anneau qui défile ; la même image tournée de 180° en est l'arrière
(16 maillons : un demi-tour retombe pile sur le même dessin). Deux anneaux penchés en sens contraire se croisent sur le corps.
ChaineFouet1 (1024, 4x4, jouée une fois) : un bout de chaîne qui claque, puis ses maillons se défont.
Usage : blender -b --factory-startup -P chaines.py -- dossier tour|fouet de à   puis   python chaines.py dossier dossier_images"""
import math
import sys

NB, RAYON, COTE = 16, .79, 640

def rendre(dossier, quoi, de, a):
    import random

    import bpy
    from mathutils import Matrix, Vector as V
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene

    # maillon : contour à huit coins, section en losange, faces plates (l'acier taillé se lit mieux qu'un tube lisse)
    L, l, e = .140, .074, .027
    tour = [(L, l * .42), (L * .62, l), (-L * .62, l), (-L, l * .42), (-L, -l * .42), (-L * .62, -l), (L * .62, -l), (L, -l * .42)]
    v, f = [], []
    for x, y in tour:
        d = V((x, y, 0)).normalized()
        v += [V((x, y, 0)) + d * e, V((x, y, e * .92)), V((x, y, 0)) - d * e * .8, V((x, y, -e * .92))]
    for i in range(8):
        j = (i + 1) % 8
        f += [(4 * i + k, 4 * j + k, 4 * j + (k + 1) % 4, 4 * i + (k + 1) % 4) for k in range(4)]
    forme = bpy.data.meshes.new("Maillon")
    forme.from_pydata(v, [], f)

    acier = bpy.data.materials.new("Acier")
    acier.use_nodes = True
    n = acier.node_tree
    b = n.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value, b.inputs["Metallic"].default_value, b.inputs["Roughness"].default_value = (.33, .32, .38, 1), 1, .30
    info = n.nodes.new("ShaderNodeObjectInfo")  # la couleur de l'objet porte la force de l'énergie
    n.links.new(info.outputs["Color"], b.inputs["Emission Color"])
    vue, force = n.nodes.new("ShaderNodeLayerWeight"), n.nodes.new("ShaderNodeMapRange")  # surtout sur les faces de biais : les facettes restent lisibles
    force.inputs["To Min"].default_value, force.inputs["To Max"].default_value = .30, 1.5
    n.links.new(vue.outputs["Facing"], force.inputs["Value"])
    n.links.new(force.outputs[0], b.inputs["Emission Strength"])
    bruit, relief = n.nodes.new("ShaderNodeTexNoise"), n.nodes.new("ShaderNodeBump")  # coups de marteau
    bruit.inputs["Scale"].default_value, relief.inputs["Strength"].default_value, relief.inputs["Distance"].default_value = 26, .55, .012
    n.links.new(bruit.outputs[0], relief.inputs["Height"])
    n.links.new(relief.outputs[0], b.inputs["Normal"])
    forme.materials.append(acier)

    def maillon(p, tangente, rang, feu, vrille=0.0, taille=1.0):
        x = V(tangente).normalized()
        z = (V((0, 0, 1)) - x * x.z).normalized()
        m = Matrix((x, z.cross(x), z)).transposed().to_4x4()
        o = bpy.data.objects.new("m", forme)
        o.matrix_world = Matrix.Translation(p) @ m @ Matrix.Rotation(math.radians(28 + 90 * (rang % 2)) + vrille, 4, "X") @ Matrix.Scale(taille, 4)
        o.color = (.24 * feu, .035 * feu, 1.0 * feu, 1)
        sc.collection.objects.link(o)

    cam = bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam"))
    sc.collection.objects.link(cam)
    cam.data.type, cam.data.ortho_scale = "ORTHO", 2
    h = math.radians(17 if quoi == "tour" else 0)
    cam.location, cam.rotation_euler = (0, -5 * math.cos(h), 5 * math.sin(h)), (math.pi / 2 - h, 0, 0)
    sc.camera = cam
    for lieu, en, c, t in (((-1.4, -2.0, 2.6), 60, (.94, .93, 1), .5), ((2.6, -.4, .6), 60, (.40, .10, 1), .6), ((-2.4, .2, -1.2), 50, (.45, .10, 1), .6), ((1.6, -2.6, 1.6), 14, (.90, .85, 1), .3)):
        o = bpy.data.objects.new("L", bpy.data.lights.new("L", "AREA"))
        o.data.energy, o.data.size, o.data.color, o.location = en, t, c, lieu
        o.rotation_euler = (-V(lieu)).to_track_quat("-Z", "Y").to_euler()
        sc.collection.objects.link(o)
    monde = bpy.data.worlds.new("Monde")
    monde.use_nodes = True
    monde.node_tree.nodes["Background"].inputs[0].default_value = (.012, .009, .022, 1)
    sc.world = monde
    sc.render.engine, sc.cycles.samples, sc.cycles.use_denoising, sc.cycles.max_bounces = "CYCLES", 16, True, 2
    sc.render.resolution_x = sc.render.resolution_y = COTE
    sc.render.film_transparent, sc.view_settings.view_transform = True, "Standard"
    sc.render.image_settings.file_format, sc.render.image_settings.color_mode = "PNG", "RGBA"

    for k in range(de, a):
        for o in [o for o in sc.collection.objects if o.type == "MESH"]:
            bpy.data.objects.remove(o)
        if quoi == "tour":
            pas = math.tau / NB
            for i in range(NB):
                t = (i + k / 16 * 4) * pas % math.tau  # quatre maillons par boucle
                if t < math.pi:
                    continue  # l'arrière : la même image tournée
                e = ((t - math.pi) / math.pi - k / 16 + .5) % 1 - .5  # une décharge traverse l'avant à chaque boucle
                maillon(V((math.cos(t), math.sin(t), 0)) * RAYON, (-math.sin(t), math.cos(t), 0), i, 1.25 * math.exp(-(e / .11) ** 2) + .02, 0, 1.38)
        else:
            R = random.Random(5)
            q = k / 15
            tete = 1.42 * (1 - (1 - min(1, q / .42)) ** 2.4)  # part vite, puis se tend
            casse = max(0, (q - .50) / .50)
            def courbe(s):  # crochet qui se resserre vers le bout
                an = math.radians(-118 + 235 * s * abs(s) ** .12 + 26 * q)
                r = .66 - .30 * s
                return V((r * math.cos(an) + .02, -.10 * s, r * math.sin(an) + .02))
            for i in range(9):
                s = i * .122
                part = [R.uniform(-1, 1) for _ in range(6)]
                if s > tete:
                    continue
                p, d = courbe(s), courbe(s + .01) - courbe(s - .01)
                p = p + V((part[0], 0, part[1])) * .20 * casse + V((0, 0, -.10)) * casse ** 2
                feu = 1.3 * math.exp(-((s - tete) / .10) ** 2) * (1 - casse) + 1.1 * math.exp(-((casse - .25 - .4 * abs(part[2])) / .16) ** 2) * (casse > 0) + .02
                maillon(p, V(d) + V((part[3], part[4], part[5])) * .02 * casse, i, feu, 2.6 * part[2] * casse, (1.10 + .30 * s) * (1 - .75 * max(0, casse - .35 - .3 * abs(part[0]))))
        sc.render.filepath = f"{dossier}/{quoi}_{k:02d}.png"
        bpy.ops.render.render(write_still=True)

def monter(dossier, images):
    from PIL import Image, ImageChops, ImageFilter
    VIOLET = (150, 70, 255)
    for quoi, nom, cote in (("tour", "ChaineTour1", 2048), ("fouet", "ChaineFouet1", 1024)):
        c = cote // 4
        planche = Image.new("RGBA", (cote, cote), (*VIOLET, 0))
        for k in range(16):
            im = Image.open(f"{dossier}/{quoi}_{k:02d}.png").convert("RGBA")
            petit, d = im.resize((2 * round(c * .465),) * 2, Image.LANCZOS), c // 2 - round(c * .465)  # place pour le halo, centre inchangé
            im = Image.new("RGBA", (c, c))
            im.paste(petit, (d, d))
            al = im.getchannel("A")
            if quoi == "fouet":
                al = al.point(lambda v, f=1 - max(0, (k - 11) / 4.4) ** 1.3: round(v * f))
                im.putalpha(al)
            # halo : violet, plus fort là où passe l'énergie ; la chaîne se lit sur un fond noir
            feu = ImageChops.multiply(im.getchannel("B").point(lambda v: max(0, v - 130) * 255 // 125), al)
            u = c / 512
            lueur = ImageChops.lighter(al.filter(ImageFilter.MaxFilter(2 * round(2 * u) + 1)).filter(ImageFilter.GaussianBlur(2.5 * u)).point(lambda v: round(v * .75)),
                                       feu.filter(ImageFilter.MaxFilter(2 * round(6 * u) + 1)).filter(ImageFilter.GaussianBlur(11 * u)).point(lambda v: min(255, round(v * .95))))
            o = Image.merge("RGBA", [Image.new("L", im.size, q) for q in VIOLET] + [lueur])
            o.alpha_composite(im)
            a = o.getchannel("A")
            bord = max(max(a.crop(z).tobytes()) for z in ((0, 0, c, 1), (0, c - 1, c, c), (0, 0, 1, c), (c - 1, 0, c, c)))
            assert bord < 6, (quoi, k, "touche le bord", bord)
            planche.paste(o, (k % 4 * c, k // 4 * c))
        planche.save(f"{images}/{nom}.png")
        print(nom, cote)

if __name__ == "__main__":
    if "--" in sys.argv:
        d, quoi, de, a = sys.argv[sys.argv.index("--") + 1:]
        rendre(d, quoi, int(de), int(a))
    else:
        monter(*sys.argv[1:])
