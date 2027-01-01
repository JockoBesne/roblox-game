"""Images rendues en 3D pour les figures épiques Valkyrie et Matador (planches 4x4 de 2048, 16 étapes jouées une fois).
  AilesAcier1   une paire d'ailes en lames d'acier s'ouvre, puis les plumes s'envolent
  Taureau1      un taureau de braise et de charbon charge vers nous, puis part en fumée
  PlumeAcier1   quatre plumes d'acier seules (planche 2x2 de 1024)
  CapeSang1     la cape de matador tourne une fois en éventail, doublure d'or
Usage : blender -b --factory-startup -P art/figures/rendus.py -- Nom dossier [étape...]   puis   python art/figures/rendus.py Nom dossier"""
import math
import os
import random
import sys

ICI = os.path.dirname(os.path.abspath(__file__))
sin, cos, pi = math.sin, math.cos, math.pi
CASE = 512
doux = lambda a, b, x: (lambda t: t * t * (3 - 2 * t))(min(1, max(0, (x - a) / (b - a))))


def monter(nom, dossier):
    import numpy as np
    from PIL import Image
    n = FAIRE[nom].cote if hasattr(FAIRE[nom], "cote") else 4
    planche = Image.new("RGBA", (CASE * n, CASE * n))
    for k in range(n * n):
        im = Image.open(f"{dossier}/{nom}_{k:02}.png").convert("RGBA").resize((CASE, CASE), Image.LANCZOS)
        a = np.array(im)
        bord = max(a[0, :, 3].max(), a[-1, :, 3].max(), a[:, 0, 3].max(), a[:, -1, 3].max())
        assert bord < 12, f"{nom} étape {k} touche le bord ({bord})"
        planche.paste(im, (k % n * CASE, k // n * CASE))
    planche.save(f"{ICI}/images/{nom}.png", optimize=True)


# ---------------------------------------------------------------- Blender
def scene(lampes, echelle=2.6, haut=0, passes=20):
    import bpy
    from mathutils import Vector as V
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    cam = bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam"))
    sc.collection.objects.link(cam)
    cam.location, cam.rotation_euler, cam.data.type, cam.data.ortho_scale = (0, -9, haut), (pi / 2, 0, 0), "ORTHO", echelle
    sc.camera = cam
    for lieu, e, c, t in lampes:
        o = bpy.data.objects.new("L", bpy.data.lights.new("L", "AREA"))
        o.data.energy, o.data.size, o.data.color, o.location = e, t, c, lieu
        o.rotation_euler = (-V(lieu)).to_track_quat("-Z", "Y").to_euler()
        sc.collection.objects.link(o)
    sc.world = bpy.data.worlds.new("W")
    sc.render.engine, sc.cycles.samples, sc.cycles.use_denoising, sc.cycles.max_bounces = "CYCLES", passes, True, 4
    q = bpy.context.preferences.addons["cycles"].preferences
    try:
        q.compute_device_type = "OPTIX"
        q.get_devices()
        for d in q.devices:
            d.use = d.type == "OPTIX"
        sc.cycles.device = "GPU"
    except TypeError:
        pass
    sc.render.resolution_x = sc.render.resolution_y = CASE * 3 // 2
    sc.render.film_transparent, sc.view_settings.view_transform = True, "Standard"
    sc.render.image_settings.file_format, sc.render.image_settings.color_mode = "PNG", "RGBA"
    return sc


def matiere(nom, c, rug=.4, metal=0., lueur=0., cl=None):
    import bpy
    m = bpy.data.materials.new(nom)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value, b.inputs["Roughness"].default_value, b.inputs["Metallic"].default_value = (*c, 1), rug, metal
    b.inputs["Emission Color"].default_value, b.inputs["Emission Strength"].default_value = (*(cl or c), 1), lueur
    return m


def objet(v, f, mats, choix=None, lisse=False):
    import bpy
    g = bpy.data.meshes.new("m")
    g.from_pydata([tuple(p) for p in v], [], f)
    for m in mats if isinstance(mats, (list, tuple)) else [mats]:
        g.materials.append(m)
    if choix:
        g.polygons.foreach_set("material_index", choix)
    if lisse:
        g.shade_smooth()
    o = bpy.data.objects.new("m", g)
    bpy.context.scene.collection.objects.link(o)
    return o


def vider():
    import bpy
    for o in [o for o in bpy.data.objects if o.type == "MESH"]:
        bpy.data.objects.remove(o)


def rendre(sc, chemin):
    import bpy
    sc.render.filepath = chemin
    bpy.ops.render.render(write_still=True)


def ailes(sc, k):
    """k = 0 à 15 : repliées, grandes ouvertes (5 à 10), puis les plumes se détachent."""
    if k == 0 or not hasattr(ailes, "m"):
        ailes.m = matiere("Acier", (.62, .70, .80), .26, .85), matiere("Sombre", (.10, .14, .20), .35, .9), matiere("Fil", (.75, .9, 1), .3, 0, 2.6, (.55, .82, 1)), matiere("Or", (.95, .62, .20), .28, .95)
    acier, sombre, fil, or_ = ailes.m
    ouvre = doux(-1.5, 5, k) + .05 * sin(max(0, k - 5) * .8) * (k < 12)
    part = max(0, (k - 10.5) / 4.5)
    R = random.Random(4)

    def plume(base, angle, L, l, y, mats, cote, i):
        """Lame à deux pans, arête au milieu, pointe en biseau, un tranchant de lumière."""
        d, n = (cos(angle), sin(angle)), (-sin(angle), cos(angle))
        prof = [(0, .30), (.10, .72), (.45, 1), (.74, .92), (.90, .52), (1, .02)]
        vol = part * (.35 + .75 * R.random())
        tourne, saute = part * R.uniform(-.9, .9), part * R.uniform(.05, .35)
        L, l = L * (1 - .45 * part), l * (1 - .55 * part)
        v, f, ch = [], [], []
        for t, w in prof:
            courbe = -.05 * t * t * L  # la plume se cambre
            for s, h in ((-1, 0), (-.80, .012), (0, .05), (1, 0)):
                a, b = t * L, w * l * s * (1 if s < 0 else .85) + courbe
                v.append((base[0] + d[0] * a + n[0] * b, y - h - vol * .2, base[1] + d[1] * a + n[1] * b))
        for r in range(len(prof) - 1):
            for q in range(3):
                f.append((r * 4 + q, r * 4 + q + 1, r * 4 + q + 5, r * 4 + q + 4))
                ch.append(1 if q == 0 else 0)
        cx, cz = base[0] + d[0] * L * .5, base[1] + d[1] * L * .5
        sortie = []
        for x, yy, z in v:
            x, z = x - cx, z - cz
            x, z = x * cos(tourne) - z * sin(tourne), x * sin(tourne) + z * cos(tourne)
            sortie.append((cote * (x + cx + d[0] * vol * .30 + .02), yy, z + cz + d[1] * vol * .30 + saute * .6))
        objet(sortie, f if cote > 0 else [q[::-1] for q in f], mats, ch)

    for cote in (1, -1):
        # l'os de l'aile : épaule, coude, poignet, bout ; replié le long du corps ou grand ouvert
        m = lambda a, b: a + (b - a) * ouvre
        epaule = (.14, .10)
        coude = (m(.24, .42), m(.40, .50))
        poignet = (m(.34, .80), m(.62, .66))
        ligne = [epaule, coude, poignet]

        def sur(t):
            i = 0 if t < .5 else 1
            u = t * 2 - i
            a, b = ligne[i], ligne[i + 1]
            return a[0] + (b[0] - a[0]) * u, a[1] + (b[1] - a[1]) * u
        rad = math.radians
        for i in range(10):  # rémiges du bout, en éventail
            t = i / 9
            a = rad(m(-78 - 6 * t, 58 - 98 * t))
            b = sur(1 - .10 * t)
            plume(b, a, m(.62, (.62 + .20 * sin(pi * min(1, t * 1.3 + .25)))), .058, .10 + .012 * i, (acier, fil), cote, i)
        for i in range(9):  # rémiges du bras
            t = i / 8
            a = rad(m(-84, -44 - 38 * t))
            plume(sur(.88 - .80 * t), a, m(.56, .80 - .26 * t), .060, .22 + .012 * i, (acier, fil), cote, i)
        for i in range(12):  # couvertures, deux rangs plus courts
            t = i / 11
            plume(sur(.98 - .92 * t), rad(m(-76, 22 - 98 * t)), m(.34, .40 - .10 * t), .054, -.02 + .006 * i, (acier, fil), cote, i)
        for i in range(12):
            t = i / 11
            plume(sur(1 - .94 * t), rad(m(-70, 34 - 100 * t)), m(.18, .21), .046, -.12 + .004 * i, (sombre, or_), cote, i)
        # l'arête d'or qui tient les plumes
        if part < .5:
            v, f = [], []
            N = 14
            for i in range(N + 1):
                t = i / N
                x, z = sur(t)
                r = .045 * (1 - .55 * t) * (1 - part * 1.6)
                for j in range(6):
                    q = j / 6 * 2 * pi
                    v.append((cote * (x + r * .5 * cos(q)), -.17 + r * sin(q), z + r * cos(q) + .02))
            for i in range(N):
                for j in range(6):
                    f.append((i * 6 + j, i * 6 + (j + 1) % 6, (i + 1) * 6 + (j + 1) % 6, (i + 1) * 6 + j))
            objet(v, f, or_, lisse=True)


ailes.cadre = 3.35, .62
ailes.lampes = (((-2.5, -5, 4), 420, (1, .97, .92), 1.6), ((3, -4, 1), 160, (.6, .8, 1), 2), ((0, 3, 4), 500, (.6, .82, 1), 2), ((0, -6, -3), 60, (.9, .9, 1), 3))


def plumes(sc, k):
    acier, sombre, fil, or_ = matiere("Acier", (.62, .70, .80), .26, .85), matiere("Sombre", (.10, .14, .20), .35, .9), matiere("Fil", (.75, .9, 1), .3, 0, 2.2, (.55, .82, 1)), matiere("Or", (.95, .62, .20), .28, .95)
    R = random.Random(k + 2)
    N, L, l, cambre = 26, 2.05, .27 + .05 * R.random(), R.uniform(-.35, .35)
    v, f, ch = [], [], []
    entaille = [R.randint(8, 21) for _ in range(3)]
    for i in range(N + 1):
        t = i / N
        w = l * (sin(pi * min(1, t * .9 + .1) ** .8)) ** .7 * (1 if t < .97 else .3)
        x0, z = cambre * (t - .5) ** 2 * 1.6, (t - .5) * L
        for s, h, g in ((-1, 0, 0), (-.86, .02, 0), (-.10, .05, 0), (0, .12, 0), (.10, .05, 0), (1, 0, 0)):
            cran = .62 if i in entaille and abs(s) > .8 else 1  # quelques barbes cassées
            v.append((x0 + s * w * cran, -h + .10 * sin(t * 3) * abs(s), z - abs(s) * w * .8))
    for i in range(N):
        for q in range(5):
            f.append((i * 6 + q, i * 6 + q + 1, i * 6 + q + 7, i * 6 + q + 6))
            ch.append(2 if q == 0 else 3 if q in (2, 3) else 0)
    o = objet(v, f, (acier, sombre, fil, or_), ch)
    o.rotation_euler = (0, .5 - .35 * k, .3 * (k - 1.5))


plumes.cote, plumes.lampes = 2, ailes.lampes


def cape(sc, k):
    """Une nappe en éventail, accrochée à la main au centre, qui balaie un tour ; plis du tissu, envers doré."""
    if not hasattr(cape, "m"):
        rouge, or_ = (.30, .002, .010), (.85, .50, .10)
        cape.m = matiere("Drap", rouge, .62, 0, .04, (.6, 0, .02)), matiere("Doublure", or_, .42, .35, .08), matiere("Galon", (1, .72, .25), .25, .9, .15)
    t = k / 15
    tete = -2.1 + 7.6 * (1 - (1 - min(1, t * 1.05)) ** 1.7)
    longueur = 3.3 * doux(-.12, .30, t) * (1 - .82 * doux(.55, 1, t)) + .02
    ouvert = doux(-.10, .30, t) * (1 - .22 * doux(.65, 1, t))
    NA, NR = 150, 34
    v = []
    for i in range(NA + 1):
        u = i / NA
        a = tete - longueur * (1 - u)
        for j in range(NR + 1):
            r = j / NR
            pli = (1 - abs(sin(u * 19 + 1.6 * r + t * 5)) ** .7 * 2) * .62 + sin(u * 23 - 3 * r - t * 7) * .38
            traine = (1 - u)
            R_ = (.17 + (.90 + .055 * pli * r - .16 * traine ** 2) * r) * ouvert
            aa = a - .55 * r * r + .05 * pli * r  # le bord extérieur est en retard sur la main
            y = -.36 * pli * r ** 1.1 * (.45 + .4 * traine) + .28 * sin(a * 1 + .6) * r
            v.append((R_ * cos(aa), y, R_ * sin(aa) * .94))
    f, ch = [], []
    for i in range(NA):
        for j in range(NR):
            f.append((i * (NR + 1) + j, (i + 1) * (NR + 1) + j, (i + 1) * (NR + 1) + j + 1, i * (NR + 1) + j + 1))
            ch.append(1 if j >= NR - 2 or j == 0 else 0)
    o = objet(v, f, (cape.m[0], cape.m[2]), ch, True)
    e = o.modifiers.new("e", "SOLIDIFY")
    e.thickness, e.material_offset, e.offset = .012, 0, -1


cape.lampes = (((-3, -5, 4), 460, (1, .93, .85), .9), ((3.5, -3, -1), 130, (1, .45, .35), 1.2), ((1, 4, 3), 300, (1, .6, .4), 1.5))


GROS, BAISSE = 1.30, -.10


class Tete:
    """Dessine dans le champ c, mais 1,3 fois plus gros autour de la nuque."""
    def __init__(s, c):
        s.c = c

    @staticmethod
    def ou(p):
        return p[0] * GROS, (p[1] + .30) * GROS - .36, p[2] * GROS + BAISSE

    def os(s, a, b, ra, rb, k=.03, **q):
        s.c.os(s.ou(a), s.ou(b), ra * GROS, rb * GROS, k, **q)

    def boule(s, p, r, k=.03, **q):
        s.c.boule(s.ou(p), [x * GROS for x in r], k, **q)


def taureau(sc, k):
    """Tête basse, cornes en avant, vu de face ; le corps est du charbon fendu de braise."""
    import bpy
    import numpy as np
    if not hasattr(taureau, "corps"):
        sys.path.insert(0, ICI)
        from volumes import Champ
        c = Champ((-1.25, -1.25, -1.15), (1.25, 1.3, 1.05), .014)
        P = lambda a, b, ra, rb, q=.05, **z: [c.os((s * a[0], a[1], a[2]), (s * b[0], b[1], b[2]), ra, rb, q, **z) for s in (1, -1)]
        B = lambda p, r, q=.05, **z: [c.boule((s * p[0], p[1], p[2]), r, q, **z) for s in (1, -1)]
        # garrot énorme, épaules, poitrail
        c.boule((0, .60, .36), (.42, .60, .42), .1)
        c.boule((0, .22, .20), (.33, .42, .34), .12)
        B((.42, .42, .04), (.22, .36, .42), .07)
        B((.24, .24, .46), (.16, .34, .20), .06)
        c.boule((0, .30, -.30), (.42, .34, .36), .12)
        # pattes avant lancées
        P((.44, .30, -.30), (.52, .02, -.62), .15, .095, .06), P((.52, .02, -.62), (.47, .16, -.92), .10, .065, .04), P((.47, .14, -.93), (.47, .02, -1.02), .10, .115, .03)
        c = Tete(c)
        P = lambda a, b, ra, rb, q=.05, **z: [c.os((s * a[0], a[1], a[2]), (s * b[0], b[1], b[2]), ra, rb, q, **z) for s in (1, -1)]
        B = lambda p, r, q=.05, **z: [c.boule((s * p[0], p[1], p[2]), r, q, **z) for s in (1, -1)]
        # crâne : front large, chanfrein, mufle
        c.boule((0, -.30, .02), (.27, .24, .23), .06)
        c.os((0, -.38, -.04), (0, -.60, -.42), .20, .145, .07, plat=((0, .5, -.4), 1.05))
        c.boule((0, -.63, -.46), (.175, .13, .125), .05)
        P((.10, -.34, .16), (.30, -.32, .17), .10, .075, .05)  # chignon et base des cornes
        P((.16, -.47, .03), (.235, -.36, .10), .055, .05, .03)  # arcade lourde
        B((.165, -.42, -.13), (.07, .10, .12), .05)  # joue
        # creux : orbites, naseaux, bouche
        B((.185, -.505, -.035), (.055, .06, .032), .015, creuse=True)
        B((.085, -.745, -.45), (.045, .06, .034), .012, creuse=True)
        c.os((-.13, -.74, -.545), (.13, -.74, -.545), .012, .012, .015, creuse=True)
        for i in range(5):  # rides du front
            c.os((-.12 + .01 * i, -.50 - .035 * i, .06 - .055 * i), (.12 - .01 * i, -.50 - .035 * i, .06 - .055 * i), .008, .008, .012, creuse=True)
        P((.27, -.26, .06), (.50, -.16, -.03), .055, .03, .03, plat=((0, 1, .3), 1.6))  # oreilles
        c = c.c
        c.grain(.012, .20, 3)
        c.grain(.006, .05, 5)
        taureau.corps = c.maille()
        d = Champ((-1.25, -1.3, -.3), (1.25, .5, 1.05), .012)
        for s in (1, -1):  # les cornes : vers l'extérieur, puis en avant et vers le haut
            pts, ray = [], []
            for i in range(17):
                t = i / 16
                a = t * 2.05
                pts.append(Tete.ou((s * (.25 + .46 * sin(a * .86)), -.32 - .40 * t ** 1.5, .18 - .03 * sin(t * 3) + .44 * t ** 2.1)))
                ray.append(.118 * (1 - t) ** .75 + .006)
            d.chaine(pts, ray, .02)
        d.grain(.002, .04, 2)
        taureau.cornes = d.maille()
        n = bpy.data.materials.new("Charbon")
        n.use_nodes = True
        a, b = n.node_tree, n.node_tree.nodes["Principled BSDF"]
        b.inputs["Base Color"].default_value, b.inputs["Roughness"].default_value, b.inputs["Metallic"].default_value = (.012, .009, .010, 1), .42, .15
        co, vo, bruit, ra, re = (a.nodes.new("ShaderNode" + x) for x in ("NewGeometry", "TexVoronoi", "TexNoise", "ValToRGB", "Mix"))
        re.data_type = "VECTOR"
        re.inputs[0].default_value = .16
        bruit.inputs["Scale"].default_value = 5
        a.links.new(co.outputs["Position"], bruit.inputs["Vector"])
        a.links.new(co.outputs["Position"], re.inputs[4])
        a.links.new(bruit.outputs["Color"], re.inputs[5])
        a.links.new(re.outputs[1], vo.inputs["Vector"])
        vo.feature, vo.inputs["Scale"].default_value = "DISTANCE_TO_EDGE", 5
        ra.color_ramp.elements[0].position, ra.color_ramp.elements[0].color = 0, (1, .16, .02, 1)
        ra.color_ramp.elements[1].position, ra.color_ramp.elements[1].color = .035, (0, 0, 0, 1)
        a.links.new(vo.outputs["Distance"], ra.inputs[0])
        # la braise ne perce que par endroits
        zone, seuil = a.nodes.new("ShaderNodeTexNoise"), a.nodes.new("ShaderNodeValToRGB")
        zone.inputs["Scale"].default_value = 2.1
        seuil.color_ramp.elements[0].position, seuil.color_ramp.elements[1].position = .53, .66
        a.links.new(co.outputs["Position"], zone.inputs["Vector"])
        a.links.new(zone.outputs[0], seuil.inputs[0])
        fois = a.nodes.new("ShaderNodeMath")
        fois.operation, fois.inputs[1].default_value = "MULTIPLY", 3.2
        a.links.new(seuil.outputs[0], fois.inputs[0])
        a.links.new(ra.outputs[0], b.inputs["Emission Color"])
        a.links.new(fois.outputs[0], b.inputs["Emission Strength"])
        h = matiere("Corne", (.80, .70, .55), .3)
        x = h.node_tree
        g, sx, rr = (x.nodes.new("ShaderNode" + y) for y in ("NewGeometry", "SeparateXYZ", "ValToRGB"))
        rr.color_ramp.elements[0].position, rr.color_ramp.elements[0].color = .12, (.62, .52, .38, 1)
        rr.color_ramp.elements[1].position, rr.color_ramp.elements[1].color = .42, (.012, .010, .010, 1)
        x.links.new(g.outputs["Position"], sx.inputs[0]), x.links.new(sx.outputs[2], rr.inputs[0])
        x.links.new(rr.outputs[0], x.nodes["Principled BSDF"].inputs["Base Color"])
        taureau.m = n, h, matiere("Oeil", (1, .05, .01), .3, 0, 14, (1, .10, .02)), matiere("Or", (1, .62, .18), .22, 1, .1)
    noir, corne, oeil, or_ = taureau.m
    t = k / 15
    ech = .60 + .32 * doux(-.1, .55, t) + .10 * max(0, t - .55)
    balance, plonge = .05 * sin(t * 9), -.06 * sin(t * 9 + 1)
    place = lambda P: np.c_[P[:, 0] * cos(balance) - P[:, 2] * sin(balance), P[:, 1], P[:, 0] * sin(balance) + P[:, 2] * cos(balance) + plonge] * ech + np.array((0, 0, -.03))
    for (P, F), m in ((taureau.corps, noir), (taureau.cornes, corne)):
        objet(place(P), F.tolist(), m, lisse=True)
    for s in (1, -1):
        for dx in (0, .022, -.022):
            bpy.ops.mesh.primitive_uv_sphere_add(radius=1, segments=16, ring_count=8)
            o = bpy.context.object
            q = place(np.array([Tete.ou((s * (.172 + dx), -.500, -.034 + dx * .55))]))[0]
            o.location, o.scale = q, (.028 * ech, .02 * ech, .014 * ech)
            o.data.materials.append(oeil)
    bpy.ops.mesh.primitive_torus_add(major_radius=.115 * ech, minor_radius=.017 * ech, major_segments=40, minor_segments=10)
    o = bpy.context.object
    o.location, o.rotation_euler = place(np.array([Tete.ou((0, -.79, -.555))]))[0], (pi / 2 - .35, balance, 0)
    o.data.materials.append(or_)


taureau.lampes = (((-3.4, 1.8, 2.4), 760, (1, .16, .08), 1.2), ((3.4, 1.8, 2.4), 760, (1, .16, .08), 1.2), ((-.6, -4.5, 5), 260, (1, .80, .62), 1.2), ((0, -5, -4), 40, (1, .3, .12), 2))
FAIRE = {"AilesAcier1": ailes, "PlumeAcier1": plumes, "CapeSang1": cape, "Taureau1": taureau}

if __name__ == "__main__":
    if "bpy" in sys.modules or "--" in sys.argv:
        nom, dossier, *etapes = sys.argv[sys.argv.index("--") + 1:]
        f = FAIRE[nom]
        sc = scene(f.lampes, *getattr(f, "cadre", ()))
        for k in map(int, etapes or range(getattr(f, "cote", 4) ** 2)):
            vider()
            f(sc, k)
            rendre(sc, f"{dossier}/{nom}_{k:02}.png")
    else:
        monter(*sys.argv[1:3])
