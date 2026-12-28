"""Cercles magiques gravés des épiques E4 (renard), E5 (temps) et E6 (cerf, sagittaire), et des légendaires L3 (marionnettiste) L4 (gardien) et L5 (samouraï). PNG 1024, trois encres : plaque sombre, métal clair, laque de couleur.
Chaque dessin se répète tous les `pas` degrés (vérifié) : il peut tourner sans qu'on voie les copies se relayer.
Usage : python cercles_epiques.py nom dossier   (noms : voir DESSINS, en bas)"""
import math
import sys

from PIL import Image, ImageChops, ImageDraw, ImageFilter

E, N = 4, 1024
T, C, R = N * E, N * E / 2, N * E * .47
sin, cos = lambda a: math.sin(math.radians(a)), lambda a: math.cos(math.radians(a))
P = lambda r, a: (C + sin(a) * r * R, C - cos(a) * r * R)  # a en degrés, 0 en haut, sens des aiguilles
plaque, metal, laque = (Image.new("L", (T, T)) for _ in range(3))
dp, d, dl = (ImageDraw.Draw(m) for m in (plaque, metal, laque))

def repere(r, a, tour=0.0, e=1.0):
    """Petit repère posé en (r, a) : x le long du cercle, y vers l'extérieur ; `tour` le fait pivoter."""
    x0, y0 = P(r, a)
    def L(x, y):
        x, y = x * cos(tour) + y * sin(tour), y * cos(tour) - x * sin(tour)
        return x0 + (x * cos(a) + y * sin(a)) * e * R, y0 + (x * sin(a) - y * cos(a)) * e * R
    return L

def ligne(pts, w, v=255, sur=None):
    (sur or d).line(pts, fill=v, width=max(1, round(w * E)), joint="curve")

def rond(p, q, w=0, v=255, sur=None, vide=False):
    b = (p[0] - q * R, p[1] - q * R, p[0] + q * R, p[1] + q * R)
    if vide:
        d.ellipse(b, fill=0), dl.ellipse(b, fill=0), dp.ellipse(b, fill=235)
    if w:
        h = w * E / 2
        (sur or d).ellipse((b[0] - h, b[1] - h, b[2] + h, b[3] + h), outline=v, width=round(w * E))
    elif not vide:
        (sur or d).ellipse(b, fill=v)

cercle = lambda r, w, v=255, sur=None: rond((C, C), r, w, v, sur)

def fuseau(pts, w, v=255, sur=None, bout=.06):
    """Trait de burin : fin aux deux bouts, plein au milieu."""
    g, h = [], []
    for k, (x, y) in enumerate(pts):
        (x0, y0), (x1, y1) = pts[max(0, k - 1)], pts[min(len(pts) - 1, k + 1)]
        l = math.hypot(x1 - x0, y1 - y0) or 1
        e = w * E / 2 * math.sin(math.pi * min(1, bout + (1 - bout) * k / (len(pts) - 1))) ** .7
        g.append((x - (y1 - y0) / l * e, y + (x1 - x0) / l * e)), h.append((x + (y1 - y0) / l * e, y - (x1 - x0) / l * e))
    (sur or d).polygon(g + h[::-1], fill=v)

def forme(pts, w=0, v=255, sur=None, vide=False):
    """Contour plein, ou au trait si w ; `vide` efface ce qu'il y a dessous."""
    if vide:
        d.polygon(pts, fill=0), dl.polygon(pts, fill=0), dp.polygon(pts, fill=235)
    if w:
        ligne(list(pts) + list(pts[:2]), w, v, sur)
    elif not vide:
        (sur or d).polygon(pts, fill=v)

def eclat(p, l, v=255, a0=0, creux=.10):  # étoile à quatre pointes
    for a, q in ((0, l), (90, l * .62)):
        d.polygon([(p[0] + sin(a0 + a + b) * r * R, p[1] - cos(a0 + a + b) * r * R) for b, r in ((0, q), (90, l * creux), (180, q), (270, l * creux))], fill=v)

def anneau(r0, r1, v=235):
    b = lambda r: (C - r * R, C - r * R, C + r * R, C + r * R)
    dp.ellipse(b(r1), fill=v), dp.ellipse(b(r0), fill=0)

arc = lambda r, a0, a1, n=40: [P(r, a0 + (a1 - a0) * k / n) for k in range(n + 1)]

# ---------- E4 : laque japonaise ; neuf queues en tourbillon, vagues en écailles, flammes ----------
def flamme(L, h, l, sur=None, w=0, v=255, vide=False, penche=.0):
    """Langue de feu : ventre rond, pointe qui se rabat."""
    g, n = [], 26
    for s in (-1, 1):
        q = []
        for k in range(n + 1):
            t = k / n
            x = l * math.sin(math.pi * t ** .62) ** .9 * (1 - .35 * t) * s
            q.append(L(x + penche * t ** 2 * h + .10 * l * math.sin(2 * math.pi * t) * 2, h * t))
        g += q if s < 0 else q[::-1]
    forme(g, w, v, sur, vide)

def queue(a, r0, r1, sens, large):
    """Queue de renard : corps de laque, mèches gravées, pointe claire."""
    n = 60
    axe = [(r0 + (r1 - r0) * math.sin(math.pi / 2 * (k / n)) ** .9, a + sens * (k / n) ** 1.35) for k in range(n + 1)]
    pts = [P(*q) for q in axe]
    ep = lambda t: large * (.12 + .88 * math.sin(math.pi * t ** 1.35) ** .85) * (1 if t < .8 else 1 - ((t - .8) / .2) ** 2 * .9)
    def cote(k, s):
        (x0, y0), (x1, y1) = pts[max(0, k - 1)], pts[min(n, k + 1)]
        l = math.hypot(x1 - x0, y1 - y0)
        e = ep(k / n) * R * s
        return pts[k][0] - (y1 - y0) / l * e, pts[k][1] + (x1 - x0) / l * e
    tour = [cote(k, 1) for k in range(n + 1)] + [cote(k, -1) for k in range(n, -1, -1)]
    forme(tour, vide=True)
    forme(tour, sur=dl)
    dents = [cote(k, .98) for k in range(n, 43, -1)]  # pointe claire, bord en dents comme un pelage
    for i in range(7):
        s = .98 - 1.96 * i / 6
        dents += [cote(44 + (3 if i % 2 else -4), s)]
    dents += [cote(k, -.98) for k in range(44, n + 1)]
    forme(dents)
    for i in range(-3, 4):  # mèches
        fuseau([cote(k, i / 4.2 + .06 * math.sin(k / 5 + i)) for k in range(7 + 3 * abs(i), 40 - 2 * abs(i))], 2.6, 0, dl)
        fuseau([cote(k, i / 4.2 + .06 * math.sin(k / 5 + i)) for k in range(48, 57 - abs(i))], 2.2, 0)
    ligne(tour + tour[:2], 3.4)

def renard_coeur():
    rond((C, C), .70, vide=True)
    cercle(.70, 5), cercle(.682, 1.8, 190)
    for i in range(9):
        a = i * 40
        flamme(repere(.565, a + 63, 0), .080, .021, dl), flamme(repere(.565, a + 63, 0), .080, .021, w=2.2)
        for k in range(8):
            rond(P(.662, a + 5 * k), .0032 if k % 4 else .0062, 0, 220)
    for i in range(9):
        queue(i * 40, .165, .640, 78, .078)
    rond((C, C), .178, vide=True)
    cercle(.178, 4.5), cercle(.160, 1.8, 200)
    for i in range(18):
        a = i * 20
        fuseau([P(.085 + .065 * t / 10, a + 6 * math.sin(math.pi * t / 10)) for t in range(11)], 5 if i % 2 else 3.4, 235, dl if i % 2 else d)
    cercle(.078, 3), rond((C, C), .040, 0, 255, dl)

def renard_bord():
    anneau(.735, .885)
    cercle(.738, 5), cercle(.752, 1.6, 180), cercle(.866, 1.6, 180), cercle(.880, 5)
    for rang in range(3):  # vagues en écailles, trois rangs qui se recouvrent, du bord vers le centre
        r = .846 - .034 * rang
        for k in range(48):
            a = k * 7.5 + (3.75 if rang % 2 else 0)
            L = repere(r, a)
            q = .053
            demi = [L(q * cos(t), -q * .10 + q * .62 * -sin(t) + .020) for t in range(180, 361, 12)]
            demi = [L(q * cos(t), .018 - q * .75 + q * .80 * sin(t)) for t in range(0, 181, 12)]
            forme(demi, vide=True)
            forme(demi, 2.4)
            forme([L(q * .66 * cos(t), .018 - q * .75 + q * .54 * sin(t)) for t in range(0, 181, 12)], sur=dl)
            forme([L(q * .30 * cos(t), .018 - q * .75 + q * .25 * sin(t)) for t in range(0, 181, 12)], v=235)
    cercle(.738, 5), cercle(.752, 1.6, 180)
    for i in range(24):  # flammes du pourtour : une grande, une petite
        a, g = i * 15, i % 2 == 0
        L = repere(.888, a, 16)
        h, l = (.098, .028) if g else (.060, .019)
        flamme(L, h, l, vide=True), flamme(L, h, l, dl), flamme(L, h, l, w=3)
        flamme(repere(.892, a, 16), h * .48, l * .45)
        if not g:
            rond(P(.966, a + 2), .0055)

# ---------- E5 : mouvement de montre ; roues dentées, ponts, rubis ----------
def roue(p, q, dents, a0=0.0, h=.020, w=3, sur=None, plein=None):
    """Roue dentée de rayon q (en rayons du cercle) centrée en p, dents taillées droites."""
    pts = []
    pas = 360 / dents
    for k in range(dents):
        for f, r in ((-.50, q - h / 2), (-.27, q - h / 2), (-.17, q + h / 2), (.17, q + h / 2), (.27, q - h / 2)):
            a = a0 + (k + f) * pas
            pts.append((p[0] + sin(a) * r * R, p[1] - cos(a) * r * R))
    if plein is not None:
        forme(pts, vide=True)
        if plein:
            forme(pts, v=plein, sur=dl)
    forme(pts, w, sur=sur)

def bras(p, q0, q1, nb, a0, courbe, l0, l1):
    """Rayons courbes d'une roue, évidés entre deux traits."""
    for k in range(nb):
        a = a0 + 360 * k / nb
        f = lambda t, s: (lambda r, b: (p[0] + sin(b) * r * R, p[1] - cos(b) * r * R))(q0 + (q1 - q0) * t, a + courbe * t + s * math.degrees((l0 + (l1 - l0) * t) / max(.02, q0 + (q1 - q0) * t)))
        forme([f(t / 12, 1) for t in range(13)] + [f(t / 12, -1) for t in range(12, -1, -1)], v=245)

def rubis(p, q):
    rond(p, q * 1.65, vide=True), rond(p, q * 1.65, 2.4), rond(p, q, 0, 255, dl), rond((p[0] - q * .3 * R, p[1] - q * .3 * R), q * .28)

def temps_coeur():
    rond((C, C), .70, vide=True)
    cercle(.70, 5)
    pts = []  # couronne à dents rentrantes, les satellites y engrènent
    for k in range(90):
        for f, r in ((-.5, .676), (-.25, .676), (-.16, .654), (.16, .654), (.25, .676)):
            pts.append(P(r, (k + f) * 4))
    forme(pts, 2.8)
    for k in range(3):  # côtes de Genève : fines rayures courbes
        for j in range(11):
            fuseau(arc(.36 + .027 * j, k * 120 + 34 + 1.2 * abs(j - 5), k * 120 + 86 - 1.2 * abs(j - 5)), 2.0, 105)
    for i in range(3):
        a = i * 120
        p = P(.478, a)
        rond(p, .200, vide=True)
        roue(p, .176, 24, a + 7.5, .026, 3.4, plein=0)
        rond(p, .148, 2.2, 210)
        bras(p, .050, .148, 5, a, 26, .010, .013)
        rond(p, .050, 3)
        rubis(p, .021)
        q = P(.520, a + 60)  # pont vissé entre deux satellites
        L = repere(.520, a + 60)
        pont = [L(.150 * cos(t) * (1 + .25 * abs(cos(t))), .070 * sin(t) - .045 * cos(t) ** 2) for t in range(0, 360, 8)]
        forme(pont, vide=True), forme(pont, 3.2), forme([L(.86 * (.150 * cos(t) * (1 + .25 * abs(cos(t)))), .80 * (.070 * sin(t)) - .045 * cos(t) ** 2) for t in range(0, 360, 8)], 1.5, 170)
        for s in (-1, 1):  # vis
            o = L(s * .135, -.042)
            rond(o, .017, 2.4), ligne([(o[0] - .011 * R * cos(30 * s + a), o[1] - .011 * R * sin(30 * s + a)), (o[0] + .011 * R * cos(30 * s + a), o[1] + .011 * R * sin(30 * s + a))], 3)
        rubis(L(0, .004), .017)
    roue((C, C), .268, 36, 5, .026, 3.6, plein=0)
    cercle(.236, 2.2, 210)
    bras((C, C), .092, .236, 6, 0, -34, .012, .016)
    cercle(.092, 3.4)
    for k in range(66):  # ressort spiral
        t = k / 65
        if k:
            ligne([P(.030 + .054 * u, 1080 * u) for u in (t - 1 / 65, t)], 1.6, 0 if t < .02 else 220)
    rubis((C, C), .018)

def temps_bord():
    anneau(.735, .900)
    cercle(.738, 5), cercle(.752, 1.6, 180), cercle(.838, 1.8, 200), cercle(.852, 3.4)
    for k in range(60):
        a = k * 6
        if k % 5:
            ligne([P(.852, a), P(.872, a)], 2.6, 235)
        for j in range(1, 4):
            ligne([P(.852, a + 1.5 * j), P(.862, a + 1.5 * j)], 1.4, 170)
    for i in range(12):  # index taillés en losange, coeur lumineux
        a = i * 30
        L = repere(.795, a)
        grand = i % 3 == 0
        h, l = (.040, .017) if grand else (.034, .010)
        for s in ((-.013, .013) if grand else (0,)):
            los = [L(s * 1.6 + x, y) for x, y in ((0, h), (l * .8, 0), (0, -h), (-l * .8, 0))]
            forme(los), forme([L(s * 1.6 + x * .5, y * .62) for x, y in ((0, h), (l * .8, 0), (0, -h), (-l * .8, 0))], v=0), forme([L(s * 1.6 + x * .5, y * .62) for x, y in ((0, h), (l * .8, 0), (0, -h), (-l * .8, 0))], sur=dl)
        for s in (-1, 1):  # volutes gravées
            fuseau([P(.795 + .020 * math.sin(math.pi * t / 16) - .010, a + s * (5 + 9 * t / 16)) for t in range(17)], 3.2, 225)
            fuseau([P(.795 - .020 * math.sin(math.pi * t / 14) + .012, a + s * (6.5 + 7 * t / 14)) for t in range(15)], 2, 170)
    roue((C, C), .925, 72, 0, .040, 4.2)
    cercle(.893, 2.4, 220)
    for i in range(12):
        rond(P(.795, i * 30 + 15), .0085, 0, 255, dl), rond(P(.795, i * 30 + 15), .0135, 1.8)

# ---------- E6 : astrolabe ; araignée ajourée, constellations, ramures ----------
def bois(axe, w, tines, v=255):
    """Bois de cerf : une perche courbe `axe(t)` et ses andouillers (place sur la perche, longueur, écart en degrés), en polaire."""
    fuseau([P(*axe(k / 40)) for k in range(41)], w, v, bout=.34)
    for t0, h, e in tines:
        r, a = axe(t0)
        fuseau([P(r + h * (k / 16) ** 1.15, a + e * math.sin(math.pi / 2 * k / 16)) for k in range(17)], w * .72, v, bout=.36)

def cerf_coeur():
    rond((C, C), .70, vide=True)
    cercle(.70, 5), cercle(.682, 1.6, 180)
    for k in range(120):
        ligne([P(.682, k * 3), P(.664 if k % 5 else .650, k * 3)], 1.8 if k % 5 else 2.8, 210)
    for i in range(3):  # grands cercles décalés : le tracé d'un ciel
        p = P(.250, i * 120 + 60)
        for q, v in ((.390, 105), (.290, 75), (.185, 60)):
            rond(p, q, 1.5, v)
    for i in range(3):
        a = i * 120
        for s in (-1, 1):  # une ramure entière, ouverte comme une lyre
            axe = lambda t, s=s: (.175 + .455 * t, a + s * (4 + 47 * math.sin(math.pi / 2 * t) ** 1.25 - 15 * t ** 4))
            bois(axe, 11, ((.10, .12, -s * 5), (.34, .19, -s * 13), (.55, .175, -s * 12), (.74, .115, -s * 8)))
            bois(lambda t, s=s: (axe(.60 + .10 * t)[0] + .10 * t, axe(.60)[1] + s * 9 * t), 5, ())
        eclat(P(.575, a), .088, a0=a), rond(P(.575, a), .013, 0, 255, dl)
        rond(P(.300, a), .011), rond(P(.300, a), .019, 1.6, 200)
        pts = [P(r, a + b) for r, b in ((.285, 60), (.385, 50), (.440, 62), (.520, 52), (.505, 70), (.600, 60))]  # constellation entre deux ramures
        for u, w in ((0, 1), (1, 2), (2, 3), (2, 4), (3, 5), (4, 5)):
            ligne([pts[u], pts[w]], 1.9, 175)
        for q in pts:
            rond(q, .0135, vide=True), rond(q, .0090)
        rond(pts[2], .021, vide=True), eclat(pts[2], .050, a0=a + 60), rond(pts[2], .0105, 0, 255, dl)
    rond((C, C), .165, vide=True)
    cercle(.165, 4.5), cercle(.148, 1.6, 190)
    for k in range(18):
        d.polygon([P(.060, k * 20 - 6), P(.128 if k % 2 == 0 else .098, k * 20), P(.060, k * 20 + 6)], fill=255 if k % 2 == 0 else 190)
    cercle(.052, 2.6), rond((C, C), .030, 0, 255, dl)

def cerf_bord():
    anneau(.735, .885)
    cercle(.738, 5), cercle(.750, 1.5, 170), cercle(.866, 1.5, 170), cercle(.880, 5)
    formes = [((-13, -.020), (-8, .028), (-2, .006), (4, .034), (11, -.012)), ((-12, .026), (-6, -.022), (0, .020), (6, -.010), (12, .028))]
    for i in range(6):
        for m in range(2):
            a = i * 60 + 30 * m
            pts = [P(.808 + y, a + x) for x, y in formes[m]]
            ligne(pts, 2.0, 190)
            for j, q in enumerate(pts):
                if j == 2 + m:
                    rond(q, .012, vide=True), eclat(q, .036, a0=a), rond(q, .0075, 0, 255, dl)
                else:
                    rond(q, .0125, vide=True), rond(q, .0088)
            for x, y in ((-10, -.034), (1, -.030), (8, .036), (-4, .038)):
                rond(P(.808 + y, a + x), .0034, 0, 210)
        for k in range(20):
            ligne([P(.880, i * 60 + 3 * k), P(.898 if k % 5 else .908, i * 60 + 3 * k)], 2.4 if k % 5 else 3.4, 230)
        for m in range(2):  # ramures couchées sur le pourtour
            a = i * 60 + 30 * m + 4
            bois(lambda t: (.902 + .030 * t + .020 * math.sin(math.pi * t), a + 23 * t), 8, ((.14, .050, 1.0), (.36, .072, 2.0), (.58, .068, 2.4), (.78, .050, 2.2)))
            rond(P(.904, a - .5), .014, vide=True), rond(P(.904, a - .5), .011, 0, 255, dl), rond(P(.904, a - .5), .016, 1.8)

# ---------- E6 bis : Sagittaire ; l'arme du symbole, la vraie constellation (la « théière »), pointes de flèche ----------
def arme(L, e, w=1.0):
    """L'arc et la flèche du symbole, gravés : L place (x, y) à partir du talon, e est l'échelle."""
    from sagittaire import POIGNEE, POINTE, TALON, barbe, branche
    M = lambda x, z: L(x * e, (z - TALON) * e)
    for s in (-1, 1):
        ligne([M(0, TALON + .05), M(*branche(.98, s))], 1.5 * w, 190)
        fuseau([M(*branche(k / 30, s)) for k in range(31)], 8 * w, bout=.45)
        for t, h in ((.22, .15), (.42, .13), (.62, .10)):
            x, z = branche(t, s)
            fuseau([M(x + s * h * .8 * u / 6, z + h * u / 6) for u in range(7)], 4 * w, bout=.4)
        lame = [barbe(k / 20, s) for k in range(21)]
        fuseau([M(*q) for q in lame], 13 * w, bout=.30), fuseau([M(*q) for q in lame[2:17]], 5 * w, 0), fuseau([M(*q) for q in lame[2:17]], 5 * w, 255, dl)
        for k in range(6):
            z = -.68 - .055 * k
            fuseau([M(s * .16 * u / 8, z - .17 * u / 8) for u in range(9)], 3.6 * w, bout=.45)
        rond(M(*branche(1, s)), .010 * w, 0, 255, dl)
    ligne([M(0, TALON), M(0, POINTE - .1)], 4.2 * w)
    forme([M(*q) for q in ((0, POINTE + .12), (.055, POINTE - .06), (0, POINTE - .16), (-.055, POINTE - .06))], vide=True), forme([M(*q) for q in ((0, POINTE + .12), (.055, POINTE - .06), (0, POINTE - .16), (-.055, POINTE - .06))], sur=dl)
    rond(M(0, POIGNEE), .013 * w, vide=True), rond(M(0, POIGNEE), .011 * w, 0, 255, dl)

THEIERE = ((.95, .10), (.55, .25), (.50, -.35), (.25, .75), (-.20, .35), (-.35, -.35), (-.55, .45), (-.75, -.10))
def theiere(L, e, w=1.0):
    for a, b in ((0, 1), (0, 2), (1, 2), (1, 3), (3, 4), (1, 4), (4, 5), (2, 5), (4, 6), (6, 7), (7, 5)):
        ligne([L(THEIERE[a][0] * e, THEIERE[a][1] * e), L(THEIERE[b][0] * e, THEIERE[b][1] * e)], 1.8 * w, 175)
    for i, (x, y) in enumerate(THEIERE):
        p = L(x * e, y * e)
        rond(p, .0125 * w, vide=True)
        if i in (2, 6):  # ses deux étoiles les plus vives
            eclat(p, .044 * w), rond(p, .0085 * w, 0, 255, dl)
        else:
            rond(p, .0085 * w)

def sagittaire_coeur():
    rond((C, C), .70, vide=True)
    cercle(.70, 5), cercle(.682, 1.6, 180)
    for k in range(120):
        ligne([P(.682, k * 3), P(.664 if k % 5 else .650, k * 3)], 1.8 if k % 5 else 2.8, 210)
    for i in range(3):
        for q, v in ((.390, 95), (.290, 70), (.185, 55)):
            rond(P(.250, i * 120 + 60), q, 1.4, v)
    for i in range(3):  # trois arcs en ronde, chaque flèche poursuit la suivante
        arme(repere(.300, i * 120 - 38, 38), .205, .95)
        theiere(repere(.300, i * 120 + 52, 0), .105)
        rond(P(.600, i * 120 + 78), .006), eclat(P(.560, i * 120 + 92), .036), eclat(P(.235, i * 120 + 88), .026)
    rond((C, C), .165, vide=True)
    cercle(.165, 4.5), cercle(.148, 1.6, 190)
    for k in range(18):
        d.polygon([P(.060, k * 20 - 6), P(.128 if k % 2 == 0 else .098, k * 20), P(.060, k * 20 + 6)], fill=255 if k % 2 == 0 else 190)
    cercle(.052, 2.6), rond((C, C), .030, 0, 255, dl)

def sagittaire_bord():
    anneau(.735, .885)
    cercle(.738, 5), cercle(.750, 1.5, 170), cercle(.866, 1.5, 170), cercle(.880, 5)
    for i in range(12):  # les douze maisons du ciel
        a = i * 30
        ligne([P(.750, a), P(.866, a)], 2.2, 220), rond(P(.808, a), .016, vide=True), rond(P(.808, a), .015, 2.2), rond(P(.808, a), .007, 0, 255, dl)
        if i % 2:
            theiere(repere(.806, a + 15), .058, .62)
        else:  # le symbole, couché dans le sens de la ronde
            L = repere(.808, a + 15, 90)
            ligne([L(0, -.085), L(0, .075)], 3)
            forme([L(0, .098), L(.040, .044), L(.0, .064), L(-.040, .044)], sur=dl), forme([L(0, .098), L(.040, .044), L(.0, .064), L(-.040, .044)], 1.8)
            fuseau([L(.046 * math.sin(k / 10 * math.pi / 2), -.018 - .022 * (k / 10) ** 2) for k in range(-10, 11)], 5, bout=.3)
            for s in (-1, 1):
                for z in (-.062, -.074, -.086):
                    ligne([L(0, z + .012), L(s * .014, z)], 2, 220)
        for k in range(10):
            ligne([P(.880, a + 3 * k), P(.898 if k % 5 else .908, a + 3 * k)], 2.4 if k % 5 else 3.4, 230)
        # pointes de flèche en ronde sur le pourtour
        L = repere(.932, a + 15, 90)
        g = 1 if i % 2 else 1.35
        pts = [L(x * g, y * g) for x, y in ((0, .058), (.030, -.012), (0, .008), (-.030, -.012))]
        forme(pts, vide=True), forme(pts), fuseau([L(0, .004), L(0, -.030), L(0, -.062 * g)], 3.4, bout=.5)
        rond(P(.940, a), .006, 0, 255, dl)

# ---------- L3 : Marionnettiste ; la scène vue des cintres, trois pantins à leurs fils, rideau en festons, dentelle ----------
def pantin(L, coudes, genoux, tete=0):
    """Poupée articulée pendue à ses fils ; L : y vers l'extérieur (là d'où elle pend). coudes, genoux : bouts des membres."""
    H = lambda x, y: L(x, y)
    corps = [H(*q) for q in ((-.036, .052), (.036, .052), (.024, .004), (.034, -.030), (-.034, -.030), (-.024, .004))]
    def membre(*pts):
        for a, b in zip(pts, pts[1:]):
            n = 8
            fuseau([H(a[0] + (b[0] - a[0]) * k / n, a[1] + (b[1] - a[1]) * k / n) for k in range(n + 1)], 11, bout=.42)
        for q in pts:
            rond(H(*q), .0100, vide=True), rond(H(*q), .0080), rond(H(*q), .0036, 0, 0)
    for s, (c, m), (g, p) in ((-1, coudes[0], genoux[0]), (1, coudes[1], genoux[1])):
        ligne([H(*m), H(m[0] * .8, .245)], 1.4, 0, d), ligne([H(*m), H(m[0] * .8, .245)], 2.0, 255, dl)  # fils
        ligne([H(*g), H(g[0] * 2.4, .245)], 1.6, 190, dl)
        membre((s * .042, .046), c, m), membre((s * .022, -.036), g, p)
    ligne([H(0, .10), H(0, .245)], 2.0, 255, dl)
    forme(corps, vide=True), forme(corps), ligne([H(-.022, .020), H(.022, .020)], 1.6, 0), ligne([H(0, .048), H(0, -.026)], 1.4, 0)
    rond(H(tete, .088), .031, vide=True), rond(H(tete, .088), .027), forme([H(tete + x, .088 + y) for x, y in ((-.016, .004), (-.004, .004), (-.010, -.004))], v=0), forme([H(tete + x, .088 + y) for x, y in ((.016, .004), (.004, .004), (.010, -.004))], v=0)
    ligne([H(tete + .004, .114), H(tete - .003, .100), H(tete + .003, .090), H(tete - .002, .076)], 1.4, 0)  # visage fendu
    barre = [H(-.092, .242), H(-.070, .254), H(.070, .254), H(.092, .242), H(.070, .238), H(-.070, .238)]  # palonnier
    forme(barre, vide=True), forme(barre), rond(H(0, .247), .006, 0, 255, dl)

def theatre_coeur():
    rond((C, C), .70, vide=True)
    for k in range(72):  # plancher de scène, lames en étoile, joints décalés
        ligne([P(.215, k * 5), P(.655, k * 5)], 1.2, 62 if k % 2 else 88)
        r = (.31, .43, .55, .37, .49, .61)[k % 6]
        ligne(arc(r, k * 5, k * 5 + 5, 4), 1.2, 88)
    cercle(.70, 5), cercle(.684, 1.6, 190), cercle(.655, 2.2, 220)
    for k in range(60):
        rond(P(.6695, k * 6), .0050 if k % 5 else .0085, 0, 235 if k % 5 else 255, d if k % 5 else dl)
    poses = (((((-.085, .078), (-.070, .150)), ((.088, .020), (.118, .092))), (((-.030, -.092), (-.022, -.152)), ((.068, -.066), (.052, -.130)))),)
    for i in range(3):
        coudes, genoux = poses[0]
        pantin(repere(.405, i * 120), coudes, genoux, .006)
        a = i * 120 + 60  # entre deux pantins : ciseaux ouverts, le fil coupé
        L = repere(.455, a, 0, .92)
        for s in (-1, 1):
            lame = [L(s * x, y) for x, y in ((-.006, -.020), (.050, .100), (.040, .118), (-.016, -.004))]
            forme(lame, vide=True), forme(lame)
            fuseau([L(-s * .004, -.004), L(-s * .020, -.045), L(-s * .030, -.070)], 6, bout=.5)
            rond(L(-s * .034, -.092), .026, vide=True), rond(L(-s * .034, -.092), .024, 5)
        rond(L(0, -.004), .009, vide=True), rond(L(0, -.004), .008, 0, 255, dl)
        ligne([L(-.16 + .02 * k, .155 + .012 * math.sin(k * 1.1)) for k in range(7)], 2.2, 255, dl), ligne([L(.05 + .02 * k, .148 + .016 * math.sin(k * 1.3)) for k in range(6)], 2.2, 255, dl)
        eclat(L(0, .150), .024)
    rond((C, C), .205, vide=True)
    cercle(.205, 4.5), cercle(.188, 1.6, 190)
    for k in range(24):  # le médaillon gravé au dos des mains
        d.polygon([P(.118, k * 15 - 3), P(.168 if k % 2 else .150, k * 15), P(.118, k * 15 + 3), P(.104, k * 15)], fill=255)
    cercle(.092, 2.4), rond((C, C), .050, 0, 255, dl)

def theatre_bord():
    anneau(.735, .895)
    cercle(.738, 5), cercle(.750, 1.5, 170)
    for i in range(12):  # rideau : festons drapés, plis en éventail, glands aux attaches
        a = i * 30
        creux = lambda u, h: .872 - h * (4 * u * (1 - u)) ** .8
        bas = [P(creux(k / 40, .100), a + 30 * k / 40) for k in range(41)]
        haut = [P(.872, a + 30 * k / 40) for k in range(41)]
        forme(haut + bas[::-1], v=105, sur=dl)
        for j, h in enumerate((.082, .062, .042, .022)):
            fuseau([P(creux(k / 40, h), a + 30 * k / 40) for k in range(41)], 3.6 - .4 * j, 215, bout=.05)
        for s in (0, 1):  # plis qui tombent des attaches
            for j in range(3):
                x = (2.2 + 2.6 * j)
                b = a + (30 - x if s else x)
                fuseau([P(.870 - .012 * k * (.5 + .25 * j), b + (1 - 2 * s) * .10 * k * k * .3) for k in range(7)], 2.6, 200, bout=.2)
        ligne(bas, 4.2)
        for k in range(1, 20):  # frange
            u = k / 20
            r = creux(u, .100)
            ligne([P(r - .004, a + 30 * u), P(r - .015, a + 30 * u)], 1.8, 220)
        L = repere(.872, a)
        rond(L(0, 0), .017, vide=True), rond(L(0, 0), .014), rond(L(0, 0), .006, 0, 255, dl)
        forme([L(-.010, -.018), L(.010, -.018), L(.016, -.062), L(-.016, -.062)], vide=True), forme([L(-.008, -.018), L(.008, -.018), L(.014, -.060), L(-.014, -.060)], sur=dl)
        for x in (-.010, -.0035, .0035, .010):
            ligne([L(x * .6, -.022), L(x * 1.2, -.066)], 1.6)
    cercle(.880, 5)
    for i in range(36):  # dentelle du pourtour
        L = repere(.905, i * 10 + 5)
        ligne([L(.052 * cos(t), .036 * sin(t) - .006) for t in range(0, 181, 12)], 2.4), ligne([L(.030 * cos(t), .020 * sin(t) - .004) for t in range(0, 181, 15)], 1.5, 200)
        rond(L(0, .046), .0050), rond(L(0, .004), .0050, 0, 255, dl)
        if i % 3 == 1:
            eclat(P(.958, i * 10 + 5), .022)

# ---------- L4 : rosace de vitrail brisée puis ressoudée ; arcs brisés, trèfles, coutures de lumière ----------
def ogive(r0, r1, a, demi, n=24):
    """Verrière en arc brisé : montants droits depuis le cercle r0, pointe vive en r1."""
    q = [(k / n, 1 - max(0, (k / n - .5) / .5) ** 1.9) for k in range(n + 1)]
    cote = lambda s: [P(r0 + (r1 - r0) * u, a + s * demi * w) for u, w in q]
    return cote(-1) + cote(1)[::-1]

def couture(r0, a0, r1, a1, graine, w=5):
    """Fissure ressoudée : ligne brisée, épaisseur inégale, gouttes aux coudes."""
    import random
    A, n = random.Random(graine), 9
    pts = [P(r0 + (r1 - r0) * k / n + A.uniform(-.012, .012) * (0 < k < n), a0 + (a1 - a0) * k / n + A.uniform(-3, 3) * (0 < k < n)) for k in range(n + 1)]
    for v, e, sur in ((0, 2.6, d), (0, 2.6, dl), (255, 1, d)):
        ligne(pts, w * e, v, sur)
    for q in pts[1:-1]:
        rond(q, A.uniform(.003, .008))

def vitrail_coeur():
    rond((C, C), .70, vide=True)
    for i in range(12):  # verrières, une sur deux plus sombre
        a = i * 30
        forme(ogive(.24, .64, a, 13.2), v=150 if i % 2 else 95, sur=dl)
        forme(ogive(.24, .64, a, 13.2), 3.6), forme(ogive(.27, .585, a, 9.6), 1.6, 190)
        for k in (-1, 0, 1):  # trèfle dans la pointe
            rond(P(.475 + (.030 if k == 0 else 0), a + k * 2.6), .020, 2)
        ligne([P(.27, a), P(.45, a)], 1.8, 200)
        for h in (.33, .39):
            ligne(arc(h, a - 9, a + 9, 8), 1.3, 170)
        rond(P(.645, a + 15), .026, 2.4), rond(P(.645, a + 15), .012, 0, 255, dl)
    cercle(.70, 5), cercle(.684, 1.6, 190)
    rond((C, C), .235, vide=True)
    cercle(.235, 4.5), cercle(.215, 1.5, 190)
    for k in range(24):
        forme(ogive(.13, .205, k * 15, 6.4, 10), 2)
    cercle(.125, 2.4)
    for i in range(3):  # les trois coutures qui tiennent la rosace
        couture(.13, i * 120 + 8, .70, i * 120 + 34, 5, 6), couture(.42, i * 120 + 22, .69, i * 120 + 62, 9, 4)

def vitrail_bord():
    anneau(.735, .895)
    cercle(.738, 5), cercle(.752, 1.5, 180), cercle(.880, 5), cercle(.866, 1.5, 180)
    for i in range(12):
        a = i * 30
        for k in range(3):
            b = a + 5 + k * 10
            forme(ogive(.765, .856, b, 4.3, 14), v=130 if k == 1 else 85, sur=dl), forme(ogive(.765, .856, b, 4.3, 14), 2.4)
            ligne([P(.768, b), P(.835, b)], 1.4, 190)
        couture(.738, a + 1, .880, a - 2, 3, 4)
        L = repere(.90, a + 15)  # fleuron du pourtour
        forme([L(-.030, -.012), L(0, .060), L(.030, -.012), L(0, .004)]), rond(P(.915, a), .009)

# ---------- E7 : mosaïque antique ; écailles en spirale autour de la Gorgone, serpents, grecque ----------
def serpent(r, a0, a1, amp, ondes, large):
    """Serpent couché le long du cercle, de la queue (a0) à la tête (a1)."""
    n = 150
    axe = [P(r + amp * sin(360 * ondes * k / n) * (1 - .55 * (k / n) ** 6), a0 + (a1 - a0) * k / n) for k in range(n + 1)]
    ep = lambda t: large * (.10 + .90 * min(1, t / .45) ** .8) * (1 if t < .86 else 1 - .28 * math.sin(math.pi * (t - .86) / .14 / 2))
    def bord(k, s):
        (x0, y0), (x1, y1) = axe[max(0, k - 1)], axe[min(n, k + 1)]
        l, e = math.hypot(x1 - x0, y1 - y0), ep(k / n) * R * s
        return axe[k][0] - (y1 - y0) / l * e, axe[k][1] + (x1 - x0) / l * e
    tour = [bord(k, 1) for k in range(n + 1)] + [bord(k, -1) for k in range(n, -1, -1)]
    forme(tour, vide=True), forme(tour, sur=dl)
    for k in range(6, n - 8, 5):  # chevrons d'écailles
        ligne([bord(k, .82), axe[min(n, k + 3)], bord(k, -.82)], 1.7, 0, dl), ligne([bord(k, .82), axe[min(n, k + 3)], bord(k, -.82)], 1.1, 170)
    ligne(tour + tour[:2], 2.6)
    (x0, y0), (x1, y1) = axe[n - 4], axe[n]
    l = math.hypot(x1 - x0, y1 - y0)
    ux, uy = (x1 - x0) / l * R, (y1 - y0) / l * R
    L = lambda x, y: (x1 + ux * y - uy * x, y1 + uy * y + ux * x)
    h = large
    crane = [(-.75, -.3), (-1.55, .7), (-1.35, 1.5), (-.70, 2.6), (-.35, 3.2), (.35, 3.2), (.70, 2.6), (1.35, 1.5), (1.55, .7), (.75, -.3)]
    g = [L(x * h, y * h) for x, y in crane]
    forme(g, vide=True), forme(g)
    for s in (-1, 1):
        forme([L(s * x * h, y * h) for x, y in ((.35, 1.75), (.95, 1.05), (.80, 1.75))], v=0)
        fuseau([L(s * .10 * h + s * .5 * h * max(0, q - .5) * 2, (3.2 + 1.7 * q) * h) for q in (0, .25, .5, .75, 1)], 2.2)

def meduse_coeur():
    rond((C, C), .70, vide=True)
    q, r = 1.168, .165  # rangs d'écailles qui grandissent, en quinconce : la spirale naît des trois teintes
    for i in range(7):
        r1 = r * q
        for k in range(36):
            a = k * 10 + (5 if i % 2 else 0)
            t = (k + (i + 1) // 2 + i) % 3
            e = [P(r, a), P(r + (r1 - r) * .55, a + 4.7), P(r1, a + 4.9), P(r1 + (r1 - r) * .06, a), P(r1, a - 4.9), P(r + (r1 - r) * .55, a - 4.7)]
            if t == 0:
                forme(e, v=225)
            elif t == 1:
                forme(e, v=190, sur=dl)
            forme(e, 1.3, v=150)
        r = r1
    cercle(.70, 5), cercle(.684, 1.6, 190), cercle(.505, 3.4), cercle(.492, 1.3, 170)
    for i in range(6):
        serpent(.594, i * 60 + 3, i * 60 + 52, .040, 2, .0165)
        for s in (-1, 1):
            rond(P(.594 + s * .066, i * 60 + 57), .006, 0, 230)
    rond((C, C), .160, vide=True)
    cercle(.160, 4), cercle(.146, 1.4, 180)
    for k in range(24):
        fuseau([P(.085, k * 15), P(.115, k * 15 + 3), P(.140, k * 15)], 4, 230, dl if k % 2 else d)
    cercle(.075, 2.6)

def meduse_bord():
    anneau(.735, .885)
    cercle(.738, 5), cercle(.752, 1.5, 180), cercle(.881, 5), cercle(.868, 1.5, 180)
    for i in range(36):  # grecque
        a, u = i * 10, 10 / 7
        H = lambda x, y: P(.768 + y * .0168, a + x * u)
        def trait(pts, v=255, sur=None, w=5.2):
            g = []
            for (x0, y0), (x1, y1) in zip(pts, pts[1:]):
                g += [H(x0 + (x1 - x0) * k / 8, y0 + (y1 - y0) * k / 8) for k in range(9)]
            ligne(g, w, v, sur)
        trait([(0, 0), (0, 5), (5, 5), (5, 1.7), (2, 1.7), (2, 3.4), (3.4, 3.4)]), trait([(0, 0), (7, 0)])
        trait([(6, 1.6), (6, 5)], 255, dl, 3.4)
    for i in range(12):  # palmettes et crochets du pourtour
        a = i * 30
        L = repere(.886, a)
        for k in range(-3, 4):
            g = k * 25
            x, y, l = .010 * k, .006, .060 - .008 * abs(k)
            fuseau([L(x + sin(g) * l * s + .010 * (k > 0) * s * s - .010 * (k < 0) * s * s, y + cos(g) * l * s) for s in (0, .25, .5, .75, 1)], 8 if k % 2 == 0 else 6, 255, d if k % 2 == 0 else dl)
        rond(L(0, .004), .010)
        for s in (-1, 1):  # volutes
            v = [P(.893 + .018 * (1 - k / 26) * (1 - cos(k * 24)), a + 15 + s * (9.2 - 6.4 * min(1, k / 12)) - s * 1.3 * sin(k * 24) * (1 - k / 26)) for k in range(24)]
            ligne(v, 2.4)
        rond(P(.905, a + 15), .008, 0, 255, dl)

# ---------- L5 : yokai ; masques d'oni, mains du squelette géant (gashadokuro), feux follets, anneau d'yeux ----------
def courbe(pts, n=8):
    """Contour lissé (Catmull-Rom) qui passe par les points."""
    o, m = [], len(pts)
    for k in range(m):
        a, b, c, e = (pts[(k + q) % m] for q in (-1, 0, 1, 2))
        for t in (h / n for h in range(n)):
            o.append(tuple(.5 * (2 * b[i] + (c[i] - a[i]) * t + (2 * a[i] - 5 * b[i] + 4 * c[i] - e[i]) * t * t + (3 * b[i] - a[i] - 3 * c[i] + e[i]) * t ** 3) for i in (0, 1)))
    return o

def oni(r0, a, e):
    """Masque d'oni vu de face, cornes vers l'extérieur du cercle."""
    L = repere(r0, a, 0, e)
    deux = lambda pts: [[L(s_ * x, y) for x, y in pts] for s_ in (-1, 1)]
    for q in deux([(.045, .10), (.105, .075), (.150, .150), (.165, .235), (.135, .320), (.128, .235), (.092, .165)]):  # cornes
        forme(courbe(q), vide=True), forme(courbe(q), v=240)
    for h in (.115, .150, .185):
        for q in deux([(.072 + (h - .1) * .55, h + .006), (.128 + (h - .1) * .42, h - .012)]):
            ligne(q, 2.4, 0)
    for k, (x, y) in enumerate(((.150, .055), (.172, -.005), (.160, -.065))):  # crinière en pointes
        for q in deux([(x - .05, y + .035), (x + .055 - .008 * k, y + .045), (x - .03, y - .03)]):
            forme(q, vide=True), forme(q, sur=dl), forme(q, 2)
    face = [(0, .118), (.075, .122), (.128, .075), (.138, .0), (.122, -.070), (.090, -.130), (.045, -.172), (0, -.180)]
    tour = courbe([L(x, y) for x, y in face] + [L(-x, y) for x, y in face[-2:0:-1]])
    forme(tour, vide=True), forme(tour, sur=dl, v=165), forme(tour, 4.5)
    for q in deux([(.008, .018), (.050, .050), (.118, .095), (.122, .070), (.060, .018), (.014, -.012)]):  # sourcils
        forme(q)
    for q in deux([(.022, -.012), (.060, .010), (.108, .048), (.100, .008), (.062, -.018)]):  # yeux
        forme(courbe(q, 5), vide=True), forme(courbe(q, 5))
    for q in deux([(.066, .022), (.074, .004), (.066, -.016), (.058, .002)]):
        d.polygon(q, fill=0), dl.polygon(q, fill=0)
    nez = courbe([L(x, y) for x, y in ((0, .010), (.018, -.020), (.044, -.050), (.030, -.066), (0, -.058), (-.030, -.066), (-.044, -.050), (-.018, -.020))], 5)
    forme(nez, vide=True), forme(nez, sur=dl), forme(nez, 3)
    for q in deux([(.016, -.052), (.030, -.056)]):
        ligne(q, 5)
    gueule = courbe([L(x, y) for x, y in ((0, -.082), (.050, -.080), (.104, -.052), (.092, -.100), (.050, -.140), (0, -.148), (-.050, -.140), (-.092, -.100), (-.104, -.052), (-.050, -.080))], 6)
    forme(gueule, vide=True), forme(gueule, 3.6)
    for x, h, l_ in ((.012, .020, .011), (.034, .022, .010), (.058, .062, .014), (.080, .020, .009)):  # dents du haut, grands crocs
        for q in deux([(x - l_, -.082 + .1 * max(0, x - .05)), (x + l_, -.080 + .3 * max(0, x - .05)), (x + .002, -.082 - h)]):
            forme(q)
    for x, h in ((.022, .020), (.072, .046)):
        for q in deux([(x - .012, -.144 + .5 * max(0, x - .04)), (x + .012, -.138 + .5 * max(0, x - .04)), (x + .004, -.142 + h)]):
            forme(q)
    for h in (.078, .098):  # rides du front, joues
        ligne([L(-.040, h - .004), L(0, h - .016), L(.040, h - .004)], 2.4)
    for q in deux([(.120, -.020), (.092, -.040), (.112, -.072)]):
        ligne(q, 2.4)

def main_os(r0, a, e):
    """Main de squelette aux griffes ouvertes, tendue vers l'extérieur."""
    L = repere(r0, a, 0, e)
    def os_(p, q, l0, l1):
        (x0, y0), (x1, y1) = p, q
        g = math.hypot(x1 - x0, y1 - y0)
        u, v = (x1 - x0) / g, (y1 - y0) / g
        pts = []
        for s_ in (1, -1):
            c = [(0, l0), (.18, l0 * .55), (.5, l0 * .42), (.82, l1 * .55), (1, l1)]
            pts += [(x0 + u * g * t - v * w * s_, y0 + v * g * t + u * w * s_) for t, w in (c if s_ > 0 else c[::-1])]
        pts = [L(*q) for q in pts]
        forme(pts, vide=True), forme(pts, v=235)
    for x in (-.018, .018):
        os_((x * .9, -.20), (x, -.085), .012, .015)
    paume = courbe([L(x, y) for x, y in ((-.040, -.075), (0, -.088), (.040, -.075), (.046, -.045), (0, -.035), (-.046, -.045))], 5)
    forme(paume, vide=True), forme(paume, sur=dl), forme(paume, 3)
    for k, (b, l) in enumerate(((-38, .84), (-13, 1.0), (10, 1.04), (33, .92))):
        x, y = -.036 + .024 * k, -.036
        for q, (g, t) in enumerate(((.078, 0), (.052, 13), (.040, 26))):
            c = b + (t if b < 0 else -t)
            x1, y1 = x + sin(c) * g * l, y + cos(c) * g * l
            os_((x, y), (x1, y1), .0125 - .002 * q, .0115 - .002 * q)
            x, y = x1 + sin(c) * .006, y1 + cos(c) * .006
        c = b + (42 if b < 0 else -42)
        griffe = [L(x + cos(c) * .010, y - sin(c) * .010), L(x + sin(c) * .050, y + cos(c) * .050), L(x - cos(c) * .010, y + sin(c) * .010)]
        forme(griffe, vide=True), forme(griffe, sur=dl), forme(griffe, 1.8)
    x, y = .050, -.062
    for c, g in ((78, .062), (48, .044)):
        x1, y1 = x + sin(c) * g, y + cos(c) * g
        os_((x, y), (x1, y1), .012, .010)
        x, y = x1 + sin(c) * .006, y1 + cos(c) * .006
    forme([L(x + .008, y - .006), L(x + .012, y + .046), L(x - .009, y + .006)], sur=dl)

def follet(r0, a, e, sens=1):
    """Feu follet (hitodama) : boule claire et queue qui serpente."""
    L = repere(r0, a, 0, e)
    axe = [(sens * .060 * math.sin(3.6 * t) * t ** .7, .0 + .26 * t) for t in (k / 26 for k in range(27))]
    ep = lambda t: .052 * math.sqrt(max(0, 1 - ((t - .14) / .16) ** 2)) if t < .14 else .052 * (1 - (t - .14) / .86) ** 1.4
    g, h = [], []
    for k, (x, y) in enumerate(axe):
        (x0, y0), (x1, y1) = axe[max(0, k - 1)], axe[min(26, k + 1)]
        l = math.hypot(x1 - x0, y1 - y0)
        g.append(L(x - (y1 - y0) / l * ep(k / 26), y + (x1 - x0) / l * ep(k / 26))), h.append(L(x + (y1 - y0) / l * ep(k / 26), y - (x1 - x0) / l * ep(k / 26)))
    forme(g + h[::-1], vide=True), forme(g + h[::-1], sur=dl), forme(g + h[::-1], 2.8)
    rond(L(0, .036), .021 * e)

def yokai_coeur():
    rond((C, C), .70, vide=True)
    cercle(.70, 6), cercle(.682, 1.6, 190)
    for i in range(3):
        main_os(.475, i * 120 + 60, 1.02)
        for s in (-1, 1):
            follet(.300, i * 120 + 60 + s * 31, .62, s), follet(.545, i * 120 + 60 + s * 25.5, .46, -s)
    for i in range(3):
        oni(.440, i * 120, 1.0)
    rond((C, C), .222, vide=True)
    cercle(.222, 5), cercle(.204, 1.6, 190)
    for k in range(12):  # crocs tournés vers les pieds
        forme([P(.200, k * 30 - 9), P(.200, k * 30 + 9), P(.128 if k % 2 else .108, k * 30)], v=235)
    cercle(.095, 2.4)

def yokai_bord():
    anneau(.735, .895)
    cercle(.738, 6), cercle(.892, 6), cercle(.756, 1.6, 180), cercle(.874, 1.6, 180)
    for i in range(12):
        a = i * 30
        oeil = [P(.815 + .047 * math.sin(math.pi * k / 16) * (1 if s > 0 else -1), a + s * (-9 + 18 * k / 16)) for s in (1, -1) for k in range(17)]
        oeil = [P(.815 + .049 * math.sin(math.pi * k / 16), a - 9.4 + 18.8 * k / 16) for k in range(17)] + [P(.815 - .040 * math.sin(math.pi * k / 16), a + 9.4 - 18.8 * k / 16) for k in range(17)]
        forme(oeil), rond(P(.818, a), .036, 0, 0), rond(P(.818, a), .034, 0, 255, dl)
        L = repere(.818, a)
        for m in (d, dl):
            m.polygon([L(0, .034), L(.009, 0), L(0, -.034), L(-.009, 0)], fill=0)
        rond(L(-.013, .013), .006)
        for s in (-1, 1):  # crocs entre les yeux, haut et bas
            forme([P(.872, a + 15 + s * 1.2), P(.872, a + 15 + s * 5.2), P(.800, a + 15 + s * 2.6)]), forme([P(.758, a + 15 - 2.4), P(.758, a + 15 + 2.4), P(.812, a + 15)], sur=dl)
    for i in range(24):  # flammes autour
        L = repere(.900, i * 15 + 7.5, 0, 1)
        h, s = (.086, 1) if i % 2 else (.056, -1)
        q = courbe([L(x, y) for x, y in ((-.034, 0), (-.026 * s - .004, h * .45), (s * .020, h), (.020 * s + .004, h * .40), (.034, 0), (0, -.004))], 6)
        forme(q, vide=True), forme(q, sur=dl), forme(q, 2.2)

# nom : dessin, pas de répétition en degrés, plaque, métal, laque
RENARD = ((10, 4, 4), (240, 214, 178), (190, 36, 12))
TEMPS = ((6, 12, 14), (226, 190, 140), (48, 232, 214))
CERF = ((5, 8, 22), (222, 232, 255), (90, 150, 255))
SAGITTAIRE = ((5, 8, 22), (214, 226, 255), (255, 184, 92))
MEDUSE = ((4, 14, 10), (236, 212, 160), (24, 206, 112))
VITRAIL = ((22, 14, 70), (196, 232, 255), (255, 92, 176))
SAMOURAI = ((14, 5, 44), (226, 208, 255), (122, 56, 255))
THEATRE = ((14, 6, 15), (244, 232, 240), (255, 62, 150))
DESSINS = {"CercleYokaiCoeur1": (yokai_coeur, 120, *SAMOURAI), "CercleYokaiBord1": (yokai_bord, 30, *SAMOURAI),
           "CercleMeduseCoeur1": (meduse_coeur, 60, *MEDUSE), "CercleMeduseBord1": (meduse_bord, 30, *MEDUSE),
           "CercleRenardCoeur1": (renard_coeur, 40, *RENARD), "CercleRenardBord1": (renard_bord, 30, *RENARD),
           "CercleTempsCoeur1": (temps_coeur, 120, *TEMPS), "CercleTempsBord1": (temps_bord, 90, *TEMPS),
           "CercleCerfCoeur1": (cerf_coeur, 120, *CERF), "CercleCerfBord1": (cerf_bord, 60, *CERF),
           "CercleSagittaireCoeur1": (sagittaire_coeur, 120, *SAGITTAIRE), "CercleSagittaireBord1": (sagittaire_bord, 60, *SAGITTAIRE),
           "CercleTheatreCoeur1": (theatre_coeur, 120, *THEATRE), "CercleTheatreBord1": (theatre_bord, 30, *THEATRE),
           "CercleVitrailCoeur1": (vitrail_coeur, 120, *VITRAIL), "CercleVitrailBord1": (vitrail_bord, 30, *VITRAIL)}

if __name__ == "__main__":
    nom, dossier = sys.argv[1:]
    dessin, pas, sombre, clair, vif = DESSINS[nom]
    dessin()
    p, m, l = (x.resize((N, N), Image.LANCZOS) for x in (plaque, metal, laque))
    l = ImageChops.subtract(l, m)
    traits = ImageChops.lighter(m, l)
    cerne = traits.filter(ImageFilter.MaxFilter(5)).filter(ImageFilter.GaussianBlur(1.6))  # lisible sur sol clair
    flou = lambda x, r, f: x.filter(ImageFilter.GaussianBlur(r)).point(lambda v: min(255, round(v * f)))
    uni = lambda rgb, x: Image.merge("RGBA", [Image.new("L", (N, N), v) for v in rgb] + [x])
    im = Image.new("RGBA", (N, N), (*sombre, 0))
    for rgb, x in ((sombre, flou(p, 2, .96)), (sombre, cerne.point(lambda v: round(v * .85))), (vif, flou(l, 9, .75)), (clair, flou(m, 7, .22)), (vif, l), (clair, m)):
        im.alpha_composite(uni(rgb, x))
    z = im.getchannel("A")
    assert max(z.crop(b).getextrema()[1] for b in ((0, 0, N, 2), (0, N - 2, N, N), (0, 0, 2, N), (N - 2, 0, N, N))) < 6, "le cercle touche le bord"
    f, g = ImageFilter.GaussianBlur(5), im.convert("L")
    ecart = ImageChops.difference(g.filter(f), g.rotate(pas, Image.BICUBIC).filter(f)).crop((90, 90, N - 90, N - 90)).getextrema()[1]
    assert ecart < 40, f"le motif ne se répète pas tous les {pas} degrés (écart {ecart})"
    im.save(f"{dossier}/{nom}.png")
    print(nom, "écart", ecart)
