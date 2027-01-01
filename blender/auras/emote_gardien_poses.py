"""Emote de l'aura légendaire « Le Gardien recollé » : les poses du personnage et la fiche des effets, sur les mêmes temps.
Il serre les poings, le gardien surgit géant et roue de coups le vide ; l'air se fêle puis vole en éclats ; il ferme le poing, les morceaux
se ressoudent en une épée colossale, plantée au sol ; bras croisés, il attend ; puis il tranche l'air et la lame se brise.
Écrit fiches/emote_gardien_brise.json (0 à BOUCLE), _garde.json (boucle de 5 s), _tranche.json (après DEPART) et fiches/L4_emote.json.
Usage : python emote_gardien_poses.py   Mêmes temps que anim_emote_gardien.luau (vérifiés ici)."""
import json
import math
import os
import re

ICI = os.path.dirname(os.path.abspath(__file__))
T = dict(SURGIT=.85, RAFALE=1.7, BRISE=3.45, POING=4.95, PLANTE=6.25, BOUCLE=7.0, DEPART=12.0, TRANCHE=13.0, RETOUR=13.5, DUREE=15.3)
lua = open(f"{ICI}/anim_emote_gardien.luau", encoding="utf-8").read()
for nom, v in T.items():
    assert float(re.search(rf"local {nom} = ([\d.]+)", lua)[1]) == v, f"{nom} : pas le même temps que dans anim_emote_gardien.luau"
globals().update(T)

# ---------------------------------------------------------------- poses
R = lambda *q: {"rotation": list(q)}
CHEVILLE = -2.93
def debout(plie=0, pied=.52, tour=0, dehors=0):
    """dehors : genoux écartés (> 0) ou rentrés (< 0) ; le tibia se plie à l'opposé."""
    h = lambda c, z: {"aimAt": [c * pied, CHEVILLE, z], **({"bendToward": [-c * dehors, 0, -1]} if dehors else {})}
    return {"Root": {"position": [0, -plie, 0], "rotation": [0, tour, 0]}, "LeftHip": h(-1, -.10), "RightHip": h(1, .14)}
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
    open(f"{ICI}/fiches/emote_gardien_{fichier}.json", "w", encoding="utf-8", newline="\n").write(
        '{"name": "%s", "rig": "R15", "loop": %s, "priority": "Action", "easing": {"style": "CubicV2", "direction": "InOut"}, "keyframes": [\n %s\n]}\n' % (nom, str(boucle).lower(), lignes))

VITE, SEC = ("CubicV2", "In"), ("CubicV2", "Out")
POINGS_BAS = fond(bras(1, (.42, -1, .10), 34, (.2, .1, 1)), bras(-1, (.42, -1, .10), 34, (.2, .1, 1)))
GARDE = fond(debout(.62, .92, tour=-38, dehors=.7), bras(-1, (.30, -.10, 1), 40, (.4, .3, 1)), bras(1, (.50, -.70, -.75), 112, (0, .3, 1)))  # poing droit armé à la hanche
def croise(souffle=0.0, tete=0.0, menton=-8):
    """Bras croisés, pieds écartés, le regard par en dessous."""
    return fond(debout(.06 + .02 * souffle, .78), bras(1, (-.12, -.66, .74), 84, (-1, .02, .02)), bras(-1, (-.12, -.92, .40), 84, (-1, .10, .10)), {"Waist": R(4 + 2.5 * souffle, 0, 0), "Neck": R(menton, tete, 0)})
brise = [
    cle(0, NEUTRE, debout()),
    # il se ramasse, poings serrés, tête basse
    cle(.55, debout(.55, .80, dehors=.6), bras(1, (.34, -.80, .55), 92, (.1, .5, 1)), bras(-1, (.34, -.80, .55), 92, (.1, .5, 1)), {"Waist": R(-34, 0, 0), "Neck": R(-26, 0, 0)}, name="Ramasse"),
    cle(SURGIT - .06, debout(.62, .80, dehors=.6), {"Waist": R(-38, 0, 0), "Neck": R(-28, 0, 0)}),
    cle(SURGIT + .08, debout(.34, .92, dehors=.7), bras(1, (.72, -.80, -.32), 36, (.2, .3, 1)), bras(-1, (.72, -.80, -.32), 36, (.2, .3, 1)), {"Waist": R(16, 0, 0), "Neck": R(20, 0, 0)}, style=SEC, name="Surgit", markers=[{"name": "Surgit"}]),
    cle(RAFALE - .34, debout(.38, .92, dehors=.7), bras(1, (.70, -.84, -.28), 40, (.2, .3, 1)), bras(-1, (.70, -.84, -.28), 40, (.2, .3, 1)), {"Waist": R(12, 0, 0), "Neck": R(-4, 0, 0)}),
    cle(RAFALE - .04, GARDE, {"Waist": R(-8, -14, 0), "Neck": R(-4, 46, 0)}, style=SEC, name="Garde"),
]
for i in range(5):  # la rafale le secoue
    brise.append(cle(RAFALE + .15 + .25 * i, {"Waist": R(-8 - 3 * (i % 2), -14 - 5 * (i % 2), 0), "Neck": R(-4, 46, 0)}))
brise += [
    cle(BRISE - .16, GARDE, debout(.72, .92, tour=-38, dehors=.7), {"Waist": R(-4, -32, 0), "Neck": R(-4, 60, 0)}, name="Arme"),
    cle(BRISE, debout(.66, .98, tour=26, dehors=.7), bras(1, (.02, .02, 1), 3, (0, 1, 0)), bras(-1, (.55, -.65, -.80), 110, (0, .3, 1)), {"Waist": R(-10, 26, 0), "Neck": R(-2, -46, 0)}, style=VITE, name="Brise", markers=[{"name": "Brise"}]),
    cle(BRISE + .55, debout(.68, .98, tour=26, dehors=.7), bras(1, (.02, .00, 1), 4, (0, 1, 0)), {"Waist": R(-11, 27, 0), "Neck": R(-2, -46, 0)}),
    # il se relève lentement au milieu des éclats, la main ouverte
    cle(POING - .45, debout(.05, .74), bras(1, (.62, -.30, .74), 58, (.1, 1, .3), 24), bras(-1, (.34, -1, .02), 20), {"Waist": R(2, -8, 0), "Neck": R(-6, 6, 0)}, name="Ouvre"),
    cle(POING - .08, debout(.03, .74), bras(1, (.64, -.24, .74), 52, (.1, 1, .3), 30)),
    # le poing se ferme et monte d'un coup
    cle(POING + .06, debout(.12, .74, dehors=.3), bras(1, (.52, -.42, .62), 112, (.1, 1, .2)), {"Waist": R(-6, -12, 0), "Neck": R(-10, 4, 0)}, style=SEC, name="Ferme", markers=[{"name": "Ferme"}]),
    cle(PLANTE - .40, debout(.02, .78), bras(1, (.34, 1, .18), 10, (.1, 1, .2)), {"Waist": R(8, 0, 0), "Neck": R(8, 0, 0)}, name="Leve"),
    cle(PLANTE, debout(.42, .84, dehors=.6), bras(1, (.70, -.90, .20), 14, (0, .2, 1)), bras(-1, (.50, -.90, .10), 34, (0, .2, 1)), {"Waist": R(-18, -6, 0), "Neck": R(-8, 0, 0)}, style=VITE, name="Plante", markers=[{"name": "Plante"}]),
    cle(PLANTE + .12, debout(.46, .84, dehors=.6), {"Waist": R(-20, -6, 0)}, style=SEC),
    cle(BOUCLE - .08, croise()), cle(BOUCLE, croise()),
]
ecrire("GardienBrise", "brise", brise, False)
ecrire("GardienGarde", "garde", [cle(0, croise()), cle(1.2, croise(1, 0, -10)), cle(2.4, croise(0, 16, -8)), cle(3.6, croise(1, 14, -4)), cle(5.0, croise())], True)
d = lambda t: t - DEPART
tranche = [
    cle(0, croise()),
    # le bras part loin à gauche, puis fauche jusqu'à droite
    cle(d(TRANCHE) - .14, debout(.40, .92, tour=34, dehors=.6), bras(1, (-.72, .06, .70), 62, (-.3, .6, .1)), bras(-1, (.60, -.70, -.45), 50, (0, .2, 1)), {"Waist": R(-10, 34, 0), "Neck": R(0, -46, 0)}, name="Arme"),
    cle(d(TRANCHE), {"RightShoulder": {"aim": [.15, .10, 1], "bendToward": [.2, 1, .1]}, "RightElbow": {"bend": 12}, "Waist": R(-10, 0, 0), "Neck": R(0, -10, 0)}, style=("Linear", "InOut")),
    cle(d(TRANCHE) + .10, debout(.50, .98, tour=-20, dehors=.6), bras(1, (1, .10, -.12), 4, (0, 1, .1)), bras(-1, (.70, -.60, .30), 60, (0, .3, 1)), {"Waist": R(-10, -36, 0), "Neck": R(-4, 34, 0)}, style=SEC, name="Tranche", markers=[{"name": "Tranche"}]),
    cle(d(RETOUR) + .25, debout(.48, .98, tour=-20, dehors=.6), bras(1, (1, .04, -.14), 6, (0, 1, .1)), {"Waist": R(-10, -37, 0), "Neck": R(-4, 34, 0)}),
    cle(d(RETOUR) + 1.05, debout(0), NEUTRE),
]
ecrire("GardienTranche", "tranche", tranche, False)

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
CLAIR, VIF, FUMEE = ("fff0f8", "ff2f92"), ("ff5aae", "7a1470"), ("f0fffd", "b4eef0")
ETINCELLE = [[0, 0], [.12, .40, .16], [1, 0]]
MORCEAU = dict(grille=4, hasard=True, rot=[-180, 180], libre=True)
ECLAT = dict(grille=2, hasard=True, rot=[-180, 180], libre=True)

# 1. il se ramasse, le sol se fend, le gardien surgit
v = RETOUR + .60 - .50
sol = suite(.50, v, (.50, 4.3), (SURGIT, 3.9), (SURGIT + .15, 7.8), (SURGIT + .45, 7.0), (BRISE, 7.0), (BRISE + .08, 8.2), (BRISE + .4, 7.0), (PLANTE, 7.0), (PLANTE + .10, 9.0), (PLANTE + .5, 8.2), (RETOUR, 8.2), (RETOUR + .6, 4.3))
effet("GrandBord", "CercleVitrailBord1", "Sol", [[0, .11, 0]], v, sol, [[0, 0], [.985, 0], [1, 1]], ("d8d0f0", "d8d0f0"), .95, .1, .09, pose="sol", rs=[-7.5, -7.5], quand=salve((.50, 1)))
effet("GrandCoeur", "CercleVitrailCoeur1", "Sol", [[0, .12, 0]], v, sol, [[0, 0], [.985, 0], [1, 1]], ("d8d0f0", "d8d0f0"), .95, .1, .10, pose="sol", rs=[30, 30], quand=salve((.50, 1)))
effet("SurgitFissure", "FissureRose1", "Sol", [[0, .15, 0]], 2.4, [[0, 1.0], [.05, 5.6], [1, 5.9]], [[0, 0], [.6, .1], [1, 1]], br=1.3, le=.3, z=.13, pose="sol", rot=[-180, 180], quand=salve((SURGIT, 1)))
effet("SurgitOnde", "OndeJade1", "Sol", [[0, .16, 0]], .5, [[0, .6], [.35, 6.4], [1, 9.6]], [[0, .05], [.45, .35], [1, 1]], VIF, 1.4, .5, .14, pose="sol", rot=[-180, 180], quand=salve((SURGIT, 1)))
effet("SurgitFumee", "FumeeAurore1", "Sol", rond(7, 1.7, 1.3), (.8, 1.3), [[0, .7], [.3, 2.4], [1, 3.4]], [[0, .1], [.4, .3], [1, 1]], FUMEE, 1.0, 0, -.2, grille=4, rot=[-180, 180], libre=True, quand=salve((SURGIT, 1)))
effet("SurgitArmes", "ArmesBrisees1", "Sol", rond(5, 1.8, .4), (.8, 1.2), [[0, .3], [.1, .80, .2], [.85, .72, .16], [1, 0]], PLEIN, br=1.35, z=.2, rs=[-420, 420], vit=[9, 17], etal=28, acc=-26, quand=salve((SURGIT, 2)), **MORCEAU)
effet("Nuage", "FumeeAurore1", "Rosace", [[-1.8, -4.2, .2], [1.8, -4.2, .2], [0, -4.8, .3]], (1.0, 1.5), [[0, .8], [.3, 2.5], [1, 3.4]], [[0, 1], [.16, .1], [.6, .25], [1, 1]], FUMEE, 1.0, 0, -.7, rate=2.6, grille=4, rot=[-180, 180], quand=marche((SURGIT, RETOUR)))

# 2. la rafale : l'air se fêle de plus en plus, chaque fêlure reste jusqu'au dernier coup
for k, (q, x, y, r) in enumerate(((1.78, -.9, .5, 2.2), (2.08, 1.1, -.5, 2.8), (2.38, -.6, -.9, 3.6), (2.68, .8, 1.0, 4.6), (2.98, 0, 0, 6.2))):
    v = BRISE - q
    effet(f"Felure{k + 1}", "VitreFelee1", "Vitre", [[x, y, -.05 * k]], v, [[0, r * .45], [round(.05 / v, 3), r], [1, r]], PLEIN, br=1.2, le=.25, z=.4, rot=[-180, 180], quand=salve((q, 1)))
effet("Coups", "EclatDiamant1", "Vitre", [[-.7, .4, 0], [.7, -.3, 0]], (.10, .16), [[0, .8], [.4, 2.3, .6], [1, 0]], PLEIN, CLAIR, 1.8, .9, 1.0, rate=5, rot=[-45, 45], quand=marche((RAFALE + .05, BRISE - .42)))
effet("CoupsEclats", "EclatsVitre1", "Vitre", [[0, 0, 0]], (.35, .6), [[0, .2], [.15, .34, .14], [1, 0]], PLEIN, br=1.5, z=.6, rate=16, rs=[-500, 500], vit=[7, 15], etal=180, acc=-14, quand=marche((RAFALE + .05, BRISE - .42)), **ECLAT)

# 3. le dernier coup : case de manga, la vitre éclate, tout s'arrête en l'air
effet("Impact", "MangaEclipse1", "Vitre", [[0, 0, 0]], .26, [[0, 4.0], [.22, 8.6], [1, 9.8]], [[0, 0], [.8, 0], [1, 1]], ("ffffff", "ffb0d6"), 1.1, 0, -1.2, rot=[-180, 180], quand=salve((BRISE, 1)))
effet("ImpactFelure", "VitreFelee1", "Vitre", [[0, 0, 0]], .42, [[0, 6.0], [.2, 9.0], [1, 9.8]], [[0, 0], [.45, 0], [1, 1]], br=1.4, le=.3, z=.8, rot=[-180, 180], quand=salve((BRISE, 1)))
effet("ImpactOnde", "OndeJade1", "Vitre", [[0, 0, 0]], .45, [[0, .8], [.35, 7.0], [1, 9.8]], [[0, 0], [.4, .25], [1, 1]], VIF, 1.4, .5, -.6, rot=[-180, 180], quand=salve((BRISE + .12, 1)))
gele = (POING - BRISE - .10, POING - BRISE + .12)
effet("Suspendus", "EclatsVitre1", "Vitre", [[0, -.4, .6]], gele, [[0, .2], [.05, .80, .42], [.90, .74, .40], [1, 0]], PLEIN, br=1.5, z=.5, rs=[-22, 22], vit=[12, 44], etal=180, drag=6, quand=salve((BRISE + .02, 22)), **ECLAT)
effet("ArmesSuspendues", "ArmesBrisees1", "Vitre", [[0, -.8, .8]], gele, [[0, .2], [.05, .95, .2], [.90, .9, .2], [1, 0]], PLEIN, br=1.35, z=.4, rs=[-18, 18], vit=[16, 38], etal=180, drag=6, quand=salve((BRISE + .02, 10)), **MORCEAU)

# 4. le poing se ferme : l'épée se ressoude morceau par morceau, puis se plante
effet("Ferme", "EclatDiamant1", "MainD", [[0, .15, 0]], .30, [[0, .4], [.22, 2.4], [1, 0]], PLEIN, CLAIR, 1.8, .9, 1.2, rot=[0, 0], quand=salve((POING, 1)))
effet("Soude", "EclatDiamant1", "Lame", [[0, 0, -.3]], .22, [[0, 1.0], [.25, 3.2, .6], [1, 0]], PLEIN, CLAIR, 1.8, .9, 1.0, rot=[-30, 30], quand=salve(*[(round(POING + .12 * i, 2), 1) for i in range(1, 7)]))
effet("SoudeEtincelles", "EclatDiamant1", "Lame", [[0, 2.2, 0], [0, -1.8, 0]], (.35, .7), ETINCELLE, PLEIN, CLAIR, 1.8, .9, .6, rot=[0, 0], vit=[4, 11], etal=180, acc=-16, drag=1, libre=True, quand=salve(*[(round(POING + .12 * i, 2), 2) for i in range(1, 7)]))
effet("Brandie", "OndeJade1", "Lame", [[0, 0, .2]], .45, [[0, 1.0], [.35, 5.4], [1, 7.6]], [[0, .05], [.45, .3], [1, 1]], VIF, 1.4, .5, -.4, rot=[-180, 180], quand=salve((POING + .74, 1)))
effet("PlanteEclair", "MangaEclipse1", "Pointe", [[0, .7, 0]], .16, [[0, 2.0], [.3, 5.0], [1, 5.6]], [[0, 0], [.6, .1], [1, 1]], ("ffffff", "ffb0d6"), 1.1, 0, -1.0, rot=[-180, 180], quand=salve((PLANTE, 1)))
effet("PlanteFissure", "FissureRose1", "Pointe", [[0, .17, 0]], RETOUR - PLANTE, [[0, 1.0], [.012, 4.8], [1, 5.0]], [[0, 0], [.85, .05], [1, 1]], br=1.35, le=.3, z=.15, pose="sol", rot=[-180, 180], quand=salve((PLANTE, 1)))
effet("PlanteOnde", "OndeJade1", "Pointe", [[0, .18, 0]], .55, [[0, .6], [.35, 6.6], [1, 9.8]], [[0, 0], [.45, .3], [1, 1]], VIF, 1.4, .5, .16, pose="sol", rot=[-180, 180], quand=salve((PLANTE, 1), (PLANTE + .10, 1)))
effet("PlanteFumee", "FumeeAurore1", "Pointe", rond(5, 1.2, 1.1), (.8, 1.3), [[0, .7], [.3, 2.2], [1, 3.1]], [[0, .1], [.4, .3], [1, 1]], FUMEE, 1.0, 0, -.1, grille=4, rot=[-180, 180], libre=True, quand=salve((PLANTE, 1)))
effet("PlanteEclats", "ArmesBrisees1", "Pointe", [[0, .4, 0]], (.7, 1.2), [[0, .2], [.1, .62, .2], [.85, .55, .16], [1, 0]], PLEIN, br=1.35, z=.3, rs=[-500, 500], vit=[9, 18], etal=55, acc=-28, quand=salve((PLANTE, 9)), **MORCEAU)

# 5. bras croisés : braises et débris montent, la lame luit
effet("Braises", "EclatDiamant1", "Sol", rond(5, 3.0, .2), (1.3, 2.2), [[0, 0], [.2, .22, .10], [1, 0]], PLEIN, CLAIR, 1.7, .9, .1, rate=1.7, vit=[1.5, 4.5], etal=20, drag=.4, libre=True, quand=marche((POING, TRANCHE)))
effet("Debris", "ArmesBrisees1", "Sol", rond(4, 3.1, .3, .5), (2.2, 3.0), [[0, 0], [.12, .85, .2], [.85, .76, .18], [1, 0]], PLEIN, br=1.35, z=0, rate=.55, rs=[-45, 45], vit=[1.0, 2.4], etal=10, quand=marche((PLANTE + .3, DEPART)), **MORCEAU)
effet("LueurLame", "EclatDiamant1", "Lame", [[0, 2.4, -.3], [.1, .2, -.3], [0, -1.6, -.3]], (.5, .8), [[0, 0], [.4, .95, .3], [1, 0]], PLEIN, CLAIR, 1.6, .9, .6, rate=.5, rot=[-20, 20], quand=marche((PLANTE + .2, DEPART + .2)))

# 6. il tranche l'air : la lame se brise en bout de course, le gardien rentre
effet("Fauche", "CoupeArc1", "Corps", [[0, 3.0, -1.4]], .42, [[0, 6.6], [.25, 8.6], [1, 9.2]], [[0, 0], [.75, 0], [1, 1]], br=1.25, z=2.0, grille=2, rot=[-8, -8], quand=salve((TRANCHE - .02, 1)))
effet("FaucheEclair", "MangaEclipse1", "Corps", [[0, 2.4, 0]], .22, [[0, 4.0], [.25, 8.4], [1, 9.4]], [[0, 0], [.7, 0], [1, 1]], ("ffffff", "ffb0d6"), 1.1, 0, -3.2, rot=[-180, 180], quand=salve((TRANCHE, 1)))
effet("LameBrisee", "EclatsVitre1", "Lame", [[0, 2.0, 0], [0, -2.0, 0]], (.6, 1.0), [[0, .2], [.1, .60, .26], [.85, .5, .2], [1, 0]], PLEIN, br=1.5, z=.4, rs=[-420, 420], vit=[4, 13], etal=180, acc=-18, quand=salve((TRANCHE + .22, 8)), **ECLAT)
effet("LameOnde", "OndeJade1", "Lame", [[0, 0, 0]], .42, [[0, .6], [.35, 4.6], [1, 6.6]], [[0, 0], [.4, .25], [1, 1]], VIF, 1.4, .5, .2, rot=[-180, 180], quand=salve((TRANCHE + .22, 1)))
effet("Rentre", "FumeeAurore1", "Rosace", [[0, -1.6, 0], [0, -3.2, 0]], (.5, .8), [[0, .8], [.3, 2.4], [1, 1.4]], [[0, .3], [.4, .2], [1, 1]], FUMEE, 1.0, 0, -.2, rate=9, grille=4, rot=[-180, 180], libre=True, quand=marche((RETOUR, RETOUR + .7)))

for c in C:
    for n in ("taille", "transp"):
        assert len(c[n]) <= 20 and c[n][0][0] == 0 and c[n][-1][0] == 1 and all(a[0] < b[0] for a, b in zip(c[n], c[n][1:])), (c["nom"], n, c[n])
    assert max(q[1] for q in c["taille"]) <= 10 and c["vie"][1] <= 20, c["nom"]
open(f"{ICI}/fiches/L4_emote.json", "w", encoding="utf-8", newline="\n").write('{"nom": "L4 Le Gardien recollé, emote", "couches": [\n ' + ",\n ".join(json.dumps(c, ensure_ascii=False) for c in C) + "\n]}\n")

# combien de particules à la fois, au plus fort
plein = lambda t: sum(len(c["points"]) * (sum(n for q, n in c["quand"].get("salves", ()) if 0 <= t - q < c["vie"][1]) + sum(max(0, min(t, b) - max(a, t - c["vie"][1])) * c["rate"] for a, b in c["quand"].get("marches", ()))) for c in C)
pic = max((plein(i / 20), i / 20) for i in range(320))
print(len(C), "effets, au plus", round(pic[0]), "particules à", pic[1], "s")
