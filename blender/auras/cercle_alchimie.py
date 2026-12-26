"""Cercle d'alchimie lunaire de l'aura « Lune aux corbeaux » : gravure d'argent sur plaque noire. PNG 1024.
coeur : trois croissants qui portent la pleine lune, posés sur un triangle ; plumes de corbeau (l'oeuvre au noir).
        Se répète tous les 120 degrés : 30 degrés/s, une copie toutes les 4 s.
bord  : échelle graduée, signes, croissants sur le pourtour. Se répète tous les 60 degrés : 15 degrés/s, toutes les 4 s.
Pas d'étoile à cinq ou six branches ni d'étoile dans un croissant : ce sont des symboles religieux ou occultes.
Usage : python cercle_alchimie.py coeur|bord sortie.png"""
import math
import sys
from PIL import Image, ImageChops, ImageDraw, ImageFilter

E, N = 4, 1024
T, C, R = N * E, N * E / 2, N * E * .47
trait, plaque = Image.new("L", (T, T)), Image.new("L", (T, T))  # argent ; noir dessous
d, dp = ImageDraw.Draw(trait), ImageDraw.Draw(plaque)
sin, cos, rad = lambda a: math.sin(math.radians(a)), lambda a: math.cos(math.radians(a)), math.radians
P = lambda r, a: (C + sin(a) * r * R, C - cos(a) * r * R)  # a en degrés, 0 en haut

def repere(r, a, e=1.):  # petit repère posé en (r, a) : x le long du cercle, y vers l'extérieur
    x0, y0 = P(r, a)
    return lambda x, y: (x0 + (x * cos(a) + y * sin(a)) * e * R, y0 + (x * sin(a) - y * cos(a)) * e * R)

def ligne(pts, w, v=255):
    d.line(pts, fill=v, width=max(1, round(w * E)), joint="curve")

def rond(p, q, w=0, v=255, vide=False):  # q en rayons du cercle ; w = 0 : plein ; vide : efface dessous
    b = (p[0] - q * R, p[1] - q * R, p[0] + q * R, p[1] + q * R)
    if vide:
        d.ellipse(b, fill=0), dp.ellipse(b, fill=235)
    if w:
        h = w * E / 2
        d.ellipse((b[0] - h, b[1] - h, b[2] + h, b[3] + h), outline=v, width=round(w * E))
    elif not vide:
        d.ellipse(b, fill=v)

cercle = lambda r, w, v=255: rond((C, C), r, w, v)

def fuseau(pts, w, v=255):  # trait de plume : fin aux deux bouts, plein au milieu
    g, h = [], []
    for k, (x, y) in enumerate(pts):
        (x0, y0), (x1, y1) = pts[max(0, k - 1)], pts[min(len(pts) - 1, k + 1)]
        l = math.hypot(x1 - x0, y1 - y0) or 1
        e = w * E / 2 * math.sin(math.pi * min(1, .06 + .94 * k / (len(pts) - 1))) ** .7
        g.append((x - (y1 - y0) / l * e, y + (x1 - x0) / l * e)), h.append((x + (y1 - y0) / l * e, y - (x1 - x0) / l * e))
    d.polygon(g + h[::-1], fill=v)

def croissant(L, q, q2, dec, sens=90, hachures=0, v=255):
    """Croissant dans le repère L : rayon q, creusé par un rond q2 décalé de `dec` vers `sens` (90 = cornes vers l'extérieur)."""
    x = (dec * dec + q * q - q2 * q2) / (2 * dec)
    a, b = math.degrees(math.acos(x / q)), math.degrees(math.acos((x - dec) / q2))
    n = 60
    dehors = lambda t: L(q * cos(sens + t), q * sin(sens + t))
    dedans = lambda t, r=q2: L(dec * cos(sens) + r * cos(sens + t), dec * sin(sens) + r * sin(sens + t))
    d.polygon([dehors(a + (360 - 2 * a) * k / n) for k in range(n + 1)] + [dedans(360 - b - (360 - 2 * b) * k / n) for k in range(n + 1)], fill=v)
    if hachures:  # ombre gravée le long du creux
        for k in range(1, hachures):
            t = b + (360 - 2 * b) * k / hachures
            l = (q - q2 + dec) * max(0, -cos(t)) ** 1.2 * (.62 if k % 2 else .42)
            if l > .006:
                fuseau([dedans(t, q2 + .003 + l * j / 6) for j in range(7)], 2.4, 0)

def lune(L, q):  # pleine lune gravée : cratères et ombre en traits courbes
    rond(L(0, 0), q)
    for x, y, r in ((-.34, .30, .20), (.22, .46, .13), (.10, -.06, .24), (-.46, -.22, .12), (-.10, -.52, .15), (.02, .74, .07)):
        rond(L(x * q, y * q), r * q, 1.6, 0)
        fuseau([L((x + r * .62 * cos(t)) * q, (y + r * .62 * sin(t)) * q) for t in range(100, 261, 20)], 2.2, 0)
    for k in range(6):  # côté dans l'ombre
        s = .50 + .085 * k
        fuseau([L(q * (s * cos(t) + .30 * (1 - s)), q * .97 * sin(t)) for t in range(-58 + 4 * k, 59 - 4 * k, 6)], 1.5 + .35 * k, 0)

def etoile(p, l, v=255):  # éclat à quatre pointes
    for a in (0, 90):
        q = l if a == 0 else l * .62
        d.polygon([(p[0] + sin(a + b) * r * R, p[1] - cos(a + b) * r * R) for b, r in ((0, q), (90, l * .10), (180, q), (270, l * .10))], fill=v)

def plume(L, long, large):
    fuseau([L(0, long * t / 20) for t in range(-3, 21)], 4)
    f = lambda t: large * math.sin(math.pi * min(1, .12 + .88 * t)) ** .75
    for s in (-1, 1):
        for k in range(20):  # barbes
            t = .06 + .90 * k / 20
            u = min(1, t + .16)
            fuseau([L(s * f(t) * j / 5 * (1 - .10 * (k % 5 == 2)), long * (t + (u - t) * (j / 5) ** 1.3)) for j in range(6)], 2.6, 225)

def coeur():
    rond((C, C), .70, vide=True)
    cercle(.70, 5)
    cercle(.682, 1.8, 190)
    for k in range(120):
        rond(P(.664, k * 3), .0032 if k % 5 else .0060, 0, 210)
    for e, w, v in ((.655, 5, 255), (.612, 1.8, 190)):  # triangle : un seul, jamais deux superposés
        s = [P(e, 60 + 120 * i) for i in range(3)]
        ligne(s + s[:2], w, v)
    cercle(.325, 4.5)
    cercle(.306, 1.8, 190)
    cercle(.165, 4)
    cercle(.150, 1.6, 170)
    for k in range(36):  # rayons du centre, droits et ondulés
        a = k * 10
        if k % 2:
            fuseau([P(.178 + .118 * t / 20, a + 1.5 * math.sin(t / 20 * 4 * math.pi)) for t in range(21)], 3, 220)
        else:
            d.polygon([P(.176, a - 1.7), P(.296, a), P(.176, a + 1.7)], fill=255)
    for i in range(3):
        a = i * 120
        L = repere(.478, a)
        rond(L(0, 0), .150, vide=True)
        croissant(L, .150, .128, .058, 90, 44)
        rond(L(0, .058), .098, 1.8, 200)
        lune(repere(.536, a), .084)
        for k in range(-3, 4):  # rayons au-dessus de la lune
            fuseau([P(.638 - .004 * abs(k) + .018 * t / 4 * (1 if k % 2 else .55), a + k * 2.6) for t in range(5)], 3)
        for s in (-1, 1):  # de part et d'autre
            etoile(P(.585, a + s * 26), .034)
            rond(P(.545, a + s * 32.5), .0065)
            rond(P(.628, a + s * 21), .0050)
            rond(P(.500, a + s * 27), .0050)
            fuseau([P(.60 + .038 * math.sin(math.pi * t / 24), a + s * (31 + 15 * t / 24)) for t in range(25)], 3.4)
            fuseau([P(.585 + .022 * math.sin(math.pi * t / 24), a + s * (34 + 9 * t / 24)) for t in range(25)], 2.2, 200)
        plume(repere(.352, a + 60), .165, .030)
        M = repere(.598, a + 60)  # médaillon sur chaque sommet
        rond(M(0, 0), .064, 4, vide=True)
        rond(M(0, 0), .053, 1.5, 180)
        croissant(M, .040, .034, .020, 0)
        rond(M(.014, 0), .0075)

def signes():  # quatre signes ; y vers l'extérieur
    def argent(L):  # croissant et deux points
        croissant(repere_dans(L, 0, .012), .024, .020, .012, 90)
        rond(L(0, .020), .0065), rond(L(0, -.030), .0055)
    def eau(L):
        ligne([L(-.028, .024), L(.028, .024), L(0, -.030), L(-.028, .024), L(.028, .024)], 3)
        ligne([L(-.030, -.006), L(.030, -.006)], 3)
    def oeuvre(L):  # cercle, point et ondes
        rond(L(0, .012), .019, 3), rond(L(0, .012), .0055)
        for y in (-.018, -.030):
            ligne([L(-.026 + .052 * t / 16, y + .004 * math.sin(t / 16 * 4 * math.pi)) for t in range(17)], 3)
    def sel(L):  # losange et son coeur
        ligne([L(0, .034), L(.022, 0), L(0, -.034), L(-.022, 0), L(0, .034), L(.022, 0)], 3)
        rond(L(0, 0), .0065)
        for s in (-1, 1):
            rond(L(s * .032, 0), .0042)
    return argent, eau, oeuvre, sel

def repere_dans(L, x0, y0):
    return lambda x, y: L(x + x0, y + y0)

def bord():
    b = lambda r: (C - r * R, C - r * R, C + r * R, C + r * R)
    dp.ellipse(b(.885), fill=225), dp.ellipse(b(.735), fill=0)
    cercle(.738, 5)
    cercle(.752, 1.6, 180)
    cercle(.862, 1.6, 180)
    cercle(.878, 5)
    for i in range(6):
        a = i * 60
        for k in range(20):  # échelle des jours
            if k:
                ligne([P(.878, a + 3 * k), P(.900 if k % 5 else .912, a + 3 * k)], 2.6 if k % 5 else 3.6, 235)
        for k in range(3):  # arcs du pourtour
            m = a + 15 + 15 * k
            fuseau([P(.915 + .046 * math.sin(math.pi * t / 30), m - 7.2 + 14.4 * t / 30) for t in range(31)], 4.2)
            fuseau([P(.914 + .026 * math.sin(math.pi * t / 24), m - 5.2 + 10.4 * t / 24) for t in range(25)], 2.2, 200)
            rond(P(.977, m), .0065)
        for k, signe in enumerate(signes()):
            signe(repere(.806, a + 12.6 + 11.6 * k))
        for s in (7.0, 53.0):
            etoile(P(.806, a + s), .030, 235)
        L = repere(.872, a)  # croissant posé sur le bord, cornes vers l'extérieur
        rond(L(0, 0), .078, vide=True)
        croissant(L, .080, .068, .034, 90, 26)
        rond(L(0, .036), .026), rond(L(0, .036), .040, 1.6, 200)
        d.polygon([L(-.006, .082), L(0, .132), L(.006, .082)], fill=255)
        for s in (-1, 1):
            d.polygon([L(s * .026 - .004, .078), L(s * .040, .108), L(s * .026 + .004, .074)], fill=225)

{"coeur": coeur, "bord": bord}[sys.argv[1]]()
c, p = trait.resize((N, N), Image.LANCZOS), plaque.resize((N, N), Image.LANCZOS)
cerne = c.filter(ImageFilter.MaxFilter(5)).filter(ImageFilter.GaussianBlur(1.6))  # noir autour de l'argent : lisible sur sol clair
lueur = c.filter(ImageFilter.GaussianBlur(7)).point(lambda v: round(v * .38))
uni = lambda rgb, m: Image.merge("RGBA", [Image.new("L", (N, N), v) for v in rgb] + [m])
im = Image.new("RGBA", (N, N), (8, 8, 13, 0))
for rgb, m in (((8, 8, 13), p.filter(ImageFilter.GaussianBlur(2)).point(lambda v: round(v * .96))), ((8, 8, 13), cerne.point(lambda v: round(v * .85))), ((176, 184, 206), lueur), ((240, 238, 230), c)):
    im.alpha_composite(uni(rgb, m))
z = im.getchannel("A")
assert max(z.crop(b).getextrema()[1] for b in ((0, 0, N, 2), (0, N - 2, N, N), (0, 0, 2, N), (N - 2, 0, N, N))) < 6, "le cercle touche le bord"
flou, tour = ImageFilter.GaussianBlur(5), 120 if sys.argv[1] == "coeur" else 60
g = im.convert("L")
ecart = ImageChops.difference(g.filter(flou), g.rotate(tour, Image.BICUBIC).filter(flou)).crop((90, 90, N - 90, N - 90)).getextrema()[1]
assert ecart < 34, f"le motif ne se répète pas tous les {tour} degrés (écart {ecart})"
im.save(sys.argv[2])
print(sys.argv[2], im.size)
