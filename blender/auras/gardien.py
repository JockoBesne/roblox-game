"""Aura légendaire « Le Gardien recollé » : héros de manga au corps bleu clair, plaques indigo, brisées puis ressoudées par une lumière rose.
Épaulières = les deux moitiés d'un écu cassé ; rosace de vitrail derrière la tête ; rafale de coups de poing.
Repère Studio : centre du corps du joueur, l'arrière vers +Z ; le gardien regarde vers -Z.
Usage (dans blender/auras) :
  python gardien.py peau                                        images/GardienPeau1.png et GardienLueur1.png
  blender -b --factory-startup -P gardien.py                    objets/Gardien*.mesh, .json et .fbx
L'ombre et les hachures sont dans l'image : sa hauteur suit la lumière (haut = éclairé), sa largeur choisit la matière.
pose(t) et nuage(t) servent à simuler_aura.py ; mêmes formules que anim_gardien.luau."""
import json
import math
import os
import random
import struct
import sys

ICI = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [ICI, os.path.dirname(ICI)]
LARGE, HAUT = 1024, 512
CORPS, PLAQUE, JOINT, ENCRE = (0, 390), (400, 790), (800, 940), (950, 1024)  # colonnes de l'image

# ---------------------------------------------------------------- mouvement
BASE, ROSACE, PANS = (0, 3.42, .95), (0, 1.12, .54), 10
CYCLE, CASSE = 7.0, 2.2  # la rafale ouvre le cycle ; les plaques éclatent à CASSE puis se ressoudent
OS = .86  # longueur du bras et de l'avant-bras
DANS_TORSE = ("Torse", "Tete", "PecD", "PecG", "DosD", "DosG", "EpauleD", "EpauleG")

def doux(x):
    x = min(1, max(0, x))
    return x * x * (3 - 2 * x)

def brise(t, i):
    e = (t - CASSE) % CYCLE
    return doux(e / .12) * (1 - doux((e - .9 - .07 * (i % 10)) / .5))

def poing(t, s):
    """Place du poing dans le repère du torse : garde ouverte, ou rafale."""
    import numpy as np
    e, f = t % CYCLE, 2 * math.pi * t
    garde = np.array([s * 1.86, -.98 + .06 * math.sin(f / 3.3 + s), -.42 + .05 * math.sin(f / 4.7 - s)])
    x = (e * 3 + (.5 if s < 0 else 0)) % 1
    k = doux(x / .3) if x < .3 else 1 - doux((x - .3) / .7)
    arme, frappe = np.array([s * 1.45, -.10, .10]), np.array([s * .55, .12, -1.52])
    r = doux(e / .2) * (1 - doux((e - 1.7) / .4))
    return garde * (1 - r) + (arme * (1 - k) + frappe * k) * r

def segment(a, b, dehors, s):
    """Cadre d'un os : y de a vers b, x vers l'extérieur du corps."""
    import numpy as np
    y = (b - a) / np.linalg.norm(b - a)
    w = dehors - y * (dehors @ y)
    x = s * w / np.linalg.norm(w)
    return a, np.stack([x, y, np.cross(x, y)], 1)

def pose(t):
    """[(nom du maillage, place du centre, axes en colonnes)], points suivis par des particules."""
    import numpy as np
    from marionnettiste import rot
    C = json.load(open(f"{ICI}/objets/Gardien.json"))
    f = 2 * math.pi * t
    R0 = rot("y", .08 * math.sin(f / 6.3)) @ rot("x", -.16 + .03 * math.sin(f / 4.9))
    base = np.array(BASE) + [0, .08 * math.sin(f / 4.3), 0]
    cadres = {}
    for s, l in ((1, "D"), (-1, "G")):
        S, T, dehors = np.array([s * 1.00, .16, .0]), poing(t, s), np.array([s * 1., .15, .7])
        d = np.linalg.norm(T - S)
        n = (T - S) / d
        d = min(d, 2 * OS - .02)
        w = dehors - n * (dehors @ n)
        E = S + n * d / 2 + w / np.linalg.norm(w) * math.sqrt(OS ** 2 - d * d / 4)
        cadres["Bras" + l] = segment(S, E, dehors, s)
        cadres["Avant" + l] = segment(E, S + n * d, dehors, s)
        cadres["Poing" + l] = (S + n * d, cadres["Avant" + l][1])
    o, suivis = [], {}
    for i, nom in enumerate(list(DANS_TORSE) + list(cadres) + ["Pan"] * PANS):
        c = np.array(C[nom])
        if nom == "Pan":
            j = i - 14
            k = brise(t, j)
            R = rot("z", 2 * math.pi * (j / PANS + t / 60))
            p = np.array(ROSACE) + R @ (c + [0, .04 + .04 * math.sin(f / 3.7 + 2.4 * j) + .4 * k, 0])
        elif nom in cadres:
            a, R = cadres[nom]
            p = a + R @ c
        else:
            k = brise(t, i) if i > 1 else 0
            p, R = c + c / max(.01, np.linalg.norm(c)) * .34 * k, rot("x", .5 * k * math.sin(2.1 * i)) @ rot("z", .4 * k * math.cos(1.3 * i))
        o.append((nom, base + R0 @ p, R0 @ R))
        if nom.startswith("Poing"):
            suivis[nom] = o[-1][1]
    suivis["Rosace"] = base + R0 @ np.array(ROSACE)
    return o, suivis

def nuage(t, peau, lueur, serre=70):
    """Points colorés pour l'aperçu (le trait d'encre, une coque retournée, n'y est pas)."""
    import numpy as np
    from dragon import lire
    A, X, K, vus = np.random.default_rng(1), [], [], {}
    jour = np.array([-.35, .8, -.48]) / np.linalg.norm([-.35, .8, -.48])
    for nom, p, R in pose(t)[0]:
        if nom not in vus:
            v, tr = lire(f"{ICI}/objets/Gardien{nom}.mesh")
            vus[nom] = v, tr[v[tr[:, 0], 6] * LARGE < ENCRE[0]]
        v, tr = vus[nom]
        a, b, c = (v[tr[:, i], :3] for i in range(3))
        n = np.maximum(1, np.linalg.norm(np.cross(b - a, c - a), axis=1) / 2 * serre ** 2 * 1.6).astype(int)
        i = np.repeat(np.arange(len(tr)), n)
        a, b = A.random(i.size), A.random(i.size)
        g = a + b > 1
        a[g], b[g] = 1 - a[g], 1 - b[g]
        w = np.stack([1 - a - b, a, b], 1)
        mix = lambda col: sum(w[:, [j]] * col[tr[i, j]] for j in range(3))
        no, uv = mix(v[:, 3:6]) @ R.T, mix(v[:, 6:8])
        y, x = (np.clip(uv[:, 1], 0, .999) * HAUT).astype(int), (np.clip(uv[:, 0], 0, .999) * LARGE).astype(int)
        X.append(mix(v[:, :3]) @ R.T + p)
        K.append(np.clip(peau[y, x] * (.55 + .5 * np.clip(no @ jour, 0, 1) + 1.0 * lueur[y, x])[:, None], 0, 1))
    return np.concatenate(X), np.concatenate(K)

# ---------------------------------------------------------------- peau : dégradé de manga et hachures à l'encre
def peau():
    from PIL import Image, ImageDraw, ImageFilter
    S, A = 3, random.Random(8)
    im, lu = Image.new("RGB", (LARGE * S, HAUT * S), (6, 6, 16)), Image.new("L", (LARGE * S, HAUT * S), 0)
    d, dl = ImageDraw.Draw(im), ImageDraw.Draw(lu)
    TONS = {CORPS: ((0, (244, 252, 255)), (.12, (196, 232, 255)), (.34, (138, 200, 252)), (.56, (92, 150, 232)), (.8, (62, 88, 186)), (1, (34, 36, 112))),
            PLAQUE: ((0, (176, 178, 255)), (.14, (96, 92, 206)), (.36, (56, 48, 150)), (.62, (34, 26, 100)), (.82, (22, 14, 68)), (1, (12, 7, 40))),
            JOINT: ((0, (255, 236, 248)), (.25, (255, 158, 208)), (.55, (246, 84, 164)), (.8, (178, 34, 116)), (1, (96, 14, 70)))}
    for (x0, x1), rampe in TONS.items():
        for y in range(HAUT):
            v = y / HAUT
            (a, p), (b, q) = next((g, h) for g, h in zip(rampe, rampe[1:]) if v <= h[0])
            c = tuple(round(m + (n - m) * (v - a) / (b - a)) for m, n in zip(p, q))
            d.rectangle((x0 * S, y * S, (x1 + 5) * S, (y + 1) * S), fill=c)
            dl.rectangle((x0 * S, y * S, (x1 + 5) * S, (y + 1) * S), fill=round((70 if x0 == CORPS[0] else 60 if x0 == PLAQUE[0] else 150) * (1 - .6 * v)))
    for (x0, x1), encre, debut in ((CORPS, (28, 22, 84), .54), (PLAQUE, (8, 4, 28), .56)):
        for x in range(x0 - 60, x1, 15):  # hachures : fines à la limite de l'ombre, pleines au fond
            y0, x_ = (debut + A.uniform(-.07, .07)) * HAUT, x + A.uniform(-3, 3)
            tri = [(x_, y0), (x_ + 60 + 4.5, HAUT), (x_ + 60 - 4.5, HAUT)]
            tri = [(min(x1, max(x0, a)) * S, b * S) for a, b in tri]
            d.polygon(tri, fill=encre)
    im.filter(ImageFilter.GaussianBlur(S * .5)).resize((LARGE, HAUT), Image.LANCZOS).save(f"{ICI}/images/GardienPeau1.png")
    lu.resize((LARGE, HAUT), Image.LANCZOS).save(f"{ICI}/images/GardienLueur1.png")
    print("peau")

# ---------------------------------------------------------------- maillages (Blender) ; un morceau = (points, triangles, matière)
def muscles(boules, triangles, voxel=.03, lisse=5):
    """Muscles : boules étirées (a, b, rayon a, rayon b) fondues en une peau."""
    import bmesh
    import bpy
    from mathutils import Matrix, Vector
    bm = bmesh.new()
    for a, b, r0, r1 in boules:
        a, b = Vector(a), Vector(b)
        if (b - a).length > 1e-4:
            M = (b - a).to_track_quat("Z", "Y").to_matrix().to_4x4()
            M.translation = (a + b) / 2
            bmesh.ops.create_cone(bm, cap_ends=True, segments=16, radius1=r0, radius2=r1, depth=(b - a).length, matrix=M)
        for p, r in ((a, r0), (b, r1)):
            bmesh.ops.create_icosphere(bm, subdivisions=2, radius=r, matrix=Matrix.Translation(p))
    me = bpy.data.meshes.new("m")
    bm.to_mesh(me)
    ob = bpy.data.objects.new("m", me)
    bpy.context.scene.collection.objects.link(ob)
    for sorte, reglage in (("REMESH", dict(mode="VOXEL", voxel_size=voxel)), ("SMOOTH", dict(factor=.5, iterations=lisse))):
        m = ob.modifiers.new(sorte, sorte)
        for k, v in reglage.items():
            setattr(m, k, v)
    bpy.context.view_layer.update()
    n = len(ob.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh().polygons) * 2
    ob.modifiers.new("DECIMATE", "DECIMATE").ratio = min(1, triangles / n)
    ev = ob.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh()
    ev.calc_loop_triangles()
    o = [tuple(v.co) for v in ev.vertices], [tuple(t.vertices) for t in ev.loop_triangles], CORPS
    bpy.data.objects.remove(ob)
    return o

def dome(contour, haut, place, vers, tete=(0, 1, 0), bord=.87, epais=.05, creux=0.0):
    """Plaque bombée : contour (x, y), bombée vers `vers`, y du contour vers `tete` ; liseré et tranche en or."""
    from mathutils import Vector
    z = Vector(vers).normalized()
    x = Vector(tete).cross(z).normalized()
    y, o = z.cross(x), Vector(place)
    n = len(contour)
    m = sum(p[0] for p in contour) / n, sum(p[1] for p in contour) / n
    P = []
    for r, h in ((1, -epais), (1, 0), (bord, None), (bord * .62, None), (bord * .25, None)):
        for a, b in contour:
            h_ = haut * math.sqrt(1 - r * r) if h is None else h
            a, b = m[0] + (a - m[0]) * r, m[1] + (b - m[1]) * r
            P.append(tuple(o + x * a + y * b + z * (h_ - creux * a * a)))
    P.append(tuple(o + x * m[0] + y * m[1] + z * (haut - creux * m[0] ** 2)))
    P.append(tuple(o + x * m[0] + y * m[1] - z * epais))
    or_, pl = [], []
    for k in range(4):
        for i in range(n):
            a, b, c, e = k * n + i, k * n + (i + 1) % n, (k + 1) * n + (i + 1) % n, (k + 1) * n + i
            (or_ if k < 2 else pl).extend(((a, b, c), (a, c, e)))
    for i in range(n):
        pl.append((4 * n + i, 4 * n + (i + 1) % n, 5 * n)), or_.append(((i + 1) % n, i, 5 * n + 1))
    if sum(contour[i][0] * contour[(i + 1) % n][1] - contour[(i + 1) % n][0] * contour[i][1] for i in range(n)) < 0:
        or_, pl = [t[::-1] for t in or_], [t[::-1] for t in pl]
    return [(P, or_, JOINT), (P, pl, PLAQUE)]

def ovale(l, h, n=12, carre=.75):
    g = lambda v: math.copysign(abs(v) ** carre, v)
    return [(l * g(math.cos(2 * math.pi * k / n)), h * g(math.sin(2 * math.pi * k / n))) for k in range(n)]

ECU = [(-1.02, .78), (-.60, 1.00), (-.02, 1.10), (.14, .70), (-.06, .42), (.20, .06), (.02, -.30), (.16, -.72), (-.02, -1.52), (-.52, -.98), (-.90, -.26), (-1.06, .30)]

def epee():
    """Épée géante de l'emote, brisée en cinq morceaux de lame et une garde. Poignée à l'origine, la lame descend vers -y.
    Acier presque noir, fil clair et ébréché, cassures irrégulières dont la soudure rose reste fine."""
    A, U = random.Random(21), (-1, -.74, -.38, .04, .34, .74, 1)
    # hauteur, pente et dents de chaque cassure : aucune ne ressemble à la précédente
    COUPES = [[-.86] * 7]
    for y, pente, dent in ((-1.85, .34, .20), (-3.30, -.50, .16), (-4.15, .16, .26), (-5.75, .56, .18)):
        COUPES.append([y + pente * u + A.uniform(-dent, dent) for u in U])
    COUPES.append([-7.00, -7.42, -7.95, -8.60, -8.05, -7.30, -6.70])  # pointe effilée, un peu de travers
    large = lambda y: .50 - .012 * (-y - .9) + .10 * math.exp(-((y + .9) / .5) ** 2)
    o = {}
    for k in range(5):
        h, b = COUPES[k], COUPES[k + 1]
        m1, m2 = A.uniform(.25, .42), A.uniform(.55, .8)
        rangs = [h, [y - .035 for y in h], [p + (q - p) * m1 for p, q in zip(h, b)], [p + (q - p) * m2 for p, q in zip(h, b)], [y + .035 for y in b], b]
        coche = [[1, 1], [1, 1], [A.choice((.80, .94, 1)), A.choice((1, .92))], [A.choice((1, .95)), A.choice((.78, 1, .9))], [1, 1], [1, 1]]  # fil ébréché
        def point(l, i, face):
            y, u = rangs[l][i], U[i]
            w = large(y) * (coche[l][0] if i == 0 else coche[l][1] if i == 6 else 1)
            z = (0, .15, .15, .07, .15, .15, 0)[i] * (.2 if k == 4 and l == 5 else 1)
            return u * w * (.55 if k == 4 and l >= 4 else 1), y, face * z
        M = []
        for face in (-1, 1):
            for i in range(6):
                for l in range(5):
                    joint = (l == 0 and k > 0) or (l == 4 and k < 4)
                    q = [point(l, i, face), point(l, i + 1, face), point(l + 1, i + 1, face), point(l + 1, i, face)]
                    M.append((q, [(0, 2, 1), (0, 3, 2)] if face > 0 else [(0, 1, 2), (0, 2, 3)], JOINT if joint else CORPS if i in (0, 5) else PLAQUE))
        for l, sens in ((0, 1), (5, -1)):  # tranches cassées
            for i in range(6):
                q = [point(l, i, -1), point(l, i + 1, -1), point(l, i + 1, 1), point(l, i, 1)]
                M.append((q, [(0, 2, 1), (0, 3, 2)] if sens > 0 else [(0, 1, 2), (0, 2, 3)], JOINT))
        o[f"EpeeLame{k + 1}"] = M
    aile = [(.0, .16), (.50, .14), (.98, -.10), (1.50, -.95), (1.02, -.50), (.70, -.42), (.46, -.50), (.0, -.46)]
    casse = [(.0, .16), (.50, .14), (.84, .00), (.72, -.16), (.88, -.30), (.70, -.42), (.46, -.50), (.0, -.46)]  # l'autre corne est rompue
    G = []
    for z in (-1, 1):
        for c, s_ in ((aile, 1), (casse, -1)):
            G += dome([(z * s_ * x, y) for x, y in c], .10, (0, -.72, z * .10), (0, 0, z), bord=.93, epais=.10)
        G += dome([(.27 * math.sin(a), .27 * math.cos(a)) for a in (math.pi * j / 4 for j in range(8))], .08, (0, -.68, z * .20), (0, 0, z), bord=.80)
    tour = lambda r, y: [(r * math.sin(a), y, r * math.cos(a)) for a in (math.pi * j / 4 for j in range(8))]
    def fut(anneaux, m):
        P = [p for r_, y in anneaux for p in tour(r_, y)]
        G.append((P, [t for a in range(len(anneaux) - 1) for j in range(8) for t in ((a * 8 + j, a * 8 + (j + 1) % 8, a * 8 + 8 + (j + 1) % 8), (a * 8 + j, a * 8 + 8 + (j + 1) % 8, a * 8 + 8 + j))], m))
    fut([(.15, -.60), (.17, .0), (.15, .62)], PLAQUE)
    fut([(.16, .60), (.27, .74), (.20, .92), (.02, 1.45)], PLAQUE)
    return {**o, "EpeeGarde": G}

def pieces():
    """Côté droit (x > 0) et pièces du milieu."""
    deux = lambda L: L + [((-a[0], *a[1:]), (-b[0], *b[1:]), r, q) for a, b, r, q in L]
    torse = muscles(deux([
        ((.25, .02, -.02), (.42, -.10, 0), .40, .38), ((.36, .02, -.26), (.62, .10, -.18), .25, .20),  # cage, pectoraux
        ((.55, -.05, .16), (.34, -.62, .08), .26, .16), ((.30, .10, .24), (.62, .16, .20), .22, .20),  # dorsaux, omoplates
        ((.12, .52, .06), (.86, .22, .02), .16, .20), ((.08, .40, 0), (.07, .74, -.04), .16, .14),  # trapèzes, cou
        ((.13, -.50, -.26), (.13, -.52, -.26), .135, .135), ((.12, -.74, -.22), (.12, -.76, -.22), .125, .125), ((.10, -.96, -.17), (.09, -1.0, -.16), .11, .10),  # abdominaux
        ((.24, -.45, 0), (.10, -1.18, .02), .24, .10)]), 700)
    # tête : crâne, mâchoire ; masque en deux moitiés jointes par l'or, regard étroit, crête rejetée en arrière
    tete = [muscles(deux([((.06, 1.10, .02), (.06, 1.06, .06), .27, .27), ((.08, .84, -.12), (.05, .78, -.20), .16, .10)]), 200, .026, 4)]
    masque = [(.0, .40), (.17, .36), (.27, .20), (.25, .02), (.17, -.06), (.17, -.22), (.07, -.38), (.0, -.40)]
    for s in (1, -1):
        tete += dome([(s * x + s * .012, y) for x, y in masque], .13, (0, 1.05, -.24), (0, .06, -1), bord=.86, creux=.9)
        # orbite sombre puis oeil d'or, dessinés en saillie du masque ; le sourcil descend vers le nez
        # le repère du dome regarde -Z : son x va vers -X du gardien
        for pts, z, m in ((((.025, 1.02), (.250, 1.17), (.262, 1.05), (.075, .955)), -.425, ENCRE), (((.070, 1.030), (.222, 1.118), (.222, 1.062), (.095, .990)), -.445, JOINT)):
            P = [(s * x, y, z + .75 * x * x) for x, y in pts]
            tete.append((P, [(0, 1, 2), (0, 2, 3), (2, 1, 0), (3, 2, 0)][slice(0, 2) if s > 0 else slice(2, 4)], m))
    for x, h, r in ((0, .62, 0), (.15, .46, .28), (-.15, .46, -.28)):  # trois lames de crête
        lame = [(-.10, 0), (.16, .02), (.42, .10), (h + .10, .34), (.30, .26), (.02, .20)]
        P = [(x + r * .12 + c + r * max(0, z) * .5, 1.24 + y - abs(x) * .5, z - .08) for c in (-.045, .045) for z, y in lame]
        n = len(lame)
        F = [(0, i + 1, i) for i in range(1, n - 1)] + [(n, n + i, n + i + 1) for i in range(1, n - 1)] + [t for i in range(n) for t in ((i, (i + 1) % n, n + (i + 1) % n), (i, n + (i + 1) % n, n + i))]
        tete.append((P, [t[::-1] for t in F], JOINT))
    # rosace fendue au milieu de la poitrine : une moitié par côté, rayons en relief
    demi = [(-.40 * math.sin(math.radians(q)), .40 * math.cos(math.radians(q))) for q in range(0, 181, 20)]
    pec = dome([(x - .015, y) for x, y in demi], .07, (0, .0, -.50), (0, .08, -1), bord=.86, creux=.5)
    for q in (30, 70, 110, 150):
        x, y = math.sin(math.radians(q)), math.cos(math.radians(q))
        ray = [(-x * .13 - y * .02, y * .13 - x * .02), (-x * .13 + y * .02, y * .13 + x * .02), (-x * .33 + y * .035, y * .33 + x * .035), (-x * .33 - y * .035, y * .33 - x * .035)]
        pec += [(p_, f, JOINT) for p_, f, _ in dome(ray, .03, (0, .0, -.565), (0, .08, -1), epais=.02, creux=.5)]
    dos = dome([(.33, .30), (.05, .36), (-.27, .22), (-.33, -.02), (-.16, -.36), (.10, -.56), (.28, -.30), (.24, 0)], .12, (.40, .02, .40), (.18, .10, 1), creux=.15)
    epaule = dome([(-x * .66 - .28, y * .60) for x, y in ECU], .30, (1.16, .30, .02), (.80, .62, .10), (-.62, .80, 0), bord=.84)
    bras = [muscles([((0, 0, 0), (.05, .22, 0), .31, .31), ((.01, .36, .13), (0, .56, .11), .215, .18), ((0, .34, -.14), (0, .60, -.11), .215, .16), ((0, .6, 0), (0, .86, 0), .165, .15)], 260)]
    bras += dome(ovale(.17, .25), .10, (.20, .52, 0), (1, 0, 0))
    avant = [muscles([((0, 0, 0), (.05, .22, .07), .16, .22), ((-.03, .20, -.07), (0, .60, 0), .22, .15), ((0, .6, 0), (0, .84, 0), .15, .145)], 200)]
    avant += dome([(-.19, .34), (0, .42), (.19, .34), (.21, 0), (.12, -.30), (0, -.38), (-.12, -.30), (-.21, 0)], .12, (.17, .44, -.01), (1, 0, -.1))
    # poing : paume, quatre doigts repliés, pouce ; plaque sur les phalanges
    doigts = [((-.12 + .02, .30, x), (.13, .33, x), .078, .082) for x in (-.165, -.055, .055, .165)] + [((-.13, .30, x), (-.15, .16, x), .07, .06) for x in (-.165, -.055, .055, .165)]
    main_ = [muscles([((.02, .02, 0), (.03, .20, 0), .13, .17), ((.03, .18, -.09), (.03, .18, .09), .16, .16), ((-.02, .12, .22), (-.19, .24, .10), .08, .07)] + doigts, 360, .022, 3)]
    G = 1.32
    main_ = [([(x * G, y * G, z * G) for x, y, z in main_[0][0]], *main_[0][1:])]
    main_ += dome([(-.27, .08), (-.13, .13), (.13, .13), (.27, .08), (.23, -.12), (0, -.19), (-.23, -.12)], .08, (.25, .27, 0), (1, .15, 0))
    a = math.radians(180 / PANS - 2.2)
    P = lambda r, k: (r * math.sin(a * k), r * math.cos(a * k))
    c = [P(.86, 1), P(.86, -1), P(1.24, -1), P(1.42, 0), P(1.24, 1)]
    pan = dome(c, .05, (0, 0, .02), (0, 0, 1), bord=.80, epais=.02) + dome([(-x, y) for x, y in c], .05, (0, 0, -.02), (0, 0, -1), bord=.80, epais=.02)
    pan = [(p, f, CORPS if m is PLAQUE else m) for p, f, m in pan]  # vitrail bleu clair
    return {"Torse": [torse], "Tete": tete, "Pan": pan, **epee()}, {"Pec": pec, "Dos": dos, "Epaule": epaule, "Bras": bras, "Avant": avant, "Poing": main_}

def fabriquer():
    import bpy
    import numpy as np
    import relief
    bpy.ops.wm.read_factory_settings(use_empty=True)
    centres, triangles, objets = {}, {}, []

    def finir(nom, morceaux, miroir=False):
        V, F = [], []
        for P, T, m in morceaux:
            utiles = sorted({k for t in T for k in t})
            rang = {k: i for i, k in enumerate(utiles)}
            P = np.array([P[k] for k in utiles], float)
            T = np.array([[rang[k] for k in t] for t in T])
            if miroir:
                P[:, 0] *= -1
                T = T[:, ::-1]
            c = np.cross(P[T[:, 1]] - P[T[:, 0]], P[T[:, 2]] - P[T[:, 0]])
            garde = np.linalg.norm(c, axis=1) > 1e-8
            T, c = T[garde], c[garde]
            n = np.zeros_like(P)
            for i in range(3):
                np.add.at(n, T[:, i], c)
            n /= np.linalg.norm(n, axis=1, keepdims=True) + 1e-12
            jour = n @ (np.array([-.30, .86, .20]) / np.linalg.norm([-.30, .86, .20]))
            creux = np.zeros(len(P))
            if m is CORPS and nom != "Pan" and not nom.startswith("Epee"):  # le creux entre deux muscles s'assombrit, comme un trait de plume
                som, nb = np.zeros_like(P), np.zeros(len(P))
                for a, b in ((0, 1), (1, 2), (2, 0)):
                    np.add.at(som, T[:, a], P[T[:, b]]), np.add.at(nb, T[:, a], 1)
                creux = np.einsum("ij,ij->i", som / np.maximum(nb, 1)[:, None] - P, n) / .02
                creux = np.clip(creux, -.35, 1)
            v = np.clip(.44 - .56 * jour + .45 * creux, .01, .985)
            if nom.startswith("Epee"):  # acier presque noir ; le fil accroche la lumière
                v = np.clip(v + (.34 if m is PLAQUE else .10 if m is JOINT else -.12), .01, .985)
            large = m[1] - m[0]
            u = np.clip(m[0] + large * (.5 + .30 * (P[:, 0] + P[:, 2] + .4 * P[:, 1] - (P[:, 0] + P[:, 2] + .4 * P[:, 1]).mean())), m[0] + 3, m[1] - 3)
            k = len(V)
            V += [(*p, *q, a / LARGE, b) for p, q, a, b in zip(P, n, u, v)]
            F += [tuple(int(x) + k for x in t) for t in T]
            if m is not ENCRE and not (nom == "Tete" and len(P) < 5):  # trait d'encre : coque gonflée et retournée
                k = len(V)
                V += [(*(p + q * .026), *-q, sum(ENCRE) / 2 / LARGE, .5) for p, q in zip(P, n)]
                F += [tuple(int(x) + k for x in t[::-1]) for t in T]
        V = np.array(V, np.float32)
        c = (V[:, :3].min(0) + V[:, :3].max(0)) / 2
        V[:, :3] -= c
        with open(f"{ICI}/objets/Gardien{nom}.mesh", "wb") as s:
            s.write(b"version 2.00\n" + struct.pack("<HBBII", 12, 40, 12, len(V), len(F)))
            s.write(b"".join(struct.pack("<8f4b4B", *v, 0, 0, 0, 127, 255, 255, 255, 255) for v in V) + np.array(F, "<u4").tobytes())
        centres[nom], triangles[nom] = [round(float(x), 4) for x in c], len(F)
        me = bpy.data.meshes.new(f"Gardien{nom}")  # pour la publication (Studio X, Y, Z = Blender -X, Z, Y)
        tourne = lambda q: (-float(q[0]), float(q[2]), float(q[1]))
        me.from_pydata([tourne(v) for v in V], [], F)
        me.shade_smooth()
        me.normals_split_custom_set_from_vertices([tourne(v[3:6]) for v in V])
        uv = me.uv_layers.new()
        for l in me.loops:
            uv.data[l.index].uv = (float(V[l.vertex_index][6]), 1 - float(V[l.vertex_index][7]))
        objets.append(bpy.data.objects.new(f"Gardien{nom}", me))
        bpy.context.scene.collection.objects.link(objets[-1])

    milieu, cotes = pieces()
    for nom, m in milieu.items():
        finir(nom, m)
    for nom, m in cotes.items():
        finir(nom + "D", m), finir(nom + "G", m, True)
    json.dump(centres, open(f"{ICI}/objets/Gardien.json", "w"))
    total = sum(v for n, v in triangles.items() if not n.startswith("Epee")) + (PANS - 1) * triangles["Pan"]
    print(triangles, "au total", total, "triangles,", len(DANS_TORSE) + 6 + PANS, "pièces")
    relief.export(objets, f"{ICI}/objets/Gardien.fbx")
    voir()
    assert total < 10500, "trop lourd pour un téléphone"

def voir():
    """Contrôle : le gardien seul, trait d'encre compris, de face, de dos et en pleine rafale (apercu/gardien_seul.png)."""
    import bpy
    import numpy as np
    from mathutils import Matrix, Vector
    sc = bpy.context.scene
    mat = bpy.data.materials.new("m")
    mat.use_nodes, mat.use_backface_culling = True, True
    N = mat.node_tree
    N.nodes.clear()
    tex, em, geo, mel, vide, out = (N.nodes.new(k) for k in ("ShaderNodeTexImage", "ShaderNodeEmission", "ShaderNodeNewGeometry", "ShaderNodeMixShader", "ShaderNodeBsdfTransparent", "ShaderNodeOutputMaterial"))
    tex.image = bpy.data.images.load(f"{ICI}/images/GardienPeau1.png")
    N.links.new(tex.outputs[0], em.inputs[0]), N.links.new(geo.outputs["Backfacing"], mel.inputs[0])
    N.links.new(em.outputs[0], mel.inputs[1]), N.links.new(vide.outputs[0], mel.inputs[2]), N.links.new(mel.outputs[0], out.inputs[0])
    modeles = {o.name.removeprefix("Gardien"): o.data for o in bpy.data.objects}
    for o in list(bpy.data.objects):
        bpy.data.objects.remove(o)
    for me in modeles.values():
        me.materials.clear(), me.materials.append(mat)
    B = np.array([[-1, 0, 0], [0, 0, 1], [0, 1, 0]], float)
    for k, (t, tour) in enumerate(((5.5, 0), (5.5, 180), (5.5, 50), (.77, 30))):
        for nom, p, R in pose(t)[0]:
            o = bpy.data.objects.new(nom, modeles[nom])
            M = Matrix((B @ R @ B.T).tolist()).to_4x4()
            M.translation = Vector((B @ (p - np.array(BASE))).tolist())
            o.matrix_world = Matrix.Translation((k * 5.2, 0, 0)) @ Matrix.Rotation(math.radians(tour), 4, "Z") @ M
            sc.collection.objects.link(o)
    C = json.load(open(f"{ICI}/objets/Gardien.json"))
    for k, ecart in enumerate((.0, .30)):  # l'épée de l'emote, entière puis en morceaux
        for i, nom in enumerate(n for n in C if n.startswith("Epee")):
            o = bpy.data.objects.new(nom, modeles[nom])
            x, y, z = C[nom]
            o.matrix_world = Matrix.Translation((21 + 3.0 * k - x, -z, (y - (i * ecart if i < 5 else -ecart)) * .72 + 2.4)) @ Matrix.Scale(.72, 4)
            sc.collection.objects.link(o)
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    cam.data.type, cam.data.ortho_scale = "ORTHO", 31
    cam.location, cam.rotation_euler = (12, -30, 3.0), (math.radians(84), 0, 0)
    sc.collection.objects.link(cam)
    sc.camera = cam
    w = bpy.data.worlds.new("w")
    w.use_nodes = True
    w.node_tree.nodes["Background"].inputs[0].default_value = (.32, .36, .42, 1)
    sc.world = w
    sc.render.engine, sc.cycles.samples, sc.cycles.device = "CYCLES", 12, "CPU"
    sc.view_settings.view_transform = "Standard"
    sc.render.resolution_x, sc.render.resolution_y = 2000, 560
    sc.render.filepath = f"{ICI}/apercu/gardien_seul.png"
    bpy.ops.render.render(write_still=True)

if __name__ == "__main__":
    peau() if sys.argv[1:] == ["peau"] else fabriquer()
