"""Dragon de jade de l'aura légendaire « Dragon de jade » (la carpe koï qui a remonté la cascade) : peau d'écailles, tête, corps
en anneaux articulés, pattes, queue de carpe. Un seul maillage par pièce, une seule image pour tout, plus une image de lueur.
Repère : 1 unité = 1 stud, avant de Blender (-Y) = avant de Roblox (-Z).
Usage : python dragon.py peau                                              dessine images/DragonPeau1.png et DragonLueur1.png
        blender -b --factory-startup -P dragon.py -- objets apercu.png     écrit objets/Dragon*.mesh, le .fbx et un aperçu
pose(t) et nuage(t) servent à simuler_aura.py ; même formule que anim_dragon.luau."""
import json
import math
import os
import random
import struct
import sys

ICI = os.path.dirname(os.path.abspath(__file__))
LARGE, HAUT = 1024, 512  # peau : anneau du corps en haut (tour complet x longueur), nuanciers de 128 px en bas, peau de la tête en bas à droite
JADE, CORAIL, IVOIRE, KOI, OEIL, GUEULE, PEAU = range(7)  # KOI : peau de la carpe de l'emote, tour complet x longueur

# ---------------------------------------------------------------- trajet (numpy)
ANNEAUX, PAS, VITESSE, TETE = 30, .40, 4.2, 1.28
PATTES = ((2.5, -1), (2.5, 1), (7.4, -1), (7.4, 1))
rayon = lambda s: .21 + .085 * math.sin(math.pi * min(1, s / .7)) if s < .35 else .295 * (1 - ((s - .35) / .65) ** 1.5) + .06 * ((s - .35) / .65)

def trajet(a):
    """Deux tours autour du corps, a de 0 à 4 pi : passe dans le dos à hauteur des épaules, puis derrière les genoux."""
    c = math.cos(a / 2)
    return ((2.6 + .12 * c) * math.sin(a), -.12 + 1.5 * c, (1.8 + .1 * c) * math.cos(a))

def table(n=720):
    import numpy as np
    p = np.array([trajet(4 * math.pi * k / n) for k in range(n + 1)])
    return p, np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))])

def pose(t):
    """Renvoie [(pièce, position, axes droite/haut/arrière, échelle)] à l'instant t."""
    import numpy as np
    P, L = table()
    lieu = lambda s: np.array([np.interp(s % L[-1], L, P[:, i]) for i in range(3)])
    def point(d):  # à la distance d derrière la tête, avec l'ondulation de la nage
        p = lieu(VITESSE * t - d)
        dehors = np.array([p[0], 0, p[2]]) / math.hypot(p[0], p[2])
        f, e = 2 * math.pi * (d / 3.4 - .9 * t), min(1, .25 + abs(d) / 3)
        return p + np.array([0, 1, 0]) * .17 * e * math.sin(f) + dehors * .10 * e * math.cos(f)
    def cadre(d, l=.2):
        p, av = point(d), point(d - l) - point(d + l)
        av /= np.linalg.norm(av)
        haut = np.array([p[0] * .12, .9, p[2] * .12])
        dr = np.cross(av, haut)
        dr /= np.linalg.norm(dr)
        return p, np.stack([dr, np.cross(dr, av), -av])
    o = [("Tete", *cadre(-.12, .3), (TETE,) * 3), ("Queue", *cadre(ANNEAUX * PAS + .02), (1, 1, 1))]
    for k in range(ANNEAUX):
        r = rayon((k + .5) / ANNEAUX)
        o.append(("Corps", *cadre((k + .5) * PAS), (r, r, PAS)))
    for d, s in PATTES:
        p, m = cadre(d)
        r, a = rayon(d / (ANNEAUX * PAS)), .35 * math.sin(2 * math.pi * (d / 3.4 - .9 * t) + (s + 1) * 1.2)
        m2 = np.stack([m[0], m[1] * math.cos(a) + m[2] * math.sin(a), m[2] * math.cos(a) - m[1] * math.sin(a)])
        o.append(("PatteG" if s < 0 else "PatteD", p + m[0] * s * r * .75 - m[1] * r * .35, m2, (1, 1, 1)))
    return o, {"Perle": point(-2.6), "Queue": point(ANNEAUX * PAS + 1)}

def lire(chemin):
    import numpy as np
    d = open(chemin, "rb").read()
    d = d[d.index(b"\n") + 1:]
    _, sv, _, nv, nt = struct.unpack("<HBBII", d[:12])
    v = np.frombuffer(d, np.uint8, nv * sv, 12).reshape(nv, sv)[:, :32].copy().view("<f4")
    return v, np.frombuffer(d, "<u4", nt * 3, 12 + nv * sv).reshape(nt, 3)

def nuage(t, peau, lueur, serre=70):
    """Points colorés du dragon pour l'aperçu : positions, couleurs. peau, lueur : images (HAUT, LARGE, 3) et (HAUT, LARGE)."""
    import numpy as np
    CENTRES = json.load(open(f"{ICI}/objets/Dragon.json"))
    R, pieces, X, K = np.random.default_rng(1), {}, [], []
    jour = np.array([-.35, .8, -.48]) / np.linalg.norm([-.35, .8, -.48])
    L, suivis = pose(t)
    perle = suivis["Perle"]
    q = 8  # à cette distance, Roblox lit une version réduite de l'image
    peau, lueur = (np.repeat(np.repeat(x[:HAUT // q * q].reshape(HAUT // q, q, LARGE // q, q, -1).mean((1, 3)), q, 0), q, 1) for x in (peau, lueur))
    lueur = lueur[..., 0]
    for nom, p, m, e in L:
        if nom not in pieces:
            v, tr = lire(f"{ICI}/objets/Dragon{nom}.mesh")
            c = CENTRES[nom]
            pieces[nom] = v, tr, np.array(c)
        v, tr, c = pieces[nom]
        q = (v[:, :3] + c) * np.array(e)
        A, B, C = (q[tr[:, i]] for i in range(3))
        n = np.maximum(1, np.linalg.norm(np.cross(B - A, C - A), axis=1) / 2 * serre ** 2 * 1.6).astype(int)
        i = np.repeat(np.arange(len(tr)), n)
        a, b = R.random(i.size), R.random(i.size)
        g = a + b > 1
        a[g], b[g] = 1 - a[g], 1 - b[g]
        w = np.stack([1 - a - b, a, b], 1)
        mix = lambda col: sum(w[:, [j]] * col[tr[i, j]] for j in range(3))
        pt, no, uv = mix(q) @ m + p, mix(v[:, 3:6] / np.array(e)) @ m, mix(v[:, 6:8])
        no /= np.linalg.norm(no, axis=1, keepdims=True) + 1e-9
        y, x = (np.clip(uv[:, 1], 0, .999) * HAUT).astype(int), (np.clip(uv[:, 0], 0, .999) * LARGE).astype(int)
        X.append(pt), K.append(np.clip(peau[y, x] * (.42 + .62 * np.clip(no @ jour, 0, 1) + 1.15 * lueur[y, x])[:, None], 0, 1))
    b = R.normal(size=(9000, 3))
    b /= np.linalg.norm(b, axis=1, keepdims=True)
    X.append(perle + b * .22), K.append(np.clip(np.array([1, .62, .44]) + .4 * np.clip(b[:, [1]] - .2, 0, 1), 0, 1))
    return np.concatenate(X), np.concatenate(K)

# ---------------------------------------------------------------- peau (PIL)
def peau():
    from PIL import Image, ImageDraw, ImageFilter
    E = 2
    W, H = LARGE * E, HAUT * E
    im, lu = Image.new("RGB", (W, H)), Image.new("L", (W, H))
    d, g = ImageDraw.Draw(im), ImageDraw.Draw(lu)
    mix = lambda a, b, t: tuple(round(p + (q - p) * max(0, min(1, t))) for p, q in zip(a, b))
    NOIR, FONCE, VERT, CLAIR = (2, 12, 12), (4, 40, 34), (16, 112, 84), (98, 236, 182)
    B, N, S = 256 * E, 10, W / 10  # hauteur de la bande, écailles autour
    d.rectangle((0, 0, W, B), fill=NOIR)
    rang = B / 2
    for r in range(3, -3, -1):  # de la queue vers la tête : chaque rang recouvre le suivant
        for k in range(-1, N + 1):
            x0, y0 = (k + .5 + (.5 if r % 2 else 0)) * S, r * rang
            cote = abs((x0 / W) % 1 - .5) * 2  # 0 sur le dos, 1 sous le ventre
            for j in range(26, -1, -1):  # écaille en ogive, du bord vers le coeur
                q = 1 - j / 26
                l, h = S * .56 * (1 - .86 * q), rang * 1.72 * (1 - .52 * q)
                pts = [(x0 + l * math.copysign(abs(math.cos(a)) ** .8, math.cos(a)), y0 + rang * .12 + h * math.sin(a) ** .9) for a in [math.pi * i / 22 for i in range(23)]]
                bord = q < .10
                c = CLAIR if bord else mix(mix(VERT, FONCE, cote * .7), NOIR, (q - .10) * 1.2)
                d.polygon(pts, fill=mix(c, FONCE, .55 * cote ** 3 if bord else 0))
                g.polygon(pts, fill=round((150 if bord else 26 * (1 - q)) * (1 - .6 * cote ** 2)))
            d.line([(x0, y0 + rang * .5), (x0, y0 + rang * 1.45)], fill=VERT, width=3 * E)
    for s in (0, 1):  # ventre : plaques de jade pâle
        for r in range(4):
            y, l = r * B / 4, W * .125
            for j in range(8):
                q = j / 7
                a, b = (0, l * (1 - .05 * q)) if s == 0 else (W - l * (1 - .05 * q), W)
                d.rectangle((a, y + B / 4 * .1 + q * B / 4 * .4, b, y + B / 4 * .96 - q * 3), fill=mix((40, 92, 74), (186, 220, 190), q))
            a, b = (0, l) if s == 0 else (W - l, W)
            d.rectangle((a, y, b, y + B / 4 * .1), fill=NOIR)
            g.rectangle((a, y, b, y + B / 4), fill=22)
    C = 128 * E
    nuances = {JADE: (NOIR, FONCE, VERT, CLAIR), CORAIL: ((70, 8, 10), (176, 30, 22), (246, 82, 50), (255, 176, 120)), IVOIRE: ((92, 74, 54), (178, 160, 126), (236, 226, 198), (255, 252, 238)),
               OEIL: ((255, 150, 60), (255, 214, 120), (255, 240, 190), (255, 255, 240)), GUEULE: ((30, 2, 6), (90, 10, 14), (150, 26, 24), (190, 50, 40))}
    clarte = {JADE: (0, 6, 40, 150), CORAIL: (10, 50, 120, 200), IVOIRE: (10, 20, 40, 70), OEIL: (255,) * 4, GUEULE: (20, 40, 60, 60)}
    for n, cs in nuances.items():
        for y in range(C * 2):
            q = y / (C * 2 - 1) * 3
            i = min(2, int(q))
            c, v = mix(cs[i], cs[i + 1], q - i), clarte[n][i] + (clarte[n][i + 1] - clarte[n][i]) * (q - i)
            if n == CORAIL:  # rayons de nageoire
                for x in range(0, C, 2 * E):
                    f = .78 + .3 * abs(math.sin(x / C * math.pi * 7)) ** .5
                    d.rectangle((n * C + x, B + y, n * C + x + 2 * E, B + y), fill=tuple(min(255, round(k * f)) for k in c))
            else:
                d.rectangle((n * C, B + y, n * C + C, B + y), fill=c)
            g.rectangle((n * C, B + y, n * C + C, B + y), fill=round(v))
    # carpe de l'emote : ivoire tachée de corail ; en travers le tour du corps (.5 = le dos), en hauteur du nez à la queue
    alea = [[random.Random(f"{i},{j}").random() for i in range(40)] for j in range(40)]
    def bruit(x, y):
        i, j = math.floor(x), math.floor(y)
        u, v = ((q * q * (3 - 2 * q)) for q in (x - i, y - j))
        a = lambda m, n: alea[n % 40][m % 40]
        return (a(i, j) * (1 - u) + a(i + 1, j) * u) * (1 - v) + (a(i, j + 1) * (1 - u) + a(i + 1, j + 1) * u) * v
    for y in range(C * 2):
        for x in range(C):
            t, q = y / (C * 2 - 1), x / C
            dos = 1 - abs(q - .5) * 2  # 1 sur le dos, 0 sous le ventre
            n = bruit(q * 5 + 3, t * 7) * .62 + bruit(q * 13 + 9, t * 19) * .38
            f = max(1.15 - abs(t - .07) / .07, 1.2 - abs(t - .36) / .12, 1.15 - abs(t - .64) / .10, 1.1 - abs(t - .90) / .07) + (n - .5) * 1.5 - (1 - min(1, dos / .42)) * 1.6
            k = max(0, min(1, f / .10))
            c = mix(mix((150, 128, 96), (250, 240, 214), min(1, dos * 1.6 + .25)), mix((150, 18, 10), (255, 92, 44), min(1, dos * 1.3)), k)
            if t > .20:  # mailles d'écailles
                e = (t * 26 + (.5 if int(q * 14) % 2 else 0)) % 1
                w = abs((q * 14) % 1 - .5) * 2
                c = mix(c, (70, 20, 14), .34 * max(0, 1 - abs(e - .25 - .5 * w * w) / .16))
            im.putpixel((KOI * C + x, B + y), c)
            lu.putpixel((KOI * C + x, B + y), round(34 + 40 * k))
    # tête déroulée : u autour (0 sous la mâchoire, .5 sur le crâne), de la nuque (haut) au museau (bas)
    X0, Y0, T = 6 * C, B, 2 * C
    d.rectangle((X0, Y0, W, H), fill=NOIR)
    g.rectangle((X0, Y0, W, H), fill=4)
    for r in range(-1, 8):  # la nuque recouvre le museau : écailles vers l'arrière, donc on peint depuis le museau
        r = 7 - r - 1
        for k in range(-1, 13):
            x0, y0 = X0 + (k + (.5 if r % 2 else 0)) * T / 12, Y0 + (r + .9) * T / 9
            fond = max(0, 1 - r / 6.5)  # s'efface vers le museau
            for j in range(12, -1, -1):
                q = 1 - j / 12
                l, h = T / 12 * .56 * (1 - .86 * q), T / 9 * 1.5 * (1 - .5 * q)
                pts = [(max(X0, min(W, x0 + l * math.cos(a))), max(Y0, y0 - h * math.sin(a) ** .9)) for a in [math.pi * i / 16 for i in range(17)]]
                bord = q < .12
                d.polygon(pts, fill=mix(NOIR, CLAIR if bord else mix(VERT, NOIR, q * 1.2), (.75 if bord else .8) * fond + .10))
                g.polygon(pts, fill=round((120 if bord else 16) * fond) + 4)
    lu = lu.filter(ImageFilter.GaussianBlur(1.5))
    im.resize((LARGE, HAUT), Image.LANCZOS).save(f"{ICI}/images/DragonPeau1.png")
    lu.resize((LARGE, HAUT), Image.LANCZOS).save(f"{ICI}/images/DragonLueur1.png")
    print("peau", (LARGE, HAUT))

# ---------------------------------------------------------------- maillages (Blender)
def maillages(dossier, apercu):
    import bmesh
    import bpy
    from mathutils import Vector as V
    sys.path.insert(0, os.path.dirname(ICI))
    import relief
    src = open(os.path.join(os.path.dirname(ICI), "objets.py"), encoding="utf-8").read()
    o = {"__name__": "objets", "__file__": os.path.join(os.path.dirname(ICI), "objets.py")}
    exec(compile(src[:src.rindex("\nmain()")], "objets.py", "exec"), o)
    ball, limb, rod = o["ball"], o["limb"], o["rod"]
    bpy.ops.wm.read_factory_settings(use_empty=True)

    def bezier(pts, n):
        p = [V(q) for q in pts]
        def f(t):
            q = p
            while len(q) > 1:
                q = [a.lerp(b, t) for a, b in zip(q, q[1:])]
            return q[0]
        return [f(k / n) for k in range(n + 1)]

    def lame(bm, pts, large, epais, cote, n=5, ventre=.35, v0=0.0, v1=1.0):
        """Nageoire ou flamme effilée le long d'une courbe ; cote : sens de la largeur ; v : nuance, de la base au bout."""
        lay, c, tours = bm.verts.layers.float.get("nuance") or bm.verts.layers.float.new("nuance"), bezier(pts, n), []
        for k, q in enumerate(c):
            t = k / n
            av = (c[min(n, k + 1)] - c[max(0, k - 1)]).normalized()
            l = (V(cote) - av * V(cote).dot(av)).normalized()
            e = av.cross(l)
            w = large * (.45 + .55 * math.sin(math.pi * min(1, t / ventre) / 2)) * (1 if t < ventre else (1 - ((t - ventre) / (1 - ventre)) ** 1.6))
            h = epais * (1 - t * .85)
            vs = [bm.verts.new(q)] if k == n else [bm.verts.new(q + d) for d in (l * w, e * h, -l * w, -e * h)]
            for x in vs:
                x[lay] = v0 + (v1 - v0) * t
            tours.append(vs)
        for a, b in zip(tours, tours[1:]):
            for i in range(4):
                j = (i + 1) % 4
                bm.faces.new((a[i], b[0], a[j]) if len(b) == 1 else (a[i], b[i], b[j], a[j]))

    def fondre(bm, voxel, tris):
        r = relief.fuse(bm, voxel, tris, soft=1)
        r.normal_update()
        return r

    def assembler(nom, groupes):
        """Un seul maillage : chaque groupe (bmesh, nuancier, fonction nuance(co, normale) ou None) lit sa bande de couleur."""
        objs = []
        for bm, bande, nuance in groupes:
            bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
            bm.normal_update()
            lay, uv = bm.verts.layers.float.get("nuance"), bm.loops.layers.uv.new("UV")
            for f in bm.faces:
                f.smooth = True
                for i, l in enumerate(f.loops):
                    if bande == PEAU:  # déroulé autour de l'axe de la tête
                        c = l.vert.co
                        a = math.atan2(c.x, -(c.z + .02)) / (2 * math.pi) % 1
                        if abs(f.calc_center_median().x) < .06 and f.calc_center_median().z < 0:
                            a = .004  # sous la mâchoire : pas de face qui traverse toute l'image
                        l[uv].uv = (.752 + .246 * a, .502 + .496 * max(0, min(1, (.42 - c.y) / 1.36)))
                        continue
                    v = l.vert[lay] if nuance is None else nuance(l.vert.co, l.vert.normal)
                    l[uv].uv = ((bande + .08 + .84 * ((i % 2) if nuance is None else .5)) / 8, .5 + .5 * max(.02, min(.98, v)))
            me = bpy.data.meshes.new(nom)
            bm.to_mesh(me)
            bm.free()
            me.set_sharp_from_angle(angle=math.radians(50))
            q = bpy.data.objects.new(nom, me)
            bpy.context.scene.collection.objects.link(q)
            objs.append(q)
        if len(objs) > 1:
            with bpy.context.temp_override(active_object=objs[0], selected_editable_objects=objs, selected_objects=objs):
                bpy.ops.object.join()
        objs[0].name = "Dragon" + nom
        return objs[0]

    def corps():
        bm = bmesh.new()
        uv, N = bm.loops.layers.uv.new("UV"), 10
        prof = ((-.66, .84, 0), (-.25, .97, .3), (.30, 1.06, .8), (.52, 1.0, 1), (.46, .80, 1))
        an = [[bm.verts.new((r * math.sin(2 * math.pi * k / N), y, -r * (.94 if math.cos(2 * math.pi * k / N) > .5 else 1) * math.cos(2 * math.pi * k / N))) for k in range(N)] for y, r, _ in prof]
        for i in range(len(prof) - 1):
            for k in range(N):
                f = bm.faces.new((an[i][k], an[i][(k + 1) % N], an[i + 1][(k + 1) % N], an[i + 1][k]))
                f.smooth = True
                for l, (u, v) in zip(f.loops, ((k, i), (k + 1, i), (k + 1, i + 1), (k, i + 1))):
                    l[uv].uv = (u / N, .5 * max(.004, min(.996, prof[v][2])))
        crete = bmesh.new()
        lame(crete, ((0, -.40, .9), (0, .15, 1.45), (0, .80, 1.62)), .40, .13, (0, 1, 0), 3, .2, 0, .82)
        bm.normal_update()
        me = bpy.data.meshes.new("t")
        bm.to_mesh(me)
        bm.free()
        q = bpy.data.objects.new("t", me)
        bpy.context.scene.collection.objects.link(q)
        c = assembler("Crete", [(crete, CORAIL, None)])
        with bpy.context.temp_override(active_object=q, selected_editable_objects=[q, c], selected_objects=[q, c]):
            bpy.ops.object.join()
        q.name = "DragonCorps"
        return q

    def tete():
        peau_, cor, ivo, oeil, gueule, cre = (bmesh.new() for _ in range(6))
        ball(peau_, (0, .06, .05), (.30, .40, .27))
        limb(peau_, (0, .35, -.02), (0, .1, 0), r0=.23, r1=.25)
        limb(peau_, (0, -.2, .07), (0, -.5, .04), (0, -.78, .04), r0=.235, r1=.15)
        for s in (-1, 1):
            limb(peau_, (s * .10, -.62, .12), (s * .10, -.82, .13), r0=.075, r1=.088)  # naseaux
            limb(peau_, (s * .10, -.44, .21), (s * .23, -.24, .27), (s * .30, .04, .28), r0=.055, r1=.05)  # arcade
            lame(cre, ((s * .06, -.52, .20), (s * .24, -.30, .33), (s * .36, .02, .32), (s * .56, .40, .62)), .062, .05, (0, 0, 1), 6, .3, .55, 1)  # lame de l'arcade
            lame(cre, ((s * .20, -.02, -.10), (s * .40, .16, -.12), (s * .52, .50, -.02)), .07, .035, (0, 0, 1), 4, .3, .45, .95)  # pointe de joue
            limb(peau_, (s * .24, .12, -.12), (s * .20, -.20, -.12), r0=.14, r1=.10)  # joue
            limb(peau_, (s * .14, -.45, -.02), (s * .10, -.80, 0), r0=.09, r1=.075)  # babine
            limb(peau_, (s * .17, .06, -.22), (s * .11, -.32, -.34), (s * .05, -.66, -.40), r0=.10, r1=.06)  # mâchoire ouverte
        limb(peau_, (0, -.60, -.40), (0, -.72, -.38), r0=.085, r1=.06)
        limb(gueule, (0, .0, -.16), (0, -.5, -.29), r0=.13, r1=.06)
        limb(gueule, (0, -.3, -.24), (0, -.6, -.32), (0, -.78, -.27), r0=.05, r1=.02)  # langue
        for s in (-1, 1):
            lame(ivo, ((s * .15, .10, .22), (s * .25, .48, .58), (s * .16, .85, .52), (s * .32, 1.16, .86)), .088, .088, (1, 0, 0), 7, .05)  # bois
            lame(ivo, ((s * .20, .50, .46), (s * .36, .62, .60), (s * .40, .84, .90)), .058, .058, (1, 0, 0), 4, .05)
            for y, x, l in ((-.78, .075, .17), (-.60, .125, .09), (-.46, .15, .08)):
                rod(ivo, (s * x, y, -.05), (s * x * .92, y + .02, -.05 - l), .030, .004, 6)
            for y, x, l in ((-.70, .055, .11), (-.52, .085, .08)):
                rod(ivo, (s * x, y, -.36), (s * x, y + .01, -.36 + l), .024, .004, 6)
            ball(oeil, (s * .222, -.285, .165), (.05, .085, .034), turn=o["rot"]("X", -16), segs=6, rings=4)
            # crinière en nageoires de koï, rejetée vers l'arrière
            for (x, y, z), (dx, dy, dz), l, w in (((.10, .24, .27), (.06, .97, .36), .78, .085), ((.21, .22, .20), (.22, .95, .22), .92, .095), ((.27, .20, .06), (.34, .94, .02), .96, .10),
                                                  ((.26, .16, -.08), (.36, .90, -.20), .80, .09), ((.18, .14, -.22), (.26, .86, -.42), .60, .08)):
                p, q = V((s * x, y, z)), V((s * dx, dy, dz)).normalized()
                lame(cor, (p, p + q * l * .45 + V((s * .10, 0, .05)), p + q * l * .8 + V((s * .02, 0, .16)), p + q * l + V((-s * .06, .05, .02))), w, .022, (0, .25, 1) if abs(dz) < .5 else (s, 0, 0), 5, .35, .05, 1)
            # barbillons
            lame(cor, ((s * .13, -.80, .06), (s * .62, -.98, .10), (s * .80, -.30, -.12), (s * .74, .30, .10), (s * .98, .85, .16)), .026, .022, (0, 0, 1), 9, .1, .45, 1)
            lame(cor, ((s * .04, -.62, -.44), (s * .10, -.55, -.72), (s * .06, -.20, -.80)), .05, .02, (0, 1, 0), 4, .3, .1, .9)
        lame(cor, ((0, -.02, .28), (0, .30, .66), (0, .85, .62)), .11, .025, (0, .3, 1), 4, .3, .05, 1)
        for y, h in ((-.74, .10), (-.56, .13), (-.36, .15)):  # arête du museau
            lame(cre, ((0, y - .05, .12), (0, y + .06, .20 + h * .6), (0, y + .18, .18 + h)), .06, .035, (0, 1, 0), 3, .3, .5, 1)
        return assembler("Tete", [(fondre(peau_, .028, 1200), PEAU, None), (cre, JADE, None), (cor, CORAIL, None), (ivo, IVOIRE, lambda c, n: .35 + .45 * max(0, c.y) + .2 * n.z),
                                  (oeil, OEIL, lambda c, n: .5 + .4 * n.z), (fondre(gueule, .03, 160), GUEULE, lambda c, n: .4 + .4 * n.z)])

    def patte(s):
        p, ivo, cor = bmesh.new(), bmesh.new(), bmesh.new()
        limb(p, (0, 0, 0), (s * .24, .16, -.10), r0=.15, r1=.10)
        limb(p, (s * .24, .16, -.10), (s * .36, -.10, -.30), r0=.10, r1=.065)
        ball(p, (s * .37, -.16, -.33), (.095, .11, .06))
        for dx, dy, dz in ((-.10, -.18, -.03), (.02, -.22, -.02), (.14, -.16, -.03), (.10, .14, -.05)):
            a = V((s * .37, -.17, -.33))
            b = a + V((s * dx, dy, dz + .03))
            limb(p, a, b, r0=.05, r1=.036)
            q = b + V((s * dx * .55, dy * .65, -.08))
            rod(ivo, b, q, .032, .003, 6)
        for w in (0, 1):
            lame(cor, ((s * .22, .16, -.06), (s * .34, .42, .04 + .1 * w), (s * (.30 + .1 * w), .72, .10 + .14 * w)), .075, .02, (0, .3, 1), 3, .3, .1, 1)
        return assembler("PatteD" if s > 0 else "PatteG", [(fondre(p, .024, 230), JADE, lambda c, n: .42 + .3 * n.z), (ivo, IVOIRE, lambda c, n: .7), (cor, CORAIL, None)])

    def queue():  # queue de koï : deux grands voiles et des rayons plus courts
        cor = bmesh.new()
        for h, l, w in ((.62, 1.45, .17), (-.55, 1.30, .16), (.28, 1.05, .13), (-.24, .98, .12), (.03, .72, .10)):
            for s in ((-1, 1) if abs(h) > .5 else (1,)):
                lame(cor, ((0, -.12, 0), (s * .10, l * .38, h * .75), (s * .22, l * .72, h * 1.05), (s * .16, l, h * .92)), w, .02, (0, .2, 1), 6, .55, .05, 1)
        return assembler("Queue", [(cor, CORAIL, None)])

    def koi():
        """Carpe de l'emote (3,2 studs sans la queue), en trois pièces qui plient : chacune tourne autour de son avant (la tête : de son arrière)."""
        L, N = 3.2, 14
        forme = ((0, .10, .09), (.03, .20, .19), (.09, .31, .33), (.18, .40, .45), (.30, .45, .53), (.44, .43, .52), (.60, .33, .40), (.76, .20, .26), (.90, .12, .18), (1, .09, .16))  # part de la longueur, demi-largeur, demi-hauteur
        def taille(q):
            for (a, w0, h0), (b, w1, h1) in zip(forme, forme[1:]):
                if q <= b:
                    k = (q - a) / (b - a)
                    return w0 + (w1 - w0) * k, h0 + (h1 - h0) * k
            return forme[-1][1:]
        def peau_koi(q0, q1, origine, n):
            bm = bmesh.new()
            uv, tours = bm.loops.layers.uv.new("UV"), []
            for i in range(n + 1):
                q = q0 + (q1 - q0) * i / n
                w, h = taille(max(0, q))
                bout = .55 if (i == 0 and q0 > 0) or (i == n and q1 < 1) else 1  # bouts rentrés, cachés dans la pièce voisine
                tours.append((q, [bm.verts.new((w * bout * math.sin(a), (q - origine) * L, -h * bout * math.cos(a) * (.82 if math.cos(a) > 0 else 1))) for a in [2 * math.pi * k / N for k in range(N)]]))
            for (qa, a), (qb, b) in zip(tours, tours[1:]):
                for k in range(N):
                    f = bm.faces.new((a[k], a[(k + 1) % N], b[(k + 1) % N], b[k]))
                    f.smooth = True
                    for l, (u, q) in zip(f.loops, ((k, qa), (k + 1, qa), (k + 1, qb), (k, qb))):
                        l[uv].uv = ((KOI + .02 + .96 * u / N) / 8, .5 + .5 * max(.004, min(.996, q)))
            for t in (tours[0][1], tours[-1][1][::-1]):
                f = bm.faces.new(t)
                for l in f.loops:
                    l[uv].uv = ((KOI + .5) / 8, .506 if t is tours[0][1] else .99)
            bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
            me = bpy.data.meshes.new("t")
            bm.to_mesh(me)
            bm.free()
            me.set_sharp_from_angle(angle=math.radians(60))
            q = bpy.data.objects.new("t", me)
            bpy.context.scene.collection.objects.link(q)
            return q
        def finir(nom, corps_, groupes):
            c = assembler(nom, groupes)
            with bpy.context.temp_override(active_object=corps_, selected_editable_objects=[corps_, c], selected_objects=[corps_, c]):
                bpy.ops.object.join()
            corps_.name = "Dragon" + nom
            return corps_
        J1, J2 = .40, .72
        cor, oeil = bmesh.new(), bmesh.new()
        for s in (-1, 1):
            ball(oeil, (s * .315, (.115 - J1) * L, .10), (.05, .075, .075), segs=8, rings=5)
            lame(cor, ((s * .10, (.02 - J1) * L, -.08), (s * .20, (-.03 - J1) * L, -.24), (s * .30, (.03 - J1) * L, -.40)), .025, .02, (0, 1, 0), 3, .2, .2, .7)
            for dx, dy, dz, l in ((.95, .55, -.30, 1.15), (.80, .85, -.42, 1.10), (.55, 1.05, -.50, .95)):  # nageoires de devant, en éventail
                a, q = V((s * .36, (.24 - J1) * L, -.24)), V((s * dx, dy, dz)).normalized()
                lame(cor, (a, a + q * l * .5 + V((0, 0, .05)), a + q * l + V((0, .10, -.08))), .15, .02, (0, 1, .15), 4, .6, .10, 1)
        pieces_ = {"KoiTete": finir("KoiTete", peau_koi(0, J1 + .05, J1, 9), [(oeil, JADE, lambda c, n: .03 if n.z < .55 else .9), (cor, CORAIL, None)])}
        cor = bmesh.new()
        for y, h, d in ((.38, .62, .20), (.44, .66, .36), (.50, .56, .46), (.56, .42, .50)):  # dorsale
            lame(cor, ((0, (y - J1) * L, .42), (0, (y - J1) * L + d * .5, .42 + h * .8), (0, (y - J1) * L + d + .25, .42 + h)), .17, .025, (0, 1, 0), 4, .5, .10, 1)
        for s in (-1, 1):
            for dy, l in ((.75, .62), (1.1, .56)):
                a = V((s * .22, (.52 - J1) * L, -.36))
                q = V((s * .6, dy, -.55)).normalized()
                lame(cor, (a, a + q * l * .5, a + q * l), .10, .02, (0, 1, 0), 3, .6, .15, 1)
        pieces_["KoiCorps"] = finir("KoiCorps", peau_koi(J1 - .04, J2 + .04, J1, 7), [(cor, CORAIL, None)])
        cor = bmesh.new()
        for h, l, w in ((.95, 1.75, .20), (-.85, 1.60, .19), (.50, 1.30, .17), (-.44, 1.20, .16), (.05, .95, .14)):  # grands voiles de la queue
            y = (.97 - J2) * L
            lame(cor, ((0, y, h * .08), (.06, y + l * .38, h * .62), (.14, y + l * .74, h * 1.02), (.08, y + l, h * .95)), w, .02, (0, .2, 1), 6, .5, .05, 1)
        lame(cor, ((0, (.80 - J2) * L, -.18), (0, (.86 - J2) * L, -.46), (0, (.98 - J2) * L, -.60)), .13, .02, (0, 1, 0), 3, .5, .15, 1)
        pieces_["KoiQueue"] = finir("KoiQueue", peau_koi(J2 - .04, 1, J2, 5), [(cor, CORAIL, None)])
        return pieces_

    def en_mesh(obj, chemin):
        """Comme en_mesh de trone.py, avec la place dans l'image (origine de l'image : en haut à gauche)."""
        me = obj.data
        pts = [(-v.co.x, v.co.z, v.co.y) for v in me.vertices]
        m = [(min(q[i] for q in pts) + max(q[i] for q in pts)) / 2 for i in range(3)]
        me.calc_loop_triangles()
        uv, ids, V_, T_ = me.uv_layers[0].data, {}, [], []
        for t in me.loop_triangles:
            tri = []
            for li, vi in zip(t.loops, t.vertices):
                c, n, u = me.vertices[vi].co, me.corner_normals[li].vector, uv[li].uv
                k = tuple(round(q, 4) for q in (-c.x - m[0], c.z - m[1], c.y - m[2], -n.x, n.z, n.y, u.x, u.y))
                if k not in ids:
                    ids[k] = len(V_)
                    V_.append(struct.pack("<8f4b4B", *k, 0, 0, 0, 127, 255, 255, 255, 255))
                tri.append(ids[k])
            T_.append(struct.pack("<3I", *tri))
        open(chemin, "wb").write(b"version 2.00\n" + struct.pack("<HBBII", 12, 40, 12, len(V_), len(T_)) + b"".join(V_) + b"".join(T_))
        return len(T_), [round(q, 4) for q in m]

    pieces = {"Corps": corps(), "Tete": tete(), "PatteG": patte(-1), "PatteD": patte(1), "Queue": queue(), **koi()}
    total, centres = 0, {}
    for nom, q in pieces.items():
        n, centres[nom] = en_mesh(q, f"{dossier}/Dragon{nom}.mesh")
        total += 0 if nom.startswith("Koi") else n * (ANNEAUX if nom == "Corps" else 2 if nom.startswith("Patte") else 1)
        print(nom, n, "triangles")
    print("total", total, "triangles\nCENTRES =", centres)
    assert total < 7500, "trop lourd pour un téléphone"
    json.dump(centres, open(f"{dossier}/Dragon.json", "w"))

    img = bpy.data.images.load(f"{ICI}/images/DragonPeau1.png")
    m = bpy.data.materials.new("Peau")
    m.use_nodes = True
    b, tx = m.node_tree.nodes["Principled BSDF"], m.node_tree.nodes.new("ShaderNodeTexImage")
    tx.image, b.inputs["Roughness"].default_value = img, .35
    lu, mul = m.node_tree.nodes.new("ShaderNodeTexImage"), m.node_tree.nodes.new("ShaderNodeMixRGB")
    lu.image, mul.blend_type, mul.inputs[0].default_value = bpy.data.images.load(f"{ICI}/images/DragonLueur1.png"), "MULTIPLY", 1
    for a, c in ((tx.outputs[0], b.inputs["Base Color"]), (tx.outputs[0], mul.inputs[1]), (lu.outputs[0], mul.inputs[2]), (mul.outputs[0], b.inputs["Emission Color"])):
        m.node_tree.links.new(a, c)
    b.inputs["Emission Strength"].default_value = 1.1
    for q in pieces.values():
        q.data.materials.clear()
        q.data.materials.append(m)
        for u in q.data.uv_layers[0].data:  # Blender compte l'image depuis le bas
            u.uv.y = 1 - u.uv.y
    relief.export(list(pieces.values()), f"{dossier}/Dragon.fbx")
    s = bpy.context.scene
    from mathutils import Matrix
    for q in pieces.values():
        q.hide_render = True
    def poser(nom, mat):
        c = bpy.data.objects.new("v", pieces[nom].data)
        c.matrix_world = mat
        s.collection.objects.link(c)
    if apercu:
        for k, nom in enumerate(("KoiTete", "KoiCorps", "KoiQueue")):  # la carpe, pliée, au-dessus
            poser(nom, Matrix.Translation(((0, 0, 0), (0, 0, 0), (.13, 1.02, 0))[k]) @ Matrix.Translation((-1.6, 1.0, 2.0)) @ Matrix.Rotation(math.radians((6, -7, -20)[k]), 4, "Z"))
    if apercu:  # tête de trois quarts, suivie d'un bout de corps droit
        poser("Tete", Matrix())
        for k in range(9):
            r = rayon((k + .5) / ANNEAUX)
            poser("Corps", Matrix.Translation((0, .30 + (k + .5) * PAS, 0)) @ Matrix.Diagonal((r, PAS, r, 1)))
        for c, dec in ((1, 0), (-1, 0)):
            poser("PatteD" if c < 0 else "PatteG", Matrix.Translation((c * .2, 2.6, -.1)))
        poser("Queue", Matrix.Translation((0, 4.1, 0)))
        w = bpy.data.worlds.new("w")
        s.world = w
        w.use_nodes = True
        w.node_tree.nodes["Background"].inputs[0].default_value = (.045, .06, .10, 1)
        for lieu, e, t in (((-4, -5, 6), 420, 3), ((5, -2, 3), 160, 3), ((1, 6, 4), 260, 3)):
            l = bpy.data.objects.new("L", bpy.data.lights.new("L", "AREA"))
            l.data.energy, l.data.size, l.location = e, t, lieu
            l.rotation_euler = (V((0, 1, 0)) - V(lieu)).to_track_quat("-Z", "Y").to_euler()
            s.collection.objects.link(l)
        s.camera = bpy.data.objects.new("c", bpy.data.cameras.new("c"))
        s.collection.objects.link(s.camera)
        s.camera.location = (-5.5, -5.2, 3.0)
        s.camera.rotation_euler = (V((0, 1.25, .9)) - s.camera.location).to_track_quat("-Z", "Y").to_euler()
        s.camera.data.type, s.camera.data.ortho_scale = "ORTHO", 7.4
        s.render.engine, s.cycles.samples, s.cycles.use_denoising = "CYCLES", 12, True
        s.render.resolution_x, s.render.resolution_y, s.view_settings.view_transform = 1200, 850, "Standard"
        s.render.filepath = apercu
        bpy.ops.render.render(write_still=True)

if __name__ == "__main__":
    if "--" in sys.argv:
        maillages(*sys.argv[sys.argv.index("--") + 1:])
    else:
        peau()
