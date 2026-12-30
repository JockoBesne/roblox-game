# Musiques de l'AFK FARM : une par arène, cousine de la musique de l'arène (même thème « Aura », mêmes instruments).
#   python art/sons/afk.py [noms…] --vers <dossier>     (numpy ; un processus par morceau)
# Deux couches de même durée, jouées ensemble : la seconde (…Hot) s'ajoute en bonus et en furie (Sounds.heat).
# 100 à la minute, 0,6 s par temps (Config.Training.Free.Beat) : les squats et les mascottes suivent la musique.
# On l'écoute des heures : 32 mesures (76,8 s) qui changent, un passage calme, rien d'agressif dans la première couche.
import musiques
from musiques import *

CLAIR = [(0, MAJ), (-7, MAJ), (-3, MIN), (-5, MAJ)]  # ré sol si- la
FUNK = [(0, MAJ), (0, MAJ), (-2, MAJ), (-7, MAJ)]
NUIT = [(-3, MIN), (-7, MAJ), (0, MAJ), (-5, MAJ)]
NOIR = [(0, MAJ), (-7, MIN), (0, MAJ), (-11, MAJ)]  # ré sol- ré mib
MARCHE = [(0, MAJ), (1, MAJ), (0, MAJ), (-2, MIN)]
AIR, CALME = (1, 3), range(16, 20)  # parties (huit mesures) où le thème est joué ; mesures calmes
GRILLES = {"Stade": (FUNK, CLAIR), "Foret": (CLAIR, CLAIR), "Neon": (NUIT, NUIT), "Colisee": (MARCHE, NOIR), "Inferno": (MARCHE, NOIR)}


def mesures(lieu, centre=5):  # mesure, son premier temps, basse, accord, le thème est-il joué
    for b in range(32):
        r, q = GRILLES[lieu][b // 8 in AIR][b % 4]
        yield b, b * 4, (r - 12 if r > -8 else r), serre([r + x for x in q], centre), b // 8 in AIR


def airs(m, piste, jeu, v=1.0, noir=False, fois=(8, 24)):
    for b in fois:
        theme(m, piste, b, jeu, THEME, v, 0, noir), theme(m, piste, b + 4, jeu, REPONSE, v, 0, noir)


def stade():
    m = Morceau(100, 32, swing=0.12)
    for b, o, g, ac, air in mesures("Stade"):
        for at in (0, 1.75, 2) if b % 2 == 0 else (0, 2, 2.75):
            m.grosse("batterie", o + at, kick("club"), 1 if at in (0, 2) else 0.7)
        for at in (1, 3):
            m.joue("batterie", o + at, caisse("nette"), 0.6), m.joue("mains", o + at, mains(), 1)
        for at, v in ((0, 1), (1.5, 0.6), (2, 0.9)):
            m.joue("kop", o + at, tambour(64, 0.7), v)
        for k in range(16):
            m.joue("aigus", o + k / 4, charley(False, k % 3) if k % 2 else oeuf(k % 3), (0.5, 0.4, 0.9, 0.4)[k % 4], 0.3)
        six = 9 if g in (-14, -7) else 10
        for at, n, d in ((0, 0, 0.5), (0.75, 12, 0.15), (1.5, 0, 0.25), (2, 0, 0.4), (2.75, six, 0.18), (3.25, 7, 0.2), (3.5, 12, 0.3)):
            m.joue("basse", o + at, basse(g + n, d * m.t, "slap"), 1)
        for k, v in ((0.5, 0.6), (1.25, 0.9), (1.75, 0.5), (2.5, 1), (3.25, 0.7)):
            for n in ac:
                m.joue("guitare", o + k, guitare(n + 12, 0.07), v, -0.5)
        if not air and b not in CALME:
            for at, d in ((0, 0.16), (1.5, 0.35)) if b % 2 == 0 else ((2.5, 0.14), (3, 0.4)):
                for n in ac:
                    m.joue("cuivres", o + at, cuivre(n, d), 0.9)
        if b % 4 == 3:
            m.joue("cris", o + 3, hey(), 1)
    oh = lambda n, d: chant(n, max(0.12, d * 0.92), 16, "o")
    airs(m, "chant", oh)
    airs(m, "air", lambda s, d: marimba(s, 0.6))
    airs(m, "air", lambda s, d: cuivre(s, d * 0.85, 0.9), 0.5, fois=(24,))
    theme(m, "chant", 16, oh, THEME, 0.8)
    return m.mixe({"batterie": (-3.5, dict(part=0.08, salle=0.7)), "mains": (-10, dict(part=0.3, salle=1.6)), "kop": (-9, dict(part=0.2, salle=1.5)), "basse": (-4.5, dict(creux=0.5)), "aigus": (-18, {}), "guitare": (-16, dict(bas=350, part=0.1)),
                   "cuivres": (-11, dict(bas=180, part=0.22)), "cris": (-13, dict(bas=130, part=0.4, salle=1.8)), "chant": (-6, dict(bas=110, part=0.35, salle=1.9)), "air": (-9, dict(bas=200, part=0.22, echo=0.75))})


def foret():
    m = Morceau(100, 32, swing=0.14)
    for b, o, g, ac, air in mesures("Foret"):
        calme = b in CALME
        if not calme:
            m.grosse("graves", o, kick("rond"), 1), m.grosse("graves", o + 2, kick("rond"), 0.85), m.joue("graves", o + 1.75, kick("rond"), 0.5)
            for at, f, sec, v in ((0, 130, 0, 0.8), (0.75, 220, 1, 0.5), (1, 220, 0, 0.9), (1.75, 165, 1, 0.5), (2.5, 220, 1, 0.6), (3, 220, 0, 0.9), (3.5, 165, 0, 0.6)):
                m.joue("mains", o + at, main_(f, bool(sec)), v, -0.25 if f < 200 else 0.25)
        for at in (1, 3):
            m.joue("graves", o + at, caisse("bord"), 0.5)
        ordre = (0, 2, 1, 2, 0, 1, 2, 1) if b % 2 else (0, 1, 2, 1, 2, 0, 1, 2)
        for k in range(8):
            m.joue("marimba", o + k / 2, marimba(ac[ordre[k]] + (12 if k in (3, 6) else 0)), (1, 0.6, 0.8, 0.6, 0.9, 0.55, 0.8, 0.6)[k], -0.35 + 0.1 * k)
        if b % 2 == 0 or calme:
            for i, n in enumerate(sorted(ac + [x + 12 for x in ac])):
                m.joue("harpe", o + i / 4, harpe(n), 0.8, -0.6 + 0.24 * i)
        for at, n, d in ((0, 0, 0.9), (1.5, 7, 0.4), (2, 0, 0.6), (3.5, 12, 0.35)):
            m.joue("basse", o + at, basse(g + n, d * m.t), 1 if at in (0, 2) else 0.7)
        for n in ac[:2]:
            m.joue("nappe", o, cordes(n, 4 * m.t, 0.5, 1500), 1)
        for k in range(8):
            m.joue("grain", o + k / 2, oeuf(k % 3), 0.5 if k % 2 == 0 else 0.9, 0.5)
        for k, f in ((1.5, 1100), (2.25, 820), (3.75, 1100)) if b % 2 else ((0.5, 820), (2.75, 1100)):
            m.joue("grain", o + k, bloc(f), 0.6, -0.55)
    airs(m, "flute", lambda s, d: flute(s, d))
    airs(m, "lame", lambda s, d: kalimba(s), 0.8, fois=(24,))
    for at, s, d in ((0, 19, 1.4), (2, 16, 1.8), (6, 14, 0.7), (6.75, 16, 0.7), (8, 19, 2.6), (12, 16, 1.4), (14, 12, 1.6)):
        m.joue("flute", 64 + at, flute(s, d * m.t), 0.7)
    return m.mixe({"graves": (-5, dict(part=0.1)), "mains": (-7.5, dict(part=0.18)), "basse": (-5, dict(creux=0.6)), "marimba": (-8, dict(bas=140, part=0.2)), "harpe": (-14, dict(bas=180, part=0.35, salle=2.2)), "nappe": (-16, dict(bas=200, part=0.4, salle=2.4)),
                   "grain": (-18, dict(part=0.12)), "flute": (-7.5, dict(bas=220, part=0.35, salle=2.2, echo=0.75)), "lame": (-12, dict(part=0.35, salle=2))})


def neon():
    m = Morceau(100, 32)
    for b, o, g, ac, air in mesures("Neon"):
        calme = b in CALME
        for at in (0, 2) if calme else (0, 1, 2, 3):
            m.grosse("batterie", o + at, kick("club"), 1 if at in (0, 2) else 0.8)
        if not calme:
            for at in (1, 3):
                m.joue("caisse", o + at, caisse("claps"), 0.8), m.joue("caisse", o + at, caisse("large"), 0.5)
            for k in range(8):
                m.joue("aigus", o + k / 2, charley(k % 2 == 1, k % 3), 0.7 if k % 2 else 0.4, 0.2)
        for k in range(8):  # basse des années 80 : elle bat les croches
            m.joue("basse", o + k / 2, basse(g + (12 if k in (3, 6) else 0), 0.24, "neon"), 1 if k % 2 == 0 else 0.8)
        for n in ac:
            m.joue("nappe", o, supersaw(n, 3.9 * m.t, 1500, 0.0, 0.25, 0.3), 1)
        haut = ac + [ac[0] + 12]
        for k in range(16):
            m.joue("arcade", o + k / 4, puce(haut[(0, 1, 2, 3, 2, 1, 3, 2)[(k + 2 * (b % 2)) % 8]] + 12, 0.1, 0.25), 1 if k % 4 == 0 else 0.6, 0.5 * (-1) ** k)
        if b % 8 == 7:
            for k, n in enumerate((24, 28, 31, 36)):
                m.joue("arcade", o + 3 + k / 4, puce(n, 0.1, 0.5), 1.2, 0.5)
        if not air and b % 4 == 2:
            for at, d, mot in ((0, 0.7, "ae"), (1.5, 0.9, "ui")):
                for n in ac:
                    m.joue("robot", o + at, robot(n, d * m.t, mot), 0.6)
    airs(m, "solo", lambda s, d: lead(s, d * 0.9, "neon"))
    airs(m, "robot", lambda s, d: robot(s, d * 0.92, "ao"), 1, fois=(24,))
    return m.mixe({"batterie": (-3, {}), "caisse": (-9, dict(part=0.2, salle=1.2)), "aigus": (-17, {}), "basse": (-4, dict(creux=0.35)), "nappe": (-11, dict(bas=200, part=0.3, salle=2, creux=0.35)), "arcade": (-14, dict(bas=300, part=0.12, echo=0.75, creux=0.6)),
                   "robot": (-10, dict(bas=150, part=0.16, echo=0.75)), "solo": (-8, dict(bas=250, part=0.25, salle=1.8, echo=0.75))})


def colisee():
    m = Morceau(100, 32)
    for b, o, g, ac, air in mesures("Colisee", 0):
        calme = b in CALME
        for at, f, v in ((0, 55, 1), (2, 55, 0.7)) if calme else ((0, 55, 1), (0.75, 78, 0.5), (1, 98, 0.7), (2, 55, 0.95), (2.75, 78, 0.5), (3, 98, 0.75), (3.5, 98, 0.5)):
            if f == 55:
                m.coups.append(o + at)
            m.joue("tambours", o + at, tambour(f), v, 0 if f == 55 else (0.4 if f > 80 else -0.4))
        if not calme:
            for at in (1, 3):
                m.joue("tambours", o + at, caisse("large"), 0.3)
                m.joue("fer", o + at, ring(0.5, [1130, 1710, 2590], [0.1, 0.07, 0.05], [0.6, 0.5, 0.4]), 0.7, 0.3)
            for k in range(16):
                m.joue("grain", o + k / 4, bloc(520 if k % 4 else 700), (0.9, 0.3, 0.5, 0.45)[k % 4], 0.45)
        for k in range(8):
            m.joue("marche", o + k / 2, cordes(g + (0, 0, 7, 0, 0, 7, 0, 12)[k], 0.2 * m.t, 0.012, 2400), 1.1 if k % 4 == 0 else 0.7)
        for at, d in ((0, 1.6), (2, 1.3)):
            m.joue("basse", o + at, basse(g, d * m.t), 1)
        for n in ac:
            m.joue("choeur", o, voix(n, 3.8 * m.t, 0.25, True), 1)
        if not air and not calme and b % 2 == 0:
            for at, d in ((0, 0.4), (0.75, 0.2), (1.5, 1.2)):
                for n in [g] + ac[:2]:
                    m.joue("cuivres", o + at, cuivre(n, d * m.t, 0.8), 1)
        if b % 4 == 3:
            m.joue("cris", o + 2, hey(50, True), 1), m.joue("cris", o + 3, hey(50, True), 0.8)
        if calme:  # une lyre
            for k in range(8):
                m.joue("lyre", o + k / 2, harpe((ac + [ac[0] + 12])[(0, 1, 2, 3, 2, 1, 2, 1)[k]] + 12), 1, 0.3 * (-1) ** k)
    airs(m, "air", lambda s, d: cuivre(s - 12, d * 0.95, 1.0), noir=True)
    airs(m, "choeur", lambda s, d: voix(s, d, 0.06), 1.6, noir=True, fois=(24,))
    return m.mixe({"tambours": (-2.5, dict(part=0.2, salle=1.8)), "fer": (-21, dict(part=0.4, salle=2)), "grain": (-20, dict(part=0.2)), "marche": (-8.5, dict(bas=70, part=0.18)), "basse": (-7, dict(creux=0.6)), "choeur": (-11, dict(bas=150, part=0.45, salle=2.8)),
                   "cuivres": (-10, dict(part=0.25, salle=2)), "cris": (-13, dict(bas=120, part=0.4, salle=2.4)), "lyre": (-9, dict(part=0.35, salle=2.4)), "air": (-5.5, dict(bas=100, part=0.28, salle=2.2))})


def inferno():
    m = Morceau(100, 32)
    for b, o, g, ac, air in mesures("Inferno", 0):
        calme = b in CALME
        for at in (0,) if calme else (0, 1.75, 2.5) if b % 2 == 0 else (0, 2.75):
            m.grosse("batterie", o + at, kick("lourd"), 1 if at == 0 else 0.7)
        if not calme:
            m.joue("batterie", o + 2, caisse("large"), 0.8), m.joue("batterie", o + 2, caisse("claps"), 0.5)
            for k in range(8):
                m.joue("aigus", o + k / 2, charley(False, k % 3), 0.8 if k % 2 == 0 else 0.5, 0.3)
            for k in (3.5, 3.67, 3.83) if b % 4 == 3 else (1.25,):
                m.joue("aigus", o + k, charley(False, 1), 0.6, -0.3)
        for at, d in ((0, 0.65), (0.75, 0.4), (1.5, 0.3), (2.5, 0.4), (3.25, 0.5)):
            m.joue("basse", o + at, basse(g, d * m.t, "sale"), 1)
        for n in ac:
            m.joue("choeur", o, voix(n, 3.9 * m.t, 0.15, True), 1), m.joue("tenue", o, orgue(n, 3.8 * m.t, 0.4), 1)
        tour_ = ac + [ac[0] + 12]
        for k in range(8):  # main droite de l'orgue, deux fois plus lente qu'en manche
            m.joue("orgue", o + k / 2, orgue(tour_[(3, 2, 1, 2, 3, 2, 1, 0)[k]] + (0 if air else 12), 0.35 * m.t, 0.6), 1 if k % 4 == 0 else 0.75, 0.2)
        if b % 4 == 0:
            m.joue("cloche", o, cloche_d_airain(0), 1)
        if b % 8 == 7:
            for k in range(4):
                m.joue("batterie", o + 3 + k / 4, tambour(70 + 6 * k, 0.6), 0.5 + 0.08 * k, -0.4 + 0.25 * k)
    airs(m, "air", lambda s, d: orgue(s, d * 0.95), noir=True)
    airs(m, "air", lambda s, d: cuivre(s - 12, d * 0.95, 1.0), 0.9, noir=True, fois=(24,))
    theme(m, "cloche", 16, lambda s, d: bell(note(s), 1.6, 0.5, 0.5), THEME, 0.4, noir=True)
    for at in (30.5, 78, 126):
        m.joue("plainte", at, cri("plainte"), 1, rng.uniform(-0.7, 0.7))
    return m.mixe({"batterie": (-2, dict(part=0.12, salle=1.2)), "aigus": (-18, {}), "basse": (-4.5, dict(creux=0.35)), "choeur": (-11, dict(bas=140, part=0.45, salle=3)), "tenue": (-13, dict(bas=130, part=0.35, salle=3, creux=0.6)), "orgue": (-9, dict(bas=160, part=0.3, salle=2.6, creux=0.7)),
                   "cloche": (-13, dict(part=0.45, salle=3)), "plainte": (-17, dict(bas=200, part=0.7, salle=3.2)), "air": (-6, dict(bas=120, part=0.3, salle=2.6))})


POUSSE = {"Stade": lambda n: cuivre(n, 0.2, 1.1), "Foret": lambda n: marimba(n, 0.5, 1.4), "Neon": lambda n: supersaw(n, 0.2, 5000, 0, 0.004, 0.04), "Colisee": lambda n: cuivre(n, 0.24, 1.2), "Inferno": lambda n: orgue(n, 0.22)}
FILE = {"Stade": lambda n: guitare(n + 12, 0.1, 1.5), "Foret": lambda n: kalimba(n + 12, 0.7), "Neon": lambda n: supersaw(n + 12, 0.1, 4500, 0.08, 0.004, 0.05), "Colisee": lambda n: cordes(n + 12, 0.1, 0.01, 4200), "Inferno": lambda n: orgue(n + 12, 0.11)}


def furie(lieu):  # la couche en plus : même recette partout, avec les instruments du lieu
    m = Morceau(100, 32, swing={"Stade": 0.12, "Foret": 0.14}.get(lieu, 0))
    dur_ = lieu in ("Colisee", "Inferno")
    for b, o, g, ac, air in mesures(lieu, 0 if dur_ else 5):
        for at in range(4):
            m.grosse("batterie", o + at, kick({"Inferno": "lourd", "Foret": "rond"}.get(lieu, "club")), 0.8)
            m.joue("aigus", o + at + 0.5, charley(True), 0.9)
        if lieu in ("Colisee", "Foret"):
            for k in range(16):
                if k % 4:
                    m.joue("roule", o + k / 4, tambour(98 if k % 2 else 86, 0.45) if dur_ else main_(240 if k % 2 else 180, k % 3 == 0), 0.5 + 0.3 * (k % 4 == 3), 0.6 * (-1) ** k)
        for k in range(16):
            m.joue("file", o + k / 4, FILE[lieu]((ac + [ac[0] + 12])[(0, 2, 1, 3)[k % 4]]), 1 if k % 4 == 0 else 0.7, 0.5 * (-1) ** k)
        for at in (0, 0.75, 1.5, 2.5, 3.25):
            m.joue("basse", o + at, basse(g + 12, 0.4 * m.t, "slap" if lieu in ("Stade", "Foret") else "sale"), 1)
            for n in ac:
                m.joue("pousse", o + at, POUSSE[lieu](n), 0.8)
        if lieu in ("Stade", "Colisee") and b % 2:
            m.joue("cris", o + 3, hey(50, dur_), 1), m.joue("cris", o + 3.5, hey(50, dur_), 0.7)
    return m.mixe({"batterie": (-4, {}), "aigus": (-15, {}), "roule": (-8, dict(part=0.15)), "basse": (-7, dict(bas=120, creux=0.35)), "file": (-9, dict(bas=250, part=0.2, creux=0.5, echo=0.75)), "pousse": (-7, dict(bas=200, part=0.2, creux=0.6)), "cris": (-10, dict(bas=130, part=0.35, salle=1.8))}, -17)


DIT = {"Stade": (stade, "The Stadium", "funk de tribune, le public chante « Aura », mains, tambour du kop et cuivres"),
       "Foret": (foret, "Enchanted Forest", "balade rythmée, marimba, percussions à la main, harpe et flûte"),
       "Neon": (neon, "Neon City", "route de nuit années 80, basse de synthé, borne d'arcade, un peu de robot"),
       "Colisee": (colisee, "The Colosseum", "entraînement de gladiateur, tambours de guerre, cordes en marche, chœur grave"),
       "Inferno": (inferno, "Inferno", "la salle de sport du vampire, orgue, basse saturée, cloche et chœur")}
musiques.MUSIQUES.clear()
for lieu, (f, titre, dit) in DIT.items():
    MUSIQUES["Afk" + lieu] = (f, f"{titre} : {dit}.")
    MUSIQUES["Afk" + lieu + "Hot"] = (lambda lieu=lieu: furie(lieu), f"{titre}, en furie : la même musique avec la couche qui s'ajoute.")

if __name__ == "__main__":
    args = sys.argv[1:]
    vers = args.pop(args.index("--vers") + 1)
    noms = [a for a in args if a != "--vers"] or list(MUSIQUES)
    os.makedirs(vers, exist_ok=True)
    with ProcessPoolExecutor(min(3, len(noms))) as ex:
        for r in ex.map(fabrique, noms, [vers] * len(noms)):
            print(json.dumps(r, ensure_ascii=False), flush=True)
