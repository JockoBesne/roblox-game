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


def phenix():  # clair et doux : notes qui montent, cri chanté comme une flûte (choisi par Gweny le 28/12/2026 parmi trois)
    montee = [(0.08 + 0.075 * i, bell(note(s), 1.4, 0.5, 0.32), -0.6 + 0.2 * i) for i, s in enumerate((0, 4, 7, 12, 16, 19, 24))]
    return salle(mix(2.9,
        (0, forme(embrase(0.6), (0, 0.5), (0.5, 1), (0.6, 0)) * 0.4), (0, glide(0.4, 150, 60, 0.1) * 0.7), *montee,
        (T_AILES + 0.05, cri(1.0, 880, 1175, 880, 0.0) * 0.28), (T_AILES, choir((0, 4, 7, 12), 1.9, 0.3, 1.0) * 0.6),
        (T_AILES - 0.1, aile() * 0.5), (0.1, forme(brasier(1.6), (0, 0), (0.2, 1), (1.6, 0)) * 0.25)), 1.4, 0.32)



T_FERME = 0.6  # la bulle se ferme : CLOSE dans EternalShieldFx ; les huit runes s'allument avant, toutes les 0,05 s


def verre(s, d=0.9, amp=0.3):  # note de cristal, un peu désaccordée : plus vraie
    return bell(note(s), d, 0.28, amp) + bell(note(s) * 1.004, d, 0.2, amp * 0.5)


def bouclier_cristal():  # huit notes de cristal, puis un accord clair qui se referme (choisi par Gweny le 28/12/2026 parmi trois)
    montee = [(0.05 + 0.055 * i, verre(s, 0.7, 0.2 + 0.015 * i), -0.7 + 0.2 * i) for i, s in enumerate((0, 2, 4, 7, 9, 12, 14, 16))]
    accord = [(T_FERME, verre(s, 1.1, 0.34), c) for s, c in ((7, -0.3), (12, 0), (19, 0.3), (24, 0.1))]
    return salle(mix(1.8, *montee, *accord, (T_FERME, latch(1.2) * 0.35), (T_FERME, glide(0.3, 240, 120, 0.09) * 0.7),
        (T_FERME - 0.22, forme(vent(0.24, lambda t: 500 * 2 ** (9 * t), 0.8), (0, 0), (0.22, 1), (0.24, 0)) * 0.25)), 0.9, 0.25)


def bouclier_brise():  # la bulle bloque une balle : un choc rond, du verre fin qui s'éparpille
    morceaux = []
    for i in range(16):
        t = 0.02 + 0.42 * (i / 15) ** 1.5
        morceaux.append((t, bell(rng.uniform(1500, 4300), 0.22, 0.05, 0.24 * (1 - 0.6 * i / 15)), rng.uniform(-0.8, 0.8)))
    return salle(mix(0.85, (0, glide(0.25, 330, 130, 0.07) * 0.8), (0, noise(0.1, 900, 7000) * np.exp(-time(0.1) / 0.02) * 0.5),
        (0, ring(0.4, [note(12) * k for k in (1, 1.47, 2.09, 2.9)], [0.09, 0.07, 0.05, 0.04], [0.7, 0.5, 0.4, 0.3]) * 0.6), *morceaux), 0.4, 0.15)


T_COURONNE = 0.8  # la couronne s'arrête au-dessus de la tête : LAND dans ArenaKingFx


def pieces(d, n, debut=0.0):  # n pièces d'or qui tombent et tintent, de moins en moins serrées
    y = []
    for i in range(n):
        f = rng.uniform(2300, 3600)
        tinte = ring(0.4, [f, f * 1.51, f * 2.07], [0.14, 0.09, 0.05], [0.3, 0.19, 0.11])
        y.append((debut + (d - 0.45) * (i / n) ** 1.4 + rng.uniform(0, 0.03), tinte * (1 - 0.55 * i / n), rng.uniform(-0.8, 0.8)))
    return y


def souffle_descend(d=0.62):  # quelque chose de grand descend du ciel
    return forme(vent(d, lambda t: 2400 * 2 ** (-2.4 * t / d), 0.9), (0, 0), (d * 0.7, 1), (d, 0))


def pose(force=1.0):  # la couronne s'arrête net : coup rond et métal précieux
    return mix(0.9, (0, glide(0.4, 190, 75, 0.12) * 0.9 * force), (0, noise(0.06, 1200, 6000) * np.exp(-time(0.06) / 0.012) * 0.3 * force),
        (0, ring(0.9, [note(12), note(12) * 2.76, note(12) * 4.1], [0.35, 0.18, 0.1], [0.25, 0.14, 0.08]) * force))


def roi_cloches():  # cloches claires qui montent, accord de cristal et de voix, pièces (choisi par Gweny le 28/12/2026 parmi trois)
    montee = [(0.06 + 0.09 * i, bell(note(s), 1.3, 0.45, 0.2 + 0.02 * i), -0.6 + 0.17 * i) for i, s in enumerate((0, 4, 7, 12, 16, 19, 24))]
    accord = [(T_COURONNE, bell(note(s), 1.7, 0.6, 0.3), c) for s, c in ((12, -0.3), (16, 0.2), (19, -0.1), (24, 0.3))]
    return salle(mix(2.8, (0.15, souffle_descend() * 0.15), *montee, *accord, (T_COURONNE, pose(0.8)),
        (T_COURONNE, choir((0, 7, 12, 16), 1.5, 0.06, 0.9) * 0.4), *pieces(1.6, 13, T_COURONNE + 0.12)), 1.2, 0.28)


T_LACHE = 1.15  # le cyclone lâche tout : LET_GO dans AuraStormFx ; l'aura s'enflamme à 0, les balles montent entre les deux


def enflamme(force=1.0):  # l'aura prend d'un coup : « fwoum »
    souffle = forme(vent(0.55, lambda t: 260 * 2 ** (2.6 * np.minimum(t / 0.16, 1) - 1.6 * t), 1.1), (0, 0), (0.05, 1), (0.16, 0.7), (0.55, 0))
    return mix(0.6, (0, souffle * 0.9 * force), (0, glide(0.4, 95, 190, 0.16, 0.1) * 0.7 * force))


def cyclone(d, tours, bas=280, octaves=2.0):  # le vent tourne autour de la tête, de plus en plus vite et de plus en plus haut
    t = time(d)
    angle = 2 * np.pi * tours * (t / d) ** 1.6
    y = vent(d, lambda t: bas * 2 ** (octaves * (t / d) ** 1.3 + 0.35 * np.sin(2 * np.pi * tours * (t / d) ** 1.6)), 0.8)
    y = forme(y, (0, 0), (0.15, 0.45), (d * 0.92, 1), (d, 0))
    cote = 0.45 * np.sin(angle)
    return y * np.stack([1 - cote, 1 + cote])


def lache(force=1.0, long=0.9):  # tout part : choc sourd et grand souffle qui s'éloigne
    souffle = forme(vent(long, lambda t: 1500 * 2 ** (-2.2 * t / long), 1.3), (0, 0.9), (0.04, 1), (long, 0))
    return mix(long, (0, glide(0.55, 170, 52, 0.17) * 1.2 * force), (0, noise(0.12, 300, 4200) * np.exp(-time(0.12) / 0.03) * 0.8 * force), (0.01, souffle * 0.8 * force))


def tempete_orage():  # ça gronde, les balles s'entrechoquent de plus en plus vite, et ça explose
    t = time(1.15)
    gronde = forme(noise(1.15, 70, 420) * (0.7 + 0.3 * np.sin(2 * np.pi * 7 * t + 2 * np.sin(2 * np.pi * 2.3 * t))), (0, 0.2), (1.05, 1), (1.15, 0))
    chocs = [(0.16 + 0.95 * (1 - (1 - i / 13) ** 1.7), wood(rng.uniform(0.75, 1.3), 0.2) * (0.3 + 0.3 * i / 13), rng.uniform(-0.7, 0.7)) for i in range(13)]
    return salle(mix(2.7, (0, enflamme(0.7)), (0, gronde * 0.8), (0.1, cyclone(1.05, 4) * 0.35), *chocs, (T_LACHE, boum(1.5, 1.2) * 1.3), (T_LACHE, lache(1.0, 1.0))), 1.2, 0.22)


T_BORD = 0.85  # l'anneau atteint le bord de l'arène : GROWN dans AuraStormFx ; les arcs partent entre 0,2 et 0,85


def decharge(haut=1.0, d=0.2, force=1.0):  # un arc : claquement sec, grésillement rugueux qui tombe, sans note chantante
    t = time(d)
    f = (240 + 1500 * np.exp(-t / 0.022)) * haut
    phase = 2 * np.pi * np.cumsum(f) / SR
    rape = np.tanh(3 * np.sin(phase + 2.5 * np.sin(0.51 * phase))) * (0.55 + 0.45 * np.sign(np.sin(2 * np.pi * 118 * haut * t)))
    corps = noise(d, 500, 5200) * (0.35 + 0.65 * np.abs(rape))
    return mix(d + 0.02, (0, corps * np.exp(-t / (0.3 * d)) * 0.9 * force), (0, rape * np.exp(-t / (0.24 * d)) * 0.35 * force), (0, noise(0.018, 900, 7000) * np.exp(-time(0.018) / 0.004) * 1.3 * force))


def bourdon(d, f0, f1, force=0.3):  # le courant qui monte : bourdonnement de transformateur
    t = time(d)
    phase = 2 * np.pi * np.cumsum(f0 * (f1 / f0) ** (t / d)) / SR
    y = np.tanh(2.6 * (np.sin(phase) + 0.6 * np.sin(2 * phase) + 0.5 * np.sin(3 * phase + 0.4) + 0.3 * np.sin(5 * phase)))
    return forme(y * (0.75 + 0.25 * np.sign(np.sin(2 * np.pi * 27 * t))) * force, (0, 0), (0.06, 0.7), (d * 0.93, 1), (d, 0))


def cascade(n, force, d=0.2, bas=0.7, haut=1.3):  # les arcs touchent les balles l'une après l'autre, d'une oreille à l'autre
    return [(0.2 + 0.6 * ((k + rng.uniform(-0.3, 0.3)) / n if k else 0), decharge(rng.uniform(bas, haut), d, force * rng.uniform(0.75, 1.1)), rng.uniform(-0.8, 0.8)) for k in range(n)]


def tempete_courant():  # la bobine monte en tension, les arcs claquent, disjonction
    return salle(mix(1.9, (0, decharge(0.7, 0.3, 0.8)), (0, bourdon(0.86, 58, 176, 0.3)), *cascade(11, 0.75),
        (T_BORD, decharge(0.5, 0.5, 1.7)), (T_BORD, glide(0.5, 190, 46, 0.16) * 1.6), (T_BORD + 0.06, crepite(0.7, 34) * 0.4)), 0.7, 0.16)


def tempete_foudre():  # la foudre au ras du sol : lourd, chaque arc a un impact, le tonnerre roule à la fin
    coups = cascade(8, 0.8, 0.26, 0.45, 0.85)
    sourds = [(t, glide(0.18, 210 * rng.uniform(0.8, 1.2), 80, 0.05) * 0.6, c) for t, _, c in coups]
    roule = forme(noise(1.7, 60, 520) * (0.65 + 0.35 * np.sin(2 * np.pi * 5 * time(1.7) + 2 * np.sin(2 * np.pi * 1.7 * time(1.7)))), (0, 1), (0.3, 0.7), (1.7, 0))
    return salle(mix(2.7, (0, enflamme(0.7)), *coups, *sourds, (T_BORD, decharge(0.35, 0.6, 1.6)), (T_BORD, boum(1.6, 1.3) * 1.3), (T_BORD + 0.05, roule * 0.6)), 1.2, 0.2)


def tempete_deploiement():  # l'aura d'un héros se déploie : souffle qui s'ouvre, arcs nerveux, choc grave et net
    ouvre = forme(vent(0.86, lambda t: 220 * 2 ** (3.0 * (t / 0.86) ** 1.4), 0.9), (0, 0.2), (0.78, 1), (0.86, 0.1))
    return salle(mix(1.8, (0, enflamme(1.2)), (0.02, ouvre * 0.7), (0, bourdon(0.84, 80, 240, 0.16)), *cascade(9, 0.5, 0.13, 1.0, 1.7),
        (T_BORD, lache(2.3, 0.6)), (T_BORD, decharge(0.6, 0.35, 1.0))), 0.6, 0.15)


SONS = {
    "PhenixC": dict(f=phenix, dit="Clochettes qui montent, cri chanté comme une flûte"),  # garder ces noms : ils fixent le hasard, donc le son exact
    "BouclierA": dict(f=bouclier_cristal, dit="Huit notes de cristal qui montent, puis la bulle se referme : clair et précieux", pic=T_FERME),
    "RoiA": dict(f=roi_cloches, dit="Cloches claires qui montent, accord chanté quand la couronne s'arrête, pièces qui tintent", pic=T_COURONNE),
    "TempeteF": dict(f=tempete_orage, dit="Ça gronde, les balles s'entrechoquent, puis ça explose", pic=T_LACHE),
    "TempeteG": dict(f=tempete_courant, dit="Le courant monte, les arcs claquent en rafale, grosse décharge", pic=T_BORD),
    "TempeteH": dict(f=tempete_foudre, dit="Foudre lourde au ras du sol, un impact par arc, le tonnerre roule", pic=T_BORD),
    "TempeteI": dict(f=tempete_deploiement, dit="L'aura se déploie dans un souffle, arcs nerveux, choc grave et net", pic=T_BORD),
    "BouclierBrise": dict(f=bouclier_brise, dit="La bulle bloque une balle : du verre fin qui éclate"),
}

if __name__ == "__main__":
    main(SONS, __file__)
