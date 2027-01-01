"""Flammes de l'aura « Samouraï des âmes », des langues larges fondues en une masse : corps violet presque noir, reflets indigo, fil lilas plus épais d'un côté.
Planche 2048 (4x4, cases de 512) : elles jaillissent, se tordent, se détachent du corps puis s'éteignent en virgules.
Usage : python image_flammes_spectre.py images/FlammeSpectre1.png [graine]
        python image_flammes_spectre.py images/EclatSpectre1.png eclats   (éclats d'énergie blanche et violette, planche 2x2)"""
import math
import random
import sys
from concurrent.futures import ProcessPoolExecutor

from PIL import Image, ImageChops, ImageDraw, ImageFilter

C, S = 512, 3
N = C * S
doux = lambda x: (lambda t: t * t * (3 - 2 * t))(min(1, max(0, x)))

def langues(graine):
    """Trois plans, du fond vers l'avant : pied, hauteur, largeur, torsion, naissance."""
    A, o = random.Random(graine), []
    for n, h, l, etale in ((6, 1.02, .19, .50), (5, .80, .17, .42), (5, .58, .15, .34)):
        g, s = [], A.choice((-1, 1))
        for k in range(n):
            u = (k + .5) / n * 2 - 1 + A.uniform(-.10, .10)
            s = -s if A.random() < .7 else s
            g.append(dict(x=u * etale, h=h * (1 - .50 * abs(u) ** 1.3) * A.uniform(.66, 1.05), l=l * A.uniform(.75, 1.2), tors=s * A.uniform(.15, .27),
                          phi=A.uniform(-.5, .5) + (0 if s > 0 else .4), croc=s * A.uniform(.10, .26), nait=A.uniform(-.14, .06), meurt=A.uniform(.66, 1.0), haut=A.uniform(.0, .16), incl=u * .10))
        o.append(g)
    return o

def contour(q, a, g=1.0, d=1.0, s0=0.0, s1=1.0):
    """Polygone d'une langue à l'âge a ; g et d : part de la largeur à gauche et à droite."""
    pousse, fin = doux((a - q["nait"] + .10) / .24), doux((a - q["meurt"] + .40) / .40)
    if pousse < .03 or fin > .985:
        return None
    bas = q["haut"] + .62 * fin * q["h"] + .10 * a  # le pied se décroche et monte
    haut = q["haut"] + q["h"] * pousse * (1 + .22 * a)
    if haut - bas < .03:
        return None
    ep = q["l"] * (.45 + .55 * q["h"]) * (.55 + .45 * pousse) * (1 - fin) ** 1.15
    axe, n = [], 44
    for k in range(n + 1):
        s = k / n
        y = bas + (haut - bas) * s
        r = y / 1.0
        x = q["x"] * (1 - .30 * r) + q["incl"] * r + q["tors"] * (.35 + .65 * q["h"]) * r ** .8 * math.sin(q["phi"] + 6.0 * r - 7.0 * a) + q["croc"] * s ** 4 * 1.25 * (haut - bas)
        axe.append((x, y))
    G, D = [], []
    for k in range(n + 1):
        s = k / n
        if not s0 <= s <= s1:
            continue
        t = (s - s0) / (s1 - s0)
        w = ep * min(1, t / (.24 + .22 * fin)) ** (.55 + .75 * fin) * (1 - max(0, (t - .24 - .22 * fin) / (.76 - .22 * fin))) ** 1.25  # ventre bas, pointe très longue
        (x0, y0), (x1, y1) = axe[max(0, k - 1)], axe[min(n, k + 1)]
        L = math.hypot(x1 - x0, y1 - y0) or 1
        nx, ny = -(y1 - y0) / L, (x1 - x0) / L
        x, y = axe[k]
        G.append((x + nx * w * g, y + ny * w * g)), D.append((x - nx * w * d, y - ny * w * d))
    return [((x * .47 + .5) * N, (1 - .06 - y * .80) * N) for x, y in G + D[::-1]]

def case(arg):
    n, graine = arg
    a = (n + .35) / 16
    im = Image.new("RGBA", (N, N), (44, 12, 118, 0))
    def pose(masque, rgb, force=1.0, flou=0.0):
        m = masque.filter(ImageFilter.GaussianBlur(flou * S)) if flou else masque
        if force != 1:
            m = m.point(lambda v: min(255, round(v * force)))
        im.alpha_composite(Image.merge("RGBA", [Image.new("L", (N, N), c) for c in rgb] + [m]))
    #        fil,            corps,         coeur,        reflet
    TONS = (((86, 58, 224), (34, 10, 102), (24, 6, 78), (48, 20, 140)),
            ((146, 92, 255), (56, 16, 146), (38, 9, 108), (84, 34, 206)),
            ((232, 214, 255), (92, 34, 208), (60, 17, 156), (138, 78, 255)))
    for plan, (g, tons) in enumerate(zip(langues(graine), TONS)):
        L_ = Image.new("L", (N, N))
        for q in g:
            p = contour(q, a)
            if p:
                ImageDraw.Draw(L_).polygon(p, fill=255)
        seuil = lambda m, r, v: m.filter(ImageFilter.GaussianBlur(r * S)).point(lambda x: max(0, min(255, round((x - v * 255) * 14 + 128))))
        masse = ImageChops.lighter(L_, seuil(L_, 9, .46))  # les creux entre deux langues s'arrondissent, les pointes restent vives
        decale = lambda m, x, y: ImageChops.offset(m, round(x * S), round(y * S))
        corps = ImageChops.multiply(seuil(masse, 1.6, .60), decale(masse, 3.4, 2.2))  # fil plus épais à droite, comme éclairé
        creux = ImageChops.multiply(seuil(decale(corps, 3, 7), 8, .66), corps)
        noyau = ImageChops.multiply(seuil(decale(creux, -4, 9), 9, .62), creux)
        pose(masse, (58, 18, 150), .6, 8)  # halo serré
        pose(masse, tons[0]), pose(corps, tons[1], 1, .4), pose(creux, tons[3], .85, .6)
        pose(ImageChops.multiply(seuil(creux, 3, .66), creux), tons[2], 1, .6)  # reflet : un liseré indigo entre corps et coeur
        pose(noyau, ((12, 2, 44), (20, 4, 66), (32, 8, 98))[plan], .9, 2.5)
    A = random.Random(graine + 90)
    for _ in range(13):  # flammèches arrachées
        x, y0, v, t0, l = A.uniform(-.55, .55), A.uniform(.15, .6), A.uniform(.45, .9), A.uniform(.05, .7), A.uniform(.03, .075)
        e = (a - t0) / .34
        if 0 < e < 1:
            y, k = y0 + v * (a - t0), math.sin(math.pi * e)
            x += .10 * math.sin(9 * a + y0 * 20)
            pts = [((px * .47 + .5) * N, (.94 - py * .80) * N) for px, py in ((x, y + l * 1.7 * k), (x + l * .42 * k, y), (x + l * .1, y - l * k), (x - l * .30 * k, y + l * .1))]
            m = Image.new("L", (N, N))
            ImageDraw.Draw(m).polygon(pts, fill=255)
            pose(m, (72, 24, 190), .8, 4), pose(m, A.choice(((190, 156, 255), (104, 66, 240))))
    pied = Image.linear_gradient("L").rotate(180).resize((N, N)).point(lambda v: min(255, max(0, round((v - 14) * 5.2))))  # le pied se fond dans l'armure
    im.putalpha(ImageChops.multiply(im.getchannel("A"), pied))
    im = im.resize((C, C), Image.LANCZOS)
    z = im.getchannel("A")
    assert max(z.crop(b).getextrema()[1] for b in ((0, 0, C, 2), (0, C - 2, C, C), (0, 0, 2, C), (C - 2, 0, C, C))) < 8, f"case {n} : touche le bord"
    return im

def eclats(sortie):
    A, f = random.Random(4), Image.new("RGBA", (1024, 1024), (150, 110, 255, 0))
    for k in range(4):
        q, ang = Image.new("RGBA", (N, N), (150, 110, 255, 0)), sorted(A.uniform(-.25, .25) + 2 * math.pi * i / 6 for i in range(6))
        pts = [(N * (.5 + .17 * A.uniform(.6, 1.1) * math.cos(a)), N * (.5 + .40 * A.uniform(.55, 1.0) * math.sin(a))) for a in ang]
        c = (N * A.uniform(.45, .55), N * A.uniform(.42, .56))
        h = Image.new("L", (N, N))
        ImageDraw.Draw(h).polygon(pts, fill=170)
        q.alpha_composite(Image.merge("RGBA", [Image.new("L", (N, N), v) for v in (92, 40, 230)] + [h.filter(ImageFilter.GaussianBlur(9 * S))]))
        d = ImageDraw.Draw(q)
        for i in range(6):
            d.polygon([pts[i], pts[(i + 1) % 6], c], fill=((252, 248, 255), (206, 184, 255), (132, 84, 246), (78, 34, 190), (168, 130, 255), (232, 220, 255))[(i + k) % 6] + (255,))
        d.line(pts + pts[:1], fill=(255, 255, 255, 255), width=3 * S)
        f.paste(q.resize((C, C), Image.LANCZOS), (k % 2 * C, k // 2 * C))
    f.save(sortie)

if __name__ == "__main__":
    if sys.argv[2:] == ["eclats"]:
        eclats(sys.argv[1]), sys.exit()
    graine = int(sys.argv[2]) if len(sys.argv) > 2 else 7
    f = Image.new("RGBA", (4 * C, 4 * C), (44, 12, 118, 0))
    with ProcessPoolExecutor(8) as ex:
        for k, im in enumerate(ex.map(case, [(n, graine) for n in range(16)])):
            f.paste(im, (k % 4 * C, k // 4 * C))
    f.save(sys.argv[1])
