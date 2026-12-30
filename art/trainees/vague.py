"""Dessins de Great Wave (traînée épique) : deux crêtes d'estampe japonaise qui s'ouvrent de chaque côté du joueur, et la gerbe d'eau.
  VagueDroite1 / VagueGauche1   la crête monte, s'enroule vers l'extérieur, puis retombe en écume (4 x 4, une fois, en couleurs)
  GerbeEau1                     couronne d'eau, départ et arrivée (4 x 4, une fois, en couleurs), vide au milieu
  NappeEau1                     flaque vue de dessus, bleu de Prusse veiné d'écume (une seule case)
Usage : python art/trainees/vague.py [nom ...]"""
import math
import random
import sys

from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageOps

import dessins as D
from dessins import ICI, S, lisse, masque, pile, px, teinte

NUIT, PRUSSE, BLEU, CIEL, ECUME = (10, 22, 58), (22, 58, 118), (44, 104, 168), (134, 190, 214), (250, 240, 216)


def poly(im, pts, v=255):
    ImageDraw.Draw(im).polygon([px(p) for p in pts], fill=v)


def rond(im, x, y, r, v=255):
    if r > 0.002:
        ImageDraw.Draw(im).ellipse([*px((x - r, y + r)), *px((x + r, y - r))], fill=v)


def gonfle(im, r):
    """contour : la forme élargie de r (unités)"""
    for _ in range(max(1, round(r * S / 2 / 6))):
        im = im.filter(ImageFilter.MaxFilter(13))
    return im


def griffe(im, x, y, a, long, large, courbe):
    """doigt d'écume crochu"""
    pts, n = [(x, y)], 10
    for i in range(n):
        a -= courbe / n
        x, y = x + long / n * math.cos(a), y + long / n * math.sin(a)
        pts.append((x, y))
    D.ruban(im, pts, [large * (1 - i / n) ** 0.7 for i in range(n + 1)], [1] * (n + 1))
    return pts[-1]


def epine(long, tour, x0=-0.34, y0=-0.8, n=60):
    """ligne du milieu de la vague, du pied à la pointe : droite d'abord, puis de plus en plus enroulée"""
    x, y, pts = x0, y0, []
    for i in range(n + 1):
        s = i / n
        a = math.radians(98 - tour * s ** 1.7)
        pts.append((x, y, a, s))
        x, y = x + long / n * math.cos(a), y + long / n * math.sin(a)
    return pts


def vague(k):
    t = k / 15
    monte, tombe = lisse(-0.12, 0.3, t), lisse(0.5, 1, t)
    E = epine(1.75 * monte * (1 - 0.5 * tombe), 120 + 130 * lisse(0, 0.55, t) - 20 * tombe)
    n = len(E)
    large = lambda s: (0.27 * (1 - s) ** 0.75 + 0.035) * (0.55 + 0.45 * monte) * (1 - 0.75 * tombe)
    bord = lambda i, v: (E[i][0] - math.sin(E[i][2]) * large(E[i][3]) * v, E[i][1] + math.cos(E[i][2]) * large(E[i][3]) * v)  # v 1 : dos, -1 : creux
    corps, clair, ciel, ecume, trou = (masque() for _ in range(5))
    poly(corps, [bord(i, 1) for i in range(n)] + [bord(i, -1) for i in reversed(range(n))])
    # rayures de l'estampe : elles suivent la vague du pied jusqu'à la crête
    for v0, w, im in ((-0.72, 0.2, ciel), (-0.2, 0.17, clair), (0.22, 0.13, ciel), (0.62, 0.15, clair)):
        ii = range(3, n - 6)
        D.ruban(im, [bord(i, v0) for i in ii], [w * large(E[i][3]) * math.sin(math.pi * (i - 3) / (n - 9)) ** 0.5 for i in ii], [1] * len(ii))
    # écume : bourrelet sur le dos de la crête et griffes qui se referment vers le creux
    for i in range(int(n * 0.42), n):
        g = random.Random(f"bulle{i}")
        x, y = bord(i, 0.95)
        rond(ecume, x + g.uniform(-0.012, 0.012), y + g.uniform(-0.012, 0.012), g.uniform(0.028, 0.058) * lisse(0.4, 0.62, E[i][3]) * monte * (1 - 0.3 * tombe))
    for j in range(15):
        g = random.Random(f"griffe{j}-2")
        i = int((n - 1) * (0.5 + 0.5 * j / 14))
        x, y = bord(i, 0.8 - 1.5 * lisse(0.75, 1, E[i][3]) * (j % 2))
        a, l = E[i][2] + g.uniform(0.15, 0.75) * (1 if j % 2 == 0 else -0.6), g.uniform(0.13, 0.25) * monte * (1 - 0.5 * tombe)
        bx, by = griffe(ecume, x, y, a, l, 0.036 * (0.4 + 0.6 * monte), g.uniform(1.3, 2.3))
        for h in (0.45, 0.75):  # petits doigts
            griffe(ecume, x + (bx - x) * h, y + (by - y) * h, a - g.uniform(0.2, 1.3), l * 0.42, 0.017 * monte, 1.8)
    for j in range(26):  # gouttes jetées par la crête, qui retombent
        g = random.Random(f"goutte{j}")
        u = (t - 0.12 - 0.3 * g.random()) / 0.62
        a0, v = g.uniform(0.1, 1.9), g.uniform(0.3, 0.75)
        x, y = -0.02 + g.uniform(-0.2, 0.3) + v * math.cos(a0) * u, 0.42 + g.uniform(-0.15, 0.15) + v * math.sin(a0) * u - 1.1 * u * u
        if 0 < u < 1 and y > -0.82:
            rond(ecume, max(-0.9, min(0.9, x)), min(0.88, y), g.uniform(0.012, 0.03) * (1 - u) ** 0.4)
    for j in range(22):  # mousse au pied, qui s'étale quand la vague retombe
        g = random.Random(f"pied{j}")
        q = lisse(0, 0.25, t) * (0.5 + 0.8 * lisse(0.45, 0.8, t)) * (1 - lisse(0.78, 1.02, t + 0.12 * g.random()))
        rond(ecume, -0.3 + g.uniform(-0.3, 0.3) * (1 + 0.9 * tombe) + 0.25 * tombe, -0.8 + 0.09 * g.random() * (1 + tombe), g.uniform(0.045, 0.085) * q)
    for j in range(int(46 * lisse(0.55, 1, t))):  # la vague se troue en retombant
        g = random.Random(f"trou{j}")
        rond(trou, *bord(g.randrange(4, n), g.uniform(-1, 1)), g.uniform(0.02, 0.07) * (0.6 + tombe))
    return estampe(ImageChops.subtract(corps, trou), clair, ciel, ecume, lisse(1.02, 0.86, t))


def estampe(corps, clair, ciel, ecume, force):
    """aplats d'estampe : contour nuit, bleu de Prusse, rayures, écume crème ombrée par dessous"""
    clair, ciel = ImageChops.multiply(clair, corps), ImageChops.multiply(ciel, corps)
    ombre = ImageChops.subtract(ecume, ImageChops.offset(ecume, 0, -9))
    im = pile(teinte(gonfle(ImageChops.lighter(corps, ecume), 0.014), NUIT), teinte(corps, PRUSSE), teinte(clair, BLEU), teinte(ciel, CIEL), teinte(ecume, ECUME), teinte(D.fois(ombre, 0.75), CIEL))
    im.putalpha(D.fois(im.getchannel("A"), force))
    return im


def gerbe(k):
    """langues d'eau en éventail, courtes au milieu (le joueur), hautes sur les côtés"""
    t = k / 15
    corps, ciel, ecume = masque(), masque(), masque()
    pousse, tombe = lisse(-0.15, 0.28, t), lisse(0.35, 1, t)
    for j in range(13):
        g, u = random.Random(f"langue{j}"), (j - 6) / 6
        a, x, y = math.pi / 2 - u * 0.5 + g.uniform(-0.08, 0.08), 0.36 * u * (1 + 0.35 * t), -0.72
        long = (0.3 + 0.55 * abs(u) ** 0.8 * (1.25 - 0.45 * abs(u))) * g.uniform(0.75, 1.1) * pousse * (1 - 0.55 * tombe)
        c, pts = -u * g.uniform(0.5, 1) * (0.5 + 0.8 * tombe), []
        for i in range(21):
            pts.append((x, max(-0.8, y - 0.55 * tombe ** 2 * i / 20)))
            x, y = x + long / 20 * math.cos(a + c * i / 20), y + long / 20 * math.sin(a + c * i / 20)
        w = 0.085 * g.uniform(0.7, 1.15) * (1 - 0.8 * tombe)
        D.ruban(corps, pts, [w * (1 - i / 20) ** 0.55 + 0.006 for i in range(21)], [1] * 21)
        D.ruban(ciel, pts[1:17], [0.32 * w * math.sin(math.pi * i / 15) for i in range(16)], [1] * 16)
        for i in range(12, 21):
            rond(ecume, *pts[i], g.uniform(0.018, 0.042) * pousse * (1 - 0.4 * tombe))
        for h in range(3):
            v = 0.35 * t * (1 + h)
            y2 = pts[-1][1] + v * 0.6 - 0.9 * max(0, t - 0.2) ** 2 * (1 + h)
            if t > 0.12 and y2 > -0.8:
                rond(ecume, max(-0.9, min(0.9, pts[-1][0] + u * v * 0.5 + g.uniform(-0.06, 0.06))), min(0.9, y2), g.uniform(0.012, 0.03) * lisse(1.02, 0.6, t))
    for j in range(30):
        g = random.Random(f"mousse{j}")
        rond(ecume, g.uniform(-0.4, 0.4) * (1 + 0.6 * t), -0.76 + 0.07 * g.random(), g.uniform(0.025, 0.065) * pousse * lisse(1.05, 0.7, t + 0.15 * g.random()))
    return estampe(corps, masque(), ciel, ecume, lisse(1.04, 0.88, t))


def nappe(_):
    """flaque au bord déchiqueté ; les veines d'écume passent entre des bulles d'eau (cellules de Voronoï)"""
    n, g, bord = S * 3 // 8, random.Random(3), D.bruit1("nappe", 18)
    pts = [(g.uniform(-1, 1), g.uniform(-1, 1)) for _ in range(80)]
    net = lambda v: min(255, max(0, int(255 * v / 0.01)))
    eau, ecume = bytearray(n * n), bytearray(n * n)
    for l in range(n):
        y = 1 - 2 * l / n
        for c in range(n):
            x = 2 * c / n - 1
            ray = math.hypot(x, y)
            limite = 0.55 + 0.4 * bord((math.atan2(y, x) / D.TAU + 0.5) * 18)
            if ray < limite:
                a, b = x + 0.05 * math.sin(9 * y + 1) + 0.02 * math.sin(23 * y), y + 0.05 * math.sin(8 * x) + 0.02 * math.sin(21 * x)
                d1, d2 = sorted((a - p) ** 2 + (b - q) ** 2 for p, q in pts)[:2]
                eau[l * n + c] = int(net(limite - ray) * (0.8 - 0.35 * lisse(0.6, 1, ray / limite)))
                veine = net(0.012 + 0.03 * ray - math.sqrt(d2) + math.sqrt(d1)) * (0.35 + 0.65 * ray)
                ecume[l * n + c] = int(min(net(limite - ray), max(veine, net(0.014 - abs(limite - 0.02 - ray)))))
    eau, ecume = (Image.frombytes("L", (n, n), bytes(b)).resize((S, S), Image.BICUBIC) for b in (eau, ecume))
    return pile(teinte(eau, PRUSSE), teinte(ImageChops.multiply(ImageChops.offset(ecume, 7, 9), eau), NUIT), teinte(ecume, ECUME))


D.DESSINS = {"NappeEau1": (nappe, 1, 512), "VagueDroite1": (vague, 4, 1024), "GerbeEau1": (gerbe, 4, 1024)}

def miroir(nom, sortie):
    """chaque case retournée, à sa place : Roblox ne sait pas le faire"""
    im = Image.open(f"{ICI}/{nom}.png")
    c, autre = im.width // 4, Image.new("RGBA", im.size)
    for k in range(16):
        b = (k % 4 * c, k // 4 * c)
        autre.paste(ImageOps.mirror(im.crop((*b, b[0] + c, b[1] + c))), b)
    autre.save(f"{ICI}/{sortie}.png", optimize=True)


if __name__ == "__main__":
    for nom in sys.argv[1:] or D.DESSINS:
        D.dessiner(nom)
        if nom == "VagueDroite1":
            miroir(nom, "VagueGauche1")
