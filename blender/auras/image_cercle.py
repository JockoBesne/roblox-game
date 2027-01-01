"""Cercle magique au sol des auras épiques et légendaires, blanc sur transparent (la couleur se règle dans Studio).
Deux images qui tournent en sens inverse : l'anneau de signes, commun à toutes, et le coeur, propre au thème.
Tout se répète tous les 60 degrés : deux copies décalées de 60 degrés se superposent exactement (rotation sans saut).
Signes inventés : ne pas les remplacer par de vraies runes ou de vrais symboles.
Usage : python image_cercle.py anneau|glace|royal|soleil sortie.png"""
import math
import sys
from PIL import Image, ImageChops, ImageDraw, ImageFilter

E, N = 2, 1024
T, C, R = N * E, N * E / 2, N * E * .47  # taille de dessin, centre, rayon du grand cercle
z = Image.new("L", (T, T))
d = ImageDraw.Draw(z)
P = lambda r, a: (C + math.sin(math.radians(a)) * r * R, C - math.cos(math.radians(a)) * r * R)  # a en degrés, 0 en haut

def cercle(r, w, a=255):
    d.ellipse((C - r * R - w, C - r * R - w, C + r * R + w, C + r * R + w), outline=a, width=round(2 * w))

def trait(pts, w, a=255):
    d.line(pts, fill=a, width=round(2 * w), joint="curve")

def losange(r, a, long, large, v=255):
    d.polygon([P(r + long, a), P(r, a + math.degrees(large / r)), P(r - long, a), P(r, a - math.degrees(large / r))], fill=v)

def anneau():
    cercle(.93, 7)
    cercle(.885, 2.5, 200)
    cercle(.70, 4, 230)
    for i in range(6):
        a = i * 60
        losange(.93, a, .068, .026)  # pointes sur le bord
        d.arc((C - .965 * R, C - .965 * R, C + .965 * R, C + .965 * R), a + 14 - 90, a + 46 - 90, fill=210, width=7)
        for k in range(1, 6):
            trait([P(.885, a + k * 10), P(.868 if k % 2 else .855, a + k * 10)], 2.5, 170)
        r = .785  # trois signes inventés, répétés six fois
        losange(r, a, .058, .026)
        d.polygon([P(r + .026, a), P(r, a + .85), P(r - .026, a), P(r, a - .85)], fill=0)
        for s in (-.03, .012):  # chevrons
            trait([P(r + s - .012, a + 17.6), P(r + s + .03, a + 20), P(r + s - .012, a + 22.4)], 4.5)
        trait([P(r - .05, a + 38.4), P(r + .02, a + 38), P(r + .05, a + 40), P(r + .02, a + 42), P(r - .05, a + 41.6)], 4.5)  # porte
        losange(r - .015, a + 40, .02, .012)

def aiguille(x, y, b, l, w, v=255):  # pointe de givre : part de (x, y), direction b en degrés (0 en haut)
    s, c = math.sin(math.radians(b)), math.cos(math.radians(b))
    d.polygon([(x - c * w, y - s * w), (x + s * l * R, y - c * l * R), (x + c * w, y + s * w)], fill=v)

def glace():
    """Sceau d'hiver : six bras de blizzard en spirale, médaillons à cristal, couronne de givre. Rien d'important au centre (les pieds le cachent)."""
    cercle(.66, 4, 230)
    cercle(.17, 3, 190)
    bras = lambda t, a: (.17 + .45 * t, a + 78 * t ** .8)  # rayon, angle le long d'un bras
    for i in range(6):
        a = i * 60
        n = 40
        bord = [[], []]
        for j in range(n + 1):  # bras effilé aux deux bouts
            t = j / n
            r, g = bras(t, a)
            w = .015 * math.sin(math.pi * min(1, t * .85 + .12)) + .002
            for k, q in ((0, w), (1, -w)):
                bord[k].append(P(r + q * .75, g - math.degrees(q / r) * .65))
        for t, l in ((.2, .07), (.34, .095), (.48, .115), (.62, .105), (.76, .08), (.88, .05)):  # aiguilles, comme poussées par le vent
            (x, y), (u, v) = P(*bras(t, a)), P(*bras(t + .02, a))
            sens = math.degrees(math.atan2(u - x, y - v))
            aiguille(x, y, sens - 48, l, 6.5, 235)
            aiguille(x, y, sens + 48, l * .6, 5.5, 200)
        d.polygon(bord[0] + bord[1][::-1], fill=255)  # par-dessus les aiguilles
        r, g = .485, a + 21  # médaillon entre deux bras, avec un petit cristal
        x, y = P(r, g)
        for q, w, v in ((.098, 3, 230), (.080, 1.5, 130)):
            d.ellipse((x - q * R, y - q * R, x + q * R, y + q * R), outline=v, width=round(2 * w))
        for k in range(6):
            b = g + k * 60
            aiguille(x, y, b, .072, 6)
            s, c = math.sin(math.radians(b)), math.cos(math.radians(b))
            for e in (-60, 60):
                aiguille(x + s * .036 * R, y - c * .036 * R, b + e, .024, 4, 230)
        for q, h, l in ((0, 0, .085), (9, 1, .04), (17, 1, .06), (30, 1, .045), (40, 1, .07), (50, 1, .035)):  # couronne de givre
            aiguille(*P(.66, a + q), a + q + 180, l, 8 if h else 11, 215)
        for r, g, q in ((.30, 12, 5), (.36, 34, 4), (.57, 45, 5), (.60, 6, 4), (.25, 40, 4)):  # neige
            x, y = P(r, a + g)
            d.ellipse((x - q, y - q, x + q, y + q), fill=200)

def royal():
    """Sceau royal : six sceptres, gemmes, lauriers et rayons. Pas de couronne (réservée au dernier survivant et au Roi de l'arène)."""
    cercle(.66, 4, 230)
    cercle(.20, 3, 210)
    cercle(.235, 1.5, 140)
    for i in range(6):
        a = i * 60
        for g in range(8, 53, 4):  # rayons entre les sceptres
            aiguille(*P(.24, a + g), a + g, .13 if g % 8 else .075, 5, 150)
        trait([P(.24, a), P(.41, a)], 4.5)  # sceptre
        for r, q in ((.285, .013), (.33, .009), (.41, .019)):
            x, y = P(r, a)
            d.ellipse((x - q * R, y - q * R, x + q * R, y + q * R), fill=255)
        losange(.49, a, .07, .03)
        losange(.49, a, .035, .013, 0)
        for s in (-1, 1):
            trait([P(.415, a), P(.44, a + s * 5), P(.485, a + s * 6), P(.525, a + s * 4)], 4)
            for k in range(4):  # lauriers : deux rameaux qui partent de chaque gemme
                g = a + 30 + s * (9 + k * 4)
                for e, l in ((-32, .062), (32, .055)):
                    x, y = P(.575, g)
                    b = g + s * 90 + s * e
                    u, v = math.sin(math.radians(b)), -math.cos(math.radians(b))
                    m, w = l * R, 8.5
                    d.polygon([(x, y), (x + u * m * .45 - v * w, y + v * m * .45 + u * w), (x + u * m, y + v * m), (x + u * m * .45 + v * w, y + v * m * .45 - u * w)], fill=225)
        d.arc((C - .575 * R, C - .575 * R, C + .575 * R, C + .575 * R), a + 38 - 90, a + 52 - 90, fill=190, width=5)
        d.arc((C - .575 * R, C - .575 * R, C + .575 * R, C + .575 * R), a + 8 - 90, a + 22 - 90, fill=190, width=5)
        losange(.575, a + 30, .062, .042)  # gemme
        losange(.575, a + 30, .042, .027, 0)
        losange(.575, a + 30, .022, .013)

def soleil():
    """Rayons dans le dos, façon Roi-Soleil. Le centre reste vide : le corps le cache."""
    cercle(.36, 4, 220)
    cercle(.325, 2, 130)
    for i in range(24):
        a = i * 15
        l, w, v = ((.62, 15, 255), (.27, 6, 150), (.42, 10, 215), (.27, 6, 150))[i % 4]
        aiguille(*P(.37, a), a, l, w, v)
        if i % 4 == 2:
            losange(.86, a, .035, .017, 200)

{"anneau": anneau, "glace": glace, "royal": royal, "soleil": soleil}[sys.argv[1]]()
z = z.resize((N, N), Image.LANCZOS)
halo = z.filter(ImageFilter.GaussianBlur(10)).point(lambda v: min(255, round(v * .75)))
z = ImageChops.lighter(z, halo)
assert max(z.crop(b).getextrema()[1] for b in ((0, 0, N, 2), (0, N - 2, N, N), (0, 0, 2, N), (N - 2, 0, N, N))) < 6, "le cercle touche le bord"
flou = ImageFilter.GaussianBlur(5)
ecart = ImageChops.difference(z.filter(flou), z.rotate(60, Image.BICUBIC).filter(flou)).getextrema()[1]
assert ecart < 30, f"le motif ne se répète pas tous les 60 degrés (écart {ecart})"
im = Image.new("RGBA", (N, N), (255, 255, 255, 0))
im.putalpha(z)
im.save(sys.argv[2])
print(sys.argv[2], im.size)
