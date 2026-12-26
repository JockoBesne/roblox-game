"""Paire d'yeux pâles qui s'ouvrent dans une bouffée noire, clignent, puis se referment. Planche 1024 (4x4, OneShot).
La bouffée noire est dans l'image : les yeux restent lisibles aussi sur un décor clair.
Usage : python image_yeux.py sortie.png"""
import math
import sys
from PIL import Image, ImageDraw, ImageFilter

E, N = 4, 256
T = N * E
OUVRE = (.0, .12, .45, .85, 1, 1, 1, .95, .15, .9, 1, 1, 1, .7, .25, 0)  # ouverture de chaque image

def masque(ouvert, k):  # k : 1 = oeil entier, plus petit = coeur
    m = Image.new("L", (T, T))
    d = ImageDraw.Draw(m)
    for s in (-1, 1):  # amande inclinée, coin intérieur plus bas : regard en colère
        cx, cy, l, a = T / 2 + s * .185 * T, T * .5, .125 * T * k, math.radians(-24 * s)
        haut, bas = .036 * T * k * ouvert, .062 * T * k * ouvert
        pts = []
        for i in range(61):
            t = i / 30 - 1 if i <= 30 else 1 - (i - 30) / 15
            pts.append((t * l, (-haut if i <= 30 else bas) * max(0, 1 - abs(t) ** 1.7)))
        d.polygon([(cx + x * math.cos(a) - y * math.sin(a), cy + x * math.sin(a) + y * math.cos(a)) for x, y in pts], fill=255)
    return m

f = Image.new("RGBA", (4 * N, 4 * N), (4, 4, 7, 0))
for q, o in enumerate(OUVRE):
    noir = Image.new("L", (T, T))
    d = ImageDraw.Draw(noir)
    d.ellipse((T * .20, T * .34, T * .80, T * .68), fill=235)
    noir = noir.filter(ImageFilter.GaussianBlur(T * .075)).point(lambda v: round(v * min(1, .25 + 1.2 * o)))
    c = Image.merge("RGBA", [Image.new("L", (T, T), v) for v in (4, 4, 7)] + [noir])
    if o > .05:
        oeil, coeur = masque(o, 1), masque(o, .62)
        for m, rgb in ((oeil.filter(ImageFilter.GaussianBlur(T * .035)).point(lambda v: min(255, round(v * 1.1))), (170, 178, 200)),
                       (oeil.filter(ImageFilter.GaussianBlur(3)), (214, 216, 222)), (coeur.filter(ImageFilter.GaussianBlur(10)), (255, 253, 244))):
            c.alpha_composite(Image.merge("RGBA", [Image.new("L", (T, T), v) for v in rgb] + [m]))
    c = c.resize((N, N), Image.LANCZOS)
    a = c.getchannel("A")
    assert max(a.crop(b).getextrema()[1] for b in ((0, 0, N, 2), (0, N - 2, N, N), (0, 0, 2, N), (N - 2, 0, N, N))) < 6, "touche le bord"
    f.paste(c, (q % 4 * N, q // 4 * N))
f.save(sys.argv[1])
print(sys.argv[1], f.size)
