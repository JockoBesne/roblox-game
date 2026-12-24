"""Bulles de l'aura « Appel des abysses » : fine paroi violette, reflet clair en haut à gauche, reflet rose en bas à droite.
Planche 2x2 : trois bulles seules et un chapelet.   Usage : python image_bulle.py sortie.png"""
import math
import sys

from PIL import Image, ImageChops, ImageDraw, ImageFilter

N, E = 256, 4
T = N * E
feuille = Image.new("RGBA", (2 * N, 2 * N), (150, 90, 255, 0))
uni = lambda rgb, m: Image.merge("RGBA", [Image.new("L", m.size, v) for v in rgb] + [m])

def bulle(im, x, y, r):
    """x, y, r en parts de la case."""
    def masque(f, flou=0):
        m = Image.new("L", (T, T))
        f(ImageDraw.Draw(m))
        return m.filter(ImageFilter.GaussianBlur(flou * r * T)) if flou else m
    b = lambda q, dx=0, dy=0: ((x + dx * r - q * r) * T, (y + dy * r - q * r) * T, (x + dx * r + q * r) * T, (y + dy * r + q * r) * T)
    rond = masque(lambda d: d.ellipse(b(1), fill=255))
    creux = masque(lambda d: d.ellipse(b(.80, .04, .04), fill=255), .10)
    paroi = ImageChops.multiply(rond, ImageChops.invert(creux))
    arc = lambda a0, a1, q, w: masque(lambda d: d.arc(b(q), a0, a1, fill=255, width=round(w * r * T)), .025)
    for rgb, m, f in (((70, 24, 140), rond, .28), ((158, 92, 255), paroi, .95), ((236, 220, 255), arc(192, 262, .84, .11), 1), ((255, 120, 236), arc(18, 74, .86, .07), .9),
                      ((255, 250, 255), masque(lambda d: d.ellipse(b(.11, -.40, -.42), fill=255), .02), 1)):
        im.alpha_composite(uni(rgb, m.point(lambda v: round(v * f))))

for k, liste in enumerate((((.5, .5, .36),), ((.44, .56, .30), (.74, .24, .13)), ((.52, .48, .33), (.20, .78, .08)), ((.36, .66, .20), (.60, .36, .14), (.74, .66, .09), (.40, .22, .06)))):
    case = Image.new("RGBA", (T, T), (150, 90, 255, 0))
    for q in liste:
        bulle(case, *q)
    case = case.resize((N, N), Image.LANCZOS)
    a = case.getchannel("A")
    assert max(a.crop(q).getextrema()[1] for q in ((0, 0, N, 2), (0, N - 2, N, N), (0, 0, 2, N), (N - 2, 0, N, N))) < 6, "touche le bord"
    feuille.paste(case, (k % 2 * N, k // 2 * N))
feuille.save(sys.argv[1])
print(sys.argv[1], feuille.size)
