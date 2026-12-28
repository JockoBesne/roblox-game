"""Pose les effets des haltères 11 à 60 du Stade (#224) dans assets/Training/Sport.rbxm : des Attachments « Fx » sous Grip.
Usage : python art/haltere/effets_halteres.py      Aperçu sans Studio : art/haltere/voir.py
Aucun code du jeu : un effet part et s'arrête avec son haltère. Aucune image à publier : ce sont celles des traînées, des figures et de Paul.
Tout est relatif au poids : (fx, fy) = place dans son cadre (0 = côté main ou bas, 1 = dehors ou haut), tailles et vitesses en parts de sa taille.
DA : un effet fort par haltère, tiré de son nom et de ses couleurs, de plus en plus riche. Rien sur les 10 premiers. Les effets restent SUR les
poids (BBCypher, le 26/12/2026) : le joueur a déjà son aura, les deux se mélangeraient. `tenir` y veille : rien ne passe le bord côté joueur."""
import json
import math
import os
import subprocess
import sys
import tempfile
import xml.etree.ElementTree as ET

ICI = os.path.dirname(os.path.abspath(__file__))
RACINE = os.path.join(ICI, "..", "..")
sys.path.insert(0, os.path.join(RACINE, "art", "figures"))
import effets as figures  # noqa: E402

IMAGES = figures.IMAGES
IMAGES.update(json.load(open(os.path.join(RACINE, "art", "trainees", "images.json"), encoding="utf-8")))
IMAGES.update(  # images de Paul (ExerciseGear) et halo fourni par Roblox
    Nuage="rbxassetid://106350434427326",
    Peinture="rbxassetid://108715883696274",
    Halo="rbxasset://textures/particles/explosion01_implosion_main.dds",
)
POIDS = {int(t): p for t, p in json.load(open(os.path.join(ICI, "poids.json"), encoding="utf-8")).items()}
NET = ((0, 0), (0.8, 0), (1, 1))  # net jusqu'au bout
TOUT = 180
MARGE, HAUTEUR = 0.08, 0.3  # ce qu'un effet peut dépasser du poids, autour et au-dessus (flammes), en parts de sa taille ; côté joueur : rien
# Part visible de chaque image, 1 = jusqu'au bord. Mesurée sur les dessins ; en largeur seulement pour ceux qui restent debout.
VISIBLE = dict(Halo=0.9, BrumeRare1=0.8, CouronneEclipse1=0.74, EclairRare2Planche=0.73, EclatDiamant1=0.45, FlammeRare1=0.45, FoudreDieu1=0.4,
    LameVentRare1=0.9, MangaEclipse1=0.82, OndeChoc1=0.91, OndeJade1=0.92, PetaleRare1=0.56, RayonRoyal1=0.3, VentCorps1=0.82, VentSpirale1=0.68)


def cadre(t, part=None):
    p = POIDS[t]
    q = [p[part]] if part else list(p.values())
    return [f(c[i] for c in q) for i, f in enumerate((min, max, min, max, min, max))]


def taille(t):
    x0, x1, y0, y1, _, _ = cadre(t)
    return math.sqrt((x1 - x0) * (y1 - y0))


def C(nom, img, ou=((0.5, 0.5),), z=0, r=0, part=None, **k):
    """Une couche. ou = points ; z : 1 = devant le poids, -1 = derrière, 0 = au milieu ; r = rayon où les particules s'éparpillent dès
    leur naissance ; part = cadre de ce morceau seulement ; le reste comme E (art/figures/effets.py), longueurs en parts de la taille."""
    return dict(k, nom=nom, img=img, ou=ou, z=z, r=r, part=part)


def couches(t):
    """Les couches du palier t en studs : [(x, y, z), réglages pour E]. Les deux poids sont en miroir."""
    s, out = taille(t), []
    for c in EFFETS[t]:
        c = dict(c)
        x0, x1, y0, y1, z0, z1 = cadre(t, c.pop("part"))
        ou, z, r = c.pop("ou"), c.pop("z"), c.pop("r") * s
        fond = (z1 - z0) / 2
        c["z"] = z * (fond + 0.06 * s) if abs(z) >= 1 else z * fond
        c["taille"] = tuple(tuple([p[0]] + [round(v * s, 3) for v in p[1:]]) for p in c["taille"])
        c["vit"] = tuple(round(v * s, 3) for v in c.get("vit", (0, 0)))
        c["acc"] = round(c.get("acc", 0) * s, 3)
        if r:  # lancées très vite et freinées net : elles naissent au centre, on ne les voit qu'une fois éparpillées
            c.update(vit=(round(1.5 * r, 3), round(8.3 * r, 3)), drag=12, etal=TOUT)
        if c["vit"][1] == 0:
            c["vit"] = (0.001, 0.001)
        c.setdefault("vers", "Top")
        for fx, fy in ou:
            x, y = x0 + fx * (x1 - x0), y0 + fy * (y1 - y0)
            for cote in (1, -1):
                out.append(((round(cote * x, 3), round(y, 3), round((z0 + z1) / 2, 3)), tenir(c, x, y, t)))
    return out


def tenir(c, x, y, t):
    """La même couche, réduite pour rester sur le poids : d'abord sa taille, puis ce que ses particules parcourent."""
    x0, x1, y0, y1, _, _ = cadre(t)
    m, etal, frein = MARGE * taille(t), c.get("etal", 0), c.get("drag", 0) * math.log(2)
    etal = max(etal) if isinstance(etal, tuple) else etal
    large = etal >= 60  # part dans tous les sens : haut et bas comptent aussi
    place = min(x - x0, x1 - x + m, *((y - y0 + m, y1 - y + HAUTEUR * taille(t)) if large else ()))
    vie = c["vie"][1]
    trajet = c["vit"][1] * ((1 - math.exp(-frein * vie)) / frein if frein else vie) * math.sin(math.radians(min(etal, 90)))
    rayon = max(v[1] + (v[2] if len(v) > 2 else 0) for v in c["taille"]) * VISIBLE.get(c["img"], 0.64)
    f = min(1, place / (rayon if large else rayon + trajet))
    c = dict(c, taille=tuple((v[0], *(round(q * f, 3) for q in v[1:])) for v in c["taille"]))
    if large and trajet:
        f = min(1, max(place - rayon * f, 0) / trajet)
        c["vit"] = tuple(max(round(v * f, 3), 0.001) for v in c["vit"])
    return c


# --- Recettes ---------------------------------------------------------------------------------------------------------
def eclats(c="ffffff", n=1.0, g=0.17, r=0.5, ou=((0.5, 0.5),)):
    """Reflets à quatre branches, un peu partout sur le poids."""
    return C("Eclats", "EclatDiamant1", ou, z=1, r=r, rate=n, vie=(0.7, 1.1), taille=((0, 0), (0.3, 0), (0.5, g, g * 0.35), (1, 0)), transp=((0, 1), (0.3, 1), (0.36, 0), (1, 0)), c=c, br=1.6, le=0.3, rot=(-12, 12), suit=True)


def grains(c, c2=None, n=3, g=0.035, haut=0.35, ou=((0.5, 0.4),), r=0.45, vie=(1.2, 2), br=1.25):
    """Petits points lumineux qui montent (haut négatif : qui tombent)."""
    return C("Grains", "Etincelle1", ou, z=1, r=r, rate=n, vie=vie, taille=((0, 0), (0.25, g * 1.6, g * 0.6), (1, 0)), transp=((0, 1), (0.2, 0), (1, 0.2)), c=c, c2=c2, br=br, le=0.3, acc=haut)


def halo(c, a=0.5, g=0.95, ou=((0.5, 0.5),)):
    """Lueur ronde derrière le poids, en continu : deux copies se relaient."""
    return C("Halo", "Halo", ou, z=-1, rate=0.5, vie=(4, 4), taille=((0, g * 0.9), (0.5, g * 1.08), (1, g * 0.9)), transp=((0, 1), (0.5, 1 - a), (1, 1)), c=c, br=1, le=0.08, suit=True)


def flammes(c, c2, ou, g=0.3, n=5, z=-1, haut=0.35, nom="Flammes"):
    return C(nom, "FlammeRare1", ou, z=z, rate=n, vie=(0.55, 0.85), taille=((0, g * 0.7, g * 0.15), (0.3, g, g * 0.2), (1, g * 0.55)), transp=((0, 0.15), (0.1, 0), (0.85, 0), (1, 1)), c=c, c2=c2, br=1.15, le=0.08, rot=(-10, 10), grille=4, vit=(haut * 0.7, haut), etal=12, suit=True)


def braises(c="ffb43a", c2="ff4a12", n=5, ou=((0.3, 0.8), (0.7, 0.8)), g=0.03, haut=0.5):
    return C("Braises", "Etincelle1", ou, z=1, rate=n, vie=(0.8, 1.5), taille=((0, g * 1.7, g * 0.6), (1, 0)), transp=((0, 0), (0.8, 0), (1, 1)), c=c, c2=c2, br=1.4, le=0.25, vit=(haut * 0.5, haut * 1.2), etal=40, acc=haut * 0.3)


def brume(c, ou=((0.5, 0.12),), g=0.5, n=1.4, a=0.6, monte=0.06, z=-1, nom="Brume", c2=None):
    return C(nom, "BrumeRare1", ou, z=z, rate=n, vie=(1.6, 2.4), taille=((0, g * 0.55), (0.4, g, g * 0.15), (1, g * 1.2)), transp=((0, 1), (0.25, 1 - a), (0.6, 1 - a), (1, 1)), c=c, c2=c2, br=1.1, le=0.05, rot=(-TOUT, TOUT), rs=(-25, 25), grille=4, vit=tuple(sorted((monte * 0.5, monte))), etal=60)


def bouffees(c, ou, g=0.16, n=1.5, haut=0.4, vie=(0.8, 1.2), etal=15, z=-1, c2=None, nom="Bouffees"):
    """Petits nuages de dessin animé (planche de Paul)."""
    return C(nom, "Nuage", ou, z=z, rate=n, vie=vie, taille=((0, g * 0.6), (0.4, g, g * 0.2), (1, g * 1.25)), transp=((0, 0), (1, 0)), c=c, c2=c2, rot=(-15, 15), grille=4, vit=(haut * 0.7, haut), etal=etal, drag=0.5)


def foudre(c, ou=((0.5, 0.5),), g=0.3, n=3, z=1, r=0.3, img="EclairRare2Planche", grille=4, nom="Foudre"):
    return C(nom, img, ou, z=z, r=0, rate=n, vie=(0.16, 0.3), taille=((0, g, g * 0.3), (1, g * 1.05, g * 0.3)), transp=NET, c=c, br=1.4, le=0.2, rot=(-TOUT, TOUT), grille=grille, ips=14, suit=True)


def tombe(img, c, ou=((0.3, 0.85), (0.75, 0.85)), g=0.08, n=0.6, grille=4, ips=None, fixe=True, vie=(1.8, 2.6), c2=None, br=1.1, nom="Chute", chute=0.16):
    """Feuilles, pétales, plumes, flocons : ils se détachent et tournent en tombant."""
    return C(nom, img, ou, z=1, rate=n, vie=vie, taille=((0, 0), (0.12, g, g * 0.25), (0.85, g, g * 0.25), (1, 0)), transp=((0, 0), (0.85, 0), (1, 1)), c=c, c2=c2, br=br, rot=(-TOUT, TOUT), rs=(-80, 80), grille=grille, ips=ips, fixe=fixe, vit=(0.05, 0.22), etal=80, acc=-chute, drag=0.6)


def jet(c, c2, ou, n=6, g=0.04, force=0.9, etal=25, chute=1.6, vie=(0.7, 1.1), br=1.3):
    """Gouttes ou étincelles lancées qui retombent."""
    return C("Jet", "Etincelle1", ou, z=1, rate=n, vie=vie, taille=((0, g * 1.8, g * 0.7), (0.8, g * 1.3), (1, 0)), transp=NET, c=c, c2=c2, br=br, le=0.15, vit=(force * 0.6, force), etal=etal, acc=-chute)


def onde(c, periode=1.6, de=0.35, a=1.1, img="OndeJade1", z=-1, ou=((0.5, 0.5),), br=1.1, nom="Onde", fort=0.1, rs=0, vie=None, part=None):
    """Anneau qui grandit derrière le poids (ou se referme, si de > a)."""
    return C(nom, img, ou, z=z, part=part, rate=round(1 / periode, 3), vie=(vie or periode,) * 2, taille=((0, de), (1, a)), transp=((0, 1), (0.15, fort), (0.55, fort + 0.15), (1, 1)), c=c, br=br, le=0.1, rot=(-TOUT, TOUT), rs=(rs, rs), suit=True)


def motif(img, c, g=1.0, a=0.6, rs=15, z=-1, br=1.15, le=0.08, ou=((0.5, 0.5),), nom="Motif", part=None):
    """Grand dessin fixe qui tourne derrière le poids : deux copies se relaient, au même angle (il se répète tous les rs × 4 degrés)."""
    return C(nom, img, ou, z=z, part=part, rate=0.25, vie=(4.6, 4.6), taille=((0, g), (1, g)), transp=((0, 1), (0.109, 1 - a), (0.891, 1 - a), (1, 1)), c=c, br=br, le=le, rot=(0, 0), rs=(rs, rs), suit=True)


def vent(c, g=0.75, a=0.7, n=4, z=-1, ou=((0.5, 0.5),), rs=(60, 120), nom="Vent", part=None):
    return C(nom, "VentCorps1", ou, z=z, part=part, rate=n, vie=(0.5, 0.8), taille=((0, g * 0.9), (1, g * 1.1)), transp=((0, 1), (0.3, 1 - a), (0.6, 1 - a), (1, 1)), c=c, br=1.1, le=0.08, rot=(-TOUT, TOUT), rs=rs, grille=4, ips=16, suit=True)


def explosion(c, c2, periode=1.2, g=1.1):
    """Éclat de bande dessinée qui surgit derrière le poids et se referme aussitôt."""
    return C("Explosion", "MangaEclipse1", z=-1, rate=round(1 / periode, 3), vie=(0.55, 0.55), taille=((0, 0.3), (0.18, g), (0.45, g * 0.92), (1, 0.3)), transp=((0, 0), (1, 0)), c=c, c2=c2, br=1, rot=(-TOUT, TOUT), suit=True)


def rayons(c, ou, g=0.45, n=0.8, a=0.7):
    """Rai de lumière qui monte."""
    return C("Rayons", "RayonRoyal1", ou, z=-1, rate=n, vie=(1.2, 1.8), taille=((0, g * 0.7), (1, g, g * 0.2)), transp=((0, 1), (0.3, 1 - a), (0.6, 1 - a), (1, 1)), c=c, br=1.3, le=0.25, rot=(-6, 6), suit=True, debout=True)


HAUT = ((0.3, 0.95), (0.7, 0.95))
COINS = ((0.15, 0.75), (0.85, 0.8), (0.5, 0.15))

EFFETS = {  # les 10 premiers (Matières) restent nus, à la demande de BBCypher
    # Précieux : chaque pierre brille à sa façon
    10: [tombe("PetaleRare1", "ffc22e", HAUT, g=0.14, n=1, nom="Lauriers"), eclats("fff0b0", 1.4, 0.22)],
    11: [C("Pulsation", "Halo", z=-1, rate=1.1, vie=(1.1, 1.1), taille=((0, 0.5), (0.3, 0.68), (1, 0.55)), transp=((0, 1), (0.2, 0.05), (0.6, 0.35), (1, 1)), c="ff2fd0", c2="1fd0ff", br=1.1, le=0.1, suit=True), foudre("7ff6ff", ((0.35, 0.65), (0.65, 0.4)), g=0.3, n=1.3)],
    12: [C("Paillettes", "Confetti1", HAUT, z=1, rate=3, vie=(1.2, 1.9), taille=((0, 0), (0.1, 0.06, 0.02), (0.85, 0.06, 0.02), (1, 0)), transp=NET, c=c, br=1.2, rot=(-TOUT, TOUT), rs=(-200, 200), grille=4, ips=14, vit=(0.45, 0.95), etal=45, acc=-0.9, drag=0.8) for c in ("ff7fbd", "fff2f8", "7fe0ff")],
    13: [C("Gemmes", "GemmeRoyale1", HAUT + ((0.5, 0.5),), z=1, r=0.45, rate=0.7, vie=(1.4, 2), taille=((0, 0), (0.3, 0.075, 0.02), (0.7, 0.075, 0.02), (1, 0)), transp=((0, 1), (0.2, 0), (1, 0)), c="6dffb0", br=1.5, acc=0.35, rot=(-10, 10)), eclats("d8ffe8", 1.4), halo("3df08c", 0.4)],
    14: [jet("8cc8ff", "2f6bff", ((0.5, 0.98),), n=5, g=0.045, force=0.8, etal=30), eclats("e4f2ff", 1.6), halo("4f8cff", 0.45)],
    15: [brume("a55cff", ((0.5, 0.45), (0.6, 0.65)), g=0.45, n=1, a=0.4, z=1), eclats("f0d4ff", 2.4, 0.2), halo("8a3cff", 0.6)],
    16: [C("Battement", "Halo", z=-1, rate=1.2, vie=(0.8, 0.8), taille=((0, 0.7), (0.15, 1.05), (0.35, 0.85), (0.5, 1.1), (1, 0.8)), transp=((0, 1), (0.12, 0.2), (0.35, 0.55), (0.5, 0.15), (1, 1)), c="ff2f58", br=1, le=0.08, suit=True), eclats("ffd0d8", 1.6, 0.2), grains("ff6a88", "e0203f", n=4, g=0.045)],
    17: [rayons("ffd84a", ((0.3, 0.75), (0.7, 0.75)), g=0.4), eclats("fff4b8", 1.8), halo("ffb52e", 0.45)],
    18: [eclats("ffffff", 3, 0.3, r=0.65), eclats("9af4ff", 2, 0.2), halo("bff8ff", 0.5)],
    19: [tombe("PetaleRare1", "ff8cc8", HAUT, g=0.11, n=1.2, nom="Petales"), eclats("ffe4f4", 1.5), halo("ff7fc4", 0.35)],
    # Éléments
    20: [tombe("Flocon2", "ffffff", HAUT + ((0.5, 0.5),), g=0.11, n=0.9, grille=2, br=1.4, nom="Flocons"), brume("e4f7ff", ((0.5, 0.35),), g=0.45, n=1.1, a=0.4, z=1), eclats("ffffff", 1.2)],
    21: [brume("e4f7ff", ((0.35, 0.25), (0.65, 0.25)), g=0.45, n=1.2, a=0.6, monte=-0.04, z=1), tombe("Flocon2", "ffffff", HAUT, g=0.08, n=1, grille=2, br=1.4, nom="Flocons"), eclats("ffffff", 1.6)],
    22: [jet("f2fdff", "4fc0ff", ((0.35, 0.95), (0.8, 0.85)), n=9, g=0.045, force=0.95, etal=40), bouffees("ecfaff", ((0.3, 0.22), (0.75, 0.22)), g=0.15, n=1.4, haut=0.12, etal=60, z=1)],
    23: [brume("1c2470", ((0.35, 0.4), (0.7, 0.55)), g=0.5, n=1.3, a=0.8, c2="0c1038"), grains("5ff6ff", "2f7fe8", n=7, g=0.045, r=0.5)],
    24: [bouffees("c4ff3a", HAUT, g=0.17, n=1.6, haut=0.45, c2="7ed41a"), C("Bulles", "Etincelle1", HAUT, z=1, rate=3, vie=(0.7, 1.2), taille=((0, 0.02), (0.8, 0.07, 0.03), (0.9, 0.1), (1, 0)), transp=NET, c="d4ff5c", br=1.3, vit=(0.3, 0.6), etal=25)],
    25: [onde("c8ff4a", 1.1, 0.12, 0.62, img="OndeChoc1", z=1, br=1.3) | dict(grille=4), halo("9dff2a", 0.75), grains("d8ff6a", "8fe01a", n=5, g=0.045)],
    26: [flammes("ffc04a", "ff5a14", HAUT, g=0.26, n=4), braises(n=5)],
    27: [flammes("ffa02e", "e8330c", HAUT, g=0.3, n=4), jet("ffd04a", "ff5a10", ((0.5, 0.9),), n=7, g=0.05, force=1, etal=35, br=2)],
    28: [halo("ff6a1c", 0.65), braises(n=8, ou=((0.2, 0.6), (0.5, 0.9), (0.8, 0.6))), bouffees("4a3640", ((0.35, 0.95), (0.7, 0.85)), g=0.17, n=1.1, haut=0.4)],
    29: [jet("ffd04a", "ff4a0c", ((0.5, 0.62),), n=13, g=0.045, force=1.25, etal=30, chute=1.8, br=1.4), bouffees("7a6a7c", ((0.4, 0.92), (0.65, 0.95)), g=0.2, n=1.6, haut=0.35, c2="4c4154"), halo("ff6a14", 0.45, ou=((0.5, 0.6),))],
    # Puissances
    30: [foudre("ffd91f", COINS, g=0.42, n=3, img="EclairRare2Grands", grille=2), foudre("ffffff", ((0.5, 0.5),), g=0.7, n=2.2, z=-1, nom="Blancs", img="EclairRare2Grands", grille=2), halo("2f56ff", 0.6)],
    31: [C("Impacts", "FoudreDieu1", ((0.35, 0.3), (0.65, 0.25)), z=1, rate=0.9, vie=(0.3, 0.42), taille=((0, 0.34), (1, 0.34)), transp=((0, 0), (1, 0)), c="ffe04a", br=1.5, le=0.2, grille=4, suit=True, debout=True), jet("b8d0ff", "7f9cf0", ((0.25, 0.3), (0.5, 0.25), (0.75, 0.3)), n=5, g=0.028, force=0.05, etal=10, chute=1.2, vie=(0.4, 0.6), br=1.3), foudre("fff0a0", ((0.5, 0.6),), g=0.4, n=1.4)],
    32: [C("Trombe", "VentSpirale1", ((0.5, 0.5),), z=1, rate=2.2, vie=(0.7, 0.9), taille=((0, 0.5), (1, 0.6)), transp=((0, 0.2), (0.7, 0.2), (1, 1)), c="f2fbff", br=1.4, le=0.1, grille=4, suit=True, debout=True), vent("e4f4ff", 0.6, 0.65, 4, z=1, ou=((0.5, 0.7),)), jet("7a5a48", None, ((0.5, 0.15),), n=5, g=0.05, force=0.7, etal=75, chute=0.4, br=1)],
    33: [foudre("ff5ae8", ((0.5, 0.5),), g=0.75, n=5, img="EclairRare2", grille=2), foudre("ffffff", ((0.3, 0.7), (0.75, 0.4)), g=0.3, n=2, nom="Blancs"), halo("d62fe8", 0.6), grains("ff9af4", "a03cff", n=5, r=0.6)],
    34: [tombe("PetaleRare1", "ff5a5a", HAUT + ((0.5, 0.6),), g=0.09, n=1.3, c2="c41e2c", nom="Petales"), C("Sabre", "LameVentRare1", ((0.5, 0.5),), z=1, rate=0.7, vie=(0.3, 0.34), taille=((0, 0.75), (1, 0.85)), transp=NET, c="fff0d0", br=2, le=0.2, rot=(-60, 30), grille=4, suit=True), eclats("ffe48a", 1.4)],
    35: [brume("7ff5e6", ((0.35, 0.32), (0.65, 0.32)), g=0.42, n=1.3, a=0.6, z=1, monte=0.02), flammes("a8fff2", "2fb8b0", ((0.3, 0.35), (0.7, 0.35)), g=0.2, n=2.5, nom="Follets", haut=0.45), grains("d4fff8", "4fe0d0", n=5)],
    36: [flammes("8affea", "159a88", ((0.35, 0.55), (0.62, 0.6)), g=0.34, n=4.5), brume("2a5a62", ((0.5, 0.35),), g=0.45, n=1.1, a=0.55), braises("b8fff2", "1fc4a8", n=4)],
    37: [flammes("c266ff", "3a0f6e", ((0.25, 0.7), (0.75, 0.75), (0.5, 0.35)), g=0.32, n=4, haut=0.4), brume("2c1248", ((0.4, 0.4), (0.65, 0.6)), g=0.5, n=1.2, a=0.75), foudre("dc8aff", ((0.5, 0.5),), g=0.45, n=1.8)],
    38: [flammes("ff5a3a", "7e0a1c", ((0.25, 0.3), (0.5, 0.45), (0.75, 0.3)), g=0.36, n=4.5), brume("30101c", ((0.5, 0.7),), g=0.45, n=1.1, a=0.6), braises("ff9a5a", "d81a1a", n=6)],
    39: [flammes("ffb02e", "d8280a", ((0.25, 0.8), (0.5, 0.88), (0.75, 0.8)), g=0.32, n=5), flammes("ffe06a", "ff6a14", ((0.35, 0.08), (0.65, 0.08)), g=0.2, n=3, z=1, nom="Braisier"), braises(n=9)],
    # Légendes
    40: [flammes("e4ff8a", "2f9a3a", ((0.25, 0.4), (0.8, 0.35), (0.6, 0.75)), g=0.34, n=4.5), grains("ffe07a", "ffa01f", n=6, g=0.045, r=0.6), halo("9dff5c", 0.4)],
    41: [flammes("ffe07a", "ff5a14", ((0.2, 0.5), (0.5, 0.75), (0.85, 0.5)), g=0.34, n=4.5), eclats("fff4c0", 2, 0.2), braises("ffe88a", "ff8a1c", n=6)],
    42: [flammes("ffd84a", "ff2f3a", ((0.35, 0.95), (0.65, 0.95), (0.95, 0.65), (0.9, 0.3)), g=0.3, n=4.5), tombe("PetaleRare1", "ffb03a", HAUT + ((0.8, 0.5),), g=0.1, n=1.3, c2="ff3a2e", br=1.5, nom="Plumes", chute=-0.3), braises(n=7)],
    43: [foudre("3fd8ff", ((0.35, 0.75), (0.65, 0.7), (0.5, 0.25)), g=0.4, n=2.4, img="EclairRare2Grands", grille=2), C("Runes", "Halo", ((0.5, 0.5),), z=1, rate=0.7, vie=(1.4, 1.4), taille=((0, 0.3), (0.5, 0.42), (1, 0.3)), transp=((0, 1), (0.5, 0.55), (1, 1)), c="35e0ff", br=1.2, le=0.3, suit=True), jet("9aa6d0", None, ((0.5, 0.1),), n=5, g=0.045, force=0.4, etal=80, chute=0.6, br=1), halo("35c8ff", 0.7)],
    44: [tombe("PetaleRare1", "ffffff", HAUT + ((0.5, 0.5),), g=0.17, n=1.5, br=1.15, nom="Plumes", chute=0.12, vie=(2.2, 3)), rayons("ffe48a", ((0.3, 0.65), (0.5, 0.75), (0.7, 0.65)), g=0.5, n=1.2, a=0.85), halo("ffe07a", 0.8), eclats("fff8dc", 1.8, 0.2)],
    45: [halo("ffc02e", 0.95), rayons("ffe07a", ((0.3, 0.6), (0.5, 0.75), (0.7, 0.6)), g=0.5, n=1.2, a=0.9), eclats("fffbe0", 3, 0.24), grains("ffe89a", "ffb01f", n=9, g=0.05)],
    46: [brume("d4d8ff", ((0.5, 0.3), (0.65, 0.35)), g=0.45, n=1, a=0.5, z=1), eclats("fff0a0", 3.5, 0.2), halo("c4c8ff", 0.75), grains("f4f2ff", "a8acdc", n=6)],
    47: [brume("d8643a", ((0.35, 0.35), (0.65, 0.4), (0.5, 0.65)), g=0.5, n=1.2, a=0.6, c2="8a3420"), vent("ffb48c", 0.65, 0.55, 3, z=1), jet("7a5a5e", None, ((0.35, 0.7), (0.7, 0.7)), n=3, g=0.05, force=0.5, etal=80, chute=0.3, br=1)],
    48: [C("Anneau", "Etincelle1", z=0, rate=14, vie=(1.4, 2), taille=((0, 0), (0.3, 0.06, 0.03), (1, 0)), transp=((0, 1), (0.25, 0), (1, 0.1)), c="ffe9b0", c2="ffa64a", br=1.25, le=0.2, vit=(3.6, 4.4), drag=8, etal=(8, TOUT), vers="Right", suit=True), eclats("fff4d8", 3, 0.2), halo("ffb85c", 0.8)],
    49: [flammes("a4ecff", "1f4cff", ((0.55, 0.6), (0.75, 0.8), (0.9, 0.95)), g=0.36, n=4.5, haut=0.8), jet("e8fdff", "3f9cff", ((0.6, 0.6), (0.85, 0.85)), n=8, g=0.04, force=1.3, etal=30, chute=-0.2), halo("2f9cff", 0.6, ou=((0.4, 0.35),)), eclats("ffffff", 2, 0.2)],
    # Cosmos : tout déborde
    50: [flammes("ffd23a", "ff3a08", ((0.2, 0.55), (0.35, 0.8), (0.65, 0.8), (0.8, 0.55)), g=0.32, n=4.5), flammes("ffe88a", "ff7a14", ((0.4, 0.4), (0.6, 0.35)), g=0.24, n=3, z=1, nom="Eruptions"), halo("ff8a14", 1), braises(n=10, ou=((0.25, 0.7), (0.75, 0.7), (0.5, 0.3)))],
    51: [motif("CouronneEclipse1", "ffffff", 0.48, 1, 25, z=1, br=1.5, le=0.15, part="Void"), halo("1a0c18", 0.9), brume("241020", ((0.35, 0.5), (0.65, 0.5)), g=0.5, n=1.1, a=0.6), eclats("fff4d8", 1.6, 0.32, r=0.2, ou=((0.7, 0.72),)), braises("ffb04a", "ff2a10", n=7, ou=((0.3, 0.7), (0.7, 0.7), (0.5, 0.25)))],
    52: [explosion("ffd0e4", "ff7a3a", 2.4, 0.8), onde("ff9ac8", 1.2, 0.1, 0.62, z=1, br=1.3), jet("fff0b0", "ff4a8c", ((0.5, 0.5),), n=16, g=0.035, force=2, etal=TOUT, chute=0, vie=(0.5, 0.9), br=1.4), halo("ff4a94", 0.9)],
    53: [brume("ff7acb", ((0.35, 0.45), (0.65, 0.7)), g=0.55, n=1.2, a=0.6, z=1), brume("4fb0ff", ((0.65, 0.35),), g=0.55, n=1.4, a=0.6, nom="Bleue"), brume("6a4ae8", ((0.4, 0.7),), g=0.55, n=1.4, a=0.7, nom="Violette"), eclats("fff8d8", 5, 0.2), halo("a04af0", 0.7)],
    54: [vent("c06aff", 0.7, 0.75, 4, z=1, rs=(90, 120)), vent("5f7cff", 0.6, 0.7, 3, z=1, rs=(50, 80), nom="Bras"), halo("7a3cf0", 1), eclats("ffffff", 5, 0.17), grains("ffd0ff", "7a8aff", n=9, haut=0)],
    55: [onde("d45aff", 0.9, 0.62, 0.1, z=1, rs=90, vie=1.6, fort=0, part="Void"), vent("8a3cff", 0.65, 0.8, 3, z=1, rs=(160, 220), part="Void"), brume("160830", ((0.35, 0.5), (0.65, 0.5)), g=0.55, n=1.2, a=0.85), foudre("ff5ae8", ((0.5, 0.5),), g=0.5, n=2.5, img="EclairRare2", grille=2), halo("6a1ce0", 1)],
    56: [onde("6ab4ff", 0.8, 0.08, 0.42, vie=1.4, z=1, fort=0, part="Deep"), rayons("8fd0ff", ((0.45, 0.45), (0.6, 0.7)), g=0.6, n=1.4, a=0.95), jet("ffffff", "5fa0ff", ((0.6, 0.5), (0.75, 0.75)), n=9, g=0.035, force=0.8, etal=20, chute=-0.2), halo("4f94ff", 0.95), eclats("ffffff", 3.5, 0.22)],
    57: [explosion("fff2b0", "ff7a2a", 2, 0.85), flammes("ffd84a", "ff2a5a", ((0.25, 0.7), (0.75, 0.75), (0.5, 0.3)), g=0.34, n=4), jet("fff8d0", "ff6a2e", ((0.5, 0.45),), n=18, g=0.035, force=2.4, etal=TOUT, chute=0, vie=(0.5, 0.9), br=1.4), onde("ffb84a", 1.1, 0.1, 0.62, z=1, br=1.3), grains("7fe8ff", "3f8cf0", n=6)],
    58: [jet("ffc92e", "ff7a14", ((0.5, 0.9), (0.35, 0.55), (0.65, 0.55)), n=9, g=0.03, force=0.3, etal=70, chute=0.45, vie=(0.9, 1.3)), onde("ff6ab8", 1.5, 0.1, 0.6, z=1, rs=60, br=1.2), eclats("fff4c0", 4, 0.2), halo("b04aff", 0.9), grains("ffe07a", "ff8a1c", n=6, haut=-0.2)],
    59: [flammes("c85aff", "4a0cc8", ((0.18, 0.4), (0.3, 0.7), (0.5, 0.88), (0.7, 0.7), (0.82, 0.4)), g=0.34, n=4), halo("8a2cf0", 1), foudre("e06aff", ((0.35, 0.6), (0.65, 0.6)), g=0.45, n=2.4, img="EclairRare2Grands", grille=2), rayons("ffd24a", ((0.35, 0.75), (0.65, 0.75)), g=0.55, n=1, a=0.9), eclats("fff4c0", 5, 0.22), grains("ffd84a", "ffa01f", n=10, g=0.045, haut=0.4)],
}


def zones(t):
    """Pour voir.py : la place du joueur, entre les poids, et ce que les effets peuvent couvrir (x0, x1, y0, y1)."""
    x0, x1, y0, y1, _, _ = cadre(t)
    m = MARGE * taille(t)
    return dict(joueur=[(-x0, x0, -99, 99)], poids=[(a - m, b + m, y0 - m, y1 + HAUTEUR * taille(t)) for a, b in ((x0, x1), (-x1, -x0))])


def emetteurs(couches):
    """{point: [émetteurs]} au format des .model.json de Rojo."""
    points = {}
    for place, c in couches:
        e = figures.E(**c)
        e["properties"]["Enabled"] = True
        points.setdefault(place, []).append(e)
    return points


def ecrire(theme, paliers, bon, attache="Grip"):
    """Rojo change le .rbxm en texte, on y range les effets ({palier: couches}) sous `attache`, puis il le rechange en .rbxm.
    bon(palier, x, y, z) : cette place est-elle sur le matériel ?"""
    cible = os.path.abspath(os.path.join(RACINE, "assets", "Training", theme + ".rbxm"))
    modele = {"className": "Folder", "children": [
        {"name": f"T{t}", "className": "Folder", "children": [
            {"name": "Fx", "className": "Attachment", "properties": {"CFrame": {"CFrame": {"position": list(p), "orientation": [[1, 0, 0], [0, 1, 0], [0, 0, 1]]}}}, "children": es} for p, es in emetteurs(c).items()]} for t, c in sorted(paliers.items())]}
    with tempfile.TemporaryDirectory() as d:
        def rojo(entree, sortie):
            projet = os.path.join(d, "x.project.json")
            json.dump({"name": theme, "tree": {"$path": entree}}, open(projet, "w"))
            subprocess.run(["rojo", "build", projet, "-o", sortie], check=True, capture_output=True)
        json.dump(modele, open(os.path.join(d, "Fx.model.json"), "w"))
        rojo("Fx.model.json", os.path.join(d, "fx.rbxmx"))
        rojo(cible, os.path.join(d, "avant.rbxmx"))
        nom = lambda i: next(p.text for p in i.find("Properties") if p.get("name") == "Name")
        fx = {nom(i): i.findall("Item") for i in ET.parse(os.path.join(d, "fx.rbxmx")).getroot().find("Item").findall("Item")}
        arbre = ET.parse(os.path.join(d, "avant.rbxmx"))
        for modele in arbre.getroot().find("Item").findall("Item"):
            grip = next(i for i in modele.iter("Item") if nom(i) == attache)
            for i in [i for i in grip.findall("Item") if nom(i) == "Fx"]:  # relançable
                grip.remove(i)
            for i in fx.get(nom(modele), []):
                for j in i.iter("Item"):
                    j.set("referent", "fx" + j.get("referent"))
                grip.append(i)
        arbre.write(os.path.join(d, "neuf.rbxmx"), encoding="utf-8")
        rojo("neuf.rbxmx", cible)
        # Relu depuis le vrai fichier : Rojo ignore sans rien dire une propriété qu'il ne connaît pas (Position), et tout partait du joueur
        rojo(cible, os.path.join(d, "relu.rbxmx"))
        n = 0
        for modele in ET.parse(os.path.join(d, "relu.rbxmx")).getroot().find("Item").findall("Item"):
            for i in modele.iter("Item"):
                if i.get("class") == "Attachment" and nom(i) == "Fx":
                    q = [i.find(f"Properties/CoordinateFrame/{a}") for a in "XYZ"]
                    assert None not in q and bon(int(nom(modele)[1:]), *(float(a.text) for a in q)), f"{nom(modele)} : un effet n'est pas à sa place"
                    n += 1
        assert n == sum(len(emetteurs(c)) for c in paliers.values()), "il manque des effets dans le fichier"
    print(f"{cible} : {n} points d'effets, {os.path.getsize(cible) // 1024} Ko")


def bilan(paliers):
    assert sorted(paliers) == list(range(10, 60)), "il manque des paliers"
    pire = [0, 0]
    for t, c in paliers.items():
        n, p = len(c), sum(k["rate"] * sum(k["vie"]) / 2 for _, k in c)
        pire = [max(pire[0], n), max(pire[1], p)]
        assert n <= 24 and p <= 130, f"T{t} trop lourd : {n} émetteurs, {p:.0f} particules"
    print(f"{len(paliers)} paliers, au plus {pire[0]} émetteurs et {pire[1]:.0f} particules à la fois")


if __name__ == "__main__":
    tout = {t: couches(t) for t in EFFETS}
    bilan(tout)
    ecrire("Sport", tout, lambda t, x, y, z: abs(x) > cadre(t)[0])
