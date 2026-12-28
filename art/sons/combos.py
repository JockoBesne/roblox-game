# Sons des combos (issue #362, Config.Sounds.Combo, Controllers/Combo et ComboEnd) : famille « Rond », choisie par Gwendal le 28/12/2026.
#   python art/sons/combos.py --vers art/sons/combos --sans-page   (il faut numpy)
# Un « toum » boisé puis de petits métaux doux qui rebondissent, rejoué un demi-ton plus haut à chaque esquive (ComboSteps.pitch).
# Ni souffle ni écho : c'est le silence entre deux coups qui rend le suivant agréable.
import os, sys

ICI = os.path.dirname(os.path.abspath(__file__))
SKILL = os.path.join(ICI, "../../.claude/skills/fabrique-son")
sys.path.insert(0, os.path.join(SKILL, "scripts"))
sys.dont_write_bytecode = True
from sons import *

# Fin du combo : mêmes valeurs que dans Controllers/ComboEnd, changer les deux ensemble.
COUPS, DERNIER, MOT, COURBE = 9, 0.53, 0.7, 0.72  # crans du total ; dernier cran et mot qui claque (s) ; de plus en plus serrés
# Palier : le gros coup tombe à (n + 1) × PAS + 0,06 s jusqu'à x35 (ComboSteps.slamAt), presque tout de suite à partir de x50.
PAS = 0.1
REBONDS = ((0.05, 28, 0.5), (0.1, 24, 0.5), (0.15, 19, 0.36))  # (moment, note, volume)


def niveau(y, v=1.0):
    return y / np.abs(y).max() * v


def dur(y, g=2.0):  # écrase les pointes : plus dense
    return np.tanh(niveau(y, g)) / np.tanh(g)


def monte(y, s):  # comme PlaybackSpeed dans Roblox : s demi-tons plus haut
    v = 2 ** (s / 12)
    x = np.arange(int(y.shape[1] / v)) * v
    return np.stack([np.interp(x, np.arange(y.shape[1]), c) for c in y])


def coupe(y, fin):  # s'arrête net, sans clic
    return y * np.clip((fin - np.arange(y.shape[1]) / SR) / 0.045, 0, 1)


def toum(d=0.3, poids=1.0):
    chute = glide(d, 560, 118 / poids, 0.042 * poids, 0.02)
    bois = ring(d, [note(7), note(12), note(16)], [0.022, 0.018, 0.012], [1, 0.8, 0.5])
    corps = ring(d, [note(2), note(14), note(26)], [0.06, 0.05, 0.035], [0.35, 0.3, 0.2])
    return dur(mix(d, (0, chute), (0, bois * 0.7), (0, noise(0.012, 700, 4000) * np.exp(-time(0.012) / 0.003) * 1.0), (0, corps)), 1.8)


def metal(s, decay=0.045, amp=1.0, d=0.3):  # deux lames presque pareilles, d'où le frisson
    f = note(s)
    return (ring(d, [f, f * 1.021], [decay, decay * 0.85], [1, 0.7]) + ring(d, [f * 1.53, f * 0.503], [decay * 0.4, decay * 0.6], [0.25, 0.3])) * amp * 0.5


def coup(force=1):  # une esquive ; force 2 à x10 (plus lourd), 3 à x20 (une note de plus en haut)
    c = [(0, toum(0.32, 1 + 0.12 * (force - 1)) * 0.8)] + [(at, metal(s, 0.065, v * 1.15), (-0.25, 0.25)[i % 2]) for i, (at, s, v) in enumerate(REBONDS)]
    if force > 1:
        c.append((0.055, metal(REBONDS[0][1] - 12, 0.078, 0.6)))
    if force > 2:
        c.append((0.03, metal(36, 0.065, 0.55), 0.4))
    return coupe(mix(0.4, *c), 0.37)


def figure():  # deux coups collés, le second plus haut
    return mix(0.52, (0, niveau(coup(), 0.75)), (0.1, monte(niveau(coup(2)), 5)))


def grand(d=1.1, force=1.0):  # le même geste, plus lourd, et le métal résonne enfin
    accord = [(0.05 + 0.03 * i, metal(s, 0.32, 0.45, d - 0.1), -0.5 + 0.33 * i) for i, s in enumerate((12, 16, 19, 24))]
    grave = dur(glide(0.5, 480, 82, 0.085, 0.03), 2.6)
    return dur(mix(d, (0, toum(0.4, 1.3) * 1.7), (0, grave * 0.55 * force), *accord, *[(at, metal(s, 0.07, v), 0) for at, s, v in REBONDS]), 1.7)


def palier(n):  # 1 à 3 : rafale puis gros coup ; 4 et 5 (x50, x100 et plus) : trois coups éclair, l'image explose tout de suite
    force = min(n, 3)
    if n <= 3:
        pas, notes_, t = PAS, (0, 4, 7, 12)[: n + 1], (n + 1) * PAS + 0.06
        fin_ = grand(0.8 + 0.12 * n, 0.8 + 0.1 * n)
    else:
        pas, notes_, t = 0.05, (0, 7, 12), 0.17
        haut = [(0.12 + 0.07 * i, metal(s, 0.3, 0.5, 0.9), (-1) ** i * 0.5) for i, s in enumerate((24, 28, 31, 36)[: 2 * (n - 3)])]
        fin_ = dur(mix(1.5, (0, grand(1.4, 1.2 + 0.2 * (n - 3))), *haut), 1.5)
    rafale = [(pas * i, coupe(monte(niveau(coup(force)), s), 0.2 if n > 3 else 0.4) * (0.55 + 0.07 * i)) for i, s in enumerate(notes_)]
    return mix(t + fin_.shape[1] / SR, *rafale, (t, fin_))


def casse():  # le même coup à l'envers : il tombe, et les métaux dégringolent
    chute = [(0.05 + 0.055 * i, metal(s, 0.06, 0.62 - 0.07 * i), (-0.4, 0.4)[i % 2]) for i, s in enumerate((24, 18, 13, 7, 1))]
    return coupe(mix(0.6, (0, monte(toum(0.36, 1.5), -4) * 1.0), *chute), 0.52)


def fin():  # le total défile, un court silence, le mot claque
    base = niveau(coup())
    crans = [(DERNIER * (i / (COUPS - 1)) ** COURBE, coupe(monte(base, i * 1.25), 0.14) * (0.3 + 0.4 * i / (COUPS - 1))) for i in range(COUPS)]
    y = mix(MOT, *crans)
    y = y * np.clip((MOT - 0.07 - np.arange(y.shape[1]) / SR) / 0.03, 0, 1)
    return mix(MOT + 1.15, (0, y), (MOT, grand(1.1, 1.15) * 1.15))


SONS = {f"Hit{n}": dict(f=lambda n=n: coup(n), dit=f"Esquive, force {n}") for n in (1, 2, 3)}
SONS |= {"Trick": dict(f=figure, dit="Esquive en figure")}
SONS |= {f"Step{n}": dict(f=lambda n=n: palier(n), dit=f"Palier, force {n}") for n in (1, 2, 3, 4, 5)}
SONS |= {"Break": dict(f=casse, dit="Combo cassé"), "End": dict(f=fin, dit="Le total défile, puis le mot claque", pic=MOT)}

if __name__ == "__main__":
    main(SONS, __file__)
