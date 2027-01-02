# Sons des combos (issue #362, Config.Sounds.Combo, Controllers/Combo et ComboEnd) : famille « Rond », choisie par Gwendal le 28/12/2026.
#   python art/sons/combos.py --vers art/sons/combos --sans-page   (il faut numpy)
# Un « toum » boisé puis de petits métaux doux qui rebondissent, rejoué plus haut à chaque esquive (ComboSteps.pitch).
# Treize rangs (ComboSteps.rank) : le toum reste, la matière qui rebondit dessus change avec l'effet du compteur (Controllers/ComboFx).
# Ni souffle ni écho : c'est le silence entre deux coups qui rend le suivant agréable.
import os, sys

ICI = os.path.dirname(os.path.abspath(__file__))
SKILL = os.path.join(ICI, "../../.claude/skills/fabrique-son")
sys.path.insert(0, os.path.join(SKILL, "scripts"))
sys.dont_write_bytecode = True
from sons import *

# Fin du combo : mêmes valeurs que dans Controllers/ComboEnd, changer les deux ensemble.
COUPS, DERNIER, MOT, COURBE = 9, 0.53, 0.7, 0.72  # crans du total ; dernier cran et mot qui claque (s) ; de plus en plus serrés
# Palier : le gros coup tombe à (n + 1) × PAS + 0,06 s jusqu'à x35, à ECLAIR à partir de x50 (ComboSteps.slamAt).
PAS, ECLAIR = 0.1, 0.17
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


# --- Matières : ce qui rebondit sur le toum. ample : vrai pour le gros coup d'un palier, qui résonne ---------------
def rond(ample, lourd=False):
    c = [(at, metal(s, 0.065, v * 1.15), (-0.25, 0.25)[i % 2]) for i, (at, s, v) in enumerate(REBONDS)]
    return mix(0.45, *c, *([(0.055, metal(16, 0.078, 0.6))] if lourd else []))


def givre(ample):  # glaçons : trois clochettes de verre, sèches
    k = 3 if ample else 1
    return mix(0.45 * k, *[(at, bell(note(s), 0.35 * k, 0.07 * k, v), c) for at, s, v, c in ((0.03, 24, 0.5, -0.4), (0.075, 31, 0.36, 0.4), (0.12, 28, 0.36, 0))],
               (0.02, crepite(0.12, 5, 3000, 7000) * 0.25))


def cristal(ample):  # un cristal qui chante : quinte claire, deux voix qui battent
    k = 3 if ample else 1
    f = lambda s, q: ring(0.38 * k, [note(s), note(s) * 1.006, note(s + 12) * 1.003], [q * k, q * k, q * k * 0.5], [0.5, 0.5, 0.25])
    return mix(0.45 * k, (0.02, f(19, 0.09) * 0.55, -0.3), (0.06, f(26, 0.08) * 0.5, 0.3), (0.1, f(31, 0.06) * 0.35))


def divin(ample):  # or : harpe et petit cuivre
    k = 3 if ample else 1
    c = [(0.02 + 0.035 * i, corde(s, 0.4 * k, 0.6), -0.4 + 0.27 * i) for i, s in enumerate((12, 16, 19, 24))]
    return mix(0.45 * k, *c, (0.02, sum(saw(note(s), 0.4 * k, 0.012, 0.09 * k, 0.12) for s in (0, 7, 12)) * 0.22), (0.12, bell(note(31), 0.3 * k, 0.06 * k, 0.2)))


def braise(ample):  # supernova : petite explosion chaude, braises
    k = 2.6 if ample else 1
    souffle = noise(0.35 * k, 220, 2400) * np.exp(-time(0.35 * k) / (0.05 * k))
    return mix(0.45 * k, (0, souffle * 0.55), (0.05, crepite(0.32 * k, int(16 * k), 1200, 5000) * 0.5), (0.03, metal(19, 0.07 * k, 0.6, 0.35 * k)), (0.08, metal(26, 0.06 * k, 0.4, 0.3 * k)))


def infini(ample):  # ruban : une note qui fait une boucle, montée puis redescente
    d = 1.2 if ample else 0.4
    t = time(d)
    f = note(14) * 2 ** (np.sin(2 * np.pi * t / (0.3 if not ample else 0.6)) * 7 / 12)
    y = sum(a * np.sin(2 * np.pi * np.cumsum(f * m) / SR) for a, m in ((0.5, 1), (0.45, 1.007), (0.2, 2.004))) * np.exp(-t / (0.13 if not ample else 0.4)) * (1 - np.exp(-t / 0.006)) * meurt(t)
    return mix(d + 0.05, (0.015, tourne(np.stack([y, y]), lambda x: x * 3) * 0.6), (0.09, bell(note(31), 0.25, 0.05, 0.25)))


def foudre(ample):  # arc électrique : un « zzap » qui tombe, puis il crépite
    d = 0.9 if ample else 0.32
    t = time(d)
    f = 140 + 1500 * np.exp(-t / (0.035 if not ample else 0.07))
    arc = np.tanh(3 * np.sin(2 * np.pi * np.cumsum(f) / SR)) * (0.6 + 0.4 * np.sign(np.sin(2 * np.pi * 57 * t))) * np.exp(-t / (0.06 if not ample else 0.16)) * meurt(t)
    return mix(d + 0.13, (0, band(arc, 180, 5200) * 0.5), (0.05, crepite(d, 14 if not ample else 60, 1500, 7000) * 0.6), (0.06, metal(24, 0.06, 0.5)))


def sombre(ample):  # machiavélique : cloche fêlée et grave, l'écart qui met mal à l'aise
    k = 3 if ample else 1
    grave = np.tanh(2.2 * sum(saw(note(s), 0.4 * k, 0.006, 0.08 * k, 0.1) for s in (-17, -11))) * 0.35
    felee = ring(0.38 * k, [note(0), note(6), note(13), note(18.6)], [0.1 * k, 0.09 * k, 0.06 * k, 0.05 * k], [0.4, 0.4, 0.3, 0.25])
    return mix(0.45 * k, (0, grave), (0.03, felee * 0.7), (0.1, metal(13, 0.07 * k, 0.45, 0.3 * k)))


def cosmos(ample):  # poussière d'étoiles : un arpège très rapide d'une oreille à l'autre
    notes_ = (12, 19, 24, 28, 31, 36)
    k = 3 if ample else 1
    c = [(0.02 + (0.028 if not ample else 0.06) * i, ring(0.25 * k, [note(s), note(s) * 1.008, note(s) * 2.01], [0.05 * k] * 3, [0.4, 0.35, 0.12]) * (0.75 - 0.07 * i), (-0.7, 0.7)[i % 2]) for i, s in enumerate(notes_)]
    return mix(0.42 * k, *c)


def parasite(ample):  # mode dieu : console qui déraille, sons carrés hachés
    d = 1.0 if ample else 0.34
    t = time(d)
    pas = 0.032
    suite = np.array([12, 24, 12, 19, 31, 24, 12, 27, 24, 12, 31, 36])
    f = note(suite[(t / pas).astype(int) % len(suite)])
    y = np.sign(np.sin(2 * np.pi * np.cumsum(f) / SR)) * (np.modf(t / pas)[0] < 0.72) * np.exp(-t / (0.12 if not ample else 0.35)) * meurt(t)
    y = np.round(y[(np.arange(len(t)) // 5) * 5] * 6) / 6  # son écrasé, comme un vieux jeu
    return mix(d + 0.1, (0.01, band(y, 250, 5500) * 0.4), (0.06, metal(24, 0.05, 0.4)))


def ailes(ample):  # anges : voix courte et harpe haute
    k = 3 if ample else 1
    voix = choir((12, 16, 19), 0.4 * k, 0.015, 0.3 * k)
    return mix(0.45 * k, (0.01, niveau(voix) * 0.5), *[(0.03 + 0.04 * i, corde(s, 0.35 * k, 0.45), (-0.5, 0.5)[i % 2]) for i, s in enumerate((24, 28, 31))])


def neant(ample):  # trou noir : tout est aspiré, puis un gong immense
    k = 3 if ample else 1
    t = time(0.42 * k)
    gong = ring(0.42 * k, [note(-12) * m for m in (1, 1.51, 2.26, 3.37, 4.9, 6.8)], [0.16 * k, 0.13 * k, 0.1 * k, 0.08 * k, 0.05 * k, 0.03 * k], [0.7, 0.5, 0.5, 0.4, 0.3, 0.2])
    tombe = np.sin(2 * np.pi * np.cumsum(note(12) * 2 ** (-t / (0.16 * k))) / SR) * np.exp(-t / (0.1 * k)) * meurt(t)
    return mix(0.45 * k, (0, gong * 0.6), (0.02, tourne(np.stack([tombe, tombe]), lambda x: x * 4) * 0.4), (0.06, bell(note(28), 0.3 * k, 0.06 * k, 0.3)))


# rang : (à partir de ce combo, matière, poids du toum, en mots)
RANGS = [
    ("x1", rond, 1.0, "Rond"),
    ("x10", lambda ample: rond(ample, True), 1.12, "Rond, plus lourd"),
    ("x20", givre, 1.15, "givre : clochettes de glace"),
    ("x50", cristal, 1.2, "cristal qui chante"),
    ("x100", divin, 1.25, "or : harpe et cuivre"),
    ("x150", braise, 1.35, "supernova : explosion et braises"),
    ("x200", infini, 1.25, "ruban qui fait une boucle"),
    ("x250", foudre, 1.3, "électricité"),
    ("x300", sombre, 1.45, "cloche sombre et fêlée"),
    ("x350", cosmos, 1.3, "poussière d'étoiles"),
    ("x400", parasite, 1.3, "console qui déraille"),
    ("x450", ailes, 1.35, "voix d'ange et harpe"),
    ("x500", neant, 1.6, "trou noir : gong immense"),
]


def coup(rang=1):  # une esquive
    _, matiere, poids, _ = RANGS[rang - 1]
    frappe, m = toum(0.32, poids) * 0.8, matiere(False)
    return coupe(mix(0.4, (0, frappe), (0, m if rang <= 2 else niveau(m, 0.62))), 0.37)  # rangs 1 et 2 : validés tels quels


def figure():  # deux coups collés, le second plus haut
    return mix(0.52, (0, niveau(coup(), 0.75)), (0.1, monte(niveau(coup(2)), 5)))


def grand(d=1.1, force=1.0):  # le même geste, plus lourd, et le métal résonne enfin
    accord = [(0.05 + 0.03 * i, metal(s, 0.32, 0.45, d - 0.1), -0.5 + 0.33 * i) for i, s in enumerate((12, 16, 19, 24))]
    grave = dur(glide(0.5, 480, 82, 0.085, 0.03), 2.6)
    return dur(mix(d, (0, toum(0.4, 1.3) * 1.7), (0, grave * 0.55 * force), *accord, *[(at, metal(s, 0.07, v), 0) for at, s, v in REBONDS]), 1.7)


def palier(n):  # rang 1 à 3 : rafale puis gros coup ; à partir de x50 : trois coups éclair ; toujours dans la matière du rang
    ordre = min(n, 5)
    if n <= 3:
        pas, notes_, t = PAS, (0, 4, 7, 12)[: n + 1], (n + 1) * PAS + 0.06
        d = 0.8 + 0.12 * n
    else:
        pas, notes_, t, d = 0.05, (0, 7, 12), ECLAIR, 1.25 + 0.03 * n
    gros = grand(d, 0.8 + 0.1 * n if n <= 2 else 0.7 + 0.1 * ordre + 0.03 * n)
    if n >= 3:  # la matière éclate avec le gros coup, et prend toute la place dans les hauts rangs
        gros = mix(d, (0, gros), (0, niveau(RANGS[n - 1][1](True), 0.55 + 0.03 * n)))
    if n >= 6:  # de plus en plus de monde derrière
        accord = (-12, -5, 0, 7) if n in (9, 13) else (0, 4, 7, 12)
        gros = mix(d, (0, gros), (0.02, sum(saw(note(s), d - 0.05, 0.02, 0.3 + 0.02 * n, 0.18) for s in accord) * 0.05 * (n - 4) / 2))
    rafale = [(pas * i, coupe(monte(niveau(coup(n)), s), 0.2 if n > 3 else 0.4) * (0.55 + 0.07 * i)) for i, s in enumerate(notes_)]
    return mix(t + d, *rafale, (t, gros if n <= 2 else dur(gros, 1.5)))


def casse():  # le même coup à l'envers : il tombe, et les métaux dégringolent
    chute = [(0.05 + 0.055 * i, metal(s, 0.06, 0.62 - 0.07 * i), (-0.4, 0.4)[i % 2]) for i, s in enumerate((24, 18, 13, 7, 1))]
    return coupe(mix(0.6, (0, monte(toum(0.36, 1.5), -4) * 1.0), *chute), 0.52)


def fin():  # le total défile, un court silence, le mot claque
    base = niveau(coup())
    crans = [(DERNIER * (i / (COUPS - 1)) ** COURBE, coupe(monte(base, i * 1.25), 0.14) * (0.3 + 0.4 * i / (COUPS - 1))) for i in range(COUPS)]
    y = mix(MOT, *crans)
    y = y * np.clip((MOT - 0.07 - np.arange(y.shape[1]) / SR) / 0.03, 0, 1)
    return mix(MOT + 1.15, (0, y), (MOT, grand(1.1, 1.15) * 1.15))


SONS = {f"Hit{n}": dict(f=lambda n=n: coup(n), dit=f"Esquive dès {r[0]}, {r[3]}") for n, r in enumerate(RANGS, 1)}
SONS |= {"Trick": dict(f=figure, dit="Esquive en figure")}
SONS |= {f"Step{n}": dict(f=lambda n=n: palier(n), dit=f"Palier {'x5' if n == 1 else r[0]}, {r[3]}") for n, r in enumerate(RANGS, 1)}
SONS |= {"Break": dict(f=casse, dit="Combo cassé"), "End": dict(f=fin, dit="Le total défile, puis le mot claque", pic=MOT)}

if __name__ == "__main__":
    main(SONS, __file__)
