"""Cercle de l'aura « Samouraï des âmes » : ciselure d'une garde de sabre, en métal vieilli incrusté de laque violette.
Motifs traditionnels : asanoha (feuille de chanvre), kikkō (écaille de tortue, l'écailles d'armure), cordon tressé, flammes d'estampe.
Usage : python cercle_japonais.py masques coeur|bord dossier   (Pillow)
        <python de Blender> cercle_japonais.py graver coeur|bord dossier images   (numpy ; le relief est éclairé vers l'extérieur, donc il peut tourner)"""
import math
import os
import random
import sys

def dessiner(nom, dossier):
    import cercles_epiques as c
    from cercles_epiques import P, anneau, arc, cercle, d, dl, dp, forme, fuseau, ligne, rond, C, R
    A = random.Random(4)
    def langue(a, r0, r1, tour, large, traits, crochet=.55, onde=.10):
        """Langue de feu d'estampe : elle monte en s'enroulant, la pointe se rabat ; ciselée de traits parallèles."""
        n = 70
        axe = []
        for k in range(n + 1):
            t = k / n
            axe.append(P(r0 + (r1 - r0) * math.sin(math.pi / 2 * min(1, t * 1.10)) - (r1 - r0) * crochet * max(0, t - .74) ** 1.6 * 3, a + tour * t ** 1.25 + tour * onde * math.sin(2 * math.pi * t)))
        ep = lambda t: large * (.30 + .70 * math.sin(math.pi * min(1, .12 + t * 1.02)) ** .9) * (1 - t ** 2.6) ** .85
        def cote(k, s):
            (x0, y0), (x1, y1) = axe[max(0, k - 1)], axe[min(n, k + 1)]
            l, e = math.hypot(x1 - x0, y1 - y0) or 1, ep(k / n) * R * s
            return axe[k][0] - (y1 - y0) / l * e, axe[k][1] + (x1 - x0) / l * e
        tour_ = [cote(k, 1) for k in range(n + 1)] + [cote(k, -1) for k in range(n, -1, -1)]
        forme(tour_, vide=True), forme(tour_, sur=dl)
        for i in range(traits):
            q = -1 + 2 * (i + 1) / (traits + 1)
            fuseau([cote(k, q) for k in range(3, int(n * (.90 - .34 * abs(q) - .10 * (i % 2))))], 2.5, 255, d, .15)
        fuseau([cote(k, 1) for k in range(n + 1)], min(6.5, 2 + large * 100), 255, d, .22), fuseau([cote(k, -1) for k in range(n + 1)], min(4.6, 1.5 + large * 70), 255, d, .22)
    def cordon(r, n, h=.0085):
        cercle(r, h * 2 * R / 4 + 3, 0, d), cercle(r, h * 2 * R / 4, 0, dl)
        for k in range(n):
            fuseau([P(r + h * (2 * t / 8 - 1), 360 / n * (k + .95 * t / 8)) for t in range(9)], 4.6, 255, d, .3)
    if nom == "coeur":
        rond((C, C), .70, vide=True)
        s = .098  # asanoha : triangles, chacun relié à son milieu
        for i in range(-9, 10):
            for j in range(-9, 10):
                V = lambda u, v: (C + (u + v / 2) * s * R, C - v * s * math.sqrt(3) / 2 * R)
                for tri in (((i, j), (i + 1, j), (i, j + 1)), ((i + 1, j), (i + 1, j + 1), (i, j + 1))):
                    p = [V(*q) for q in tri]
                    m = (sum(q[0] for q in p) / 3, sum(q[1] for q in p) / 3)
                    for k in range(3):
                        ligne([p[k], p[(k + 1) % 3]], 1.5, 130), ligne([m, p[k]], 2.0, 175)
        b = lambda r: (C - r * R, C - r * R, C + r * R, C + r * R)
        from PIL import Image, ImageChops, ImageDraw
        garde = Image.new("L", (c.T, c.T))
        ImageDraw.Draw(garde).ellipse(b(.655), fill=255)
        c.metal.paste(0, mask=ImageChops.invert(garde))
        rond((C, C), .385, vide=True)
        for rang in range(6):  # seigaiha : vagues en écailles, du bord vers le centre
            r, n = .350 - .046 * rang, (48, 42, 36, 30, 24, 18)[rang]
            q = math.pi * r / n * 1.06
            for k in range(n):
                L = c.repere(r, (k + rang % 2 / 2) * 360 / n)
                demi = lambda e: [L(q * e * c.cos(t), q * 1.25 * e * c.sin(t) - q * .9) for t in range(-20, 201, 11)]
                forme(demi(1), vide=True), forme(demi(1), 2.6, 225), forme(demi(.68), 1.8, 170), forme(demi(.36), sur=dl)
        rond((C, C), .092, vide=True), cercle(.092, 4), cercle(.074, 1.8, 190)
        for i in range(6):  # couronne de feu, langues fines et inégales
            for da, r1, t, l in ((9, .475, 26, .012), (31, .505, 30, .013), (50, .455, 22, .011), (0, .590, 47, .021), (22, .535, 36, .017), (41, .565, 42, .019)):
                langue(i * 60 + da, .395, r1, t, l, 3 if l > .018 else 2, .7)
        cordon(.392, 108), cercle(.378, 3), cercle(.406, 3)
        cercle(.690, 6), cercle(.668, 2.2, 210)
    else:
        anneau(.725, .902)
        n, h = 72, .0262  # kikkō en trois rangs, écailles emboîtées
        for rang in range(3):
            r = .8135 + (rang - 1) * h * 1.52
            for k in range(n):
                a, l = (k + (.5 if rang % 2 else 0)) * 360 / n, 360 / n / math.sqrt(3)
                hexa = lambda q: [P(r + h * q * math.cos(math.radians(60 * j)), a + l * q * math.sin(math.radians(60 * j))) for j in range(6)]
                forme(hexa(1.0), 2.2, 225)
                forme(hexa(.58), sur=dl) if (k + rang) % 3 == 0 else forme(hexa(.58), 1.6, 160)
        for r0, r1 in ((.725, .757), (.870, .902)):
            for m in (d, dl):
                m.ellipse([C - r1 * R, C - r1 * R, C + r1 * R, C + r1 * R], outline=0, width=round((r1 - r0) * R))
            cordon((r0 + r1) / 2, 180)
            cercle(r0 + .002, 4), cercle(r1 - .002, 4)
        A.seed(2)
        for i in range(12):  # flammes du pourtour, jamais deux pareilles de suite
            for da, r1, t, l in ((8, .948, 13, .013), (0, .990, 21, .020), (18, .966, 15, .016)):
                langue(i * 30 + da, .902, r1, t, l, 2 if l > .015 else 1, .9)
        cercle(.900, 4)
    from PIL import Image
    Image.merge("RGB", [x.resize((2048, 2048), Image.LANCZOS) for x in (c.plaque, c.metal, c.laque)]).save(f"{dossier}/jp_{nom}.png")

def graver(nom, dossier, images):
    import bpy
    import numpy as np
    q = bpy.data.images.load(f"{os.path.abspath(dossier)}/jp_{nom}.png")
    q.colorspace_settings.name = "Non-Color"
    n = q.size[0]
    a = np.zeros(n * n * 4, np.float32)
    q.pixels.foreach_get(a)
    p, m, l = (a.reshape(n, n, 4)[::-1, :, i] for i in range(3))
    f = np.fft.rfftfreq(n)[None, :] ** 2 + np.fft.fftfreq(n)[:, None] ** 2
    flou = lambda x, s: np.fft.irfft2(np.fft.rfft2(x) * np.exp(-2 * math.pi ** 2 * s * s * f), (n, n))
    y, x = np.mgrid[0:n, 0:n] - (n - 1) / 2
    ray = np.hypot(x, y) + 1e-6
    ang = np.arctan2(y, x)
    # usure : tache lisse qui se répète tous les 60 degrés (coeur) ou 30 degrés (bord)
    k = 6 if nom == "coeur" else 12
    use = sum(np.sin(k * j * ang + c1 + ray / n * c2) / j for j, c1, c2 in ((1, .4, 40), (2, 2.1, -65), (3, 4.0, 90), (5, 1.0, -120))) / 2.1
    h = 1.6 * flou(m, 2.2) + 1.1 * flou(m, 5) + .5 * flou(l, 4)
    gy, gx = np.gradient(h)
    rad, tan = (gx * x + gy * y) / ray, (-gx * y + gy * x) / ray
    lum = -(rad * .8 + tan * .6)  # lumière rasante, toujours dans le même sens autour du cercle
    creux = np.clip(flou(m, 9) - .25 * m, 0, 1)
    cote = lambda v, *c: np.stack([np.interp(v, [e[0] for e in c], [e[1][i] / 255 for e in c]) for i in range(3)], -1)
    fer = cote(np.clip(.34 + 1.1 * lum - .35 * creux + .07 * use, 0, 1), (0, (3, 1, 9)), (.4, (13, 7, 28)), (1, (62, 42, 104)))
    argent = cote(np.clip(.50 + 2.5 * lum + .15 * use, 0, 1), (0, (38, 28, 62)), (.35, (116, 102, 146)), (.7, (196, 184, 218)), (1, (252, 246, 255)))
    laque = cote(np.clip(.42 + 1.3 * lum + .20 * use + .30 * (flou(l, 14) - .5), 0, 1), (0, (24, 4, 64)), (.45, (70, 20, 158)), (.8, (118, 48, 232)), (1, (176, 116, 255)))
    c = fer + (laque - fer) * l[..., None]
    c = c + (argent - c) * m[..., None]
    c += .20 * flou(l, 12)[..., None] * np.array([.42, .14, .95])
    alpha = np.clip(np.maximum(np.maximum(p, np.clip(flou(np.maximum(m, l), 4) * 2.2, 0, 1) * .92), np.maximum(m, l)), 0, 1)
    c = np.where(alpha[..., None] > .02, np.clip(c, 0, 1), np.array([14, 5, 44]) / 255)
    s = np.concatenate([c, alpha[..., None]], 2).reshape(n // 2, 2, n // 2, 2, 4).mean((1, 3))
    assert s[[0, -1]][..., 3].max() < .03 and s[:, [0, -1], 3].max() < .03, "le cercle touche le bord"
    q = bpy.data.images.new("s", n // 2, n // 2, alpha=True)
    q.pixels.foreach_set(s[::-1].astype(np.float32).ravel())
    q.filepath_raw, q.file_format = f"{os.path.abspath(images)}/CercleTsuba{nom.capitalize()}1.png", "PNG"
    q.save()

if __name__ == "__main__":
    dessiner(*sys.argv[2:4]) if "masques" in sys.argv else graver(*sys.argv[sys.argv.index("graver") + 1:][:3])
