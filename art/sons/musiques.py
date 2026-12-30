# Musiques de fond : hub, cinq arènes, entraînement. Un seul thème, « Aura », rejoué dans l'univers de chaque lieu.
#   python art/sons/musiques.py [noms…] --vers <dossier>     (numpy ; un processus par morceau)
# Toutes bouclent sans raccord (les queues de la fin reviennent au début) et sont en ré avec un fa dièse : les combos
# tombent juste par-dessus. Arènes sombres : ré phrygien dominant (mi bémol, si bémol), jamais ré mineur.
import json, os, sys, wave
from concurrent.futures import ProcessPoolExecutor

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from studio import *
from voix import *
from combos import toum

# Le thème : (temps, note, durée) sur quatre mesures, puis sa réponse. Accords possibles : ré sol si- la, ou si- sol ré la.
THEME = [(0, 7, 0.7), (0.75, 12, 0.7), (1.5, 14, 0.45), (2, 16, 1.4), (3.5, 14, 0.45),
         (4, 12, 0.7), (4.75, 9, 0.7), (5.5, 7, 2.2),
         (8, 7, 0.7), (8.75, 12, 0.7), (9.5, 14, 0.45), (10, 19, 1.4), (11.5, 16, 0.45),
         (12, 14, 3.2)]
REPONSE = [(0, 7, 0.7), (0.75, 12, 0.7), (1.5, 14, 0.45), (2, 16, 1.4), (3.5, 19, 0.45),
           (4, 21, 0.7), (4.75, 19, 0.7), (5.5, 16, 1.2), (7, 14, 0.9),
           (8, 16, 0.7), (8.75, 14, 0.7), (9.5, 12, 0.45), (10, 9, 1.4), (11.5, 12, 0.45),
           (12, 14, 2.2), (14.5, 12, 0.5), (15, 14, 0.9)]
MAJ, MIN = (0, 4, 7), (0, 3, 7)


def sombre(s):  # le même air en phrygien dominant : mi → mi bémol, si → si bémol
    return s - 1 if s % 12 in (2, 9, 11) else s


def theme(m, piste, mesure, jeu, air=THEME, v=1.0, haut=0, noir=False, cote=0.0):  # jeu(note, durée en secondes)
    for b, s, d in air:
        m.joue(piste, mesure * 4 + b, jeu((sombre(s) if noir else s) + haut, d * m.t), v * (1.08 if b % 4 == 0 else 0.95), cote)


def serre(notes, centre=0):  # accord ramené autour d'une même hauteur : les voix bougent peu
    return sorted({(n - centre + 6) % 12 + centre - 6 for n in notes})


def hub():  # flottant et chaleureux : kalimba, piano électrique, basse ronde
    m = Morceau(92, 24, swing=0.22)
    acc = [(0, (0, 4, 7, 11, 14)), (-3, (0, 3, 7, 10, 14)), (-7, (0, 4, 7, 11, 14)), (-5, (0, 5, 7, 10, 14))]  # ré, si-, sol, la
    grille = [0, 2, 1, 3]  # ré sol si- la : celle du thème
    for b in range(24):
        r, q = acc[grille[b % 4]]
        o, sec = b * 4, b // 8
        calme = 16 <= b < 20
        notes = serre([r + x for x in q[1:]], 5)
        for at, d, v in ((0, 1.6, 1), (2.5, 1.2, 0.7)):
            for i, n in enumerate(notes):
                m.joue("piano", o + at + 0.02 * i, piano_e(n, d * m.t), v, humain=0.006)
        for n in serre([r, r + q[2]], -5):
            m.joue("nappe", o, voix(n, 4 * m.t, 0.7, True), 1)
        g = r - 12 if r > -6 else r - 0
        g = g - 12 if g > -10 else g
        for at, s, d in ((0, 0, 1.2), (1.75, 0, 0.2), (2.5, 7, 0.4), (3.5, 12, 0.35)) if b % 2 else ((0, 0, 1.4), (2.5, 0, 0.6), (3.25, -5 if g > -16 else 7, 0.6)):
            m.joue("basse", o + at, basse(g + s, d * m.t), 1)
        if not calme:
            for at in (0, 2.5) if b % 2 else (0, 1.75, 2.5):
                m.grosse("batterie", o + at, kick("rond"), 1 if at == 0 else 0.75)
            for at in (1, 3):
                m.joue("batterie", o + at, caisse("bord"), 0.5)
                m.joue("batterie", o + at, caisse("claps"), 0.28)
        for k in range(16):
            m.joue("grain", o + k / 4, oeuf(k % 3), (0.9, 0.35, 0.6, 0.4)[k % 4], 0.35)
        for k in (0.75, 2.25, 3.5) if b % 2 else (1.5, 3.25):
            m.joue("grain", o + k, bloc((880, 660, 990)[int(k * 4) % 3]), 0.5, -0.4)
        if b % 2 == 1:
            for i, s in enumerate((24, 28, 31, 26)):
                m.joue("eclats", o + 2 + i / 2, bell(note(s if (s - r) % 12 != 1 else s + 2), 1.4, 0.5, 0.3), 0.6, -0.7 + 0.45 * i)
    for b, air in ((4, THEME), (8, THEME), (12, REPONSE), (20, THEME)):
        theme(m, "theme", b, lambda s, d: kalimba(s), air)
        if b in (8, 12):
            theme(m, "double", b, lambda s, d: flute(s, d * 0.95), air, haut=0)
    for i in range(32):  # passage calme : arpège de harpe
        r, q = acc[grille[(16 + i // 8) % 4]]
        m.joue("theme", 64 + i / 2, harpe([r + x for x in q][(0, 2, 3, 4, 2, 4, 3, 1)[i % 8]] + 12), 0.7, 0.5 * (-1) ** i)
    return m.mixe({"batterie": (-3, dict(part=0.06, salle=0.6)), "basse": (-4.5, dict(creux=0.55)), "piano": (-9, dict(bas=160, part=0.25, creux=0.75)), "nappe": (-15, dict(bas=200, part=0.5, salle=2.4)),
                   "grain": (-17, dict(part=0.1, salle=0.6)), "eclats": (-19, dict(part=0.5, salle=2.4, echo=0.75)), "theme": (-6, dict(bas=200, part=0.28, salle=1.6, echo=0.75)), "double": (-14, dict(part=0.45, salle=2.2))})


def stade():  # stade de foot : le kop chante le thème, tambour, mains, « hey ! » ; cuivres et basse derrière
    m = Morceau(120, 32)
    tribune = foule_vive(m.n / SR, 45, "joie", lambda u: 0.45 + 0.55 * max(0, np.sin(TAU * (2 * u - 0.2))), 0.8, 1.8, 0.35)
    m.pistes["public"] = tribune[:, : m.n]
    a = [(0, MAJ), (0, MAJ), (-2, MAJ), (-7, MAJ)]  # ré ré do sol : riff
    c = [(0, MAJ), (-7, MAJ), (-3, MIN), (-5, MAJ)]  # ré sol si- la : thème
    for b in range(32):
        s = b // 8
        air = s in (1, 3)
        r, q = (c if air else a)[b % 4]
        o = b * 4
        repos = s == 2 and b % 8 < 4
        for at in (0, 1, 2, 3) if not repos else (0, 2):
            m.grosse("batterie", o + at, kick("club"), 1)
        for at in (1, 3):
            m.joue("batterie", o + at, caisse("nette"), 0.75)
            m.joue("mains", o + at, caisse("claps"), 1)
        if not repos:
            m.joue("batterie", o + 3.75, caisse("nette", 1), 0.25)
        for at in ((0, 1, 2, 2.5, 3) if b % 2 == 0 else (0, 1, 1.5, 2, 3)):  # gros tambour du kop
            m.joue("kop", o + at, tambour(64, 0.7), 1 if at in (0, 2) else 0.75)
        for at in ((1, 3) if air else (1, 2.5, 3)):
            m.joue("mains", o + at, mains(), 1.3)
        if not air and b % 2 == 1:
            m.joue("cris", o + 3, hey(), 1), m.joue("cris", o + 3.5, hey(), 0.7)
        if air and b % 4 == 3:
            m.joue("cris", o + 3, hey(), 1)
        for k in range(16):
            m.joue("aigus", o + k / 4, charley(k % 4 == 2, k % 3), (0.6, 0.35, 0.8, 0.4)[k % 4], 0.3)
        g = r - 12
        riff = ((0, 0, 0.4), (0.75, 0, 0.18), (1.25, 12, 0.15), (1.5, 0, 0.2), (2, 0, 0.35), (2.75, 10, 0.18), (3, 7, 0.2), (3.5, 12, 0.2)) if b % 2 == 0 else ((0, 0, 0.4), (0.75, 12, 0.15), (1.5, 0, 0.2), (1.75, 0, 0.15), (2.5, 7, 0.3), (3, 10, 0.2), (3.25, 12, 0.15), (3.5, 7, 0.2))
        if r in (-2, -7):  # sur do et sol, la septième mineure sort du ton : sixte à la place
            riff = tuple((x, 9 if n == 10 else n, d) for x, n, d in riff)
        for at, n, d in riff:
            m.joue("basse", o + at, basse(g + n if g + n > -20 else g + n + 12, d * m.t, "slap"), 1)
        ac = serre([r + x for x in q], 5)
        for k, v in ((0.5, 0.5), (1.25, 0.8), (1.75, 0.5), (2.5, 0.9), (3.25, 0.7), (3.75, 0.4)):
            for n in ac:
                m.joue("guitare", o + k, guitare(n + 12, 0.07), v, -0.55)
        if not air:
            for at, d in ((0, 0.18), (1.5, 0.16), (1.75, 0.3)) if b % 2 == 0 else ((0.5, 0.14), (2.5, 0.16), (3, 0.45)):
                for n in ac + [ac[0] + 12]:
                    m.joue("cuivres", o + at, cuivre(n, d * m.t * 2), 0.9)
        else:
            for n in ac:
                m.joue("orgue", o, cordes(n, 3.8 * m.t, 0.05, 1800), 1)
        if b % 8 == 7:  # relance
            for k in range(8):
                m.joue("batterie", o + 2 + k / 4, caisse("nette", k % 2), 0.3 + 0.07 * k)
        if b % 8 == 0:
            m.joue("aigus", o, cymbale(), 1.1)
    for b, air in ((8, THEME), (12, REPONSE), (24, THEME), (28, REPONSE)):
        theme(m, "air", b, lambda s, d: cuivre(s, d * 0.9, 1.2), air)
        if b >= 24:
            theme(m, "air", b, lambda s, d: cuivre(s - 12, d * 0.9), air, 0.6)
    chante = lambda haut: lambda n, d: chant(n + haut, max(0.12, d * 0.92), 16, "o")
    for b, air in ((8, THEME), (12, REPONSE), (24, THEME), (28, REPONSE)):  # « oh, oh-oh, ohhh »
        theme(m, "kop chante", b, chante(0), air)
        if b >= 24:
            theme(m, "kop chante", b, lambda n, d: chant(n, max(0.12, d * 0.92), 12, "a"), air, 0.7)
    for b in (16, 20):  # pont : ils chantent seuls, juste le tambour et les mains
        theme(m, "kop chante", b, chante(0), THEME, 1.1)
    for at, d in ((31, 0.7), (63.5, 0.4), (95, 0.9)):
        m.joue("cris", at, sifflet(d), 0.35, 0.5)
    for k in range(16):  # pont : le public tape « boum boum clap »
        for at, x in ((0, tambour(80, 0.5)), (0.5, tambour(80, 0.5)), (1, caisse("claps", 1))):
            m.joue("mains", 64 + k * 2 + at, x, 1.2)
    for k in range(4):
        theme(m, "pont", 16 + 2 * k, lambda s, d: marimba(s, 0.5), THEME[:5], 0.8)
    return m.mixe({"batterie": (-5, dict(part=0.08, salle=0.7)), "mains": (-9, dict(part=0.35, salle=1.8)), "kop": (-6, dict(part=0.25, salle=1.6)), "kop chante": (-3.5, dict(bas=110, part=0.35, salle=1.9)), "cris": (-8, dict(bas=130, part=0.35, salle=1.8)), "public": (-12, dict(bas=160)), "basse": (-6, dict(creux=0.45)), "aigus": (-17, {}), "guitare": (-18, dict(bas=350, part=0.1, salle=0.7)),
                   "cuivres": (-9.5, dict(bas=180, part=0.22, salle=1.3)), "orgue": (-15, dict(bas=200, part=0.2, creux=0.5)), "air": (-9, dict(bas=180, part=0.25, salle=1.5)), "pont": (-10, dict(part=0.3))})


def foret():  # forêt enchantée : marimba, harpe, flûte, percussions à la main ; ré lydien (sol dièse)
    m = Morceau(104, 32, swing=0.1)
    a = [(0, MAJ), (2, MAJ), (-7 + 12 - 12, MAJ), (0, MAJ)]  # ré mi/ré sol ré
    c = [(0, MAJ), (-7, MAJ), (-3, MIN), (-5, MAJ)]
    for b in range(32):
        s = b // 8
        air = s in (1, 3)
        r, q = (c if air else a)[b % 4]
        o = b * 4
        calme = s == 2 and b % 8 < 4
        ac = serre([r + x for x in q], 5)
        ost = (0, 2, 1, 2, 0, 1, 2, 1) if b % 2 else (0, 1, 2, 1, 2, 0, 1, 2)
        for k in range(8):
            m.joue("marimba", o + k / 2, marimba(ac[ost[k]] + (12 if k in (3, 6) else 0)), (1, 0.6, 0.8, 0.6, 0.9, 0.55, 0.8, 0.6)[k], -0.35 + 0.1 * k)
            if k % 2:
                m.joue("marimba", o + k / 2 + 0.25, marimba(ac[(ost[k] + 1) % 3] + 12), 0.35, 0.4)
        for i, n in enumerate(sorted(ac + [x + 12 for x in ac])):
            m.joue("harpe", o + (i * 0.09 if b % 2 == 0 else 2 + i / 4), harpe(n), 0.8, -0.6 + 0.24 * i)
        g = -12 if (not air and b % 4 == 1) else (r - 12 if r > -9 else r)
        for at, n, d in ((0, 0, 0.9), (1.5, 7, 0.4), (2, 0, 0.6), (3.5, 7 if g > -17 else 12, 0.35)):
            m.joue("basse", o + at, basse(g + n if g + n > -20 else g + n + 12, d * m.t), 1 if at in (0, 2) else 0.7)
        for n in ac[:2]:
            m.joue("nappe", o, cordes(n, 4 * m.t, 0.5, 1700), 1)
        if not calme:
            for at, f, sec, v in ((0, 130, 0, 1), (0.75, 220, 1, 0.5), (1, 220, 0, 0.7), (1.75, 165, 1, 0.5), (2, 130, 0, 0.8), (2.5, 220, 1, 0.6), (3, 220, 0, 0.8), (3.25, 165, 1, 0.45), (3.5, 165, 0, 0.7)):
                m.joue("mains", o + at, main_(f, bool(sec)), v, -0.25 if f < 200 else 0.25)
            m.grosse("graves", o, kick("rond"), 1)
            m.grosse("graves", o + 2, kick("rond"), 0.8)
            m.joue("graves", o + 1, caisse("bord"), 0.35), m.joue("graves", o + 3, caisse("bord"), 0.4)
        for k in range(8):
            m.joue("grain", o + k / 2, oeuf(k % 3), 0.5 if k % 2 == 0 else 0.9, 0.5)
        for k in ((1.5, 1100), (2.25, 820), (3.75, 1100)) if b % 2 else ((0.5, 820), (2.75, 1100)):
            m.joue("grain", o + k[0], bloc(k[1]), 0.6, -0.55)
        if b % 4 == 3:
            for i, n in enumerate((31, 28, 26, 24, 19)):
                m.joue("eclats", o + 2 + i / 4, bell(note(n), 1.6, 0.5, 0.3), 0.7, 0.8 - 0.4 * i)
    for b, air in ((8, THEME), (12, REPONSE), (24, THEME), (28, REPONSE)):
        theme(m, "flute", b, lambda s, d: flute(s, d), air)
        if b >= 24:
            theme(m, "cloches", b, lambda s, d: kalimba(s + 12), air, 0.6, cote=0.35)
            theme(m, "nappe", b, lambda s, d: voix(s, d, 0.08), air, 0.9)
    for b in (16, 20):  # passage calme : la flûte pose des questions
        for at, s, d in ((0, 19, 1.4), (1.5, 18, 0.45), (2, 16, 1.8), (6, 14, 0.7), (6.75, 16, 0.7), (7.5, 18, 0.5), (8, 19, 2.6), (12, 16, 1.4), (13.5, 14, 0.45), (14, 12, 1.6)):
            m.joue("flute", b * 4 + at, flute(s, d * m.t), 0.75)
    return m.mixe({"graves": (-5, dict(part=0.1, salle=0.8)), "mains": (-7.5, dict(part=0.18, salle=1.0)), "basse": (-6, dict(creux=0.6)), "marimba": (-8, dict(bas=140, part=0.2, salle=1.4)), "harpe": (-13, dict(bas=180, part=0.35, salle=2.2)),
                   "nappe": (-14, dict(bas=200, part=0.4, salle=2.4)), "grain": (-17, dict(part=0.12)), "eclats": (-19, dict(part=0.6, salle=2.6, echo=0.75)), "flute": (-6, dict(bas=220, part=0.35, salle=2.2, echo=0.75)), "cloches": (-13, dict(part=0.4, salle=2.2))})


def neon():  # ville néon : techno filtrée, voix de robot, borne d'arcade
    m = Morceau(124, 32)
    c = [(-3, MIN), (-7, MAJ), (0, MAJ), (-5, MAJ)]  # si- sol ré la
    coupures = (0, 0.75, 1.5, 2.25, 3, 3.5)
    for b in range(32):
        s = b // 8
        r, q = c[b % 4]
        o = b * 4
        casse, air = s == 2, s in (1, 3)
        ac = serre([r + x for x in q], 5)
        monte_ = (b % 8) / 7  # le filtre s'ouvre pendant huit mesures
        if not casse or b % 8 >= 4:
            for at in range(4):
                m.grosse("batterie", o + at, kick("club"), 1)
        else:
            m.coups += [o + x for x in range(4)]
        if not casse:
            for at in (1, 3):
                m.joue("caisse", o + at, caisse("claps"), 1), m.joue("caisse", o + at, caisse("nette"), 0.7)
            for at in range(4):
                m.joue("aigus", o + at + 0.5, charley(True), 1, 0.1)
            for k in range(16):
                m.joue("aigus", o + k / 4, charley(False, k % 3), 0.55 if k % 2 else 0.3, -0.3)
        g = r - 12 if r > -6 else r
        ligne_ = ((0, 0), (0.5, 12), (0.75, 0), (1.25, 0), (1.5, 12), (2, 0), (2.5, 12), (2.75, 10 if r in (-3, -5, 0) else 9), (3.25, 7), (3.5, 12), (3.75, 0))
        for at, n in ligne_:  # basse disco, qui saute d'octave
            m.joue("basse", o + at, basse(g + n, 0.2 * m.t if n else 0.32 * m.t, "slap" if air else "neon"), 1 if at % 1 == 0 else 0.8)
        fc = round(400 * 2 ** (3.6 * (monte_ if not air else 1)), -2)
        for at in coupures:  # boucle de disque : accords hachés, derrière un filtre
            for n in ac + [ac[0] + 12]:
                m.joue("boucle", o + at, supersaw(n, 0.3 * m.t, fc, 0.0, 0.004, 0.03), 1)
        gamme = [n + 12 for n in ac] + [ac[0] + 24]
        for k in range(16):  # borne d'arcade
            if s == 0 and b < 4 and k % 2:
                continue
            m.joue("arcade", o + k / 4, puce(gamme[(0, 1, 2, 3, 2, 1, 3, 2)[(k + 2 * (b % 2)) % 8]] + (12 if k % 8 == 6 else 0), 0.09, 0.125 if s % 2 else 0.25), 1 if k % 4 == 0 else 0.65, 0.5 * (-1) ** k)
        if b % 4 == 3:  # « pièce insérée », niveau gagné
            for k, n in enumerate((24, 28, 31, 36)):
                m.joue("arcade", o + 3 + k / 8, puce(n, 0.1, 0.5), 1.2, 0.6)
        if casse:  # le robot parle en accords
            for at, d, mot in ((0, 0.7, "ae"), (1, 0.4, "o"), (1.5, 0.9, "ui"), (3, 0.6, "a")):
                for n in ac:
                    m.joue("robot", o + at, robot(n, d * m.t, mot), 0.7)
        if b % 8 == 7:
            for k in range(16):
                m.joue("caisse", o + k / 4, caisse("nette", k % 2), 0.12 + 0.045 * k)
            m.joue("souffle", o, forme(vent(4 * m.t, lambda t: 300 * 2 ** (4.2 * t / (4 * m.t)), 0.8), (0, 0), (3.9 * m.t, 1), (4 * m.t, 0)), 1)
        if b % 8 == 0:
            m.joue("souffle", o, cymbale(2.4), 0.9)
    mots = ("ao", "e", "oi", "ae", "u")
    for b, air in ((8, THEME), (12, REPONSE), (24, THEME), (28, REPONSE)):  # le robot chante le thème
        for i, (at, n, d) in enumerate(air):
            m.joue("robot", b * 4 + at, robot(n, d * m.t * 0.92, mots[i % 5]), 1.2)
            m.joue("robot", b * 4 + at, robot(n - 12, d * m.t * 0.92, mots[i % 5]), 0.6)
            if b >= 24:
                m.joue("solo", b * 4 + at, lead(n + 12, d * m.t * 0.9, "neon", n + 10), 1)
                m.joue("solo", b * 4 + at, puce(n + 12, min(0.3, d * m.t), 0.5), 0.5)
    return m.mixe({"batterie": (-1.5, {}), "caisse": (-8, dict(part=0.12, salle=0.8)), "aigus": (-15, {}), "basse": (-3.5, dict(creux=0.25)), "boucle": (-8, dict(bas=170, part=0.12, salle=1, creux=0.15)), "arcade": (-12, dict(bas=300, part=0.1, echo=0.75, creux=0.5)),
                   "robot": (-4.5, dict(bas=150, part=0.14, salle=1.1, echo=0.75, creux=0.75)), "solo": (-11, dict(bas=300, part=0.2, creux=0.6)), "souffle": (-17, dict(part=0.3, salle=2))}, -15.5)


def colisee():  # arène antique : tambours de guerre, cordes en marche, cuivres et choeur
    m = Morceau(112, 32)
    for b in range(0, 32, 4):
        fort = 1 if b % 8 == 0 else 0.6
        o = b * 4
        m.joue("elan", o - 2, forme(vent(2 * m.t, lambda t: 200 * 2 ** (4.6 * t / (2 * m.t))), (0, 0), (1.95 * m.t, 1), (2 * m.t, 0)), fort)
        for x in (toum(0.4, 1.8), boum(2, 1.2), tambour(44, 1.6, 1.3)):
            m.joue("impact", o, niveau(x), fort)
        for n in (-24, -12, -5, 0, 4, 7, 12):
            m.joue("grand", o, cuivre(n, 1.6 * m.t, 1.3), fort)
            if n >= -5:
                m.joue("grand", o, voix(n, 2.2 * m.t, 0.04), 1.6 * fort)
        for i, n in enumerate((12, 16, 19, 24)):
            m.joue("eclats", o + i / 4, bell(note(n), 1.5, 0.5, 0.5), fort, -0.6 + 0.4 * i)
    m.pistes["public"] = foule_vive(m.n / SR, 45, "rage", lambda u: 0.4 + 0.6 * max(0, np.sin(TAU * (2 * u - 0.2))), 0.7, 2.4, 0.4)[:, : m.n]
    a = [(0, MAJ), (1, MAJ), (0, MAJ), (-2, MIN)]  # ré mib ré do-
    c = [(0, MAJ), (-7, MIN), (0, MAJ), (-11, MAJ)]  # ré sol- ré mib
    for b in range(32):
        s = b // 8
        air = s in (1, 3)
        r, q = (c if air else a)[b % 4]
        o = b * 4
        calme = s == 2 and b % 8 < 4
        for at, f, v in ((0, 55, 1), (0.75, 78, 0.55), (1.5, 78, 0.6), (2, 55, 0.9), (3, 78, 0.7), (3.5, 98, 0.6), (3.75, 98, 0.5)) if not calme else ((0, 55, 1), (2.5, 55, 0.6)):
            if f == 55:
                m.coups.append(o + at)
            m.joue("tambours", o + at, tambour(f), v, 0 if f == 55 else (0.5 if f > 80 else -0.5))
        for k in range(16):  # seconde ligne de tambours, serrée
            if not calme and k % 4:
                m.joue("tambours", o + k / 4, tambour(98 if k % 2 else 86, 0.45), 0.22 + 0.1 * (k % 4 == 3) + 0.12 * (s == 3), 0.6 * (-1) ** k)
        if s in (1, 3) or b % 4 == 3:
            m.joue("cris", o + 3, hey(50, True), 1)
            if s == 3:
                m.joue("cris", o + 1, hey(50, True), 0.7)
        if not calme:
            for at in (1, 3):
                m.joue("fer", o + at, ring(0.5, [1130, 1710, 2590, 3480], [0.12, 0.09, 0.06, 0.04], [0.6, 0.5, 0.4, 0.25]), 0.8, 0.3)
                m.joue("tambours", o + at, caisse("large"), 0.35)
            for k in range(16):
                m.joue("grain", o + k / 4, bloc(520 if k % 4 else 700), (0.9, 0.3, 0.5, 0.45)[k % 4], 0.45)
        base = r - 12 if r > -8 else r
        for k in range(8):
            m.joue("marche", o + k / 2, cordes(base + (0, 0, 7, 0, 0, 7, 0, 12 if q == MAJ else 7)[k], 0.2 * m.t, 0.012, 2600), 1.1 if k % 4 == 0 else 0.75)
        m.joue("basse", o, basse(base if base > -13 else base + 0, 1.8 * m.t), 1), m.joue("basse", o + 2, basse(base, 1.4 * m.t), 0.8)
        ac = serre([r + x for x in q], 0)
        for n in ac:
            m.joue("choeur", o, voix(n, 3.8 * m.t, 0.2, not air), 1)
        if not air and not calme:
            for at, d in ((0, 0.5), (0.75, 0.2), (1.5, 1.4)) if b % 2 == 0 else ((2, 0.3), (2.5, 0.3), (3, 0.8)):
                for n in [base] + ac[:2]:
                    m.joue("cuivres", o + at, cuivre(n, d * m.t, 0.9), 1)
        if b % 8 == 7:
            for k in range(8):
                m.joue("tambours", o + 2 + k / 4, tambour(78 + 8 * (k % 2)), 0.35 + 0.08 * k, -0.4 + 0.1 * k)
        if b % 8 == 0:
            m.joue("grain", o, cymbale(3), 1.6)
    for b, air in ((8, THEME), (12, REPONSE), (24, THEME), (28, REPONSE)):
        theme(m, "air", b, lambda s, d: cuivre(s - 12, d * 0.95, 1.1), air, noir=True)
        if b >= 24:
            theme(m, "air", b, lambda s, d: cuivre(s, d * 0.95), air, 0.7, noir=True)
            theme(m, "choeur", b, lambda s, d: voix(s, d, 0.06), air, 1.5, noir=True)
    for b in (16, 20):  # passage calme : harpe seule, presque une lyre
        for at, s in enumerate((0, 7, 12, 13, 16, 13, 12, 7, 1, 8, 13, 17, 20, 17, 13, 8, 0, 7, 12, 16, 19, 16, 12, 7, -2, 3, 10, 13, 15, 13, 10, 3)):
            m.joue("lyre", b * 4 + at / 2, harpe(s), 1 if at % 4 == 0 else 0.7, 0.3 * (-1) ** at)
    return m.mixe({"elan": (-13, dict(part=0.3, salle=2)), "impact": (-3, dict(part=0.25, salle=2.6)), "grand": (-5, dict(part=0.35, salle=2.8)), "eclats": (-17, dict(part=0.5, salle=2.8)), "cris": (-9, dict(bas=120, part=0.4, salle=2.4)), "public": (-15, dict(bas=150)), "tambours": (-2, dict(part=0.22, salle=1.8)), "fer": (-20, dict(part=0.4, salle=2)), "grain": (-20, dict(part=0.2)), "marche": (-9, dict(bas=70, part=0.18, salle=1.5)), "basse": (-7, dict(creux=0.6)),
                   "choeur": (-10, dict(bas=150, part=0.45, salle=2.8)), "cuivres": (-8.5, dict(part=0.25, salle=2)), "air": (-4, dict(bas=100, part=0.28, salle=2.2)), "lyre": (-8, dict(part=0.35, salle=2.4))}, -15)


def inferno():  # la lave : basse saturée, batterie lourde et lente, charleys qui courent, choeur, cloche
    m = Morceau(140, 32)
    a = [(0, MAJ), (0, MAJ), (1, MAJ), (-2, MIN)]
    c = [(0, MAJ), (-7, MIN), (0, MAJ), (-11, MAJ)]
    for b in range(32):
        s = b // 8
        air = s in (1, 3)
        r, q = (c if air else a)[b % 4]
        o = b * 4
        calme = s == 2 and b % 8 < 4
        base = r - 12 if r > -8 else r
        if not calme:
            for at in ((0, 0.75, 2.5) if b % 2 == 0 else (0, 1.5, 2.75, 3.5)):
                m.grosse("batterie", o + at, kick("lourd"), 1 if at == 0 else 0.8)
            m.joue("batterie", o + 2, caisse("large"), 0.95), m.joue("batterie", o + 2, caisse("claps"), 0.6)
        else:
            m.grosse("batterie", o, kick("lourd"), 0.9)
        for k in range(8):
            m.joue("aigus", o + k / 2, charley(k == 5, k % 3), 0.9 if k % 2 == 0 else 0.6, 0.3)
        for k in ((3, 3.17, 3.33, 3.5, 3.67, 3.83) if b % 4 == 3 else (1.25, 1.75) if b % 2 else (3.25, 3.5, 3.75)):
            m.joue("aigus", o + k, charley(False, 1), 0.7, -0.3)
        for at, n, d in ((0, 0, 0.65), (0.75, 0, 0.4), (1.5, 0, 0.3), (2.5, 0, 0.4), (3, 1 if r == 0 else 0, 0.4), (3.5, 0, 0.4)):
            m.joue("basse", o + at, basse(base + n, d * m.t, "sale"), 1)
        ac = serre([r + x for x in q], 0)
        for n in ac:
            m.joue("choeur", o, voix(n, 3.9 * m.t, 0.1, True), 1)
            if air:
                m.joue("choeur", o, voix(n + 12, 3.9 * m.t, 0.25), 0.4)
        tour_ = (ac + [ac[0] + 12])
        for k in range(16 if not air else 8):  # l'orgue court : main droite de toccata
            n = tour_[(3, 2, 1, 2, 3, 2, 1, 0)[k % 8]] + (12 if k < 8 or air else 0)
            m.joue("orgue", o + (k / 4 if not air else k / 2), orgue(n, (0.2 if not air else 0.4) * m.t), 1 if k % 4 == 0 else 0.75, 0.2)
        for n in (base, base - 12 if base > -13 else base):  # pédalier
            m.joue("pedale", o, orgue(n, 3.7 * m.t, 0.5), 1)
        for n in ac:
            m.joue("tenue", o, orgue(n, 3.8 * m.t, 0.8), 1)
        if b % 4 == 0:
            m.joue("cloche", o, cloche_d_airain(0), 1)
            m.joue("aigus", o, cymbale(2.6, 1), 1.5)
        if not air and not calme:
            for at, sl, d in ((0, 12, 0.6), (0.75, 13, 0.4), (1.25, 12, 0.6), (2, 7, 0.6)) if b % 4 in (0, 1) else ((0, 13, 0.6), (0.75, 16, 0.4), (1.25, 13, 0.6), (2, 12, 1.2)) if b % 4 == 2 else ((0, 10, 1.2), (1.5, 8, 0.6), (2.25, 7, 1.2)):
                m.joue("air", o + at, cuivre(sl - 12, d * m.t, 1.2), 0.9)
        if b % 8 == 7:
            for k in range(8):
                m.joue("batterie", o + 2 + k / 4, tambour(70 + 6 * k, 0.6), 0.5 + 0.06 * k, -0.4 + 0.1 * k)
    for b, air in ((8, THEME), (12, REPONSE), (24, THEME), (28, REPONSE)):
        av = [None] + [sombre(x[1]) for x in air[:-1]]
        for (at, s, d), p in zip(air, av):
            m.joue("air", b * 4 + at, lead(sombre(s), d * m.t * 0.95, "sale", p), 0.9)
            m.joue("air", b * 4 + at, cuivre(sombre(s) - 12, d * m.t * 0.95, 1.2), 0.7)
    for b in (16, 20):  # l'orgue seul joue le thème, à pleins jeux
        theme(m, "solo", b, lambda s, d: orgue(s, d * 0.95) + orgue(s + 12, d * 0.95) * 0.5, THEME, 1, noir=True)
        theme(m, "cloche", b, lambda s, d: bell(note(s), 1.6, 0.5, 0.6), THEME, 0.4, noir=True)
    for b in (8, 24):
        theme(m, "solo", b, lambda s, d: orgue(s, d * 0.95), THEME, 0.7, noir=True)
    for at in (30.5, 62, 95):  # une plainte avant chaque grande partie
        m.joue("plainte", at, cri("plainte"), 1, rng.uniform(-0.7, 0.7))
    return m.mixe({"batterie": (-1.5, dict(part=0.12, salle=1.2)), "aigus": (-17, {}), "basse": (-3.5, dict(creux=0.3)), "choeur": (-13, dict(bas=140, part=0.45, salle=3)), "orgue": (-8, dict(bas=160, part=0.3, salle=2.6, creux=0.7)), "pedale": (-10, dict(part=0.25, salle=2.6, creux=0.5)), "tenue": (-12, dict(bas=130, part=0.35, salle=3, creux=0.6)), "solo": (-5.5, dict(bas=120, part=0.35, salle=3)), "plainte": (-15, dict(bas=200, part=0.7, salle=3.2)),
                   "cloche": (-13, dict(part=0.45, salle=3)), "air": (-5.5, dict(bas=110, part=0.22, salle=1.8, creux=0.8))}, -15.5)


def entrainement(chaud):  # deux couches jouées ensemble : la seconde s'ajoute en bonus ; 0,6 s par temps (Config.Training.Free.Beat)
    m = Morceau(100, 16, swing=0.14)
    c = [(0, MAJ), (-7, MAJ), (-3, MIN), (-5, MAJ)]
    for b in range(16):
        r, q = c[b % 4]
        o = b * 4
        ac = serre([r + x for x in q], 5)
        g = r - 12 if r > -6 else r
        if chaud:
            for at in range(4):
                m.grosse("batterie", o + at, kick("club"), 0.8)
                m.joue("aigus", o + at + 0.5, charley(True), 0.9)
            for k in range(16):
                m.joue("arpege", o + k / 4, supersaw((ac + [ac[0] + 12])[(0, 2, 1, 3)[k % 4]] + 12, 0.1, 4500, 0.08, 0.004, 0.05), 1 if k % 4 == 0 else 0.7, 0.5 * (-1) ** k)
            for at in (0, 0.75, 1.5, 2.5, 3.25):
                m.joue("basse", o + at, basse(g + 12, 0.4 * m.t, "sale"), 1)
                for n in ac:
                    m.joue("cuivres", o + at, cuivre(n, 0.22, 1.1), 0.8)
            continue
        for at in (0, 1.75, 2) if b % 2 == 0 else (0, 2, 2.75):
            m.grosse("batterie", o + at, kick("club"), 1 if at in (0, 2) else 0.7)
        for at in (1, 3):
            m.joue("batterie", o + at, caisse("claps"), 0.8), m.joue("batterie", o + at, caisse("nette"), 0.5)
        for k in range(16):
            m.joue("aigus", o + k / 4, charley(False, k % 3) if k % 2 else oeuf(k % 3), (0.5, 0.4, 0.9, 0.4)[k % 4], 0.3)
        for at, n, d in ((0, 0, 0.6), (0.75, 0, 0.2), (1.5, 12, 0.3), (2, 0, 0.4), (2.75, 7, 0.2), (3.25, 12, 0.2), (3.5, 7, 0.35)):
            m.joue("basse", o + at, basse(g + n, d * m.t, "slap"), 1)
        for at in (0.75, 1.5, 2.75, 3.5):
            for n in ac:
                m.joue("accords", o + at, piano_e(n, 0.12, 1.0), 0.9, 0)
        for at, f in ((0.5, 220), (1.25, 165), (2.5, 220), (3.75, 220)):
            m.joue("mains", o + at, main_(f, at in (1.25, 3.75)), 0.8, 0.35)
    if chaud:
        return m.mixe({"batterie": (-4, {}), "aigus": (-15, {}), "basse": (-7, dict(bas=120, creux=0.35)), "arpege": (-9, dict(bas=250, part=0.2, creux=0.5, echo=0.75)), "cuivres": (-7, dict(bas=200, part=0.2, creux=0.6))}, -17)
    for b, air in ((0, THEME), (4, REPONSE), (8, THEME), (12, REPONSE)):
        theme(m, "air", b, (lambda s, d: marimba(s, 0.6)) if b < 8 else (lambda s, d: kalimba(s)), air)
    return m.mixe({"batterie": (-2.5, dict(part=0.08, salle=0.7)), "mains": (-13, dict(part=0.15)), "basse": (-4, dict(creux=0.5)), "aigus": (-18, {}), "accords": (-11, dict(bas=220, part=0.18, creux=0.6)), "air": (-6, dict(bas=200, part=0.22, echo=0.75))})


MUSIQUES = {
    "MusiqueHub": (hub, "Hub : chaleureux et flottant, kalimba, piano doux et basse ronde. On découvre le thème « Aura »."),
    "MusiqueStade": (stade, "The Stadium : le public chante le thème, tambour du kop, mains, « hey ! », cuivres derrière."),
    "MusiqueForet": (foret, "Enchanted Forest : marimba, harpe, flûte et percussions à la main, un peu magique."),
    "MusiqueNeon": (neon, "Neon City : techno filtrée, voix de robot qui chante le thème, borne d'arcade 8 bits."),
    "MusiqueColisee": (colisee, "The Colosseum : plus rapide, grands impacts façon « seconde vie », double ligne de tambours, foule qui scande."),
    "MusiqueInferno": (inferno, "Inferno : le grand orgue du vampire mène, au-dessus de la basse saturée et du chœur."),
    "Entrainement": (lambda: entrainement(False), "Arène libre : rebondissant, calé sur les squats (100 à la minute)."),
    "EntrainementBonus": (lambda: entrainement(True), "Arène libre, couche ajoutée en bonus : à écouter par-dessus la précédente."),
}


def ecrit(y, chemin):
    with wave.open(chemin, "wb") as w:
        w.setnchannels(2), w.setsampwidth(2), w.setframerate(SR), w.writeframes((y.T * 32767).round().astype("<i2").tobytes())


def fabrique(nom, vers):
    rng.bit_generator.state = np.random.default_rng(sum(ord(c) * (i + 1) for i, c in enumerate(nom))).bit_generator.state
    y = MUSIQUES[nom][0]()
    ecrit(y, os.path.join(vers, nom + ".wav"))
    image(y, os.path.join(vers, nom + ".png"))
    f = np.fft.rfftfreq(y.shape[1], 1 / SR)
    p = (np.abs(np.fft.rfft(y)) ** 2).sum(0)
    bandes = [round(10 * np.log10(p[(f >= lo) & (f < hi)].sum() / p.sum()), 1) for lo, hi in ((30, 120), (120, 400), (400, 2000), (2000, 6000), (6000, 16000))]
    pas = np.abs(np.diff(y)).max(1)
    raccord = bool((np.abs(y[:, 0] - y[:, -1]) <= pas).all())
    m = mesure(y)
    return dict(nom=nom, duree=round(m["duree"], 1), lufs=round(lufs(y)[0], 1), crete=round(db(np.abs(y).max()), 1), mono=round(m["mono"], 1), telephone=round(m["telephone"], 1), bandes=bandes, raccord=raccord, mo=round(y.size * 2 / 1e6, 1))


if __name__ == "__main__":
    args = sys.argv[1:]
    vers = args.pop(args.index("--vers") + 1)
    noms = [a for a in args if not a.startswith("--")] or list(MUSIQUES)
    os.makedirs(vers, exist_ok=True)
    with ProcessPoolExecutor(min(8, len(noms))) as ex:
        for r in ex.map(fabrique, noms, [vers] * len(noms)):
            print(json.dumps(r, ensure_ascii=False), flush=True)
