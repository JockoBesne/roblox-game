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


def phenix_envol():  # A : le plus proche de l'image, le cri au premier plan
    accord = choir((-12, 0, 4, 7, 12), 1.7, 0.25, 0.9)
    return salle(mix(2.9,
        (0, glide(0.4, 170, 48, 0.09) * 0.8), (0, forme(embrase(0.45), (0, 0.25), (0.4, 1), (0.45, 0)) * 0.5),  # un vide juste avant le cri
        (0.02, forme(brasier(1.9), (0, 0), (0.1, 0.5), (0.4, 0.5), (0.5, 0.9), (1.9, 0)) * 0.32),
        (T_AILES - 0.08, aile() * 0.8), (T_AILES, cri(1.0, 1150, 2050, 1250, 0.7) * 0.75), (T_AILES, glide(0.5, 130, 55, 0.12)),
        (T_AILES + 0.48, aile() * 0.35), (T_AILES + 1.0, aile() * 0.3), (T_AILES + 0.05, accord * 0.65),
        (1.5, forme(crepite(1.1, 30, 1200, 5000), (0, 1), (1.1, 0)) * 0.08)), 1.2, 0.28)


def phenix_epique():  # B : grand et grave, cuivres et explosion, le cri au loin
    cuivres = [(T_AILES + 0.02 * i, saw(note(s), 1.7, 0.04, 0.75, 0.5) * 0.2, c) for i, (s, c) in enumerate(((-12, 0), (-5, -0.4), (0, 0.4), (4, -0.6), (7, 0.6)))]
    return salle(mix(3.1,
        (0, forme(embrase(0.5), (0, 0.4), (0.42, 1), (0.5, 0)) * 0.6), (0, glide(0.4, 200, 60, 0.1) * 0.8),
        (T_AILES, boum(1.6, 1.0) * 0.65), *cuivres, (T_AILES, choir((0, 7, 12), 1.9, 0.12, 1.0) * 0.5),
        (T_AILES + 0.2, cri(0.8, 950, 1700, 1050, 0.5) * 0.2), (T_AILES, forme(brasier(1.8), (0, 1), (1.8, 0)) * 0.3)), 1.5, 0.3)


def phenix_magique():  # C : clair et doux, notes qui montent, cri chanté comme une flûte
    montee = [(0.08 + 0.075 * i, bell(note(s), 1.4, 0.5, 0.32), -0.6 + 0.2 * i) for i, s in enumerate((0, 4, 7, 12, 16, 19, 24))]
    return salle(mix(2.9,
        (0, forme(embrase(0.6), (0, 0.5), (0.5, 1), (0.6, 0)) * 0.4), (0, glide(0.4, 150, 60, 0.1) * 0.7), *montee,
        (T_AILES + 0.05, cri(1.0, 880, 1175, 880, 0.0) * 0.28), (T_AILES, choir((0, 4, 7, 12), 1.9, 0.3, 1.0) * 0.6),
        (T_AILES - 0.1, aile() * 0.5), (0.1, forme(brasier(1.6), (0, 0), (0.2, 1), (1.6, 0)) * 0.25)), 1.4, 0.32)


SONS = {
    "PhenixA": dict(f=phenix_envol, dit="Le feu prend, un cri d'aigle, des ailes, un choeur chaud"),
    "PhenixB": dict(f=phenix_epique, dit="Explosion et cuivres, le cri au loin : le plus grandiose"),
    "PhenixC": dict(f=phenix_magique, dit="Clochettes qui montent, cri chanté comme une flûte : le plus doux"),
}

if __name__ == "__main__":
    main(SONS, __file__)
