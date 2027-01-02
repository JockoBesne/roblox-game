"""Assemble les couches de scenes.py : décor, traînées, aura, héros, balles, titre. python composer.py <nom> <dossier> sortie.png"""
import glob
import json
import math
import os
import random
import subprocess
import sys

from PIL import Image, ImageChops, ImageDraw, ImageEnhance, ImageFilter, ImageFont

ICI = os.path.dirname(os.path.abspath(__file__))
PY = os.environ.get("BLENDER_PY", "C:/Program Files/Blender Foundation/Blender 5.3/5.3/python/bin/python.exe")
POLICES = max(glob.glob(os.path.expandvars(r"%LOCALAPPDATA%\Roblox\Versions\*\content\fonts")), key=os.path.getmtime)  # celles du jeu
POLICE = f"{POLICES}/FredokaOne-Regular.ttf"
INK = (27, 16, 48)
rgb = lambda h: tuple(int(h[i : i + 2], 16) for i in (0, 2, 4))


def degrade(l, h, *stops):
    g = Image.new("RGB", (1, h))
    for y in range(h):
        t = y / max(1, h - 1)
        for (a, ca), (b, cb) in zip(stops, stops[1:]):
            if a <= t <= b:
                k = (t - a) / max(1e-6, b - a)
                g.putpixel((0, y), tuple(round(p + (q - p) * k) for p, q in zip(rgb(ca), rgb(cb))))
                break
    return g.resize((l, h))


OR = ((0, "fff6a0"), (0.42, "ffd21f"), (0.62, "ffa51f"), (1, "ff6a12"))
BLANC = ((0, "ffffff"), (0.5, "ffffff"), (1, "bfe0ff"))


def titre(lignes, taille, angle=-5, arc=0.0, contour=0.085, relief=0.09):
    """Texte cartoon du jeu : Fredoka One, dégradé, contour encre, relief. lignes = [(texte, dégradé, échelle)]"""
    calques, larg = [], 0
    for texte, coul, k in lignes:
        t = int(taille * k)
        f = ImageFont.truetype(POLICE, t)
        c, r = max(3, int(t * contour)), int(t * relief)
        l = int(f.getlength(texte)) + 4 * c + 8
        h = int(t * 1.25) + 4 * c + r
        forme = Image.new("L", (l, h))
        ImageDraw.Draw(forme).text((2 * c + 4, 2 * c), texte, 255, f)
        gras = Image.new("L", (l, h))
        ImageDraw.Draw(gras).text((2 * c + 4, 2 * c), texte, 255, f, stroke_width=c)
        bord = Image.new("L", (l, h))
        for i in range(r + 1):
            bord = ImageChops.lighter(bord, ImageChops.offset(gras, 0, i))
        b = forme.getbbox()
        im = Image.new("RGBA", (l, h), INK + (0,))
        im.paste(INK + (255,), (0, 0), bord)
        cote = Image.new("L", (l, h))
        for i in range(r + 1):
            cote = ImageChops.lighter(cote, ImageChops.offset(forme, 0, i))
        im.paste(Image.new("RGBA", (l, h), tuple(int(q * 0.62) for q in rgb(coul[-1][1])) + (255,)), (0, 0), cote)
        plein = Image.new("RGB", (l, h))
        plein.paste(degrade(l, b[3] - b[1], *coul), (0, b[1]))
        im.paste(plein, (0, 0), forme)
        reflet = ImageChops.subtract(forme, ImageChops.offset(forme, 0, max(2, t // 34)))
        im.paste((255, 255, 255, 255), (0, 0), reflet.point(lambda v: int(v * 0.85)))
        im = im.crop((0, 0, l, im.getbbox()[3]))
        calques.append((im, b[1] - c, b[3] + r + c))
        larg = max(larg, l)
    haut = sum(b - a for _, a, b in calques)
    T = Image.new("RGBA", (larg, haut + 40), INK + (0,))
    y = 10
    for im, a, b in calques:
        T.alpha_composite(im.crop((0, max(0, a), im.width, min(im.height, b + 4))), ((larg - im.width) // 2, y))
        y += int((b - a) * 0.93)
    return T.rotate(angle, Image.BICUBIC, True)


def ombre(im, r=14, dy=10, force=0.55):
    a = Image.new("L", (im.width + 6 * r, im.height + 6 * r))
    a.paste(im.getchannel("A"), (3 * r, 3 * r + dy))
    a = a.filter(ImageFilter.GaussianBlur(r)).point(lambda v: int(v * force))
    o = Image.new("RGBA", a.size, (8, 4, 22, 0))
    o.putalpha(a)
    o.alpha_composite(im, (3 * r, 3 * r))
    return o, 3 * r


def poser(base, im, centre, r=14):
    o, m = ombre(im, r)
    x, y = int(centre[0] - o.width / 2), int(centre[1] - o.height / 2)
    toile = Image.new("RGBA", base.size, (0, 0, 0, 0))
    toile.paste(o, (x, y))
    base.alpha_composite(toile)


def aura(masque, teinte="or", longueur=1.0, graine=3, halo=0.5):
    W, H = masque.size
    w, h = W // 2, H // 2
    t = os.environ.get("TEMP", ".")
    a, b = f"{t}/aura_m{os.getpid()}.raw", f"{t}/aura_s{os.getpid()}.raw"
    open(a, "wb").write(masque.resize((w, h)).tobytes())
    subprocess.run([PY, f"{ICI}/aura.py", a, str(w), str(h), b, teinte, str(longueur), str(graine), str(halo)], check=True)
    im = Image.frombytes("RGBA", (w, h), open(b, "rb").read()).resize((W, H), Image.BICUBIC).filter(ImageFilter.GaussianBlur(W / 1500))
    os.remove(a), os.remove(b)
    return im


def trainee(taille, e, coul, longueur=5.0, force=0.8):
    """Queue de comète derrière une balle, du côté d'où elle vient."""
    (x, y, _), (qx, qy, _), r = e["p"], e["q"], e["r"]
    d = math.hypot(qx - x, qy - y) or 1
    ux, uy, L = (qx - x) / d, (qy - y) / d, r * longueur
    im = Image.new("RGBA", taille, rgb(coul[1]) + (0,))
    for (c, larg, al, k) in ((coul[1], 0.98, 0.55, 1.0), (coul[0], 0.72, 0.7, 0.72), ("ffffff", 0.36, 0.75, 0.45)):
        m = Image.new("L", taille)
        dr = ImageDraw.Draw(m)
        n = 60
        for i in range(n, -1, -1):
            t = i / n
            q = r * larg * (1 - t) ** 0.8
            cx, cy = x + ux * L * k * t, y + uy * L * k * t
            dr.ellipse((cx - q, cy - q, cx + q, cy + q), fill=int(255 * al * force * (1 - t) ** 1.1))
        m = m.filter(ImageFilter.GaussianBlur(max(1, r * 0.07)))
        im.alpha_composite(Image.merge("RGBA", [Image.new("L", taille, v) for v in rgb(c)] + [m]))
    return im


def braises(taille, masque, coul, n, graine=1, rayon=(2, 7)):
    R = random.Random(graine)
    W, H = taille
    x0, y0, x1, y1 = masque.getbbox()
    im, k = Image.new("RGBA", taille, rgb(coul) + (0,)), W / 1920
    d = ImageDraw.Draw(im)
    for _ in range(n):
        x, y = R.gauss((x0 + x1) / 2, (x1 - x0) * 0.42), R.uniform(y0 - H * 0.12, y1)
        r, a = R.uniform(*rayon) * k, R.randint(150, 255)
        s = R.uniform(1.0, 2.4)
        d.ellipse((x - r, y - r * s, x + r, y + r * s), fill=rgb(coul) + (a,))
    lueur = im.filter(ImageFilter.GaussianBlur(7 * k))
    lueur.alpha_composite(im.filter(ImageFilter.GaussianBlur(0.8 * k)))
    return lueur


def finir(im, lueur=0.35, vignette=0.42, sat=1.1):
    im = im.convert("RGB")
    W, H = im.size
    clair = im.point(lambda v: max(0, v - 190) * 3).filter(ImageFilter.GaussianBlur(W / 70))
    im = ImageChops.screen(im, clair.point(lambda v: int(v * lueur)))
    v = Image.new("L", (W // 8, H // 8), 0)
    ImageDraw.Draw(v).ellipse((-W // 50, -H // 50, W // 8 + W // 50, H // 8 + H // 50), fill=255)
    v = v.filter(ImageFilter.GaussianBlur(W / 90)).resize((W, H), Image.BICUBIC)
    im = Image.composite(im, im.point(lambda q: int(q * (1 - vignette))), v)
    return ImageEnhance.Color(im).enhance(sat).convert("RGBA")


def lire(d, n):
    return Image.open(f"{d}/{n}.png").convert("RGBA")


FEU, GLACE, ROSE = ("ffd46a", "ff7a1a"), ("cfe9ff", "4f9bff"), ("ffd0f4", "ff3fb0")


def stade(d):
    fond, p = lire(d, "fond"), lire(d, "heros")
    E, T, k = json.load(open(f"{d}/ecran.json")), fond.size, fond.width / 1920
    flou = fond.filter(ImageFilter.GaussianBlur(3.2 * k))
    im = ImageEnhance.Brightness(flou).enhance(0.86)
    m = p.getchannel("A")
    im.alpha_composite(trainee(T, E["loin"], GLACE))
    im.alpha_composite(lire(d, "loin").filter(ImageFilter.GaussianBlur(1.5 * k)))
    im.alpha_composite(trainee(T, E["milieu"], GLACE, 4))
    im.alpha_composite(lire(d, "milieu"))
    im.alpha_composite(trainee(T, E["avant"], FEU, 5, 0.7))
    im.alpha_composite(aura(m, "or", 0.75, 4))
    im.alpha_composite(braises(T, m, "ffd65a", 46))
    im.alpha_composite(p)
    im.alpha_composite(lire(d, "avant"))
    im = finir(im)
    poser(im, titre([("AURA", OR, 1.0), ("DODGE", BLANC, 1.0)], int(250 * k)), (T[0] * 0.27, T[1] * 0.27), int(16 * k))
    return im


def icone(d):
    fond, p = lire(d, "fond"), lire(d, "heros")
    E, T, k = json.load(open(f"{d}/ecran.json")), fond.size, fond.width / 1024
    im = ImageEnhance.Brightness(fond.filter(ImageFilter.GaussianBlur(5 * k))).enhance(1.05)
    m = p.getchannel("A")
    im.alpha_composite(aura(m, "or", 0.72, 8))
    im.alpha_composite(braises(T, m, "ffe07a", 26, rayon=(4, 10)))
    im.alpha_composite(p)
    im.alpha_composite(trainee(T, E["avant"], ("ffb090", "ff3c1a"), 4.2, 1.0))
    b = lire(d, "avant")
    halo = Image.new("RGBA", T, rgb("ff8a2a") + (0,))
    halo.putalpha(b.getchannel("A").filter(ImageFilter.GaussianBlur(9 * k)).point(lambda v: min(255, int(v * 1.5))))
    im.alpha_composite(halo)
    im.alpha_composite(b)
    return finir(im, 0.25, 0.3)


def roi(d):
    fond, p = lire(d, "fond"), lire(d, "heros")
    E, T, k = json.load(open(f"{d}/ecran.json")), fond.size, fond.width / 1920
    im = ImageEnhance.Brightness(fond.filter(ImageFilter.GaussianBlur(2.2 * k))).enhance(1.12)
    m = p.getchannel("A")
    x0, y0, x1, y1 = m.getbbox()
    cx = (x0 + x1) / 2
    # colonne de lumière du dernier survivant (Controllers/Crown)
    c = Image.new("L", T)
    q = ImageDraw.Draw(c)
    for l, v in ((330, 90), (250, 120), (165, 150)):
        q.polygon([(cx - l * 0.72 * k, 0), (cx + l * 0.72 * k, 0), (cx + l * k, y1), (cx - l * k, y1)], fill=v)
        q.ellipse((cx - l * k, y1 - l * 0.2 * k, cx + l * k, y1 + l * 0.2 * k), fill=v)
    c = c.filter(ImageFilter.GaussianBlur(26 * k))
    im.alpha_composite(Image.merge("RGBA", [Image.new("L", T, v) for v in (255, 226, 150)] + [c]))
    for n, co in (("b3", ("eaffa0", "8fe01a")), ("b2", GLACE)):
        im.alpha_composite(trainee(T, E[n], co, 5))
        im.alpha_composite(lire(d, n))
    pieds = Image.new("L", T)
    pieds.paste(m.crop((0, int(y0 + (y1 - y0) * 0.56), T[0], T[1])), (0, int(y0 + (y1 - y0) * 0.56)))
    im.alpha_composite(aura(pieds, "or", 0.8, 9, 0.35))
    im.alpha_composite(braises(T, m, "ffd65a", 90, 5))
    im.alpha_composite(p)
    im.alpha_composite(trainee(T, E["b1"], ("e8c8ff", "a040ff"), 4))
    im.alpha_composite(lire(d, "b1"))
    im = finir(im, 0.4)
    poser(im, titre([("LAST ONE", BLANC, 0.82), ("STANDING", OR, 1.0)], int(196 * k), -4), (T[0] * 0.285, T[1] * 0.27), int(16 * k))
    return im


def carte(ident, nom, rarete, coul, h):
    """Une carte bonus comme à l'écran (Controllers/BonusCards) : verre sombre, bandeau de rareté, dessin, nom."""
    S = 900
    W, clair = int(S * 0.75), tuple(int(c + (255 - c) * 0.3) for c in rgb(coul))
    hx = lambda c: "%02x%02x%02x" % c
    bas = tuple(int(a + (b - a) * 0.38) for a, b in zip((11, 16, 32), rgb(coul)))
    im = degrade(W, S, (0, "0b1020"), (1, hx(bas))).convert("RGBA")
    im.paste(degrade(W, 144, (0, hx(clair)), (1, coul)), (0, 0))
    f = ImageFont.truetype(f"{POLICES}/Montserrat-Black.ttf", 84)
    d = ImageDraw.Draw(im)
    d.text((W / 2, 74), rarete, (10, 12, 20) if rarete == "LEGENDARY" else (255, 255, 255), f, "mm")
    art = Image.open(f"{ICI}/../../art/cartes-bonus/{ident}.png").convert("RGBA")
    art = art.resize((int(W * 1.12), int(W * 1.12 * art.height / art.width)), Image.LANCZOS)
    im.alpha_composite(art.crop(((art.width - W) // 2, 0, (art.width + W) // 2, art.height)), (0, 180))
    lignes = nom.split()
    t = 118 if len(lignes) == 1 else 94
    f = ImageFont.truetype(f"{POLICES}/Montserrat-Black.ttf", t)
    for i, l in enumerate(lignes):
        d.text((W / 2, (770 if len(lignes) == 1 else 730 + i * 94)), l, (255, 255, 255), f, "mm", stroke_width=9, stroke_fill=(10, 12, 20))
    m = Image.new("L", (W, S))
    ImageDraw.Draw(m).rounded_rectangle((0, 0, W - 1, S - 1), 54, 255)
    im.putalpha(m)
    ImageDraw.Draw(im).rounded_rectangle((6, 6, W - 7, S - 7), 50, None, rgb(coul) + (255,), 16)
    return im.resize((int(h * 0.75), h), Image.LANCZOS)


def cartes(d):
    fond, p = lire(d, "fond"), lire(d, "heros")
    T, k = fond.size, fond.width / 1920
    im = ImageEnhance.Brightness(fond.filter(ImageFilter.GaussianBlur(4 * k))).enhance(1.0)
    m = p.getchannel("A")
    im.alpha_composite(aura(m, "or", 0.6, 6))
    im.alpha_composite(braises(T, m, "ffe07a", 30, 3))
    im.alpha_composite(p)
    for ident, nom, r, co, x, y, h, a in (
        ("DoubleDash", "DOUBLE DASH", "RARE", "3c8cff", 0.494, 0.635, 490, 8),
        ("Ghost", "GHOST", "EPIC", "aa50ff", 0.896, 0.635, 490, -8),
        ("Phoenix", "PHOENIX", "LEGENDARY", "ffc328", 0.695, 0.60, 620, 0),
    ):
        c = carte(ident, nom, r, co, int(h * k)).rotate(a, Image.BICUBIC, True)
        g = Image.new("RGBA", T, rgb(co) + (0,))
        z = Image.new("L", T)
        z.paste(c.getchannel("A"), (int(x * T[0] - c.width / 2), int(y * T[1] - c.height / 2)))
        g.putalpha(z.filter(ImageFilter.GaussianBlur(34 * k)).point(lambda v: min(255, int(v * 1.15))))
        im.alpha_composite(g)
        poser(im, c, (x * T[0], y * T[1]), int(10 * k))
    im = finir(im, 0.2, 0.35)
    poser(im, titre([("PICK YOUR POWER", OR, 1.0)], int(172 * k), 2), (T[0] * 0.5, T[1] * 0.125), int(14 * k))
    return im


def arenes(d):
    """Les cinq arènes en bandes penchées, le héros déborde de sa bande."""
    noms = ("Sport", "Forest", "Neon", "Gladiator", "Inferno")
    x = d[: -len("arenes")]
    k = lire(x + "a_Sport", "fond").height / 1080
    T, pente = (int(1920 * k), int(1080 * k)), 150 * k
    im, feux, heros = Image.new("RGBA", T, INK + (255,)), Image.new("RGBA", T, (0, 0, 0, 0)), Image.new("RGBA", T, (0, 0, 0, 0))
    larg = T[0] / 5
    traits = Image.new("RGBA", T, (0, 0, 0, 0))
    teintes = {"Sport": "or", "Forest": "or", "Neon": "violet", "Gladiator": "or", "Inferno": "rouge"}
    queue = {"Sport": GLACE, "Forest": FEU, "Neon": ("e8ffb0", "4fe0ff"), "Gladiator": FEU, "Inferno": ("e8c8ff", "a040ff")}
    for i, n in enumerate(noms):
        c = x + "a_" + n
        f, p, b = lire(c, "fond"), lire(c, "heros"), lire(c, "balle")
        e = json.load(open(f"{c}/ecran.json"))["balle"]
        cx = (i + 0.5) * larg
        ox = int(cx - f.width / 2)
        bande = Image.new("L", T)
        P = [(i * larg + pente / 2, 0), ((i + 1) * larg + pente / 2, 0), ((i + 1) * larg - pente / 2, T[1]), (i * larg - pente / 2, T[1])]
        if i == 0:
            P[0], P[3] = (0, 0), (0, T[1])
        if i == 4:
            P[1], P[2] = (T[0], 0), (T[0], T[1])
        ImageDraw.Draw(bande).polygon(P, fill=255)
        s = f.filter(ImageFilter.GaussianBlur(2.5 * k))
        s = ImageEnhance.Brightness(s).enhance(1.12)
        s.alpha_composite(trainee(f.size, e, queue[n], 4, 0.6))
        toile = Image.new("RGBA", T)
        toile.paste(s, (ox, 0))
        im.paste(toile, (0, 0), bande)
        if i:
            ImageDraw.Draw(traits).line([(i * larg + pente / 2, -5), (i * larg - pente / 2, T[1] + 5)], (255, 255, 255, 255), int(12 * k))
        r = 0.74  # le héros et sa balle, un peu réduits, débordent de la bande
        g = p.copy()
        g.alpha_composite(b)
        for calque, g in ((feux, aura(p.getchannel("A"), teintes[n], 0.38, 3 + i, 0.3)), (heros, g)):
            g = g.resize((int(f.width * r), int(f.height * r)), Image.LANCZOS)
            t2 = Image.new("RGBA", T)
            t2.paste(g, (int(cx - g.width / 2 - 30 * k), T[1] - g.height))
            calque.alpha_composite(t2)
    im.alpha_composite(traits)
    im.alpha_composite(feux)
    im.alpha_composite(heros)
    im = finir(im, 0.2, 0.25)
    poser(im, titre([("5 ARENAS", OR, 1.0)], int(230 * k), 2), (T[0] * 0.5, T[1] * 0.17), int(16 * k))
    return im


def eclat(T, lieu, r, coul, graine=2):
    """Éclair à la bouche du canon : halo et pointes."""
    R, (x, y) = random.Random(graine), lieu[:2]
    im = Image.new("RGBA", T, rgb(coul) + (0,))
    for larg, c, f in ((1.0, coul, 0.20), (0.62, "ffe9a0", 0.10), (0.36, "ffffff", 0.05)):
        m = Image.new("L", T)
        P = []
        for i in range(20):
            q, d = 2 * math.pi * i / 20 + R.uniform(-0.08, 0.08), r * larg * (R.uniform(0.85, 1.25) if i % 2 else 0.5)
            P.append((x + d * math.cos(q), y + d * math.sin(q)))
        ImageDraw.Draw(m).polygon(P, fill=255)
        m = ImageChops.lighter(m.filter(ImageFilter.GaussianBlur(r * f)), m.filter(ImageFilter.GaussianBlur(r * 0.35)).point(lambda v: int(v * 0.8)))
        im.alpha_composite(Image.merge("RGBA", [Image.new("L", T, v) for v in rgb(c)] + [m]))
    return im


def depart(d, flou, clair=1.0):
    """Ce que toutes les images partagent : décor flouté, héros, positions à l'écran, taille, échelle."""
    fond, p = lire(d, "fond"), lire(d, "heros")
    k = fond.width / 1920
    im = ImageEnhance.Brightness(fond.filter(ImageFilter.GaussianBlur(flou * k))).enhance(clair)
    return im, p, p.getchannel("A"), json.load(open(f"{d}/ecran.json")), fond.size, k


VERTE, VIOLETTE = ("eaffa0", "8fe01a"), ("e8c8ff", "a040ff")


def esquive(d):
    im, p, m, E, T, k = depart(d, 1.2, 1.0)
    im.alpha_composite(eclat(T, E["avant"]["q"], 95 * k, "ff8a1a"))
    im.alpha_composite(trainee(T, E["avant"], FEU, 3.2, 0.85))
    im.alpha_composite(aura(m, "or", 0.7, 4))
    im.alpha_composite(braises(T, m, "ffd65a", 40))
    im.alpha_composite(p)
    im.alpha_composite(lire(d, "avant"))
    im = finir(im)
    poser(im, titre([("DODGE!", OR, 1.0)], int(265 * k)), (T[0] * 0.285, T[1] * 0.2), int(16 * k))
    return im


def frole(d):
    im, p, m, E, T, k = depart(d, 4, 1.0)
    im.alpha_composite(trainee(T, E["loin"], ROSE, 4))
    im.alpha_composite(lire(d, "loin").filter(ImageFilter.GaussianBlur(1.5 * k)))
    im.alpha_composite(trainee(T, E["avant"], ("c8fbff", "22c8ff"), 4.5, 0.95))
    im.alpha_composite(aura(m, "or", 0.6, 7))
    im.alpha_composite(braises(T, m, "ffe07a", 30, 3))
    im.alpha_composite(p)
    im.alpha_composite(lire(d, "avant"))
    im = finir(im, 0.3)
    poser(im, titre([("TOO", BLANC, 0.9), ("CLOSE!", OR, 1.0)], int(215 * k), -6), (T[0] * 0.245, T[1] * 0.25), int(16 * k))
    return im


def survivre(d):
    im, p, m, E, T, k = depart(d, 0.6, 1.2)
    im.alpha_composite(trainee(T, E["b3"], VERTE, 5))
    im.alpha_composite(lire(d, "b3"))
    for n in ("b1", "b2"):
        im.alpha_composite(eclat(T, E[n]["q"], 62 * k, "ff7a1a", 5))
    im.alpha_composite(trainee(T, E["b2"], GLACE, 5))
    im.alpha_composite(lire(d, "b2"))
    im.alpha_composite(aura(m, "or", 0.55, 9, 0.4))
    im.alpha_composite(braises(T, m, "ffd65a", 60, 5))
    im.alpha_composite(p)
    im.alpha_composite(trainee(T, E["b1"], VIOLETTE, 3.5, 0.9))
    im.alpha_composite(lire(d, "b1"))
    im = finir(im, 0.4, 0.35)
    poser(im, titre([("CAN YOU SURVIVE?", OR, 1.0)], int(170 * k), 2), (T[0] * 0.5, T[1] * 0.13), int(16 * k))
    return im


def ensemble(d):
    im, p, m, E, T, k = depart(d, 2.4, 1.14)
    im.alpha_composite(trainee(T, E["loin"], ROSE, 5))
    im.alpha_composite(lire(d, "loin"))
    for n in ("j3", "j4", "j1", "j2"):
        im.alpha_composite(lire(d, n))
    im.alpha_composite(trainee(T, E["avant"], FEU, 3.5, 0.8))
    im.alpha_composite(lire(d, "avant"))
    im.alpha_composite(aura(m, "or", 0.5, 4, 0.35))
    im.alpha_composite(braises(T, m, "ffd65a", 30))
    im.alpha_composite(p)
    im = finir(im, 0.25, 0.3)
    poser(im, titre([("UP TO 12 PLAYERS", OR, 1.0)], int(160 * k), 2), (T[0] * 0.5, T[1] * 0.12), int(14 * k))
    return im


def icone_stade(d):
    return icone(d)


if __name__ == "__main__":
    nom, dossier, sortie = sys.argv[1:4]
    im = globals()[nom](f"{dossier}/{nom}").convert("RGB")
    if nom.startswith("icone"):  # Roblox demande 512 x 512
        im = im.resize((512, 512), Image.LANCZOS)
    im.save(sortie, quality=95, subsampling=0) if sortie.endswith("jpg") else im.save(sortie)
