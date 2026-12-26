"""Images des sept auras communes « à effet » (Surchauffe, Mille coupures, Basse, Embruns, Sirocco, Feux follets, Averse) et de la rare « Encre ».
Un dessin par aura, fait pour être vu petit : bords nets, déchirés, rien de flou. Les blancs se teintent dans la fiche ; l'eau, les feux et l'encre ont leur couleur.
Usage (python de Blender, pour numpy) : python.exe communes_images.py dossier nom [nom…]   (noms : voir DESSINS, en bas)"""
import sys
from concurrent.futures import ProcessPoolExecutor

import numpy as np

from eclipse_images import champ, lire, lisse, melange, plan, png, poser, vide

hx = lambda h: np.array([int(h[i:i + 2], 16) for i in (0, 2, 4)]) / 255
PI = np.pi

def fini(couche, n, fond):
    """Moitié moins grande, plus lisse, couleur non prémultipliée ; `fond` teinte le vide (sinon liseré sombre) ; rien au bord."""
    im = np.concatenate(couche, -1).reshape(n, 2, n, 2, 4).mean((1, 3))
    im[..., :3] /= np.maximum(im[..., 3:], 1e-4)
    a = im[..., 3]
    assert max(a[0].max(), a[-1].max(), a[:, 0].max(), a[:, -1].max()) < .025, "touche le bord"
    im[a < 1 / 512, :3] = fond
    return im

def filaments(graine, u, v, tours=5):
    """Bruit en crêtes, de 0 à 1 environ : fils déchirés comme ceux des premières fumées communes."""
    s, poids = 0, 0
    for i in range(tours):
        g = champ(graine + i, 3, 3, 256)
        s = s + (1 - np.clip(abs(lire(g, u * 2 ** i * .4 + .31 * i, v * 2 ** i * .4 + .17 * i)), 0, 1)) * .62 ** i
        poids += .62 ** i
    return s / poids

BLANC = np.ones(3)

# ---------------------------------------------------------------- Surchauffe : un jet de vapeur qui fuse
def jet(k):
    n, t = 512, (k + .5) / 16
    x, y, _, _ = plan(n)
    h = (y + .88) / 1.72
    hh = np.clip(h, 0, 1)
    tord = lire(champ(3, 3, 3, 256), x * .35 + .5, h * .45 - t * .55)
    axe = .10 * np.sin(4.2 * h - 3 * t + .6) * hh + .07 * tord * hh
    w = .06 + .56 * hh ** .85 * (.75 + .35 * t)
    u = (x - axe) / w
    fil = filaments(11, x / (.55 + hh) + .06 * tord, h * .62 - t * .85, 5)
    avant, arriere = min(1, .22 + t * 2.4), max(0, (t - .22) / .78) ** .9
    env = lisse(avant + .04, avant - .22, h + .05 * tord) * lisse(arriere - .10, arriere + .16, h + .05 * tord) * lisse(1.05, .15, abs(u)) * lisse(-.01, .03, h)
    f = env * (.06 + 1.75 * fil) - .56 - .16 * t
    a = lisse(0, .34, f) * lisse(1.0, .93, np.maximum(abs(x), abs(y)))
    clair = .40 + .60 * lisse(.05, .50, f)
    return fini((np.repeat((clair * a)[..., None], 3, -1), a[..., None]), n // 2, BLANC)

# ---------------------------------------------------------------- Mille coupures : le trait d'un sabre
def coupure(k):
    n, t = 512, (k + .3) / 16
    x, y, _, _ = plan(n)
    R, demi = 1.5, .60
    s = (np.arctan2(x, y + R - .10) / demi + 1) / 2
    d = np.hypot(x, y + R - .10) - R  # > 0 : côté tranchant
    tete, queue = 1 - (1 - min(1, t / .22)) ** 3, .92 * lisse(.16, 1.0, t)
    q = np.clip((s - queue) / max(.04, tete - queue), 0, 1)
    ventre = np.where(q < .72, q / .72, (1 - q) / .28) ** .85 * (0 < q) * (q < 1)
    e = .085 * ventre * (1 - .55 * t)
    g = champ(5, 9, 3, 256)
    casse = -2 + 3.4 * lisse(.45, 1, t)
    e = e * lisse(casse - .4, casse + .2, 1.1 + lire(g, s * .9, s * 0))
    dans = lisse(-e - .004, -e + .012, d) * lisse(e * .12 + .005, e * .12 - .005, d) * (e > .002)
    stries = lisse(.35, 1.4, lire(champ(8, 1, 26, 512), s * .35, d * 1.6)) * lisse(-e * 2.6 - .01, -e * .6, d) * lisse(0, -.01, d) * (e > .004) * .55
    ombre = lisse(-e - .030, -e - .004, d) * lisse(e * .12 + .030, e * .12 + .004, d) * lisse(.002, .02, e)
    im = poser(vide(n), hx("232c48"), ombre * .75)
    im = poser(im, hx("a9b8d8"), stries)
    im = poser(im, melange(hx("cfdaf2"), BLANC, lisse(-e, -e * .25, d)), dans)
    return fini(im, n // 2, hx("a9b8d8"))

# ---------------------------------------------------------------- Basse : la forme d'onde d'une enceinte, fermée autour du corps
def onde(k):
    n, R = 1024, np.random.default_rng(40 + k)
    x, y, _, _ = plan(n)
    ex, ey, m = .62, .69, 104
    a = np.arctan2(x / ex, y / ey) / (2 * PI) % 1 * m
    d = (np.hypot(x / ex, y / ey) - 1) * .66
    im = vide(n)
    env = np.zeros(m)
    for c, l, f in zip(R.uniform(0, m, 6), R.uniform(5, 13, 6), R.uniform(.45, 1, 6)):  # quelques « coups » de basse
        env = np.maximum(env, f * np.exp(-((np.arange(m) - c + m / 2) % m - m / 2) ** 2 / (2 * l * l)))
    for force, ep, op in ((-.45, .0045, .55), (1, .0085, 1)):
        dent = np.where(np.arange(m) % 2, 1, -1) * (.012 + .155 * env * R.uniform(.35, 1, m)) * force
        i, L, e = a.astype(int), 2 * PI * .60 / m, 9
        for o in (-1, 0, 1):
            v0, v1 = dent[(i + o) % m], dent[(i + o + 1) % m]
            X, Y = (a - i - o) * L, d - v0
            q = np.clip((X * L + Y * (v1 - v0)) / (L * L + (v1 - v0) ** 2), 0, 1)
            e = np.minimum(e, np.hypot(X - q * L, Y - q * (v1 - v0)))
        im = poser(im, BLANC * .82, np.exp(-e / .020) * .38 * op * lisse(.07, .03, e))
        im = poser(im, BLANC, lisse(ep, ep * .45, e) * op)
    return fini(im, n // 2, BLANC)

# ---------------------------------------------------------------- Embruns : une lame d'eau à la manière des estampes, qui part en gouttes
def embrun(k):
    n = 512
    x, y, _, _ = plan(n)
    cx, cy, R = -.02, -.06, .56
    r, a = np.hypot(x - cx, y - cy), np.arctan2(y - cy, x - cx)
    s = ((2.75 - a) % (2 * PI)) / 3.5                               # 0 à la queue, 1 à la crête, sens des aiguilles
    pose, use = min(1, (k + 1) / 5), max(0, (k - 6) / 9)
    larg = .20 * lisse(-.05, .75, s) ** .8 * (1 - .45 * use) + .015
    u = (r - R - .07 * np.sin(2.6 * s)) / larg
    veines = lire(champ(301, 1, 7, 512), s * .5 - .02 * k, u * .22)
    lobes = lire(champ(302, 11, 2, 512), s * .5 - .012 * k, u * .05)  # doigts d'écume
    f = 1 + .20 * lobes * lisse(-.2, 1, u) * lisse(.1, .6, s) - abs(u) ** 1.6 - 1.25 * use ** 1.3 * (.6 + .5 * lisse(1, .2, s)) + .25 * veines * use
    f = np.minimum(f, (1.06 * pose - .06 * abs(u) + .035 * lobes - s) * 8)
    f = np.where((s < 1.15) & (abs(u) < 2), np.minimum(f, s * 25), -1)
    im = poser(vide(n), hx("06445e"), lisse(-.16, -.04, f) * .85)
    col = melange(hx("0b7f97"), hx("35dad6"), lisse(-.9, .9, veines + .5 * u))
    im = poser(im, col, lisse(-.03, .06, f) * .95)
    im = poser(im, hx("d9fffb"), lisse(.16, .04, abs(veines - .15)) * lisse(.05, .3, f) * .75)
    ecume = lisse(.30, .62, u + .34 * lobes) + lisse(.30, .06, f / 8 * 8) * lisse(.55, .95, s)
    im = poser(im, hx("f6fffd"), np.clip(ecume, 0, 1) * lisse(0, .08, f))
    R_ = np.random.default_rng(9)
    for _ in range(46):                                              # gouttes arrachées à la crête
        h, v, g, vie = R_.uniform(.25, 1.05), R_.uniform(.10, .34), .012 + .026 * R_.random() ** 2.2, R_.uniform(.4, 1)
        if 1.05 * pose < h or k > 7 + 8 * vie:
            continue
        e = 1 - (1 - (k + 1) / 16) ** 2
        b = 2.75 - 3.5 * h - .35 * e
        rr = min(.86, R + .13 + v * e)
        px, py = cx + rr * np.cos(b), cy + rr * np.sin(b)
        q = np.hypot(x - px, y - py) / g
        im = poser(im, melange(hx("f6fffd"), hx("1fb4c0"), q * .7 + (y - py) / g * -.4), lisse(1.15, .85, q))
    return fini(im, n // 2, hx("7fe6e2"))

# ---------------------------------------------------------------- Sirocco : une demi-ronde de grains, vue d'un peu au-dessus (l'autre moitié : la même, retournée)
def sable(k):
    n, R = 1024, np.random.default_rng(70 + k)
    N = 22000
    lit = np.sort(R.uniform(.45, 1.0, 9))
    q = lit[R.integers(0, 9, N)] + R.normal(0, .030, N)          # rayon : quelques veines serrées
    libre = R.random(N) < .30
    q[libre] = R.uniform(.50, 1.08, libre.sum())
    a = PI + PI * R.beta(1.7, 1.7, N)                              # demi-tour du devant
    g = champ(90 + k, 7, 5, 256)
    garde = lire(g, a / PI * .5, q) + R.normal(0, .30, N) > .15  # paquets et trous
    q, a = q[garde], a[garde]
    haut = R.normal(0, .075, len(q))
    long, force, ton = R.uniform(.004, .06, len(q)) + .20 * R.random(len(q)) ** 6, R.uniform(.35, 1, len(q)), R.random(len(q))
    acc, col = np.zeros((n * n, 1)), np.zeros((n * n, 3))
    C = melange(hx("a8814c"), hx("fff6dc"), ton ** .8)
    for e in np.linspace(0, 1, 26):  # filé : un grain laisse un petit trait
        b = a + long * e
        i = ((q * .88 * np.cos(b) + 1) / 2 * n).astype(int)
        j = ((1 - (q * .46 * np.sin(b) + haut + .22 + .02 * np.sin(5 * b + k))) / 2 * n).astype(int)
        v = (force * (.25 + .75 * e))[:, None] * .5
        for p in (0, 1, n, n + 1):  # grain de 2 points
            np.add.at(acc, j * n + i + p, v)
            np.add.at(col, j * n + i + p, C * v)
    acc, col = acc.reshape(n, n, 1), col.reshape(n, n, 3)
    al = 1 - np.exp(-1.15 * acc)
    return fini((col / np.maximum(acc, 1e-6) * al, al), n // 2, hx("e6c88c"))

# ---------------------------------------------------------------- Feux follets : une petite flamme pâle, en boucle
def follet(k):
    n, t = 512, k / 16
    x, y, _, _ = plan(n)
    c, s = np.cos(2 * PI * t), np.sin(2 * PI * t)
    h = (y + .52) / 1.38
    hh = np.clip(h, 0, 1)
    b = lire(champ(51, 5, 4, 256), x * .5 + .10 * c, y * .42 + .16 * s)
    b2 = lire(champ(52, 9, 6, 256), x * .5 - .07 * s, y * .42 + .13 * c)
    axe = .20 * np.sin(2 * PI * (h * .9 - t)) * hh ** 1.3 + .07 * b * hh
    u = x - axe
    w = .27 * (1 - hh) ** .75 * (.55 + 1.5 * hh * (1 - hh) + .45 * lisse(0, .16, h))
    f = (np.where(h > 0, w, 0) - abs(u)) * 4 + (.10 + .42 * hh) * b + .16 * b2 * (.3 + hh) - .55 * lisse(.70, 1.02, h) - .18
    f = np.where((h > -.02) & (h < 1.02), f - 4 * np.clip(.06 - h, 0, 1), -1)
    creux = lisse(.10, .62, f) * lisse(.16, .40, h)                   # vide au-dessus du coeur : une flamme de fantôme, pas une goutte
    coeur = 1 - np.hypot(u / .085, (y + .30 - .02 * s) / .13)
    im = poser(vide(n), hx("b6d41e"), np.exp(-(np.hypot(x * 1.15, y + .20) / .42) ** 2) * .34 * lisse(.95, .70, np.hypot(x, y)))
    im = poser(im, melange(hx("fbffb0"), hx("d3e02a"), lisse(.02, .40, f)), lisse(0, .08, f) * (1 - .72 * creux))
    im = poser(im, hx("fffff0"), lisse(-.15, .55, coeur))
    return fini(im, n // 2, hx("dfe84a"))

# ---------------------------------------------------------------- Averse : des traits de pluie
def pluie(k):
    n, R = 1024, np.random.default_rng(120 + k)
    x, y, _, _ = plan(n)
    im = vide(n)
    xs = np.linspace(-.84, .84, 10) + R.uniform(-.07, .07, 10)
    for x0 in xs:
        l, bas, g = R.uniform(.35, .95), R.uniform(-.88, -.05), R.uniform(.55, 1)
        s = np.clip((y - bas) / l, 0, 1)
        e = abs(x - x0) / (.0165 * g * (1 - s) ** .55 + 1e-4)
        dans = (y > bas) * (s < 1) + lisse(1, .8, np.hypot((x - x0) / (.0165 * g), (y - bas) / .02)) * (y <= bas)
        im = poser(im, melange(BLANC, hx("9fb4e6"), s * 1.2), lisse(1.15, .7, e) * dans * (1 - s) ** .7 * g)
    return fini(im, n // 2, hx("b8c8ee"))

# ---------------------------------------------------------------- Encre (rare) : noir d'encre, bord ivoire qui le détache des décors sombres
NOIR, IVOIRE = hx("08070a"), hx("f1e8d2")

def encre(f, bord=.10, n=1024, rien=1):
    """f > 0 : encre ; un liseré ivoire déborde et reste visible entre les poils du pinceau."""
    im = poser(vide(n), IVOIRE, lisse(-bord, -bord * .45, f) * rien)
    return fini(poser(im, NOIR, lisse(-.01, .035, f) * rien), n // 2, IVOIRE)

def coup(k):
    """Grand coup de pinceau en arc, en 16 étapes : claqué, plein, sec, effiloché."""
    n = 1024
    x, y, _, _ = plan(n)
    cx, cy, R = -.02, -.04, .62
    r, a = np.hypot(x - cx, y - cy), np.arctan2(y - cy, x - cx)
    s = ((2.55 - a) % (2 * PI)) / 3.9                      # 0 au départ (haut gauche), 1 au bout, sens des aiguilles
    larg = .145 * lisse(-.06, .14, s) ** .5 * (1 - .62 * lisse(.35, 1.02, s)) * (1 + .16 * np.sin(5 * s + .8))
    u = (r - R - .05 * np.sin(3.1 * s)) / np.maximum(larg, .012)
    poils = .55 * lire(champ(201, 2, 9, 512), s * .5, u * .22) + .45 * lire(champ(202, 3, 26, 512), s * .5, u * .22)
    touffe = lire(champ(203, 1, 5, 512), s * .15, u * .22)
    pose, use = min(1, (k + 1) / 4.5), max(0, (k - 5) / 10)
    fin = .80 + .13 * touffe + .05 * lire(champ(204, 1, 22, 512), s * 0, u * .22)
    f = .66 - .62 * abs(u) ** 2.6 - (.38 * lisse(.25, 1, s) + .95 * use ** 1.1) + .42 * poils + .18 * touffe
    f = np.minimum(f, (np.minimum(fin, 1.06 * pose + .03 * poils) - s) * 9)
    f = np.minimum(f, (s - .03 - .025 * poils - .02 * touffe) * 30)
    f = np.where((s < 1.15) & (abs(u) < 1.6), f, -1)
    R_ = np.random.default_rng(5)
    for _ in range(38):                                    # gouttes chassées vers l'extérieur
        h, v, g, l, vie = R_.uniform(.1, 1), R_.uniform(.10, .30), .007 + .021 * R_.random() ** 2.4, R_.uniform(1.5, 3.8), R_.uniform(.35, 1)
        if pose < h or k > 6 + 9 * vie:
            continue
        e = 1 - (1 - (k + 1) / 16) ** 2
        b = 2.55 - 3.9 * h - .25 * e
        px, py = cx + (R + .08 + v * e) * np.cos(b), cy + (R + .08 + v * e) * np.sin(b)
        c_, s_ = np.cos(b - .9), np.sin(b - .9)
        le, tr = (x - px) * c_ + (y - py) * s_, -(x - px) * s_ + (y - py) * c_
        f = np.maximum(f, (1 - np.hypot(le / (g * l), tr / g)) * g * 45)
    return encre(f, .16, n, lisse(.99, .95, np.maximum(abs(x), abs(y))))

def bouillon(k):
    """Couronne d'encre déchirée autour du corps ; quatre états qui se remplacent, comme un dessin animé tracé au pinceau."""
    n = 1024
    x, y, _, _ = plan(n)
    a, r = np.arctan2(x / .55, y / .68), np.hypot(x / .55, y / .68)
    g = 210 + 10 * k
    tour = a / (2 * PI)
    traine = lire(champ(g, 9, 5, 512), tour + .16 * r, r * .5)         # virgules couchées dans le sens du tour
    poils = lire(champ(g + 1, 7, 34, 512), tour + .16 * r, r * .5)
    grain = lire(champ(g + 2, 16, 16, 512), x * .5, y * .5)
    ourlet = .10 * lire(champ(g + 3, 6, 1, 256), tour, r * 0)
    f = .62 - (abs(r - .98 - ourlet) / .20) ** 1.7 + .26 * traine + .44 * poils + .12 * grain - .34
    f = np.where((r > .55) & (r < 1.33), f, -1)
    return encre(f, .17, n, lisse(.98, .92, np.maximum(abs(x), abs(y))))

def giclee(k):
    """Encre chassée d'un coup de poignet, vers le haut : une virgule effilée et ses gouttes, jamais une étoile (elle ferait araignée)."""
    n, R = 512, np.random.default_rng(230 + k)
    x, y, _, _ = plan(n)
    c, l, g0 = R.uniform(-.30, .30), R.uniform(.55, .95), R.uniform(.045, .085)
    axe = lambda q: c * (q + .75) ** 2 * .55 - c * .3
    s = (y + .78) / l
    f = (g0 * np.where(s < .18, np.sqrt(np.clip(1 - (1 - s / .18) ** 2, 0, 1)), np.clip((1 - s) / .82, 0, 1) ** 1.5) - abs(x - axe(y))) * 5
    f = np.where((s > 0) & (s < 1), f, -1)
    for _ in range(R.integers(12, 20)):
        h = R.uniform(.25, 1)
        py, g = -.78 + 1.5 * h, (.008 + .030 * R.random() ** 2.6) * (1.2 - .5 * h)
        px, e = axe(py) + R.normal(0, .05 + .12 * h), R.uniform(2.0, 4.5)
        f = np.maximum(f, (1 - np.hypot((x - px) / g, (y - py) / (g * e))) * g * 16)
    return encre(f, .055, n, lisse(.99, .95, np.maximum(abs(x), abs(y))))

DESSINS = {"JetCommun1": (jet, 4, 1024), "CoupureCommune1": (coupure, 4, 1024), "OndeBasse1": (onde, 2, 1024), "EmbrunCommun1": (embrun, 4, 1024),
           "SableCommun1": (sable, 2, 1024), "FolletCommun1": (follet, 4, 1024), "PluieCommune1": (pluie, 2, 1024),
           "EncreArc1": (coup, 4, 2048), "EncreBouillon1": (bouillon, 2, 1024), "EncreGiclee1": (giclee, 4, 1024)}

def une(nom, k):
    f, g, _ = DESSINS[nom]
    return f() if g == 1 else f(k)

if __name__ == "__main__":
    with ProcessPoolExecutor(12) as pool:
        cases = {nom: [pool.submit(une, nom, k) for k in range(DESSINS[nom][1] ** 2)] for nom in sys.argv[2:] or DESSINS}
        for nom, l in cases.items():
            g = DESSINS[nom][1]
            l = [c.result() for c in l]
            png(f"{sys.argv[1]}/{nom}.png", np.concatenate([np.concatenate(l[i * g:i * g + g], 1) for i in range(g)], 0))
            print(nom, g, l[0].shape[0] * g)
