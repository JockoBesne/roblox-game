"""Aura épique « Gardien du tombeau » : tête de chacal d'onyx coiffée d'or et de lapis, scarabées, cercle gravé.
ChacalTombeau1 (2048, 4x4) : 16 images d'une boucle, un reflet passe sur l'or, le regard s'embrase, une oreille bouge.
ScarabeeTombeau1 (1024, 2x2) : un scarabée d'or vu de dessus bat des ailes.
Usage : blender -b --factory-startup -P tombeau.py -- chacal|scarabee|ailes dossier [images...]
        python tombeau.py monter dossier   (planches)      python tombeau.py coeur|bord dossier   (cercle)"""
import math
import os
import sys

ICI = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [ICI, os.environ.get("FIGURES", os.path.join(ICI, "..", "..", "art", "figures"))]
VUES = 16
sin, cos, tau = math.sin, math.cos, math.tau


# ------------------------------------------------------------------ Blender
def matiere(nom, c, rug, metal=0, lueur=0, cl=None):
    import bpy
    m = bpy.data.materials.new(nom)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value, b.inputs["Roughness"].default_value, b.inputs["Metallic"].default_value = (*c, 1), rug, metal
    b.inputs["Emission Color"].default_value, b.inputs["Emission Strength"].default_value = (*(cl or c), 1), lueur
    return m


def patine(m, c, echelle=9, creux=(.05, .025, .008)):
    """Usure : la couleur s'éteint par plaques, le métal devient mat au même endroit, fines rayures en relief."""
    n = m.node_tree
    b = n.nodes["Principled BSDF"]
    co, br, ra, bo, fin = (n.nodes.new("ShaderNode" + x) for x in ("NewGeometry", "TexNoise", "ValToRGB", "Bump", "TexNoise"))
    br.inputs["Scale"].default_value, br.inputs["Detail"].default_value = echelle, 9
    fin.inputs["Scale"].default_value, fin.inputs["Detail"].default_value = 60, 4
    ra.color_ramp.elements[0].position, ra.color_ramp.elements[0].color = .36, (*creux, 1)
    ra.color_ramp.elements[1].position, ra.color_ramp.elements[1].color = .60, (*c, 1)
    for x in (br, fin):
        n.links.new(co.outputs["Position"], x.inputs["Vector"])
    n.links.new(br.outputs[0], ra.inputs[0]), n.links.new(ra.outputs[0], b.inputs["Base Color"])
    bo.inputs["Strength"].default_value, bo.inputs["Distance"].default_value = .22, .02
    n.links.new(fin.outputs[0], bo.inputs["Height"]), n.links.new(bo.outputs[0], b.inputs["Normal"])
    return m


def objet(P, F, m, epais=0, faces=None):
    import bpy
    g = bpy.data.meshes.new("m")
    g.from_pydata([tuple(map(float, p)) for p in P], [], [tuple(map(int, f)) for f in F])
    for x in m if isinstance(m, (list, tuple)) else (m,):
        g.materials.append(x)
    if faces is not None:
        g.polygons.foreach_set("material_index", faces)
    g.shade_smooth()
    o = bpy.data.objects.new("m", g)
    bpy.context.scene.collection.objects.link(o)
    if epais:
        s = o.modifiers.new("e", "SOLIDIFY")
        s.thickness = epais
    return o


def chacal(dossier, images):
    import bpy
    import numpy as np
    from rendu import image, scene
    from volumes import Champ
    sc = scene(1024, 2.16, (((-3.0, .8, 2.6), 520, (.30, .50, 1), 1.4), ((3.0, .8, 2.6), 520, (.30, .50, 1), 1.4), ((-2.2, -5, 3.4), 330, (1, .86, .66), 1.4), ((1.8, -5, -2.5), 60, (1, .62, .25), 1.6)), 28)
    reflet = bpy.data.objects.new("Reflet", bpy.data.lights.new("Reflet", "AREA"))
    reflet.data.energy, reflet.data.size, reflet.data.color = 230, .5, (1, .90, .70)
    sc.collection.objects.link(reflet)
    ONYX, OR, LAPIS = matiere("Onyx", (.007, .008, .012), .30, .25), patine(matiere("Or", (1, .5, .1), .34, .95), (.95, .47, .10)), patine(matiere("Lapis", (0, 0, 0), .36, .2), (.006, .030, .20), 13, (.002, .004, .022))
    CROC, CHAIR = matiere("Croc", (.80, .68, .46), .3), matiere("Chair", (.10, .006, .004), .5, 0, .5, (.9, .10, .01))
    OEIL = matiere("Oeil", (1, .4, .05), .3, 0, 6, (1, .34, .03))
    deux = lambda f: [f(s) for s in (1, -1)]
    # --- crâne et museau
    c = Champ((-.75, -1.0, -.75), (.75, .55, 1.12), .0085)
    c.boule((0, .06, .10), (.265, .28, .215), .06)
    c.os((0, -.10, .03), (0, -.60, -.30), .165, .078, .07)
    c.os((0, -.16, .14), (0, -.62, -.235), .085, .050, .05)  # arête du nez
    c.os((0, -.06, -.16), (0, -.47, -.500), .110, .044, .03)  # mâchoire ouverte
    c.boule((0, -.665, -.290), (.060, .045, .046), .02)
    deux(lambda s: (c.boule((s * .185, -.02, -.03), (.10, .16, .13), .06), c.os((s * .045, -.285, .150), (s * .250, -.10, .262), .040, .040, .03), c.boule((s * .05, -.56, -.300), (.042, .07, .052), .03)))
    deux(lambda s: (c.os((s * .17, .02, .20), (s * .375, .06, .98), .172, .010, .05, plat=((s * .25, 1, 0), 1.7)),))
    # creux : orbites, conques, naseaux, gueule
    deux(lambda s: (c.boule((s * .150, -.255, .118), (.078, .050, .030), .015, creuse=True, tour=((cos(.42), 0, s * sin(.42)), (0, 1, 0), (-s * sin(.42), 0, cos(.42)))), c.os((s * .190, -.115, .335), (s * .345, -.030, .84), .112, .004, .025, creuse=True, plat=((s * .25, 1, 0), 1.35)),
                    c.boule((s * .030, -.708, -.292), (.016, .022, .012), .008, creuse=True)))
    c.os((0, -.735, -.300), (0, -.705, -.350), .005, .005, .008, creuse=True)
    c.grain(.0009, .05, 4)
    TETE = c.maille()
    # --- bijoux de la tête : doublure des oreilles, fard, bandeau, collier de gorge
    d = Champ((-.75, -1.0, -.75), (.75, .55, 1.12), .0085)
    deux(lambda s: (d.os((s * .150, .000, .20), (s * .162, .004, .235), .163, .158, .012, plat=((s * .25, 1, 0), 1.35)), d.chaine([(s * .062, -.300, .062), (s * .150, -.262, .066), (s * .245, -.150, .110), (s * .360, .02, .205)], (.005, .010, .012, .002), .01),
                    ))
    BIJOU = d.maille()
    e = Champ((-.75, -1.0, -.75), (.75, .55, 1.12), .010)
    deux(lambda s: e.os((s * .200, -.080, .36), (s * .338, -.018, .78), .080, .004, .02, plat=((s * .25, 1, 0), 3.5)))
    CONQUE = e.maille()

    # --- coiffe rayée : un pan de chaque côté, des plis d'or et de lapis
    def pan(s):
        n, m = 184, 26
        v, f, mat = [], [], []
        z = np.linspace(.42, -.92, n)
        dehors = np.interp(z, (-.92, -.60, -.38, -.20, .02, .22, .36, .42), (.34, .47, .62, .68, .61, .46, .32, .20))
        dehors = np.convolve(np.pad(dehors, 12, mode="edge"), np.ones(25) / 25, "valid")
        dedans = np.interp(z, (-.92, -.55, -.30, -.05, .42), (.215, .180, .12, .06, .0))
        for i in range(n):
            for j in range(m):
                u = j / (m - 1)
                x = dedans[i] + (dehors[i] - dedans[i]) * u
                pente = z[i] - .22 * u * max(0, z[i] + .45)  # les rayures s'inclinent vers l'épaule
                pli = abs(sin((pente * 15) * math.pi)) ** .6
                v.append((s * x, .14 + .30 * u ** 2.2 - .16 * (z[i] < -.2) * min(1, (-.2 - z[i]) * 2.5) - .022 * pli, z[i]))
        for i in range(n - 1):
            for j in range(m - 1):
                a = i * m + j
                f.append((a, a + 1, a + m + 1, a + m))
                u, zz = (j + .5) / (m - 1), (z[i] + z[i + 1]) / 2
                r = math.floor((zz - .22 * u * max(0, zz + .45)) * 15)
                mat.append(1 if j < 1 or j > m - 3 or i > n - 9 else r % 2)
        return v, f, mat
    PANS = [pan(s) for s in (1, -1)]
    # --- pectoral : rangs de perles en demi-cercle sous la gueule
    PERLES = []
    for r, nb, q in ((.30, 13, .030), (.375, 17, .030), (.455, 15, .043)):
        for k in range(nb):
            a = math.radians(-78 + 156 * k / (nb - 1))
            PERLES.append((r * sin(a), -.12 - .16 * cos(a), -.42 - r * .92 * cos(a), q, k % 2 if q < .04 else 2 + k % 2))

    def etape(k):
        for o in [o for o in sc.collection.objects if o.type == "MESH"]:
            bpy.data.objects.remove(o)
        t = tau * k / VUES
        a = .035 * sin(t)
        h = .010 * sin(t + 1)
        def place(P, tete=True):
            P = np.array(P, float)
            if tete:  # une oreille se couche un instant
                g = max(0, sin(t - 1.2)) ** 6 * .20
                q = np.clip((P[:, 2] - .30) / .7, 0, 1) * (P[:, 0] > 0)
                P[:, 0] += g * q * .55
                P[:, 2] -= g * q * .30
                P = np.c_[P[:, 0] * cos(a) - P[:, 1] * sin(a), P[:, 0] * sin(a) + P[:, 1] * cos(a), P[:, 2]]
            return P * .93 + np.array((0, 0, h - .03))
        for (P, F), m in ((TETE, ONYX), (BIJOU, OR), (CONQUE, LAPIS)):
            objet(place(P), F, m)
        for v, f, mat in PANS:
            objet(place(v, False), f, (LAPIS, OR), .016, mat)
        OEIL.node_tree.nodes["Principled BSDF"].inputs["Emission Strength"].default_value = 3 + 2 * sin(t)
        def bille(p, r, m, tete=True, tour=(0, 0, 0)):
            bpy.ops.mesh.primitive_uv_sphere_add(radius=1, segments=20, ring_count=12)
            o = bpy.context.object
            o.location, o.scale, o.rotation_euler = place([p], tete)[0], r, tour
            o.data.materials.append(m)
            bpy.ops.object.shade_smooth()
        for s in (1, -1):
            bille((s * .150, -.240, .118), (.062, .030, .0135), OEIL, tour=(0, s * -.42, s * .45))
        for x, y, z, q, c_ in PERLES:
            bille((x, y, z), (q * .8, q * .8, q * (1 if q < .04 else 1.35)), (OR, LAPIS, OR, ONYX)[c_], False)
        # crocs et fond de gueule
        d_ = [((s * .052, -.655, -.315), (s * .056, -.635, -.415), .017) for s in (1, -1)] + [((s * .040, -.470, -.475), (s * .046, -.500, -.400), .013) for s in (1, -1)] + [((s * x, y, z), (s * x, y + .01, z - .034), .010) for s in (1, -1) for x, y, z in ((.066, -.56, -.325), (.076, -.49, -.30), (.022, -.69, -.33))]
        for a_, b_, q in d_:
            a_, b_ = np.array(a_), np.array(b_)
            u = b_ - a_
            pts = [a_ + u * h + np.array((cos(g), sin(g), 0)) * q * (1 - h) ** .8 for h in (0, .3, .6, .85, 1) for g in np.arange(8) * tau / 8]
            objet(place(pts), [(i * 8 + j, i * 8 + (j + 1) % 8, i * 8 + 8 + (j + 1) % 8, i * 8 + 8 + j) for i in range(4) for j in range(8)], CROC)
        bille((0, -.40, -.330), (.060, .18, .060), CHAIR, tour=(-.75, 0, 0))
        bille((0, -.262, .275), (.040, .026, .050), LAPIS)  # joyau du front
        bpy.ops.mesh.primitive_torus_add(major_radius=.046, minor_radius=.010, major_segments=32, minor_segments=8)
        o = bpy.context.object
        o.location, o.rotation_euler, o.scale = place([(0, -.262, .275)])[0], (math.pi / 2, 0, 0), (.95, 1.2, 1)
        o.data.materials.append(OR)
        reflet.location = (3.6 * cos(t), -3.2, 1.6 + 2.4 * sin(t))
        from mathutils import Vector as V
        reflet.rotation_euler = (V((0, 0, 0)) - reflet.location).to_track_quat("-Z", "Y").to_euler()
        image(sc, f"{dossier}/ChacalTombeau1_{k:02}.png")
    for k in images or range(VUES):
        etape(k)


def scarabee(dossier, images):
    """Vu de dessus, tête vers le haut : corps d'or, ailes de lapis qui battent."""
    import bpy
    import numpy as np
    from rendu import image, scene
    sc = scene(768, 2.3, (((-2.5, -3, 3), 330, (1, .88, .70), 1), ((3, -1, 1.5), 260, (.35, .55, 1), 1), ((0, -4, -3), 60, (1, .6, .25), 1.5)), 28)
    OR, LAPIS, NOIR = matiere("Or", (1, .54, .12), .24, .92, .06), matiere("Lapis", (.008, .045, .34), .28, .3, .12), matiere("Noir", (.02, .02, .05), .3, .5)
    def bille(p, r, m, tour=0):
        bpy.ops.mesh.primitive_uv_sphere_add(radius=1, segments=28, ring_count=16)
        o = bpy.context.object
        o.location, o.scale, o.rotation_euler = p, r, (0, tour, 0)
        o.data.materials.append(m)
        bpy.ops.object.shade_smooth()
    for k in images or range(4):
        for o in [o for o in sc.collection.objects if o.type == "MESH"]:
            bpy.data.objects.remove(o)
        b = (0, .5, 1, .5)[k]
        bille((0, 0, -.10), (.17, .14, .30), NOIR)
        bille((0, -.03, .22), (.19, .14, .13), OR)
        bille((0, -.03, .37), (.10, .09, .075), NOIR)
        for s in (1, -1):
            bille((s * .05, -.06, .455), (.028, .03, .07), OR, s * .5)
            bille((s * (.20 + .05 * b), -.10, -.04), (.115, .08, .30), OR, -s * (.55 + .30 * b))  # élytre
            for x, z, q in ((.24, .22, .9), (.27, .02, 1.5), (.24, -.22, 2.2)):  # pattes
                bille((s * x, .05, z), (.018, .02, .11), NOIR, s * q)
            v, f, mat = [], [], []
            n, m = 40, 14
            for i in range(n):
                u = i / (n - 1)
                for j in range(m):
                    w = j / (m - 1)
                    long_ = .92 * (1 - .20 * b)
                    larg = .40 * sin(math.pi * min(1, u * .86 + .12)) ** .7
                    x, z = .08 + long_ * u, .12 + .42 * u - .28 * u * u - larg * w - .20 * b * u
                    v.append((s * x, -.02 - .22 * (b - .5) * u - .02 * abs(sin(w * 5 * math.pi)), z))
            for i in range(n - 1):
                for j in range(m - 1):
                    a = i * m + j
                    f.append((a, a + 1, a + m + 1, a + m))
                    mat.append(1 if j in (0, 5) or i > n - 4 or i % 9 == 0 else 0)
            objet(v, f, (LAPIS, OR), .012, mat)
        image(sc, f"{dossier}/ScarabeeTombeau1_{k:02}.png")


def ailes(dossier, images):
    """Ailes d'Isis grandes ouvertes : trois rangs de plumes cloisonnées d'or, lapis et turquoise ; au milieu, rien (le corps le cache)."""
    import numpy as np
    from rendu import image, scene
    sc = scene(2048, 3.5, (((-2.6, -4, 3.6), 420, (1, .88, .70), 1.2), ((2.6, -4, 3.6), 420, (1, .88, .70), 1.2), ((0, -5, -2.5), 90, (.45, .6, 1), 2), ((-3, 2, 1), 260, (.35, .5, 1), 1.4), ((3, 2, 1), 260, (.35, .5, 1), 1.4)), 40)
    OR = patine(matiere("Or", (1, .5, .1), .32, .92), (.95, .50, .12))
    LAPIS = patine(matiere("Lapis", (0, 0, 0), .30, .25, .16, (.02, .08, .6)), (.008, .040, .28), 13, (.003, .008, .05))
    TURQ = patine(matiere("Turquoise", (0, 0, 0), .34, .1, .12, (.02, .35, .45)), (.020, .26, .32), 11, (.004, .05, .08))
    NUIT = matiere("Nuit", (.010, .012, .030), .35, .4)
    rad = math.radians

    def plume(s, base, g, L, l, y, m):
        """Plume plate cloisonnée : bord d'or, émail au milieu, tige d'or ; bout arrondi. g : direction, 0 = vers l'extérieur."""
        d, n = np.array((cos(g), 0, sin(g))), np.array((-sin(g), 0, cos(g)))
        N, v, f, ch = 18, [], [], []
        for i in range(N + 1):
            t = i / N
            w = l * (.55 + .45 * min(1, t * 2.2)) * math.sqrt(max(0, 1 - max(0, (t - .80) / .20) ** 2)) + .001
            pli = -.05 * L * t * t
            for q, h in ((-1, .000), (-.72, .016), (-.60, .006), (-.12, .010), (-.08, .024), (.08, .024), (.12, .010), (.60, .006), (.72, .016), (1, .000)):
                v.append(np.array(base) + d * L * t + n * (w * q + pli) + np.array((0, y - h, 0)))
        for i in range(N):
            for j in range(9):
                f.append((i * 10 + j, i * 10 + j + 1, i * 10 + j + 11, i * 10 + j + 10))
                ch.append(0 if j in (0, 1, 3, 4, 5, 7, 8) or i >= N - 2 else 2 if i % 6 == 5 else 1)
        v = np.array(v) * (s, 1, 1)
        objet(v, f if s > 0 else [q[::-1] for q in f], (OR, m, NUIT), 0, ch)

    for s in (1, -1):
        # l'os : part de l'épaule, monte, puis file vers le bout
        T = np.linspace(0, 1, 60)
        os_ = np.c_[.10 + .72 * T, .16 + .50 * np.sin(T * 1.9) ** 1.1 - .16 * T ** 3]
        sur = lambda t: os_[min(59, int(t * 59.999))]
        for rang, (nb, l0, l1, larg, y, mats) in enumerate(((15, .74, .86, .056, .16, (LAPIS, LAPIS, TURQ)), (14, .46, .50, .050, .06, (TURQ, LAPIS)), (13, .24, .26, .046, -.04, (LAPIS, TURQ)))):
            for i in range(nb):
                t = i / (nb - 1)
                g = rad(-97 + 121 * t ** 1.5)  # du bas près du corps jusqu'à la pointe relevée
                x, z = sur(.05 + .95 * t)
                L = (l0 + (l1 - l0) * t) * (1 - .30 * max(0, t - .72) / .28) * (.80 + .20 * min(1, t * 4))
                plume(s, (x, 0, z), g, L * .86, larg, y - .004 * i, mats[i % len(mats)])
        # le bord d'attaque : un boudin d'or cerclé, plus mince au bout
        v, f, ch = [], [], []
        for i in range(60):
            r = .046 * (1 - .55 * T[i]) * (1.22 if i % 6 < 2 else 1)
            for j in range(12):
                a = tau * j / 12
                v.append((s * os_[i, 0] + 0, -.13 + r * sin(a), os_[i, 1] + r * cos(a) + .01))
        for i in range(59):
            for j in range(12):
                q = (i * 12 + j, i * 12 + (j + 1) % 12, i * 12 + 12 + (j + 1) % 12, i * 12 + 12 + j)
                f.append(q if s < 0 else q[::-1]), ch.append(0 if i % 6 < 2 else 1)
        objet(v, f, (OR, LAPIS), 0, ch)
    image(sc, f"{dossier}/AilesTombeau1.png")


# ------------------------------------------------------------------ planches et cercle (python avec PIL)
def monter(dossier):
    import numpy as np
    from PIL import Image
    for nom, n, q in (("ChacalTombeau1", 4, 512), ("ScarabeeTombeau1", 2, 512)):
        o = Image.new("RGBA", (n * q, n * q))
        for k in range(n * n):
            im = Image.open(f"{dossier}/{nom}_{k:02}.png").convert("RGBA").resize((q, q), Image.LANCZOS)
            a = np.array(im)[..., 3]
            assert max(a[0].max(), a[-1].max(), a[:, 0].max(), a[:, -1].max()) < 10, (nom, k)
            o.paste(im, (k % n * q, k // n * q))
        o.save(f"{ICI}/images/{nom}.png", optimize=True)


def cercle_(quoi, dossier):
    import cercles_epiques as c
    P, d, dl = c.P, c.d, c.dl
    def lotus(r, a, e, n=7):
        L = c.repere(r, a, 0, e)
        for k in sorted(range(n), key=lambda k: -abs(k - n // 2)):
            g = (k - n // 2) * 24
            l, w = .30 - .018 * abs(k - n // 2), .050
            pts = [(0, 0), (-w, l * .45), (0, l), (w, l * .45)]
            pts = [L(x * math.cos(math.radians(g)) + y * math.sin(math.radians(g)), y * math.cos(math.radians(g)) - x * math.sin(math.radians(g))) for x, y in pts]
            c.forme(pts, vide=True)
            c.forme(pts, sur=dl if k % 2 else d, v=235)
            c.forme(pts, 2, 230)
    def aile(L, s):
        for rang, (l0, l1, nb) in enumerate(((.10, .20, 6), (.20, .335, 9), (.335, .50, 12))):
            for k in range(nb):
                g = math.radians(28 + 88 * k / (nb - 1))
                w = math.radians(88 / (nb - 1) * .42)
                q = 1 - .10 * abs(k / (nb - 1) - .35)
                pts = [L(s * l * math.sin(h), l * math.cos(h) - .10) for l, h in ((l0, g - w * .8), (l1 * q * .93, g - w), (l1 * q, g), (l1 * q * .93, g + w), (l0, g + w * .8))]
                c.forme(pts, sur=dl if (k + rang) % 2 else d, v=225)
                c.forme(pts, 1.6, 220)
    if quoi == "coeur":
        c.rond((c.C, c.C), .70, vide=True)
        for k in range(48):  # rayons du soleil
            c.fuseau([P(.20 + .43 * t, k * 7.5) for t in (0, .3, .6, 1)], 7 if k % 2 else 4, 200 if k % 2 else 150, dl if k % 2 else d, .25)
        for i in range(3):  # scarabée aux ailes ouvertes
            a = i * 120
            c.rond(P(.43, a), .150, vide=True)
            L = c.repere(.43, a, 0, .74)
            aile(L, 1), aile(L, -1)
            for w, b in ((0, 1), (3.4, 0)):
                for y, rx, ry in ((-.10, .085, .125), (.045, .078, .045), (.115, .045, .035)):
                    pts = [L(rx * math.sin(math.radians(g)), y + ry * math.cos(math.radians(g))) for g in range(0, 360, 12)]
                    c.forme(pts, vide=True) if b else c.forme(pts, w)
            c.ligne([L(0, .02), L(0, -.22)], 3)
            for s in (1, -1):
                c.ligne([L(s * .055, .125), L(s * .095, .185), L(s * .060, .225)], 5)
                c.ligne([L(s * .070, -.15), L(s * .120, -.215), L(s * .085, -.270)], 5)
            c.rond(L(0, .265), .040, vide=True), c.rond(L(0, .265), .034, 0, 255, dl), c.rond(L(0, .265), .034, 4)
        for a in (60, 180, 300):  # après les trois scarabées : sinon les recouvrements diffèrent d'un tiers à l'autre
            lotus(.235, a, .82)
            for g in (-13, 13):
                lotus(.52, a + g, .36, 5)
        c.cercle(.70, 5), c.cercle(.683, 1.6, 190), c.cercle(.655, 3), c.cercle(.215, 4), c.cercle(.20, 1.5, 190)
        for k in range(72):
            c.rond(P(.669, k * 5), .0045, 0, 230, dl if k % 2 else d)
        c.rond((c.C, c.C), .195, vide=True)
        for k in range(24):
            c.fuseau([P(.06, k * 15), P(.13, k * 15), P(.185, k * 15)], 8, 230, dl if k % 2 else d)
        pas = 120
    else:
        c.anneau(.735, .885)
        for r, w in ((.738, 5), (.752, 1.5), (.881, 5), (.868, 1.5)):
            c.cercle(r, w)
        for i in range(12):
            a = i * 30
            for q in range(3):  # eau : trois lignes brisées
                c.ligne([P(.785 + q * .024 + (.010 if k % 2 else -.010), a + 1.2 * k - 6) for k in range(11)], 4, 235, dl if q == 1 else d)
            for g, sig in ((9.6, 0), (15, 1), (20.4, 2)):  # signes inventés dans leur cartouche
                L = c.repere(.810, a + g)
                b = [L(x, y) for x, y in ((-.030, -.040), (-.030, .040), (.030, .040), (.030, -.040))]
                c.forme(b, 2.6)
                if sig == 0:
                    c.fuseau([L(-.016, -.026), L(-.004, 0), L(.012, .028)], 8), c.fuseau([L(-.004, 0), L(.012, -.010), L(.020, -.026)], 6, 235, dl)
                elif sig == 1:
                    c.forme([L(0, .030), L(-.018, -.006), L(.018, -.006)], sur=dl), c.ligne([L(-.020, -.016), L(.020, -.016)], 4), c.ligne([L(-.014, -.027), L(.014, -.027)], 3)
                else:
                    c.rond(L(0, .012), .014, 3.5), c.ligne([L(-.018, -.018), L(0, -.028), L(.018, -.018)], 5, 235, dl)
            lotus(.884, a, .36)
            for k in range(-4, 5):  # plumes entre les lotus
                g = a + 15 + k * 2.1
                c.fuseau([P(.888, g), P(.915, g), P(.955 - .0045 * abs(k), g)], 9, 235, dl if k % 2 else d, .2)
        pas = 30
    nom = f"CercleTombeau{quoi.capitalize()}1"
    c.DESSINS[nom] = (lambda: None, pas, (8, 9, 24), (250, 206, 118), (38, 92, 240))
    return nom


if __name__ == "__main__":
    if "bpy" in sys.modules or sys.argv[0].lower().endswith("blender.exe"):
        quoi, dossier, *n = sys.argv[sys.argv.index("--") + 1:]
        {"chacal": chacal, "scarabee": scarabee, "ailes": ailes}[quoi](dossier, [int(x) for x in n])
    elif sys.argv[1] == "monter":
        monter(sys.argv[2])
    else:
        nom = cercle_(sys.argv[1], sys.argv[2])
        import cercles_epiques as c
        source = open(c.__file__, encoding="utf-8").read().split('if __name__ == "__main__":\n')[1]
        sys.argv = ["", nom, sys.argv[2]]
        import textwrap
        exec(textwrap.dedent(source), vars(c))  # même encrage et mêmes contrôles que les autres cercles
