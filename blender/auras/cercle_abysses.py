"""Cercle de l'aura « Appel des abysses » : une vieille carte marine gravée, traits lilas sur encre noire.
coeur : rose des vents à huit pointes (se répète tous les 45 degrés) ; bord : boussole graduée d'où sortent six tentacules (60 degrés).
Mêmes outils de gravure que cercle_alchimie.py.   Usage : python cercle_abysses.py coeur|bord sortie.png"""
import math
import os
import sys

from PIL import Image, ImageChops, ImageFilter

src = open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "cercle_alchimie.py"), encoding="utf-8").read()
exec(src[:src.index("def croissant(")])
magie = Image.new("L", trait.size)  # ce qui luit en rose
dm = ImageDraw.Draw(magie)

def pointe(a, r0, r1, large, w=2.6):
    """Pointe de rose des vents : une moitié pleine, l'autre hachurée, comme sur les cartes gravées."""
    bout, creux = P(r1, a), P(r0, a)
    g, h = P(r0 + large * .9, a - math.degrees(large / (r0 + large))), P(r0 + large * .9, a + math.degrees(large / (r0 + large)))
    contour = [creux, g, bout, h]
    dp.polygon(contour, fill=240), d.polygon(contour, fill=0)
    d.polygon([creux, g, bout], fill=250)
    ligne(contour + contour[:2], w)
    m = lambda p, q, t: (p[0] + (q[0] - p[0]) * t, p[1] + (q[1] - p[1]) * t)
    n = round((r1 - r0) / .021)
    for k in range(1, n):  # hachures de l'ombre
        t = k / n
        ligne([m(creux, bout, t), m(h, bout, max(0, t * 1.12 - .12))], 1.5, 200)

def coeur():
    rond((C, C), .70, vide=True)
    cercle(.70, 4.5), cercle(.684, 1.6, 180)
    for k in range(32):  # lignes de vent qui traversent la carte
        ligne([P(.20, k * 11.25), P(.684, k * 11.25)], 1.3, 90)
    for q in (.60, .47):
        cercle(q, 1.4, 120)
    for i in range(8):
        a = i * 45
        # vagues gravées entre les pointes
        for r0, e in ((.655, 8.5), (.630, 6.5), (.605, 4.5)):
            fuseau([P(r0 + .008 * math.sin(t / 24 * 6 * math.pi), a + 22.5 - e + 2 * e * t / 24) for t in range(25)], 2.6, 220)
        for s in (-1, 1):  # petite volute de part et d'autre de chaque grande pointe
            fuseau([P(.545 + .052 * (1 - t / 26) * math.sin(t / 26 * 7.2), a + s * (8.8 + 3.6 * (1 - t / 26) * math.cos(t / 26 * 7.2))) for t in range(27)], 3.4)
            rond(P(.500, a + s * 13.2), .0055)
        rond(P(.572, a + 22.5), .0085)
        rond(P(.572, a + 22.5), .0165, 1.5, 200)
    for i in range(8):
        pointe(i * 45 + 22.5, .150, .535, .034, 2.2)
    for i in range(8):
        pointe(i * 45, .150, .672, .052)
    rond((C, C), .190, vide=True)
    cercle(.190, 4.5), cercle(.172, 1.6, 180)
    for k in range(40):
        rond(P(.181, k * 9), .0030, 0, 220)
    cercle(.120, 3.5)
    for i in range(8):
        d.polygon([P(.124, i * 45 - 6), P(.168, i * 45), P(.124, i * 45 + 6)], fill=235)

def bras(a, sens, r0, long, gros, tour):
    """Tentacule gravé : sort du cercle en (r0, a), suit le bord, puis s'enroule vers l'extérieur ; ventouses côté intérieur de la boucle."""
    L = repere(r0, a)
    x, y, cap, n, pts = 0, 0, 74, 90, []
    for k in range(n + 1):
        t = k / n
        pts.append((x, y, cap, gros * (1 - t) ** .8 + .0022))
        cap += (-tour[0] * max(0, 1 - t / .34) + tour[1] * max(0, (t - .30) / .70) ** 1.25) / n * 2
        x, y = x + sens * math.cos(rad(cap)) * long / n, y + math.sin(rad(cap)) * long / n
    cote = lambda q, s: L(q[0] - s * math.sin(rad(q[2])) * sens * q[3], q[1] + s * math.cos(rad(q[2])) * q[3])
    contour = [cote(q, 1) for q in pts] + [cote(q, -1) for q in pts[::-1]]
    dp.polygon(contour, fill=240), d.polygon(contour, fill=0)
    fuseau([cote(q, 1.0) for q in pts], 4.2), fuseau([cote(q, -1.0) for q in pts], 5.2)
    ligne([cote(q, 1) for q in pts], 2.0), ligne([cote(q, -1) for q in pts], 2.4)
    for k in range(3, n - 4, 2):  # peau hachurée du côté bombé
        q = pts[k]
        ligne([cote(q, -.95), cote(q, -.95 + .75 * (.7 + .3 * (k % 4 == 1)))], 1.4, 210)
    if sens * a == 0:
        print('rayon max', round(max(math.hypot(p[0] - C, p[1] - C) for p in contour) / R, 3))
    s = 3.0
    while s < n - 6:  # ventouses
        q = pts[int(s)]
        p, e = cote(q, .50), q[3] * .36
        rond(p, e, 1.8, 245)
        b = (p[0] - e * .5 * R, p[1] - e * .5 * R, p[0] + e * .5 * R, p[1] + e * .5 * R)
        dm.ellipse(b, fill=255)
        s += max(1.6, q[3] * .95 / (long / n))

def bord():
    b = lambda r: (C - r * R, C - r * R, C + r * R, C + r * R)
    dp.ellipse(b(.845), fill=228), dp.ellipse(b(.725), fill=0)
    cercle(.728, 4.5), cercle(.742, 1.5, 170), cercle(.800, 1.5, 170), cercle(.838, 4.5)
    for k in range(180):  # boussole : un trait tous les deux degrés
        ligne([P(.838, 2 * k), P(.812 if k % 5 else .800, 2 * k)], 1.8 if k % 5 else 3.0, 225)
    for i in range(6):
        a = i * 60
        for k in range(12):  # houle continue dans l'anneau
            m = a + 5 * k
            fuseau([P(.759 + .021 * math.sin(math.pi * t / 14) ** 1.4, m - 2.6 + 5.4 * t / 14) for t in range(15)], 2.8, 235)
            fuseau([P(.755 + .010 * math.sin(math.pi * t / 10), m - 1.5 + 3.2 * t / 10) for t in range(11)], 1.6, 180)
        for m, q in ((22, .0060), (27, .0044), (31, .0032)):  # gouttes entre les bras
            rond(P(.866 + .0022 * (m - 22), a + m), q)
        fuseau([P(.852 + .012 * math.sin(math.pi * t / 20), a + 19 + 16 * t / 20) for t in range(21)], 2.8, 210)
    for i in range(6):  # un grand bras et un petit, tous dans le même sens : le cercle a l'air de ramper
        bras(i * 60 + 43, 1, .826, .190, .019, (150, 470))
    for i in range(6):
        bras(i * 60, 1, .814, .430, .032, (212, 560))

{"coeur": coeur, "bord": bord}[sys.argv[1]]()
c, p, k = (x.resize((N, N), Image.LANCZOS) for x in (trait, plaque, magie))
cerne = c.filter(ImageFilter.MaxFilter(5)).filter(ImageFilter.GaussianBlur(1.6))
uni = lambda rgb, m: Image.merge("RGBA", [Image.new("L", (N, N), v) for v in rgb] + [m])
fois = lambda m, f: m.point(lambda v: min(255, round(v * f)))
NUIT = (9, 5, 20)
im = Image.new("RGBA", (N, N), (*NUIT, 0))
for rgb, m in ((NUIT, fois(p.filter(ImageFilter.GaussianBlur(2)), .96)), (NUIT, fois(cerne, .85)), ((122, 58, 232), fois(c.filter(ImageFilter.GaussianBlur(8)), .60)), ((206, 178, 255), c),
               ((246, 236, 255), c.point(lambda v: max(0, v - 205) * 5).filter(ImageFilter.GaussianBlur(.6))), ((255, 60, 214), fois(k.filter(ImageFilter.GaussianBlur(5)), .8)), ((255, 128, 232), k)):
    im.alpha_composite(uni(rgb, m))
z = im.getchannel("A")
assert max(z.crop(q).getextrema()[1] for q in ((0, 0, N, 2), (0, N - 2, N, N), (0, 0, 2, N), (N - 2, 0, N, N))) < 6, "touche le bord"
flou, tour = ImageFilter.GaussianBlur(5), 45 if sys.argv[1] == "coeur" else 60
g = im.convert("L")
ecart = ImageChops.difference(g.filter(flou), g.rotate(tour, Image.BICUBIC).filter(flou)).crop((90, 90, N - 90, N - 90)).getextrema()[1]
assert ecart < 34, f"le motif ne se répète pas tous les {tour} degrés (écart {ecart})"
im.save(sys.argv[2])
print(sys.argv[2], im.size)
