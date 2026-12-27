# Exemple complet à copier : trois versions d'un même son, un son calé sur une animation, une boucle.
#   python exemple.py              tout, dans essais/ (à écouter : essais/ecouter.html)
#   python exemple.py PorteB       un seul
import os, sys

ICI = os.path.dirname(os.path.abspath(__file__))
SKILL = os.path.join(ICI, "..")  # dans un script de art/sons : os.path.join(ICI, "../../.claude/skills/fabrique-son")
sys.path.insert(0, os.path.join(SKILL, "scripts"))
sys.dont_write_bytecode = True  # pas de dossier __pycache__ dans git
from sons import *

T_CHOC = 0.6  # la pierre touche le sol : même valeur que dans l'animation, changer les deux ensemble


def porte_bois():  # attaque sèche, corps en bois, petite pièce autour
    return salle(mix(0.9, (0, wood(0.8)), (0, glide(0.4, 160, 60, 0.07) * 0.8), (0.03, wood(1.3) * 0.3)), 0.4, 0.25)


def porte_fer():  # le métal vibre longtemps, dans une grande salle
    tole = ring(1.4, [210, 347, 561, 890, 1420], [0.5, 0.4, 0.28, 0.16, 0.08], [1, 0.8, 0.6, 0.4, 0.3])
    return salle(mix(1.8, (0, latch(0.6)), (0, tole * 0.5), (0, glide(0.5, 130, 50, 0.1))), 1.1, 0.35)


def porte_magique():  # le même choc, plus trois notes claires qui montent
    notes = [(0.05 + 0.07 * i, bell(note(s), 1.2, 0.4, 0.35), -0.4 + 0.4 * i) for i, s in enumerate((12, 16, 19))]
    return salle(mix(1.6, (0, wood(0.9) * 0.8), (0, glide(0.4, 150, 55, 0.08) * 0.7), *notes), 0.9, 0.3)


def chute():  # elle siffle en tombant, s'écrase à T_CHOC, des cailloux roulent
    cailloux = [(T_CHOC + 0.05 + 0.6 * rng.random(), wood(rng.uniform(2, 4), 0.1) * rng.uniform(0.05, 0.2)) for _ in range(12)]
    return salle(mix(2.0, (0, swish(T_CHOC, 500, 3000, 0.95) * 0.35), (T_CHOC, boum(1.2, 1.2)), (T_CHOC, wood(0.6)), *cailloux), 0.7, 0.2)


def moteur():  # ronronnement sans fin : une boucle passe par fermer() ; le souffle au-dessus de 400 Hz le rend audible sur téléphone
    t = time(3.25)
    bat = 0.7 + 0.3 * np.sin(2 * np.pi * 8 * t)
    return fermer(np.tanh(2 * np.sin(2 * np.pi * 88 * t) + np.sin(2 * np.pi * 176 * t)) * bat * 0.3 + noise(3.25, 400, 2000) * bat * 0.4)


SONS = {
    "PorteA": dict(f=porte_bois, dit="Porte en bois, petite pièce"),
    "PorteB": dict(f=porte_fer, dit="Porte en fer, grande salle"),
    "PorteC": dict(f=porte_magique, dit="Porte en bois avec trois notes magiques"),
    "Chute": dict(f=chute, dit="Une pierre tombe et s'écrase", pic=T_CHOC),
    "Moteur": dict(f=moteur, dit="Moteur qui ronronne", boucle=True),
}

if __name__ == "__main__":
    main(SONS, __file__)
