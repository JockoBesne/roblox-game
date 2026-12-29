# Clic des boutons (Config.Sounds.Click, Controllers/Juice) : rejoué plus grave pour fermer une fenêtre.
#   python art/sons/interface.py --vers <dossier d'essais>   (il faut numpy)
# Très fréquent : court, doux, presque sans aigu. Même famille « Rond » que les combos, en plus léger.
import os, sys

ICI = os.path.dirname(os.path.abspath(__file__))
SKILL = os.path.join(ICI, "../../.claude/skills/fabrique-son")
sys.path.insert(0, os.path.join(SKILL, "scripts"))
sys.dont_write_bytecode = True
from sons import *


def touche(d, force):  # le doigt qui touche : un souffle minuscule
    return noise(d, 900, 3200) * np.exp(-time(d) / 0.003) * force


def bois():  # petit « toc » de bois rond
    corps = ring(0.16, [note(7), note(19), note(26)], [0.03, 0.02, 0.012], [0.7, 0.5, 0.2])
    return mix(0.18, (0, glide(0.12, 620, 260, 0.02, 0.02) * 0.7), (0, corps), (0, touche(0.03, 0.5)))


def goutte():  # une bulle qui éclate : le ton remonte
    haut = glide(0.12, 380, 980, 0.03, 0.03)
    return mix(0.16, (0, haut * 0.8), (0.004, glide(0.1, 760, 1500, 0.016, 0.03) * 0.25), (0, touche(0.02, 0.25)))


def perle():  # deux petites touches collées, la seconde plus haute
    un = ring(0.14, [note(12), note(12) * 1.008, note(24)], [0.028, 0.026, 0.014], [0.5, 0.4, 0.2])
    deux = ring(0.2, [note(19), note(19) * 1.008, note(31)], [0.045, 0.04, 0.018], [0.5, 0.4, 0.15])
    return mix(0.26, (0, un * 0.8), (0, touche(0.02, 0.35)), (0.045, deux * 0.8))


SONS = {
    "ClicA": dict(f=bois, dit="Toc de bois rond, sec"),
    "ClicB": dict(f=goutte, dit="Petite bulle qui éclate"),
    "ClicC": dict(f=perle, dit="Deux petites notes collées qui montent"),
}

if __name__ == "__main__":
    main(SONS, __file__)
