"""Cercle de l'aura mythique « Éclipse » : le cadran d'un astronome, gravé de feu rouge sur l'onyx.
coeur : une éclipse totale sous les pieds, sa couronne de lames, et trois soleils dont les rayons rasent la lune (la figure des
        cônes d'ombre). Se répète tous les 120 degrés.
bord  : échelle graduée ; dans l'anneau, le soleil peu à peu mordu par la lune ; lames tournées vers l'extérieur (60 degrés).
Mêmes outils de gravure que cercle_alchimie.py.   Usage : python cercle_eclipse.py coeur|bord sortie.png"""
import math
import os
import sys

from PIL import Image, ImageChops, ImageFilter

src = open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "cercle_alchimie.py"), encoding="utf-8").read()
exec(src[:src.index("def croissant(")] + src[src.index("def etoile("):src.index("def plume(")])
feu = Image.new("L", trait.size)  # ce qui brûle
df = ImageDraw.Draw(feu)

def lame(r, a, long, large, plie=.36, plein=True):
    """Lame courbe des lames 3D, vue de face : base en (r, a), pointe vers l'extérieur, couchée dans le sens du cercle."""
    L, n = repere(r, a), 24
    w = lambda t: large * (math.sin(min(t, .22) / .22 * math.pi / 2) ** .8 if t < .22 else ((1 - t) / .78) ** .82)
    axe = [(plie * long * (k / n) ** 1.8, long * k / n, w(k / n)) for k in range(n + 1)]
    g, h = [L(x - e, y) for x, y, e in axe], [L(x + e, y) for x, y, e in axe]
    dp.polygon(g + h[::-1], fill=245), d.polygon(g + h[::-1], fill=0)
    if plein:  # une face éclairée, l'autre dans l'ombre
        d.polygon(g + [L(x, y) for x, y, _ in axe[::-1]], fill=235)
    ligne(g, 1.8), ligne(h, 2.4), ligne([L(x, y) for x, y, _ in axe], 1.4, 220)

def disque(im, p, q, v):
    im.ellipse((p[0] - q * R, p[1] - q * R, p[0] + q * R, p[1] + q * R), fill=v)

def soleil(p, q, rayons=16, a0=0):
    disque(dp, p, q * 1.9, 235), disque(d, p, q * 1.9, 0)
    for k in range(rayons):
        a, l = a0 + 360 / rayons * k, q * (1.75 if k % 2 == 0 else 1.45)
        b = 360 / rayons * .30
        d.polygon([(p[0] + sin(a + e) * u * R, p[1] - cos(a + e) * u * R) for e, u in ((-b, q * 1.14), (0, l), (b, q * 1.14))], fill=240)
    disque(d, p, q, 255), disque(df, p, q, 255)

def coeur():
    rond((C, C), .70, vide=True)
    cercle(.70, 4.5), cercle(.682, 1.6, 190)
    for q in (.565, .44):  # orbites
        cercle(q, 1.4, 130)
    for k in range(72):
        ligne([P(.682, 5 * k), P(.664 if k % 3 else .650, 5 * k)], 1.6, 190)
    M = .205  # rayon de la lune noire
    for i in range(3):
        a, s, q = 120 * i, .565, .038
        for c in (-1, 1):
            # tangentes communes : bord du soleil, bord de la lune, puis le cône d'ombre qui se referme derrière elle
            for sens, v, w in ((1, 235, 2.6), (-1, 120, 1.4)):  # ombre, puis pénombre
                t = math.degrees(math.acos((M - sens * q) / s))
                x = lambda r0, e: (P(1, e)[0] - C) / R * r0
                y = lambda r0, e: (P(1, e)[1] - C) / R * r0
                sx, sy = x(s, a), y(s, a)
                n = a + c * t
                p0 = (sx + sens * x(q, n), sy + sens * y(q, n))
                p1 = (x(M, n), y(M, n))
                dx, dy = p1[0] - p0[0], p1[1] - p0[1]
                e = 0  # prolonge jusqu'au cercle gradué
                while math.hypot(p1[0] + dx * e, p1[1] + dy * e) < .395:
                    e += .005
                ligne([(C + p0[0] * R, C + p0[1] * R), (C + (p1[0] + dx * e) * R, C + (p1[1] + dy * e) * R)], w, v)
        soleil(P(s, a), q, 16, a)
        for k in range(13):  # arc de graduation autour de chaque soleil
            ligne([P(.612, a - 18 + 3 * k), P(.632 if k % 2 else .640, a - 18 + 3 * k)], 1.8, 210)
        # la lune à trois places de son orbite, de plus en plus près
        for k, (e, g) in enumerate(((36, .0105), (60, .0165), (84, .0105))):
            rond(P(.44, a + e), g, vide=True), rond(P(.44, a + e), g, 2.2, 235)
            disque(d, P(.44, a + e), g * .42, 235)
        etoile(P(.565, a + 60), .034), rond(P(.565, a + 60), .046, 1.4, 170)
    for i in range(24):  # couronne de lames
        lame(M + .012, 15 * i, .118 if i % 2 else .078, .0135 if i % 2 else .010, .42)
    disque(d, (C, C), M + .030, 0), disque(dp, (C, C), M + .030, 250)
    rond((C, C), M + .012, 7), rond((C, C), M + .028, 1.6, 200)
    rond((C, C), M - .010, 1.4, 110)
    b = lambda r: (C - r * R, C - r * R, C + r * R, C + r * R)
    df.ellipse(b(M + .020), outline=255, width=round(6 * E))

def bord():
    b = lambda r: (C - r * R, C - r * R, C + r * R, C + r * R)
    dp.ellipse(b(.905), fill=232), dp.ellipse(b(.725), fill=0)
    cercle(.728, 4.5), cercle(.742, 1.5, 180), cercle(.868, 1.5, 180), cercle(.905, 4.5)
    for k in range(180):
        ligne([P(.905, 2 * k), P(.886 if k % 5 else .868, 2 * k)], 1.8 if k % 5 else 3.0, 230)
    for i in range(6):
        a = i * 60
        # quatre instants de l'éclipse : la lune entre, mord, couvre, sort
        for e, dec in ((7.5, -1.25), (22.5, -.62), (37.5, 0), (52.5, .62)):
            p, q = P(.805, a + e), .040
            if dec == 0:
                soleil(p, q * .72, 20, a + e)
                disque(d, p, q * .66, 0), disque(df, p, q * .62, 0)
            else:
                disque(d, p, q, 240)
                L = repere(.805, a + e)
                disque(d, L(dec * q, .12 * q), q * 1.02, 0)
                rond(p, q, 1.8, 235), rond(p, q * 1.22, 1.2, 130)
            for j in range(3):  # points entre deux instants
                rond(P(.805, a + e + 7.5 + (j - 1) * 1.5), .0045 if j == 1 else .0028, 0, 220)
        for k in range(10):  # lames du pourtour : une longue sur cinq
            m = a + 6 * k
            grand = k % 5 == 0
            lame(.912, m, .083 if grand else .046, .0145 if grand else .0085, .40)

{"coeur": coeur, "bord": bord}[sys.argv[1]]()
c, p, k = (x.resize((N, N), Image.LANCZOS) for x in (trait, plaque, feu))
cerne = c.filter(ImageFilter.MaxFilter(5)).filter(ImageFilter.GaussianBlur(1.6))
uni = lambda rgb, m: Image.merge("RGBA", [Image.new("L", (N, N), v) for v in rgb] + [m])
fois = lambda m, f: m.point(lambda v: min(255, round(v * f)))
NUIT = (7, 2, 5)
im = Image.new("RGBA", (N, N), (60, 4, 10, 0))
for rgb, m in ((NUIT, fois(p.filter(ImageFilter.GaussianBlur(2)), .96)), (NUIT, fois(cerne, .85)), ((214, 10, 22), fois(c.filter(ImageFilter.GaussianBlur(8)), .62)), ((255, 52, 48), c),
               ((255, 176, 146), c.point(lambda v: max(0, v - 205) * 5).filter(ImageFilter.GaussianBlur(.6)).point(lambda v: round(v * .55))), ((255, 26, 30), fois(k.filter(ImageFilter.GaussianBlur(6)), .8)), ((255, 236, 214), k)):
    im.alpha_composite(uni(rgb, m))
z = im.getchannel("A")
assert max(z.crop(q).getextrema()[1] for q in ((0, 0, N, 2), (0, N - 2, N, N), (0, 0, 2, N), (N - 2, 0, N, N))) < 6, "touche le bord"
flou, tour = ImageFilter.GaussianBlur(5), 120 if sys.argv[1] == "coeur" else 60
g = im.convert("L")
ecart = ImageChops.difference(g.filter(flou), g.rotate(tour, Image.BICUBIC).filter(flou)).crop((90, 90, N - 90, N - 90)).getextrema()[1]
assert ecart < 34, f"le motif ne se répète pas tous les {tour} degrés (écart {ecart})"
im.save(sys.argv[2])
print(sys.argv[2], im.size)
