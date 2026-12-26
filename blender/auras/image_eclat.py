"""Petites images blanches sur transparent, à teinter : scintillement à quatre branches, rayon de lumière (base au centre), gemme taillée.
Usage : python image_eclat.py eclat|rayon|gemme sortie.png"""
import math
import sys
from PIL import Image

N = {"eclat": 128, "rayon": 256, "gemme": 128}[sys.argv[1]]
c = (N - 1) / 2

def eclat(x, y):
    x, y = abs(x), abs(y)
    r = math.hypot(x, y)
    branches = max(0, 1 - y) ** 2 * max(0, 1 - x * 22 / (1.02 - y * .95)) + max(0, 1 - x * 1.25) ** 2 * max(0, 1 - y * 22 / (1.05 - min(1, x)))
    return 1, branches + max(0, 1 - r * 7) + .28 * max(0, 1 - r * 1.6) ** 3

def rayon(x, y):  # part du centre vers le haut : planté au sol, il s'élève quand la particule grandit
    h = -y
    if h < 0:
        return 1, 0
    fondu = min(1, h / .06) * (1 - h) ** 1.4
    return 1, fondu * (.75 * math.exp(-(x / .035) ** 2) + .35 * math.exp(-(x / .11) ** 2))

def gemme(x, y):  # losange à quatre facettes
    k = abs(x) / .5 + abs(y) / .88
    bord = max(0, min(1, (1 - k) * 22))
    ton = (1 if y < 0 else .74) * (1 if x < 0 else .8) if k < .86 else 1
    if k < .4:
        ton = min(1, ton + .18)
    return ton, max(bord, .4 * max(0, 1 - math.hypot(x, y)) ** 2)

f = {"eclat": eclat, "rayon": rayon, "gemme": gemme}[sys.argv[1]]
im = Image.new("RGBA", (N, N))
im.putdata([(round(255 * t),) * 3 + (min(255, round(255 * a)),) for y in range(N) for t, a in (f((x - c) / c, (y - c) / c) for x in range(N))])
im.save(sys.argv[2])
