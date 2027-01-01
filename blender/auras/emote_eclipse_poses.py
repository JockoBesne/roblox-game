"""Emote de l'aura mythique « Éclipse » : les poses du personnage et la fiche des effets, sur les mêmes temps.
Il fait lever un soleil rouge, y pousse la lune du bout du bras, ferme le poing : noir complet, une case de manga ; il s'abat, le sol
se fend et douze lames géantes en sortent. Il flotte ensuite devant l'éclipse, puis l'écrase dans sa main.
Écrit fiches/emote_eclipse_leve.json (0 à BOUCLE), _flotte.json (boucle de 5 s), _ecrase.json (après DEPART) et fiches/M1_emote.json.
Usage : python emote_eclipse_poses.py   Mêmes temps que anim_emote_eclipse.luau (vérifiés ici)."""
import json
import math
import os
import re

ICI = os.path.dirname(os.path.abspath(__file__))
T = dict(LEVER=.15, PASSE=1.35, TOTALITE=3.35, CHUTE=3.72, COUP=4.02, RELEVE=4.85, BOUCLE=6.05, DEPART=11.05, ECRASE=11.95, RETOUR=12.45, DUREE=14.2)
lua = open(f"{ICI}/anim_emote_eclipse.luau", encoding="utf-8").read()
for nom, v in T.items():
    assert float(re.search(rf"local {nom} = ([\d.]+)", lua)[1]) == v, f"{nom} : pas le même temps que dans anim_emote_eclipse.luau"
globals().update(T)
FLOTTE = 1.6  # hauteur de vol
doux = lambda x: (lambda t: t * t * (3 - 2 * t))(max(0, min(1, x)))

# ---------------------------------------------------------------- poses
R = lambda *q: {"rotation": list(q)}
CHEVILLE = -2.93
def debout(plie=0):
    return {"Root": {"position": [0, -plie, 0], "rotation": [0, 0, 0]}, "LeftHip": {"aimAt": [-.52, CHEVILLE, -.10]}, "RightHip": {"aimAt": [.52, CHEVILLE, .14]}}
def vol(y, gauche=(.0, 8), droite=(.32, 58), pointe=-34, tour=0):
    """En l'air : chaque jambe (avancée de la cuisse, pli du genou), pieds en pointe."""
    return {"Root": {"position": [0, round(y, 3), 0], "rotation": [tour, 0, 0]}, "LeftHip": {"aim": [-.12, -1, gauche[0]]}, "LeftKnee": {"bend": gauche[1]}, "LeftAnkle": R(pointe, 0, 0),
            "RightHip": {"aim": [.10, -1, droite[0]]}, "RightKnee": {"bend": droite[1]}, "RightAnkle": R(pointe, 0, 0)}
NEUTRE = {"Waist": R(0, 0, 0), "Neck": R(0, 0, 0), "LeftShoulder": {"aim": [-.1, -1, 0]}, "RightShoulder": {"aim": [.1, -1, 0]}, "LeftElbow": {"bend": 8}, "RightElbow": {"bend": 8}, "LeftWrist": R(0, 0, 0), "RightWrist": R(0, 0, 0)}
def souverain(k=0):
    """Il flotte, bras ouverts vers le bas, paumes en avant, et regarde de haut. k : souffle (-1 à 1)."""
    return {"Waist": R(6 + 1.5 * k, 0, 0), "Neck": R(-11 - 2 * k, 0, 0), "LeftShoulder": {"aim": [-.62 - .04 * k, -.80, .10], "bendToward": [-.2, .3, 1]}, "RightShoulder": {"aim": [.62 + .04 * k, -.80, .10], "bendToward": [.2, .3, 1]},
            "LeftElbow": {"bend": 24 + 3 * k}, "RightElbow": {"bend": 24 + 3 * k}, "LeftWrist": R(16, 0, 0), "RightWrist": R(16, 0, 0)}

def cle(t, *poses, style=None, **k):
    j = {a: dict(b) for p in poses for a, b in p.items()}
    if style:
        for b in j.values():
            b["easing"] = {"style": style[0], "direction": style[1]}
    return {"time": round(t, 3), **k, "joints": j}

def ecrire(nom, fichier, cles, boucle):
    temps = {}
    for c in cles:  # deux clés au même instant n'en font qu'une
        d = temps.setdefault(c["time"], {"time": c["time"], "joints": {}})
        d.update({k: v for k, v in c.items() if k != "joints"})
        d["joints"].update(c["joints"])
    lignes = ",\n ".join(json.dumps(temps[t], ensure_ascii=False) for t in sorted(temps))
    open(f"{ICI}/fiches/emote_eclipse_{fichier}.json", "w", encoding="utf-8", newline="\n").write(
        '{"name": "%s", "rig": "R15", "loop": %s, "priority": "Action", "easing": {"style": "CubicV2", "direction": "InOut"}, "keyframes": [\n %s\n]}\n' % (nom, str(boucle).lower(), lignes))

VITE, SEC = ("CubicV2", "In"), ("CubicV2", "Out")
GENOU = {"Root": {"position": [0, -1.22, 0], "rotation": [-14, 0, 0]}, "LeftHip": {"aimAt": [-.62, CHEVILLE, 1.05]}, "RightHip": {"aim": [.06, -1, -.05]}, "RightKnee": {"bend": 84}, "RightAnkle": R(38, 0, 0)}
FRAPPE = {"Waist": R(-34, 14, 0), "Neck": R(6, 0, 0), "RightShoulder": {"aimAt": [.42, -2.62, 1.42], "bendToward": [.4, 1, .2]}, "RightWrist": R(0, 0, 0),
          "LeftShoulder": {"aim": [-.75, .30, -.75], "bendToward": [-.3, 1, 0]}, "LeftElbow": {"bend": 22}, "LeftWrist": R(0, 0, 0)}
leve = [
    cle(0, NEUTRE, debout()),
    # il se ramasse, puis ses deux paumes font lever le soleil dans son dos
    cle(.35, debout(.20), {"Waist": R(-12, 0, 0), "Neck": R(-14, 0, 0), "LeftShoulder": {"aim": [-.35, -.95, .15]}, "RightShoulder": {"aim": [.35, -.95, .15]}, "LeftElbow": {"bend": 24}, "RightElbow": {"bend": 24}, "LeftWrist": R(30, 0, 0), "RightWrist": R(30, 0, 0)}, name="Appelle"),
    cle(1.25, debout(0), {"Waist": R(8, 0, 0), "Neck": R(12, 0, 0), "LeftShoulder": {"aim": [-1, .12, .25], "bendToward": [0, 1, .2]}, "RightShoulder": {"aim": [1, .12, .25], "bendToward": [0, 1, .2]}, "LeftElbow": {"bend": 34}, "RightElbow": {"bend": 34}, "LeftWrist": R(30, 0, 0), "RightWrist": R(30, 0, 0)}, name="Soleil"),
    # le bras droit pousse la lune, l'autre main se ferme contre la hanche ; il quitte le sol
    cle(1.62, vol(.04, (.02, 6), (.06, 10), -8), {"LeftShoulder": {"aim": [-.45, -.90, -.10], "bendToward": [-.6, .3, .6]}, "LeftElbow": {"bend": 62}, "RightShoulder": {"aim": [1, -.12, .35], "bendToward": [0, .4, 1]}, "RightElbow": {"bend": 14}, "Waist": R(4, -14, 0), "Neck": R(10, -22, 0), "RightWrist": R(-30, 0, 0)}, name="Pousse"),
    cle(2.55, vol(.80, (.02, 10), (.24, 42)), {"RightShoulder": {"aim": [.90, .62, .40], "bendToward": [0, .4, 1]}, "Waist": R(7, -6, 0), "Neck": R(20, -12, 0)}),
    cle(3.28, vol(1.62, (.0, 12), (.36, 66)), {"RightShoulder": {"aim": [.16, 1, .22], "bendToward": [0, .3, 1]}, "RightElbow": {"bend": 5}, "RightWrist": R(-20, 0, 0), "Waist": R(12, 0, 0), "Neck": R(30, 0, 0)}, name="Totalite", markers=[{"name": "Totalite"}]),
    # il referme le poing : tout s'arrête
    cle(3.40, vol(1.66, (.05, 16), (.42, 74)), {"RightShoulder": {"aim": [.55, .72, .42], "bendToward": [.1, 1, .2]}, "RightElbow": {"bend": 88}, "RightWrist": R(0, 0, 0), "Neck": R(8, 0, 0), "Waist": R(5, 6, 0)}, style=SEC, name="Poing"),
    cle(3.62, vol(1.72, (.06, 18), (.46, 78)), {"RightShoulder": {"aim": [.60, .75, .35], "bendToward": [.1, 1, .2]}, "RightElbow": {"bend": 92}, "Neck": R(6, 0, 0), "Waist": R(5, 6, 0)}),
    # il s'arme, puis s'abat
    cle(3.80, vol(2.35, (.55, 84), (.62, 96), -30, -6), {"RightShoulder": {"aim": [.70, .75, -.25], "bendToward": [0, .3, -1]}, "RightElbow": {"bend": 96}, "LeftShoulder": {"aim": [-.25, .25, 1], "bendToward": [0, 1, 0]}, "LeftElbow": {"bend": 20}, "Waist": R(16, -24, 0), "Neck": R(-6, 18, 0)}, style=SEC, name="Arme"),
    cle(3.92, {"RightShoulder": {"aim": [.55, .80, .65], "bendToward": [0, .5, -1]}, "RightElbow": {"bend": 72}}, style=VITE),
    cle(4.02, GENOU, FRAPPE, style=VITE, name="Frappe", markers=[{"name": "Frappe"}]),
    cle(4.12, {**GENOU, "Root": {"position": [0, -1.30, 0], "rotation": [-17, 0, 0]}}, {"Waist": R(-37, 14, 0)}, style=SEC),
    cle(4.72, {**GENOU, "Root": {"position": [0, -1.28, 0], "rotation": [-16, 0, 0]}}, FRAPPE, {"Waist": R(-36, 14, 0), "Neck": R(-8, 0, 0)}),
    # il lève la tête d'abord, puis monte lentement
    cle(4.98, {**GENOU, "Root": {"position": [0, -1.24, 0], "rotation": [-12, 0, 0]}}, {"Neck": R(24, 0, 0), "Waist": R(-30, 10, 0), "RightShoulder": {"aim": [.45, -.85, .55]}, "RightElbow": {"bend": 20}}, name="Regarde"),
    cle(5.35, vol(-.25, (.42, 52), (.05, 62), -20, -6), {"Waist": R(-10, 4, 0), "Neck": R(10, 0, 0), "RightShoulder": {"aim": [.40, -.92, .10]}, "RightElbow": {"bend": 26}, "LeftShoulder": {"aim": [-.55, -.82, -.15]}, "LeftElbow": {"bend": 26}}),
    cle(BOUCLE, vol(FLOTTE), souverain(), name="Souverain"),
]
ecrire("EclipseLeve", "leve", leve, False)

P, flotte = 5.0, []
for i in range(9):
    w = 2 * math.pi * i / 8
    flotte.append(cle(P * i / 8, vol(FLOTTE + .17 * math.sin(w), (.0 + .03 * math.sin(w), 8 + 4 * math.sin(w)), (.32 + .05 * math.sin(w), 58 + 6 * math.sin(w))), souverain(math.sin(w)), style=("Linear", "InOut")))
for i, tour in ((2, -16), (3, -16), (6, 16), (7, 14)):  # il promène lentement son regard
    flotte[i]["joints"]["Neck"]["rotation"][1] = tour
ecrire("EclipseFlotte", "flotte", flotte, True)

d = lambda t: t - DEPART
ecrase = [
    cle(0, vol(FLOTTE), souverain()),
    # la main se tend, l'éclipse y descend ; il la regarde, l'écrase
    cle(.55, vol(FLOTTE + .10), {"RightShoulder": {"aim": [.30, -.15, 1], "bendToward": [.2, 1, .1]}, "RightElbow": {"bend": 34}, "RightWrist": R(48, 0, 0), "Waist": R(2, -8, 0), "Neck": R(-8, -14, 0), "LeftShoulder": {"aim": [-.45, -.90, -.15]}, "LeftElbow": {"bend": 30}}, name="Tend"),
    cle(d(ECRASE) - .06, vol(FLOTTE + .12), {"RightShoulder": {"aim": [.30, -.12, 1], "bendToward": [.2, 1, .1]}, "RightElbow": {"bend": 40}, "RightWrist": R(48, 0, 0), "Neck": R(-12, -14, 0), "Waist": R(1, -8, 0)}),
    cle(d(ECRASE) + .04, vol(FLOTTE + .08), {"RightShoulder": {"aim": [.36, -.20, .95], "bendToward": [.2, 1, .1]}, "RightElbow": {"bend": 84}, "RightWrist": R(0, 0, 0), "Neck": R(-4, -10, 0), "Waist": R(-3, -10, 0)}, style=SEC, name="Ecrase", markers=[{"name": "Ecrase"}]),
    cle(d(ECRASE) + .22, vol(FLOTTE - .1, (.05, 14), (.20, 34), -10), {"RightElbow": {"bend": 88}, "Neck": R(0, 0, 0)}),
    cle(d(12.50), debout(.42), {"RightShoulder": {"aim": [.45, -.85, .20]}, "RightElbow": {"bend": 40}, "LeftShoulder": {"aim": [-.50, -.85, -.05]}, "LeftElbow": {"bend": 30}, "Waist": R(-12, 0, 0), "Neck": R(4, 0, 0)}, style=VITE, name="Pose"),
    cle(d(13.15), debout(0), NEUTRE),
]
ecrire("EclipseEcrase", "ecrase", ecrase, False)

# ---------------------------------------------------------------- effets
C = []
def effet(nom, img, sur, points, vie, taille, transp, c=("ffffff", "ffffff"), br=1.0, le=0.0, z=0.0, **k):
    C.append({"nom": nom, "img": img, "sur": sur, "points": points, "rate": k.pop("rate", 0), "vie": list(vie) if isinstance(vie, tuple) else [vie, vie], "taille": taille, "transp": transp, "c": list(c), "br": br, "le": le, "z": z, **k})
salve = lambda *q: {"salves": [list(x) for x in q]}
marche = lambda *q: {"marches": [list(x) for x in q]}
def suite(debut, vie, *cles):
    """Courbe écrite en secondes de l'emote ; valeurs aux instants donnés."""
    return [[round(min(1, max(0, (t - debut) / vie)), 4), v] for t, v in cles]
PLEIN = [[0, 0], [1, 0]]
rond = lambda n, r, y=0.0, a0=0.0: [[round(r * math.sin(a0 + 2 * math.pi * i / n), 3), y, round(r * math.cos(a0 + 2 * math.pi * i / n), 3)] for i in range(n)]
G = 5.2  # demi-largeur de l'image du soleil et de la lune : rayon 3 studs
FEU, SANG = ("fff0e0", "ff2a24"), ("ff5a48", "b0060f")

# 1. la petite lune de l'aura rentre dans le corps, un soleil rouge se lève derrière
effet("RentreLune", "LuneNoire1", "Aura", [[0, 0, 0]], .42, [[0, 4.0], [.3, 4.25], [1, 0]], PLEIN, br=1.15, z=-1.9, quand=salve((LEVER, 1)))
effet("RentreRayons", "CouronneEclipse1", "Aura", [[0, 0, 0]], .42, [[0, 4.3], [.3, 4.9], [1, 0]], PLEIN, br=1.3, le=.4, z=-2.1, rs=[200, 200], quand=salve((LEVER, 1)))
v = TOTALITE + .30 - LEVER
effet("Soleil", "SoleilEclipse1", "Ciel", [[0, 0, 0]], v, [[0, G * .86], [.30, G], [1, G]], suite(LEVER, v, (LEVER, 0), (TOTALITE + .28, 0), (TOTALITE + .30, 1)), br=1.15, le=.1, z=-3.9, rs=[3, 3], quand=salve((LEVER, 1)))
effet("SoleilRayons", "CouronneEclipse1", "Ciel", [[0, 0, 0]], v, [[0, G], [.3, G * 1.12], [.6, G * 1.04], [1, G * 1.16]], suite(LEVER, v, (LEVER, .2), (TOTALITE - .1, 0), (TOTALITE + .30, 1)), br=1.3, le=.6, z=-4.0, rs=[-10, -10], quand=salve((LEVER, 1)))
effet("LueurSol", "FumeeCommune1", "Sol", [[0, .10, 0]], (1.0, 1.4), [[0, 2.5], [.4, 6], [1, 7]], [[0, 1], [.4, .55], [1, 1]], SANG, 1.0, 1, .04, pose="sol", rate=2.2, rot=[-180, 180], quand=marche((.35, 2.7)))
effet("Poudre", "EclatDiamant1", "Sol", rond(4, 2.2), (.9, 1.5), [[0, 0], [.2, .30, .1], [1, 0]], [[0, 0], [.5, .1], [.62, .5], [.75, 0], [1, 1]], FEU, 1.7, 1, .1, rate=5, vit=[3, 6], etal=20, drag=1, libre=True, quand=marche((.3, 3.2)))

# 2. la lune traverse, l'ombre gagne le sol
v = ECRASE + .05 - PASSE
lune = suite(PASSE, v, (PASSE, 0), (PASSE + .35, G), (DEPART + .15, G), (DEPART + .45, G * .62), (DEPART + .78, .75), (ECRASE - .02, .62), (ECRASE + .05, 0))
effet("Lune", "LuneNoire1", "Lune", [[0, 0, 0]], v, lune, PLEIN, br=1.2, z=-3.3, quand=salve((PASSE, 1)))
v = COUP + .2 - 2.0
effet("Ombre", "LuneNoire1", "Sol", [[0, .09, 0]], v, suite(2, v, (2, 0), (TOTALITE, 6.4), (COUP + .2, 7)), suite(2, v, (2, .3), (TOTALITE, 0), (COUP, 0), (COUP + .2, 1)), br=1.1, z=.08, pose="sol", quand=salve((2.0, 1)))
effet("Diamant", "DiamantEclipse1", "Ciel", [[0, 0, 0]], .42, [[0, G], [1, G]], [[0, 1], [.35, .1], [.55, 0], [1, .6]], br=1.9, le=.9, z=-3.1, quand=salve((TOTALITE - .30, 1), (TOTALITE - .18, 1)))

# 3. noir complet : la case de manga, qui tremble à douze images par seconde ; puis la couronne éclate
effet("Manga", "MangaEclipse1", "Ciel", [[0, 0, 0]], .085, [[0, 9.4], [1, 9.6]], PLEIN, z=-3.6, rot=[0, 360], quand=salve(*[(round(TOTALITE + .083 * i, 3), 1) for i in range(4)]))
v = ECRASE - (TOTALITE + .30)
for q, tour, tr in ((1.0, 11, 0), (1.10, -17, .12)):
    t0 = TOTALITE + .30
    effet("Couronne", "CouronneEclipse1", "Ciel", [[0, 0, 0]], v, suite(t0, v, (t0, G * .9), (t0 + .12, G * 1.42 * q), (t0 + .30, G * 1.12 * q), (COUP, G * 1.10 * q), (COUP + .1, G * 1.36 * q), (COUP + .6, G * 1.10 * q), (7.5, G * 1.18 * q), (9.2, G * 1.08 * q), (DEPART + .15, G * 1.14 * q), (DEPART + .45, G * .7), (DEPART + .78, .85), (ECRASE, 0)),
          [[0, tr], [1, tr]], br=1.35, le=.45, z=-3.5 if q == 1 else -3.4, rot=[0, 360], rs=[tour, tour], quand=salve((t0, 1)))

# 4. il s'abat
effet("Sillage", "FumeeEclipse1", "Corps", [[0, .4, 0]], (.25, .4), [[0, 1.6], [1, .5]], [[0, .1], [1, 1]], ("ffffff", "c8b4b8"), 1.4, .15, -.5, grille=4, hasard=True, rate=45, rot=[-180, 180], libre=True, quand=marche((CHUTE + .08, COUP)))
effet("SillageFeu", "EclatDiamant1", "Corps", [[0, .4, 0]], (.2, .4), [[0, .7, .2], [1, 0]], PLEIN, FEU, 1.8, 1, -.3, rate=60, rot=[0, 0], vit=[1, 5], etal=180, libre=True, quand=marche((CHUTE + .08, COUP)))
effet("CoupEclair", "MangaEclipse1", "Poing", [[0, .6, 0]], .17, [[0, 2.6], [.3, 5.4], [1, 6.2]], [[0, 0], [.6, .1], [1, 1]], br=1.1, le=0, z=-1.6, rot=[-180, 180], quand=salve((COUP, 1)))
effet("CoupOnde", "OndeJade1", "Sol", [[0, .12, 0]], .62, [[0, .8], [.35, 6.4], [1, 9.2]], [[0, 0], [.45, .2], [1, 1]], SANG, 1.5, .7, .12, pose="sol", rot=[-180, 180], quand=salve((COUP, 1), (COUP + .10, 1), (COUP + .24, 1)))
v = 9.6 - COUP
effet("Fissure", "FissureEclipse1", "Sol", [[0, .10, -.2]], v, suite(COUP, v, (COUP, 1.0), (COUP + .10, 5.6), (COUP + .3, 5.9), (9.6, 6.0)), suite(COUP, v, (COUP, 0), (7.6, .05), (9.6, 1)), br=1.35, le=.1, z=.09, pose="sol", quand=salve((COUP, 1)))
effet("CoupEclats", "EclatOnyx1", "Sol", [[0, .2, 0]], (.8, 1.35), [[0, .35], [.1, .62, .26], [.8, .5, .2], [1, 0]], PLEIN, br=1.25, z=.2, grille=2, hasard=True, rot=[-180, 180], rs=[-420, 420], vit=[10, 19], etal=52, acc=-27, libre=True, quand=salve((COUP, 24)))
effet("CoupEtincelles", "EclatDiamant1", "Sol", [[0, .2, 0]], (.5, 1.1), [[0, 0], [.1, .55, .2], [1, 0]], [[0, 0], [.5, 0], [.65, .5], [.8, 0], [1, 1]], FEU, 1.9, 1, .25, rot=[0, 0], vit=[9, 22], etal=62, acc=-16, drag=1.2, libre=True, quand=salve((COUP, 34)))
effet("CoupFumee", "FumeeEclipse1", "Sol", rond(8, 1.5, .5), (.9, 1.4), [[0, .8], [.3, 2.6], [1, 3.6]], [[0, .1], [.4, .25], [1, 1]], ("ffffff", "b8a4a8"), 1.2, 0, -.2, grille=4, rot=[-180, 180], libre=True, quand=salve((COUP + .02, 1)))

# 5. il flotte devant l'éclipse : grand cadran, éclats qui montent
t0 = RELEVE + .15
v = ECRASE + .25 - t0
cadran = suite(t0, v, (t0, 0), (t0 + .5, 8.0), (t0 + .75, 7.4), (DEPART + .2, 7.4), (ECRASE, 6.6), (ECRASE + .25, 0))
effet("CadranBord", "EclipseBord1", "Sol", [[0, .15, 0]], v, cadran, PLEIN, br=1.25, le=.15, z=.13, pose="sol", rs=[13, 13], quand=salve((t0, 1)))
effet("CadranCoeur", "EclipseCoeur1", "Sol", [[0, .16, 0]], v, cadran, PLEIN, br=1.25, le=.15, z=.14, pose="sol", rs=[-22, -22], quand=salve((t0, 1)))
effet("Monte", "EclatOnyx1", "Sol", rond(6, 3.0, .1, .4), (1.8, 2.8), [[0, 0], [.12, .50, .2], [.8, .42, .16], [1, 0]], PLEIN, br=1.25, grille=2, hasard=True, rate=.75, rot=[-60, 60], rs=[-70, 70], vit=[1.2, 2.6], etal=10, acc=.5, libre=True, quand=marche((RELEVE, DEPART + .2)))
effet("Etincelles", "EclatDiamant1", "Sol", rond(4, 2.4), (1.2, 2.0), [[0, 0], [.2, .28, .1], [1, 0]], [[0, 0], [.5, .1], [.62, .5], [.75, 0], [1, 1]], FEU, 1.8, 1, .1, rate=2.4, vit=[2.5, 5], etal=18, drag=.6, libre=True, quand=marche((RELEVE, DEPART + .4)))

# 6. l'éclipse tient dans sa main ; il l'écrase
effet("Aspire", "OndeJade1", "Poing", [[0, .35, 0]], .42, [[0, 4.2], [1, .2]], [[0, 1], [.5, .2], [1, 0]], SANG, 1.5, .8, .3, rot=[-180, 180], quand=salve((DEPART + .40, 1), (DEPART + .58, 1)))
effet("EcraseEclair", "MangaEclipse1", "Poing", [[0, .1, 0]], .17, [[0, .7], [.3, 2.5], [1, 3.0]], [[0, 0], [.6, .1], [1, 1]], br=1.1, le=0, z=-.4, rot=[-180, 180], quand=salve((ECRASE, 1)))
effet("EcraseEtoile", "EclatDiamant1", "Poing", [[0, .2, 0]], .32, [[0, .6], [.25, 3.4], [1, 0]], PLEIN, ("ffffff", "ff6a50"), 2, 1, .8, rot=[0, 0], quand=salve((ECRASE, 1)))
effet("EcraseOnde", "OndeJade1", "Poing", [[0, .2, 0]], .45, [[0, .3], [.4, 3.0], [1, 4.2]], [[0, 0], [.4, .25], [1, 1]], SANG, 1.5, .8, .4, rot=[-180, 180], quand=salve((ECRASE, 1), (ECRASE + .08, 1)))
effet("EcraseFeu", "EclatDiamant1", "Poing", [[0, .2, 0]], (.4, .9), [[0, 0], [.1, .42, .16], [1, 0]], [[0, 0], [.6, 0], [1, 1]], FEU, 1.9, 1, .5, rot=[0, 0], vit=[5, 13], etal=180, acc=-9, drag=1.6, libre=True, quand=salve((ECRASE, 26)))
effet("EcraseFumee", "FumeeEclipse1", "Poing", [[0, .2, 0]], (.6, .9), [[0, .5], [.3, 1.5], [1, 2.1]], [[0, 0], [.4, .2], [1, 1]], ("ffffff", "b8a4a8"), 1.2, 0, -.1, grille=4, rot=[-180, 180], libre=True, quand=salve((ECRASE + .02, 3)))
effet("PoseOnde", "OndeJade1", "Sol", [[0, .12, 0]], .5, [[0, .5], [.4, 2.8], [1, 4.0]], [[0, .1], [.4, .35], [1, 1]], SANG, 1.3, .7, .12, pose="sol", rot=[-180, 180], quand=salve((12.48, 1)))
effet("RevientLune", "LuneNoire1", "Aura", [[0, 0, 0]], .95, [[0, 0], [.28, 4.4], [.45, 4.0], [1, 4.0]], [[0, 0], [.6, 0], [1, 1]], br=1.15, z=-1.95, quand=salve((RETOUR, 1)))
effet("RevientRayons", "CouronneEclipse1", "Aura", [[0, 0, 0]], .95, [[0, 0], [.28, 5.4], [.5, 4.3], [1, 4.3]], [[0, 0], [.6, 0], [1, 1]], br=1.3, le=.4, z=-2.15, rs=[30, 30], quand=salve((RETOUR, 1)))

for c in C:
    for n in ("taille", "transp"):
        assert len(c[n]) <= 20 and c[n][0][0] == 0 and c[n][-1][0] == 1 and all(a[0] < b[0] for a, b in zip(c[n], c[n][1:])), (c["nom"], n, c[n])
    assert max(q[1] for q in c["taille"]) <= 10 and c["vie"][1] <= 20, c["nom"]
open(f"{ICI}/fiches/M1_emote.json", "w", encoding="utf-8", newline="\n").write('{"nom": "M1 Éclipse, emote", "couches": [\n ' + ",\n ".join(json.dumps(c, ensure_ascii=False) for c in C) + "\n]}\n")
print(len(C), "effets")
