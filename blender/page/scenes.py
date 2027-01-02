"""Rend une image de la page du jeu, en couches : blender -b -P scenes.py -- <nom> <dossier> [échelle] [échantillons]
<dossier> contient arenes.json et visage_*.png ; les couches vont dans <dossier>/<nom>/, puis composer.py les assemble."""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import arene as a
import heros as h

NOM, SP, *R = sys.argv[sys.argv.index("--") + 1 :]
K = float(R[0]) if R else 1.0
ECH = int(R[1]) if len(R) > 1 else 64
D = f"{SP}/{NOM}"
os.makedirs(D, exist_ok=True)
a.lire(SP + "/arenes.json")
V = SP + "/visage_"
deg = lambda *x: [math.radians(q) for q in x]


def decor(nom, l, haut, ciel, sol, neon=4, k=1.0):
    a.scene(int(l * K), int(haut * K), ECH)
    a.monter(nom, neon=neon)
    a.lampes(nom, k)
    a.ciel(*ciel)
    a.soleil(*sol)


def suite(G, B):
    """Balles B = {nom: (lieu, d'où elle vient, rayon, thème, sorte, échelle, angles)}, puis toutes les couches."""
    for n, (lieu, _, _, t, s, k, r) in B.items():
        G[n] = [a.balle(t, s, lieu, k, deg(*r), t == "Sport")]
    a.noter(D, {n: b[:3] for n, b in B.items()})
    a.couches(D, G)


SOURIRE, CONTENT, PEUR = (V + n + ".png" for n in ("sourire", "content", "surpris"))
STADE = (("2a4080", "0a1430", 1.0), ((38, 0, -25), 3.2, "fff2dd", 3))
FORET = (("ffc890", "5a86d8", 1.3), ((52, 0, 40), 5.0, "ffd8a0", 3))
NEON = (("5a1ea0", "0a0620", 1.0), ((50, 0, -20), 1.4, "b0a0ff", 4))
COLISEE = (("ffdca0", "4f95ea", 1.2), ((44, 0, 35), 4.6, "ffe6bc", 2))
ENFER = (("b03010", "240806", 1.0), ((40, 0, 20), 1.8, "ffb080", 4))


def stade():
    decor("Sport", 1920, 1080, *STADE, 3, 0.6)
    a.camera((0, -34, 3.2), (0, 0, 13.5), 66, 4)
    p = h.heros(SOURIRE, ((0.75, -0.25, 0.75), (0.35, -0.5, 0.9)), ((-0.9, 0.2, 0.15), (-0.75, -0.45, 0.6)), ((0.35, -0.75, -0.55), (0.15, 0.55, -0.85)), ((-0.35, 0.35, -0.85), (-0.1, 0.95, -0.25)), (12, -14, 6), (-14, 14, -12))
    p.location, p.rotation_euler = (2.7, -22.8, 6.6), deg(0, 24, 8)
    a.spot((9, -33, 13), (3, -23, 7), 1000, "ffe2b0", 4)
    a.spot((-6, -16, 11), (3, -23, 7), 1700, "ffb03a", 3)
    a.spot((11, -16, 6), (3, -23, 7), 1600, "ff8a20", 3)
    suite({"heros": [p]}, {
        "avant": ((-3.9, -26.2, 3.5), (24, 0, 3.0), 1.5, "Sport", "Rolling", 0.92, (20, 35, 15)),
        "milieu": ((13.4, -12.0, 14.6), (40, 14, 12), 1.5, "Sport", "Normal", 1.0, (20, 35, 15)),
        "loin": ((-9.5, -4, 7.2), (-40, 30, 5), 1.5, "Sport", "Normal", 1.0, (60, 15, 15)),
    })


def icone():
    decor("Neon", 1024, 1024, *NEON, 5, 1.0)
    a.camera((0, -20, 6.2), (0, 0, 6.95), 31, -5)
    p = h.heros(SOURIRE, ((0.7, 0.1, 0.8), (0.5, -0.5, 0.75)), ((-0.85, 0.35, -0.2), (-0.8, -0.5, 0.1)), ((0.3, -0.6, -0.8), (0.1, 0.5, -0.9)), ((-0.4, 0.3, -0.85), (-0.1, 0.8, -0.6)), (-4, 10, 0), (-6, -16, 8))
    p.location, p.rotation_euler = (-0.05, -11.6, 5.35), deg(0, 20, 8)
    a.spot((5, -20, 11), (0.7, -11.6, 7), 520, "fff0d8", 4)
    a.spot((-6, -7, 9), (0.7, -11.6, 7), 1200, "ffb03a", 3)
    a.spot((8, -7, 6), (0.7, -11.6, 7), 1200, "ff8a20", 3)
    suite({"heros": [p]}, {
        "avant": ((-1.0, -14.0, 5.52), (-9, -11, 3.4), 0.78, "Gladiator", "Normal", 0.44, (15, 25, 30)),
    })


def roi():
    decor("Inferno", 1920, 1080, *ENFER, 2.4, 1.0)
    a.camera((0, -33.5, 5.6), (0, -6, 5.9), 62, 0)
    p = h.heros(SOURIRE, ((0.55, -0.05, 0.85), (0.12, -0.1, 1)), ((-0.75, 0.15, -0.65), (0.55, -0.75, -0.25)), ((0.28, -0.12, -1), (0.12, 0.08, -1)), ((-0.32, 0.1, -1), (-0.14, 0.1, -1)), (-4, 8, 0), (2, 6, 5), roi=True)
    p.location, p.rotation_euler = (3.9, -20.4, 3.62), deg(0, 0, -14)
    a.spot((8, -29, 11), (3.3, -20.6, 5), 850, "ffe8c8", 4)
    a.spot((-4, -14, 11), (3.3, -20.6, 6), 1700, "ffb03a", 3)
    a.spot((11, -14, 7), (3.3, -20.6, 6), 1700, "ff5a20", 3)
    suite({"heros": [p]}, {
        "b1": ((-8.6, -14, 2.6), (-20, 34, 5), 2.0, "Inferno", "Big", 1.0, (20, 35, 15)),
        "b2": ((10.2, -13, 9.4), (34, 24, 6), 1.5, "Inferno", "Normal", 1.0, (90, 0, 60)),
        "b3": ((-3.4, 2, 6.2), (-12, 52, 5), 1.5, "Inferno", "Rolling", 1.0, (20, 35, 15)),
    })


def cartes():
    decor("Neon", 1920, 1080, *NEON, 5, 1.0)
    a.camera((0, -31, 4.6), (0, 0, 7.4), 60, 0)
    p = h.heros(CONTENT, ((0.95, -0.35, 0.35), (0.85, -0.3, 0.75)), ((-0.8, 0.05, -0.55), (-0.6, -0.7, 0.2)), ((0.25, -0.1, -1), (0.1, 0.1, -1)), ((-0.35, 0.05, -1), (-0.15, 0.2, -1)), (0, 22, 0), (0, 4, 6))
    p.location, p.rotation_euler = (-3.5, -20.0, 3.3), deg(0, 0, 14)
    a.spot((-9, -29, 11), (-3.9, -20.4, 5), 750, "fff0e0", 4)
    a.spot((2, -17, 9), (-3.9, -20.4, 6), 1500, "ffb03a", 3)
    a.spot((-13, -15, 8), (-3.9, -20.4, 6), 1500, "b060ff", 3)
    a.spot((3.5, -23, 6), (3.5, -20, 0), 500, "ffc060", 5)
    suite({"heros": [p]}, {})


POSES = {
    "Sport": (((0.8, -0.2, 0.6), (0.4, -0.5, 0.9)), ((-0.9, 0.2, 0.15), (-0.75, -0.45, 0.6)), ((0.35, -0.75, -0.55), (0.15, 0.55, -0.85)), ((-0.35, 0.35, -0.85), (-0.1, 0.95, -0.25)), (12, -10, 4), (-12, 8, -8)),
    "Forest": (((0.5, 0.1, 0.9), (0.1, -0.2, 1)), ((-0.5, 0.1, 0.9), (-0.1, -0.2, 1)), ((0.45, -0.9, -0.15), (0.2, 0.25, -0.95)), ((-0.45, -0.9, -0.15), (-0.2, 0.25, -0.95)), (6, 0, 0), (-6, 0, 6)),
    "Neon": (((1, 0, 0.15), (1, -0.1, 0.3)), ((-0.6, -0.2, 0.75), (-0.2, -0.3, 1)), ((0.95, -0.15, -0.3), (0.95, 0, -0.35)), ((-0.2, 0, -1), (-0.1, 0.55, -0.8)), (0, 0, -12), (0, 0, 16)),
    "Gladiator": (((0.35, -0.85, 0.1), (-0.1, -0.5, 0.85)), ((-0.5, 0.8, -0.35), (-0.2, 0.0, -1)), ((0.1, -0.95, -0.1), (0.05, 0.25, -0.95)), ((-0.1, 0.8, -0.6), (-0.05, 0.98, 0.1)), (22, 0, 0), (-20, -26, 0)),
    "Inferno": (((0.6, 0.1, 0.8), (0.75, -0.3, 0.6)), ((-0.6, 0.1, 0.8), (-0.75, -0.3, 0.6)), ((0.6, -0.5, -0.6), (0.1, 0.5, -0.85)), ((-0.6, 0.3, -0.7), (-0.3, 0.9, -0.3)), (-8, 0, 0), (4, 0, 0)),
}


def tranche(nom, reglage, ball, cible, tourne, visage, neon=4):
    """Une des cinq bandes de l'image « 5 arènes » : le héros esquive une balle de cette arène."""
    decor(nom, 1060, 1080, *reglage, neon, 0.8)
    a.camera((0, -32, 3.6), cible, 46, 0)
    p = h.heros(visage, *POSES[nom])
    p.location, p.rotation_euler = (0, -20.0, 5.6), deg(*tourne)
    a.spot((5, -30, 12), (0, -20, 6), 800, "fff0d8", 4)
    a.spot((-7, -14, 10), (0, -20, 6), 1100, "ffc060", 3)
    a.spot((7, -14, 7), (0, -20, 6), 1100, "ff9040", 3)
    suite({"heros": [p]}, {"balle": ball})


def a_Sport():
    tranche("Sport", STADE, ((-1.45, -23.4, 2.75), (16, 0, 5), 1.5, "Sport", "Normal", 0.64, (20, 35, 15)), (0, 0, 12.5), (0, 14, 6), SOURIRE, 3)


def a_Forest():
    tranche("Forest", FORET, ((-1.45, -23.4, 2.75), (16, 0, 5), 1.5, "Forest", "Rolling", 0.64, (20, 35, 15)), (0, 0, 13.5), (0, -8, -4), CONTENT)


def a_Neon():
    tranche("Neon", NEON, ((-1.45, -23.4, 2.75), (16, 0, 5), 1.5, "Neon", "Normal", 0.64, (12, 0, 28)), (0, 0, 13), (0, -32, 0), SOURIRE, 5)


def a_Gladiator():
    tranche("Gladiator", COLISEE, ((-1.45, -23.4, 2.75), (16, 0, 5), 1.5, "Gladiator", "Normal", 0.64, (20, 35, 15)), (0, 0, 13), (6, 0, 48), SOURIRE)


def a_Inferno():
    tranche("Inferno", ENFER, ((-1.45, -23.4, 2.75), (16, 0, 5), 2.0, "Inferno", "Big", 0.55, (20, 35, 15)), (0, 0, 13), (0, 146, 0), SOURIRE, 2.4)


# --- Propositions de janvier 2027 : ce qui manquait, un canon, d'autres joueurs, une réaction ---
ROUGE = dict(coul="e8443c", manche="ff8a6a", pantalon="2a2a34", peau="c98a5e", cap="f7f8ff", cheveux="1c1412", dessin=False)
VERT = dict(coul="2fb463", manche="8ae07a", pantalon="3a2f5a", peau="8a5a3c", cap="ffc52e", cheveux="120c0a", dessin=False)
VIOLET = dict(coul="9a4cf0", manche="d09aff", pantalon="2b2f45", peau="ffd7b0", cap="2fd0c0", cheveux="c8862e", dessin=False)
ROSE = dict(coul="ff6fb5", manche="ffc2e0", pantalon="f2f2f8", peau="e0a878", cap="8a3cff", cheveux="6a3a1a", dessin=False)
SAUT = (((0.8, -0.2, 0.6), (0.4, -0.5, 0.9)), ((-0.9, 0.2, 0.15), (-0.75, -0.45, 0.6)), ((0.35, -0.75, -0.55), (0.15, 0.55, -0.85)), ((-0.35, 0.35, -0.85), (-0.1, 0.95, -0.25)))
COURSE = (((0.35, -0.85, -0.1), (-0.1, -0.5, 0.85)), ((-0.5, 0.8, -0.35), (-0.2, 0.0, -1)), ((0.1, -0.95, -0.25), (0.05, 0.25, -0.95)), ((-0.1, 0.7, -0.7), (-0.05, 0.98, 0.1)))
PANIQUE = (((0.55, -0.1, 0.9), (0.25, -0.2, 1)), ((-0.55, -0.1, 0.9), (-0.25, -0.2, 1)), ((0.2, -0.6, -0.75), (0.05, 0.5, -0.85)), ((-0.2, 0.55, -0.8), (-0.05, 0.9, -0.3)))


def allumer(nom, coul, canons):
    """Canons qui vont tirer : leur anneau s'allume, comme en jeu (Config.Balls.WarningTime)."""
    for p in a.DATA["arenas"][nom]:
        if p[0] in [f"Cannons.Cannon{c}.Light" for c in canons]:
            p[4], p[5] = coul, "Neon"


def perso(visage, pose, lieu, tourne, buste=(0, 0, 0), regard=(0, 0, 0), **tenue):
    p = h.heros(visage, *pose, buste, regard, **tenue)
    p.location, p.rotation_euler = lieu, deg(*tourne)
    return p


def eclaire(lieu, cam, k=1.0, c1="ffb03a", c2="ff8a20"):
    """Lumière de face chaude et deux contre-jours, autour d'un personnage."""
    x, y, z = lieu
    a.spot((x + (cam[0] - x) * 0.7 + 4, cam[1] + 1, z + 7), lieu, 700 * k, "fff0d8", 4)
    a.spot((x - 8, y + 6, z + 5), lieu, 1300 * k, c1, 3)
    a.spot((x + 8, y + 6, z + 1), lieu, 1300 * k, c2, 3)


def esquive():
    """Un canon allumé tire ; la balle frôle le héros."""
    allumer("Sport", "ffb020", (1, 2, 3, 4))
    decor("Sport", 1920, 1080, *STADE, 1.6, 0.6)
    cam = (11, 39, 3.0)
    a.camera(cam, (7.2, 57, 5.3), 62, 3)
    p = perso(PEUR, SAUT, (11.7, 50.5, 5.0), (0, 26, -4), (10, -18, 8), (-10, 22, -10))
    eclaire((11.7, 50.5, 5.4), cam)
    a.spot((6, 47, 9), (0, 57, 3), 450, "ffe2b0", 4)
    suite({"heros": [p]}, {
        "avant": ((8.75, 47.2, 3.5), (0, 55.2, 3.1), 1.5, "Sport", "Normal", 0.8, (20, 35, 15)),
    })


def frole():
    """Gros plan : la balle passe au ras du visage."""
    decor("Neon", 1920, 1080, *NEON, 5, 1.0)
    cam = (0, -30, 7.0)
    a.camera(cam, (0, 0, 9.2), 52, -4)
    p = perso(PEUR, (((0.9, -0.2, 0.5), (0.5, -0.6, 0.75)), ((-0.9, 0.1, 0.3), (-0.85, -0.5, 0.4)), *SAUT[2:]), (2.2, -21.6, 5.5), (0, 20, 0), (-14, -6, 6), (-2, -24, -6))
    eclaire((2.3, -21.6, 7.6), cam, 0.8, "ffb03a", "c050ff")
    suite({"heros": [p]}, {
        "avant": ((-1.35, -23.6, 6.75), (-16, 2, 9), 1.9, "Neon", "Big", 0.5, (12, 0, 28)),
        "loin": ((8.2, -8, 11.8), (26, 24, 16), 1.5, "Neon", "Rolling", 1.0, (60, 15, 15)),
    })


def survivre():
    """De dos, face aux canons de l'Inferno : ce que le joueur va vivre."""
    allumer("Inferno", "ff7a1e", range(1, 11))
    decor("Inferno", 1920, 1080, *ENFER, 1.3, 1.6)
    a.camera((0, 22, 6.4), (0, 60, 6.6), 72, 0)
    p = perso(SOURIRE, (((0.85, 0.1, -0.35), (0.6, -0.6, -0.5)), ((-0.85, 0.1, -0.35), (-0.6, -0.6, -0.5)), ((0.45, -0.25, -0.85), (0.1, 0.35, -0.95)), ((-0.45, 0.15, -0.9), (-0.15, 0.3, -0.95))), (0.6, 32, 3.75), (0, 0, 176), (10, 0, 0))
    a.spot((6, 23, 13), (0.6, 32, 5), 900, "ffe0c0", 4)
    for x in (-17, 17):
        a.spot((x * 0.6, 42, 11), (x, 55, 3), 420, "ffc890", 5)
    a.spot((-8, 41, 8), (0.6, 32, 5), 1700, "ffb03a", 3)
    a.spot((9, 41, 7), (0.6, 32, 5), 1700, "ff5a20", 3)
    suite({"heros": [p]}, {
        "b1": ((-5.4, 31.0, 4.0), (-17, 52.7, 3), 1.93, "Inferno", "Big", 0.8, (20, 35, 15)),
        "b2": ((7.0, 36.5, 7.6), (17, 52.7, 3), 1.5, "Inferno", "Normal", 1.0, (90, 0, 60)),
        "b3": ((-9.0, 43.5, 8.2), (-17, 52.7, 3), 1.5, "Inferno", "Rolling", 1.0, (20, 35, 15)),
    })


def ensemble():
    """Plusieurs joueurs fuient la même balle qui roule."""
    decor("Gladiator", 1920, 1080, *COLISEE, 4, 0.8)
    cam = (0, -32, 3.4)
    a.camera(cam, (0, 0, 9.4), 64, 2)
    G = {
        "heros": [perso(SOURIRE, COURSE, (0.6, -22.2, 3.9), (0, 0, 4), (20, -10, 0), (-16, 4, 0))],
        "j1": [perso(PEUR, PANIQUE, (-6.0, -18.6, 4.9), (0, -8, 12), (8, 0, 0), (-4, -10, 0), **ROUGE)],
        "j2": [perso(CONTENT, SAUT, (6.5, -18.6, 5.2), (0, 14, -10), (10, 0, 0), (-6, 0, 0), **VERT)],
        "j3": [perso(PEUR, COURSE, (-10.8, -11.5, 3.9), (0, 0, 20), (18, 0, 0), (-12, 0, 0), **VIOLET)],
        "j4": [perso(PEUR, PANIQUE, (12.4, -11.5, 4.1), (0, 0, -18), (6, 0, 0), **ROSE)],
    }
    eclaire((0.4, -22.2, 5), cam, 0.8)
    suite(G, {
        "avant": ((-2.75, -21.5, 6.6), (-16, 40, 9), 1.8, "Gladiator", "Big", 0.72, (20, 35, 15)),
        "loin": ((3.9, -17.5, 7.9), (22, 40, 9), 1.5, "Gladiator", "Normal", 0.9, (60, 15, 15)),
    })


def icone_stade():
    """L'icône d'origine, dans le stade avec un ballon de foot."""
    decor("Sport", 1024, 1024, *STADE, 3, 0.6)
    a.camera((0, -20, 6.2), (0, 0, 6.95), 31, -5)
    p = perso(SOURIRE, (((0.7, 0.1, 0.8), (0.5, -0.5, 0.75)), ((-0.85, 0.35, -0.2), (-0.8, -0.5, 0.1)), ((0.3, -0.6, -0.8), (0.1, 0.5, -0.9)), ((-0.4, 0.3, -0.85), (-0.1, 0.8, -0.6))), (-0.05, -11.6, 5.35), (0, 20, 8), (-4, 10, 0), (-6, -16, 8))
    a.spot((5, -20, 11), (0.7, -11.6, 7), 520, "fff0d8", 4)
    a.spot((-6, -7, 9), (0.7, -11.6, 7), 1200, "ffb03a", 3)
    a.spot((8, -7, 6), (0.7, -11.6, 7), 1200, "ff8a20", 3)
    suite({"heros": [p]}, {
        "avant": ((-1.0, -14.0, 5.52), (-9, -11, 3.4), 0.78, "Sport", "Normal", 0.5, (20, 35, 15)),
    })


globals()[NOM]()
