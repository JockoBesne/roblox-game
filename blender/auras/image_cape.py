"""Cape de la King's Aura, à poser sur des rubans (Beam) : la hauteur de l'image suit la longueur du ruban.
pan     : un pan de tissu rouge royal, bombé, à plis ondulés ; se répète en hauteur, donc il peut défiler (plis au vent).
galon   : bande d'or du bord de la cape.
hermine : fourrure blanche à mouchetures, le bas d'un pan.   col : la même, en longue bande verticale (épaules).
Usage : python image_cape.py pan|galon|hermine|col sortie.png"""
import math
import random
import sys
from PIL import Image, ImageDraw, ImageFilter

quoi, sortie = sys.argv[1:]
if quoi in ("pan", "galon"):
    N, t = 256, 2 * math.pi
    def melange(a, b, k):
        return tuple(x + (y - x) * k for x, y in zip(a, b))
    def point(x, y):
        u, v = x / (N - 1), y / N
        if quoi == "galon":
            k = math.sin(math.pi * u) * (.72 + .28 * math.sin(t * (v * 14 + u)))
            return tuple(round(q) for q in melange((96, 48, 6), (255, 206, 96), k)) + (round(255 * min(1, u / .12, (1 - u) / .12)),)
        w = u + .05 * math.sin(t * v) + .025 * math.sin(t * (2 * v + u))
        pli = .62 * math.sin(math.pi * max(0, min(1, w))) ** 1.3 + .38 * (.5 + .5 * math.sin(t * 2.2 * w + 1.2 * math.sin(t * (v + .3)) - 1.2)) ** 1.4
        c = melange((44, 0, 10), (146, 6, 26), pli / .6) if pli < .6 else melange((146, 6, 26), (222, 40, 58), (pli - .6) / .4)
        return tuple(round(q) for q in c) + (round(255 * min(1, u / .05, (1 - u) / .05)),)
    im = Image.new("RGBA", (N, N))
    im.putdata([point(x, y) for y in range(N) for x in range(N)])
    a, b = im.crop((0, 0, N, 1)).tobytes(), im.crop((0, N - 1, N, N)).tobytes()
    assert max(abs(p - q) for p, q in zip(a, b)) < 24, "le haut et le bas ne se raccordent pas"
else:
    L, H, R = (1024 if quoi == "col" else 256), 128, random.Random(3)
    a = Image.new("L", (L, H))
    d = ImageDraw.Draw(a)
    for _ in range(int(2.5 * L)):  # mèches
        x, y = R.uniform(-10, L + 10), R.uniform(22, H - 22)
        s = -1 if y < H / 2 else 1
        d.line((x, y, x + R.uniform(-7, 7), y + s * R.uniform(4, 15)), fill=255, width=3)
    d.rectangle((0, 24, L, H - 24), fill=255)
    t = Image.new("RGB", (L, H), (250, 243, 236))
    d = ImageDraw.Draw(t)
    for _ in range(int(1.5 * L)):
        x, y = R.uniform(0, L), R.uniform(0, H)
        d.line((x, y, x + R.uniform(-4, 4), y + R.uniform(5, 13)), fill=R.choice(((226, 210, 206), (255, 255, 255), (238, 226, 220))), width=2)
    n = L // 51
    for i in range(n):  # mouchetures
        x, y = (i + .5) * L / n, (44, 84)[i % 2]
        d.polygon([(x, y - 17), (x + 7, y + 3), (x + 4, y + 15), (x, y + 19), (x - 4, y + 15), (x - 7, y + 3)], fill=(26, 10, 14))
    t.putalpha(a.filter(ImageFilter.GaussianBlur(.8)))
    im = t.rotate(90, expand=True) if quoi == "col" else t
im.save(sortie)
print(sortie, im.size)
