"""Planche des particules des hauts niveaux de la barre d'XP (Controllers/XPBar) : 8 dessins gris de 256 px, à teinter.

python art/barre-xp/particules.py        (il faut Pillow)
Ordre, ligne par ligne : plume, diamant, crâne, flamme / note, pièce, planète, comète. Garder le même dans XPBar.luau.
"""

import math
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageFilter

CELL, K = 256, 3  # taille finale, dessin 3 fois plus grand puis réduit
N = CELL * K
INK = (27, 16, 48)  # Cartoon.INK
OUTLINE = 13 * K  # épais : la particule est vue à 30 px environ


def pts(points):
    return [(x * K, y * K) for x, y in points]


def curve(p0, p1, p2, p3, n=40):
    out = []
    for i in range(n + 1):
        t = i / n
        a, b, c, d = (1 - t) ** 3, 3 * t * (1 - t) ** 2, 3 * t * t * (1 - t), t**3
        out.append(tuple(a * p0[k] + b * p1[k] + c * p2[k] + d * p3[k] for k in (0, 1)))
    return out


def mask(paint):
    m = Image.new("L", (N, N), 0)
    paint(ImageDraw.Draw(m))
    return m


def poly(points):
    return mask(lambda d: d.polygon(pts(points), fill=255))


def disc(x, y, rx, ry=None):
    ry = ry or rx
    return mask(lambda d: d.ellipse(pts([(x - rx, y - ry), (x + rx, y + ry)]), fill=255))


def both(*masks):
    out = masks[0]
    for m in masks[1:]:
        out = ImageChops.lighter(out, m)
    return out


def grow(m, px):
    """Élargit une forme (bords arrondis)."""
    return m.filter(ImageFilter.GaussianBlur(px * 0.75)).point(lambda v: min(255, max(0, (v - 22) * 14)))


class Drawing:
    """Contour foncé autour de toute la forme, puis des aplats gris par-dessus."""

    def __init__(self, shape, light=255, dark=188):
        self.image = Image.new("RGBA", (N, N), (*INK, 0))
        self.image.paste(Image.new("RGBA", (N, N), (*INK, 255)), mask=grow(shape, OUTLINE))
        shade = Image.linear_gradient("L").resize((N, N)).point(lambda v: round(light + (dark - light) * v / 255))
        self.image.paste(Image.merge("RGBA", (shade, shade, shade, Image.new("L", (N, N), 255))), mask=shape)
        self.shape = shape

    def tone(self, m, grey, inside=True):
        m = ImageChops.multiply(m, self.shape) if inside else m
        color = INK if grey is None else (grey, grey, grey)
        self.image.paste(Image.new("RGBA", (N, N), (*color, 255)), mask=m)
        return self

    def done(self):
        return self.image.resize((CELL, CELL), Image.LANCZOS)


def line(points, width):
    def paint(d):
        d.line(pts(points), fill=255, width=round(width * K), joint="curve")
        for x, y in (points[0], points[-1]):
            r = width / 2
            d.ellipse(pts([(x - r, y - r), (x + r, y + r)]), fill=255)

    return mask(paint)


def plume():
    left = curve((78, 206), (28, 130), (96, 40), (204, 34))
    right = curve((204, 34), (222, 118), (170, 196), (78, 206))
    vane = poly(left + right)
    for x, y, a in ((58, 112, 28), (196, 128, 208), (158, 180, 222)):  # entailles
        dx, dy = math.cos(math.radians(a)) * 44, math.sin(math.radians(a)) * 44
        nx, ny = -dy * 0.22, dx * 0.22
        ox, oy = x - dx * 0.35, y - dy * 0.35
        cut = poly([(ox + nx * 1.6, oy + ny * 1.6), (x + dx, y + dy), (ox - nx * 1.6, oy - ny * 1.6)])
        vane = ImageChops.subtract(vane, cut)
    quill = curve((44, 232), (88, 170), (130, 110), (196, 44))
    d = Drawing(both(vane, line(quill[:16], 13)))
    d.tone(poly(quill + right[:1] + right), 176)
    return d.tone(line(quill, 9), None).done()


def diamant():
    top, girdle, tip = 62, 112, 222
    shape = poly([(76, top), (180, top), (232, girdle), (128, tip), (24, girdle)])
    d = Drawing(shape, 236, 236)
    d.tone(poly([(24, girdle), (76, top), (92, girdle)]), 206)
    d.tone(poly([(76, top), (128, top), (92, girdle)]), 255)
    d.tone(poly([(180, top), (232, girdle), (164, girdle)]), 178)
    d.tone(poly([(24, girdle), (92, girdle), (128, tip)]), 255)
    d.tone(poly([(92, girdle), (164, girdle), (128, tip)]), 208)
    d.tone(poly([(164, girdle), (232, girdle), (128, tip)]), 150)
    for a, b in (((24, girdle), (232, girdle)), ((92, girdle), (128, tip)), ((164, girdle), (128, tip))):
        d.tone(line([a, b], 5), None)
    return d.done()


def crane():
    jaw = mask(lambda d: d.rounded_rectangle(pts([(82, 150), (174, 220)]), 18 * K, fill=255))
    d = Drawing(both(disc(128, 112, 88, 80), jaw))
    d.tone(ImageChops.subtract(disc(128, 112, 88, 80), disc(112, 100, 92, 84)), 170)
    d.tone(both(disc(92, 122, 25, 28), disc(164, 122, 25, 28)), None)
    d.tone(both(disc(98, 114, 8), disc(170, 114, 8)), 255)
    d.tone(poly([(128, 146), (142, 170), (114, 170)]), None)
    for x in (108, 128, 148):
        d.tone(line([(x, 188), (x, 216)], 7), None)
    return d.done()


def flamme():
    def shape(s, cx, base):
        a = curve((0, -196), (10, -130), (86, -120), (74, -48)) + curve((74, -48), (66, 14), (-66, 14), (-74, -48))
        b = curve((-74, -48), (-78, -92), (-48, -104), (-46, -134)) + curve((-46, -134), (-22, -116), (-8, -146), (0, -196))
        return poly([(cx + x * s, base + y * s) for x, y in a + b])

    d = Drawing(shape(1.08, 130, 222), 200, 170)
    d.tone(shape(0.7, 130, 214), 226)
    return d.tone(shape(0.38, 130, 206), 255).done()


def note():
    heads = both(disc(70, 196, 36, 28), disc(178, 172, 36, 28))
    stems = both(line([(97, 190), (97, 70)], 18), line([(205, 166), (205, 46)], 18))
    beam = poly([(88, 62), (214, 34), (214, 78), (88, 106)])
    d = Drawing(both(heads, stems, beam))
    d.tone(both(disc(58, 186, 13, 9), disc(166, 162, 13, 9)), 255)
    return d.tone(line([(98, 100), (205, 76)], 8), 160).done()


def piece():
    d = Drawing(disc(128, 128, 100), 255, 200)
    d.tone(disc(128, 128, 78), None).tone(disc(128, 128, 71), 206)
    letter = both(line([(92, 172), (128, 82)], 24), line([(128, 82), (164, 172)], 24), line([(106, 146), (150, 146)], 20))
    d.tone(grow(letter, 8 * K), None).tone(letter, 255)  # A comme Aura
    return d.tone(both(line(curve((44, 104), (54, 74), (74, 54), (100, 44)), 9)), 255).done()


def planete():
    def ring(rx, ry):
        return disc(128, 128, rx, ry).rotate(20, Image.BICUBIC)

    band = ImageChops.subtract(ring(114, 37), ring(86, 19))
    back = mask(lambda d: d.rectangle((0, 0, N, N // 2), fill=255)).rotate(20, Image.BICUBIC)
    globe = disc(128, 128, 70)
    front = ImageChops.subtract(band, back)
    d = Drawing(both(globe, band), 255, 214)
    d.tone(grow(globe, 7 * K), None)
    d.tone(globe, 236)
    d.tone(ImageChops.multiply(globe, ImageChops.subtract(disc(128, 128, 90), disc(106, 104, 82))), 160)
    d.tone(ImageChops.multiply(globe, line([(50, 112), (150, 78)], 13).rotate(0)), 196)
    d.tone(disc(98, 92, 13, 10), 255)
    d.tone(ImageChops.multiply(grow(front, 7 * K), grow(globe, 7 * K)), None)
    return d.tone(front, 255).done()


def comete():
    """Étoile filante qui monte : l'étoile en haut, trois traînées dessous."""
    star = []
    for i in range(10):
        a, r = math.pi * i / 5 - math.pi / 2, 74 if i % 2 == 0 else 37
        star.append((128 + math.cos(a) * r, 88 + math.sin(a) * r))
    head = grow(poly(star), 5 * K)

    def trail(x, top, end, width):
        return poly([(x - width, top), (x + width, top), (x + width * 0.9, top + (end - top) * 0.6), (x, end), (x - width * 0.9, top + (end - top) * 0.6)])

    middle, sides = trail(128, 100, 246, 24), both(trail(86, 110, 206, 15), trail(170, 110, 206, 15))
    d = Drawing(both(head, middle, sides), 236, 214)
    d.tone(trail(128, 100, 214, 11), 255)
    d.tone(grow(head, 8 * K), None).tone(head, 255)
    shadow = ImageChops.subtract(head, ImageChops.offset(head, -7 * K, -8 * K))
    return d.tone(shadow, 196).done()


SPRITES = [plume, diamant, crane, flamme, note, piece, planete, comete]

if __name__ == "__main__":
    sheet = Image.new("RGBA", (4 * CELL, 2 * CELL), (*INK, 0))
    for i, draw in enumerate(SPRITES):
        cell = draw()
        edge = cell.getchannel("A").getbbox()
        assert edge[0] >= 2 and edge[1] >= 2 and edge[2] <= CELL - 2 and edge[3] <= CELL - 2, (draw.__name__, edge)
        sheet.paste(cell, (i % 4 * CELL, i // 4 * CELL))
    sheet.save(Path(__file__).with_name("Particules.png"), optimize=True)
