"""Planche de fils 4x4 sur fond noir -> PNG transparent en haute définition, façon glace : traits lisses, coeur blanc et
bords bleu glacé (couleurs dans l'image), miettes de la fin remplacées par des éclats taillés à deux facettes.
Usage : python image_filets_hd.py source sortie.png [pixels par case, 512]"""
import math
import sys
from PIL import Image, ImageChops, ImageDraw, ImageFilter

src, out = sys.argv[1:3]
C = int(sys.argv[3]) if len(sys.argv) > 3 else 512
a = Image.open(src).convert("L")
c0, M = a.width / 4, 8  # case d'origine, marge vide
GLACE = [(0, (30, 110, 225)), (.35, (95, 195, 255)), (.7, (185, 240, 255)), (1, (250, 255, 255))]  # voile -> coeur du trait

def amas(z, seuil=30):  # groupes de pixels qui se touchent
    w, h = z.size
    p, vu = z.tobytes(), bytearray(w * h)
    for i in range(w * h):
        if p[i] > seuil and not vu[i]:
            vu[i] = 1
            g = [i]
            for j in g:  # la liste grandit pendant le parcours
                for v in (j - 1, j + 1, j - w, j + w, j - w - 1, j - w + 1, j + w - 1, j + w + 1):
                    if 0 <= v < w * h and p[v] > seuil and not vu[v]:
                        vu[v] = 1
                        g.append(v)
            yield g

def en_eclats(z, k, mini=150):  # sépare les fils des miettes ; chaque miette donne un éclat orienté comme elle
    w, h = z.size
    garde, eclats = bytearray(w * h), []
    for g in amas(z):
        if len(g) >= mini:
            for j in g:
                garde[j] = 255
        elif len(g) >= 7:
            xs, ys = [j % w for j in g], [j // w for j in g]
            mx, my = sum(xs) / len(g), sum(ys) / len(g)
            sxx, syy = sum((x - mx) ** 2 for x in xs), sum((y - my) ** 2 for y in ys)
            sxy = sum((x - mx) * (y - my) for x, y in zip(xs, ys))
            lon = min(26, max(11, 1.5 * math.hypot(max(xs) - min(xs), max(ys) - min(ys)))) * (1 - .09 * max(0, k - 12))
            eclats.append((mx, my, .5 * math.atan2(2 * sxy, sxx - syy), lon))
    tries, eclats = sorted(eclats, key=lambda e: -e[3]), []
    for e in tries:  # les plus gros d'abord, bien espacés : quelques éclats lisibles, pas un nuage
        if len(eclats) < 7 and all(math.hypot(e[0] - f[0], e[1] - f[1]) > 38 for f in eclats):
            eclats.append(e)
    m = Image.frombytes("L", (w, h), bytes(garde)).filter(ImageFilter.MaxFilter(9)).filter(ImageFilter.GaussianBlur(2))
    return ImageChops.multiply(z, m), eclats

feuille = Image.new("L", (4 * C, 4 * C))
for k in range(1, 17):
    x, y = (k - 1) % 4 * c0, (k - 1) // 4 * c0
    z = a.crop((round(x), round(y), round(x + c0), round(y + c0)))
    e, eclats = 2 * C / z.width, []
    if k >= 10:  # avant, les petites taches font partie de la brume
        z, eclats = en_eclats(z, k)
    z = z.resize((C * 2, C * 2), Image.BICUBIC).filter(ImageFilter.GaussianBlur(C / 256))
    z = z.filter(ImageFilter.UnsharpMask(radius=C / 90, percent=70, threshold=0))  # traits lisses, voiles gardés
    d = ImageDraw.Draw(z)
    for mx, my, t, lon in eclats:
        ux, uy, l, q = math.cos(t), math.sin(t), lon * e / 2, lon * e * .13
        P = lambda s, n: ((mx * e) + ux * s - uy * n, (my * e) + uy * s + ux * n)
        d.polygon([P(-l, 0), P(-l * .15, q), P(l, 0)], fill=245)  # facette éclairée
        d.polygon([P(-l, 0), P(-l * .15, -q), P(l, 0)], fill=120)  # facette dans l'ombre
    halo = z.filter(ImageFilter.GaussianBlur(C / 28)).point(lambda v: round(v * .55))  # lueur froide autour des traits
    z = ImageChops.lighter(z.point(lambda v: max(0, v - 5)), halo).resize((C, C), Image.LANCZOS)
    case = Image.new("L", (C, C))
    case.paste(z.crop((M, M, C - M, C - M)), (M, M))
    assert ImageChops.difference(z, case).getextrema()[1] < 12, f"étape {k} : trait coupé au bord"
    feuille.paste(case, (int((k - 1) % 4) * C, (k - 1) // 4 * C))

def teinte(v, c):
    v /= 255
    for (p, q), (r, s) in zip(GLACE, GLACE[1:]):
        if v <= r:
            return round(q[c] + (s[c] - q[c]) * (v - p) / (r - p))

Image.merge("RGBA", [feuille.point([teinte(v, c) for v in range(256)]) for c in range(3)] + [feuille]).save(out)
print(out, feuille.size)
