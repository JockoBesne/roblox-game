# Sons des gestes de base (Config.Sounds.Moves), secs et puissants : famille « Impact », choisie par Gwendal en jeu le 27/12.
#   python art/sons/gestes.py --vers art/sons/gestes --sans-page   (il faut numpy) ; sortie : art/sons/gestes/*.wav
# Le nom de chaque son fixe son hasard : le renommer le change.
import os, sys

ICI = os.path.dirname(os.path.abspath(__file__))
SKILL = os.path.join(ICI, "../../.claude/skills/fabrique-son")
sys.path.insert(0, os.path.join(SKILL, "scripts"))
sys.dont_write_bytecode = True
from sons import *

# Moments en secondes depuis l'appui, les mêmes que dans l'animation et les effets.
DASH_ONDE, DASH_ARRIVEE = 0.07, 0.25
# Réceptions des figures : depuis le contact détecté par le jeu, pour que le choc tombe toujours juste.
MAINS, DOS, PIEDS = 0.02, 0.12, 0.19  # plongeon
PIED1, PIED2 = 0.05, 0.12  # roue : un pied, puis l'autre


# --- Matières ------------------------------------------------------------------------------------------------------------
def remous(d, vite=14, fond=0.55):  # l'air n'est jamais régulier : volume qui tremble au hasard
    n = int(SR * d)
    pts = rng.uniform(fond, 1, max(3, int(d * vite) + 2))
    return np.interp(np.linspace(0, len(pts) - 1, n), np.arange(len(pts)), pts)


def souffle(d, f0, f1, peak=0.3, larg=0.9, raide=2.0):  # whoosh : la hauteur glisse de f0 à f1, fort à `peak` (part de d)
    y = vent(d, lambda t: f0 * (f1 / f0) ** (t / d), larg)
    u = np.linspace(0, 1, y.shape[1])
    env = np.where(u < peak, (u / peak) ** raide, (np.clip(1 - u, 0, 1) / (1 - peak)) ** (raide + 0.4))
    return y * env * remous(d)


def choc(d=0.25, poids=1.0, sec=1.0):  # contact au sol en bruit, presque sans ton : un ton pur fait « tambour »
    t = time(d)
    bas = noise(d, 70 / poids**0.5, 300 / poids**0.5) * np.exp(-t / (0.035 * poids)) * 1.7
    corps = noise(d, 250, 1300) * np.exp(-t / (0.018 * poids)) * 0.9
    peau = noise(d, 1500, 5500) * np.exp(-t / 0.004) * 0.35 * sec
    return (bas + corps + peau) * (1 - np.exp(-t / 0.0008))


def grains(d, n, lo, hi, taille=0.006, env=None):  # petits cailloux : chacun sa hauteur, sa place et son côté
    y = np.zeros((2, int(SR * d)))
    for _ in range(n):
        f, dd = np.exp(rng.uniform(np.log(lo), np.log(hi))), 0.04
        u = rng.random() * (d - dd)
        c = noise(dd, f * 0.6, f * 1.5) * np.exp(-time(dd) / (taille * rng.uniform(0.4, 1.8))) * rng.uniform(0.15, 1) ** 2
        g = env(u / d) if env else 1
        cote = rng.uniform(-0.5, 0.5)
        i = int(u * SR)
        y[:, i : i + c.shape[1]] += c * g * np.array([[1 - cote], [1 + cote]])
    return y


def frotte(d, lo, hi, env, rugueux=70):  # frottement qui accroche : souffle haché vite et irrégulièrement
    n = int(SR * d)
    acc = band(rng.standard_normal(n), 8, rugueux)
    acc = 0.55 + 0.45 * np.clip(acc / np.abs(acc).max() * 1.8, -1, 1)
    return noise(d, lo, hi) * acc * env(np.linspace(0, 1, n))


def tissu(d, amp=1.0):  # vêtement qui bouge
    return frotte(d, 900, 4800, lambda u: np.sin(np.pi * u) ** 1.5, 45) * amp


def claque(d=0.12):  # l'air qui claque d'un coup sec
    t = time(d)
    return noise(d, 1200, 8000) * np.exp(-t / 0.007) + noise(d, 350, 1600) * np.exp(-t / 0.02) * 0.8


def deflagre(d=0.5, force=1.0):  # onde de choc courte
    t = time(d)
    return np.tanh((noise(d, 45, 320) * np.exp(-t / 0.075) * 2.2 + glide(d, 150, 48, 0.09) * 0.7 + noise(d, 300, 2600) * np.exp(-t / 0.045) * 1.1) * 1.3 * force)


derape = lambda u: np.sin(np.pi * np.clip(u, 0, 1) ** 0.6) ** 1.1


# --- Gestes --------------------------------------------------------------------------------------------------------------
def c_saut():
    return mix(0.42, (0, choc(0.2, 1.1, 1.2)), (0, claque(0.1) * 0.35), (0.015, souffle(0.3, 900, 2800, 0.22, 0.7) * 0.75))


def c_salto():
    return mix(0.62, (0, deflagre(0.3, 0.7) * 0.6), (0, claque(0.1) * 0.4), (0.09, pan(swish(0.13, 1400, 5500, 0.55)[0], -0.5) * 1.0), (0.23, pan(swish(0.15, 1100, 4800, 0.5)[0], 0.5) * 0.8), (0.36, swish(0.16, 900, 3600, 0.4) * 0.45))


def c_dash_air():
    return salle(mix(0.85, (0, claque() * 0.9), (0, deflagre(0.55, 1.1)), (0.02, souffle(0.55, 3000, 350, 0.12, 0.8) * 1.0), (0.06, claque() * 0.3)), 0.4, 0.14)


def c_dash():
    return mix(0.78, (0, choc(0.12, 0.9, 1.2) * 0.4), (DASH_ONDE, claque() * 0.9), (DASH_ONDE, deflagre(0.45, 1.1)), (DASH_ONDE, souffle(0.26, 2600, 450, 0.15, 0.8) * 0.8),
               (DASH_ARRIVEE + 0.01, choc(0.2, 1.1, 0.8) * 0.45), (DASH_ARRIVEE, frotte(0.38, 220, 2400, derape, 45) * 0.8), (DASH_ARRIVEE, grains(0.42, 60, 400, 3200, 0.008, lambda u: (1 - u) ** 1.2) * 1.1))


def c_roulade():
    return mix(0.65, (0, choc(0.28, 1.6, 1.0)), (0, deflagre(0.25, 0.6) * 0.4), (0.16, choc(0.22, 1.4, 0.7) * 0.65), (0.33, choc(0.18, 1.0, 1.0) * 0.55), (0.03, grains(0.4, 40, 500, 3000, 0.007, lambda u: 1 - u) * 0.6))


def c_reception():
    return salle(mix(0.6, (0, choc(0.3, 1.7, 1.2)), (0, deflagre(0.5, 1.0) * 0.8), (0.05, grains(0.45, 34, 500, 3500, 0.008, lambda u: (1 - u) ** 1.5) * 0.6)), 0.4, 0.12)


def c_pas():
    return mix(0.17, (0, choc(0.14, 0.8, 1.3)), (0.008, grains(0.12, 7, 1200, 4000, 0.004, lambda u: 1 - u) * 0.4))


# --- Figures de base -----------------------------------------------------------------------------------------------------
def vole(y, a, b):  # passe d'une oreille à l'autre, de a à b (-1 gauche, 1 droite)
    k = (np.linspace(a, b, y.shape[1]) + 1) * np.pi / 4
    return y * np.stack([np.cos(k), np.sin(k)]) * 1.2


def c_plongeon():  # poussée, l'air fendu qui monte, puis la plongée qui descend vers le sol
    return mix(0.7, (0, choc(0.22, 1.2, 1.2)), (0, claque(0.1) * 0.4), (0.02, souffle(0.32, 800, 2600, 0.35, 0.7) * 0.85),
               (0.24, souffle(0.42, 2800, 480, 0.62, 0.8) * 0.95), (0.05, tissu(0.4, 0.18)))


def c_plongeon_sol():  # mains, dos, pieds
    return mix(0.62, (MAINS, choc(0.22, 1.2, 1.2) * 0.8), (DOS, choc(0.28, 1.7, 0.7) * 0.95), (PIEDS, choc(0.16, 0.9, 1.0) * 0.5),
               (MAINS, deflagre(0.25, 0.6) * 0.35), (0.04, grains(0.45, 40, 500, 3000, 0.007, lambda u: 1 - u) * 0.6), (0.05, tissu(0.2, 0.2)))


def c_roue():  # poussée, puis chaque jambe qui fend l'air
    return mix(0.68, (0, choc(0.2, 1.1, 1.2)), (0, claque(0.1) * 0.35), (0.05, vole(swish(0.2, 900, 4200, 0.6), -0.7, 0.5) * 0.85),
               (0.23, vole(swish(0.19, 1200, 5200, 0.5), 0.6, -0.6) * 1.0), (0.4, vole(swish(0.2, 800, 3600, 0.45), -0.6, 0.4) * 0.75), (0.05, souffle(0.55, 500, 1100, 0.5) * 0.4))


def c_roue_sol():  # un pied, puis l'autre
    return mix(0.5, (PIED1, pan(choc(0.2, 1.1, 1.2)[0], 0.3) * 0.8), (PIED2, pan(choc(0.24, 1.4, 1.1)[0], -0.3) * 0.95), (PIED1, grains(0.4, 26, 500, 3300, 0.007, lambda u: (1 - u) ** 1.3) * 0.6))


SONS = {
    "saut_C": dict(f=c_saut, dit="Jump : saut"),
    "salto_C": dict(f=c_salto, dit="Salto : double saut"),
    "dash_air_C": dict(f=c_dash_air, dit="AirDash : dash en l'air"),
    "dash_C": dict(f=c_dash, dit="Dash : dash au sol et son dérapage", pic=DASH_ONDE + 0.01),
    "roulade_C": dict(f=c_roulade, dit="Roll : roulade"),
    "reception_C": dict(f=c_reception, dit="Land : réception"),
    "pas_C": dict(f=c_pas, dit="Step : pas de course"),
    "plongeon_C": dict(f=c_plongeon, dit="Dive : figure avant, envol"),
    "plongeon-sol_C": dict(f=c_plongeon_sol, dit="DiveLand : figure avant, réception roulée"),
    "roue_C": dict(f=c_roue, dit="Wheel : roue, envol"),
    "roue-sol_C": dict(f=c_roue_sol, dit="WheelLand : roue, réception sur un pied puis l'autre"),
}
if __name__ == "__main__":
    main(SONS, __file__)
