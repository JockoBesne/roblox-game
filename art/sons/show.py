# Bruitages du « show » de l'AFK FARM (PR 417, Controllers/PerfectParty) : tous les 10 « Parfait », l'arène s'éteint et les
# mascottes surgissent sous les projecteurs.
#   python art/sons/show.py [noms…] --vers <dossier>
# Le jingle du palier (ComboStep…, validé) sonne à 0 s et garde la vedette. Moments repris de PerfectParty :
# lumières coupées en 0,15 s ; mascottes de 0,15 à 0,55 s ; celle du milieu à MILIEU ; fontaines dès 1,0 s.
from retouches import *

SONS.clear()
MILIEU = 0.65


def disjoncteur():  # le gros interrupteur d'un projecteur : clac de métal, puis le filament qui bourdonne
    return mix(0.5, c(0, latch(0.55), 0.6), c(0, choc(0.15, 1.2), 0.7), c(0.02, filtre(scie(100, 0.45), 900) * np.exp(-time(0.45) / 0.12), 0.22))


def extinction():  # toute la lumière tombe d'un coup : le courant s'en va vers le grave
    t = time(0.9)
    y = sum(scie(note(s) * 2 ** (-2.2 * np.clip(t / 0.7, 0, 1) ** 0.7), 0.9) for s in (0, 7, -12))
    return filtre(y, lambda u: 2600 * np.exp(-u / 0.22) + 120) * np.exp(-t / 0.35)


def onde(d, haut=2600):  # l'anneau de lumière part du joueur et traverse l'arène
    return vole(forme(vent(d, lambda t: 260 * 2 ** (np.log2(haut / 260) * np.sin(np.pi * np.clip(t / d, 0, 1)))), (0, 0), (0.12, 0.7), (MILIEU, 1), (d, 0)), -0.6, 0.6)


@son("Le show : lumières", "ShowStart1", "Paliers 10 à 40 : l'arène s'éteint, un projecteur claque, l'onde part de toi", -23)
def _(): return reverb(mix(1.7, c(0, extinction(), 0.55), c(0.02, disjoncteur(), 0.8), c(0.02, onde(1.1), 0.4), c(0, sousbasse(0.6, 110, 45, 0.2), 0.5)), 1.4, 0.22)


@son("Le show : lumières", "ShowStart2", "Paliers 50 à 90 : plus lourd, les projecteurs claquent l'un après l'autre et le public s'emballe", -21)
def _():
    public = foule_vive(1.6, 60, "joie", lambda u: min(1, 1.4 * u), 0.4, 1.8, 0.4, rond=False)[:, : int(SR * 2.3)]
    return reverb(mix(2.6, c(0, extinction(), 0.6), *[c(0.02 + 0.13 * i, disjoncteur(), 0.8 - 0.1 * i, k) for i, k in enumerate((0, -0.6, 0.6, -0.85, 0.85))], c(0.02, onde(1.2, 3400), 0.45), c(0, sousbasse(1.0, 120, 38, 0.32), 0.65), c(0.25, public, 0.3)), 1.8, 0.28)


@son("Le show : lumières", "ShowStart3", "Palier 100 : le noir complet, tout est aspiré, puis la géante tombe et l'arène explose", -18, pic=MILIEU)
def _():
    aspire = forme(vent(MILIEU, lambda t: 180 * 2 ** (4.2 * t / MILIEU), 0.8), (0, 0.05), (MILIEU - 0.05, 1), (MILIEU, 0))
    joie = forme(foule_vive(2.6, 90, "joie", None, 0.6, 2.2, 0.5, rond=False), (0, 0), (0.12, 1), (1.2, 0.8), (3.4, 0))
    impact = mix(3.0, c(0, toum(0.5, 1.8), 1), c(0, boum(2.2, 1.3), 0.8), c(0, sousbasse(1.8, 130, 33, 0.6), 0.8))
    accord_ = [c(MILIEU, sum(cuivre(n, 1.5, 1.3) for n in (-12, -5, 0, 4, 7, 12)), 0.5), c(MILIEU, sum(voix(n, 1.8, 0.04) for n in (0, 4, 7, 12)), 0.35)]
    return reverb(mix(4.4, c(0, extinction(), 0.3), c(0, disjoncteur(), 0.35), c(0, aspire, 0.35), c(MILIEU, impact, 1.5), *accord_, c(MILIEU + 0.15, joie, 0.28)), 2.4, 0.3)


@son("Le show : mascottes", "ShowPop", "Une mascotte surgit du sol : « pomp ! », poussière, projecteur. Joué pour chacune, un peu plus haut à chaque fois", -25)
def _(): return reverb(mix(0.75, c(0, toum(0.32, 1.2), 0.8), c(0, rond_(140, 420, 0.24, 0.08, 0.07), 0.7), c(0.02, noise(0.4, 250, 2200) * np.exp(-time(0.4) / 0.09), 0.3), c(0.1, latch(0.8, 0.3), 0.22), *suite((12, 19), marimba, 0.12, 0.07, 0.3)), 0.9, 0.18)


@son("Le show : mascottes", "ShowMiddle", "Celle du milieu, la dernière : le sol tremble, tout le monde fait « hey ! »", -21)
def _(): return reverb(mix(1.6, c(0, toum(0.4, 1.5), 1), c(0, tambour(46, 1.1), 0.7), c(0, boum(0.9, 0.7), 0.4), c(0.04, hey(50), 0.55), c(0.03, sum(cuivre(n, 0.4, 1.1) for n in (0, 7, 12, 16)), 0.4), c(0.1, grains(0.8, 40, 250, 1800, 0.01, lambda u: 1 - u), 0.2)), 1.6, 0.25)


def canon():
    return mix(0.5, c(0, glide(0.25, 480, 110, 0.05, 0.02), 1), c(0, noise(0.2, 500, 4500) * np.exp(-time(0.2) / 0.03), 0.7))


@son("Le show : effets", "ShowConfetti", "Dès 30 : deux canons à confettis, à gauche puis à droite, et le papier qui retombe", -27)
def _(): return reverb(mix(2.4, c(0, canon(), 0.9), c(0.12, monte(canon(), 2), 0.8), c(0.1, grains(2.1, 190, 1200, 5000, 0.006, lambda u: (1 - u) ** 0.8), 0.32), c(0.15, noise(1.6, 900, 3800) * np.exp(-time(1.6) / 0.4), 0.14)), 1.0, 0.16)


@son("Le show : effets", "ShowFountain", "Dès 60 : les fontaines s'allument d'un petit « fouf », puis quelques étincelles crépitent, sans souffle derrière", -34)
def _():  # un souffle continu fait « mer » (Paul) : seulement des grains séparés, de plus en plus rares
    d = 2.6
    allume = mix(0.4, c(0, rond_(130, 300, 0.2, 0.06, 0.06), 0.8), c(0, noise(0.2, 250, 1600) * np.exp(-time(0.2) / 0.035), 0.4))
    grain = lambda: filtre(crepite(0.05, 1, 700, 3200), 3200)
    return reverb(mix(d, c(0, allume, 0.6), *[c(0.08 + 2.1 * rng.random() ** 1.6, grain(), rng.uniform(0.15, 0.6)) for _ in range(38)]), 0.7, 0.12)


@son("Le show : lumières", "ShowEnd", "Fin : les mascottes replongent, les lumières de l'arène reviennent en montant", -27)
def _():
    t = time(0.9)
    revient = filtre(sum(scie(note(s) * 2 ** (-1 + np.clip(t / 0.6, 0, 1) ** 0.6), 0.9) for s in (-12, -5, 0)), lambda u: 200 + 2200 * np.clip(u / 0.6, 0, 1)) * np.sin(np.pi * t / 0.9) ** 0.7
    return reverb(mix(1.5, *[c(0.05 * i, rond_(300 - 30 * i, 85, 0.3, 0.09, 0.08), 0.6, k) for i, k in enumerate((-0.6, 0.6, 0))], c(0.28, revient, 0.5), c(0.75, latch(0.7, 0.3), 0.2), *suite((12, 16, 19), marimba, 0.6, 0.07, 0.3)), 1.2, 0.2)


# --- Réaction du lieu, juste après la mascotte du milieu : elle répond au show, une par arène ---------------------------------
@son("Le show : l'arène réagit", "ShowCheerStade", "The Stadium : tout le stade se lève, sifflets et tambour", -23)
def _():
    joie = forme(foule_vive(2.4, 95, "joie", None, 0.7, 2.0, 0.45, rond=False), (0, 0.4), (0.35, 1), (1.4, 0.8), (3.2, 0))
    return mix(3.3, c(0, hey(50), 0.5), c(0, joie, 0.9), *[c(t, hey(50), 0.55) for t in (0.6, 1.2, 1.8)], *[c(t, tambour(64, 0.7), 0.45) for t in (0.6, 0.9, 1.2, 1.5, 1.8)], c(0.3, sifflet(0.6), 0.12, 0.6), c(1.0, sifflet(0.8), 0.1, -0.7))


@son("Le show : l'arène réagit", "ShowCheerForet", "Enchanted Forest : la forêt s'éveille, harpe qui monte, flûte et marimba", -25)
def _(): return reverb(mix(3.2, *suite((0, 4, 7, 12, 14, 16, 19, 24, 26, 28), harpe, 0, 0.055, 0.5), *[c(0.6 + a, flute(s, d), 0.4) for a, s, d in ((0, 19, 0.25), (0.3, 24, 0.25), (0.6, 28, 0.9))], c(0.2, sum(voix(n, 1.8, 0.3) for n in (0, 7, 12, 16)), 0.4), *[c(0.6 + 0.15 * i, marimba(s), 0.35, 0.4 * (-1) ** i) for i, s in enumerate((12, 16, 19, 16, 19, 24))], c(0, main_(130), 0.5), c(0.3, main_(200), 0.4)), 2.2, 0.35)


@son("Le show : l'arène réagit", "ShowCheerNeon", "Neon City : niveau gagné ! La borne d'arcade s'emballe et le robot répond", -25)
def _(): return reverb(mix(2.6, *[c(0.05 * i, puce(s + 12, 0.12, 0.25), 0.45, 0.5 * (-1) ** i) for i, s in enumerate((0, 4, 7, 12, 16, 19, 24, 28))], *[c(0.45 + a, sum(robot(n, d, mot) for n in (0, 4, 7, 12)), 0.7) for a, d, mot in ((0, 0.22, "o"), (0.3, 0.8, "ae"))], c(0.45, sum(supersaw(n, 1.0, 4500, 0.4, 0.005, 0.2) for n in (0, 7, 12, 16)), 0.45), c(0.45, kick("club"), 0.8), c(0.75, kick("club"), 0.7), c(0.75, caisse("claps"), 0.4)), 1.4, 0.22)


@son("Le show : l'arène réagit", "ShowCheerColisee", "The Colosseum : la foule gronde, se lève et rugit d'une seule vague, deux « haou » au loin, puis elle retombe", -24)
def _():
    d = 4.2
    vague = lambda u: float(np.sin(np.pi * min(1, u * 1.15)) ** 0.8)  # elle monte, culmine, redescend
    foule_ = foule_vive(3.4, 130, "rage", vague, 0.3, 2.6, 0.6, rond=False)[:, : int(SR * d)]
    masse = foule(d) * np.sin(np.pi * np.clip(time(d) / d, 0, 1)) ** 1.2  # des milliers de voix derrière : le lien entre les cris
    corps = filtre(niveau(foule_) + 0.35 * niveau(masse), lambda t: 900 + 2300 * np.sin(np.pi * np.clip(t / 3.6, 0, 1)))
    loin = lambda: filtre(haou(110), 1700) * np.clip(time(1.0) / 0.09, 0, 1)
    y = mix(d, c(0, corps, 1), *[c(t, loin(), v) for t, v in ((0.7, 0.4), (1.3, 0.5))], *[c(t, filtre(tambour(48, 1.0), 500), 0.35) for t in (0.7, 1.3)])
    y = reverb(y, 2.6, 0.35)[:, int(SR * 0.2) :]  # sans le début presque muet
    return forme(y, (0, 0), (0.06, 0.6), (0.35, 0.8), (1.0, 1), (2.2, 0.75), (d - 0.2, 0))


@son("Le show : l'arène réagit", "ShowCheerInferno", "Inferno : l'orgue éclate, le vampire rit au fond, le chœur des enfers", -22)
def _():
    ha = lambda f: gorge(f * np.linspace(1.15, 0.85, int(SR * 0.2)), 0.2, "a", 0.6, 0.5, 0.82)
    rire = mix(1.8, *[c(0.21 * i, ha(118 - 6 * i), 1 - 0.08 * i) for i in range(7)])
    return reverb(mix(4.0, *[c(a, sum(orgue(n, d) for n in ns), v) for a, d, ns, v in ((0, 0.12, (13, 25), 0.4), (0.14, 0.12, (12, 24), 0.45), (0.3, 1.5, (-24, -12, 0, 4, 7, 12), 0.8))], c(0.3, cloche_d_airain(0, 2.5), 0.35), c(0.3, sousbasse(1.2, 100, 36, 0.4), 0.6), c(0.3, sum(voix(n, 1.8, 0.1, True) for n in (0, 4, 7)), 0.4), c(0.85, rire, 0.55)), 3.0, 0.35)


if __name__ == "__main__":
    lance()
