# Images de l'arène libre, style dessin animé : python art/haltere/images.py
# Peinture.png : 4 x 4 images, une gerbe de flammes qui monte et finit en gouttes. Nuage.png : 4 x 4, un nuage de
# poussière. Goutte.png : sueur. Particules à contour foncé, teintées par le code.
# Disque.png : le bouton à toucher.
# Icones.png   : 2 x 2 : éclair, étoile, poids, éclat. En gris et blanc avec contour foncé, teintées par le code.
import os
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
HERE = os.path.dirname(os.path.abspath(__file__))
INK = (27, 16, 48, 255)


def smooth(a, b, x):
    x = np.clip((x - a) / (b - a), 0, 1)
    return x * x * (3 - 2 * x)


def cel(mask, core, n, line=7, tone=212):  # aplat clair, bord ombré, contour foncé ; `mask` et `core` en 4 fois plus grand
    big = Image.fromarray((mask * 255).astype("uint8"))
    goo = big.filter(ImageFilter.GaussianBlur(9)).point(lambda v: 255 if v > 127 else 0)  # les formes fondent entre elles
    ring = goo.filter(ImageFilter.GaussianBlur(line * 1.6)).point(lambda v: 255 if v > 14 else 0)
    out = Image.new("RGBA", big.size, INK[:3] + (0,))
    out.paste(INK, (0, 0), ring)
    out.paste((tone, tone, tone + 10, 255), (0, 0), goo)
    inner = Image.fromarray((core * 255).astype("uint8")).filter(ImageFilter.GaussianBlur(9)).point(lambda v: 255 if v > 127 else 0)
    out.paste((255, 255, 255, 255), (0, 0), Image.fromarray(np.minimum(np.asarray(inner), np.asarray(goo))))
    return out.resize((n, n), Image.LANCZOS)


def sheet_of(name, frame, n=256):
    sheet = Image.new("RGBA", (n * 4, n * 4))
    for f in range(16): sheet.paste(frame(f / 15, n), ((f % 4) * n, (f // 4) * n))
    sheet.save(f"{HERE}/{name}.png")


def paint():  # gerbe de flammes pointues, plusieurs sommets, qui monte, quitte le sol et finit en gouttes
    tall = np.array([.42, .70, .52, .93, .66, .60, .97, .55, .74, .40]); k = len(tall)
    px = np.linspace(.25, .75, k); lean = np.linspace(-.075, .075, k); fat = np.where(tall > .65, .062, .046)
    late = np.random.default_rng(4).uniform(0, .04, k)

    def frame(u, n):
        y, x = np.mgrid[0:n * 4, 0:n * 4] / (n * 4 - 1)
        def shape(slim, short):
            m = np.zeros(x.shape, bool)
            if u == 1: return m
            for i in range(k):
                v = np.clip((u - late[i]) / (1 - late[i]), 0, 1)
                top = .86 - .76 * tall[i] * (1 - (1 - min(1, v / .5)) ** 3)
                foot = .87 - (.87 - top) * .85 * smooth(.42, 1, v)
                top += short * (foot - top)
                q = np.clip((y - top) / max(1e-3, foot - top), 0, 1)
                w = fat[i] * slim * (1 - .7 * smooth(.6, 1, v))
                line = px[i] + lean[i] * (1 - q) ** 1.5 + np.sin(q * 5 + i * 2.1 + u * 9) * .014 * (1 - q)
                m |= (np.abs(x - line) < w * np.sin(np.pi * np.minimum(.5, q * .62)) ** .85 * 1.15) & (y > top) & (y < foot)
                m |= np.hypot(x - px[i], y - foot) < w * 1.1
            return m
        return cel(shape(1, 0), shape(.5, .22), n)
    sheet_of("Peinture", frame)


def cloud():  # nuage de dessin animé : gonfle d'un coup puis se fait grignoter
    r = np.random.default_rng(8)
    a = np.linspace(0, 2 * np.pi, 8)[:-1] + r.uniform(-.2, .2, 7); size = r.uniform(.13, .19, 7); end = r.uniform(.62, 1, 7)

    def frame(u, n):
        y, x = np.mgrid[0:n * 4, 0:n * 4] / (n * 4 - 1)
        grow = 1 - (1 - min(1, u / .35)) ** 3; eat = smooth(.4, .98, u)
        m = np.zeros(x.shape, bool); c = m.copy()
        for i in range(7):
            cx, cy = .5 + np.cos(a[i]) * .19 * (.4 + .6 * grow + .25 * eat), .52 + np.sin(a[i]) * .14 * (.4 + .6 * grow + .25 * eat)
            q = size[i] * (.45 + .55 * grow) * (1 - smooth(end[i] - .4, end[i], u))  # chaque bosse part à son tour
            m |= np.hypot(x - cx, y - cy) < q; c |= np.hypot(x - cx + .022, y - cy + .034) < q * .8
        heart = grow * (1 - smooth(.45, .85, u)); m |= np.hypot(x - .5, y - .52) < .17 * heart; c |= np.hypot(x - .5, y - .49) < .15 * heart
        return cel(m, c, n, tone=196)
    sheet_of("Nuage", frame)


def drop(n=128):  # goutte de sueur
    y, x = np.mgrid[0:n * 4, 0:n * 4] / (n * 4 - 1)
    def shape(cx, cy, q):
        up = np.clip((cy - y) / (q * 2.1), 0, 1)
        return (np.hypot(x - cx, y - cy) < q) | ((np.abs(x - cx) < q * (1 - up) ** .8) & (y < cy) & (y > cy - q * 2.1))
    cel(shape(.5, .62, .2), shape(.46, .6, .12), n, line=9).save(f"{HERE}/Goutte.png")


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


def bolt(d): d.polygon([(600, 120), (250, 570), (470, 570), (400, 910), (780, 420), (545, 420)], fill=255)
def bolt_shade(d): d.polygon([(600, 420), (800, 420), (400, 910), (425, 790), (690, 470), (585, 470)], fill=255)


def plate():  # le bouton à toucher : un disque de fonte vu de face, trois poignées, et son moyeu
    n = 1024; c = n / 2
    y, x = np.mgrid[0:n, 0:n] - c + .5; r = np.hypot(x, y); a = np.arctan2(y, x)
    tone = np.full((n, n), 255.)
    tone[r > 392] = 205                                  # rebord
    tone[(r > 372) & (r < 396)] = 120                    # gorge
    tone[(r < 372) & (r > 188) & (y > 40 + .12 * np.abs(x))] = 226  # bas du plat, dans l'ombre
    tone[(r > 404) & (y < -.55 * np.abs(x))] = 255       # reflet du rebord
    tone[(r < 200)] = 120; tone[(r < 182)] = 240
    img = np.dstack([tone] * 3 + [np.where(r < 462, 255., 0)])
    turn = 2 * np.pi / 3; near = (a + np.pi / 2 + turn / 2) % turn - turn / 2
    slot = lambda grow: np.hypot(np.maximum(0, np.abs(near) - .30) * 284, r - 284) < 40 + grow
    img[slot(16)] = (150, 150, 150, 255); img[slot(0)] = INK
    img[(r >= 440) & (r < 492)] = INK
    Image.fromarray(img.astype("uint8"), "RGBA").resize((512, 512), Image.LANCZOS).save(f"{HERE}/Disque.png")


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
    for i, im in enumerate((icon(bolt, bolt_shade), icon(star, star_shade), w, burst())):
        sheet.paste(im, ((i % 2) * 512, (i // 2) * 512))
    sheet.save(f"{HERE}/Icones.png")


if __name__ == "__main__":
    paint(); cloud(); drop(); plate(); icons()
