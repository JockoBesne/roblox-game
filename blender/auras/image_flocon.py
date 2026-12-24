"""Quatre cristaux de neige façon verre (aiguilles fines, plaques translucides), vus un peu de biais pour ne pas faire icône.
Planche 1024 x 1024 en 2 x 2 : FlipbookLayout Grid2x2, StartRandom, Framerate 0 (chaque particule garde un cristal au hasard).
Usage : python image_flocon.py sortie.png"""
import math
import sys
from PIL import Image, ImageChops, ImageDraw, ImageFilter

E, N, R = 3, 512, 205  # suréchantillonnage, case, rayon d'un cristal
C60 = [i * math.pi / 3 for i in range(6)]
GLACE = [(0, (70, 150, 245)), (.35, (125, 205, 255)), (.75, (205, 243, 255)), (1, (255, 255, 255))]

class Cristal:
    def __init__(self, sens, biais, tour):
        self.z = Image.new("L", (N * E, N * E))
        self.sens, self.biais, self.tour = math.radians(sens), biais, math.radians(tour)

    def p(self, r, t):  # polaire -> écran : tourne le cristal, l'écrase (vu de biais), puis penche l'ensemble
        x, y = r * math.cos(t + self.tour), r * math.sin(t + self.tour) * self.biais
        c, s = math.cos(self.sens), math.sin(self.sens)
        return ((N / 2 + (x * c - y * s) * R) * E, (N / 2 + (x * s + y * c) * R) * E)

    def forme(self, pts, a):
        m = Image.new("L", self.z.size)
        ImageDraw.Draw(m).polygon([self.p(*q) for q in pts], fill=a)
        self.z = ImageChops.lighter(self.z, m)

    def aiguille(self, r, t, dt, lon, w, a=255):  # part du point (r, t), direction t + dt, large au tiers, pointue au bout
        x, y, d = r * math.cos(t), r * math.sin(t), t + dt
        def q(l, n):
            u, v = x + math.cos(d) * l - math.sin(d) * n, y + math.sin(d) * l + math.cos(d) * n
            return math.hypot(u, v), math.atan2(v, u)
        self.forme([q(0, -w * .35), q(lon * .3, -w / 2), q(lon, 0), q(lon * .3, w / 2), q(0, w * .35)], a)

    def plaque(self, r, a, bord):  # hexagone translucide au bord clair
        self.forme([(r, t) for t in C60], bord)
        m = Image.new("L", self.z.size)
        ImageDraw.Draw(m).polygon([self.p(r * .86, t) for t in C60], fill=255)
        self.z = Image.composite(Image.new("L", self.z.size, a), self.z, m)

def etoile(c):  # longues branches ramifiées
    for t in C60:
        c.aiguille(0, t, 0, 1, .075)
        for r, l in ((.3, .3), (.5, .34), (.7, .2)):
            for s in (-1, 1):
                c.aiguille(r, t, s * math.pi / 3, l, .05, 225)

def vitrail(c):  # plaque à nervures, pointes en fer de lance
    c.plaque(.56, 70, 215)
    for t in C60:
        c.aiguille(0, t, 0, .98, .06)
        c.forme([(.6, t), (.78, t - .11), (.98, t), (.78, t + .11)], 170)
        c.aiguille(.3, t, math.pi / 3, .24, .035, 190)
        c.aiguille(.3, t, -math.pi / 3, .24, .035, 190)

def aiguilles(c):  # douze aiguilles, une longue sur deux
    for t in C60:
        c.aiguille(0, t, 0, 1, .1)
        c.aiguille(0, t + math.pi / 6, 0, .55, .07, 200)
        for s in (-1, 1):
            c.aiguille(.58, t, s * math.pi / 4, .22, .05, 220)
    c.plaque(.2, 110, 255)

def fougere(c):  # larges feuilles de verre avec une nervure
    for t in C60:
        c.forme([(.12, t), (.55, t - .27), (.95, t), (.55, t + .27)], 85)
        c.aiguille(0, t, 0, 1, .06)
        for r, l in ((.26, .2), (.42, .24), (.58, .2)):
            for s in (-1, 1):
                c.aiguille(r, t, s * math.pi / 3.6, l, .04, 215)

feuille = Image.new("L", (2 * N, 2 * N))
for n, (dessin, sens, biais, tour) in enumerate(((etoile, 25, .8, 8), (vitrail, -35, .72, 20), (aiguilles, 70, .62, 5), (fougere, -10, .88, 14))):
    c = Cristal(sens, biais, tour)
    dessin(c)
    z = c.z.resize((N, N), Image.LANCZOS)
    halo = z.filter(ImageFilter.GaussianBlur(9)).point(lambda v: round(v * .55))  # petite lueur froide
    z = ImageChops.lighter(z, halo)
    assert max(z.crop(b).getextrema()[1] for b in ((0, 0, N, 6), (0, N - 6, N, N), (0, 0, 6, N), (N - 6, 0, N, N))) < 4, f"cristal {n + 1} trop près du bord"
    feuille.paste(z, (n % 2 * N, n // 2 * N))

def teinte(v, k):
    v /= 255
    for (p, q), (r, s) in zip(GLACE, GLACE[1:]):
        if v <= r:
            return round(q[k] + (s[k] - q[k]) * (v - p) / (r - p))

Image.merge("RGBA", [feuille.point([teinte(v, k) for v in range(256)]) for k in range(3)] + [feuille]).save(sys.argv[1])
print(sys.argv[1], feuille.size)
