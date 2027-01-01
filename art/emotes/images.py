"""Dessine les images propres aux emotes dans art/emotes/images/ (les autres viennent des auras, des traînées et des figures).
Usage : python art/emotes/images.py [noms...]   (il faut numpy et Pillow)
  Explosion1     planche 4x4 : boule de feu en choux-fleurs qui noircit puis se déchire
  AuraTextes1    planche 2x2 : « +100 AURA », « +250 AURA », « +500 AURA », « +1000 AURA »
  TemariPeau1    peau de la balle géante : moitié haute, moitié basse, face coupée, couleurs du sabre
  TraitCoupe1    le trait de lumière qui tranche
  OnyxEchecs1    pierre noire veinée d'or des pièces d'échecs, et l'or de leurs cassures
  Echiquier1     planche 4x4 : l'échiquier s'allume case par case, du centre vers les bords ; EchiquierPlein1 : le même, entier
  EclatEchecs1   planche 2x2 : éclats d'onyx aux arêtes d'or"""
import glob
import os
import sys
from multiprocessing import Pool

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

ICI = os.path.dirname(os.path.abspath(__file__))
SORTIE = os.path.join(ICI, "images")
rgb = lambda h: np.array([int(h[i:i + 2], 16) for i in (0, 2, 4)], float)


def sauver(nom, a):
    Image.fromarray(np.clip(a, 0, 255).astype(np.uint8), "RGBA").save(os.path.join(SORTIE, nom + ".png"), optimize=True)


def flou(a, r):
    return np.asarray(Image.fromarray(np.clip(a * 255, 0, 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(r)), float) / 255


def doux(x, a=0.0, b=1.0):
    x = np.clip((x - a) / (b - a), 0, 1)
    return x * x * (3 - 2 * x)


def rampe(v, points):
    """points : [(valeur, couleur)] ; bords nets entre les tons, comme un dessin animé."""
    o = np.zeros((*v.shape, 3)) + rgb(points[0][1])
    for seuil, c in points[1:]:
        k = doux(v, seuil - 0.018, seuil + 0.018)[..., None]
        o = o * (1 - k) + rgb(c) * k
    return o


# ------------------------------------------------------------------ explosion
def image_feu(i, n=16, cote=256, sur=2):
    g = np.random.default_rng(7)
    t = i / (n - 1)
    C = cote * sur
    yy, xx = np.mgrid[0:C, 0:C] / C * 2 - 1
    yy = -yy
    z = np.full((C, C), -9.0)
    froid = np.zeros((C, C))
    N = np.zeros((C, C, 3))
    ouvre = 1 - np.exp(-6.5 * (t + 0.05))
    for k in range(34):
        d = g.normal(size=3)
        d /= np.linalg.norm(d)
        loin, r0, retard = g.uniform(0.15, 0.56), g.uniform(0.17, 0.3), g.uniform(0, 1)
        petites = [(g.normal(size=3), g.uniform(0.34, 0.56)) for _ in range(15)]
        r = r0 * (0.45 + 0.75 * ouvre) * (1 - doux(np.array(t), 0.5 + 0.3 * retard, 0.86 + 0.26 * retard))
        if r < 0.012:
            continue
        c = d * loin * ouvre * np.array([1, 0.92, 0.8]) + np.array([0, 0.16 * t, 0])
        for q, taille in [(np.zeros(3), 1.0)] + petites:
            if taille < 1:
                q = q / np.linalg.norm(q) * r * 0.74
            R = r * taille
            cx, cy, cz = c + q
            a, b = max(0, int((cx - R + 1) / 2 * C)), min(C, int((cx + R + 1) / 2 * C) + 2)
            e, f = max(0, int((1 - cy - R) / 2 * C)), min(C, int((1 - cy + R) / 2 * C) + 2)
            if a >= b or e >= f:
                continue
            X, Y = xx[e:f, a:b] - cx, yy[e:f, a:b] - cy
            h = R * R - X * X - Y * Y
            Z = np.where(h > 0, cz + np.sqrt(np.maximum(h, 0)), -9)
            m = Z > z[e:f, a:b]
            z[e:f, a:b][m] = Z[m]
            froid[e:f, a:b][m] = 0.35 * retard + 0.25 * loin
            N[e:f, a:b][m] = np.stack([X, Y, Z - cz], -1)[m] / R
    plein = z > -5
    proche = np.where(plein, z, -0.3)
    creux = np.clip((np.maximum(flou((proche + 1) / 2, C / 60), 0) - (proche + 1) / 2) * 12, 0, 1)  # les plis restent chauds
    jour = np.clip(N @ np.array([-0.45, 0.72, 0.53]), 0, 1)
    chaud = 1.25 - 1.55 * t ** 0.8 - froid * (0.3 + t) + creux * (0.75 - 0.4 * t) + 0.12 * (1 - np.clip(N[..., 2], 0, 1)) * (t < 0.3)
    feu = rampe(chaud, [(-9, "2a2226"), (0.1, "6a1e10"), (0.2, "d8480c"), (0.36, "ff7a18"), (0.58, "ffb030"), (0.8, "ffe272"), (0.97, "fffbe6")])
    ombre = np.where(chaud < 0.18, 0.62 + 1.25 * np.round(jour * 3) / 3, 0.74 + 0.34 * np.round(jour * 3) / 3)
    couleur = feu * ombre[..., None]
    a = np.dstack([couleur, plein * 255.0])
    im = Image.fromarray(np.clip(a, 0, 255).astype(np.uint8), "RGBA")
    # réduction en alpha prémultiplié : pas de liseré noir
    p = np.asarray(im, float)
    p[..., :3] *= p[..., 3:] / 255
    p = p.reshape(cote, sur, cote, sur, 4).mean((1, 3))
    p[..., :3] = np.where(p[..., 3:] > 0, p[..., :3] / np.maximum(p[..., 3:], 1) * 255, 0)
    return p


def Explosion1():
    with Pool(8) as pool:
        cases = pool.map(image_feu, range(16), 1)
    sauver("Explosion1", np.vstack([np.hstack(cases[k:k + 4]) for k in range(0, 16, 4)]))


# ------------------------------------------------------------------ « +100 AURA »
def AuraTextes1():
    police = glob.glob(os.path.join(os.environ["LOCALAPPDATA"], "Roblox", "Versions", "*", "content", "fonts", "LuckiestGuy*.ttf"))[0]
    o = Image.new("RGBA", (1024, 1024))
    for i, (haut, tons) in enumerate((("+100", ("ffffff", "bfe8ff")), ("+250", ("fff3b0", "ffc42e")), ("+500", ("ffd98a", "ff8a1e")), ("+1000", ("fff7c8", "ffb300")))):
        case = Image.new("L", (1024, 1024))
        d = ImageDraw.Draw(case)
        for texte, corps, y in ((haut, 420 if len(haut) < 5 else 360, 400), ("AURA", 230, 720)):
            d.text((512, y), texte, font=ImageFont.truetype(police, corps), fill=255, anchor="mm")
        m = np.asarray(case.rotate(7, Image.BICUBIC), float) / 255
        contour = np.asarray(Image.fromarray((m * 255).astype(np.uint8)).filter(ImageFilter.MaxFilter(45)), float) / 255
        contour = np.clip(flou(contour, 5) * 1.6 - 0.3, 0, 1)
        lueur = flou(contour, 26) * 0.55
        k = np.linspace(0, 1, 1024)[:, None, None]
        k = doux(k, 0.3, 0.75)
        c = rgb(tons[0]) * (1 - k) + rgb(tons[1]) * k
        reflet = np.roll(m, (14, 0), (0, 1)) < 0.5
        c = np.where((reflet & (m > 0.5))[..., None], 255, c)
        base = np.zeros((1024, 1024, 3)) + rgb(tons[1])
        a = np.maximum(contour, lueur)
        couleur = base * (1 - contour[..., None]) + rgb("1b1030") * contour[..., None]
        couleur = couleur * (1 - m[..., None]) + c * m[..., None]
        im = Image.fromarray(np.dstack([couleur, a * 255]).clip(0, 255).astype(np.uint8), "RGBA").resize((512, 512), Image.LANCZOS)
        o.paste(im, (i % 2 * 512, i // 2 * 512))
    o.save(os.path.join(SORTIE, "AuraTextes1.png"), optimize=True)


# ------------------------------------------------------------------ temari : douze chrysanthèmes brodés
INDIGO, NUIT, SANG, ROSE, IVOIRE, PRUNE = "1c1a4e", "0c0a26", "d0143c", "ff86b2", "fff1e2", "6a1440"
PHI = (1 + 5 ** 0.5) / 2
SOMMETS = np.array([(0, a, b * PHI) for a in (-1, 1) for b in (-1, 1)] + [(a, b * PHI, 0) for a in (-1, 1) for b in (-1, 1)] + [(b * PHI, 0, a) for a in (-1, 1) for b in (-1, 1)], float) / np.hypot(1, PHI)


def broderie(D):
    """Couleur du temari dans chaque direction D (unitaire)."""
    cos = D @ SOMMETS.T
    i = cos.argmax(-1)
    S = SOMMETS[i]
    r = np.arccos(np.clip(cos.max(-1), -1, 1)) / 0.5536  # 1 = à mi-chemin du sommet voisin
    ref = SOMMETS[np.argsort(-(SOMMETS @ SOMMETS.T), 1)[:, 1]][i]
    u = ref - S * (ref * S).sum(-1, keepdims=True)
    u /= np.linalg.norm(u, axis=-1, keepdims=True)
    v = np.cross(S, u)
    ang = np.arctan2((D * v).sum(-1), (D * u).sum(-1))
    k = 10
    dent = np.abs((ang * k / (2 * np.pi)) % 1 * 2 - 1)  # 1 = pointe d'un pétale
    bord = 0.52 + 0.46 * dent ** 0.85
    q = r / bord
    fil = 0.86 + 0.14 * np.sin(r * 210 + dent * 40)  # les brins
    fond = np.sin(ang * k / 2) * 0 + np.sin((D @ np.array([0.3, 0.8, 0.5])) * 330) * 0.5 + 0.5
    c = rgb(NUIT) * (1 - fond[..., None] * 0.55) + rgb(INDIGO) * fond[..., None] * 0.9
    lien = np.minimum(dent, 1 - dent * 0) < 0.03
    c = np.where((lien & (q > 1))[..., None], rgb(IVOIRE) * 0.8, c)
    bandes = [(1.0, IVOIRE), (0.955, SANG), (0.8, PRUNE), (0.76, ROSE), (0.62, IVOIRE), (0.575, SANG), (0.43, IVOIRE), (0.4, ROSE), (0.27, NUIT), (0.23, IVOIRE), (0.12, SANG)]
    for seuil, h in bandes:
        m = doux(seuil - q, -0.006, 0.006)[..., None]
        c = c * (1 - m) + rgb(h) * fil[..., None] * m
    ombre = 1 - 0.34 * np.exp(-((q - 1.0) / 0.04) ** 2) * (q > 1)
    return c * ombre[..., None]


def disque(cote, haut):
    """Demi-sphère vue de son pôle (distance au centre = angle), motif incliné pour que la coupe traverse les fleurs."""
    y, x = np.mgrid[0:cote, 0:cote] / (cote - 1) * 2 - 1
    x, y = x / 0.97, y / 0.97
    r = np.minimum(np.hypot(x, y), 1.03)
    a = np.arctan2(y, x)
    lat = r * np.pi / 2
    D = np.stack([np.sin(lat) * np.cos(a), np.cos(lat) * (1 if haut else -1), np.sin(lat) * np.sin(a)], -1)
    c1, s1, c2, s2 = np.cos(0.5), np.sin(0.5), np.cos(0.9), np.sin(0.9)
    R = np.array([[1, 0, 0], [0, c1, -s1], [0, s1, c1]]) @ np.array([[c2, -s2, 0], [s2, c2, 0], [0, 0, 1]])
    return broderie(D @ R.T)


def coeur(cote):
    """Face coupée : les couches de fil, puis une fleur serrée au centre, claire comme une braise rose."""
    y, x = np.mgrid[0:cote, 0:cote] / (cote - 1) * 2 - 1
    x, y = x / 0.97, y / 0.97
    r, a = np.hypot(x, y), np.arctan2(y, x)
    onde = r + 0.006 * np.sin(a * 23) + 0.004 * np.sin(a * 57 + 2)
    c = np.zeros((cote, cote, 3)) + rgb(NUIT)
    for seuil, h in [(0.985, IVOIRE), (0.965, SANG), (0.9, PRUNE), (0.87, IVOIRE), (0.85, INDIGO), (0.79, NUIT), (0.77, ROSE), (0.7, SANG), (0.66, IVOIRE), (0.64, PRUNE), (0.58, ROSE)]:
        m = doux(seuil - onde, -0.004, 0.004)[..., None]
        brins = 0.84 + 0.16 * np.sin(a * 300 + r * 40) * np.sin(r * 260)
        c = c * (1 - m) + rgb(h) * brins[..., None] * m
    # fleur : pétales en spirale (angle d'or), les petits par-dessus les grands
    for k in range(64, -1, -1):
        d, t = 0.062 * np.sqrt(k), k * 2.39996
        X, Y = x - d * np.cos(t), y - d * np.sin(t)
        L, W = X * np.cos(t) + Y * np.sin(t), -X * np.sin(t) + Y * np.cos(t)
        g = 0.075 + 0.0125 * np.sqrt(k)
        e = (L / (g * 1.25)) ** 2 + (W / g) ** 2
        m = doux(1 - e, 0, 0.1)[..., None]
        ton = np.clip(0.55 + 0.5 * L / g, 0, 1)[..., None]
        chaud = np.exp(-(k / 26.0))
        clair, sombre = rgb("ffd7e6") * (1 - chaud) + rgb("fffdf0") * chaud, rgb("e0205a") * (1 - chaud) + rgb("ff9cc0") * chaud
        c = c * (1 - m) + (sombre * (1 - ton) + clair * ton) * m
        lis = (doux(1 - e, 0, 0.05) * (1 - doux(1 - e, 0.05, 0.16)))[..., None]
        c = c * (1 - 0.55 * lis) + rgb("8a0c34") * 0.55 * lis
    return c


def sabre(cote):
    """Bandes de couleur : lame (trempe ondulée), laque noire, cordon tressé, métal de la garde."""
    c = np.zeros((cote, cote, 3))
    h = cote // 4
    x = np.linspace(0, 1, cote)[None, :]
    y = np.linspace(0, 1, h)[:, None]
    trempe = 0.62 + 0.05 * np.sin(x * 95) + 0.03 * np.sin(x * 41 + 1)
    acier = rgb("6d7fae") * (1 - y[..., None]) + rgb("aebde2") * y[..., None]
    c[:h] = np.where((y > trempe)[..., None], rgb("ffffff"), np.broadcast_to(acier, (h, cote, 3)))
    c[:h] = np.where((np.abs(y - trempe) < 0.03)[..., None], rgb("e6ecff"), c[:h])
    c[:h] = np.where((np.abs(y - 0.16) < 0.03)[..., None], rgb("44527e"), c[:h])
    laque = np.exp(-((y - 0.3) / 0.09) ** 2)[..., None]
    c[h:2 * h] = rgb("100c1e") * (1 - laque) + rgb("8c86c4") * laque
    tresse = ((np.abs(((x * 26 + y * 2) % 1) - 0.5) < 0.19) | (np.abs(((x * 26 - y * 2) % 1) - 0.5) < 0.19))[..., None]
    c[2 * h:3 * h] = np.where(tresse, rgb("c41238") * (0.8 + 0.2 * np.sin(y * 60)[..., None]), rgb("f4e6d8"))
    c[3 * h:] = rgb("d9c9d0") * (0.75 + 0.25 * np.sin(x * 40)[..., None])
    return c


def quart(quoi):
    return (disque(quoi[1], quoi[0] == 0) if quoi[0] < 2 else coeur(quoi[1]) if quoi[0] == 2 else sabre(quoi[1])).astype(np.float32)


def TemariPeau1():
    n = int(os.environ.get("COTE", 1024))  # COTE=256 pour un essai rapide
    with Pool(4) as pool:
        q = pool.map(quart, [(i, n) for i in range(4)], 1)
    a = np.vstack([np.hstack(q[:2]), np.hstack(q[2:])])
    sauver("TemariPeau1", np.dstack([a, np.full(a.shape[:2], 255.0)]))
    f = os.path.join(SORTIE, "TemariPeau1.png")  # Roblox ne montre pas plus de 1024 : inutile d'alourdir le dépôt
    Image.open(f).convert("RGB").resize((1024, 1024), Image.LANCZOS).save(f, optimize=True)


def TraitCoupe1():
    x = np.linspace(-1, 1, 1024)[None, :]
    y = np.linspace(-1, 1, 128)[:, None]
    fin = np.clip(1 - np.abs(x) ** 2.2, 0, 1)
    coeur_ = np.clip(1.4 - np.abs(y) / (0.16 * fin + 1e-3), 0, 1)
    halo = np.exp(-(np.abs(y) / (0.34 * fin + 1e-3)) ** 1.5) * 0.75 * fin
    a = np.maximum(coeur_, halo)
    c = rgb("ff5c98") * (1 - coeur_[..., None]) + 255 * coeur_[..., None]
    sauver("TraitCoupe1", np.dstack([c, a * 255]))


def Caillou1():
    """Quatre pierres taillées à facettes, grises : la couleur est donnée par l'effet."""
    g, C, cases = np.random.default_rng(5), 512, []
    y, x = np.mgrid[0:C, 0:C] / C * 2 - 1
    for _ in range(4):
        n = g.normal(size=(26, 3))
        n[:, 2] = np.abs(n[:, 2])
        n /= np.linalg.norm(n, axis=1, keepdims=True)
        d = g.uniform(0.5, 0.72, 26)
        h = (d[:, None, None] - n[:, 0, None, None] * x + n[:, 1, None, None] * y) / np.maximum(n[:, 2, None, None], 0.05)
        k, z = h.argmin(0), h.min(0)
        jour = np.clip(n[k] @ np.array([-0.45, 0.72, 0.53]), 0, 1)
        plein = doux(z, -0.02, 0.02)
        arete = (np.abs(np.diff(k, axis=0, prepend=k[:1])) + np.abs(np.diff(k, axis=1, prepend=k[:, :1])) > 0) * 26.0
        cases.append(np.dstack([np.repeat((88 + 150 * np.round(jour * 5) / 5 + flou(arete / 26, 1.2) * 30)[..., None], 3, 2), plein * 255]))
    sauver("Caillou1", np.vstack([np.hstack(cases[:2]), np.hstack(cases[2:])]))


def OnyxEchecs1():
    N = 512
    g = np.random.default_rng(64)
    y, x = np.mgrid[0:N, 0:N] / N
    champ = lambda n: sum(np.asarray(Image.fromarray(np.pad(q := g.standard_normal((m, m)).astype(np.float32), ((0, 0), (0, 1)), mode="wrap")).resize((N, N), Image.BICUBIC)) / 2 ** k for k, m in enumerate((n, n * 2, n * 4, n * 8)))
    a, b = champ(3), champ(6)
    veine = np.exp(-(np.abs(a) / .030) ** 1.2) * np.clip(.35 + b, 0, 1)
    c = rgb("0b0b10") + (np.clip(champ(5) * .5 + .5, 0, 1) ** 2)[..., None] * rgb("16161f")
    u = (x + .08) % 1
    for centre, large, force in ((.18, .030, 150), (.25, .010, 80), (.68, .045, 60), (.52, .012, 45)):  # reflets de pierre polie
        c = c + (np.exp(-((u - centre) / large) ** 2) * force * (.8 + .2 * np.sin(y * 40)))[..., None] * np.array((.86, .92, 1))
    c = c * (1 - veine[..., None]) + np.array((255, 206, 120)) * veine[..., None]
    v = (y - .01) / .84 * 8.2  # studs depuis le haut du roi
    for haut in (1.10, 2.72, 3.10, 7.22, 7.86):  # filets d'or sur les moulures
        k = np.exp(-((v - haut) / .05) ** 4)[..., None]
        c = c * (1 - k) + np.array((250, 196, 104)) * k * (.65 + .6 * np.exp(-((u - .2) / .08) ** 2))[..., None]
    dedans = doux(y, .862, .866)[..., None]  # cassure : or en fusion
    craq = np.clip(.62 + .22 * b, .3, 1)[..., None]
    c = c * (1 - dedans) + (rgb("ffb648") * craq + rgb("fff2cc") * craq ** 4) * dedans
    sauver("OnyxEchecs1", np.dstack([c, np.full((N, N), 255.)]))


def echiquier(N, k=1.0):
    """Huit cases sur huit, traits d'or, cases claires allumées ; k de 0 à 1 : jusqu'où l'onde est arrivée."""
    y, x = (np.mgrid[0:N, 0:N] + .5) / N * 2 - 1
    X, Y = x / .84 * 4, y / .84 * 4
    i, j = np.floor(X), np.floor(Y)
    d = np.maximum(np.abs(i + .5), np.abs(j + .5)) + .35 * np.hypot(i + .5, j + .5) / 5
    naissance = np.clip((k * 1.35 - d / 4.6) / .16, 0, 1) if k < 1 else np.ones_like(d)
    fx, fy = np.abs(X - i - .5), np.abs(Y - j - .5)
    taille = .5 * doux(naissance)
    case = (np.maximum(fx, fy) < taille) & (np.maximum(np.abs(X), np.abs(Y)) < 4)
    clair = (i + j) % 2 == 0
    bord = np.clip(1 - np.abs(np.maximum(fx, fy) - taille + .035) / .03, 0, 1) * case
    lueur = np.exp(-(taille - np.maximum(fx, fy)) / .10) * case
    c = np.where(clair[..., None], rgb("f3ead6"), rgb("0a0a10")) + (lueur * 90)[..., None] * np.array((1, .72, .35))
    neuf = np.where((naissance > 0) & (naissance < 1), 1 - naissance, 0)[..., None]
    c = c * (1 - neuf) + 255 * neuf
    c = c * (1 - bord[..., None]) + rgb("ffd488") * bord[..., None]
    a = case * np.where(clair, .80, .88)
    a = np.maximum(a, bord)
    R = np.maximum(np.abs(X), np.abs(Y))
    cadre = np.clip(1 - np.abs(R - 4.28) / .07, 0, 1) + .8 * np.clip(1 - np.abs(R - 4.12) / .03, 0, 1)
    cadre = np.clip(cadre, 0, 1) * (doux(k, .55, .95) if k < 1 else 1)
    c = c * (1 - cadre[..., None]) + rgb("ffd488") * cadre[..., None]
    return np.dstack([c, np.maximum(a, cadre) * 255])


def EclatEchecs1():
    """Les éclats d'onyx de l'emote Éclipse, le rouge devenu or."""
    a = np.asarray(Image.open(os.path.join(ICI, "..", "auras", "EclatOnyx1.png")).convert("RGBA"), float)
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    rouge = np.clip((r - (g + b) / 2) / 255, 0, 1)[..., None]
    gris = np.minimum(g, b)[..., None]
    sauver("EclatEchecs1", np.dstack([gris * np.array((1, 1, 1.05)) + rouge * np.array((330, 235, 120)), a[..., 3]]))


def reduit(a, N):
    return np.asarray(Image.fromarray(np.clip(a, 0, 255).astype(np.uint8), "RGBA").resize((N, N), Image.LANCZOS), float)


def Echiquier1():
    o = np.zeros((2048, 2048, 4))
    for k in range(16):
        o[k // 4 * 512:k // 4 * 512 + 512, k % 4 * 512:k % 4 * 512 + 512] = reduit(echiquier(1024, (k + 1) / 16.01), 512)
    sauver("Echiquier1", o)


def EchiquierPlein1():
    sauver("EchiquierPlein1", reduit(echiquier(2048), 1024))


if __name__ == "__main__":
    for nom in sys.argv[1:] or ("Caillou1", "Explosion1", "AuraTextes1", "TemariPeau1", "TraitCoupe1", "OnyxEchecs1", "Echiquier1", "EchiquierPlein1", "EclatEchecs1"):
        globals()[nom]()
        print(nom, os.path.getsize(os.path.join(SORTIE, nom + ".png")) // 1024, "Ko")
