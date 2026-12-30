# Tous les effets et les ambiances du jeu, sauf les combos et le trou noir (déjà validés par Paul).
#   python art/sons/effets.py [noms…] --vers <dossier>     (numpy ; plusieurs processus)
# Une seule famille, celle des combos validés : un « toum » rond et boisé, de petits métaux doux, un silence net après.
# Fréquent = court, sec et discret ; rare = long, large et chanté. Tout est en ré (voir studio.py).
# `cible` : force voulue en jeu. Le Volume à mettre dans Config en est déduit, donc l'équilibre entre les sons est mesuré.
import json, os, sys
from concurrent.futures import ProcessPoolExecutor

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from studio import *
from combos import toum, metal, monte, coupe
from gestes import souffle, choc, grains, frotte, claque, tissu, vole, derape
from musiques import ecrit

SONS = {}


def son(cat, nom, dit, cible, pic=None, avant=None, boucle=False):  # avant : le fichier actuel, pour comparer
    def pose(f):
        SONS[nom] = dict(f=f, cat=cat, dit=dit, cible=cible, pic=pic, avant=avant, boucle=boucle)
        return f

    return pose


def c(at, x, v=1.0, cote=0.0):  # une couche, ramenée à un volume connu
    return (at, niveau(x, v), cote)


def suite(notes, jeu, debut=0.0, pas=0.06, v=0.5, large=0.6):  # notes qui s'enchaînent, d'une oreille à l'autre
    n = max(1, len(notes) - 1)
    return [c(debut + pas * i, jeu(s), v, -large + 2 * large * i / n) for i, s in enumerate(notes)]


def accord(at, notes, jeu, v=0.3):
    return [c(at, sum(niveau(jeu(s)) for s in notes), v)]


def rond_(f0, f1, d=0.2, q=0.07, vite=0.03):  # corps rond : une hauteur qui glisse, un peu de bois
    return mix(d, (0, glide(d, f0, f1, q, vite)), (0, ring(0.1, [f1 * 2.1, f1 * 3.2], [0.02, 0.012], [0.3, 0.2])))


verre = lambda s, d=1.2, q=0.4: bell(note(s), d, q) + bell(note(s) * 1.004, d, q * 0.7, 0.5)
ping = lambda s: metal(s, 0.07, 1, 0.35)


# === Gestes : entendus sans arrêt, donc courts et doux ======================================================================
@son("Gestes", "Jump", "Saut : petite poussée ronde qui monte", -28, avant=None)
def _(): return mix(0.26, c(0, rond_(170, 360, 0.2, 0.06, 0.05), 0.9), c(0, choc(0.1, 0.8, 0.8), 0.45), c(0.01, swish(0.2, 700, 3200, 0.3), 0.28))


@son("Gestes", "Salto", "Double saut : l'air tourne une fois autour de toi, une note claire au sommet", -27)
def _(): return mix(0.5, c(0, rond_(240, 520, 0.2, 0.06, 0.05), 0.8), c(0.04, vole(swish(0.17, 900, 4200, 0.5), -0.8, 0.6), 0.5), c(0.19, vole(swish(0.17, 1100, 5000, 0.45), 0.8, -0.6), 0.42), c(0.1, ping(19), 0.3))


@son("Gestes", "AirDash", "Dash en l'air : départ sec, souffle qui file vers le grave", -25, avant="gestes/dash_air_C.wav")
def _(): return reverb(mix(0.6, c(0, claque(), 0.5), c(0, rond_(620, 130, 0.3, 0.08, 0.04), 0.9), c(0.01, souffle(0.42, 3200, 380, 0.12, 0.8), 0.7), c(0.02, ping(12), 0.22)), 0.5, 0.1)


@son("Gestes", "Dash", "Dash au sol : coup rond, souffle, puis dérapage léger", -24, pic=0.075, avant="gestes/dash_C.wav")
def _(): return mix(0.7, c(0, choc(0.1, 0.8), 0.25), c(0.07, claque(), 0.5), c(0.07, rond_(560, 95, 0.32, 0.09, 0.035), 1.0), c(0.07, souffle(0.3, 2800, 420, 0.12, 0.8), 0.6), c(0.26, frotte(0.34, 260, 2200, derape, 45), 0.32), c(0.27, grains(0.36, 34, 500, 3000, 0.007, lambda u: 1 - u), 0.28))


@son("Gestes", "Roll", "Roulade : trois appuis amortis qui roulent", -27, avant="gestes/roulade_C.wav")
def _(): return mix(0.55, *[c(t, mix(0.22, c(0, choc(0.2, p), 0.7), c(0, rond_(f, f * 0.6, 0.16, 0.05), 0.7)), v, k) for t, p, f, v, k in ((0, 1.5, 170, 1, -0.2), (0.15, 1.3, 200, 0.6, 0.2), (0.31, 1, 240, 0.45, 0))], c(0.02, tissu(0.4), 0.3))


@son("Gestes", "Land", "Réception : pieds qui se posent, poids rond, un peu de poussière", -28, avant="gestes/reception_C.wav")
def _(): return mix(0.4, c(0, choc(0.25, 1.4), 0.8), c(0, rond_(190, 82, 0.24, 0.07), 0.9), c(0.03, grains(0.32, 22, 600, 3200, 0.007, lambda u: (1 - u) ** 1.5), 0.28))


@son("Gestes", "Step", "Pas de course : presque rien, feutré", -37, avant="gestes/pas_C.wav")
def _(): return mix(0.13, c(0, choc(0.11, 0.7, 0.7), 0.9), c(0, rond_(230, 140, 0.08, 0.025), 0.5))


@son("Gestes", "Dive", "Figure avant : poussée, l'air monte puis plonge", -26, avant="gestes/plongeon_C.wav")
def _(): return mix(0.66, c(0, rond_(180, 380, 0.2, 0.06, 0.05), 0.8), c(0, choc(0.12, 1), 0.4), c(0.03, souffle(0.3, 700, 2800, 0.5, 0.7), 0.5), c(0.27, souffle(0.36, 3000, 500, 0.45, 0.8), 0.65), c(0.24, ping(16), 0.22))


@son("Gestes", "DiveLand", "Figure avant, réception : mains, dos, pieds", -27, avant="gestes/plongeon-sol_C.wav")
def _(): return mix(0.5, *[c(t, mix(0.22, c(0, choc(0.2, p), 0.7), c(0, rond_(f, f * 0.55, 0.16, 0.05), 0.7)), v) for t, p, f, v in ((0.0, 1, 230, 0.8), (0.1, 1.6, 160, 1), (0.17, 0.9, 260, 0.5))], c(0.02, tissu(0.3), 0.3))


@son("Gestes", "Wheel", "Roue : une jambe puis l'autre fendent l'air", -26, avant="gestes/roue_C.wav")
def _(): return mix(0.62, c(0, rond_(190, 330, 0.18, 0.05, 0.05), 0.7), c(0, choc(0.12, 1), 0.4), *[c(t, vole(swish(0.19, lo, lo * 4.3, 0.5), a, -a), v) for t, lo, a, v in ((0.05, 800, -0.8, 0.55), (0.21, 1050, 0.8, 0.7), (0.38, 850, -0.7, 0.5))], c(0.24, ping(14), 0.2))


@son("Gestes", "WheelLand", "Roue, réception : un pied, puis l'autre", -28, avant="gestes/roue-sol_C.wav")
def _(): return mix(0.36, *[c(t, mix(0.2, c(0, choc(0.18, p), 0.7), c(0, rond_(f, f * 0.55, 0.15, 0.05), 0.8)), v, k) for t, p, f, v, k in ((0.0, 0.9, 240, 0.75, 0.3), (0.075, 1.3, 185, 1, -0.3))])


@son("Gestes", "Spring", "Carte Ressort : le sol fait « boïng » et te lance", -22, pic=None)
def _():
    d = 0.75
    t = time(d)
    f = (150 + 190 * np.clip(t / 0.3, 0, 1)) * (1 + 0.28 * np.exp(-t / 0.2) * np.sin(TAU * (13 - 5 * t) * t))
    p = TAU * np.cumsum(f) / SR
    y = (np.sin(p) + 0.5 * np.sin(2 * p) + 0.3 * np.sin(3.01 * p)) * np.exp(-t / 0.2) * (1 - np.exp(-t / 0.003))
    return mix(d, c(0, y, 0.9), c(0, toum(0.3, 1.2), 0.7), c(0.06, swish(0.3, 500, 3500, 0.3), 0.25), c(0.05, ping(24), 0.2))


# === Coups reçus =============================================================================================================
@son("Coups", "Hit", "Touché : choc mat, puis deux notes qui tombent. On sent la vie perdue sans que ce soit agressif", -17)
def _(): return reverb(mix(0.6, c(0, np.tanh(glide(0.35, 420, 70, 0.1, 0.025) * 2.5), 1), c(0, noise(0.09, 500, 5000) * np.exp(-time(0.09) / 0.016), 0.6), c(0, ring(0.3, [note(1), note(7), note(13)], [0.07, 0.05, 0.03], [1, 0.7, 0.5]), 0.45), c(0.09, metal(8, 0.09, 1, 0.4), 0.35, -0.3), c(0.18, metal(1, 0.12, 1, 0.4), 0.35, 0.3)), 0.6, 0.12)


@son("Coups", "Eliminated", "Éliminé : le choc, le monde ralentit, l'aura s'éteint", -15)
def _():
    d = 1.9
    t = time(1.5)
    chute = sum(np.sin(TAU * np.cumsum(note(s) * 2 ** (-1.6 * (t / 1.5) ** 1.5)) / SR) for s in (0, 4, 7)) * np.exp(-t / 0.7)
    return reverb(mix(d, c(0, np.tanh(glide(0.6, 380, 48, 0.2, 0.03) * 3), 1), c(0, noise(0.2, 300, 5000) * np.exp(-time(0.2) / 0.03), 0.6), c(0.08, filtre(chute, lambda u: 3500 * np.exp(-u / 0.5) + 250), 0.45), c(0.1, vent(1.2, lambda u: 3000 * 2 ** (-3.6 * u / 1.2)) * np.exp(-time(1.2) / 0.5), 0.3), c(0.95, tambour(52, 0.9), 0.55)), 1.6, 0.3)


# === Canons et balles (muets aujourd'hui) ====================================================================================
@son("Canons et balles", "CannonWarn", "Un canon s'allume, 0,5 s avant le tir : il se charge", -31)
def _():
    t = time(0.5)
    y = sum(np.sin(TAU * np.cumsum(f * 2 ** (t / 0.5 * 0.58)) / SR) for f in (note(0), note(0) * 1.006, note(12)))
    return mix(0.55, c(0, forme(y, (0, 0), (0.03, 0.4), (0.46, 1), (0.5, 0)), 0.7), c(0, bloc(900), 0.5), c(0.1, forme(noise(0.4, 1200, 5000), (0, 0), (0.36, 1), (0.4, 0)), 0.2))


def tir(f0, f1, d, poids, air):
    return reverb(mix(d, c(0, np.tanh(glide(d * 0.8, f0, f1, 0.07 * poids, 0.025) * 1.8), 1), c(0, noise(0.12, 300, 2600) * np.exp(-time(0.12) / (0.02 * poids)), 0.55), c(0, ring(0.15, [f1 * 4.1, f1 * 6.3], [0.03, 0.02], [0.5, 0.3]), 0.3), c(0.02, swish(d * 0.7, 500 * air, 2600 * air, 0.15), 0.3)), 0.7, 0.13)


@son("Canons et balles", "CannonFire", "Tir normal : « pomp » rond, pas un coup de feu", -28)
def _(): return tir(420, 78, 0.42, 1, 1)


@son("Canons et balles", "CannonFast", "Balle rapide : plus sec, et ça siffle", -27)
def _(): return mix(0.45, c(0, tir(640, 120, 0.36, 0.7, 1.8), 1), c(0.03, glide(0.3, 2100, 1100, 0.09, 0.12), 0.16))


@son("Canons et balles", "CannonBig", "Grosse balle : lourd, on lève la tête", -24)
def _(): return mix(0.85, c(0, tir(330, 47, 0.8, 2, 0.7), 1), c(0, tambour(58, 0.7), 0.6))


@son("Canons et balles", "BallBounce", "Une balle rebondit au sol", -31)
def _(): return mix(0.24, c(0, rond_(300, 150, 0.2, 0.05), 1), c(0.015, glide(0.16, 260, 480, 0.05, 0.05), 0.45), c(0, choc(0.08, 0.7), 0.35))


@son("Canons et balles", "BallPop", "Une balle éclate sur un joueur", -24)
def _(): return mix(0.4, c(0, glide(0.12, 900, 240, 0.03, 0.02), 0.8), c(0, noise(0.1, 700, 6000) * np.exp(-time(0.1) / 0.014), 0.7), c(0, toum(0.3), 0.7), c(0.03, grains(0.32, 18, 1200, 5000, 0.006, lambda u: 1 - u), 0.35))


@son("Canons et balles", "BallsClear", "Fin de vague : toutes les balles éclatent en cascade joyeuse", -21)
def _(): return reverb(mix(1.1, *[c(0.05 * i ** 0.9, mix(0.2, c(0, glide(0.12, 500 + 90 * i, 260 + 50 * i, 0.035, 0.02), 1), c(0, ping(s), 0.5)), 0.5 + 0.04 * i, (-0.7, 0.7, -0.3, 0.4)[i % 4]) for i, s in enumerate((0, 4, 7, 12, 16, 19, 24, 28))], c(0.4, crepite(0.6, 18, 2500, 8000), 0.2)), 0.8, 0.18)


# === Déroulé de la manche (muet aujourd'hui) =================================================================================
@son("Manche", "CountTick", "Compte à rebours : trois, deux, un", -24)
def _(): return mix(0.35, c(0, toum(0.3), 0.9), c(0, marimba(0, 0.3), 0.6), c(0, marimba(12, 0.25), 0.3))


@son("Manche", "CountGo", "Partez !", -19)
def _(): return reverb(mix(1.0, c(0, toum(0.35, 1.4), 1), *accord(0, (0, 7, 12, 16), lambda s: cuivre(s, 0.45, 1.2), 0.75), *suite((12, 16, 19, 24), ping, 0.02, 0.04, 0.3), c(0, cymbale(1.0), 0.3)), 0.9, 0.2)


@son("Manche", "WaveStart", "Annonce « Vague N » : deux tambours et un appel", -21)
def _(): return reverb(mix(1.5, c(0, tambour(62), 0.9), c(0.18, tambour(62), 0.6), c(0.36, tambour(52), 1), *accord(0.36, (-12, -5, 0, 7), lambda s: cuivre(s, 0.6), 0.6), c(0.36, metal(12, 0.3, 1, 0.8), 0.25), c(0.0, swish(0.36, 400, 3500, 0.95), 0.25)), 1.4, 0.25)


@son("Manche", "WaveClear", "Vague survécue : petite fanfare, confettis", -20)
def _(): return reverb(mix(2.2, *[x for at, n, d in ((0, (0, 4, 7), 0.12), (0.15, (0, 4, 7), 0.12), (0.3, (4, 7, 12, 16), 0.7)) for x in accord(at, n, lambda s: cuivre(s, d, 1.1), 0.65)], c(0, toum(), 0.6), c(0.15, toum(), 0.6), c(0.3, toum(0.35, 1.4), 1), *suite((12, 16, 19, 24, 28, 31), kalimba, 0.34, 0.07, 0.35), c(0.35, crepite(1.3, 40, 3000, 9000) * np.exp(-time(1.3) / 0.5), 0.22)), 1.3, 0.24)


@son("Manche", "CardsDeal", "Les trois cartes bonus arrivent : flap, flap, flap", -24)
def _(): return reverb(mix(0.9, *[x for i, s in enumerate((0, 7, 12)) for x in (c(0.14 * i, swish(0.14, 700, 4500, 0.7), 0.45, -0.6 + 0.6 * i), c(0.14 * i + 0.1, mix(0.3, c(0, wood(1.5, 0.2), 1), c(0, kalimba(s, 0.3), 0.7)), 0.7, -0.6 + 0.6 * i))]), 0.6, 0.15)


@son("Manche", "CardPick", "Carte choisie : elle claque dans la main, puis brille", -20)
def _(): return reverb(mix(1.1, c(0, wood(1.3, 0.25), 0.8), c(0, toum(), 0.9), *suite((12, 19, 24, 28), verre, 0.05, 0.05, 0.38), c(0.04, voix(12, 0.6, 0.05), 0.22), c(0.04, voix(7, 0.6, 0.05), 0.2)), 1.0, 0.22)


@son("Manche", "HeartUp", "Un cœur revient : battement chaud et note qui monte", -21)
def _(): return reverb(mix(1.1, c(0, glide(0.25, 130, 62, 0.08), 0.9), c(0.16, glide(0.25, 110, 55, 0.09), 0.7), c(0, choc(0.1, 1.2), 0.3), *suite((4, 7, 12, 16), harpe, 0.16, 0.07, 0.5), c(0.16, voix(4, 0.6, 0.15), 0.25)), 1.0, 0.22)


@son("Manche", "ShieldBlock", "Bouclier simple : la balle ricoche sur du cristal", -20)
def _(): return reverb(mix(0.7, c(0, rond_(420, 160, 0.25, 0.07), 0.9), c(0, ring(0.6, [note(12) * k for k in (1, 1.51, 2.24, 3.1)], [0.16, 0.12, 0.08, 0.05], [1, 0.7, 0.5, 0.3]), 0.7), c(0.02, glide(0.3, 700, 1900, 0.08, 0.1), 0.2, 0.4)), 0.7, 0.16)


@son("Manche", "LastOne", "Dernier survivant : la couronne se pose, tout le stade se lève", -18, pic=0.5)
def _(): return reverb(mix(3.2, c(0, forme(vent(0.5, lambda t: 300 * 2 ** (7 * t)), (0, 0), (0.48, 1), (0.5, 0)), 0.35), c(0.5, tambour(52, 1.2), 1), *accord(0.5, (-12, 0, 4, 7, 12), lambda s: cuivre(s, 1.5, 1.2), 0.7), *accord(0.5, (7, 12, 16), lambda s: voix(s, 1.6, 0.06), 0.4), *suite((12, 16, 19, 24, 28, 31, 36), verre, 0.52, 0.06, 0.26), c(0.5, forme(foule(2.6), (0, 0), (0.4, 1), (2.6, 0)), 0.3)), 1.8, 0.28)


def jingle(d, evenements, salle_=1.8, part=0.26):
    return reverb(mix(d, *evenements), salle_, part)


@son("Manche", "Victory", "Victoire : le thème « Aura » en fanfare", -17)
def _():
    T = 0.42
    y = []
    for b, s, l in ((0, 7, 0.6), (0.75, 12, 0.6), (1.5, 14, 0.4), (2, 16, 1.4), (3.5, 19, 0.45), (4, 24, 4)):
        y += [c(b * T, cuivre(s, l * T, 1.2), 0.75), c(b * T, cuivre(s - 12, l * T), 0.4), c(b * T, kalimba(s + 12), 0.25, 0.4)]
    for b, n in ((0, (-12, 0, 4, 7)), (2, (-7, 0, 5, 9)), (3, (-5, 2, 7, 11)), (4, (-12, -5, 0, 4, 7, 12))):
        y += accord(b * T, n, lambda s: cordes(s, (4 if b == 4 else 0.95) * T, 0.05), 0.42) + [c(b * T, tambour(52 if b == 4 else 62), 0.8)]
    y += [c((3 + k / 4) * T, caisse("nette", k % 2), 0.2 + 0.08 * k) for k in range(4)] + accord(4 * T, (7, 12, 16, 19), lambda s: voix(s, 1.7, 0.06), 0.4) + [c(4 * T, cymbale(2.4), 0.45), c(3.8 * T, forme(foule(3), (0, 0), (0.5, 1), (3, 0)), 0.28)]
    return jingle(5.2, y + suite((12, 16, 19, 24, 28, 31, 36), verre, 4 * T, 0.07, 0.22))


@son("Manche", "Defeat", "Fin de Coupe perdue : le même thème, doux, qui donne envie d'y retourner", -21)
def _():
    T = 0.5
    y = [c(b * T, kalimba(s), 0.7) for b, s in ((0, 7), (0.75, 12), (1.5, 14), (2, 16), (3.5, 12), (4, 9), (5, 7))]
    for b, n in ((0, (-15, 0, 4, 9)), (2, (-19, -3, 0, 5)), (4, (-17, -5, 2, 7))):
        y += accord(b * T, n, lambda s: cordes(s, 1.9 * T, 0.2, 1700), 0.42) + accord(b * T, n[1:], lambda s: piano_e(s, 1.8 * T), 0.3)
    return jingle(4.4, y, 2.2, 0.32)


@son("Manche", "LevelUp", "Niveau gagné : escalier de notes et bouquet", -19)
def _(): return reverb(mix(1.9, *suite((0, 4, 7, 12, 16), lambda s: marimba(s, 0.4), 0, 0.075, 0.6), *[c(0.075 * i, toum(0.2), 0.3 + 0.05 * i) for i in range(5)], c(0.4, toum(0.35, 1.5), 1), *accord(0.4, (0, 7, 12, 16, 19), lambda s: cuivre(s, 0.6, 1.2), 0.55), *suite((24, 28, 31, 36), verre, 0.42, 0.06, 0.26)), 1.3, 0.25)


def piece(f): return ring(0.4, [f, f * 1.506, f * 2.07, f * 2.9], [0.13, 0.09, 0.05, 0.03], [1, 0.6, 0.35, 0.2])


@son("Manche", "Coins", "Pièces gagnées : une petite pluie ronde", -26)
def _(): return mix(0.95, *[c(0.055 * i, piece(note((24, 28, 31, 26, 31, 36, 28, 36)[i])), 0.75 - 0.05 * i, (-0.5, 0.4, -0.1, 0.6)[i % 4]) for i in range(8)], *[c(0.055 * i, toum(0.12), 0.3) for i in range(0, 8, 2)])


@son("Manche", "ReviveHeart", "Seconde chance : cœur qui bat pendant le choix, en boucle", -24, boucle=True)
def _():
    m = Morceau(60, 2)
    for b in range(8):
        m.joue("c", b, mix(0.4, c(0, glide(0.35, 120, 50, 0.1), 1), c(0, choc(0.12, 1.4, 0.4), 0.5)), 1, 0, 0), m.joue("c", b + 0.24, glide(0.35, 100, 46, 0.1), 0.65, 0, 0)
        m.joue("n", b, cordes(0 if b % 8 < 4 else 1, 0.9, 0.3, 900), 1, 0, 0)
    return m.mixe({"c": (-3, dict(part=0.15)), "n": (-13, dict(part=0.4, salle=2))}, -20)


@son("Manche", "ReviveYes", "Relevé : l'aura revient d'un coup", -17, pic=0.45)
def _(): return reverb(mix(2.2, c(0, forme(vent(0.45, lambda t: 250 * 2 ** (9 * t)), (0, 0), (0.43, 1), (0.45, 0)), 0.5), *suite((0, 4, 7, 12), harpe, 0, 0.1, 0.3), c(0.45, toum(0.4, 1.6), 1), c(0.45, tambour(55), 0.7), *accord(0.45, (0, 7, 12, 16), lambda s: voix(s, 1.1, 0.04), 0.6), *accord(0.45, (-12, 0, 7), lambda s: cuivre(s, 0.8, 1.2), 0.5), *suite((19, 24, 28, 31), verre, 0.47, 0.06, 0.25)), 1.6, 0.28)


# === Arrivée dans une arène : juste après le trou noir, sous « Welcome to… » =================================================
@son("Arrivées", "ArriveSport", "The Stadium : tambour du kop, cuivres, la foule se lève", -19)
def _(): return reverb(mix(4.2, *[c(t, tambour(66, 0.7), v) for t, v in ((0, 0.9), (0.25, 0.7), (0.5, 0.9), (0.62, 0.6), (0.75, 1))], *accord(0.75, (0, 4, 7, 12), lambda s: cuivre(s, 0.25, 1.2), 0.6), *accord(1.1, (-2, 2, 5, 10), lambda s: cuivre(s, 0.25, 1.2), 0.6), *accord(1.45, (0, 7, 12, 16), lambda s: cuivre(s, 1.2, 1.2), 0.75), c(1.45, tambour(52, 1.2), 1), c(1.45, cymbale(2), 0.4), c(0.3, forme(foule(3.8), (0, 0), (1.4, 1), (3.8, 0)), 0.45), *[c(2.3 + 0.3 * k, caisse("claps", k), 0.35 * (1 - k / 8)) for k in range(5)]), 1.8, 0.25)


@son("Arrivées", "ArriveForest", "Enchanted Forest : harpe, oiseaux, un chœur qui s'ouvre", -21)
def _(): return reverb(mix(5.0, *suite((-12, -5, 0, 4, 7, 12, 16, 18, 19, 24, 28), harpe, 0, 0.085, 0.5, 0.8), *accord(0.8, (0, 7, 12, 16), lambda s: voix(s, 2.6, 0.9), 0.45), *[c(b, flute(s, d), 0.4) for b, s, d in ((1.3, 19, 0.35), (1.7, 18, 0.2), (1.95, 16, 0.35), (2.4, 19, 1.4))], *[c(t, oiseau(f), 0.13, k) for t, f, k in ((0.9, 3200, -0.8), (2.0, 3900, 0.7), (3.2, 3400, -0.5))], *suite((36, 31, 28, 24), verre, 2.5, 0.12, 0.15)), 2.4, 0.33)


@son("Arrivées", "ArriveNeon", "Neon City : les tubes s'allument un à un, puis la ville entière", -19, pic=None)
def _():
    y = []
    for i, t in enumerate((0, 0.32, 0.5, 0.86, 1.0)):
        y += [c(t, relais(), 0.5, (-0.6, 0.5, -0.2, 0.7, 0)[i]), c(t, forme(filtre(scie(note(-12), 0.3) + scie(note(-12) * 1.01, 0.3), 1800), (0, 1), (0.2, 0.5), (0.3, 0)), 0.22, (-0.6, 0.5, -0.2, 0.7, 0)[i])]
    y += accord(1.3, (-12, -5, 0, 4, 7, 11), lambda s: supersaw(s, 1.8, 4200, 0.9), 0.85) + [c(1.3, kick("club"), 0.9), c(1.3, basse(-24, 1.6, "neon"), 0.6), c(1.3, cymbale(2.2), 0.3)]
    y += suite((12, 19, 24, 16, 19, 28, 24, 31), lambda s: supersaw(s, 0.08, 4500, 0.07), 1.55, 0.117, 0.24)
    return reverb(echo(mix(4.4, *y), 0.35, part=0.2), 1.9, 0.24)


@son("Arrivées", "ArriveGladiator", "The Colosseum : les lettres s'abattent, trompes et chœur", -18)
def _(): return reverb(mix(5.2, *[x for i, t in enumerate((0, 0.55, 1.1)) for x in (c(t, tambour(50, 1.2), 0.8 + 0.1 * i), c(t, noise(0.5, 80, 1400) * np.exp(-time(0.5) / 0.09), 0.4), c(t, ring(0.9, [870, 1310, 2040, 2990], [0.25, 0.18, 0.1, 0.06], [1, 0.8, 0.5, 0.3]), 0.18))], *accord(1.1, (-12, -5, 0), lambda s: cuivre(s, 0.5), 0.6), *accord(1.75, (-11, -4, 1), lambda s: cuivre(s, 0.35), 0.6), *accord(2.2, (-12, -5, 0, 4, 7), lambda s: cuivre(s, 1.6, 1.1), 0.85), c(2.2, tambour(46, 1.4), 1), *accord(1.1, (0, 7), lambda s: voix(s, 1.0, 0.1), 0.35), *accord(2.2, (0, 4, 7, 12), lambda s: voix(s, 2.2, 0.08), 0.5)), 2.6, 0.32)


@son("Arrivées", "ArriveInferno", "Inferno : la lave monte, cloche, chœur grave, tout s'embrase", -17, pic=None)
def _():
    d = 1.6
    t = time(d)
    gronde = np.tanh(3 * sum(np.sin(TAU * f * t * (1 + 0.12 * t)) for f in (36.7, 55, 73.4))) * (0.75 + 0.25 * np.sin(TAU * 9 * t))
    return reverb(mix(5.2, c(0, cloche_d_airain(-12, 3), 0.55), c(0, forme(gronde, (0, 0), (1.5, 1), (d, 0)), 0.5), c(0, forme(vent(d, lambda u: 180 * 2 ** (3.4 * u / d)), (0, 0), (1.55, 1), (d, 0)), 0.45), c(0.2, crepite(4.4, 90, 700, 5000), 0.3), c(1.6, boum(2.6, 1.3), 1), *accord(1.6, (-24, -12, -11, -5, 0), lambda s: cuivre(s, 1.6, 1.1), 0.65), *accord(1.6, (-12, -5, 0, 1), lambda s: voix(s, 2.4, 0.06, True), 0.6), c(1.6, forme(noise(3.2, 90, 1200) * houle(3.2, (7, 13, 23)), (0, 0), (0.2, 1), (3.2, 0)), 0.3)), 2.8, 0.3)


def oiseau(f): return mix(0.45, *[(0.09 * i, glide(0.09, f * (1 + 0.12 * (i % 2)), f * (1.25 - 0.1 * i), 0.03, 0.03) * (1 - 0.18 * i)) for i in range(4)])
def relais(): return mix(0.12, c(0, latch(0.8, 0.1), 0.7), c(0, crepite(0.1, 8, 2000, 9000), 0.6))


# === Tribune =================================================================================================================
@son("Tribune", "TribuneTick", "La roulette défile : un tic boisé par balle", -29)
def _(): return mix(0.12, c(0, bloc(980), 1), c(0, rond_(420, 260, 0.08, 0.02), 0.6))


@son("Tribune", "TribuneUp", "La rareté monte d'un cran", -20)
def _(): return reverb(mix(1.1, c(0, toum(0.35, 1.3), 1), c(0, swish(0.3, 500, 6000, 0.1), 0.3), *suite((12, 16, 19, 24), ping, 0.02, 0.05, 0.45), *accord(0.03, (0, 7, 12), lambda s: cuivre(s, 0.3, 1.2), 0.4)), 0.9, 0.2)


@son("Tribune", "TribuneThrow", "Tu lances ta balle dans l'arène", -23)
def _(): return mix(0.8, c(0, tissu(0.2), 0.3), c(0, swish(0.22, 500, 3500, 0.4), 0.6), c(0.15, rond_(200, 420, 0.22, 0.07, 0.05), 0.9), c(0.18, vole(souffle(0.55, 1800, 700, 0.15), -0.4, 0.5), 0.4))


@son("Tribune", "ZoneSlow", "Zone lente : gros « splotch » collant", -21)
def _(): return mix(0.9, c(0, choc(0.3, 1.8, 0.4), 0.9), c(0, rond_(260, 70, 0.4, 0.13, 0.08), 0.9), *[c(0.08 + 0.07 * i + rng.uniform(0, 0.03), glide(0.12, 180 + 60 * i, 420 + 90 * i, 0.03, 0.04), 0.4 - 0.04 * i, rng.uniform(-0.6, 0.6)) for i in range(7)])


@son("Tribune", "ZoneIce", "Zone de glace : le sol gèle d'un coup", -21)
def _(): return reverb(mix(1.2, c(0, rond_(500, 180, 0.2, 0.05), 0.7), c(0, forme(noise(0.7, 3000, 9000), (0, 1), (0.15, 0.35), (0.7, 0)), 0.3), *[c(0.02 + 0.5 * (i / 13) ** 1.4, verre(rng.choice((24, 28, 31, 36, 38, 40)), 0.5, 0.1), 0.4 - 0.02 * i, rng.uniform(-0.8, 0.8)) for i in range(14)], c(0.05, crepite(0.6, 40, 3000, 9000) * np.exp(-time(0.6) / 0.2), 0.35)), 0.9, 0.2)


@son("Tribune", "ZoneFrag", "Balle à fragments : tic-tac serré, puis elle éclate", -19, pic=0.8)
def _(): return reverb(mix(1.7, *[c(0.8 * (1 - (1 - i / 7) ** 1.5), bloc(800 + 90 * i), 0.3 + 0.03 * i) for i in range(7)], c(0.8, boum(0.8, 1), 0.8), c(0.8, toum(0.35, 1.5), 1), *[c(0.82 + 0.05 * i, metal(7 + 5 * (i % 4), 0.05), 0.3, (-0.7, 0.7)[i % 2]) for i in range(7)]), 0.8, 0.16)


@son("Tribune", "ZoneFire", "Zone de feu : ça s'embrase et ça crépite", -19)
def _(): return mix(1.8, c(0, rond_(210, 60, 0.5, 0.15, 0.06), 1), c(0, forme(vent(0.9, lambda t: 250 * 2 ** (2.6 * np.minimum(t / 0.2, 1) - 1.5 * t)), (0, 0), (0.07, 1), (0.9, 0)), 0.8), c(0.1, forme(crepite(1.6, 60, 900, 6000), (0, 1), (1.6, 0)), 0.5), c(0.1, forme(noise(1.6, 90, 700), (0, 0.8), (1.6, 0)), 0.4))


# === Interface (muette aujourd'hui) ==========================================================================================
@son("Menus", "UiClick", "Appui sur un bouton", -31)
def _(): return mix(0.1, c(0, rond_(520, 330, 0.08, 0.022), 1), c(0, bloc(1250), 0.45))


@son("Menus", "UiOpen", "Une fenêtre s'ouvre", -29)
def _(): return mix(0.4, c(0, swish(0.18, 600, 3500, 0.6), 0.35), *suite((7, 12, 19), lambda s: kalimba(s, 0.35), 0.02, 0.05, 0.6, 0.3))


@son("Menus", "UiClose", "Elle se ferme : les mêmes notes à l'envers", -30)
def _(): return mix(0.35, c(0, swish(0.16, 600, 2800, 0.3), 0.3), *suite((12, 7), lambda s: kalimba(s, 0.28), 0, 0.055, 0.6, 0.2), c(0.06, bloc(620), 0.3))


@son("Menus", "UiBuy", "Achat réussi : pièces, tampon, éclat", -21)
def _(): return reverb(mix(1.1, c(0, piece(note(31)), 0.5, -0.4), c(0.07, piece(note(36)), 0.5, 0.4), c(0.17, toum(0.35, 1.4), 1), c(0.17, wood(1.1, 0.2), 0.5), *suite((12, 16, 19, 24), verre, 0.2, 0.05, 0.36), *accord(0.17, (0, 7, 12), lambda s: cuivre(s, 0.25), 0.3)), 0.8, 0.18)


@son("Menus", "UiEquip", "Objet équipé : un clic d'attache et un frisson d'aura", -25)
def _(): return reverb(mix(0.6, c(0, latch(0.8, 0.2), 0.5), c(0.05, toum(0.25), 0.9), c(0.05, swish(0.35, 900, 6000, 0.2), 0.3), c(0.07, verre(19, 0.5, 0.16), 0.4), c(0.11, verre(24, 0.5, 0.14), 0.3)), 0.6, 0.15)


@son("Menus", "UiDenied", "Impossible, ou pas assez de pièces : deux notes basses, sans punir", -27)
def _(): return mix(0.32, c(0, mix(0.15, c(0, rond_(230, 170, 0.14, 0.04), 1), c(0, marimba(-7, 0.15), 0.6)), 0.9), c(0.12, mix(0.18, c(0, rond_(190, 130, 0.17, 0.05), 1), c(0, marimba(-11, 0.18), 0.6)), 1))


@son("Menus", "UiClaim", "Cadeau ou défi récupéré", -20)
def _(): return reverb(mix(1.3, c(0, wood(1.4, 0.2), 0.5), c(0.03, swish(0.25, 600, 5000, 0.6), 0.3), *suite((0, 7, 12, 16, 19, 24), kalimba, 0.05, 0.055, 0.55), c(0.35, toum(0.3, 1.2), 0.7), c(0.38, crepite(0.7, 24, 3000, 9000) * np.exp(-time(0.7) / 0.25), 0.2)), 1.0, 0.22)


@son("Menus", "UiNotif", "Succès débloqué ou nouvelle : deux cloches", -23)
def _(): return reverb(mix(1.0, c(0, kalimba(12, 0.8), 0.7, -0.2), c(0.11, kalimba(19, 0.9), 0.8, 0.2), c(0.11, verre(31), 0.2), c(0, toum(0.2), 0.4)), 1.0, 0.22)


@son("Menus", "MatchFound", "La Coupe est prête : appel qui rassemble", -18)
def _(): return reverb(mix(2.0, *[c(t, tambour(62, 0.7), v) for t, v in ((0, 0.8), (0.16, 0.6), (0.32, 1))], *accord(0, (0, 7), lambda s: cuivre(s, 0.12, 1.1), 0.5), *accord(0.16, (0, 7), lambda s: cuivre(s, 0.12, 1.1), 0.5), *accord(0.32, (0, 7, 12, 16), lambda s: cuivre(s, 0.9, 1.2), 0.8), *suite((12, 19, 24, 31), verre, 0.36, 0.08, 0.25)), 1.5, 0.25)


@son("Menus", "PortalEnter", "Traverser un portail : cousin léger du trou noir", -21, pic=None)
def _(): return reverb(mix(1.5, c(0, forme(tourne(vent(1.0, lambda t: 260 * 2 ** (3.6 * t)), lambda u: 1.4 * u**2), (0, 0), (0.75, 1), (1.0, 0)), 0.8), c(0, forme(glide(0.9, 70, 260, 0.9, 0.5), (0, 0), (0.75, 1), (0.9, 0)), 0.5), c(0.75, rond_(300, 60, 0.5, 0.15, 0.06), 1), *suite((12, 19, 24, 28), verre, 0.76, 0.05, 0.25)), 1.5, 0.25)


# === Le vampire (fin de l'Inferno) ===========================================================================================
@son("Vampire", "Growl", "Il grogne : énorme mais un peu ridicule", -17)
def _():
    d = 1.9
    t = time(d)
    f = 62 * (1 + 0.35 * np.sin(np.pi * np.clip(t / d, 0, 1)) + 0.04 * np.sin(TAU * 6 * t)) * (1 + 0.02 * band(rng.standard_normal(len(t)), 20, 60))
    gorge = np.tanh(3 * (scie(f, d) + scie(f * 0.5, d, 0.3) + 0.6 * scie(f * 1.02, d, 0.6))) * (0.6 + 0.4 * np.sin(TAU * np.cumsum(f * 0.25) / SR))
    y = filtre(gorge, lambda u: 380 + 900 * np.sin(np.pi * np.clip(u / d, 0, 1)) ** 1.5, 1.1) + 0.5 * band(gorge, 900, 2600) * 0.5
    return reverb(mix(d + 0.3, c(0, forme(y, (0, 0), (0.12, 1), (1.2, 0.85), (d, 0)), 1), c(0, forme(noise(d, 250, 2200), (0, 0), (0.2, 1), (d, 0)), 0.2)), 2.2, 0.28)


@son("Vampire", "AuraBoom", "Ton aura explose", -15)
def _(): return reverb(mix(2.4, c(0, boum(1.8, 1.2), 1), c(0, toum(0.4, 1.6), 0.7), *accord(0, (-12, 0, 7, 12), lambda s: cuivre(s, 1.0, 1.3), 0.6), *accord(0.02, (7, 12, 16), lambda s: voix(s, 1.4, 0.04), 0.4), c(0.05, crepite(1.6, 60, 1500, 8000) * np.exp(-time(1.6) / 0.6), 0.3)), 1.8, 0.26)


@son("Vampire", "Flop", "Ses boules de feu s'éteignent : « pfff… pouêt »", -20)
def _():
    t = time(0.45)
    f = 330 * 2 ** (-0.9 * t / 0.45) * (1 + 0.05 * np.sin(TAU * 17 * t))
    y = filtre(carre(f, 0.45, 0.3), lambda u: 900 + 1400 * np.exp(-u / 0.12), 1.0)
    return mix(1.0, c(0, noise(0.4, 1200, 7000) * np.exp(-time(0.4) / 0.13), 0.45), c(0.1, forme(y, (0, 0), (0.03, 1), (0.3, 0.8), (0.45, 0)), 0.8), c(0.58, forme(monte(np.stack([y, y]), -5)[:, : int(SR * 0.3)], (0, 0), (0.02, 1), (0.28, 0)), 0.5))


@son("Vampire", "Glug", "Il coule dans la lave", -18)
def _(): return reverb(mix(2.0, c(0, choc(0.5, 2.5, 0.4), 0.7), c(0, rond_(170, 45, 0.7, 0.2, 0.12), 0.8), *[c(0.15 + 1.5 * (i / 13) ** 0.9 + rng.uniform(0, 0.05), glide(0.2, 95 + 12 * i, 230 + 34 * i, 0.055, 0.07), 0.75 - 0.045 * i, rng.uniform(-0.5, 0.5)) for i in range(14)], c(0, forme(noise(1.8, 70, 500), (0, 0.8), (1.8, 0)), 0.35)), 1.2, 0.18)


@son("Vampire", "MoggedTitle", "« MOGGED » tombe à l'écran : l'écran tremble", -14)
def _(): return reverb(mix(2.6, c(0, np.tanh(glide(1.2, 300, 36, 0.4, 0.05) * 3), 1), c(0, noise(0.3, 400, 7000) * np.exp(-time(0.3) / 0.04), 0.7), *accord(0, (-24, -12, -5, 0, 4, 7), lambda s: cuivre(s, 1.3, 1.3), 0.75), *accord(0, (0, 7, 12), lambda s: voix(s, 1.7, 0.03), 0.4), *suite((12, 16, 19, 24, 28), verre, 0.1, 0.06, 0.25), c(0.25, tambour(50, 1), 0.5)), 2.0, 0.28)


# === Cartes légendaires ======================================================================================================
from legendaires import aile, brasier, cri, cascade, pieces, T_AILES, T_FERME, T_COURONNE, T_BORD


@son("Cartes légendaires", "Phoenix", "Phénix : braises qui montent, les ailes s'ouvrent, chœur", -16, pic=None, avant="legendaires/PhenixC.wav")
def _(): return reverb(mix(3.0, c(0, forme(brasier(1.8), (0, 0.2), (0.45, 1), (1.8, 0)), 0.4), c(0, forme(vent(0.5, lambda t: 260 * 2 ** (6 * t)), (0, 0), (0.48, 1), (0.5, 0)), 0.45), *suite((0, 4, 7, 12, 16, 19), harpe, 0.04, 0.075, 0.45), c(T_AILES, toum(0.4, 1.6), 0.9), c(T_AILES, aile(), 0.6, -0.5), c(T_AILES + 0.04, aile(), 0.6, 0.5), c(T_AILES + 0.05, cri(1.1, 880, 1320, 880, 0.15), 0.3), *accord(T_AILES, (0, 4, 7, 12), lambda s: voix(s, 1.7, 0.08), 0.6), *accord(T_AILES, (-12, 0, 7), lambda s: cuivre(s, 1.0, 1.1), 0.45), *suite((24, 28, 31, 36), verre, T_AILES + 0.05, 0.08, 0.2)), 2.0, 0.3)


@son("Cartes légendaires", "EternalShield", "Bouclier éternel : huit runes, puis la bulle se referme", -19, pic=T_FERME, avant="legendaires/BouclierA.wav")
def _(): return reverb(mix(1.9, *suite((0, 2, 4, 7, 9, 12, 14, 16), kalimba, 0.05, 0.055, 0.4, 0.8), c(T_FERME, toum(0.4, 1.4), 1), *accord(T_FERME, (7, 12, 19, 24), verre, 0.7), *accord(T_FERME, (0, 7, 12), lambda s: voix(s, 0.7, 0.04, True), 0.4)), 1.4, 0.26)


@son("Cartes légendaires", "EternalBreak", "La bulle bloque une balle et se brise", -18, avant="legendaires/BouclierBrise.wav")
def _(): return reverb(mix(1.0, c(0, toum(0.35, 1.3), 1), c(0, noise(0.1, 1500, 8000) * np.exp(-time(0.1) / 0.02), 0.5), c(0, ring(0.5, [note(12) * k for k in (1, 1.47, 2.09, 2.9)], [0.12, 0.09, 0.06, 0.04], [1, 0.7, 0.5, 0.3]), 0.55), *[c(0.02 + 0.5 * (i / 17) ** 1.5, bell(rng.uniform(1400, 4000), 0.25, 0.05), 0.32 * (1 - i / 22), rng.uniform(-0.9, 0.9)) for i in range(18)]), 0.8, 0.18)


@son("Cartes légendaires", "ArenaKing", "Roi de l'arène : la couronne descend, trompettes et or", -17, pic=T_COURONNE, avant="legendaires/RoiA.wav")
def _(): return reverb(mix(3.0, *suite((0, 4, 7, 12, 16, 19, 24), harpe, 0.06, 0.09, 0.4), c(0.15, forme(vent(0.65, lambda t: 2600 * 2 ** (-3.4 * t)), (0, 0), (0.5, 1), (0.65, 0)), 0.2), c(T_COURONNE, toum(0.4, 1.6), 1), c(T_COURONNE, ring(1.2, [note(12), note(12) * 2.76, note(12) * 4.1], [0.45, 0.22, 0.12], [1, 0.5, 0.3]), 0.4), *accord(T_COURONNE, (0, 4, 7, 12), lambda s: cuivre(s, 0.9, 1.2), 0.75), *accord(T_COURONNE, (7, 12, 16), lambda s: voix(s, 1.4, 0.05), 0.4), *[(t, x * 0.8, k) for t, x, k in pieces(1.7, 12, T_COURONNE + 0.12)]), 1.7, 0.28)


@son("Cartes légendaires", "AuraStorm", "Tempête d'aura : les arcs frappent un à un, puis tout éclate", -16, pic=None, avant="legendaires/TempeteH.wav")
def _(): return reverb(mix(2.9, c(0, toum(0.35, 1.5), 0.5), c(0, forme(vent(0.8, lambda t: 220 * 2 ** (3.8 * t)), (0, 0), (0.75, 1), (0.8, 0)), 0.4), *[x for t, y, k in cascade(8, 0.8, 0.24, 0.5, 0.9) for x in (c(t, y, 0.5, k), c(t, glide(0.18, 260, 90, 0.05), 0.5, k))], c(T_BORD, boum(1.8, 1.3), 1), c(T_BORD, toum(0.4, 1.6), 0.7), *accord(T_BORD, (-12, -5, 0, 7), lambda s: cuivre(s, 0.9, 1.3), 0.45), c(T_BORD + 0.05, crepite(1.5, 55, 1500, 8000) * np.exp(-time(1.5) / 0.5), 0.35)), 1.8, 0.24)


# === Coffres : la série monte avec la rareté (moments : ceux de Controllers/ChestOpening) ====================================
T_SWAP, T_DAWN, T_BLAST = 0.16, 1.05, 2.5


@son("Coffres", "ChestLand", "Le coffre tombe : lourd, ses ferrures tintent", -19, avant="coffres/Land.ogg")
def _(): return reverb(mix(0.9, c(0, tambour(58, 0.6), 0.9), c(0, wood(0.7), 0.8), c(0, toum(0.35, 1.5), 0.6), *[c(t, latch(p), v, k) for t, p, v, k in ((0.02, 0.7, 0.35, -0.3), (0.09, 0.9, 0.22, 0.3), (0.15, 1.05, 0.13, 0))]), 0.8, 0.22)


@son("Coffres", "ChestKnock", "Chaque appui : on frappe, le couvercle répond", -23, avant="coffres/Knock.ogg")
def _(): return reverb(mix(0.42, c(0, wood(1), 0.9), c(0, toum(0.25), 0.8), c(0.17, latch(0.85, 0.2), 0.3), c(0.175, wood(1.35, 0.2), 0.35)), 0.4, 0.13)


@son("Coffres", "ChestNote", "La note de l'appui, plus haute à chaque fois", -26, avant="coffres/Note.ogg")
def _(): return reverb(mix(1.3, c(0, kalimba(0), 0.9), c(0, verre(12), 0.35), c(0.02, verre(19), 0.15)), 1.2, 0.25)


@son("Coffres", "ChestEvolve", "Il devient bleu ou violet", -19, pic=T_SWAP, avant="coffres/Evolve.ogg")
def _(): return reverb(mix(1.9, c(0, forme(vent(T_SWAP, lambda t: 500 * 2 ** (18 * t)), (0, 0), (T_SWAP - 0.01, 1), (T_SWAP, 0)), 0.5), c(T_SWAP, toum(0.4, 1.6), 1), c(T_SWAP, tambour(60, 0.7), 0.5), *accord(T_SWAP, (-12, -5, 0), lambda s: cuivre(s, 0.45, 1.1), 0.5), *suite((12, 16, 19, 24, 28), verre, T_SWAP + 0.02, 0.055, 0.35)), 1.4, 0.28)


@son("Coffres", "ChestDawn", "Violet → or : le soleil se lève, puis l'accord éclate", -17, pic=T_DAWN, avant="coffres/Dawn.ogg")
def _(): return reverb(mix(3.8, c(0, forme(vent(T_DAWN, lambda t: 240 * 2 ** (4.2 * t / T_DAWN)), (0, 0), (T_DAWN - 0.02, 1), (T_DAWN, 0)), 0.4), *accord(0, (-12, -5, 0), lambda s: forme(voix(s, T_DAWN - 0.4, 0.7), (0, 0.2), (T_DAWN - 0.03, 1), (T_DAWN, 0)), 0.35), *[c(0.15 + 0.82 * (i / 14) ** 0.85, harpe(s), 0.18 + 0.02 * i, -0.8 + 0.11 * i) for i, s in enumerate((-12, -8, -5, -3, 0, 2, 4, 7, 9, 12, 14, 16, 19, 21, 24))], c(T_DAWN, toum(0.4, 1.7), 0.9), c(T_DAWN, tambour(50, 1.2), 0.8), *accord(T_DAWN, (-24, -12, -5, 0, 4), lambda s: cuivre(s, 1.1, 1.2), 0.7), *accord(T_DAWN, (0, 4, 7, 12), lambda s: voix(s, 1.8, 0.05), 0.6), *suite((12, 16, 19, 24, 28, 31, 36), verre, T_DAWN + 0.02, 0.08, 0.25)), 2.2, 0.32)


@son("Coffres", "ChestEclipse", "Or → mythique : la lune éteint tout, un éclat, puis l'or explose", -15, pic=None, avant="coffres/Eclipse.ogg")
def _():
    L = T_BLAST - 1.95
    t, u = time(1.4), time(L)
    chute = sum(np.sin(TAU * np.cumsum(note(s) * 2 ** (-1.4 * np.clip((t - 0.25) / 1.15, 0, 1) ** 1.6)) / SR) for s in (0, 4, 7, 12)) * np.exp(-t / 0.8)
    gronde = np.tanh(4 * sum(np.sin(TAU * f * u * (1 + 0.25 * u)) for f in (36.7, 55.2, 73.9))) * (u / L) ** 1.5
    return reverb(mix(5.2, c(0, toum(0.35, 1.3), 0.7), *suite((12, 16, 19, 24), verre, 0, 0.03, 0.3), c(0.05, filtre(chute, lambda v: 3500 * np.exp(-v / 0.45) + 180), 0.45), c(0.25, vent(1.35, lambda v: 5000 * 2 ** (-5 * v / 1.35)) * np.sin(np.pi * time(1.35) / 1.35), 0.3), c(1.72, verre(43, 0.9, 0.35), 0.18, 0.3), c(1.9, filtre(gronde, 1200), 0.35), c(1.9, forme(vent(L, lambda v: 200 * 2 ** (4.5 * v / L)), (0, 0), (L - 0.02, 1), (L, 0)), 0.4),
                      c(T_BLAST, boum(2.2, 1.3), 1), c(T_BLAST, toum(0.4, 1.8), 0.6), *accord(T_BLAST, (-24, -17, -12, -5, 0), lambda s: cuivre(s, 1.6, 1.3), 0.7), *accord(T_BLAST, (-12, -5, 0, 4, 7), lambda s: voix(s, 2.0, 0.04, True), 0.6), *suite((12, 16, 19, 24), verre, T_BLAST + 0.05, 0.1, 0.16), c(T_BLAST + 0.2, crepite(2.2, 60, 1200, 5000) * np.exp(-time(2.2) / 0.8), 0.22)), 2.6, 0.32)


@son("Coffres", "ChestHush", "Souffle retenu juste avant l'ouverture (épique et plus)", -27, avant="coffres/Hush.ogg")
def _():
    d = 0.7
    y = mix(d, c(0, vent(d, lambda t: 320 * 2 ** (3.8 * (t / d) ** 1.5)), 0.7), c(0, reverb(mix(d, *suite((12, 19, 24), verre, 0, 0.03, 0.5)), 0.6, 0.4)[:, ::-1], 0.5))
    return forme(y, (0, 0.03), (0.3, 0.2), (d - 0.015, 1), (d, 0))


def ouvre(r):  # la même serrure, un accord de plus en plus grand
    d = (1.7, 2.2, 2.9, 4.0, 5.0)[r - 1]
    y = [c(0, latch(0.75), 0.5), c(0, wood(0.8), 0.6), c(0, toum(0.35, 1 + 0.18 * r), 0.6 + 0.08 * r), c(0.02, swish(0.5, 500, 5000, 0.4), 0.14 + 0.05 * r)]
    if r < 5:
        y += suite(((12, 16, 19), (12, 16, 19, 24), (7, 12, 16, 19, 24), (7, 12, 16, 19, 24, 28))[r - 1], kalimba, 0.03, 0.06, 0.5) + suite((24, 28, 31, 36)[: r + 1], verre, 0.1 + 0.05 * r, 0.09, 0.14 + 0.03 * r)
    if r in (2, 3):
        y += [c(0, tambour(58, 0.9), 0.3 * r)] + accord(0.02, (0, 7, 12), lambda s: cordes(s, 0.5 + 0.4 * r), 0.2 + 0.05 * r)
    if r == 3:
        y += accord(0, (-12, -5, 2), lambda s: cuivre(s, 0.9, 1.1), 0.5) + accord(0.03, (0, 4, 7, 14), lambda s: voix(s, 1.4, 0.06), 0.45)
    if r == 4:  # ta-ta-taaa
        for at, n, l in ((0, (-12, -5, 0), 0.12), (0.17, (-12, -5, 4), 0.12), (0.34, (-24, -12, 0, 4, 7), 1.5)):
            y += accord(at, n, lambda s: cuivre(s, l, 1.2), 0.8)
        y += accord(0.34, (0, 4, 7, 12, 16), lambda s: voix(s, 2.2, 0.06), 0.55) + [c(0.34, tambour(50, 1.2), 0.9), c(0.34, cymbale(2.4), 0.3)]
    if r == 5:  # si bémol, do, ré majeur : la nuit se résout en lumière quand la carte se pose
        for at, k, l in ((0, -4, 0.45), (0.57, -2, 0.45), (1.14, 0, 2.2)):
            y += accord(at, [k + s for s in (-24, -12, -5, 0, 4)], lambda s: cuivre(s, l, 1.25), 0.8) + accord(at, [k + s for s in (0, 4, 7, 12)], lambda s: voix(s, l + 0.1, 0.05), 0.55) + [c(at, tambour(50, 1.2), 0.85)]
        y += suite((12, 16, 19, 24, 28, 31, 36), verre, 1.16, 0.09, 0.28) + [c(1.14, cymbale(3), 0.4)]
    y += [c(0.25 if r < 4 else 0.5, crepite(d - 0.7, 8 * r, 3500, 9000) * np.exp(-time(d - 0.7) / 0.6), 0.06 * r)]
    return reverb(mix(d, *y), 0.8 + 0.35 * r, 0.18 + 0.03 * r)


for r, (nom, cible) in enumerate((("commun", -22), ("rare", -20), ("épique", -18), ("légendaire", -16), ("mythique", -15)), 1):
    son("Coffres", f"ChestOpen{r}", f"Ouverture : {nom}", cible, avant=f"coffres/Open{r}.ogg")(lambda r=r: ouvre(r))


@son("Coffres", "ChestCard", "La carte gagnée se pose", -22, avant="coffres/Card.ogg")
def _(): return reverb(mix(1.1, c(0, toum(0.35, 1.3), 1), c(0, wood(1.5, 0.2), 0.4), *suite((19, 24, 31), verre, 0.03, 0.05, 0.35)), 1.0, 0.2)


# === Emotes : moments calés sur les animations (art/sons/emotes.py) ==========================================================
@son("Emotes", "TooCool", "Too Cool : il se retourne, « hmph », un éclat de lunettes", -20, avant="emotes/TooCool.ogg")
def _(): return reverb(mix(3.0, c(0, basse(-12, 0.25, "slap"), 0.5), c(0.35, basse(-5, 0.15, "slap"), 0.4), c(0.7, swish(0.35, 500, 3000), 0.45), c(1.05, basse(-12, 0.3, "slap"), 0.5), c(1.62, forme(filtre(scie(112, 0.3), 750, 1.2) + noise(0.3, 700, 2600)[0] * 0.3, (0, 0), (0.05, 1), (0.16, 0.6), (0.3, 0)), 0.5), c(1.7, verre(36), 0.4), c(1.76, verre(43), 0.3, 0.3), *accord(1.7, (-12, 0, 4, 10), lambda s: cuivre(s, 0.35, 1.1), 0.5), c(1.7, toum(0.35, 1.4), 0.7)), 1.2, 0.18)


@son("Emotes", "HypeHorn", "Hype Horn : trois coups de trompe, la foule répond", -18, avant="emotes/HypeHorn.ogg")
def _(): return reverb(mix(3.8, *[x for t, d, n in ((0.85, 0.2, (-5, -1, 2)), (1.2, 0.2, (-5, -1, 2)), (1.76, 1.1, (0, 4, 7))) for x in accord(t, n, lambda s: cuivre(s, d, 1.5), 0.9) + [c(t, tambour(66, 0.6), 0.5)]], c(1.9, forme(foule(1.9), (0, 0), (0.4, 1), (1.9, 0)), 0.4)), 1.3, 0.2)


@son("Emotes", "VillainArc", "Villain Arc : ça gronde, l'œil s'allume, tout éclate", -17, avant="emotes/VillainArc.ogg")
def _(): return reverb(mix(5.1, *accord(0, (-24, -17, -11), lambda s: cordes(s, 1.7, 1.2, 1300), 0.5), *[c(t, tambour(48, 0.8), 0.3 + 0.12 * i) for i, t in enumerate((0, 0.5, 1.0, 1.5))], c(1.08, verre(35, 1.2, 0.4), 0.35), c(1.7, forme(vent(0.36, lambda t: 300 * 2 ** (11 * t)), (0, 0), (0.34, 1), (0.36, 0)), 0.5), c(2.06, boum(2.4, 1.2), 1), *accord(2.06, (-24, -12, -11, -5, 1), lambda s: cuivre(s, 1.3, 1.2), 0.7), *accord(2.06, (-12, -11, -5, 0), lambda s: voix(s, 2.0, 0.05, True), 0.5), c(2.2, crepite(1.8, 40), 0.25)), 2.2, 0.28)


@son("Emotes", "AboveYou", "Above You : il s'élève, chœur et notes de verre", -20, avant="emotes/AboveYou.ogg")
def _(): return reverb(mix(6.0, c(0.3, swish(0.7, 200, 1800, 0.8), 0.3), c(0.8, glide(1.2, 60, 170, 0.5, 0.5), 0.4), *accord(0.8, (-12, -5, 0, 4, 11), lambda s: voix(s, 4.2, 1.0), 0.75), *accord(0.8, (-12, 0, 7), lambda s: cordes(s, 4, 1.2, 2200), 0.35), *suite((12, 16, 19, 23, 28, 31), verre, 1.0, 0.16, 0.3, 0.8), *suite((12, 16, 19, 23, 28), harpe, 2.6, 0.14, 0.2, 0.8)), 2.8, 0.36)


@son("Emotes", "AuraFarmer", "Aura Farmer : boucle de 4 s, basse lourde et cloche", -21, avant="emotes/AuraFarmer.ogg", boucle=True)
def _():
    m = Morceau(120, 2)
    for b in (0, 1.5, 2, 4, 5.5, 6, 7.5): m.grosse("k", b, kick("lourd"))
    for b in (1, 3, 5, 7): m.joue("s", b, caisse("claps")), m.joue("s", b, caisse("nette"), 0.6)
    for k in range(16): m.joue("h", k / 2, charley(k % 8 == 5, k % 3), 0.9 if k % 2 == 0 else 0.6, 0.3)
    for k, s in zip((0, 1, 3, 4, 6, 7, 8, 9, 11, 12, 13, 14, 15), (0, 0, 7, 4, 1, 0, 0, 0, 8, 7, 4, 1, -2)): m.joue("c", k / 2, cloche(s, 0.35), 1, 0.15 - 0.3 * (k % 2))
    for b, s in ((0, -12), (1.5, -12), (2.5, -12), (4, -11), (5.5, -11), (6.5, -14)): m.joue("b", b, basse(s, 0.42, "sale"))
    return m.mixe({"k": (-2, {}), "s": (-8, dict(part=0.15, salle=0.8)), "h": (-17, {}), "c": (-7, dict(part=0.18, salle=1.2)), "b": (-4, dict(creux=0.3))})


@son("Emotes", "PowerUp", "Power Up : la charge monte par paliers, puis explosion d'aura", -15, pic=None, avant="emotes/PowerUp.ogg")
def _():
    t = time(3.1)
    grave = np.tanh(3 * np.sin(TAU * np.cumsum(np.interp(t, (0, 3.1), (45, 147))) / SR)) * (0.75 + 0.25 * np.sin(TAU * 11 * t))
    return reverb(mix(6.4, c(0.46, tambour(55), 0.5), c(0.5, forme(filtre(grave, lambda u: 300 + 700 * u), (0, 0), (0.5, 0.3), (2.9, 1), (3.05, 0)), 0.5), c(0.6, forme(crepite(2.95, 90), (0, 0.1), (2.9, 1), (2.95, 0)), 0.3), *[x for i, (u, s) in enumerate(((1.42, 0), (2.25, 4), (2.95, 7))) for x in [c(u, tambour(60, 0.9), 0.5 + 0.12 * i), c(u, toum(0.35, 1.4), 0.5)] + accord(u, (s - 12, s), lambda k: cuivre(k, 0.35, 1.1), 0.35 + 0.06 * i)], c(3.22, forme(vent(0.36, lambda u: 400 * 2 ** (10 * u)), (0, 0), (0.34, 1), (0.36, 0)), 0.5), c(3.6, boum(2.6, 1.3), 1), *accord(3.6, (-24, -12, 0, 7, 12), lambda s: cuivre(s, 1.5, 1.4), 0.75), *accord(3.6, (0, 7, 12, 16), lambda s: voix(s, 2.1, 0.05), 0.5), c(3.62, forme(crepite(2.4, 90), (0, 1), (2.4, 0)), 0.3)), 2.0, 0.24)


@son("Emotes", "PowerUpLoop", "Power Up, ensuite : l'aura ronronne, en boucle", -30, avant="emotes/PowerUpBoucle.ogg", boucle=True)
def _():
    d = 4.0
    t = time(d)
    y = np.tanh(2 * (np.sin(TAU * 73.5 * t) + 0.6 * np.sin(TAU * 147 * t) + 0.4 * np.sin(TAU * 220.5 * t))) * (0.75 + 0.25 * np.sin(TAU * 1.0 * t))
    e = crepite(d, 26)
    return np.stack([y, y]) * 0.25 + bruit_rond(d, 250, 1800) * houle(d, (4, 7, 9), 0.5) * 0.7 + forme(e, (0, 0), (0.05, 1), (d - 0.05, 1), (d, 0)) * 0.35


@son("Emotes", "DontLookBack", "Don't Look Back : le briquet, il marche, tout explose derrière", -16, pic=None, avant="emotes/DontLookBack.ogg")
def _(): return reverb(mix(6.1, c(0.6, latch(1.3, 0.2), 0.4), c(0.63, forme(noise(1.4, 3000, 9000), (0, 1), (0.1, 0.4), (1.38, 1), (1.4, 0)), 0.1), c(0.62, crepite(1.4, 40, 3000), 0.15), *[c(t, choc(0.18, 1.2), 0.3) for t in (1.62, 2.05, 2.62, 3.4)], *accord(0.0, (-12, -5), lambda s: cordes(s, 1.7, 1.3, 1200), 0.25), c(1.9, forme(vent(0.15, lambda t: 300 * 2 ** (20 * t)), (0, 0), (0.14, 1), (0.15, 0)), 0.35), c(2.05, boum(3.2, 1.4), 1), *accord(2.05, (-24, -12, -5, 0), lambda s: cuivre(s, 1.6, 1.1), 0.55), c(2.22, boum(1.6, 1), 0.45, -0.5), c(2.4, boum(1.5, 0.9), 0.4, 0.5), c(2.1, crepite(3.4, 70, 800, 5000), 0.25), c(4.3, boum(1.7, 1.1), 0.6), *accord(4.3, (-12, 0, 4, 7), lambda s: cuivre(s, 0.9, 1.1), 0.4)), 2.0, 0.22)


@son("Emotes", "DontLookBackLoop", "Don't Look Back, ensuite : le feu derrière lui, en boucle", -30, avant="emotes/DontLookBackBoucle.ogg", boucle=True)
def _(): return feu_rond(4.0, 70)


@son("Emotes", "Untouchable", "Untouchable : les balles se figent une à une, puis repartent", -17, pic=None, avant="emotes/Untouchable.ogg")
def _():
    T = (0.95, 1.13, 1.28, 1.4, 1.5, 1.58)
    o = lambda t: t - 0.65
    return reverb(mix(5.1, *[x for t, s, k in zip(T, (12, 14, 16, 19, 21, 24), (0.2, -0.7, 0.7, -0.4, 0.5, 0)) for x in (c(max(0, o(t) - 0.2), swish(0.2, 700, 5000, 0.93), 0.4, k), c(o(t), verre(s), 0.45, k), c(o(t), toum(0.2), 0.3, k))], *accord(o(1.6), (-12, -11, 0), lambda s: cordes(s, 2.2, 0.9, 1500), 0.4), *[c(o(1.8) + 0.45 * i, tambour(50, 0.6), 0.25 + 0.05 * i) for i in range(5)], c(o(4.18), glide(0.16, 700, 1900, 0.05, 0.05), 0.25), c(o(4.22), boum(1.3, 1.1), 1), c(o(4.22), toum(0.4, 1.6), 0.7), *accord(o(4.22), (0, 7, 12, 16), lambda s: cuivre(s, 0.7, 1.2), 0.6), *accord(o(4.24), (12, 19, 24), verre, 0.35)), 1.6, 0.24)


@son("Emotes", "CleanCut", "Clean Cut : koto, la lame sort, silence, elle rentre et tout tombe", -18, pic=None, avant="emotes/CleanCut.ogg")
def _():
    lame = ring(2.4, [3120, 4470, 6230, 8050], [0.7, 0.5, 0.3, 0.2], [0.4, 0.32, 0.22, 0.12])
    glisse = forme(noise(1.5, 2600, 9000) * (0.6 + 0.4 * np.sin(TAU * 23 * time(1.5))), (0, 0), (0.15, 1), (1.2, 0.8), (1.5, 0))
    return reverb(mix(11.8, c(0.34, harpe(-12), 0.6), c(0.62, harpe(-11), 0.5), c(0.9, forme(noise(1.45, 60, 500), (0, 0), (1.3, 1), (1.45, 0)), 0.3), *accord(0.9, (-12, -11), lambda s: cordes(s, 1.2, 1.1, 1300), 0.3), c(2.24, swish(0.26, 900, 11000, 0.25), 0.6), c(2.3, lame, 0.4), c(2.3, tambour(55), 0.7), c(2.6, forme(noise(2.6, 150, 700), (0, 0), (1.2, 1), (2.6, 0)), 0.08), c(3.2, flute(12, 0.5), 0.22), c(3.8, flute(13, 0.25), 0.2), c(4.1, flute(7, 0.7), 0.22), c(4.4, harpe(0), 0.35), c(4.95, glisse, 0.12), c(6.42, latch(1), 0.7), c(6.42, wood(1.4, 0.2), 0.5), c(6.76, boum(1.2, 0.9), 0.8), c(6.74, swish(0.5, 300, 4000, 0.15), 0.4), c(7.4, boum(1.1, 1), 0.7, -0.5), c(7.46, tambour(50, 1), 0.7, 0.5), c(8.29, swish(1.4, 1500, 7000, 0.12), 0.2), *suite((-12, -5, 0, 1, 4, 7, 12, 13, 16, 19, 24), harpe, 8.3, 0.05, 0.4, 0.8), c(9.1, flute(16, 0.4), 0.25), c(9.6, flute(13, 0.4), 0.25), c(10.1, flute(12, 1.1), 0.28), c(10.1, harpe(-12), 0.4)), 2.2, 0.26)


# === Figures de style (à chaque esquive en figure : moins de 0,5 s) ==========================================================
def fig(*couches, d=0.48): return mix(d, c(0, toum(0.28), 0.65), *couches)


@son("Figures", "MartialSpirit", "Martial Spirit : paume, peau de tambour, gong clair", -23, avant="figures/MartialSpirit.ogg")
def _(): return fig(c(0, main_(170), 0.9), c(0, tape(0.05, 900, 5000, 0.008), 0.5), c(0, swish(0.14, 700, 3000), 0.35), c(0.03, ring(0.4, [note(7), note(7) * 1.52, note(7) * 2.4], [0.13, 0.09, 0.05], [1, 0.5, 0.3]), 0.35))


@son("Figures", "PrimaDonna", "Prima Donna : trois notes de harpe, un frisson", -24, avant="figures/PrimaDonna.ogg")
def _(): return fig(*suite((12, 19, 28), lambda s: harpe(s, 0.42), 0.01, 0.045, 0.7), c(0.09, voix(19, 0.1, 0.04)[:, : int(SR * 0.35)], 0.22))


@son("Figures", "ZeroGravity", "Zero Gravity : l'espace se plie", -24, avant="figures/ZeroGravity.ogg")
def _(): return fig(c(0, glide(0.44, 880, 147, 0.14, 0.1) + glide(0.44, 893, 149, 0.14, 0.1), 0.7, -0.3), c(0, glide(0.3, 200, 1175, 0.08, 0.12), 0.3, 0.4), c(0.07, verre(24, 0.4, 0.12), 0.3))


@son("Figures", "Showstopper", "Showstopper : « ta-daa » de cuivres", -23, avant="figures/Showstopper.ogg")
def _(): return fig(*accord(0, (-5, 2, 7), lambda s: cuivre(s, 0.04, 1.2), 0.5), *accord(0.09, (0, 4, 7, 12), lambda s: cuivre(s, 0.16, 1.3), 0.85), c(0.09, charley(True), 0.25))


@son("Figures", "SkySurfer", "Sky Surfer : gerbe d'eau et glissade", -24, avant="figures/SkySurfer.ogg")
def _(): return fig(c(0, swish(0.4, 600, 5500, 0.12), 0.6), c(0, glide(0.3, 392, 1175, 0.1, 0.09), 0.45), *[c(0.05 + 0.34 * rng.random() ** 1.5, glide(0.05, 1200 + 900 * rng.random(), 2300 + 900 * rng.random(), 0.012, 0.02), 0.2, rng.uniform(-0.8, 0.8)) for _ in range(9)])


@son("Figures", "TigerInstinct", "Tiger Instinct : trois griffes, un grondement bref", -23, avant="figures/TigerInstinct.ogg")
def _(): return fig(*[c(0.045 * i, swish(0.12, 1500 - 200 * i, 6500 - 800 * i, 0.25), 0.6, -0.5 + 0.5 * i) for i in range(3)], c(0.07, filtre(np.tanh(4 * scie(73, 0.38)) * (0.6 + 0.4 * np.sin(TAU * 27 * time(0.38))), lambda u: 500 + 900 * np.exp(-u / 0.1), 0.8) * np.exp(-time(0.38) / 0.16), 0.75))


@son("Figures", "TotalEclipse", "Total Eclipse : cloche noire, souffle grave", -23, avant="figures/TotalEclipse.ogg")
def _(): return fig(c(0, glide(0.45, 150, 40, 0.16), 0.8), c(0, cloche_d_airain(-12, 0.46), 0.6), c(0, bell(note(-11), 0.45, 0.17), 0.3), c(0, swish(0.2, 700, 4000, 0.15), 0.35))


# === Arène libre (accordée à sa musique : cent battements à la minute, en ré) ================================================
for n in (1, 2, 3):
    def orbe(n=n): return mix(0.4, c(0, toum(0.25, 0.9 + 0.2 * n), 0.9), c(0, marimba(0, 0.35), 0.5), *([c(0.03, verre(12, 0.35, 0.1), 0.35)] if n > 1 else []), *([c(0, basse(-12, 0.12, "sale"), 0.45)] if n > 2 else []))
    def parfait(n=n): return reverb(mix(0.8, c(0, toum(0.3, 0.9 + 0.2 * n), 0.9), *suite((0, 7, 12), lambda s: kalimba(s, 0.6), 0, 0.03, 0.55), *(suite((19, 24), lambda s: verre(s, 0.6, 0.18), 0.07, 0.04, 0.4) if n > 1 else []), *(accord(0, (-12, 0, 7), lambda s: cuivre(s, 0.18, 1.2), 0.5) if n > 2 else [])), 0.8, 0.16)
    def furie(n=n): return reverb(mix(1.7, c(0, toum(0.2), 0.45), c(0, forme(vent(0.14, lambda t: 400 * 2 ** (22 * t)), (0, 0.2), (0.13, 1), (0.14, 0)), 0.4), c(0.14, toum(0.4, 1.3 + 0.15 * n), 1), c(0.14, tambour(55), 0.3 + 0.2 * n), *accord(0.14, (0, 7, 12, 16)[: n + 1], lambda s: cuivre(s, 0.7, 1.2), 0.5 + 0.1 * n), *suite((12, 16, 19, 24, 28, 31)[: 2 * n], verre, 0.16, 0.06, 0.3), *([c(0.14, boum(1.3, 1.1), 0.7)] if n > 2 else [])), 1.2, 0.2)
    f_ = ("fonte", "cristal en plus", "synthé et basse en plus")[n - 1]
    son("Arène libre", f"Orb{n}", f"Clic « Bien », force {n} : {f_}", -25 + n, avant=f"arene-libre/Bien{n}.wav")(orbe)
    son("Arène libre", f"Perfect{n}", f"Clic « Parfait », force {n}", -23 + n, avant=f"arene-libre/Parfait{n}.wav")(parfait)
    son("Arène libre", f"Fury{n}", f"Mode furie, force {n}", -20 + n, avant=f"arene-libre/Furie{n}.wav")(furie)


@son("Arène libre", "Lift", "Chaque squat : la barre monte", -28, avant="../haltere/Levee.wav")
def _(): return mix(0.3, c(0, glide(0.28, 150, 330, 0.09, 0.09), 0.9), c(0, marimba(0, 0.25), 0.45), c(0.02, latch(0.6, 0.15), 0.12))


@son("Arène libre", "Pop", "Le bouton surgit", -25, avant="../haltere/Bouton.wav")
def _(): return mix(0.24, c(0, glide(0.12, 420, 880, 0.04, 0.03), 0.9), c(0.06, glide(0.14, 620, 1320, 0.04, 0.03), 0.7), c(0, bloc(900), 0.3))


@son("Arène libre", "Blast", "Bouton touché : bonus !", -18, avant="../haltere/Bonus.wav")
def _(): return reverb(mix(1.2, c(0, toum(0.4, 1.6), 1), c(0, boum(0.8, 0.9), 0.5), *accord(0, (0, 7, 12), lambda s: cuivre(s, 0.35, 1.2), 0.5), *suite((12, 16, 19, 24), verre, 0.03, 0.045, 0.4)), 0.9, 0.2)


@son("Arène libre", "Level", "Nouvel haltère débloqué", -17, avant="../haltere/Niveau.wav")
def _(): return reverb(mix(2.6, *suite((0, 4, 7, 12, 16, 19), lambda s: marimba(s, 0.4), 0, 0.08, 0.6), c(0.5, toum(0.4, 1.7), 1), c(0.5, tambour(52, 1.1), 0.8), *accord(0.5, (-12, 0, 4, 7, 12), lambda s: cuivre(s, 0.9, 1.2), 0.75), *accord(0.52, (7, 12, 16), lambda s: voix(s, 1.2, 0.05), 0.4), *suite((24, 28, 31, 36), verre, 0.54, 0.07, 0.25)), 1.6, 0.26)


# === Ambiances : très bas, en boucle, sous la musique ========================================================================
def feu_rond(d, n, lo=900, hi=6000):
    return bruit_rond(d, 60, 700) * houle(d, (3, 7, 11), 0.6) + forme(crepite(d, n, lo, hi), (0, 0), (0.04, 1), (d - 0.04, 1), (d, 0)) * 0.55


def seme(d, *sons_):  # petits événements posés dans une boucle ; ce qui dépasse revient au début
    y = np.zeros((2, int(SR * d)))
    for at, x, v, k in sons_:
        x = pan(niveau(x, v), k) if x.ndim == 1 else niveau(x, v)
        ix = (int(at * SR) + np.arange(x.shape[1])) % y.shape[1]
        y[:, ix] += x
    return reverb(y, 2.0, 0.5, rond=True) * 4  # au-dessus du souffle, sinon on n'entend que lui


L = 20.0


@son("Ambiances", "AmbianceHub", "Hub : air calme en hauteur, carillons lointains", -38, boucle=True)
def _(): return bruit_rond(L, 180, 900, -0.3) * houle(L, (2, 3, 7)) + bruit_rond(L, 1500, 6000) * houle(L, (3, 5), 0.2) * 0.12 + seme(L, *[(rng.uniform(0, L), verre(rng.choice((12, 16, 19, 24, 26, 28))), rng.uniform(0.03, 0.09), rng.uniform(-0.9, 0.9)) for _ in range(14)])


@son("Ambiances", "AmbianceStade", "Stade : public vivant, tambour au loin", -36, boucle=True)
def _(): return foule(L, True) + seme(L, *[(5 * k + t, filtre(tambour(70, 0.6), 900), 0.16, 0.6) for k in range(4) for t in (0, 0.45, 0.9, 1.12, 1.35)], *[(t, filtre(caisse("claps", int(t)), 2500), 0.07, -0.5) for t in (2.9, 3.35, 3.8, 12.9, 13.35, 13.8)])


@son("Ambiances", "AmbianceForet", "Forêt : feuilles, oiseaux, gouttes", -38, boucle=True)
def _(): return bruit_rond(L, 350, 3500, -0.2) * houle(L, (2, 3, 5, 9), 0.25) * 0.8 + seme(L, *[(rng.uniform(0, L), oiseau(rng.uniform(2300, 4200)), rng.uniform(0.04, 0.16), rng.uniform(-0.9, 0.9)) for _ in range(16)], *[(rng.uniform(0, L), glide(0.12, 700, 1300, 0.03, 0.03), 0.07, rng.uniform(-0.7, 0.7)) for _ in range(12)])


@son("Ambiances", "AmbianceNeon", "Ville néon : pluie fine, tubes qui bourdonnent, engins qui passent", -37, boucle=True)
def _():
    t = time(L)
    tubes = np.stack([sum(np.sin(TAU * f * t + i) / (i + 1) for i, f in enumerate((100, 200.05, 300, 500.1))) * 0.05] * 2)
    passe = lambda: vole(np.stack([forme(filtre(scie(np.interp(time(4), (0, 4), (118, 88)), 4), 700), (0, 0), (2, 1), (4, 0))] * 2), -0.9, 0.9)
    return tubes + bruit_rond(L, 2500, 9000) * houle(L, (3, 5, 8), 0.6) * 0.28 + bruit_rond(L, 80, 400) * 0.4 + seme(L, (2, passe(), 0.2, 0), (12.5, passe()[::-1], 0.16, 0))


@son("Ambiances", "AmbianceColisee", "Colisée : vent sur la pierre, torches, foule lointaine", -37, boucle=True)
def _(): return bruit_rond(L, 150, 900, -0.4) * houle(L, (2, 3, 7), 0.25) + feu_rond(L, 120) * 0.35 + filtre(foule(L, True), 900) * 0.5


@son("Ambiances", "AmbianceInferno", "Inferno : la lave bouillonne, braises, grondement", -35, boucle=True)
def _(): return bruit_rond(L, 40, 220) * houle(L, (3, 5, 11), 0.5) * 1.3 + feu_rond(L, 200, 700, 5000) * 0.7 + seme(L, *[(rng.uniform(0, L), glide(0.3, rng.uniform(70, 110), rng.uniform(170, 300), 0.08, 0.09), rng.uniform(0.1, 0.35), rng.uniform(-0.8, 0.8)) for _ in range(40)])


# === Finir et contrôler ======================================================================================================
REFERENCE = 5  # dB : les combos validés sortent à -13 (esquive) et -9 (palier) ; les cibles sont remontées pour s'y accorder


def fabrique(nom, vers):
    s = SONS[nom]
    cible = s["cible"] + (0 if s["cat"] == "Ambiances" else REFERENCE)
    rng.bit_generator.state = np.random.default_rng(sum(ord(c) * (i + 1) for i, c in enumerate(nom))).bit_generator.state
    y = finir(s["f"](), s["boucle"]) if not s["boucle"] else niveau(np.tanh(niveau(s["f"](), 1.1)), 0.8)
    if not s["boucle"]:  # rien ne sert de publier du silence
        fort = np.flatnonzero(np.abs(y).max(0) > 0.002)
        y = y[:, : min(y.shape[1], fort[-1] + 1)]
        k = min(int(SR * 0.03), y.shape[1] // 4)
        y[:, -k:] *= np.linspace(1, 0, k)
    m = mesure(y)
    f = lufs(np.pad(y, ((0, 0), (0, max(0, int(SR * 0.12) - y.shape[1])))), 0.1)[1]
    volume = round(min(1.0, 10 ** ((cible - f) / 20)), 3)
    ecrit(y, os.path.join(vers, nom + ".wav"))
    image(y, os.path.join(vers, nom + ".png"))
    return dict(nom=nom, cat=s["cat"], dit=s["dit"], volume=volume, manque=round(cible - f - 20 * np.log10(volume), 1), duree=round(m["duree"], 2), telephone=round(m["telephone"], 1), centre=round(m["centre"]), avant=s["avant"], boucle=s["boucle"], alertes=alertes(y, m, s["pic"], s["boucle"]))


def lance():
    args = sys.argv[1:]
    vers = args.pop(args.index("--vers") + 1)
    noms = [a for a in args if a != "--vers"] or list(SONS)
    os.makedirs(vers, exist_ok=True)
    liste = os.path.join(vers, "liste.json")
    vieux = {r["nom"]: r for r in json.load(open(liste, encoding="utf-8"))} if os.path.exists(liste) else {}
    with ProcessPoolExecutor(min(12, len(noms))) as ex:
        for r in ex.map(fabrique, noms, [vers] * len(noms)):
            vieux[r["nom"]] = r
            for a in r["alertes"] + ([f"trop faible de {r['manque']} dB"] if r["manque"] > 1 else []):
                print(r["nom"], ":", a)
    json.dump([vieux[n] for n in SONS if n in vieux], open(liste, "w", encoding="utf-8"), ensure_ascii=False, indent=0)
    print(len(noms), "sons")


if __name__ == "__main__":
    lance()
