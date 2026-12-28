# Sons des cartes bonus légendaires (Config.Sounds.Legendary, Controllers/Sounds) : fabriqués par calcul.
#   python art/sons/legendaires.py [noms] --vers art/sons/legendaires --sans-page
import os, sys

ICI = os.path.dirname(os.path.abspath(__file__))
SKILL = os.path.join(ICI, "../../.claude/skills/fabrique-son")
sys.path.insert(0, os.path.join(SKILL, "scripts"))
sys.dont_write_bytecode = True
from sons import *

T_AILES = 0.5  # le phénix ouvre ses ailes : au milieu de l'ouverture dans PhoenixFx (FOLD, 0,36 à 0,62 s)


def cri(d, bas, haut, fin, rauque=0.5):  # cri de rapace : monte d'un coup, tient, retombe ; rauque : 0 flûte, 1 aigle
    t = time(d)
    f = np.interp(t / d, [0, 0.12, 0.3, 0.7, 1], [bas, haut, haut * 0.97, (haut + fin) / 2, fin])
    f = f * (1 + 0.012 * np.sin(2 * np.pi * 7 * t) + rauque * 0.035 * np.sin(2 * np.pi * 61 * t))
    phase = 2 * np.pi * np.cumsum(f) / SR
    y = sum(a * np.sin(h * phase) for h, a in ((1, 1), (2, 0.55), (3, 0.3), (4, 0.12)))
    grain = 1 + rauque * 0.6 * band(rng.standard_normal(len(t)), 30, 160) / 0.1
    return forme(np.tanh(y * np.clip(grain, 0.2, 2.2) * 0.7), (0, 0), (0.03, 1), (d * 0.55, 0.8), (d, 0))


def brasier(d, force=1.0):  # du feu : souffle grave qui bat, crépitements
    t = time(d)
    bat = 0.75 + 0.25 * np.sin(2 * np.pi * 9 * t + 2 * np.sin(2 * np.pi * 3.1 * t))
    return (noise(d, 90, 900) * bat + crepite(d, int(38 * d)) * 0.35) * force


def embrase(d=0.6):  # le feu prend : un souffle qui s'ouvre d'un coup
    return vent(d, lambda t: 300 * 2 ** (3.2 * (t / d) ** 0.7), 0.9)


def aile(d=0.34):  # un battement d'aile
    return swish(d, 160, 1600, 0.4)


def phenix():  # clair et doux : notes qui montent, cri chanté comme une flûte (choisi par Gweny le 28/12/2026 parmi trois)
    montee = [(0.08 + 0.075 * i, bell(note(s), 1.4, 0.5, 0.32), -0.6 + 0.2 * i) for i, s in enumerate((0, 4, 7, 12, 16, 19, 24))]
    return salle(mix(2.9,
        (0, forme(embrase(0.6), (0, 0.5), (0.5, 1), (0.6, 0)) * 0.4), (0, glide(0.4, 150, 60, 0.1) * 0.7), *montee,
        (T_AILES + 0.05, cri(1.0, 880, 1175, 880, 0.0) * 0.28), (T_AILES, choir((0, 4, 7, 12), 1.9, 0.3, 1.0) * 0.6),
        (T_AILES - 0.1, aile() * 0.5), (0.1, forme(brasier(1.6), (0, 0), (0.2, 1), (1.6, 0)) * 0.25)), 1.4, 0.32)



T_FERME = 0.6  # la bulle se ferme : CLOSE dans EternalShieldFx ; les huit runes s'allument avant, toutes les 0,05 s


def verre(s, d=0.9, amp=0.3):  # note de cristal, un peu désaccordée : plus vraie
    return bell(note(s), d, 0.28, amp) + bell(note(s) * 1.004, d, 0.2, amp * 0.5)


def bouclier_cristal():  # A : huit notes de cristal, puis un accord clair qui se referme
    montee = [(0.05 + 0.055 * i, verre(s, 0.7, 0.2 + 0.015 * i), -0.7 + 0.2 * i) for i, s in enumerate((0, 2, 4, 7, 9, 12, 14, 16))]
    accord = [(T_FERME, verre(s, 1.1, 0.34), c) for s, c in ((7, -0.3), (12, 0), (19, 0.3), (24, 0.1))]
    return salle(mix(1.8, *montee, *accord, (T_FERME, latch(1.2) * 0.35), (T_FERME, glide(0.3, 240, 120, 0.09) * 0.7),
        (T_FERME - 0.22, forme(vent(0.24, lambda t: 500 * 2 ** (9 * t), 0.8), (0, 0), (0.22, 1), (0.24, 0)) * 0.25)), 0.9, 0.25)


def bouclier_choeur():  # B : un souffle et un choeur qui montent, un coup profond et rond
    monte = forme(choir((0, 7, 12), 0.75, 0.3, 0.1), (0, 0), (0.55, 1), (0.75, 0))
    return salle(mix(1.9, (0, monte * 0.5), (0, forme(vent(0.62, lambda t: 250 * 2 ** (3.6 * t), 0.8), (0, 0.1), (0.58, 1), (0.62, 0)) * 0.4),
        (T_FERME, glide(0.6, 190, 88, 0.16) * 1.5), (T_FERME, wood(0.8, 0.3) * 0.5), (T_FERME, ring(1.2, [note(s) for s in (-12, 0, 7, 12)], [0.5, 0.4, 0.35, 0.3], [0.5, 0.6, 0.5, 0.35]) * 0.45),
        (T_FERME, forme(choir((4, 7, 12), 1.1, 0.01, 0.8), (0, 1), (0.15, 0.7), (1.1, 0)) * 0.3), (T_FERME, verre(24, 0.8, 0.14))), 1.2, 0.3)


def bouclier_runes():  # C : huit pierres qui s'enclenchent de plus en plus vite, puis le verrou et une note
    pierres = [(0.03 + 0.085 * i - 0.0022 * i * i, wood(1.7 + 0.13 * i, 0.16) * (0.4 + 0.05 * i), (-1) ** i * 0.45) for i in range(8)]
    lueurs = [(0.03 + 0.085 * i - 0.0022 * i * i, verre(s, 0.35, 0.1), (-1) ** i * 0.45) for i, s in enumerate((0, 4, 7, 12, 0, 7, 12, 16))]
    return salle(mix(1.7, *pierres, *lueurs, (T_FERME, latch(0.75) * 0.7), (T_FERME, wood(0.9, 0.35) * 0.7), (T_FERME, glide(0.3, 210, 95, 0.09) * 0.7),
        (T_FERME, verre(0, 1.0, 0.35)), (T_FERME, verre(7, 1.0, 0.28)), (T_FERME, verre(12, 1.0, 0.24))), 0.7, 0.24)


def bouclier_brise():  # la bulle bloque une balle : un choc rond, du verre fin qui s'éparpille
    morceaux = []
    for i in range(16):
        t = 0.02 + 0.42 * (i / 15) ** 1.5
        morceaux.append((t, bell(rng.uniform(1500, 4300), 0.22, 0.05, 0.24 * (1 - 0.6 * i / 15)), rng.uniform(-0.8, 0.8)))
    return salle(mix(0.85, (0, glide(0.25, 330, 130, 0.07) * 0.8), (0, noise(0.1, 900, 7000) * np.exp(-time(0.1) / 0.02) * 0.5),
        (0, ring(0.4, [note(12) * k for k in (1, 1.47, 2.09, 2.9)], [0.09, 0.07, 0.05, 0.04], [0.7, 0.5, 0.4, 0.3]) * 0.6), *morceaux), 0.4, 0.15)


SONS = {
    "PhenixC": dict(f=phenix, dit="Clochettes qui montent, cri chanté comme une flûte"),  # garder ce nom : il fixe le hasard, donc le son exact
    "BouclierA": dict(f=bouclier_cristal, dit="Huit notes de cristal qui montent, puis la bulle se referme : clair et précieux", pic=T_FERME),
    "BouclierB": dict(f=bouclier_choeur, dit="Un souffle et un choeur, puis un coup rond : profond et protecteur", pic=T_FERME),
    "BouclierC": dict(f=bouclier_runes, dit="Des pierres qui s'enclenchent, puis un verrou magique : mécanique et ancien", pic=T_FERME),
    "BouclierBrise": dict(f=bouclier_brise, dit="La bulle bloque une balle : du verre fin qui éclate"),
}

if __name__ == "__main__":
    main(SONS, __file__)
