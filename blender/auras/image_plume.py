"""Quatre plumes de corbeau qui tombent. Planche 1024 en 2 x 2 (Grid2x2, StartRandom, sans défilement).
Usage : python image_plume.py sortie.png"""
import math
import random
import sys
from PIL import Image, ImageChops, ImageDraw, ImageFilter

E, N = 3, 512
R = random.Random(12)
mix = lambda a, b, t: tuple(round(p + (q - p) * t) for p, q in zip(a, b))
NOIR, REFLET, IVOIRE = (16, 16, 23), (74, 78, 98), (232, 222, 200)

def plume(courbe, large, fentes, cambre):
    T = N * E
    im = Image.new("RGBA", (T, T), (*NOIR, 0))
    d = ImageDraw.Draw(im)
    def axe(t):  # tige : du calamus (bas) à la pointe (haut), cintrée
        return T / 2 + (courbe * math.sin(math.pi * t) - courbe * .5 + cambre * (t - .5)) * T, T * (.92 - .70 * t)
    trous = {s: sorted(R.uniform(.25, .92) for _ in range(fentes)) for s in (-1, 1)}
    for s in (-1, 1):
        n = 420
        for k in range(n):
            t = .17 + .83 * k / n
            (x, y), (x1, y1) = axe(t), axe(min(1, t + .01))
            a = math.atan2(y1 - y, x1 - x)
            env = min(1, (t - .15) / .16) ** .7 * (1 - max(0, (t - .55) / .45) ** 2.1) ** .55  # largeur de la lame
            l = large * (1 if s > 0 else .62) * env * T * R.uniform(.94, 1.0)
            if any(0 < t - q < .022 for q in trous[s]):
                l *= .35 + 16 * min(abs(t - q) for q in trous[s])  # barbes écartées par le vent
            b = a + s * math.radians(38 - 14 * t)
            pts = [(x + math.cos(b + s * -.32 * q) * l * q, y + math.sin(b + s * -.32 * q) * l * q) for q in (0, .35, .7, 1)]
            c = mix(NOIR, REFLET, max(0, math.sin(k * .05 + s) * .28 + .34 * (s < 0) + R.uniform(0, .18)))
            for i in range(3):
                d.line(pts[i:i + 2], fill=(*mix(c, NOIR, i * .18), 255), width=8)
    for i in range(60):  # tige claire
        t = i / 60
        d.line([axe(t), axe(t + 1 / 60)], fill=(*mix((176, 168, 156), (60, 60, 70), t), 255), width=round(13 * (1 - t) + 4))
    im = im.resize((N, N), Image.LANCZOS)
    a = im.getchannel("A")
    bord = a.filter(ImageFilter.MaxFilter(5)).filter(ImageFilter.GaussianBlur(1.6)).point(lambda v: round(v * .75))
    o = Image.merge("RGBA", [Image.new("L", (N, N), v) for v in IVOIRE] + [bord])  # liseré de lune
    o.alpha_composite(im)
    return o

f = Image.new("RGBA", (2 * N, 2 * N), (*IVOIRE, 0))
for k, q in enumerate(((.06, .34, 3, .05), (-.05, .38, 4, -.04), (.09, .30, 2, -.03), (-.08, .35, 5, .06))):
    c = plume(*q)
    a = c.getchannel("A")
    assert max(a.crop(b).getextrema()[1] for b in ((0, 0, N, 4), (0, N - 4, N, N), (0, 0, 4, N), (N - 4, 0, N, N))) < 6, "touche le bord"
    f.paste(c, (k % 2 * N, k // 2 * N))
f.save(sys.argv[1])
print(sys.argv[1], f.size)
