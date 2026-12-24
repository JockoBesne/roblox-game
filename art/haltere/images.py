# Images de l'arène libre, style dessin animé : python art/haltere/images.py
# Peinture.png : 4 x 4 images, une éclaboussure de peinture qui monte et se déchire (particules, teintée par le code).
# Icones.png   : 2 x 2 : main, étoile, poids, éclat. En gris et blanc avec contour foncé, teintées par le code.
import os
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
HERE = os.path.dirname(os.path.abspath(__file__))
rng = np.random.default_rng(11)
INK = (27, 16, 48, 255)


def noise(w, h, cx, cy):  # bruit doux, cx x cy cases
    g = (rng.random((cy + 1, cx + 1)) * 255).astype("uint8")
    return np.asarray(Image.fromarray(g).resize((w, h), Image.BICUBIC), float) / 255


def smooth(a, b, x):
    x = np.clip((x - a) / (b - a), 0, 1)
    return x * x * (3 - 2 * x)


def paint(n=256):
    sheet = Image.new("RGBA", (n * 4, n * 4))
    big = 3 * n
    streaks = noise(n, big, 26, 7) * .6 + noise(n, big, 60, 12) * .4  # fils verticaux, coups de pinceau
    blobs = noise(n, big, 7, 14)
    y, x = np.mgrid[0:n, 0:n] / (n - 1)
    for f in range(16):
        u = f / 15
        s = int(u * n * 1.1)
        st, bl = streaks[s:s + n], blobs[s:s + n]
        wide = .20 + .20 * smooth(0, .35, u)
        top = .55 - .50 * smooth(0, .5, u)  # la gerbe monte
        side = 1 - np.abs(x - .5 + (bl - .5) * .16) / wide
        head = smooth(top - .02, top + .45, y + (st - .5) * .55)
        foot = 1 - smooth(.80, .97, y + (bl - .5) * .12)
        body = np.minimum(side * 1.4, head) * foot
        tear = .16 + .62 * smooth(.35, 1, u)  # puis se déchire
        a = smooth(tear, tear + .07, body * (.45 + .9 * st))
        edge = smooth(.02, .10, x) * smooth(.02, .10, 1 - x) * smooth(.02, .08, y) * smooth(.02, .06, 1 - y)
        a *= edge * (1 - smooth(.85, 1, u))
        tone = .62 + .38 * smooth(.35, .6, st)
        rgb = np.repeat((tone * 255)[..., None], 3, 2)
        im = Image.fromarray(np.dstack([rgb, a * 235]).astype("uint8"), "RGBA")
        sheet.paste(im, ((f % 4) * n, (f // 4) * n))
    sheet.save(f"{HERE}/Peinture.png")


def icon(draw, shade=None, n=1024, line=46, pad=0):  # forme blanche, ombre grise, contour foncé
    m = Image.new("L", (n, n)); draw(ImageDraw.Draw(m))
    m = m.filter(ImageFilter.GaussianBlur(9)).point(lambda v: 255 if v > 127 else 0)
    ring = m.filter(ImageFilter.GaussianBlur(line * .62)).point(lambda v: 255 if v > 12 else 0)
    out = Image.new("RGBA", (n, n), INK[:3] + (0,))
    out.paste(INK, (0, 0), ring)
    face = np.full((n, n, 4), 255, "uint8")
    if shade:
        s = Image.new("L", (n, n)); shade(ImageDraw.Draw(s)); s = np.asarray(s) > 127
        face[s] = (206, 206, 222, 255)
    out.paste(Image.fromarray(face, "RGBA"), (0, 0), m)
    return out.resize((n // 2, n // 2), Image.LANCZOS)


def rr(d, box, r): d.rounded_rectangle(box, r, fill=255)


def hand(d):  # index levé, trois doigts repliés, pouce
    rr(d, (400, 150, 520, 640), 60)
    for i, top in enumerate((400, 430, 470)):
        rr(d, (520 + i * 104, top, 624 + i * 104, 700), 52)
    rr(d, (400, 560, 832, 860), 130)
    d.line((300, 560, 430, 720), fill=255, width=116); d.ellipse((242, 502, 358, 618), fill=255)


def hand_shade(d):
    for i in range(3): d.line((520 + i * 104, 520, 520 + i * 104, 640), fill=255, width=22)
    d.rectangle((0, 800, 1024, 1024), fill=255)


def star_pts(r0, r1, k, c=512):
    return [(c + (r0 if i % 2 == 0 else r1) * np.sin(np.pi * i / k), c - (r0 if i % 2 == 0 else r1) * np.cos(np.pi * i / k)) for i in range(2 * k)]


def star(d): d.polygon(star_pts(390, 215, 5), fill=255)
def star_shade(d): d.polygon([(512, 512), (512, 1024), (1024, 1024), (1024, 380), (883, 391)], fill=255)


def weight(d):  # poids en fonte : anneau et masse
    d.ellipse((372, 110, 652, 390), fill=255)
    d.polygon([(330, 330), (694, 330), (850, 850), (174, 850)], fill=255)


def weight_shade(d): d.polygon([(174, 760), (850, 760), (850, 900), (174, 900)], fill=255)


def burst():  # éclat blanc doux à pointes, sans contour
    n = 1024; m = Image.new("L", (n, n)); ImageDraw.Draw(m).polygon(star_pts(490, 250, 14), fill=255)
    m = np.asarray(m.filter(ImageFilter.GaussianBlur(10)), float) / 255
    y, x = np.mgrid[0:n, 0:n] / (n / 2) - 1
    a = m * smooth(0, .55, np.hypot(x, y) + .25)
    return Image.fromarray(np.dstack([np.full((n, n, 3), 255.), a * 255]).astype("uint8"), "RGBA").resize((512, 512), Image.LANCZOS)


def icons():
    w = icon(weight, weight_shade)
    hole = Image.new("L", (1024, 1024)); d = ImageDraw.Draw(hole); d.ellipse((450, 188, 574, 312), fill=255)
    w.paste(INK, (0, 0), hole.resize((512, 512), Image.LANCZOS))
    sheet = Image.new("RGBA", (1024, 1024))
    for i, im in enumerate((icon(hand, hand_shade), icon(star, star_shade), w, burst())):
        sheet.paste(im, ((i % 2) * 512, (i // 2) * 512))
    sheet.save(f"{HERE}/Icones.png")


if __name__ == "__main__":
    paint(); icons()
