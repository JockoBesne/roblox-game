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


globals()[NOM]()
