"""Mains de l'aura légendaire « Le Marionnettiste » : deux grandes mains de poupée en porcelaine fissurée, articulées, avant-bras brisés.
Repère d'une main : poignet à l'origine, doigts vers +Y, dos de la main vers +Z, pouce vers +X (main D, côté droit du joueur) ou -X (main G).
Usage (racine du projet) :
  python blender/auras/marionnettiste.py peau                       dessine images/MarionnettistePeau1.png et MarionnettisteLueur1.png
  blender -b --factory-startup -P blender/auras/marionnettiste.py   écrit objets/Marionnettiste*.mesh, .json et .fbx
pose(t) et nuage(t) servent à simuler_aura.py ; mêmes formules que anim_marionnettiste.luau."""
import json
import math
import os
import random
import struct
import sys

ICI = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [ICI, os.path.dirname(ICI)]
LARGE, HAUT = 1024, 512
# ---------------------------------------------------------------- la main, au repos
E = 1.08  # échelle d'une main
# base (x vers le pouce, y, z), cap (degrés, vers le pouce), échelle ; de l'index à l'auriculaire, puis le pouce
DOIGTS = ((.335, .99, .01, 7, .98), (.115, 1.06, .035, 1.5, 1.08), (-.110, 1.02, .02, -4, 1.0), (-.315, .91, -.01, -11, .82), (.30, .30, -.06, 48, 1.06))
LONG = (.57, .41, .30)  # longueur des trois phalanges ; la dernière finit par un ongle
ONGLE = .56  # bout de l'ongle, depuis la dernière articulation

# ---------------------------------------------------------------- mouvement (numpy)
COUP = 7.0  # secondes entre deux coups de fil d'une même main ; l'autre joue à contretemps
# fils : doigt, point du corps (x côté main, y, z), mou
FILS = ((4, .42, 2.06, .30, .10), (0, 1.12, 1.02, .50, .16), (1, 1.66, -.96, .48, .30), (2, 2.04, .10, .40, .22))

def rot(axe, a):
    import numpy as np
    c, s = math.cos(a), math.sin(a)
    return np.array({"x": ((1, 0, 0), (0, c, -s), (0, s, c)), "y": ((c, 0, s), (0, 1, 0), (-s, 0, c)), "z": ((c, -s, 0), (s, c, 0), (0, 0, 1))}[axe])

def doux(x):
    x = min(1, max(0, x))
    return x * x * (3 - 2 * x)

def coup(t, s):
    """Coup de fil : la main tire d'un coup sec, puis redescend."""
    e = (t + (COUP / 2 if s < 0 else 0)) % COUP
    return doux(e / .14) * (1 - doux((e - .30) / 1.5))

def main(t, s):
    """Cadre du poignet et cadres des 15 phalanges : [(nom, position, axes en colonnes, échelle)]."""
    import numpy as np
    k, f = coup(t, s), 2 * math.pi * t
    p = np.array([s * (2.16 + .05 * math.sin(f / 5.3 + s)), 3.98 + .10 * math.sin(f / 4.1 + 1.3 * s) + .42 * k, .95 + .06 * math.sin(f / 6.1 - s)])
    R = rot("y", s * (.34 + .05 * math.sin(f / 6.7))) @ rot("z", -s * (.27 + .04 * math.sin(f / 4.7 + s) - .10 * k)) @ rot("x", -.24 - .16 * k + .05 * math.sin(f / 3.9 + 2 * s)) @ rot("z", math.pi)
    o = [("Paume", p, R, E)]
    for j, (x, y, z, cap, e) in enumerate(DOIGTS):
        jeu = .5 + .5 * math.sin(f / 3.4 - .85 * j + (0 if s > 0 else 2.1))  # les doigts jouent l'un après l'autre
        pouce = j == 4
        plis = (.10 + .16 * jeu, .22 + .16 * jeu, .20) if pouce else (.16 + .30 * jeu + .04 * j, .26 + .42 * jeu, .16 + .22 * jeu)
        plis = [a * (1 - .55 * k) for a in plis]
        q, M = p + R @ np.array([s * x, y, z]) * E, R @ rot("z", -s * math.radians(cap))
        if pouce:
            M = M @ rot("y", s * .75)
        for i in range(3):
            M = M @ rot("x", -plis[i])
            o.append((f"Phalange{i + 1}", q, M, E * e))
            if i < 2:
                q = q + M[:, 1] * LONG[i] * E * e
    return o

def fils(t):
    """Fils de lumière : [(départ, arrivée, mou)], quatre par main."""
    import numpy as np
    o = []
    for s in (1, -1):
        m, k = main(t, s), coup(t, s)
        for j, x, y, z, mou in FILS:
            _, q, M, e = m[1 + 3 * j + 2]
            o.append((q + (M[:, 1] * .55 - M[:, 2] * .07) * e, np.array([s * x, y, z]), mou * (1 - .9 * k)))
    return o

def pose(t):
    o, suivis = [], {}
    for s, c in ((1, "D"), (-1, "G")):
        m = main(t, s)
        for nom, p, R, e in m:
            o.append((nom + c if nom == "Paume" else nom, p, R, e))
        suivis["Bras" + c] = m[0][1] + m[0][2][:, 1] * -.86 * E
        suivis["Main" + c] = m[0][1] + m[0][2][:, 1] * .6 * E
    return o, suivis

def nuage(t, peau, lueur, serre=70):
    """Points colorés pour l'aperçu : positions, couleurs."""
    import numpy as np
    from dragon import lire
    C = json.load(open(f"{ICI}/objets/Marionnettiste.json"))
    A = np.random.default_rng(1)
    jour = np.array([-.35, .8, -.48]) / np.linalg.norm([-.35, .8, -.48])
    q = 4  # à cette distance, Roblox lit une version réduite de l'image
    peau, lueur = (np.repeat(np.repeat(x.reshape(HAUT // q, q, LARGE // q, q, -1).mean((1, 3)), q, 0), q, 1) for x in (peau, lueur))
    lueur = lueur[..., 0]
    pieces, X, K = {n: lire(f"{ICI}/objets/Marionnettiste{n}.mesh") for n in C}, [], []
    for nom, p, R, e in pose(t)[0]:
        v, tr = pieces[nom]
        q = (v[:, :3] + np.array(C[nom])) * e
        a, b, c = (q[tr[:, i]] for i in range(3))
        n = np.maximum(1, np.linalg.norm(np.cross(b - a, c - a), axis=1) / 2 * serre ** 2 * 1.6).astype(int)
        i = np.repeat(np.arange(len(tr)), n)
        a, b = A.random(i.size), A.random(i.size)
        g = a + b > 1
        a[g], b[g] = 1 - a[g], 1 - b[g]
        w = np.stack([1 - a - b, a, b], 1)
        mix = lambda col: sum(w[:, [j]] * col[tr[i, j]] for j in range(3))
        no, uv = mix(v[:, 3:6]) @ R.T, mix(v[:, 6:8])
        y, x = (np.clip(uv[:, 1], 0, .999) * HAUT).astype(int), (np.clip(uv[:, 0], 0, .999) * LARGE).astype(int)
        X.append(mix(q) @ R.T + p)
        K.append(np.clip(peau[y, x] * (.42 + .62 * np.clip(no @ jour, 0, 1) + 1.15 * lueur[y, x])[:, None], 0, 1))
    for a, b, mou in fils(t):
        u = np.linspace(0, 1, 420)[:, None]
        q = a * (1 - u) + b * u - np.array([0, 1, 0]) * mou * 2 * u * (1 - u)
        X.append(np.concatenate([q, q + [.012, 0, 0]]))
        K.append(np.repeat(np.array([[1, .62, .86]]) * (.80 + .20 * np.sin(9 * u - 9 * t)), 2, 0).reshape(-1, 3)[:840])
    return np.concatenate(X), np.concatenate(K)

# ---------------------------------------------------------------- peau : une seule image pour toutes les pièces
# rectangles (x, y, largeur, hauteur) : dos et paume vus à plat, avant-bras et phalanges déroulés, teintes unies
DOS, PAUME, BRAS = (4, 4, 344, 400), (356, 4, 344, 400), (708, 4, 312, 190)
PHALANGES = ((708, 202, 312, 96), (708, 306, 312, 96), (4, 412, 512, 96))
NOIR, BRAISE, LAQUE = (560, 420, 60, 80), (640, 420, 60, 80), (720, 412, 300, 96)
CADRE = (-.62, -.14, 1.24, 1.44)  # la paume à plat : x mini, y mini, largeur, hauteur

def uv(r, u, v):
    return (r[0] + max(.01, min(.99, u)) * r[2]) / LARGE, (r[1] + max(.01, min(.99, v)) * r[3]) / HAUT

def peau():
    from PIL import Image, ImageChops, ImageDraw, ImageFilter
    S = 4
    im, lu = Image.new("RGB", (LARGE * S, HAUT * S), (236, 231, 238)), Image.new("L", (LARGE * S, HAUT * S), 78)  # la porcelaine luit un peu : elle reste blanche à contre-jour
    d, dl = ImageDraw.Draw(im), ImageDraw.Draw(lu)
    ombre = Image.new("L", im.size, 0)
    do = ImageDraw.Draw(ombre)
    ENCRE, ROSE = (46, 30, 50), (255, 58, 150)
    boite = lambda r: (r[0] * S, r[1] * S, (r[0] + r[2]) * S, (r[1] + r[3]) * S)
    def P(r, u, v):
        return (r[0] + u * r[2]) * S, (r[1] + v * r[3]) * S
    main_ = lambda r, x, y: P(r, (x - CADRE[0]) / CADRE[2], (y - CADRE[1]) / CADRE[3])
    def trait(pts, w, c=ENCRE, ou=None):
        (ou or d).line(pts, fill=c, width=max(1, round(w * S)), joint="curve")
    def rond(p, q, c, w=0, ou=None):
        b = (p[0] - q * S, p[1] - q * S, p[0] + q * S, p[1] + q * S)
        (ou or d).ellipse(b, outline=c, width=round(w * S)) if w else (ou or d).ellipse(b, fill=c)
    A = random.Random(12)
    def fissure(p, cap, long, w, n=0):
        """Cassure : ligne brisée qui se ramifie, bord prune, coeur rose qui luit."""
        pts, q, a = [p], p, cap
        for _ in range(max(2, round(long / 9))):
            a = cap + A.uniform(-46, 46)
            l = A.uniform(5, 13) * S
            q = q[0] + math.cos(math.radians(a)) * l, q[1] + math.sin(math.radians(a)) * l
            pts.append(q)
            if n < 2 and A.random() < .42:
                fissure(q, cap + A.choice((-1, 1)) * A.uniform(35, 80), long * .42, w * .7, n + 1)
        trait(pts, w * 2.6, (74, 22, 62)), trait(pts, w, ROSE), trait(pts, w * 1.2, 255, dl)
    # ombres douces : creux des jointures et bords des pièces
    for r in (DOS, PAUME):
        for j, (x, y, z, cap, e) in enumerate(DOIGTS):
            rond(main_(r, x, y), 21 if j < 4 else 24, 150, ou=do)
        for a, b in zip(DOIGTS[:3], DOIGTS[1:4]):
            m = main_(r, (a[0] + b[0]) / 2, 1.0), main_(r, (a[0] + b[0]) / 2 * .8, .80)
            trait(m, 9, 120, do)
        d.rectangle(boite((r[0], r[1], r[2], 24)), fill=(214, 204, 220))
    for r in PHALANGES + (BRAS,):
        do.rectangle(boite((r[0], r[1], r[2], 9)), fill=170), do.rectangle(boite((r[0], r[1] + r[3] - 11, r[2], 11)), fill=170)
    im.paste((150, 118, 158), (0, 0), ombre.filter(ImageFilter.GaussianBlur(7 * S)).point(lambda v: round(v * .62)))
    # dos : médaillon d'où partent les fils gravés vers chaque doigt, dentelle au poignet
    c = main_(DOS, 0, .52)
    for j, (x, y, z, cap, e) in enumerate(DOIGTS):
        b = main_(DOS, x * (.96 if j < 4 else .9), y - (.10 if j < 4 else -.02))
        n = [(c[0] + (b[0] - c[0]) * k / 20 + math.sin(math.pi * k / 20) * (j - 1.5) * 4 * S * (j < 4), c[1] + (b[1] - c[1]) * k / 20) for k in range(21)]
        trait(n, 2.0), rond(b, 5.2, ENCRE), rond(b, 2.6, (236, 231, 238))
        for k in (6, 9, 12):  # perles enfilées
            rond(n[k + 2], 2.3, ENCRE)
    for q, w in ((44, 2.2), (39, 1.2), (24, 1.6)):
        rond(c, q, ENCRE, w)
    for k in range(16):
        a = math.radians(k * 22.5)
        pt = lambda r, b=0: (c[0] + math.cos(a + b) * r * S, c[1] + math.sin(a + b) * r * S)
        d.polygon([pt(26), pt(31, .10), pt(38 if k % 2 else 35), pt(31, -.10)], fill=ENCRE)
        rond(pt(47.5), 1.7, ENCRE)
        trait([pt(9), pt(21)], 1.3 if k % 2 else 2.4)
    rond(c, 11, ENCRE), rond(c, 8, ROSE), rond(c, 8.6, 255, ou=dl), rond((c[0] - 2.5 * S, c[1] - 2.5 * S), 2.2, (255, 214, 236))
    for i in range(15):  # dentelle
        x = -.60 + 1.2 * i / 14
        for q, w in ((13, 1.6), (8, 1.1)):
            p = main_(DOS, x, .025)
            d.arc((p[0] - q * S, p[1] - q * S, p[0] + q * S, p[1] + q * S), 0, 180, fill=ENCRE, width=round(w * S))
        rond((p[0], p[1] + 17 * S), 1.7, ENCRE), rond((p[0], p[1] + 4 * S), 2, ENCRE)
    trait([main_(DOS, -.62, .02), main_(DOS, .62, .02)], 2.4)
    fissure(main_(DOS, -.44, .60), -38, 120, 1.9), fissure(main_(DOS, .36, .10), 122, 95, 1.7)
    fissure(main_(PAUME, .30, .75), 130, 130, 1.9), fissure(main_(PAUME, -.42, .25), 60, 90, 1.7)
    # avant-bras : bandes de dentelle, cassures qui montent du bord brisé
    for v, w in ((.10, 2.4), (.15, 1.2), (.40, 1.2), (.45, 2.4)):
        trait([P(BRAS, 0, v), P(BRAS, 1, v)], w)
    for i in range(18):
        p = P(BRAS, (i + .5) / 18, .275)
        d.polygon([(p[0], p[1] - 17 * S), (p[0] + 6 * S, p[1]), (p[0], p[1] + 17 * S), (p[0] - 6 * S, p[1])], outline=ENCRE, width=round(1.5 * S)), rond(p, 2.4, ENCRE)
    for i in range(4):
        fissure(P(BRAS, (i + .3 + .4 * A.random()) / 4, 1), -90, 60 + 40 * A.random(), 1.8)
    # phalanges : bagues noires, une fine cassure de temps en temps
    for r in PHALANGES[:2]:
        for v, w in ((.20, 3.4), (.27, 1.1), (.80, 1.1), (.87, 2.6)):
            trait([P(r, 0, v), P(r, 1, v)], w)
        for k in range(6):  # losange au milieu du dos (l'angle 0 est le dos ; il est à cheval sur le bord)
            for u in (0, 1):
                p = P(r, u, .53)
                d.polygon([(p[0], p[1] - 17 * S), (p[0] + 15 * S, p[1]), (p[0], p[1] + 17 * S), (p[0] - 15 * S, p[1])], outline=ENCRE, width=round(1.8 * S)), rond(p, 3.6, ENCRE)
    r = PHALANGES[2]
    for v, w in ((.17, 3.0), (.25, 1.1)):
        trait([P(r, 0, v), P(r, 1, v)], w)
    fissure(P(PHALANGES[0], .28, .30), 60, 60, 1.6), fissure(P(PHALANGES[1], .75, .84), -80, 50, 1.6)
    # teintes unies : rotules, intérieur brisé, laque des ongles (reflet le long du bord)
    d.rectangle(boite((NOIR[0] - 8, NOIR[1] - 8, NOIR[2] + 16, NOIR[3] + 16)), fill=(30, 18, 34)), dl.rectangle(boite((NOIR[0] - 8, NOIR[1] - 8, NOIR[2] + 16, NOIR[3] + 16)), fill=0)
    d.rectangle(boite((BRAISE[0] - 8, BRAISE[1] - 8, BRAISE[2] + 16, BRAISE[3] + 16)), fill=(235, 34, 120)), dl.rectangle(boite((BRAISE[0] - 8, BRAISE[1] - 8, BRAISE[2] + 16, BRAISE[3] + 16)), fill=190)
    d.rectangle(boite((LAQUE[0] - 6, LAQUE[1], LAQUE[2] + 10, LAQUE[3])), fill=(22, 10, 24)), dl.rectangle(boite((LAQUE[0] - 6, LAQUE[1], LAQUE[2] + 10, LAQUE[3])), fill=0)
    for k in range(40):  # l'ongle : noir au milieu, tranchant rose
        g = (k / 39) ** 3
        c_ = tuple(round(a + (b - a) * g) for a, b in zip((22, 10, 24), (255, 66, 156)))
        for y in (LAQUE[1] + 38 - k, LAQUE[1] + 58 + k):
            d.rectangle(boite((LAQUE[0] - 6, y, LAQUE[2] + 10, 1.2)), fill=c_), dl.rectangle(boite((LAQUE[0] - 6, y, LAQUE[2] + 10, 1.2)), fill=round(150 * g))
    lu = ImageChops.lighter(lu, lu.filter(ImageFilter.GaussianBlur(4 * S)).point(lambda v: min(255, round(v * .8))))
    im.resize((LARGE, HAUT), Image.LANCZOS).save(f"{ICI}/images/MarionnettistePeau1.png")
    lu.resize((LARGE, HAUT), Image.LANCZOS).save(f"{ICI}/images/MarionnettisteLueur1.png")
    print("peau")

# ---------------------------------------------------------------- maillages
def ecrire(nom, V, F):
    """Écrit objets/Marionnettiste<nom>.mesh, centré, et rend son centre. V : (position, normale, uv)."""
    import numpy as np
    V = np.array(V, np.float32)
    lo, hi = V[:, :3].min(0), V[:, :3].max(0)
    c = (lo + hi) / 2
    V[:, :3] -= c
    with open(f"{ICI}/objets/Marionnettiste{nom}.mesh", "wb") as s:
        s.write(b"version 2.00\n" + struct.pack("<HBBII", 12, 40, 12, len(V), len(F)))
        s.write(b"".join(struct.pack("<8f4b4B", *v, 0, 0, 0, 127, 255, 255, 255, 255) for v in V) + np.array(F, "<u4").tobytes())
    print(nom, len(F), "triangles, taille", (hi - lo).round(3), "centre", c.round(3))
    return [round(float(q), 4) for q in c]

def grille(point, nu, nv, r, dedans=False, u0=0.0, tour=True):
    """Surface (u, v) -> point, normales calculées, dépliée dans le rectangle r (ou le milieu d'une teinte unie)."""
    import numpy as np
    G = np.array([[point(u0 + i / nu, j / nv) for i in range(nu + 1)] for j in range(nv + 1)])
    du = np.gradient(G, axis=1)
    if tour:
        du[:, 0] = du[:, -1] = (G[:, 1] - G[:, -2]) / 2
    n = np.cross(du, np.gradient(G, axis=0))
    n /= np.linalg.norm(n, axis=2, keepdims=True) + 1e-9
    m = G.mean((0, 1))
    if ((G - np.array([m[0], 0, m[2]]) - np.stack([np.zeros_like(G[..., 0]), G[..., 1], np.zeros_like(G[..., 0])], -1)) * n).sum() < 0:
        n = -n
    if dedans:
        n = -n
    V = [(*G[j, i], *n[j, i], *uv(r, i / nu, j / nv)) for j in range(nv + 1) for i in range(nu + 1)]
    F = []
    for j in range(nv):
        for i in range(nu):
            a, b, c, e = (j * (nu + 1) + i, j * (nu + 1) + i + 1, (j + 1) * (nu + 1) + i + 1, (j + 1) * (nu + 1) + i)
            for tri in ((a, b, c), (a, c, e)):
                p, q, s = (np.array(V[k][:3]) for k in tri)
                x = np.cross(q - p, s - p)
                if np.linalg.norm(x) > 1e-8:
                    F.append(tri if x @ (n[j, i] + n[j + 1, i + 1]) > 0 else tri[::-1])
    return V, F

def joindre(*morceaux):
    V, F = [], []
    for v, f in morceaux:
        F += [tuple(k + len(V) for k in t) for t in f]
        V += v
    return V, F

tau = 2 * math.pi
def boule(r, y=0.0, plat=1.0, nu=8, nv=5, v0=0.0, v1=1.0):
    p = lambda u, v: (r * math.sin(math.pi * (v0 + (v1 - v0) * v)) * math.sin(tau * u), y - r * math.cos(math.pi * (v0 + (v1 - v0) * v)), plat * r * math.sin(math.pi * (v0 + (v1 - v0) * v)) * math.cos(tau * u))
    return grille(p, nu, nv, NOIR)

def tube(prof, r, nu=10):
    """prof : [(y, rayon, décalage z)] ; u = 0 au dos de la main."""
    return grille(lambda u, v: (lambda q: (q[1] * math.sin(tau * u), q[0], q[1] * .94 * math.cos(tau * u) + q[2]))(prof[round(v * (len(prof) - 1))]), nu, len(prof) - 1, r)

def phalange(i):
    l = LONG[i]
    if i < 2:
        a, b = ((.122, .100), (.102, .086))[i]
        prof = [(.018, a * .80, 0), (.050, a, 0), (l * .30, a * .88, .004), (l * .55, (a + b) / 2 * .84, .004), (l - .085, b * 1.06, 0), (l - .050, b * 1.08, 0), (l - .030, b * .86, 0)]
        return joindre(boule(a * .84, nv=4, v1=.62), tube(prof, PHALANGES[i]))
    prof = [(.016, .066, 0), (.045, .084, 0), (.13, .076, -.002), (.21, .066, -.008), (.275, .044, -.016), (.305, .004, -.022)]
    def ongle(u, v):  # griffe laquée : large à la base, arquée vers la paume, tranchants vifs
        w = .056 * (1 - v ** 1.5) * (1 - .25 * (1 - v)) + .0015
        x = (u * 2 - 1) * w
        return x, .120 + (ONGLE - .120) * v, .074 - .02 * v - .125 * v ** 2 - (x / .062) ** 2 * .030
    dessus = grille(ongle, 4, 5, (LAQUE[0], LAQUE[1], LAQUE[2], LAQUE[3]), tour=False)
    # sur la laque, l'image va de la base à la pointe dans sa largeur, d'un tranchant à l'autre dans sa hauteur
    V = [(*q[:6], *uv(LAQUE, j / 5, i / 4)) for (j, i), q in zip(((j, i) for j in range(6) for i in range(5)), dessus[0])]
    V = [(*q[:3], *((q[3], q[4], q[5]) if q[5] > 0 else (-q[3], -q[4], -q[5])), *q[6:]) for q in V]
    F = [t if _face(V, t) > 0 else t[::-1] for t in dessus[1]]
    dessous = [(q[0], q[1], q[2] - .012, -q[3], -q[4], -q[5], *uv(NOIR, .5, .5)) for q in V]
    return joindre(boule(.074, nv=4, v1=.62), tube(prof, PHALANGES[2]), (V, F), (dessous, [t[::-1] for t in F]))

def _face(V, t):
    import numpy as np
    a, b, c = (np.array(V[k][:3]) for k in t)
    return float(np.cross(b - a, c - a)[2])

def paume():
    """Paume et poignet : boules et cônes fondus en une peau, avant-bras creux au bord brisé."""
    import bmesh
    import bpy
    import numpy as np
    from mathutils import Matrix, Vector
    bm = bmesh.new()
    def os_(a, b, r0, r1, plat=1.0):
        a, b = Vector(a), Vector(b)
        z = (b - a).normalized()
        x = (z.cross(Vector((0, 0, 1)))).normalized() if abs(z.z) < .99 else Vector((1, 0, 0))
        M = Matrix((x, z.cross(x), z)).transposed().to_4x4()
        M.translation = (a + b) / 2
        bmesh.ops.create_cone(bm, cap_ends=True, segments=20, radius1=r0, radius2=r1, depth=(b - a).length, matrix=M)
        for p, r in ((a, r0), (b, r1)):
            bmesh.ops.create_icosphere(bm, subdivisions=3, radius=r, matrix=Matrix.Translation(p))
    for x, y, z, cap, e in DOIGTS[:4]:  # du poignet à chaque doigt
        os_((x * .55, .12, -.01), (x * .98, y - .10, z - .015), .150, .122 * e ** .5)
        os_((x * .50, .18, .105), (x * .97, y - .13, z + .085), .030, .040)  # tendon
    os_((.17, .16, -.06), (.275, .30, -.07), .165, .150)  # base du pouce
    os_((.24, .30, -.05), (.30, .62, -.03), .13, .09)
    os_((-.22, .18, -.06), (-.28, .60, -.05), .14, .10)
    os_((0, -.02, 0), (0, .16, 0), .185, .22)
    me = bpy.data.meshes.new("paume")
    bm.to_mesh(me)
    ob = bpy.data.objects.new("paume", me)
    bpy.context.scene.collection.objects.link(ob)
    for sorte, reglage in (("REMESH", dict(mode="VOXEL", voxel_size=.022)), ("SMOOTH", dict(factor=.6, iterations=9))):
        m = ob.modifiers.new(sorte, sorte)
        for k, v in reglage.items():
            setattr(m, k, v)
    bpy.context.view_layer.update()
    n = len(ob.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh().polygons) * 2
    m = ob.modifiers.new("DECIMATE", "DECIMATE")
    m.ratio, m.use_symmetry = 820 / n, False
    ev = ob.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh()
    ev.calc_loop_triangles()
    V, F = [], []
    for t in ev.loop_triangles:
        cote = DOS if t.normal.z > -.05 else PAUME
        F.append((len(V), len(V) + 1, len(V) + 2))
        for k in t.vertices:
            p, no = ev.vertices[k].co, ev.vertices[k].normal
            V.append((*p, *no, *uv(cote, (p.x - CADRE[0]) / CADRE[2], (p.y - CADRE[1]) / CADRE[3])))
    # sommets identiques réunis
    vus, W = {}, []
    F = [tuple(vus.setdefault(V[k], len(vus)) for k in t) for t in F]
    W = list(vus)
    n = 22
    # contour de la cassure : quelques grands éclats inégaux, pas une couronne de dents
    dents = (.02, .10, -.16, -.24, -.10, -.02, .14, .20, .02, .05, -.04, -.30, -.36, -.20, .06, .12, .08, .22, .26, .04, -.06, .0)
    def bras(large, y0=-.10, fond=0.0):
        def p(u, v):
            i = round(u * n) % n
            y = y0 + (-.86 + dents[i] - y0) * v
            r = (.200 + .085 * v ** 1.4 + .030 * math.exp(-((v - .02) / .10) ** 2)) - large
            return r * math.sin(tau * u), y, r * .90 * math.cos(tau * u)
        return p
    def tranche(u, v):
        a, b = bras(0)(u, 1), bras(.040)(u, 1)
        return tuple(x + (y - x) * v for x, y in zip(a, b))
    return joindre((W, F), boule(.178, -.045, .9, nu=10, nv=6), grille(bras(0), n, 4, BRAS), grille(bras(.040), n, 2, BRAISE, dedans=True), _bord(tranche, n))

def _bord(p, n):
    """Épaisseur de la porcelaine cassée, visible au bout du bras."""
    V, F = [], []
    for i in range(n):
        a, b, c, e = p(i / n, 0), p((i + 1) / n, 0), p((i + 1) / n, 1), p(i / n, 1)
        for face in ((a, b, c, e), (e, c, b, a)):
            k = len(V)
            V += [(*q, 0, -1, 0, *uv(PAUME, .5, .03)) for q in face]
            F += [(k, k + 1, k + 2), (k, k + 2, k + 3)]
    return V, F

def miroir(V, F):
    return [(-q[0], q[1], q[2], -q[3], q[4], q[5], *q[6:]) for q in V], [t[::-1] for t in F]

def fabriquer():
    import bpy
    import relief
    bpy.ops.wm.read_factory_settings(use_empty=True)
    d = paume()
    pieces = {"PaumeD": d, "PaumeG": miroir(*d), **{f"Phalange{i + 1}": phalange(i) for i in range(3)}}
    json.dump({n: ecrire(n, *q) for n, q in pieces.items()}, open(f"{ICI}/objets/Marionnettiste.json", "w"))
    total = 2 * len(d[1]) + 10 * sum(len(pieces[f"Phalange{i}"][1]) for i in (1, 2, 3))
    print("au total", total, "triangles, 32 pièces")
    assert total < 9000, "trop lourd pour un téléphone"
    from dragon import lire
    objets = []
    for nom in pieces:  # pour la publication (Studio X, Y, Z = Blender -X, Z, Y)
        V, F = lire(f"{ICI}/objets/Marionnettiste{nom}.mesh")
        me = bpy.data.meshes.new(f"Marionnettiste{nom}")
        tourne = lambda q: (-float(q[0]), float(q[2]), float(q[1]))
        me.from_pydata([tourne(v) for v in V], [], [tuple(int(i) for i in t) for t in F])
        me.shade_smooth()
        me.normals_split_custom_set_from_vertices([tourne(v[3:6]) for v in V])
        c = me.uv_layers.new()
        for l in me.loops:  # Blender compte l'image depuis le bas
            c.data[l.index].uv = (float(V[l.vertex_index][6]), 1 - float(V[l.vertex_index][7]))
        objets.append(bpy.data.objects.new(f"Marionnettiste{nom}", me))
        bpy.context.scene.collection.objects.link(objets[-1])
    relief.export(objets, f"{ICI}/objets/Marionnettiste.fbx")

if __name__ == "__main__":
    peau() if sys.argv[1:] == ["peau"] else fabriquer()
