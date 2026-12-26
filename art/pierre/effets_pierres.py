"""Pose les effets des pierres 11 à 60 de Forest (#224) dans assets/Training/Forest.rbxm, avec les recettes et l'écriture du Stade
(art/haltere/effets_halteres.py). Usage : python art/pierre/effets_pierres.py      Aperçu : python art/haltere/voir.py --pierres …
DA : chaque effet naît d'un détail sculpté (mousse, chapeau, rune, cristal, cascade, feuillage), de plus en plus riche. Règles de BBCypher
(26/12/2026) : rien sur les 10 premières, et rien sur le joueur, qui a déjà son aura : `tenir` arrête tout à BAS studs au-dessus de son dos.
Une place est un nom de LIEUX ou (fx, fy) : un point de la surface côté caméra (0 = gauche ou bas du cadre, 1 = droite ou haut).
Tailles et vitesses en parts de la taille de la pierre."""
import json
import math
import os
import sys

ICI = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(ICI, "..", "haltere"))
import effets_halteres as h  # noqa: E402
from effets_halteres import C, NET, TOUT, bouffees, braises, brume, eclats, flammes, foudre, grains, halo, jet, onde, rayons, tombe, vent  # noqa: E402

RACINE, IMAGES = h.RACINE, h.IMAGES
FORMES = {int(i): f for i, f in json.load(open(os.path.join(ICI, "lieux.json"), encoding="utf-8")).items()}
BAS = 4.5  # studs au-dessus du dos du joueur : la place de son aura
MARGE, HAUTEUR = 0.08, 0.15  # ce qu'un effet peut dépasser de la pierre, sur les côtés et au-dessus


def forme(t):
    """(numéro de la forme, agrandissement), comme blender/entrainement.py."""
    texte = open(os.path.join(RACINE, "blender", "entrainement.luau"), encoding="utf-8").read()
    ligne = texte[texte.index(f"\t[{t}] = {{ ") :].split("{ ", 1)[1].split(", ")
    return int(ligne[0]), float(ligne[1])


ECHELLE = {t: forme(t) for t in range(10, 60)}


def cadre(t):
    i, k = ECHELLE[t]
    return [q * k for q in FORMES[i]["cadre"]]


def taille(t):
    x0, x1, y0, y1, _, _ = cadre(t)
    return math.sqrt((x1 - x0) * (y1 - y0))


def lieu(i, nom):
    """Points d'un détail de la forme i, en studs avant agrandissement."""
    f = FORMES[i]
    if isinstance(nom, tuple):
        x0, x1, y0, y1, _, _ = f["cadre"]
        n = len(f["face"]) - 1
        d, a, b = min((math.hypot(a / n - nom[0], b / n - nom[1]), a, b) for b in range(n + 1) for a in range(n + 1) if f["face"][b][a] is not None)
        assert d < 0.06, f"forme {i} : pas de pierre en {nom}"
        return [(x0 + a / n * (x1 - x0), y0 + b / n * (y1 - y0), f["face"][b][a])]
    haut = f["cadre"][3]
    lumiere = f.get("Rune", []) + f.get("Gem", []) + f.get("Water", [])
    petit = lambda b: b[3] - b[2] < 11
    b = {
        "chapeaux": lambda: f["Cap"],
        "runes": lambda: f.get("Rune") or [b for b in lumiere if b[3] < 0.4 * haut and petit(b)],
        "cristaux": lambda: [b for b in f["Gem"] if b[3] > 0.4 * haut],
        "cascades": lambda: [b for b in f["Water"] if b[3] - b[2] > 30],
        "bois": lambda: [b for b in f["Water"] if b[2] > 0.8 * haut],
        "lueurs": lambda: sorted((b for b in f["Water"] if b[2] > 0.5 * haut and petit(b)), key=lambda b: -b[5])[:5],  # les plus proches
        "arbres": lambda: [b for b in f["Leaf"] if b[3] - b[2] < 15 and b[5] > 0],
    }[nom.split(".")[0]]()
    assert b, f"forme {i} : pas de {nom}"
    y = {"haut": lambda b: b[3], "bas": lambda b: b[2] + (0.14 * (b[3] - b[2]) if b[3] - b[2] > 30 else 0), "": lambda b: (b[2] + b[3]) / 2}[nom.partition(".")[2]]
    return [((b[0] + b[1]) / 2, y(b), b[5]) for b in b]


def couches(t):
    """Les couches du palier t en studs : [(x, y, z), réglages pour E]."""
    (i, k), s, out = ECHELLE[t], taille(t), []
    for c in EFFETS[t]:
        c = dict(c)
        c.pop("part")
        ou, r = c.pop("ou"), c.pop("r") * s
        ou = [ou] if isinstance(ou, str) or isinstance(ou[0], float) else ou
        c["z"] = round(c["z"] * 0.1 * s, 3)  # avancé vers la caméra : la pierre bombe devant
        c["taille"] = tuple((p[0], *(round(v * s, 3) for v in p[1:])) for p in c["taille"])
        c["vit"] = tuple(round(v * s, 3) for v in c.get("vit", (0, 0)))
        c["acc"] = round(c.get("acc", 0) * s, 3)
        if r:  # lancées très vite et freinées net : on ne les voit qu'une fois éparpillées
            c.update(vit=(round(1.5 * r, 3), round(8.3 * r, 3)), drag=12, etal=TOUT)
        if c["vit"][1] == 0:
            c["vit"] = (0.001, 0.001)
        c.setdefault("vers", "Top")
        for p in (p for nom in ou for p in lieu(i, nom)):
            p = tuple(round(q * k, 3) for q in p)
            out.append((p, tenir(c, *p[:2], t)))
    return out


def tenir(c, x, y, t):
    """La même couche, réduite pour rester sur la pierre et au-dessus du joueur : d'abord sa taille, puis ce que ses particules parcourent."""
    x0, x1, _, y1, _, _ = cadre(t)
    s, etal, frein, vie = taille(t), c.get("etal", 0), c.get("drag", 0) * math.log(2), c["vie"][1]
    cote, bas, haut = min(x - x0, x1 - x) + MARGE * s, y - BAS, y1 + HAUTEUR * s - y
    assert min(cote, bas, haut) > 0, f"T{t} {c['nom']} : ({x}, {y}) est chez le joueur ou hors de la pierre"
    rayon = max(v[1] + (v[2] if len(v) > 2 else 0) for v in c["taille"]) * h.VISIBLE.get(c["img"], 0.64)
    f = min(1, 0.9 * min(cote, bas, haut) / rayon)
    c, rayon = dict(c, taille=tuple((v[0], *(round(q * f, 3) for q in v[1:])) for v in c["taille"])), rayon * f
    trajet = c["vit"][1] * ((1 - math.exp(-frein * vie)) / frein if frein else vie)
    partout, chute = etal >= 60 or c["vers"] == "Back", c["acc"] * vie * vie / 2
    large = trajet * (1 if etal >= 90 else math.sin(math.radians(etal)))
    descend, monte = (large if partout else 0) + max(0, -chute), (large if c["vers"] == "Back" else trajet) + max(0, chute)
    f = min((1, *((q - rayon) / d for q, d in ((cote, large), (bas, descend), (haut, monte)) if d > 0.01)))
    return dict(c, vit=tuple(max(round(v * f, 3), 0.001) for v in c["vit"]), acc=round(c["acc"] * f, 3))


def zones(t):
    x0, x1, _, y1, _, _ = cadre(t)
    s = taille(t)
    return dict(joueur=[(-5, 5, -9, BAS)], poids=[(x0 - MARGE * s, x1 + MARGE * s, BAS, y1 + HAUTEUR * s)])


# --- Recettes, en plus de celles du Stade -----------------------------------------------------------------------------
DEVANT = dict(z=1, vers="Back")


def chute(c, ou, c2=None, g=0.03, n=0.5, img="PetaleRare1", nom="Feuilles", **k):
    """Feuilles, pétales ou flocons qui se détachent vers la caméra et tombent devant la pierre."""
    return tombe(img, c, ou, g=g, n=n, c2=c2, nom=nom, vie=(2.6, 3.8), **k) | DEVANT | dict(vit=(0.03, 0.12), etal=75, acc=-0.07)


def lueur(c, ou, a=0.6, g=0.08):
    return halo(c, a, g, ou) | dict(z=1, le=0.25)


def pouls(c, ou, g=0.1, periode=1.1):
    """Lueur qui bat comme un cœur."""
    return C("Pouls", "Halo", ou, z=1, rate=round(1 / periode, 3), vie=(periode * 0.8,) * 2, taille=((0, g * 0.6), (0.15, g), (0.35, g * 0.75), (0.5, g * 1.05), (1, g * 0.7)), transp=((0, 1), (0.12, 0.1), (0.35, 0.5), (0.5, 0.1), (1, 1)), c=c, br=1.1, le=0.2, suit=True)


def gouttes(c, ou, g=0.018, n=0.8, c2=None, chute=0.35):
    """Gouttes qui perlent et tombent."""
    return C("Gouttes", "Etincelle1", ou, z=1, rate=n, vie=(0.8, 1.3), taille=((0, 0), (0.2, g * 1.5), (1, g)), transp=NET, c=c, c2=c2, br=1.3, le=0.15, vit=(0.01, 0.04), etal=70, vers="Back", acc=-chute)


def lucioles(c, ou, g=0.03, n=0.6, br=1.15, le=0.2):
    """Petites lumières qui flânent et clignotent."""
    return C("Lucioles", "Halo", ou, z=1, rate=n, vie=(2, 3.4), taille=((0, g), (1, g)), transp=((0, 1), (0.15, 0), (0.35, 0.75), (0.55, 0), (0.8, 0.6), (1, 1)), c=c, br=br, le=le, vit=(0.02, 0.07), etal=70, vers="Back", acc=0.012)


def spores(c, ou, c2=None, g=0.016, n=1.5, monte=0.06):
    return grains(c, c2, n=n, g=g, haut=monte, ou=ou, r=0.05, vie=(1.4, 2.4))


def nuees(c, ou, c2=None, g=0.045, n=0.5, haut=0.08, etal=35, **k):
    """Petits nuages de dessin animé."""
    return bouffees(c, ou, g=g, n=n, haut=haut, etal=etal, z=1, c2=c2, **k)


def nappe(c, ou, c2=None, g=0.17, n=0.5, a=0.5, monte=0.01, nom="Nappe"):
    """Brume qui s'étire devant la pierre."""
    return brume(c, ou, g=g, n=n, a=a, monte=monte, z=1, nom=nom, c2=c2)


def reflets(c, ou, n=0.8, g=0.08, r=0.04):
    return eclats(c, n, g, r, ou)


def feux(c, c2, ou, g=0.07, n=3, haut=0.08, nom="Flammes"):
    return flammes(c, c2, ou, g=g, n=n, z=1, haut=haut, nom=nom)


def eclairs(c, ou, g=0.12, n=1.2, img="EclairRare2Planche", grille=4, nom="Foudre"):
    return foudre(c, ou, g=g, n=n, img=img, grille=grille, nom=nom)


def ecume(c="f4fdff", c2="bfeaf8", n=2.2, g=0.032):
    """Au pied des cascades."""
    return nuees(c, "cascades.bas", c2, g=g, n=n, haut=0.05, etal=70, vie=(0.6, 1), nom="Ecume") | dict(vers="Back")


def colonnes(c, ou, g=0.3, n=0.6, a=0.7, nom="Colonnes"):
    """Rais de lumière côte à côte, comme une aurore."""
    return rayons(c, ou, g, n, a) | dict(nom=nom, z=2, vie=(1.8, 2.8))


MOUSSE = ((0.35, 0.86), (0.5, 0.9), (0.62, 0.84))  # le chapeau de mousse des 11 à 20
BORDS = ((0.3, 0.74), (0.45, 0.7), (0.62, 0.7), (0.75, 0.66))  # d'où ça goutte
FACE = ((0.25, 0.55), (0.5, 0.42), (0.75, 0.55), (0.4, 0.7), (0.65, 0.72))
CIME = ((0.2, 0.86), (0.4, 0.92), (0.6, 0.92), (0.8, 0.86))  # sous et devant le grand feuillage
LISIERE = ((0.18, 0.76), (0.35, 0.74), (0.65, 0.74), (0.82, 0.76))

EFFETS = {  # les 10 premières restent nues, à la demande de BBCypher
    # Mousses : ce qui pousse dessus tombe ou s'envole
    10: [chute("b9ef62", MOUSSE, "7fb83a", g=0.062, n=0.7), spores("eaffa0", MOUSSE, "a4d850", g=0.022, n=1.4)],
    11: [gouttes("c8f4ff", BORDS, g=0.028, n=1.1, c2="6cc8f0"), nappe("9be07c", MOUSSE, g=0.2, n=0.5, a=0.5), spores("d8ffc0", MOUSSE, "7cc860", g=0.018, n=0.8)],
    12: [nuees("f2e27a", MOUSSE, "c9b84a", g=0.085, n=0.7, haut=0.12), spores("fff2a0", MOUSSE, "d8c04a", g=0.022, n=2.6)],
    13: [lucioles("b8ff4a", FACE + ((0.5, 0.88),), g=0.055, n=0.6), chute("4fae5e", MOUSSE, g=0.055, n=0.45)],
    14: [chute("d796ea", MOUSSE + BORDS[1:3], "a565b5", g=0.046, n=1, nom="Bruyere"), spores("f6dcff", MOUSSE, "c88ae0", g=0.02, n=1.8)],
    15: [chute("f08a2e", MOUSSE, "b8481c", g=0.066, n=1), chute("f6c23a", BORDS, g=0.055, n=0.5, nom="Dorees")],
    16: [chute("e8402e", MOUSSE + BORDS, "9c1c20", g=0.062, n=0.65), vent("ffd8cc", 0.2, 0.4, 1.2, z=1, ou=((0.42, 0.62), (0.62, 0.5)))],
    17: [chute("ffb4d4", MOUSSE + BORDS, g=0.055, n=0.8, nom="Petales"), reflets("fff0f8", MOUSSE, 0.8, 0.09), nappe("ff9ccc", ((0.42, 0.86), (0.6, 0.84)), g=0.22, n=0.5, a=0.5)],
    18: [reflets("e2fff8", MOUSSE + BORDS + FACE[:2], 1, 0.11, 0.07), gouttes("8ff4dc", BORDS, g=0.03, n=1.2, c2="4fd0c0"), lueur("8ff0d4", ((0.5, 0.86),), 0.5, 0.26)],
    19: [chute("ffffff", MOUSSE + BORDS, img="Flocon2", grille=2, g=0.052, n=0.7, br=1.4, nom="Flocons"), nappe("e8f8ff", BORDS, g=0.2, n=0.5, a=0.6, monte=-0.03), reflets("ffffff", MOUSSE + BORDS[1:3], 0.9, 0.1, 0.07)],
    # Champignons : chaque chapeau lâche ses spores
    20: [nuees("e4c89c", "chapeaux.haut", "b08a5c", g=0.05, n=0.5), spores("f4e0b8", "chapeaux.haut", "b98a54", n=1.4)],
    21: [spores("ffe27a", "chapeaux", "f0a02e", g=0.018, n=2.6, monte=-0.06), lueur("ffb63a", "chapeaux", 0.5, 0.1)],
    22: [spores("ffffff", "chapeaux.haut", "ffd0cc", g=0.021, n=2.2, monte=0.09), nuees("ff8f86", "chapeaux.haut", "c4302b", g=0.045, n=0.45)],
    23: [nappe("8f84ff", "chapeaux", "5a4fc0", g=0.11, n=0.5, a=0.8), spores("d8d2ff", "chapeaux.haut", "8a7cf0", g=0.019, n=1.8), lueur("7a6cf0", "chapeaux", 0.5, 0.1)],
    24: [nuees("9a8a64", "chapeaux.haut", "4e3f2c", g=0.06, n=0.7, haut=0.11), spores("e4dc94", "chapeaux", "9a9a42", g=0.015, n=1.6)],
    25: [C("Bulles", "Etincelle1", "chapeaux.haut", z=1, rate=1.6, vie=(1, 1.7), taille=((0, 0.01), (0.8, 0.03, 0.012), (0.92, 0.045), (1, 0)), transp=NET, c="ffb09a", c2="ff6f5a", br=1.3, le=0.2, vit=(0.06, 0.13), etal=25), reflets("ffe8e0", "chapeaux.haut", 0.25, 0.05), lueur("ff7a5c", "chapeaux", 0.4, 0.08)],
    26: [gouttes("20202c", "chapeaux.bas", g=0.026, n=1.3, chute=0.45) | dict(br=1, le=0), C("Taches", "EncreTaches1", "chapeaux.haut", z=1, rate=0.7, vie=(0.4, 0.6), taille=((0, 0.025), (0.3, 0.065, 0.02), (1, 0.07)), transp=NET, c="16161f", rot=(-TOUT, TOUT), grille=4, fixe=True), nappe("2a2a3c", "chapeaux.bas", g=0.09, n=0.45, a=0.6)],
    27: [feux("d8ffb8", "36c46a", "chapeaux.haut", g=0.06, n=2.6, nom="Follets"), lueur("6dff8e", "chapeaux", 0.5, 0.09), lucioles("7dff96", FACE, g=0.03, n=0.7)],
    28: [rayons("d4ecff", "chapeaux.haut", 0.16, 0.55, 0.85) | dict(z=1), lueur("8accff", "chapeaux", 0.6, 0.1), reflets("ffffff", "chapeaux.haut", 0.35, 0.06), nappe("8fb4ff", ((0.3, 0.5), (0.65, 0.48)), g=0.2, n=0.5, a=0.5)],
    29: [feux("ffc65a", "ff5a14", "chapeaux.haut", g=0.055, n=2.6), braises(n=1.4, ou="chapeaux.haut", g=0.014, haut=0.12), lueur("ff7a24", "chapeaux", 0.5, 0.09)],
    # Runes : elles s'allument
    30: [nuees("fbfbf4", "runes", "d8d8ce", g=0.055, n=0.6, haut=0.04, etal=80), spores("ffffff", "runes", "e4e4da", g=0.014, n=2, monte=-0.06)],
    31: [nappe("e09a48", "runes", "b0682a", g=0.09, n=0.5, a=0.65), spores("ffc078", "runes", "c4742c", g=0.015, n=2, monte=-0.05), lueur("e08a34", "runes", 0.35, 0.08)],
    32: [onde("a4deff", 1.7, 0.02, 0.1, z=1, ou="runes", br=1.4), gouttes("8fd6ff", "runes.bas", g=0.019, n=1.4, c2="3a9cf0"), lueur("3aa8ff", "runes", 0.6, 0.09)],
    33: [gouttes("b8ff7a", "runes.bas", g=0.019, n=0.9, c2="5fd83a", chute=0.14), lueur("7dff4a", "runes", 0.6, 0.09), chute("9be05a", ((0.4, 0.86), (0.6, 0.86)), g=0.034, n=1)],
    34: [pouls("ffb83a", "runes", 0.09, 1.9), C("Ambre", "GemmeRoyale1", "runes", z=1, rate=0.5, vie=(1.8, 2.6), taille=((0, 0), (0.3, 0.034, 0.008), (0.7, 0.034, 0.008), (1, 0)), transp=((0, 0), (1, 0)), c="ffc04a", br=1.4, le=0.2, vit=(0.03, 0.07), etal=20, rot=(-12, 12)), spores("ffe09a", "runes", "ffa02e", n=1.8)],
    35: [pouls("ff2a2a", "runes", 0.11, 0.95), gouttes("e02028", "runes.bas", g=0.021, n=1.4, c2="8e0c18", chute=0.25), nappe("7a0f1a", "runes", g=0.1, n=0.4, a=0.5)],
    36: [nappe("dfe6ff", ((0.2, 0.3), (0.4, 0.42), (0.62, 0.36), (0.8, 0.48), (0.5, 0.66)), g=0.2, n=0.5, a=0.6), lueur("d0dcff", "runes", 0.6, 0.09), spores("ffffff", "runes", "b8c8f0", n=0.9)],
    37: [eclairs("fff27a", "runes", 0.15, 2.4), eclairs("fffbd0", ((0.4, 0.62), (0.65, 0.7)), 0.3, 1.6, "EclairRare2Grands", 2, "Grands"), nuees("5c6888", ((0.24, 0.84), (0.38, 0.92), (0.5, 0.95), (0.62, 0.9), (0.74, 0.82)), "333c58", g=0.12, n=0.9, haut=0.03, vie=(1.4, 2)), lueur("ffe85a", "runes", 0.6, 0.1)],
    38: [reflets("e8d4ff", FACE + ((0.5, 0.86), (0.3, 0.32)), 1.3, 0.08, 0.09), nappe("5a3ac0", FACE[:4], "2c1c70", g=0.18, n=0.45, a=0.7), lueur("a46cff", "runes", 0.65, 0.1)],
    39: [C("Cercle", "CercleAnneau1", ((0.5, 0.55),), z=3, rate=0.25, vie=(4.6, 4.6), taille=((0, 0.31), (1, 0.31)), transp=((0, 1), (0.109, 0.1), (0.891, 0.1), (1, 1)), c="5fffd8", br=1.3, le=0.2, rs=(22, 22), suit=True), pouls("4dffd2", "runes", 0.11, 1.8), rayons("a8ffe8", "runes.haut", 0.13, 0.5, 0.8) | dict(z=1), spores("d8fff4", "runes", "3fe0b8", n=1.6)],
    # Cristaux : chaque pierre précieuse brille à sa façon
    40: [reflets("ffffff", ("cristaux", "cristaux.haut"), 1.2, 0.1, 0.05), lueur("dfe8ff", ("cristaux", "runes"), 0.55, 0.12), spores("ffffff", "cristaux", "c8d8ff", n=1.4)],
    41: [rayons("ffe05a", "cristaux.haut", 0.24, 0.9, 0.95) | dict(z=1), reflets("fff8c0", "cristaux", 1.1, 0.085), lueur("ffd03a", ("cristaux", "runes"), 0.6, 0.12)],
    42: [C("Gouttes d'ambre", "GemmeRoyale1", "cristaux.haut", z=1, rate=0.8, vie=(2, 3), taille=((0, 0), (0.25, 0.036, 0.01), (0.75, 0.036, 0.01), (1, 0)), transp=((0, 0), (1, 0)), c="ffae3a", br=1.4, le=0.2, vit=(0.03, 0.07), etal=30, rot=(-12, 12)), lueur("ff9a2e", ("cristaux", "runes"), 0.55, 0.11), spores("ffe0a0", "cristaux", "ff9a2e", n=2)],
    43: [pouls("ff2f4e", ("cristaux", "runes"), 0.13, 0.95), reflets("ffd0d8", "cristaux.haut", 1, 0.08), spores("ff8a9a", "cristaux", "d81f3a", n=2.4)],
    44: [chute("ff9ccc", "arbres", g=0.034, n=0.9, nom="Petales"), chute("ffd4ea", "cristaux.haut", g=0.028, n=0.5, nom="Clairs"), reflets("fff0fa", "cristaux", 1.2, 0.09), lueur("ff8fcc", ("cristaux", "runes"), 0.55, 0.12)],
    45: [nappe("a050ff", "cristaux", "6a28d0", g=0.17, n=0.7, a=0.85), reflets("f0dcff", ("cristaux", "cristaux.haut"), 0.9, 0.09), lueur("a45bff", ("cristaux", "runes"), 0.65, 0.13)],
    46: [C("Pousses", "CristalBrise1", ((0.4, 0.44), (0.72, 0.4), (0.28, 0.5)), z=2, rate=0.4, vie=(1.5, 1.8), taille=((0, 0.085), (1, 0.085)), transp=((0, 0), (1, 0)), c="b8ccff", br=1.3, le=0.1, grille=4, suit=True, debout=True), reflets("e0ebff", "cristaux.haut", 1, 0.085), lueur("4a7bff", ("cristaux", "runes"), 0.65, 0.12), spores("c0d4ff", "cristaux", "3f6cf0", n=1.8)],
    47: [onde("8ffff4", 1.6, 0.03, 0.15, z=1, ou="cristaux", br=1.4), vent("c0fffa", 0.13, 0.7, 1.4, z=1, ou="cristaux"), reflets("e8fffd", "cristaux.haut", 0.9, 0.08), lueur("35e0d8", ("cristaux", "runes"), 0.5, 0.11)],
    48: [C("Gemmes", "GemmeRoyale1", ("cristaux", "cristaux.haut"), z=1, rate=0.4, vie=(1.6, 2.4), taille=((0, 0), (0.3, 0.042, 0.01), (0.7, 0.042, 0.01), (1, 0)), transp=((0, 0), (1, 0)), c="5dffa4", br=1.4, le=0.2, vit=(0.04, 0.09), etal=25, rot=(-10, 10)), lucioles("5dff9c", FACE[:3], g=0.028, n=0.8), reflets("dcffea", "cristaux", 1, 0.09), lueur("2fe07a", ("cristaux", "runes"), 0.6, 0.12)],
    49: [lucioles("ff8ad4", ("cristaux", "runes"), g=0.055, n=0.6, le=0), lucioles("5ad0ff", ("cristaux.haut", (0.5, 0.45)), g=0.055, n=0.6, le=0), nappe("ff8ad8", ((0.35, 0.45), (0.7, 0.4)), "6ad0ff", g=0.2, n=0.7, a=0.7), reflets("ffb0e4", "cristaux", 0.8, 0.09), lueur("c77dff", "cristaux", 0.55, 0.13)],
    # Montagnes : la cascade éclabousse, le bois du cerf-esprit luit, et chacune a son temps
    50: [ecume(), gouttes("c8fff4", "cascades.bas", g=0.014, n=6, chute=0.2), lueur("7ef5e0", "bois", 0.7, 0.13), lucioles("b4ff5a", FACE + ((0.3, 0.72),), g=0.026, n=0.8), reflets("ffffff", "bois.haut", 0.9, 0.08), chute("7fc85a", "arbres", g=0.026, n=0.4)],
    51: [chute("f08a2e", "arbres", "b8481c", g=0.033, n=1), chute("f6c23a", ((0.28, 0.6), (0.5, 0.72), (0.7, 0.62)), g=0.03, n=1.1, nom="Dorees"), ecume(), lueur("7ef5e0", "bois", 0.7, 0.13), vent("ffe0c0", 0.16, 0.4, 1.2, z=1, ou=((0.35, 0.55), (0.65, 0.6)))],
    52: [chute("ff9ccc", "arbres", g=0.033, n=1.3, nom="Petales"), chute("ffe0ee", ((0.28, 0.6), (0.5, 0.72), (0.7, 0.62)), g=0.03, n=1.5, nom="Clairs"), ecume(), lueur("ff9ad4", "bois", 0.7, 0.14), reflets("fff4fa", "bois.haut", 1, 0.08), nappe("ffb0d8", ((0.3, 0.55), (0.7, 0.55)), g=0.18, n=0.45, a=0.45)],
    53: [chute("ffffff", ((0.3, 0.8), (0.5, 0.82), (0.7, 0.8), (0.2, 0.55), (0.8, 0.55)), img="Flocon2", grille=2, g=0.044, n=1.6, br=1.4, nom="Flocons"), nappe("eef9ff", ((0.3, 0.6), (0.5, 0.75), (0.7, 0.6)), g=0.17, n=0.5, a=0.65, monte=-0.03), ecume(), lueur("9ad8ff", "bois", 0.75, 0.14), vent("ffffff", 0.18, 0.5, 1.3, z=1, ou=((0.4, 0.7), (0.65, 0.55))), reflets("ffffff", ((0.3, 0.74), (0.7, 0.72)), 1, 0.08, 0.06)],
    54: [nappe("e4ecfa", ((0.12, 0.42), (0.3, 0.36), (0.5, 0.4), (0.7, 0.36), (0.88, 0.42)), g=0.2, n=0.6, a=0.75), nappe("b8c8e0", ((0.3, 0.66), (0.7, 0.66)), g=0.18, n=0.5, a=0.55, nom="Haute"), ecume(), lueur("d4e4ff", "bois", 0.85, 0.16), lucioles("d8e8ff", FACE[:3], g=0.03, n=0.6)],
    # Arbres-monde
    55: [nuees("6a7a9c", CIME + ((0.3, 0.78), (0.7, 0.78)), "39425e", g=0.11, n=0.8, haut=0.03, vie=(1.4, 2.2)), eclairs("fff27a", ((0.28, 0.76), (0.55, 0.82), (0.76, 0.76)), 0.28, 2.4, "EclairRare2Grands", 2), C("Impacts", "FoudreDieu1", ((0.5, 0.62),), z=2, rate=1, vie=(0.3, 0.42), taille=((0, 0.22), (1, 0.22)), transp=((0, 0), (1, 0)), c="fff6b0", br=1.5, le=0.25, grille=4, suit=True, debout=True), lueur("ffe95a", ("lueurs", "runes"), 0.7, 0.06), gouttes("a8c4e8", LISIERE, g=0.012, n=3, chute=0.4)],
    56: [chute("ffd84a", CIME, "e09a1c", g=0.034, n=1.6, br=1.3), chute("fff0a0", LISIERE, "ffc02e", g=0.026, n=0.9, br=1.3, nom="Claires"), rayons("ffe88a", LISIERE, 0.28, 0.7, 0.95) | dict(z=1), reflets("fffbe0", CIME, 1.2, 0.09, 0.08), lueur("ffd24a", "lueurs", 0.8, 0.07)],
    57: [reflets("e4f0ff", CIME + LISIERE[1:3], 1.8, 0.075, 0.1), C("Filantes", "Etoile1", ((0.3, 0.88), (0.62, 0.92)), z=2, rate=0.5, vie=(0.9, 1.2), taille=((0, 0), (0.15, 0.034), (0.8, 0.026), (1, 0)), transp=NET, c="fff6c8", br=1.4, le=0.2, vit=(0.18, 0.3), etal=80, vers="Back", rs=(160, 220), acc=-0.12), lueur("7ac8ff", "lueurs", 0.9, 0.08), nappe("6a4cff", LISIERE, "2c3cb0", g=0.16, n=0.5, a=0.7), lucioles("8fd0ff", FACE[:3], g=0.026, n=0.9)],
    58: [colonnes("ff7ae4", ((0.16, 0.72), (0.4, 0.68), (0.66, 0.68), (0.86, 0.72)), 0.4, 0.9, 1, "Roses"), colonnes("5affd0", ((0.28, 0.7), (0.52, 0.68), (0.76, 0.7)), 0.44, 0.9, 1, "Verts"), chute("e4a0ff", CIME, "a04ce0", g=0.032, n=1.2, nom="Petales"), reflets("fff0ff", CIME, 1.1, 0.085, 0.08), lueur("ff8aec", "lueurs", 0.85, 0.07), nappe("7ae8ff", ((0.35, 0.62), (0.65, 0.62)), "c07aff", g=0.18, n=0.5, a=0.5)],
    # Tout à la fois
    59: [ecume(g=0.045, n=3), onde("c8ffb8", 1.8, 0.04, 0.42, img="OndeChoc1", z=3, ou=((0.5, 0.58),), br=1.6, fort=0) | dict(grille=4, le=0.3), vent("a8ffd8", 0.3, 0.6, 1.6, z=2, ou=((0.5, 0.86),)), lueur("4ae4ff", "cascades", 0.6, 0.15), chute("6ff0b8", ((0.35, 0.87), (0.65, 0.87)), "2fc295", g=0.045, n=3), colonnes("eaffb0", ((0.3, 0.7), (0.5, 0.72), (0.68, 0.7)), 0.36, 1, 1), reflets("f0e0ff", "cristaux", 1.6, 0.1, 0.05), lueur("a86cff", "cristaux", 0.85, 0.14), spores("ffe0b0", "chapeaux.haut", "ff8a5a", n=3.5, g=0.02), lucioles("ffe88a", ((0.25, 0.5), (0.75, 0.52)), g=0.032, n=2.4)],
}


if __name__ == "__main__":
    tout = {t: couches(t) for t in EFFETS}
    h.bilan(tout)
    h.ecrire("Forest", tout, lambda t, x, y, z: y >= BAS)
