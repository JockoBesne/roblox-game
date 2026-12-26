# Pompes lestées de l'arène libre Forest (#224) : écrit PushUp.json, à côté. Même durée et même repère que Squat.json :
# 2 s en boucle, « Rep » à 1,7 s, bras tendus. La pierre reste droite, posée sur le dos : 0,3 stud sous le milieu du
# UpperTorso, à sa surface. Vérifié contre les 60 pierres (blender/entrainement.py) : 0,3 stud de contact au plus.
# Pourquoi un script : les mains et la pointe des pieds restent au même endroit du sol pendant tout le mouvement. Les bras
# sont calculés image par image, le corps pivote autour des pieds. Pour retoucher : PENTE, REINS, TETE, MAINS, PIEDS.
# Relancer : python art/animations/pompes.py
# Contrôler : node .claude/skills/roblox-vfx-animation/scripts/animate.mjs art/animations/PushUp.json --sheet planche.png
import json
import os
from math import acos, cos, degrees, hypot, pi, radians, sin, atan2, asin

SOL = -3.19  # sous le centre du HumanoidRootPart
MAINS = (1.55, 0.292, -0.6)  # poignet droit : côté, hauteur au-dessus du sol, avant (-Z) ; la main descend droite sous lui
POINGS = 70  # degrés vers l'intérieur : la moyenne des avant-bras, pour que les poignets se tordent peu
PIEDS = 3.4  # derrière le centre : la pointe des pieds, fixe
COUDES = (1, -0.4, 0.7)  # vers où partent les coudes : écartés et bas, sinon ils rentrent dans la pierre
# Courbes (temps, valeur en degrés), adoucies entre deux points. Tête baissée et dos presque plat : la pierre passe au-dessus.
PENTE = [(0, 18.33), (1.1, 6), (1.25, 5.4), (1.7, 18.36), (2, 18.33)]  # du corps : 18 = bras tendus, 5 = poitrine près du sol
REINS = [(0, -5), (1.1, 0), (1.25, 0.5), (1.45, 0), (1.7, -5), (2, -5)]  # négatif : bassin haut ; le dos se relève moins que les jambes
TETE = [(0, -32), (1.1, -14), (1.25, -12), (1.42, -32), (1.7, -34), (2, -32)]
PAS = 1 / 15


# --- Matrices (lignes) -----------------------------------------------------------------------------------------------
def rx(a): return ((1, 0, 0), (0, cos(a), -sin(a)), (0, sin(a), cos(a)))
def ry(a): return ((cos(a), 0, sin(a)), (0, 1, 0), (-sin(a), 0, cos(a)))
def rz(a): return ((cos(a), -sin(a), 0), (sin(a), cos(a), 0), (0, 0, 1))
def dot(a, b): return sum(x * y for x, y in zip(a, b))
def add(a, b): return tuple(x + y for x, y in zip(a, b))
def sub(a, b): return tuple(x - y for x, y in zip(a, b))
def mul(a, k): return tuple(x * k for x in a)
def cross(a, b): return (a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0])
def unit(a): return mul(a, 1 / hypot(*a))
def T(m): return tuple(zip(*m))
def app(m, v): return tuple(dot(r, v) for r in m)
def mm(a, b): return tuple(tuple(dot(r, c) for c in T(b)) for r in a)


def euler(m):
    """Angles de CFrame.Angles(x, y, z) = Rx Ry Rz, en degrés."""
    return [round(degrees(v), 3) for v in (atan2(-m[1][2], m[2][2]), asin(max(-1, min(1, m[0][2]))), atan2(-m[0][1], m[0][0]))]


# --- Corps (mesures du R15 standard, celles d'animate.mjs) -----------------------------------------------------------
RIG = [  # articulation, de, vers, attache sur l'un, attache sur l'autre, taille
    ("Root", "HumanoidRootPart", "LowerTorso", (0, -1, 0), (0, -0.2, 0), (1.99, 0.4, 1)),
    ("Waist", "LowerTorso", "UpperTorso", (0, 0.2, 0), (0, -0.849, 0), (1.94, 1.7, 1)),
    ("Neck", "UpperTorso", "Head", (0, 0.849, 0), (0, -0.576, 0), (1.16, 1.18, 1.16)),
]
for s, k in (("Right", 1), ("Left", -1)):
    RIG += [
        (s + "Shoulder", "UpperTorso", s + "UpperArm", (k * 0.972, 0.598, 0), (k * -0.501, 0.419, 0), (1, 1.24, 1)),
        (s + "Elbow", s + "UpperArm", s + "LowerArm", (0, -0.355, 0), (0, 0.275, 0), (1, 1.12, 1)),
        (s + "Wrist", s + "LowerArm", s + "Hand", (0, -0.532, 0), (0, 0.132, 0), (0.98, 0.32, 1.03)),
        (s + "Hip", "LowerTorso", s + "UpperLeg", (k * 0.5, -0.2, 0), (0, 0.471, 0), (0.99, 1.36, 0.97)),
        (s + "Knee", s + "UpperLeg", s + "LowerLeg", (0, -0.449, 0), (0, 0.413, 0), (0.99, 1.3, 0.97)),
        (s + "Ankle", s + "LowerLeg", s + "Foot", (0, -0.596, 0), (0, 0.106, 0), (1.01, 0.31, 1)),
    ]


def body(pitch: float, sag: float, look: float):
    """Rotations des jambes, du bassin et du torse, centre des hanches et du torse ; corps droit, sauf le creux des reins."""
    legs, hips, chest = (rx(radians(pitch + k * sag - 90)) for k in (-1, 0, 1))
    # De la hanche à la pointe du pied : jambe tendue, pied dans l'axe, bord avant de la semelle.
    toe = app(legs, (0, -(0.471 + 0.449 + 0.413 + 0.596 + 0.106 + 0.155), -0.5))
    hip = sub((0, SOL, PIEDS), toe)
    upper = add(add(hip, app(hips, (0, 0.4, 0))), app(chest, (0, 0.849, 0)))
    return legs, hips, chest, hip, upper


def arm(shoulder, wrist, pole):
    """Bras droit : rotations (monde) du bras et de l'avant-bras, coude plié pour que le poignet tombe sur `wrist`."""
    d = sub(wrist, shoulder)
    a, b, side = 0.774, 0.807, 0.501
    c = (dot(d, d) - side * side - a * a - b * b) / (2 * a * b)
    assert -1 <= c <= 1, f"main hors de portée : {hypot(*d):.2f} stud"
    bend = acos(c)
    v = (side, -a - b * cos(bend), -b * sin(bend))  # poignet vu du bras, coude vers l'arrière
    x1, x2 = unit(v), unit(d)
    # Repère porté par v puis par d ; reste un tour libre autour de d, réglé pour que le coude parte vers `pole`.
    y1 = unit(cross(x1, (0, 0, 1)))
    f1 = T((x1, y1, cross(x1, y1)))
    y2 = unit(cross(x2, (0, 0, 1)))
    best = None
    for i in range(1440):
        t = i * pi / 720
        y = add(mul(y2, cos(t)), mul(cross(x2, y2), sin(t)))
        r = mm(T((x2, y, cross(x2, y))), T(f1))
        gain = dot(app(r, (0, -1, 0)), pole)  # direction du bras, de l'épaule au coude
        if best is None or gain > best[0]:
            best = (gain, r)
    return best[1], bend


def pose(pitch, sag, look):
    legs, hips, chest, hip, upper = body(pitch, sag, look)
    shoulder = add(upper, app(chest, (0.972, 0.598, 0)))
    wrist = (MAINS[0], SOL + MAINS[1], MAINS[2])
    up, bend = arm(shoulder, wrist, unit(COUDES))
    fore = mm(up, rx(bend))
    joints = {
        # L'articulation Root est aux hanches, 1 stud sous le centre du HumanoidRootPart au repos.
        "Root": {"position": [round(v, 4) for v in add(hip, (0, 1, 0))], "rotation": euler(hips)},
        "Waist": {"rotation": euler(mm(T(hips), chest))},
        "Neck": {"rotation": [look, 0, 0]},
    }
    leg, a, e, w = euler(mm(T(hips), legs)), euler(mm(T(chest), up)), [round(degrees(bend), 3), 0, 0], euler(mm(T(fore), ry(radians(POINGS))))
    for side, k in (("Right", 1), ("Left", -1)):
        flip = lambda r: [r[0], k * r[1], k * r[2]]
        joints[side + "Hip"] = {"rotation": leg}
        joints[side + "Knee"] = {"rotation": [0, 0, 0]}
        joints[side + "Ankle"] = {"rotation": [0, 0, 0]}
        joints[side + "Shoulder"] = {"rotation": flip(a)}
        joints[side + "Elbow"] = {"rotation": e}
        joints[side + "Wrist"] = {"rotation": flip(w)}
    return joints


def curve(keys, t):
    for (t0, a), (t1, b) in zip(keys, keys[1:]):
        if t <= t1:
            k = (t - t0) / (t1 - t0)
            return a + (b - a) * k * k * (3 - 2 * k)


def lowest(joints):
    """Point le plus bas de chaque partie du corps au-dessus du sol, recalculé à partir des angles écrits dans le JSON."""
    frames, low = {"HumanoidRootPart": ((0, 0, 0), rx(0))}, {}
    for name, parent, part, c0, c1, size in RIG:
        p, r = frames[parent]
        j = joints[name]
        x, y, z = (radians(v) for v in j["rotation"])
        m = mm(r, mm(rx(x), mm(ry(y), rz(z))))
        center = sub(add(p, app(r, add(c0, j.get("position", (0, 0, 0))))), app(m, c1))
        frames[part] = center, m
        low[part] = center[1] - sum(abs(m[1][i]) * size[i] / 2 for i in range(3)) - SOL
    return low, frames


if __name__ == "__main__":
    frames = []
    for t in sorted({round(i * PAS, 4) for i in range(1, 30)} - {1.2667, 1.7333} | {0, 1.25, 1.7, 2}):
        frame = {"time": t, "joints": pose(*(curve(k, t) for k in (PENTE, REINS, TETE)))}
        low, at = lowest(frame["joints"])
        under = {k: round(v, 2) for k, v in low.items() if v < -0.03}
        hand = at["RightHand"][0]
        assert not under and abs(low["RightHand"]) < 0.02 and abs(hand[0] - MAINS[0]) + abs(hand[2] - MAINS[2]) < 0.02, (t, under, hand)
        if t == 0:
            frame["name"] = "Haut"
        elif t == 1.25:
            frame["name"] = "Bas"
        elif t == 1.7:
            frame["name"], frame["markers"] = "Rep", [{"name": "Rep", "value": ""}]
        frames.append(frame)
    out = {"name": "PushUp", "rig": "R15", "loop": True, "priority": "Action", "easing": {"style": "Linear"}, "keyframes": frames}
    path = os.path.join(os.path.dirname(os.path.abspath(__file__)), "PushUp.json")
    with open(path, "w", encoding="utf-8", newline="\n") as f:
        f.write(json.dumps(out, ensure_ascii=False, indent=1) + "\n")
