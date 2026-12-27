"""Ornements fins des noms d'arènes (Controllers/ArenaTitle), blancs à teinter en jeu, une planche de 1024 x 1024.

python art/transition/noms.py   (Pillow)
Cases (x, y, largeur, hauteur) : les mêmes dans ArenaTitle.luau.
  feuille 0,0,256,256        lueur 256,0,256,256        poussière 512,0,256,256     éclat 768,0,256,256
  laurier 0,256,256,256      braise 256,256,256,256     ombre 512,256,256,256
  rinceau 0,512,1024,256     filet 0,768,1024,64        ligne 0,832,1024,64
"""

import math
import random
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageFilter

K = 4  # dessiné 4 fois plus grand, puis réduit : bords nets et lisses
OUT = Path(__file__).parent / "NomsArenes1.png"
sheet = Image.new("RGBA", (1024, 1024), (255, 255, 255, 0))


def paste(grey, alpha, x, y, w, h):
    """grey, alpha : images « L » ; l'alpha garde ses bords, le gris ne bave pas dehors."""
    size = (w, h)
    grey, alpha = grey.resize(size, Image.LANCZOS), alpha.resize(size, Image.LANCZOS)
    sheet.paste(Image.merge("RGBA", (grey, grey, grey, alpha)), (x, y))


def layer(w, h, value=0):
    return Image.new("L", (w * K, h * K), value)


def leaf(grey, alpha, x, y, length, angle, wide=0.3, vein=True):
    """Feuille fine : une moitié claire, une moitié dans l'ombre, nervure. (x, y) = pied, angle en radians."""
    ux, uy = math.cos(angle), math.sin(angle)

    def at(along, side):
        return (x + ux * along * length - uy * side * length, y + uy * along * length + ux * side * length)

    steps = [i / 24 for i in range(25)]
    edge = [wide * math.sin(math.pi * u**0.8) ** 1.25 / 2 for u in steps]
    bend = [0.05 * math.sin(math.pi * u) for u in steps]
    middle = [at(u, b) for u, b in zip(steps, bend)]
    left = [at(u, b - e) for u, b, e in zip(steps, bend, edge)]
    right = [at(u, b + e) for u, b, e in zip(steps, bend, edge)]
    ImageDraw.Draw(alpha).polygon(left + right[::-1], fill=255)
    pen = ImageDraw.Draw(grey)
    pen.polygon(left + middle[::-1], fill=255)
    pen.polygon(right + middle[::-1], fill=178)
    if vein:
        pen.line(middle, fill=120, width=max(2, round(length * 0.012)))


def curve(points, count=160):
    """Bézier cubique."""
    a, b, c, d = points
    out = []
    for i in range(count + 1):
        t = i / count
        m = 1 - t
        out.append(
            tuple(m**3 * a[k] + 3 * m * m * t * b[k] + 3 * m * t * t * c[k] + t**3 * d[k] for k in (0, 1))
        )
    return out


def stroke(alpha, points, start, end):
    """Trait qui s'affine."""
    pen = ImageDraw.Draw(alpha)
    for i, (x, y) in enumerate(points):
        r = (start + (end - start) * i / max(len(points) - 1, 1)) / 2
        pen.ellipse((x - r, y - r, x + r, y + r), fill=255)


def spiral(x, y, radius, angle, turns, way):
    """Vrille : part de (x, y) dans la direction angle et s'enroule."""
    points, count = [], 220
    step = 2 * math.pi * radius * turns / count * 0.55
    for i in range(count):
        points.append((x, y))
        x, y = x + math.cos(angle) * step, y + math.sin(angle) * step
        angle += way * 2 * math.pi * turns / count * (0.35 + 1.3 * i / count)
    return points


# Feuille
grey, alpha = layer(256, 256, 255), layer(256, 256)
leaf(grey, alpha, 128 * K, 246 * K, 236 * K, -math.pi / 2, 0.3)
paste(grey, alpha, 0, 0, 256, 256)

# Lueur : dégradé doux jusqu'à zéro au bord
glow = Image.new("L", (256, 256))
glow.putdata(
    [
        round(255 * max(0, 1 - math.hypot(x - 127.5, y - 127.5) / 127) ** 2.2)
        for y in range(256)
        for x in range(256)
    ]
)
paste(Image.new("L", (256, 256), 255), glow, 256, 0, 256, 256)

# Poussière : nuage doux, irrégulier, sans contour
random.seed(4)
cloud = Image.new("L", (256, 256))
for _ in range(90):
    a, d = random.random() * 2 * math.pi, random.random() ** 0.7 * 66
    x, y, r = 128 + d * math.cos(a) * 1.15, 134 + d * math.sin(a) * 0.8, 10 + 22 * random.random()
    puff = Image.new("L", (256, 256))
    ImageDraw.Draw(puff).ellipse((x - r, y - r, x + r, y + r), fill=random.randint(8, 26))
    cloud = ImageChops.add(cloud, puff.filter(ImageFilter.GaussianBlur(r * 0.45)))
shade = Image.linear_gradient("L").point(lambda v: 255 - v * 70 // 255)
paste(shade, ImageChops.multiply(cloud, glow.point(lambda v: min(255, v * 4))), 512, 0, 256, 256)

# Éclat : étoile de lumière très fine
flare = Image.new("L", (256, 256))
values = []
for y in range(256):
    for x in range(256):
        u, v = abs(x - 127.5) / 127, abs(y - 127.5) / 127
        ray = max(0, 1 - u) ** 3 * math.exp(-((v * 60) ** 2)) + max(0, 1 - v * 1.7) ** 3 * math.exp(-((u * 60) ** 2))
        core = math.exp(-((math.hypot(u, v) * 9) ** 2)) + 0.35 * max(0, 1 - math.hypot(u, v) * 1.6) ** 3
        values.append(round(255 * min(1, ray + core)))
flare.putdata(values)
paste(Image.new("L", (256, 256), 255), flare, 768, 0, 256, 256)

# Laurier : branche fine, feuilles par paires, posée à droite d'un nom (à retourner pour la gauche)
grey, alpha = layer(256, 256, 255), layer(256, 256)
stem = [(p[0] * K, p[1] * K) for p in curve([(34, 222), (142, 212), (206, 134), (150, 44)])]
stroke(alpha, stem, 7 * K, 2 * K)
for i in range(9):
    at = 14 + i * 16
    (x, y), (x1, y1) = stem[at], stem[min(at + 4, 160)]
    along = math.atan2(y1 - y, x1 - x)
    length = (60 - 2.6 * i) * K
    leaf(grey, alpha, x, y, length, along - 0.62, 0.34)
    leaf(grey, alpha, x, y, length, along + 0.62, 0.34)
leaf(grey, alpha, *stem[156], 40 * K, math.atan2(stem[160][1] - stem[150][1], stem[160][0] - stem[150][0]), 0.34)
paste(grey, alpha, 0, 256, 256, 256)

# Braise : point chaud avec une courte traînée vers le bas
values = []
for y in range(256):
    for x in range(256):
        u, v = (x - 127.5) / 127, (y - 90) / 127
        wide = 0.10 * max(0, 1 - max(v, 0) / 1.1) + 0.012
        tail = math.exp(-((u / wide) ** 2)) * (math.exp(-((v / 0.11) ** 2)) if v < 0 else max(0, 1 - v / 1.1) ** 1.6)
        values.append(round(255 * min(1, tail + 0.4 * max(0, 1 - math.hypot(u, v) * 2.1) ** 2)))
ember = Image.new("L", (256, 256))
ember.putdata(values)
paste(Image.new("L", (256, 256), 255), ember, 256, 256, 256, 256)

# Ombre : plate au milieu, s'éteint doucement vers les bords
shadow = Image.new("L", (256, 256))
shadow.putdata(
    [
        round(255 * max(0, 1 - ((x - 127.5) ** 2 + (y - 127.5) ** 2) / 127**2) ** 2)
        for y in range(256)
        for x in range(256)
    ]
)
paste(Image.new("L", (256, 256), 255), shadow, 512, 256, 256, 256)

# Rinceau : une tige fine qui ondule depuis le centre, vrilles et petites feuilles, symétrique
grey, alpha = layer(512, 256, 255), layer(512, 256)
path = [
    (u * 500 * K, (128 + 15 * math.sin(u * 3.2 * math.pi) * (1 - u * 0.55)) * K) for u in [i / 700 for i in range(701)]
]
stroke(alpha, path, 6 * K, 1.4 * K)
for n, at in enumerate((70, 185, 300, 415, 520, 610)):
    (x, y), (x1, y1) = path[at], path[at + 6]
    along = math.atan2(y1 - y, x1 - x)
    way = 1 if n % 2 == 0 else -1
    size = 1 - 0.09 * n
    if n < 5:
        stroke(alpha, spiral(x, y, 17 * size * K, along + way * 0.75, 1.55, way), 3.6 * size * K, 1.6 * K)
    for k, (turn, length) in enumerate(((-way * 0.55, 46), (-way * 1.15, 32), (way * 0.35, 30))):
        px, py = path[at + 22 * k]
        leaf(grey, alpha, px, py, length * size * K, along + turn, 0.36)
leaf(grey, alpha, *path[690], 26 * K, 0.05, 0.3)
leaf(grey, alpha, 5 * K, 126 * K, 34 * K, -math.pi / 2 + 0.75, 0.34)  # petit bouquet au centre
leaf(grey, alpha, 1 * K, 123 * K, 36 * K, -math.pi / 2, 0.32)
full_grey, full_alpha = layer(1024, 256, 255), layer(1024, 256)
for image, full in ((grey, full_grey), (alpha, full_alpha)):
    full.paste(image, (512 * K, 0))
    full.paste(image.transpose(Image.FLIP_LEFT_RIGHT), (0, 0))
paste(full_grey, full_alpha, 0, 512, 1024, 256)

# Filet : deux lignes fines et un losange, qui s'effilent aux bouts
grey, alpha = layer(1024, 64, 255), layer(1024, 64)
pen = ImageDraw.Draw(alpha)
middle = 32 * K
for x in range(1024 * K):
    u = abs(x / K - 512) / 512
    if u > 0.052:
        h = 2.6 * K * (1 - u) ** 0.5
        pen.line((x, middle - h, x, middle + h), fill=round(255 * min(1, (1 - u) * 3)))
    if 0.1 < u < 0.62:
        for side in (-1, 1):
            pen.line((x, middle + side * 9 * K - K * 0.7, x, middle + side * 9 * K + K * 0.7), fill=round(200 * min(1, (0.62 - u) * 4)))
for r, value in ((22, 255), (15, 0), (10, 255)):
    pen.polygon([((512 + a * r) * K, middle + b * r * K) for a, b in ((0, -1), (1, 0), (0, 1), (-1, 0))], fill=value)
ImageDraw.Draw(grey).polygon([((512 + a * 10) * K, middle + b * 10 * K) for a, b in ((-1, 0), (0, 1), (1, 0))], fill=170)
paste(grey, alpha, 0, 768, 1024, 64)

# Ligne de terrain : la médiane et son rond central
alpha = layer(1024, 64)
pen = ImageDraw.Draw(alpha)
for x in range(1024 * K):
    u = abs(x / K - 512) / 512
    if u > 0.047:
        pen.line((x, middle - 2 * K, x, middle + 2 * K), fill=round(255 * min(1, (1 - u) * 2.2)))
for radius, value in ((25, 255), (21, 0), (5, 255)):
    pen.ellipse(
        ((512 - radius) * K, middle - radius * K, (512 + radius) * K, middle + radius * K),
        fill=value,
    )
paste(layer(1024, 64, 255), alpha, 0, 832, 1024, 64)

sheet.save(OUT, optimize=True)
print(OUT.name, OUT.stat().st_size // 1024, "Ko")
