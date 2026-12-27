"""Planche de flammes 4x4 dessinée sur fond noir -> PNG transparent 1024 (4x4) pour Roblox.
Usage : python image_flammes.py source sortie.png [plein]   (plein : objet opaque, feuille ou pétale)"""
import sys
from PIL import Image

src, out = sys.argv[1:3]
PLEIN = sys.argv[3:] == ["plein"]
a = Image.open(src).convert("L")
W, H = a.size
C, M = 256, 3  # case, marge vide autour de chaque case (pas de débordement entre étapes)

def alpha(v):  # halo sombre retiré, bord net, intérieur gris un peu transparent
    if PLEIN:
        return round(255 * max(0, min(1, (v - 15) / 40)))
    t = max(0, min(1, (v - 45) / 45))
    return round(255 * t * t * (3 - 2 * t) * (0.62 + 0.38 * v / 255))

sheet = Image.new("RGBA", (4 * C, 4 * C), (255, 255, 255, 0))
for k in range(16):
    x, y = k % 4, k // 4
    c = a.crop((round(x * W / 4), round(y * H / 4), round((x + 1) * W / 4), round((y + 1) * H / 4)))
    c = c.resize((C, C), Image.LANCZOS)
    g = c.point(lambda v: min(255, round(110 + 145 * v / 255)))  # intérieur plus foncé que le contour
    al = Image.new("L", (C, C))
    al.paste(c.point(alpha).crop((M, M, C - M, C - M)), (M, M))
    bord = sum(c.point(alpha).histogram()[1:]) - sum(al.histogram()[1:])
    print(k + 1, "zone", al.getbbox(), "pixels coupés", bord)
    sheet.paste(Image.merge("RGBA", (g, g, g, al)), (x * C, y * C))
sheet.save(out)
