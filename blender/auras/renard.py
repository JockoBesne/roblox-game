"""Neuf queues de l'aura « Renard à neuf queues », en 3D, poil par poil : racine noire, fourrure vermillon, pointe ivoire.
QueuesRenard1 (2048, 4x4, en boucle) : l'éventail entier qui ondule ; le départ des queues est au bas de la case (BASE).
Usage : blender -b --factory-startup -P renard.py -- dossier de à   puis   python renard.py dossier dossier_images"""
import os
import sys

COTE, BASE = 640, (0, -.95)
# angle de départ, longueur, courbure, phase, rang (0 = tout derrière) : aucune ne se ressemble
QUEUES = ((-90, 1.28, 58, .10, 1), (-67, 1.50, 50, .62, 0), (-44, 1.48, -30, .31, 1), (-20, 1.74, 42, .83, 0), (3, 1.80, -46, .05, 1),
          (26, 1.70, 38, .47, 0), (47, 1.60, -34, .90, 1), (70, 1.52, -48, .22, 0), (93, 1.22, -62, .70, 1))

def rendre(dossier, de, a):
    import bpy
    import numpy as np
    sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
    from rendu import image, scene
    sc = scene(COTE, 2.6, (((-2.6, -2.6, 3.0), 150, (1, .93, .84), .8), ((2.8, 1.2, 1.4), 170, (1, .45, .20), 1.0), ((-2.8, 1.4, -.4), 120, (1, .35, .14), 1.0), ((0, -3, -2.4), 22, (1, .7, .5), 1.5)))
    m = bpy.data.materials.new("Poil")
    m.use_nodes = True
    n = m.node_tree
    b = n.nodes["Principled BSDF"]
    t = n.nodes.new("ShaderNodeAttribute")
    t.attribute_name = "teinte"
    n.links.new(t.outputs["Color"], b.inputs["Base Color"])
    n.links.new(t.outputs["Color"], b.inputs["Emission Color"])
    b.inputs["Roughness"].default_value, b.inputs["Emission Strength"].default_value = .55, .16
    NOIR, ROUGE, FEU, IVOIRE = (np.array(q) for q in ((.012, .004, .005), (.36, .018, .008), (.88, .115, .020), (.98, .86, .66)))
    lisse = lambda p, q, x: (lambda k: k * k * (3 - 2 * k))(np.clip((x - p) / (q - p), 0, 1))
    P = 9  # points par poil
    def queue(i, t):
        """Position des poils : chacun suit le courant de la queue (place le long, tour, distance à l'axe)."""
        a0, long_, courbe, ph, rang = QUEUES[i]
        R = np.random.default_rng(40 + i)
        S = 200
        s = np.linspace(0, 1.12, S)
        an = np.radians(a0 + courbe * s ** 1.5 - a0 * .18 * s + (3 + 17 * s) * np.sin(2 * np.pi * (t + ph - .75 * s)))
        d = np.stack([np.sin(an), np.cos(an)], 1)
        axe = np.concatenate([[BASE], np.array(BASE) + np.cumsum(d[:-1] * long_ * (s[1] - s[0]), 0)])
        n = 5200
        meche = R.integers(0, 130, n)  # les poils vont par mèches
        tour = R.uniform(0, 2 * np.pi, 130)[meche] + R.normal(0, .16, n)
        s0 = np.clip(R.uniform(0, .90, 130)[meche] + R.normal(0, .035, n), 0, .92)
        l = .15 + .15 * R.random(130)[meche] + R.normal(0, .012, n)
        r0, r1 = .25 + .60 * R.random(n), 1.0 + .22 * R.random(130)[meche] ** 2
        u = np.linspace(0, 1, P)
        q = s0[:, None] + l[:, None] * u  # place le long de la queue
        q = np.minimum(q, R.uniform(.95, 1.09, n)[:, None])  # la pointe finit en mèche, pas en aiguille
        gros = .112 * (.14 + np.sin(np.pi * np.clip(q, 0, 1) ** 1.15) ** .9) * (.24 + .76 * lisse(1.08, .72, q))
        ray = gros * (r0[:, None] + (r1 - r0)[:, None] * u ** .8)
        k = q / 1.12 * (S - 1)
        x, z = np.interp(k, np.arange(S), axe[:, 0]), np.interp(k, np.arange(S), axe[:, 1])
        dx, dz = np.interp(k, np.arange(S), d[:, 0]), np.interp(k, np.arange(S), d[:, 1])
        w = tour[:, None] + .5 * u * R.normal(0, 1, 130)[meche][:, None]
        c = np.cos(w) * ray
        p = np.stack([x + dz * c, .30 * (1 - rang) - .20 * rang + .03 * i / 9 + np.sin(w) * ray, z - dx * c], -1)
        g = R.random(130)[meche][:, None]
        f = q + .10 * (g - .5)
        col = NOIR + (ROUGE - NOIR) * lisse(.10, .46, f)[..., None]
        col = col + (FEU - col) * lisse(.44, .74, f)[..., None]
        col = col + (IVOIRE - col) * lisse(.80, .92, f)[..., None]
        col = col * (.55 + .75 * g)[..., None] * (.70 + .30 * u)[None, :, None]
        return p, col, (.0036 * (1 - u ** 2.2) + .0003)[None, :].repeat(n, 0)

    for k in range(de, a):
        for o in [o for o in sc.collection.objects if o.type == "CURVES"]:
            bpy.data.objects.remove(o)
        for i in range(9):
            p, c, r = queue(i, k / 16)
            g = bpy.data.hair_curves.new("q")
            g.add_curves([P] * len(p))
            g.attributes["position"].data.foreach_set("vector", p.astype("f4").ravel())
            g.attributes.new("radius", "FLOAT", "POINT").data.foreach_set("value", r.astype("f4").ravel())
            g.attributes.new("teinte", "FLOAT_COLOR", "POINT").data.foreach_set("color", np.concatenate([np.clip(c, 0, 1), np.ones((*c.shape[:2], 1))], -1).astype("f4").ravel())
            g.materials.append(m)
            sc.collection.objects.link(bpy.data.objects.new("q", g))
        image(sc, f"{dossier}/queues_{k:02d}.png")

def monter(dossier, images):
    from PIL import Image, ImageFilter
    FEU, c = (255, 96, 30), 512
    f = Image.new("RGBA", (2048, 2048), (*FEU, 0))
    for k in range(16):
        im = Image.open(f"{dossier}/queues_{k:02d}.png").convert("RGBA").resize((476, 476), Image.LANCZOS)
        case = Image.new("RGBA", (c, c))  # marge pour la lueur
        case.paste(im, (18, 18))
        im = case
        a = im.getchannel("A")
        lueur = a.filter(ImageFilter.MaxFilter(3)).filter(ImageFilter.GaussianBlur(4)).point(lambda v: round(v * .55))
        o = Image.merge("RGBA", [Image.new("L", (c, c), v) for v in FEU] + [lueur])
        o.alpha_composite(im)
        a = o.getchannel("A")
        assert max(max(a.crop(z).tobytes()) for z in ((0, 0, c, 1), (0, c - 1, c, c), (0, 0, 1, c), (c - 1, 0, c, c))) < 6, (k, "touche le bord")
        f.paste(o, (k % 4 * c, k // 4 * c))
    f.save(f"{images}/QueuesRenard1.png")
    print("QueuesRenard1", f.size)

if __name__ == "__main__":
    if "--" in sys.argv:
        d, de, a = sys.argv[sys.argv.index("--") + 1:]
        rendre(d, int(de), int(a))
    else:
        monter(*sys.argv[1:])
