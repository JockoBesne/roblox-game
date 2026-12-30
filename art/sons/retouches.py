# Deuxième tour : les effets et ambiances refusés par Paul le 30/12/2026, refaits d'après ses commentaires.
#   python art/sons/retouches.py [noms…] --vers <dossier>
# Les sons validés au premier tour sont figés dans art/sons/ambiance (avec volumes.json) : ne pas les refabriquer.
import os, sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import coffres, effets
from effets import *
from voix import *

SONS.clear()  # seulement ceux d'ici
V1 = os.path.join(ICI, "essais-ambiance", "v1")
v1 = lambda nom: lire(os.path.join(V1, nom + ".wav"))  # ma première version, quand il ne manquait qu'un détail
ancien = lambda f: monte(lire(os.path.join(ICI, "arene-libre", f + ".wav")), 2)  # actuels, en do : montés en ré comme la musique


def sousbasse(d, f0, f1, q=0.5):  # grave profond, avec assez d'harmoniques pour un téléphone
    x = glide(d, f0, f1, q, 0.12)
    return x + 0.35 * np.tanh(4 * x)


# === Gestes ==================================================================================================================
@son("Gestes", "Step", "Pas de course : on flotte, à peine un souffle sous le pied", -50, avant="gestes/pas_C.wav")
def _():
    u = np.linspace(0, 1, int(SR * 0.24))
    plume = noise(0.24, 300, 1500) * np.sin(np.pi * u**0.6) ** 2  # ni choc ni attaque : l'air porte le pied
    return mix(0.26, c(0, plume, 1), c(0.0, noise(0.12, 110, 380) * np.sin(np.pi * np.linspace(0, 1, int(SR * 0.12)) ** 0.7) ** 2, 0.5), c(0.05, forme(vent(0.19, lambda t: 500 * 2 ** (5 * t)), (0, 0), (0.08, 1), (0.19, 0)), 0.25))


@son("Gestes", "DiveLand", "Figure avant, réception : roulée en douceur", -36, avant="gestes/plongeon-sol_C.wav")
def _(): return mix(0.5, *[c(t, filtre(choc(0.22, p, 0.3), 1300), v) for t, p, v in ((0.0, 1.1, 0.6), (0.1, 1.7, 0.9), (0.18, 1.1, 0.45))], c(0.0, tissu(0.4), 0.45), c(0.04, grains(0.36, 16, 600, 2200, 0.006, lambda u: 1 - u), 0.15))


@son("Gestes", "WheelLand", "Roue, réception : deux semelles qui se posent, sans tambour", -33, avant="gestes/roue-sol_C.wav")
def _():
    def semelle(p): return mix(0.24, c(0, noise(0.2, 180, 900) * np.exp(-time(0.2) / (0.022 * p)), 0.9), c(0, noise(0.08, 900, 4200) * np.exp(-time(0.08) / 0.008), 0.55), c(0.012, frotte(0.12, 700, 3500, lambda u: (1 - u) ** 2, 60), 0.3))
    return mix(0.42, c(0, semelle(0.9), 0.75), c(0.075, semelle(1.3), 1), c(0.02, grains(0.36, 26, 700, 3800, 0.006, lambda u: (1 - u) ** 1.3), 0.3), c(0, tissu(0.25), 0.3))


# === Balles, manche ==========================================================================================================
@son("Canons et balles", "BallPop", "Une balle éclate sur un joueur : sourd et charnu, plus aucune clochette", -22)
def _(): return mix(0.5, c(0, np.tanh(glide(0.35, 330, 52, 0.09, 0.03) * 2.5), 1), c(0, noise(0.3, 90, 900) * np.exp(-time(0.3) / 0.05), 0.8), c(0, noise(0.05, 900, 3500) * np.exp(-time(0.05) / 0.008), 0.4), c(0.04, grains(0.4, 20, 300, 1400, 0.009, lambda u: 1 - u), 0.3))


for i, (n, s) in enumerate(((3, 0), (2, 4), (1, 7))):  # la tension monte jusqu'au départ (CountGo, validé)
    def compte(i=i, s=s):
        y = [c(0, toum(0.35, 1.1 + 0.25 * i), 0.9), c(0, tambour(66 - 6 * i, 0.7), 0.35 + 0.25 * i), c(0, marimba(s, 0.4), 0.55), c(0, marimba(s + 12, 0.3), 0.3)]
        y += accord(0, (s - 12, s), lambda k: cuivre(k, 0.14 + 0.06 * i, 1.1), 0.25 + 0.2 * i)
        if i:
            y += [c(0.1, forme(vent(0.7, lambda t: (300 + 150 * i) * 2 ** (3.2 * t)), (0, 0), (0.67, 1), (0.7, 0)), 0.18 * i)]
        if i == 2:
            y += [c(0.35 + 0.075 * k, caisse("nette", k % 2), 0.12 + 0.09 * k) for k in range(6)]
        return reverb(mix(0.85, *y), 0.9, 0.12 + 0.05 * i)
    son("Manche", f"CountTick{n}", f"Compte à rebours, « {n} » : " + ("on se prépare", "ça monte", "roulement avant le départ")[i], -24 + 2.5 * i)(compte)


@son("Manche", "CardsDeal", "Les trois cartes bonus tombent : de plus en plus lourd, puis elles s'illuminent", -18)
def _():
    y = [c(0, forme(vent(0.3, lambda t: 300 * 2 ** (11 * t)), (0, 0), (0.28, 1), (0.3, 0)), 0.4)]
    for i, (t, a) in enumerate(((0.22, (0, 7)), (0.46, (4, 7, 12)), (0.72, (0, 7, 12, 16)))):
        y += [c(t, toum(0.35, 1.2 + 0.25 * i), 0.75 + 0.12 * i), c(t, wood(1.2 - 0.2 * i, 0.3), 0.45), c(t, tambour(62 - 6 * i, 0.8), 0.3 + 0.25 * i), c(t - 0.12, vole(swish(0.14, 600, 5000, 0.85), -0.8 + 0.5 * i, -0.4 + 0.5 * i), 0.4)]
        y += accord(t, a, lambda s: cuivre(s, 0.12 if i < 2 else 0.5, 1.15), 0.3 + 0.18 * i)
    return reverb(mix(2.0, *y, *accord(0.74, (7, 12, 16), lambda s: voix(s, 0.7, 0.08), 0.35), *suite((12, 16, 19, 24, 28, 31, 36), verre, 0.76, 0.05, 0.3, 0.8)), 1.4, 0.24)


@son("Manche", "Coins", "Pièces gagnées : la machine à sous paie, de plus en plus vite, puis le jackpot", -21)
def _():
    y, t = [], 0.0
    gamme = (24, 26, 28, 31, 33, 36)
    for i in range(30):  # la cascade accélère et grimpe
        y += [c(t, piece(note(gamme[(i * 2) % 6] + (3 if i > 20 else 0) * 0)), 0.4 + 0.012 * i, (-0.7, 0.5, -0.2, 0.7)[i % 4])]
        if i % 3 == 0:
            y += [c(t, marimba((0, 4, 7, 12, 16, 19, 24, 28, 31, 36)[i // 3], 0.3), 0.55), c(t, toum(0.15), 0.35)]
        t += 0.095 - 0.0019 * i
    J = t + 0.03
    y += [c(J, toum(0.4, 1.6), 1), c(J, piece(note(36)), 0.6), *accord(J, (0, 4, 7, 12, 16), lambda s: cuivre(s, 0.5, 1.2), 0.5), *[c(J + 0.085 * k, bell(note(31 if k % 2 else 28), 0.5, 0.18), 0.32 * (1 - k / 12), 0.2) for k in range(9)]]
    y += [c(J + 0.1 + rng.random() ** 1.6, piece(rng.uniform(2200, 4000)), rng.uniform(0.08, 0.3), rng.uniform(-0.9, 0.9)) for _ in range(26)]
    return reverb(mix(J + 1.6, *y), 1.0, 0.16)


# === Arrivées ================================================================================================================
@son("Arrivées", "ArriveGladiator", "The Colosseum : la porte s'abat, le cor appelle, l'arène entière rugit", -14)
def _():
    cor = lambda s, d: filtre(cuivre(s, d, 0.8) + 0.6 * cuivre(s - 12, d, 0.8), 2200)
    porte = lambda f: mix(1.4, c(0, tambour(f, 1.3), 1), c(0, boum(1.2, 1), 0.6), c(0, ring(1.3, [310, 517, 845, 1310, 2140], [0.5, 0.4, 0.3, 0.2, 0.1], [1, 0.8, 0.6, 0.4, 0.2]), 0.3))
    y = [c(0, porte(50), 0.7), c(0.7, porte(48), 0.8), c(1.4, porte(46), 0.95)]
    y += [c(1.55, cor(-5, 0.5), 0.6), c(2.1, cor(0, 1.3), 0.75), c(1.6, foule_vive(5.0, 55, "rage", lambda u: min(1, 0.25 + 1.5 * u), 0.7, 2.4, 0.4, rond=False), 0.6)]
    y += [c(3.0 + 0.1 * k, tambour(78 + 6 * (k % 2), 0.6), 0.25 + 0.06 * k, -0.4 + 0.1 * k) for k in range(8)] + [c(3.2, forme(vent(0.62, lambda t: 220 * 2 ** (6 * t)), (0, 0), (0.6, 1), (0.62, 0)), 0.4)]
    for t, n, l in ((3.85, (-24, -12, -5, 0, 4, 7), 0.55), (4.5, (-23, -11, -4, 1, 5, 8), 0.3), (4.9, (-24, -12, -5, 0, 4, 7, 12), 1.7)):
        y += accord(t, n, lambda s: cuivre(s, l, 1.25), 0.9) + accord(t, n[2:], lambda s: voix(s, l + 0.2, 0.05), 0.5) + [c(t, tambour(46, 1.4), 1), c(t, cymbale(2.4), 0.3)]
    y += [c(3.85, hey(50, True), 0.6), c(4.9, hey(50, True), 0.75), c(4.9, boum(2, 1.2), 0.6)]
    return reverb(mix(7.6, *y), 2.8, 0.28)


@son("Arrivées", "ArriveInferno", "Inferno : un cœur, une plainte, le glas, puis l'orgue et un rire", -14)
def _():
    rire = lambda: mix(2.2, *[c(0.19 * i + 0.012 * i * i, gorge(np.linspace(125, 88, int(SR * 0.17)) * (1 - 0.045 * i), 0.17, "a", 0.8, 0.5, 0.82), 0.9 - 0.07 * i) for i in range(8)])
    y = [c(t, sousbasse(0.35, 95, 42, 0.12), v) for t, v in ((0, 0.7), (0.24, 0.5), (0.95, 0.85), (1.19, 0.6), (1.75, 1), (1.97, 0.7))]
    y += [c(0.1, cloche_d_airain(-12, 3.5), 0.35), c(1.0, cri("plainte"), 0.2, -0.8), c(1.5, cri("plainte"), 0.22, 0.8), c(0.3, forme(gorge(np.full(int(SR * 1.8), 60.0), 1.8, "uoa", 1, 3.0, 0.85), (0, 0), (1.7, 1), (1.8, 0)), 0.3)]
    y += [c(1.4, forme(vent(1.1, lambda t: 170 * 2 ** (4.2 * t)), (0, 0), (1.08, 1), (1.1, 0)), 0.5)]
    for t, n, l in ((2.5, (-24, -12, 0, 1, 7, 12), 0.75), (3.35, (-26, -14, -2, 3, 6, 10), 0.4), (3.8, (-23, -11, 1, 5, 8, 13), 0.4), (4.25, (-24, -12, -5, 0, 4, 7, 12), 2.2)):
        y += accord(t, n, lambda s: orgue(s, l), 0.95) + accord(t, n[1:4], lambda s: voix(s, l + 0.2, 0.04, True), 0.35) + [c(t, tambour(44, 1.4), 0.8)]
    y += [c(2.5, boum(2.2, 1.3), 0.9), c(4.25, boum(2.6, 1.3), 1), c(4.25, cloche_d_airain(0, 3), 0.35), c(4.9, rire(), 0.5), c(4.3, feu_rond(3.4, 60) * np.linspace(1, 0, int(SR * 3.4)), 0.3)]
    return reverb(mix(8.0, *y), 3.2, 0.32)


# === Tribune =================================================================================================================
def lancer(couches):  # un grand bras, l'air qui se déchire, puis la balle qui file avec sa matière
    return reverb(mix(1.5, c(0, tissu(0.2), 0.25), c(0, swish(0.24, 350, 3000, 0.75), 0.6), c(0.16, np.tanh(glide(0.4, 300, 58, 0.11, 0.04) * 2), 1), c(0.16, claque(), 0.6), c(0.17, vole(souffle(0.95, 2600, 420, 0.1, 0.9), -0.6, 0.7), 0.55), *couches), 1.1, 0.18)


@son("Tribune", "TribuneThrowSlow", "Lancer, balle de glu : elle glougloute en vol", -18)
def _(): return lancer([c(0.16, filtre(choc(0.3, 2, 0.3), 700), 0.6), *[c(0.22 + 0.1 * i, glide(0.16, 150 + 25 * i, 360 + 50 * i, 0.045, 0.05), 0.55 - 0.05 * i, -0.5 + 0.14 * i) for i in range(8)]])


@son("Tribune", "TribuneThrowIce", "Lancer, balle de glace : elle siffle et sème du givre", -18)
def _(): return lancer([c(0.17, vole(noise(1.0, 3000, 9000) * np.exp(-time(1.0) / 0.4), -0.6, 0.7), 0.3), *[c(0.2 + 0.07 * i, verre((36, 31, 28, 24)[i % 4] + 2 * (i % 3 == 2), 0.5, 0.1), 0.3 - 0.018 * i, -0.6 + 0.11 * i) for i in range(12)], c(0.18, crepite(0.9, 40, 3000, 9000), 0.3)])


@son("Tribune", "TribuneThrowFrag", "Lancer, balle à fragments : la mèche grésille, la charge tourne", -18)
def _():
    t = time(1.0)
    moulin = np.tanh(3 * np.sin(TAU * 95 * t)) * (0.5 + 0.5 * np.sin(TAU * (9 * t + 5 * t * t)))
    return lancer([c(0.18, filtre(moulin, 900) * np.exp(-t / 0.7), 0.4), c(0.16, latch(0.7), 0.5), c(0.2, forme(crepite(1.0, 90, 2500, 8000), (0, 0.6), (0.9, 1), (1.0, 0)), 0.4), *[c(0.25 + 0.8 * (1 - (1 - i / 7) ** 1.5), bloc(700 + 80 * i), 0.3) for i in range(7)]])


@son("Tribune", "TribuneThrowFire", "Lancer, balle de feu : elle s'embrase et rugit", -16)
def _(): return lancer([c(0.14, forme(vent(1.2, lambda t: 220 * 2 ** (2.4 * np.minimum(t / 0.15, 1) - 1.2 * t)), (0, 0), (0.06, 1), (1.2, 0)), 0.85), c(0.16, vole(noise(1.2, 70, 800) * (0.65 + 0.35 * np.sin(TAU * 13 * time(1.2) + 2 * np.sin(TAU * 3 * time(1.2)))) * np.exp(-time(1.2) / 0.6), -0.5, 0.6), 0.8), c(0.2, forme(crepite(1.2, 80, 900, 6000), (0, 1), (1.2, 0)), 0.5)])


for r, nom in enumerate(("Rare", "Epic", "Legendary", "Mythic"), 1):  # un son par cran : toujours plus de monde, plus long, plus haut
    def cran(r=r):
        k, D = (0, 2, 4, 7)[r - 1], 1.0 + 0.55 * r
        y = [c(0, toum(0.4, 1.2 + 0.15 * r), 1), c(0, tambour(62 - 4 * r, 1), 0.25 * r), c(0, swish(0.35, 500, 6500, 0.1), 0.35)]
        y += suite([k + s for s in (12, 16, 19, 24, 28, 31)[: 2 + r]], ping if r == 1 else verre, 0.02, 0.055, 0.42, 0.8)
        y += accord(0.02, [k + s for s in (-12, 0, 7, 12, 16)[: 2 + r] if r < 4 or s != 16], lambda s: cuivre(s, 0.2 + 0.25 * r, 1.2), 0.3 + 0.13 * r)
        if r >= 2:
            y += [c(0.05, crepite(0.4 + 0.3 * r, 14 * r, 2500, 8000) * np.exp(-time(0.4 + 0.3 * r) / 0.4), 0.2)]
        if r >= 3:
            y += accord(0.03, [k, k + 7, k + 12], lambda s: voix(s, 0.4 * r, 0.05), 0.5) + [c(0, boum(1.6, 1.1), 0.3 * (r - 1)), c(0, cymbale(2), 0.25)]
        if r == 4:  # mythique : un second coup, encore plus haut
            y += [c(0.42, toum(0.4, 1.9), 1), c(0.42, boum(2.0, 1.3), 0.9)] + accord(0.42, (0, 4, 7, 12, 16, 19), lambda s: cuivre(s, 1.3, 1.3), 0.95) + accord(0.42, (7, 12, 16, 19), lambda s: voix(s, 1.6, 0.05), 0.6) + suite((24, 28, 31, 36, 40, 43), verre, 0.45, 0.09, 0.3, 0.9)
        return reverb(mix(D, *y), 0.8 + 0.4 * r, 0.16 + 0.03 * r)
    son("Tribune", f"TribuneUp{r}", f"La rareté monte : {('rare', 'épique', 'légendaire', 'mythique')[r - 1]}", -21 + 1.7 * r)(cran)


# === Vampire =================================================================================================================
@son("Vampire", "Growl", "Le vampire géant gronde entre ses dents : râle lent, souffle de serpent, plus menaçant que fort", -19)
def _():
    d = 2.6
    t = time(d)
    u = t / d
    rale = np.interp(u, (0, 0.5, 1), (34, 24, 13))  # la gorge claque de plus en plus lentement
    claquement = np.exp(-((np.cumsum(rale) / SR) % 1) * 5)
    gorge_ = sum(niveau(gorge(np.interp(u, (0, 0.15, 0.6, 1), (62, 78, 58, 41)) * k, d, "uoau", 1.0, 1.2, m)) * a for k, m, a in ((1, 0.74, 1), (1.06, 0.7, 0.6), (2.01, 0.8, 0.3)))
    siffle = noise(d, 2600, 6500) * (0.35 + 0.65 * claquement) * np.interp(u, (0, 0.1, 0.45, 0.8, 1), (0, 0.4, 0.25, 1, 0))
    return reverb(mix(3.4, c(0, forme(gorge_ * (0.25 + 0.75 * claquement), (0, 0), (0.05, 1), (1.6, 0.85), (d, 0)), 1), c(0, siffle, 0.16), c(0, forme(sousbasse(d, 58, 36, 2.0), (0, 0), (0.1, 1), (d, 0)), 0.45), *accord(0.1, (-12, -11), lambda k: voix(k, 1.8, 0.4, True), 0.12)), 2.6, 0.3)


# === Coffres =================================================================================================================
@son("Coffres", "ChestDawn", "Violet → or : l'explosion de l'actuel, plus ample, après un lever de soleil", -13, pic=T_DAWN, avant="coffres/Dawn.ogg")
def _(): return mix(4.2, c(0, coffres.dawn(), 1), c(0, v1("ChestDawn"), 0.4), c(T_DAWN, boum(1.6, 1.1), 0.5), c(T_DAWN, sousbasse(1.2, 120, 37, 0.4), 0.45), c(T_DAWN, np.tanh(glide(0.4, 420, 50, 0.1, 0.02) * 4), 0.9))


@son("Coffres", "ChestHush", "Souffle retenu avant l'ouverture : tout est aspiré, le cœur s'emballe, silence", -22, avant="coffres/Hush.ogg")
def _():
    d = 0.7
    t = time(d)
    h = cymbale(d)[:, ::-1] * (t / d) ** 2
    y = mix(d, c(0, vent(d, lambda x: 260 * 2 ** (4.6 * (x / d) ** 1.4)) * (1 - 0.4 * (t / d) * (0.5 + 0.5 * np.sin(TAU * (8 * t + 16 * t * t)))), 0.8), c(0, h, 0.4), *accord(0, (0, 7, 12), lambda s: niveau(cordes(s, d, 0.5, 3500)[:, : int(SR * d)]), 0.35), *[c(x, sousbasse(0.2, 110, 50, 0.07), v) for x, v in ((0, 0.4), (0.24, 0.55), (0.43, 0.75), (0.57, 0.9))])
    return forme(y, (0, 0.12), (0.35, 0.45), (d - 0.012, 1), (d, 0))


@son("Coffres", "ChestOpen1", "Ouverture commune : l'actuelle, avec un « clac » charnu et trois notes qui montent, celles qui donnent envie d'en rouvrir un", -16, avant="coffres/Open1.ogg")
def _(): return mix(2.0, c(0, coffres.opened(1), 1), c(0, toum(0.3, 1.4), 0.7), c(0, latch(0.7), 0.3), *suite((12, 16, 19), lambda s: marimba(s, 0.35), 0.1, 0.075, 0.4), *suite((24, 28, 31), verre, 0.1, 0.075, 0.22), c(0.33, piece(note(36)), 0.3, 0.3))


@son("Coffres", "ChestOpen4", "Ouverture légendaire : ta fanfare actuelle, plus large, et ses petits crépitements en avant", -12.5, avant="coffres/Open4.ogg")
def _():
    pluie = [c(0.4 + 3.0 * rng.random() ** 1.3, crepite(0.05, 2, 2500, 8000) if k % 2 else verre(rng.choice((24, 26, 28, 31, 33, 36)), 0.35, 0.09), rng.uniform(0.1, 0.32), rng.uniform(-0.95, 0.95)) for k in range(80)]
    return mix(4.6, c(0, coffres.opened(4), 1), c(0.34, sousbasse(1.0, 130, 37, 0.35), 0.55), c(0.34, tambour(50, 1.2), 0.4), *accord(0.34, (7, 12, 16, 19), lambda s: voix(s, 2.0, 0.06), 0.2), *pluie)


# === Emotes ==================================================================================================================
@son("Emotes", "AboveYou", "Above You : le même, avec un petit « ting » léger à la fin", -15, avant="emotes/AboveYou.ogg")
def _(): return mix(6.6, c(0, v1("AboveYou"), 1), c(5.0, reverb(mix(1.6, c(0, bell(note(36), 1.5, 0.45), 1), c(0, bell(note(43), 1.2, 0.3), 0.3)), 2.0, 0.35), 0.4))


# === Arène libre =============================================================================================================
for n in (1, 2, 3):
    def orbe(n=n):  # l'actuel, avec du poids dessous et une vraie queue
        a = ancien(f"Bien{n}")
        return reverb(mix(1.1 + 0.25 * n, c(0, a, 1), c(0, sousbasse(0.5, 170, 55, 0.12 + 0.04 * n), 0.6), c(0, toum(0.3, 1 + 0.2 * n), 0.45), *suite((0, 7, 12, 16)[: n + 1], lambda s: kalimba(s, 0.9), 0.06, 0.07, 0.3), *([c(0.1, verre(24, 0.9, 0.25), 0.18)] if n > 1 else []), *(accord(0.02, (-12, 0, 7), lambda s: supersaw(s, 0.3, 3000, 0.15), 0.35) if n > 2 else [])), 1.2, 0.2)
    def parfait(n=n):
        a = ancien(f"Parfait{n}")
        return reverb(mix(1.7 + 0.35 * n, c(0, a, 1), c(0, sousbasse(0.9, 190, 37 if n > 1 else 49, 0.2 + 0.07 * n), 0.85), c(0, tambour(55, 0.9), 0.25 + 0.1 * n), *suite((12, 16, 19, 24, 28, 31)[: 2 + n], verre, 0.08, 0.06, 0.2, 0.8), *accord(0.04, (0, 7, 12, 16)[: n + 1], lambda s: voix(s, 0.3 + 0.25 * n, 0.08), 0.28), *(accord(0, (-24, -12), lambda s: basse(s, 0.35, "sale"), 0.35) if n > 2 else [])), 1.6, 0.24)
    def furie(n=n):  # l'actuel, puis le nouveau en réponse, différent à chaque force
        a = ancien(f"Furie{n}")
        T = (1.5, 1.9, 2.5)[n - 1]
        y = [c(0, forme(a, (0, 1), (T, 0.85), (T + 0.5, 0)) if a.shape[1] > SR * (T + 0.5) else a, 1), c(T - 0.4, forme(vent(0.4, lambda t: 260 * 2 ** (9 * t)), (0, 0), (0.38, 1), (0.4, 0)), 0.45)]
        y += [c(T, toum(0.4, 1.6), 1), c(T, sousbasse(1.0, 150, 37, 0.35), 0.8)]
        if n == 1:  # montée de tambours, deux cuivres
            y += [c(T - 0.4 + 0.1 * k, tambour(90 - 8 * k, 0.5), 0.3 + 0.1 * k) for k in range(4)] + accord(T, (0, 7), lambda s: cuivre(s, 0.18, 1.2), 0.6) + accord(T + 0.27, (0, 7, 12), lambda s: cuivre(s, 0.6, 1.2), 0.8)
        elif n == 2:  # cristal qui tourbillonne, voix
            y += suite((12, 16, 19, 24, 28, 31, 36, 31, 28, 24), verre, T, 0.065, 0.35, 0.9) + accord(T, (0, 4, 7, 12), lambda s: voix(s, 0.9, 0.05), 0.7) + accord(T, (-12, 0, 7), lambda s: cuivre(s, 0.6, 1.2), 0.5)
        else:  # tout : trois accords, explosion, arpège de synthé
            for k, r in ((0, -4), (0.3, -2), (0.6, 0)):
                y += accord(T + k, [r + s for s in (-12, 0, 4, 7)], lambda s: cuivre(s, 0.2 if k < 0.6 else 1.0, 1.3), 0.9) + [c(T + k, tambour(48, 1.3), 0.8)]
            y += [c(T + 0.6, boum(2, 1.3), 1)] + suite((12, 16, 19, 24, 28, 31, 24, 28), lambda s: supersaw(s, 0.1, 4500, 0.09), T + 0.65, 0.1, 0.3, 0.9) + accord(T + 0.6, (0, 7, 12), lambda s: voix(s, 1.2, 0.05), 0.5)
        return reverb(mix(T + 1.7 + 0.3 * n, *y), 1.5, 0.18)
    f_ = ("fonte", "cristal", "synthé et basse")[n - 1]
    son("Arène libre", f"Orb{n}", f"Clic « Bien », force {n} : l'actuel, plus long et plus profond ({f_})", -24 + n, avant=f"arene-libre/Bien{n}.wav")(orbe)
    son("Arène libre", f"Perfect{n}", f"Clic « Parfait », force {n} : l'actuel, avec du grave et une queue lumineuse", -21 + n, avant=f"arene-libre/Parfait{n}.wav")(parfait)
    son("Arène libre", f"Fury{n}", f"Mode furie, force {n} : l'actuel, puis " + ("tambours et double cuivre", "tourbillon de cristal et chœur", "trois accords et une explosion")[n - 1], -18 + n, avant=f"arene-libre/Furie{n}.wav")(furie)


# === Ambiances ===============================================================================================================
D = 24.0


def evenements(d, liste, salle_=2.2, part=0.35):  # (moment, son, volume, côté) ; boucle
    y = np.zeros((2, int(SR * d)))
    for at, x, v, k in liste:
        ajoute(y, at, niveau(x), v, k)
    return reverb(y, salle_, part, rond=True)


h = lambda: rng.uniform(0, D)
bord = lambda a=0.9: rng.uniform(-a, a)


@son("Ambiances", "AmbianceStade", "Stade en fête : mains en rythme, « hey ! », tambours, cornes et grandes clameurs", -29, boucle=True)
def _():
    fete = lambda u: 0.35 + 0.65 * max(0, np.sin(TAU * (3 * u - 0.12))) ** 1.2  # une clameur après chaque encouragement
    corne = lambda k: filtre(mix(0.9, *[c(0, cuivre(k + x, 0.6, 1.0), 1) for x in (0, 7)]), 2400)
    crecelle = lambda: mix(0.9, *[c(0.045 * i, bloc(1100 + 60 * (i % 2)), 0.6) for i in range(18)])
    L_ = []
    for b in (0, 8, 16):  # clap, clap, clap-clap-clap, HEY ! deux fois, puis tout le monde explose
        for x in (0, 0.5, 1, 1.25, 1.5, 2, 2.5, 3, 3.25, 3.5):
            L_ += [(b + x, mains(45), 0.75, 0), (b + x, tambour(66, 0.6), 0.45, 0)]
        L_ += [(b + x, hey(60), 1.0, 0) for x in (1.75, 3.75)] + [(b + 4, mains(40, 0.1), 0.6, 0)]
        L_ += [(b + 4.1 + 0.16 * i + rng.uniform(0, 0.05), mains(14, 0.07), 0.5 * (1 - i / 22), bord()) for i in range(20)]
        L_ += [(b + 4.2 + rng.uniform(0, 2.5), cri("joie"), rng.uniform(0.3, 0.6), bord(0.7)) for _ in range(12)]
        L_ += [(b + 4.4, corne(0), 0.3, -0.6), (b + 5.3, corne(0), 0.24, 0.7), (b + 4.8, crecelle(), 0.16, 0.5), (b + 6.2, crecelle(), 0.12, -0.7)]
        L_ += [(b + 4.3 + rng.uniform(0, 3), sifflet(rng.uniform(0.4, 0.9)), rng.uniform(0.2, 0.35), bord()) for _ in range(3)]
    return niveau(foule_vive(D, 65, "joie", fete, 1.0, 1.2, 0.25)) * 0.8 + niveau(evenements(D, L_, 1.3, 0.25), 0.95)


# Colisée : ne pas ralentir des voix pour les rendre graves, la foule devient molle (Paul, 30/12/2026). De vrais hommes à voix
# basse, à vitesse normale, et très nombreux.
@lru_cache(None)
def hommes(sorte):
    banque = []
    for _ in range(40):
        f, k = rng.uniform(68, 125), rng.uniform(0.78, 0.92)
        d = rng.uniform(0.25, 0.4) if sorte == "hou" else rng.uniform(0.45, 1.3)
        u = np.linspace(0, 1, int(SR * d))
        h = f * (1.5 - 0.5 * u) if sorte == "hou" else f * 1.5 * (0.8 + 0.6 * np.sin(np.pi * np.clip(u * 1.15, 0, 1)) ** 0.6 - 0.2 * u)
        banque.append(niveau(gorge(h, d, "ou" if sorte == "hou" else ("ua", "oa", "ae", "ao", "a")[rng.integers(5)], rng.uniform(0.45, 0.95), 0.25, k)))
    return banque


def arene(combien, energie):  # gradins pleins : des milliers de voix d'hommes qui se recouvrent, quelques-unes tout près
    y, banque = np.zeros((2, int(SR * D))), hommes("cri")
    loin = [filtre(b, 1100) for b in banque]
    for _ in range(int(combien * D)):
        u = rng.random()
        e = energie(u)
        if rng.random() < 0.3 + 0.7 * e:
            pres = rng.random() < 0.12
            b, r = (banque if pres else loin)[rng.integers(40)], rng.uniform(0.9, 1.12)
            ajoute(y, u * D, np.interp(np.arange(0, len(b) - 1, r), np.arange(len(b)), b), (0.6 if pres else 0.32) * rng.uniform(0.5, 1) * (0.4 + 0.6 * e), bord(0.95))
    masse = bruit_rond(D, 90, 420) * houle(D, (5, 9, 14, 23), 0.4)  # le grondement commun, sous les voix
    return niveau(reverb(y, 1.6, 0.3, rond=True)) + niveau(masse, 0.3)


@lru_cache(None)
def guerriers():  # « HA-OU ! » : le souffle du h, la bouche qui s'ouvre puis se ferme, la gorge qui racle
    banque = []
    for _ in range(60):
        d, f, k = rng.uniform(0.3, 0.46), rng.uniform(66, 118), rng.uniform(0.7, 0.84)
        u = np.linspace(0, 1, int(SR * d))
        x = gorge(f * (1.15 + 0.45 * np.sin(np.pi * np.clip(u * 1.6, 0, 1)) - 0.45 * u), d, ("aou", "ao", "aau")[rng.integers(3)], rng.uniform(0.5, 0.9), 0.25, k)
        x = niveau(x) * np.exp(-1.6 * u) + 0.5 * niveau(noise(d, 500, 3200)) * np.exp(-u * d / 0.035)
        banque.append(x)
    return banque


@lru_cache(None)
def haou(n):  # trois rangs : devant (net), au milieu, puis l'autre côté de l'arène, plus sourd et un peu en retard
    y, g = np.zeros((2, int(SR * 1.0))), guerriers()
    for part, retard, flou, haut, v in ((0.2, 0.0, 0.012, 4500, 0.7), (0.4, 0.02, 0.022, 1900, 0.65), (0.4, 0.075, 0.035, 900, 0.65)):
        rang = np.zeros_like(y)
        for _ in range(int(n * part)):
            ajoute(rang, 0.03 + retard + abs(rng.normal(0, flou)), g[rng.integers(60)], rng.uniform(0.5, 1), bord(0.95))
        y += niveau(filtre(rang, haut)) * v
    return np.tanh(1.3 * niveau(y))


def pas_lourds(v=1.0):  # le coup grave, le claquement des sandales sur la pierre, la poussière qui retombe
    pierre = [c(0.012 + abs(rng.normal(0, 0.014)), choc(0.12, rng.uniform(0.6, 1.3), 0.5), 0.16) for _ in range(24)]
    return mix(0.9, c(0, tambour(43, 0.75), 1.0), c(0, boum(0.5, 0.5), 0.35), *pierre, c(0.03, noise(0.25, 300, 1800) * np.exp(-time(0.25) / 0.06), 0.10)) * v


def boucliers():  # des dizaines d'armes frappées sur le bois et le bronze
    coups = [c(abs(rng.normal(0, 0.012)), bloc(rng.uniform(330, 620)), 0.3) for _ in range(12)]
    return mix(0.6, *coups, c(0, ring(0.5, [523, 871, 1290, 1840], [0.16, 0.12, 0.08, 0.05], [0.3, 0.25, 0.18, 0.1]), 0.25))


def appel(boucle_):  # boucle_ : liste de (temps, quoi, force) ; la foule se tait un peu sous chaque cri, puis hurle à la fin
    L_, creux = [], np.ones(int(SR * D))
    for t, quoi, v in boucle_:
        x = {"p": lambda: pas_lourds(), "b": boucliers, "H": lambda: haou(260), "h": lambda: haou(110)}[quoi]()
        L_.append((t, x, v * (0.95 if quoi in "Hh" else 0.8 if quoi == "p" else 0.35), 0))
        if quoi in "Hh":
            k = np.arange(int(SR * 0.55)) + int(SR * t)
            creux[k % len(creux)] = np.minimum(creux[k % len(creux)], 0.55 + 0.45 * np.linspace(0, 1, len(k)) ** 2)
    def energie(u):  # calme, tendu, puis la clameur de 19,6 à 24 s, qui retombe sur le début
        t = u * D
        return 1.0 if t > 19.6 else 0.35 + 0.35 * (t / 19.6) ** 1.5 + 0.4 * np.exp(-t / 1.2)
    t = time(D)
    force = np.interp(t, (0, 1.6, 14, 19.4, 19.8, 22.5, 24), (0.8, 0.62, 0.75, 0.85, 1.35, 1.25, 0.8))
    foule_ = arene(190, energie) * force * creux
    joie = [(19.7 + rng.uniform(0, 3.2), hommes("cri")[rng.integers(40)], rng.uniform(0.25, 0.5), bord(0.8)) for _ in range(45)]
    return foule_ + evenements(D, L_, 1.5, 0.22) * 1.0 + evenements(D, joie, 1.5, 0.3) * 0.5


def rythme(serre):  # 120 à la minute, douze mesures de 2 s
    L_ = []
    for m in range(0, 8):  # boum boum HAOU !  puis les boucliers s'y mettent
        b, fort = 2 * m, 0.75 + 0.035 * m
        L_ += [(b, "p", fort), (b + 0.5, "p", fort), (b + 1, "p", fort * 1.1), (b + 1, "H" if m > 1 else "h", fort)]
        if m > 3:
            L_ += [(b + x, "b", fort) for x in (0, 0.5, 0.75, 1)] + [(b + 1.5, "h", fort * 0.8)]
    if serre:  # HAOU ! HAOU ! HAOU ! de plus en plus vite
        t, pas = 16.0, 0.5
        while t < 19.2:
            L_ += [(t, "p", 1.0), (t, "h", 0.95), (t, "b", 0.9)]
            t, pas = t + pas, max(0.22, pas * 0.9)
    else:  # roulement de pieds, silence, un seul cri énorme
        L_ += [(16 + 0.25 * i, "p", 0.55 + 0.04 * i) for i in range(12)] + [(16 + x, "h", 1.0) for x in (0.5, 1.5, 2.5)]
    return L_ + [(19.5, "p", 1.3), (19.5, "H", 1.35), (19.5, "b", 1.2)]


@son("Ambiances", "AmbianceColiseeB1", "Colisée B1, la charge : « boum boum HAOU ! », les boucliers s'y mettent, les cris accélèrent, puis toute l'arène explose", -28, boucle=True)
def _(): return appel(rythme(True))


@son("Ambiances", "AmbianceColiseeB2", "Colisée B2, le grand cri : même rythme, roulement de pieds, un souffle de silence, un seul « HAOU ! » énorme, puis l'explosion", -28, boucle=True)
def _(): return appel(rythme(False))


@son("Ambiances", "AmbianceInferno", "Les enfers : plaintes au loin, murmures, chaînes, un cœur sous la pierre", -29, boucle=True)
def _():
    t = time(D)
    k = lambda f: round(f * D) / D  # nombre entier de tours : la boucle se referme
    bourdon = sum(np.sin(TAU * k(f) * t + i) * (0.6 + 0.4 * np.sin(TAU * (i + 2) / D * t + i)) for i, f in enumerate((36.7, 38.9, 73.4, 77.8, 110, 155.6, 164.8)))
    def chaine(): return mix(1.6, *[c(0.09 * i + rng.uniform(0, 0.03), latch(rng.uniform(0.45, 0.75), 0.25), rng.uniform(0.3, 1), bord(0.3)) for i in range(12)])
    def grince():  # métal qui gémit
        d = 2.6
        x = time(d)
        f = 190 + 60 * np.sin(TAU * 0.4 * x + rng.uniform(0, 6)) + 25 * np.sin(TAU * 1.7 * x)
        return filtre(np.tanh(3 * scie(f, d)) * (0.5 + 0.5 * np.sign(np.sin(TAU * 31 * x + 3 * np.sin(TAU * 2 * x)))), 1100, 0.8) * np.sin(np.pi * x / d)
    def chuchote():  # murmure sans voix : que du souffle, tout près d'une oreille
        y = np.zeros(int(SR * 2))
        for i in range(9):
            s = gorge(110, 0.14, "aeiou"[rng.integers(5)] + "aeiou"[rng.integers(5)], 0, 12, 1.1) * rng.uniform(0.5, 1)
            i0 = int(SR * (0.19 * i + rng.uniform(0, 0.04)))
            y[i0 : i0 + len(s)] += s
        return y
    def respire():
        x = time(3.0)
        return gorge(48, 3.0, "uau", 1, 6, 0.75) * np.sin(np.pi * x / 3.0) ** 1.5
    L_ = [(h(), cri("plainte"), rng.uniform(0.1, 0.38), bord()) for _ in range(17)] + [(x, chuchote(), 0.24, s) for x, s in ((2, -0.95), (8.5, 0.95), (13, -0.8), (19, 0.9))] + [(x, chaine(), 0.22, s) for x, s in ((5, 0.6), (16, -0.7))] + [(x, grince(), 0.24, s) for x, s in ((10.5, -0.4), (21.5, 0.5))] + [(x, respire(), 0.5, 0) for x in (0.5, 12)] + [(17.5, cloche_d_airain(-12, 4), 0.3, 0)]
    L_ += [(1.5 * i + o, sousbasse(0.4, 90, 40, 0.12), v, 0) for i in range(16) for o, v in ((0, 0.75), (0.27, 0.5))]
    return niveau(np.stack([bourdon, np.roll(bourdon, 900)])) * 0.4 + niveau(evenements(D, L_, 4.0, 0.7)) + feu_rond(D, 110, 500, 3500) * 0.12


@son("Ambiances", "AmbianceNeon", "Mégapole sous la pluie, la nuit : nappes de synthé lentes, engins au loin, néons qui grésillent, aucune voix", -30, boucle=True)
def _():
    def nappe(notes, d, fc):  # grand synthé cuivré : il s'ouvre lentement, puis se referme
        x = sum(supersaw(n, d, 6000, 0.0, 0.05, 0.3) for n in notes)
        m = x.shape[1] / SR
        return filtre(x, lambda t: 180 + fc * np.sin(np.pi * np.clip(t / m, 0, 1)) ** 2, 0.25) * np.sin(np.pi * np.linspace(0, 1, x.shape[1])) ** 0.8
    def engin(f, d=6.5):  # il passe loin au-dessus des tours
        x = time(d)
        u = (x - d / 2) / 1.1
        g = f * (1 - 0.06 * np.tanh(u))
        m = sum(np.sin(TAU * np.cumsum(g * k) / SR + k) / k for k in (1, 1.01, 2, 3)) + niveau(noise(d, 120, 900)[0], 0.8)
        return vole(np.stack([m, m]), -0.9, 0.9) / (1 + u**2)
    gresille = lambda: filtre(np.tanh(3 * np.sin(TAU * 100 * time(0.9))) * (rng.random(20).repeat(2205)[: int(SR * 0.9)] > 0.45), 2600) * np.sin(np.pi * time(0.9) / 0.9) ** 0.3
    goutte = lambda: glide(0.09, rng.uniform(900, 1700), rng.uniform(1700, 2600), 0.03, 0.02)
    L_ = [(0, nappe((-24, -12, -5, 0), 8, 1500), 0.75, 0), (8, nappe((-27, -15, -8, 0), 8, 1300), 0.7, 0), (16, nappe((-29, -17, -5, 2), 8, 1700), 0.75, 0)]  # ré, si, la : la boucle retombe sur ré
    L_ += [(x, nappe((n,), 3.2, 2600), v, k) for x, n, v, k in ((4, 7, 0.16, 0.4), (12.5, 4, 0.14, -0.4), (20, 9, 0.16, 0.2))]
    L_ += [(x, engin(f), v, 0) for x, f, v in ((2.5, 62, 0.4), (10.5, 73, 0.32), (18.5, 55, 0.42))]
    L_ += [(x, filtre(boum(3.0, 0.8), 260), v, k) for x, v, k in ((6.5, 0.4, -0.5), (17.2, 0.32, 0.6))]
    L_ += [(x, gresille(), 0.06, k) for x, k in ((1.2, -0.8), (9.4, 0.7), (14.8, -0.6), (22.3, 0.8))]
    L_ += [(h(), goutte(), rng.uniform(0.02, 0.08), bord()) for _ in range(90)]
    pluie = bruit_rond(D, 1200, 7000) * 0.05 * houle(D, (1, 3), 0.7) + feu_rond(D, 1500, 2500, 8000) * 0.10
    return evenements(D, L_, 4.5, 0.4) + pluie + bruit_rond(D, 40, 160) * 0.12


if __name__ == "__main__":
    lance()
