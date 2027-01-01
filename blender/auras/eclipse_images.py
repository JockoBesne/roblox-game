"""Images de l'aura mythique « Éclipse » : lune noire, couronne solaire, éclat de
diamant, soleil, fissures, éclats d'onyx, case de manga et peau des lames 3D.
Palette du coffre Éclipse : noir d'onyx, rouge vif, liseré presque blanc. Pas d'or : c'est la couleur de la King's Aura.
Dans toutes les images centrées, la lune a un rayon de 0,58 fois la demi-largeur : elles se superposent.
Usage (python de Blender, pour numpy) : python.exe eclipse_images.py dossier nom [nom…]   (une image par nom, voir la fin)"""
import struct
import sys
import zlib

import numpy as np

RAYON = .58
NOIR, SANG, ROUGE, BRAISE, BLANC = (np.array([int(h[i:i + 2], 16) for i in (0, 2, 4)]) / 255 for h in ("070205", "5a0410", "ff1a1e", "ff7a52", "fff0dc"))
lisse = lambda a, b, v: (lambda t: t * t * (3 - 2 * t))(np.clip((v - a) / (b - a), 0, 1))

def champ(graine, ku, kv, n=512, pente=2.0):
    """Bruit lisse périodique dans les deux sens : ku bosses sur la largeur, kv sur la hauteur ; écart-type 1."""
    r = np.random.default_rng(graine)
    u, v = np.meshgrid(np.fft.fftfreq(n, 1 / n) / ku, np.fft.fftfreq(n, 1 / n) / kv)
    k = np.hypot(u, v)
    g = np.fft.ifft2(np.fft.fft2(r.standard_normal((n, n))) * k * np.exp(-k ** pente)).real
    return g / g.std()

def lire(g, u, v):
    n = g.shape[0]
    u, v = u % 1 * n, v % 1 * n
    i, j = u.astype(int), v.astype(int)
    a, b = u - i, v - j
    i, j, i1, j1 = i % n, j % n, (i + 1) % n, (j + 1) % n
    return (g[j, i] * (1 - a) + g[j, i1] * a) * (1 - b) + (g[j1, i] * (1 - a) + g[j1, i1] * a) * b

def plan(n):
    y, x = np.mgrid[0:n, 0:n]
    x, y = (x + .5) / n * 2 - 1, 1 - (y + .5) / n * 2
    return x, y, np.hypot(x, y), np.arctan2(x, y) / (2 * np.pi)  # tour : 0 en haut, sens des aiguilles

def poser(dessous, col, al):
    """Une couche de couleur col, d'opacité al, sur une image (couleur prémultipliée, opacité)."""
    c, a = dessous
    al = np.clip(al, 0, 1)[..., None]
    return c * (1 - al) + col * al, a * (1 - al) + al

vide = lambda n: (np.zeros((n, n, 3)), np.zeros((n, n, 1)))
melange = lambda a, b, t: a + (b - a) * np.clip(t, 0, 1)[..., None]

def fini(couche, n):
    """Moitié moins grande, plus lisse, couleur non prémultipliée ; rien au bord."""
    im = np.concatenate(couche, -1)
    im = im.reshape(n, 2, n, 2, 4).mean((1, 3))
    im[..., :3] /= np.maximum(im[..., 3:], 1e-4)
    a = im[..., 3]
    assert max(a[0].max(), a[-1].max(), a[:, 0].max(), a[:, -1].max()) < .025, "touche le bord"
    im[a < 1 / 512, :3] = SANG
    return im

def lune():
    n = 2048
    x, y, r, t = plan(n)
    R = RAYON
    # nappes de lumière : la lueur déborde dehors, plus forte à certains endroits (grains de Baily)
    grain = 1 + .55 * lire(champ(3, 9, 1), t, 0 * t) + .25 * lire(champ(4, 34, 1), t, 0 * t)
    grain = np.clip(grain, .25, 2.2)
    d = r - R
    halo = np.where(d > 0, np.exp(-d / .055) * .62 + np.exp(-d / .14) * .30, 0) * np.clip(.5 + .5 * grain, 0, 1.4) * lisse(.99, .80, r)
    im = poser(vide(n), melange(ROUGE, BRAISE, np.exp(-np.clip(d, 0, 1) / .02)), halo)
    # disque : pierre presque noire, relief à peine visible, bord éclairé par derrière
    q = np.clip(r / R, 0, 1)
    z = np.sqrt(1 - q * q)
    X, Y = np.arctan2(x / R, z + 1e-6) / 6 + .5, np.arcsin(np.clip(y / R, -1, 1)) / 6 + .5  # posé sur une sphère
    h = sum(lire(champ(20 + i, k, k), X, Y) / (i + 1.3) for i, k in enumerate((10, 23, 51)))
    gy, gx = np.gradient(h)
    relief = np.clip((gx * x + gy * -y) / (r + .02) * 7, -1, 1)
    veine = np.exp(-(lire(champ(31, 9, 9), X + .012 * h, Y) / .030) ** 2) * lisse(.55, .97, q)  # fissures rouges, près du bord seulement
    bord = np.exp(-(1 - q) / .055) * .85 + np.exp(-(1 - q) / .20) * .22
    col = NOIR * (1 + .9 * h[..., None] * .5) + ROUGE * (bord * (.55 + .30 * relief) * np.clip(grain, .4, 1.6) * .8)[..., None] + ROUGE * (.50 * veine)[..., None]
    im = poser(im, np.clip(col, 0, 1), lisse(R + .002, R - .004, r))
    # le fil incandescent
    fil = np.exp(-(d / (.0052 * (.6 + .5 * grain))) ** 2) * np.clip(.45 + .6 * grain, 0, 1)
    im = poser(im, melange(BRAISE, BLANC, grain * .8), fil)
    return fini(im, n // 2)

def eclats(k):
    """Éclats d'onyx taillés, bord inférieur éclairé de rouge ; quatre formes."""
    n = 1024
    R = np.random.default_rng(30 + k)
    x, y, r, t = plan(n)
    im = vide(n)
    m = R.integers(5, 8)
    a = np.sort((np.arange(m) + R.uniform(-.3, .3, m)) / m * 2 * np.pi)
    q = R.uniform(.50, .70, m) * np.where(np.arange(m) % 2, .8, 1)
    pts = np.stack([np.sin(a) * q * R.uniform(.5, .75), np.cos(a) * q * 1.08], 1)
    ce = pts.mean(0) + R.uniform(-.12, .12, 2)
    dehors = np.full((n, n), 9.)
    for i in range(m):
        A, B = pts[i], pts[(i + 1) % m]
        e = np.array([B[1] - A[1], A[0] - B[0]])
        e /= np.hypot(*e)  # vers l'extérieur (tour des aiguilles)
        if e @ (A - ce) < 0:
            e = -e
        dehors = np.minimum(dehors, -((x - A[0]) * e[0] + (y - A[1]) * e[1]))
    im = poser(im, ROUGE, np.exp(-np.clip(-dehors, 0, 9) / .05) * .5 * (dehors < 0))
    for i in range(m):
        A, B = pts[i], pts[(i + 1) % m]
        d = (B[1] - ce[1]) * (A[0] - ce[0]) - (B[0] - ce[0]) * (A[1] - ce[1])
        u = ((B[1] - ce[1]) * (x - ce[0]) - (B[0] - ce[0]) * (y - ce[1])) / d
        v = (-(A[1] - ce[1]) * (x - ce[0]) + (A[0] - ce[0]) * (y - ce[1])) / d
        dans = lisse(-.004, .004, np.minimum(u, v)) * (dehors > 0)
        g = np.arctan2(*(A + B - 2 * ce))
        jour = max(0, np.cos(g + .7)) ** 1.5
        feu = max(0, -np.cos(g - .3)) ** 1.5
        w = u + v  # 0 au centre, 1 au bord
        col = NOIR + np.array([.36, .28, .38]) * jour * (.45 + .55 * w)[..., None] + ROUGE * (feu * w ** 3 * .8)[..., None]
        im = poser(im, np.clip(col, 0, 1), dans)
        im = poser(im, np.array([.55, .42, .55]), np.exp(-(np.minimum(u, v) / .012) ** 2) * dans * .5 * jour)
    im = poser(im, BRAISE, np.exp(-(dehors / .010) ** 2) * lisse(.3, -.5, y) * .9)
    return fini(im, n // 2)

def manga():
    """Case de manga : éclat blanc aux bords déchirés, traits noirs qui filent vers le centre."""
    n = 2048
    x, y, r, t = plan(n)
    R = np.random.default_rng(5)
    bord, noir = np.zeros(8192), np.zeros((2, 8192))
    tour = np.arange(8192) / 8192
    for i in range(150):  # pointes du bord
        d = np.abs((tour - (i + R.uniform(-.4, .4)) / 150 + .5) % 1 - .5)
        bord = np.maximum(bord, (.62 + .36 * R.random() ** 1.6) - d * 60)
    for i in range(210):  # traits de vitesse : du bord vers le centre
        a, l, w = R.random(), .30 + .45 * R.random() ** 1.5, R.uniform(.0012, .0060)
        d = np.abs((tour - a + .5) % 1 - .5)
        q = np.clip(1 - d / w, 0, 1)
        plus = q > noir[1]
        noir[0], noir[1] = np.where(plus, l, noir[0]), np.where(plus, q, noir[1])
    c = (t % 1 * 8192).astype(int)
    im = poser(vide(n), np.ones(3), lisse(-.006, .006, bord[c] - r))
    trait = lisse(-.04, .04, noir[1][c] - 1 + np.clip((r - noir[0][c]) / (1 - noir[0][c]), 0, 1) ** .7) * (noir[1][c] > 0)
    return fini(poser(im, NOIR, trait * lisse(-.006, .006, bord[c] - r)), n // 2)

def rayons():
    """Couronne solaire : des centaines de filets de lumière rouge, inégaux, groupés en panaches."""
    n, A, H = 2048, 4096, 512
    x, y, r, t = plan(n)
    R = np.random.default_rng(11)
    tour, h = np.meshgrid(np.arange(A) / A, np.arange(H) / H)
    pan = champ(62, 5, 1)[0] * .6 + champ(63, 13, 1)[0] * .4
    P = np.zeros((H, A))
    for i in range(620):
        a = R.random()
        force = np.clip(.5 + .42 * pan[int(a * 512)], .06, 1)
        long, w, tord = force * R.uniform(.35, 1), R.uniform(.0009, .0042) * (1.6 if i < 160 else 1), R.uniform(-.012, .030)
        c = a + tord * h[:, 0]
        i0 = int((a - .05) * A)
        j = np.arange(i0, i0 + int(.12 * A))
        d = (j / A - c[:, None]) / (w * (1 - .55 * h[:, :1]))
        e = np.clip(1 - h[:, :1] / long, 0, 1) ** 1.25
        P[:, j % A] += np.exp(-d * d) * e * R.uniform(.12, .5) * (.45 if i < 160 else 1)
    al = 1 - np.exp(-1.25 * P)
    q = np.clip((r - RAYON * .97) / (.99 - RAYON), 0, .998) * H
    i, j = q.astype(int), t % 1 * A
    j0, f, g = j.astype(int), j % 1, q % 1
    lit = lambda i: al[i, j0 % A] * (1 - f) + al[i, (j0 + 1) % A] * f
    v = (lit(i) * (1 - g) + lit(np.minimum(i + 1, H - 1)) * g) * lisse(RAYON * .90, RAYON * .97, r) * lisse(.99, .9, r)
    k = np.clip(q / H, 0, 1)
    col = melange(melange(SANG * 1.6, ROUGE, v * 1.8), BLANC, np.clip(v * 1.5 - .55, 0, 1) * np.exp(-k / .16))
    return fini(poser(vide(n), np.clip(col, 0, 1), np.clip(v * 1.15, 0, 1)), n // 2)

def diamant():
    """L'éclat de diamant : dernier rayon du soleil au bord de la lune, en haut à droite."""
    n = 1024
    x, y, r, t = plan(n)
    a = np.radians(38)
    X, Y = x - RAYON * np.sin(a), y - RAYON * np.cos(a)
    q = np.hypot(X, Y)
    loin = lisse(.995, .72, np.maximum(abs(x), abs(y)))
    im = poser(vide(n), ROUGE, (np.exp(-q / .10) * .75) * loin)
    arc = np.exp(-((r - RAYON) / .012) ** 2) * np.exp(-(q / .30) ** 2)  # le fil s'allume de part et d'autre
    im = poser(im, BRAISE, arc)
    trait = sum(np.exp(-abs(X * np.cos(b) + Y * np.sin(b)) / (.0045 + .006 * np.exp(-q / .05))) * np.exp(-q / l) for b, l in ((a, .13), (a + np.pi / 2, .20), (a + .79, .045), (a - .79, .045)))
    im = poser(im, melange(BRAISE, BLANC, np.clip(trait * 1.6, 0, 1)), np.clip(trait, 0, 1) * loin)
    im = poser(im, BLANC, np.exp(-(q / .045) ** 2))
    return fini(im, n // 2)

def soleil():
    """Le soleil de l'emote : disque de même taille que la lune, granulé, taches et arcs, bord déchiré par le feu."""
    n = 2048
    x, y, r, t = plan(n)
    q = np.clip(r / RAYON, 0, 1)
    z = np.sqrt(1 - q * q)
    X, Y = np.arctan2(x / RAYON, z + 1e-6) / 5 + .5, np.arcsin(np.clip(y / RAYON, -1, 1)) / 5 + .5
    w = .010 * lire(champ(70, 8, 8), X, Y)
    g = .55 * lire(champ(71, 14, 14), X + w, Y - w) + .40 * lire(champ(72, 38, 38), X - w, Y) + .22 * lire(champ(73, 90, 90), X, Y)
    chaud = np.clip(.60 + .24 * g - .30 * (1 - z), 0, 1)
    col = np.where(chaud[..., None] < .5, melange(SANG, ROUGE, chaud * 2), melange(ROUGE, BRAISE * [1, 1.15, .9], chaud * 2 - 1))
    col = melange(col, BLANC, np.clip((chaud - .82) * 3.2, 0, .85))
    d = np.clip(r - RAYON, 0, 1)
    vag = 1 + .5 * lire(champ(74, 16, 1), t, 0 * t) + .3 * lire(champ(75, 44, 1), t, 0 * t)
    halo = (np.exp(-d / (.035 * np.clip(vag, .4, 2.4))) * .85 + np.exp(-d / .12) * .35) * lisse(.99, .80, r)
    im = poser(vide(n), melange(ROUGE, BRAISE, np.exp(-d / .03)), halo)
    im = poser(im, np.clip(col * 1.05, 0, 1), lisse(RAYON + .004, RAYON - .006, r))
    im = poser(im, BLANC, np.exp(-((r - RAYON) / .012) ** 2) * .55)
    return fini(im, n // 2)

def fissures():
    """Sol fendu par le coup de poing : dalles d'onyx soulevées, feu rouge dans les fentes."""
    n = 2048
    x, y, r, t = plan(n)
    R = np.random.default_rng(12)
    a0 = np.cumsum(R.uniform(.7, 1.3, 11))
    a0 = a0 / a0[-1] * 2 * np.pi
    traits = []  # suites de points : grandes fentes, puis branches
    for a in a0:
        l, p, cap, w = R.uniform(.62, .90), np.array([0., 0.]), a, R.uniform(.026, .040)
        s, pts = 0, [(0., 0., w)]
        while s < l:
            d = R.uniform(.05, .10)
            cap = a + R.uniform(-.55, .55)
            p = p + d * np.array([np.sin(cap), np.cos(cap)])
            s += d
            pts.append((*p, w * max(0, 1 - s / l) ** .8))
            if R.random() < .62 and s > .12 and s < l * .85:
                b, q, e = cap + R.choice([-1, 1]) * R.uniform(.6, 1.1), p.copy(), pts[-1][2] * .7
                br = [(*q, e)]
                for i in range(R.integers(2, 5)):
                    b += R.uniform(-.4, .4)
                    q = q + R.uniform(.04, .075) * np.array([np.sin(b), np.cos(b)])
                    br.append((*q, e * (1 - (i + 1) / 5)))
                traits.append(br)
        traits.append(pts)
    dist = np.full((n, n), 9.)
    for pts in traits:
        for (x0, y0, w0), (x1, y1, w1) in zip(pts, pts[1:]):
            m = .30
            i0, i1 = (int(np.clip((c + 1) / 2 * n, 0, n)) for c in (min(x0, x1) - m, max(x0, x1) + m))
            j0, j1 = (int(np.clip((1 - c) / 2 * n, 0, n)) for c in (max(y0, y1) + m, min(y0, y1) - m))
            X, Y = x[j0:j1, i0:i1], y[j0:j1, i0:i1]
            dx, dy = x1 - x0, y1 - y0
            k = np.clip(((X - x0) * dx + (Y - y0) * dy) / (dx * dx + dy * dy), 0, 1)
            dist[j0:j1, i0:i1] = np.minimum(dist[j0:j1, i0:i1], np.hypot(X - x0 - k * dx, Y - y0 - k * dy) - (w0 + (w1 - w0) * k) * .5)
    dist = dist + .0016 * lire(champ(80, 40, 40), x / 2, y / 2)
    loin = lisse(.98, .55, r)
    im = poser(vide(n), NOIR, np.exp(-np.clip(dist, 0, 9) / .055) * .92 * lisse(.99, .8, r))  # sol noirci
    im = poser(im, ROUGE, np.exp(-np.clip(dist, 0, 9) / .016) * .60 * loin)
    im = poser(im, ROUGE, lisse(.0035, -.0015, dist))
    im = poser(im, BRAISE, lisse(-.001, -.0055, dist))
    im = poser(im, BLANC, lisse(-.004, -.011, dist) * .95)
    im = poser(im, NOIR, lisse(.13, .02, r + .03 * lire(champ(81, 20, 20), x / 2, y / 2)) * .55)
    return fini(im, n // 2)

def foudre(k):
    """Foudre noire, image k sur 16 : huit éclairs fins et ramifiés, chacun entier puis brisé. Coeur d'encre, gaine rouge vif."""
    n, R = 512, np.random.default_rng(60 + k // 2)
    x, y, _, _ = plan(n)
    def brise(a, b, ecart, tours):
        P = [np.array(a, float), np.array(b, float)]
        for _ in range(tours):
            Q = [P[0]]
            for p, q in zip(P, P[1:]):
                d = q - p
                Q += [p + d * R.uniform(.32, .68) + np.array([-d[1], d[0]]) * R.uniform(.10, ecart) * R.choice((-1, 1)), q]
            P = Q
        return P
    tour = R.uniform(0, 2 * np.pi)
    long = R.uniform(.45, .74)
    bout = long * np.array([np.cos(tour), np.sin(tour)])
    tronc = brise(-bout, bout, .34, 5)
    traits = [(tronc, .020, .3)]
    for i in R.choice(np.arange(5, 27), 4, replace=False):
        cap = tour + R.choice((-1, 1)) * R.uniform(.5, 1.1)
        traits.append((brise(tronc[i], tronc[i] + R.uniform(.16, .38) * np.array([np.cos(cap), np.sin(cap)]), .32, 3), .011, 0))
    f = np.full((n, n), 9.)  # distance au bord du trait : négative dedans
    casse = R.integers(9, 22)
    for P, large, pic in traits:
        m = len(P) - 1
        for i, (p, q) in enumerate(zip(P, P[1:])):
            if k % 2 and (len(P) < 20 or abs(i - casse) < 4 or R.random() < .12):
                continue  # la seconde image : l'éclair se défait
            t = (i + .5) / m
            w = large * (min(1, t / pic) if pic and t < pic else (1 - t) / (1 - pic)) ** .6 * (.55 if k % 2 else 1)
            d = q - p
            u = np.clip(((x - p[0]) * d[0] + (y - p[1]) * d[1]) / (d @ d + 1e-9), 0, 1)
            f = np.minimum(f, np.hypot(x - p[0] - u * d[0], y - p[1] - u * d[1]) - w)
    rien = lisse(.99, .88, np.maximum(abs(x), abs(y)))
    im = poser(vide(n), ROUGE, np.exp(-np.clip(f, 0, 9) / .045) * .55 * rien)
    im = poser(im, melange(BRAISE, ROUGE, f / .016), lisse(.020, .008, f) * rien)
    return fini(poser(im, NOIR, lisse(.001, -.006, f) * rien), n // 2)

def planche(case, g=4):
    f, c = np.zeros((1024, 1024, 4)), 1024 // g
    for k in range(g * g):
        f[k // g * c:k // g * c + c, k % g * c:k % g * c + c] = case(k)
    return f

# ---------------------------------------------------------------- peau des lames 3D (objet : eclipse.py)
def lame():
    """Image des lames d'onyx : la longueur de gauche à droite, le travers de haut en bas. Rend la couleur et ce qui luit."""
    from eclipse import largeur
    n, m = 1024, 512
    u, v = np.meshgrid((np.arange(n) + .5) / n, (np.arange(m) + .5) / m * 2 - 1)
    w = largeur(u)  # demi-largeur, pour dessiner rond
    a = np.abs(v)
    strie = lire(champ(90, 5, 60), u, v / 4 + .15 * u) * .6 + lire(champ(91, 3, 22), u, v / 4) * .4
    eclat = lire(champ(92, 9, 14), u + .03 * strie, v / 3)
    col = np.array([.050, .018, .030]) * (1 + .5 * strie)[..., None] + np.array([.34, .20, .28]) * (np.clip(eclat - .9, 0, 1) * .55 + np.where(v < 0, .16, .03))[..., None]
    lu = np.zeros((m, n))
    # fente de feu : elle court près de l'arête, se divise, s'amincit vers la pointe
    r = np.random.default_rng(6)
    x = np.linspace(0, 1, 160)
    def fente(u0, u1, v0, v1, large, tremble):
        c = v0 + (v1 - v0) * (x - u0) / (u1 - u0) + tremble * np.interp(x, np.linspace(0, 1, 26), r.uniform(-1, 1, 26))
        d = np.abs(v - np.interp(u, x, c)) * w / .16
        e = large * np.clip((u1 - u) / (u1 - u0), 0, 1) ** .7 * lisse(u0, u0 + .02, u)
        return np.where((u > u0) & (u < u1), 1 - d / (e + 1e-5), -9.)
    f = fente(.10, .92, .02, .05, .046, .15)
    for u0, u1, v0, v1 in ((.24, .42, .0, .52), (.44, .62, .05, -.52), (.62, .76, .0, .45)):
        f = np.maximum(f, fente(u0, u1, v0, v1, .032, .10))
    halo = np.exp(-np.clip(-f, 0, 99) * .085 / .05) * (f > -9)
    col = melange(col, ROUGE * .8, np.where(f < 0, halo * .55, 0))
    col = melange(col, melange(ROUGE, BRAISE, np.clip(f * 1.5 - .4, 0, 1)), lisse(-.05, .15, f))
    lu = np.maximum(np.where(f < 0, halo * .22, 0), lisse(-.05, .2, f))
    # tranchant chauffé à blanc, fin filet d'acier juste avant
    col = melange(col, np.array([.46, .38, .46]), np.exp(-((a - .74) / .022) ** 2) * .8)
    g = lisse(.78, .86, a)
    col = melange(col, melange(ROUGE, BRAISE, lisse(.90, 1, a) * lisse(.1, .7, u)), g)
    lu = np.maximum(lu, g)
    return np.clip(col, 0, 1), np.clip(lu, 0, 1)

def ecrire_lame(dossier):
    col, lu = lame()
    un = np.ones((*lu.shape, 1))
    png(f"{dossier}/EclipsePeau1.png", np.concatenate([col, un], -1))
    png(f"{dossier}/EclipseLueur1.png", np.concatenate([np.repeat(lu[..., None], 3, -1), un], -1))

def png(chemin, im):
    im = np.round(np.clip(im, 0, 1) * 255).astype(np.uint8)
    h, w = im.shape[:2]
    bloc = lambda n, d: struct.pack(">I", len(d)) + n + d + struct.pack(">I", zlib.crc32(n + d))
    with open(chemin, "wb") as f:
        f.write(b"\x89PNG\r\n\x1a\n" + bloc(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 6, 0, 0, 0)) + bloc(b"IDAT", zlib.compress(b"".join(b"\0" + l.tobytes() for l in im), 6)) + bloc(b"IEND", b""))

if __name__ == "__main__":
    DESSINS = {"LuneNoire1": lune, "EclatOnyx1": lambda: planche(eclats, 2), "CouronneEclipse1": rayons, "DiamantEclipse1": diamant,
               "SoleilEclipse1": soleil, "FissureEclipse1": fissures, "MangaEclipse1": manga, "FoudreEclipse1": lambda: planche(foudre)}
    for nom in sys.argv[2:]:
        if nom == "Lame":
            ecrire_lame(sys.argv[1])
        else:
            png(f"{sys.argv[1]}/{nom}.png", DESSINS[nom]())
        print(nom)
