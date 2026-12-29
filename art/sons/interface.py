# Sons de l'interface (Config.Sounds.Ui, Controllers/Juice et Reward) : chaque action a le sien.
#   python art/sons/interface.py --vers <dossier d'essais>   (il faut numpy)
# Une famille : court, brillant, un peu de corps vers 400 à 1 500 Hz pour le téléphone. Tout part du ré, comme les coffres.
import os, sys

ICI = os.path.dirname(os.path.abspath(__file__))
SKILL = os.path.join(ICI, "../../.claude/skills/fabrique-son")
sys.path.insert(0, os.path.join(SKILL, "scripts"))
sys.dont_write_bytecode = True
from sons import *

PLUIE = 0.55  # la dernière pièce touche le compteur (Reward.RAIN dans Controllers/Reward)
PIECES = 14  # pièces qui volent (Reward.PIECES)


def tic(f, force=1.0):  # l'ongle sur du plastique : tout l'éclat d'un clic
    t = 0.03
    return mix(t, (0, noise(t, f * 0.8, f * 2.4) * np.exp(-time(t) / 0.004) * 0.6 * force), (0, ring(t, [f, f * 1.51], [0.008, 0.005], [0.5, 0.25]) * force))


def rond(f0, f1, d=0.1, force=0.7):  # petit corps rond qui glisse
    return glide(d, f0, f1, d * 0.25, d * 0.18) * force


def moments():  # les pièces n'arrivent pas comme un métronome ; même calcul dans Reward : i^0,9
    return [PLUIE * (i / (PIECES - 1)) ** 0.9 for i in range(PIECES)]


# --- Clics ----------------------------------------------------------------------------------------------------------------
def appui1():
    return mix(0.14, (0, tic(2300)), (0.002, rond(880, 430, 0.09)), (0, rond(240, 150, 0.08, 0.5)))


def appui2():
    return mix(0.16, (0, tic(1700, 0.5)), (0, rond(420, 1050, 0.11, 0.8)))


def onglet():
    return mix(0.08, (0, tic(2700, 0.8)), (0, rond(1200, 800, 0.05, 0.35)))


def ouvre1():  # tic aigu, puis l'air qui monte
    air = vent(0.2, lambda t: 700 * 2 ** (2 * t / 0.2))
    return mix(0.3, (0, tic(2300)), (0, rond(330, 700, 0.14, 0.7)), (0.02, forme(air, (0, 0), (0.09, 0.12), (0.2, 0))))


def ferme1():  # tic plus grave, puis l'air qui retombe
    air = vent(0.2, lambda t: 4200 * 2 ** (-2.4 * t / 0.2))
    return mix(0.3, (0, tic(1300)), (0, rond(620, 270, 0.13, 0.7)), (0.02, forme(air, (0, 0), (0.05, 0.13), (0.2, 0))))


def ouvre2():
    return mix(0.3, (0, tic(1800, 0.4)), (0, rond(note(7), note(12), 0.1, 0.6)), (0.06, rond(note(14), note(19), 0.16, 0.7)))


def ferme2():
    return mix(0.3, (0, tic(1300, 0.4)), (0, rond(note(19), note(14), 0.1, 0.6)), (0.06, rond(note(9), note(4), 0.16, 0.7)))


def refus():  # deux coups sourds et doux : « non »
    coup = lambda f: mix(0.14, (0, rond(f * 1.3, f, 0.13, 0.8)), (0, ring(0.1, [f * 2, f * 3.1], [0.03, 0.015], [0.35, 0.15])), (0, noise(0.02, 300, 1200) * np.exp(-time(0.02) / 0.005) * 0.4))
    return mix(0.32, (0, coup(240)), (0.1, coup(190)))


def equipe():  # clic-clac : ça s'enclenche
    return mix(0.42, (0, tic(1500, 0.8)), (0, latch(1.25, 0.2) * 0.5), (0.075, latch(0.95, 0.3) * 0.8), (0.075, rond(420, 190, 0.12, 0.8)), (0.08, bell(note(24), 0.3, 0.07, 0.16)))


def achat():  # tiroir-caisse : le tiroir, puis « ching »
    tiroir = mix(0.2, (0, latch(0.9, 0.18) * 0.7), (0, rond(300, 160, 0.1, 0.7)), (0.05, latch(1.2, 0.14) * 0.45))
    ching = mix(0.8, (0, bell(note(31), 0.8, 0.2, 0.5)), (0.004, bell(note(31) * 1.012, 0.7, 0.18, 0.35)), (0.06, bell(note(36), 0.7, 0.17, 0.35)), (0, noise(0.05, 4000, 9000) * np.exp(-time(0.05) / 0.012) * 0.3))
    return salle(mix(0.95, (0, tiroir), (0.13, ching)), 0.3, 0.12)


# --- Récompense -----------------------------------------------------------------------------------------------------------
def surgit():  # coup rond, puis une poignée d'étincelles
    etincelles = [(0.02 + i * 0.045, bell(note(s), 0.8, 0.2, 0.22), (-1) ** i * 0.5) for i, s in enumerate((12, 19, 24, 28, 31, 36))]
    coup = mix(0.4, (0, glide(0.36, 190, 70, 0.1)), (0, rond(520, 260, 0.14, 0.6)), (0, tic(1900)))
    return salle(mix(1.1, (0, coup * 0.9), *etincelles), 0.4, 0.15)


def eclat(force=1.0):  # le compteur est plein : accord brillant
    return mix(0.75, *[(i * 0.012, bell(note(s), 0.7, 0.18, 0.3 * force), c) for i, (s, c) in enumerate(((24, 0), (28, -0.4), (31, 0.4), (36, 0)))], (0, noise(0.2, 5000, 11000) * np.exp(-time(0.2) / 0.05) * 0.12 * force))


def pluie1():  # arcade : des « blip » serrés, de plus en plus hauts
    hauts = [780 * 2 ** (10 / 12 * i / (PIECES - 1)) for i in range(PIECES)]
    blip = lambda f: mix(0.07, (0, glide(0.06, f * 0.72, f * 1.3, 0.016, 0.02) * 0.75), (0, ring(0.03, [f * 4], [0.006], [0.12])))
    return mix(1.3, *[(t, blip(f)) for t, f in zip(moments(), hauts)], (PLUIE, eclat()))


def pluie2():  # vraies pièces : du métal qui tinte, de plus en plus haut
    def piece(p):
        son = lambda k: ring(0.16, [1180 * p * k, 2090 * p * k, 3370 * p * k, 4910 * p * k], [0.05, 0.045, 0.03, 0.015], [0.5, 0.45, 0.28, 0.14])
        return mix(0.2, (0, son(1)), (0.018, son(1.06) * 0.45), (0, noise(0.012, 2500, 8000) * np.exp(-time(0.012) / 0.003) * 0.3))

    return mix(1.3, *[(t, piece(0.85 * 2 ** (8 / 12 * i / (PIECES - 1))), (-1) ** i * 0.3) for i, t in enumerate(moments())], (PLUIE, eclat(1.2)))


def etoiles():  # carillon qui grimpe, puis l'accord
    gamme = [12, 14, 16, 19, 21, 24, 26, 28, 31, 33, 36]
    return salle(mix(1.4, *[(PLUIE * i / len(gamme), bell(note(s), 0.5, 0.12, 0.35), (-1) ** i * 0.4) for i, s in enumerate(gamme)], (PLUIE, eclat(1.1))), 0.4, 0.15)


SONS = {
    "UiPress1": dict(f=appui1, dit="Clic : tic net avec un petit corps rond"),
    "UiPress2": dict(f=appui2, dit="Clic : bulle qui éclate"),
    "UiTab": dict(f=onglet, dit="Onglet : tout petit tic"),
    "UiOpen1": dict(f=ouvre1, dit="Ouvrir : tic aigu et air qui monte"),
    "UiOpen2": dict(f=ouvre2, dit="Ouvrir : deux bulles qui montent"),
    "UiClose1": dict(f=ferme1, dit="Fermer : tic grave et air qui retombe"),
    "UiClose2": dict(f=ferme2, dit="Fermer : deux bulles qui descendent"),
    "UiNope": dict(f=refus, dit="Impossible : deux coups sourds et doux"),
    "UiEquip": dict(f=equipe, dit="Équiper : clic-clac"),
    "UiBuy": dict(f=achat, dit="Acheter : tiroir-caisse"),
    "UiReward": dict(f=surgit, dit="La récompense surgit : coup rond et étincelles"),
    "UiCoins1": dict(f=pluie1, dit="Pièces au compteur : arcade, de plus en plus haut"),
    "UiCoins2": dict(f=pluie2, dit="Pièces au compteur : du métal qui tinte"),
    "UiStars": dict(f=etoiles, dit="Étoiles du Pass : carillon qui grimpe"),
}

if __name__ == "__main__":
    main(SONS, __file__)
