"""Sépare les éclats d'une planche 2x2 (anneau en case 1) et les range, décentrés, dans une planche 4x4.
Usage : python blender/auras/eclats.py source.png planche.png planche_nette.png
planche_nette = les 4 plus grands éclats en 2x2 (cases de 512), pour les grands éclairs."""
import math, random, sys
from collections import deque
from PIL import Image, ImageChops, ImageDraw, ImageFilter

src = Image.open(sys.argv[1]).getchannel("A")
W, H = src.size
hasard = random.Random(7)

# 1. Couper l'anneau : 4 coupures, au plus fin de chaque secteur (inégaux exprès).
corps = src.point(lambda p: 255 * (p > 110))
box = corps.crop((0, 0, W // 2, H // 2)).getbbox()
cx, cy = (box[0] + box[2]) / 2, (box[1] + box[3]) / 2
R = max(box[2] - box[0], box[3] - box[1])
px = corps.load()
def epaisseur(deg):
    c, s = math.cos(math.radians(deg)), math.sin(math.radians(deg))
    return sum(px[int(cx + r * c), int(cy + r * s)] > 0 for r in range(20, int(R * .62)))
coupes = [min(range(a, b), key=epaisseur) for a, b in ((10, 60), (95, 140), (175, 225), (290, 330))]
trait = Image.new("L", src.size, 255)
d = ImageDraw.Draw(trait)
for a in coupes:
    c, s = math.cos(math.radians(a)), math.sin(math.radians(a))
    d.line((cx + 20 * c, cy + 20 * s, cx + R * .62 * c, cy + R * .62 * s), fill=0, width=16)
coupe = ImageChops.multiply(src, trait.filter(ImageFilter.GaussianBlur(1.5)))

# 2. Trouver chaque éclat (remplissage de proche en proche).
m = coupe.point(lambda p: 255 * (p > 110)); px = m.load()
eclats = []
for y in range(H):
    for x in range(W):
        if px[x, y] != 255: continue
        px[x, y] = 0; file = deque([(x, y)]); pts = []
        while file:
            i, j = file.popleft(); pts.append((i, j))
            for u in (i - 1, i, i + 1):
                for v in (j - 1, j, j + 1):
                    if 0 <= u < W and 0 <= v < H and px[u, v] == 255:
                        px[u, v] = 0; file.append((u, v))
        if len(pts) > 60: eclats.append(pts)
print("coupes", coupes, "éclats", len(eclats), sorted(map(len, eclats)))
assert 12 <= len(eclats) <= 16, "nombre d'éclats inattendu"

# 3. Ranger : un éclat par case, un peu décentré, avec son halo ; les cases en trop reprennent un éclat en miroir.
def ranger(liste, grille, nom):
    C = 1024 // grille
    u = C / 256
    sortie = Image.new("L", (1024, 1024))
    for k in range(grille * grille):
        garde = Image.new("L", src.size); g = garde.load()
        for i, j in liste[k % len(liste)]: g[i, j] = 255
        garde = garde.filter(ImageFilter.MaxFilter(13)).filter(ImageFilter.GaussianBlur(4))
        e = ImageChops.multiply(coupe, garde); e = e.crop(e.getbbox())
        if k >= len(liste): e = e.transpose(Image.FLIP_LEFT_RIGHT)
        t = min(216, max(120, max(e.size) * .85)) * u / max(e.size)
        e = e.resize((round(e.width * t), round(e.height * t)), Image.BICUBIC)
        e = e.point(lambda p: p if p < 100 else min(255, 100 + (p - 100) * 3))  # bord net, halo gardé
        libre = lambda n: int(max(8 * u, min(C - 8 * u - n, (C - n) / 2 + hasard.choice((-1, 1)) * hasard.randint(12, 32) * u)))
        x, y = k % grille * C, k // grille * C
        sortie.paste(e, (x + libre(e.width), y + libre(e.height)))
        q = sortie.crop((x, y, x + C, y + C)).getbbox()
        assert q and min(q[0], q[1], C - q[2], C - q[3]) >= 6, f"case {k + 1} touche le bord"
    Image.merge("RGBA", [Image.new("L", sortie.size, 255)] * 3 + [sortie]).save(nom)

# Jamais un morceau de l'anneau (case 1) en grand : ses bouts coupés sont carrés.
entiers = [e for e in eclats if not (e[0][0] < W // 2 and e[0][1] < H // 2)]
grands = sorted(entiers, key=len)[-4:]
hasard.shuffle(eclats)
ranger(eclats, 4, sys.argv[2])
ranger(grands, 2, sys.argv[3])
