"""Dessine les images propres aux figures (blanches quand l'effet les teinte), dans art/figures/images/.
Usage : python art/figures/images.py   (il faut numpy et Pillow). Les autres images viennent des auras et des traînées."""
import math
import os
import random

import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageFilter

DOSSIER = os.path.join(os.path.dirname(os.path.abspath(__file__)), "images")
os.makedirs(DOSSIER, exist_ok=True)
SUR = 2  # dessiné deux fois plus grand, puis réduit


def bezier(pts, n=60):
    t = np.linspace(0, 1, n)[:, None]
    p = [np.array(q, float) for q in pts]
    while len(p) > 1:
        p = [a * (1 - t) + b * t for a, b in zip(p, p[1:])]
    return p[0]


def coup(d, pts, largeur, debut=0, pic=0.4, fin=0, c=255, n=60, grain=None):
    """Un coup de pinceau : la largeur monte jusqu'à `pic` puis redescend."""
    q = bezier(pts, n)
    t = np.linspace(0, 1, len(q))
    w = np.where(t < pic, debut + (1 - debut) * np.sin(np.minimum(t / max(pic, 1e-6), 1) * math.pi / 2), fin + (1 - fin) * np.cos(np.clip((t - pic) / (1 - pic), 0, 1) * math.pi / 2)) * largeur / 2
    if grain:
        w = w * (1 + grain.normal(0, 0.05, len(w)))
    dq = np.gradient(q, axis=0)
    nrm = np.stack([-dq[:, 1], dq[:, 0]], 1) / (np.linalg.norm(dq, axis=1, keepdims=True) + 1e-9)
    d.polygon([tuple(p) for p in np.concatenate([q + nrm * w[:, None], (q - nrm * w[:, None])[::-1]])], fill=c)


def masque(cote):
    im = Image.new("L", (cote * SUR, cote * SUR), 0)
    return im, ImageDraw.Draw(im)


def petit(im, cote):
    return im.resize((cote, cote) if isinstance(cote, int) else cote, Image.LANCZOS)


def aplat(alpha, couleur):
    im = Image.new("RGBA", alpha.size, (*couleur, 0))
    im.putalpha(alpha)
    return im


def flou(m, r, force=1.0):
    return m.filter(ImageFilter.GaussianBlur(r)).point(lambda v: min(255, int(v * force)))


def sauver(im, nom):
    im.save(os.path.join(DOSSIER, nom + ".png"), optimize=True)


# --- Griffe1 : quatre entailles qui claquent (planche 4x4) : contour bleu nuit, liseré glacé, coeur blanc.
def griffe():
    case, planche = 256, Image.new("RGBA", (1024, 1024))
    for k in range(16):
        ouvre = min(1, (k + 1) / 5)
        part = max(0, (k - 7) / 8.5)
        m, d = masque(case)
        S = case * SUR
        for i, (dx, long, large) in enumerate([(-0.27, 0.72, 0.050), (-0.09, 0.94, 0.066), (0.09, 1.0, 0.070), (0.26, 0.78, 0.052)]):
            q = bezier([(0.5 + dx + 0.20, 0.5 - 0.43 * long), (0.5 + dx + 0.11, 0.5 + 0.02), (0.5 + dx - 0.17, 0.5 + 0.43 * long)], 80)
            a, b = part * 0.75, ouvre
            q = q[int(a * 79):max(int(b * 79) + 1, int(a * 79) + 4)] * S
            coup(d, [tuple(p) for p in (q[0], q[len(q) // 2] * 2 - (q[0] + q[-1]) / 2, q[-1])], large * S * (1 - 0.75 * part), 0, 0.55 if k > 4 else 0.85, 0)
        coeur = petit(m, case)
        trait = petit(m.filter(ImageFilter.MaxFilter(9)), case)
        fond = petit(m.filter(ImageFilter.MaxFilter(17)), case)
        im = aplat(flou(fond, 2.2, 0.95), (8, 18, 52))
        im.alpha_composite(aplat(flou(trait, 0.8), (96, 190, 255)))
        im.alpha_composite(aplat(coeur, (255, 255, 255)))
        if part:
            im.putalpha(im.getchannel("A").point(lambda v, p=part: int(v * (1 - p) ** 0.6)))
        planche.paste(im, (k % 4 * case, k // 4 * case))
    sauver(planche, "Griffe1")


# --- GriffesSol1 : quatre sillons creusés dans le sol, terre soulevée sur les bords, braise bleue au fond.
def griffes_sol():
    cote, S, g = 512, 512 * SUR, np.random.default_rng(5)
    larges, fonds, lueurs = masque(cote), masque(cote), masque(cote)
    eclats = masque(cote)
    for i, (x, haut, bas, w) in enumerate([(0.22, 0.20, 0.80, 0.052), (0.405, 0.08, 0.93, 0.070), (0.595, 0.06, 0.95, 0.072), (0.78, 0.17, 0.83, 0.055)]):
        pli = (x - 0.5) * 0.35
        pts = [(x * S, haut * S), ((x + pli + 0.03) * S, 0.5 * S), ((x - pli * 0.5) * S, bas * S)]
        q = bezier(pts, 46)
        q[1:-1] += g.normal(0, 0.004 * S, (44, 2))
        for (im, d), e in ((larges, 1.75), (fonds, 1.0), (lueurs, 0.34)):
            t = np.linspace(0, 1, 46)
            r = np.sin(t ** 0.75 * math.pi) ** 0.7 * w * S / 2 * e * (1 + (g.normal(0, 0.13 if e > 1 else 0.06, 46)))
            dq = np.gradient(bezier(pts, 46), axis=0)
            n = np.stack([-dq[:, 1], dq[:, 0]], 1) / np.linalg.norm(dq, axis=1, keepdims=True)
            d.polygon([tuple(p) for p in np.concatenate([q + n * r[:, None], (q - n * r[:, None])[::-1]])], fill=255)
        for _ in range(16):
            k = g.integers(4, 42)
            c = q[k] + n[k] * g.choice([-1, 1]) * w * S * g.uniform(0.9, 1.9)
            a, r = g.uniform(0, 6.28), g.uniform(0.004, 0.013) * S
            eclats[1].polygon([tuple(c + r * g.uniform(0.6, 1.3) * np.array([math.cos(a + j * 2.1), math.sin(a + j * 2.1)])) for j in range(3)], fill=255)
    im = Image.new("RGBA", (cote, cote))
    im.alpha_composite(aplat(flou(petit(larges[0], cote), 5, 0.6), (10, 14, 30)))
    im.alpha_composite(aplat(petit(larges[0], cote), (118, 126, 150)))
    im.alpha_composite(aplat(petit(eclats[0], cote), (150, 158, 182)))
    im.alpha_composite(aplat(petit(fonds[0], cote), (14, 18, 38)))
    im.alpha_composite(aplat(flou(petit(lueurs[0], cote), 5, 1.4), (40, 130, 255)))
    im.alpha_composite(aplat(petit(lueurs[0], cote), (190, 235, 255)))
    sauver(im, "GriffesSol1")


# --- TigreTete1 : la tête de tigre en coups de pinceau, gueule ouverte ; lueur glacée, fond bleu nuit pour rester lisible.
def tigre():
    cote, S = 1024, 1024 * SUR
    P = lambda x, y: ((0.5 + 0.42 * x) * S, (0.475 - 0.42 * y) * S)
    traits, yeux, noir, silhouette = masque(cote), masque(cote), masque(cote), masque(cote)
    coups = [  # moitié droite : points, largeur, pic
        ([(0.08, 0.16), (0.30, 0.20), (0.44, 0.44), (0.72, 0.46)], 0.115, 0.45),  # sourcil
        ([(0.03, 0.44), (0.16, 0.50), (0.26, 0.62), (0.40, 0.60)], 0.085, 0.3), ([(0.02, 0.60), (0.12, 0.66), (0.20, 0.78), (0.33, 0.77)], 0.075, 0.3),
        ([(0.02, 0.76), (0.08, 0.82), (0.13, 0.91), (0.22, 0.92)], 0.055, 0.3),
        ([(0.44, 0.74), (0.47, 1.02), (0.76, 1.10), (0.86, 0.94)], 0.075, 0.5), ([(0.88, 0.96), (0.93, 0.78), (0.86, 0.66), (0.82, 0.60)], 0.06, 0.4),  # oreille
        ([(0.58, 0.80), (0.64, 0.92), (0.72, 0.90), (0.74, 0.74)], 0.04, 0.5),
        ([(1.02, 0.50), (0.86, 0.44), (0.76, 0.36), (0.66, 0.33)], 0.09, 0.25), ([(1.10, 0.24), (0.92, 0.24), (0.80, 0.18), (0.70, 0.16)], 0.095, 0.25),
        ([(1.10, -0.06), (0.92, 0.02), (0.80, 0.00), (0.67, 0.00)], 0.095, 0.25), ([(1.04, -0.34), (0.88, -0.22), (0.76, -0.18), (0.64, -0.16)], 0.085, 0.25),
        ([(0.90, -0.62), (0.78, -0.46), (0.68, -0.38), (0.58, -0.34)], 0.075, 0.25), ([(0.68, -0.86), (0.60, -0.70), (0.55, -0.62), (0.48, -0.55)], 0.06, 0.25),
        ([(0.12, 0.10), (0.10, -0.02), (0.14, -0.10), (0.19, -0.13)], 0.045, 0.5),  # arête du nez
        ([(0.00, -0.25), (0.03, -0.36), (0.22, -0.40), (0.36, -0.27), (0.44, -0.12)], 0.06, 0.45),  # babine
        ([(0.40, -0.24), (0.52, -0.46), (0.42, -0.84), (0.16, -0.92), (0.00, -0.92)], 0.07, 0.5),  # mâchoire
        ([(0.24, -0.10), (0.34, -0.06), (0.42, -0.02), (0.52, -0.02)], 0.03, 0.4), ([(0.10, -1.0), (0.14, -1.06), (0.12, -1.10), (0.08, -1.16)], 0.035, 0.3),
    ]
    formes = [  # museau, crocs du haut et du bas, petites dents
        [(0, -0.10), (0.15, -0.08), (0.17, -0.13), (0.06, -0.24), (0, -0.25)], [(0.17, -0.385), (0.31, -0.355), (0.245, -0.66)], [(0.13, -0.87), (0.25, -0.84), (0.205, -0.63)],
        [(0.03, -0.375), (0.09, -0.385), (0.06, -0.45)], [(0.10, -0.39), (0.155, -0.388), (0.13, -0.46)], [(0.02, -0.89), (0.075, -0.885), (0.05, -0.82)],
    ]
    contour = [(0, 0.98), (0.30, 0.98), (0.44, 1.04), (0.70, 1.10), (0.90, 0.98), (0.92, 0.70), (1.08, 0.52), (1.14, 0.22), (1.13, -0.08), (1.07, -0.36), (0.93, -0.64), (0.70, -0.90), (0.40, -1.02), (0, -1.08)]
    oeil = [P(*p) for p in ()]
    for s in (1, -1):
        for pts, w, pic in coups:
            coup(traits[1], [P(s * x, y) for x, y in pts], w * 0.42 * S, 0.1, pic, 0)
        for f in formes:
            traits[1].polygon([P(s * x, y) for x, y in f], fill=255)
        silhouette[1].polygon([P(s * x, y) for x, y in contour] + [P(0, 0)], fill=255)
        haut, bas = bezier([(0.15, 0.04), (0.28, 0.24), (0.42, 0.27), (0.56, 0.24)]), bezier([(0.56, 0.24), (0.47, 0.08), (0.30, 0.02), (0.15, 0.04)])
        yeux[1].polygon([P(s * x, y) for x, y in np.concatenate([haut, bas])], fill=255)
        noir[1].ellipse([*P(s * 0.375 - 0.028, 0.225), *P(s * 0.375 + 0.028, 0.055)], fill=255)
    t, y, n, f = (petit(m[0], cote) for m in (traits, yeux, noir, silhouette))
    im = Image.new("RGBA", (cote, cote))
    im.alpha_composite(aplat(flou(f, 26, 0.9), (10, 24, 74)))
    im.alpha_composite(aplat(flou(f, 9, 0.62), (6, 12, 40)))
    im.alpha_composite(aplat(flou(t, 16, 1.5), (30, 110, 255)))
    im.alpha_composite(aplat(flou(t.filter(ImageFilter.MaxFilter(7)), 2), (90, 185, 255)))
    im.alpha_composite(aplat(t, (244, 251, 255)))
    im.alpha_composite(aplat(flou(y, 20, 2.0), (0, 170, 255)))
    im.alpha_composite(aplat(y, (130, 240, 255)))
    im.alpha_composite(aplat(flou(petit(yeux[0].filter(ImageFilter.MinFilter(19)), cote), 3), (255, 255, 255)))
    im.alpha_composite(aplat(n, (4, 10, 34)))
    sauver(im, "TigreTete1")


# --- PlancheLumiere1 : la planche de surf en lumière, vue de dessus, le nez en haut.
def planche_surf():
    L, H = 1024, 256
    G = (L * SUR, H * SUR)
    x = np.linspace(-1, 1, 160)
    demi = np.where(x < 0, 0.80 * np.abs(1 - np.abs(x) ** 3.2) ** 0.55, 0.80 * np.abs(1 - np.abs(x) ** 2.1) ** 0.75)
    pts = lambda k, m: [((0.5 + 0.47 * a * m) * G[0], (0.5 + 0.47 * b * k) * G[1]) for a, b in zip(np.concatenate([x, x[::-1]]), np.concatenate([demi, -demi[::-1]]))]
    plein, dedans = Image.new("L", G), Image.new("L", G)
    ImageDraw.Draw(plein).polygon(pts(1, 1), fill=255)
    ImageDraw.Draw(dedans).polygon(pts(0.80, 0.965), fill=255)
    plein, dedans = petit(plein, (L, H)), petit(dedans, (L, H))
    u = np.linspace(0, 1, L)[None].repeat(H, 0)[..., None]
    haut, bas = np.array([60, 225, 255]), np.array([255, 86, 190])
    degrade = (haut * (1 - u) + bas * u)
    v = np.linspace(-1, 1, H)[:, None]
    bandes = np.exp(-((v / 0.045) ** 2)) * 0.9 + np.exp(-(((np.abs(v) - 0.34) / 0.03) ** 2)) * 0.55
    vague = np.exp(-(((v - 0.42 * np.sin(np.linspace(0, 1, L)[None] * 9)) / 0.05) ** 2)) * 0.5
    lum = np.clip(bandes + vague, 0, 1)[..., None]
    corps = Image.fromarray(np.clip(degrade * (1 - lum) * 0.92 + 255 * lum, 0, 255).astype("uint8"), "RGB").convert("RGBA")
    corps.putalpha(dedans)
    im = aplat(flou(plein, 9, 0.8), (90, 170, 255))
    im.alpha_composite(aplat(plein, (255, 255, 255)))
    im.alpha_composite(corps)
    sauver(im.transpose(Image.ROTATE_90), "PlancheLumiere1")  # Roblox lit la longueur d'un ruban dans la hauteur de l'image


# --- RubanSoie1 : le ruban qui suit une main ou un pied (blanc, teinté par l'effet), tête en haut : plein, puis il s'effiloche.
def ruban():
    L, H, g = 512, 128, np.random.default_rng(3)
    y, x = np.mgrid[0:H, 0:L]
    v, u = (y / (H - 1) - 0.5) * 2, x / (L - 1)
    fils = np.zeros((H, L))
    for _ in range(26):
        c, w, k = g.uniform(-0.82, 0.82), g.uniform(0.02, 0.11), g.uniform(0.45, 1.05)
        ligne = np.exp(-(((v - c * (1 - 0.25 * u) - 0.05 * np.sin(u * g.uniform(3, 9) + g.uniform(0, 6))) / w) ** 2))
        fils = np.maximum(fils, ligne * np.clip((k - u) / 0.25, 0, 1) * g.uniform(0.6, 1))
    voile = np.clip(1 - np.abs(v) ** 6, 0, 1) * np.clip(1 - u / 0.6, 0, 1) * 0.75
    a = np.clip(np.maximum(fils, voile), 0, 1) * np.clip((1 - np.abs(v)) / 0.08, 0, 1)
    gris = (205 + 50 * np.clip(fils, 0, 1)).astype("uint8")
    sauver(Image.fromarray(np.dstack([gris, gris, gris, (a * 255).astype("uint8")]), "RGBA").transpose(Image.ROTATE_270), "RubanSoie1")


# --- RubanDanger1 : ruban de chantier jaune et noir, qui se répète.
def danger():
    L, H = 256, 128
    y, x = np.mgrid[0:H * SUR, 0:L * SUR] / SUR
    noir = ((x + y) % 64) < 32
    bord = np.minimum(y, H - y) < 9
    rgb = np.where(noir[..., None], [24, 22, 26], [255, 206, 26])
    rgb = np.where(bord[..., None], [255, 238, 150], rgb)
    a = np.where(np.minimum(y, H - y) < 2, 0, 255)
    sauver(petit(Image.fromarray(np.dstack([rgb, a]).astype("uint8"), "RGBA"), (L, H)).transpose(Image.ROTATE_90), "RubanDanger1")


# --- Etoile1 : étoile de dessin animé, contour sombre (blanche, teintée par l'effet).
def etoile():
    cote = 256
    S = cote * SUR
    fait = lambda r, creux: [(S / 2 + r * S * (1 if i % 2 == 0 else creux) * math.sin(i * math.pi / 5), S * 0.53 - r * S * (1 if i % 2 == 0 else creux) * math.cos(i * math.pi / 5)) for i in range(10)]
    a, b = masque(cote), masque(cote)
    a[1].polygon(fait(0.46, 0.52), fill=255), b[1].polygon(fait(0.36, 0.50), fill=255)
    im = aplat(petit(a[0].filter(ImageFilter.MaxFilter(9)), cote), (46, 40, 52))
    im.alpha_composite(aplat(petit(b[0], cote), (255, 255, 255)))
    sauver(im, "Etoile1")


# --- Confetti1 : bouts de papier qui tournent (planche 4x4), blancs, teintés par l'effet.
def confetti():
    case, planche = 128, Image.new("RGBA", (512, 512))
    for k in range(16):
        a = k / 16 * 2 * math.pi
        S = case * SUR
        l, h = 0.34, 0.20 * abs(math.cos(a)) + 0.02
        gris = int(170 + 85 * abs(math.cos(a - 0.5)))
        m, d = masque(case)
        tour = 0.5 * math.sin(a)
        R = np.array([[math.cos(tour), -math.sin(tour)], [math.sin(tour), math.cos(tour)]])
        d.polygon([tuple(S / 2 + S * (R @ np.array(p))) for p in ((-l, -h), (l, -h * 0.8), (l, h), (-l, h * 0.8))], fill=255)
        planche.paste(aplat(petit(m, case), (gris, gris, gris)), (k % 4 * case, k // 4 * case))
    sauver(planche, "Confetti1")


# --- CouronneOnyx1 : des lames d'onyx jaillissent du sol tout autour du poing, puis se brisent (planche 4x4), pied à 0,86 de la case.
def couronne_onyx():
    case, g = 256, np.random.default_rng(12)
    S, planche = case * SUR, Image.new("RGBA", (1024, 1024))
    lames = []  # x du pied, profondeur (0 = au fond), hauteur, penchée, largeur, retard
    for i, x in enumerate(np.linspace(-0.26, 0.26, 11)):
        bord = abs(x) / 0.26
        lames.append((x + g.uniform(-0.012, 0.012), 0 if i % 2 else 1, (0.17 + 0.29 * bord ** 1.1) * (1 if i % 2 else 0.66) * g.uniform(0.86, 1.12), x * (0.75 + 0.55 * bord) + g.uniform(-0.03, 0.03), 0.021 + 0.011 * bord, g.uniform(0, 0.9)))
    lames.sort(key=lambda l: (l[1], abs(l[0])))
    grain = np.asarray(Image.fromarray((g.random((22, 22)) * 255).astype("uint8")).resize((case, case), Image.BICUBIC), float) / 255
    for k in range(16):
        corps, haut, liseres = Image.new("RGBA", (S, S)), Image.new("RGBA", (S, S)), Image.new("L", (S, S))
        dc, dl = ImageDraw.Draw(corps), ImageDraw.Draw(liseres)
        for x, prof, h, penche, w, retard in lames:
            t = min(max((k + 1 - retard) / 2.6, 0), 1)
            pousse = 1 + 1.9 * (t - 1) ** 3 + 0.9 * (t - 1) ** 2  # jaillit, dépasse un peu, se cale
            if t <= 0:
                continue
            pied = np.array([0.5 + x, 0.80 + 0.055 * prof - 0.03 * (abs(x) / 0.26) ** 2 * (1 if prof else -1)])
            pointe = pied + np.array([penche * h * 1.5, -h]) * pousse
            axe = pointe - pied
            cote = np.array([-axe[1], axe[0]]) / (np.linalg.norm(axe) + 1e-6) * w
            m = pied + axe * 0.34
            crete = pied + axe * 0.30 + cote * 0.25
            P = lambda q: tuple(q * S)
            gauche, droite = [P(pied - cote * 0.7), P(m - cote * 1.15), P(pointe), P(crete), P(pied)], [P(pied + cote * 0.7), P(m + cote * 1.15), P(pointe), P(crete), P(pied)]
            clair, sombre = (74, 30, 44, 255), (12, 4, 9, 255)
            dc.polygon(gauche, fill=clair if x < 0 else sombre), dc.polygon(droite, fill=sombre if x < 0 else clair)
            dc.line([P(crete), P(pointe)], fill=(150, 60, 70, 255), width=3)
            cotes = [P(pied + cote * 0.7), P(m + cote * 1.15), P(pointe)] if x >= 0 else [P(pied - cote * 0.7), P(m - cote * 1.15), P(pointe)]
            dl.line(cotes, fill=255, width=7, joint="curve")
        corps, lis = petit(corps, case), petit(liseres, case)
        braise = 1 - 0.55 * k / 15
        im = Image.new("RGBA", (case, case))
        fond = corps.getchannel("A").filter(ImageFilter.MaxFilter(5))
        im.alpha_composite(aplat(flou(fond, 5, 0.75 * braise), (190, 10, 12)))
        im.alpha_composite(aplat(flou(fond, 0.7), (255, 52, 34)))
        im.alpha_composite(corps)
        im.alpha_composite(aplat(flou(lis, 0.6), (255, 92, 60)))
        im.alpha_composite(aplat(petit(liseres.filter(ImageFilter.MinFilter(5)), case), (255, 226, 200)))
        # la lueur du sol fendu, au pied des lames
        y, x = np.mgrid[0:case, 0:case] / case
        lueur = np.exp(-(((x - 0.5) / 0.24) ** 2 + ((y - 0.85) / 0.030) ** 2)) * 200 * braise * min(1, (k + 1) / 2)
        bas = aplat(Image.fromarray(lueur.astype("uint8")), (255, 60, 36))
        bas.alpha_composite(im)
        a = np.asarray(bas).astype(float).copy()
        part = max(0, (k - 8) / 7.2)  # elles se rongent par le haut, le bord en braise
        if part:
            seuil = grain * 0.55 + np.clip((0.86 - y) / 0.5, 0, 1) * 0.45
            reste = (1 - part * 1.12) - seuil
            a[..., 3] *= np.clip(reste / 0.03, 0, 1)
            chaud = np.clip(1 - reste / 0.07, 0, 1)[..., None]
            a[..., :3] = a[..., :3] * (1 - chaud) + np.array([255, 120, 70]) * chaud
        a[..., 3] *= np.clip((0.93 - y) / 0.05, 0, 1)
        planche.paste(Image.fromarray(np.clip(a, 0, 255).astype("uint8"), "RGBA"), (k % 4 * case, k // 4 * case))
    sauver(planche, "CouronneOnyx1")


DESSINS = {"DrapSang1": drap, "CouronneOnyx1": couronne_onyx, "Griffe1": griffe, "GriffesSol1": griffes_sol, "TigreTete1": tigre, "PlancheLumiere1": planche_surf, "RubanSoie1": ruban, "RubanDanger1": danger, "Etoile1": etoile, "Confetti1": confetti}

# --- DrapSang1 : le bord de la cape en mouvement (ruban du Matador) : velours plissé, galon d'or en bas, bout qui s'effiloche.
def drap():
    L, H = 512, 256
    x, y = np.meshgrid(np.linspace(0, 1, L), np.linspace(0, 1, H))
    g = np.random.default_rng(3)
    onde_ = x * 13 + 1.6 * np.sin(y * 2.4 + x * 5) + .5 * np.sin(x * 31)
    pli = (1 - np.abs(np.sin(onde_)) ** .7) * (.35 + .65 * y)
    c = np.array([176, 10, 24]) * (1.18 - 1.05 * pli)[..., None] + np.array([255, 120, 110]) * (np.clip(np.sin(onde_ + .9), 0, 1) ** 9 * .28)[..., None]
    or_ = np.clip((y - .86) / .02, 0, 1) * np.clip((.965 - y) / .02, 0, 1)
    c = c * (1 - or_[..., None]) + np.array([255, 198, 92]) * (1.1 - .7 * pli)[..., None] * or_[..., None]
    c += g.normal(0, 3, (H, L, 1))
    bord = np.interp(np.arange(H), np.linspace(0, H, 24), g.uniform(.74, .98, 24))[:, None]
    a = np.clip((bord - x) / .03, 0, 1) * np.clip(y / .02, 0, 1) * np.clip((1 - y) / .02, 0, 1)
    sauver(Image.fromarray(np.dstack([np.clip(c, 0, 255), a * 255]).astype(np.uint8), "RGBA"), "DrapSang1")


if __name__ == "__main__":  # un nom ou plusieurs = seulement ceux-là ; un dessin par processus
    from multiprocessing import Process
    import sys
    travail = [Process(target=DESSINS[n]) for n in sys.argv[1:] or DESSINS]
    [p.start() for p in travail], [p.join() for p in travail]
