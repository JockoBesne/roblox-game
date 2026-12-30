"""King's Aura, version 2 : une seule matière d'orfèvre (or martelé et usé, onyx gravé de rinceaux, braise, rubis) pour la couronne et le soleil.
Cinq cartes de 1024 : images/CouronneRoi{Couleur,Relief,Rugosite,Metal,Lueur}1.png. Un huitième de couronne y est dessiné, il sert huit fois.
Usage (dans blender/auras) : python roi_or.py masques dossier        (Pillow)
        blender -b --factory-startup -P roi_or.py -- cartes|couronne|soleil|gemme dossier
        python roi_or.py finir dossier                               (Pillow : soleil et gemme)
Unités du modèle : la couronne fait 2,9 de large ; x E = studs. Carte : S pixels par unité."""
import math
import os
import struct
import sys

ICI = os.path.dirname(os.path.abspath(__file__))
E, N, S = 2 / 2.9, 1024, 800
# rectangles de la carte (x0, y0, x1, y1), y vers le bas
GRANDE, PETITE, BANDEAU, UNI, RUBIS = (4, 4, 448, 1020), (456, 4, 720, 420), (460, 440, 1020, 770), (456, 790, 1020, 1020), (740, 20, 1010, 290)
H1, L1, H2, L2 = 1.22, .25, .50, .14
sin, cos, pi = math.sin, math.cos, math.pi

def demi(t, large):
    """Demi-largeur d'une lame : ventrue en bas, effilée en haut (le modèle C)."""
    return large * (1 - t) ** .8 * (.72 + .56 * sin(pi * min(1, t * 1.6 + .15)))

def bezier(p, n=24):
    return [tuple(sum(math.comb(3, i) * (1 - t) ** (3 - i) * t ** i * p[i][k] for i in range(4)) for k in (0, 1)) for t in (j / n for j in range(n + 1))]

def masques(dossier):
    from PIL import Image, ImageDraw
    K = 3
    M = {n: Image.new("L", (N * K, N * K)) for n in ("or", "trait", "braise", "onyx")}
    D = {n: ImageDraw.Draw(m) for n, m in M.items()}
    def trait(pts, w, sur="trait", bout=.25):  # burin : fin aux bouts
        for k, (x, y) in enumerate(pts):
            r = w * K / 2 * (bout + (1 - bout) * sin(pi * k / (len(pts) - 1)))
            D[sur].ellipse((x * K - r, y * K - r, x * K + r, y * K + r), fill=255)
    def feuille(x, y, a, l, w):
        g = [(l * t, w * sin(pi * t ** .8)) for t in (i / 12 for i in range(13))]
        D["trait"].polygon([((x + u * cos(a) - v * sin(a)) * K, (y + u * sin(a) + v * cos(a)) * K) for u, v in g + [(u, -v) for u, v in g[::-1]]], fill=255)
    def volute(x, y, a, l, sens, w):
        """Rinceau : tige qui part en (x, y) vers l'angle a, puis s'enroule de plus en plus serré ; une feuille à chaque épaule."""
        pts, n, cap = [(x, y)], 90, a
        for k in range(n):
            cap += sens * (.4 + 9.5 * (k / n) ** 1.7) / n * 1.15
            x, y = x + l / n * cos(cap) * (1 - .45 * k / n), y + l / n * sin(cap) * (1 - .45 * k / n)
            pts.append((x, y))
        trait([q for p, s in zip(pts, pts[1:]) for q in (p, ((p[0] + s[0]) / 2, (p[1] + s[1]) / 2))], w, bout=.45)
        for k, c in ((16, -1), (34, -1), (24, 1)):
            feuille(*pts[k], math.atan2(pts[k + 1][1] - pts[k][1], pts[k + 1][0] - pts[k][0]) + c * sens * .8, l * .20, l * .045)
        q = w * .95 * K
        D["trait"].ellipse((x * K - q, y * K - q, x * K + q, y * K + q), fill=255)
    def lame(rect, h, large, bord):
        cx, bas = (rect[0] + rect[2]) / 2, rect[3] - 6
        c = lambda e, t0=0, t1=1, n=90: [((demi(t, large) - e) * S, t * h * S) for t in (t0 + (t1 - t0) * i / n for i in range(n + 1)) if demi(t, large) > e]
        poly = lambda g: [((cx + x) * K, (bas - z) * K) for x, z in g] + [((cx - x) * K, (bas - z) * K) for x, z in g[::-1]]
        D["or"].rectangle([v * K for v in rect], fill=255)
        D["onyx"].polygon(poly(c(bord, .02, .75)), fill=255)
        D["or"].polygon(poly(c(bord, .02, .75)), fill=0)
        return cx, bas, poly
    # grande lame : bord d'or, onyx gravé, fente de braise sertie d'or
    cx, bas, poly = lame(GRANDE, H1, L1, .040)
    fente = lambda e: [(max(0, (.030 * sin(pi * t ** .62) + e)) * S, (.20 + .56 * t) * H1 * S) for t in (i / 60 for i in range(61))]
    D["or"].polygon(poly([(max(0, (.030 * sin(pi * t ** .62) + .016)) * S, (.185 + .60 * t) * H1 * S) for t in (i / 60 for i in range(61))]), fill=255)
    D["or"].polygon(poly(fente(0)), fill=0), D["onyx"].polygon(poly(fente(0)), fill=0), D["braise"].polygon(poly(fente(0)), fill=255)
    for s in (-1, 1):
        for x, z, a, l, tour in ((.02, .045, .10, 235, -1), (.075, .175, -.15, 190, -1), (.075, .30, -.45, 170, -1), (.072, .425, -.8, 120, -1)):
            volute(cx + s * x * S, bas - z * H1 * S, a if s > 0 else pi - a, l, s * tour, 7)
    trait([(cx, bas - t * H1 * S) for t in (.80 + .11 * i / 60 for i in range(61))], 6, "or")
    # petite lame : nervure et chevrons gravés
    cx, bas, poly = lame(PETITE, H2, L2, .030)
    trait([(cx, bas - t * H2 * S) for t in (.10 + .62 * i / 150 for i in range(151))], 9, "or", .5)
    for s in (-1, 1):
        for t in (.18, .30, .42, .54, .65):
            l = (demi(t, L2) - .034) * S
            trait([(cx + s * l * q, bas - (t + .10 * q) * H2 * S) for q in (i / 60 for i in range(61))], 6)
    # bandeau : rinceau qui se répète, entre deux moulures en cordelette
    x0, y0, x1, y1 = BANDEAU
    D["onyx"].rectangle([v * K for v in (x0 - 4, y0 + 84, x1 + 4, y1 - 112)], fill=255)
    for a, b in ((y0, y0 + 84), (y1 - 112, y1)):
        D["or"].rectangle([v * K for v in (x0 - 4, a, x1 + 4, b)], fill=255)
    L, my = x1 - x0, (y0 + 84 + y1 - 112) / 2
    for k in range(-1, 7):  # tige en vague, une volute dans chaque creux ; se répète d'un huitième à l'autre
        x, c = x0 + L * k / 6, 1 if k % 2 else -1
        trait([(x + L / 6 * u, my + c * 34 * cos(pi * u)) for u in (i / 60 for i in range(61))], 6, bout=1)
        volute(x + 6, my + c * 30, -c * .35, 150, -c, 6)
    D["or"].rectangle([v * K for v in UNI], fill=255)
    for n, m in M.items():
        m.resize((N, N), Image.LANCZOS).save(f"{dossier}/roi_{n}.png")

# ------------------------------------------------------------------ Blender
def lire(chemin):
    import bpy
    import numpy as np
    q = bpy.data.images.load(os.path.abspath(chemin))
    q.colorspace_settings.name = "Non-Color"
    a = np.zeros(q.size[0] * q.size[1] * 4, np.float32)
    q.pixels.foreach_get(a)
    return a.reshape(q.size[1], q.size[0], 4)[::-1]

def ecrire_image(a, chemin):
    import bpy
    import numpy as np
    if a.ndim == 2:
        a = np.repeat(a[..., None], 3, 2)
    q = bpy.data.images.new("s", a.shape[1], a.shape[0], alpha=False)
    q.colorspace_settings.name = "Non-Color"
    q.pixels.foreach_set(np.concatenate([np.clip(a, 0, 1), np.ones(a.shape[:2] + (1,))], 2)[::-1].astype(np.float32).ravel())
    q.filepath_raw, q.file_format = os.path.abspath(chemin), "PNG"
    q.save()

def tuile():
    """Or martelé sans raccord, 512 : une tuile couvre deux studs (trône, main de justice)."""
    import numpy as np
    n = 512
    f = np.fft.rfftfreq(n)[None, :] ** 2 + np.fft.fftfreq(n)[:, None] ** 2
    flou = lambda x, s: np.fft.irfft2(np.fft.rfft2(x) * np.exp(-2 * pi ** 2 * s * s * f), (n, n))
    A = np.random.default_rng(5)
    def bruit(s):
        b = flou(A.standard_normal((n, n)), s)
        return b / b.std()
    y, x = np.mgrid[0:n, 0:n].astype(float)
    d = np.full((n, n), 1e9)
    for px, py in A.random((420, 2)) * n:
        dx, dy = (np.minimum(abs(a - b), n - abs(a - b)) for a, b in ((x, px), (y, py)))
        d = np.minimum(d, np.hypot(dx, dy))
    h = -1.6 * np.exp(-(d / 11) ** 2) + .25 * bruit(1.8)
    gy, gx = ((np.roll(h, -1, a) - np.roll(h, 1, a)) / 2 for a in (0, 1))
    m = np.stack([-gx * .4, gy * .4, np.ones_like(h)], -1)
    m /= np.linalg.norm(m, axis=2, keepdims=True)
    tache = np.clip(.5 + .22 * bruit(24) + .07 * bruit(4), 0, 1)
    v = np.clip(.56 + .34 * (tache - .5), 0, 1)
    c = np.stack([np.interp(v, (0, .3, .6, .85, 1), [q[i] / 255 for q in ((52, 18, 6), (138, 72, 18), (222, 150, 48), (252, 200, 98), (255, 232, 160))]) for i in range(3)], -1)
    for nom, a in (("Couleur", c), ("Relief", m * .5 + .5), ("Rugosite", np.clip(.26 + .34 * (1 - tache), 0, 1)), ("Metal", np.full((n, n), .88))):
        ecrire_image(a, f"{ICI}/images/OrRoi{nom}1.png")

CARTES = ("Couleur", "Relief", "Rugosite", "Metal", "Lueur")
carte = lambda n: f"{ICI}/images/CouronneRoi{n}1.png"

def cartes(dossier):
    import numpy as np
    og, tr, br, on = (lire(f"{dossier}/roi_{n}.png")[..., 0] for n in ("or", "trait", "braise", "onyx"))
    f = np.fft.rfftfreq(N)[None, :] ** 2 + np.fft.fftfreq(N)[:, None] ** 2
    flou = lambda x, s: np.fft.irfft2(np.fft.rfft2(x) * np.exp(-2 * pi ** 2 * s * s * f), (N, N))
    A = np.random.default_rng(11)
    def bruit(s):
        b = flou(A.standard_normal((N, N)), s)
        return b / b.std()
    y, x = np.mgrid[0:N, 0:N].astype(float)
    # martelage : creux ronds serrés (distance au plus proche d'un semis)
    P = A.random((1500, 2)) * N
    d = np.full((N, N), 1e9)
    for px, py in P:
        i0, i1, j0, j1 = (int(np.clip(v, 0, N)) for v in (py - 60, py + 60, px - 60, px + 60))
        d[i0:i1, j0:j1] = np.minimum(d[i0:i1, j0:j1], np.hypot(x[i0:i1, j0:j1] - px, y[i0:i1, j0:j1] - py))
    marteau = -np.exp(-(np.minimum(d, 60) / 11) ** 2)
    rayures = np.zeros((N, N))
    for _ in range(170):
        px, py, a, l = *A.random(2) * N, A.normal(1.2, .5), A.uniform(20, 90)
        t = np.arange(0, l, .5)
        i, j = (py + t * sin(a)).astype(int) % N, (px + t * cos(a)).astype(int) % N
        rayures[i, j] = 1
    rayures = flou(rayures, .8)
    metal = np.clip(og + tr, 0, 1)
    # cordelette et perles des moulures
    x0, y0, x1, y1 = BANDEAU
    corde = np.zeros((N, N))
    L = x1 - x0
    for a, b, n in ((y0, y0 + 84, 20), (y1 - 112, y1, 16)):
        m = (y >= a) & (y < b) & (x >= x0 - 4) & (x < x1 + 4)
        v = (y - a) / (b - a)
        corde = np.where(m, np.sqrt(np.clip(1 - (2 * v - 1) ** 2, 0, 1)) * (1.0 + .55 * np.abs(np.sin(pi * (n * (x - x0) / L + 1.0 * v)))), corde)
    h = 9 * flou(og, 3.2) + 4 * flou(og, 1.2) + 5.0 * flou(tr, 1.6) - 6 * flou(br, 3) + 11 * corde
    h += metal * (1.5 * marteau - .9 * rayures) + on * .28 * bruit(1.6) + metal * .22 * bruit(2)
    # rubis : dôme à facettes douces, peint par la forme ; ici seulement sa couleur
    gy, gx = np.gradient(h)
    n = np.stack([-gx * .62, gy * .62, np.ones_like(h)], -1)  # y vers le haut de l'image (convention OpenGL)
    n /= np.linalg.norm(n, axis=2, keepdims=True)
    net = h - metal * (1.5 * marteau - .9 * rayures)  # les coups de marteau restent du relief, sans taches de couleur
    creux = np.clip((flou(net, 9) - net) / 5, 0, 1)
    arete = np.clip((h - flou(h, 5)) / 3, 0, 1)
    tache = np.clip(.5 + .22 * bruit(34) + .07 * bruit(5), 0, 1)
    cote = lambda v, *c: np.stack([np.interp(v, [e[0] for e in c], [e[1][i] / 255 for e in c]) for i in range(3)], -1)
    dore = cote(np.clip(.60 - .70 * creux + .30 * arete + .20 * (tache - .5) + .02 * marteau, 0, 1), (0, (52, 18, 6)), (.3, (138, 72, 18)), (.6, (222, 150, 48)), (.85, (252, 200, 98)), (1, (255, 232, 160)))
    nuit = cote(np.clip(.5 + .3 * (tache - .5) - .5 * creux, 0, 1), (0, (8, 2, 5)), (.5, (26, 9, 15)), (1, (52, 16, 26)))
    feu = cote(np.clip(flou(br, 8) * 1.15, 0, 1), (0, (90, 0, 10)), (.6, (225, 8, 22)), (1, (255, 48, 34)))
    c = nuit * (1 - metal[..., None]) + dore * metal[..., None]
    c = c * (1 - br[..., None]) + feu * br[..., None]
    r = metal * np.clip(.24 + .34 * (1 - tache) + .35 * creux - .10 * arete + .12 * rayures, .12, .9) + (1 - metal) * np.clip(.30 + .25 * (1 - tache), 0, 1)
    r = r * (1 - br) + .35 * br
    X0, Y0, X1, Y1 = RUBIS
    m = (x >= X0 - 8) & (x < X1 + 8) & (y >= Y0 - 8) & (y < Y1 + 8)
    q = np.hypot((x - (X0 + X1) / 2) / (X1 - X0) * 2, (y - (Y0 + Y1) / 2) / (Y1 - Y0) * 2)
    c[m] = cote(np.clip(q, 0, 1), (0, (255, 60, 70)), (.35, (196, 8, 34)), (1, (84, 0, 18)))[m]
    r[m], n[m] = .08, (0, 0, 1)
    me = np.where(m, 0, metal * .88 + (1 - metal) * (1 - br) * .25)
    lueur = np.clip(br * (.55 + .45 * flou(br, 8)) + .10 * flou(br, 7) * (1 - br), 0, 1)
    lueur = np.where(m, .22 * np.clip(1 - q, 0, 1), lueur)
    for nom, a in zip(CARTES, (c, n * .5 + .5, r, me, lueur)):
        ecrire_image(a, carte(nom))

class Maille:
    """Sommets (place, normale, uv, tangente) et triangles, repère Blender (z en haut) ; tangente = sens de u."""
    def __init__(s):
        s.V, s.F = [], []
    def face(s, pts, uvs, normales=None):
        import numpy as np
        p, q = np.array(pts, float), np.array(uvs, float)
        n = np.cross(p[1] - p[0], p[2] - p[0]) if len(p) == 3 else np.cross(p[2] - p[0], p[3] - p[1])
        if np.linalg.norm(n) < 1e-12:
            return
        n /= np.linalg.norm(n)
        a, b, u, v = p[1] - p[0], p[2] - p[0], q[1] - q[0], q[2] - q[0]
        det = u[0] * v[1] - u[1] * v[0]
        t = (a * v[1] - b * u[1]) * (1 if det > 0 else -1)
        k = len(s.V)
        for i in range(len(p)):
            m = n if normales is None else np.array(normales[i], float) / np.linalg.norm(normales[i])
            w = t - m * (t @ m)
            w /= np.linalg.norm(w) or 1
            s.V.append((*p[i], *m, *q[i], *w, 1 if det > 0 else -1))
        s.F += [(k, k + i, k + i + 1) for i in range(1, len(p) - 1)]

def lame_3d(M, rect, h, large, epais, place, n=9, H=None, LG=None):
    """Lame à arête centrale, devant et derrière. `place(x, saillie, t)` donne le point ; la carte est posée à plat (x, hauteur)."""
    cx, bas = (rect[0] + rect[2]) / 2, rect[3] - 6
    uv = lambda x, t, dos: ((cx + (-x if dos else x) * S) / N, (bas - t * h * S) / N)
    ts = [(i / n) ** .92 for i in range(n)] + [1]
    for dos in (False, True):
        s = -1 if dos else 1
        for k in range(n):
            a, b = ts[k], ts[k + 1]
            for c in (-1, 1):
                q = [(c * demi(a, large), 0, a), (0, s * epais * (1 - a ** 2), a), (0, s * epais * (1 - b ** 2), b), (c * demi(b, large), 0, b)]
                if b == 1:
                    q = q[:3]
                pts, us = [place(*e) for e in q], [uv(e[0], e[2], dos) for e in q]
                if c * s > 0:
                    pts, us = pts[::-1], us[::-1]
                M.face(pts, us)

def couronne():
    M = Maille()
    tour = lambda a, r, x, z: (r * sin(a) + x * cos(a), -r * cos(a) + x * sin(a), z)
    def dresse(a, r, z0, h, evase):
        return lambda x, e, t: tour(a, r + evase * t ** 1.8 + e, x, z0 + h * t)
    for i in range(8):
        a = i * pi / 4
        lame_3d(M, GRANDE, H1, L1, .052, dresse(a, 1.0, .36, H1, .34))
        lame_3d(M, PETITE, H2, L2, .045, dresse(a + pi / 8, 1.0, .36, H2, .10), 5)
    # bandeau : dehors gravé, dessus, dedans et dessous en or uni
    dehors = [(.140, 1.000), (.165, 1.050), (.215, 1.062), (.262, 1.030), (.285, 1.006), (.440, 1.006), (.458, 1.030), (.500, 1.045), (.535, 1.012)]
    dedans = [(.535, 1.012), (.535, .955), (.140, .955), (.140, 1.000)]
    x0, y0, x1, y1 = BANDEAU
    cumul = [0]
    for p, q in zip(dehors, dehors[1:]):
        cumul.append(cumul[-1] + math.dist(p, q))
    for i in range(32):
        a, b = i * pi / 16, (i + 1) * pi / 16
        ua, ub = (x0 + (x1 - x0) * (i % 4) / 4) / N, (x0 + (x1 - x0) * (i % 4 + 1) / 4) / N
        for j in range(8):
            (z, r), (w, q) = dehors[j], dehors[j + 1]
            va, vb = ((y1 - (y1 - y0) * cumul[e] / cumul[-1]) / N for e in (j, j + 1))
            nn = (q - r, w - z)  # normale de la tranche : (hauteur, rayon)
            no = lambda t: (sin(t) * nn[1], -cos(t) * nn[1], -nn[0])
            M.face([tour(a, r, 0, z), tour(b, r, 0, z), tour(b, q, 0, w), tour(a, q, 0, w)], [(ua, va), (ub, va), (ub, vb), (ua, vb)], [no(a), no(b), no(b), no(a)])
        for j in range(3):
            (z, r), (w, q) = dedans[j], dedans[j + 1]
            u0, v0 = (UNI[0] + 20 + 130 * (i % 4)) / N, (UNI[1] + 10) / N
            M.face([tour(a, r, 0, z), tour(b, r, 0, z), tour(b, q, 0, w), tour(a, q, 0, w)], [(u0, v0 + .2), (u0 + .12, v0 + .2), (u0 + .12, v0), (u0, v0)])
    # rubis taillés, au pied de chaque petite lame, dans leur griffe d'or
    X0, Y0, X1, Y1 = RUBIS
    for i in range(8):
        a = i * pi / 4 + pi / 8
        def pierre(rayon, r0, r1, uv, coupe):
            o = lambda k, q, r: tour(a, r, rayon * q * .82 * sin(k * pi / 4), .362 + rayon * q * cos(k * pi / 4))
            t = lambda k, q: uv(q * sin(k * pi / 4), q * cos(k * pi / 4))
            for k in range(8):
                M.face([o(k + 1, 1, r0), o(k, 1, r0), o(k, coupe, r1), o(k + 1, coupe, r1)], [t(k + 1, 1), t(k, 1), t(k, coupe), t(k + 1, coupe)])
                M.face([o(k + 1, coupe, r1), o(k, coupe, r1), tour(a, r1 + .004, 0, .362)], [t(k + 1, coupe), t(k, coupe), t(0, 0)])
        pierre(.108, 1.00, 1.046, lambda x, y: ((UNI[0] + 300 + 90 * x) / N, (UNI[1] + 110 - 90 * y) / N), .80)
        pierre(.080, 1.04, 1.088, lambda x, y: (((X0 + X1) / 2 + (X1 - X0) / 2 * x) / N, ((Y0 + Y1) / 2 - (Y1 - Y0) / 2 * y) / N), .52)
    return M

def en_mesh(M, chemin, e=E, bas=.78, limite=2600):
    """Format .mesh 2.00 de Roblox (x, y, z) = (-x, z, y) de Blender, centré ; rend le centre."""
    import numpy as np
    V = np.array(M.V)
    r = lambda q: np.stack([-q[:, 0], q[:, 2], q[:, 1]], 1)
    p, n, t = r(V[:, :3]) * e, r(V[:, 3:6]), r(V[:, 8:11])
    p[:, 1] -= bas * e
    c = (p.min(0) + p.max(0)) / 2
    S_ = [struct.pack("<8f4b4B", *(round(float(q), 5) + 0. for q in (*a, *b, *uv)), *(int(round(q * 127)) for q in tg), int(127 * sg), 255, 255, 255, 255)
          for a, b, uv, tg, sg in zip(p - c, n, V[:, 6:8], t, V[:, 11])]
    place = {q: i for i, q in enumerate(dict.fromkeys(S_))}  # sommets identiques réunis
    F = np.array([place[q] for q in S_], "<u4")[np.array(M.F)]
    with open(chemin, "wb") as s:
        s.write(b"version 2.00\n" + struct.pack("<HBBII", 12, 40, 12, len(place), len(F)) + b"".join(place) + F.astype("<u4").tobytes())
    print(os.path.basename(chemin), len(M.F), "triangles, centre", c.round(4).tolist(), "taille", np.ptp(p, 0).round(3).tolist())
    assert len(M.F) < limite
    return c

# ------------------------------------------------------------------ aperçu calculé (simuler_aura.py)
HAUTEUR = 3.15  # de la couronne, au-dessus du centre du joueur (anim_emote.luau)

def pose(t):
    return None, {}

def nuage(T, peau, lueur):
    """Points colorés de la couronne à l'instant T, repère Roblox : lit le .mesh posé dans Studio."""
    import numpy as np
    b = open(f"{ICI}/objets/CouronneRoi.mesh", "rb").read()
    _, _, _, nv, nf = struct.unpack("<HBBII", b[13:25])
    V = np.frombuffer(b, np.dtype([("f", "<f4", 8), ("r", "u1", 8)]), nv, 25)["f"]
    F = np.frombuffer(b, "<u4", nf * 3, 25 + 40 * nv).reshape(-1, 3)
    q = V[F]
    aire = np.linalg.norm(np.cross(q[:, 1, :3] - q[:, 0, :3], q[:, 2, :3] - q[:, 0, :3]), axis=1)
    A = np.random.default_rng(1)
    k = A.choice(nf, 160000, p=aire / aire.sum())
    u = np.sort(A.random((len(k), 2)), 1)
    w = np.stack([u[:, 0], u[:, 1] - u[:, 0], 1 - u[:, 1]], 1)[..., None]
    p = (q[k] * w).sum(1)
    i, j = (np.clip((p[:, 7 - e] * 1023).astype(int), 0, 1023) for e in (0, 1))
    n = p[:, 3:6]
    g = math.radians(22.5 * T)
    tourne = lambda v: np.stack([v[:, 0] * cos(g) + v[:, 2] * sin(g), v[:, 1], v[:, 2] * cos(g) - v[:, 0] * sin(g)], 1)
    n = tourne(n)
    l = .55 + .55 * np.clip(n @ np.array([.4, .75, .53]), 0, 1) + .25 * np.clip(-n[:, 1], 0, 1)
    c = peau[i, j] * l[:, None] + peau[i, j] * lueur[i, j][:, None]
    return tourne(p[:, :3]) + np.array([0, HAUTEUR + .0552, 0]), np.clip(c, 0, 1).astype(np.float32)

def matiere_roi(force=1.0, lueur=.5, prefixe="CouronneRoi"):
    import bpy
    m = bpy.data.materials.new("Roi")
    m.use_nodes = True
    t, l = m.node_tree.nodes, m.node_tree.links
    b = t["Principled BSDF"]
    def tex(n, brut=True):
        q = t.new("ShaderNodeTexImage")
        q.image = bpy.data.images.load(f"{ICI}/images/{prefixe}{n if prefixe == 'CouronneRoi' or n != 'Lueur' else 'Metal'}1.png", check_existing=True)
        q.image.colorspace_settings.name = "Non-Color" if brut else "sRGB"
        return q.outputs[0]
    c = tex("Couleur", False)
    l.new(c, b.inputs["Base Color"]), l.new(tex("Rugosite"), b.inputs["Roughness"]), l.new(tex("Metal"), b.inputs["Metallic"])
    nm, k = t.new("ShaderNodeNormalMap"), t.new("ShaderNodeMath")
    nm.inputs["Strength"].default_value, k.operation, k.inputs[1].default_value = force, "MULTIPLY", lueur
    l.new(tex("Relief"), nm.inputs["Color"]), l.new(nm.outputs[0], b.inputs["Normal"])
    l.new(tex("Lueur"), k.inputs[0]), l.new(k.outputs[0], b.inputs["Emission Strength"]), l.new(c, b.inputs["Emission Color"])
    return m

def objet(M, m, tour=None):
    import bpy
    g = bpy.data.meshes.new("m")
    g.from_pydata([v[:3] for v in M.V], [], M.F)
    uv = g.uv_layers.new()
    for l in g.loops:
        v = M.V[l.vertex_index]
        uv.data[l.index].uv = (v[6], 1 - v[7])
    g.normals_split_custom_set_from_vertices([v[3:6] for v in M.V])
    g.materials.append(m)
    o = bpy.data.objects.new("m", g)
    bpy.context.scene.collection.objects.link(o)
    return o

def monde(sc, c, f):
    import bpy
    w = bpy.data.worlds.new("W")
    sc.world, w.use_nodes = w, True
    w.node_tree.nodes["Background"].inputs[0].default_value, w.node_tree.nodes["Background"].inputs[1].default_value = (*c, 1), f

if __name__ == "__main__" and "--" in sys.argv:
    sys.path.insert(0, ICI)
    from rendu import image, scene
    quoi, dossier = sys.argv[sys.argv.index("--") + 1:][:2]
    if quoi == "cartes":
        cartes(dossier), tuile()
    if quoi == "couronne":
        import bpy
        M = couronne()
        en_mesh(M, f"{ICI}/objets/CouronneRoi.mesh")
        sc = scene(900, 3.1, (((-3, -5, 4), 420, (1, .93, .82), 2), ((4, -3, 1), 160, (1, .6, .4), 2), ((0, 5, 3), 260, (.7, .8, 1), 2)), 48)
        monde(sc, (.55, .60, .72), .6)
        o = objet(M, matiere_roi())
        for i, (deg, tour) in enumerate(((12, 0), (30, 22))):
            o.rotation_euler.z = math.radians(tour)
            sc.camera.location = (0, -8 * cos(math.radians(deg)), .85 + 8 * sin(math.radians(deg)))
            sc.camera.rotation_euler.x = pi / 2 - math.radians(deg)
            image(sc, f"{dossier}/couronne{i}.png")
    if quoi == "soleil":
        import bpy
        sc = scene(1024, 2.08, (), 40)
        sc.camera.location, sc.camera.rotation_euler = (0, 0, 6), (0, 0, 0)
        monde(sc, (.62, .50, .42), .42)
        for i in range(6):  # lampes identiques tous les 60 degrés : le soleil tourne sans que la lumière le trahisse
            for a, r, z, e, c in ((18, 2.4, 1.3, 46, (1, .90, .74)), (46, 1.5, 3.2, 14, (1, .72, .55))):
                q = math.radians(i * 60 + a)
                l = bpy.data.objects.new("L", bpy.data.lights.new("L", "AREA"))
                l.data.energy, l.data.size, l.data.color, l.location = e, .5, c, (r * sin(q), r * cos(q), z)
                l.rotation_euler = (-l.location).to_track_quat("-Z", "Y").to_euler()
                sc.collection.objects.link(l)
        m, X = matiere_roi(lueur=.35), Maille()
        def rayon(a, r, h, large, epais, z, rect=GRANDE, H=H1, LG=L1, n=10):
            """Lame de la couronne couchée face à nous ; la carte suit, à l'échelle."""
            a, cx, bas = math.radians(a), (rect[0] + rect[2]) / 2, rect[3] - 6
            pt = lambda x, t, e: ((r + h * t) * sin(a) + x * cos(a), (r + h * t) * cos(a) - x * sin(a), z + e)
            for k in range(n):
                t0, t1 = k / n, (k + 1) / n
                for c in (-1, 1):
                    q = [(c * demi(t0, large), t0, 0), (0, t0, epais * (1 - t0)), (0, t1, epais * (1 - t1)), (c * demi(t1, large), t1, 0)]
                    q = q[:3] if t1 == 1 else q
                    p, u = [pt(*e) for e in q], [((cx + x / large * LG * S) / N, (bas - t * H * S) / N) if rect else 0 for x, t, _ in q]
                    X.face(p[::-1], u[::-1]) if c > 0 else X.face(p, u)
        def ruban(r0, r1, z0, z1, v0, v1, tours, n=192):
            """Bague ; la carte du bandeau en fait `tours` fois le tour."""
            for k in range(n):
                a, b = (2 * pi * q / n for q in (k, k + 1))
                w = n // tours
                u0, u1 = ((BANDEAU[0] + (BANDEAU[2] - BANDEAU[0]) * q / w) / N for q in (k % w, k % w + 1))
                p = lambda r, q, z: (r * sin(q), r * cos(q), z)
                nn = (z0 - z1, r1 - r0)
                no = lambda q: (nn[0] * sin(q), nn[0] * cos(q), nn[1])
                X.face([p(r0, b, z0), p(r0, a, z0), p(r1, a, z1), p(r1, b, z1)], [(u1, v0 / N), (u0, v0 / N), (u0, v1 / N), (u1, v1 / N)], [no(b), no(a), no(a), no(b)])
        plat = (456, 790, 1020, 1020)
        for i in range(6):
            a = i * 60
            rayon(a, .455, .535, .118, .055, .03)
            rayon(a + 30, .455, .395, .085, .045, .02)
            for s in (-1, 1):
                rayon(a + 15 * s, .455, .30, .050, .035, .01, PETITE, H2, L2)
                for q, h in ((8.4, .175), (21.8, .175)):
                    rayon(a + q * s, .455, h, .026, .03, 0, (UNI[0] + 180, 0, UNI[0] + 300, 1010), .20, .05)
        y0, y1 = BANDEAU[1], BANDEAU[3]
        ruban(.350, .368, .02, .060, y1, y1 - 56, 12), ruban(.368, .386, .060, .035, y1 - 56, y1 - 112, 12)
        ruban(.386, .448, .035, .035, y1 - 112, y0 + 84, 12)
        ruban(.448, .468, .035, .075, y0 + 84, y0 + 42, 12), ruban(.468, .488, .075, .02, y0 + 42, y0, 12)
        for i in range(12):  # rubis taillés dans leur griffe
            a, k = math.radians(i * 30), 1 if i % 2 == 0 else .72
            for l, h, z0, z1, coupe, rect in ((.040, .052, .04, .078, .80, None), (.030, .041, .078, .108, .50, RUBIS)):
                o = lambda j, q, z: ((.417 + h * k * q * cos(j * pi / 4)) * sin(a) + l * k * q * sin(j * pi / 4) * cos(a), (.417 + h * k * q * cos(j * pi / 4)) * cos(a) - l * k * q * sin(j * pi / 4) * sin(a), z)
                u = lambda j, q: ((875 + 130 * q * sin(j * pi / 4)) / N, (155 - 130 * q * cos(j * pi / 4)) / N) if rect else ((740 + 90 * q * sin(j * pi / 4)) / N, (900 - 90 * q * cos(j * pi / 4)) / N)
                for j in range(8):
                    X.face([o(j + 1, 1, z0), o(j, 1, z0), o(j, coupe, z1), o(j + 1, coupe, z1)][::-1], [u(j + 1, 1), u(j, 1), u(j, coupe), u(j + 1, coupe)][::-1])
                    X.face([o(j + 1, coupe, z1), o(j, coupe, z1), o(0, 0, z1 + .004)][::-1], [u(j + 1, coupe), u(j, coupe), u(0, 0)][::-1])
        # tout regarde la caméra : on retourne les faces dessinées à l'envers
        sens = lambda a, b, c: (b[0] - a[0]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[0] - a[0])
        X.F = [(a, c, b) if sens(X.V[a], X.V[b], X.V[c]) < 0 else (a, b, c) for a, b, c in X.F]
        X.V = [(*v[:3], *(-e for e in v[3:6]), *v[6:]) if v[5] < 0 else v for v in X.V]
        objet(X, m)
        print("soleil", len(X.F), "triangles")
        image(sc, f"{dossier}/soleil.png")
    if quoi == "gemme":
        import bpy
        sc = scene(512, 2.5, (((-3, -4, 4), 700, (1, .95, .9), 1), ((3, -3, -1), 200, (1, .3, .3), 1.5), ((0, 4, 1), 900, (1, .15, .15), 2)), 48)
        monde(sc, (.8, .55, .55), .5)
        X = Maille()
        g = [(1.12, 0), (.52, .40), (.16, .60), (-.30, .52), (-1.12, 0)]
        for (z, r), (w, q) in zip(g, g[1:]):
            for j in range(8):
                a, b = (j + .5) * pi / 4, (j + 1.5) * pi / 4
                p = [(r * sin(a), -r * cos(a) * .7, z), (r * sin(b), -r * cos(b) * .7, z), (q * sin(b), -q * cos(b) * .7, w), (q * sin(a), -q * cos(a) * .7, w)]
                p = [e for i, e in enumerate(p) if not (i == 1 and r == 0) and not (i == 3 and q == 0)]
                X.face(p[::-1], [(0, 0), (1, 0), (1, 1), (0, 1)][:len(p)])
        m = bpy.data.materials.new("Rubis")
        m.use_nodes = True
        b = m.node_tree.nodes["Principled BSDF"]
        for n, v in (("Base Color", (.42, .0, .022, 1)), ("Roughness", .06), ("Metallic", .6), ("Emission Color", (.7, .0, .03, 1)), ("Emission Strength", .05)):
            b.inputs[n].default_value = v
        objet(X, m)
        image(sc, f"{dossier}/gemme.png")
elif __name__ == "__main__" and sys.argv[1] == "finir":
    from PIL import Image, ImageChops, ImageFilter
    im = Image.open(f"{sys.argv[2]}/soleil.png").convert("RGBA")
    a = im.getchannel("A")
    halo = ImageChops.lighter(a.filter(ImageFilter.GaussianBlur(7)).point(lambda v: round(v * .50)), a.filter(ImageFilter.GaussianBlur(22)).point(lambda v: round(v * .34)))
    fond = Image.merge("RGBA", [Image.new("L", im.size, v) for v in (255, 96, 24)] + [halo])
    fond.alpha_composite(im)
    al = fond.getchannel("A")
    assert max(al.crop(b).getextrema()[1] for b in ((0, 0, N, 2), (0, N - 2, N, N), (0, 0, 2, N), (N - 2, 0, N, N))) < 12, "touche le bord"
    f = ImageFilter.GaussianBlur(5)
    from PIL import ImageDraw
    rond = Image.new("L", im.size)
    ImageDraw.Draw(rond).ellipse((8, 8, N - 8, N - 8), fill=255)
    ecart = max(ImageChops.multiply(ImageChops.difference(c.filter(f), c.rotate(60, Image.BICUBIC).filter(f)), rond).getextrema()[1] for c in Image.alpha_composite(Image.new("RGBA", fond.size, (90, 90, 90, 255)), fond).convert("RGB").split())
    print("soleil : écart à 60 degrés", ecart)
    assert ecart < 40, "ne se répète pas tous les 60 degrés"
    fond.save(f"{ICI}/images/GloireRoyale2.png")
    g = Image.open(f"{sys.argv[2]}/gemme.png").convert("RGBA")
    h = Image.merge("RGBA", [Image.new("L", g.size, v) for v in (255, 30, 40)] + [g.getchannel("A").filter(ImageFilter.GaussianBlur(14)).point(lambda v: round(v * .5))])
    h.alpha_composite(g)
    h.resize((256, 256), Image.LANCZOS).save(f"{ICI}/images/GemmeRoyale2.png")
elif __name__ == "__main__" and sys.argv[1] == "masques":
    masques(sys.argv[2])
