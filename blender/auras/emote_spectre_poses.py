"""Emote de l'aura légendaire « Samouraï des âmes », « La coupe des âmes » : les poses du joueur et la fiche des effets, sur les mêmes temps.
Il s'agenouille, main au sol ; se relève sous le géant qui rugit ; tire son katana d'une déchirure en même temps que lui ; garde basse ;
la coupe ; il se retourne, rengaine lentement, et tout éclate dans son dos au « clic ».
Écrit fiches/emote_spectre_ouvre.json (0 à BOUCLE), _garde.json (boucle de 4,2 s), _coupe.json (après DEPART) et fiches/L5_emote.json.
Usage : python emote_spectre_poses.py   Mêmes temps que anim_emote_spectre.luau (vérifiés ici)."""
import json
import math
import os
import re

ICI = os.path.dirname(os.path.abspath(__file__))
T = dict(PAUME=.6, SURGIT=2.0, RUGIT=2.75, DECHIRE=4.45, PLONGE=5.0, TIRE=5.6, SORT=6.9, FORME=7.42, BOUCLE=7.8, DEPART=12.0, COUPE=12.6, TOURNE=13.25, RENGAINE=14.1, CLIC=15.0, RETOUR=15.6, DUREE=17.8)
lua = open(f"{ICI}/anim_emote_spectre.luau", encoding="utf-8").read()
for nom, v in T.items():
    assert float(re.search(rf"local {nom} = ([\d.]+)", lua)[1]) == v, f"{nom} : pas le même temps que dans anim_emote_spectre.luau"
globals().update(T)

# ---------------------------------------------------------------- poses
R = lambda *q: {"rotation": list(q)}
CHEVILLE = -2.93
def tourne(x, avant, deg):
    a = math.radians(deg)
    return x * math.cos(a) - avant * math.sin(a), x * math.sin(a) + avant * math.cos(a)
def debout(plie=0, pied=.52, tour=0, dehors=0, face=0, av=(-.10, .14), leve=(0, 0), recul=0):
    """tour : buste ; face : tout le corps, pieds compris ; av : avancée des pieds (gauche, droit) ; leve : hauteur des pieds."""
    def h(c, z, l):
        x, y = tourne(c * pied, z, face)
        e = {"aimAt": [round(x, 3), round(CHEVILLE + l, 3), round(y, 3)]}
        if dehors:
            e["bendToward"] = [-c * dehors, 0, -1]  # dans le repère du bassin, déjà tourné
        return e
    x, y = tourne(0, recul, face)
    return {"Root": {"position": [round(x, 3), -plie, round(-y, 3)], "rotation": [0, tour + face, 0]}, "LeftHip": h(-1, av[0], leve[0]), "RightHip": h(1, av[1], leve[1])}
def bras(cote, aim, pli, vers=None, main=0):
    """cote : 1 droit, -1 gauche ; x compté vers l'extérieur."""
    c = "Right" if cote > 0 else "Left"
    e = {"aim": [cote * aim[0], aim[1], aim[2]]}
    if vers:
        e["bendToward"] = [cote * vers[0], vers[1], vers[2]]
    return {c + "Shoulder": e, c + "Elbow": {"bend": pli}, c + "Wrist": R(main, 0, 0)}
def jambe(cote, aim, pli, pointe=-30, vers=None):
    c = "Right" if cote > 0 else "Left"
    e = {"aim": [cote * aim[0], aim[1], aim[2]]}
    if vers:
        e["bendToward"] = [cote * vers[0], vers[1], vers[2]]
    return {c + "Hip": e, c + "Knee": {"bend": pli}, c + "Ankle": R(pointe, 0, 0)}
def corps(y, taille=(0, 0, 0), tete=(0, 0, 0), penche=(0, 0, 0)):
    return {"Root": {"position": [0, round(y, 3), 0], "rotation": list(penche)}, "Waist": R(*taille), "Neck": R(*tete)}
def fond(*poses):
    o = {}
    for p in poses:
        o.update(p)
    return o

NEUTRE = fond(bras(1, (.1, -1, 0), 8), bras(-1, (.1, -1, 0), 8), {"Waist": R(0, 0, 0), "Neck": R(0, 0, 0)})
def cle(t, *poses, style=None, **k):
    j = {a: dict(b) for a, b in fond(*poses).items()}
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
    open(f"{ICI}/fiches/emote_spectre_{fichier}.json", "w", encoding="utf-8", newline="\n").write(
        '{"name": "%s", "rig": "R15", "loop": %s, "priority": "Action", "easing": {"style": "CubicV2", "direction": "InOut"}, "keyframes": [\n %s\n]}\n' % (nom, str(boucle).lower(), lignes))

VITE, SEC = ("CubicV2", "In"), ("CubicV2", "Out")
doux = lambda x: (lambda t: t * t * (3 - 2 * t))(min(1, max(0, x)))
B = lambda taille, tete: {"Waist": R(*taille), "Neck": R(*tete)}

GENOU = fond(debout(1.18, .50, av=(.95, -1.15), tour=-8), jambe(1, (.12, -1, .04), 92, -42), bras(-1, (.30, -.80, .30), 62, (.3, .2, 1)))
HANCHE = bras(1, (-.52, -.80, .42), 74, (-1, .15, .55), 10)  # main droite à la hanche gauche, sur la poignée
SAYA = bras(-1, (.22, -.90, .12), 62, (.5, .1, 1), 0)  # main gauche au fourreau, à la hanche
def en_garde(s=0.0, bas=0.0):
    """Appuis larges, buste vrillé, la lame derrière lui."""
    return fond(debout(.62 + .05 * s + .16 * bas, .80, tour=38 + 8 * bas, dehors=.5, av=(.75, -.75)), HANCHE, SAYA, B((-12 - 2 * s - 6 * bas, 10 + 6 * bas, 0), (4, -44 - 8 * bas, 0)))
ouvre = [
    cle(0, NEUTRE, debout()),
    cle(PAUME - .18, debout(.75, .50, av=(.62, -.55), tour=6), bras(1, (.40, .35, .75), 80, (0, 1, .1)), bras(-1, (.30, -.80, .20), 50, (.3, .2, 1)), B((-6, 0, 0), (-14, 0, 0)), name="Leve"),
    # genou à terre, la paume frappe
    cle(PAUME, GENOU, bras(1, (.10, -.86, .52), 6, (0, .2, 1), 60), B((-46, 6, 0), (-26, 0, 0)), style=VITE, name="Paume", markers=[{"name": "Paume"}]),
    cle(PAUME + .12, B((-50, 6, 0), (-30, 0, 0)), style=SEC),
    cle(SURGIT - .10, GENOU, bras(1, (.10, -.86, .52), 6, (0, .2, 1), 60), B((-50, 6, 0), (-32, 0, 0))),
    # l'explosion lui relève la tête
    cle(SURGIT + .12, GENOU, bras(1, (.10, -.86, .52), 8, (0, .2, 1), 60), B((-36, 4, 0), (14, 0, 0)), style=SEC, name="Surgit", markers=[{"name": "Surgit"}]),
    cle(RUGIT - .10, debout(.70, .62, av=(.45, -.45), dehors=.3), bras(1, (.35, -.90, .15), 34, (.2, .1, 1)), bras(-1, (.35, -.90, .15), 34, (.2, .1, 1)), B((-16, 0, 0), (-10, 0, 0)), name="Releve"),
    cle(RUGIT + .14, debout(.40, .82, dehors=.5, av=(.10, -.10)), bras(1, (.72, -.78, -.22), 30, (.2, .3, 1), 20), bras(-1, (.72, -.78, -.22), 30, (.2, .3, 1), 20), B((12, 0, 0), (12, 0, 0)), style=SEC, name="Rugit", markers=[{"name": "Rugit"}]),
    cle(RUGIT + .95, debout(.44, .82, dehors=.5, av=(.10, -.10)), bras(1, (.74, -.76, -.24), 32, (.2, .3, 1), 20), bras(-1, (.74, -.76, -.24), 32, (.2, .3, 1), 20), B((10, 0, 0), (8, 0, 0))),
    # le regard va vers le portail, puis la main
    cle(DECHIRE - .30, debout(.22, .74, av=(.10, -.20)), bras(1, (.45, -.85, .10), 26, (.2, .2, 1)), bras(-1, (.38, -.92, .06), 24, (.2, .2, 1)), B((-2, -6, 0), (0, -46, 0)), name="Regarde"),
    cle(DECHIRE + .10, debout(.26, .78, av=(.10, -.20)), bras(1, (.92, .02, .30), 34, (.1, -1, .2), 14), B((-2, -12, 0), (0, -50, 0)), style=SEC, name="Tend"),
    cle(PLONGE, bras(1, (.90, .04, .32), 40, (.1, -1, .2), 14)),
    cle(PLONGE + .16, debout(.36, .86, av=(.05, -.10), tour=-14), bras(1, (1, .04, .24), 2, (.1, -1, .2)), B((-4, -14, 0), (0, -52, 0)), style=SEC, name="Plonge", markers=[{"name": "Plonge"}]),
    cle(TIRE, debout(.40, .88, av=(.05, -.10), tour=-14), bras(1, (1, .03, .24), 3, (.1, -1, .2)), B((-5, -15, 0), (0, -50, 0))),
    cle(TIRE + .75, debout(.46, .90, av=(.05, -.10), tour=2), bras(1, (.66, .06, .76), 42, (.3, -1, .1)), B((-3, 4, 0), (0, -50, 0)), name="Tire"),
    cle(SORT, debout(.40, .90, av=(.05, -.10), tour=24), bras(1, (.02, .20, 1), 52, (.5, -.8, .1)), bras(-1, (.60, -.78, -.20), 30, (.2, .2, 1)), B((2, 22, 0), (2, -58, 0)), style=VITE, name="Sort", markers=[{"name": "Sort"}]),
    cle(SORT + .30, debout(.16, .82, av=(.30, -.30), tour=6), bras(1, (.85, .45, .30), 40, (-.4, 1, .1)), bras(-1, (.55, -.80, .20), 30, (.2, .2, 1)), B((8, 4, 0), (10, -8, 0)), style=SEC, name="Brandit"),
    cle(BOUCLE - .06, en_garde()), cle(BOUCLE, en_garde()),
]
ecrire("SpectreOuvre", "ouvre", ouvre, False)
ecrire("SpectreGarde", "garde", [cle(0, en_garde()), cle(1.05, en_garde(1)), cle(2.1, en_garde()), cle(3.15, en_garde(1)), cle(4.2, en_garde())], True)

d = lambda t: t - DEPART
FENTE = dict(pied=.84, dehors=.3, av=(1.00, -.58), recul=.10)  # la jambe gauche s'est jetée en avant
fini = lambda s=0: fond(debout(.62 + .03 * s, tour=-14, **FENTE), bras(1, (1, .04, -.10 - .04 * s), 6, (0, .2, 1)), SAYA, B((-12, -36, 0), (-2, 46, 0)))
coupe = [
    cle(0, en_garde()),
    cle(d(COUPE) - .18, en_garde(0, 1), name="Ramasse"),
    cle(d(COUPE) - .02, debout(.62, tour=16, **FENTE), bras(1, (.05, -.12, 1), 40, (-1, -.1, .1)), SAYA, B((-14, 6, 0), (0, -20, 0)), style=("Linear", "InOut")),
    cle(d(COUPE) + .07, fini(), style=("Linear", "InOut"), name="Coupe", markers=[{"name": "Coupe"}]),
    cle(d(TOURNE), fini(1)),
]
# demi-tour sur place : les pieds suivent, un pas après l'autre
for k in range(1, 6):
    u = k / 5
    f = 180 * doux(u)
    pas = math.sin(math.pi * u)
    coupe.append(cle(d(TOURNE) + .85 * u, debout(.62 - .32 * doux(u), pied=.84 - .16 * u, tour=-14 * (1 - u) + 16 * u, dehors=.3, face=f, av=(1.00 - .75 * u, -.58 + .33 * u), leve=(.22 * pas * (k % 2), .22 * pas * ((k + 1) % 2)), recul=.10 * (1 - u)), style=("Linear", "InOut")))
dos = lambda plie=.30, tour=16: debout(plie, pied=.68, tour=tour, dehors=.4, face=180, av=(.25, -.25))
coupe += [
    cle(d(TOURNE) + .42, bras(1, (.80, .52, .40), 40, (-.5, .7, .3)), SAYA, B((-2, 0, 0), (-4, 6, 0))),
    cle(d(RENGAINE), dos(), bras(1, (.42, -.02, .95), 34, (-.8, -.3, .3)), SAYA, B((-4, 0, 0), (-14, 4, 0)), name="Pointe"),
    cle(d(RENGAINE) + .62, dos(.33, 26), bras(1, (-.36, -.78, .56), 66, (-.8, .1, .6), 10), B((-10, 10, 0), (-22, -8, 0)), name="Range"),
    cle(d(CLIC) - .10, dos(.33, 26), bras(1, (-.36, -.78, .56), 66, (-.8, .1, .6), 10), B((-11, 10, 0), (-24, -8, 0))),
    cle(d(CLIC), dos(.42, 30), HANCHE, B((-15, 13, 0), (-30, -8, 0)), style=VITE, name="Clic", markers=[{"name": "Clic"}]),
    cle(d(RETOUR) + .40, dos(.40, 30), HANCHE, SAYA, B((-14, 13, 0), (-28, -8, 0))),
    cle(d(RETOUR) + .75, dos(.06, 0), bras(1, (.16, -1, .05), 14), bras(-1, (.16, -1, .05), 14), B((0, 0, 0), (0, 0, 0))),
]
for k in range(1, 6):
    u = k / 5
    pas = math.sin(math.pi * u)
    coupe.append(cle(d(RETOUR) + .75 + .95 * u, debout(.06 * (1 - u), pied=.68 - .16 * u, face=180 + 180 * doux(u), av=(.25 - .35 * u, -.25 + .39 * u), leve=(.18 * pas * (k % 2), .18 * pas * ((k + 1) % 2))), style=("Linear", "InOut")))
coupe.append(cle(d(RETOUR) + 1.85, NEUTRE, debout()))
coupe.sort(key=lambda c: c["time"])
ecrire("SpectreCoupe", "coupe", coupe, False)

# ---------------------------------------------------------------- effets
C = []
def effet(nom, img, sur, points, vie, taille, transp, c=("ffffff", "ffffff"), br=1.0, le=0.0, z=0.0, **k):
    for q in sur if isinstance(sur, tuple) else (sur,):
        C.append({"nom": nom, "img": img, "sur": q, "points": points, "rate": k.get("rate", 0), "vie": list(vie) if isinstance(vie, tuple) else [vie, vie], "taille": taille, "transp": transp, "c": list(c), "br": br, "le": le, "z": z, **{a: b for a, b in k.items() if a != "rate"}})
salve = lambda *q: {"salves": [list(x) for x in q]}
marche = lambda *q: {"marches": [list(x) for x in q]}
def suite(debut, vie, *cles):
    """Courbe écrite en secondes de l'emote ; valeurs aux instants donnés."""
    return [[round(min(1, max(0, (t - debut) / vie)), 4), v] for t, v in cles]
PLEIN = [[0, 0], [1, 0]]
rond = lambda n, r, y=0.0, a0=0.0: [[round(r * math.sin(a0 + 2 * math.pi * i / n), 3), y, round(r * math.cos(a0 + 2 * math.pi * i / n), 3)] for i in range(n)]
CLAIR, VIF, BLANC = ("ffffff", "a070ff"), ("a478ff", "3a10a0"), ("ffffff", "ffffff")
ETINCELLE = [[0, 0], [.12, .40, .16], [1, 0]]
ECLAT = dict(grille=2, hasard=True, rot=[-180, 180], libre=True)
FLAMME = dict(c=("e6b4d2", "e6b4d2"), br=1.2, le=.08, grille=4, rot=[-10, 10])
FUMEE = dict(c=("ffffff", "d8c8ff"), br=1.0, grille=4, rot=[-180, 180])
feu = lambda t: [[0, t * .85, t * .12], [1, t * 1.12, t * .12]]
VOILE, NAIT = [[0, 1], [.14, .05], [.65, .10], [1, 1]], [[0, 1], [.16, .10], [.6, .25], [1, 1]]

# 1. la paume au sol : le cercle s'élargit, les flammes sont aspirées en tournant, puis plus rien
v = RETOUR + .75 - PAUME
sol = suite(PAUME, v, (PAUME, 4.7), (PAUME + .18, 8.4), (PAUME + .85, 7.0), (SURGIT, 6.7), (SURGIT + .14, 9.4), (SURGIT + .5, 8.4), (COUPE, 8.4), (CLIC, 8.4), (CLIC + .10, 9.6), (CLIC + .5, 8.4), (RETOUR, 8.4), (RETOUR + .75, 4.7))
effet("GrandBord", "CercleTsubaBord1", "Sol", [[0, .11, 0]], v, sol, [[0, 0], [.985, 0], [1, 1]], br=1.05, le=.1, z=.09, pose="sol", rs=[-7.5, -7.5], quand=salve((PAUME, 1)))
effet("GrandCoeur", "CercleTsubaCoeur1", "Sol", [[0, .12, 0]], v, sol, [[0, 0], [.985, 0], [1, 1]], br=1.05, le=.1, z=.10, pose="sol", rs=[15, 15], quand=salve((PAUME, 1)))
effet("PaumeOnde", "OndeJade1", "Paume", [[0, .16, 0]], .45, [[0, .4], [.35, 5.0], [1, 7.4]], [[0, .05], [.45, .35], [1, 1]], VIF, 1.4, .5, .14, pose="sol", rot=[-180, 180], quand=salve((PAUME, 1)))
effet("AspireFlammes", "FlammeSpectre1", tuple(f"Tour{i}" for i in range(1, 6)), [[0, .5, 0]], (.40, .55), feu(1.7), VOILE, rate=5, z=.2, quand=marche((PAUME, PAUME + .62)), **FLAMME)
effet("AspireOnde", "OndeJade1", "Paume", [[0, .18, 0]], .42, [[0, 8.6], [.7, 2.2], [1, .1]], [[0, 1], [.3, .25], [1, 0]], VIF, 1.3, .5, .16, pose="sol", rot=[-180, 180], quand=salve((PAUME + .22, 1), (PAUME + .42, 1), (PAUME + .60, 1)))
effet("AspirePoint", "EclatDiamant1", "Paume", [[0, .35, -.1]], SURGIT - PAUME - .80, [[0, 0], [.06, 1.9], [.16, .55], [.92, .30], [1, 1.2]], PLEIN, CLAIR, 1.7, .9, 1.0, rot=[0, 0], quand=salve((PAUME + .80, 1)))

# 2. le géant jaillit et rugit
effet("SurgitFissure", "FissureSpectre1", "Sol", [[0, .15, 0]], 2.6, [[0, 1.0], [.05, 6.4], [1, 6.7]], [[0, 0], [.6, .1], [1, 1]], br=1.4, le=.3, z=.13, pose="sol", rot=[-180, 180], quand=salve((SURGIT, 1)))
effet("SurgitOnde", "OndeJade1", "Sol", [[0, .16, 0]], .5, [[0, .6], [.35, 7.0], [1, 9.8]], [[0, .05], [.45, .35], [1, 1]], VIF, 1.4, .5, .14, pose="sol", rot=[-180, 180], quand=salve((SURGIT, 1)))
effet("SurgitFlammes", "FlammeSpectre1", "Sol", rond(6, 2.4, 2.4) + [[0, 4.2, 1.2]], (.7, 1.0), [[0, 3.2, .5], [.3, 5.2, .6], [1, 5.8, .6]], [[0, 0], [.75, .05], [1, 1]], z=-.4, vit=[1, 4], quand=salve((SURGIT, 1)), **FLAMME)
effet("SurgitEclats", "EclatSpectre1", "Sol", rond(4, 1.8, .4), (.8, 1.2), [[0, .3], [.1, .72, .2], [.85, .6, .16], [1, 0]], PLEIN, ("ffffff", "d0b8ff"), 1.2, .2, .2, rs=[-420, 420], vit=[11, 22], etal=30, acc=-28, quand=salve((SURGIT, 3)), **ECLAT)
effet("GrandDos", "FlammeSpectre1", "Dos", [[-2.6, .6, .4], [2.6, .6, .4], [0, 2.8, .6]], (.8, 1.1), feu(6.0), VOILE, rate=1.5, z=-3.0, vit=[1, 2.4], quand=marche((SURGIT + .15, RETOUR)), **FLAMME)
effet("GrandEpaule", "FlammeSpectre1", ("EpauleD", "EpauleG"), [[0, 1.4, 0]], (.6, .85), feu(3.4), VOILE, rate=1.8, z=-.8, vit=[1, 2.4], quand=marche((SURGIT + .2, RETOUR)), **FLAMME)
effet("GrandPied", "FumeeSpectre1", "Dos", [[-2.0, -4.0, -.6], [2.0, -4.0, -.6], [0, -4.6, .2]], (1.1, 1.6), [[0, 1.0], [.3, 3.3], [1, 4.4]], NAIT, rate=2.0, z=-.8, quand=marche((SURGIT + .1, RETOUR)), **FUMEE)
GEANT = marche((SURGIT + .12, RETOUR + .1))  # les yeux eux-mêmes sont en 3D (pièce Regard) ; ici ce qui brûle dedans, toujours vers le haut
effet("RegardLueur", "LueurSpectre1", ("OeilD", "OeilG"), [[0, 0, 0]], (.35, .45), [[0, 1.5], [.5, 2.0], [1, 1.5]], [[0, 1], [.2, .45], [.8, .45], [1, 1]], br=1.2, le=.7, z=.9, rate=6, quand=GEANT)
effet("RegardFeu", "FlammeSpectre1", ("OeilD", "OeilG"), [[0, .78, 0]], (.30, .42), [[0, 1.3, .1], [.5, 1.7, .15], [1, 1.9, .15]], [[0, 1], [.15, 0], [.6, .1], [1, 1]], ("b8b4ff", "8c78ff"), 2.1, .45, 1.0, rate=7, grille=4, rot=[-12, 12], quand=GEANT)
effet("RegardTraine", "FlammeSpectre1", ("OeilD", "OeilG"), [[0, .85, .1]], (.35, .55), [[0, .8, .1], [1, 1.4, .2]], [[0, 1], [.15, .1], [.5, .3], [1, 1]], ("b8b4ff", "7c60ff"), 1.9, .45, .8, rate=6, grille=4, rot=[-18, 18], vit=[1.4, 2.8], etal=14, libre=True, quand=GEANT)
effet("RugitOnde", "OndeJade1", "Gueule", [[0, 0, 0]], .55, [[0, .8], [.4, 6.4], [1, 9.8]], [[0, .15], [.45, .45], [1, 1]], VIF, 1.4, .5, .4, rot=[-180, 180], quand=salve(*[(round(RUGIT + .16 * i, 2), 1) for i in range(5)]))
effet("RugitSouffle", "FumeeSpectre1", "Gueule", [[0, -.3, -.6]], (.5, .8), [[0, .6], [.4, 2.4], [1, 3.4]], [[0, .1], [.5, .35], [1, 1]], rate=9, z=.2, vit=[6, 12], etal=28, vers="Front", drag=2, libre=True, quand=marche((RUGIT, RUGIT + .85)), **FUMEE)

# 3. l'air se fend, la fente devient portail ; un petit pour lui, au même instant
def portail(suffixe, sur, k):
    v = SORT + .12 - DECHIRE
    ouvert = suite(DECHIRE, v, (DECHIRE, .1), (DECHIRE + .12, 9.8 * k), (DECHIRE + .30, 9.0 * k), (PLONGE, 9.0 * k), (PLONGE + .10, 9.8 * k), (PLONGE + .3, 9.2 * k), (SORT - .02, 9.4 * k), (SORT + .12, .05))
    effet("Fend" + suffixe, "TraitCoupe1", sur, [[0, 0, 0]], .26, [[0, 2.0 * k], [.3, 8.0 * k], [1, 8.4 * k]], [[0, 0], [.7, 0], [1, 1]], br=1.5, le=.6, z=4.6 * k, rot=[90, 90], quand=salve((DECHIRE - .14, 1)))
    effet("Portail" + suffixe, "PortailOni1", sur, [[0, 0, 0]], v, ouvert, PLEIN, br=1.15, le=.10, z=4.4 * k, grille=4, ips=14, quand=salve((DECHIRE, 1)))
    effet("Claque" + suffixe, "OndeJade1", sur, [[0, 0, 0]], .40, [[0, .3], [.35, 5.2 * k], [1, 7.6 * k]], [[0, 0], [.4, .3], [1, 1]], VIF, 1.4, .5, .4, rot=[-180, 180], quand=salve((DECHIRE, 1), (SORT + .08, 1)))
    effet("Tire" + suffixe, "EclatDiamant1", sur, [[0, 0, 0]], (.35, .7), [[0, 0], [.12, .55 * k ** .5, .2 * k], [1, 0]], PLEIN, CLAIR, 1.8, .9, 4.8 * k, rate=20 if k == 1 else 9, rot=[0, 0], vit=[7 * k, 18 * k], etal=180, acc=-22 * k, drag=1, libre=True, quand=marche((TIRE, SORT)))
portail("", "Portail", 1)
portail("J", "PortailJ", .27)
effet("PortailFoudre", "FoudreSpectre1", "Portail", [[-1.3, 1.6, 0], [1.3, -1.4, 0], [1.2, 2.2, 0], [-1.2, -2.2, 0]], (.14, .30), [[0, 4.2, .8], [1, 4.2, .8]], [[0, 0], [.75, 0], [1, 1]], br=1.5, le=.3, z=4.8, rate=2.6, grille=4, ips=14, hasard=True, rot=[-180, 180], quand=marche((DECHIRE + .1, SORT)))
effet("Brandie", "EclatDiamant1", "Lame", [[0, 4.2, 0]], .34, [[0, .4], [.25, 3.8], [1, 0]], PLEIN, CLAIR, 1.8, .9, 1.4, rot=[20, 20], quand=salve((SORT + .26, 1)))
effet("BrandieJ", "EclatDiamant1", "LameJ", [[0, 1.5, 0]], .34, [[0, .2], [.25, 1.5], [1, 0]], PLEIN, CLAIR, 1.8, .9, 1.2, rot=[20, 20], quand=salve((SORT + .26, 1)))

# 4. en garde : des éclats flottent
effet("GardeEclats", "EclatSpectre1", "Sol", rond(4, 4.0, .6, .5), (1.8, 2.6), [[0, 0], [.12, .55, .2], [.85, .5, .18], [1, 0]], PLEIN, ("ffffff", "d0b8ff"), 1.2, .2, .1, rate=.7, rs=[-40, 40], vit=[1.2, 2.8], etal=12, quand=marche((SORT + .4, COUPE - .5)), **ECLAT)
effet("GardeBraises", "EclatDiamant1", "Sol", rond(4, 3.2, .3), (1.2, 2.0), [[0, 0], [.2, .22, .10], [1, 0]], PLEIN, CLAIR, 1.7, .9, .1, rate=1.6, vit=[1.5, 4.5], etal=20, drag=.4, libre=True, quand=marche((SORT + .4, COUPE - .3)))

# 5. la coupe : tout se fige en noir et blanc, une ligne traverse tout, puis le silence
effet("Case", "MangaAmes1", "Fente", [[0, -2.6, 2.6]], .40, [[0, 6.0], [.10, 9.8], [1, 10]], [[0, 0], [.85, 0], [1, 1]], br=1.0, z=-5.5, rot=[-180, 180], quand=salve((COUPE, 1)))
effet("Ligne", "TraitCoupe1", "Fente", [[0, 0, 0]], CLIC + .04 - COUPE, [[0, 2.0], [.03, 10], [1, 10]], [[0, 0], [.2, .15], [.8, .25], [1, 0]], br=1.6, le=.6, z=5.0, rot=[-16, -16], quand=salve((COUPE, 1)))

# 6. il rengaine ; au clic, l'espace s'ouvre
def fourreau(suffixe, k):
    effet("Forme" + suffixe, "FlammeSpectre1", "Fourreau" + suffixe, [[0, 0, 0], [-1.8 * k, -.6 * k, 1.8 * k], [-3.8 * k, -1.2 * k, 3.8 * k]], (.35, .5), feu(3.0 * k), VOILE, rate=6, z=.4 * k, quand=marche((FORME - .1, FORME + .3), (RETOUR - .05, RETOUR + .2)), **FLAMME)
    effet("Clic" + suffixe, "EclatDiamant1", "Fourreau" + suffixe, [[0, 0, 0]], .30, [[0, .5 * k], [.2, 5.0 * k], [1, 0]], PLEIN, CLAIR, 1.9, .9, 2.0, rot=[12, 12], quand=salve((CLIC, 1)))
fourreau("", 1), fourreau("J", .42)
effet("Faille", "FailleAmes1", "Fente", [[0, 0, 0]], 1.20, [[0, 10], [1, 10]], [[0, 0], [.97, 0], [1, 1]], br=1.15, le=.08, z=-1.0, grille=4, rot=[-16, -16], quand=salve((CLIC + .02, 1)))
effet("FailleOnde", "OndeJade1", "Fente", [[0, 0, 0]], .5, [[0, 1.0], [.35, 7.4], [1, 10]], [[0, 0], [.45, .35], [1, 1]], VIF, 1.4, .5, -1.4, rot=[-180, 180], quand=salve((CLIC + .02, 1), (CLIC + 1.02, 1)))
effet("Coupes", "TraitCoupe1", "Fente", [[-6.0, 2.4, 0], [-2.5, -.4, 0], [2.5, .6, 0], [6.0, -2.4, 0]], (.13, .20), [[0, 1.2], [.25, 5.6, 2.2], [1, 6.4, 2.2]], [[0, 0], [.6, 0], [1, 1]], br=1.6, le=.6, z=.8, rate=10, rot=[-65, 65], quand=marche((CLIC + .10, CLIC + .92)))
effet("FailleEclats", "EclatSpectre1", "Fente", [[-4.0, 0, 0], [0, 0, 0], [4.0, 0, 0]], (.8, 1.3), [[0, .3], [.1, .85, .3], [.85, .7, .24], [1, 0]], PLEIN, ("ffffff", "d0b8ff"), 1.2, .2, .4, rs=[-420, 420], vit=[8, 22], etal=180, acc=-20, quand=salve((CLIC + .08, 5)), **ECLAT)
effet("SolFend", "FissureSpectre1", "Sol", [[0, .17, 0]], 1.5, [[0, 2.0], [.06, 7.6], [1, 7.9]], [[0, 0], [.6, .1], [1, 1]], br=1.4, le=.3, z=.15, pose="sol", rot=[-180, 180], quand=salve((CLIC, 1)))

# 7. le géant se dissout et rentre dans l'aura
effet("Rentre", "FlammeSpectre1", "Dos", [[-1.6, 0, 0], [1.6, 0, 0], [0, -1.8, 0]], (.5, .75), feu(3.6), VOILE, rate=7, z=.4, vit=[1, 3], quand=marche((RETOUR, RETOUR + .6)), **FLAMME)
effet("RentreFumee", "FumeeSpectre1", "Dos", [[0, 1.2, 0], [0, -1.4, 0]], (.6, .9), [[0, 1.2], [.3, 3.4], [1, 2.2]], [[0, .4], [.4, .2], [1, 1]], rate=6, z=.2, quand=marche((RETOUR, RETOUR + .6)), **FUMEE)

for c in C:
    for n in ("taille", "transp"):
        assert len(c[n]) <= 20 and c[n][0][0] == 0 and c[n][-1][0] == 1 and all(a[0] < b[0] for a, b in zip(c[n], c[n][1:])), (c["nom"], n, c[n])
    assert max(q[1] for q in c["taille"]) <= 10 and c["vie"][1] <= 20, c["nom"]
open(f"{ICI}/fiches/L5_emote.json", "w", encoding="utf-8", newline="\n").write('{"nom": "L5 Samouraï des âmes, emote", "couches": [\n ' + ",\n ".join(json.dumps(c, ensure_ascii=False) for c in C) + "\n]}\n")

# combien de particules à la fois, au plus fort
plein = lambda t: sum(len(c["points"]) * (sum(n for q, n in c["quand"].get("salves", ()) if 0 <= t - q < c["vie"][1]) + sum(max(0, min(t, b) - max(a, t - c["vie"][1])) * c["rate"] for a, b in c["quand"].get("marches", ()))) for c in C)
pic = max((plein(i / 20), i / 20) for i in range(370))
print(len(C), "effets, au plus", round(pic[0]), "particules à", pic[1], "s")
