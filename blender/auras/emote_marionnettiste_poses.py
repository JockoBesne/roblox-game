"""Emote de l'aura légendaire « Le Marionnettiste » : les poses du personnage et la fiche des effets, sur les mêmes temps.
Il s'éteint comme un pantin ; les deux mains le soulèvent, le font danser et saluer de force. Il relève la tête, coupe tous ses fils
d'un geste, retombe sur ses pieds. Alors ce sont ses mains à lui qui lancent des fils : les géantes tombent à genoux et s'inclinent,
il les fait jouer comme des pantins, puis ferme le poing et elles se ferment avec lui.
Écrit fiches/emote_marionnettiste_danse.json (0 à BOUCLE), _regne.json (boucle de 5 s), _ferme.json (après DEPART) et fiches/L3_emote.json.
Usage : python emote_marionnettiste_poses.py   Mêmes temps que anim_emote_marionnettiste.luau (vérifiés ici)."""
import json
import math
import os
import re

ICI = os.path.dirname(os.path.abspath(__file__))
T = dict(LEVER=.10, SOULEVE=.95, DANSE=1.65, SALUE=3.17, TENSION=3.75, COUPE=5.0, POSE=5.45, PREND=6.25, PLANTE=7.0, SALUT=7.5, BOUCLE=8.0, DEPART=13.0, FERME=13.75, RETOUR=14.15, DUREE=15.9)
lua = open(f"{ICI}/anim_emote_marionnettiste.luau", encoding="utf-8").read()
for nom, v in T.items():
    assert float(re.search(rf"local {nom} = ([\d.]+)", lua)[1]) == v, f"{nom} : pas le même temps que dans anim_emote_marionnettiste.luau"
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
    open(f"{ICI}/fiches/emote_marionnettiste_{fichier}.json", "w", encoding="utf-8", newline="\n").write(
        '{"name": "%s", "rig": "R15", "loop": %s, "priority": "Action", "easing": {"style": "CubicV2", "direction": "InOut"}, "keyframes": [\n %s\n]}\n' % (nom, str(boucle).lower(), lignes))

VITE, SEC = ("CubicV2", "In"), ("CubicV2", "Out")
MOU = (0, -1, 0)  # l'avant-bras pend
# figures du pantin : le fil du poignet tire, tout le reste pend
def figure(n, y, bas=0.0):
    """bas : 0 à l'arrivée du coup, 1 juste avant le suivant (le poids retombe un peu)."""
    y, m = y - .13 * bas, 8 * bas
    if n == "etoile":  # bras à l'horizontale, avant-bras pendants, genoux écartés
        return fond(corps(y, (-6, 0, 0), (-16, 0, 20)), bras(1, (1, .14 - .12 * bas, .08), 92, MOU), bras(-1, (1, .14 - .12 * bas, .08), 92, MOU),
                    jambe(1, (.72, -.62, .34), 84 - m, -26, (.2, -.4, -1)), jambe(-1, (.72, -.62, .34), 84 - m, -26, (.2, -.4, -1)))
    if n == "saut":  # tiré par les deux poignets, genoux qui remontent
        return fond(corps(y, (6, 0, 0), (-30, 0, -14)), bras(1, (.62, .92 - .1 * bas, .12), 26, (1, .2, .2), 55), bras(-1, (.62, .92 - .1 * bas, .12), 26, (1, .2, .2), 55),
                    jambe(1, (.50, -.45, .80), 98 - m, -30, (.2, -1, -.4)), jambe(-1, (.50, -.45, .80), 98 - m, -30, (.2, -1, -.4)))
    c = 1 if n == "droite" else -1  # un bras et un genou tirés en l'air, l'autre côté pend
    return fond(corps(y, (-4, 0, c * 7), (-14, c * 14, c * -24), (0, c * -10, c * 7)), bras(c, (.52, 1 - .1 * bas, .20), 34, (1, .3, .2), 60), bras(-c, (.92, -.34 - .1 * bas, .10), 74, MOU),
                jambe(c, (.34, -.18 - .1 * bas, 1), 92 - m, -34), jambe(-c, (.16, -1, -.10), 20, -38))
def coup(t, n, y, tient=.38):
    return [cle(t + .11, figure(n, y), style=SEC), cle(t + tient - .03, figure(n, y, 1))]
SALUE_POSE = fond(corps(.18, (-58, 0, 0), (-20, 0, 0)), bras(1, (.05, -.55, .85), 96, (-1, .1, .1)), bras(-1, (.62, .05, -.85), 24, (0, 1, 0)), jambe(1, (.06, -1, .16), 10, -24), jambe(-1, (.14, -1, -.30), 34, -30))
def ecartele(y, tete, tremble=0):
    k = tremble
    return fond(corps(y, (5, 0, 0), (tete, 0, 0), (0, 0, 1.5 * k)), bras(1, (1, .62 + .03 * k, 0), 6, (0, 1, .2), 40), bras(-1, (1, .62 - .03 * k, 0), 6, (0, 1, .2), 40), jambe(1, (.42, -1, .04 * k), 8, -36), jambe(-1, (.42, -1, -.04 * k), 8, -36))
MOLLE = fond(bras(1, (.10, -1, .30), 14), bras(-1, (.10, -1, .30), 14))
danse = [
    cle(0, NEUTRE, debout()),
    # il s'éteint : la tête tombe, les genoux rentrent
    cle(.34, debout(.44, dehors=-.5), MOLLE, {"Waist": R(-30, 0, 4), "Neck": R(-40, 0, 10)}, style=VITE, name="Eteint"),
    cle(.52, debout(.36, dehors=-.5), {"Waist": R(-26, 0, 3), "Neck": R(-36, 0, 6)}, style=SEC),
    cle(SOULEVE - .05, debout(.39, dehors=-.5), MOLLE, {"Waist": R(-28, 0, 3), "Neck": R(-40, 0, 8)}),
    # les fils tirent d'un coup : il décolle par les poignets
    cle(SOULEVE + .13, corps(.35, (-12, 0, 0), (-46, 0, 4)), bras(1, (.62, .80, .16), 40, (1, .3, .2), 60), bras(-1, (.62, .80, .16), 40, (1, .3, .2), 60), jambe(1, (.12, -1, -.16), 26, -42), jambe(-1, (.12, -1, -.24), 36, -42), style=SEC, name="Souleve", markers=[{"name": "Souleve"}]),
    cle(SOULEVE + .34, corps(1.25, (4, 0, 0), (-30, 0, -10), (5, 0, 0)), bras(1, (.58, .92, .14), 26, (1, .3, .2), 60), bras(-1, (.58, .92, .14), 26, (1, .3, .2), 60), jambe(1, (.14, -1, .26), 14, -40), jambe(-1, (.14, -1, .16), 22, -40)),
    cle(DANSE - .02, corps(1.02, (-4, 0, 0), (-40, 0, 8), (-3, 0, 3)), bras(1, (.62, .84, .14), 34, (1, .3, .2), 60), bras(-1, (.62, .84, .14), 34, (1, .3, .2), 60), jambe(1, (.12, -1, -.10), 18, -40), jambe(-1, (.12, -1, .02), 24, -40)),
    *coup(DANSE, "etoile", 1.05), *coup(DANSE + .38, "droite", 1.22), *coup(DANSE + .76, "gauche", 1.05), *coup(DANSE + 1.14, "saut", 1.45),
    # le salut forcé
    cle(SALUE + .15, SALUE_POSE, style=SEC, name="SalutForce"),
    cle(TENSION - .03, SALUE_POSE, corps(.10, (-62, 0, 0), (-26, 0, 0))),
    # écartelé ; il relève la tête, puis arme son geste
    cle(TENSION + .13, ecartele(1.45, -44), style=SEC, name="Tension"),
    cle(TENSION + .30, ecartele(1.34, -42, 1)), cle(TENSION + .44, ecartele(1.36, -40, -1)), cle(TENSION + .58, ecartele(1.34, -30, 1)),
    cle(TENSION + .86, ecartele(1.36, 8), name="Regard"),
    cle(COUPE - .10, corps(1.30, (-8, 34, 0), (4, -26, 0)), bras(1, (-.62, .10, .80), 72, (.2, 1, .2)), bras(-1, (.85, -.10, -.55), 40, (0, 1, 0)), jambe(1, (.12, -.62, .60), 78), jambe(-1, (.16, -1, -.20), 36), name="Arme"),
    # un seul geste, du bas à gauche jusqu'en haut à droite
    cle(COUPE - .035, {"RightShoulder": {"aim": [-.05, .55, 1], "bendToward": [.2, 1, .1]}, "RightElbow": {"bend": 24}, "Waist": R(0, 8, 0)}, style=("Linear", "InOut")),
    cle(COUPE + .05, corps(1.42, (8, -12, 6), (4, 10, 0)), bras(1, (.86, .92, .42), 3, (0, 1, .2)), bras(-1, (.80, -.55, -.20), 30, (0, 1, 0)), jambe(1, (.34, -1, -.10), 22), jambe(-1, (.30, -.80, .40), 58), style=SEC, name="Coupe", markers=[{"name": "Coupe"}]),
    cle(COUPE + .20, corps(1.36, (8, -16, 7), (4, 14, 0)), bras(1, (.96, .92, .34), 3, (0, 1, .2)), jambe(1, (.34, -1, -.06), 26), jambe(-1, (.30, -.80, .36), 60)),
    # il retombe sur ses pieds
    cle(POSE, debout(.78, .78, dehors=.7), bras(1, (.78, -.52, -.42), 24, (0, 1, 0)), bras(-1, (.78, -.52, -.42), 24, (0, 1, 0)), {"Waist": R(-22, -6, 0), "Neck": R(-14, 0, 0)}, style=VITE, name="Pose", markers=[{"name": "Pose"}]),
    cle(POSE + .09, debout(.86, .78, dehors=.7), {"Waist": R(-26, -6, 0)}, style=SEC),
    cle(POSE + .48, debout(.05, .64), bras(1, (.26, -1, -.02), 16), bras(-1, (.26, -1, -.02), 16), {"Waist": R(0, 0, 0), "Neck": R(-16, 0, 0)}),
    cle(PREND - .10, debout(.10, .64), bras(1, (.40, -.85, .35), 70, (.4, 1, .4)), bras(-1, (.40, -.85, .35), 70, (.4, 1, .4)), {"Waist": R(-6, 0, 0), "Neck": R(14, 0, 0)}, name="Regarde"),
    # à lui de tenir les fils
    cle(PREND + .08, debout(0, .64), bras(1, (.62, .95, .30), 8, (0, 1, .3), -20), bras(-1, (.62, .95, .30), 8, (0, 1, .3), -20), {"Waist": R(10, 0, 0), "Neck": R(20, 0, 0)}, style=SEC, name="Prend", markers=[{"name": "Prend"}]),
    cle(PREND + .30, debout(.03, .64), bras(1, (.60, .92, .28), 14, (0, 1, .3), -20), bras(-1, (.60, .92, .28), 14, (0, 1, .3), -20), {"Waist": R(9, 0, 0), "Neck": R(20, 0, 0)}),
    cle(PLANTE - .02, debout(.34, .70, dehors=.5), bras(1, (.92, -.62, .34), 26, (0, 1, .2)), bras(-1, (.92, -.62, .34), 26, (0, 1, .2)), {"Waist": R(-16, 0, 0), "Neck": R(4, 0, 0)}, style=VITE, name="Plante", markers=[{"name": "Plante"}]),
    cle(PLANTE + .10, debout(.38, .70, dehors=.5), {"Waist": R(-18, 0, 0)}, style=SEC),
]
def regne(d, g, tete=0.0):
    """Droit, il tient ses deux pantins. d, g : hauteur de chaque main (0 basse : la géante s'incline ; 1 haute : elle se dresse)."""
    def main(c, h):
        return bras(c, (.46 + .22 * h, -.86 + 1.20 * h, .22 + .34 * h), 72 - 24 * h, (.25, .15 + .85 * h, 1 - .5 * h), -24 + 10 * h)
    return fond(debout(0, .62, tour=0), main(1, d), main(-1, g), {"Waist": R(5 + 2 * abs(d - g), 5 * (g - d), 0), "Neck": R(6, -22 * tete, 0)})
danse += [
    cle(SALUT - .12, regne(.50, .50), name="Dresse"),
    cle(SALUT + .16, regne(0, 0), name="Salut", markers=[{"name": "Salut"}]),
    cle(BOUCLE, regne(0, 0)),
]
ecrire("PantinDanse", "danse", danse, False)

boucle = [cle(0, regne(0, 0)), cle(.45, regne(.02, 0)), cle(1.15, regne(.95, 0, 1)), cle(1.45, regne(.80, .04, 1)), cle(2.10, regne(.12, .55, 0)), cle(2.65, regne(0, 1.0, -1)), cle(2.95, regne(.04, .85, -1)),
          cle(3.65, regne(.62, .62, 0)), cle(3.95, regne(.58, .58, 0)), cle(4.35, regne(0, 0)), cle(5.0, regne(0, 0))]
ecrire("PantinRegne", "regne", boucle, True)

d = lambda t: t - DEPART
ferme = [
    cle(0, regne(0, 0)),
    # il lève la main droite ouverte devant lui ; les deux géantes se dressent
    cle(.48, debout(0, .62), bras(1, (.34, .06, 1), 46, (.3, 1, .2), 34), bras(-1, (.42, -.95, -.12), 34, (-.6, .2, .6)), {"Waist": R(3, -8, 0), "Neck": R(2, -8, 0)}, name="Ouvre"),
    cle(d(FERME) - .06, debout(0, .62), bras(1, (.34, .12, 1), 40, (.3, 1, .2), 38), bras(-1, (.42, -.95, -.12), 34, (-.6, .2, .6)), {"Waist": R(5, -8, 0), "Neck": R(6, -8, 0)}),
    cle(d(FERME) + .04, debout(.06, .62), bras(1, (.40, -.30, .92), 98, (.2, 1, .1)), bras(-1, (.42, -.95, -.12), 40, (-.6, .2, .6)), {"Waist": R(-7, -12, 0), "Neck": R(-6, -6, 0)}, style=SEC, name="Ferme", markers=[{"name": "Ferme"}]),
    cle(d(RETOUR), debout(.04, .62), bras(1, (.40, -.36, .90), 100, (.2, 1, .1)), bras(-1, (.42, -.95, -.12), 38, (-.6, .2, .6)), {"Waist": R(-5, -12, 0), "Neck": R(-2, -4, 0)}),
    cle(d(RETOUR) + .55, debout(0), NEUTRE),
]
ecrire("PantinFerme", "ferme", ferme, False)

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
CLAIR, VIF, FUMEE = ("fff2f9", "ff5aa8"), ("ff7ab8", "c01468"), ("ffffff", "b8a0b0")
BRAS, POINGS = ("BrasD", "BrasG"), ("PoingD", "PoingG")
GEANTES = [[4.0, .12, -.45], [-4.0, .12, -.45]]  # pied des deux mains plantées
ETINCELLE = [[0, 0], [.12, .40, .16], [1, 0]]

# 1. le cercle de l'aura grandit et devient une scène ; un projecteur s'allume au-dessus de lui
v = RETOUR + .25 - LEVER
scene = suite(LEVER, v, (LEVER, 4.3), (.9, 8.1), (1.2, 7.6), (COUPE, 7.6), (COUPE + .08, 8.3), (COUPE + .4, 7.6), (PLANTE, 7.6), (PLANTE + .08, 8.3), (PLANTE + .4, 7.6), (FERME, 7.6), (RETOUR + .25, 4.3))
effet("SceneBord", "CercleTheatreBord1", "Sol", [[0, .11, 0]], v, scene, [[0, 0], [.985, 0], [1, 1]], br=1.1, z=.09, pose="sol", rs=[-7.5, -7.5], quand=salve((LEVER, 1)))
effet("SceneCoeur", "CercleTheatreCoeur1", "Sol", [[0, .12, 0]], v, scene, [[0, 0], [.985, 0], [1, 1]], br=1.1, z=.10, pose="sol", rs=[30, 30], quand=salve((LEVER, 1)))
def projecteur(nom, de, a, c, force, large=1.0, clignote=True, le=.55):
    """Allumage qui hésite, comme une vieille lampe ; extinction nette."""
    v = a - de
    allume = [(de, 1), (de + .04, force), (de + .10, 1), (de + .16, 1), (de + .20, force), (a - .03, force), (a, 1)] if clignote else [(de, 1), (de + .10, force), (a - .3, force), (a, 1)]
    effet(nom, "Projecteur1", "Sol", [[0, 7.35, .6]], v, [[0, 7.6 * large], [1, 7.6 * large]], suite(de, v, *allume), c, 1.0, le, -1.9, pose="debout", quand=salve((de, 1)))
    effet(nom + "Sol", "Poursuite1", "Sol", [[0, .14, 0]], v, [[0, 3.5 * large], [1, 3.5 * large]], suite(de, v, *allume), c, 1.0, le * .9, .12, pose="sol", quand=salve((de, 1)))
projecteur("Lampe", .30, COUPE, ("fff0f8", "ffe0f0"), .30)
projecteur("LampeRose", POSE + .30, RETOUR + .1, ("ff6fb4", "ff3d94"), .34, .86, le=.2)
effet("PoussiereLampe", "EclatDiamant1", "Sol", [[-.9, 3.0, .4], [1.0, 5.2, .2], [.1, 1.4, -.8]], (1.6, 2.6), [[0, 0], [.3, .11, .05], [1, 0]], [[0, .1], [1, .3]], CLAIR, 1.5, 1, 0, rate=1.6, vit=[.1, .45], etal=180, libre=True, quand=marche((.5, COUPE), (POSE + .4, FERME)))
effet("NuitBras", "FumeeTheatre1", BRAS, [[0, .1, 0]], (.9, 1.4), [[0, .5], [.3, 1.7], [1, 2.4]], [[0, 1], [.14, .1], [.6, .25], [1, 1]], FUMEE, 1.1, 0, -.1, rate=5, grille=4, rot=[-180, 180], vit=[.2, .7], etal=70, quand=marche((LEVER, PLANTE - .2)))
effet("Eteint", "FumeeTheatre1", "Sol", rond(6, 1.2, .3), (.7, 1.0), [[0, .6], [.3, 1.8], [1, 2.4]], [[0, .2], [.4, .35], [1, 1]], FUMEE, 1.1, 0, -.2, grille=4, rot=[-180, 180], libre=True, quand=salve((.34, 1)))

# 2. chaque coup de fil : une étincelle aux poignets
coups = [SOULEVE] + [round(DANSE + .38 * i, 2) for i in range(4)] + [SALUE, TENSION]
effet("Tire", "EclatDiamant1", POINGS, [[0, .1, 0]], .26, [[0, .3], [.25, 1.25, .2], [1, 0]], PLEIN, CLAIR, 1.9, 1, .6, rot=[0, 0], quand=salve(*[(q + .05, 1) for q in coups]))
effet("TirePoudre", "EclatDiamant1", POINGS, [[0, .1, 0]], (.35, .7), ETINCELLE, PLEIN, CLAIR, 1.8, 1, .4, rot=[0, 0], vit=[2, 6], etal=180, acc=-9, drag=1.5, libre=True, quand=salve(*[(q + .05, 4) for q in coups]))
effet("Craque", "EclatPorcelaine1", BRAS, [[0, 0, 0]], (.8, 1.2), [[0, 0], [.1, .30, .10], [.8, .24, .08], [1, 0]], PLEIN, br=1.15, z=.2, grille=2, hasard=True, rot=[-180, 180], rs=[-300, 300], vit=[1, 3.5], etal=80, acc=-14, libre=True, quand=salve((SOULEVE, 3), (TENSION, 4), (TENSION + .7, 2)))

# 3. la coupure : un seul geste, tout casse, la lampe s'éteint
effet("Eclat", "MangaEclipse1", "Corps", [[0, 1.3, 0]], .28, [[0, 3.4], [.22, 7.0], [1, 8.0]], [[0, 0], [.8, 0], [1, 1]], ("ffffff", "ffd0e6"), 1.1, 0, -1.5, rot=[-180, 180], quand=salve((COUPE, 1)))
effet("Geste", "CoupeArc1", "Corps", [[0, 1.75, -.3]], .46, [[0, 5.0], [.25, 6.0], [1, 6.5]], [[0, 0], [.75, 0], [1, 1]], br=1.2, le=0, z=2.2, grille=2, quand=salve((COUPE, 1)))
effet("CoupeOnde", "OndeJade1", "Corps", [[0, 1.6, 0]], .42, [[0, .8], [.35, 6.0], [1, 8.6]], [[0, 0], [.4, .25], [1, 1]], VIF, 1.5, .7, -.9, rot=[-180, 180], quand=salve((COUPE + .14, 1), (COUPE + .22, 1)))
effet("FilsCasses", "FilCoupe1", "Corps", [[-1.7, 2.0, 0], [-1.0, 1.4, .3], [-.3, 2.6, 0], [.4, 2.3, .3], [1.1, 1.5, 0], [1.8, 1.9, .2], [-.8, -1.0, -.3], [.8, -1.2, -.3]], (.8, 1.25), [[0, 1.25, .25], [1, 1.25, .25]], PLEIN, br=1.6, le=.5, z=.7, grille=4, rot=[-70, 70], rs=[-60, 60], vit=[1, 3.5], etal=100, acc=-7, libre=True, quand=salve((COUPE + .02, 1)))
effet("CoupeEtincelles", "EclatDiamant1", "Corps", [[0, 1.7, 0]], (.4, .95), [[0, 0], [.1, .46, .18], [1, 0]], [[0, 0], [.6, 0], [1, 1]], CLAIR, 1.9, 1, .8, rot=[0, 0], vit=[7, 19], etal=180, acc=-12, drag=1.5, libre=True, quand=salve((COUPE, 26)))
effet("CoupeCraque", "EclatPorcelaine1", ("MainD", "MainG"), [[0, 0, 0]], (.9, 1.4), [[0, .2], [.1, .42, .15], [.8, .34, .12], [1, 0]], PLEIN, br=1.15, z=.3, grille=2, hasard=True, rot=[-180, 180], rs=[-360, 360], vit=[4, 10], etal=180, acc=-20, libre=True, quand=salve((COUPE + .04, 8)))
effet("PoseOnde", "OndeJade1", "Sol", [[0, .16, 0]], .55, [[0, .6], [.35, 4.2], [1, 6.2]], [[0, .05], [.45, .3], [1, 1]], VIF, 1.4, .7, .14, pose="sol", rot=[-180, 180], quand=salve((POSE, 1), (POSE + .09, 1)))
effet("PoseFumee", "FumeeTheatre1", "Sol", rond(7, 1.3, 1.15), (.7, 1.1), [[0, .7], [.3, 2.0], [1, 2.8]], [[0, .1], [.4, .3], [1, 1]], FUMEE, 1.15, 0, -.2, grille=4, rot=[-180, 180], libre=True, quand=salve((POSE + .02, 1)))

# 4. à lui de tenir les fils : les géantes tombent et s'inclinent
effet("Prend", "EclatDiamant1", POINGS, [[0, .1, 0]], .40, [[0, .5], [.22, 2.7], [1, 0]], PLEIN, CLAIR, 2, 1, .8, rot=[0, 0], quand=salve((PREND, 1)))
effet("PrendOnde", "OndeJade1", POINGS, [[0, .1, 0]], .36, [[0, .2], [.4, 1.7], [1, 2.4]], [[0, 0], [.4, .25], [1, 1]], VIF, 1.5, .8, .5, rot=[-180, 180], quand=salve((PREND, 1)))
effet("Attrape", "EclatDiamant1", ("MainD", "MainG"), [[0, 0, 0]], (.35, .7), ETINCELLE, PLEIN, CLAIR, 1.9, 1, .8, rot=[0, 0], vit=[3, 9], etal=180, acc=-8, drag=1.5, libre=True, quand=salve((PREND + .13, 9)))
effet("PlanteEclair", "MangaEclipse1", "Sol", [[x, .9, z] for x, _, z in GEANTES], .17, [[0, 1.6], [.3, 3.0], [1, 3.4]], [[0, 0], [.6, .1], [1, 1]], ("ffffff", "ffd0e6"), 1.1, 0, -1.2, rot=[-180, 180], quand=salve((PLANTE, 1)))
effet("PlanteOnde", "OndeJade1", "Sol", [[x, .17, z] for x, _, z in GEANTES], .6, [[0, .6], [.35, 3.8], [1, 5.4]], [[0, 0], [.45, .25], [1, 1]], VIF, 1.5, .7, .15, pose="sol", rot=[-180, 180], quand=salve((PLANTE, 1), (PLANTE + .10, 1)))
effet("PlanteFumee", "FumeeTheatre1", "Sol", [[x + 1.1 * math.sin(a), 1.25, z + 1.1 * math.cos(a)] for x, _, z in GEANTES for a in (.4, 1.7, 2.9, 4.2, 5.4)], (.8, 1.3), [[0, .7], [.3, 2.1], [1, 3.0]], [[0, .1], [.4, .25], [1, 1]], FUMEE, 1.15, 0, -.1, grille=4, rot=[-180, 180], libre=True, quand=salve((PLANTE + .02, 1)))
effet("PlanteEclats", "EclatPorcelaine1", "Sol", [[x, .3, z] for x, _, z in GEANTES], (.7, 1.2), [[0, .25], [.1, .48, .18], [.8, .40, .14], [1, 0]], PLEIN, br=1.15, z=.3, grille=2, hasard=True, rot=[-180, 180], rs=[-420, 420], vit=[7, 14], etal=55, acc=-26, libre=True, quand=salve((PLANTE, 11)))
effet("PlanteBrume", "FumeeTheatre1", "Sol", [[x, .16, z] for x, _, z in GEANTES], (1.4, 2.0), [[0, 1.0], [.3, 2.2], [1, 2.8]], [[0, 1], [.2, .15], [.6, .25], [1, 1]], FUMEE, 1.1, 0, .13, pose="sol", rate=1.6, grille=4, rot=[-180, 180], quand=marche((PLANTE, FERME)))
effet("Salut", "OndeJade1", "Sol", [[0, .18, 0]], .9, [[0, .6], [.4, 5.4], [1, 7.6]], [[0, .15], [.45, .45], [1, 1]], VIF, 1.3, .7, .16, pose="sol", rot=[-180, 180], quand=salve((SALUT + .12, 1)))
effet("Monte", "EclatPorcelaine1", "Sol", rond(5, 2.4, .1, .3), (1.8, 2.8), [[0, 0], [.12, .34, .12], [.8, .28, .10], [1, 0]], PLEIN, br=1.15, z=0, grille=2, hasard=True, rate=.5, rot=[-180, 180], rs=[-60, 60], vit=[1.0, 2.2], etal=10, acc=.5, libre=True, quand=marche((SALUT, FERME)))
effet("Etincelles", "EclatDiamant1", "Sol", rond(4, 2.0), (1.2, 2.0), [[0, 0], [.2, .22, .08], [1, 0]], [[0, 0], [.5, .1], [.62, .5], [.75, 0], [1, 1]], CLAIR, 1.8, 1, .1, rate=2.0, vit=[2, 4.5], etal=18, drag=.6, libre=True, quand=marche((PREND, FERME)))

# 5. il ferme le poing : elles se ferment avec lui, puis rentrent dans l'aura
effet("FermeEtoile", "EclatDiamant1", "PoingD", [[0, .1, 0]], .34, [[0, .6], [.25, 3.4], [1, 0]], PLEIN, CLAIR, 2, 1, .8, rot=[0, 0], quand=salve((FERME, 1)))
effet("FermeOnde", "OndeJade1", "PoingD", [[0, .1, 0]], .42, [[0, .3], [.4, 2.8], [1, 4.0]], [[0, 0], [.4, .25], [1, 1]], VIF, 1.5, .8, .4, rot=[-180, 180], quand=salve((FERME, 1), (FERME + .08, 1)))
effet("FermeEclair", "MangaEclipse1", ("MainD", "MainG"), [[0, 0, 0]], .17, [[0, 1.4], [.3, 3.3], [1, 3.8]], [[0, 0], [.6, .1], [1, 1]], ("ffffff", "ffd0e6"), 1.1, 0, -1.4, rot=[-180, 180], quand=salve((FERME + .06, 1)))
effet("FermeEclats", "EclatPorcelaine1", ("MainD", "MainG"), [[0, 0, 0]], (.7, 1.2), [[0, .2], [.1, .46, .16], [.8, .38, .12], [1, 0]], PLEIN, br=1.15, z=.4, grille=2, hasard=True, rot=[-180, 180], rs=[-420, 420], vit=[6, 13], etal=180, acc=-22, libre=True, quand=salve((FERME + .06, 10)))
effet("Rentre", "FumeeTheatre1", ("MainD", "MainG"), [[0, -.3, 0]], (.5, .8), [[0, .8], [.3, 2.0], [1, 1.4]], [[0, .3], [.4, .2], [1, 1]], FUMEE, 1.15, 0, -.2, rate=12, grille=4, rot=[-180, 180], libre=True, quand=marche((RETOUR, RETOUR + .6)))

for c in C:
    for n in ("taille", "transp"):
        assert len(c[n]) <= 20 and c[n][0][0] == 0 and c[n][-1][0] == 1 and all(a[0] < b[0] for a, b in zip(c[n], c[n][1:])), (c["nom"], n, c[n])
    assert max(q[1] for q in c["taille"]) <= 10 and c["vie"][1] <= 20, c["nom"]
open(f"{ICI}/fiches/L3_emote.json", "w", encoding="utf-8", newline="\n").write('{"nom": "L3 Le Marionnettiste, emote", "couches": [\n ' + ",\n ".join(json.dumps(c, ensure_ascii=False) for c in C) + "\n]}\n")

# combien de particules à la fois, au plus fort
plein = lambda t: sum(len(c["points"]) * (sum(n for q, n in c["quand"].get("salves", ()) if 0 <= t - q < c["vie"][1]) + sum(max(0, min(t, b) - max(a, t - c["vie"][1])) * c["rate"] for a, b in c["quand"].get("marches", ()))) for c in C)
pic = max((plein(i / 20), i / 20) for i in range(330))
print(len(C), "effets, au plus", round(pic[0]), "particules à", pic[1], "s")
