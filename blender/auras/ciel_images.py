"""Images calculées de deux épiques. Temps : BalayageTemps1 (2048, 4x4, en boucle), l'arc qui fait le tour du corps.
Cerf (sa tête : cerf.py) : GalaxieEpique1 (1024, se répète tous les 180 degrés), ConstellationEpique1 et EtoileFilante1 (1024, 4x4).
Sagittaire (son arme : sagittaire.py) : SigneEtoiles1, FlecheEtoile1 (1024, 4x4), SagittaireCharge1 (2048, 4x4, en boucle, posée sur SagittaireArc1).
Usage (python de Blender, pour numpy) : python.exe ciel_images.py dossier Nom1 Nom2…"""
import os
import sys
from concurrent.futures import ProcessPoolExecutor
from functools import partial

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from communes_images import fini
from eclipse_images import champ, lire, lisse, melange, plan, png, poser, vide

hx = lambda h: np.array([int(h[i:i + 2], 16) for i in (0, 2, 4)]) / 255
NUIT, BLEU, ARGENT, BLANC = hx("060a1e"), hx("4a7cff"), hx("c6d6ff"), np.ones(3)

def balayage(k):
    n, q = 1024, k / 16
    x, y, _, _ = plan(n)
    c, s = np.cos(np.radians(-13)), np.sin(np.radians(-13))
    x, y = x * c - y * s, x * s + y * c
    A, B = .80, .27
    u, v = x / A, y / B
    rho, phi = np.hypot(u, v), np.arctan2(u, v) / (2 * np.pi)
    pente = np.sqrt((u / A) ** 2 + (v / B) ** 2) / np.maximum(rho, 1e-4)
    d = lambda r: abs(rho - r) / pente  # distance à l'écran d'une orbite
    age = (q - phi) % 1  # 0 : l'aiguille y passe ; la traînée s'éteint aux trois quarts du tour
    vie = np.clip(1 - age / .74, 0, 1) ** 1.3
    cache = lambda c, h: 1 - lisse(-.05, .20, h) * lisse(.74, .62, abs(c))  # derrière le corps, on ne la voit pas
    devant = (.40 + .60 * lisse(.35, -.35, v)) * cache(x, v)
    fort = vie * devant
    trait = lambda r, l: lisse(l, l * .35, d(r))
    ech = np.maximum(.35, 1 / pente / A)
    def graduation(nb, r0, r1, l):
        t = abs((phi * nb + .5) % 1 - .5) / nb * 2 * np.pi * np.hypot(np.sin(2 * np.pi * phi) * B, np.cos(2 * np.pi * phi) * A)
        return lisse(l, l * .4, t) * ((rho > r0) & (rho < r1))
    marques = np.maximum(graduation(60, .965, 1.05, .0032), graduation(12, .90, 1.13, .0075))
    bande = lisse(.0, .03, rho - .90) * lisse(.0, .03, 1.13 - rho)
    im = vide(n)
    im = poser(im, hx("04211f"), bande * vie ** .7 * devant * .72)
    lueur = np.exp(-(d(1.0) / .045) ** 2) * fort
    im = poser(im, hx("1fc8b6"), lueur * .55)
    im = poser(im, hx("c8925a"), np.maximum(trait(1.13, .0075), trait(.90, .0060)) * np.minimum(1, fort * 1.7))
    im = poser(im, hx("52f0dc"), np.maximum(marques, trait(1.0, .0045)) * np.minimum(1, fort * 1.8))
    tete = lisse(.12, .0, age) * devant
    im = poser(im, hx("eafffb"), np.maximum(marques, trait(1.0, .012 * (1 - age / .14).clip(0, 1))) * tete)
    a = 2 * np.pi * q  # l'aiguille : un éclat à quatre pointes
    hx_, hy = np.sin(a) * A, np.cos(a) * B
    f = .55 + .45 * lisse(.5, -.5, np.cos(a))
    px, py = abs(x - hx_) / f, abs(y - hy) / f
    vu = cache(hx_, np.cos(a))
    im = poser(im, hx("52f0dc"), np.exp(-((px ** 2 + py ** 2) / .0042)) * .8 * vu)
    im = poser(im, hx("f4fffd"), vu * (lisse(-.002, .006, .115 - px - 11 * py) + lisse(-.002, .006, .15 - py - 13 * px)))
    m = np.maximum(abs(plan(n)[0]), abs(plan(n)[1]))
    im = im[0] * lisse(.985, .94, m)[..., None], im[1] * lisse(.985, .94, m)[..., None]
    return fini(im, n // 2, hx("1fc8b6"))

def bezier(pts, n=26):
    p, t = np.array(pts, float), np.linspace(0, 1, n)[:, None]
    q = p[None].repeat(n, 0)
    while q.shape[1] > 1:
        q = q[:, :-1] * (1 - t[..., None]) + q[:, 1:] * t[..., None]
    return q[:, 0]

def trace(f, x, y, pts, w0, w1, forme=1.0, marge=.06):
    """Trait effilé le long de `pts`, écrit dans f (> 0 dedans) ; calculé seulement autour de chaque bout."""
    m = len(pts) - 1
    for i in range(m):
        a, b = pts[i], pts[i + 1]
        if np.hypot(*(b - a)) < 1e-6:
            continue  # deux points confondus : la division donnerait une image trouée
        wa, wb = (w0 + (w1 - w0) * (j / m) ** forme for j in (i, i + 1))
        g = max(wa, wb) + marge
        z = np.ix_((y[:, 0] > min(a[1], b[1]) - g) & (y[:, 0] < max(a[1], b[1]) + g), (x[0] > min(a[0], b[0]) - g) & (x[0] < max(a[0], b[0]) + g))
        e = b - a
        t = np.clip(((x[z] - a[0]) * e[0] + (y[z] - a[1]) * e[1]) / (e @ e), 0, 1)
        f[z] = np.maximum(f[z], wa + (wb - wa) * t - np.hypot(x[z] - a[0] - e[0] * t, y[z] - a[1] - e[1] * t))

def eclat4(x, y, cx, cy, l):
    a, b = abs(x - cx), abs(y - cy)
    return np.maximum(lisse(-.002, .004, l - b - 11 * a), lisse(-.002, .004, l * .66 - a - 11 * b)), np.exp(-((a * a + b * b) / (l * .34) ** 2))

def galaxie():
    n = 2048
    x, y, r, tour = plan(n)
    l = np.log(np.maximum(r, .02))
    g = lire(champ(41, 4, 5), 2 * tour, l * .9) * .5 + lire(champ(42, 9, 12), 2 * tour, l * .9) * .32  # tout se répète tous les 180 degrés
    ph = 2 * tour - .92 * l + .05 * g
    d = abs((ph + .5) % 1 - .5) * 2  # 0 au milieu d'un bras
    bras = np.clip(1 - d / (.86 - .20 * r) + .16 * g, 0, 1) ** 1.25 * lisse(.96, .55, r)
    v = bras * (.72 + .42 * g) + .35 * np.exp(-(r / .20) ** 2)
    im = vide(n)
    im = poser(im, NUIT, lisse(.0, .5, bras + .4 * np.exp(-(r / .4) ** 2)) * .80 * lisse(.97, .75, r))
    im = poser(im, hx("22388e"), lisse(.10, .60, v) * .85)
    im = poser(im, hx("6d7dff"), lisse(.45, .95, v) * .75)
    im = poser(im, hx("d4e0ff"), lisse(.80, 1.25, v) * .85)
    noir = lisse(.35, 1.3, lire(champ(43, 7, 11), 2 * tour, l * .9 + .13)) * lisse(.1, .5, bras)  # poussières sombres
    im = poser(im, NUIT, noir * .55)
    R = np.random.default_rng(4)
    for _ in range(170):
        q, a = R.uniform(.16, .93), R.uniform(0, np.pi)
        if abs(((2 * a / (2 * np.pi) - .92 * np.log(q)) + .5) % 1 - .5) * 2 > .55:
            continue
        for s in (1, -1):
            i, j = int((1 - s * q * np.cos(a)) * n / 2), int((1 + s * q * np.sin(a)) * n / 2)
            e = 14
            z = np.s_[max(0, i - e):i + e, max(0, j - e):j + e]
            t = np.hypot(x[z] - s * q * np.sin(a), y[z] - s * q * np.cos(a))
            w = .0012 + .0030 * ((q * 97) % 1) ** 3
            c, o = poser((im[0][z], im[1][z]), BLANC, np.exp(-(t / w) ** 2))
            im[0][z], im[1][z] = c, o
    return fini(im, n // 2, BLEU)

ETOILES = ((-.62, .30), (-.28, .52), (-.10, .10), (.30, .22), (.62, .56), (.46, -.26), (.05, -.42), (-.38, -.58))
LIENS = ((0, 1), (1, 2), (2, 3), (3, 4), (3, 5), (5, 6), (6, 2), (6, 7))
def constellation(k, ETOILES=ETOILES, LIENS=LIENS, fortes=(3, 6)):
    """Un trait de lumière relie les étoiles une à une, puis tout scintille et s'éteint."""
    n = 512
    x, y, _, _ = plan(n)
    im, avance = vide(n), k * .85
    fil, tete = np.full_like(x, -1.0), None
    nees = {0: 9.0}
    for i, (a, b) in enumerate(LIENS):
        t = np.clip(avance - i, 0, 1)
        if t > 0:
            p, q = np.array(ETOILES[a]), np.array(ETOILES[b])
            trace(fil, x, y, np.array([p, p + (q - p) * t]), .0085, .0085)
            if t < 1:
                tete = p + (q - p) * t
            else:
                nees[b] = avance - i - 1
    fin = 1 - lisse(12.5, 16, k)
    im = poser(im, BLEU, np.exp(-(np.clip(-fil, 0, 9) / .035) ** 2) * .55 * fin)
    im = poser(im, ARGENT, lisse(-.004, .006, fil) * .95 * fin)
    for i, t in nees.items():
        l = (.20 if i in fortes else .14) * (1 + .7 * np.exp(-t * 1.6)) * (.88 + .12 * np.sin(k * 1.9 + i))
        g, h = eclat4(x, y, *ETOILES[i], l)
        im = poser(poser(im, BLEU, h * .9 * fin), BLANC, g * fin)
        im = poser(im, BLANC, lisse(.034, .022, np.hypot(x - ETOILES[i][0], y - ETOILES[i][1])) * fin)
    if tete is not None:
        im = poser(im, BLANC, np.exp(-((x - tete[0]) ** 2 + (y - tete[1]) ** 2) / .0022))
    m = lisse(.99, .93, np.maximum(abs(x), abs(y)))[..., None]
    return fini((im[0] * m, im[1] * m), n // 2, BLEU)

def filante(k):
    """Étoile filante : elle traverse la case en courbe, sa traînée se défait en poussière."""
    n, q = 512, k / 15
    x, y, _, _ = plan(n)
    C = bezier([(-.80, .62), (-.25, .62), (.35, .25), (.78, -.55)], 200)
    tete, queue = min(1, q * 1.55), max(0, q * 1.55 - .62)
    im = vide(n)
    if queue < 1:
        i, j = int(queue * 199), max(int(tete * 199), int(queue * 199) + 2)
        c = C[i:j + 1][:: max(1, (j - i) // 28)]
        f, g = np.full_like(x, -1.0), np.full_like(x, -1.0)
        trace(f, x, y, c, .001, .040, 1.6), trace(g, x, y, c, .001, .017, 1.4)
        fin = 1 - lisse(.72, 1.0, q)
        im = poser(im, BLEU, np.exp(-(np.clip(-f, 0, 9) / .040) ** 2) * .55 * fin * (f > -.9))
        im = poser(im, hx("5f8cff"), lisse(-.004, .012, f) * fin)
        im = poser(im, BLANC, lisse(-.004, .008, g) * fin)
    R = np.random.default_rng(3)
    for _ in range(26):  # poussière
        t = R.uniform(.05, .98)
        age = q * 1.55 - t
        if 0 < age < .8:
            p = C[int(t * 199)] + R.normal(0, .055, 2) * (1 + 2 * age) + np.array([0, -.16 * age])
            im = poser(im, ARGENT, np.exp(-((x - p[0]) ** 2 + (y - p[1]) ** 2) / (.013 * (1 - age / .8) + .002) ** 2))
    if tete < 1:
        g, h = eclat4(x, y, *C[int(tete * 199)], .24)
        im = poser(poser(im, BLEU, h), BLANC, g)
    m = lisse(.99, .93, np.maximum(abs(x), abs(y)))[..., None]
    return fini((im[0] * m, im[1] * m), n // 2, BLEU)

# le symbole du Sagittaire, étoile par étoile : talon, croisée, pointe, les deux barbes, les deux bouts de la barre
SIGNE = ((-.62, -.62), (-.20, -.20), (.60, .60), (-.02, .60), (.60, -.02), (-.58, .18), (.18, -.58))
SIGNE_LIENS = ((0, 1), (1, 2), (2, 3), (2, 4), (1, 5), (1, 6))

OR, FEU = hx("ffe8bc"), hx("ffb050")
def fleche(k):
    """Flèche de lumière qui file vers le haut, puis se défait en poussière."""
    n, q = 512, k / 15
    x, y, _, _ = plan(n)
    C = bezier([(-.34, -.86), (-.22, -.25), (.02, .35), (.32, .80)], 200)
    t = min(1, .10 + q * 1.35)
    fin = 1 - lisse(.62, 1.0, q)
    i = int(t * 199)
    im = vide(n)
    c = C[max(0, i - 150):i + 1][::7]
    c = np.concatenate([c, C[i:i + 1]])
    f, g = np.full_like(x, -1.0), np.full_like(x, -1.0)
    trace(f, x, y, c, .001, .022, 1.8, .16), trace(g, x, y, c, .0005, .010, 1.6)
    e = C[min(199, i + 1)] - C[max(0, min(199, i + 1) - 2)]
    e = e / np.hypot(*e)
    for s in (-1, 1):  # les deux barbes du symbole
        b = C[i] - e * .17 + s * .105 * np.array([-e[1], e[0]])
        trace(f, x, y, np.array([C[i] + e * .05, b]), .026, .002, 1, .16), trace(g, x, y, np.array([C[i] + e * .05, b]), .016, .0005)
    im = poser(im, BLEU, np.exp(-(np.clip(-f, 0, 9) / .055) ** 2) * .50 * fin * (f > -.9))
    im = poser(im, FEU, np.exp(-(np.clip(-g, 0, 9) / .020) ** 2) * .60 * fin * (g > -.9))
    im = poser(im, OR, lisse(-.004, .008, np.maximum(g, f - .010)) * fin)
    im = poser(im, BLANC, lisse(.002, .012, g) * fin)
    R = np.random.default_rng(9)
    for _ in range(30):
        u = R.uniform(.05, .95)
        age = q * 1.35 + .10 - u
        if 0 < age < .85:
            p = C[int(u * 199)] + R.normal(0, .06, 2) * (1 + 2 * age) - np.array([0, .14 * age])
            im = poser(im, OR if u > .4 else ARGENT, np.exp(-((x - p[0]) ** 2 + (y - p[1]) ** 2) / (.013 * (1 - age / .85) + .002) ** 2))
    m = lisse(.99, .93, np.maximum(abs(x), abs(y)))[..., None]
    return fini((im[0] * m, im[1] * m), n // 2, BLEU)

def charge(k):
    """La force monte dans l'arc, court le long de la flèche, éclate à la pointe et redescend dans les barbes ; boucle parfaite."""
    from sagittaire import POIGNEE, POINTE, TALON, barbe, branche, image_de
    n, q = 1024, k / 16
    x, y, _, _ = plan(n)
    im = vide(n)
    en = lambda p: .96 * np.array(image_de(*p))
    def lueur(pts, large, force, col, coeur=BLANC):
        nonlocal im
        if force <= .01 or len(pts) < 2:
            return
        f = np.full_like(x, -1.0)
        trace(f, x, y, np.array(pts), .001, .007, .8, .10)
        im = poser(im, col, np.exp(-(np.clip(-f, 0, 9) / large) ** 2) * force * (f > -.9))
        im = poser(im, coeur, lisse(-.003, .003, f) * min(1, force * 1.3))
    pas = lambda a, b: [max(0.0, a + (b - a) * i / 14) for i in range(15)]
    t = q / .38  # 1. des bouts de l'arc vers la poignée
    if t < 1.35:
        for s in (-1, 1):
            a, b = 1 - min(1, max(0, t - .35)), 1 - min(1, t)
            lueur([en(branche(u, s)) for u in pas(a, b)], .030, .9, BLEU)
    t = (q - .30) / .34  # 2. du talon vers la pointe
    if 0 < t < 1.5:
        l = POINTE - TALON
        lueur([en((0, TALON + l * u)) for u in pas(min(1, max(0, t - .5)), min(1, t))], .030, .62, FEU, OR)
    t = (q - .62) / .30  # 3. éclat à la pointe, puis les barbes
    if 0 <= t < 1:
        g, h = eclat4(x, y, *en((0, POINTE + .02)), .34 * (1 - t) ** .6)
        im = poser(poser(im, FEU, h * .9 * (1 - t)), hx("fffaf0"), g * (1 - t) ** .5)
        for s in (-1, 1):
            lueur([en(barbe(u, s)) for u in pas(min(1, t * 1.4) * .5, min(1, t * 1.4))], .028, .75 * (1 - t), FEU, OR)
    m = lisse(.99, .95, np.maximum(abs(x), abs(y)))[..., None]
    return fini((im[0] * m, im[1] * m), n // 2, BLEU)

SEULES = {"GalaxieEpique1": galaxie}
PLANCHES = {"BalayageTemps1": balayage, "ConstellationEpique1": constellation, "EtoileFilante1": filante,
            "SigneEtoiles1": partial(constellation, ETOILES=SIGNE, LIENS=SIGNE_LIENS, fortes=(1, 2)), "FlecheEtoile1": fleche, "SagittaireCharge1": charge}

if __name__ == "__main__":
    for nom in sys.argv[2:]:
        if nom in SEULES:
            im = SEULES[nom]()
        else:
            with ProcessPoolExecutor(6) as pool:
                l = list(pool.map(PLANCHES[nom], range(16)))
            im = np.concatenate([np.concatenate(l[i * 4:i * 4 + 4], 1) for i in range(4)], 0)
        assert np.isfinite(im).all(), f"{nom} : image trouée"
        png(f"{sys.argv[1]}/{nom}.png", im)
        print(nom, im.shape[0], "opacité moyenne", round(float(im[..., 3].mean()), 3))
    if "GalaxieEpique1" in sys.argv[2:]:
        assert abs(im[..., 3] - im[::-1, ::-1, 3]).mean() < .004, "la galaxie ne se répète pas tous les 180 degrés"
