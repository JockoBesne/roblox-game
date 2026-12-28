# Images de l'effet Phénix (Controllers/PhoenixFx) : l'oiseau de feu, dessiné par calcul, rien d'emprunté.
#   blender -b --factory-startup --python .claude/skills/roblox-vfx-animation/scripts/blender_job.py -- \
#     art/cartes-bonus/effets/phenix.py art/cartes-bonus/effets/phenix
# aile : 4 images de 512 (2 x 2). corps : 2 images de 512 x 1024, côte à côte. flamme : 16 images de 256 (4 x 4).
import os
from concurrent.futures import ThreadPoolExecutor

import numpy as np

OMBRE = (96, 12, 6)
FEU = [(0.0, (255, 246, 196)), (0.28, (255, 214, 84)), (0.58, (255, 138, 26)), (0.86, (236, 52, 14)), (1.0, (170, 18, 10))]


def degrade(s, stops=FEU):
    p = [a for a, _ in stops]
    return np.stack([np.interp(s, p, [c[k] for _, c in stops]) for k in range(3)], -1)


def grille(w, h, demi=1.0):  # y vers le haut ; x de -demi à demi, y dans la même échelle
    x = (np.arange(w) + 0.5) / w * 2 * demi - demi
    y = demi * h / w - (np.arange(h) + 0.5) / w * 2 * demi
    return np.meshgrid(x.astype(np.float32), y.astype(np.float32))


def bruit(x, y, echelle, graine, t=0.0, octaves=2):  # bruit doux ; t de 0 à 1 fait un tour complet
    if (graine, octaves) not in BRUITS:
        BRUITS[graine, octaves] = fx.tex_noise(256, 6, octaves, graine)
    return fx.tex_sample(BRUITS[graine, octaves], x * echelle * 0.5 + 0.5, y * echelle * 0.5 + 0.5 - t).astype(np.float32)


BRUITS = {}


def courbe(points, n=30):
    return np.asarray(fx.tex_curve(points, n))


def trait(x, y, chemin, largeur):  # (dedans > 0, part du chemin 0 à 1, écart au milieu 0 à 1) ; largeur(s)
    best = np.full(x.shape, -9.0, np.float32)
    part = np.zeros_like(best)
    ecart = np.ones_like(best)
    long = np.r_[0, np.cumsum(np.linalg.norm(np.diff(chemin, axis=0), axis=1))]
    long = long / long[-1]
    for a, b, s0, s1 in zip(chemin[:-1], chemin[1:], long[:-1], long[1:]):
        d = b - a
        k = np.clip(((x - a[0]) * d[0] + (y - a[1]) * d[1]) / (d @ d + 1e-12), 0, 1)
        dist = np.hypot(x - a[0] - k * d[0], y - a[1] - k * d[1])
        s = s0 + (s1 - s0) * k
        w = largeur(s)
        f = w - dist
        m = f > best
        best, part, ecart = np.where(m, f, best), np.where(m, s, part), np.where(m, dist / (w + 1e-6), ecart)
    return best, part, np.clip(ecart, 0, 1)


def plume(gros, ventre=0.55):  # fine à la base, large au milieu, pointue au bout
    return lambda s: gros * (0.35 + 0.65 * np.sin(np.pi * np.clip(s / (2 * ventre), 0, 1) ** 0.9) ** 0.8) * np.clip((1.0 - s) / 0.42, 0, 1) ** 0.75 + 0.002


class Toile:
    def __init__(self, w, h, fort=0.0, tordre=None):  # fort : déplacement maximum de `tordre`
        self.x0, self.y0 = grille(w * K, h * K)
        self.x, self.y = tordre(self.x0, self.y0) if tordre else (self.x0, self.y0)
        self.w, self.h, self.fort, self.px = w, h, fort, 2 / (w * K)
        self.rgb = np.zeros(self.x.shape + (3,), np.float32)
        self.a = np.zeros(self.x.shape, np.float32)

    def zone(self, points, marge):  # seulement les pixels autour de la forme : dix fois plus rapide
        marge += self.fort + 0.05
        (x0, y0), (x1, y1) = np.min(points, 0) - marge, np.max(points, 0) + marge
        haut, large = self.x0.shape
        i = lambda v, n: int(np.clip(v, 0, n))
        ligne = lambda y: (haut * self.px / 2 - y) / self.px
        return slice(i(ligne(y1), haut), i(ligne(y0) + 1, haut)), slice(i((x0 + 1) / self.px, large), i((x1 + 1) / self.px + 1, large))

    def poser(self, z, champ, couleur, force=1.0):
        a = np.clip(champ / (2 * self.px) + 0.5, 0, 1) * force
        avant = self.a[z]
        neuf = a + avant * (1 - a)
        self.rgb[z] = (couleur * a[..., None] + self.rgb[z] * (avant * (1 - a))[..., None]) / np.maximum(neuf, 1e-6)[..., None]
        self.a[z] = neuf

    def feu(self, chemin, largeur, gros, lisere=0.012, clair=0.0, graine=1, t=0.0, debut=0.0, fin=1.0):
        # Une plume : bord sombre, nervure claire ; debut et fin : sa place dans le dégradé du feu.
        z = self.zone(chemin, gros + lisere)
        x, y = self.x[z], self.y[z]
        champ, s, ecart = trait(x, y, chemin, largeur)
        self.poser(z, champ + lisere, np.array(OMBRE, np.float32), 0.9)
        s = debut + (fin - debut) * s
        n = bruit(x, y, 2.2, graine, t, 3) - 0.5
        teinte = degrade(np.clip(s * (1 - 0.5 * clair) + 0.4 * n + 0.24 * ecart**2 - 0.25 * clair, 0, 1))
        nerf = np.clip(1 - ecart / 0.16, 0, 1) * np.clip(1 - s, 0, 1)
        teinte = teinte + (np.array([255, 250, 215.0]) - teinte) * (nerf * 0.6)[..., None]
        self.poser(z, champ, teinte)

    def rendu(self):
        pre = np.dstack([self.rgb * self.a[..., None], self.a]).reshape(self.h, K, self.w, K, 4).mean((1, 3))
        a = pre[..., 3]
        rgb = pre[..., :3] / np.maximum(a, 1e-4)[..., None]
        rgb = np.where(a[..., None] > 0.004, rgb, np.array([200, 60, 12.0]))  # sous le transparent : pas de bord noir
        return np.dstack([rgb / 255, a])


K = 1 if os.environ.get("BROUILLON") else 2  # calculé deux fois plus grand, puis réduit : bords lisses


def souffle(x, y, t, fort, graine):  # le feu tord la forme, de plus en plus loin de l'attache
    dx = bruit(x, y, 1.3, graine, t) - 0.5
    dy = bruit(x + 3.1, y, 1.3, graine + 1, t) - 0.5
    return x + dx * fort, y + dy * fort


def aile(t):  # attache à gauche, au milieu de la hauteur ; elle s'ouvre vers la droite et le haut
    c = Toile(512, 512, 0.13, lambda x, y: souffle(x, y, t, 0.26 * np.clip((x + 0.95) / 1.6, 0, 1), 11))
    os_ = courbe([(-1.02, -0.3), (-0.66, -0.08), (-0.28, 0.09), (0.06, 0.12)], 60)
    rangs = (  # (nombre, départ et fin sur l'os, angles, longueurs, grosseur, clarté)
        (13, (0.2, 1.0), (-84, 62), (0.62, 0.92), 0.075, 0.0),
        (11, (0.1, 1.0), (-80, 56), (0.40, 0.58), 0.062, 0.4),
        (10, (0.04, 1.0), (-76, 50), (0.22, 0.34), 0.05, 0.8),
        (9, (0.0, 0.97), (-66, 40), (0.13, 0.19), 0.045, 1.15),
    )
    r = np.random.default_rng(4)
    for rang, (n, (u0, u1), (a0, a1), (l0, l1), gros, clair) in enumerate(rangs):
        for i in range(n):
            u = i / (n - 1)
            p = os_[int((u0 + (u1 - u0) * u) * (len(os_) - 1))]
            ang = np.radians(a0 + (a1 - a0) * u**0.9 + r.uniform(-3, 3))
            lon = (l0 + (l1 - l0) * np.sin(np.pi * (0.1 + 0.6 * u))) * r.uniform(0.92, 1.05)
            d = np.array([np.cos(ang), np.sin(ang)])
            cote = np.array([-d[1], d[0]])
            ch = courbe([p, p + d * lon * 0.5 - cote * lon * 0.07, p + d * lon + cote * lon * 0.12], 20)
            c.feu(ch, plume(gros), gros, clair=clair, graine=20 + rang, t=t)
    c.feu(os_, lambda s: 0.034 * (1 - s) + 0.012, 0.05, clair=0.9, graine=30, t=t, fin=0.3)  # le bord d'attaque
    return c.rendu()


def corps(t):  # tête de rapace de profil, huppe, coeur sur le poitrail, cinq longues plumes ; x de -1 à 1, y de -2 à 2
    c = Toile(512, 1024, 0.13, lambda x, y: souffle(x, y, t, 0.03 + 0.23 * np.clip((-0.1 - y) / 1.7, 0, 1), 41))
    queue = (
        ([(0, 0), (-0.34, -0.42), (-0.6, -0.86), (-0.9, -1.12)], 0.05),
        ([(0, 0), (0.34, -0.42), (0.6, -0.86), (0.9, -1.12)], 0.05),
        ([(0, 0), (-0.2, -0.55), (-0.32, -1.08), (-0.6, -1.52)], 0.055),
        ([(0, 0), (0.2, -0.55), (0.32, -1.08), (0.6, -1.52)], 0.055),
        ([(0, 0), (0.05, -0.6), (-0.06, -1.2), (0.04, -1.86)], 0.065),
    )
    for i, (pts, gros) in enumerate(queue):  # une tige et ses barbes de feu, de plus en plus courtes vers le bout
        ch = courbe(pts, 40)
        for k in range(11):
            u = 0.24 + 0.066 * k
            j = int(u * 39)
            d = ch[j + 1] - ch[j]
            d /= np.linalg.norm(d)
            for sens in (-1, 1):
                cote = np.array([-d[1], d[0]]) * sens
                lon = 0.3 * (1.15 - 0.85 * u)
                barbe = courbe([ch[j], ch[j] + d * lon * 0.55 + cote * lon * 0.42, ch[j] + d * lon * 1.15 + cote * lon * 0.55], 10)
                c.feu(barbe, plume(0.036), 0.036, lisere=0.009, graine=50 + i, t=t, debut=0.15 + 0.55 * u, fin=0.6 + 0.5 * u)
        c.feu(ch, plume(gros, 0.5), gros, lisere=0.009, clair=0.35, graine=50 + i, t=t)
    for i in range(7):  # base de la queue : courtes plumes en éventail
        a = np.radians(-90 + (i - 3) * 17)
        c.feu(courbe([(0, 0.02), (0.24 * np.cos(a), 0.02 + 0.3 * np.sin(a)), (0.4 * np.cos(a), 0.05 + 0.62 * np.sin(a))], 14), plume(0.065), 0.065, clair=0.45, graine=55, t=t)
    for i, pts in enumerate((  # huppe couchée vers l'arrière
        [(0.02, 1.3), (-0.2, 1.36), (-0.42, 1.3), (-0.62, 1.38)],
        [(0.04, 1.33), (-0.14, 1.47), (-0.36, 1.48), (-0.56, 1.62)],
        [(0.07, 1.35), (-0.02, 1.54), (-0.2, 1.64), (-0.32, 1.84)],
    )):
        c.feu(courbe(pts, 20), plume(0.045, 0.5), 0.045, lisere=0.01, clair=0.2, graine=60 + i, t=t)
    # le cou en S et le poitrail d'un seul tenant, puis des rangs de petites plumes par-dessus
    tronc = courbe([(0.0, -0.3), (0.0, 0.1), (0.02, 0.45), (-0.08, 0.82), (-0.05, 1.08), (0.06, 1.27)], 60)
    c.feu(tronc, lambda s: np.interp(s, [0, 0.12, 0.3, 0.45, 0.62, 0.8, 1], [0.02, 0.15, 0.25, 0.225, 0.12, 0.085, 0.1]), 0.26, clair=0.3, graine=71, t=t, debut=0.75, fin=0.0)
    for rang, (y0, n, large) in enumerate(((-0.06, 4, 0.13), (0.1, 5, 0.19), (0.26, 5, 0.2), (0.6, 4, 0.13), (0.74, 3, 0.09), (0.86, 2, 0.05))):
        for i in range(n):
            px = (2 * i / (n - 1) - 1) * large + (-0.05 if y0 > 0.7 else 0)
            lon = 0.2 if y0 < 0.5 else 0.14
            c.feu(courbe([(px * 0.85, y0 + lon * 0.5), (px, y0), (px * 1.12, y0 - lon * 0.5)], 10), plume(0.05), 0.05, lisere=0.008, clair=0.35 + 0.1 * rang, graine=80 + rang, t=t)
    c.feu(courbe([(0.2, 1.31), (0.31, 1.29), (0.38, 1.17)], 14), lambda s: 0.06 * (1 - s) ** 0.8 + 0.003, 0.06, lisere=0.01, clair=0.0, graine=70, t=t, debut=0.45, fin=0.8)  # bec crochu
    c.feu(courbe([(-0.06, 1.24), (0.08, 1.3), (0.24, 1.28)], 14), lambda s: np.interp(s, [0, 0.45, 1], [0.05, 0.115, 0.05]), 0.12, lisere=0.01, clair=0.9, graine=72, t=t, fin=0.35)
    z = c.zone([(0, 0.44)], 0.3)  # le coeur de la carte
    hx, hy = c.x[z] / 0.13, (c.y[z] - 0.44) / 0.13
    coeur = 0.13 * (1 - np.sqrt(hx**2 + (1.15 * hy - 0.75 * np.sqrt(np.abs(hx) + 1e-4)) ** 2))
    c.poser(z, coeur + 0.02, np.array(OMBRE, np.float32))
    c.poser(z, coeur, degrade(np.clip(0.5 - hy * 0.4, 0, 1), [(0, (255, 180, 200)), (0.5, (255, 62, 110)), (1, (205, 14, 70))]))
    for g, teinte, pts in (  # oeil sévère : paupière sombre qui descend vers le bec, iris clair, pupille
        (0.045, (70, 6, 4), [(0.03, 1.375), (0.11, 1.345), (0.2, 1.285)]),
        (0.026, (255, 236, 120), [(0.07, 1.335), (0.12, 1.32), (0.18, 1.285)]),
        (0.016, (60, 4, 4), [(0.115, 1.325), (0.125, 1.318), (0.135, 1.31)]),
    ):
        ch = courbe(pts, 10)
        z = c.zone(ch, g)
        c.poser(z, trait(c.x[z], c.y[z], ch, lambda s: g * np.sin(np.pi * np.clip(s, 0.08, 0.92)) ** 0.6)[0], np.array(teinte, np.float32))
    return c.rendu()


def flamme(t, size):  # une langue de feu qui monte, s'étire puis se déchire ; teintée dans le jeu
    x, y = grille(size, size)
    dx = bruit(x, y, 1.1, 90, t * 0.8) - 0.5
    monte = np.clip((y + 0.9) / 1.8, 0, 1)
    x2 = x + dx * 0.9 * monte
    h = 0.55 + 1.15 * fx.tex_ease(min(t * 2.2, 1), 2)
    v = np.clip((y + 0.88) / h, 0, 1.2)
    large = 0.44 * np.sin(np.pi * np.clip(v, 0, 1) ** 0.55) ** 0.9 * (1 - 0.25 * t)
    f = np.where((y > -0.88) & (v < 1), large - np.abs(x2), -1)
    trou = bruit(x, y, 1.6, 95, t * 1.3)
    f = np.minimum(f, (trou - (0.02 + 0.78 * np.clip((t - 0.3) / 0.7, 0, 1) ** 1.2)) * 0.6)
    alpha = np.clip(f * size / 4 + 0.5, 0, 1)
    valeur = np.where(f > 0.12 - 0.05 * v, 1.0, np.where(f > 0.05, 0.86, 0.62))
    return alpha, valeur


def plume_seule():
    c = Toile(256, 256)
    c.feu(courbe([(-0.62, -0.84), (-0.2, -0.3), (0.12, 0.26), (0.7, 0.86)], 40), plume(0.2, 0.5), 0.2, lisere=0.03, graine=99)
    return c.rendu()


def cercle():  # cercle de feu à plat : langues penchées, de longueurs inégales
    c = Toile(512, 512, 0.05, lambda x, y: souffle(x, y, 0, 0.1, 130))
    r = np.random.default_rng(7)
    for tour, (n, base, long0, long1, gros, clair) in enumerate(((30, 0.55, 0.2, 0.4, 0.05, 0.0), (38, 0.55, 0.08, 0.2, 0.034, 0.6))):
        for i in range(n):
            a = 2 * np.pi * (i + r.uniform(-0.35, 0.35)) / n
            lon, vire = r.uniform(long0, long1), r.uniform(0.25, 0.5)
            pts = [(q * np.cos(b), q * np.sin(b)) for q, b in ((base, a), (base + lon * 0.3, a + vire * 0.55), (base + lon, a + vire))]
            c.feu(courbe(pts, 14), plume(gros, 0.4), gros, lisere=0.008, clair=clair, graine=110 + tour)
    rr, tout = np.hypot(c.x, c.y), (slice(None), slice(None))
    c.poser(tout, 0.012 + 0.012 * bruit(c.x, c.y, 3, 120) - np.abs(rr - 0.555), np.array((255, 244, 200), np.float32))
    return c.rendu()


def planche(images, colonnes):
    lignes = [np.concatenate(images[i : i + colonnes], 1) for i in range(0, len(images), colonnes)]
    return np.concatenate(lignes, 0)


def ecrire(nom, rgba):
    h, w = rgba.shape[:2]
    img = bpy.data.images.new(nom, w, h, alpha=True)
    img.alpha_mode = "STRAIGHT"
    img.colorspace_settings.name = "Non-Color"
    img.pixels = np.clip(rgba, 0, 1)[::-1].astype(np.float32).ravel()
    img.filepath_raw, img.file_format = os.path.join(OUTPUT_DIR, nom + ".png"), "PNG"
    img.save()


def ensemble(dessin, n):  # les images d'une boucle, calculées en même temps
    with ThreadPoolExecutor(n) as equipe:
        return list(equipe.map(lambda k: dessin(k / n), range(n)))


DESSINS = {  # PHENIX=aile,corps devant la commande : seulement ces images ; BROUILLON=1 : quatre fois plus vite
    "aile": lambda: ecrire("aile", planche(ensemble(aile, 4), 2)),
    "corps": lambda: ecrire("corps", planche(ensemble(corps, 2), 2)),
    "plume": lambda: ecrire("plume", plume_seule()),
    "cercle": lambda: ecrire("cercle", cercle()),
    "flamme": lambda: fx.draw_flipbook("flamme", flamme),
}
for nom in os.environ.get("PHENIX", ",".join(DESSINS)).split(","):
    DESSINS[nom]()
