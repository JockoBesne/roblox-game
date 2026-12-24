"""Poses du personnage pour l'emote du Dragon de jade : écrit fiches/emote_dragon_appelle.json (0 à 5,9 s), _tete.json (boucle de 4 s
sur la tête du dragon) et _descend.json. Le personnage monte de HAUT studs : la tête du dragon suit ses pieds (anim_emote_dragon.luau).
Usage : python emote_dragon_poses.py   puis animate.mjs sur chacune"""
import json
import math
import os

ICI, HAUT = os.path.dirname(os.path.abspath(__file__)), 7.0
doux = lambda x: (lambda t: t * t * (3 - 2 * t))(max(0, min(1, x)))
CHEVILLE = -2.93  # hauteur d'une cheville posée au sol, vue du centre du corps

def jambes(leve, plie=0, x=0, penche=0):
    """Pieds plantés à la hauteur `leve`, bassin plus bas de `plie` ; penche : le pied droit monte, le gauche descend (roulis de la tête)."""
    return {"Root": {"position": [round(x, 3), round(leve - plie, 3), 0]},
            "LeftHip": {"aimAt": [round(-.52 + x, 3), round(leve + CHEVILLE - penche, 3), -.10]}, "RightHip": {"aimAt": [round(.52 + x, 3), round(leve + CHEVILLE + penche, 3), .14]}}

R = lambda *q: {"rotation": list(q)}
NEUTRE = {"Waist": R(0, 0, 0), "Neck": R(0, 0, 0), "LeftShoulder": {"aim": [-.1, -1, 0]}, "RightShoulder": {"aim": [.1, -1, 0]}, "LeftElbow": {"bend": 8}, "RightElbow": {"bend": 8}, "LeftWrist": R(0, 0, 0), "RightWrist": R(0, 0, 0)}
# maître du dragon : la perle flotte au-dessus de la main droite ouverte, le bras gauche rangé derrière le dos, menton haut
def maitre(y=0, x=0):
    """y, x : place du bassin à cet instant (la main gauche vise un point du dos)."""
    return {"Waist": R(4, -8, 0), "Neck": R(9, 6, 0), "LeftShoulder": {"aimAt": [round(x - .72, 3), round(y - .30, 3), -1.0], "bendToward": [-1, -.5, -.4]}, "LeftWrist": R(0, 0, 0),
          "RightShoulder": {"aim": [.55, -.55, .75], "bendToward": [.1, 1, .3]}, "RightElbow": {"bend": 62}, "RightWrist": R(-35, 0, 0)}

def ecrire(nom, fichier, cles, boucle):
    parTemps = {}
    for c in cles:  # deux clés au même instant n'en font qu'une
        d = parTemps.setdefault(c["time"], {"time": c["time"], "joints": {}})
        d.update({k: v for k, v in c.items() if k != "joints"})
        d["joints"].update(c["joints"])
    cles = list(parTemps.values())
    lignes = ",\n ".join(json.dumps(c, ensure_ascii=False) for c in sorted(cles, key=lambda c: c["time"]))
    open(f"{ICI}/fiches/emote_dragon_{fichier}.json", "w", encoding="utf-8", newline="\n").write(
        '{"name": "%s", "rig": "R15", "loop": %s, "priority": "Action", "easing": {"style": "CubicV2", "direction": "InOut"}, "keyframes": [\n %s\n]}\n' % (nom, str(boucle).lower(), lignes))

LIN = {"easing": {"style": "Linear", "direction": "InOut"}}
cle = lambda t, *poses, **k: {"time": round(t, 3), **k, "joints": {a: b for p in poses for a, b in p.items()}}
droites = lambda j: {k: ({**v, **LIN} if k in ("Root", "LeftHip", "RightHip") else v) for k, v in j.items()}

# 1. il appelle : main tendue vers le bassin, puis grand geste vers le ciel ; la carpe saute avec sa main
A = [
    cle(0, NEUTRE, jambes(0)),
    cle(.45, jambes(0, .22), {"Waist": R(-10, -8, 0), "Neck": R(-12, 0, 0), "RightShoulder": {"aim": [.25, -.55, .9]}, "RightElbow": {"bend": 12}, "RightWrist": R(25, 0, 0),
                              "LeftShoulder": {"aim": [-.55, -.75, .25], "bendToward": [.9, .5, .4]}, "LeftElbow": {"bend": 95}}, name="Appelle"),
    cle(1.15, jambes(0, .42), {"Waist": R(-15, -14, 0), "Neck": R(-6, 4, 0), "RightShoulder": {"aim": [.35, -.95, .35]}, "RightElbow": {"bend": 22}}),
    cle(1.32, {"RightShoulder": {"aim": [.45, -.2, 1]}, "Neck": R(4, 0, 0)}),
    cle(1.60, jambes(0, .03), {"Waist": R(7, 6, 0), "RightShoulder": {"aim": [.35, 1, .55]}, "RightElbow": {"bend": 6}, "RightWrist": R(0, 0, 0), "Neck": R(24, 0, 0),
                              "LeftShoulder": {"aim": [-.55, -.9, -.15]}, "LeftElbow": {"bend": 25}}, name="Leve", markers=[{"name": "Carpe"}]),
    cle(2.20, jambes(0, .03), {"Waist": R(9, 3, 0), "RightShoulder": {"aim": [.22, 1, .30]}, "Neck": R(27, 0, 0)}, markers=[{"name": "Porte"}]),
    cle(3.05, jambes(0, .05), {"Waist": R(6, 2, 0), "RightShoulder": {"aim": [.26, 1, .34]}, "RightElbow": {"bend": 10}, "Neck": R(25, 4, 0)}),
    cle(3.22, jambes(0, .12), {"RightShoulder": {"aim": [.32, .92, .45]}, "RightElbow": {"bend": 30}, "Neck": R(20, 4, 0)}, name="Perle"),  # la perle se pose : la main plie un peu
    cle(4.05, maitre(-.02), jambes(0, .02), name="Maitre"),
    cle(4.40, jambes(0, .12), {"Neck": R(0, 0, 0)}),
]
MONTE = (4.62, 5.62)
for i in range(15):  # le dragon pousse sous les pieds : les genoux encaissent, puis se redressent
    t = 4.50 + i * .09
    l = HAUT * doux((t - MONTE[0]) / (MONTE[1] - MONTE[0]))
    plie = .12 + .62 * doux((t - 4.50) / .32) - .74 * doux((t - 5.05) / .62)
    A.append(cle(t, droites(jambes(l, max(plie, 0)))))
A[-15]["joints"].update({"Neck": R(-4, 6, 0)})
A.append(cle(5.0, {"Waist": R(-9, -8, 0), "Neck": R(-2, 6, 0)}, name="Souleve", markers=[{"name": "Souleve"}]))
A.append(cle(5.9, maitre(HAUT), droites(jambes(HAUT)), name="Pose"))
A = [c for c in A if c["time"] <= 5.9]
ecrire("DragonAppelle", "appelle", A, False)

# 2. sur la tête : elle se balance, il ne bouge presque pas ; il regarde lentement de chaque côté
T, B = 4.0, []
balance = lambda w: (HAUT + .22 * math.sin(2 * w), .05 * (1 - math.cos(2 * w)) / 2, .34 * math.sin(w), .035 * math.sin(w))
for i in range(17):
    t = i * T / 16
    w = 2 * math.pi * t / T
    B.append(cle(t, droites(jambes(*balance(w)))))
for t, tour, dos in ((0, 6, 0), (1.25, -20, 2), (2.0, -20, 0), (3.25, 18, 2), (4.0, 6, 0)):
    c = next((c for c in B if abs(c["time"] - t) < 1e-3), None)
    if c is None:
        c = {"time": t, "joints": {}}
        B.append(c)
    l, plie, x, _ = balance(2 * math.pi * t / T)
    c["joints"].update({**maitre(l - plie, x), "Neck": R(9, tour, 0), "Waist": R(4 + dos, -8, 0)})
ecrire("DragonTete", "tete", B, True)

# 3. il jette la perle au bassin, le dragon le repose
C = [cle(0, maitre(HAUT), droites(jambes(HAUT)))]
for i in range(1, 15):
    t = i * .1
    C.append(cle(t, droites(jambes(HAUT * (1 - doux((t - .05) / 1.0)), .45 * doux((t - .75) / .3) * (1 - doux((t - 1.05) / .35))))))
C += [cle(.15, {"RightShoulder": {"aim": [.6, -.3, .5], "bendToward": [.1, 1, .3]}, "RightElbow": {"bend": 95}}),
      cle(.35, {"RightShoulder": {"aim": [.35, .1, 1], "bendToward": [.1, 1, .3]}, "RightElbow": {"bend": 15}, "Waist": R(-6, 6, 0), "Neck": R(-10, 0, 0)}, name="Jette"),
      cle(.85, {"RightShoulder": {"aim": [.45, -.7, .6]}, "RightElbow": {"bend": 20}, "LeftShoulder": {"aim": [-.5, -.8, -.1]}, "LeftElbow": {"bend": 25}, "RightWrist": R(0, 0, 0)}),
      cle(1.1, {"Waist": R(-10, 0, 0), "Neck": R(4, 0, 0)}, name="Repose"),
      cle(1.7, NEUTRE, jambes(0))]
ecrire("DragonDescend", "descend", C, False)
