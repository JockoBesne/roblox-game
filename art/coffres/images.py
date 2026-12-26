# Images des coffres, à partir des rendus de coffres.py :  python art/coffres/images.py <dossier de travail>
#   Affiche_<Rareté>.png  1024 × 732 : la carte de la boutique (fond sombre, halo de la rareté).
#   Coffre_<Rareté>.png   1024 × 1024 : quatre poses de 512 (fermé, entrouvert | à moitié, ouvert) sur fond transparent.
#   Lumiere_<Rareté>.png  même découpage : la lumière seule, en blanc ; le jeu la teinte (ImageColor3) et la pose par-dessus.
#   Eclipse.png          512 × 512 : la couronne du soleil, blanche, pour la scène de l'éclipse (le jeu la teinte).
import math
import os
import random
import sys

from PIL import Image, ImageChops, ImageDraw, ImageFilter

TRAVAIL, ICI = sys.argv[1], os.path.dirname(os.path.abspath(__file__))
COULEURS = {"Common": (94, 227, 90), "Rare": (63, 169, 255), "Epic": (176, 92, 255), "Legendary": (255, 181, 46), "Mythic": (255, 40, 48)}
W, H = 1024, 732


def teinte(masque, couleur, force=1.0):
    """Masque gris → image de la couleur, sur noir."""
    return Image.merge("RGB", [masque.point(lambda v, c=c: round(v * c / 255 * force)) for c in couleur])


def halo(cx, cy, rx, ry, courbe=1.6):
    """Tache ronde et douce, claire au centre."""
    m = Image.new("L", (W, H))
    rond = Image.radial_gradient("L").point(lambda v: round(255 * max(0, 1 - v / 181) ** courbe)).resize((round(rx * 2), round(ry * 2)), Image.BICUBIC)
    m.paste(rond, (round(cx - rx), round(cy - ry)))
    return m


def affiche(nom, couleur):
    coffre = Image.open(f"{TRAVAIL}/{nom}_affiche.png").convert("RGBA").resize((W, H), Image.LANCZOS)
    gauche, haut, droite, bas = coffre.getchannel("A").getbbox()
    assert gauche > 4 and haut > 4 and droite < W - 4 and bas < H - 4, f"{nom} : coffre coupé {coffre.getbbox()}"
    cx, cy = (gauche + droite) / 2, (haut + bas) / 2
    clair = tuple(round(c + (255 - c) * 0.45) for c in couleur)

    fond = Image.linear_gradient("L").resize((W, H))
    fond = Image.composite(Image.new("RGB", (W, H), (30, 21, 66)), Image.new("RGB", (W, H), (11, 7, 38)), fond)
    fond = ImageChops.screen(fond, teinte(halo(cx, cy, 640, 520), couleur, 0.85))
    rayons = Image.new("L", (W, H))
    trait, rng = ImageDraw.Draw(rayons), random.Random(nom)
    for i in range(14):  # rayons qui partent de derrière le coffre
        a, large = 2 * math.pi * (i + rng.uniform(-0.2, 0.2)) / 14, rng.uniform(0.05, 0.12)
        trait.polygon([(cx, cy), *((cx + 1200 * math.cos(b), cy + 1200 * math.sin(b)) for b in (a - large, a + large))], fill=rng.randint(60, 120))
    rayons = ImageChops.multiply(rayons.filter(ImageFilter.GaussianBlur(7)), halo(cx, cy, 760, 620, 1.1))
    fond = ImageChops.screen(fond, teinte(rayons, clair, 0.9))
    sol = bas - 58
    fond = ImageChops.screen(fond, teinte(halo(cx, sol, (droite - gauche) * 0.78, 130, 1.3), couleur, 0.75))
    ombre = halo(cx, sol, (droite - gauche) * 0.55, 72, 0.7).point(lambda v: round(v * 0.85))
    fond = Image.composite(Image.new("RGB", (W, H), (6, 3, 20)), fond, ombre)

    image = fond.convert("RGBA")
    image.alpha_composite(coffre)
    image = image.convert("RGB")
    # débordement de lumière autour de ce qui brille
    vif = Image.composite(image, Image.new("RGB", (W, H)), coffre.getchannel("A"))
    vif = vif.point(lambda v: max(0, v - 165) * 2)
    for rayon, force in ((6, 0.45), (26, 0.6), (70, 0.55)):
        image = ImageChops.screen(image, vif.filter(ImageFilter.GaussianBlur(rayon)).point(lambda v, f=force: round(v * f)))
    # poussière lumineuse qui sort par l'ouverture
    poudre = Image.new("L", (W, H))
    trait = ImageDraw.Draw(poudre)
    for _ in range(26):
        x, y, r = cx + rng.gauss(0, 170), cy - abs(rng.gauss(0, 150)) + 10, rng.uniform(1.5, 5)
        trait.ellipse((x - r, y - r, x + r, y + r), fill=rng.randint(130, 255))
    for flou, force in ((1, 0.9), (7, 1.0)):
        image = ImageChops.screen(image, teinte(poudre.filter(ImageFilter.GaussianBlur(flou)), clair, force))
    image.save(f"{ICI}/Affiche_{nom}.png", optimize=True)


def planches(nom):
    coffres, lumieres = Image.new("RGBA", (1024, 1024)), Image.new("RGBA", (1024, 1024), (255, 255, 255, 0))
    for i in range(4):
        case = (i % 2 * 512, i // 2 * 512)
        pose = Image.open(f"{TRAVAIL}/{nom}_{i}_coffre.png").convert("RGBA")
        g, h, d, b = pose.getchannel("A").getbbox()
        assert min(g, h, 512 - d, 512 - b) >= 4, f"{nom} pose {i} : trop près du bord, elle déborderait sur la voisine {(g, h, d, b)}"
        coffres.paste(pose, case)
        gris = Image.open(f"{TRAVAIL}/{nom}_{i}_lumiere.png").convert("RGBA")
        gris = ImageChops.multiply(gris.convert("L"), gris.getchannel("A")).point(lambda v: min(255, round(275 * (v / 255) ** 0.8)))
        lumieres.paste(Image.merge("RGBA", [Image.new("L", (512, 512), 255)] * 3 + [gris]), case)
    coffres.save(f"{ICI}/Coffre_{nom}.png", optimize=True)
    lumieres.save(f"{ICI}/Lumiere_{nom}.png", optimize=True)


def eclipse():
    """Anneau vif au bord du disque (rayon 0,245 de la largeur), longs filaments irréguliers qui s'éteignent avant le bord."""
    t, c = 1024, 512
    rng, masque = random.Random(11), Image.new("L", (t, t))
    houle = [(k, rng.uniform(0, 6.3), rng.uniform(0.4, 1) / k**0.4) for k in (2, 3, 5, 8, 13)]
    for couche, (nombre, fond, flou) in enumerate(((70, 0.34, 9), (150, 0.26, 4), (260, 0.18, 1.6))):
        rayons = Image.new("L", (t, t))
        trait = ImageDraw.Draw(rayons)
        for _ in range(nombre):
            a = rng.uniform(0, 2 * math.pi)
            vague = 0.5 + 0.5 * sum(f * math.sin(k * a + p) for k, p, f in houle) / sum(f for *_, f in houle)
            long = t * (0.25 + (0.08 + 0.17 * vague) * rng.uniform(0.35, 1))
            large, tord = rng.uniform(0.008, 0.03) * (3 - couche), rng.uniform(-0.05, 0.12)
            trait.polygon([(c + 235 * math.cos(a - large), c + 235 * math.sin(a - large)), (c + 235 * math.cos(a + large), c + 235 * math.sin(a + large)),
                           (c + long * math.cos(a + tord), c + long * math.sin(a + tord))], fill=round(255 * (fond + 0.4 * rng.random())))
        masque = ImageChops.screen(masque, rayons.filter(ImageFilter.GaussianBlur(flou)))
    loin = Image.radial_gradient("L").resize((t, t)).point(lambda v: round(255 * min(1, max(0, (178 - v) / 85)) ** 0.8))  # rien au bord de l'image
    masque = ImageChops.multiply(masque, loin)
    for large, flou, force in ((46, 26, 0.75), (16, 6, 0.9), (7, 1.5, 1)):
        anneau = Image.new("L", (t, t))
        ImageDraw.Draw(anneau).ellipse((c - 251 - large / 2, c - 251 - large / 2, c + 251 + large / 2, c + 251 + large / 2), outline=round(255 * force), width=large)
        masque = ImageChops.screen(masque, anneau.filter(ImageFilter.GaussianBlur(flou)))
    masque = masque.resize((512, 512), Image.LANCZOS)
    assert max(masque.crop((0, 0, 512, 1)).getextrema()[1], masque.crop((0, 0, 1, 512)).getextrema()[1]) < 6, "la couronne touche le bord"
    Image.merge("RGBA", [Image.new("L", (512, 512), 255)] * 3 + [masque]).save(f"{ICI}/Eclipse.png", optimize=True)


eclipse()
for nom, couleur in COULEURS.items():
    if not os.path.exists(f"{TRAVAIL}/{nom}_affiche.png"):
        continue  # rendus partiels (--only)
    affiche(nom, couleur)
    planches(nom)
