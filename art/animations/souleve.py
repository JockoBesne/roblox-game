# Soulevé de terre de l'arène libre Inferno (#224) : écrit Deadlift.json, à côté. Même durée et même repère que Squat.json :
# 2 s en boucle, « Rep » à 1,7 s, debout. Les pieds ne bougent pas, les bras restent tendus et les mains à plat sous le bord de
# l'objet : 0,2 stud du sol en bas. L'objet suit le milieu des deux mains (Grip) et reste droit.
# Pourquoi un script : jambes et bras sont calculés image par image. Pour retoucher : MONTEE, BAS, HAUT, MAINS.
# Relancer : python art/animations/souleve.py
# Contrôler : node .claude/skills/roblox-vfx-animation/scripts/animate.mjs art/animations/Deadlift.json --grounded --sheet planche.png
import json
import os
from math import acos, asin, atan2, cos, degrees, hypot, radians, sin

SOL = -3.19  # sous le centre du HumanoidRootPart
# Bassin (hauteur, recul), angles vers l'avant du bassin et du dos, tête (0 = droite) et bras (0 = à la verticale).
BAS = (0.97, 1.47, 50, 30, 4, 47.6)
HAUT = (2.178, 0.02, -2, -3, -4, 38)
MONTEE = [(0, 1), (1.1, 0), (1.25, 0), (1.7, 1.03), (2, 1)]  # 0 = objet au sol, 1 = debout ; un peu cambré à « Rep »
PIEDS, POINTES = 0.7, 10  # écart de la cheville, degrés vers l'extérieur
BRAS = 6  # degrés vers l'intérieur
PAS = 1 / 30


def rx(a): return ((1, 0, 0), (0, cos(a), -sin(a)), (0, sin(a), cos(a)))
def ry(a): return ((cos(a), 0, sin(a)), (0, 1, 0), (-sin(a), 0, cos(a)))
def rz(a): return ((cos(a), -sin(a), 0), (sin(a), cos(a), 0), (0, 0, 1))
def dot(a, b): return sum(x * y for x, y in zip(a, b))
def add(a, b): return tuple(x + y for x, y in zip(a, b))
def mul(a, k): return tuple(x * k for x in a)
def cross(a, b): return (a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0])
def unit(a): return mul(a, 1 / hypot(*a))
def T(m): return tuple(zip(*m))
def app(m, v): return tuple(dot(r, v) for r in m)
def mm(a, b): return tuple(tuple(dot(r, c) for c in T(b)) for r in a)


def euler(m):
    """Angles de CFrame.Angles(x, y, z) = Rx Ry Rz, en degrés."""
    return [round(degrees(v), 3) for v in (atan2(-m[1][2], m[2][2]), asin(max(-1, min(1, m[0][2]))), atan2(-m[0][1], m[0][0]))]


def rot(m):
    return {"rotation": euler(m)}


def curve(keys, t):
    for (t0, a), (t1, b) in zip(keys, keys[1:]):
        if t <= t1:
            k = (t - t0) / (t1 - t0)
            return a + (b - a) * k * k * (3 - 2 * k)


def pose(u):
    height, back, pelvis, waist, look, arm = (a + (b - a) * u for a, b in zip(BAS, HAUT))
    height = min(height, HAUT[0])  # jambes déjà tendues
    hips, chest = rx(radians(-pelvis)), rx(radians(-pelvis - waist))
    hip = (0, SOL + height, back)
    joints = {
        "Root": {"position": [0, round(hip[1] + 1, 4), round(back, 4)], **rot(hips)},  # articulation 1 stud sous le centre
        "Waist": rot(mm(T(hips), chest)),
        "Neck": rot(mm(T(chest), rx(radians(-look)))),
    }
    up = mm(rx(radians(arm)), rz(radians(-BRAS)))  # bras tendu
    # Jambe : cuisse 0,92 et mollet 1,009, cheville plantée, genou vers l'avant et un peu dehors.
    start = add(hip, app(hips, (0.5, 0, 0)))
    d = add((PIEDS, SOL + 0.261, 0), mul(start, -1))
    a, b, far = 0.92, 1.009, min(hypot(*d), 1.9289)
    line = unit(d)
    x = unit(cross(line, (0.3, 0, -1)))
    frame = T((x, mul(line, -1), cross(x, mul(line, -1))))
    thigh = mm(frame, rx(acos((a * a + far * far - b * b) / (2 * a * far))))
    knee = rx(-acos((far * far - a * a - b * b) / (2 * a * b)))
    for side, k in (("Right", 1), ("Left", -1)):
        for name, m in (("Shoulder", mm(T(chest), up)), ("Elbow", rx(0)), ("Wrist", T(up)), ("Hip", mm(T(hips), thigh)),
                        ("Knee", knee), ("Ankle", mm(T(mm(thigh, knee)), ry(radians(-POINTES))))):
            r = euler(m)
            joints[side + name] = {"rotation": [r[0], k * r[1], k * r[2]]}
    return joints


if __name__ == "__main__":
    frames = []
    for t in sorted({round(i * PAS, 4) for i in range(60)} | {0, 1.1, 1.25, 1.7, 2}):
        frame = {"time": t, "joints": pose(curve(MONTEE, t))}
        if t in (0, 1.1, 1.7):
            frame["name"] = {0: "Haut", 1.1: "Bas", 1.7: "Rep"}[t]
        if t == 1.7:
            frame["markers"] = [{"name": "Rep", "value": ""}]
        frames.append(frame)
    out = {"name": "Deadlift", "rig": "R15", "loop": True, "priority": "Action", "easing": {"style": "Linear"}, "keyframes": frames}
    with open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "Deadlift.json"), "w", encoding="utf-8", newline="\n") as f:
        f.write(json.dumps(out, ensure_ascii=False, indent=1) + "\n")
