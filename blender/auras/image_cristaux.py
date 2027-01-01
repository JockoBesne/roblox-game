"""Quatre bouquets de cristaux de glace qui sortent du sol. Planche 1024 x 1024 en 2 x 2 (Grid2x2, StartRandom, Framerate 0).
La base est au CENTRE de la case : quand la particule grandit, le cristal pousse depuis le sol (Orientation FacingCameraWorldUp).
Usage : python image_cristaux.py sortie.png"""
import math
import sys
from PIL import Image, ImageChops, ImageDraw, ImageFilter

E, N = 3, 512
# (décalage, angle, hauteur, largeur, recul) ; hauteur en fraction de la demi-case, recul 1 = derrière, plus sombre
BOUQUETS = (
    ((-.16, -20, .62, .17, 1), (.17, 24, .55, .16, 1), (.03, 4, .93, .21, 0), (-.13, -34, .36, .12, 0), (.2, 42, .3, .11, 0)),
    ((.1, 12, .7, .17, 1), (-.08, -9, .86, .2, 0), (.17, 32, .44, .14, 0), (-.22, -38, .33, .12, 0)),
    ((-.18, -14, .5, .15, 1), (.14, 16, .78, .18, 1), (-.02, -4, .64, .2, 0), (.2, 36, .36, .13, 0), (-.2, -44, .28, .1, 0)),
    ((.05, 8, .9, .16, 1), (-.12, -22, .66, .18, 0), (.13, 20, .52, .17, 0), (.24, 46, .27, .1, 0)),
)

def cristal(im, dx, angle, h, l, recul):
    a, H = math.radians(angle), N * E / 2
    def p(u, v):  # u en travers, v vers la pointe
        x, y = u * l * H * (.72 + .28 * min(1, v / .5)), v * h * H
        return (H + dx * H * .8 + x * math.cos(a) + y * math.sin(a), H + x * math.sin(a) - y * math.cos(a))
    pointe = (.08, 1)
    c = Image.new("RGBA", im.size)
    d = ImageDraw.Draw(c)
    d.polygon([p(-.5, 0), p(-.16, 0), p(-.16, .76), p(*pointe), p(-.5, .64)], fill=(140, 190, 238, 225) if recul else (214, 244, 255, 235))  # facette éclairée
    d.polygon([p(-.16, 0), p(.24, 0), p(.24, .72), p(*pointe), p(-.16, .76)], fill=(92, 148, 216, 215) if recul else (140, 206, 250, 215))  # face
    d.polygon([p(.24, 0), p(.5, 0), p(.5, .6), p(*pointe), p(.24, .72)], fill=(56, 104, 188, 225) if recul else (74, 142, 222, 225))  # ombre
    w = round(2.2 * E)
    for q in ([p(-.16, 0), p(-.16, .76), p(*pointe)], [p(-.5, .1), p(-.5, .64), p(*pointe)], [p(.24, .25), p(.24, .72), p(*pointe)]):
        d.line(q, fill=(255, 255, 255, 150 if recul else 235), width=w, joint="curve")
    d.polygon([p(-.04, .2), p(.05, .24), p(.09, .58), p(0, .5)], fill=(255, 255, 255, 110))  # reflet
    im.alpha_composite(c)

feuille = Image.new("RGBA", (2 * N, 2 * N))
fondu = Image.new("L", (1, N))  # la base se perd dans la brume
fondu.putdata([255 if y < N * .42 else max(0, round(255 * (N * .5 - y) / (N * .08))) for y in range(N)])
fondu = fondu.resize((N, N))
for n, bouquet in enumerate(BOUQUETS):
    im = Image.new("RGBA", (N * E, N * E))
    for c in sorted(bouquet, key=lambda c: -c[4]):
        cristal(im, *c)
    im = im.resize((N, N), Image.LANCZOS)
    al = im.getchannel("A")
    halo = Image.new("RGBA", (N, N), (120, 200, 255, 0))
    halo.putalpha(al.filter(ImageFilter.GaussianBlur(9)).point(lambda v: round(v * .4)))
    halo.alpha_composite(im)
    halo.putalpha(ImageChops.multiply(halo.getchannel("A"), fondu))
    al = halo.getchannel("A")
    assert max(al.crop(b).getextrema()[1] for b in ((0, 0, N, 5), (0, 0, 5, N), (N - 5, 0, N, N))) < 4, f"bouquet {n + 1} trop près du bord"
    feuille.paste(halo, (n % 2 * N, n // 2 * N))
feuille.save(sys.argv[1])
print(sys.argv[1], feuille.size)
