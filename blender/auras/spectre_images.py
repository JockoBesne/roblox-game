"""Images de l'emote « La coupe des âmes » (aura légendaire L5 « Samouraï des âmes »).
Usage (dans blender/auras) : python spectre_images.py [nom…]   (sans nom : toutes)
PortailOni1 : l'espace déchiré, planche 4x4 en boucle. FoudreSpectre1 : éclairs d'Éclipse en violet. LueurSpectre1 : halo des yeux. TraitCoupe1 : la coupe, un trait.
FailleAmes1 : l'espace coupé s'ouvre, deux bords décalés, puis se referme (planche 4x4, cases de 512). MangaAmes1 : case de manga en négatif.
FissureSpectre1 : fissures du sol, d'après FissureRose1."""
import math
import os
import random
import subprocess
import sys
import tempfile
from concurrent.futures import ProcessPoolExecutor

if sys.argv[1:2] != ["--portail"]:  # le Python de Blender a numpy mais pas PIL
    from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageOps

BLENDER = "C:/Program Files/Blender Foundation/Blender 5.3/5.3/python/bin/python.exe"
S, C = 3, 1024
N = C * S
VIDE = (44, 12, 118, 0)
NUIT, ENCRE, VIOLET, VIF, LILAS, BLANC = (9, 3, 22), (24, 7, 66), (62, 20, 158), (128, 70, 250), (214, 186, 255), (250, 244, 255)

def pose(im, masque, rgb, force=1.0, flou=0.0):
    m = masque.filter(ImageFilter.GaussianBlur(flou)) if flou else masque
    if force != 1:
        m = m.point(lambda v: min(255, round(v * force)))
    im.alpha_composite(Image.merge("RGBA", [Image.new("L", im.size, c) for c in rgb] + [m]))

def forme(n, pts):
    m = Image.new("L", (n, n))
    ImageDraw.Draw(m).polygon(pts, fill=255)
    return m

def finir(im, n):
    im = im.resize((n, n), Image.LANCZOS)
    z = im.getchannel("A")
    assert max(z.crop(b).getextrema()[1] for b in ((0, 0, n, 2), (0, n - 2, n, n), (0, 0, 2, n), (n - 2, 0, n, n))) < 8, "touche le bord"
    return im

def cases_portail(sortie, k):
    """Une case de 512 du portail (16 en boucle) : l'espace déchiré de haut en bas, des parois brisées qui s'enfoncent dans le noir."""
    import numpy as np
    from eclipse_images import champ, lire, lisse, plan, poser, vide
    x, y, r, _ = plan(1024)
    f, tau = int(k) / 16, 2 * np.pi
    couleur = lambda c: np.array(c) / 255
    # cassures : lignes brisées à pas irréguliers, différentes des deux côtés
    R = np.random.default_rng(41)
    def brise(n, force):
        q = np.linspace(-1, 1, n + 2)
        q[1:-1] += R.uniform(-.38, .38, n) * 2 / (n + 1)
        return q, R.uniform(-1, 1, n + 2) * force
    gros, fins = [brise(11, .085) for _ in (0, 1)], [brise(46, .026) for _ in (0, 1)]
    cote = (x > 0).astype(int)
    fremit = .010 * np.sin(tau * f + 9 * y) + .006 * np.sin(2 * tau * f - 17 * y)
    def dedans(e, dx=0.0, dy=0.0):
        """Distance signée au bord d'une déchirure e fois plus petite : positive dedans."""
        X, Y = (x - dx) / e, (y - dy) / e
        axe = np.interp(Y, *brise_axe)
        c = np.where(X > axe, 1, 0)
        v = np.where(c, np.interp(Y, *gros[1]) + np.interp(Y, *fins[1]), np.interp(Y, *gros[0]) + np.interp(Y, *fins[0]))
        h = np.clip(1 - (np.abs(Y) / .93) ** 1.05, -.5, 1)
        return (h * (.40 + v + fremit) - np.abs(X - axe)) * e
    brise_axe = (np.array([-1, -.62, -.28, .05, .41, .70, 1]), np.array([-.20, -.13, -.02, .03, .05, .13, .22]))
    d = dedans(1)
    im = vide(1024)
    # souffle : filaments d'ombre et de feu violet arrachés vers l'extérieur, qui montent
    a = np.arctan2(y * .55, x) / tau
    n1 = lire(champ(3, 26, 5), a, r * .55 - f) + .5 * lire(champ(4, 60, 7), a, r * .8 - f)
    fil = np.exp(-(np.abs(lire(champ(6, 34, 4), a + .02 * n1, r * .5 - f)) / .22) ** 1.2)
    loin = np.clip(-d, 0, 1)
    fin = lisse(.96, .74, np.abs(x)) * lisse(.985, .86, np.abs(y))
    im = poser(im, couleur((20, 6, 52)), np.exp(-loin / .17) * lisse(-1.2, .7, n1) * fin)
    im = poser(im, couleur((92, 34, 214)), np.exp(-loin / .13) * fil * 1.1 * fin)
    im = poser(im, couleur((176, 124, 255)), np.exp(-loin / .060) * fil ** 3 * fin)
    # les parois : la même cassure, répétée de plus en plus petite et sombre
    trou = lisse(-.003, .003, d)
    im = poser(im, couleur((13, 4, 36)), trou)
    use = np.clip(.45 + .55 * lire(champ(12, 7, 11), x * .6, y * .6), 0, 1.3)  # les arêtes s'éteignent par endroits
    for i in range(1, 8):
        e = (1 - ((i - f) / 8)) ** 1.25  # elles avancent vers nous, en boucle
        q = dedans(e, .055 * (1 - e), -.10 * (1 - e))
        prof = (i - f) / 8
        ton = couleur((15, 4, 42)) * (1 - prof) ** 1.7 + couleur((3, 1, 8))
        im = poser(im, ton, lisse(-.003, .003, q) * trou)
        im = poser(im, couleur((150, 92, 255)) * (1 - prof) ** .8, np.exp(-np.abs(q) / .0034) * (1 - prof) ** 1.1 * lisse(0, .12, prof) * trou * use)
        im = poser(im, couleur((80, 30, 190)), np.exp(-np.clip(q, 0, 1) / .035) * (q > 0) * (1 - prof) ** 2 * .42 * use * trou)
    im = poser(im, couleur((2, 0, 6)), np.exp(-((x - .03) / .12) ** 2 - ((y + .04) / .42) ** 2) * trou)
    # la lèvre incandescente
    gr = np.clip(.72 + .62 * lire(champ(9, 40, 9), a, f + 0 * r), .12, 1.9)
    im = poser(im, couleur((124, 58, 255)), np.exp(-(d / .022) ** 2) * .9)
    im = poser(im, couleur((214, 184, 255)), np.exp(-(d / (.010 * gr)) ** 2))
    im = poser(im, couleur((255, 252, 255)), np.exp(-(d / (.0055 * gr)) ** 2))
    # fissures qui courent dans l'air depuis les angles de la cassure
    from math import cos, sin, hypot
    S2 = np.random.default_rng(77)
    trait = np.full(x.shape, 9.0)
    def segment(p, q, l0, l1):
        nonlocal trait
        vx, vy = q[0] - p[0], q[1] - p[1]
        t = np.clip(((x - p[0]) * vx + (y - p[1]) * vy) / (vx * vx + vy * vy), 0, 1)
        trait = np.minimum(trait, np.hypot(x - p[0] - t * vx, y - p[1] - t * vy) / (l0 + (l1 - l0) * t))
    for s in (-1, 1):
        for y0 in (-.55, -.18, .20, .52):
            y0 += S2.uniform(-.07, .07)
            bord = s * (1 - (abs(y0) / .93) ** 1.05) * .37 + np.interp(y0, *brise_axe)
            p, ang, l = (bord, y0), (0 if s > 0 else np.pi) + S2.uniform(-.5, .5) + s * y0 * .5, S2.uniform(.26, .46)
            m = 8
            for j in range(m):
                ang += S2.uniform(-.75, .75)
                q = (p[0] + cos(ang) * l / m, p[1] + sin(ang) * l / m)
                segment(p, q, .0075 * (1 - j / m) + .001, .0075 * (1 - (j + 1) / m) + .001)
                if j in (1, 3, 5) and S2.random() < .8:
                    b = ang + S2.choice((-1, 1)) * S2.uniform(.6, 1.1)
                    segment(p, (p[0] + cos(b) * l * .3, p[1] + sin(b) * l * .3), .004, .0008)
                p = q
    dehors = lisse(.004, -.004, d) * fin
    vif = .72 + .28 * np.sin(tau * f + 5 * y + 3 * x)
    im = poser(im, couleur((110, 44, 240)), np.exp(-(trait / 3.2) ** 2) * .75 * dehors * vif)
    im = poser(im, couleur((8, 2, 20)), lisse(1.35, .9, trait) * dehors)
    im = poser(im, couleur((214, 184, 255)), np.exp(-((trait - 1.35) / .38) ** 2) * dehors * vif)
    # éclats d'espace : du verre noir au bord éclairé
    for j in range(15):
        s, y0 = S2.choice((-1, 1)), S2.uniform(-.75, .75)
        cx = np.interp(y0, *brise_axe) + s * ((1 - (abs(y0) / .93) ** 1.05) * .37 + S2.uniform(.05, .30)) + .02 * sin(tau * f + j)
        cy, t, an = y0 + .018 * sin(tau * f + 2 * j), S2.choice((.010, .014, .020, .034)), np.pi / 2 + S2.uniform(-.7, .7) + .10 * sin(tau * f + 3 * j)
        P = [(cx + cos(an + b) * t * w, cy + sin(an + b) * t * w) for b, w in ((0, 2.6), (2.0, .55), (3.3, 1.5), (5.2, .8))]
        q = np.full(x.shape, 9.0)
        for (x0, y1), (x2, y2) in zip(P, P[1:] + P[:1]):
            l = hypot(x2 - x0, y2 - y1)
            q = np.minimum(q, ((x2 - x0) * (y - y1) - (y2 - y1) * (x - x0)) / l)
        im = poser(im, couleur((110, 44, 240)), np.exp(-np.clip(-q, 0, 1) / .012) * .5 * (q < 0) * fin)
        im = poser(im, couleur((22, 8, 54)), lisse(-.002, .002, q) * fin)
        im = poser(im, couleur((206, 170, 255)), np.exp(-(q / .0036) ** 2) * fin * (.35 + .65 * lisse(-.02, .02, (x - cx) * -s + (y - cy))))
    c, al = (e * (lisse(.995, .955, np.abs(y)) * lisse(.995, .90, np.abs(x)))[..., None] for e in im)
    q = np.concatenate([c / np.maximum(al, 1e-4), al], -1).reshape(512, 2, 512, 2, 4).mean((1, 3))
    assert max(q[0, :, 3].max(), q[-1, :, 3].max(), q[:, 0, 3].max(), q[:, -1, 3].max()) < .03, "touche le bord"
    (q.clip(0, 1) * 255).astype(np.uint8).tofile(sortie)

def portail():
    """Planche 4x4 en boucle (le Python de Blender calcule, PIL assemble)."""
    from concurrent.futures import ThreadPoolExecutor
    f = Image.new("RGBA", (2048, 2048), VIDE)
    with tempfile.TemporaryDirectory() as d:
        with ThreadPoolExecutor(6) as ex:
            list(ex.map(lambda k: subprocess.run([BLENDER, os.path.abspath(__file__), "--portail", f"{d}/{k}.raw", str(k)], check=True), range(16)))
        for k in range(16):
            f.paste(Image.frombytes("RGBA", (512, 512), open(f"{d}/{k}.raw", "rb").read()), (k % 4 * 512, k // 4 * 512))
    return f

def foudre():
    """Les éclairs d'Éclipse, coeur noir compris, en violet."""
    r, g, b, a = Image.open("images/FoudreEclipse1.png").convert("RGBA").split()
    chaud = g.point(lambda v: min(255, max(0, round((v - 26) * 2.9))))
    m = Image.composite(Image.new("RGB", r.size, (168, 134, 255)), Image.new("RGB", r.size, (96, 40, 255)), chaud)
    return Image.merge("RGBA", [*ImageChops.multiply(m, Image.merge("RGB", (r, r, r))).split(), a])

def lueur():
    """Halo violet tout simple, au coeur clair."""
    im = Image.new("RGBA", (256, 256), VIDE)
    px = im.load()
    for y in range(256):
        for x in range(256):
            r = math.hypot(x - 127.5, y - 127.5) / 122
            k = max(0, 1 - r)
            c = k ** 5
            px[x, y] = tuple(round(VIF[i] + (LILAS[i] - VIF[i]) * c) for i in range(3)) + (round(235 * k ** 2.2),)
    return im

def trait():
    """Une ligne blanche, fil violet, qui s'affine jusqu'à rien des deux côtés."""
    im = Image.new("RGBA", (N, N), VIDE)
    def fuseau(l, e):
        k = [i / 200 * 2 - 1 for i in range(201)]
        return [(N * (.5 + l * q), N * .5 - e * S * (1 - abs(q) ** 1.6)) for q in k] + [(N * (.5 + l * q), N * .5 + e * S * (1 - abs(q) ** 1.6)) for q in reversed(k)]
    pose(im, forme(N, fuseau(.46, 7)), VIF, .8, 6 * S)
    pose(im, forme(N, fuseau(.485, 4.6)), VIF, 1, 1 * S), pose(im, forme(N, fuseau(.48, 2.6)), BLANC)
    return finir(im, 1024)

OUVRE = (.05, .42, .92, 1.0, .95, .93, .95, .92, .94, .91, .93, .90, .62, .30, .10, .015)
def faille(n):
    """Une case : fente en amande, bords d'éclats, les deux lèvres décalées ; dedans l'abîme et ses coupes."""
    A, M = random.Random(23), 512 * S
    im, o = Image.new("RGBA", (M, M), VIDE), OUVRE[n]
    X = [i / 46 * 2 - 1 for i in range(47)]
    dents = [[A.uniform(-1, 1) * (1.0 if i % 2 else .35) for i in range(47)] for _ in (0, 1)]
    g = .055 * min(1, n / 2) * (1 if n < 12 else (15 - n) / 4)  # l'espace glisse
    def bord(sens, plus=0.0):
        r = []
        for i, x in enumerate(X):
            f = (1 - abs(x) ** 1.7)
            y = f * (.17 * o + plus * min(1, o * 4)) + dents[sens > 0][i] * .030 * f * min(1, o * 2)
            r.append(((.5 + .45 * x + sens * g * (1 - abs(x)) ) * M, (.5 - sens * max(y, .001)) * M))
        return r
    lent = lambda p: forme(M, bord(1, p) + bord(-1, p)[::-1])
    pose(im, lent(.030), VIF, .75, 9 * S), pose(im, lent(.026), VIOLET), pose(im, lent(.014), VIF), pose(im, lent(.006), BLANC)
    dedans = lent(0)
    ab = Image.new("RGBA", (M, M), (5, 1, 14, 255))
    for k in range(7):  # nappes d'âmes au fond
        x, y, r = A.uniform(.2, .8) * M, A.uniform(.40, .60) * M, A.uniform(.05, .12) * M
        m = Image.new("L", (M, M))
        ImageDraw.Draw(m).ellipse((x - 2.6 * r + n * 5 * S, y - .5 * r, x + 2.6 * r + n * 5 * S, y + .5 * r), fill=255)
        pose(ab, m, (72, 24, 186), .55, 13 * S)
    d = ImageDraw.Draw(ab)
    for k in range(70):  # étoiles qui filent
        x, y, e = (A.uniform(0, 1) + n * .012 * A.uniform(.3, 1)) % 1 * M, A.uniform(.33, .67) * M, A.uniform(.5, 1.6) * S
        d.ellipse((x - 2.4 * e, y - e * .6, x + 2.4 * e, y + e * .6), fill=A.choice((LILAS, BLANC, (150, 100, 255))) + (255,))
    R = random.Random(100 + n)
    if 2 <= n <= 12:  # coupes fines, différentes à chaque image
        for k in range(5):
            x, y, a, l = R.uniform(.25, .75) * M, R.uniform(.44, .56) * M, R.uniform(-.6, .6), R.uniform(.12, .30) * M
            dx, dy, e = math.cos(a) * l, math.sin(a) * l, 2.6 * S
            m = forme(M, [(x - dx, y - dy), (x + math.sin(a) * e, y - math.cos(a) * e), (x + dx, y + dy), (x - math.sin(a) * e, y + math.cos(a) * e)])
            pose(ab, m, VIF, 1, 3 * S), pose(ab, m, BLANC)
    ab.putalpha(dedans)
    im.alpha_composite(ab)
    ombre = ImageChops.subtract(dedans, dedans.filter(ImageFilter.GaussianBlur(7 * S)).point(lambda v: max(0, (v - 150) * 3)))
    pose(im, ombre, VIOLET, .55, 1 * S)
    for k in range(16):  # morceaux d'espace détachés des lèvres
        x, s = A.uniform(-.8, .8), A.choice((-1, 1))
        y = s * (1 - abs(x) ** 1.7) * (.17 * o + .045 + .03 * A.random())
        q, a = A.uniform(.007, .019) * M * min(1, o * 1.5), A.uniform(0, 6)
        cx, cy = (.5 + .45 * x + s * g) * M, (.5 - y) * M
        d2 = [(cx + math.cos(a + b) * q * w, cy + math.sin(a + b) * q * w) for b, w in ((0, 1.5), (2.2, .8), (3.9, 1.0))]
        if n > 0 and q > 2:
            m = forme(M, d2)
            pose(im, m, VIF, .8, 3 * S), pose(im, m, A.choice((LILAS, BLANC, VIF)))
    return finir(im, 512)

def planche_faille():
    f = Image.new("RGBA", (2048, 2048), VIDE)
    with ProcessPoolExecutor(6) as ex:
        for k, im in enumerate(ex.map(faille, range(16))):
            f.paste(im, (k % 4 * 512, k // 4 * 512))
    return f

def manga():
    im = Image.open("images/MangaEclipse1.png").convert("RGBA")
    n = ImageOps.invert(im.convert("L"))
    o = ImageOps.colorize(n, (12, 4, 30), (246, 238, 255)).convert("RGBA")
    o.putalpha(im.getchannel("A"))
    return o

def fissure():
    im = Image.open("images/FissureRose1.png").convert("RGBA")
    r, g, b, a = im.split()
    sombre = r.point(lambda v: 255 if v > 120 else round(v * 2.1))  # le halo reste noir violacé
    return Image.merge("RGBA", (ImageChops.multiply(g.point(lambda v: min(255, round(v * .75 + 60))), sombre), g.point(lambda v: min(255, round(v * .9))), r, a))

DESSINS = {"PortailOni1": portail, "FoudreSpectre1": foudre, "LueurSpectre1": lueur, "TraitCoupe1": trait, "FailleAmes1": planche_faille, "MangaAmes1": manga, "FissureSpectre1": fissure}
if __name__ == "__main__" and sys.argv[1:2] == ["--portail"]:
    sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
    cases_portail(*sys.argv[2:4])
elif __name__ == "__main__":
    for nom in sys.argv[1:] or DESSINS:
        DESSINS[nom]().save(f"images/{nom}.png")
        print(nom)
